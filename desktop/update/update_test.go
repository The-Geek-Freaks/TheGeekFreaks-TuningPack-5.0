package update

import (
	"archive/tar"
	"archive/zip"
	"bytes"
	"compress/gzip"
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

type stub func(*http.Request) (*http.Response, error)

func (fn stub) RoundTrip(req *http.Request) (*http.Response, error) { return fn(req) }

const testCommit = "a123456789012345678901234567890123456789"

var fixtureCommit = testCommit

type fixture struct {
	*Manager
	keypair    ed25519.PrivateKey
	body, blob []byte
	version    string
	release    release
}

func makeFixture(t *testing.T, platform, arch string) *fixture {
	t.Helper()
	dir := filepath.Join(t.TempDir(), "TGF5", "updates-v1", platform+"-"+arch)
	key, secret, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	f := &fixture{Manager: newManager(dir), keypair: secret, version: "5.1.0"}
	f.Manager.platform = platform
	f.arch = arch
	f.key = key
	f.current = "5.0.2"
	f.client.Transport = stub(f.request)
	f.bundle(t, "")
	return f
}
func (f *fixture) request(req *http.Request) (*http.Response, error) {
	name, _ := packageName(f.version, f.platform, f.arch)
	var data []byte
	switch req.URL.String() {
	case latest:
		data = f.body
	case downloadURL(f.version, name):
		data = f.blob
	default:
		return nil, errors.New("unexpected request")
	}
	return &http.Response{Request: req, StatusCode: 200, ContentLength: int64(len(data)), Body: io.NopCloser(bytes.NewReader(data))}, nil
}

func (f *fixture) bundle(t *testing.T, extra string) {
	t.Helper()
	required, source := f.required(f.version)
	exe := f.entry(f.version)
	bin := make([]byte, 128)
	switch f.platform {
	case "windows":
		copy(bin, "MZ")
		bin[60] = 64
		copy(bin[64:], "PE\x00\x00\x64\x86")
	case "darwin":
		binary.LittleEndian.PutUint32(bin, 0xfeedfacf)
		binary.LittleEndian.PutUint32(bin[4:], 0x01000007)
		if f.arch == "arm64" {
			bin[4] = 12
		}
	case "linux":
		copy(bin, "\x7fELF\x02\x01")
		bin[18] = 62
		if f.arch == "arm64" {
			bin[18] = 183
		}
	}
	if extra != "" {
		required[extra] = true
	}
	var buffer bytes.Buffer
	contents := func(name string) []byte {
		switch name {
		case exe, exe + "-view":
			return bin
		case source:
			if f.platform == "windows" {
				return []byte(testCommit)
			}
			return []byte("Source commit · " + testCommit + "\n")
		default:
			return []byte("ok")
		}
	}
	if f.platform == "linux" {
		gz := gzip.NewWriter(&buffer)
		tw := tar.NewWriter(gz)
		for n := range required {
			b := contents(n)
			if err := tw.WriteHeader(&tar.Header{Name: n, Mode: 0700, Size: int64(len(b))}); err != nil {
				t.Fatal(err)
			}
			if _, err := tw.Write(b); err != nil {
				t.Fatal(err)
			}
		}
		if tw.Close() != nil || gz.Close() != nil {
			t.Fatal("tar")
		}
	} else {
		zw := zip.NewWriter(&buffer)
		for n := range required {
			w, err := zw.Create(n)
			if err != nil {
				t.Fatal(err)
			}
			if _, err = w.Write(contents(n)); err != nil {
				t.Fatal(err)
			}
		}
		if zw.Close() != nil {
			t.Fatal("zip")
		}
	}
	f.sign(t, buffer.Bytes())
}
func (f *fixture) sign(t *testing.T, data []byte) {
	t.Helper()
	f.blob = data
	m := Manifest{Repo: Repository, Version: f.version, Commit: fixtureCommit, DE: "Neue Messung", EN: "New measurement"}
	rows := []any{}
	for _, name := range Names(m.Version) {
		a := Asset{name, int64(len(f.blob)), fmt.Sprintf("sha256:%x", sha256.Sum256(f.blob))}
		m.Assets = append(m.Assets, a)
		rows = append(rows, map[string]any{"name": name, "size": a.Size, "digest": a.Digest, "state": "uploaded", "browser_download_url": downloadURL(f.version, name)})
	}
	note, err := Sign(m, f.keypair)
	if err != nil {
		t.Fatal(err)
	}
	f.body, err = json.Marshal(map[string]any{"tag_name": "v" + m.Version, "body": "Note\n" + note + "\n", "assets": rows})
	if err != nil || json.Unmarshal(f.body, &f.release) != nil {
		t.Fatal("fixture marshal")
	}
}

func TestReleasePolicy(t *testing.T) {
	if len(pinnedKey()) != 32 {
		t.Fatal("missing publisher key")
	}
	for _, p := range [][2]string{{"5.0.10", "5.0.9"}, {"6.0.0", "5.21.1"}, {"5.0.2", "5.0"}} {
		if n, err := Compare(p[0], p[1]); n != 1 || err != nil {
			t.Fatal(p)
		}
	}
	for _, bad := range []string{"5.0.3-beta", "5.0.3+2", "v5.0.2", "05.0.2", "5.0.000", "6", "6/2.0.0", "5.0.2\n"} {
		if _, err := Compare(bad, Version); err == nil {
			t.Fatal(bad)
		}
	}
	f := makeFixture(t, "linux", "amd64")
	ctx := context.Background()
	if _, err := f.Check(ctx); err != nil {
		t.Fatal(err)
	}
	_, note, _ := f.release.authenticated(f.key)
	if _, err := Verify(note); err == nil {
		t.Fatal("client accepted test key")
	}
	orig := f.body
	for _, bad := range []string{"draft", "pre", "tag", "signature", "url", "asset", "size", "duplicate", "digest"} {
		var r release
		if err := json.Unmarshal(orig, &r); err != nil {
			t.Fatal(err)
		}
		switch bad {
		case "draft":
			r.Draft = true
		case "pre":
			r.Pre = true
		case "tag":
			r.Tag = "v9.0.0"
		case "signature":
			r.Body = strings.Replace(r.Body, prefix, prefix+"A", 1)
		case "url":
			r.Assets[0].URL += "?other"
		case "asset":
			r.Assets = r.Assets[1:]
		case "size":
			r.Assets[1].Size++
		case "duplicate":
			r.Assets[1] = r.Assets[0]
		case "digest":
			r.Assets[1].Digest += "a"
		}
		f.body, _ = json.Marshal(r)
		if _, err := f.Check(ctx); err == nil {
			t.Fatal("accepted", bad)
		}
	}
	f.body = orig
	f.current = f.version
	if o, err := f.Check(ctx); err != nil || o.Available {
		t.Fatal("same version", err)
	}
	f.current = "6.0.0"
	if o, err := f.Check(ctx); err != nil || o.Available {
		t.Fatal("downgrade", err)
	}
	for _, raw := range []string{"https://release-assets.githubusercontent.com.fake/a", "http://release-assets.githubusercontent.com/a", "https://example.test/", "https://user@objects.githubusercontent.com/"} {
		u, _ := url.Parse(raw)
		if checkRedirect(&http.Request{URL: u}, []*http.Request{{URL: &url.URL{Host: "github.com"}}}) == nil {
			t.Fatal(raw)
		}
	}
}

func simulatedStart(ctx context.Context, t Target, commit func() error) error {
	if _, err := os.Stat(t.Path); err != nil {
		return err
	}
	return commit()
}
func TestLifecycle(t *testing.T) {
	for _, pair := range [][2]string{{"windows", "amd64"}, {"linux", "amd64"}, {"linux", "arm64"}, {"darwin", "amd64"}, {"darwin", "arm64"}} {
		t.Run(strings.Join(pair[:], "-"), func(t *testing.T) {
			f := makeFixture(t, pair[0], pair[1])
			ctx := context.Background()
			first, err := f.Auto(ctx)
			if err != nil || !first.Available {
				t.Fatal(err)
			}
			second, err := f.Auto(ctx)
			if err != nil || second.Available {
				t.Fatal("too soon")
			}
			if err = f.Later(first.ID); err != nil {
				t.Fatal(err)
			}
			if o, err := f.Check(ctx); err != nil || !o.Available {
				t.Fatal("manual", err)
			}
			if err = f.Install(ctx, first.ID, nil, simulatedStart); err != nil {
				t.Fatal(err)
			}
			old, err := f.Resolve(ctx)
			if err != nil || old.Path == "" {
				t.Fatal("first", err)
			}
			f.current = f.version
			if x, e := f.Resolve(ctx); e != nil || x.Path != "" {
				t.Fatal("loop")
			}
			f.version = "5.2.0"
			f.bundle(t, "")
			offer, _ := f.Check(ctx)
			if err = f.Install(ctx, first.ID, nil, simulatedStart); !errors.Is(err, ErrChanged) {
				t.Fatal("stale")
			}
			for _, post := range []bool{false, true} {
				err = f.Install(ctx, offer.ID, nil, func(_ context.Context, _ Target, commit func() error) error {
					if post {
						if e := commit(); e != nil {
							t.Fatal(e)
						}
					}
					return ErrStart
				})
				if !errors.Is(err, ErrStart) {
					t.Fatal("failure", err)
				}
				f.current = "5.0.2"
				fallback, e := f.Resolve(ctx)
				if e != nil || fallback != old {
					t.Fatal("rollback", err)
				}
				f.current = "5.1.0"
			}
			if err = f.Install(ctx, offer.ID, nil, simulatedStart); err != nil {
				t.Fatal("second", err)
			}
			f.current = "5.0.2"
			active, err := f.Resolve(ctx)
			if err != nil || active.Version != "5.2.0" {
				t.Fatal("target", err)
			}
			if err = os.WriteFile(active.Path, []byte("altered"), 0600); err != nil {
				t.Fatal(err)
			}
			if target, e := f.Resolve(ctx); e != nil || target != old {
				t.Fatal("tampering fallback", e)
			}
			if err = os.WriteFile(filepath.Join(filepath.Dir(old.Path), "extra.dll"), []byte("extra"), 0600); err != nil {
				t.Fatal(err)
			}
			if _, e := f.Resolve(ctx); e == nil {
				t.Fatal("unexpected file accepted")
			}
		})
	}
}

func TestAborts(t *testing.T) {
	ctx := context.Background()
	for _, mode := range []string{"hash", "cancel", "traversal", "case", "extra", "offline", "wrong"} {
		t.Run(mode, func(t *testing.T) {
			f := makeFixture(t, "windows", "amd64")
			switch mode {
			case "hash":
				f.blob[len(f.blob)/2] ^= 1
			case "traversal":
				f.bundle(t, "TGF-Tuning-Pack-"+f.version+"/../file")
			case "case":
				f.bundle(t, strings.ToLower(f.entry(f.version)))
			case "extra":
				f.bundle(t, "unrelated")
			case "wrong":
				f.sign(t, []byte("wrong format"))
			}
			o, _ := f.Check(ctx)
			c, cancel := context.WithCancel(ctx)
			defer cancel()
			if mode == "offline" {
				f.client.Transport = stub(func(*http.Request) (*http.Response, error) { return nil, ErrNetwork })
			}
			e := f.Install(c, o.ID, func(phase string, n, total int64) {
				if mode == "cancel" && n > 0 {
					cancel()
				}
			}, func(context.Context, Target, func() error) error { t.Fatal("unsafe start"); return nil })
			if e == nil {
				t.Fatal("expected failure")
			}
			if mode == "offline" && Code(e) != "network" {
				t.Fatal(e)
			}
			if mode == "cancel" && Code(e) != "cancelled" {
				t.Fatal(e)
			}
			items, _ := os.ReadDir(f.base)
			if len(items) != 0 {
				t.Fatal("pending file", items)
			}
		})
	}
}
func TestApproval(t *testing.T) {
	for _, input := range []string{"", "no\n", "ACTIVATE\n"} {
		var result strings.Builder
		err := Confirm(strings.NewReader(input), &result, Version)
		if (input == "ACTIVATE\n") != (err == nil) || strings.Contains(result.String(), "TGF_ACTIVE") != (err == nil) {
			t.Fatal(input)
		}
	}
}
func TestVerifiedPackage(t *testing.T) {
	p := os.Getenv("TGF_TEST_PACKAGE")
	if p == "" {
		t.Skip("requires a built archive")
	}
	platform := os.Getenv("TGF_TEST_OS")
	arch := os.Getenv("TGF_TEST_ARCH")
	f := makeFixture(t, platform, arch)
	f.current = "5.0.1"
	f.version = Version
	data, err := os.ReadFile(p)
	if err != nil {
		t.Fatal(err)
	}
	if src := os.Getenv("TGF_TEST_SOURCE"); src != testCommit && commitPattern.MatchString(src) {
		fixtureCommit = src
		defer func() { fixtureCommit = testCommit }()
	}
	f.sign(t, data)
	ctx, cancel := context.WithTimeout(context.Background(), 90*time.Second)
	defer cancel()
	o, err := f.Check(ctx)
	if err != nil {
		t.Fatal(err)
	}
	if err = f.Install(ctx, o.ID, nil, simulatedStart); err != nil {
		t.Fatal(err)
	}
	if t1, err := f.Resolve(ctx); err != nil || t1.Version != Version {
		t.Fatal(err)
	}
}
