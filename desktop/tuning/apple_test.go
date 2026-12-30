package tuning

import (
	"context"
	"errors"
	"fmt"
	"os"
	"runtime"
	"strings"
	"testing"
)

func TestMacPreferencesMock(t *testing.T) {
	old := macCommand
	defer func() { macCommand = old }()
	var calls []string
	macCommand = func(_ context.Context, _ []byte, name string, args ...string) ([]byte, error) {
		calls = append(calls, name+" "+strings.Join(args, " "))
		switch {
		case args[0] == "domains":
			return []byte("com.apple.finder, com.apple.dock"), nil
		case args[0] == "export":
			return []byte(`<?xml version="1.0"?><plist version="1.0"><dict><key>nested</key><array><dict><key>ShowStatusBar</key><false/><key>bookmark</key><data>AAEC</data></dict></array><key>timestamp</key><date>2025-01-01T00:00:00Z</date><key>ShowStatusBar</key><true/><key>bad</key><integer>5</integer></dict></plist>`), nil
		case args[0] == "write", args[0] == "delete":
			return nil, nil
		}
		return nil, errors.New("unexpected")
	}
	p := macPref{domain: "com.apple.finder", key: "ShowStatusBar", kind: "bool"}
	state, err := macRead(context.Background(), p)
	if err != nil || !state.Present || state.Value != "true" {
		t.Fatalf("read %+v %v", state, err)
	}
	p.key = "missing"
	state, err = macRead(context.Background(), p)
	if err != nil || state.Present {
		t.Fatalf("missing %+v %v", state, err)
	}
	// NSGlobalDomain must be exported even when it is absent from the domain list.
	p.domain = "NSGlobalDomain"
	p.key = "ShowStatusBar"
	state, err = macRead(context.Background(), p)
	if err != nil || !state.Present || state.Value != "true" {
		t.Fatalf("global preference lost: %+v %v", state, err)
	}
	p.domain = "com.example.missing"
	if v, err := macRead(context.Background(), p); err != nil || v.Present {
		t.Fatal("first-use domain not recognized", err)
	}
	p.domain = "com.apple.finder"
	p.key = "bad"
	if _, err = macRead(context.Background(), p); err == nil {
		t.Fatal("wrong type accepted")
	}
	p.key = "ShowStatusBar"
	before := len(calls)
	if err = macWrite(context.Background(), p, State{Present: true, Value: "true -x"}); err == nil || len(calls) != before {
		t.Fatal("invalid bool accepted")
	}
	if err = macWrite(context.Background(), p, State{Present: false}); err != nil || !strings.Contains(calls[len(calls)-1], "delete com.apple.finder ShowStatusBar") {
		t.Fatal("missing state not restored", err)
	}
	macCommand = func(_ context.Context, _ []byte, _ string, _ ...string) ([]byte, error) { return nil, nil }
	if _, err = macRead(context.Background(), p); err == nil {
		t.Fatal("empty domain response misread as missing preference")
	}
	macCommand = func(_ context.Context, _ []byte, _ string, _ ...string) ([]byte, error) {
		return nil, errors.New("permission denied")
	}
	if _, err = macRead(context.Background(), p); err == nil {
		t.Fatal("failure treated as absence")
	}
	if err = macWrite(context.Background(), p, State{Present: false}); err == nil {
		t.Fatal("failed read allowed delete")
	}
}
func TestMacInventory(t *testing.T) {
	seen := map[string]bool{}
	groups := map[string]bool{"motion": true, "focus": true, "input": true, "files": true, "privacy": true, "power": true, "workspace": true}
	for _, s := range Mac() {
		if !strings.HasPrefix(s.ID, "mac.") || seen[s.ID] || !groups[s.Group] || s.Name.DE == "" || s.Name.EN == "" || s.Detail.DE == "" || s.Detail.EN == "" || s.Read == nil || s.Write == nil || !s.Target.Present {
			t.Fatalf("bad setting %+v", s)
		}
		seen[s.ID] = true
	}
	if len(seen) < 10 {
		t.Fatal("incomplete inventory")
	}
}

// Runs only in an explicitly opted-in, isolated GitHub macOS runner.
func TestMacSession(t *testing.T) {
	if runtime.GOOS != "darwin" || os.Getenv("TGF_TEST_DESKTOP") != "1" || os.Getenv("GITHUB_ACTIONS") != "true" || os.Getenv("RUNNER_ENVIRONMENT") != "github-hosted" {
		t.Skip("requires opted-in GitHub macOS runner")
	}
	var s Setting
	for _, v := range Mac() {
		if v.ID == "mac.finder.statusbar" {
			s = v
			break
		}
	}
	ctx := context.Background()
	original, err := s.Read(ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer func() {
		if err := s.Write(ctx, original); err != nil {
			t.Errorf("restore: %v", err)
			return
		}
		restored, err := s.Read(ctx)
		if err != nil || restored != original {
			t.Errorf("restore verification: %+v %v; wanted %+v", restored, err, original)
		}
	}()
	target := State{Present: true, Value: "true"}
	if original.Present && original.Value == "true" {
		target.Value = "false"
	}
	if err = s.Write(ctx, target); err != nil {
		t.Fatal(err)
	}
	got, err := s.Read(ctx)
	if err != nil || got != target {
		t.Fatal(fmt.Sprintf("write verification: %+v %v", got, err))
	}
}
