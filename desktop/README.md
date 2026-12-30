# TGF Tuning Pack 5.0 · Linux & macOS

[Deutsch](#deutsch) · [English](#english)

## Deutsch

Für den Desktop gibt es einen geführten Einstieg und die freie Auswahl einzelner Einstellungen. Die Übersicht zeigt Systemdaten und Hinweise. Das Programm öffnet die Oberfläche im Standardbrowser auf diesem Rechner. Es benötigt weder einen Cloud-Zugang noch Administratorrechte.

- **Linux** · Entpacke das Archiv für x86-64 oder ARM64 und starte `./tgf5` im entpackten Ordner. GNOME benötigt GSettings, dconf und eine D-Bus-Sitzung, Plasma 6 die KDE-Konfigurationswerkzeuge. Das Energieprofil benötigt powerprofilesctl. Fehlende Werkzeuge sperren die jeweilige Option.
- **macOS** · Entpacke die ZIP für Apple Silicon oder Intel und öffne die App. Diese Ausgabe hat keine Apple-Notarisierung. macOS kann den Start blockieren. Finder und Dock lesen einige Änderungen erst nach dem erneuten Anmelden.
- **Prüfen** · Wähle ein Profil oder einzelne Optionen aus. Die Vorschau vergleicht den gespeicherten Wert mit dem Zielwert. „Systemvorgabe“ bedeutet, dass kein eigener Wert gespeichert ist. Bestätige erst nach der Prüfung. Profile lassen sich als JSON teilen. Sie enthalten nur bekannte Kennungen derselben Plattform. Ein Import startet keine Änderung.
- **Rücknahme** · Das Programm sichert Werte vor dem Schreiben im Konfigurationsordner des Benutzers. Es liest sie nach jedem Schritt erneut. Bei einer Abweichung wird angehalten. Nimm die letzte Sitzung zuerst zurück. Fremd geänderte Werte bleiben unangetastet. Eine Rücknahme stellt Einstellungen wieder her, keine bereits gelöschten Verläufe oder Dateien.
- **Messen** · CPU, Speicher, Schreibtest und DNS starten einzeln. Für Vorher/Nachher denselben Test unter vergleichbaren Bedingungen wiederholen. Nur der DNS-Test kontaktiert externe Resolver. Vor dem Start werden Anbieter und Abfragedomains angezeigt. Es werden keine DNS-Einstellungen verändert.
- **Spielanalyse** · Unter Benchmarks lassen sich zwei vorhandene CSV-Dateien mit Framezeiten in Millisekunden vergleichen. Pro Datei eine Reihe mit maximal 32 MiB. Die Spalten FrameTime und MsBetweenPresents werden getrennt ausgewertet. Die langsamsten 1 % bzw. 0,1 % der Frames bestimmen die Low-FPS. Die Dateien bleiben im Browser.
- **Beenden** · „Beenden“ in der Kopfzeile stoppt den lokalen Prozess. Das Schließen des Browser-Tabs allein beendet ihn nicht sofort.

## English

Extract the Linux archive and run `./tgf5`, or unpack the macOS ZIP and open the app. Choose the build matching your CPU. The macOS app has not been notarized by Apple and may be blocked. No cloud account or elevation is required. The dashboard opens in your browser and connects to this computer only.

Choose **EN** in the header. Check the system report, pick a guided profile or individual settings, review the saved values and confirm. A system default means there is no explicit user override. Importing a profile selects known IDs for review without making changes. Undo starts with the latest session and stops on external changes. Restoring a preference cannot bring back deleted history. Some macOS preferences need a new login. On Linux, settings depend on the desktop and installed tools.

Run CPU, memory, disk and DNS measurements separately. Repeat a test under comparable conditions for a before/after comparison. Only the optional DNS test sends public domain lookups to external resolvers. It does not change your DNS configuration. Under Benchmarks, compare two single-series CSV files with FrameTime or MsBetweenPresents in milliseconds. Files stay in your browser. Select **Quit** to stop the local process.

## Entwicklung / Development

Go 1.24+ · standard library only. From `desktop/` run `go test ./...`, `go vet ./...`, then `go build -o tgf5 .`. The desktop app is separate from the Windows launcher. Windows registry edits, WinUtil actions, DirectX benchmarks and online leaderboard uploads are outside the desktop catalog. Results from these tests should not be mixed with Windows scores.

The local process serves embedded files, serializes operations and stores a journal before changing settings. `inspect` collects local diagnostics, `measure` runs explicit measurements, and `tuning` contains OS-specific preferences and verified recovery. The browser never supplies commands or desired values.
