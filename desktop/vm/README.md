# TGF 5.0 · Paket- und Energieprofiltests

Die beiden manuellen Workflows verwenden kurzlebige GitHub-VMs. Die Tests verändern Programme und Energieeinstellungen der Testmaschine. Sie sind nicht zum Start auf dem eigenen Desktop gedacht.

## Paketverwaltung

Unter **Actions → TGF 5.0 native package lifecycles** die Plattform wählen. Das Feld **only** nimmt bei Bedarf einzelne Katalog-IDs wie `tree,tmux` auf. Ohne Einschränkung prüft der Lauf alle 32 Einträge. Die JSON-Dateien der Jobs nennen für jedes Paket die gelesenen Versionen und das Ergebnis. Ein fehlgeschlagener Eintrag lässt den Job fehlschlagen, die übrigen Fälle laufen weiter.

- **Ubuntu** · Jede Katalog-ID erhält im jeweiligen VM-Gast ein frisches Container-Dateisystem. Der Test installiert das Paket mit der echten TGF-Paketverwaltung, stellt die verfügbaren signierten APT-Quellen auf neuere Versionen um und ruft die TGF-Aktualisierung auf. `dpkg --compare-versions` muss die neue Version als größer erkennen. Nach der Entfernung darf kein installierter Paketstatus bleiben. Das Feld **base** wählt mit **auto** für ImageMagick und Neovim zwei Stände von Ubuntu 26.04, um einen Konflikt mit Bibliotheken beim Distributionswechsel zu vermeiden.
- **macOS** · Die Testumgebung beschafft eine ältere offizielle Homebrew-Binärdatei aus der Registry und prüft das Manifest und die SHA-256-Prüfsumme. Für SL 5.01 wird die historische Originalquelle mit der [damaligen Prüfsumme](https://github.com/Homebrew/homebrew-core/blob/17492816cc/Formula/sl.rb) verwendet. TGF muss auf eine höhere Formelversion oder Paketrevision aktualisieren, das Paket entfernen und anschließend eine frische Installation und Entfernung verifizieren. Ein neu gebautes Archiv derselben Version genügt nicht. Das optionale Feld **snapshot** bindet für historische Intel-Pakete den [Homebrew-Katalog vom 1. Juni 2026](https://github.com/Homebrew/homebrew-core/tree/9884484c8740f62f3fe420ee2f84809928915a25) ein.
- **Grenzen** · Erfolg belegt die Pakettransaktionen und den gelesenen Bestand. Die Tests starten die installierten Werkzeuge nicht und prüfen keine fachlichen Funktionen dieser Programme.

## Energie und Einstellungen

**TGF 5.0 Linux and macOS** prüft unter Linux den aktiven Dienst über D-Bus und `powerprofilesctl`. Der Test verifiziert die Vorschau bei bereits aktivem Profil, wechselt von Energiesparen zu Ausgewogen, nimmt die Änderung zurück und stellt das vor dem Test aktive Profil wieder her. Ein virtueller Platzhaltertreiber erlaubt keine Aussage über Stromverbrauch, Lüfter oder CPU-Takt echter Geräte.

Bei Desktop-Einstellungen liest der Test die Werte nach Anwendung und Rücknahme aus. Das prüft gespeicherte Einstellungen. Sichtbare Effekte können vom Programm, der Systemversion und einer erneuten Anmeldung abhängen.
