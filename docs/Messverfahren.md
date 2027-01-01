# TGF Tuning Pack 5.0 · Messverfahren und Einstellungen

## Welche Änderungen passen zu meinem Rechner?

**Desktop & Eingabe** enthält 65 Einstellungen. Im Tweak-Katalog nach den Kennungen unten suchen. Die Spalte **Status** bezieht sich bei Registry-Einstellungen auf den gelesenen Wert. Windows, Gruppenrichtlinien oder ein Neustart können darüber entscheiden, wann die Änderung sichtbar wird. Die Rücknahme stellt den gesicherten Wert wieder her. Eine Änderung der Anzeige oder des Dateiverhaltens ist keine Zusage höherer FPS.

- **Studio & Monitore** trennt virtuelle Arbeitsflächen und Taskleisten. Wer mehrere Monitore nutzt, sollte die Fensterverteilung vor einer Live-Produktion prüfen.
- **Streaming & Präsentation** reduziert sichtbare Dateiverläufe, Abzeichen und Hinweistöne. Geöffnete Fenster und sensible Bildschirminhalte vor dem Teilen separat kontrollieren.
- **Dateien & Medien** richtet die Explorer-Ansicht für Kopierarbeiten und Medienkarten ein.
- **Präzise Eingabe** vergrößert die Schwelle für versehentliches Ziehen. Anwendungen mit eigener Eingabeverarbeitung können andere Werte nutzen.

### Windows-Quellen

Die 23 Richtlinien wurden mit den ADMX-Vorlagen einer Windows-11-Installation abgeglichen. Der Katalog setzt konservative Grenzen für Build und Edition. Bei einem verwalteten Gerät kann eine Richtlinie später erneut angewendet werden. Vorlagen und Verhalten beschreibt Microsoft für [Explorer](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer), [Desktop](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-desktop), [Taskleiste](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-taskbar), [Benachrichtigungen](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-wpn) und [Zwischenablage sowie Cloud-Inhalte](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience).

Weitere 21 Optionen sind Einstellungen des Benutzerkontos. Ihre Registry-Abbildung kann sich je nach Windows-Version ändern. Der Systemcheck öffnet passende [Windows-Einstellungsseiten](https://learn.microsoft.com/en-us/windows/apps/develop/launch/launch-settings-app). Bei Spielen im Fenstermodus sind die [Grafikeinstellungen je Spiel](https://support.microsoft.com/en-us/windows/hardware/display-graphics/optimizations-for-windowed-games-in-windows-11) sinnvoller als eine pauschale Änderung für jedes Spiel.

## Wie liest man die Messwerte?

**Systembenchmark.** Ein einzelner Durchlauf dient zur Orientierung. Für einen Vergleich sind drei oder fünf Durchläufe und derselbe Aufwärmmodus sinnvoll. Ein optionaler Aufwärmlauf zählt nicht für die Wertung. Auf identische Hintergrundprogramme, Stromversorgung, Temperatur und Spielsituation achten. Im Idealfall eine Änderung einzeln prüfen und nach dem Zurücksetzen eine zusätzliche Kontrollmessung durchführen.

**Ohne GPU messen.** Wenn auf beiden Seiten nur die GPU fehlt und alle Stichproben der übrigen vier Komponenten gültig sind, kann die Windows-Oberfläche die Einzelwerte lokal vergleichen. Weder GPU-Punkte noch Gesamtsumme werden ergänzt. Ein unvollständiges Systemergebnis bleibt von der Gesamtwertung ausgeschlossen.

**Profilzustand lokal prüfen.** Die Option vergleicht vor und nach der Messreihe eindeutig lesbare Registry-Ziele aus dem TGF-Journal. Nur unveränderte Treffer werden übernommen. Als passend erscheinen Vorlagen, deren vollständige ID-Liste abgedeckt ist. Bei unbekanntem Zustand entfällt die Zuordnung. Dienste, manuelle Schritte und Änderungen anderer Programme sind dadurch nicht vollständig erfasst. Der normale Messdatenexport lässt diese Liste weg.

| Bereich | Messung | Grenzen |
| --- | --- | --- |
| CPU | Primzahl- und Matrixarbeit, ein Thread und konfigurierbare Parallelität | PowerShell und die Verteilung der Threads beeinflussen das Ergebnis |
| GPU | Direct3D-11-Rechenaufgabe mit geprüftem Rücklesen, Median aus sieben GPU-Zeitstempelmessungen nach Aufwärmen | Kein Spiele-FPS-Test. Zwei identische Karten lassen sich anhand des Modellnamens allein nicht unterscheiden. |
| Datenträger | Gepufferte sequenzielle und zufällige Zugriffe im temporären Verzeichnis | Windows-Cache und die Wahl des Laufwerks beeinflussen die Werte |
| RAM | Sieben Serien mit jeweils acht Kopien von 32 MiB zwischen zwei ausgerichteten Puffern, Median | Der Wert misst das Kopieren im laufenden System einschließlich Cache und Laufzeitumgebung |
| Aufwachzeit | 300 Warteintervalle mit angeforderter Dauer von 1 ms, p50, p95 und p99 | Scheduling und PowerShell sind enthalten. Für die Treiberanalyse siehe [Microsoft CPU Analysis](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/cpu-analysis). |

TGF bildet je Bereich den Index `1000 × Rohwert / (Rohwert + Referenz)`. Die festen Skalierungswerte sind 10.000 für CPU, 500 für GPU, 2.000 für Datenträger, 12.000 für RAM und 500 für Aufwachzeit. Sie definieren die Skala des Programms. Der Gesamtwert ist die Summe der fünf Teilmediane. Eine Änderung um 5 % bei den Punkten bedeutet keine allgemeine Leistungssteigerung um 5 %.

**Streuung.** Eine größere Spannweite der Einzelmessungen als der beobachtete Unterschied ist ein Anlass, die Messbedingungen zu prüfen. Auch voneinander getrennte Wertebereiche bei drei Läufen sind kein statistischer Beweis. Der Vergleich prüft Version, Hardware, Testlaufwerk, Parallelität und Wiederholungen und weist auf Änderungen des GPU-Treibers oder Energieplans hin.

**Spielanalyse.** Die CSV-Auswertung unterscheidet CPU-, Present- und Display-Intervalle nach der [PresentMon-Dokumentation](https://github.com/GameTechDev/PresentMon/blob/main/README-CaptureApplication.md). Bei mehreren Prozessen und Swapchains eine einzelne Reihe wählen. Die erkannte Spalte steht neben der gewählten Reihe. A und B haben eine eigene Zeitachse. Der Verlauf zeigt Maxima aus bis zu 90 gleich langen Zeitabschnitten. Ausgelassene Intervalle werden mitgezählt. Eine Datei darf maximal 32 MiB und 500.000 Datenzeilen enthalten.

- Durchschnittliche FPS entsprechen 1.000 geteilt durch die mittlere Framezeit in Millisekunden.
- Bei 1%-Low nimmt TGF den Mittelwert der langsamsten aufgerundeten 1 % aller gültigen Frames und teilt 1.000 durch diesen Wert.
- Für 0,1 % Low gilt dieselbe Rechnung mit dem langsamsten aufgerundeten Tausendstel. Bei bis zu 1.000 Frames bestimmt das langsamste Einzelbild den Wert.
- Eine Spitze besteht aus unmittelbar aufeinanderfolgenden Frames, die jeweils länger als 33,3 ms und länger als das Doppelte des Medians dauern. Ab fünf Spitzen nennt TGF den mittleren Abstand der Anfänge, wenn alle Abstände innerhalb von ±15 % des Mittels liegen und keine Messwerte fehlen. Das ist ein Hinweis auf ein zeitliches Muster. Die Ursache bleibt offen.
- p95, p99 und p99,9 bezeichnen Framezeiten in Millisekunden nach der Nächstrangmethode. Sie sind von den 1%-Low-FPS zu unterscheiden. [CapFrameX erläutert verschiedene Verfahren](https://www.capframex.com/blog/post/Explanation%2520of%2520different%2520performance%2520metrics).
- Die Zähler für mehr als 33,3 und 50 ms erfassen lange Einzelbilder. Der Import wurde unter anderem mit einer [öffentlichen CapFrameX-Testdatei](https://github.com/CXWorld/CapFrameX/blob/master/source/CapFrameX.Test/TestRecordFiles/CapFrameXFileWithHeader.csv) geprüft.

**Netzwerk.** Das Programm sendet nur nach deinem Start ICMP-Anfragen an ein Ziel. Ein Test zum Router beantwortet eine andere Frage als ein Test zu einem Internetdienst. Die Standardroute ist ein Hinweis. Ein VPN, abweichende Routen und blockiertes ICMP können die Auswertung verändern. Es wird kein paralleler Durchsatztest gestartet.

**Geräte.** Die Anzeige trennt [Code 22 für deaktivierte Geräte](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/cm-prob-disabled) von [Code 10 für einen fehlgeschlagenen Gerätestart](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/cm-prob-failed-start). Keine Geräte werden automatisch aktiviert oder deaktiviert.

## Spielberichte ohne Lasttest

Ein Ziel von 60 FPS lässt 16,67 ms pro Bild zu, 120 FPS lassen 8,33 ms zu. Die Auswertung zählt Frames mit einer Zeit oberhalb von 1.000 geteilt durch die Ziel-FPS. Sie gibt die längste Serie nach Anzahl und das Maximum nach Dauer separat aus. Beide Maxima können aus unterschiedlichen Serien stammen.

Für Cyberpunk 2077 wird die Spalte „Frame time (ms)“ aus der Datei frames.csv verwendet. Die separaten Frame-Generation-Spalten bleiben unberücksichtigt. Das Spiel liefert den FPS-Durchschnitt in summary.json, während die gerundeten Intervalle in frames.csv einen geringfügig anderen Durchschnitt ergeben können. Der [Hersteller nennt das Verzeichnis der Benchmarkberichte](https://support.cdprojektred.com/en/cyberpunk/pc/sp-technical/issue/1775/performance-issues-3).

Der dreiteilige Dateivergleich prüft die zeitliche Reihenfolge und die gemeldeten Einstellungen. Zeitabweichungen über fünf Prozent oder Laufzeiten unter 20 Sekunden verhindern die Auswertung. Im Vergleich zählt B gegen das Mittel aus A und A2. Fehlt ein eindeutiger Grafikwechsel oder weichen die FPS der beiden Kontrollen um mehr als fünf Prozent voneinander ab, bleibt das Ergebnis offen. Gleiches gilt je Kennzahl, wenn die Differenz höchstens der Kontrollabweichung entspricht oder weniger als ein Prozent beträgt. Beim Anteil über dem Framebudget gilt ein Prozentpunkt. Unter 10.000 Frames bleibt das 0,1-%-Low-Signal offen. Diese TGF-Regeln sind Orientierungshilfen. CPU-Zuordnung, fremde Prozesse, Kühlung und Cachezustand werden durch Spieldateien allein nicht belegt.

## Zusätzliche Messungen

**Wirksamkeitstest.** Wähle eine der sechs CPU-Vorlagen oder eigene Werte für die gewählte Stromquelle. TGF liest Prozessorgrenzen, [Boost](https://learn.microsoft.com/windows-hardware/customize/power-settings/options-for-perf-state-engine-perfboostmode), [Kernminimum](https://learn.microsoft.com/windows-hardware/customize/power-settings/options-for-core-parking-cpmincores) und [Energiesparpräferenz](https://learn.microsoft.com/windows-hardware/customize/power-settings/options-for-perf-state-engine-perfenergypreference). Auf jeder Seite der Änderung und in der Testphase selbst werden drei, fünf oder sieben CPU-Läufe ausgewertet. Das Aufwärmen pro Phase zählt nicht mit. Die Einzelwerttests im Netzbetrieb nutzen weiterhin je drei Messungen.

**Messreihen vergleichen** öffnet bis zu 24 lokale JSON-Berichte mit je höchstens 64 KiB. Wähle im Wirksamkeitstest zuerst **Messdaten speichern**. In der Vergleichsansicht wechselst du zwischen Gesamtwert, einem Thread und mehreren Threads. Die markierte Zeile zeigt die Einzelwerte aller drei Phasen. Ältere Einzelwertberichte enthalten nur den Gesamtwert. Das Programm berechnet Mediane und Prozentwerte aus den Stichproben neu. Die Datei enthält keinen Nachweis für die Identität des Geräts oder die tatsächliche Rücknahme. Stelle deshalb nur Messungen vom selben PC bei gleicher Stromquelle und vergleichbarer Auslastung gegenüber.

Für den Vergleich dient das Mittel der beiden Mediane aus Ausgangszustand A und Kontrolllauf A2 als Referenz. TGF zeigt die prozentuale Differenz des B-Medians, die absolute Differenz zwischen A und A2 relativ zur Referenz und die höchste relative Spannweite je Phase. Die Einordnung bleibt offen bei mehr als 5 % Kontrolldrift, mehr als 10 % Streuung, weniger als 2 % Abstand oder überlappenden Bereichen. Die Grenzen sind Orientierungshilfen. CPU-Punkte ergeben keine Messung von Bildrate, Stromverbrauch oder Geräuschpegel.

Nach einem Abbruch hat die Rücknahme Vorrang. Bei einem fremden Eingriff lässt TGF die betroffenen Werte in Ruhe und behält die Sicherung. Stelle bei einem zwischenzeitlichen Planwechsel zunächst den ursprünglichen Plan ein.

**3D-Rendering.** Der gesonderte Direct3D-11-Test rendert eine animierte Szene mit 1.920 × 1.080 Pixeln. Sieben GPU-Zeitmessungen umfassen je 16 Bilder. Die Vorschau stammt aus der gerenderten Szene. Die errechnete Bildrate gilt ausschließlich für diesen Arbeitsumfang. Für echte Spielewerte eine Aufzeichnung importieren.

**Praxistests.** Deflate prüft die dekomprimierten Daten. Der RAM-Test vergleicht drei Blockgrößen. Gepufferte und direkte 4-KiB-Zugriffe mit angeforderter Warteschlangentiefe 1 oder 32 getrennt vergleichen. Die FFmpeg-Tests messen die Verarbeitung synthetischer 4K- oder 8K-Bilder einschließlich Startaufwand. Die Ausgabe wird verworfen. Der Aufnahmebedarf ist eine Rechnung anhand der Bitrate. Für die Eignung des Ziellaufwerks die Schreibgeschwindigkeit separat prüfen.

**Startzeiten.** Windows-Ereignis 100 liefert Startdauer, Hauptstartpfad und gegebenenfalls Explorer-Initialisierung. Ereignis 101 meldet Verzögerungen einzelner Programme. Der App-Test startet die bestätigte Anwendung und misst bis `WaitForInputIdle`. Das Programm bleibt geöffnet. Bei Anwendungen ohne eigene Fenster oder mit bestehender Instanz ist diese Messung nur eingeschränkt nutzbar.

**DNS-Benchmark.** Das Programm prüft bis zu zwei konfigurierte IPv4-Resolver des verbundenen physischen Adapters mit IPv4-Standardroute und die beiden IPv4-Adressen von neun DNS-Anbietern. Identische Ziele zählen einmal. Die Einzelabfragen gehen unverschlüsselt über UDP/53 an diese Adressen. Jeder Server erhält dieselben fünf Namen in der gleichen Folge. Die Startposition der Server rotiert pro Runde. Das Zeitlimit beträgt 800 ms je Empfang. Die Auswahl zwischen A und AAAA ändert den angeforderten Adresstyp. Die Übertragung läuft in beiden Fällen über IPv4.

- Gemessen wird vom Versand bis zum Empfang der DNS-Antwort. Die Auswertung prüft die Transaktionskennung, den Abfragenamen, die Klasse, den Typ und passende Adressdaten. Siehe [RFC 1035](https://www.rfc-editor.org/rfc/rfc1035.html) und [RFC 3596](https://www.rfc-editor.org/rfc/rfc3596.html).
- Die Tabelle zeigt Treffer mit Adresse, Median, p95 und Zeitüberschreitungen. Die erste Runde umfasst fünf verschiedene Namen. Weitere Runden wiederholen diese Namen. Der Cachezustand am Server ist unbekannt. Für die Rangfolge müssen alle Anfragen einen brauchbaren Treffer liefern. Leere Antworten zählen getrennt von Zeitüberschreitungen. Siehe [RFC 2308](https://www.rfc-editor.org/rfc/rfc2308.html).
- Bei mindestens fünf vollständigen Reihen, deren Mediane alle unter 2 ms und weniger als 1 ms auseinanderliegen, weist TGF auf mögliche gemeinsame Caches oder DNS-Umleitungen hin. Diese Faustregel belegt keine Umleitung. Bei einem Wechsel von Adapter oder DNS-Konfiguration zwischen Anfang und Ende entfällt die Rangfolge.
- Die Windows-Kontrolle löst dieselben fünf Namen separat über den Systemresolver auf. Dabei können andere DNS-Regeln, Transportwege oder zwischengespeicherte Einträge greifen. Der Test verändert weder DNS-Einstellungen noch den gewählten Anbieter. Ein funktionierender AAAA-Eintrag beweist keine nutzbare IPv6-Verbindung.
- Das Netzwerklabor misst unter **DNS-Zeiten** die Systemauflösung eines selbst gewählten Namens. Der klassische **DNS-Kurztest** in den Profi-Werkzeugen bleibt ein separates Verfahren.

**Praxistests für Speicher.** Direkte QD1- und QD32-Tests verwenden je 64 Aufwärmzugriffe und vier gewertete Durchgänge mit je 128 Lese- und 128 Schreibzugriffen à 4 KiB. Der Test öffnet die Handles vorher und misst die Dauer der vier Durchgänge. Minimum und Maximum beziehen sich auf die IOPS der Einzeldurchgänge. Der separate Aufnahmetest stoppt regulär nach fünf Sekunden oder 128 MiB. Bei langsamen Laufwerken kann ein bereits laufender Schreibvorgang länger dauern.

**Hardware Doctor.** Für jedes Laufwerk fragt das Programm Windows nach verfügbaren Zuverlässigkeitszählern. Dazu gehören Verschleiß, Temperatur, Betriebsstunden und Fehler. Bei fehlendem Zugriff den Hardware Doctor über das Kontextmenü mit Administratorrechten starten. Wenn Windows keine Zähler liefert, bleibt der Zustand unbekannt.

**Netzwerklabor.** Die zweite Latenzmessung setzt bereits bestehende Last voraus. iperf3 benötigt eine lokal verfügbare EXE und eine eigene Gegenstelle. DNS-Wiederholungen können aus dem Cache stammen. Der IPv4-Test meldet die größte im Testbereich bestätigte Paketgröße mit gesetztem DF-Bit. Die Adaptererkennung für virtuelle Geräte und VPN ist eine Heuristik. Die Adapter-Sicherung stellt DNS und MTU wieder her. IP-Adressen und Routen bleiben erhalten.

**Studio.** Für DPC/ISR bei Bedarf eine Windows-Performance-Recorder-Aufzeichnung explizit starten, als ETL speichern und in Windows Performance Analyzer die Tabelle mit Modul und Dauer als CSV exportieren. ETL-Dateien können sensible Systemdaten enthalten. Der CSV-Import normalisiert die angegebene Zeiteinheit auf Mikrosekunden. Für Loopback einen kurzen Referenzimpuls und dessen Aufnahme als PCM-WAV mit 16 Bit, mono und gleicher Abtastrate laden. Die Korrelation umfasst die gesamte Signalkette.

**Hardware und Eingabe.** Die Anzeige nutzt verfügbare [Windows-Anzeigewege](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/ns-wingdi-displayconfig_path_info). Nicht verlässlich erkennbare Funktionen wie VRR oder Resizable BAR im Treiber bzw. in der Firmware prüfen. Die Raw-Input-Messung misst Windows-Ereignisabstände. Die physische USB-Abfragerate und die Verzögerung bis zum Bild lassen sich daraus nicht direkt ableiten.

**Community-Vergleich.** Nur Dateien mit vergleichbarem Verfahren, Hardwareklasse, Windows-Build und Messkonfiguration gemeinsam betrachten. Ähnliche Geräte können unterschiedliche Kühlung und Leistungsgrenzen haben. Freiwillig geteilte Ergebnisse belegen keine Ursache.

## Desktop & Eingabe

Die sieben Optionen für Fenster, Anmeldung und Taskleiste sind mit dem Suchbegriff `TGF-PLUS-` erreichbar.

- `TGF-PLUS-LASTCLICK` · Letztes Fenster per Taskleistensymbol öffnen
- `TGF-PLUS-PREVIEW` · Taskleisten-Vorschau nach 500 ms anzeigen
- `TGF-PLUS-SNAP` · Fenster nicht automatisch am Bildschirmrand andocken
- `TGF-PLUS-NEIGHBOR` · Nachbarfenster nicht automatisch mitvergrößern
- `TGF-PLUS-SNAPBAR` · Andockleiste am oberen Rand ausblenden
- `TGF-PLUS-RESTORE` · Fensterpositionen pro Monitor merken
- `TGF-PLUS-RESTART` · Apps bei der Anmeldung nicht erneut öffnen

### 14 weitere Optionen für Explorer, Desktop und Taskleiste

Zwölf Richtlinien berücksichtigen Build und Edition. Die fünf Optionen für die klassische Taskleiste sind auf Windows 10 begrenzt. Die letzten beiden Einträge sind für Windows 11 einschließlich Home vorgesehen. Die verfügbaren Richtlinien beschreibt Microsoft für [Taskleiste](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-taskbar) und [Systemsteuerung](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-controlpanel).

- `TGF-PLUS-CLASSIC` · Systemsteuerung in Symbolansicht öffnen
- `TGF-PLUS-RUNAS` · Im Startmenü als anderer Benutzer ausführen
- `TGF-PLUS-PROMOTION` · Neue Symbole nicht automatisch auf der Taskleiste hervorheben
- `TGF-PLUS-BALLOONS` · Sprechblasen mit Funktionshinweisen ausblenden
- `TGF-PLUS-DATEFORMAT` · Vollständiges Datum und Uhrzeit bevorzugen
- `TGF-PLUS-CALENDAR` · Kalenderoptionen der Taskleiste freigeben
- `TGF-PLUS-RUNICON` · Benachrichtigungssymbol dauerhaft anzeigen
- `TGF-PLUS-LOCKBAR` · Klassische Taskleiste sperren
- `TGF-PLUS-NOREDOCK` · Verschieben der klassischen Taskleiste verhindern
- `TGF-PLUS-NORESIZE` · Größenänderung der klassischen Taskleiste sperren
- `TGF-PLUS-TOOLBARS` · Symbolleisten auf klassischer Taskleiste fixieren
- `TGF-PLUS-NOMULTI` · Klassische Taskleiste nur auf Hauptbildschirm
- `TGF-PLUS-DRIVEFIRST` · Laufwerksbuchstaben vor Namen anzeigen
- `TGF-PLUS-BUILDSTAMP` · Windows-Build auf dem Desktop anzeigen

### Weitere 44 Einstellungen

| ID | Funktion | Geltungsbereich | Quelle im System |
| --- | --- | --- | --- |
| TGF-52-TYPES | Dateityp auf Miniaturansichten anzeigen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-PREVIEW | Dateivorschau im Vorschaubereich abschalten | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-DRIVES | Leere Laufwerke sichtbar lassen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-MERGE | Ordnerkonflikte beim Kopieren anzeigen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-COMPRESS | Komprimierte und verschlüsselte Dateien farbig markieren | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-TIP | Infotipps für Dateien und Ordner ausblenden | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-FOLDERSIZE | Ordnergrößen aus Infotipps entfernen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-REOPEN | Explorer-Fenster nach Anmeldung wieder öffnen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-CLOUD | Cloud-Dateien auf der Explorer-Startseite ausblenden | Konto, ab Build 22621 | Benutzereinstellung |
| TGF-52-BADGES | App-Abzeichen auf der Taskleiste ausblenden | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-CORNER | Desktop-Schaltfläche am rechten Rand abschalten | Konto, ab Build 22000 | Benutzereinstellung |
| TGF-52-SCREENS | Taskleiste auf allen Bildschirmen anzeigen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-SCREENAPPS | Fensterschaltflächen nach Bildschirm trennen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-SCREENTEXT | Fenster auf Zusatzmonitoren nicht gruppieren | Konto, Windows 10 oder Windows 11 ab Build 22631 | Benutzereinstellung |
| TGF-52-VTASK | Taskleiste auf aktuellen virtuellen Desktop begrenzen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-VALT | Alt+Tab auf aktuellen virtuellen Desktop begrenzen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-SCROLL | Horizontal drei Zeichen pro Schritt scrollen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-SNAP | Mauszeiger in Dialogen am Ort lassen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-LEFT | Rechte Maustaste als primäre Taste verwenden | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-DRAGX | Horizontale Ziehschwelle auf 8 Pixel setzen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-DRAGY | Vertikale Ziehschwelle auf 8 Pixel setzen | Konto, ab Build 17763 | Benutzereinstellung |
| TGF-52-SHAKE | Fensterschütteln zum Minimieren abschalten | Konto, Pro/Enterprise/Education, ab Build 19044 | Desktop.admx |
| TGF-52-NASSHORT | Netzwerkziele aus Sprunglisten ausschließen | Konto, Pro/Enterprise/Education, ab Build 19044 | Taskbar.admx |
| TGF-52-NASICON | Auf Netzwerkordnern nur Dateisymbole zeigen | Konto, Pro/Enterprise/Education, ab Build 19044 | Thumbnails.admx |
| TGF-52-LOCK | App-Hinweise auf dem Sperrbildschirm ausblenden | Konto, Pro/Enterprise/Education, ab Build 19044 | WPN.admx |
| TGF-52-MIRROR | Spiegelung von Benachrichtigungen ausschalten | Konto, Pro/Enterprise/Education, ab Build 19044 | WPN.admx |
| TGF-52-PREVSNIP | Textauszüge in der Inhaltsansicht ausblenden | Konto, Pro/Enterprise/Education, ab Build 19044 | WindowsExplorer.admx |
| TGF-52-FILENAME | Dateinamen streng alphabetisch sortieren | Konto, Pro/Enterprise/Education, ab Build 19044 | WindowsExplorer.admx |
| TGF-52-STORE | Store-Vorschlag in Öffnen mit ausblenden | Konto, Pro/Enterprise/Education, ab Build 19044 | ICM.admx |
| TGF-52-CAMERA | Automatische Wiedergabe für Kameras abschalten | Konto, Pro/Enterprise/Education, ab Build 19044 | AutoPlay.admx |
| TGF-52-APPALERT | Hinweis auf neu installierte Dateihandler abschalten | PC, Pro/Enterprise/Education, ab Build 19044 | WindowsExplorer.admx |
| TGF-52-FEEDBACK | Windows-Feedbackanfragen unterbinden | PC, Pro/Enterprise/Education, ab Build 19044 | FeedbackNotifications.admx |
| TGF-52-CLIPSYNC | Zwischenablage nur lokal verwenden | PC, Pro/Enterprise/Education, ab Build 17763 | OSPolicy.admx |
| TGF-52-CLIPHIST | Verlauf der Zwischenablage per Richtlinie abschalten | PC, Pro/Enterprise/Education, ab Build 17763 | OSPolicy.admx |
| TGF-52-NEWSTORE | Store-Anheftung an der Taskleiste unterbinden | Konto, Pro/Enterprise/Education, ab Build 19044 | Taskbar.admx |
| TGF-52-VIEW | Taskansicht-Schaltfläche per Richtlinie ausblenden | Konto, Pro/Enterprise/Education, ab Build 22000 | Taskbar.admx |
| TGF-52-SOFT | Windows-Tipps per Richtlinie abschalten | PC, Enterprise/Education, ab Build 19044 | CloudContent.admx |
| TGF-52-TAILOR | Personalisierung mit Diagnosedaten begrenzen | Konto, Enterprise/Education, ab Build 19044 | CloudContent.admx |
| TGF-52-THIRD | Drittanbieter-Vorschläge im Spotlight ausblenden | Konto, Enterprise/Education, ab Build 19044 | CloudContent.admx |
| TGF-52-SPOTINFO | Spotlight im Info-Center abschalten | Konto, Enterprise/Education, ab Build 19044 | CloudContent.admx |
| TGF-52-SPOTCFG | Spotlight in Einstellungen abschalten | Konto, Enterprise/Education, ab Build 19044 | CloudContent.admx |
| TGF-52-WELCOME | Begrüßungsseite nach Updates ausblenden | Konto, Enterprise/Education, ab Build 19044 | CloudContent.admx |
| TGF-52-CLOUDCFG | Cloudoptimierte Inhalte abschalten | PC, Enterprise/Education, ab Build 22000 | CloudContent.admx |
| TGF-52-ACCOUNT | Kontobezogene Cloud-Inhalte ausblenden | PC, Enterprise/Education, ab Build 22000 | CloudContent.admx |
