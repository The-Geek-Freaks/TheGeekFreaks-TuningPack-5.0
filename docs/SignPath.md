# Code signing policy

Das TGF Tuning Pack 5.0 besitzt bisher kein öffentlich vertrauenswürdiges SignPath-Zertifikat. Ein lokal signierter Testbuild ist an „TGF Tuning Pack 5.0 Local Test Signing“ erkennbar. Ein bestätigter Zeitstempel allein belegt keine Herausgeberidentität. Installiere für ein Testpaket kein zusätzliches Stammzertifikat auf deinem PC.

## Downloads prüfen

Für alle sechs [Downloads von v5.0](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/tag/v5.0) kannst du vor dem Öffnen die GitHub Artifact Attestation prüfen. Wechsle im Terminal in den Downloadordner und ersetze bei Bedarf den Dateinamen durch den der ZIP- oder TAR.GZ-Datei. Verwende die aktuelle [GitHub CLI](https://cli.github.com/) und melde dich bei Bedarf mit `gh auth login` an.

```sh
gh attestation verify TGF-Tuning-Pack-5.0.exe --repo The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0 --signer-workflow The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/.github/workflows/tgf-v5-release.yml --source-ref refs/heads/main
```

Der [Release-Workflow](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-v5-release.yml) stellt die Dateien aus den ursprünglichen GitHub-Actions-Archiven zusammen. Er prüft für jede Datei den [festgehaltenen SHA-256-Wert](../.github/assemble-v5.py) und vergleicht sie bytegenau mit dem öffentlichen Download. Der Nachweis nennt den Commit dieses nachträglichen Abgleichs. Die ursprünglichen Builds stammen aus [Windows · b4bc323](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52948476459) und [Linux und macOS · ffe5393](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52790347441).

Für die Prüfung des Nachweises brauchst du die zeitlich befristeten Build-Archive nicht.

Bei weiteren Builds erstellen [Windows](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-build.yml) und [Linux/macOS](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-desktop.yml) nach den Tests eigene Nachweise. Für diese Dateien verwende im Befehl den jeweiligen Workflow. Die Prüfung bestätigt die Herkunft der Datei. Sie ersetzt weder Windows Authenticode noch die Apple-Notarisierung.

## Verify a download

Run the command above in the download directory with the [GitHub CLI](https://cli.github.com/). Substitute the exact name of the downloaded EXE, ZIP or TAR.GZ file. Verify the archive before extracting it. The [v5.0 workflow](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-v5-release.yml) assembles the six files from the original build archives and checks each against its fixed SHA-256 and the public download. Its attestation identifies that later workflow run. The original builds are [Windows](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52948476459) and [Linux and macOS](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52790347441).

You can still verify the attestation after the build archives expire. For later build outputs, replace `tgf-v5-release.yml` with `tgf-build.yml` for Windows or `tgf-desktop.yml` for Linux and macOS. Attestations verify provenance. They do not provide Windows Authenticode signatures or Apple notarization.

## Herkunft der Dateien

Der [Windows-Build](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/workflows/tgf-build.yml) läuft nur für `main` auf einem von GitHub gehosteten Windows-2025-Runner. Der Build-Job hat ausschließlich Lesezugriff auf den Repository-Inhalt und entfernt die generierten Dateien aus seinem frischen Checkout. Dann baut er die Rust-DLL, den Launcher, beide Benchmark-Helfer, das ZIP und die portable EXE aus den Quellen. Das Windows-Programm prüft den eingebetteten SHA-256-Wert des nativen Kerns. Die Tests im Workflow prüfen zusätzlich die Versionsangaben und die Übereinstimmung der eingebetteten Dateien.

Der [erste erfolgreiche Lauf](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52753762992) gehört zu `e64f8b1`. Ein neuer Stand braucht einen eigenen Lauf. Das unsignierte Prüfartefakt liegt jeweils sieben Tage in GitHub Actions. Ein separater Linux-Job signiert den Herkunftsnachweis. Die Programmdateien bleiben unverändert. Der Workflow startet keine Spiele und veröffentlicht kein Release. Die Rust-Version und Cargo-Abhängigkeiten sind festgelegt. Das Runner-Image und die GCC-Version können sich ändern.

## SignPath und Freigabe

Die [SignPath Foundation](https://signpath.org/terms) prüft die Aufnahme unabhängig. Vor einer Signierung müssen Verantwortliche für Änderungen, Prüfung und Freigabe benannt sein. Auch die Projektfreigabe, die Mehrfaktor-Authentifizierung und die Richtlinien für die Datenverarbeitung müssen bestätigt sein. Eine öffentliche Signatur wird erst nach positiver Prüfung ausgewiesen.

Die portable EXE enthält ein ZIP als .NET-Ressource. Daher müssen Launcher und Benchmark-Helfer vor dem Einbetten und die portable EXE anschließend signiert werden. Falls die Rust-DLL signiert wird, muss der Launcher ihren finalen Hash enthalten. Die [GitHub-Anbindung](https://docs.signpath.io/trusted-build-systems/github) und die Herkunft beider Buildstufen müssen mit SignPath abgestimmt werden. Dieser Workflow enthält weder ein SignPath-Token noch eine automatische Signaturanfrage.

## Datenschutz und Entfernung

Die [Hinweise zu Onlinefunktionen](Handbuch.md#lokale-daten-und-onlinefunktionen) erklären optionale Übertragungen. Rankingdaten und Profile werden erst nach Vorschau und Bestätigung gesendet. Ein lokal gespeicherter Löschbeleg gehört zum Windows-Konto. Nimm eigene Veröffentlichungen über **Meine Einträge** zurück, bevor du diese Belege entfernst.

Beende das portable Programm und sichere zuerst deine Profile, Rücknahmebelege und Einstellungen. Nimm gewünschte Änderungen im jeweiligen Werkzeug zurück. Ein Löschen des Programmordners macht Systemänderungen nicht rückgängig. Den entpackten Programmordner und die portable EXE kannst du danach löschen. Installierte Drittprogramme verwaltest du getrennt unter **Einstellungen → Apps**. [Grenzen der Rücknahme](Handbuch.md#installation-und-wiederherstellung)
