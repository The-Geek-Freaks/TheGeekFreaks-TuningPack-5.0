# Code signing policy

Das TGF Tuning Pack 5.0 besitzt bisher kein öffentlich vertrauenswürdiges SignPath-Zertifikat. Ein lokal signierter Testbuild ist an „TGF Tuning Pack 5.0 Local Test Signing“ erkennbar. Ein bestätigter Zeitstempel allein belegt keine Herausgeberidentität. Installiere für ein Testpaket kein zusätzliches Stammzertifikat auf deinem PC.

## Herkunft der Dateien

Der [manuelle Workflow](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-build.yml) läuft nur für `main` auf einem von GitHub gehosteten Windows-2025-Runner. Er hat ausschließlich Lesezugriff auf den Repository-Inhalt und entfernt die generierten Dateien aus seinem frischen Checkout. Dann baut er die Rust-DLL, den Launcher, beide Benchmark-Helfer, das ZIP und die portable EXE aus den Quellen. Das Windows-Programm prüft den eingebetteten SHA-256-Wert des nativen Kerns. Die Tests im Workflow prüfen zusätzlich die Versionsangaben und die Übereinstimmung der eingebetteten Dateien.

Der [erste erfolgreiche Lauf](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52753762992) gehört zu `e64f8b1`. Ein neuer Stand braucht einen eigenen Lauf. Das unsignierte Prüfartefakt liegt jeweils sieben Tage in GitHub Actions. Der Workflow startet keine Spiele, signiert keine Dateien und veröffentlicht kein Release. Die Rust-Version und Cargo-Abhängigkeiten sind festgelegt. Das Runner-Image und die GCC-Version können sich ändern.

## SignPath und Freigabe

Die [SignPath Foundation](https://signpath.org/terms) prüft die Aufnahme unabhängig. Vor einer Signierung müssen Verantwortliche für Änderungen, Prüfung und Freigabe benannt sein. Auch die Projektfreigabe, die Mehrfaktor-Authentifizierung und die Richtlinien für die Datenverarbeitung müssen bestätigt sein. Eine öffentliche Signatur wird erst nach positiver Prüfung ausgewiesen.

Die portable EXE enthält ein ZIP als .NET-Ressource. Daher müssen Launcher und Benchmark-Helfer vor dem Einbetten und die portable EXE anschließend signiert werden. Falls die Rust-DLL signiert wird, muss der Launcher ihren finalen Hash enthalten. Die [GitHub-Anbindung](https://docs.signpath.io/trusted-build-systems/github) und die Herkunft beider Buildstufen müssen mit SignPath abgestimmt werden. Dieser Workflow enthält weder ein SignPath-Token noch eine automatische Signaturanfrage.

## Datenschutz und Entfernung

Die [Hinweise zu Onlinefunktionen](Handbuch.md#lokale-daten-und-onlinefunktionen) erklären optionale Übertragungen. Rankingdaten und Profile werden erst nach Vorschau und Bestätigung gesendet. Ein lokal gespeicherter Löschbeleg gehört zum Windows-Konto. Nimm eigene Veröffentlichungen über **Meine Einträge** zurück, bevor du diese Belege entfernst.

Beende das portable Programm und sichere zuerst deine Profile, Rücknahmebelege und Einstellungen. Nimm gewünschte Änderungen im jeweiligen Werkzeug zurück. Ein Löschen des Programmordners macht Systemänderungen nicht rückgängig. Den entpackten Programmordner und die portable EXE kannst du danach löschen. Installierte Drittprogramme verwaltest du getrennt unter **Einstellungen → Apps**. [Grenzen der Rücknahme](Handbuch.md#installation-und-wiederherstellung)
