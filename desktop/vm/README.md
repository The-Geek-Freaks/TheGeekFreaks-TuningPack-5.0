# TGF 5.0.2 · Paket- und Energieprofiltests

Die beiden manuellen Workflows verwenden kurzlebige GitHub-VMs. Die Tests verändern Programme und Energieeinstellungen der Testmaschine. Sie sind nicht zum Start auf dem eigenen Desktop gedacht.

## Paketverwaltung

Unter **Actions → TGF 5.0.2 native package lifecycles** die Plattform wählen. Das Feld **only** nimmt bei Bedarf einzelne Katalog-IDs wie `tree,tmux` auf. Ohne Einschränkung prüft der Lauf alle 32 Einträge. Die JSON-Dateien der Jobs nennen für jedes Paket die gelesenen Versionen und das Ergebnis. Ein fehlgeschlagener Eintrag lässt den Job fehlschlagen, die übrigen Fälle laufen weiter.

- **Ubuntu** · Jede Katalog-ID erhält im jeweiligen VM-Gast ein frisches Container-Dateisystem. Der Test installiert das Paket mit der echten TGF-Paketverwaltung, stellt die verfügbaren signierten APT-Quellen auf neuere Versionen um und ruft die TGF-Aktualisierung auf. `dpkg --compare-versions` muss die neue Version als größer erkennen. Nach der Entfernung darf kein installierter Paketstatus bleiben. Das Feld **base** wählt mit **auto** für ImageMagick und Neovim zwei Stände von Ubuntu 26.04, um einen Konflikt mit Bibliotheken beim Distributionswechsel zu vermeiden.
- **macOS** · Die Testumgebung prüft das Manifest und die SHA-256-Prüfsumme älterer Homebrew-Binärdateien. Für SL 5.01 verwendet sie den historischen Quellcode mit der [damaligen Prüfsumme](https://github.com/Homebrew/homebrew-core/blob/17492816cc/Formula/sl.rb). TGF muss auf eine höhere Formelversion oder Paketrevision aktualisieren, das Paket entfernen und anschließend eine frische Installation und Entfernung verifizieren. Ein neu gebautes Archiv derselben Version genügt nicht.
- **Intel-Macs** · Das Feld **snapshot** wählt für die Tests den [Homebrew-Katalog vom 1. Juni 2026](https://github.com/Homebrew/homebrew-core/tree/9884484c8740f62f3fe420ee2f84809928915a25), für ShellCheck den [Stand vom 1. September 2026](https://github.com/Homebrew/homebrew-core/tree/be89a1e1bbd46d315b66744653c0d8ca75d447a5). Für Pandoc und ShellCheck installiert der Test die Vorgängerversion aus der jeweiligen historischen Formel. Ein erfolgreicher Versionswechsel innerhalb eines Archivs belegt kein Update auf die aktuellste Version. Ohne Haken verwenden die Tests den regulären Katalog. Die App verwendet immer das auf dem Gerät vorhandene Homebrew.
- **Grenzen** · Erfolg belegt die Pakettransaktionen und den gelesenen Bestand. Die Tests starten die installierten Werkzeuge nicht und prüfen keine fachlichen Funktionen dieser Programme.

## Energie und Einstellungen

**TGF 5.0.2 Linux and macOS** prüft unter Linux den aktiven Dienst über D-Bus und `powerprofilesctl`. Der Test verifiziert die Vorschau bei bereits aktivem Profil, wechselt von Energiesparen zu Ausgewogen, nimmt die Änderung zurück und stellt das vor dem Test aktive Profil wieder her. Ein virtueller Platzhaltertreiber erlaubt keine Aussage über Stromverbrauch, Lüfter oder CPU-Takt echter Geräte.

Bei Desktop-Einstellungen liest der Test die Werte nach Anwendung und Rücknahme aus. Das prüft gespeicherte Einstellungen. Sichtbare Effekte können vom Programm, der Systemversion und einer erneuten Anmeldung abhängen.


## Versionswechsel für 5.0.2

In der [Tabelle mit 128 Pakettests](versions-5.0.2.csv) stehen je Betriebssystem, Architektur und Paket die Ausgangsversion und die nach der Aktualisierung gelesene Version. Der Link in jeder Zeile führt zum zugehörigen GitHub-Job. 32 Pakete wurden auf allen vier Plattformen installiert, auf eine andere Version gebracht und wieder entfernt. Bei den Intel-Macs stammen alle 32 Zielversionen aus dem oben genannten archivierten Homebrew-Katalog. Die Versionspaare sind reproduzierbare Testfälle, keine Empfehlung für die derzeit aktuellste Software.

[All 128 installation, upgrade and removal tests](versions-5.0.2.csv) include a direct link to the corresponding GitHub Actions job. Intel macOS uses the pinned Homebrew catalog described above.

## Frühere Versionswechsel mit 5.0

Die [Tabelle der VM-Ergebnisse](versions-5.0.csv) zeigt je Paket und Architektur einen erfolgreichen Durchlauf mit den ausgelesenen Versionen. Die Nachweise stammen aus mehreren Läufen. Manche Jobs enthalten auch Fehlversuche anderer Pakete. Ein abgebrochener Versuch oder dieselbe Version vor und nach dem Aufruf zählt nicht als Update. Eine neue Paketrevision desselben Quellstands zählt als Paketupdate.

Für 23 von 32 Intel-Nachweisen wurden archivierte Homebrew-Stände verwendet. Sie sind in der Spalte „Paketquelle“ markiert. Nicht jede aktuelle Formel bietet Intel-Binärpakete an. Bei längerem Bauen aus den Quellen erreichten einzelne Versuche die Zeitgrenze. Die zugehörigen Prüfungen sind deshalb keine Zusage, dass sich jede aktuelle Version auf Intel installieren lässt.

Der [Desktop-Lauf](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/actions/runs/52790347441) prüfte unter Ubuntu auf x64 und ARM64 den Ablauf Energiesparen → Ausgewogen → Rücknahme auf Energiesparen. Beide VMs meldeten als Plattformtreiber `placeholder` und bestätigten abschließend das ursprüngliche Profil.
