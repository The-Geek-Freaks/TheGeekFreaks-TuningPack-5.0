# Code signing policy

Die Windows-Ausgabe **5.0.1** ist unsigniert. Die Mac-App wird beim Packen lokal signiert und hat keine Apple-Notarisierung. GitHub-Herkunftsnachweise verbinden eine Datei mit einem Build und dem zugehörigen Quellstand. Sie ersetzen keine Herausgebersignatur.

## Downloads prüfen

Wähle die Datei aus dem [Release v5.0.1](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1). Vergleiche ihren SHA-256-Wert mit der Tabelle im Release. Für die zusätzliche Herkunftsprüfung mit der [GitHub CLI](https://cli.github.com/) gibt es je nach Plattform zwei Befehle. Ersetze den Dateinamen durch den tatsächlichen Download und prüfe das Archiv vor dem Entpacken.

```sh
gh attestation verify TGF-Tuning-Pack-5.0.1.exe --repo The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0 --signer-workflow The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/.github/workflows/tgf-build.yml --source-ref refs/heads/main
gh attestation verify TGF-Tuning-Pack-5.0.1-macOS-arm64.zip --repo The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0 --signer-workflow The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/.github/workflows/tgf-desktop.yml --source-ref refs/heads/main
```

Der erste Befehl gilt für die Windows-EXE und die Windows-ZIP. Der zweite gilt für die Linux- und macOS-Archive. Mit `--source-digest` und dem vollständigen Commit aus dem Release kannst du zusätzlich den exakten Quellstand festlegen. Beim [früheren Release v5.0](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0) wurden die sechs Dateien nachträglich über den historischen Workflow `tgf-v5-release.yml` geprüft.

## Verify a download

Download an asset from [release v5.0.1](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0.1) and compare its SHA-256 checksum with the release table. Run the first command above for Windows or the second for Linux and macOS, using the exact filename you downloaded. Add `--source-digest` followed by the full release commit to pin the source. GitHub build attestations confirm provenance. Windows executables are unsigned and the macOS app has no Apple notarization.

## Herkunft der Dateien

Der [Windows-Build](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-build.yml) läuft nur für `main` auf einem von GitHub gehosteten Windows-2025-Runner. Der Build-Job hat ausschließlich Lesezugriff auf den Repository-Inhalt und entfernt die generierten Dateien aus seinem frischen Checkout. Dann baut er die Rust-DLL, den Launcher, beide Benchmark-Helfer, das ZIP und die portable EXE aus den Quellen. Das Windows-Programm prüft den eingebetteten SHA-256-Wert des nativen Kerns. Die Tests im Workflow prüfen zusätzlich die Versionsangaben und die Übereinstimmung der eingebetteten Dateien.

Der [erste erfolgreiche Lauf](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52753762992) gehört zu `e64f8b1`. Ein neuer Stand braucht einen eigenen Lauf. Das unsignierte Prüfartefakt liegt jeweils sieben Tage in GitHub Actions. Ein separater Linux-Job signiert den Herkunftsnachweis. Die Programmdateien bleiben unverändert. Der Workflow startet keine Spiele und veröffentlicht kein Release. Die Rust-Version und Cargo-Abhängigkeiten sind festgelegt. Das Runner-Image und die GCC-Version können sich ändern.

## SignPath und Freigabe

Die [SignPath Foundation](https://signpath.org/terms) prüft die Aufnahme unabhängig. Vor einer Signierung müssen Verantwortliche für Änderungen, Prüfung und Freigabe benannt sein. Auch die Projektfreigabe, die Mehrfaktor-Authentifizierung und die Richtlinien für die Datenverarbeitung müssen bestätigt sein. Eine öffentliche Signatur wird erst nach positiver Prüfung ausgewiesen.

Die portable EXE enthält ein ZIP als .NET-Ressource. Daher müssen Launcher und Benchmark-Helfer vor dem Einbetten und die portable EXE anschließend signiert werden. Falls die Rust-DLL signiert wird, muss der Launcher ihren finalen Hash enthalten. Die [GitHub-Anbindung](https://docs.signpath.io/trusted-build-systems/github) und die Herkunft beider Buildstufen müssen mit SignPath abgestimmt werden. Dieser Workflow enthält weder ein SignPath-Token noch eine automatische Signaturanfrage.

## Datenschutz und Entfernung

Die [Hinweise zu Onlinefunktionen](Handbuch.md#lokale-daten-und-onlinefunktionen) erklären optionale Übertragungen. Rankingdaten und Profile werden erst nach Vorschau und Bestätigung gesendet. Ein lokal gespeicherter Löschbeleg gehört zum Windows-Konto. Nimm eigene Veröffentlichungen über **Meine Einträge** zurück, bevor du diese Belege entfernst.

Beende das portable Programm und sichere zuerst deine Profile, Rücknahmebelege und Einstellungen. Nimm gewünschte Änderungen im jeweiligen Werkzeug zurück. Ein Löschen des Programmordners macht Systemänderungen nicht rückgängig. Den entpackten Programmordner und die portable EXE kannst du danach löschen. Installierte Drittprogramme verwaltest du getrennt unter **Einstellungen → Apps**. [Grenzen der Rücknahme](Handbuch.md#installation-und-wiederherstellung)
