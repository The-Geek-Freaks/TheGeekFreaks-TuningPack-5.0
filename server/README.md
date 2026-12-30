# TGF5 Community Server

Das Plugin `tgf5-community` stellt unter `wp-json/tgf5/v1` vier Windows- und zehn Desktop-Ranglisten und zwei Schreibendpunkte bereit. Die Werte sind freiwillige Selbstauskünfte. Sie werden nicht auf Echtheit oder Reproduzierbarkeit geprüft.

Für die Freigabe von Profilen muss `tgf5-community/ids.json` ein JSON-Array mit den freigegebenen TGF-Kennungen enthalten. Eine fehlende oder ungültige Liste blockiert Profilfreigaben. Vor dem Senden speichert der Windows-Client ein lokales, mit DPAPI geschütztes Lösch-Token aus 32 zufälligen Bytes als 64 kleine Hexzeichen. `share` erhält nur dessen SHA-256-Hash als `deleteHash`. Die öffentliche Kennung sind die ersten 32 Hexzeichen von SHA-256 über `tgf5-id:` gefolgt von `deleteHash` in ASCII. So kann der Client die Kennung auch bei einem Verbindungsabbruch ermitteln. Wer dieses Token besitzt, kann den zugehörigen Eintrag über `remove` löschen. Das Plugin speichert davon nur den Hash. Ein verlorenes Token kann nicht wiederhergestellt werden. Personen mit der WordPress-Berechtigung `manage_options` können Einträge unter Werkzeuge verwalten.

`GET /boards/{kind}` unterstützt `system`, `cpu`, `dns` und `profile`. `period` ist `week`, `month` oder `all`. `limit` liegt zwischen 1 und 100. DNS wird aufsteigend, andere Werte werden absteigend sortiert. Einträge gleicher Werte werden nach Erstellungszeit und Kennung sortiert. Die Rangnummer bezieht sich auf den gewählten Zeitraum.

Das Plugin speichert keine Hardware- oder IP-Adresse im Datensatz. Für stündliche Limits werden aus der von PHP bereitgestellten Client-IP und dem WordPress-Salt abgeleitete Kurzzeit-Schlüssel verwendet. Server-, Proxy- oder WordPress-Logs und eigene Plugins können unabhängig davon Daten erfassen. Hinter einem Proxy kann die sichtbare IP die des Proxys sein. Transient-Limits sind keine atomare Sperre und schützen bei gleichzeitig eintreffenden Anfragen nur eingeschränkt. Ein Edge-Limit und Moderation bleiben bei öffentlichem Betrieb wichtig.

Wenn die Verbindung beim Senden oder Löschen abbricht, sendet der Client den Schreibvorgang nicht automatisch erneut. Ein lokaler Löschbeleg kann deshalb auch für einen nie angelegten Eintrag existieren. Ein erneut ausdrücklich bestätigter Löschauftrag bestätigt auch einen bereits fehlenden Eintrag, wenn die Kennung zum vorgelegten Löschrecht gehört und die Datenbankabfrage erfolgreich war. Bei einem Datenbankfehler bleibt der Beleg erhalten.

Deaktivierung löscht die gespeicherten Einträge nicht. Datenaufbewahrung, Datenschutzinformationen, Sicherung und einen gegebenenfalls nötigen Löschprozess muss der Betreiber vor öffentlicher Nutzung festlegen. Diese Plugin-Datei enthält keine Zugangsdaten und führt kein Deployment durch.

## Desktop 5.0

Linux nutzt das Präfix `lnx_`, macOS `mac_`. Für jede Plattform gibt es `cpu`, `memory`, `disk`, `dns` und `profile`. Die Zeiträume und die Löschrechte funktionieren wie unter Windows. Desktop-Clients übertragen leere Hardware- und Windows-Felder und speichern ein eigenes Löschrecht pro Freigabe mit Modus 0600 im privaten Ordner TGF5/community. Die Freigabeliste im Plugin ist von den Windows-IDs getrennt. Der Test TestDesktopServerCatalog gleicht sie mit den Desktop-Katalogen ab. Die Desktop-IDs passen zu einer Plattform, manche Werkzeuge benötigen zusätzlich die passende Desktop-Sitzung.
