package tuning

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
	"time"
)

// runLinux is replaced only by non-parallel, in-process unit tests.
var runLinux = func(ctx context.Context, exe string, args ...string) (string, error) {
	ctx, cancel := context.WithTimeout(ctx, 4*time.Second)
	defer cancel()
	c := exec.CommandContext(ctx, exe, args...)
	var out limitedLinuxOutput
	c.Stdout = &out
	c.Stderr = &out
	if err := c.Run(); err != nil {
		return "", fmt.Errorf("%s: %w", exe, err)
	}
	return strings.TrimSpace(out.b.String()), nil
}

type limitedLinuxOutput struct{ b bytes.Buffer }

func (w *limitedLinuxOutput) Write(p []byte) (int, error) {
	if w.b.Len()+len(p) > 262144 {
		return 0, errors.New("command output exceeds limit")
	}
	return w.b.Write(p)
}

type linuxSetting struct {
	id, group, schema, key, path, value string
	name, detail                        Text
}

var gvariantEnum = regexp.MustCompile(`^'[A-Za-z0-9_-]+'$`)
var gvariantInteger = regexp.MustCompile(`^-?(0|[1-9][0-9]{0,9})$`)

// supportedLinuxValue checks a raw GVariant against the schema range returned by
// gsettings, so a saved value cannot become a command or an out-of-range value.
func supportedLinuxValue(spec, value string) bool {
	if len(value) == 0 || len(value) > 256 || strings.ContainsAny(value, "\r\n\x00") {
		return false
	}
	lines := strings.Split(strings.TrimSpace(spec), "\n")
	if len(lines) == 0 {
		return false
	}
	fields := strings.Fields(lines[0])
	if len(fields) == 2 && fields[0] == "type" && fields[1] == "b" {
		return value == "true" || value == "false"
	}
	if len(fields) == 1 && fields[0] == "enum" && gvariantEnum.MatchString(value) {
		for _, line := range lines[1:] {
			if strings.TrimSpace(line) == value {
				return true
			}
		}
		return false
	}
	if len(fields) == 4 && fields[0] == "range" && fields[1] == "i" && gvariantInteger.MatchString(value) {
		lo, e1 := strconv.ParseInt(fields[2], 10, 32)
		hi, e2 := strconv.ParseInt(fields[3], 10, 32)
		v, e3 := strconv.ParseInt(value, 10, 32)
		return e1 == nil && e2 == nil && e3 == nil && v >= lo && v <= hi
	}
	return false
}

func (s linuxSetting) inspect(ctx context.Context) (string, error) {
	// GTK file choosers may also run on other desktops. The remaining options
	// describe GNOME behavior and should not be advertised on a known non-GNOME session.
	desktop := os.Getenv("XDG_CURRENT_DESKTOP")
	if desktop != "" && s.group != "files" {
		gnome := false
		for _, part := range strings.Split(desktop, ":") {
			if strings.EqualFold(part, "GNOME") {
				gnome = true
				break
			}
		}
		if !gnome {
			return "", errors.New("setting requires a GNOME desktop session")
		}
	}
	// A custom schema directory can redefine the key path while keeping the
	// same schema name; then dconf cannot reliably capture that user's value.
	if os.Getenv("GSETTINGS_SCHEMA_DIR") != "" {
		return "", errors.New("custom GSettings schema directory cannot be verified")
	}
	if backend := os.Getenv("GSETTINGS_BACKEND"); backend != "" && backend != "dconf" {
		return "", errors.New("unsupported GSettings backend; user overrides cannot be verified")
	}
	schemas, err := runLinux(ctx, "gsettings", "list-schemas")
	if err != nil {
		return "", err
	}
	found := false
	for _, v := range strings.Split(schemas, "\n") {
		if v == s.schema {
			found = true
			break
		}
	}
	if !found {
		return "", fmt.Errorf("GSettings schema unavailable: %s", s.schema)
	}
	keys, err := runLinux(ctx, "gsettings", "list-keys", s.schema)
	if err != nil {
		return "", err
	}
	found = false
	for _, v := range strings.Split(keys, "\n") {
		if v == s.key {
			found = true
			break
		}
	}
	if !found {
		return "", fmt.Errorf("GSettings key unavailable: %s", s.key)
	}
	writable, err := runLinux(ctx, "gsettings", "writable", s.schema, s.key)
	if err != nil {
		return "", err
	}
	if writable != "true" {
		return "", errors.New("GSettings key is not writable")
	}
	spec, err := runLinux(ctx, "gsettings", "range", s.schema, s.key)
	if err != nil {
		return "", err
	}
	if !supportedLinuxValue(spec, s.value) {
		return "", errors.New("GSettings target is not supported by this schema")
	}
	return spec, nil
}
func (s linuxSetting) read(ctx context.Context) (State, error) {
	spec, err := s.inspect(ctx)
	if err != nil {
		return State{}, err
	}
	// dconf reports an empty result only when no user override exists. Do not
	// replace that state with the effective default returned by gsettings get.
	value, err := runLinux(ctx, "dconf", "read", s.path)
	if err != nil {
		return State{}, err
	}
	if value == "" {
		return State{Present: false}, nil
	}
	if !supportedLinuxValue(spec, value) {
		return State{}, errors.New("unsupported saved GSettings value")
	}
	return State{Value: value, Present: true}, nil
}
func (s linuxSetting) write(ctx context.Context, state State) error {
	spec, err := s.inspect(ctx)
	if err != nil {
		return err
	}
	if !state.Present {
		if state.Value != "" {
			return errors.New("invalid absent state")
		}
		_, err = runLinux(ctx, "gsettings", "reset", s.schema, s.key)
	} else {
		if !supportedLinuxValue(spec, state.Value) {
			return errors.New("unsupported GSettings value")
		}
		_, err = runLinux(ctx, "gsettings", "set", s.schema, s.key, state.Value)
	}
	if err != nil {
		return err
	}
	actual, err := s.read(ctx)
	if err != nil {
		return fmt.Errorf("write could not be verified: %w", err)
	}
	if actual != state {
		return errors.New("write did not match requested state")
	}
	return nil
}
func (s linuxSetting) setting() Setting {
	return Setting{ID: s.id, Group: s.group, Name: s.name, Detail: s.detail, Target: State{Value: s.value, Present: true}, Read: s.read, Write: s.write}
}

func linuxPowerSetting() Setting {
	read := func(ctx context.Context) (State, error) {
		out, err := runLinux(ctx, "powerprofilesctl", "get")
		if err != nil {
			return State{}, err
		}
		if out != "balanced" && out != "power-saver" && out != "performance" {
			return State{}, errors.New("unsupported power profile")
		}
		return State{Value: out, Present: true}, nil
	}
	write := func(ctx context.Context, state State) error {
		if !state.Present || (state.Value != "balanced" && state.Value != "power-saver" && state.Value != "performance") {
			return errors.New("invalid power profile")
		}
		if _, err := read(ctx); err != nil {
			return err
		}
		if _, err := runLinux(ctx, "powerprofilesctl", "set", state.Value); err != nil {
			return err
		}
		actual, err := read(ctx)
		if err != nil {
			return fmt.Errorf("power profile could not be verified: %w", err)
		}
		if actual != state {
			return errors.New("power profile change was not confirmed")
		}
		return nil
	}
	return Setting{ID: "linux.power.balanced", Group: "power", Name: Text{DE: "Ausgewogenes Energieprofil", EN: "Balanced power profile"}, Detail: Text{DE: "Nutzt powerprofilesctl, wenn verfügbar. Leistung und Akkulaufzeit hängen vom Gerät ab; die Sitzung kann eine Berechtigung verlangen.", EN: "Uses powerprofilesctl when available. Performance and battery life depend on the device; authorization may be required."}, Target: State{Value: "balanced", Present: true}, Read: read, Write: write}
}

// Linux returns known choices without probing the host. A caller must Read
// each setting and hide or disable settings that the current session rejects.
func Linux() []Setting {
	specs := []linuxSetting{
		{"linux.focus.clock-seconds", "focus", "org.gnome.desktop.interface", "clock-show-seconds", "/org/gnome/desktop/interface/clock-show-seconds", "true", Text{"Sekunden in Uhr anzeigen", "Show seconds in clock"}, Text{"Zeigt Sekunden in unterstützten GNOME-Uhren.", "Shows seconds in supported GNOME clocks."}},
		{"linux.focus.clock-date", "focus", "org.gnome.desktop.interface", "clock-show-date", "/org/gnome/desktop/interface/clock-show-date", "true", Text{"Datum in Uhr anzeigen", "Show date in clock"}, Text{"Zeigt das Datum neben der Uhr, soweit unterstützt.", "Shows the date alongside the clock where supported."}},
		{"linux.focus.clock-24h", "focus", "org.gnome.desktop.interface", "clock-format", "/org/gnome/desktop/interface/clock-format", "'24h'", Text{"24-Stunden-Uhr", "24-hour clock"}, Text{"Nutzt das 24-Stunden-Format in unterstützten GNOME-Uhren.", "Uses 24-hour time in supported GNOME clocks."}},
		{"linux.power.battery-percent", "power", "org.gnome.desktop.interface", "show-battery-percentage", "/org/gnome/desktop/interface/show-battery-percentage", "true", Text{"Akkustand in Prozent", "Battery percentage"}, Text{"Zeigt den Akkustand in unterstützten GNOME-Statusmenüs, sofern ein Akku verfügbar ist.", "Shows battery percentage in supported GNOME status menus when a battery is available."}},
		{"linux.workspace.hot-corners-off", "workspace", "org.gnome.desktop.interface", "enable-hot-corners", "/org/gnome/desktop/interface/enable-hot-corners", "false", Text{"Aktive Ecke ausschalten", "Disable hot corner"}, Text{"Die Aktivitätenübersicht öffnet sich nicht mehr durch die linke obere Bildschirmecke.", "The Activities overview no longer opens from the top-left hot corner."}},
		{"linux.input.cursor-no-blink", "input", "org.gnome.desktop.interface", "cursor-blink", "/org/gnome/desktop/interface/cursor-blink", "false", Text{"Textcursor ohne Blinken", "Disable text cursor blinking"}, Text{"Schaltet das Blinken in unterstützten Anwendungen aus; manche verwenden eigene Einstellungen.", "Disables cursor blinking in supported applications; some have their own settings."}},
		{"linux.input.middle-paste-off", "input", "org.gnome.desktop.interface", "gtk-enable-primary-paste", "/org/gnome/desktop/interface/gtk-enable-primary-paste", "false", Text{"Mittelklick-Einfügen in GTK aus", "Disable GTK middle-click paste"}, Text{"Verhindert primäres Einfügen per Mittelklick in unterstützten GTK-Anwendungen; die gewohnte Abkürzung entfällt dort.", "Disables primary-selection paste by middle click in supported GTK apps; that shortcut will no longer work there."}},
		{"linux.focus.dark-style", "focus", "org.gnome.desktop.interface", "color-scheme", "/org/gnome/desktop/interface/color-scheme", "'prefer-dark'", Text{"Dunkles Erscheinungsbild bevorzugen", "Prefer dark appearance"}, Text{"Signalisiert unterstützten Anwendungen ein dunkles Erscheinungsbild; nicht jede App folgt der Vorgabe.", "Requests a dark appearance from supported apps; not every app follows the preference."}},
		{"linux.input.touchpad-typing", "input", "org.gnome.desktop.peripherals.touchpad", "disable-while-typing", "/org/gnome/desktop/peripherals/touchpad/disable-while-typing", "true", Text{"Touchpad beim Tippen pausieren", "Disable touchpad while typing"}, Text{"Verhindert auf unterstützten Touchpads Zeigerbewegung während der Eingabe.", "Suppresses supported touchpad input while typing."}},
		{"linux.input.touchpad-two-finger", "input", "org.gnome.desktop.peripherals.touchpad", "two-finger-scrolling-enabled", "/org/gnome/desktop/peripherals/touchpad/two-finger-scrolling-enabled", "true", Text{"Zwei-Finger-Scrollen", "Two-finger scrolling"}, Text{"Aktiviert Zwei-Finger-Scrollen, wenn das Touchpad es unterstützt.", "Enables two-finger scrolling if supported by the touchpad."}},
		{"linux.input.touchpad-edge", "input", "org.gnome.desktop.peripherals.touchpad", "edge-scrolling-enabled", "/org/gnome/desktop/peripherals/touchpad/edge-scrolling-enabled", "true", Text{"Scrollen am Touchpadrand", "Touchpad edge scrolling"}, Text{"Aktiviert Rand-Scrollen auf unterstützten Touchpads; die Gesten können sich mit anderer Bedienung überschneiden.", "Enables edge scrolling on supported touchpads; gestures may overlap with other actions."}},
		{"linux.input.mouse-middle", "input", "org.gnome.desktop.peripherals.mouse", "middle-click-emulation", "/org/gnome/desktop/peripherals/mouse/middle-click-emulation", "true", Text{"Mittelklick mit zwei Maustasten", "Emulate middle mouse click"}, Text{"Gleichzeitiger linker und rechter Klick emuliert bei Unterstützung einen Mittelklick.", "When supported, pressing left and right buttons together emulates a middle click."}},
		{"linux.input.remember-numlock", "input", "org.gnome.desktop.peripherals.keyboard", "remember-numlock-state", "/org/gnome/desktop/peripherals/keyboard/remember-numlock-state", "true", Text{"Num-Lock-Zustand merken", "Remember Num Lock state"}, Text{"GNOME merkt sich den Num-Lock-Zustand zwischen Sitzungen, sofern unterstützt.", "GNOME remembers Num Lock state between sessions where supported."}},
		{"linux.motion.animations", "motion", "org.gnome.desktop.interface", "enable-animations", "/org/gnome/desktop/interface/enable-animations", "false", Text{"Animationen reduzieren", "Reduce animations"}, Text{"Schaltet unterstützte GNOME-Animationen aus; manche Apps verwenden eigene Effekte.", "Disables supported GNOME animations; some apps use their own effects."}},
		{"linux.motion.overlay-scrolling", "motion", "org.gnome.desktop.interface", "overlay-scrolling", "/org/gnome/desktop/interface/overlay-scrolling", "false", Text{"Bildlaufleisten dauerhaft anzeigen", "Show scrollbars persistently"}, Text{"Deaktiviert schwebende GNOME-Bildlaufleisten; Anwendungen können abweichen.", "Disables overlay scrollbars in supported GNOME apps; behavior can vary."}},
		{"linux.focus.night-light", "focus", "org.gnome.settings-daemon.plugins.color", "night-light-enabled", "/org/gnome/settings-daemon/plugins/color/night-light-enabled", "true", Text{"Nachtlicht einschalten", "Enable night light"}, Text{"Färbt unterstützte Displays wärmer; für farbkritische Arbeit gegebenenfalls ausschalten.", "Warms supported displays; disable it for color-critical work if needed."}},
		{"linux.focus.weekday", "focus", "org.gnome.desktop.interface", "clock-show-weekday", "/org/gnome/desktop/interface/clock-show-weekday", "true", Text{"Wochentag in Uhr anzeigen", "Show weekday in clock"}, Text{"Zeigt den Wochentag in unterstützten GNOME-Uhren.", "Shows the weekday in supported GNOME clocks."}},
		{"linux.input.locate-pointer", "input", "org.gnome.desktop.interface", "locate-pointer", "/org/gnome/desktop/interface/locate-pointer", "true", Text{"Mauszeiger hervorheben", "Locate pointer"}, Text{"Hebt den Zeiger beim Drücken von Strg hervor; Anwendungen können die Taste selbst verwenden.", "Highlights the pointer when Ctrl is pressed; applications may use the key themselves."}},
		{"linux.input.touchpad-tap", "input", "org.gnome.desktop.peripherals.touchpad", "tap-to-click", "/org/gnome/desktop/peripherals/touchpad/tap-to-click", "true", Text{"Tippen zum Klicken", "Tap to click"}, Text{"Aktiviert Tippen auf unterstützten Touchpads; unbeabsichtigte Klicks sind möglich.", "Enables tapping on supported touchpads; accidental clicks are possible."}},
		{"linux.input.touchpad-natural", "input", "org.gnome.desktop.peripherals.touchpad", "natural-scroll", "/org/gnome/desktop/peripherals/touchpad/natural-scroll", "true", Text{"Natürliches Touchpad-Scrollen", "Natural touchpad scrolling"}, Text{"Kehrt die Scrollrichtung auf unterstützten Touchpads um.", "Reverses the scroll direction on supported touchpads."}},
		{"linux.files.sort-folders", "files", "org.gtk.Settings.FileChooser", "sort-directories-first", "/org/gtk/settings/file-chooser/sort-directories-first", "true", Text{"Ordner zuerst im Dateidialog", "Folders first in file chooser"}, Text{"Sortiert Ordner in unterstützten GTK-Dateidialogen zuerst; andere Dialoge können abweichen.", "Sorts folders first in supported GTK file choosers; other dialogs may differ."}},
		{"linux.files.hidden", "files", "org.gtk.Settings.FileChooser", "show-hidden", "/org/gtk/settings/file-chooser/show-hidden", "true", Text{"Versteckte Dateien im Dateidialog", "Hidden files in file chooser"}, Text{"Zeigt versteckte Dateien in unterstützten GTK-Dateidialogen; das kann Listen unübersichtlicher machen.", "Shows hidden files in supported GTK file choosers; lists may become more cluttered."}},
		{"linux.privacy.recent", "privacy", "org.gnome.desktop.privacy", "remember-recent-files", "/org/gnome/desktop/privacy/remember-recent-files", "false", Text{"Zuletzt verwendete Dateien nicht merken", "Do not remember recent files"}, Text{"GNOME kann den Verlauf leeren. Die Rücknahme stellt nur die Einstellung wieder her. Apps können eigene Verläufe führen.", "GNOME may clear recent history. Undo restores the preference only. Applications may keep separate histories."}},
		{"linux.privacy.notifications", "privacy", "org.gnome.desktop.notifications", "show-in-lock-screen", "/org/gnome/desktop/notifications/show-in-lock-screen", "false", Text{"Benachrichtigungen am Sperrbildschirm ausblenden", "Hide lock-screen notifications"}, Text{"Blendet unterstützte Benachrichtigungen am Sperrbildschirm aus; Hinweise sind dort nicht mehr sichtbar.", "Hides supported lock-screen notifications; alerts will no longer be visible there."}},
		{"linux.workspace.edge-tiling", "workspace", "org.gnome.mutter", "edge-tiling", "/org/gnome/mutter/edge-tiling", "true", Text{"Fenster am Rand einrasten", "Tile windows at screen edges"}, Text{"Aktiviert Einrasten am Bildschirmrand, soweit der Fenstermanager es unterstützt.", "Enables edge tiling where supported by the window manager."}},
		{"linux.workspace.dynamic", "workspace", "org.gnome.mutter", "dynamic-workspaces", "/org/gnome/mutter/dynamic-workspaces", "true", Text{"Dynamische Arbeitsflächen", "Dynamic workspaces"}, Text{"GNOME verwaltet Arbeitsflächen automatisch; eine feste Anzahl wird damit nicht beibehalten.", "GNOME manages workspaces automatically; a fixed workspace count will not be preserved."}},
		{"linux.workspace.primary-only", "workspace", "org.gnome.mutter", "workspaces-only-on-primary", "/org/gnome/mutter/workspaces-only-on-primary", "false", Text{"Arbeitsflächen auf allen Monitoren", "Workspaces on all monitors"}, Text{"Bezieht unterstützte zusätzliche Monitore in Arbeitsflächenwechsel ein; Fenster können auf anderen Monitoren wechseln.", "Includes supported secondary monitors in workspace switching; windows on other monitors may switch."}},
		{"linux.files.location-entry", "files", "org.gnome.nautilus.preferences", "always-use-location-entry", "/org/gnome/nautilus/preferences/always-use-location-entry", "true", Text{"Pfadfeld in Dateien", "Text location in Files"}, Text{"GNOME Dateien zeigt ein bearbeitbares Pfadfeld statt der Pfadleiste, sofern die Version diese Einstellung unterstützt.", "GNOME Files uses an editable text location instead of breadcrumbs when supported by the installed version."}},
		{"linux.files.create-link", "files", "org.gnome.nautilus.preferences", "show-create-link", "/org/gnome/nautilus/preferences/show-create-link", "true", Text{"Verknüpfungen im Kontextmenü", "Create links from the context menu"}, Text{"GNOME Dateien bietet das Erstellen von Verknüpfungen für ausgewählte oder kopierte Dateien an.", "GNOME Files offers context-menu actions to create links to selected or copied files."}},
		{"linux.files.mouse-buttons", "files", "org.gnome.nautilus.preferences", "mouse-use-extra-buttons", "/org/gnome/nautilus/preferences/mouse-use-extra-buttons", "true", Text{"Maustasten für Zurück und Vorwärts", "Mouse back and forward buttons"}, Text{"GNOME Dateien nutzt unterstützte zusätzliche Maustasten zur Navigation.", "GNOME Files uses supported extra mouse buttons for navigation."}},
		{"linux.files.detailed-time", "files", "org.gnome.nautilus.preferences", "date-time-format", "/org/gnome/nautilus/preferences/date-time-format", "'detailed'", Text{"Genaue Dateizeit anzeigen", "Show detailed file timestamps"}, Text{"GNOME Dateien zeigt genaue Datums- und Zeitangaben; die Darstellung ist länger.", "GNOME Files shows exact dates and times, which take more space."}},
		{"linux.files.list-view", "files", "org.gnome.nautilus.preferences", "default-folder-viewer", "/org/gnome/nautilus/preferences/default-folder-viewer", "'list-view'", Text{"Listenansicht für Ordner", "List view for folders"}, Text{"GNOME Dateien verwendet standardmäßig die Listenansicht; gespeicherte Ordneransichten können abweichen.", "GNOME Files uses list view by default; saved per-folder views can differ."}},
		{"linux.files.no-content-search", "files", "org.gnome.nautilus.preferences", "fts-enabled", "/org/gnome/nautilus/preferences/fts-enabled", "false", Text{"Dateisuche zunächst ohne Inhalt", "File search without contents by default"}, Text{"Neue Suchvorgänge durchsuchen standardmäßig keine Dateiinhalte. Die Suchoption lässt sich in Dateien ändern; Inhaltstreffer können fehlen.", "New searches do not include file contents by default. The option remains adjustable in Files; content matches may be omitted."}},
		{"linux.files.no-drag-open", "files", "org.gnome.nautilus.preferences", "open-folder-on-dnd-hover", "/org/gnome/nautilus/preferences/open-folder-on-dnd-hover", "false", Text{"Ordner beim Ziehen nicht automatisch öffnen", "Do not open folders on drag hover"}, Text{"Ordner öffnen sich beim Darüberziehen nicht nach einer Wartezeit; die Bedienung beim Verschieben ändert sich.", "Folders no longer open after hovering during drag and drop; this changes the move workflow."}},
	}
	result := make([]Setting, 0, len(specs)+1)
	for _, s := range specs {
		result = append(result, s.setting())
	}
	result = append(result, linuxPowerSetting())
	return result
}
