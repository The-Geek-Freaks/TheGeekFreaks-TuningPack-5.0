package tuning

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
)

func TestPlasmaMocks(t *testing.T) {
	oldRun, oldFind, oldDir := runPlasma, findPlasma, plasmaConfigDir
	defer func() { runPlasma, findPlasma, plasmaConfigDir = oldRun, oldFind, oldDir }()
	dir := t.TempDir()
	plasmaConfigDir = func() (string, error) { return dir, nil }
	findPlasma = func(name string) (string, error) { return name, nil }
	path := filepath.Join(dir, "dolphinrc")
	present := false
	value := ""
	calls := 0
	runPlasma = func(_ context.Context, cmd string, args ...string) ([]byte, error) {
		calls++
		if !strings.Contains(strings.Join(args, "|"), "--file|"+path+"|--group|General|--key|ShowFullPath") {
			t.Fatal(args)
		}
		if cmd == "kreadconfig6" {
			if !present {
				return []byte(plasmaMissing + "\n"), nil
			}
			return []byte(value + "\n"), nil
		}
		if cmd != "kwriteconfig6" {
			t.Fatal(cmd)
		}
		if args[len(args)-1] == "--delete" {
			present = false
			value = ""
			return nil, os.WriteFile(path, []byte("[General]\n"), 0600)
		}
		present = true
		value = args[len(args)-1]
		return nil, os.WriteFile(path, []byte("[General]\nShowFullPath="+value+"\n"), 0600)
	}
	s := Plasma()[0]
	ctx := context.Background()
	old, err := s.Read(ctx)
	if err != nil || old.Present {
		t.Fatalf("missing: %+v %v", old, err)
	}
	if err = s.Write(ctx, s.Target); err != nil {
		t.Fatal(err)
	}
	got, err := s.Read(ctx)
	if err != nil || !got.Present || got.Value != "true" {
		t.Fatalf("read: %+v %v", got, err)
	}
	if err = s.Write(ctx, old); err != nil {
		t.Fatal(err)
	}
	got, err = s.Read(ctx)
	if err != nil || got.Present {
		t.Fatalf("delete undo: %+v %v", got, err)
	}
	previous := calls
	if err = s.Write(ctx, State{Present: true, Value: "; rm"}); err == nil || calls != previous {
		t.Fatal("invalid value accepted")
	}
	findPlasma = func(string) (string, error) { return "", errors.New("missing") }
	if _, err = s.Read(ctx); err == nil {
		t.Fatal("missing tool accepted")
	}
}
func TestPlasmaLocal(t *testing.T) {
	f := filepath.Join(t.TempDir(), "dolphinrc")
	if _, ok, err := plasmaLocal(f, "ShowFullPath"); ok || err != nil {
		t.Fatalf("absent: %v", err)
	}
	if err := os.WriteFile(f, []byte("[General]\nShowFullPath[$i]=true\n"), 0600); err != nil {
		t.Fatal(err)
	}
	if _, _, err := plasmaLocal(f, "ShowFullPath"); err == nil {
		t.Fatal("decorated key accepted")
	}
	if err := os.WriteFile(f, []byte("[General]\nShowFullPath=true\nShowFullPath=false\n"), 0600); err != nil {
		t.Fatal(err)
	}
	if _, _, err := plasmaLocal(f, "ShowFullPath"); err == nil {
		t.Fatal("duplicate accepted")
	}
}
func TestPlasmaSession(t *testing.T) {
	if os.Getenv("TGF_TEST_DESKTOP") != "1" {
		t.Skip("explicit isolated desktop test only")
	}
	if runtime.GOOS != "linux" {
		t.Skip("Linux only")
	}
	dir := t.TempDir()
	t.Setenv("XDG_CONFIG_HOME", dir)
	s := Plasma()[0]
	ctx := context.Background()
	old, err := s.Read(ctx)
	if err != nil || old.Present {
		t.Fatalf("initial: %+v %v", old, err)
	}
	if err = s.Write(ctx, s.Target); err != nil {
		t.Fatal(err)
	}
	state, err := s.Read(ctx)
	if err != nil || !state.Present || !samePlasmaBool(state.Value, "true") {
		t.Fatalf("applied: %+v %v", state, err)
	}
	if err = s.Write(ctx, old); err != nil {
		t.Fatal(err)
	}
	state, err = s.Read(ctx)
	if err != nil || state.Present {
		t.Fatalf("undo: %+v %v", state, err)
	}
}
func TestPlasmaAdditionalCatalog(t *testing.T) {
	want := map[string]bool{"kde.dolphin.new-tab-next": false, "kde.dolphin.external-tab": false, "kde.dolphin.zoom-slider": false, "kde.dolphin.selection-toggle": false, "kde.dolphin.auto-expand": false, "kde.dolphin.close-confirm": false, "kde.dolphin.split-view": false}
	for _, s := range Plasma() {
		if _, ok := want[s.ID]; ok {
			if s.Name.DE == "" || s.Name.EN == "" || s.Detail.DE == "" || s.Detail.EN == "" || s.Target.Value != "true" || !s.Target.Present {
				t.Fatal(s.ID)
			}
			want[s.ID] = true
		}
	}
	for id, found := range want {
		if !found {
			t.Fatal("missing", id)
		}
	}
}
func TestPlasmaAdditionalWrites(t *testing.T) {
	oldRun, oldFind, oldDir := runPlasma, findPlasma, plasmaConfigDir
	defer func() { runPlasma, findPlasma, plasmaConfigDir = oldRun, oldFind, oldDir }()
	dir := t.TempDir()
	plasmaConfigDir = func() (string, error) { return dir, nil }
	findPlasma = func(name string) (string, error) { return name, nil }
	want := map[string]string{"kde.dolphin.close-tab-button": "ShowCloseButtonOnTabs", "kde.dolphin.lock-panels": "LockPanels", "kde.dolphin.inline-rename": "RenameInline", "kde.dolphin.hide-trash-files": "HideXTrashFile", "kde.dolphin.paste-bar": "ShowPasteBarAfterCopying", "kde.dolphin.enlarge-previews": "EnlargeSmallPreviews", "kde.dolphin.terminal-confirm": "ConfirmClosingTerminalRunningProgram", "kde.dolphin.new-tab-next": "OpenNewTabAfterLastTab", "kde.dolphin.external-tab": "OpenExternallyCalledFolderInNewTab", "kde.dolphin.zoom-slider": "ShowZoomSlider", "kde.dolphin.selection-toggle": "ShowSelectionToggle", "kde.dolphin.auto-expand": "AutoExpandFolders", "kde.dolphin.close-confirm": "ConfirmClosingMultipleTabs", "kde.dolphin.split-view": "SplitView"}
	for _, s := range Plasma() {
		key, ok := want[s.ID]
		if !ok {
			continue
		}
		present := false
		path := filepath.Join(dir, "dolphinrc")
		runPlasma = func(_ context.Context, cmd string, args ...string) ([]byte, error) {
			if len(args) < 6 || args[5] != key {
				t.Fatalf("wrong key for %s: %v", s.ID, args)
			}
			if cmd == "kreadconfig6" {
				if present {
					return []byte("true\n"), nil
				}
				return []byte(plasmaMissing + "\n"), nil
			}
			if cmd != "kwriteconfig6" {
				t.Fatal(cmd)
			}
			if args[len(args)-1] == "--delete" {
				present = false
				return nil, os.WriteFile(path, []byte("[General]\n"), 0600)
			}
			present = true
			return nil, os.WriteFile(path, []byte("[General]\n"+key+"=true\n"), 0600)
		}
		initial, err := s.Read(context.Background())
		if err != nil || initial.Present {
			t.Fatalf("%s initial: %v", s.ID, err)
		}
		if err = s.Write(context.Background(), s.Target); err != nil {
			t.Fatalf("%s apply: %v", s.ID, err)
		}
		if err = s.Write(context.Background(), initial); err != nil {
			t.Fatalf("%s undo: %v", s.ID, err)
		}
	}
}
