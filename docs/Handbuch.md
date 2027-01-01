# TGF Tuning Pack 5.0.2

## Sprache auswählen

Mit **DE / EN** oben rechts schaltest du das Dashboard sofort um. Die Auswahl wird für dieses Windows-Konto in `%LOCALAPPDATA%\TGF5\language.txt` gespeichert. Öffne bereits laufende Werkzeuge neu, um die geänderte Sprache zu übernehmen. Windows-Meldungen, fremde Programmausgaben und einzelne ausführliche Hinweise können in der Ausgangssprache bleiben. Die Kennungen und die Werte einer Auswahl ändern sich beim Sprachwechsel nicht.

Für den direkten Start nach dem Entpacken verwende `.\TGF5.exe -Language de` oder `.\TGF5.exe -Language en`. Die klassische Oberfläche hat zusätzlich eine eigene Sprachwahl. [English overview](../README.en.md)


## Übersicht

### Einstellungen und Aktualisierungen

**Alpha-Profile unter Windows** · Öffne unter „Tweaks & Profile“ die „Originalen Alpha-Profile“ oder importiere eine eigene JSON-Datei. Alle acht ursprünglichen Auswahlen sind im Programm enthalten. Die alte Ultimate-Auswahl enthält 394 Kennungen. 52 davon musst du zuordnen oder auslassen. Bei einer mehrdeutigen Kennung kannst du pro Zeile eine Bedeutung wählen oder den Eintrag auslassen. „Offene auslassen“ überspringt alle noch ungeklärten Einträge. Prüfe vor dem Speichern die Anzahl. Die acht unveränderten Alpha-Vorlagen bieten zusätzlich das heutige Profil mit demselben Namen und einer anderen Auswahl an. Die Kopie steht im klassischen Fenster unter „Eigene Profile“. Das Speichern wendet keine Einstellung an.

**DNS unter Linux und macOS** · Wähle einen von fünf Anbietern, prüfe Adapter und beide Adressen und bestätige erst dann die Änderung. Linux benötigt eine aktive IPv4-Verbindung über NetworkManager mit DHCP. Unter macOS muss der Netzwerkdienst eindeutig sein. Falls nötig, fragt macOS nach Administratorrechten. Stelle die alten DNS-Werte vor einem weiteren Wechsel wieder her. Eine zwischenzeitlich fremd geänderte Konfiguration wird nicht überschrieben.

**Direktmodus** · In „Tweaks & Profile“ blendet der Direktmodus zusätzliche Schalter an den Zeilen ein. Sie sind nur bei geeigneten, als sicher eingestuften Registry-Einträgen aktiv. Wähle einen Schalter, prüfe die einzelne Änderung und bestätige sie im zweiten Fenster. Beim Schließen ohne Bestätigung bleibt die Einstellung unverändert. TGF liest den Zustand anschließend erneut. Weiterhin gültige Markierungen für die Mehrfachauswahl bleiben erhalten.

**Änderungsjournal** · Unter „Optimierung“ findest du den Verlauf einzelner Tweaks, Profile, Smart-Läufe und Adapteränderungen. Suche nach Kennung oder Sitzung und filtere nach Typ, Aktion oder Ergebnis. Die Zusammenfassung eines Profils und seine Einzelaktionen stehen getrennt im Verlauf. Das Journal ist eine Übersicht. Die gesicherten Ursprungswerte werden im jeweiligen Werkzeug wiederhergestellt.

**Klassisches Fenster** · Die Tour wechselt zu sechs Stationen und stellt beim Beenden die vorherige Ansicht wieder her. Auf dem Dashboard erscheint die Vergleichskarte nur für ein gültiges Messpaar. Öffne „Auszeichnungen“ für Fortschritt und lokalen PNG-Export ohne Hardwaredaten.

**Smart-Optimierung** · TGF prüft die vorgeschlagenen Kennungen vor dem Anwenden erneut. Eine zusätzliche 10-Gbit-Option erfordert einen passenden aktiven Ethernet-Adapter und eine getrennte Freigabe. Die Vorschau zeigt nur vom Treiber angebotene Puffer und die betroffenen TCP-Werte des Adapters. Adapterwechsel oder abweichende Werte machen die Freigabe ungültig. Wenn Windows keinen neuen Wiederherstellungspunkt bestätigt, kannst du abbrechen oder ausdrücklich mit den Einzelsicherungen fortfahren.

**Zusatzwerkzeuge** · Öffne unter „System & Netz“ die Übersicht für LatencyMon, TCP Optimizer, MSI Utility, Device Cleanup, GPU-Z, CPU-Z, HWiNFO und NVCleanstall. TGF sucht lokal und kann sich einen manuell ausgewählten Pfad merken. Vor dem Start siehst du Dateiname, Pfad, Version, Signaturstatus und SHA-256. Prüfe den Herausgeber selbst. TGF prüft die Datei nach deiner Bestätigung erneut.

**Community-Statistik** · Unter „Messen“ kannst du die öffentlich angezeigten Einträge für System, CPU, DNS und Profile abrufen. Eine leere Liste enthält keine Messwerte. Fehlgeschlagene Abrufe werden gesondert angezeigt. Die Statistik zählt weder eindeutige Nutzer noch alle Installationen.

**Programm aktualisieren** · Schließe offene Werkzeuge und starte TGF ohne Administratorrechte. Wähle **Updates** unten im Fenster oder **Einstellungen → Nach Updates suchen**. TGF zeigt die neue stabile Version, ihre Änderungen und die Downloadgröße an. **Jetzt aktualisieren** prüft die signierte Dateiliste und die Paketprüfsumme. Beim ersten Start prüft TGF auch, ob das neue Fenster geladen wurde. **Später** verschiebt den Hinweis um 24 Stunden. Die automatische Suche beim Start lässt sich in den Einstellungen abschalten.

Ab 5.0.2 verwenden die portable EXE und die entpackte ZIP den gleichen Updatepfad im jeweiligen Benutzerkonto. Der bisherige Starter öffnet nach dem Wechsel die neue Ausgabe. Lass ihn dort, wo deine Verknüpfungen ihn erwarten. Falls ein Update nicht startet oder keine Verbindung besteht, arbeite mit der bisherigen Version weiter. Wer 5.0 oder 5.0.1 verwendet, lädt 5.0.2 einmalig selbst herunter. [Herkunft der Pakete prüfen](SignPath.md#downloads-prüfen).

**Plugins** · Der lokale Katalog enthält zwölf Einträge. Wähle im Reiter „Plugins“ den passenden Eintrag, installiere ihn lokal und nutze „Prüfen und laden“. Dann erscheinen die zugehörigen Optionen. Der optionale Online-Abgleich vergleicht die Liste der Kennungen mit der für diesen Build freigegebenen GitHub-Datei.

- **Maus** · In „Maus & Profile“ stellst du die Windows-Zeigergeschwindigkeit und Beschleunigung ein. Du kannst Einstellungen für eine EXE speichern. Öffnen lädt nur die Vorschau. Die EXE wird nicht gestartet. Stelle zum Kalibrieren eine abgemessene Strecke in Zentimetern ein. Starte die Messung, bewege die Maus gerade in eine Richtung und drücke die Eingabetaste. Das Ergebnis ist eine Schätzung in Counts pro Zoll. Beim Wechsel in ein anderes Fenster bricht die Messung ab.
- **Netzwerk-Pro** · Wähle eine EXE und ein DSCP-Profil für ausgehenden Verkehr. Ein Router kann die Markierung ignorieren oder ändern. Prüfe die Vorschau und bestätige erst dann. Für die Rücknahme gib denselben Pfad ein, auch wenn die EXE inzwischen gelöscht wurde.
- **RGB** · Die Lichtsitzung fordert eine gemeinsame Farbe für verfügbare LampArray-Geräte an. Beim Fensterwechsel, beim Stoppen oder nach 60 Sekunden endet die Sitzung. Der nächste Effekt hängt von Windows und anderen Licht-Apps ab. Die vorherige Farbe lässt sich nicht allgemein auslesen.
- **Community** · Die Schaltfläche „Community“ fragt eingereichte Einträge ab. Der ZIP-Import ist ein getrennter Schritt. Ein Paket braucht genau `plugin.json` und ein gültig signiertes `main.ps1` im Stammordner. Die Vorschau zeigt Herausgeber und Hash. Das Manifest und das ZIP sind nicht separat signiert. Nach dem Import bleibt das Plugin deaktiviert. Lade nur Skripte von Herausgebern, denen du Administratorrechte anvertrauen würdest.

**Adapter zurücksetzen** · Unter „NIC Tuner“ wählst du die gewünschte Sicherung aus. TGF zeigt die Unterschiede und prüft unmittelbar vor der Rücknahme, ob sie noch stimmen. Bei protokollierten Änderungen bleiben zwischenzeitlich fremd geänderte Werte erhalten. Alte oder manuelle Vollsicherungen kennen den späteren Sollzustand nicht. Prüfe deren Werteliste besonders sorgfältig.

**Hyper-V und Netzwerkverbund** · Unter **System & Netz** kannst du die Voraussetzungen für Hyper-V auf dem Windows-Client prüfen. Bestätige eine Installation gesondert. Wenn Windows einen Neustart benötigt, starte manuell neu und prüfe den Assistenten erneut. Bei der Rücknahme musst du gegebenenfalls auch die zusätzlichen Komponenten bestätigen.

Auf **Windows Server** findest du unter **Server-Teams** zwei Wege. LBFO unterstützt die Modi SwitchIndependent, LACP und Static. LACP und Static benötigen eine passende Konfiguration am physischen Switch. SET benötigt die Hyper-V-Rolle mit PowerShell-Modul. TGF erstellt für SET ausschließlich einen externen Switch für VMs ohne eigenen Verwaltungsanschluss.

- Verwende zwei bis acht ungenutzte, aktive physische Adapter mit deaktiviertem DHCP, ohne eigene Adressen, DNS-Einträge oder Routen. Benutze niemals den Zugang, über den du den Server gerade verwaltest. Halte eine separate Konsole offen.
- Wähle Namen, Modus, Lastverteilung und Adapter. **Vorschau** prüft die Auswahl. Erst die bestätigte Erstellung ändert die Netzwerkverbindungen.
- Wähle zum Entfernen denselben Typ und Namen. TGF prüft den Eigentumsbeleg und die aktuelle Konfiguration. Bei SET müssen alle VMs und Verwaltungsanschlüsse vom Switch getrennt sein. Ist das Team bereits entfernt, kann die erneute Vorschau den zurückgekehrten Adapterzustand prüfen und den Beleg schließen.

Öffne **Einfach starten** für die geführte Einrichtung oder **Profi-Modus** für die klassische Modusauswahl. **Windows-Aktionen → Hinweise zur Umsetzung (20)** zeigt die Unterschiede und die verfügbaren Varianten. Der [Vergleich](WinUtil-Vergleich.md) erklärt, wo Funktionsumfang und Rücknahme abweichen.

Die Oberfläche verwendet die [Wortmarke](https://thegeekfreaks.de/wp-content/themes/tgf2/assets/img/logo.png) und das [Dreiecksmuster](https://thegeekfreaks.de/wp-content/themes/tgf2/assets/img/dreiecke.jpg) von [The Geek Freaks](https://thegeekfreaks.de/tuning-pack/). Beide Bilder liegen lokal im Paket. Die Oberfläche nutzt die Windows-Systemschrift.

## Tweak-Prüfung

**Optimierung → Tweak-Prüfung** zeigt gesperrte Altbefehle. Suche nach Name oder Kennung. Im Katalog und im Steckbrief führt **Einzelaktion prüfen** direkt zur betreffenden Zeile. Je nach Windows-Version, Zustand und vorhandener Sicherung bieten einzelne Kennungen eine eigene Änderung oder die Rückkehr zum Standard an. Andere dienen der Diagnose. Mehrere Kennungen können dieselbe Einstellung betreffen.

Von 65 gesperrten Kennungen bieten 58 eine Einzelaktion oder begrenzte Alternative; sieben bleiben Diagnose. Dazu zählen abhängig vom Eintrag eine GPU-Präferenz für eine ausgewählte EXE, die Windows-Kühlungsrichtlinie im Energieplan und eine begrenzte Shadercache-Quarantäne. Die Windows-Grafikpräferenz ist eine Vorgabe, keine Garantie für die verwendete GPU. Die Kühlungsrichtlinie ersetzt keine Lüfterkurve und ihre Wirkung hängt von der Firmware ab.

1. Wähle eine Variante und klicke auf **Vorschau prüfen**. Die Auswahl ändert noch nichts.
2. Lies den Sperrgrund und die genauen Auswirkungen. Wähle **Einzeln anwenden** nur für die angezeigte Änderung. Ein auswahlspezifischer Prüfwert schützt vor einer veralteten Vorschau.
3. Zum Rückgängigmachen wählst du wieder dieselbe Variante, prüfst sie erneut und klickst auf **Gesicherten Wert zurücknehmen**. Bei einem Konflikt bleibt die Sicherung erhalten.

Der folgende Aufruf öffnet nach der Administratorabfrage den Eintrag für die CPU-Reserve. Er wendet keine Änderung an.

```powershell
.\TGF5.exe -ReviewTweak TGF-FPS-089
```

Der alte Katalogbefehl bleibt gesperrt. Die neuen Varianten laufen außerhalb von automatischen Profilen und Setup-Plänen. Die Rücknahme erfolgt in der Tweak-Prüfung.

## Schnellstart

1. **TGF-Tuning-Pack-5.0.2.exe** in einem beschreibbaren Ordner öffnen. Das Programm entpackt sich daneben, prüft alle enthaltenen Dateien und startet die Übersicht. Bei einem Konflikt bleiben die vorhandenen Dateien erhalten. In diesem Fall einen frischen Ordner wählen.
2. Alternativ das ZIP vollständig entpacken und im Ordner `TGF-Tuning-Pack-5.0` die `TGF5.exe` öffnen. EXE und Unterordner gehören zusammen.
3. **Systemcheck** zeigt den aktuellen Zustand. Mit **Strg+F** in den 63 Hauptkarten suchen, etwa nach „Ping“, „NVENC“, „OBS“ oder „Ruckler“. **Esc** leert die Suche. Mehrere Wörter grenzen die Auswahl ein. Mit einem Klick auf den Stern, **Strg+D** auf einer fokussierten Kachel oder per Rechtsklick speicherst du einen Favoriten. Der Filter **Ohne Adminrechte** zeigt nur Werkzeuge, die ohne Erhöhung starten können. Ein Werkzeug öffnet sich im Hauptfenster; **← Übersicht** oder **Alt+Pfeil links** führt zurück. Werkzeuge mit Administratorrechten erscheinen nach der Windows-Abfrage an derselben Stelle. Das Zahnrad öffnet die Einstellungen mit Sprache und Fensteransicht. Dort lässt sich auch die frühere Ansicht mit eigenen Fenstern wählen und der Offline-Konfigurator im Browser öffnen. Das Eingabelabor behält sein eigenes Fenster, weil Windows Maus-Rohdaten an ein Fenster bindet.
4. Bei einem instabilen PC zuerst **System & Netz → Stabilitätscheck** öffnen und auf **Ereignisse lesen** klicken. **Spielanalyse** und **Cyberpunk 2077** können vorhandene Dateien auswerten, ohne ein Spiel zu starten. Lasttests und Prozessoptionen auf einem instabilen System auslassen.

Das Pack braucht Windows 10 x64 ab Build 17763 oder Windows 11 x64, Windows PowerShell 5.1 und .NET Framework 4.7.2 oder neuer. Einzelne Funktionen benötigen eine neuere Windows-Version oder passende Hardware. Der Start lädt keine zusätzlichen Pakete herunter. Der Standardbuild ist unsigniert. Das Paketskript kann alle vier EXE-Dateien mit Authenticode und Zeitstempel signieren. Ein lokales Testzertifikat belegt keine öffentlich geprüfte Herausgeberidentität. Wenn in allen fünf PowerShell-Bereichen keine Richtlinie gesetzt ist, nutzt TGF5.exe für den eigenen Prozess RemoteSigned. Explizite Richtlinien bleiben erhalten. Bei einer Sperre Herkunft und lokale Richtlinie prüfen.

## Zum ersten Mal dabei?

Wähle auf der Startseite **Einfach starten**. Im entpackten Ordner führt ein Doppelklick auf **Einfach starten.cmd** direkt zum Assistenten. Beide EXE-Dateien verstehen auch den Schalter `-Guide` oder `-BeginnerMode`.

1. Bei Abstürzen wähle **Er stürzt ab, hängt oder ich bin unsicher**. Sichere offene Dokumente. Vergleiche den Zeitpunkt des Problems mit Stabilitätscheck und Zuverlässigkeitsverlauf. Dieser Weg liest nur und startet keine Spiele.
2. Wenn der PC stabil läuft, wähle **Mein PC läuft stabil** und ein Ziel. **PC prüfen** zeigt dir, welche Schritte auf deinem PC möglich sind.
3. Lies die kurze Erklärung unter jeder Einstellung. Entferne alle Haken, die du nicht möchtest. Ausgegraute Einträge bleiben unverändert. **Plan speichern** merkt die Auswahl für die spätere Prüfung vor.
4. Überprüfe die Zusammenfassung. Bis zur Bestätigung und dem Klick auf **Jetzt anwenden** kannst du einfach schließen. Eine Rückfrage von Windows muss mit demselben Konto bestätigt werden. Hat sich ein Wert seit der Vorschau geändert, prüfe die Auswahl erneut.
5. TGF liest die geänderten Werte zurück. Unter **Eine Änderung rückgängig machen** kannst du einen früheren Durchgang auswählen und einzelne Einstellungen wiederherstellen. Bewahre die Sicherungen unter `%LOCALAPPDATA%\TGF5` auf. Einige Änderungen werden erst nach dem erneuten Anmelden sichtbar.

Die 16 Einsteigerprofile sind Teil der 42 mitgelieferten Profile. Sie verwenden 41 verschiedene Einstellungen für das aktuelle Konto. Mehrere Profile teilen sich Einstellungen.

| Ziel | Einsteigerprofil | Enthaltene Schritte |
| --- | --- | ---: |
| Ich möchte weniger Tipps und klarere Dateinamen. | **Einfacher Alltag** (`EasyEveryday`) | 4 |
| Ich nutze Discord oder Teams beim Spielen. | **Gaming mit Sprachchat** (`EasyGaming`) | 4 |
| Ich möchte während einer Aufnahme weniger Störungen. | **Aufnehmen und streamen** (`EasyClips`) | 4 |
| Ich möchte beim Telefonieren den Rest weiter hören. | **Videokonferenzen** (`EasyCalls`) | 3 |
| Ich ziehe und kopiere oft Dateien und Ordner. | **Dateien sicher sortieren** (`EasyFiles`) | 5 |
| Ich verschiebe manchmal aus Versehen Dateien. | **Weniger Fehlklicks** (`EasyClicks`) | 3 |
| Ich teile meinen Bildschirm bei der Arbeit. | **Bildschirm teilen** (`EasyPresent`) | 5 |
| Ich möchte weniger Bewegung auf dem Bildschirm. | **Ruhiger Laptop** (`EasyLaptop`) | 3 |
| Ich trenne Arbeit und Privates mit virtuellen Desktops. | **Mehrere Desktops** (`EasyDesk`) | 3 |
| Ich möchte weniger Werbung und Vorschläge. | **Weniger Empfehlungen** (`EasyPrivacy`) | 5 |
| Ich öffne oft dieselben Ordner nach der Anmeldung. | **Arbeit fortsetzen** (`EasyResume`) | 4 |
| Ich nutze einen zweiten Monitor. | **Zwei Bildschirme** (`EasyMultiDisplay`) | 3 |
| Ich sortiere Fotos, Archive und Projektdateien. | **Archiv und Medien** (`EasyArchive`) | 4 |
| Ich verliere in tiefen Ordnern leicht die Übersicht. | **Ordner und Laufwerke** (`EasyNavigation`) | 5 |
| Ich möchte eine gleichmäßige Mausbewegung. | **Maus ohne Sprünge** (`EasyPointer`) | 3 |
| Ich zeige anderen regelmäßig meinen Explorer. | **Weniger Dateivorschauen** (`EasyShared`) | 3 |

## Rust und die neue Oberfläche

Die Übersicht zeigt Messwerte des aktuellen PCs. Der CPU-Verlauf entsteht aus aufeinanderfolgenden Windows-Zeitwerten. RAM, freier Platz auf dem Systemlaufwerk und Laufzeit kommen aus derselben lokalen Messung. Beim Minimieren, auf anderen Seiten oder nach einem Klick auf Pause ruht die Anzeige. Nach dem Fortsetzen beginnt eine neue Zeitreihe. Diese Übersicht löst keinen Belastungstest aus.

Die mitgelieferte `src/core/TGF5.Native.dll` übernimmt Registry-Zugriffe, Hardwaremesswerte, die Framezeitstatistik und unter Windows 10 die HTTPS-Abfrage für DNS.SB. Der Start prüft die DLL gegen die im Build hinterlegte Prüfsumme. Ein abweichender Kern wird nicht geladen. Zum lokalen Prüfen in der entpackten Ausgabe genügt `TGF5.exe -NativeStatus`. Der Befehl gibt JSON aus und ändert keine Einstellungen. Eine separate Rust-Installation wird zum Benutzen nicht benötigt.

Öffne **Konfigurator** in den Schnellaktionen. Im Programm kannst du über **JSON als Text** eine Auswahl prüfen, einfügen oder kopieren. Der Text enthält den Namen und die gewählten Kennungen. **Speichern und prüfen** übergibt die lokale Datei an den Setup-Plan. Änderungen benötigen eine erfolgreiche Vorschau und deine Bestätigung.

## Werkzeuge und Bedienung

### Windows-Aktionen

**Windows-Abläufe** bietet sieben Vorlagen. **Dateien und Fenster** zeigt Dateiendungen und versteckte Dateien und aktiviert das Einrasten von Fenstern. **Ruhiger Desktop** bündelt vier Startmenü- und Taskleistenoptionen. **KI einschränken** enthält sechs getrennte Schritte für den Editor, drei Paint-Funktionen, das lokale Edge-Modell und den Starttyp des Windows-KI-Dienstes. Der Dienst kann bis zum Neustart weiterlaufen. Windows kann eine Änderung am geschützten CoreAI-Paket ablehnen. Die sechs Schritte bleiben unabhängig davon prüfbar.

Wähle einen Schritt und verschiebe ihn mit den Pfeiltasten im Fenster. Ein vorhandener Setup-Plan bleibt an erster Stelle. **Herausnehmen** entfernt den Schritt aus dem Ablauf. Bereits angewendete Einstellungen nimmst du über die jeweilige Funktion zurück.

**Windows-Apps** · Wähle eine App und **Aktuelles Konto**, dann **Vorschau prüfen**. Falls die ursprüngliche Windows-Registrierung exakt wiederherstellbar ist, nutze **Zurücknehmen**. Bei fehlenden Paketdateien kann TGF für 31 bekannte Produktkennungen eine Neuinstallation über WinGet und den Microsoft Store anbieten. Die Zustimmung zu neuen Quellenbedingungen ist standardmäßig ausgeschaltet und betrifft auch die Übermittlung der Region. Zusätzliche Paketbedingungen werden nicht automatisch angenommen.

Für die Start Experiences App kann TGF auch ein signiertes Paket aus Windows anbieten. Die Vorschau nennt dessen Version. **Aus Windows installieren** kann eine ältere Version liefern. Bestätige das separat. Persönliche App-Daten werden bei einer Neuinstallation nicht wiederhergestellt.

**Windows-Setup → Windows-Aktionen** bietet einzeln prüfbare Funktionen. Wähle eine Funktion und bei Bedarf eine Variante. **Vorschau prüfen** bereitet die Anzeige vor. **Ausführen** verlangt eine zweite Bestätigung. Warte auf das Ergebnis und lies den Hinweis. Zur Rücknahme dieselbe Option erneut prüfen und **Zurücknehmen** wählen, sofern angeboten. Das Werkzeug arbeitet mit erhöhten Rechten. Beachte das angezeigte Windows-Konto.

**Hinweise zur Umsetzung (20)** im Bereichsfilter zeigt die zuletzt erweiterten Funktionen. Die Varianten mit größerer Reichweite bleiben eine eigene Entscheidung. Beachte die Warnungen vor einem globalen Energieplan-Reset, endgültigen Bereinigungen, Netzwerkänderungen und der Profileinrichtung. Die [Übersicht mit Wirkung und Einschränkungen](WinUtil-Vergleich.md) erklärt die Unterschiede.

Im **PC-Umzug** öffnet **Einzelaktion prüfen** die gewählte Funktion. `TGF5.exe -WinUtilAction WPFToggleShowExt` wählt beispielsweise die Dateiendungen aus. Der Aufruf selbst führt keine Änderung aus. Einige Optionen können den Netzwerkzugriff, Dienste oder die Anmeldung beeinflussen. Bei Apps und Diensten die Folgen vorab prüfen.

Die [Gegenüberstellung mit WinUtil](WinUtil-Vergleich.md) zeigt den Stand der Umsetzung und offene Punkte. Alle neuen Werkzeuge sind über Strg+F erreichbar. Die Bedienelemente für Anwendung und Rücknahme bleiben getrennt.

### Einrichtung, Diagnose und Rücknahme

| Werkzeug | So verwendest du es |
| --- | --- |
| **Offline-Konfigurator** | Durchsuche 1.775 Katalogeinträge, prüfe die Zielversion und wähle aus 653 für den Editor freigegebenen Registry-Aktionen. Die endgültige Prüfung findet auf dem Ziel-PC statt. |
| **Windows-Setup → Setup-Plan** | JSON öffnen, Vorschau lesen, Konflikte lösen und erst dann bestätigen. Der Plan kann Tweaks, Programme, Windows-Features, App-Entfernungen und eine Update-Vorgabe kombinieren. Die Vorschau bindet die Freigabe an den Dateiinhalt. |
| **Windows-Setup → Windows-ISO** | Offizielle ISO und neuen Dateinamen wählen, Editionen lesen, Index wählen, Voraussetzungen prüfen und erstellen. Optional signierte INF-Treiber, zugelassene AppX-Pakete zur Entfernung oder einen TGF-Plan angeben. Der Plan liegt als Datei auf der ISO und startet nie von selbst. Mit dem passenden Paket-ZIP und einem Plan kann der Medienbau beides ins Abbild legen. Nach der Installation öffnet `C:\ProgramData\TGF5\Setup\TGF-Plan-oeffnen.cmd` die Vorschau. Die optionale Antwortdatei übernimmt Sprache, Tastatur, Region, Zeitzone und auf Wunsch die exportierte Pro-Edition. Sie enthält weder Passwörter noch Partitionierungsbefehle. |
| **Windows-Setup → Windows-Features** | 16 Windows-Komponenten prüfen und gezielt aktivieren. Für NFS zuerst die übergeordneten Clientkomponenten auswählen. Authentifizierung und Benutzerzuordnung bleiben unverändert. **OpenSSH prüfen** zeigt den Status von Client und Server. Über **Windows-Optionen öffnen** lassen sich weitere Komponenten in Windows verwalten. Windows kann Installationsquellen und einen Neustart verlangen. TGF startet den PC dabei nicht neu. Die automatische Rücknahme ist auf geeignete Einzelkomponenten beschränkt. |
| **Windows-Setup → Registry-Sicherung** | Metadaten der RegBack-Dateien, Zeitpunkt und Windows-Aufgabenstatus prüfen. Das optionale Aktivieren der periodischen Windows-Sicherung sichert den bisherigen Registry-Wert. Windows kann einen Neustart benötigen. Ein eigener Zeitplan wird nicht angelegt. Eine Rücknahme löscht keine von Windows erstellten Sicherungen. |
| **Windows-Setup → Windows-Apps verwalten** | 36 optionale Pakete prüfen. Vor dem Entfernen sichert TGF das Inventar. Mit der lokalen Registrierung stellst du ein nachweislich noch vorhandenes Originalpaket für das aktuelle Konto wieder her. Fehlen die Dateien, prüfe die Verfügbarkeit im Store. App-Daten sind nicht in der Sicherung. |
| **Windows-Setup → Chocolatey-Pakete** | Chocolatey bei Bedarf über den signierten MSI-Installer einrichten. Wähle aus 222 Zuordnungen, prüfe die konkreten Paketkennungen und bestätige Installation, Aktualisierung oder Entfernung. Pakete können eigene Skripte und Abhängigkeiten enthalten. Der angezeigte Bestand ist das lokale Chocolatey-Inventar. |
| **Windows-Setup → Windows-Abläufe** | Vorlage oder JSON öffnen. Setup-Schritte und einzelne Windows-Aktionen prüfen. Die Datei enthält ausschließlich Auswahldaten. Keine Bestätigung wird gespeichert. |
| **Optimierung → Desktop, Start & Taskleiste** | 61 Einstellungen mit 142 Zielwerten durchsuchen. Nach der Vorschau kannst du den Wert anwenden oder die Sicherung zurückspielen. Einige Optionen erscheinen in Windows schrittweise und benötigen einen bereits vorhandenen Wert. |
| **Optimierung → Datenschutzprofile** | CFG oder PCFG importieren, Geräte- und Kontowerte abgleichen und passende App-Richtlinien einzeln in einen Setup-Plan übernehmen. Unbekannte oder ausgeschaltete Vorgaben lösen keine Änderung aus. |
| **Windows-Setup → Windows Update** | Gespeicherte Einstellungen und mögliche Verwaltungsquellen prüfen. Drei Vorgaben verschieben Funktionsupdates um 30, 90 oder 365 Tage. Treiberangebote mit Qualitätsupdates und Nutzungszeiten lassen sich getrennt prüfen, setzen und zurücknehmen. Ein verwaltetes Gerät, unklare Erkennung oder vorhandene Richtlinien blockieren die Änderung. |
| **Optimierung → Tweak-Details** | Katalog laden, nach Kennung oder Nachweis filtern und Zielüberschneidungen prüfen. Wähle die beiden Windows-Versionen unten bei A und B und filtere nach **Unterschiede A/B**. Die Berichte trennen zurückgesetzte Werte, Fehler, fehlende Voraussetzungen und reine Vorschauen. Sie messen keine Geschwindigkeit. |
| **Optimierung → Sandbox-Labor** | Einen neuen Ordner außerhalb des Packs wählen. Die erzeugte WSB-Datei bei installierter [Windows Sandbox](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-install/) selbst öffnen. Der Gast liest Programm und Skript schreibgeschützt. Nur der Berichtsordner ist beschreibbar. Netzwerk, Zwischenablage und virtuelle GPU sind deaktiviert. |
| **Optimierung → Nutzungsberater** | Nutzungsarten wie Streaming, Studio und Remotezugriff speichern. Konflikte mit Einstellungen vor dem Anwenden prüfen. Die Hardware-Hinweise sind Empfehlungen ohne automatische Änderungen. |
| **System & Netz → Systemvergleich** | Eine Momentaufnahme speichern und später mit einer zweiten vergleichen. Windows, Treiber, Energie, Autostart, Dienste, Updates und aktive TGF-Änderungen werden getrennt erfasst. Unlesbare Bereiche sind ausdrücklich gekennzeichnet. |

**Setup per Konsole** funktioniert über die entpackte `TGF5.exe`. Die Vorschau verändert keine Einstellungen.

```powershell
.\TGF5.exe -PlanPath ".\Mein Plan.json"
```

Vor der Anwendung alle Zeilen der Vorschau prüfen. In einer bereits als Administrator geöffneten Konsole den Platzhalter durch den vollständigen SHA-256-Wert aus `Hash` ersetzen.

```powershell
.\TGF5.exe -PlanPath ".\Mein Plan.json" -ApplyPlan -ExpectedHash "<64 Hexzeichen>"
```

Der Rückgabecode 0 bedeutet Erfolg, 3010 einen noch nötigen Neustart, 1 oder 2 einen Start- oder Parameterfehler und 3 einen abgewiesenen oder fehlgeschlagenen Plan. Ein Fehler stoppt die weiteren Schritte. Zuvor ausgeführte Schritte bleiben bestehen. Die jeweiligen Werkzeuge zeigen verfügbare Sicherungen. Für Installationen und App-Daten gibt es keine pauschale Rücknahme. WinGet akzeptiert keine Lizenzbedingungen im Namen des Benutzers.

Für den ISO-Bau werden Administratorrechte, eine lokale ISO mit einer install.wim oder install.esd, die [ADK Deployment Tools mit Oscdimg](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/oscdimg-command-line-options?view=windows-11) und freier Platz in Höhe der vierfachen ISO-Größe plus 10 GiB benötigt. Die Quelle bleibt unverändert. Nach erfolgreichem Abschluss räumt TGF die eigens erzeugte Arbeitskopie auf. Nach Fehlern oder bei fremden Dateien den angegebenen Arbeitsordner und eingebundene Abbilder prüfen. Windows-Lizenzen, ISO und ADK sind separat erforderlich.

### Weitere Werkzeuge

| Werkzeug | Verwendung |
| --- | --- |
| **Windows-Schnellzugriff** | Über Suche und Kategorien 30 direkte Ziele in Systemsteuerung und Einstellungen finden. TGF prüft Windows-Build und vorhandene Komponenten. Die ausgewählte Seite wird erst auf Knopfdruck geöffnet. |
| **Änderungswächter** | Auf „Momentaufnahme lesen“ klicken. Aktive Registry-Einträge aus dem Journal mit Ziel und Sicherung vergleichen. Für den Export genügen anonyme Statuszahlen. |
| **Speicher & Wiederherstellung** | Ältere Dateien im eigenen Tempordner prüfen, die Windows-Speichereinstellungen öffnen und eigene Wiederherstellungspunkte mit Rückleseprüfung erstellen. Windows kann neue Punkte blockieren. |
| **Dienste vergleichen** | Acht Referenzdienste mit Starttyp und Abhängigkeiten prüfen. Ein direkter Start oder Stopp erfolgt hier nicht. |
| **Apps & Warteschlange** | Unter **App-Profile** eine von sieben Vorlagen prüfen, erkannte Installationen überspringen, die Auswahl ergänzen oder ersetzen. Namen oder Paketkennung suchen, mit Strg mehrere Einträge markieren. „Nur Auswahl“ zeigt auch verborgene Treffer. Installieren oder Aktualisieren und den Zielbereich wählen. Die Bestätigung zeigt alle Paket-IDs. Ein Abbruch greift nach dem laufenden Paket. **Bestand lesen** nutzt den strukturierten WinGet-Export und kann Paketquellen kontaktieren. **Updates prüfen** verwendet das optionale Microsoft.WinGet.Client-Modul nach Bestätigung. Ohne eindeutige Quelle bleibt der Status unbekannt. Version und Updates werden bei eindeutiger Zuordnung angezeigt. Eine Deinstallation braucht einen bestätigten Bestand und eine gesonderte Zustimmung. |
| **PC-Umzug** | Einen WinGet-Export oder eine WinUtil-Auswahl als Quelle und einen WinGet-Export als Ziel wählen. Optional ein TGF-Profil laden. Mit **Auswahl importieren** kannst du außerdem eine WinUtil-Auswahl direkt in einen editierbaren Setup-Plan übersetzen. Mit **Teilziele auswählen** lassen sich 26 einzeln geprüfte Ziele aus zehn weiteren WinUtil-Gruppen übernehmen. Mit **Preset prüfen** wählst du Standard, Minimal, Advanced oder AppxDefault. Öffne eine Zeile für den Hinweis und die passende Ansicht, sofern vorhanden. Die App-Entfernung für das aktuelle Konto muss einzeln gewählt werden. Nicht zugeordnete Bestandteile bleiben mit Hinweis sichtbar. Einen Plan als JSON speichern oder nur fehlende bekannte Apps exportieren und in „Apps & Warteschlange“ öffnen. |
| **Windows-Reparatur** | Mit Adminrechten öffnen. Vorhandene Befunde mit DISM CheckHealth abfragen oder gezielt weitere Prüf- und Reparaturschritte auswählen. Scan und Reparatur können lange dauern und hohe Last erzeugen. Zusätzliche Schritte prüfen Windows-Zeit und WinGet. Eine Synchronisation behält die konfigurierte Zeitquelle bei. Die WinGet-Reparatur benötigt PowerShell 7 am Standardpfad und das Microsoft-signierte Client-Modul. Die Netzwerk-Schaltfläche öffnet nur die Windows-Seite. Das Öffnen des Werkzeugs startet keine Prüfung. |
| **Eingabe & Lesbarkeit** | Acht separate Werte für Maus-Hoverfläche, Klickeinrastzeit, Fokusrahmen, Benachrichtigungsdauer, Blinkzahl und ClearType-Kontrast. Den alten Wert im gleichen Fenster zurückholen. |
| **Energie im Detail** | Stromart und Einstellung auswählen und den aktuellen Planwert lesen. Zeit bei Sperre, gedimmte Helligkeit, Standby nach automatischem Aufwachen, Deckel und zwei Tasten werden pro Plan getrennt gesichert. Bei fehlenden Rechten die Kachel per Rechtsklick als Administrator öffnen. |
| **Ereignisklänge** | Gerätekontakt, Trennen, neue E-Mail, Druckende und Leeren des Papierkorbs einzeln stummschalten oder wiederherstellen, sofern der entsprechende Ereigniswert existiert. Kein Probehören und kein globaler Schemawechsel. |
| **Windows Terminal** | Vorhandene Standard-, Preview- oder ungepackte Installation wählen. 21 globale Einstellungen für Kopieren, Fenster, Startmodus und Tabs. Die Sicherung enthält nur den einzelnen zuvor gespeicherten Wert oder seinen fehlenden Zustand. |

Unter **Tweaks & Profile → Windows & Browser** stehen zwölf einzeln rücknehmbare Richtlinien. Sie betreffen Windows, Edge und Brave. Ob eine Richtlinie sichtbar wirkt, hängt von Windows-Edition, Browser-Version und Geräteverwaltung ab. Eine installierte Browser-Version wird dabei nicht automatisch bestätigt.

Der Bereich **Tweaks & Profile → Neue Einzeloptionen** enthält neun zusätzliche Ziele. Symbolabstände können das Desktop-Raster verändern. Der Akkuprozentsatz benötigt einen Akku und eine passende Windows-11-Version. Die fünf geräteweiten Richtlinien für die Übermittlungsoptimierung begrenzen einzelne Downloadklassen oder den Cache. Sie können Downloads verlangsamen oder zu erneutem Datenabruf führen. Eine Rücknahme stellt die Richtlinie wieder her. Bereits verdrängte Cachedateien bleiben entfernt.

### Grenzen und Quellen

Die Warteschlange enthält 245 Paket-IDs. 243 verwenden die Quelle `winget`, ChatGPT und WhatsApp ausschließlich `msstore` mit dem Standard-Zielbereich. Katalogeinträge sind keine Installationsgarantie. Paketverfügbarkeit, [WinGet-Installation](https://learn.microsoft.com/en-us/windows/package-manager/winget/install), [Aktualisierung](https://learn.microsoft.com/en-us/windows/package-manager/winget/upgrade) und Zielbereich hängen von der jeweiligen Manifestversion ab. Eine Softwareliste kann private Angaben enthalten. Der optionale [Inventarexport](https://learn.microsoft.com/en-us/windows/package-manager/winget/export) kann die Paketquelle kontaktieren. Importieren und Vergleichen vorhandener Dateien funktioniert lokal. Ein App-Installationsvorgang ist von der Tweak-Rücknahme nicht erfasst.

Die Studio- und Energieoptionen hängen von der Hardware ab. Ein gespeicherter Wert allein belegt keine Hardwareunterstützung. Grundlage sind [Windows-Ereignisklänge](https://learn.microsoft.com/en-us/windows/win32/controls/themesfileformat-overview), [Energieoptionen bei gesperrtem Bildschirm](https://learn.microsoft.com/en-us/troubleshoot/windows-client/shell-experience/monitor-powers-off-when-pc-locked), [Zeitlimit bei unbeaufsichtigtem Aufwachen](https://learn.microsoft.com/en-us/windows-hardware/customize/power-settings/sleep-settings-sleep-unattended-idle-timeout) und [SystemParametersInfoW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow).

Die Wertebereiche der Eingaberegler und die festen [Download- und Cachegrenzen](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-deliveryoptimization) sind TGF-Vorschläge. Windows Terminal verwendet [globale Interaktionseinstellungen](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/interaction), [Darstellung](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/appearance) und [Startoptionen](https://learn.microsoft.com/en-us/windows/terminal/customize-settings/startup). Manche Optionen wirken erst in einem neuen Fenster. Dateien mit unklarem Format, doppelten globalen Schlüsseln oder nicht unterstützten Werten werden für die betroffene Änderung abgelehnt.

Die separaten Sicherungen der neuen Module liegen unter `%LOCALAPPDATA%\TGF5` in den Unterordnern `input-precision`, `power-extras`, `power-targets`, `task-targets`, `sound-events` und `terminal-options`. Die Rücknahme erfolgt jeweils im Ursprungsmodul. Das neue Reparaturwerkzeug startet Windows-Befehle erst nach Bestätigung. DISM RestoreHealth kann auf Windows Update zugreifen. Informationen zu [DISM](https://learn.microsoft.com/windows-hardware/manufacture/desktop/repair-a-windows-image?view=windows-11) und [SFC](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sfc) erläutern die Unterschiede der Schritte.

## Windows-Fundstücke und Quellen

**Tweaks & Profile → Windows-Fundstücke** zeigt 13 zusätzliche gesicherte Benutzerrichtlinien und zwei geführte Einstellungen. Die Quelle lässt sich aus dem Detailfeld kopieren. In **System & Netz → Desktop & Eingabe** stehen 16 separate Schalter für Zeiger, Menüs und Oberflächeneffekte zur Verfügung. Die Rücknahme erfolgt dort direkt pro Schalter.

Der [Quellencheck](Quellencheck.md) erklärt die Windows-Grenzen, die Sperren für irreführende Timer- und Multimedia-Tweaks sowie die Einordnung von Netzwerk- und OBS-Messwerten. Im **Gaming-Center** lässt sich bei bestätigtem VRR ein FPS-Vorschlag mit wählbarer Reserve berechnen. Die Berechnung setzt keine Treiber- oder Spieleinstellungen.

## Firmware und Speicher

Unter **Gaming & Geräte → Hardware prüfen** öffnet **BIOS / UEFI** die Firmware-Ansicht. Du kannst auch einen der 15 passenden Katalogeinträge auswählen und **BIOS und UEFI prüfen** anklicken. Die Ansicht springt dann zum gewählten Eintrag. Sie zeigt unter anderem die BIOS-Version, den aktuellen Startmodus, Secure Boot, TPM und Speichercontroller. Fehlende Sensordaten bleiben als unbekannt gekennzeichnet. Die Ansicht schreibt keine Firmware-Werte.

Unter **Tweaks & Profile** findest du die Windows-Speicheroptionen mit der Suche nach „Speicherkomprimierung“, „Speicherseiten“ oder „App-Vorstart“. Mehrere ältere Kennungen können dieselbe Option steuern. Die Sicherung gehört der zuerst verwendeten Kennung. TGF wartet auf zwei übereinstimmende Rückmeldungen von Windows. Bleibt die Bestätigung aus, prüfe den Zustand und nutze die erhaltene Sicherung. Weniger Komprimierung kann den RAM-Bedarf erhöhen.

## CPU, Energie und Dateien

Über **Messdaten speichern → Messreihen vergleichen** kannst du bis zu 24 CPU-Berichte öffnen. Markiere eine Zeile für die Rohdaten und wechsle zwischen Gesamtwert, einem Thread und mehreren Threads. [So wertet das Pack die Messwerte aus.](Messverfahren.md)

**Energieoptionen → Priorität einzelner Apps** · Starte das Pack und die Ziel-App als normaler Benutzer. Wähle eine unterstützte, sichtbare App, prüfe die Vorschau und bestätige die Änderung. Diese Option erlaubt oder verhindert die vorübergehende Prioritätsanhebung durch Windows. Sie verändert die Basisklasse des Prozesses nicht. Rücknahme und normales Schließen stellen den vorherigen Zustand wieder her. Nach einem erzwungenen Abbruch von TGF beendet ein Neustart der Ziel-App die Änderung. Die alte Kennung `TGF-PRI-002` betrifft die Erkennung einer Tastatur bei Tablets.

**Speicherkarte** · Wähle unter **Dateien prüfen** einen lokalen Ordner. Klicke auf eine Kachel, um tiefer in den Ordner zu wechseln. Die kleinsten Flächen erscheinen zusammengefasst. Über die Liste kannst du jeden erfassten Eintrag auswählen. Suche und Dateitypfilter arbeiten im vorhandenen Ergebnis. Die Typstatistik lässt sich ohne Dateipfade exportieren.

**Konten** · Wähle für den Explorer ein angemeldetes, lokales Konto. Prüfe den Kontonamen und den Zielwert vor der Bestätigung. Solange ein Profil nicht geladen ist, nimmt TGF darin keine Änderungen vor.

- **Messen → Wirksamkeitstest** prüft sechs Profile, frei gewählte Werte oder eine einzelne CPU-Einstellung. Wähle Netz- oder Akkubetrieb und prüfe die Werte. Die Messung läuft nur bei passender Stromquelle. **Werte übernehmen** speichert den Zustand bis zur manuellen Rücknahme. Bei einer offenen Sicherung zuerst den ursprünglichen Energieplan wählen und **Sicherung zurückspielen** nutzen.
- **System & Netz → Energie & Akku** hält den PC für 1 bis 1.440 Minuten wach. Der Bildschirm kann eingeschaltet bleiben. Bei zwei vorhandenen Energieplänen kannst du für die Dauer der Sitzung zwischen Aktivität und Leerlauf oder Netz und Akku wechseln.
- **Start & Anmeldung** zeigt 3, 5 oder 10 Starts pro Zeitraum. Markiere vor einer Änderung den Zeitpunkt und prüfe nach weiteren normalen Starts die Veränderung des Medians. Eine negative Differenz bedeutet eine kürzere Startzeit.
- **Windows-Setup → Dateien prüfen** vergleicht Inhalte lokal. Bei Duplikaten, großen Dateien und Dateitypen beziehen sich die Angaben auf die logische Größe. Der Export enthält lokale Dateipfade. Über **Sperre prüfen** siehst du die von Windows gemeldeten Prozesse.
- **Tweaks & Profile → App-Berechtigungen** und **Speicher, Suche & Sync** enthalten geräteweite Richtlinien. Prüfe die Beschreibung und aktiviere nur die für deinen Einsatz passenden Optionen.

[Vergleich mit anderen Tunern und Testgrenzen](Tuner-Vergleich.md)

## Wo finde ich was?

| Bereich | Werkzeuge und typische Schritte |
| --- | --- |
| Optimierung | **Tweaks & Profile** für die geführte Auswahl mit Sicherung. **Profi-Werkzeuge** öffnen die klassische Oberfläche, den Assistenten und die App-Verwaltung. |
| Gaming & Geräte | **Gaming-Check** für Hintergrundlast und Aufzeichnung, **Gaming-Center → Cyberpunk 2077** für lokale Grafikoptionen und Berichte. **Gaming-Center** für Spielprofile, Frame-Budget, Grafikpräferenzen und Prozesspriorität. **Hardware prüfen** und **Displays & Grafik** für Hardware, Fehler, Bildschirmmodi und Shader-Caches. **USB & Maus** zur Messung, **Eingabe einstellen** für die Regler. |
| Messen | **Systembenchmark**, **Praxistests**, **3D-Rendering**, **Spielanalyse**, **Wirksamkeitstest**, **Toplisten & Profile** und **Lokale Messberichte**. Die [Messverfahren](Messverfahren.md) erklären die Kennzahlen und ihre Grenzen. |
| Studio | **Studio Doctor** für OBS-Protokolle, Profile, Szenen, ASIO, WAV-Laufzeit und DPC/ISR-Daten. **Audioprofile** für Gerätepegel und aktive App-Sitzungen. |
| System & Netz | **Systemdiagnose**, **Stabilitätscheck**, **DNS-Vergleich**, **Netzwerk & Adapter**, **TCP- und UDP-Labor**, **Energie & Akku**, **Desktop & Eingabe**, **Start & Anmeldung** sowie durchsuchbare Einträge unter **Tipps & Tricks**. |

Bei Werkzeugen mit „Admin“ fragt Windows vor dem Start nach erhöhten Rechten. Für zusätzliche Berechtigungen in **Hardware prüfen**, **Netzwerk & Adapter**, **Studio Doctor** oder **Tipps & Tricks** die Kachel mit der rechten Maustaste anklicken und **Als Administrator öffnen** wählen.

### Tipps für die Praxis

- **Gaming** · Die Suche erkennt lokale Hinweise von Steam, Epic, EA, Ubisoft und Xbox bzw. Microsoft Store. Bei unvollständigen Treffern die Spiel-EXE selbst auswählen. Bei mehreren Prozessen den Pfad kontrollieren. Der Boost überwacht den ausgewählten Prozess. Die Windows-Grafikpräferenz pro Spiel hat eine eigene Sicherung. Overlay-Hinweise sind Indizien.
- **Ruckler** · Erst die Bildwiederholrate in **Displays & Grafik** prüfen. Dann eine gleich lange Spielszene vor und nach einer einzelnen Änderung vergleichen. Ein gut aussehender FPS-Durchschnitt kann einzelne lange Frames verdecken.
- **Video** · Unter **Praxistests** FFmpeg und Encoder auswählen. Eine aufgelistete Hardwarefunktion kann an der Treiberversion scheitern. Über **ffmpeg.exe auswählen** lässt sich eine andere vorhandene Version testen. Auflösung, Encoder und Version für Vergleiche beibehalten.
- **Audio** · Gerätepegel und App-Profile getrennt speichern. App-Sitzungen können nach einem Neustart neue Kennungen erhalten. Für die Rücknahme das passende Profil im selben Modul laden. Sicherungen liegen unter `%LOCALAPPDATA%\TGF5\audio-backups`. Standardgeräte in Windows wählen.
- **Start und Energie** · Eine dauerhafte Autostartverzögerung unterstützt direkte EXE-Einträge des aktuellen Kontos ohne Argumente. Die zeitweilige Umschaltung zwischen Netz- und Akkuprofilen gilt bei geöffnetem Energiefenster. Der jeweilige Dialog bietet die Rücknahme.
- **DNS** · Unter **System & Netz → DNS-Vergleich** Anzahl, Transport IPv4 oder IPv6 und unabhängig davon den Antworttyp A oder AAAA wählen. **Vergleich starten** sendet die angezeigten Testnamen über unverschlüsseltes UDP an die gewählten DNS-Server. Eine Zeile auswählen, um erste und wiederholte Antworten sowie Ausreißer zu sehen. **JSON öffnen** lädt einen früheren Bericht offline und berechnet die Kennzahlen neu. Unter **Schnellste dieser Messung** stehen die drei schnellsten vollständigen Anbieter, bei drei Filtern zusätzlich der schnellste ungefilterte. Ein Klick übernimmt einen Anbieter nach Rückfrage am Netzwerkadapter mit IPv4-Standardroute; IPv6-Adressen desselben Anbieters werden nur bei vorhandener IPv6-Route mitgesetzt. **Vorherige DNS wiederherstellen** nimmt die Änderung zurück. Die Sicherung liegt unter `%LOCALAPPDATA%\TGF5\dns-apply.json`. Eine DoH-Messung führt nie zu einer Übernahme. Bei sehr ähnlichen Ergebnissen oder widersprüchlicher Windows-Kontrolle den DNS-Anbieter beibehalten, bis die Ursache geklärt ist.
- **Aufnahme** · Unter **Praxistests → Aufnahmeordner testen** Bitrate und Zielordner wählen. Die Messung schreibt in eine eigene Datei, synchronisiert jeden MiB-Block und entfernt die Datei anschließend. Die kurze Stichprobe kann Engpässe aufzeigen. Eine längere Aufnahme in OBS unter realer Last bleibt aussagekräftiger.
- **Netzwerk** · Erst Ruhe-Latenz prüfen, anschließend bei bereits vorhandener externer Last erneut messen. Den iperf3-Test separat mit eigener Gegenstelle starten. DNS und MTU vor einer Änderung sichern. Bei Fernzugriff können Änderungen die Verbindung trennen.

### Verschlüsselter DNS-Vergleich

**DNS over HTTPS** und **DNS over TLS** sind getrennte Experimente. Wähle im Dialog die Dienste aus, die fünf öffentliche Testnamen erhalten dürfen. Die HTTPS-Auswahl enthält 17 Ziele, die TLS-Auswahl 13. Für HTTPS nutzt Windows die Namensauflösung des Systems und gegebenenfalls einen Proxy. Einige Dienste verlangen HTTP/2. [DNS.SB](https://dns.sb/doh/) verwendet unter Windows 10 eine direkte TLS-1.3-Verbindung aus dem Rust-Kern. Ist für dieses Ziel ein Systemproxy eingerichtet, wird er nicht umgangen.

DNS über TLS verbindet sich direkt mit den angegebenen IP-Adressen über TCP-Port 853 und prüft das Zertifikat für den zugehörigen Hostnamen. Die verschlüsselten Tests enthalten den Aufbau einer Verbindung je Anfrage. Sie ändern die DNS-Konfiguration nicht und fließen nicht in die UDP-Rangliste ein. Ein guter Messwert sagt nichts über Datenschutz oder Filterqualität aus.

Für den UDP-Test stehen 36 Profile bereit, darunter [DNS4EU](https://www.joindns4.eu/for-public) und mehrere [Control-D-Filter](https://docs.controld.com/docs/free-dns). Beim Schnellvergleich bleibt die Auswahl kleiner. Bei einer eigenen Auswahl zählt der gewählte Zweck für die Empfehlung. Dienste mit ECS können Teile des Clientnetzes an autoritative Nameserver weitergeben.

### Adapter und TCP

Unter **System & Netz → Netzwerk & Adapter** zeigt die Liste **Netzwerkadapter** Namen, Verbindungszustand und Index. Prüfe den Vorschlag. Bei mehreren gleichwertigen Verbindungen wählst du selbst. **Adapter neu einlesen** aktualisiert die Liste. Für Profis bleibt der manuelle Index verfügbar.

- **Adapter prüfen** bietet 25 Profile. Starte mit **Ausgewogen** und klicke **Adapter analysieren**.
- **Verbindung messen** vergleicht Latenz und Verlust. Die Adresse 127.0.0.1 testet nur den eigenen PC. Für entfernte Ziele wählt Windows die Route.
- **DNS & Sicherung** öffnet den DNS-Vergleich oder sichert DNS und MTU. Die Schaltfläche für automatischen DNS-Bezug verändert die ausgewählte Schnittstelle nach Bestätigung.
- **Profi · Durchsatz & QoS** benötigt für den Durchsatztest einen eigenen iperf3-Server. Temporäre QoS-Regeln gelten für den gewählten Programmpfad.

Die Empfehlungen berücksichtigen die vom Treiber gemeldeten Eigenschaften, den verfügbaren Linkstatus und Fehlerzähler seit Adapterstart. Chipfamilie und Anschluss bleiben unbekannt, wenn Windows keine eindeutigen Kennungen meldet. Bei WLAN und virtuellen oder nicht eindeutig physischen Adaptern werden keine Ethernet-Einzeloptionen angeboten.

Eine angebotene Option auswählen und **Option prüfen** klicken. Nur eindeutig zuordenbare gültige Treiberwerte stehen zur Auswahl. **Einzeln anwenden** verlangt eine Bestätigung; die Sicherung und **Zurücknehmen** gelten für die gewählte Eigenschaft. Es erfolgt kein automatischer Adapterneustart; eine Einstellung kann erst später wirksam werden. Die Analyse misst weder den Stromverbrauch noch garantiert sie einen Geschwindigkeitsgewinn. Ein fremdes Werkzeug kann dieselbe Einstellung unabhängig ändern.

Das separate **TCP- und UDP-Labor** bietet 14 globale Einstellungen, darunter Empfangsfenster-Autotuning, ECN, Zeitstempel, RSS, RSC, TCP-Pacing, SACK-Kompatibilität, SYN-Wiederholungen, UDP-Empfang und UDP-Versand. [Microsoft beschreibt die verfügbaren netsh-Optionen](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-interface). Wähle eine Einstellung und einen Wert, prüfe die Vorschau und bestätige eine einzelne Änderung. Für die Rücknahme dieselbe Variante erneut prüfen. Unbekannte oder nicht eindeutig lesbare Windows-Ausgaben werden gesperrt. TGF sichert den angezeigten Wert; ob er zuvor ein Windows-Standard oder eine explizite Vorgabe war, ist damit nicht erkennbar. Messe vor und nach Änderungen dieselbe Gegenstelle unter vergleichbaren Bedingungen; Ping und Durchsatz nacheinander durchführen.
- **Windows** · Unter **Tipps & Tricks** etwa „Win +“, „Akku“, „Treiber“ oder „Aufweckursache“ eingeben. Die [Windows-Tastenkombinationen](https://support.microsoft.com/de-de/accessibility/windows/keyboard-shortcuts-in-windows) hängen teilweise von der Windows-Version und installierten Apps ab.

## Gaming ohne Spielstart

- **Gaming-Check** erfasst kurz die laufende Last und zeigt unter anderem die Prozessorbindung von TGF, die RAM-Änderung zugänglicher Prozesse, die höchsten GPU-Engine-Zähler und die gespeicherten Aufnahmeoptionen. Der Check erzeugt keine künstliche Last.
- **Spielanalyse** liest vorhandene CSV-Dateien und prüft das gewählte FPS-Ziel. Der Anteil über dem Zeitbudget und die längste Serie helfen beim Einordnen von Rucklern. Ein fehlender Messwert unterbricht die Serie.
- **Cyberpunk 2077** verwaltet die lokalen Grafikoptionen für Reflexionen, Sonnen- und lokale Schatten, Filmkörnung, chromatische Aberration und Tiefenschärfe. Jede Änderung erfordert einen geschlossenen Spielprozess und eine Bestätigung. Sie wird pro Option unter %LOCALAPPDATA%\TGF5\game-trials gesichert. **Ursprung wiederherstellen** setzt den gesicherten Einzelwert zurück. Bei fehlender oder unbekannter Einstellungsdatei bleibt die Berichtsauswertung separat verfügbar.
- Für den **Offlinevergleich** den übergeordneten Ordner mit drei vorhandenen Benchmarkordnern wählen. A und A2 müssen denselben Ausgangszustand dokumentieren. Für B sollte sich genau eine unterstützte Grafikoption unterscheiden. Ohne erkennbare Änderung bleibt die Wirkung offen. Exportierte Vergleiche können Hardwaremodelle und Grafikoptionen enthalten.
- Im **Gaming-Center** sind temporäre Prozessoptionen standardmäßig abgewählt. Eine bereits hohe Priorität bleibt erhalten. Der experimentelle Kernmodus beschränkt die vorhandene CPU-Bindung auf einen logischen Prozessor pro physischem Kern. Die TGF-Schutzgrenze verlangt mindestens acht verbleibende Kerne. Sie ist keine Stabilitätsgarantie. Bei länger als zwölf Sekunden ausbleibender Fensterreaktion versucht der Helfer die Bindung zurückzusetzen, sofern keine fremde Änderung vorliegt.
- **Gaming & Grafik** im Katalog zeigt auch Anleitungen für Fokus, Aufnahme, HDR, Bedienungshilfen und Fensterspiele. Die Karte nennt jeweils die betroffene Windows-Seite.

## Tweak-Katalog

1. Der Katalog prüft Windows, Softwarekonflikte, Dienste und bekannte Registry-Werte ohne Adminrechte. **Desktop & Eingabe** enthält Optionen für Fenster, Anmeldung und Eingabegeräte. **Auf diesem PC** zeigt die verfügbaren, noch offenen Optionen mit Sicherung. Beim Start ist keine Änderung vorgemerkt.
2. Links ein Profil oder **Gesamter Katalog** wählen. Die Suche berücksichtigt Kennung, Name, Kategorie und Beschreibung. Strg+F wechselt in den gesamten Katalog. Esc leert die Suche. Rechts stehen bei unterstützten Registry-Einträgen die aktuellen Werte und die Zielwerte. ∅ bedeutet, dass der Wert fehlt.
3. Per Doppelklick, Leertaste oder Schaltfläche einzelne Einträge vormerken. **Offene auswählen** markiert die noch nicht gesetzten, verfügbaren Einträge des sichtbaren Profils. **Meine Auswahl** zeigt die gesamte Auswahl über alle Kategorien hinweg. **Als Profil speichern** exportiert eine lokale JSON-Datei. **Profil öffnen** liest nur Namen und Kennungen und führt keine Befehle aus.
4. **Auswahl prüfen** öffnet die Windows-Administratorabfrage. Das Programm prüft die Kennungen und Konflikte nochmals unter dem angegebenen Windows-Konto. Die Änderung startet erst mit der zweiten Bestätigung. Bei einem Kontowechsel betreffen Benutzereinstellungen das dort genannte Konto.
5. Über **Rücknahme** gesicherte Einträge einzeln auswählen oder mit **Letzte Sitzung** die noch aktiven Änderungen des letzten Durchlaufs vormerken. Anschließend die Auswahl prüfen und bestätigen. Das Programm trennt Anwendung und Rücknahme. Bei Konflikten mit dem gleichen Ziel nur einen Eintrag wählen.
6. **Profi-Modus** öffnet Einsteiger-Modus, Profi-Modus und CLI mit Administratorrechten. Hier sind auch die Benchmarks, das Netzwerkwerkzeug, die App-Installation und eigene Profile erreichbar. Im Tab **Tweaks** speichert **Als Profil speichern** die sichtbare Auswahl ohne Anwendung.

## Weitere Profile

Die 16 [Einsteigerprofile](#zum-ersten-mal-dabei) sind oben beschrieben. Die folgenden 22 Profile stehen im Katalog zur Verfügung.

| Profil | Enthaltene Änderungen |
| --- | --- |
| Sanfter Boost | 5 Einstellungen für Animationen, Transparenz und personalisierte Vorschläge |
| Gaming & Sprachchat | Spielmodus, Lautstärke bei Anrufen, Hinweistöne, App-Abzeichen und Tipps der Game Bar |
| Gaming & Clips | Spielmodus, Mauszeiger bei Xbox-Aufnahmen, Game-Bar-Tipps, App-Abzeichen und Hinweistöne |
| Gaming Light | 7 Einstellungen für Spielmodus, Maus, Transparenz und Tipps |
| Privacy Light | 5 Einstellungen für Werbung, Inhalte und Explorer-Hinweise |
| Audio Production | 3 Einstellungen für automatische Lautstärkeabsenkung, Benachrichtigungs- und Navigationsklänge |
| Studio & Monitore | 6 Einstellungen für mehrere Taskleisten, virtuelle Desktops und den Mauszeiger |
| Streaming & Präsentation | 9 Einstellungen für Hinweise, zuletzt verwendete Inhalte und die Lautstärke bei Anrufen. Die Aufnahme bleibt verfügbar. |
| Dateien & Medien | 7 Einstellungen für Dateiendungen, Kartenleser, Dateitypen und Kopierkonflikte |
| Präzise Eingabe | 5 Einstellungen für Ziehschwelle, Zeigerposition und Mausbeschleunigung |
| Low-Latency Pro | 10 Einstellungen einschließlich Tastenwiederholung und Windows-Spielaufnahme |
| Debloat Pro | 10 Einstellungen für beworbene Inhalte und automatische App-Installationen. Installierte Apps bleiben erhalten. |
| Workstation | 10 Einstellungen für Dateiendungen, Explorer-Pfade, Navigation und Vorschläge |
| Privacy Hardcore | 11 Einstellungen einschließlich Aktivitätsverlauf und Richtlinien für Diagnosedaten |
| Ultimate | 29 Einstellungen für Gaming, Desktop, Apps und Ultimate Performance. Erhöht den Stromverbrauch. |
| Kontakte und Nachrichten | Beschränkt Standardzugriffe auf Adressbuch, Anrufverlauf, Nachrichten und E-Mail. Kommunikations-Apps können Funktionen verlieren. |
| Eigenes Design pro PC | Hält Design, Personalisierung und Windows-Einstellungen standardmäßig lokal. Der Nutzer kann die Synchronisierung wieder einschalten. |
| Bildschirm und Anmeldung | Verbirgt Kontodetails bei der Anmeldung und App-Hinweise am Sperrbildschirm für alle Konten. Blendet für dieses Konto letzte Dateien und häufige Ordner im Explorer aus. |
| Suche ohne Extras | Blendet Suchhighlights aus und nimmt Wechseldatenträger vom Index aus. Die Suche dort kann länger dauern. |
| Sensoren und Apps | Beschränkt den Standardzugriff auf Bewegungsdaten, Hintergrund-Raumerkennung und Sprachaktivierung bei Sperre. Vor der Nutzung von VR einzeln prüfen. |
| Dateien lokal behalten | Schützt Downloads, Papierkorb und lokale Cloudkopien vor der Speicheroptimierung. Belegt unter Umständen mehr Speicherplatz. |
| Unterwegs arbeiten | Pausiert die Einstellungssynchronisierung bei getakteten Verbindungen und verbirgt Kontodetails und App-Hinweise am Sperrbildschirm. |

Die Profile sind bewusst kleiner als die früheren Sammellisten. Einzelne App-Entfernungen, experimentelle und gerätespezifische Eingriffe bleiben separate Entscheidungen. Die Kompatibilitätsprüfung erkennt bekannte Konflikte und kann weitere Konflikte übersehen. Es gibt keine Garantie für höhere Bildraten oder geringere Latenz.

## Was der Systemcheck anzeigt

**Bereit** (CLI **Planned**) kennzeichnet eine vorgesehene Änderung. **Bereits gesetzt** (CLI **Already set**) bedeutet, dass die geprüften Registry-Werte bereits passen. **Conflict** oder **OS** markieren Einträge, die der Profilstart überspringt. **Manual** steht für eine Anleitung. In der GUI sind solche Einträge mit **[Info]** markiert.

Der Katalog enthält 1.775 eindeutige Kennungen. Gleichwertige Kennungen sind unter **Weitere Kennungen** zusammengefasst. Unzuverlässige oder ungeeignete Altaktionen sind für die Anwendung gesperrt. Die Angaben zur Qualität zeigen auch, bei welchen Optionen der Nutzen ungeklärt ist. Die Gruppen können sich überschneiden. Weitere Einträge sind Anleitungen, etwa für geräteabhängige Einstellungen. Bei statisch erkannten Registry-Einträgen sichert die Engine vor dem Schreiben die betroffenen Werte mit Typ und ursprünglichem Vorhandensein. Eine erneute Anwendung überschreibt diese Sicherung nicht. Für unterstützte Diensteinstellungen sichert die Engine Starttyp, verzögerten Start und Laufzustand. Einträge mit demselben Dienst dürfen sich die Sicherung nicht gegenseitig überschreiben. Unterstützte Energieplanbefehle sichern die betroffenen Netz- und Akkustromwerte im aktiven Schema. Weitere Kennungen betreffen einzeln erkannte geplante Aufgaben. Die Rücknahme prüft deren Definition. Ein bereits erreichtes Ziel ist kein Beleg für eine Änderung. Der Profi-Modus blendet experimentelle Eingriffe standardmäßig aus. Der frühere Sammelschalter öffnet die Prüfliste.

## Systemcheck

**Systemcheck** zeigt unter anderem freien Speicher, Volumezustand, Neustartmarkierungen, Grafiktreiber, Bildwiederholrate, Dienstprogramme im Autostart und Netzwerkrouten. Geräte mit Code 22 werden separat ausgewiesen. Bei einem Fehler eine Zeile für Einzelheiten anklicken. Die Momentaufnahme der Prozessorzeit für DPCs und Interrupts zeigt keinen Treiberverursacher.

Für eine Netzwerkmessung ein einzelnes Ziel eintragen und die Messung ausdrücklich starten. Der Test sendet nacheinander 5, 10, 20 oder 40 ICMP-Anfragen. Bei blockierten Antworten bleibt die Latenz unbekannt. Jitter steht hier für die mittlere absolute Laufzeitänderung zwischen unmittelbar aufeinanderfolgenden Antworten.

## Rücknahme und ältere Profile

Vor größeren Änderungen eine eigene Datensicherung anlegen. Ein Windows-Wiederherstellungspunkt ist nur möglich, wenn Windows ihn zulässt. Er ersetzt keine Datensicherung.

- **Rollback** bearbeitet noch aktive Journal-Einträge in umgekehrter Reihenfolge. Die Registry-Sicherung stellt einzelne Werte wieder her. Mehrere Einträge dürfen dasselbe gesicherte Ziel nicht gleichzeitig ändern. Auch bei einer fehlgeschlagenen Journalaktualisierung prüft das Startfenster vorhandene Sicherungen. Neu angelegte leere Schlüssel können bestehen bleiben.
- Beim TGF-Maus-Fix stammen die beiden Kurven aus dem [Mauspaket 1.0](https://github.com/The-Geek-Freaks/TGF-Mouse-Tuning-Pack-1.0). Das Profil des aktuellen Windows-Kontos erhält die Originalkurven und Zeigergeschwindigkeit 6/11. Die Windows-Systemskalierung bestimmt die Kurve. Unterstützt sind 100, 125, 150, 175, 200, 225, 250, 300 und 350 Prozent. Nach Änderung abmelden. Bei mehreren Bildschirmen gilt die Systemskalierung, die Sensor-DPI bleibt unverändert.
- Beim Ultimate-Energieschema reaktiviert Undo den zuvor aktiven Plan. Der neue Plan bleibt für die nächste Verwendung gespeichert.
- Andere Einträge verwenden ihren Katalogbefehl für die Rücknahme, sofern vorhanden. Er kann Standardwerte setzen. App-Entfernung, Bereinigung, Tools, DNS, Treiber und Plug-ins sind durch das Tweak-Journal nicht vollständig abgedeckt.
- Die alte Version vergab 178 Kennungen mehrfach. Die Datei [Kennungen-5.0.3.csv](Kennungen-5.0.3.csv) ordnet alle 391 betroffenen Einträge zu. Bei einem mehrdeutigen Import die gewünschte Funktion anhand des Namens auswählen. Alte Journalzeilen werden nicht umgedeutet. Für ältere Änderungen ohne Sicherung ist keine exakte Wiederherstellung zugesagt.

## Benchmark

**Systembenchmark** in der Übersicht benötigt keine Administratorrechte. Wähle 1, 3 oder 5 Messläufe, die CPU-Threadzahl und optional einen ungewerteten Aufwärmlauf. Mit **Vorher messen** eine Ausgangsreihe aufnehmen. Nach der gewünschten Änderung mit **Nachher messen** wiederholen. **Vergleichen** prüft die jeweils letzten Messreihen auf Reihenfolge, Messversion 5, Rechner und Konfiguration. Abweichende Energiepläne und Grafiktreiber lösen Hinweise aus. Die historische Online-Rangliste kann andere Verfahren enthalten.

Die fünf Teilindizes liegen zwischen 0 und 1.000 Punkten. Der Gesamtindex addiert ihre Mediane. Eine Warnung ab einer relativen Spannweite von mehr als 10 % ist eine TGF-Heuristik. Für die Weitergabe exportiert der Button eine JSON-Datei ohne Rechnerkennung, Seriennummer, Benutzernamen oder Pfade.

**Spielanalyse** öffnet lokal PresentMon- und kompatible CapFrameX-CSV-Dateien. Die Zeitreihe zeichnet die maximale Framezeit jedes Zeitabschnitts. Bei mehreren Anwendungen oder Swapchains die gewünschte Reihe auswählen. A und B mit derselben Messspalte und einer vergleichbaren Spielszene aufnehmen. Bei kurzen Aufnahmen kann der 0,1-%-Low-Wert von einem einzigen Frame abhängen. Die Anzeige nennt die Anzahl der dafür verwendeten Frames.

Der GPU-Test im Systembenchmark nutzt Direct3D 11 auf einem Hardwareadapter und prüft das Ergebnis durch Rücklesen. Auf den Aufwärmdurchgang folgen sieben GPU-Zeitmessungen. Die Wertung beruht auf deren Median und gilt nur für diese Rechenaufgabe. Sie sagt keine Spiele-FPS voraus. Der Datenträgertest nutzt gepufferte Zugriffe mit einer temporären 100-MiB-Datei. Der Latenztest erfasst Timer und Aufwachzeiten. Eine Treiberanalyse der DPC-Latenz ist damit nicht möglich.

## Weitere Aufrufe

~~~powershell
.\TGF5.exe -SelfTest
.\TGF5.exe -Tool Gaming
.\TGF5.exe -Tool Frames
.\TGF5.exe -Diagnostics -Json
.\TGF5.exe -NetworkTest 127.0.0.1 -Count 5 -Json
.\TGF5.exe -DnsBenchmark -Record A -Count 20 -Json
.\TGF5.exe -DnsBenchmark -Record AAAA -Count 10 -Json
.\TGF5.exe -Benchmark Before -Runs 3 -CpuWorkers 4 -Warmup -Json
.\TGF5.exe -Benchmark After -Runs 3 -CpuWorkers 4 -Warmup -Json
.\TGF5.exe -Compare -Json
.\TGF5.exe -CheckCatalog
.\TGF5.exe -Mode GUI
.\TGF5.exe -Guide
.\TGF5.exe -OpenPlan "C:\Mein Ordner\TGF-Plan.json"
.\TGF5.exe -Preview -Profile AudioProduction -Json
.\TGF5.exe -Mode CLI
.\TGF5.exe -Hub system
.\TGF5.exe -Hub cpu
.\TGF5.exe -Hub dns
.\TGF5.exe -Hub profile
~~~

`-ApplyProfile` startet die echte Anwendung eines Profils. Mit `-DryRun` bleibt es bei der Vorschau. Die EXE übernimmt den Rückgabecode von PowerShell. 0 bedeutet Erfolg, 1 einen Startfehler, 2 einen Fehler der Vorschau und 3 ein unvollständiges Ergebnis und 4 einen abgebrochenen Bestätigungsdialog.

## Lokale Daten und Onlinefunktionen

Das aktuelle Journal `journal-v51.jsonl` liegt getrennt vom alten `journal.jsonl`. Einstellungen, Profile, Logs und Sicherungen liegen zusammen mit den Journalen unter `%LOCALAPPDATA%\TGF5`. Die separaten Netzwerkkarten-Sicherungen liegen unter `%LOCALAPPDATA%\TGF`. Diese Ordner für die Rücknahme aufbewahren. Beim Teilen eines eigenen Profils über dessen Exportknopf werden nur Profilname, Formatversion und Tweak-IDs ausgegeben.

Der **lokale Vergleich von Messberichten** verarbeitet exportierte JSON-Dateien. Die Freigabe von Tweak-IDs ist optional. Der Import überprüft das Format, kann die Herkunft der Messungen aber nicht belegen.

**Messen → Toplisten & Profile** öffnet die Bereiche System, CPU, DNS und Profile. Wähle einen Bereich und Zeitraum und klicke **Laden**; erst dann werden die Einträge abgerufen. Für die Veröffentlichung eines Ergebnisses oder Profils wähle die Datei beziehungsweise Eingaben, prüfe die Datenvorschau und bestätige **Veröffentlichen**. Ein mit System- oder CPU-Ergebnis geteiltes Tweak-Profil ist optional. Ein fremdes freigegebenes Profil lässt sich vor dem lokalen Öffnen prüfen; das Öffnen wendet es nicht an. Unter **Meine Einträge** kannst du eigene Einträge auswählen und nach Bestätigung löschen. Bewahre dazu die geschützte Datei im Ordner %LOCALAPPDATA%\TGF5\online im selben Windows-Konto auf. Bei einer unklaren Übertragung prüfe zuerst die Liste und deine eigenen Einträge. Die Gegenstelle sieht bei jedem Zugriff die Quell-IP. Webserver und Proxys können sie protokollieren. Die Verfügbarkeit hängt vom Dienst ab; eigene Messungen und Sicherungen bleiben lokal.

Im klassischen Profimodus öffnen die Schaltflächen für System- und DNS-Rangliste sowie Profile denselben Hub. News, Store und Updateprüfung können ebenfalls Verbindungen herstellen. Store-Plug-ins werden vor Installation auf gültige PowerShell-Signaturen geprüft. Erst nach ausdrücklicher Freigabe werden ihre Skripte mit Administratorrechten geladen. Änderungen an DNS oder Netzwerktreibern können Verbindungen unterbrechen.

### Profile ohne Verbindung austauschen

Öffne **Toplisten & Profile → Profile → Lokales Profil auswählen**. Klicke **Lokal prüfen**. Du benötigst dafür weder Alias noch Internet. TGF prüft die Kennungen im eigenen Katalog. Zum Teilen wähle **Profil als JSON speichern** und einen freien Dateinamen. Das Exportformat enthält ausschließlich Formatversion, Profilname und sortierte Kennungen. Für einen Namen, der sich nicht für den Austausch eignet, verwendet TGF eine gültige Profilkennung oder „TGF“. Prüfe den angezeigten Namen vor der Weitergabe.

Wenn ein erneuter Abruf scheitert, markiert die Ansicht die vorherige Liste als veraltet. Ein Wechsel des Bereichs oder Zeitraums verwirft diese Ansicht. War das Veröffentlichen oder Löschen nicht eindeutig erfolgreich, prüfe die Liste und **Meine Einträge**. Ein lokaler Beleg allein beweist keine Veröffentlichung. Ein beschädigter Beleg verhindert den Zugriff auf die anderen Belege nicht.

### Rücknahme und Konflikte

Unter **Windows-Aktionen** erklärt die Vorschau bei jeder der 316 Varianten, welche Rücknahme möglich ist. 202 Varianten haben einen TGF-Rücknahmebefehl. Darunter sind 71 Varianten, die ein passendes App-Paket und einen eigenen Beleg erfordern. Die anderen 114 öffnen beispielsweise einen Windows-Dialog, lesen Daten, starten einen einmaligen Vorgang oder erfordern eine manuelle Wiederherstellung. Ein Datenträger- oder Netzwerkreset kann dauerhafte Folgen haben. Vor der Bestätigung den Hinweis der gewählten Variante prüfen.

Ein neuer, über den Tweak-Katalog erstellter Ultimate-Energieplan merkt sich den ursprünglichen Plan, beide Prüfwerte und die auslösende Kennung. Ist die Rücknahme noch offen, kann TGF sie auch anhand des Belegs erkennen. Ein anderer aktiver Plan oder eine Änderung des Ausgangsplans blockiert den automatischen Wechsel. Bei alten Belegen ohne den erforderlichen Prüfwert wähle den vorherigen Plan nach eigener Prüfung in den Windows-Energieoptionen. Der erzeugte TGF-Plan bleibt zur Wiederverwendung erhalten und kann nach einer separaten Prüfung über **Energiepläne zurücknehmen → Nur TGF-Ultimate** entfernt werden.

Bei wiederholt gesetzten Maus- und Tastaturwerten bleiben der ursprüngliche Zustand und das letzte bestätigte Ziel getrennt gespeichert. Eine spätere Änderung außerhalb von TGF wird nicht überschrieben. Ein älterer Beleg ohne Zielwert reicht bei abweichendem Zustand für eine automatische Rücknahme nicht aus. Auch das gezielte Entfernen eines TGF-Energieplans verlangt einen passenden Prüfwert. Wenn Windows bereits den richtigen Zustand meldet, aber eine Sicherungsdatei übrig bleibt, zeigt TGF eine Bereinigungswarnung.

## Entwicklung

Für Windows benötigt das Updateprogramm zusätzlich Go ab 1.24. `scripts/Build.ps1` baut den Helfer mit `scripts/BuildUpdater.ps1` und bettet dessen SHA-256-Prüfsumme in den Starter ein. Das öffentliche Prüfschlüsselmaterial liegt in `desktop/update/release.pub`. Entwickler benötigen zum Bauen keinen Signierschlüssel.

`scripts\Build.ps1` baut die WPF-Anwendung aus `scripts\TGF5Launcher.cs` und `scripts\AppShell.cs`. Die Prüfungen in `tests` verwenden Windows PowerShell 5.1; WPF-Prüfungen benötigen STA. `Core.Tests.ps1` benötigt Pester. Der Windows-Registry-Integrationstest benötigt eine eigens zugewiesene temporäre CLIXML-Testdatei unter dem lokalen Guard. `WinGetBootstrap.Tests.ps1` und `ParityAcl.Tests.ps1` verlangen jeweils ein vorhandenes, isoliertes Testverzeichnis über `-FixtureDirectory`. Tests prüfen je nach Datei Parser, Oberfläche oder simulierte Zustände; die Voraussetzungen stehen im jeweiligen Skript.

`scripts\BuildGpu.ps1` und `scripts\BuildRender.ps1` kompilieren die Direct3D-Helfer mit MinGW-w64. Für eine neue Ausgabe zuerst alle drei Build-Skripte ausführen und danach `scripts\Package.ps1 -Destination <Zielordner>` auf einen vorhandenen leeren Zielordner anwenden. Das Paket enthält den verwendeten Quellcode, die Tests und die Build-Skripte.

Grundlagen sind das lokale Pack 1, [Tuning Pack 3.2](https://github.com/The-Geek-Freaks/TGF-TuningPack-3.2), [4.x](https://github.com/The-Geek-Freaks/Tuning-Pack-4.x) und die private PowerShell-Ausgabe 5.0.3. Die [ältere öffentliche WPF-Studie](https://github.com/The-Geek-Freaks/Tuning-Pack-5.0) ist ein eigenständiges Projekt.

© 2026 Alexander Zuber-Jatzke · TheGeekFreaks. Mauskurven von MinersWin. [GNU GPL v3](../LICENSE) · [Änderungen](../CHANGELOG.md) · [Community](https://tgf.click/discord)


## Vom alten Tuning Pack zu 5.0

- **Einfach starten** bietet die kurze Zielauswahl und optional 19 Fragen. Du kannst Antworten überspringen, zurückgehen und die Begründung lesen. Bei instabilem Windows hat die Diagnose Vorrang. Der frühere PowerShell-Aufruf mit `-Mode Beginner` öffnet diesen geführten Weg.
- **Messen → DPC & Interrupts** liest Windows-Zähler. Raten und CPU-Anteile messen keine einzelnen Treiberlaufzeiten. Für einzelne Ereignisse ist eine gesonderte Aufzeichnung nötig.
- **Profi-Werkzeuge → Plugins** bietet lokale Checklisten für Gaming, Netzwerk und Streaming. Diese führen keine Skripte oder Änderungen aus.
- **Toplisten & Profile** hebt die ersten drei Plätze bei System-, CPU- und DNS-Wertungen hervor. Die Profilgalerie wird nach Zeit geordnet.
- Die CPU-Übersicht verwendet Windows-CPU-Sets. Der MSI-Dialog liest die von Windows gemeldete PCI-Fähigkeit getrennt von der Treibervorgabe aus. Nur mit nachgewiesener MSI-Fähigkeit und einem vorhandenen gültigen Wert kann eine einzelne Vorgabe nach Vorschau geändert werden. Die Registry-Vorgabe für MSI ist kein Nachweis der aktiven Interruptart. Pauschale Interrupt-Masken aus Modellnamen entfallen.

## Pakete und Windows-Funktionen prüfen

**Apps & Warteschlange** erlaubt für eine einzelne Community-App die Wahl von Installationsort und Paketversion. Prüfe bei einer älteren Version, ob sie noch Sicherheitsupdates erhält. Die Auswahl verändert keine anderen Pakete. Bei einem WinGet-Fehler prüfe zuerst den Bestand, bevor du den betreffenden Auftrag erneut startest. Eine nicht bestätigte Erkennung ist kein Nachweis einer fehlgeschlagenen Installation.

**Windows-Aktionen → Windows-Features** zeigt die erforderlichen übergeordneten Komponenten. Eine offene Sicherung gehört zu der konkreten Auswahl. Wenn Windows einen Neustart benötigt, prüfe anschließend die ursprüngliche Auswahl erneut. Bereits aktive oder nicht eindeutig zuordenbare Abhängigkeiten können eine automatische Rücknahme verhindern.

**DPC & Interrupts → WPA-CSV öffnen** erwartet Einzelereignisse. Wähle im Windows Performance Analyzer die Spalten `DPC/ISR Type`, `Module`, `Function`, `Duration (us)` und `Count`. Jede Zeile muss genau ein Ereignis mit `Count=1` enthalten. Wähle im Tool das zum Export passende Trennzeichen und Dezimalformat. Gruppierte Summen eignen sich nicht zur Berechnung einzelner Laufzeiten.

## Installation und Wiederherstellung

### Sieben alternative Downloads

Wähle **Apps & Warteschlange → Installieren** und genau eine App. **Alternative Quelle prüfen** zeigt den Anbieter, die konkrete Version und den SHA-256-Wert. Du entscheidest über den Download und danach separat über den Programmstart. Der Installationsbereich, Zielordner und die Versionswahl für WinGet gelten nur für WinGet. Das alternative Setup hat eigene Optionen.

| Programm | Geprüfte Fassung | Quelle |
| --- | --- | --- |
| AIMP | 5.40.2732 | [AIMP](https://aimp.ru/?do=download&os=windows) |
| ES-DE | 3.5.0 | [ES-DE](https://www.es-de.org/) |
| TeamSpeak | 6.0.0 Beta 5.3 | [TeamSpeak](https://teamspeak.com/en/downloads?product=ts6) |
| Internet Download Manager | 6.43 Build 21 | [Tonec](https://www.internetdownloadmanager.com/download.html) |
| Virtual Desktop Streamer | 1.34.26 | [Virtual Desktop](https://www.vrdesktop.net/) |
| Process Explorer | 17.22, portable 64-Bit-Datei | [Microsoft Sysinternals](https://learn.microsoft.com/en-us/sysinternals/downloads/process-explorer) |
| HxD | 2.5, unsigniertes Setup | [FileEagle-Spiegel](https://www.fileeagle.com/software/2769/HxD) und [WinGet-Manifest](https://github.com/microsoft/winget-pkgs/blob/master/manifests/m/MHNexus/HxD/2.5/MHNexus.HxD.installer.yaml) |

TGF vergleicht bei den sechs Herstellerquellen Dateiprüfsummen und Signaturzertifikate. Bei HxD muss das ZIP exakt zur veröffentlichten WinGet-Prüfsumme passen. Zusätzlich prüft TGF die entpackte Datei. Die Oberfläche weist vor dem Download und vor dem Öffnen auf die fehlende digitale Signatur hin. Bei Abweichungen endet die Prüfung. TGF verändert die Prüfschritte von WinGet nicht.

Downloads liegen unter `%LOCALAPPDATA%\TGF5\Downloads` in einem eigenen Ordner je Vorgang. Ein gestartetes Setup ist noch kein Installationsnachweis. Nutze anschließend **Bestand lesen**. Wenn der Tor Browser als portable Anwendung fehlt, prüft TGF den dokumentierten Desktop-Ordner auf Programmdatei, Produktmetadaten und Verzeichnisstruktur. Ein Dateifund bestätigt weder Echtheit noch Funktion.

### Den nativen Kern selbst bauen

Der Windows-x64-Build benötigt Windows PowerShell 5.1, Rust mit passendem C-Compiler und die in ``native/Cargo.lock`` festgelegten Pakete. Für eine erste Einrichtung mit der GNU-Toolchain und MinGW-w64 im Suchpfad kannst du die Pakete vor dem Offline-Build abrufen.

```powershell
cargo +1.100.0-x86_64-pc-windows-gnu fetch --manifest-path native/Cargo.toml --locked --target x86_64-pc-windows-gnu
.\scripts\BuildNative.ps1 -Toolchain 1.100.0-x86_64-pc-windows-gnu -Tests
.\scripts\Build.ps1 -LauncherOnly
```

Die beiden Build-Schritte gehören zusammen. Der erste aktualisiert die DLL und ihren Hash, der zweite übernimmt den Hash in die EXE. Siehe auch [Lizenzen der eingebundenen Rust-Pakete](Native-LICENSES.txt).

### Was lässt sich zurücknehmen?

- **Windows-Features** erfasst die Zustände vor und direkt nach dem Aktivieren. Prüfe bei einem Neustartbedarf nach dem Windows-Neustart dieselbe Auswahl erneut. Zusätzlich aktivierte Komponenten werden vor der Rücknahme einzeln aufgelistet und gemeinsam separat bestätigt. Bei unklarer Zuordnung oder neuen fremden Abhängigkeiten bleibt die Sicherung erhalten.
- **.NET Framework 3.5** nutzt unter **Windows-Aktionen** bei fehlendem Inhalt nach Bestätigung Windows Update. Unter **Windows-Features** kannst du stattdessen den passenden lokalen Ordner `sources\sxs` auswählen. Windows kann beim Deaktivieren heruntergeladene Komponenten behalten.
- **Windows-Apps** lassen sich für das aktuelle Konto erneut registrieren, wenn die ursprüngliche Paketidentität weiterhin lokal verfügbar ist und ein passender Entfernungsbeleg vorliegt. War das Paket nach einer Unterbrechung bereits wieder vorhanden, prüft TGF nach einer neuen Vorschau noch einmal die genaue Identität. Stimmt sie überein, schließt TGF nur den eigenen Beleg ab. Eine Store-Neuinstallation ersetzt keine gelöschten App-Daten. Entfernte Installationen für alle Benutzer lassen sich nicht pauschal wiederherstellen.
- **Bereitstellung → Erneut bereitstellen** prüft den eigenen Beleg, Paketnamen, Version, Herausgeber, die registrierten Bestandteile und das Systemlaufwerk. Dasselbe gilt für die entsprechenden Copilot- und Microsoft-365-Optionen unter Windows-KI. Auswirkung auf frühere Abwahlen und bestehende Konten vor dem zweiten Bestätigen prüfen. Erkennt TGF eine fremde Bereitstellung, startet es keinen erneuten Vorgang. Nach einem Zeitlimit kann Windows noch arbeiten. Prüfe dieselbe Vorschau erneut. Der Beleg bleibt bei unklarem Ausgang erhalten. [Microsoft zur Bereitstellung](https://learn.microsoft.com/en-us/uwp/api/windows.management.deployment.packagemanager.provisionpackageforallusersasync)
- **Microsoft Defender** unter **Windows-Setup** zeigt Betriebsmodus, Signaturen und registrierte Virenscanner. Die Messung erfasst die Prozesslast für wenige Sekunden. Registrierung allein belegt keinen aktiven Schutz. Ohne Messwerte bleibt der Status offen.
- **CoreAI deaktivieren** prüft unter Windows 11 das Microsoft-Systempaket des aktuellen Kontos. Nur das Statusmerkmal „Disabled“ wird angefordert und erneut abgefragt. Windows kann die Änderung ablehnen. Für die Rücknahme müssen Konto und Paketversion mit dem eigenen Beleg übereinstimmen. Andere KI-Funktionen können weiterhin verfügbar sein.
- **Lokales Edge-Modell** ist eine eigene Richtlinie für unterstützte Systeme mit Edge ab Version 132. Edge kann die Modelldatei löschen. Die Rücknahme stellt die Richtlinie wieder her. Ein erneuter Download kann erforderlich sein.
- **Offene App-Belege** können nach einem abgebrochenen Vorgang verbleiben. Warte, bis Windows den Vorgang beendet hat. Bei unveränderter, eindeutig nachgewiesener Paketidentität kann die Rücknahme nur den offenen Beleg abschließen. Dabei werden keine Apps neu registriert oder erneut bereitgestellt.
- **CoreAI-Status** prüft das Paket im aktuellen Konto. Windows kann es als nicht entfernbar kennzeichnen. Die Optionen für Cocreator, generatives Füllen und Image Creator ändern Richtlinien für Paint auf unterstützten Systemen. Sie entfernen CoreAI nicht.
- **Diagnose und Telemetrie → Nur mein Konto** ändert ausschließlich Benutzereinstellungen. Die Standardvariante bleibt bei abweichenden Richtlinien gesperrt. Nutze für die Rücknahme dasselbe Konto und dieselbe Variante.
- **RegBack** prüft fünf Dateien auf Aktualität und Inhalt. Eine Windows-Aufgabe kann mit Code 0 enden und leere Dateien hinterlassen. Die Prüfung umfasst keine Wiederherstellung der Registry. Warte bei laufender Aufgabe auf das Ergebnis und lies den Status erneut.
- **Netzwerkreparatur** kann die Verbindung unterbrechen. Bei einem Fehler bleiben Teilergebnisse möglich. Die Ausgabe des TCP/IP-Resets liegt unter `%LOCALAPPDATA%\TGF5\network-repair`. Prüfe das Ergebnis vor jedem weiteren Eingriff. Bei einem fehlgeschlagenen TCP/IP-Reset öffnet **Netzwerk in Windows reparieren …** die passenden Einstellungen. [Das Zurücksetzen des Netzwerks in Windows](https://support.microsoft.com/en-us/windows/experience/connectivity-networking/fix-ethernet-connection-problems-in-windows) entfernt Adapter und startet den PC nach einer eigenen Bestätigung neu. Sichere vorher feste IP-Adressen und die Konfiguration von VPNs und virtuellen Switches. Nutze diesen Schritt nur am Gerät mit lokalem Zugriff.
- **Microsoft Edge** kann über WinGet oder eine geprüfte registrierte Deinstallation entfernt werden, wenn Windows die Entfernung erlaubt. WinGet kann bei erfolgreicher Entfernung durch das Microsoft-Setup einen eigenen Fehler melden. Nur bei eindeutig zugeordnetem Prozessprotokoll, Setup-Code 19 und bestätigtem Fehlen von Browserdatei, Registrierung und laufenden Prozessen weist TGF die Entfernung als erfolgreich aus. Der WinGet-Fehlercode bleibt sichtbar. Eine Neuinstallation stellt keine gelöschten Benutzerdaten wieder her.

### Netzwerkadapter neu einrichten

Wähle unter **Windows-Aktionen → Netzwerk** die Option **TCP/IP zurücksetzen** oder **Winsock und TCP/IP zurücksetzen**. Der klassische Weg verwendet **netsh**. Sichere vorher deine Einstellungen. Der Reset lässt sich nicht automatisch rückgängig machen.

Bei Windows-Builds 19045 und 26100 prüft TGF, ob der Windows-Netzwerkschlüssel NSI 26 die erwarteten Standardrechte besitzt. Nach einer zweiten Bestätigung wird der lokalen Administratorengruppe nur für diesen Schlüssel ein Löschrecht erteilt. Windows löscht ihn beim Reset und legt ihn beim Neustart neu an. Bleibt der Schlüssel bestehen, entfernt TGF das zusätzliche Recht im Abschlussblock und prüft das Ergebnis. Unterbrich den Vorgang nicht. Bei einem Stromausfall oder erzwungenen Abbruch können Zwischenzustände bestehen bleiben.

Eine vollständige Folge von OK-Meldungen mit Neustartaufforderung und entferntem NSI-Schlüssel bedeutet, dass der Neustart noch aussteht. Windows kann dabei Exitcode 1 liefern. TGF zeigt den Code an und speichert die Ausgabe. Starte den Rechner neu und rufe dieselbe Vorschau auf. Prüfe dort die ursprünglichen Rechte, die Adapter und die Verbindung mit Gateway und DNS. Teste danach die Erreichbarkeit deiner Ziele. Die Vorschau stellt keine Internetverbindung her.

1. Sichere deine Netzwerkkonfiguration. Die erweiterte Reparatur trennt die Verbindung. VPN-Software, virtuelle Switches und manuelle Einstellungen können danach eine Neueinrichtung erfordern. Nutze sie nur direkt am PC.
2. Aktiviere **Erweitert · Netzwerkadapter neu einrichten** und prüfe die Vorschau. Die zusätzliche Option ist für erkennbare physische DHCP-Adapter ohne feste IP- oder DNS-Einträge vorgesehen. Bei virtuellen Adaptern oder in einer erkannten Remotesitzung ist sie gesperrt.
3. Bestätige den Eingriff separat. TGF speichert ein lokales Inventar unter `%LOCALAPPDATA%\TGF5\network-repair`. Es enthält Gerätekennungen, Adressen, Gateways und DNS-Server. Es dient dem Vergleich und ist keine vollständige Wiederherstellungssicherung.
4. Bei der kombinierten Variante setzt TGF zuerst Winsock zurück. Im erweiterten Modus verwendet es für die Adapter [Microsofts Netcfg /d](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netcfg). Dieser Weg richtet die Netzwerkgeräte neu ein. Er ist umfangreicher als der klassische TCP/IP-Reset.
5. Starte Windows selbst neu. Wähle dieselbe Option und die erweiterte Reparatur erneut aus und öffne nur die Vorschau. TGF prüft die zuvor erfassten Geräte und eine aktive Route mit Gateway und DNS. Die Vorschau sendet dafür keine Internetanfrage. Prüfe benötigte Dienste und VPN-Verbindungen separat.
