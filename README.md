<p align="center">
  <img src="docs/tgf5-hero.gif" alt="TheGeekFreaks Tuning Pack 5.0 – Windows verstehen und Einstellungen gezielt ändern" width="100%">
</p>

<h1 align="center">TGF Tuning Pack 5.0</h1>

<p align="center">
  <strong>Dein Werkzeugkasten für Windows, Gaming und Studio.</strong><br>
  Einstellungen entdecken, vorab prüfen und ihren Zustand nachvollziehen.
</p>

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/latest">Downloads</a> ·
  <a href="#erste-schritte">Erste Schritte</a> ·
  <a href="#was-drin-ist">Funktionen</a> ·
  <a href="docs/Handbuch.md">Handbuch</a> ·
  <a href="#entwicklung">Entwicklung</a> ·
  <a href="https://thegeekfreaks.de/tuning-pack/">The Geek Freaks</a>
</p>

---

TGF Tuning Pack 5.0 bringt Windows-Einstellungen, Diagnosewerkzeuge, App-Verwaltung und Benchmarks in einer Anwendung zusammen. Du kannst einen Einsteigerweg wählen, einzelne Optionen im Katalog untersuchen oder deinen eigenen Setup-Plan erstellen.

**51 registrierte Module**, darunter 50 Hauptkarten und die separat über das Gaming-Center erreichbare Cyberpunk-Ansicht. Dazu kommen **27 Profile** und **1.694 Katalogkennungen**. Verfügbarkeit und Wirkung hängen von Windows-Version, Gerät und ausgewählter Funktion ab.

> [!TIP]
> Neu hier? **Einfach starten** führt dich durch die Auswahl. Änderungen bleiben einzeln prüfbar. Die Toplisten öffnen sich ohne automatischen Upload.

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/latest/download/TGF-Tuning-Pack-5.0.exe"><strong>Portable EXE herunterladen</strong></a>
  &nbsp; · &nbsp;
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/latest/download/TGF-Tuning-Pack-5.0.zip"><strong>ZIP herunterladen</strong></a>
  &nbsp; · &nbsp;
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/latest">Alle Release-Dateien</a>
</p>

## Ein Blick ins Pack

![TGF Tuning Pack 5.0 mit Übersicht und Werkzeugen](docs/dashboard-5.png)

Die Übersicht zeigt lokale Systemdaten und führt zu den Bereichen. Mit der Suche findest du Werkzeuge nach Namen und Stichworten. Häufig genutzte Funktionen lassen sich als Favoriten speichern.

## Erste Schritte

1. Lade die portable **TGF-Tuning-Pack-5.0.exe** herunter und starte sie in einem beschreibbaren Ordner. Sie legt den Programmordner daneben an. Beim ZIP entpackst du das Archiv vollständig und öffnest darin **TGF5.exe**.
2. Wähle **Einfach starten**, wenn du dich führen lassen möchtest. Unter **Tweaks & Profile** kannst du Einstellungen und Profile einzeln durchsuchen.
3. Lies die Vorschau und die Auswirkungen der ausgewählten Schritte. Prüfe bei jeder Aktion, ob sie sofort startet oder eine weitere Bestätigung verlangt. Manche Funktionen benötigen Administratorrechte.
4. Kontrolliere das Ergebnis und bewahre die lokalen Sicherungen auf. Soweit eine Sicherung unterstützt wird, findest du die Rücknahme im zugehörigen Werkzeug.

Bei einem instabilen PC ist der **Stabilitätscheck** ein guter Ausgangspunkt. Lasttests und Eingriffe in die Prozesszuordnung sind auf einem solchen System keine sinnvolle erste Maßnahme.

## Was drin ist

| Bereich | Was du damit machen kannst |
| --- | --- |
| **Optimierung** | Geführte Einrichtung, Tweaks & Profile, Tweak-Details und Prüfung einzelner Altaktionen |
| **Windows-Setup** | Apps und Updates verwalten, Setup-Pläne erstellen, Funktionen prüfen, Reparaturwerkzeuge öffnen und einen PC-Umzug vorbereiten |
| **Gaming & Geräte** | Spielprofile, Eingabe- und Displaydiagnose, Frame-Budget, Hardware Doctor und Gaming-Check |
| **System & Netz** | DNS- und Netzwerkdiagnose, Adapter- und TCP-Optionen, Energiepläne, Autostart und Stabilitätsverlauf |
| **Studio** | OBS-Protokolle, Audio- und App-Lautstärken, Geräte und Treiberspuren |
| **Messen** | System- und Praxistests, 3D-Rendering, Framezeiten und kontrollierte Vergleiche |

### Einstellungen mit Kontext

Der Katalog enthält Beschreibungen, Qualitätsangaben und eine Vorschau für unterstützte Einträge. Die **Tweak-Prüfung** zeigt 65 gesperrte Altkennungen: 58 Zeilen bieten eine prüfbare Einzelaktion oder Alternative, sieben eine Diagnose. Verfügbarkeit und Rücknahme hängen vom Zustand des PCs ab; mehrere Kennungen können dieselbe Einstellung betreffen.

Für viele unterstützte Änderungen speichert TGF den ursprünglichen Zustand. **Nicht jede Aktion lässt sich automatisch zurücknehmen.** App-Entfernungen, Bereinigungen, externe Installer und bestimmte Systemoperationen können eigene Folgen haben. Der jeweilige Dialog und das [Handbuch](docs/Handbuch.md#rücknahme-und-ältere-profile) beschreiben den Rückweg.

### Netzwerk nach Bedarf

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

Die Spielanalyse liest vorhandene Framezeitdateien und zeigt unter anderem Durchschnitt, 1-%-Low, 0,1-%-Low und Überschreitungen eines gewählten Framebudgets. Synthetische Messwerte gelten für ihre jeweilige Testaufgabe. Sie sind keine zugesagten Spiele-FPS.

### Toplisten und Profile

![Toplisten und Profile in TGF Tuning Pack 5.0](docs/toplisten-5.png)

Die Toplisten und Profilansichten bündeln Bereiche für **System**, **CPU**, **DNS** und **Profile**. Du entscheidest, wann du eine Liste lädst. Um ein Profil zu übernehmen, wähle einen Eintrag mit freigegebenen Tweaks und klicke **Profil prüfen**. Öffne anschließend die Auswahl im Katalog oder speichere sie als JSON. Die Anwendung prüft die Kennungen lokal. Die Veröffentlichung eigener Daten verlangt eine Vorschau und Bestätigung. Die Anzeige hängt vom verfügbaren Dienst und den jeweiligen Freigaben ab. Der lokale Vergleich von Messberichten kann freiwillig geteilte Dateien unabhängig davon auswerten.

## Voraussetzungen

- Windows 10 x64 ab Build 17763 oder Windows 11 x64
- Windows PowerShell 5.1 und .NET Framework 4.7.2 oder neuer
- Ein beschreibbarer Ordner für die portable Ausgabe
- Administratorrechte für entsprechend gekennzeichnete Änderungen
- Je nach Werkzeug passende Hardware, Treiber oder weitere Komponenten. Der LAN-Durchsatztest benötigt beispielsweise eine Gegenstelle.

Die WPF-Oberfläche nutzt PowerShell-Module und einen mitgelieferten nativen Kern. Eine separate Rust-Installation wird zum Benutzen nicht benötigt. Die lokal gebauten Programme sind nicht digital signiert. Bei einer Sperre prüfe Herkunft und lokale Ausführungsrichtlinie.

## Daten, Tests und Grenzen

TGF speichert Einstellungen, Journale und Sicherungen unter <code>%LOCALAPPDATA%\TGF5</code>. Einige Netzwerkadapter-Sicherungen liegen unter <code>%LOCALAPPDATA%\TGF</code>. Bewahre diese Daten auf, solange du Änderungen zurücknehmen möchtest.

Lokale Vorschauen und der Offline-Konfigurator benötigen keinen TGF-Server. Netzwerktests, Paketverwaltung, Updates und Onlinefunktionen können Verbindungen herstellen, wenn du sie nutzt. Manche Aktionen können bestehende Einstellungen, Anwendungen oder Dateien verändern. Prüfe deshalb die konkrete Vorschau und bestätige nur Schritte, deren Wirkung du möchtest.

Die Tests im Repository decken je nach Funktion Parser, Auswahl, Rücknahme, simulierte Zustände und Teile der Oberfläche ab. Ein bestandener Test ist keine Garantie für jede Windows-Version oder Hardware. Die [Messverfahren](docs/Messverfahren.md) erklären, was die Benchmarks erfassen und wo ihre Aussage endet.

## Dokumentation

- [Handbuch](docs/Handbuch.md) – Einstieg, Werkzeuge, Profile, Rücknahme und Befehlszeile
- [Messverfahren](docs/Messverfahren.md) – Kennzahlen und Grenzen der Tests
- [Quellencheck](docs/Quellencheck.md) – Einordnung recherchierter Einstellungen
- [WinUtil-Vergleich](docs/WinUtil-Vergleich.md) – Funktionsvergleich und Unterschiede
- [Änderungen](CHANGELOG.md) · [Lizenz](LICENSE)

## Entwicklung

Der Quellcode, die Build-Skripte und Tests liegen im Repository. Der Offline-Konfigurator kann lokal über [config-builder.html](config-builder.html) geöffnet werden. Für den Bau des Starters und die Erstellung eines Pakets stehen die Skripte im Ordner <code>scripts</code> bereit. Details zu Voraussetzungen und Prüfungen stehen im [Handbuch](docs/Handbuch.md#entwicklung).

Das Projekt baut auf den früheren Tuning-Packs von The Geek Freaks auf. Die [GPL-3.0-Lizenz](LICENSE) und die jeweiligen Hinweise zu übernommenen Bestandteilen liegen im Repository.

<p align="center">
  <strong>The Geek Freaks</strong><br>
  <a href="https://thegeekfreaks.de/tuning-pack/">Projektseite</a> ·
  <a href="https://tgf.click/discord">Community</a>
</p>
