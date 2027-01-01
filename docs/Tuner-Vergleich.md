# Tuning Pack 5.0.1 im Vergleich

[Deutsch](#deutsch) · [English](#english)

## Deutsch

### Welche Aufgaben deckt das Pack ab?

| Vorbild und öffentlich beschriebene Funktion | Weg in TGF | Grenze |
| --- | --- | --- |
| [WinUtil](https://winutil.christitus.com/) verbindet Windows-Setup, Apps, Tweaks und Installationsmedien. | **Konfigurator** für die Auswahl. **Setup-Plan** für die verbindliche Vorschau. **Windows-ISO** für das Installationsmedium. | Die [Einzelzuordnung](WinUtil-Vergleich.md) bezieht sich auf [WinUtil 26.12.13](https://github.com/ChrisTitusTech/winutil/releases/tag/26.12.13). TGF führt keine importierten Skripte aus. |
| [O&O ShutUp10](https://manuals.oo-software.com/ooshutup10/en/docs/features/categories/app-privacy/) bündelt App-Berechtigungen. | **Tweaks & Profile → App-Berechtigungen** zeigt 25 [Windows-Richtlinien](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-privacy). **Speicher, Suche & Sync** enthält 22 weitere Optionen. | Die Richtlinien gelten geräteweit. Ausnahmen, Edition und Build beachten. Ein gelesener Registry-Wert beweist keine Verhaltensänderung in jeder App. |
| [PowerToys Awake](https://learn.microsoft.com/windows/powertoys/awake) verhindert automatisches Einschlafen. [ParkControl](https://bitsum.com/parkcontrol/) bietet Einstellungen für Netz- und Akkubetrieb. | **Energie & Akku** hält den PC mit oder ohne Display wach und wechselt vorhandene Pläne nach Leerlauf oder Stromquelle. **Wirksamkeitstest** prüft CPU-Profile. | Bei Modern Standby kann Windows [Energieanfragen im Akkubetrieb begrenzen](https://learn.microsoft.com/windows/win32/api/winbase/nf-winbase-powersetrequest). Ein Planwechsel läuft nur bei geöffneter Ansicht. |
| [Glary Startup Manager](https://www.glarysoft.com/kb/startup-manager/) ordnet Autostarts ein. | **Start & Anmeldung** vergleicht zwei Zeiträume mit je 3, 5 oder 10 Starts. Die Ereignisse 100 bis 110 werden nach Dauer und gemeldeter Verzögerung aufgeschlüsselt. | Ein fehlender Messwert bleibt leer. Die Auswertung veranlasst keinen Neustart. Windows kann das Ereignisprotokoll deaktiviert haben. |
| [WizTree](https://diskanalyzer.com/guide) zeigt große Dateien. [File Locksmith](https://learn.microsoft.com/windows/powertoys/file-locksmith) zeigt Prozesse mit Dateizugriff. | **Dateien prüfen** sortiert nach Größe und Typ, prüft Duplikate per SHA-256 und fragt den [Windows Restart Manager](https://learn.microsoft.com/windows/win32/api/restartmanager/nf-restartmanager-rmgetlist) ab. | Maximal 100.000 Einträge und 20 GiB Hashdaten je Scan. Die Größenliste zeigt 200 Dateien. Die Ansicht löscht keine Dateien und beendet keine Prozesse. |

### Was wurde geprüft?

Tests vom 1. Januar 2027 mit getrennten Windows-Gästen. Die Tabellenzeilen zählen erfolgreiche Abläufe. Dieselbe Einstellung kann in mehreren Profilen vorkommen.

| Ablauf | Windows 10 Pro | Windows 11 Pro | Windows 11 LTSC Eval |
| --- | ---: | ---: | ---: |
| Windows-Build | 19045.3803 | 26100.4349 | 26100.1742 |
| Neue Richtlinien mit Vorlage, Anwendung, Rücklesen und Rücknahme | 41 | 46 | 46 |
| Durch Versionsgrenzen ausgeschlossen | 6 | 1 | 1 |
| Geladene, angewendete und zurückgenommene Profile | 38 | 38 | 38 |
| Zusätzlich über den Assistenten geprüfte Einsteigerziele | 16 | 16 | 16 |
| CPU-Profile mit Rücknahme für Netz- und Akkuwerte | 6 × 2 | 6 × 2 | 6 × 2 |
| CPU-Messreihen mit Ausgangswert, Test und Kontrolle | 6 | 6 | 6 |
| Systembenchmark ohne GPU mit Profilabgleich | 3 + 3 | 3 + 3 | 3 + 3 |

Die Windows-10-VM zeigte den Wechsel der Mauszeigeroption in den Aufnahmeeinstellungen und den wiederhergestellten Ausgangszustand. Für die Dateiprüfung wurden unter anderem zwei echte Kopien, eine gleich große abweichende Datei, ein Hardlink, ein Verzeichnislink und eine exklusive Dateisperre eingesetzt. Beim Wachmodus zeigte Windows je nach Auswahl eine oder zwei Anfragen. Nach Stopp und Zeitablauf waren es null.

Die Messungen belegen die Funktion in den Gästen. Sie belegen weder ein FPS-Plus noch eine längere Akkulaufzeit. Akkueinstellungen wurden separat geschrieben und zurückgelesen. In den Gästen war kein echter Akkuwechsel möglich. Für den Leerlaufwechsel wurden die Grenzwerte simuliert und echte Pläne gewechselt. Es wurden keine Spiele gestartet.

[Messverfahren](Messverfahren.md) · [Handbuch](Handbuch.md) · [Zurück](../README.md)

## English

The table above links to the original product documentation. The comparison covers documented workflows. TGF combines Windows setup and local plan review, privacy policies, timed power requests, processor experiments, boot analysis and read-only file inspection. The Windows application uses its own WPF editor. On Linux and macOS, TGF opens a dedicated application window using the platform’s WebKit engine.

Each of the three Windows guests ran 38 stock profiles, 16 guided flows, six CPU presets with independent AC/DC restoration and six CPU A/B/A series. Windows 10 Pro supported 41 of the 47 additional policies. Windows 11 Pro and Enterprise LTSC Evaluation each supported 46. The checks matched the installed policy templates and verified original values after undo. A separate three-run baseline and three-run follow-up verified the four-component benchmark without a GPU, including the local profile check.

A desktop VM cannot establish a battery-life improvement or a gaming performance claim. The tests used real Windows power settings and simulated idle thresholds. No games were launched. Files were compared in a test directory, including equal-size files with different contents, hard links and a real open handle. The 100,000-entry and 20 GiB hash limits apply per scan.

[Back to downloads](../README.en.md#downloads)
