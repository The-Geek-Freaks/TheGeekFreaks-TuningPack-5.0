package community

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

type transportFunc func(*http.Request) (*http.Response, error)

func (f transportFunc) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }
func TestValidation(t *testing.T) {
	s := Submission{Kind: "lnx_profile", Alias: "Test", ProfileName: "Example", ProfileShared: true, TweakIDs: []string{"linux.ok"}, Runs: 1}
	if validate(s) != nil {
		t.Fatal("valid profile")
	}
	s.TweakIDs = append(s.TweakIDs, "linux.ok")
	if validate(s) == nil {
		t.Fatal("duplicate accepted")
	}
	s = Submission{Kind: "mac_dns", Alias: "Test", Score: 42, Runs: 3, Provider: "Cloudflare"}
	if validate(s) != nil {
		t.Fatal("valid DNS")
	}
	s.Provider = "dns.example"
	if validate(s) == nil {
		t.Fatal("URL-like provider accepted")
	}
}
func TestServerContract(t *testing.T) {
	good := []Submission{
		{Kind: "lnx_cpu", Alias: "Test User", Score: 10000000, Runs: 1000},
		{Kind: "mac_profile", Alias: "Test", ProfileName: "My setup", ProfileShared: true, TweakIDs: []string{"mac.dock-size"}, Runs: 1},
		{Kind: "lnx_profile", Alias: "Test", ProfileName: "My setup", ProfileShared: true, TweakIDs: []string{"linux.cpu-governor", "kde.animations"}, Runs: 1},
		{Kind: "lnx_dns", Alias: "Test", Score: 60000, Runs: 1, Provider: "Quad9 unfiltered"},
	}
	for _, x := range good {
		if e := validate(x); e != nil {
			t.Fatalf("valid %#v: %v", x, e)
		}
	}
	bad := []Submission{
		{Kind: "linux_cpu", Alias: "Test", Score: 1, Runs: 1}, {Kind: "lnx_cpu", Alias: " Test", Score: 1, Runs: 1},
		{Kind: "lnx_cpu", Alias: "--", Score: 1, Runs: 1}, {Kind: "lnx_cpu", Alias: "Test", Score: 0, Runs: 1},
		{Kind: "lnx_memory", Alias: "Test", Score: 10000001, Runs: 1}, {Kind: "lnx_dns", Alias: "Test", Score: 1, Runs: 1},
		{Kind: "lnx_dns", Alias: "Test", Score: 1, Runs: 1, Provider: "Other"},
		{Kind: "mac_profile", Alias: "Test", ProfileName: " Test", ProfileShared: true, TweakIDs: []string{"mac.x"}, Runs: 1},
		{Kind: "mac_profile", Alias: "Test", ProfileName: "Test", ProfileShared: true, TweakIDs: []string{"linux.x"}, Runs: 1},
		{Kind: "lnx_profile", Alias: "Test", ProfileName: "Test", ProfileShared: true, TweakIDs: []string{"TGF-OK"}, Runs: 1},
	}
	for _, x := range bad {
		if validate(x) == nil {
			t.Fatalf("accepted %#v", x)
		}
	}
}
func TestReceiptSymlink(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("Unix mode semantics required")
	}
	dir := t.TempDir()
	p, e := receiptDir(dir)
	if e != nil {
		t.Fatal(e)
	}
	target := filepath.Join(dir, "other")
	if e = os.WriteFile(target, []byte("x"), 0600); e != nil {
		t.Fatal(e)
	}
	id := strings.Repeat("a", 32)
	if e = os.Symlink(target, filepath.Join(p, id+".json")); e != nil {
		t.Fatal(e)
	}
	if _, e = readReceipt(p, id); e == nil {
		t.Fatal("symlink receipt accepted")
	}
}
func TestBoardMock(t *testing.T) {
	old := client
	defer func() { client = old }()
	client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		if r.URL.Host != "thegeekfreaks.de" {
			t.Fatal(r.URL)
		}
		body := `{"ok":true,"rows":[{"id":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","kind":"lnx_cpu","alias":"Test","date":"2026-01-01T00:00:00Z","rank":1,"score":50,"profileName":"","profileShared":false,"tweakIds":[],"cpuClass":"","gpuClass":"","windowsBuild":"","runs":3,"provider":""}]}`
		return &http.Response{StatusCode: 200, Body: io.NopCloser(strings.NewReader(body)), Header: make(http.Header)}, nil
	})}
	rows, e := Boards(context.Background(), "lnx_cpu", "week")
	if e != nil || len(rows) != 1 {
		t.Fatal(rows, e)
	}
}
func TestReceiptFlow(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("Unix mode semantics required")
	}
	old := client
	defer func() { client = old }()
	dir := t.TempDir()
	calls := 0
	client = &http.Client{Transport: transportFunc(func(r *http.Request) (*http.Response, error) {
		calls++
		if strings.HasSuffix(r.URL.Path, "/share") {
			var d struct {
				Hash     string   `json:"deleteHash"`
				TweakIDs []string `json:"tweakIds"`
			}
			if json.NewDecoder(r.Body).Decode(&d) != nil || len(d.Hash) != 64 || d.TweakIDs == nil {
				t.Fatal("bad hash")
			}
			return nil, io.ErrUnexpectedEOF
		}
		return &http.Response{StatusCode: 200, Body: io.NopCloser(strings.NewReader(`{"ok":true}`)), Header: make(http.Header)}, nil
	})}
	id, e := Share(context.Background(), dir, Submission{Kind: "lnx_cpu", Alias: "Test", Score: 50, Runs: 1})
	if e == nil || !idPattern.MatchString(id) || calls != 1 {
		t.Fatal(id, e, calls)
	}
	mine, e := Mine(dir)
	if e != nil || len(mine) != 1 || mine[0].ID != id {
		t.Fatal(mine, e)
	}
	if e = Remove(context.Background(), dir, id); e != nil {
		t.Fatal(e)
	}
	mine, e = Mine(dir)
	if e != nil || len(mine) != 0 {
		t.Fatal(mine, e)
	}
}
