**Deutsch** · [English](README.en.md) &nbsp; / &nbsp; [Downloads](#downloads) · [Vergleich](#vergleich) · [Community](#community)

<a href="#downloads">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/tgf5-hardware.png">
    <img src="docs/tgf5-hardware.gif" alt="The Geek Freaks · Tuning Pack 5 · Windows, Linux, macOS" width="100%">
  </picture>
</a>

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2.exe"><img alt="Für Windows herunterladen" src="https://img.shields.io/badge/Windows_x64-EXE-7944ed?style=for-the-badge"></a>
  <a href="#downloads"><img alt="Linux &amp; macOS" src="https://img.shields.io/badge/Linux_%2B_macOS-ARM64_%2F_x64-393150?style=for-the-badge"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.2"><img alt="Release 5.0.2" src="https://img.shields.io/badge/Release-5.0.2-e3651d?style=for-the-badge&amp;logo=github"></a>
</p>

## Welcher Tweak bringt wirklich was?

**Was bringt der Tweak auf deinem PC?** Lass zwei CPU-Konfigurationen gegeneinander antreten, finde Ruckler in deinen Framezeiten und miss, welcher DNS-Anbieter an deinem Anschluss zuverlässig antwortet.

| 63 Werkzeuge | 42 Profile | 245 Apps | 36 DNS-Profile | 25 Adapterprofile |
| :---: | :---: | :---: | :---: | :---: |
| In einem Fenster | 16 geführte Ziele | WinGet-Katalog | Zeit und Ausfälle | Passend zum Treiber |

![Tuning Pack 5 unter Windows 11 mit Hardwareübersicht, Live-Auslastung und Schnellaktionen](docs/dashboard-502.png)

## Downloads

| System | Tuning Pack 5.0.2 | Start |
| --- | --- | --- |
| **Windows 10 & 11** | [**EXE · x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2.exe) · [ZIP · x64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2.zip) | EXE in einem beschreibbaren Ordner starten. Beim ZIP alles entpacken und `TGF5.exe` öffnen. |
| **Linux** | [**x64**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-Linux-amd64.tar.gz) · [ARM64](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-Linux-arm64.tar.gz) | Entpacken, `tgf5-view` daneben lassen und `./tgf5` ohne sudo starten. GTK 3 und WebKitGTK 4.1 werden benötigt. |
| **macOS** | [**Apple Silicon**](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-macOS-arm64.zip) · [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2-macOS-amd64.zip) | ZIP entpacken und die App öffnen. |

[Release & Prüfsummen](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.2) · [Herkunft prüfen](docs/SignPath.md#downloads-prüfen) · [The Geek Freaks](https://thegeekfreaks.de/tuning-pack/)

**Das Pack aktualisiert sich unter Windows, Linux und macOS direkt in der App.** Bei 5.0 und 5.0.1 brauchst du diesen Download noch einmal. Ab 5.0.2 zeigt dir **Updates** neue stabile Versionen an. Du siehst vorab, was sich ändert, und entscheidest zwischen **Jetzt aktualisieren** und **Später**.

Die App prüft die signierte Dateiliste und die Prüfsumme. Alle sechs Downloads haben GitHub-Herkunftsnachweise. Die Windows-EXE hat noch keine Authenticode-Signatur, die Mac-App keine Apple-Notarisierung. [So prüfst du die Dateien](docs/SignPath.md#downloads-prüfen).

## Was dein Windows draufhat

**🎮 Ruckler aufspüren**

Öffne zwei Framezeitdateien in der Spielanalyse und vergleiche Durchschnitt, 1%-Lows und langsame Einzelbilder. Mit DPC- und Interruptdaten kannst du anschließend nach auffälligen Treibern suchen.

**⚡ CPU-Profile auf den Prüfstand stellen**

Wähle zum Beispiel **Leise arbeiten** oder **Kurze Lastspitzen**. TGF misst zuerst deinen PC, dann das Testprofil und nach der automatischen Rücknahme noch einmal deinen PC. Du siehst Einzelkern- und Mehrkernwerte, Streuung und Kontrollabweichung. Erst danach entscheidest du, ob du das Profil behältst.

Mit **Messreihen vergleichen** öffnest du bis zu 24 gespeicherte Tests auf einmal. Wechsle vom Gesamtwert zu einzelnen Threads und prüfe jede Messung bis zum Rohwert.

![Sechs CPU-Profile mit Ausgangswert, Test, Kontrolle nach Rücknahme, Drift und Streuung in Windows 11 Pro](docs/experiment-502.png)

*Wie gut sind +4,59 %? Bei „Leise arbeiten“ streuten die Werte in der Test-VM um bis zu 16,13 %. Deshalb empfiehlt das Pack einen zweiten Durchlauf.*

**🌐 DNS und Netzwerk auf deine Leitung abstimmen**

Vergleiche **UDP**, **DNS über HTTPS** und **DNS über TLS** in getrennten Tests. Du bestimmst, welche Dienste die Anfragen bekommen. Der UDP-Test zeigt Antwortzeiten, p95 und Ausfälle. Der Adapterberater prüft vorab, was dein Treiber unterstützt.

**🛠️ Windows aufsetzen, ohne alles einzeln anzuklicken**

Stell dir im **Offline-Konfigurator** dein Windows zusammen. Wähle Profile, Apps, Windows-Funktionen und Update-Einstellungen. Prüfe Konflikte und nimm deinen Plan als JSON mit zum nächsten Rechner. Von **1.775 Katalogeinträgen** stehen **653 Registry-Aktionen** für den Setup-Plan bereit. Der Katalog enthält auch Anleitungen, alternative Kennungen und gesperrte Altbefehle.

**🧭 Einsteigen oder tief eintauchen**

**Einfach starten** bringt dich mit 19 freiwilligen Fragen zu 16 Einsteigerzielen. **Windows-Aktionen** bietet 120 Aktionen mit 316 Varianten. Unter **Windows-Abläufe** kannst du eigene Schritte sortieren oder mit einer von sieben Vorlagen starten. **KI einschränken** bündelt sechs getrennte Optionen für Editor, Paint, Edge und den Windows-KI-Dienst. Prüfe vor jedem Schritt den Rückweg. Entfernte Pakete und gelöschte Daten lassen sich nicht immer wiederherstellen.

**🔎 Hardware prüfen**

Lies BIOS-Version, UEFI-Startmodus, TPM-Status und den aktiven Energieplan aus. Unter **BIOS / UEFI** siehst du auch, welche Angaben dein Rechner liefert und welche du im Grafiktreiber oder im UEFI prüfen musst.

**🗂️ Platzfresser finden**

Öffne in der Speicherkarte die größten Ordner, filtere nach Dateityp oder Name und prüfe mögliche Duplikate anhand ihres Inhalts. Die Statistik nach Dateityp kannst du ohne persönliche Dateipfade exportieren.

## Vergleich

| Aufgabe | **TGF 5.0.2** | [WinUtil](https://github.com/ChrisTitusTech/winutil/tree/26.12.13) | [Winhance](https://winhance.net/docs/) | [Win11Debloat](https://github.com/Raphire/Win11Debloat/tree/2026.12.28-r2) | [Sophia Script](https://github.com/farag2/Sophia-Script-for-Windows/tree/8.2.0) |
| --- | --- | --- | --- | --- | --- |
| Systeme | **Windows, Linux, macOS** | Windows | Windows | Windows | Windows |
| Software | **245 Paket-IDs**, davon 222 mit Chocolatey-Zuordnung | [241 Katalogeinträge](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/applications.json) | [WinGet, Store, Chocolatey, Direktdownload](https://winhance.net/docs/features/software-apps/external-apps.html) | App-Auswahl und Entfernung | AppX, Laufzeitpakete und WSL |
| Windows einrichten | **42 Profile**, 7 Ablaufvorlagen und ISO-Assistent | [4 Vorlagen](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/preset.json) und Win11 Creator | Konfiguration, Autounattend und WIMUtil | Voreinstellungen und eigene Auswahllisten | PowerShell-Vorlage und Wrapper |
| DNS | **36 DNS-Profile**, 17 HTTPS- und 13 TLS-Ziele | [8 DNS-Profile](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/dns.json) | — | — | DNS über HTTPS |
| CPU-Tuning messen | **Vorher → Profil → Rücknahme → Kontrollmessung** | — | — | — | — |
| Ruckler untersuchen | **Zwei Framezeitaufnahmen** samt 1%-Lows vergleichen | — | — | — | — |
| Profil zum Benchmark | **Aus der Rangliste laden, lokal prüfen, selbst freigeben** | — | — | — | — |

**Stand 1. Januar 2027.** Die Tabelle vergleicht dokumentierte Funktionen. „—“ heißt, dass die verlinkte Fassung diesen Ablauf nicht beschreibt. Die Zahlen zu TGF beziehen sich auf Windows. [Details, Quellen und weitere Tools](docs/Tuner-Vergleich.md#deutsch) · [WinUtil im Detail](docs/WinUtil-Vergleich.md) · [Messverfahren](docs/Messverfahren.md) · [Handbuch](docs/Handbuch.md)

## Linux & macOS

Eigenes App-Fenster, eigene Tweaks. Linux bringt **56**, macOS **43** plattformspezifische Einstellungen mit. Dazu kommen CPU-, RAM-, Laufwerks- und DNS-Tests, Profilverwaltung, Toplisten und ein Katalog mit **32 Paketen** für APT oder Homebrew. [Zur Desktop-Anleitung](desktop/README.md#deutsch)

## Community

**Dein Setup läuft richtig gut?** Teile eine Messung mit deinem Profil oder hol dir die Auswahl hinter einem Ranglistenplatz. Du entscheidest, was online geht. Bei fremden Profilen prüfst du zuerst, welche Einstellungen auf deinem System passen. Die Ranglisten beruhen auf den Angaben der Teilnehmer.

[⭐ Stern geben](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers) · [Fehler melden](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new/choose) · [Mitmachen](CONTRIBUTING.md) · [Änderungen](CHANGELOG.md) · [Code signing policy](docs/SignPath.md)

<p align="center">
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.2"><img alt="Downloads" src="https://img.shields.io/github/downloads/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/total?label=Downloads&amp;style=flat-square&amp;color=7546ee"></a>
  <a href="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/stargazers"><img alt="GitHub Stars" src="https://img.shields.io/github/stars/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0?style=flat-square&amp;label=Stars&amp;color=ff8734"></a>
  <a href="LICENSE"><img alt="GPL 3.0 or later" src="https://img.shields.io/badge/License-GPL--3.0--or--later-433361?style=flat-square"></a>
</p>

<a href="https://www.star-history.com/#The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date&amp;theme=dark">
    <img src="https://api.star-history.com/svg?repos=The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0&amp;type=Date" alt="GitHub-Sterne im Zeitverlauf" width="100%">
  </picture>
</a>
