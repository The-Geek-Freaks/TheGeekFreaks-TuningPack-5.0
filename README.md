**Deutsch** · [English](README.en.md) &nbsp; / &nbsp; [Downloads](#downloads) · [Vergleich](#vergleich) · [Community](#community)

<a href="#downloads">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
    <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5 · Windows, Linux, macOS" width="100%">
  </picture>
</a>

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.exe"><img alt="Für Windows herunterladen" src="https://img.shields.io/badge/Windows_x64-EXE-7944ed?style=for-the-badge"></a>
  <a href="#downloads"><img alt="Linux &amp; macOS" src="https://img.shields.io/badge/Linux_%2B_macOS-ARM64_%2F_x64-393150?style=for-the-badge"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1"><img alt="Release 5.0.1" src="https://img.shields.io/badge/Release-5.0.1-e3651d?style=for-the-badge&amp;logo=github"></a>
</p>

## Welcher Tweak bringt wirklich was?

**Dein PC hat das letzte Wort.** Teste jedes der sechs CPU-Profile gegen deine eigenen Einstellungen, finde Ruckler in deinen Framezeiten und teste, welcher DNS-Server an **deinem** Anschluss schnell und zuverlässig antwortet.

| 58 Werkzeuge | 38 Profile | 245 Apps | 31 DNS-Profile | 25 Adapterprofile |
| :---: | :---: | :---: | :---: | :---: |
| In einem Fenster | Vom Einstieg bis zum Studio | Per WinGet | Mit Ausfallquote | Nach Treiber und Chip |

![Tuning Pack 5 unter Windows 11 mit Hardwareübersicht, Live-Auslastung und Schnellaktionen](docs/dashboard-501.png)

## Downloads

| System | Tuning Pack 5.0.1 | Start |
| --- | --- | --- |
| **Windows 10 & 11** | [**EXE · x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.exe) · [ZIP · x64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.zip) | EXE in einem beschreibbaren Ordner starten. Beim ZIP alles entpacken und `TGF5.exe` öffnen. |
| **Linux** | [**x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-Linux-amd64.tar.gz) · [ARM64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-Linux-arm64.tar.gz) | Entpacken, `tgf5-view` daneben lassen und `./tgf5` ohne sudo starten. GTK 3 und WebKitGTK 4.1 werden benötigt. |
| **macOS** | [**Apple Silicon**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-macOS-arm64.zip) · [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1-macOS-amd64.zip) | ZIP entpacken und die App öffnen. |

[Release & Prüfsummen](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1) · [Herkunft prüfen](docs/SignPath.md#downloads-prüfen) · [The Geek Freaks](https://thegeekfreaks.de/tuning-pack/)

Die Windows-Dateien sind unsigniert. Die Mac-App ist nicht von Apple notarisiert. Alle sechs Pakete haben GitHub-Herkunftsnachweise. Prüfe deinen Download und sichere wichtige Daten vor dem ersten Eingriff.

## Was dein Windows draufhat

**🎮 Ruckler aufspüren**

Öffne zwei Framezeitdateien in der Spielanalyse und vergleiche Durchschnitt, 1%-Lows und langsame Einzelbilder. Mit DPC- und Interruptdaten kannst du anschließend nach auffälligen Treibern suchen.

**⚡ CPU-Profile auf den Prüfstand stellen**

Wähle zum Beispiel **Leise arbeiten** oder **Kurze Lastspitzen**. TGF misst zuerst deinen PC, dann das Testprofil und nach der automatischen Rücknahme noch einmal deinen PC. Du siehst Einzelkern- und Mehrkernwerte, Streuung und Kontrollabweichung. Erst danach entscheidest du, ob du das Profil behältst.

![Echter Durchlauf in einer Windows-10-VM mit drei Messphasen und geprüfter Rücknahme](docs/experiment-501.png)

*Beispiel aus einer Test-VM. Bei −0,63 % Abstand lagen die Messbereiche übereinander. Das Pack meldet folgerichtig keinen klaren Vorteil.*

**🌐 DNS und Netzwerk auf deine Leitung abstimmen**

Vergleiche Antwortzeiten, p95 und Ausfälle. Prüfe die Empfehlungen für deinen Netzwerkchip und sieh dir vor dem Anwenden an, was dein Treiber unterstützt. Der verschlüsselte DNS-Test ist separat wählbar.

**🛠️ Windows aufsetzen, ohne alles einzeln anzuklicken**

Im **Offline-Konfigurator** kombinierst du Profile, Apps, Windows-Funktionen und Updates. Wähle die Zielversion, prüfe Konflikte und nimm den Plan als JSON mit zum nächsten Rechner. Der Editor bleibt im Programm. Aus 1.741 Katalogeinträgen stehen 619 Registry-Aktionen für die Planerstellung bereit. Der Katalog enthält auch Anleitungen, alternative Kennungen und gesperrte Altbefehle.

**🧭 Einsteigen oder tief eintauchen**

**Einfach starten** führt dich über 19 freiwillige Fragen zu 16 Einsteigerzielen. Im Profi-Modus findest du unter anderem 120 WinUtil-Aktionen mit 316 Varianten, den Windows-ISO-Assistenten, App-Berechtigungen und das Änderungsjournal. Bei jeder Aktion zählt der angezeigte Rückweg. Paketentfernungen und gelöschte Daten lassen sich nicht pauschal rückgängig machen.

## Vergleich

| Kennst du aus … | Damit legst du bei TGF los |
| --- | --- |
| [WinUtil](https://winutil.christitus.com/) · Windows einrichten | Stell deinen Installationsplan zusammen, prüfe ihn auf dem Ziel-PC und teste anschließend deine Konfiguration. |
| [ParkControl](https://bitsum.com/parkcontrol/) · CPU-Kernparken | Vergleiche Kernminimum, Boost und Energiesparpräferenz in derselben Messreihe. Netz- und Akkuwerte sind getrennt. |
| [PowerToys Awake](https://learn.microsoft.com/windows/powertoys/awake) · PC wach halten | Stelle einen Countdown mit oder ohne Bildschirm ein. Für längere Sitzungen kannst du zwei Energiepläne nach Leerlauf wechseln lassen. |
| [O&O ShutUp10](https://manuals.oo-software.com/ooshutup10/en/docs/features/categories/app-privacy/) · App-Zugriffe | Prüfe 25 Windows-App-Richtlinien einzeln. Der Nutzungsberater warnt beispielsweise vor Folgen für Sprachchat oder Aufnahme. |
| [Glary Utilities](https://www.glarysoft.com/kb/startup-manager/) · Autostart | Markiere den Zeitpunkt einer Änderung und vergleiche zwei Gruppen von Systemstarts samt Treiber- und Dienstverzögerungen. |
| [WizTree](https://diskanalyzer.com/guide) · Speicherplatz | Finde große Dateien und vergleiche gleich große Kandidaten per SHA-256. Hardlinks werden einmal gezählt. TGF zeigt auch, welches Programm eine Datei offen hält. |

[Messverfahren](docs/Messverfahren.md) · [Funktionen und Testgrenzen](docs/Tuner-Vergleich.md) · [WinUtil im Detail](docs/WinUtil-Vergleich.md) · [Handbuch](docs/Handbuch.md)

## Linux & macOS

Eigenes App-Fenster, eigene Tweaks. Linux bringt **56**, macOS **43** plattformspezifische Einstellungen mit. Dazu kommen CPU-, RAM-, Laufwerks- und DNS-Tests, Profilverwaltung, Toplisten und ein Katalog mit **32 Paketen** für APT oder Homebrew. [Zur Desktop-Anleitung](desktop/README.md#deutsch)

## Community

**Dein Setup läuft richtig gut?** Teile eine Messung mit deinem Profil oder hol dir die Auswahl hinter einem Ranglistenplatz. Du entscheidest, was online geht. Bei fremden Profilen prüfst du zuerst, welche Einstellungen auf deinem System passen. Die Ranglisten beruhen auf den Angaben der Teilnehmer.

[⭐ Stern geben](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers) · [Fehler melden](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new/choose) · [Mitmachen](CONTRIBUTING.md) · [Änderungen](CHANGELOG.md) · [Code signing policy](docs/SignPath.md)

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1"><img alt="Downloads" src="https://img.shields.io/github/downloads/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/total?label=Downloads&amp;style=flat-square&amp;color=7546ee"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers"><img alt="GitHub Stars" src="https://img.shields.io/github/stars/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0?style=flat-square&amp;label=Stars&amp;color=ff8734"></a>
  <a href="LICENSE"><img alt="GPL 3.0 or later" src="https://img.shields.io/badge/License-GPL--3.0--or--later-433361?style=flat-square"></a>
</p>

<a href="https://www.star-history.com/#The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date&amp;theme=dark">
    <img src="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date" alt="GitHub-Sterne im Zeitverlauf" width="100%">
  </picture>
</a>
