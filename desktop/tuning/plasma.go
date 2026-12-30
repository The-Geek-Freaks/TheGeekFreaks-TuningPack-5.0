package tuning

import (
	"bufio"
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

type plasmaSpec struct {
	id, group, key string
	name, detail   Text
}
type plasmaRunner func(context.Context, string, ...string) ([]byte, error)

var runPlasma plasmaRunner = func(ctx context.Context, program string, args ...string) ([]byte, error) {
	return exec.CommandContext(ctx, program, args...).Output()
}
var findPlasma = exec.LookPath
var plasmaConfigDir = os.UserConfigDir

const plasmaMissing = "__TGF5_MISSING_19BFD2D6__"

// Plasma returns per-user Dolphin options. Configuration takes effect when
// Dolphin reloads its settings; an application restart may be necessary.
func Plasma() []Setting {
	specs := []plasmaSpec{
		{"kde.dolphin.fullpath", "files", "ShowFullPath", Text{"Vollständigen Pfad anzeigen", "Show full path"}, Text{"Dolphin zeigt den vollständigen Pfad in der Adressleiste. Dolphin gegebenenfalls neu öffnen.", "Dolphin shows the full path in its location bar. Reopen Dolphin if needed."}},
		{"kde.dolphin.titlepath", "files", "ShowFullPathInTitlebar", Text{"Pfad im Fenstertitel", "Path in window title"}, Text{"Dolphin zeigt den Pfad im Fenstertitel; Bildschirmfreigaben können ihn offenlegen. Gegebenenfalls Dolphin neu öffnen.", "Dolphin shows the path in the title bar; screen sharing may reveal it. Reopen Dolphin if needed."}},
		{"kde.dolphin.editableurl", "files", "EditableUrl", Text{"Bearbeitbare Adressleiste", "Editable location bar"}, Text{"Der Pfad lässt sich direkt bearbeiten. Dolphin gegebenenfalls neu öffnen.", "The path can be edited directly. Reopen Dolphin if needed."}},
		{"kde.dolphin.tabs", "workspace", "AlwaysShowTabBar", Text{"Tableiste immer anzeigen", "Always show tab bar"}, Text{"Die Tableiste bleibt auch bei einem Tab sichtbar. Dolphin gegebenenfalls neu öffnen.", "The tab bar remains visible with one tab. Reopen Dolphin if needed."}},
		{"kde.dolphin.tooltips", "files", "ShowToolTips", Text{"Dateiinformationen beim Zeigen", "Show file information on hover"}, Text{"Dolphin zeigt zusätzliche Informationen beim Überfahren; das kann ablenken. Dolphin gegebenenfalls neu öffnen.", "Dolphin shows extra information on hover, which may be distracting. Reopen Dolphin if needed."}},
		{"kde.dolphin.filterbar", "files", "FilterBar", Text{"Filterleiste anzeigen", "Show filter bar"}, Text{"Dolphin zeigt die Filterleiste; sie benötigt Platz. Dolphin gegebenenfalls neu öffnen.", "Dolphin shows the filter bar, which takes space. Reopen Dolphin if needed."}},
		{"kde.dolphin.archives", "files", "BrowseThroughArchives", Text{"Archive durchstöbern", "Browse archives"}, Text{"Dolphin kann Archive wie Ordner öffnen. Dies ersetzt keine Prüfung des Inhalts. Dolphin gegebenenfalls neu öffnen.", "Dolphin can browse archives like folders. This does not verify their contents. Reopen Dolphin if needed."}},
		{"kde.dolphin.new-tab-next", "workspace", "OpenNewTabAfterLastTab", Text{"Neue Tabs neben letztem Tab", "Open new tabs after the last tab"}, Text{"Neue Dolphin-Tabs werden nach dem letzten Tab eingefügt. Dolphin gegebenenfalls neu öffnen.", "New Dolphin tabs open after the last tab. Reopen Dolphin if needed."}},
		{"kde.dolphin.external-tab", "files", "OpenExternallyCalledFolderInNewTab", Text{"Externe Ordner in neuem Tab", "Open external folders in a new tab"}, Text{"Extern aufgerufene Ordner öffnen sich nach Möglichkeit als Tab in Dolphin. Dolphin gegebenenfalls neu öffnen.", "Externally opened folders use a tab in an existing Dolphin window when possible. Reopen Dolphin if needed."}},
		{"kde.dolphin.zoom-slider", "files", "ShowZoomSlider", Text{"Zoomregler anzeigen", "Show zoom slider"}, Text{"Zeigt den Zoomregler in Dolphins Statusleiste. Dolphin gegebenenfalls neu öffnen.", "Shows the zoom slider in Dolphin's status bar. Reopen Dolphin if needed."}},
		{"kde.dolphin.selection-toggle", "files", "ShowSelectionToggle", Text{"Auswahlmarkierung anzeigen", "Show selection toggle"}, Text{"Zeigt Auswahlmarkierungen für Dateien in Dolphin. Dolphin gegebenenfalls neu öffnen.", "Shows selection toggles for files in Dolphin. Reopen Dolphin if needed."}},
		{"kde.dolphin.auto-expand", "files", "AutoExpandFolders", Text{"Ordner automatisch aufklappen", "Auto-expand folders"}, Text{"Aktiviert automatisches Aufklappen von Ordnern in unterstützten Ansichten. Dolphin gegebenenfalls neu öffnen.", "Enables automatic folder expansion in supported views. Reopen Dolphin if needed."}},
		{"kde.dolphin.close-confirm", "workspace", "ConfirmClosingMultipleTabs", Text{"Schließen mehrerer Tabs bestätigen", "Confirm closing multiple tabs"}, Text{"Fragt vor dem Schließen eines Fensters mit mehreren Tabs nach. Dolphin gegebenenfalls neu öffnen.", "Asks before closing a window containing multiple tabs. Reopen Dolphin if needed."}},
		{"kde.dolphin.split-view", "workspace", "SplitView", Text{"Geteilte Ansicht", "Split view"}, Text{"Zeigt zwei Ansichten nebeneinander; benötigt mehr Fensterfläche. Dolphin gegebenenfalls neu öffnen.", "Shows two views side by side and takes more window space. Reopen Dolphin if needed."}},
		{"kde.dolphin.close-tab-button", "workspace", "ShowCloseButtonOnTabs", Text{"Schließen-Knopf an Tabs", "Show close buttons on tabs"}, Text{"Zeigt Schließen-Knöpfe an Dolphin-Tabs. Dolphin gegebenenfalls neu öffnen.", "Shows close buttons on Dolphin tabs. Reopen Dolphin if needed."}},
		{"kde.dolphin.lock-panels", "workspace", "LockPanels", Text{"Seitenleisten-Anordnung sperren", "Lock panel layout"}, Text{"Schützt die Anordnung der Dolphin-Seitenleisten vor unbeabsichtigtem Verschieben. Dolphin gegebenenfalls neu öffnen.", "Locks the Dolphin panel layout against accidental changes. Reopen Dolphin if needed."}},
		{"kde.dolphin.inline-rename", "files", "RenameInline", Text{"Dateien direkt umbenennen", "Rename files inline"}, Text{"Einzelne Einträge werden direkt in der Ansicht umbenannt. Dolphin gegebenenfalls neu öffnen.", "Individual items can be renamed in place. Reopen Dolphin if needed."}},
		{"kde.dolphin.hide-trash-files", "files", "HideXTrashFile", Text{"Zusätzliche Sicherungsdateien ausblenden", "Hide backup-type files"}, Text{"Blendet auch Dateien mit dem MIME-Typ application/x-trash aus; sie bleiben auf dem Datenträger. Dolphin gegebenenfalls neu öffnen.", "Also hides files with the application/x-trash MIME type; the files remain on disk. Reopen Dolphin if needed."}},
		{"kde.dolphin.paste-bar", "files", "ShowPasteBarAfterCopying", Text{"Einfügeleiste anzeigen", "Show paste bar"}, Text{"Zeigt nach Kopieren oder Ausschneiden über den Auswahlmodus eine Einfügeleiste. Dolphin gegebenenfalls neu öffnen.", "Shows a paste bar after copying or cutting using selection mode. Reopen Dolphin if needed."}},
		{"kde.dolphin.enlarge-previews", "files", "EnlargeSmallPreviews", Text{"Kleine Vorschauen vergrößern", "Enlarge small previews"}, Text{"Vergrößert kleine Vorschauen in Dolphin, wodurch sie unscharf erscheinen können. Dolphin gegebenenfalls neu öffnen.", "Enlarges small previews in Dolphin, which can make them appear blurry. Reopen Dolphin if needed."}},
		{"kde.dolphin.terminal-confirm", "workspace", "ConfirmClosingTerminalRunningProgram", Text{"Laufendes Terminalprogramm bestätigen", "Confirm closing a running terminal program"}, Text{"Fragt vor dem Schließen des Terminalbereichs mit laufendem Programm nach. Dolphin gegebenenfalls neu öffnen.", "Asks before closing a terminal panel with a running program. Reopen Dolphin if needed."}},
	}
	out := make([]Setting, 0, len(specs))
	for _, item := range specs {
		spec := item
		out = append(out, Setting{ID: spec.id, Group: spec.group, Name: spec.name, Detail: spec.detail, Target: State{Value: "true", Present: true},
			Read:  func(ctx context.Context) (State, error) { return plasmaRead(ctx, spec.key) },
			Write: func(ctx context.Context, s State) error { return plasmaWrite(ctx, spec.key, s) },
		})
	}
	return out
}
func plasmaPath() (string, error) {
	dir, err := plasmaConfigDir()
	if err != nil {
		return "", err
	}
	if !filepath.IsAbs(dir) {
		return "", errors.New("configuration directory must be absolute")
	}
	return filepath.Join(dir, "dolphinrc"), nil
}
func plasmaTools() error {
	for _, name := range []string{"kreadconfig6", "kwriteconfig6"} {
		if _, err := findPlasma(name); err != nil {
			return fmt.Errorf("%s unavailable: %w", name, err)
		}
	}
	return nil
}
func plasmaRead(ctx context.Context, key string) (State, error) {
	if err := plasmaTools(); err != nil {
		return State{}, err
	}
	file, err := plasmaPath()
	if err != nil {
		return State{}, err
	}
	output, err := runPlasma(ctx, "kreadconfig6", "--file", file, "--group", "General", "--key", key, "--default", plasmaMissing)
	if err != nil {
		return State{}, fmt.Errorf("reading KDE setting: %w", err)
	}
	local, exists, err := plasmaLocal(file, key)
	if err != nil {
		return State{}, err
	}
	value := strings.TrimSpace(string(output))
	if !exists {
		if value != plasmaMissing {
			return State{}, errors.New("inherited KDE value cannot be distinguished safely")
		}
		return State{Present: false}, nil
	}
	if value == plasmaMissing || !samePlasmaBool(value, local) {
		return State{}, errors.New("KDE file and readback disagree")
	}

	switch strings.ToLower(value) {
	case "true", "false", "1", "0":
		return State{Present: true, Value: value}, nil
	}
	return State{}, fmt.Errorf("unsupported KDE boolean value for %s", key)
}

// Distinguish a missing user override from inherited values. Reject decorated or
// duplicate keys instead of guessing at KConfig immutability or localization.
func plasmaLocal(path, key string) (string, bool, error) {
	info, err := os.Lstat(path)
	if os.IsNotExist(err) {
		return "", false, nil
	}
	if err != nil {
		return "", false, err
	}
	if !info.Mode().IsRegular() || info.Size() > 4<<20 {
		return "", false, errors.New("invalid KDE config file")
	}
	f, err := os.Open(path)
	if err != nil {
		return "", false, err
	}
	defer f.Close()
	scanner := bufio.NewScanner(f)
	scanner.Buffer(make([]byte, 4096), 1<<20)
	group := ""
	found := false
	value := ""
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		if strings.HasPrefix(line, "[") {
			group = line
			continue
		}
		if group != "[General]" {
			continue
		}
		parts := strings.SplitN(line, "=", 2)
		if len(parts) != 2 {
			continue
		}
		k := strings.TrimSpace(parts[0])
		if k == key || strings.HasPrefix(k, key+"[") {
			if k != key || found {
				return "", false, errors.New("decorated or duplicate KDE key")
			}
			found = true
			value = strings.TrimSpace(parts[1])
			switch strings.ToLower(value) {
			case "true", "false", "1", "0":
			default:
				return "", false, errors.New("unsupported KDE boolean value")
			}
		}
	}
	if err = scanner.Err(); err != nil {
		return "", false, err
	}
	return value, found, nil
}
func plasmaWrite(ctx context.Context, key string, s State) error {
	if err := plasmaTools(); err != nil {
		return err
	}
	file, err := plasmaPath()
	if err != nil {
		return err
	}
	if _, _, err = plasmaLocal(file, key); err != nil {
		return fmt.Errorf("KDE user configuration cannot be safely edited: %w", err)
	}
	args := []string{"--file", file, "--group", "General", "--key", key}
	if s.Present {
		switch strings.ToLower(s.Value) {
		case "true", "false", "1", "0":
		default:
			return errors.New("invalid KDE boolean value")
		}
		args = append(args, s.Value)
	} else {
		if s.Value != "" {
			return errors.New("absent KDE value must be empty")
		}
		args = append(args, "--delete")
	}
	if _, err = runPlasma(ctx, "kwriteconfig6", args...); err != nil {
		return fmt.Errorf("writing KDE setting: %w", err)
	}
	actual, err := plasmaRead(ctx, key)
	if err != nil {
		return fmt.Errorf("KDE readback failed after write: %w", err)
	}
	if actual.Present != s.Present {
		return errors.New("KDE readback differs after write")
	}
	if s.Present && !samePlasmaBool(actual.Value, s.Value) {
		return errors.New("KDE readback differs after write")
	}
	return nil
}
func samePlasmaBool(a, b string) bool {
	yes := func(s string) bool { return s == "1" || strings.EqualFold(s, "true") }
	return yes(a) == yes(b)
}
