# Changelog

## 5.0.2 · 01.01.2027

- **Updates im Programm.** Windows, Linux und macOS prüfen neue stabile GitHub-Releases. Du bestätigst die Installation in der App. Der Updater prüft die signierte Dateiliste und die Prüfsumme des passenden Pakets. Nutzer von 5.0 oder 5.0.1 laden einmal die neue Ausgabe.
- **Windows einrichten.** 42 Profile, 245 WinGet-Pakete und 222 Zuordnungen zu Chocolatey. Der integrierte Offline-Konfigurator bietet 653 Registry-Aktionen an. Sieben Ablaufvorlagen kombinieren einzeln prüfbare Schritte. Eigene Abläufe können mit einem Setup-Plan beginnen.
- **Mehr Kontrolle.** 61 Desktop-Einstellungen, 34 Browser-Richtlinien und ein Leser für Datenschutzprofile. Hardware prüfen zeigt BIOS, UEFI, TPM und Sensordaten. Die RAM-Schalter sichern den ursprünglichen Zustand. Der dynamische Priority Boost gilt für ein einzeln ausgewähltes Programm.
- **CPU vergleichen.** Bis zu 24 Messberichte lassen sich gemeinsam öffnen. TGF berechnet die Mediane aus den Einzelwerten und zeigt die Streuung sowie den Abstand der beiden Kontrollwerte.
- **Netzwerk.** 36 UDP-Profile, 17 HTTPS-Ziele und 13 TLS-Ziele. Bei der automatischen DNS-Auswahl zählen Haupt- und Ersatzserver. Adapterbündelung ist auf unterstützte Server und geeignete Netzwerkanschlüsse beschränkt.
- **Rücknahme.** Windows kann gleichzeitig unterschiedliche Versionen einer App für mehrere Konten führen. Die Rücknahme prüft das ursprüngliche Bundle, die registrierten Pakete und die Bereitstellung. Für 31 App-Einträge steht bei fehlender Registrierung die Neuinstallation per Microsoft Store zur Verfügung. Persönliche App-Daten gehören nicht zur Paketsicherung.
- **Programmfenster.** Übersicht, Schnellaktionen, schmale Fenster und Sprachwechsel wurden überarbeitet. Die Anleitungen und der Funktionsvergleich liegen auf Deutsch und Englisch vor.

## 5.0.1 · 01.01.2027

- **Windows** hat einen integrierten Offline-Konfigurator mit Zielsystemwahl, Konfliktprüfung und JSON-Transfer. Der Setup-Plan prüft den gespeicherten Stand erneut. Hilfe und Beitragslinks bleiben in TGF.
- **Linux und macOS** öffnen eigene Programmfenster. Die Eingabe und Ausgabe von Dateien läuft über Systemdialoge. Der Launcher prüft die Fensterkomponente vor dem Start.
- **Profile** umfassen 38 Vorlagen, darunter 16 geführte Ziele mit 19 freiwilligen Fragen. Doppelte Explorer-Ziele wurden entfernt. Windows 10 unterstützt die Mauszeigeroption für Aufnahmen und die Gruppierung zusätzlicher Taskleisten.
- **Energie** bietet einen befristeten Wachmodus, planabhängigen Leerlaufwechsel, sechs Prozessorvorlagen, eigene Werte und kontrollierte Messungen mit Rücknahme.
- **Benchmark** vergleicht bei fehlender Hardware-GPU vier vollständige Komponenten lokal. Der optionale Profilabgleich prüft Registry-Ziele vor und nach der Messung. Ohne Hardware-GPU gibt es keine Gesamtwertung.
- **Windows-Optionen** ergänzen 25 App-Richtlinien und 22 Optionen für Suche, Speicher, Anmeldung und Synchronisierung. Prüfbelege behalten ihr eigenes Datum.
- **Diagnose** ergänzt Dateivergleich, Dateisperren, Startzeitverlauf, Zeitmarkierungen und Verzögerungen aus den Windows-Ereignissen 100 bis 110.

[Vergleich und Testergebnisse](docs/Tuner-Vergleich.md) · [Test results in English](docs/Tuner-Vergleich.md#english)

## TGF Tuning Pack 5.0 · 01.01.2027 · main

- Acht originale Alpha-Auswahlen lassen sich im Katalog prüfen. Mehrdeutige Kennungen erfordern eine Auswahl oder werden auf Wunsch übersprungen.
- Direktmodus, geführte Tour, Änderungsjournal und Community-Statistik sind über die Oberfläche erreichbar. Der Assistent für Hyper-V führt durch die Installation und Rücknahme der eigenen Komponenten.
- Smart-Optimierung prüft Wiederherstellungspunkt und freigegebene Ziele. Änderungen an schnellen Ethernet-Adaptern benötigen eine separate Freigabe. Die Adapter-Rücknahme prüft den zuletzt geschriebenen Wert.
- Acht Zusatzwerkzeuge lassen sich lokal suchen und prüfen. Der News-Reiter verwendet die TGF-Website mit lokalem Rückfall. Die englischen Katalogtexte und Screenshots wurden aktualisiert.

## TGF Tuning Pack 5.0 · 31.12.2026

- Werkzeuge öffnen sich im Hauptfenster. **← Übersicht** oder Alt+Pfeil links führt zurück. Werkzeuge mit Administratorrechten erscheinen nach der Windows-Abfrage an derselben Stelle. Ist das Fenster kleiner als das Mindestmaß eines Werkzeugs, lässt sich der Inhalt rollen. Das Eingabelabor behält sein eigenes Fenster.
- Das Zahnrad öffnet Einstellungen im Programm: Sprache, Fensteransicht, Anleitung und Datenordner. Die frühere Ansicht mit eigenen Fenstern bleibt dort wählbar. Der Offline-Konfigurator hat einen eigenen, ausdrücklich beschrifteten Knopf.
- Der DNS-Vergleich nennt nach jeder Messung die drei schnellsten Anbieter mit Median, p95 und Filterzweck, bei drei Filtern zusätzlich den schnellsten ungefilterten. Ein Klick übernimmt einen Anbieter nach Rückfrage. TGF sichert die bisherige Einstellung, liest zurück und prüft die Namensauflösung. Löst kein Testname auf, ist die bisherige Einstellung wieder aktiv.
- **Vorherige DNS wiederherstellen** führt zum Stand vor der ersten Übernahme zurück. Eine zwischenzeitlich von anderer Seite geänderte Einstellung wird nicht überschrieben.
- Liegt neben der portablen EXE schon eine andere Ausgabe, fragt sie nach und benennt deren Programmordner um, statt den Start abzubrechen. Gelöscht wird nichts; Einstellungen und Sicherungen im Benutzerprofil bleiben erhalten.

## TGF Tuning Pack 5.0 · 30.12.2026

- [Downloads für Windows, Linux und macOS](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0) mit SHA-256-Prüfsummen.
- Linux und macOS haben eigene Kataloge mit 56 bzw. 43 Einstellungen. Die Desktop-Ausgabe bietet Vorschau, Rücknahme, Messverlauf, Framezeitvergleich und Paketverwaltung.
- Getrennte Toplisten für CPU, RAM, Laufwerk, DNS und Profile auf Linux und macOS. Freigegebene Profile lassen sich vor der Übernahme prüfen.
- [128 Pakettests](desktop/vm/versions-5.0.csv) mit Versionswechsel, Installation und Entfernung. Die Tabelle kennzeichnet archivierte Homebrew-Stände.
- [Englische Übersicht](README.en.md) und [Medienpaket](docs/README.md) für alle drei Plattformen.

## TGF Tuning Pack 5.0 · 29.12.2026

- Sprachwechsel für Deutsch und Englisch, englische README und Suche in beiden Sprachen. Die Auswahl bleibt nach dem Neustart erhalten.
- Der Einsteigerweg bietet 15 freiwillige Fragen. Die Empfehlung führt zur Vorschau. Die ersten drei Plätze der Messwertlisten sind farblich und mit Namen markiert.
- DPC- und Interruptzähler, Auswertung von WPA-Einzelereignissen sowie gerätebezogene PCI- und Interrupt-Prüfungen. Keine automatische MSI-Sammeländerung.
- Die App-Warteschlange bietet Installationsort und Versionswahl für einzelne WinGet-Pakete und prüft nach einer Installation das Inventar.
- Verbesserte Rücknahme bei Windows-Features, Erkennung von PowerShell 7 als MSIX, WinGet-Registrierung und Update-Reparatur bei gestoppten Diensten.
- Drei mitgelieferte Plugin-Checklisten und Schutz einer bereits vorhandenen Plugin-Anleitung.


- 50 Hauptkarten, ein gemeinsames Gaming-Center mit separaten Cyberpunk-Berichten und direkte Wege zu DNS, Messungen und Toplisten.
- 22 DNS-Anbieterprofile, 25 Adapterprofile und ein TCP- und UDP-Labor mit 14 einzeln prüfbaren Optionen. Windows und der jeweilige Treiber bestimmen die Verfügbarkeit.
- Community-Listen für System, CPU, DNS und Profile. Geteilte Einstellungen lassen sich lokal prüfen und als TGF-Profil speichern. Die App sichert den Löschschlüssel vor der Übertragung.
- Software-Rendering erhält keine GPU-Punktzahl. Für Systeme ohne Hardware-GPU gibt es eine CPU-Teilwertung.
- WinGet prüft erforderliche Abhängigkeiten und installiert fehlende Laufzeiten vor dem App Installer.
- Die Tweak-Prüfung zeigt 65 bisher gesperrte Alteinträge. Für 58 gibt es zustandsabhängige Einzelaktionen oder Alternativen, für sieben eine Diagnose. Zugänge befinden sich im Dashboard, im Tweak-Katalog und in den Steckbriefen.
- Neue Varianten für Widgets, den OneDrive-Client, OneSyncSvc, die Neuinstallation von Edge und OneDrive sowie die Bereitstellung von Copilot und Microsoft 365.
- Rücknehmbare Ordnersicherung für Razer und Logitech, gezielte Lesesperre für Store-Kataloge und zusätzliche lokale CTT-Profilvariante.
- Der NFS-Neustart berücksichtigt den Redirector-Treiber. Der Update-Reparaturlauf prüft die Dienstzustände und meldet das Ergebnis der anschließenden Updatesuche separat.

- Dashboard im Stil der Tuning-Pack-Seite mit horizontaler Navigation, Systemkarten, Live-Messwerten und Schnellaktionen. Gemeinsame Bedienelemente für die Werkzeugfenster und angepasste klassische Dialoge.
- Drei einzeln rücknehmbare Paint-Richtlinien sowie Prüfungen für Update-Verlauf, Neustartbedarf und WinHTTP-Proxy.
- NFS-Rücknahme prüft die gesicherte Auswahl. Die Edge-Deinstallation berücksichtigt Windows-Sperren und prüft beim direkten Microsoft-Setup zusätzlich den Programmpfad.
- Vergleichsfilter für 20 WinUtil-Funktionen mit eigenen Hinweisen und zur gewählten Option passender Rücknahme.
- Erweiterte Adapter- und Teredo-Optionen, Energieplan-Export vor dem globalen Reset, Update-Reparaturen und NFS-Abfrage.
- Signierte Herstellerdateien rücknehmbar sichern, optionale endgültige Temp-Bereinigung und DISM mit eigener Bestätigung.
- CTT-Profil für PowerShell 7 als geprüfter Offline-Stand, Widgets und KI separat für alle Konten, Statistikfilter und verbesserte Softwareprüfung.

## TGF Tuning Pack 5.0 · 28.12.2026

Diese Ausgabe vereint die bisherigen Entwicklungsschritte unter dem Produktnamen **5.0**. Die früheren Bezeichnungen 5.1 und 5.2 bleiben weiter unten als Entwicklungshistorie erhalten. Katalogkennungen und Journalnamen bleiben kompatibel.

- Eigene Ansicht für 120 WinUtil-Einzelaktionen. Der PC-Umzug öffnet die ausgewählte Funktion. Vorschau, Bestätigung und Rücknahme sind getrennt.
- Ergänzt um die drei AppX-Bereiche, elf DNS-Optionen, Explorer-Ansichtstausch, erweiterte Dienstsicherungen, ACL-Rücknahme und den gezielten NumLock-Zugriff für die Windows-Anmeldung.
- Neuer Einstieg **Einfach starten** mit fünf Schritten, zwölf Profilen, eigener Rücknahme und getrenntem Diagnoseweg bei Abstürzen. Direkter Start mit `-Guide`.
- Sieben App-Profile in der Warteschlange und im Offline-Konfigurator. Vorschau, Auswahl und Filter für bereits erkannte Installationen.
- Vier WinUtil-Vorlagen, ältere gruppierte Exporte und einzeln bestätigte App-Auswahl für das aktuelle Konto. 62 Verweise auf passende Werkzeuge und Systemansichten im PC-Umzug.
- Vergleiche für acht Dienste, Vorschau für temporäre Dateien und Prüfung neuer Wiederherstellungspunkte. Neue Updateoptionen für Treiber, Nutzungszeiten und 365 Tage.
- Im Windows-Abbild kann das geprüfte TGF-Paket zusammen mit dem Setup-Plan hinterlegt werden. `-OpenPlan` lädt den Plan zur Prüfung.
- Rust-Kern für Registry-Zugriffe, Rücklesekontrolle, Live-Messwerte und Framezeitstatistik. Neuer CSV-Import und JSON-Abfrage über `-NativeStatus`.
- Überarbeitete Startseite mit CPU-Verlauf, RAM, Systemlaufwerk und pausierbarer Messung. VM-Vergleich mit zwei Statuskarten. Lokaler Konfigurationstransfer als Text.
- RegBack-Ansicht und NFS-Clientkomponenten, OpenSSH-Status, WinGet-Bestandsabfrage und explizite Übernahme passender Teilziele aus WinUtil.
- Mehrfach genannte Registry-Ziele werden vor dem Schreiben zusammengefasst. Abweichende Werte und alte Sicherungen mit unklarer Zuordnung werden nicht überschrieben.
- Mehrwortsuche, Favoriten, Adminfilter und 30 Windows-Schnellzugriffe. Der Tweak-Steckbrief vergleicht zwei Windows-Systeme inklusive Build und Prüfgrund.
- 12 Richtlinien für Windows, Edge und Brave. Erweiterte Rücknahme für Registry, Energiepläne und einzeln erkannte geplante Aufgaben. Rechte und Stoppfähigkeit laufender Dienste werden vorab geprüft.
- WinUtil-Import für bekannte Apps, exakt zugeordnete Registry- und Feature-Auswahlen. WinGet-Inventar, Updatefilter, kontrollierte Deinstallation und AppX-Neuregistrierung.
- Windows-Setup mit optionaler Antwortdatei und 16 Features. Zeitdienst, WinGet-Diagnose und zusätzliche Reparaturwege.
- Neue WPF-Übersicht mit 44 Werkzeugen, Stichwortsuche und Modulstart.
- Lokaler Konfigurator, Vorschau und SHA-256-gebundene Anwendung über Setup-Plan und Konsole.
- Windows-ISO mit Editionsauswahl, Windows-Features, AppX-Prüfung, Update-Profile und vollständige Zuordnung der 241 App-Einträge aus WinUtil 26.12.13.
- Nutzungsberater, übertragbare Explorer-Einstellungen beim PC-Umzug, Systemvergleich, Sandbox-Dateien und prüfbare VM-Ergebnisse in den Steckbriefen.
- Sechs Varianten geschützter Taskleistenwerte führen zur Windows-Einstellung. Die Konsole trennt beim Anwenden eines Plans Protokoll und JSON.
- 1.694 Katalogkennungen, Qualitätsangaben, gebündelte Dubletten, Sperren für irreführende Aktionen und Auswahl der letzten Sitzung zur Rücknahme.
- Spielprofile und temporärer Boost, Hardware-, Display- und Eingabediagnose, Netzwerk-, Energie- und Autostartwerkzeuge.
- Studio Doctor, Audio- und App-Profile, 3D-Messung, Praxistests, Framezeitspitzen, A/B/A-Test und lokaler Community-Vergleich.

- DNS-Benchmark mit Adaptervergleich, Haupt- und Ersatzservern, A und AAAA, Windows-Kontrolle und lokalem Berichtimport.
- Zusätzliche Windows-Optionen, Frame-Budget im Spielprofil, Laufwerkszähler, verbesserte direkte I/O-Tests und kurzer Aufnahmetest im Zielordner.
- Sicherung der Audiopegel vor dem Laden eines Profils unter Windows PowerShell 5.1 korrigiert.

- Gaming-Check, lesender Stabilitätsverlauf, neue Profile für Sprachchat und Clips, sieben zusätzliche Windows-Anleitungen und ein neuer Game-Bar-Schalter.
- Spielberichte mit Ziel-FPS, Budgetüberschreitungen und Offlinevergleich. Sechs einzeln rücknehmbare Grafikoptionen für Cyberpunk 2077. Keine automatische Spielausführung.
- Korrekturen für Profillisten, Prozesspriorität und die temporäre Zuordnung physischer Kerne. Eine bereits hohe Priorität wird nicht herabgesetzt.

- 16 einzeln rücknehmbare Windows-Optionen, 13 zusätzliche Benutzerrichtlinien und zwei Anleitungen für die neue Start- und Taskleistenansicht.
- Neue Quellennachweise und Sperren für weitere 40 Kennungen mit ungenutzten MMCSS-Werten, Boot-Debugschaltern und pauschalen Effektmasken.
- VRR-Rechner, OBS-Auswertung auch bei Angaben mit Gesamtzahl, erweiterte Adapterdiagnose und Prüfung der Adapteridentität vor dem Anwenden.

- Neue Paketwarteschlange und Offline-PC-Umzug mit WinUtil-Zuordnung. Die Paketmetadaten stammen zum Teil aus WinUtil 26.12.13 unter [MIT-Lizenz](docs/WinUtil-LICENSE.txt).
- Änderungswächter, Konfliktschutz für die Registry-Rücknahme und ein gemeinsamer Dialog für DISM, SFC und die Windows-Problembehandlung.
- Neun zusätzliche Katalogziele und eigene Werkzeuge für 21 Terminaloptionen, acht Eingabewerte, sechs Energieoptionen und fünf Ereignisklänge.

## Entwicklungshistorie

## [5.2.0] - 2026-12-28

- 44 new registry choices and four starter profiles. Build and edition filtering, cross-category selection import/export and quick access to Windows settings.
- Read-only diagnostics include devices, volume health, routes, MTU and DNS. A separate opt-in network test measures round trips, jitter and packet loss.
- Benchmark schema 5 introduces bounded component indices, series of 1, 3 or 5 runs, optional warm-up, worker count, method and hardware validation, distribution summaries and a shareable JSON export.
- Offline PresentMon and CapFrameX frame-time analysis compares two captures with matching application and metric.
- Serialized changes, cross-session target checks and recoverable registry and service snapshots after failed journal writes.

## [5.1.0] - 2026-12-28

- Portable single-file starter with a verified local extraction and a separate ZIP distribution.
- A non-elevated start window supports cross-category selection and a second check before applying or restoring the selection.
- Service state snapshots, separate 5.1 journal, legacy history protection and refusal of conflicting targets.
- Hardware Direct3D 11 compute benchmark, schema 4. Partial results are flagged. The new comparison rejects incompatible measurements.
- Explicit plug-in consent, script signature checks and disabled-by-default installation.

- Read-only profile previews, JSON output and offline catalog checks in both launchers.
- Unique catalog IDs, legacy ID lookup, 5 Explorer preferences, 9 curated profiles and a shorter wizard.
- Explicit WPF selection and confirmation, custom profiles from selections, status and history based on successful journal entries.
- Value snapshots for supported registry changes, classic TGF mouse curves and previous power plan restoration.
- DNS queries with provider-specific addresses and physical default-route selection. Network tuning is no longer an automatic side effect of the starter profile.
- Experimental bulk actions now open a review. Authenticated API writes require a separately configured credential.
- Local Windows build. Elevated live system changes, third-party installers and authenticated online writes require separate validation.

## [5.0.3] - 2026-01-29

### 🔥 Major Features

#### Added
- **🥋 Smart Optimization** - AI-like system analysis with automatic optimal tweaks
  - Full hardware scan (CPU, GPU, RAM, Storage, Network)
  - Software profile detection (Gaming, Creative, Developer)
  - Intelligent tweak selection based on system profile
  - Automatic Hardcore 10GbE activation for high-speed NICs
  - Progress tracking with real-time UI updates
  - Automatic backup creation

- **🔥 Hardcore 10GbE NIC Optimization** - Kernel-level network tweaks
  - Phase 1: WFP Stealth Mode disable, Network Throttling OFF, SystemResponsiveness = 0
  - Phase 2: TCP Stack (Autotuning experimental, Heuristics OFF, ECN, DCA/DDIO, RSS, Timestamps)
  - Phase 3: Per-Interface (TcpAckFrequency=1, TcpDelAckTicks=0, TCPNoDelay=1)
  - Phase 4: Hardware (Receive/Transmit Descriptors maximized, PacketDirect)
  - Automatic registry backup before changes
  - Integrated into Smart Optimization for 10GbE+ NICs

- **🔗 NIC Bonding/Teaming** - Link Aggregation for Windows 10/11
  - Hyper-V SET (Switch Embedded Teaming) support
  - LBFO (Load Balancing Failover) detection
  - Automatic Hyper-V installation wizard
  - Bondable NIC detection (same speed/media type)
  - Team creation with LACP/Static/SwitchIndependent modes
  - Intel ANS detection

- **🎓 Interactive Onboarding Tour** - First-time user guidance
  - 6-step guided tour (60 seconds)
  - Feature highlights with tab switching
  - Bilingual (DE/EN)
  - Auto-skip after first completion

- **📊 Before/After Comparison Widget** - Visual performance tracking
  - Dashboard widget showing score improvement
  - Percentage gain calculation
  - Auto-show after both benchmarks completed

- **🏆 Social Features & Achievements**
  - Achievement system (First Steps, Benchmark Master, Network Ninja, etc.)
  - Share scores to clipboard
  - Community statistics API integration

#### Improved
- **🎚️ Toggle-Switches** - Now directly apply/undo tweaks on click
  - Race condition prevention (disable during operation)
  - Real-time status feedback
  - Automatic journal entries

- **📝 Journal System** - Unified schema for all operations
  - NIC Tuning now writes journal entries
  - Hardcore NIC Tuning tracked
  - Smart Optimization logged
  - Type-based filtering (Tweak, NIC, HardcoreNIC, SmartOpt, Profile)

- **🎨 UI/UX Enhancements**
  - Breadcrumb navigation for context awareness
  - NIC Tuner button hierarchy (Hero → Secondary → Tertiary)
  - Smart Optimization button redesigned (better contrast)
  - Tags with dark background for readability
  - Rocket emoji visible in buttons

- **📊 Benchmark Improvements**
  - Cancel button for aborting running benchmarks
  - GPU benchmark intensified (4 threads, 2048px bitmaps, 8 seconds)
  - Fixed CPU multi-thread result aggregation
  - Fixed CallDepthOverflow recursion bug
  - Removed circular dependency (local Get-TGFSystemInfo)

#### Fixed
- **PowerShell 5.1 Compatibility** - Removed ternary operators (?:)
- **XAML Syntax** - Fixed CSS linear-gradient → WPF LinearGradientBrush
- **Variable Parsing** - Fixed `$profileName:` → `${profileName}:`
- **Duplicate XAML** - Removed duplicate Border.Background elements
- **Missing Imports** - Added SystemProbe.ps1 import to MainWindow.ps1
- **Benchmark Errors** - Fixed Get-TGFSystemInfo not found
- **Smart Optimization Crash** - Fixed runspace module loading order
- **Input Validation** - Added regex validation for NIC Bonding team names

#### Security
- **Registry Backup** - Automatic backup before Hardcore NIC tweaks
- **Input Validation** - Prevent injection attacks in user inputs
- **Edge-Case Handling** - Checks for no NICs, VPN-only adapters

### 🧪 Testing & Quality

#### Added
- **Unit Tests** - Pester framework tests for core functions (`tests/Core.Tests.ps1`)
- **Code Quality Audit** - 5-department professional review

### 📚 Documentation

#### Added
- **JournalSchema.ps1** - Unified journal entry format documentation
- **OnboardingTour.ps1** - Interactive tutorial system
- **SocialFeatures.ps1** - Achievements and sharing functionality
- **BenchmarkCancelHandler.ps1** - Modular cancel logic

#### Updated
- **README.md** - Documented all new features
- **Version bumped** - 5.0.0 → 5.0.3

---

## [5.0.2] - 2026-01-27

### 🔄 Major Infrastructure Update

#### Changed
- **REST API Migration**: Replaced legacy FTP-based CDN with secure REST API
  - New endpoint: `https://tp5.tgfsense.work`
  - HMAC-SHA256 authentication for all API calls
  - Rate limiting: 30 requests/minute per hardware ID
- **API Secret Security**: Moved hardcoded secrets to environment variables
  - Use `$env:TGF_API_SECRET` for custom deployments
  - Secure fallback for development environments

#### Fixed
- **News Tab**: Fixed API endpoint, now loads correctly from REST API
- **Plugin Store**: Fixed empty array handling, no more false "CDN unavailable" messages
- **Duplicate Functions**: Consolidated `Get-TGFNews` and `Get-TGFUniqueHardwareId`
- **PS5.1 Compatibility**: Fixed byte array content handling in `Invoke-WebRequest`
- **Lint Warnings**: Renamed `$Error` → `$ErrorMsg`, `$profile` → `$profileData`

#### Removed
- **Legacy FTP Code**: Removed 170+ lines of deprecated FTP upload/download functions
- **Duplicate Exports**: Cleaned up module exports in CDNManager.ps1

#### Security
- API secrets no longer hardcoded in source files
- Improved HMAC signature generation for API authentication

---

## [5.0.1] - 2026-01-26

### Fixed
- **CLI Mode Selection**: Fixed CLI mode not launching when selected from mode dialog
- **Parameter Fix**: Changed `-CLI` to `-Mode CLI` for correct launcher invocation

### Improved
- **GitHub Release**: Added comprehensive README, CONTRIBUTING, LICENSE files
- **Documentation**: Professional GitHub-style documentation with badges and screenshots

---

## [5.0.0] - 2026-01-24

### 🎉 Initial Release

#### Core Features
- **Beginner Mode** with 10-question Setup Wizard
- **Pro Mode** with full tweak access
- **1000+ Tweaks** across 100+ category files
- **Full Reversibility** - Every change can be undone
- **System Restore Points** - Automatic backup before changes
- **Risk Classification** - Safe / Fast / Experimental levels

#### GUI
- **Modern Dark Theme** with WPF
- **Dashboard** with system info, quick actions, benchmark status
- **Tweaks Tab** with category browser and search
- **Profiles Tab** with pre-built optimization profiles
- **Plugins Tab** with Community Store
- **Tools Tab** with third-party tool integration
- **Benchmark Tab** with scoring and leaderboard
- **News Tab** with CDN feed
- **About Tab** with credits and links
- **Theme Toggle** (Dark/Light)
- **Language Selector** (DE/EN)

#### Compatibility System
- **Automatic Software Detection** - Scans 1000+ programs
- **90+ Incompatibility Rules** for:
  - Anti-Cheat (EAC, BattlEye, Vanguard, FACEIT)
  - Games (Valorant, Fortnite, Apex, PUBG, etc.)
  - Creative Software (Adobe, DaVinci, OBS)
  - VR (SteamVR, Oculus, ALVR)
  - Communication (Discord, Teams, Zoom)
  - Hardware (Printers, Bluetooth, USB)
  - Security (Norton, McAfee, Kaspersky)
  - Development (Docker, WSL, VMware)
- **Visual Warning** - Incompatible tweaks marked red
- **Wizard Integration** - Auto-skip unsafe tweaks

#### Benchmark & Leaderboard
- **5 Test Categories**: CPU, GPU, RAM, Disk, Latency
- **Before/After Comparison**
- **Global Leaderboard** via CDN
- **Score Upload** with nickname
- **Award System** (🏆 Gold, 🥈 Silver, 🥉 Bronze)

#### Plugin System
- **Community Store** with CDN + GitHub fallback
- **Plugin Manager** for install/update/remove
- **Developer Guide** (bilingual DE/EN)
- **Plugin SDK** with templates and examples
- **Status Badges** (Coming Soon, Available, Beta)

#### Profiles
- SanfterBoost (Beginner-safe)
- GamingLight (Low-latency gaming)
- PrivacyLight (Privacy basics)
- LatencyPro (Competitive gaming)
- DebloatPro (Aggressive cleanup)
- WorkstationPro (Productivity focus)
- UltimatePro (Maximum performance)

#### CDN Integration
- News feed from tp5.tgfsense.work
- Plugin index with automatic sync
- Leaderboard storage via REST API
- Local fallback for offline use

#### Quality of Life
- **GPU Detection Fix** - Filters DisplayLink/Virtual adapters
- **Easy Wizard Button** - Start wizard from Pro mode
- **Tweak Counter** - Shows total/active tweaks
- **Status Bar** - Real-time feedback
- **Logging System** - Timestamped logs

---

## [5.0.0-beta] - 2026-01-20

### Added
- Initial beta release
- Core tweak engine
- Basic GUI framework
- Profile system prototype

---

## [4.x] - Legacy

Previous versions maintained separately.
See: [TGF Tuning Pack 4.0](https://thegeekfreaks.de/tgf4)

---

**Full Documentation:** [thegeekfreaks.de/tgf5](https://thegeekfreaks.de/tgf5)  
**Discord:** [discord.gg/thegeekfreaks](https://discord.gg/thegeekfreaks)  
**GitHub:** [github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0)
