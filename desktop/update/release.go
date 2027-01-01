// Package update implements the release and install protocol shared by the
// desktop builds and the Windows launcher's private helper.
package update

import (
	"bytes"
	"crypto/ed25519"
	_ "embed"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"regexp"
	"strconv"
	"strings"
	"unicode"
)

const (
	Version    = "5.0.2"
	Repository = "The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0"
	latest     = "https://api.github.com/repos/" + Repository + "/releases/latest"
	prefix     = "<!-- tgf-update-v1:"
	suffix     = " -->"
	maxPackage = 128 << 20
	maxNote    = 16 << 10
	domain     = "de.thegeekfreaks.tgf5.release-v1\n"
)

//go:embed release.pub
var keyText string

var (
	versionPattern = regexp.MustCompile(`^(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})$`)
	commitPattern  = regexp.MustCompile(`^[0-9a-f]{40}$`)
	hashPattern    = regexp.MustCompile(`^[0-9a-f]{64}$`)
	ErrProof       = errors.New("unverified release")
	ErrPackage     = errors.New("invalid package")
	ErrNetwork     = errors.New("release request failed")
	ErrChanged     = errors.New("release changed")
	ErrStart       = errors.New("new version did not start")
	ErrBusy        = errors.New("update in progress")
	ErrStorage     = errors.New("update folder unavailable")
)

type Asset struct {
	Name   string `json:"name"`
	Size   int64  `json:"size"`
	Digest string `json:"digest"`
}
type Manifest struct {
	Repo    string  `json:"repository"`
	Version string  `json:"version"`
	Commit  string  `json:"commit"`
	DE      string  `json:"de"`
	EN      string  `json:"en"`
	Assets  []Asset `json:"assets"`
}

func Compare(a, b string) (int, error) {
	// Only the very first release used a two-component tag.
	if a == "5.0" {
		a = "5.0.0"
	}
	if b == "5.0" {
		b = "5.0.0"
	}
	if !versionPattern.MatchString(a) || !versionPattern.MatchString(b) {
		return 0, ErrProof
	}
	lhs, rhs := strings.Split(a, "."), strings.Split(b, ".")
	for i, x := range lhs {
		n, _ := strconv.Atoi(x)
		m, _ := strconv.Atoi(rhs[i])
		if n < m {
			return -1, nil
		}
		if n > m {
			return 1, nil
		}
	}
	return 0, nil
}

func Names(version string) []string {
	base := "TGF-Tuning-Pack-" + version
	return []string{base + ".zip", base + ".exe", base + "-Linux-amd64.tar.gz", base + "-Linux-arm64.tar.gz", base + "-macOS-amd64.zip", base + "-macOS-arm64.zip"}
}
func packageName(version, platform, arch string) (string, error) {
	n := Names(version)
	switch platform + "/" + arch {
	case "windows/amd64":
		return n[0], nil // Portable and unpacked launchers use the same complete payload.
	case "linux/amd64":
		return n[2], nil
	case "linux/arm64":
		return n[3], nil
	case "darwin/amd64":
		return n[4], nil
	case "darwin/arm64":
		return n[5], nil
	}
	return "", ErrPackage
}
func (m Manifest) validate() error {
	if m.Repo != Repository || !commitPattern.MatchString(m.Commit) || !versionPattern.MatchString(m.Version) {
		return ErrProof
	}
	for _, s := range []string{m.DE, m.EN} {
		if strings.TrimSpace(s) == "" || len(s) > 1500 || strings.IndexFunc(s, func(r rune) bool { return r != '\n' && (unicode.IsControl(r) || unicode.In(r, unicode.Cf)) }) >= 0 {
			return ErrProof
		}
	}
	expected := make(map[string]bool)
	for _, n := range Names(m.Version) {
		expected[n] = true
	}
	for _, a := range m.Assets {
		if !expected[a.Name] || a.Size <= 0 || a.Size > maxPackage || !strings.HasPrefix(a.Digest, "sha256:") || !hashPattern.MatchString(a.Digest[7:]) {
			return ErrProof
		}
		delete(expected, a.Name)
	}
	if len(expected) != 0 {
		return ErrProof
	}
	return nil
}

func pinnedKey() ed25519.PublicKey {
	p, err := hex.DecodeString(strings.TrimSpace(keyText))
	if err != nil || len(p) != ed25519.PublicKeySize {
		return nil
	}
	return p
}

// Sign is used by the maintainer's offline release tool. The seed never enters the client.
func Sign(m Manifest, key ed25519.PrivateKey) (string, error) {
	if len(key) != ed25519.PrivateKeySize || m.validate() != nil {
		return "", ErrProof
	}
	payload, err := json.Marshal(m)
	if err != nil {
		return "", err
	}
	sig := ed25519.Sign(key, append([]byte(domain), payload...))
	enc := base64.RawStdEncoding
	proof := prefix + enc.EncodeToString(payload) + "." + enc.EncodeToString(sig) + suffix
	if len(proof) > maxNote {
		return "", ErrProof
	}
	return proof, nil
}

func verify(note string, key ed25519.PublicKey) (Manifest, error) {
	var empty Manifest
	if len(note) > maxNote || len(key) != ed25519.PublicKeySize || !strings.HasPrefix(note, prefix) || !strings.HasSuffix(note, suffix) {
		return empty, ErrProof
	}
	l, r, ok := strings.Cut(note[len(prefix):len(note)-len(suffix)], ".")
	enc := base64.RawStdEncoding.Strict()
	payload, err := enc.DecodeString(l)
	sig, serr := enc.DecodeString(r)
	if !ok || err != nil || serr != nil || !ed25519.Verify(key, append([]byte(domain), payload...), sig) {
		return empty, ErrProof
	}
	var m Manifest
	dec := json.NewDecoder(bytes.NewReader(payload))
	dec.DisallowUnknownFields()
	if dec.Decode(&m) != nil || dec.Decode(&struct{}{}) != io.EOF || m.validate() != nil {
		return empty, ErrProof
	}
	return m, nil
}
func Verify(note string) (Manifest, error) { return verify(note, pinnedKey()) }

type release struct {
	Tag    string `json:"tag_name"`
	Body   string `json:"body"`
	Draft  bool   `json:"draft"`
	Pre    bool   `json:"prerelease"`
	Assets []struct {
		Asset
		URL   string `json:"browser_download_url"`
		State string `json:"state"`
	} `json:"assets"`
}

func downloadURL(version, name string) string {
	return fmt.Sprintf("https://github.com/%s/releases/download/v%s/%s", Repository, version, name)
}

func (r release) authenticated(key ed25519.PublicKey) (Manifest, string, error) {
	var none Manifest
	if r.Draft || r.Pre || strings.Count(r.Body, prefix) != 1 {
		return none, "", ErrProof
	}
	pos := strings.Index(r.Body, prefix)
	end := strings.Index(r.Body[pos:], suffix)
	if end < 0 {
		return none, "", ErrProof
	}
	note := r.Body[pos : pos+end+len(suffix)]
	m, err := verify(note, key)
	if err != nil || r.Tag != "v"+m.Version || len(r.Assets) != len(m.Assets) {
		return none, "", ErrProof
	}
	expected := make(map[string]Asset)
	for _, a := range m.Assets {
		expected[a.Name] = a
	}
	for _, a := range r.Assets {
		if want, ok := expected[a.Name]; !ok || a.Asset != want || a.State != "uploaded" || a.URL != downloadURL(m.Version, a.Name) {
			return none, "", ErrProof
		}
		delete(expected, a.Name)
	}
	return m, note, nil
}
