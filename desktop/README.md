# TGF Tuning Pack 5.0.2 · Linux & macOS

[Deutsch](#deutsch) · [English](#english)

## Deutsch

### Programmupdates

Ab 5.0.2 prüft TGF beim Start höchstens alle zwölf Stunden das aktuelle stabile GitHub-Release. Unter **Updates** lässt sich die Suche jederzeit starten oder abschalten. **Später** verschiebt den Hinweis um 24 Stunden. **Jetzt aktualisieren** lädt das passende Paket, prüft die signierte Dateiliste und die Prüfsumme und startet die neue Oberfläche. Erst wenn das Fenster seine Daten geladen hat, wechselt der aktive Stand. Behalte den ursprünglichen Starter für vorhandene Verknüpfungen. Deine Einstellungen, Rücknahmen und Freigabebelege bleiben im TGF5-Konfigurationsordner. Die Versionsprüfung überträgt keine Profile oder Messergebnisse.

Bei älteren Ausgaben ist einmalig der Download von 5.0.2 oder neuer nötig. Die Signatur der Dateiliste ist unabhängig von der macOS-Notarisierung.

Für den Desktop gibt es einen geführten Einstieg und die freie Auswahl einzelner Einstellungen. Die Übersicht zeigt Systemdaten und Hinweise. Die Oberfläche läuft in einem eigenen TGF-Fenster auf diesem Rechner. Starte das Programm im eigenen Konto ohne sudo. Für Paketänderungen kann eine lokale Systemfreigabe erforderlich sein.

Der Katalog enthält 56 Linux- und 43 macOS-Einstellungen. Sichtbar sind die auf deinem Gerät verfügbaren Optionen. Unter Linux kannst du zum Beispiel Listenansicht, Zeitanzeige und Ziehen in GNOME Dateien oder die geteilte Ansicht und Tab-Leiste in Dolphin anpassen. Unter macOS stehen unter anderem Dock-Größe, Spaces-Reihenfolge und das Standardformat von TextEdit zur Wahl.

Beim Entfernen einer Homebrew-Formel erfasst die Bestätigung alle installierten Versionen dieses Pakets. Abhängige Programme können das Entfernen verhindern. Hinweise zu den [Paket- und Energieprofiltests](vm/README.md) erklären, was die VM-Prüfungen belegen.

- **Linux** · Entpacke das Archiv für x86-64 oder ARM64 und starte `./tgf5` im entpackten Ordner. Lass `tgf5-view` neben der Programmdatei liegen. Das Fenster benötigt GTK 3 und WebKitGTK 4.1 ab 2.40 (unter Debian und Ubuntu `libwebkit2gtk-4.1-0`). GNOME benötigt GSettings, dconf und eine D-Bus-Sitzung, Plasma 6 die KDE-Konfigurationswerkzeuge. Das Energieprofil benötigt powerprofilesctl. Fehlende Werkzeuge sperren die jeweilige Option.
- **macOS** · Entpacke die ZIP für Apple Silicon oder Intel und öffne die App. Diese Ausgabe hat keine Apple-Notarisierung. macOS kann den Start blockieren. Finder und Dock lesen einige Änderungen erst nach dem erneuten Anmelden.
- **Prüfen** · Wähle ein Profil oder einzelne Optionen aus. Die Vorschau vergleicht den gespeicherten Wert mit dem Zielwert. „Systemvorgabe“ bedeutet, dass kein eigener Wert gespeichert ist. Bestätige erst nach der Prüfung. Profile lassen sich als JSON teilen. Sie enthalten nur bekannte Kennungen derselben Plattform. Ein Import startet keine Änderung.
- **Rücknahme** · Das Programm sichert Werte vor dem Schreiben im Konfigurationsordner des Benutzers. Es liest sie nach jedem Schritt erneut. Bei einer Abweichung wird angehalten. Nimm die letzte Sitzung zuerst zurück. Fremd geänderte Werte bleiben unangetastet. Eine Rücknahme stellt Einstellungen wieder her, keine bereits gelöschten Verläufe oder Dateien.
- **Messen** · CPU, Speicher, Schreibtest und DNS starten einzeln. Für Vorher/Nachher denselben Test unter vergleichbaren Bedingungen wiederholen. Nur der DNS-Test kontaktiert externe Resolver. Vor dem Start werden Anbieter und Abfragedomains angezeigt. Es werden keine DNS-Einstellungen verändert.
- **Spielanalyse** · Unter Benchmarks lassen sich zwei vorhandene CSV-Dateien mit Framezeiten in Millisekunden vergleichen. Pro Datei eine Reihe mit maximal 32 MiB. Die Spalten FrameTime und MsBetweenPresents werden getrennt ausgewertet. Die langsamsten 1 % bzw. 0,1 % der Frames bestimmen die Low-FPS. Die Dateien bleiben im TGF-Fenster.
- **Toplisten** · Wähle CPU, RAM, Laufwerk, DNS oder Profile und lade 7 Tage, 30 Tage oder alle Einträge. Nur bestätigte Freigaben senden dein Pseudonym, die Plattform und das ausgewählte Ergebnis mit Stichprobenzahl und ggf. DNS-Anbieter an thegeekfreaks.de. Für Profile kommen der Profilname und die ausgewählten Einstellungskennungen hinzu. Profile lassen sich auch einzeln veröffentlichen. Die Liste zeigt Selbstauskünfte. Ausgewählte Einstellungen müssen beim Test nicht aktiv gewesen sein.
- **Freigaben löschen** · Unter „Meine Freigaben“ die lokalen Belege laden und den Eintrag löschen. Bewahre das private Verzeichnis TGF5/community im Konfigurationsordner auf. Ein Verbindungsabbruch kann einen Beleg hinterlassen. Vor dem erneuten Senden zuerst die Liste und den Beleg prüfen.
- **Pakete** · Auf Debian und Ubuntu mit APT und pkexec sowie unter macOS mit vorhandenem Homebrew kannst du den Bestand von 32 Werkzeugen prüfen, installieren, aktualisieren oder einzelne Pakete entfernen. Paketmanager kontaktieren externe Quellen und können Abhängigkeiten installieren. Eine Änderung ist über die Tweak-Rücknahme nicht rückgängig zu machen.
- **Beenden** · Schließe das Fenster oder wähle „Beenden“. Eine laufende Paketänderung darf noch fertig werden.

## English

### Application updates

Starting with 5.0.2, TGF checks the latest stable GitHub release at startup at most once every 12 hours. Select **Updates** to check manually or turn automatic checks off. **Later** pauses the reminder for 24 hours. **Update now** downloads the matching package, verifies the signed manifest and file digest, and starts the new window. The switch is committed only when that window has loaded its data. Keep the original launcher for existing shortcuts. Settings, undo history and sharing receipts remain in the TGF5 configuration folder. Update checks send no profile or benchmark results.

Older builds require a one-time download of 5.0.2 or newer. The manifest signature is independent of macOS notarization.

The catalog contains 56 Linux and 43 macOS settings. Available choices depend on your desktop and installed software. New options include list views and navigation in GNOME Files, panels and tabs in Dolphin, and Dock size, Spaces ordering and TextEdit defaults on macOS. Removing a Homebrew formula covers all its installed versions. Dependency checks still apply.

Extract the Linux archive and run `./tgf5`, or unpack the macOS ZIP and open the app. Choose the build matching your CPU. The macOS app has not been notarized by Apple and may be blocked. Run as a normal user without sudo. Package operations may require local authorization. TGF opens its own local window. On Linux, keep `tgf5-view` next to `tgf5` and install GTK 3 and WebKitGTK 4.1 version 2.40 or later (`libwebkit2gtk-4.1-0` on Debian or Ubuntu).

Choose **EN** in the header. Check the system report, pick a guided profile or individual settings, review the saved values and confirm. A system default means there is no explicit user override. Importing a profile selects known IDs for review without making changes. Undo starts with the latest session and stops on external changes. Restoring a preference cannot bring back deleted history. Some macOS preferences need a new login. On Linux, settings depend on the desktop and installed tools.

Run CPU, memory, disk and DNS measurements separately. Repeat a test under comparable conditions for a before/after comparison. Only the optional DNS test sends public domain lookups to external resolvers. It does not change your DNS configuration. Under Benchmarks, compare two single-series CSV files with FrameTime or MsBetweenPresents in milliseconds. Files stay in TGF. Close the window or choose **Quit** to stop the local process. A package operation in progress is allowed to finish.

**Leaderboards** · Load the CPU, RAM, disk, DNS or profiles board for the last week, month or all time. Sharing publishes your alias, platform, result, sample count and DNS provider where relevant on thegeekfreaks.de. Optionally add a profile name and selected setting IDs, or share just the profile. Scores are self-reported. A profile describes a selection and does not prove which settings were active during a test. Review compatible profiles locally before applying them. Keep the private TGF5/community folder under your configuration directory to delete your entries from **My shares**. After a connection failure, check your receipts before resubmitting.

**Packages** · Manage 32 tools through APT and pkexec on Debian or Ubuntu, or existing Homebrew on macOS. Packages and dependencies can be downloaded from external sources. Package changes are outside tweak recovery.

## Entwicklung / Development

From `desktop/` use Go 1.24+ to run `go test ./...`, `go vet ./...` and `bash pack.sh ../dist`. The packager also builds the app window with Clang and Cocoa/WebKit on macOS, or `cc`, `pkg-config` and the WebKitGTK 4.1 development files on Linux. The launcher checks the embedded digest of its companion executable before sending the local session over a pipe. The `-window-check` flag starts the UI and exits after reading system, options and history. `-no-browser` remains available for local API tests only. Never share the session URL. The desktop app is separate from the Windows launcher. Windows registry edits, WinUtil actions and DirectX benchmarks are outside the desktop catalog. Results from these tests should not be mixed with Windows scores.

The local process serves embedded files, serializes operations and stores a journal before changing settings. `inspect` collects local diagnostics, `measure` runs explicit measurements, and `tuning` contains OS-specific preferences and verified recovery. `packages` manages the fixed package catalog. `community` handles leaderboard access and removal receipts. The window supplies selections. The engine resolves commands and allowed values locally.
