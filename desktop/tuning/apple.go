package tuning

import (
	"bytes"
	"context"
	"encoding/xml"
	"fmt"
	"io"
	"os/exec"
	"strconv"
	"strings"
)

// macCommand is replaceable in tests; no command is passed through a shell.
var macCommand = func(ctx context.Context, input []byte, name string, args ...string) ([]byte, error) {
	c := exec.CommandContext(ctx, name, args...)
	c.Stdin = bytes.NewReader(input)
	out, err := c.Output()
	if err != nil {
		return nil, fmt.Errorf("%s: %w: %s", name, err, strings.TrimSpace(string(out)))
	}
	return out, nil
}

type macPref struct {
	id, group, domain, key, kind, value string
	name, detail                        Text
}

// macDict only examines top-level keys; all other plist values are skipped intact.
type macDict struct {
	key, kind     string
	state         State
	seen, decoded bool
}

func (d *macDict) UnmarshalXML(dec *xml.Decoder, start xml.StartElement) error {
	d.decoded = true
	keys := map[string]bool{}
	for {
		tok, err := dec.Token()
		if err != nil {
			return err
		}
		switch t := tok.(type) {
		case xml.EndElement:
			if t.Name == start.Name {
				return nil
			}
			return fmt.Errorf("invalid dictionary end")
		case xml.CharData:
			if strings.TrimSpace(string(t)) != "" {
				return fmt.Errorf("unexpected dictionary text")
			}
		case xml.StartElement:
			if t.Name.Local != "key" {
				return fmt.Errorf("expected dictionary key")
			}
			var key string
			if err = dec.DecodeElement(&key, &t); err != nil {
				return err
			}
			if keys[key] {
				return fmt.Errorf("duplicate preference key")
			}
			keys[key] = true
			var v xml.StartElement
			for {
				tok, err = dec.Token()
				if err != nil {
					return err
				}
				switch x := tok.(type) {
				case xml.CharData:
					if strings.TrimSpace(string(x)) != "" {
						return fmt.Errorf("unexpected value text")
					}
				case xml.StartElement:
					v = x
				case xml.EndElement:
					return fmt.Errorf("missing preference value")
				}
				if v.Name.Local != "" {
					break
				}
			}
			if key != d.key {
				if err = dec.Skip(); err != nil {
					return err
				}
				continue
			}
			d.seen = true
			var value string
			switch d.kind {
			case "bool":
				if v.Name.Local != "true" && v.Name.Local != "false" {
					return fmt.Errorf("invalid boolean preference %s", key)
				}
				if err = dec.DecodeElement(&value, &v); err != nil || strings.TrimSpace(value) != "" {
					return fmt.Errorf("invalid boolean preference %s", key)
				}
				value = v.Name.Local
			case "int":
				if v.Name.Local != "integer" {
					return fmt.Errorf("invalid integer preference %s", key)
				}
				if err = dec.DecodeElement(&value, &v); err != nil {
					return err
				}
				n, e := strconv.ParseInt(strings.TrimSpace(value), 10, 64)
				if e != nil {
					return e
				}
				value = strconv.FormatInt(n, 10)
			case "string":
				if v.Name.Local != "string" {
					return fmt.Errorf("invalid string preference %s", key)
				}
				if err = dec.DecodeElement(&value, &v); err != nil {
					return err
				}
			default:
				return fmt.Errorf("unsupported preference type")
			}
			d.state = State{Present: true, Value: value}
		}
	}
}

type macPlist struct {
	dict  macDict
	count int
}

func (p *macPlist) UnmarshalXML(dec *xml.Decoder, start xml.StartElement) error {
	if start.Name.Local != "plist" {
		return fmt.Errorf("invalid plist root")
	}
	for {
		tok, err := dec.Token()
		if err != nil {
			return err
		}
		switch t := tok.(type) {
		case xml.EndElement:
			if t.Name == start.Name {
				if p.count != 1 {
					return fmt.Errorf("expected one preference dictionary")
				}
				return nil
			}
			return fmt.Errorf("invalid plist end")
		case xml.CharData:
			if strings.TrimSpace(string(t)) != "" {
				return fmt.Errorf("unexpected plist text")
			}
		case xml.StartElement:
			if t.Name.Local != "dict" || p.count != 0 {
				return fmt.Errorf("invalid plist content")
			}
			p.count++
			if err = dec.DecodeElement(&p.dict, &t); err != nil {
				return err
			}
		}
	}
}
func macRead(ctx context.Context, p macPref) (State, error) {
	// Global preferences are always exported, even if the alias is missing from domains.
	if p.domain != "NSGlobalDomain" {
		list, err := macCommand(ctx, nil, "/usr/bin/defaults", "domains")
		if err != nil {
			return State{}, err
		}
		found := false
		domains := strings.TrimSpace(string(list))
		if domains == "" || strings.ContainsAny(domains, "\r\n") {
			return State{}, fmt.Errorf("invalid preferences domain list")
		}
		for _, d := range strings.Split(domains, ",") {
			if strings.TrimSpace(d) == p.domain {
				found = true
				break
			}
		}
		if !found {
			// A user's first change can create a domain. A successful domain
			// listing also lets Undo verify removal of its last remaining key.
			return State{}, nil
		}
	}
	plist, err := macCommand(ctx, nil, "/usr/bin/defaults", "export", p.domain, "-")
	if err != nil {
		return State{}, err
	}
	doc := macPlist{dict: macDict{key: p.key, kind: p.kind}}
	dec := xml.NewDecoder(bytes.NewReader(plist))
	if err = dec.Decode(&doc); err != nil {
		return State{}, fmt.Errorf("invalid preferences domain %s: %w", p.domain, err)
	}
	if !doc.dict.decoded {
		return State{}, fmt.Errorf("missing preference dictionary")
	}
	for {
		tok, e := dec.Token()
		if e == io.EOF {
			break
		}
		if e != nil {
			return State{}, e
		}
		if text, ok := tok.(xml.CharData); !ok || strings.TrimSpace(string(text)) != "" {
			return State{}, fmt.Errorf("unexpected trailing plist content")
		}
	}
	return doc.dict.state, nil
}
func macWrite(ctx context.Context, p macPref, s State) error {
	if !s.Present {
		current, err := macRead(ctx, p)
		if err != nil {
			return err
		}
		if !current.Present {
			return nil
		}
		_, err = macCommand(ctx, nil, "/usr/bin/defaults", "delete", p.domain, p.key)
		return err
	}
	var kind string
	switch p.kind {
	case "bool":
		if s.Value != "true" && s.Value != "false" {
			return fmt.Errorf("invalid boolean")
		}
		kind = "-bool"
	case "int":
		n, err := strconv.ParseInt(s.Value, 10, 64)
		if err != nil || strconv.FormatInt(n, 10) != s.Value {
			return fmt.Errorf("invalid integer")
		}
		kind = "-int"
	case "string":
		if strings.ContainsRune(s.Value, 0) || len(s.Value) > 4096 {
			return fmt.Errorf("invalid string")
		}
		kind = "-string"
	default:
		return fmt.Errorf("unsupported preference type")
	}
	_, err := macCommand(ctx, nil, "/usr/bin/defaults", "write", p.domain, p.key, kind, s.Value)
	return err
}

// Mac returns settings regardless of availability. Callers must snapshot Read before Write.
func Mac() []Setting {
	prefs := []macPref{
		{"mac.dock.autohide", "workspace", "com.apple.dock", "autohide", "bool", "true", Text{"Dock automatisch ausblenden", "Automatically hide Dock"}, Text{"Schafft Platz; das Dock erscheint erst am Bildschirmrand. Ab- und Anmeldung kann nötig sein.", "Saves space; the Dock appears at the screen edge. Sign out and back in if needed."}},
		{"mac.dock.magnification", "workspace", "com.apple.dock", "magnification", "bool", "false", Text{"Dock-Vergrößerung aus", "Disable Dock magnification"}, Text{"Dock-Symbole bleiben beim Darüberfahren gleich groß. Ab- und Anmeldung kann nötig sein.", "Dock icons stay the same size on hover. Sign out and back in if needed."}},
		{"mac.dock.recents", "workspace", "com.apple.dock", "show-recents", "bool", "false", Text{"Zuletzt verwendete Apps im Dock ausblenden", "Hide recent apps in Dock"}, Text{"Entfernt nur den Bereich mit zuletzt verwendeten Apps. Ab- und Anmeldung kann nötig sein.", "Hides only the recent-apps section. Sign out and back in if needed."}},
		{"mac.dock.animation", "motion", "com.apple.dock", "launchanim", "bool", "false", Text{"Dock-Startanimation reduzieren", "Reduce Dock launch animation"}, Text{"App-Symbole springen beim Start nicht mehr. Ab- und Anmeldung kann nötig sein.", "App icons no longer bounce on launch. Sign out and back in if needed."}},
		{"mac.finder.extensions", "files", "NSGlobalDomain", "AppleShowAllExtensions", "bool", "true", Text{"Alle Dateiendungen anzeigen", "Show all file extensions"}, Text{"Dateitypen sind leichter erkennbar; Endungen beim Umbenennen erhalten. Finder erneut öffnen oder anmelden.", "Makes file types easier to recognize; preserve extensions when renaming. Reopen Finder or sign in again."}},
		{"mac.finder.statusbar", "files", "com.apple.finder", "ShowStatusBar", "bool", "true", Text{"Finder-Statusleiste anzeigen", "Show Finder status bar"}, Text{"Zeigt Objektzahl und verfügbaren Speicher. Finder erneut öffnen oder anmelden.", "Shows item count and available space. Reopen Finder or sign in again."}},
		{"mac.finder.pathbar", "files", "com.apple.finder", "ShowPathbar", "bool", "true", Text{"Finder-Pfadleiste anzeigen", "Show Finder path bar"}, Text{"Zeigt den Ordnerpfad am Fensterrand. Finder erneut öffnen oder anmelden.", "Shows the folder path at the edge of the window. Reopen Finder or sign in again."}},
		{"mac.finder.hidden", "files", "com.apple.finder", "AppleShowAllFiles", "bool", "true", Text{"Versteckte Dateien anzeigen", "Show hidden files"}, Text{"Zeigt zusätzliche System- und Konfigurationsdateien; vorsichtig bearbeiten. Finder erneut öffnen oder anmelden.", "Shows additional system and configuration files; edit carefully. Reopen Finder or sign in again."}},
		{"mac.finder.warnings", "files", "com.apple.finder", "FXEnableExtensionChangeWarning", "bool", "true", Text{"Warnung bei Endungsänderung", "Warn on extension changes"}, Text{"Fragt vor Änderungen der Dateiendung nach. Finder erneut öffnen oder anmelden.", "Asks before changing a file extension. Reopen Finder or sign in again."}},
		{"mac.screenshot.shadow", "workspace", "com.apple.screencapture", "disable-shadow", "bool", "true", Text{"Fenster-Screenshots ohne Schatten", "Window screenshots without shadows"}, Text{"Fensteraufnahmen erhalten keinen dekorativen Schatten; vorhandene Bilder bleiben unverändert.", "Window captures omit the decorative shadow; existing images are unchanged."}},
		{"mac.screenshot.format", "workspace", "com.apple.screencapture", "type", "string", "png", Text{"Screenshots als PNG", "Save screenshots as PNG"}, Text{"PNG ist verlustfrei, kann aber größere Dateien erzeugen.", "PNG is lossless but can produce larger files."}},
		{"mac.keyboard.fullaccess", "input", "NSGlobalDomain", "AppleKeyboardUIMode", "int", "3", Text{"Tastaturnavigation erweitern", "Expand keyboard navigation"}, Text{"Ermöglicht Tastaturnavigation für weitere Bedienelemente; Apps müssen dies unterstützen. Erneute Anmeldung kann nötig sein.", "Enables keyboard navigation for more controls where apps support it. Signing in again may be necessary."}},
		{"mac.finder.desktop", "focus", "com.apple.finder", "CreateDesktop", "bool", "false", Text{"Dateisymbole auf Schreibtisch ausblenden", "Hide desktop file icons"}, Text{"Blendet Schreibtischsymbole aus, löscht keine Dateien. Finder erneut öffnen oder anmelden.", "Hides desktop icons without deleting files. Reopen Finder or sign in again."}},
		{"mac.screenshot.thumbnail", "privacy", "com.apple.screencapture", "show-thumbnail", "bool", "false", Text{"Screenshot-Vorschau ausblenden", "Hide screenshot thumbnail"}, Text{"Unterdrückt die schwebende Vorschau; direktes Bearbeiten darüber entfällt.", "Hides the floating thumbnail; editing through that preview is unavailable."}},
		{"mac.finder.hard-drives", "workspace", "com.apple.finder", "ShowHardDrivesOnDesktop", "bool", "true", Text{"Interne Laufwerke auf Schreibtisch", "Show internal drives on desktop"}, Text{"Zeigt interne Laufwerke als Symbole, sofern Schreibtischsymbole aktiviert sind; Finder ggf. erneut öffnen.", "Shows internal drive icons when desktop icons are enabled; reopen Finder if needed."}},
		{"mac.finder.external-drives", "workspace", "com.apple.finder", "ShowExternalHardDrivesOnDesktop", "bool", "true", Text{"Externe Laufwerke auf Schreibtisch", "Show external drives on desktop"}, Text{"Zeigt externe Laufwerke als Symbole, sofern Schreibtischsymbole aktiviert sind; Finder ggf. erneut öffnen.", "Shows external drive icons when desktop icons are enabled; reopen Finder if needed."}},
		{"mac.finder.removable-media", "workspace", "com.apple.finder", "ShowRemovableMediaOnDesktop", "bool", "true", Text{"Wechselmedien auf Schreibtisch", "Show removable media on desktop"}, Text{"Zeigt unterstützte Wechselmedien, sofern Schreibtischsymbole aktiviert sind; Finder ggf. erneut öffnen.", "Shows supported removable media when desktop icons are enabled; reopen Finder if needed."}},
		{"mac.finder.mounted-servers", "workspace", "com.apple.finder", "ShowMountedServersOnDesktop", "bool", "true", Text{"Verbundene Server auf Schreibtisch", "Show connected servers on desktop"}, Text{"Zeigt verbundene Server bei aktivierten Schreibtischsymbolen; Servernamen können sichtbar werden. Finder ggf. erneut öffnen.", "Shows connected servers when desktop icons are enabled and may expose server names. Reopen Finder if needed."}},
		{"mac.finder.search-current", "files", "com.apple.finder", "FXDefaultSearchScope", "string", "SCcf", Text{"Finder-Suche im aktuellen Ordner", "Search the current folder in Finder"}, Text{"Eine neue Suche beginnt im aktuellen Ordner statt auf dem ganzen Mac; der Bereich bleibt änderbar. Finder ggf. erneut öffnen.", "New searches start in the current folder instead of the whole Mac; the scope remains adjustable. Reopen Finder if needed."}},
		{"mac.finder.folders-first", "files", "com.apple.finder", "_FXSortFoldersFirst", "bool", "true", Text{"Ordner zuerst sortieren", "Sort folders first"}, Text{"Finder sortiert Ordner in unterstützten Ansichten vor Dateien. Finder ggf. erneut öffnen.", "Finder sorts folders before files in supported views. Reopen Finder if needed."}},
		{"mac.finder.title-path", "files", "com.apple.finder", "_FXShowPosixPathInTitle", "bool", "true", Text{"Vollen Pfad im Finder-Titel zeigen", "Show full path in Finder title"}, Text{"Zeigt den Pfad im Fenstertitel und kann persönliche Ordnernamen sichtbar machen. Finder ggf. erneut öffnen.", "Shows the path in the window title and may expose personal folder names. Reopen Finder if needed."}},
		{"mac.finder.trash-warning", "files", "com.apple.finder", "WarnOnEmptyTrash", "bool", "true", Text{"Vor Papierkorb-Leerung warnen", "Warn before emptying Trash"}, Text{"Fordert vor dem Leeren des Papierkorbs eine Bestätigung an. Finder ggf. erneut öffnen.", "Requests confirmation before emptying Trash. Reopen Finder if needed."}},
		{"mac.finder.list-view", "files", "com.apple.finder", "FXPreferredViewStyle", "string", "Nlsv", Text{"Finder-Listenansicht bevorzugen", "Prefer Finder list view"}, Text{"Legt die Listenansicht als bevorzugten Finder-Stil fest; einzelne Ordner können eigene Ansichten behalten. Finder ggf. erneut öffnen.", "Sets list view as the preferred Finder style; individual folders may retain their own views. Reopen Finder if needed."}},
		{"mac.finder.recent-tags", "focus", "com.apple.finder", "ShowRecentTags", "bool", "false", Text{"Zuletzt verwendete Tags ausblenden", "Hide recent tags"}, Text{"Blendet den Bereich für zuletzt verwendete Tags im Finder aus. Finder ggf. erneut öffnen.", "Hides the recent-tags section in Finder. Reopen Finder if needed."}},
		{"mac.dock.left", "workspace", "com.apple.dock", "orientation", "string", "left", Text{"Dock links anzeigen", "Place Dock on the left"}, Text{"Platziert das Dock links statt an der bisherigen Bildschirmkante. Erneute Anmeldung kann nötig sein.", "Places the Dock on the left instead of its previous edge. Signing in again may be necessary."}},
		{"mac.dock.minimize-app", "workspace", "com.apple.dock", "minimize-to-application", "bool", "true", Text{"Fenster im App-Symbol minimieren", "Minimize windows into app icons"}, Text{"Minimierte Fenster erscheinen im App-Symbol statt einzeln im Dock. Erneute Anmeldung kann nötig sein.", "Minimized windows use the app icon instead of separate Dock icons. Signing in again may be necessary."}},
		{"mac.dock.indicators", "workspace", "com.apple.dock", "show-process-indicators", "bool", "true", Text{"Laufende Apps im Dock markieren", "Mark running apps in Dock"}, Text{"Zeigt eine Markierung für laufende Apps. Erneute Anmeldung kann nötig sein.", "Shows an indicator for running apps. Signing in again may be necessary."}},
		{"mac.dock.scale-effect", "motion", "com.apple.dock", "mineffect", "string", "scale", Text{"Skalieren beim Minimieren", "Use scale effect when minimizing"}, Text{"Verwendet den Skalierungseffekt statt der bisherigen Dock-Minimieranimation. Erneute Anmeldung kann nötig sein.", "Uses the scale effect instead of the previous Dock minimize animation. Signing in again may be necessary."}},
		{"mac.input.key-repeat", "input", "NSGlobalDomain", "ApplePressAndHoldEnabled", "bool", "false", Text{"Tastenwiederholung statt Akzentmenü", "Repeat keys instead of accent menu"}, Text{"Langes Drücken unterstützt Tastenwiederholung statt Akzentmenü in kompatiblen Apps. Betroffene Apps ggf. neu öffnen.", "Holding a key can repeat it instead of opening the accent menu in compatible apps. Reopen affected apps if needed."}},
		{"mac.input.no-autocorrect", "input", "NSGlobalDomain", "NSAutomaticSpellingCorrectionEnabled", "bool", "false", Text{"Automatische Rechtschreibkorrektur aus", "Disable automatic spelling correction"}, Text{"Unterstützte Apps ersetzen Wörter nicht mehr automatisch; Rechtschreibprüfung kann bestehen bleiben. Apps ggf. neu öffnen.", "Supported apps stop automatically replacing words; spell checking may remain. Reopen apps if needed."}},
		{"mac.input.no-auto-capital", "input", "NSGlobalDomain", "NSAutomaticCapitalizationEnabled", "bool", "false", Text{"Automatische Großschreibung aus", "Disable automatic capitalization"}, Text{"Unterstützte Apps schreiben Satzanfänge nicht mehr automatisch groß. Apps ggf. neu öffnen.", "Supported apps stop automatically capitalizing sentence beginnings. Reopen apps if needed."}},
		{"mac.input.no-double-space-period", "input", "NSGlobalDomain", "NSAutomaticPeriodSubstitutionEnabled", "bool", "false", Text{"Punkt bei doppeltem Leerzeichen aus", "Disable double-space period"}, Text{"Unterstützte Apps ersetzen zwei Leerzeichen nicht automatisch durch einen Punkt. Apps ggf. neu öffnen.", "Supported apps stop automatically replacing two spaces with a period. Reopen apps if needed."}},
		{"mac.spaces.keep-order", "workspace", "com.apple.dock", "mru-spaces", "bool", "false", Text{"Schreibtische in Reihenfolge behalten", "Keep Spaces in order"}, Text{"Verhindert das automatische Umsortieren nach letzter Nutzung. Erneute Anmeldung kann nötig sein.", "Stops automatic reordering by recent use. Signing in again may be necessary."}},
		{"mac.dock.scroll-open", "workspace", "com.apple.dock", "scroll-to-open", "bool", "true", Text{"App-Fenster per Scrollen im Dock", "Scroll over Dock icons to show windows"}, Text{"Scrollen über einem Dock-Symbol zeigt App-Fenster oder öffnet einen Stapel. Erneute Anmeldung kann nötig sein.", "Scrolling over a Dock icon shows app windows or opens a stack. Signing in again may be necessary."}},
		{"mac.dock.small-icons", "workspace", "com.apple.dock", "tilesize", "int", "36", Text{"Kleinere Dock-Symbole", "Smaller Dock icons"}, Text{"Setzt die Symbolgröße auf 36 Pixel; Symbole werden kleiner. Erneute Anmeldung kann nötig sein.", "Sets icon size to 36 pixels, making icons smaller. Signing in again may be necessary."}},
		{"mac.workspace.keep-windows", "workspace", "NSGlobalDomain", "NSQuitAlwaysKeepsWindows", "bool", "true", Text{"Fenster beim Beenden merken", "Remember windows when quitting"}, Text{"Unterstützte Apps können Fenster beim nächsten Öffnen wiederherstellen. Erneute Anmeldung kann nötig sein.", "Supported apps can restore windows when reopened. Signing in again may be necessary."}},
		{"mac.screenshot.date", "privacy", "com.apple.screencapture", "include-date", "bool", "false", Text{"Datum im Screenshot-Namen ausblenden", "Hide date in screenshot filenames"}, Text{"Neue Dateinamen enthalten kein Aufnahmedatum; Nummern können folgen. Für neuere macOS-Versionen Wirkung prüfen.", "New filenames omit the capture date; numbers may be appended. Check behavior on newer macOS versions."}},
		{"mac.finder.desktop-folders-first", "files", "com.apple.finder", "_FXSortFoldersFirstOnDesktop", "bool", "true", Text{"Schreibtischordner zuerst sortieren", "Sort desktop folders first"}, Text{"Ordner können beim Sortieren zuerst erscheinen; Finder ggf. erneut öffnen. Wirkung auf neueren macOS-Versionen prüfen.", "Folders can appear first when sorting; reopen Finder if needed. Check behavior on newer macOS versions."}},
		{"mac.finder.column-autosize", "files", "com.apple.finder", "_FXEnableColumnAutoSizing", "bool", "true", Text{"Finder-Spalten automatisch anpassen", "Automatically size Finder columns"}, Text{"Passt Spalten an sichtbare Namen an; laut Quelle für macOS 26 geprüft. Finder ggf. erneut öffnen.", "Fits columns to visible names; source reports testing on macOS 26. Reopen Finder if needed."}},
		{"mac.textedit.plain-text", "files", "com.apple.TextEdit", "RichText", "bool", "false", Text{"TextEdit: neue Dokumente als Text", "TextEdit: plain-text new documents"}, Text{"Neue TextEdit-Dokumente starten ohne Formatierung. Bestehende Dokumente bleiben unverändert; App ggf. erneut öffnen. Wirkung auf neueren macOS-Versionen prüfen.", "New TextEdit documents start without formatting. Existing documents are unchanged; reopen the app if needed. Check behavior on newer macOS versions."}},
		{"mac.textedit.straight-quotes", "input", "com.apple.TextEdit", "SmartQuotes", "bool", "false", Text{"TextEdit: gerade Anführungszeichen", "TextEdit: straight quotation marks"}, Text{"TextEdit ersetzt eingegebene Anführungszeichen nicht automatisch. App ggf. erneut öffnen; Wirkung auf neueren macOS-Versionen prüfen.", "TextEdit stops automatically converting typed quotation marks. Reopen the app if needed; check behavior on newer macOS versions."}},
		{"mac.activity.refresh-two-seconds", "workspace", "com.apple.ActivityMonitor", "UpdatePeriod", "int", "2", Text{"Aktivitätsanzeige: alle zwei Sekunden", "Activity Monitor: refresh every two seconds"}, Text{"Aktualisiert die Anzeige häufiger und kann etwas mehr Ressourcen verbrauchen. App ggf. erneut öffnen; Wirkung auf neueren macOS-Versionen prüfen.", "Refreshes the display more often and may use slightly more resources. Reopen the app if needed; check behavior on newer macOS versions."}},
		{"mac.spaces.group-apps", "workspace", "com.apple.dock", "expose-group-apps", "bool", "true", Text{"Mission Control: Fenster nach App gruppieren", "Mission Control: group windows by app"}, Text{"Ordnet Fenster in Mission Control nach Anwendung; erneute Anmeldung kann nötig sein. Wirkung auf neueren macOS-Versionen prüfen.", "Groups windows by application in Mission Control; signing in again may be necessary. Check behavior on newer macOS versions."}},
	}
	out := make([]Setting, 0, len(prefs))
	for _, spec := range prefs {
		p := spec
		out = append(out, Setting{ID: p.id, Group: p.group, Name: p.name, Detail: p.detail, Target: State{Value: p.value, Present: true}, Read: func(ctx context.Context) (State, error) { return macRead(ctx, p) }, Write: func(ctx context.Context, s State) error { return macWrite(ctx, p, s) }})
	}
	return out
}
