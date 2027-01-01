**Deutsch** · [English](README.en.md) &nbsp; / &nbsp; [Downloads](#downloads) · [Windows](#windows) · [Linux & macOS](#linux--macos) · [Community](#community)

<a href="#downloads">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
    <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5.0 · Windows, Linux, macOS" width="100%">
  </picture>
</a>

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0"><img alt="Release 5.0" src="https://img.shields.io/badge/Release-5.0-7546ee?style=flat-square&amp;logo=github"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0"><img alt="Downloads der Dateien von v5.0" src="https://img.shields.io/github/downloads/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/v5.0/total?label=Downloads&amp;style=flat-square&amp;color=7546ee"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers"><img alt="GitHub Stars" src="https://img.shields.io/github/stars/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0?style=flat-square&amp;label=Stars&amp;color=ff8734"></a>
  <a href="LICENSE"><img alt="GPL 3.0 or later" src="https://img.shields.io/badge/License-GPL--3.0--or--later-433361?style=flat-square"></a>
</p>

**Was bringt ein Tweak auf deinem Rechner?** Miss zuerst den Ausgangswert, ändere eine Einstellung und wiederhole den Test. Mit dem TGF Tuning Pack 5.0 kannst du DNS-Server vergleichen, Rucklern auf den Grund gehen und die Profile anderer Nutzer vor der Übernahme prüfen.

> Die folgenden Änderungen sind auf `main` verfügbar. Die verlinkten 5.0-Downloads können einen älteren Stand enthalten.

### Neu im Quellcode für 5.0

- **DNS unter Linux und macOS** · Sieh dir die Adressen von fünf Anbietern an, bestätige deine Wahl und stelle die vorherige Konfiguration bei Bedarf wieder her. Linux benötigt eine aktive NetworkManager-Verbindung mit DHCP. macOS fragt bei Bedarf nach Administratorrechten.
- **Alpha-Profile unter Windows** · Öffne die Datei unter **Tweaks & Profile**. Bei mehrdeutigen Kennungen wählst du das passende Ziel oder lässt den Eintrag aus. Für die acht Originalvorlagen kannst du auch das heutige Profil mit anderer Zusammensetzung wählen. Die Übernahme speichert eine Kopie. Erst danach entscheidest du, was du anwendest.
- **Plugins im klassischen Fenster** · Der Katalog umfasst zwölf Einträge. Speichere Mauswerte pro Anwendung, schätze die Counts pro Zoll mit einer gemessenen Strecke, setze eine QoS-Markierung für eine EXE oder starte eine zeitlich begrenzte RGB-Sitzung für kompatible LampArray-Geräte. Suche und Filter laufen lokal. Der Community-Import verlangt eine gültige Authenticode-Signatur für `main.ps1`.
- **Dashboard** · Die Tour führt durch sechs Bereiche. Bei passenden Messungen zeigt das Dashboard den Vergleich. Unter „Auszeichnungen“ findest du den Fortschritt für sechs Erfolge und kannst eine Vergleichskarte als PNG speichern.
- **NIC-Teaming** · Die Vorschau prüft Adapter und Methoden. Erstellen und Entfernen von Teams sind gesperrt.

## Downloads

| System | Download | Erste Schritte |
| --- | --- | --- |
| **Windows 10 / 11** | [**EXE**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0.exe) · [ZIP](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0.zip) | x64 · EXE direkt starten oder ZIP entpacken und `TGF5.exe` öffnen. |
| **Linux** | [**x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-Linux-amd64.tar.gz) · [ARM64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-Linux-arm64.tar.gz) | Entpacken und im Ordner `./tgf5` ohne sudo starten. |
| **macOS** | [**Apple Silicon**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-macOS-arm64.zip) · [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0-macOS-amd64.zip) | ZIP entpacken und die App öffnen. |

[**Release und SHA-256-Prüfsummen**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0) · [Download prüfen](docs/SignPath.md#downloads-prüfen) · [TGF-Downloadseite](https://thegeekfreaks.de/tuning-pack/#tgf5-release) · [Handbuch](docs/Handbuch.md)

> [!IMPORTANT]
> Die Windows-Ausgabe ist unsigniert. Die Mac-App hat eine Ad-hoc-Signatur und keine Apple-Notarisierung. Prüfe Quelle und SHA-256 vor dem Start. Sichere wichtige Daten vor Änderungen. Nicht jede Aktion lässt sich zurücknehmen.

## Dein erster Vergleich

1. **DNS testen.** Starte den DNS-Test. Schau zuerst auf fehlgeschlagene Anfragen, dann auf die typische Antwortzeit (Median) und die langsameren Antworten (p95). Die drei schnellsten Anbieter stehen danach als Knöpfe bereit. Ein Klick übernimmt einen davon nach Rückfrage; die vorherige Einstellung lässt sich wiederherstellen.
2. **Profil prüfen.** Öffne die Toplisten und wähle einen Eintrag mit freigegebenem Profil. Du siehst die vorgeschlagenen Einstellungen, bevor du etwas übernimmst.
3. **Wirkung messen.** Ändere einen Wert und wiederhole denselben Test unter gleichen Bedingungen. Bei unterstützten Änderungen stellt die Rücknahme den gespeicherten Zustand wieder her.

## Windows

**27 Profile · 31 DNS-Anbieterprofile · 25 Adapterprofile**

Der Windows-Katalog umfasst 1.694 Kennungen. Mehrere können dieselbe Einstellung betreffen. Unter **Einfach starten** kannst du dir Vorschläge erklären lassen. Im **Profi-Modus** findest du die einzelnen Werkzeuge über die Suche. Werkzeuge öffnen sich im Hauptfenster; **← Übersicht** führt zurück. Unter dem Zahnrad stehen Sprache und Fensteransicht.

![TGF Tuning Pack 5.0 mit Übersicht und Werkzeugen](docs/dashboard-5.png)

### Erste Schritte

**Deutsch oder Englisch** wählst du oben rechts über **DE / EN**. TGF merkt sich die Auswahl für dein Windows-Konto. Die entpackte Anwendung lässt sich auch über `.\TGF5.exe -Language de` oder `.\TGF5.exe -Language en` starten.

1. Öffne die **EXE** in einem beschreibbaren Ordner. Wenn du das **ZIP** gewählt hast, entpacke es vollständig und starte **TGF5.exe**.
2. Wähle **Einfach starten**, wenn du dich führen lassen möchtest. Unter **Tweaks & Profile** kannst du Einstellungen und Profile einzeln durchsuchen.
3. Lies die Vorschau und die Auswirkungen der ausgewählten Schritte. Prüfe bei jeder Aktion, ob sie sofort startet oder eine weitere Bestätigung verlangt. Manche Funktionen benötigen Administratorrechte.
4. Kontrolliere das Ergebnis und bewahre die lokalen Sicherungen auf. Soweit eine Sicherung unterstützt wird, findest du die Rücknahme im zugehörigen Werkzeug.

Bei einem instabilen PC ist der **Stabilitätscheck** ein guter Ausgangspunkt. Lasttests und Eingriffe in die Prozesszuordnung sind auf einem solchen System keine sinnvolle erste Maßnahme.

Der Assistent unter **Einfach starten** lässt Fragen überspringen, Antworten ändern und begründet seine Vorschläge. Unter **Profi-Werkzeuge → Plugins** stehen lokale Datenplugins mit Checklisten bereit; diese führen selbst keine Änderungen aus.

Die Oberfläche unterstützt Deutsch und Englisch. Die Übersetzung ist noch nicht überall vollständig: Einige Module sowie Texte von Windows und Herstellern können anderssprachig bleiben.

### Was drin ist

<details>
<summary><strong>Windows-Werkzeuge und Tweak-Katalog</strong></summary>

Die Windows-Version registriert 53 Module. 52 davon haben eine eigene Karte in der Hauptansicht.

| Bereich | Was du damit machen kannst |
| --- | --- |
| **Optimierung** | Geführte Einrichtung mit optionalem 15-Fragen-Assistenten, Tweaks & Profile, Tweak-Details und Prüfung einzelner Altaktionen |
| **Windows-Setup** | Apps & Warteschlange mit Auswahl und Vorschau, Updates verwalten, Setup-Pläne erstellen, Funktionen prüfen, Reparaturwerkzeuge öffnen und einen PC-Umzug vorbereiten |
| **Gaming & Geräte** | Spielprofile, Eingabe- und Displaydiagnose, Frame-Budget, Hardware Doctor und Gaming-Check |
| **System & Netz** | DNS- und Netzwerkdiagnose, Adapter- und TCP-Optionen, Energiepläne, Autostart und Stabilitätsverlauf |
| **Studio** | OBS-Protokolle, Audio- und App-Lautstärken, Geräte und Treiberspuren |
| **Messen** | System- und Praxistests, 3D-Rendering, Framezeiten, DPC-/Interrupt-Zähler und kontrollierte Vergleiche |

Das zusätzlich registrierte Modul GameTrials mit der Einzelansicht für Cyberpunk 2077 findest du im Gaming-Center. Hardware, Windows-Version und Treiber entscheiden, welche Aktionen bei dir verfügbar sind.

### Einstellungen mit Kontext

Der Katalog enthält Beschreibungen, Qualitätsangaben und eine Vorschau für unterstützte Einträge. Die **Tweak-Prüfung** zeigt 65 gesperrte Altkennungen: 58 Zeilen bieten eine prüfbare Einzelaktion oder Alternative, sieben eine Diagnose. Verfügbarkeit und Rücknahme hängen vom Zustand des PCs ab; mehrere Kennungen können dieselbe Einstellung betreffen.

Für viele unterstützte Änderungen speichert TGF den ursprünglichen Zustand. **Nicht jede Aktion lässt sich automatisch zurücknehmen.** App-Entfernungen, Bereinigungen, externe Installer und bestimmte Systemoperationen können eigene Folgen haben. Der jeweilige Dialog und das [Handbuch](docs/Handbuch.md#rücknahme-und-ältere-profile) beschreiben den Rückweg.

</details>

<details>
<summary><strong>Installation, Windows-Komponenten und Rücknahme</strong></summary>

### Wenn eine Installation scheitert

Wähle unter **Apps & Warteschlange** genau eine App und **Installieren**. Für AIMP, ES-DE, TeamSpeak 6 Beta, Internet Download Manager, Virtual Desktop Streamer, Process Explorer und HxD gibt es zusätzlich **Alternative Quelle prüfen**. Du siehst Quelle, Version und Prüfsumme vor dem Download. TGF fragt vor dem Öffnen des Setups erneut. Bei einer geänderten Datei bricht die Prüfung ab. Process Explorer bleibt portabel.

**Rücknahme in Windows** hängt von der jeweiligen Aktion ab. Unter **WinUtil-Aktionen** gibt es 120 Aktionen mit 316 Auswahlmöglichkeiten. Jede Vorschau nennt den Rückweg oder erklärt die Grenze. 202 Varianten unterstützen eine Rücknahme durch TGF, sofern die nötigen Belege und Voraussetzungen vorliegen. **Diagnose und Telemetrie → Nur mein Konto** lässt Dienste und Systemrichtlinien unangetastet. Bei Windows-Komponenten zeigt die Vorschau mögliche Abhängigkeiten. TGF fragt vor dem Entfernen zusätzlich aktivierter Komponenten gesondert nach. [Grenzen und Wiederherstellung](docs/Handbuch.md#installation-und-wiederherstellung)

Bei **Windows-Apps → Bereitstellung** kannst du ein zuvor mit TGF entferntes Originalpaket erneut für neue Konten bereitstellen. Die Vorschau prüft die gespeicherte Identität. Vorherige Abwahlen und gelöschte App-Daten sind nicht gesichert.

**Windows-KI** bietet getrennte Schalter für CoreAI und das lokale Edge-Modell. TGF prüft zuerst die Paketidentität und den Windows-Status. Bei CoreAI kann Windows die Änderung ablehnen. Bei Edge kann die Richtlinie die Modelldatei löschen. Die Rücknahme stellt die Richtlinie wieder her. Unter **Windows-Setup → Microsoft Defender** kannst du den Schutzstatus, die registrierten Anbieter und die Prozesslast prüfen.

</details>

<details>
<summary><strong>DNS-Test, Netzwerkadapter und TCP/IP</strong></summary>

Der DNS-Vergleich umfasst **31 Anbieterprofile**. Den verschlüsselten Abruf über HTTPS kannst du separat mit sechs Anbietern testen. Das Netzwerklabor bietet **25 Adapterprofile**. Nur eindeutig vom Treiber gemeldete Optionen werden zur Einzeländerung angeboten. Das getrennte TCP- und UDP-Labor enthält **14 globale Optionen**. Experimentelle Werte können die Verbindung oder Leistung beeinträchtigen. Prüfe Ziel, Vorschau und Sicherung vor jeder Änderung.

![Adapteranalyse in einer Windows-VM mit erkanntem Ethernet-Adapter und Treiberwerten](docs/adapter-5.png)

Wenn der Treiber bereits zum gewählten Profil passt, zeigt TGF das an. Im Beispiel ist RSS schon aktiv. Die Analyse empfiehlt deshalb keine Änderung. Ein LAN-Durchsatztest benötigt eine erreichbare Gegenstelle.

**Klassischer TCP/IP-Reset** erfordert zwei Bestätigungen. Auf geprüften Windows-Builds erhält die lokale Administratorengruppe kurzzeitig das Löschrecht für den Netzwerkschlüssel NSI 26. Nach dem Neustart prüft TGF, ob die ursprünglichen Rechte, die Adapter und die Netzwerkroute wieder vorhanden sind. Ein Reset ist nicht automatisch rücknehmbar.

Bei den beiden TCP/IP-Aktionen kannst du für geeignete DHCP-Systeme **Erweitert · Netzwerkadapter neu einrichten** wählen. Dieser Schritt trennt die Verbindung und kann VPNs und Netzwerkeinstellungen beeinträchtigen. Sichere die Konfiguration, arbeite direkt am PC und prüfe nach einem manuellen Neustart dieselbe Vorschau wieder.

<details>
<summary>Wie liest man den DNS-Vergleich?</summary>

![DNS-Test in einer Windows-VM mit Hauptservern, Ersatzservern, Median und p95](docs/dns-5.png)

Der Median beschreibt die typische Wartezeit. Für einen Anbietervergleich zählt auch der langsamere p95 beider Server. Anbieter mit Lücken scheiden aus. Der Test misst die Namensauflösung. Für die Spiellatenz ist der Weg zum Spielserver entscheidend.

Nach jeder Messung nennt TGF die drei schnellsten Anbieter, bei denen Haupt- und Ersatzserver vollständig geantwortet haben, mit Median, p95 und Filterzweck. Filtern alle drei, steht der schnellste ungefilterte Anbieter daneben. Ein Klick zeigt Adapter, bisherige und neue Server und übernimmt den Anbieter nach Bestätigung und Windows-Abfrage. TGF sichert vorher die bisherige Einstellung, liest die neue zurück und prüft die Namensauflösung. Löst kein Testname auf, ist die bisherige Einstellung sofort wieder aktiv. **Vorherige DNS wiederherstellen** führt auch nach mehreren Wechseln zum Ausgangsstand zurück. Hat inzwischen jemand anderes die DNS-Server geändert, bleibt die Sicherung unangetastet.

</details>

</details>

<details>
<summary><strong>Benchmarks, Framezeiten und Interrupts</strong></summary>

Systembenchmark, Praxistests und Spielanalyse beantworten unterschiedliche Fragen. Für einen Vergleich möglichst dieselbe Hardware, Stromversorgung, Szene und Messmethode verwenden. Der A/B/A-Wirksamkeitstest prüft eine unterstützte Einstellung zwischen zwei Ausgangsmessungen.

**DPC & Interrupts** liest Windows-Zähler für Raten und CPU-Anteile. Daraus lassen sich keine einzelnen Treiberlaufzeiten oder Verursacher ablesen.

Die Spielanalyse liest vorhandene Framezeitdateien und zeigt unter anderem Durchschnitt, 1-%-Low, 0,1-%-Low und Überschreitungen eines gewählten Framebudgets. Synthetische Messwerte gelten für ihre jeweilige Testaufgabe. Sie sind keine zugesagten Spiele-FPS.

Für die Auswertung einzelner DPC- und ISR-Ereignisse kannst du unter **DPC & Interrupts** eine CSV mit Einzelereignissen aus dem Windows Performance Analyzer öffnen. Die Ansicht gruppiert sie nach Treiber und Ereignistyp.

</details>

<details>
<summary><strong>Windows-Toplisten und Profile</strong></summary>

![Toplisten und Profile in TGF Tuning Pack 5.0](docs/toplisten-5.png)

Wähle **System**, **CPU**, **DNS** oder **Profile** und lade den gewünschten Zeitraum. Bei den Messwerten markieren Gold, Silber und Bronze die ersten drei Plätze. Die Profilgalerie zeigt neue Profile zuerst.

- **Profil eines anderen Nutzers übernehmen** – Eintrag mit freigegebenen Tweaks auswählen, **Profil prüfen** anklicken und die Auswahl im Katalog öffnen oder als JSON speichern. Unbekannte oder gesperrte IDs blockieren die Übernahme. Die Vorschau wendet nichts an.
- **Ohne Internet** – unter **Profile** eine lokale JSON-Datei auswählen und **Lokal prüfen** anklicken. Zum Weitergeben kannst du eine neue Datei mit Profilname, Formatversion und geprüften Tweak-IDs speichern. Dabei wird nichts veröffentlicht.
- **Verbindung unterbrochen** – die zuletzt geladene Liste desselben Zeitraums bleibt im offenen Fenster mit Uhrzeit als veraltet markiert. Für einen Import musst du sie aktualisieren. TGF wiederholt Veröffentlichungen und Löschungen nie automatisch. Prüfe bei unklarem Ausgang **Meine Einträge**.

</details>

<details>
<summary><strong>Voraussetzungen, lokale Daten und Grenzen</strong></summary>

- Windows 10 x64 ab Build 17763 oder Windows 11 x64
- Windows PowerShell 5.1 und .NET Framework 4.7.2 oder neuer
- Ein beschreibbarer Ordner für die portable Ausgabe
- Administratorrechte für entsprechend gekennzeichnete Änderungen
- Je nach Werkzeug passende Hardware, Treiber oder weitere Komponenten. Der LAN-Durchsatztest benötigt beispielsweise eine Gegenstelle.

Unter Windows 10 nutzt der HTTPS-Test für DNS.SB den mitgelieferten Rust-Kern mit TLS 1.3 und Windows-Zertifikatsprüfung. Der Test benötigt eine direkte Verbindung. Auf PCs mit vorgeschriebenem Proxy kann dieser Messwert fehlen. [Build-Hinweise und Rücknahme](docs/Handbuch.md#den-nativen-kern-selbst-bauen) · [Rust-Lizenzen](docs/Native-LICENSES.txt)

Die WPF-Oberfläche nutzt PowerShell-Module und einen mitgelieferten nativen Kern. Eine separate Rust-Installation wird zum Benutzen nicht benötigt. Der Standardbuild ist unsigniert. Eine lokale Testsignatur bestätigt keinen öffentlich geprüften Herausgeber. Prüfe vor dem Start die Quelle, die Prüfsumme und den Signaturstatus in den Dateieigenschaften.

## Daten, Tests und Grenzen

TGF speichert Einstellungen, Journale und Sicherungen unter <code>%LOCALAPPDATA%\TGF5</code>. Einige Netzwerkadapter-Sicherungen liegen unter <code>%LOCALAPPDATA%\TGF</code>. Bewahre diese Daten auf, solange du Änderungen zurücknehmen möchtest.

Lokale Vorschauen und der Offline-Konfigurator benötigen keinen TGF-Server. Netzwerktests, Paketverwaltung, Updates und Onlinefunktionen können Verbindungen herstellen, wenn du sie nutzt. Manche Aktionen können bestehende Einstellungen, Anwendungen oder Dateien verändern. Prüfe deshalb die konkrete Vorschau und bestätige nur Schritte, deren Wirkung du möchtest.

Die Tests im Repository decken je nach Funktion Parser, Auswahl, Rücknahme, simulierte Zustände und Teile der Oberfläche ab. Ein bestandener Test ist keine Garantie für jede Windows-Version oder Hardware. Die [Messverfahren](docs/Messverfahren.md) erklären, was die Benchmarks erfassen und wo ihre Aussage endet.

</details>

Auf Windows 10 Pro, Windows 11 Pro und Windows 11 Enterprise LTSC haben wir alle 27 Profile einzeln getestet. TGF hat 487 protokollierte Änderungen zurückgenommen. Windows 10 übersprang zwei Einstellungen für Windows 11. Die Tests bestätigen die Rücknahme dieser Profilaktionen. Ob dein PC dadurch schneller wird, kannst du mit dem **Wirksamkeitstest** prüfen.

## Linux & macOS

Die Desktop-Ausgabe läuft lokal im Standardbrowser. **56 Linux-Einstellungen** decken unter anderem GNOME, KDE Plasma und das Energieprofil ab. Auf dem Mac gibt es **43 Einstellungen** für Finder, Dock, Spaces, Eingabe und weitere Werkzeuge. Die Abbildung zeigt eine GNOME-Beispielkonfiguration. Welche Optionen du siehst, hängt vom System ab.

![Einfach starten unter Linux mit einer GNOME-Beispielkonfiguration](docs/desktop-5.png)

- **Messen** · CPU, Speicher, Laufwerk und DNS vergleichen oder zwei vorhandene Framezeitdateien auswerten.
- **Teilen** · Messwerte oder Profile freiwillig veröffentlichen, fremde Profile prüfen und eigene Freigaben löschen. Die Ranglisten sind nach Betriebssystem getrennt.
- **Pakete** · 32 Werkzeuge über APT oder Homebrew installieren, aktualisieren und entfernen. Die Tweak-Rücknahme umfasst keine Paketaktionen.

### 32 Pakete auf vier Systemen

**128 geprüfte Versionswechsel.** Auf Ubuntu x64 und ARM64 sowie macOS Intel und Apple Silicon haben wir jedes Paket einzeln installiert, aktualisiert und entfernt. Für 23 der 32 Intel-Nachweise nutzten wir archivierte Homebrew-Stände. Ein Paketupdate kann auch eine neue Revision sein.

[Versionen und VM-Protokolle](desktop/vm/versions-5.0.csv) · [Testverfahren](desktop/vm/README.md) · [Anleitung für Linux und macOS](desktop/README.md#deutsch)

## Dokumentation

- [Handbuch](docs/Handbuch.md) – Einstieg, Werkzeuge, Profile, Rücknahme und Befehlszeile
- [Messverfahren](docs/Messverfahren.md) – Kennzahlen und Grenzen der Tests
- [Quellencheck](docs/Quellencheck.md) – Einordnung recherchierter Einstellungen
- [WinUtil-Vergleich](docs/WinUtil-Vergleich.md) – Funktionsvergleich und Unterschiede
- [Änderungen](CHANGELOG.md) · [Lizenz](LICENSE) · [Projektvermerk](NOTICE)

## Code signing policy

[Build, Signatur und Prüfschritte](docs/SignPath.md). Eine lokale Testsignatur bestätigt keine öffentlich verifizierte Herausgeberidentität. Eine SignPath-Freigabe steht aus.

## Entwicklung

Der Quellcode, die Build-Skripte und Tests liegen im Repository. Der Offline-Konfigurator kann lokal über [config-builder.html](config-builder.html) geöffnet werden. Für den Bau des Starters und die Erstellung eines Pakets stehen die Skripte im Ordner <code>scripts</code> bereit. Details zu Voraussetzungen und Prüfungen stehen im [Handbuch](docs/Handbuch.md#entwicklung).

Das Projekt baut auf den früheren Tuning-Packs von The Geek Freaks auf. Es steht unter der [GNU GPL](LICENSE), [Version 3 oder später](NOTICE). Hinweise zu übernommenen Bestandteilen findest du im Repository.

## Community

Hast du eine Einstellung gefunden, die bei dir messbar etwas verändert? Teile dein Profil in der App oder zeig uns den Vorher-Nachher-Vergleich auf [Discord](https://tgf.click/discord). Schreib dazu, welches System du getestet hast und wie du gemessen hast.

**Hilft dir das Pack?** Mit einem Stern auf GitHub hilfst du anderen, es zu finden. [Fehler melden](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new/choose) · [Mitmachen](CONTRIBUTING.md) · [Grafiken zum Teilen](docs/README.md)

### GitHub-Sterne im Zeitverlauf

<a href="https://www.star-history.com/#The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date&amp;theme=dark">
    <img src="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date" alt="GitHub-Sterne für das TGF Tuning Pack 5.0 im Zeitverlauf" width="100%">
  </picture>
</a>

<p align="center"><a href="https://thegeekfreaks.de/tuning-pack/#tgf5-release">The Geek Freaks</a> · <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0">Tuning Pack 5.0</a> · <a href="#downloads">Zum Download</a></p>
