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
	}
	out := make([]Setting, 0, len(prefs))
	for _, spec := range prefs {
		p := spec
		out = append(out, Setting{ID: p.id, Group: p.group, Name: p.name, Detail: p.detail, Target: State{Value: p.value, Present: true}, Read: func(ctx context.Context) (State, error) { return macRead(ctx, p) }, Write: func(ctx context.Context, s State) error { return macWrite(ctx, p, s) }})
	}
	return out
}
