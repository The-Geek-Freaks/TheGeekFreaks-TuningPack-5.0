# TGF Tuning Pack 5.0.2

`../scripts/AppShell.cs` lädt `gui/Shell.xaml` und den Werkzeugkatalog `modules.json`. `gui/OpenModule.ps1` ruft die registrierte Funktion im STA-Runspace auf. Für die klassische Anwendung bleibt der Start über `launcher.ps1` erhalten. Die C++-Quellen für die beiden Direct3D-Messungen liegen in `../scripts`.

- `core/CatalogQuality.ps1` bewertet die Einträge. `core/SessionRollback.ps1` ermittelt die letzte Sitzung.
- `core/FirmwareFacts.ps1` liefert die 15 schreibgeschützten BIOS-Einträge für den Katalog und die Hardware-Ansicht.
- `core/MemoryTargets.ps1` führt die Speicheroptionen über das Windows-Modul MMAgent aus. Pro Ziel gibt es einen Beleg für alle zugehörigen Kennungen.
- `core/TrialReports.ps1` liest CPU-Exporte und berechnet die Anzeigewerte für `gui/TrialReportsView.ps1` aus den Einzelmessungen.
- `core/Experiment.ps1` begrenzt A/B/A-Tests auf freigegebene Prozessorwerte und hält abgebrochene Wiederherstellungen fest.
- `core/CommunityLab.ps1` prüft die freigegebenen Felder lokaler Berichte.

- `gui/WinUtilActionsView.ps1` und `gui/WinUtilActions.xaml` stellen die Einzelfunktionen bereit. `core/WinUtilActions.ps1` prüft die Zuordnung zu den sieben lokalen Parity-Modulen. Eine Importkennung wird nie als Befehl ausgeführt. Die Prüfsummen der beiden statischen Kataloge beziehen sich auf UTF-8 ohne BOM mit LF-Zeilenenden.
- `gui/GuidedSetupView.ps1` zeigt die Einsteigerprofile aus `config/guided.json`. `core/GuidedSetup.ps1` prüft die Registry-Ziele und die aktive Sitzung. `core/GuideWorker.ps1` führt die Auswahl nach erneuter Prüfung im bestätigten Konto aus. `tests/GuidedSetup.Tests.ps1` prüft die Grenzen mit simulierten Änderungen.
- `config/app-presets.json` enthält die sieben App-Vorlagen. `core/WinUtilImport.ps1` bewertet importierte Schlüssel. `core/MigrationPlan.ps1` kennt die festen Ziele für die Navigation aus dem Vergleich.
- `core/SetupPlan.ps1` prüft Auswahl, Konflikte und Freigabe. Der integrierte [WPF-Konfigurator](gui/ConfiguratorView.ps1) nutzt [denselben Katalog](core/Configurator.ps1) in einem schreibgeschützten Hintergrundprozess.
- `core/AppQueue.ps1`, `core/WindowsFeatures.ps1`, `core/AppxManager.ps1` und `core/UpdatePolicies.ps1` führen die einzelnen Schritte aus. `core/InstallMedia.ps1` bearbeitet eine Offline-Kopie.
- `core/SandboxLab.ps1` erzeugt die Gastprüfung. `core/TweakFacts.ps1` validiert die Ergebnisse und ordnet sie dem Katalog zu. Der mitgelieferte Nachweis in `config/vm-evidence.json` gehört zum geprüften Stand der Registry-Befehle und muss nach inhaltlichen Änderungen neu geprüft werden.

## Aufbau der Hybridfassung

Der WPF-Host und Windows PowerShell 5.1 verwenden denselben Adapter in `core/NativeBridge.cs`. Die x64-DLL wird über ihren lokalen absoluten Pfad geladen. Vorher prüft der Adapter den SHA-256-Wert aus `core/NativeStamp.cs` und anschließend die Schnittstellenversion. Die Prüfsumme erkennt inkonsistente Builds und ersetzt keine Signatur. `scripts/ShellMonitor.cs` zeichnet den Verlauf ohne externen Messprozess.

- `native/src/registry.rs` liest typisierte Werte und vergleicht vor dem Schreiben den erwarteten Zustand. Der erneute Vergleich reduziert das Zeitfenster für fremde Änderungen, bietet aber keine atomare Windows-Transaktion. Sicherungen und Journal bleiben im bestehenden Format. Ein ungewöhnlich terminierter Text lässt sich mit einer passenden Altsicherung zurücknehmen. Neue Änderungen an solchen Ausgangswerten bleiben gesperrt.
- `native/src/metrics.rs` liest Windows-Zeit, RAM, Laufwerk und Stromstatus. Auf Systemen mit mehreren Prozessorgruppen können CPU-Zähler eine andere Gruppe erfassen als die geräteweite Prozessoranzahl.
- `core/FrameReader.cs` liest die CSV-Zeilen, trennt Quellen und ermittelt Budgetüberschreitungen. `native/src/statistics.rs` berechnet Perzentile, langsamste Frames, wiederkehrende Spitzen und maximal 90 Zeitabschnitte. Fehlende Zeilen unterbrechen die Auswertung wiederkehrender Spitzen.
- `scripts/Build.ps1` baut mit Rust und Cargo für Windows x64, Windows PowerShell 5.1 und dem .NET-Framework-Compiler. Standard ist die lokale Toolchain. Mit `-Toolchain 1.100.0-x86_64-pc-windows-gnu` lässt sich die hier geprüfte GNU-Toolchain wählen. Das Rust-Projekt hat keine externen Crates. `scripts/BuildNative.ps1 -Tests` führt die Rust-Tests aus. Nach Änderungen des Katalogs `tests/Configurator.Tests.ps1` ausführen. `scripts/Package.ps1 -Destination <Ordner>` erwartet einen vorhandenen Ausgabeordner ohne gleichnamiges ZIP oder portable EXE.
- Der vorherige Stand bleibt separat im früheren Ausgabeordner. Die Hybridfassung muss vollständig in einen eigenen Ordner entpackt werden. Dateien unterschiedlicher Builds nicht mischen.

[Start, Profile und Rücknahme](../README.md) · [Änderungen](../CHANGELOG.md)

- `gui/StartCenter.ps1` und `gui/StartCenter.xaml` zeigen den Systemcheck. `core/Planner.ps1` prüft Auswahlen, Kollisionen und die Freigabe.
- `launcher.ps1` trennt lesende Vorschau und interaktiven Betrieb.
- `core/TweakEngine.ps1` lädt den Katalog und steuert Anwenden, Prüfen und Rücknahme. `RegistryChanges.ps1`, `MouseFix.ps1` und `PowerPlan.ps1` übernehmen die jeweiligen Sicherungen.
- `gui/MainWindow.ps1` lädt die Hauptansicht aus `MainWindow.XAML.ps1` und die aktiven Tab-Handler aus `MainWindow.TabHandlers.ps1`.
- `profiles` enthält die eingebauten Profile. Importierte Profile verweisen auf bekannte Katalog-IDs.
- `core/Preview.ps1` prüft Profile und Katalogbefehle ohne deren Ausführung.

Systemcheck, Spielanalyse und Messreihen liegen in gui/DiagnosticsView.ps1, gui/FrameView.ps1 und gui/BenchmarkView.ps1. Die Messdaten stammen aus core/Diagnostics.ps1, core/NetworkQuality.ps1, core/FrameTimes.ps1 und core/BenchmarkEngine.ps1. Die zugehörigen Prüfungen liegen in ../tests.
