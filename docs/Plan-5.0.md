# TGF Tuning Pack 5.0

## Ziel

Ein portabler Windows-Arbeitsplatz für Spieler, Streamer, Audioproduktion und den Alltag. Der Name der Ausgabe ist 5.0. Vorherige Entwicklungsfassungen und ihr Journal bleiben erhalten.

## Aufbau und Prüfkriterien

1. Der Katalog unterscheidet belegbare Aktionen, Anleitungen, hardwareabhängige und unbestätigte Optionen. Alte IDs bleiben lesbar. Fehlbezeichnungen und überschreibende Sammelwerte dürfen keine automatische Änderung auslösen.
2. Die Windows-Oberfläche bietet getrennte Module für Spiele, Hardware, Displays, USB, Studio, Netzwerk, Energie und Alltag. Ein Selbsttest lädt die Oberfläche und prüft die Modulzuordnung. Nur unterstützte Messwerte ausgeben.
3. Systembenchmark, Spieleaufzeichnungen und zusätzliche Lasttests trennen synthetische Ergebnisse von realen Framezeiten. Wirkungsvergleiche enthalten eine Baseline, eine Änderung und eine kontrollierte Rücknahme. Ein Abbruch muss die ursprünglichen Einstellungen schützen.
4. Eine Tuning-Sitzung kann getrennt rückgängig gemacht werden. Ein lokaler Community-Vergleich gruppiert freiwillig ausgetauschte Messergebnisse nach Messverfahren, Windows-Build und Hardware. Keine ungefragte Übertragung.
5. Native WPF-Oberfläche, PowerShell-5.1-Module und kompilierte Messhelfer werden gemeinsam ausgeliefert. Die portable Ausgabe muss aus sich heraus starten und bytegleich zum Paket sein.

6. Der lokale Editor und die Anwendung verwenden dieselben Freigaberegeln. Gegenproben umfassen ungültige Pläne, fremde Kennungen, widersprüchliche Registry-Ziele und geänderte Dateien.
7. Eine erzeugte ISO wird separat von der ursprünglichen Quelle gestartet und installiert. Das VM-Protokoll unterscheidet Rücknahmen, übersprungene Einträge und Fehler. Ein unveränderter Ausgangswert gilt nicht als erfolgreiche Änderung.

## Grenzen

Die Treibereinbindung im ISO-Werkzeug betrifft ausschließlich das Offline-Abbild. Keine automatische Veröffentlichung. Geräte, die keine präzisen Messwerte bereitstellen, erhalten eine Erklärung oder eine geführte Prüfung. Tests auf dem Entwicklungsrechner benutzen isolierte Registry-Ziele und synthetische Eingaben für schreibende oder geräteabhängige Fälle.

## Ergänzung für instabile Systeme

Die Gaming-Ansichten lesen bestehende Aufnahmen und bieten eine getrennte, bestätigungspflichtige Bearbeitung einzelner Optionen. Die Auswertung und die Selbsttests starten kein Spiel. Die Prüfung des Stabilitätsverlaufs trennt unerwarteten Neustart, Bugcheck und korrigierte Hardwareereignisse. Ein fehlender Bugcheck-Code erlaubt keine Ursachenbestimmung.
