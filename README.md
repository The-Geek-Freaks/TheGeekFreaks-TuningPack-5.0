**Deutsch** · [English](README.en.md)

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
  <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5.0 · Analysieren, tweaken und messen unter Windows" width="100%">
</picture>

<h1 align="center">TGF Tuning Pack 5.0</h1>

<p align="center">
  <strong>Windows 10 &amp; 11 · Linux · macOS · Deutsch / Englisch</strong>
</p>

<p align="center">
  <a href="#erste-schritte"><strong>Loslegen</strong></a> &nbsp;·&nbsp;
  <a href="#was-drin-ist">Werkzeuge</a> &nbsp;·&nbsp;
  <a href="docs/Handbuch.md">Handbuch</a> &nbsp;·&nbsp;
  <a href="docs/WinUtil-Vergleich.md">WinUtil-Vergleich</a> &nbsp;·&nbsp;
  <a href="https://thegeekfreaks.de/tuning-pack/">The Geek Freaks</a>
</p>

<p align="center"><a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0"><strong>Downloads und SHA-256-Prüfsummen für alle Systeme</strong></a></p>

> [!IMPORTANT]
> **Windows** · [Version 5.0 mit EXE, ZIP und Prüfsummen](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0). Die erste Ausgabe ist noch nicht digital signiert. [Statisches Titelbild](docs/tgf5-hardware.png)
>
> **Linux und macOS** · [Desktop-Ausgabe mit Toplisten, Profilen, Paketen und Rücknahme](desktop/README.md#deutsch). Die folgenden Abbildungen und Anleitungen zeigen die Windows-Ausgabe.

| Ich will … | Hier geht’s los |
| --- | --- |
| mich durch die ersten Schritte führen lassen | **Einfach starten** → Ziel auswählen → Vorschau prüfen |
| Ruckler einordnen | **Spielanalyse** → vorhandene Framezeiten laden |
| meinen DNS-Server vergleichen | **DNS-Test** → Filterzweck wählen → Median und p95 vergleichen |
| die Einstellungen eines Toplisten-Eintrags prüfen | **Toplisten & Profile** → Eintrag wählen → Profil prüfen |
| Windows neu einrichten | **Windows-Setup** → Apps & Warteschlange oder Setup-Plan |

## Ein Blick ins Pack

![TGF Tuning Pack 5.0 mit Übersicht und Werkzeugen](docs/dashboard-5.png)

Die Übersicht zeigt lokale Systemdaten und führt zu den Bereichen. Mit der Suche findest du Werkzeuge nach Namen und Stichworten. Häufig genutzte Funktionen lassen sich als Favoriten speichern.

## Erste Schritte

**Deutsch oder Englisch** wählst du oben rechts über **DE / EN**. TGF merkt sich die Auswahl für dein Windows-Konto. Die entpackte Anwendung lässt sich auch über `.\TGF5.exe -Language de` oder `.\TGF5.exe -Language en` starten.

1. Entpacke das ZIP vollständig in einen beschreibbaren Ordner und öffne **TGF5.exe**. Bei einer separat gebauten portablen **TGF-Tuning-Pack-5.0.exe** legt der Starter den Programmordner selbst an.
2. Wähle **Einfach starten**, wenn du dich führen lassen möchtest. Unter **Tweaks & Profile** kannst du Einstellungen und Profile einzeln durchsuchen.
3. Lies die Vorschau und die Auswirkungen der ausgewählten Schritte. Prüfe bei jeder Aktion, ob sie sofort startet oder eine weitere Bestätigung verlangt. Manche Funktionen benötigen Administratorrechte.
4. Kontrolliere das Ergebnis und bewahre die lokalen Sicherungen auf. Soweit eine Sicherung unterstützt wird, findest du die Rücknahme im zugehörigen Werkzeug.

Bei einem instabilen PC ist der **Stabilitätscheck** ein guter Ausgangspunkt. Lasttests und Eingriffe in die Prozesszuordnung sind auf einem solchen System keine sinnvolle erste Maßnahme.

## Was drin ist

**53 registrierte Module · 52 Hauptkarten · 27 Profile · 1.694 Katalogkennungen · 31 DNS-Profile · 25 Adapterprofile**

Das zusätzlich registrierte Modul GameTrials mit der Einzelansicht für Cyberpunk 2077 findest du im Gaming-Center. Hardware, Windows-Version und Treiber entscheiden, welche Aktionen bei dir verfügbar sind.

| Bereich | Was du damit machen kannst |
| --- | --- |
| **Optimierung** | Geführte Einrichtung mit optionalem 15-Fragen-Assistenten, Tweaks & Profile, Tweak-Details und Prüfung einzelner Altaktionen |
| **Windows-Setup** | Apps & Warteschlange mit Auswahl und Vorschau, Updates verwalten, Setup-Pläne erstellen, Funktionen prüfen, Reparaturwerkzeuge öffnen und einen PC-Umzug vorbereiten |
| **Gaming & Geräte** | Spielprofile, Eingabe- und Displaydiagnose, Frame-Budget, Hardware Doctor und Gaming-Check |
| **System & Netz** | DNS- und Netzwerkdiagnose, Adapter- und TCP-Optionen, Energiepläne, Autostart und Stabilitätsverlauf |
| **Studio** | OBS-Protokolle, Audio- und App-Lautstärken, Geräte und Treiberspuren |
| **Messen** | System- und Praxistests, 3D-Rendering, Framezeiten, DPC-/Interrupt-Zähler und kontrollierte Vergleiche |

Der Assistent unter **Einfach starten** lässt Fragen überspringen, Antworten ändern und begründet seine Vorschläge. Unter **Profi-Werkzeuge → Plugins** stehen integrierte lokale Checklisten für Gaming, Netzwerk und Streaming bereit; sie führen selbst keine Änderungen aus.

Die Oberfläche unterstützt Deutsch und Englisch. Die Übersetzung ist noch nicht überall vollständig: Einige Module sowie Texte von Windows und Herstellern können anderssprachig bleiben.

### Einstellungen mit Kontext

Der Katalog enthält Beschreibungen, Qualitätsangaben und eine Vorschau für unterstützte Einträge. Die **Tweak-Prüfung** zeigt 65 gesperrte Altkennungen: 58 Zeilen bieten eine prüfbare Einzelaktion oder Alternative, sieben eine Diagnose. Verfügbarkeit und Rücknahme hängen vom Zustand des PCs ab; mehrere Kennungen können dieselbe Einstellung betreffen.

Für viele unterstützte Änderungen speichert TGF den ursprünglichen Zustand. **Nicht jede Aktion lässt sich automatisch zurücknehmen.** App-Entfernungen, Bereinigungen, externe Installer und bestimmte Systemoperationen können eigene Folgen haben. Der jeweilige Dialog und das [Handbuch](docs/Handbuch.md#rücknahme-und-ältere-profile) beschreiben den Rückweg.

### Wenn eine Installation scheitert

Wähle unter **Apps & Warteschlange** genau eine App und **Installieren**. Für AIMP, ES-DE, TeamSpeak 6 Beta, Internet Download Manager, Virtual Desktop Streamer, Process Explorer und HxD gibt es zusätzlich **Alternative Quelle prüfen**. Du siehst Quelle, Version und Prüfsumme vor dem Download. TGF fragt vor dem Öffnen des Setups erneut. Bei einer geänderten Datei bricht die Prüfung ab. Process Explorer bleibt portabel.

**Rücknahme in Windows** hängt von der jeweiligen Aktion ab. Unter **WinUtil-Aktionen** gibt es 120 Aktionen mit 316 Auswahlmöglichkeiten. Jede Vorschau nennt den Rückweg oder erklärt die Grenze. 202 Varianten unterstützen eine Rücknahme durch TGF, sofern die nötigen Belege und Voraussetzungen vorliegen. **Diagnose und Telemetrie → Nur mein Konto** lässt Dienste und Systemrichtlinien unangetastet. Bei Windows-Komponenten zeigt die Vorschau mögliche Abhängigkeiten. TGF fragt vor dem Entfernen zusätzlich aktivierter Komponenten gesondert nach. [Grenzen und Wiederherstellung](docs/Handbuch.md#installation-und-wiederherstellung)

Bei **Windows-Apps → Bereitstellung** kannst du ein zuvor mit TGF entferntes Originalpaket erneut für neue Konten bereitstellen. Die Vorschau prüft die gespeicherte Identität. Vorherige Abwahlen und gelöschte App-Daten sind nicht gesichert.

### Netzwerk nach Bedarf

**Windows-KI** bietet getrennte Schalter für CoreAI und das lokale Edge-Modell. TGF prüft zuerst die Paketidentität und den Windows-Status. Bei CoreAI kann Windows die Änderung ablehnen. Bei Edge kann die Richtlinie die Modelldatei löschen. Die Rücknahme stellt die Richtlinie wieder her. Unter **Windows-Setup → Microsoft Defender** kannst du den Schutzstatus, die registrierten Anbieter und die Prozesslast prüfen.

**Klassischer TCP/IP-Reset** erfordert zwei Bestätigungen. Auf geprüften Windows-Builds erhält die lokale Administratorengruppe kurzzeitig das Löschrecht für den Netzwerkschlüssel NSI 26. Nach dem Neustart prüft TGF, ob die ursprünglichen Rechte, die Adapter und die Netzwerkroute wieder vorhanden sind. Ein Reset ist nicht automatisch rücknehmbar.

Bei den beiden TCP/IP-Aktionen kannst du für geeignete DHCP-Systeme **Erweitert · Netzwerkadapter neu einrichten** wählen. Dieser Schritt trennt die Verbindung und kann VPNs und Netzwerkeinstellungen beeinträchtigen. Sichere die Konfiguration, arbeite direkt am PC und prüfe nach einem manuellen Neustart dieselbe Vorschau wieder.

Der DNS-Vergleich umfasst **31 Anbieterprofile**. Den verschlüsselten Abruf über HTTPS kannst du separat mit sechs Anbietern testen. Das Netzwerklabor bietet **25 Adapterprofile**. Nur eindeutig vom Treiber gemeldete Optionen werden zur Einzeländerung angeboten. Das getrennte TCP- und UDP-Labor enthält **14 globale Optionen**. Experimentelle Werte können die Verbindung oder Leistung beeinträchtigen. Prüfe Ziel, Vorschau und Sicherung vor jeder Änderung.

![Adapteranalyse in einer Windows-VM mit erkanntem Ethernet-Adapter und Treiberwerten](docs/adapter-5.png)

Wenn der Treiber bereits zum gewählten Profil passt, zeigt TGF das an. Im Beispiel ist RSS schon aktiv. Die Analyse empfiehlt deshalb keine Änderung. Ein LAN-Durchsatztest benötigt eine erreichbare Gegenstelle.

<details>
<summary>Wie liest man den DNS-Vergleich?</summary>

![DNS-Test in einer Windows-VM mit Hauptservern, Ersatzservern, Median und p95](docs/dns-5.png)

Der Median beschreibt die typische Wartezeit. Für einen Anbietervergleich zählt auch der langsamere p95 beider Server. Anbieter mit Lücken scheiden aus. Der Test misst die Namensauflösung. Für die Spiellatenz ist der Weg zum Spielserver entscheidend.

</details>

### Messen und vergleichen

Systembenchmark, Praxistests und Spielanalyse beantworten unterschiedliche Fragen. Für einen Vergleich möglichst dieselbe Hardware, Stromversorgung, Szene und Messmethode verwenden. Der A/B/A-Wirksamkeitstest prüft eine unterstützte Einstellung zwischen zwei Ausgangsmessungen.

**DPC & Interrupts** liest Windows-Zähler für Raten und CPU-Anteile. Daraus lassen sich keine einzelnen Treiberlaufzeiten oder Verursacher ablesen.

Die Spielanalyse liest vorhandene Framezeitdateien und zeigt unter anderem Durchschnitt, 1-%-Low, 0,1-%-Low und Überschreitungen eines gewählten Framebudgets. Synthetische Messwerte gelten für ihre jeweilige Testaufgabe. Sie sind keine zugesagten Spiele-FPS.

Für die Auswertung einzelner DPC- und ISR-Ereignisse kannst du unter **DPC & Interrupts** eine CSV mit Einzelereignissen aus dem Windows Performance Analyzer öffnen. Die Ansicht gruppiert sie nach Treiber und Ereignistyp.

### Toplisten und Profile

![Toplisten und Profile in TGF Tuning Pack 5.0](docs/toplisten-5.png)

Wähle **System**, **CPU**, **DNS** oder **Profile** und lade den gewünschten Zeitraum. Bei den Messwerten markieren Gold, Silber und Bronze die ersten drei Plätze. Die Profilgalerie zeigt neue Profile zuerst.

- **Profil eines anderen Nutzers übernehmen** – Eintrag mit freigegebenen Tweaks auswählen, **Profil prüfen** anklicken und die Auswahl im Katalog öffnen oder als JSON speichern. Unbekannte oder gesperrte IDs blockieren die Übernahme. Die Vorschau wendet nichts an.
- **Ohne Internet** – unter **Profile** eine lokale JSON-Datei auswählen und **Lokal prüfen** anklicken. Zum Weitergeben kannst du eine neue Datei mit Profilname, Formatversion und geprüften Tweak-IDs speichern. Dabei wird nichts veröffentlicht.
- **Verbindung unterbrochen** – die zuletzt geladene Liste desselben Zeitraums bleibt im offenen Fenster mit Uhrzeit als veraltet markiert. Für einen Import musst du sie aktualisieren. TGF wiederholt Veröffentlichungen und Löschungen nie automatisch. Prüfe bei unklarem Ausgang **Meine Einträge**.

## Voraussetzungen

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

### Aus der Praxis

Auf Windows 10 Pro, Windows 11 Pro und Windows 11 Enterprise LTSC haben wir alle 27 Profile einzeln getestet. TGF hat 487 protokollierte Änderungen zurückgenommen. Windows 10 übersprang zwei Einstellungen für Windows 11. Die Tests bestätigen die Rücknahme dieser Profilaktionen. Ob dein PC dadurch schneller wird, kannst du mit dem **Wirksamkeitstest** prüfen.

## Dokumentation

- [Handbuch](docs/Handbuch.md) – Einstieg, Werkzeuge, Profile, Rücknahme und Befehlszeile
- [Messverfahren](docs/Messverfahren.md) – Kennzahlen und Grenzen der Tests
- [Quellencheck](docs/Quellencheck.md) – Einordnung recherchierter Einstellungen
- [WinUtil-Vergleich](docs/WinUtil-Vergleich.md) – Funktionsvergleich und Unterschiede
- [Änderungen](CHANGELOG.md) · [Lizenz](LICENSE)

## Code signing policy

[Build, Signatur und Prüfschritte](docs/SignPath.md). Eine lokale Testsignatur bestätigt keine öffentlich verifizierte Herausgeberidentität. Eine SignPath-Freigabe steht aus.

## Entwicklung

Der Quellcode, die Build-Skripte und Tests liegen im Repository. Der Offline-Konfigurator kann lokal über [config-builder.html](config-builder.html) geöffnet werden. Für den Bau des Starters und die Erstellung eines Pakets stehen die Skripte im Ordner <code>scripts</code> bereit. Details zu Voraussetzungen und Prüfungen stehen im [Handbuch](docs/Handbuch.md#entwicklung).

Das Projekt baut auf den früheren Tuning-Packs von The Geek Freaks auf. Die [GPL-3.0-Lizenz](LICENSE) und die jeweiligen Hinweise zu übernommenen Bestandteilen liegen im Repository.

<p align="center">
  <strong>The Geek Freaks</strong><br>
  <a href="https://thegeekfreaks.de/tuning-pack/">Projektseite</a> ·
  <a href="https://tgf.click/discord">Community</a>
</p>
