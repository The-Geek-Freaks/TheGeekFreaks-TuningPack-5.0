package tuning

import (
	"context"
	"errors"
	"fmt"
	"os"
	"regexp"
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
			return []byte("com.apple.finder, com.apple.dock, com.apple.screencapture, com.apple.TextEdit, com.apple.ActivityMonitor"), nil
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
		if !regexp.MustCompile(`^mac\.[a-z0-9.-]+$`).MatchString(s.ID) || seen[s.ID] || !groups[s.Group] || s.Name.DE == "" || s.Name.EN == "" || s.Detail.DE == "" || s.Detail.EN == "" || s.Read == nil || s.Write == nil || !s.Target.Present {
			t.Fatalf("bad setting %+v", s)
		}
		seen[s.ID] = true
	}
	if len(seen) < 43 {
		t.Fatal("incomplete inventory")
	}
}

func TestMacNewPreferences(t *testing.T) {
	expected := map[string][3]string{
		"mac.screenshot.date":              {"com.apple.screencapture", "include-date", "-bool"},
		"mac.finder.desktop-folders-first": {"com.apple.finder", "_FXSortFoldersFirstOnDesktop", "-bool"},
		"mac.finder.column-autosize":       {"com.apple.finder", "_FXEnableColumnAutoSizing", "-bool"},
		"mac.textedit.plain-text":          {"com.apple.TextEdit", "RichText", "-bool"},
		"mac.textedit.straight-quotes":     {"com.apple.TextEdit", "SmartQuotes", "-bool"},
		"mac.activity.refresh-two-seconds": {"com.apple.ActivityMonitor", "UpdatePeriod", "-int"},
		"mac.spaces.group-apps":            {"com.apple.dock", "expose-group-apps", "-bool"},
		"mac.spaces.keep-order":            {"com.apple.dock", "mru-spaces", "-bool"},
		"mac.dock.scroll-open":             {"com.apple.dock", "scroll-to-open", "-bool"},
		"mac.dock.small-icons":             {"com.apple.dock", "tilesize", "-int"},
		"mac.workspace.keep-windows":       {"NSGlobalDomain", "NSQuitAlwaysKeepsWindows", "-bool"},
		"mac.finder.hard-drives":           {"com.apple.finder", "ShowHardDrivesOnDesktop", "-bool"},
		"mac.finder.external-drives":       {"com.apple.finder", "ShowExternalHardDrivesOnDesktop", "-bool"},
		"mac.finder.removable-media":       {"com.apple.finder", "ShowRemovableMediaOnDesktop", "-bool"},
		"mac.finder.mounted-servers":       {"com.apple.finder", "ShowMountedServersOnDesktop", "-bool"},
		"mac.finder.search-current":        {"com.apple.finder", "FXDefaultSearchScope", "-string"},
		"mac.finder.folders-first":         {"com.apple.finder", "_FXSortFoldersFirst", "-bool"},
		"mac.finder.title-path":            {"com.apple.finder", "_FXShowPosixPathInTitle", "-bool"},
		"mac.finder.trash-warning":         {"com.apple.finder", "WarnOnEmptyTrash", "-bool"},
		"mac.finder.list-view":             {"com.apple.finder", "FXPreferredViewStyle", "-string"},
		"mac.finder.recent-tags":           {"com.apple.finder", "ShowRecentTags", "-bool"},
		"mac.dock.left":                    {"com.apple.dock", "orientation", "-string"},
		"mac.dock.minimize-app":            {"com.apple.dock", "minimize-to-application", "-bool"},
		"mac.dock.indicators":              {"com.apple.dock", "show-process-indicators", "-bool"},
		"mac.dock.scale-effect":            {"com.apple.dock", "mineffect", "-string"},
		"mac.input.key-repeat":             {"NSGlobalDomain", "ApplePressAndHoldEnabled", "-bool"},
		"mac.input.no-autocorrect":         {"NSGlobalDomain", "NSAutomaticSpellingCorrectionEnabled", "-bool"},
		"mac.input.no-auto-capital":        {"NSGlobalDomain", "NSAutomaticCapitalizationEnabled", "-bool"},
		"mac.input.no-double-space-period": {"NSGlobalDomain", "NSAutomaticPeriodSubstitutionEnabled", "-bool"},
	}
	old := macCommand
	defer func() { macCommand = old }()
	for _, s := range Mac() {
		want, ok := expected[s.ID]
		if !ok {
			continue
		}
		delete(expected, s.ID)
		var write []string
		macCommand = func(_ context.Context, _ []byte, name string, args ...string) ([]byte, error) {
			if name != "/usr/bin/defaults" {
				return nil, errors.New("unexpected executable")
			}
			switch args[0] {
			case "domains":
				return []byte("com.apple.finder, com.apple.dock, com.apple.screencapture, com.apple.TextEdit, com.apple.ActivityMonitor"), nil
			case "export":
				if args[1] != want[0] {
					return nil, errors.New("wrong domain")
				}
				return []byte("<plist><dict/></plist>"), nil
			case "write":
				write = append([]string(nil), args...)
				return nil, nil
			}
			return nil, errors.New("unexpected operation")
		}
		before, err := s.Read(context.Background())
		if err != nil || before.Present {
			t.Fatalf("%s absent: %+v %v", s.ID, before, err)
		}
		if err = s.Write(context.Background(), s.Target); err != nil {
			t.Fatalf("%s: %v", s.ID, err)
		}
		if len(write) != 5 || write[1] != want[0] || write[2] != want[1] || write[3] != want[2] || write[4] != s.Target.Value {
			t.Fatalf("%s writes %v", s.ID, write)
		}
	}
	if len(expected) != 0 {
		t.Fatalf("missing settings: %v", expected)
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
