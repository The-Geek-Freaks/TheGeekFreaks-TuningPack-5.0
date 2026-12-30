package tuning

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func linuxFixture(t *testing.T) (*map[string]string, *[]string) {
	t.Helper()
	old := runLinux
	t.Cleanup(func() { runLinux = old })
	values := map[string]string{}
	calls := []string{}
	runLinux = func(ctx context.Context, exe string, args ...string) (string, error) {
		calls = append(calls, exe+" "+strings.Join(args, " "))
		if err := ctx.Err(); err != nil {
			return "", err
		}
		if exe == "dconf" && len(args) == 2 && args[0] == "read" {
			return values[args[1]], nil
		}
		if exe == "gsettings" && len(args) > 0 {
			switch args[0] {
			case "list-schemas":
				return "org.gnome.desktop.interface\norg.gnome.desktop.peripherals.touchpad", nil
			case "list-keys":
				return "enable-animations\nlocate-pointer\ntap-to-click", nil
			case "writable":
				return "true", nil
			case "range":
				return "type b", nil
			case "set":
				values["/org/gnome/desktop/interface/enable-animations"] = args[3]
				return "", nil
			case "reset":
				delete(values, "/org/gnome/desktop/interface/enable-animations")
				return "", nil
			}
		}
		return "", errors.New("unsupported fixture call")
	}
	return &values, &calls
}
func TestLinuxCatalog(t *testing.T) {
	t.Setenv("XDG_CURRENT_DESKTOP", "GNOME")
	t.Setenv("GSETTINGS_SCHEMA_DIR", "")
	t.Setenv("GSETTINGS_BACKEND", "dconf")
	values, calls := linuxFixture(t)
	settings := Linux()
	if len(*calls) != 0 {
		t.Fatal("catalog probed host")
	}
	groups := map[string]bool{}
	seen := map[string]bool{}
	var selected Setting
	for _, s := range settings {
		if !strings.HasPrefix(s.ID, "linux.") || seen[s.ID] || s.Read == nil || s.Write == nil || s.Name.DE == "" || s.Name.EN == "" || s.Detail.DE == "" || s.Detail.EN == "" {
			t.Fatalf("invalid descriptor: %+v", s)
		}
		seen[s.ID] = true
		groups[s.Group] = true
		if s.ID == "linux.motion.animations" {
			selected = s
		}
	}
	for _, g := range []string{"motion", "focus", "input", "files", "privacy", "power", "workspace"} {
		if !groups[g] {
			t.Fatal("missing group", g)
		}
	}
	ctx := context.Background()
	original, err := selected.Read(ctx)
	if err != nil || original.Present {
		t.Fatalf("absent: %+v %v", original, err)
	}
	if err = selected.Write(ctx, selected.Target); err != nil {
		t.Fatal(err)
	}
	if (*values)["/org/gnome/desktop/interface/enable-animations"] != "false" {
		t.Fatal("target not written")
	}
	if err = selected.Write(ctx, original); err != nil {
		t.Fatal(err)
	}
	after, err := selected.Read(ctx)
	if err != nil || after != original {
		t.Fatalf("absent override not restored: %+v %v", after, err)
	}
	(*values)["/org/gnome/desktop/interface/enable-animations"] = "true"
	original, err = selected.Read(ctx)
	if err != nil || !original.Present || original.Value != "true" {
		t.Fatal("explicit value not read")
	}
	if err = selected.Write(ctx, selected.Target); err != nil {
		t.Fatal(err)
	}
	if err = selected.Write(ctx, original); err != nil {
		t.Fatal(err)
	}
	if err = selected.Write(ctx, State{Value: "false; rm -rf /", Present: true}); err == nil {
		t.Fatal("unsafe value accepted")
	}
	if err = selected.Write(ctx, State{Value: "unexpected", Present: false}); err == nil {
		t.Fatal("invalid absence accepted")
	}
}
func TestLinuxTypesAndFailures(t *testing.T) {
	t.Setenv("XDG_CURRENT_DESKTOP", "GNOME")
	t.Setenv("GSETTINGS_SCHEMA_DIR", "")
	t.Setenv("GSETTINGS_BACKEND", "dconf")
	cases := []struct {
		spec, value string
		ok          bool
	}{
		{"type b", "true", true}, {"type b", "1", false}, {"enum\n  'default'\n  'prefer-dark'", "'prefer-dark'", true}, {"enum\n  'default'", "'other'", false},
		{"range i 0 30", "30", true}, {"range i 0 30", "31", false}, {"range i 0 30", "1;bad", false}, {"type s", "'anything'", false},
	}
	for _, c := range cases {
		if got := supportedLinuxValue(c.spec, c.value); got != c.ok {
			t.Fatalf("%q %q: %v", c.spec, c.value, got)
		}
	}
	_, _ = linuxFixture(t)
	s := Linux()[0]
	runLinux = func(context.Context, string, ...string) (string, error) { return "", errors.New("unavailable") }
	if _, err := s.Read(context.Background()); err == nil {
		t.Fatal("missing tool accepted")
	}
	if err := s.Write(context.Background(), s.Target); err == nil {
		t.Fatal("write after failed inspection")
	}
}
func TestLinuxPower(t *testing.T) {
	old := runLinux
	defer func() { runLinux = old }()
	state := "performance"
	calls := 0
	runLinux = func(ctx context.Context, exe string, args ...string) (string, error) {
		if exe != "powerprofilesctl" {
			return "", errors.New("unexpected command")
		}
		calls++
		if len(args) == 1 && args[0] == "get" {
			return state, nil
		}
		if len(args) == 2 && args[0] == "set" {
			state = args[1]
			return "", nil
		}
		return "", errors.New("unexpected arguments")
	}
	s := linuxPowerSetting()
	original, err := s.Read(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if err = s.Write(context.Background(), s.Target); err != nil {
		t.Fatal(err)
	}
	if err = s.Write(context.Background(), original); err != nil {
		t.Fatal(err)
	}
	n := calls
	if err = s.Write(context.Background(), State{Value: "performance;bad", Present: true}); err == nil || calls != n {
		t.Fatal("invalid profile executed")
	}
}

// Run only under a disposable D-Bus session with dedicated, empty XDG dirs.
// This integration test intentionally changes and restores one user setting.
func TestLinuxSession(t *testing.T) {
	if os.Getenv("TGF_TEST_DESKTOP") != "1" {
		t.Skip("requires an explicitly isolated desktop session")
	}
	if os.Getenv("GSETTINGS_BACKEND") != "dconf" || os.Getenv("DBUS_SESSION_BUS_ADDRESS") == "" {
		t.Fatal("isolated D-Bus and GSETTINGS_BACKEND=dconf required")
	}
	config := os.Getenv("XDG_CONFIG_HOME")
	cache := os.Getenv("XDG_CACHE_HOME")
	runtime := os.Getenv("XDG_RUNTIME_DIR")
	root := os.Getenv("TGF_TEST_ROOT")
	if !filepath.IsAbs(root) || filepath.Clean(root) != root || config != filepath.Join(root, "config") || cache != filepath.Join(root, "cache") || runtime != filepath.Join(root, "runtime") {
		t.Fatal("XDG directories must be dedicated children of the disposable TGF_TEST_ROOT")
	}
	for _, p := range []string{root, config, cache, runtime} {
		info, err := os.Lstat(p)
		if err != nil || !info.IsDir() || info.Mode()&os.ModeSymlink != 0 {
			t.Fatalf("invalid or linked test directory: %s", p)
		}
	}
	// The isolated D-Bus session may already have created its runtime socket.
	for _, p := range []string{config, cache} {
		entries, err := os.ReadDir(p)
		if err != nil || len(entries) != 0 {
			t.Fatalf("configuration and cache directories must be empty: %s", p)
		}
	}
	var s Setting
	for _, v := range Linux() {
		if v.ID == "linux.motion.animations" {
			s = v
			break
		}
	}
	ctx := context.Background()
	original, err := s.Read(ctx)
	if err != nil {
		t.Fatal(err)
	}
	restore := func() {
		if err := s.Write(ctx, original); err != nil {
			t.Errorf("restore failed: %v", err)
		}
	}
	restored := false
	defer func() {
		if !restored {
			restore()
		}
	}()
	target := s.Target
	if original.Present && original.Value == "false" {
		target.Value = "true"
	}
	if err := s.Write(ctx, target); err != nil {
		t.Fatal(err)
	}
	actual, err := s.Read(ctx)
	if err != nil || actual != target {
		t.Fatalf("write not verified: %+v %v", actual, err)
	}
	restore()
	restored = true
	after, err := s.Read(ctx)
	if err != nil || after != original {
		t.Fatalf("restoration not verified: %+v %v", after, err)
	}
}

func TestLinuxUnsupportedBackend(t *testing.T) {
	t.Setenv("XDG_CURRENT_DESKTOP", "GNOME")
	t.Setenv("GSETTINGS_SCHEMA_DIR", "")
	t.Setenv("GSETTINGS_BACKEND", "memory")
	_, calls := linuxFixture(t)
	if _, err := Linux()[0].Read(context.Background()); err == nil {
		t.Fatal("unsupported backend accepted")
	}
	if len(*calls) != 0 {
		t.Fatal("unsupported backend launched command")
	}
}

func TestLinuxKnownNonGNOMESession(t *testing.T) {
	t.Setenv("XDG_CURRENT_DESKTOP", "KDE")
	t.Setenv("GSETTINGS_BACKEND", "dconf")
	_, calls := linuxFixture(t)
	if _, err := Linux()[0].Read(context.Background()); err == nil {
		t.Fatal("GNOME setting accepted on KDE")
	}
	if len(*calls) != 0 {
		t.Fatal("wrong desktop launched command")
	}
}

func TestLinuxCustomSchemaRejected(t *testing.T) {
	t.Setenv("XDG_CURRENT_DESKTOP", "GNOME")
	t.Setenv("GSETTINGS_SCHEMA_DIR", "/custom")
	_, calls := linuxFixture(t)
	if _, err := Linux()[0].Read(context.Background()); err == nil {
		t.Fatal("custom schema path accepted")
	}
	if len(*calls) != 0 {
		t.Fatal("custom schema launched command")
	}
}
func TestLinuxAdditionalChoices(t *testing.T) {
	t.Setenv("XDG_CURRENT_DESKTOP", "GNOME")
	t.Setenv("GSETTINGS_SCHEMA_DIR", "")
	t.Setenv("GSETTINGS_BACKEND", "dconf")
	cases := []struct{ id, schema, key, path, target string }{
		{"linux.files.location-entry", "org.gnome.nautilus.preferences", "always-use-location-entry", "/org/gnome/nautilus/preferences/always-use-location-entry", "true"},
		{"linux.files.create-link", "org.gnome.nautilus.preferences", "show-create-link", "/org/gnome/nautilus/preferences/show-create-link", "true"},
		{"linux.files.mouse-buttons", "org.gnome.nautilus.preferences", "mouse-use-extra-buttons", "/org/gnome/nautilus/preferences/mouse-use-extra-buttons", "true"},
		{"linux.files.detailed-time", "org.gnome.nautilus.preferences", "date-time-format", "/org/gnome/nautilus/preferences/date-time-format", "'detailed'"},
		{"linux.files.list-view", "org.gnome.nautilus.preferences", "default-folder-viewer", "/org/gnome/nautilus/preferences/default-folder-viewer", "'list-view'"},
		{"linux.files.no-content-search", "org.gnome.nautilus.preferences", "fts-enabled", "/org/gnome/nautilus/preferences/fts-enabled", "false"},
		{"linux.files.no-drag-open", "org.gnome.nautilus.preferences", "open-folder-on-dnd-hover", "/org/gnome/nautilus/preferences/open-folder-on-dnd-hover", "false"},
		{"linux.focus.clock-seconds", "org.gnome.desktop.interface", "clock-show-seconds", "/org/gnome/desktop/interface/clock-show-seconds", "true"},
		{"linux.focus.clock-date", "org.gnome.desktop.interface", "clock-show-date", "/org/gnome/desktop/interface/clock-show-date", "true"},
		{"linux.focus.clock-24h", "org.gnome.desktop.interface", "clock-format", "/org/gnome/desktop/interface/clock-format", "'24h'"},
		{"linux.power.battery-percent", "org.gnome.desktop.interface", "show-battery-percentage", "/org/gnome/desktop/interface/show-battery-percentage", "true"},
		{"linux.workspace.hot-corners-off", "org.gnome.desktop.interface", "enable-hot-corners", "/org/gnome/desktop/interface/enable-hot-corners", "false"},
		{"linux.input.cursor-no-blink", "org.gnome.desktop.interface", "cursor-blink", "/org/gnome/desktop/interface/cursor-blink", "false"},
		{"linux.input.middle-paste-off", "org.gnome.desktop.interface", "gtk-enable-primary-paste", "/org/gnome/desktop/interface/gtk-enable-primary-paste", "false"},
		{"linux.focus.dark-style", "org.gnome.desktop.interface", "color-scheme", "/org/gnome/desktop/interface/color-scheme", "'prefer-dark'"},
		{"linux.input.touchpad-typing", "org.gnome.desktop.peripherals.touchpad", "disable-while-typing", "/org/gnome/desktop/peripherals/touchpad/disable-while-typing", "true"},
		{"linux.input.touchpad-two-finger", "org.gnome.desktop.peripherals.touchpad", "two-finger-scrolling-enabled", "/org/gnome/desktop/peripherals/touchpad/two-finger-scrolling-enabled", "true"},
		{"linux.input.touchpad-edge", "org.gnome.desktop.peripherals.touchpad", "edge-scrolling-enabled", "/org/gnome/desktop/peripherals/touchpad/edge-scrolling-enabled", "true"},
		{"linux.input.mouse-middle", "org.gnome.desktop.peripherals.mouse", "middle-click-emulation", "/org/gnome/desktop/peripherals/mouse/middle-click-emulation", "true"},
		{"linux.input.remember-numlock", "org.gnome.desktop.peripherals.keyboard", "remember-numlock-state", "/org/gnome/desktop/peripherals/keyboard/remember-numlock-state", "true"},
	}
	old := runLinux
	defer func() { runLinux = old }()
	for _, tc := range cases {
		var current string
		runLinux = func(ctx context.Context, exe string, args ...string) (string, error) {
			if exe == "dconf" {
				if len(args) != 2 || args[1] != tc.path {
					t.Fatalf("wrong dconf path %v", args)
				}
				return current, nil
			}
			if exe != "gsettings" {
				t.Fatalf("unexpected command %s", exe)
			}
			switch args[0] {
			case "list-schemas":
				return tc.schema, nil
			case "list-keys":
				if args[1] != tc.schema {
					t.Fatal(args)
				}
				return tc.key, nil
			case "writable":
				return "true", nil
			case "range":
				if strings.HasPrefix(tc.target, "'") {
					return "enum\n  " + tc.target, nil
				}
				return "type b", nil
			case "set":
				if args[1] != tc.schema || args[2] != tc.key {
					t.Fatal(args)
				}
				current = args[3]
				return "", nil
			case "reset":
				current = ""
				return "", nil
			}
			t.Fatal(args)
			return "", nil
		}
		var item Setting
		for _, s := range Linux() {
			if s.ID == tc.id {
				item = s
			}
		}
		if item.Read == nil || item.Target.Value != tc.target {
			t.Fatal(tc.id)
		}
		initial, err := item.Read(context.Background())
		if err != nil || initial.Present {
			t.Fatalf("%s absent: %v", tc.id, err)
		}
		if err = item.Write(context.Background(), item.Target); err != nil {
			t.Fatalf("%s apply: %v", tc.id, err)
		}
		if err = item.Write(context.Background(), initial); err != nil {
			t.Fatalf("%s undo: %v", tc.id, err)
		}
	}
}
