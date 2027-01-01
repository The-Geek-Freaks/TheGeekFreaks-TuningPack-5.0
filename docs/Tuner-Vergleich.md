# Tuning Pack 5.0.2 im Vergleich

[Deutsch](#deutsch) · [English](#english)

## Deutsch

### Welche Aufgaben deckt das Pack ab?

| Vorbild und öffentlich beschriebene Funktion | Weg in TGF | Grenze |
| --- | --- | --- |
| [WinUtil](https://winutil.christitus.com/) verbindet Windows-Setup, Apps, Tweaks und Installationsmedien. | **Konfigurator** für die Auswahl. **Setup-Plan** für die verbindliche Vorschau. **Windows-ISO** für das Installationsmedium. | Die [Einzelzuordnung](WinUtil-Vergleich.md) bezieht sich auf [WinUtil 26.12.13](https://github.com/ChrisTitusTech/winutil/releases/tag/26.12.13). TGF führt keine importierten Skripte aus. |
| [O&O ShutUp10](https://manuals.oo-software.com/ooshutup10/en/docs/features/categories/app-privacy/) bündelt App-Berechtigungen. | **Tweaks & Profile → App-Berechtigungen** zeigt 25 [Windows-Richtlinien](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-privacy). **Speicher, Suche & Sync** enthält 22 weitere Optionen. | Die Richtlinien gelten geräteweit. Ausnahmen, Edition und Build beachten. Ein gelesener Registry-Wert beweist keine Verhaltensänderung in jeder App. |
| [PowerToys Awake](https://learn.microsoft.com/windows/powertoys/awake) verhindert automatisches Einschlafen. [ParkControl](https://bitsum.com/parkcontrol/) bietet Einstellungen für Netz- und Akkubetrieb. | **Energie & Akku** hält den PC mit oder ohne Display wach und wechselt vorhandene Pläne nach Leerlauf oder Stromquelle. **Wirksamkeitstest** prüft CPU-Profile. | Bei Modern Standby kann Windows [Energieanfragen im Akkubetrieb begrenzen](https://learn.microsoft.com/windows/win32/api/winbase/nf-winbase-powersetrequest). Ein Planwechsel läuft nur bei geöffneter Ansicht. |
| [Glary Startup Manager](https://www.glarysoft.com/kb/startup-manager/) ordnet Autostarts ein. | **Start & Anmeldung** vergleicht zwei Zeiträume mit je 3, 5 oder 10 Starts. Die Ereignisse 100 bis 110 werden nach Dauer und gemeldeter Verzögerung aufgeschlüsselt. | Ein fehlender Messwert bleibt leer. Die Auswertung veranlasst keinen Neustart. Windows kann das Ereignisprotokoll deaktiviert haben. |
| [WizTree](https://diskanalyzer.com/guide) zeigt große Dateien. [File Locksmith](https://learn.microsoft.com/windows/powertoys/file-locksmith) zeigt Prozesse mit Dateizugriff. | **Dateien prüfen** zeigt eine klickbare Speicherkarte, sortiert nach Größe und Typ, prüft Duplikate per SHA-256 und fragt den [Windows Restart Manager](https://learn.microsoft.com/windows/win32/api/restartmanager/nf-restartmanager-rmgetlist) ab. | Maximal 100.000 Einträge und 20 GiB Hashdaten je Scan. Die Größenliste zeigt 200 Dateien. Die Ansicht löscht keine Dateien und beendet keine Prozesse. |

### Was deckt 5.0.2 zusätzlich ab?

| Aufgabe | Quelle | Umsetzung und Grenze |
| --- | --- | --- |
| Windows-Setup migrieren | [WinUtil 26.12.13](https://github.com/ChrisTitusTech/winutil/tree/26.12.13) | 136 Kennungen im Importtest, darunter 16 direkte Setup-Zuordnungen und 120 separat prüfbare Aktionen. Vier Vorlagen wurden gespeichert und wieder eingelesen. In der [Einzelprüfung](WinUtil-Vergleich.md) stehen die Unterschiede bei Schutzvorgaben und Rücknahme. |
| Explorer und Startmenü anpassen | [Win11Debloat 2026.12.28-r2](https://github.com/Raphire/Win11Debloat/tree/2026.12.28-r2/Regfiles), [Sophia Script 8.2.0](https://github.com/farag2/Sophia-Script-for-Windows/blob/8.2.0/src/Sophia_Script_for_Windows_11/Module/Sophia.psm1) | Startordner, Laufwerksbuchstaben, Fenstergruppen, Kopierdetails und virtuelle Desktops sind einzeln wählbar. Den Effekt steuern der Windows-Build und vorhandene Richtlinien. |
| Aktuelle Windows-Schalter erkennen | [Microsoft KB5124006](https://support.microsoft.com/en-us/servicing/os/windows-11/2026/09/kb5124006-windows-11-26h1-update), [Taskleiste bei Winhance](https://winhance.net/docs/features/customizations/taskbar.html), [Startmenü bei Winhance](https://winhance.net/docs/features/customizations/start-menu.html), [ElevenForum](https://www.elevenforum.com/t/change-taskbar-preview-mode-to-list-or-thumbnail-in-windows-11.49720/) | Der Editor bietet 61 Einstellungen mit 142 Zielwerten. Bei gestaffelter Verteilung prüft er zusätzlich den vorhandenen Wert. Eine Vorschau für nicht unterstützte Varianten nennt den Grund. TGF erzwingt keine Featureflags. |
| Browser steuern | [Chrome Enterprise](https://chromeenterprise.google/policies/), [Microsoft Edge](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-policies) | 18 Chrome- und 16 Edge-Richtlinien. Die Vorschau berücksichtigt vorhandene Werte. Eine Rücknahme stellt die Richtlinie wieder her. Bereits entfernte lokale KI-Modelle muss der Browser bei Bedarf erneut laden. |
| Datenschutzprofile vergleichen | [O&O-Profilformate](https://manuals.oo-software.com/ooshutup10/en/docs/common-features/profile-structure/) | CFG und PCFG öffnen, 14 passende geräteweite Berechtigungen prüfen, ausgewählte Vorschläge als Setup-Plan oder CFG exportieren. Ausgeschaltete Einträge enthalten keinen gespeicherten ursprünglichen Windows-Wert. Unbekannte Einträge und ReplaceAll werden nicht als Änderungsauftrag ausgeführt. |
| DNS mit verschiedenen Protokollen messen | [dnsforge](https://dnsforge.de/), [Freifunk München](https://www.ffmuc.net/dns-privacy/), [Digitale Gesellschaft](https://www.digitale-gesellschaft.ch/dns/), [Dismail](https://dismail.de/info.html), [LibreDNS](https://libredns.gr/), [UncensoredDNS](https://blog.uncensoreddns.org/dns-servers/) | Je nach Protokoll gelten andere Empfänger und Verbindungskosten. TLS und HTTPS bekommen eigene Tests. Die UDP-Auswahl enthält nur für diesen Transport vorgesehene Anbieterpaare. |
| Prioritätsanhebung testen | [Windows-Prozessschnittstelle](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-setprocesspriorityboost), [Tastaturerkennung bei Tablets](https://learn.microsoft.com/en-us/windows-hardware/customize/desktop/unattend/microsoft-windows-gpiobuttons-convertibleslatemode) | Das Werkzeug unter Energieoptionen verändert den dynamischen Boost für den ausgewählten laufenden Prozess. Die ältere Registry-Kennung für den Tabletmodus steuert diese Funktion nicht. |

### Ergebnisse für 5.0.2

In allen drei Gästen wurden die 42 Windows-Profile angewendet, die Zielwerte gelesen und der vorherige Zustand wiederhergestellt. Die 16 geführten Profile sind in den 42 enthalten. Der Assistent wurde separat ausgeführt. Für alle 653 Registry-Aktionen des Offline-Konfigurators gibt es auf mindestens einem dieser Windows-Builds eine bestätigte Änderung mit Rücknahme.

| Prüfung | Windows 10 Pro | Windows 11 Pro | Windows 11 LTSC Eval |
| --- | ---: | ---: | ---: |
| Build | 19045.3803 | 26100.9711 | 26100.1742 |
| Setup-Aktionen direkt geändert und zurückgenommen | 557 | 601 | 614 |
| Setup-Ziel zunächst aktiv, erneuter Test mit verändertem Ausgangszustand | 31 | 27 | 26 |
| Durch Edition oder Version ausgeschlossen | 65 | 25 | 13 |
| Desktop-Varianten direkt geändert und zurückgenommen | 53 | 98 | 96 |
| Desktop-Varianten mit bereits passendem Wert | 5 | 7 | 6 |
| Desktop-Varianten im Gast nicht verfügbar | 84 | 37 | 40 |
| HTTPS-Antworten im DNS-Test | 85/85 | 85/85 | 85/85 |
| TLS-Antworten im DNS-Test | 65/65 | 65/65 | 65/65 |

Für die zweite Setup-Zeile sichert der Test den bereits aktiven Wert, entfernt ihn vorübergehend, führt die echte TGF-Aktion aus, nimmt sie zurück und stellt dann die Testumgebung wieder her. Die Skripte für [Setup-Ziele](../tests/SetupTargets.VM.ps1), [Testvorgaben](../tests/SetupDefaults.VM.ps1) und [Desktop-Varianten](../tests/ShellPreferences.VM.ps1) begrenzen diese Prüfungen auf eigens dafür eingerichtete Gäste. Zusätzlich liefen alle 142 Desktop-Varianten pro Gast gegen private Testschlüssel. Diese Zusatzprobe bestätigt die Registerlogik. Sie ist kein Beleg dafür, dass ein Desktop-Feature von Windows freigeschaltet wurde.

Windows Server 2025 hat auf zwei isolierten virtuellen Ethernet-Ports 15 LBFO-Konfigurationen und zwei SET-Varianten erstellt und wieder entfernt. Getestet wurden Konfiguration, Eigentumsprüfung und Rücknahme. Die Daten sagen nichts über die Aushandlung mit einem physischen Switch oder den erzielbaren Durchsatz aus.

Auf jedem der drei Systeme hat TGF alle 36 DNS-Profile auf dem aktiven virtuellen Adapter gesetzt und anschließend die ursprünglichen Einstellungen wiederhergestellt. Zusätzlich liefen alle elf DNS-Varianten der Windows-Aktionen pro Gast mit Rücknahme. Bei der automatischen Auswahl zählen die Mediane beider Server und bei Gleichstand der schlechtere p95. Diese Prüfung umfasst die IPv4-Konfiguration und den Erhalt der IPv6-Einstellungen, keinen nativ gerouteten IPv6-Anschluss.

Der [Wirksamkeitstest](Messverfahren.md) lief auf Windows 11 Pro mit sechs CPU-Profilen. Zwischen dem Median der Testphase und der Referenz lagen −0,54 bis +4,59 Prozent. Jedes Profil zeigte innerhalb mindestens einer Phase eine größere relative Spannweite als der Abstand zur Referenz. Die Zahlen sind keine Leistungsprognose für andere PCs.

Für die 32 Desktop-Pakete waren es 128 geprüfte Kombinationen aus Installation, Versionswechsel und Entfernung. Im [ersten Lauf](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/53191584395) blieben zwei Gruppen offen. Die fehlenden acht Programme pro Mac-Architektur wurden auf [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/53192575578) und [Apple Silicon](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/53194302410) separat bestätigt.

### Frühere Messreihen mit 5.0.1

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

The [direct comparison](../README.en.md#compare) covers WinUtil, Winhance, Win11Debloat and Sophia Script. The source links above include the exact versions, individual registry options and applicable editions. A matching import key does not promise identical side effects.

Version 5.0.2 passed all 42 stock Windows profiles on Windows 10 Pro, Windows 11 Pro and Windows 11 LTSC Evaluation, including restoration. All 653 setup-editor registry IDs changed a real target on at least one of the three guests and restored its previous state. For values already at their target the follow-up test used a temporarily missing value and then restored the original. The 142 desktop choices had an additional isolated registry test on each guest. Availability in the Windows UI depends on the system build, installed software, policy and rollout.

The three clients also exercised 17 HTTPS and 13 TLS resolvers with five public queries each. These short samples confirm protocol handling on the test connection only. A separate Server 2025 guest created and removed 15 LBFO teams and two SET switches with virtual adapters. No physical-switch throughput or game performance is implied.

Each Windows guest applied all 36 DNS profiles and restored its original settings. The 11 DNS options under Windows actions passed the same checks. These were IPv4 tests, with the IPv6 configuration preserved. Six CPU presets produced changes between −0.54% and +4.59% in a Windows 11 VM. Variation within at least one phase exceeded the measured difference in each case.

All 32 desktop packages passed installation, a real version change and removal on Ubuntu x64, Ubuntu ARM64, macOS Intel and Apple Silicon. See the [original run](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/53191584395) and the [Intel](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/53192575578) and [Apple Silicon](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/53194302410) retries.

### Previous 5.0.1 tests

The table above links to the original product documentation. The comparison covers documented workflows. TGF combines Windows setup and local plan review, privacy policies, timed power requests, processor experiments, boot analysis and read-only file inspection. The Windows application uses its own WPF editor. On Linux and macOS, TGF opens a dedicated application window using the platform’s WebKit engine.

Each of the three Windows guests ran 38 stock profiles, 16 guided flows, six CPU presets with independent AC/DC restoration and six CPU A/B/A series. Windows 10 Pro supported 41 of the 47 additional policies. Windows 11 Pro and Enterprise LTSC Evaluation each supported 46. The checks matched the installed policy templates and verified original values after undo. A separate three-run baseline and three-run follow-up verified the four-component benchmark without a GPU, including the local profile check.

A desktop VM cannot establish a battery-life improvement or a gaming performance claim. The tests used real Windows power settings and simulated idle thresholds. No games were launched. Files were compared in a test directory, including equal-size files with different contents, hard links and a real open handle. The 100,000-entry and 20 GiB hash limits apply per scan.

[Back to downloads](../README.en.md#downloads)
