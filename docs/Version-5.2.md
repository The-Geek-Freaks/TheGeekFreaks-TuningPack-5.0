# TGF Tuning Pack 5.2

## Welche Änderungen passen zu meinem Rechner?

**Neu in 5.2** sammelt 44 neue Einstellungen. Du kannst im Startfenster nach den Kennungen unten suchen. Die Spalte **Status** bezieht sich bei Registry-Einstellungen auf den gelesenen Wert. Windows, Gruppenrichtlinien oder ein Neustart können darüber entscheiden, wann die Änderung sichtbar wird. Die Rücknahme stellt den gesicherten Wert wieder her. Eine Änderung der Anzeige oder des Dateiverhaltens ist keine Zusage höherer FPS.

- **Studio & Monitore** trennt virtuelle Arbeitsflächen und Taskleisten. Wer mehrere Monitore nutzt, sollte die Fensterverteilung vor einer Live-Produktion prüfen.
- **Streaming & Präsentation** reduziert sichtbare Dateiverläufe, Abzeichen und Hinweistöne. Geöffnete Fenster und sensible Bildschirminhalte vor dem Teilen separat kontrollieren.
- **Dateien & Medien** richtet die Explorer-Ansicht für Kopierarbeiten und Medienkarten ein.
- **Präzise Eingabe** vergrößert die Schwelle für versehentliches Ziehen. Anwendungen mit eigener Eingabeverarbeitung können andere Werte nutzen.

### Windows-Quellen

Die 23 neuen Richtlinien wurden mit den ADMX-Vorlagen einer Windows-11-Installation abgeglichen. Der Katalog setzt konservative Grenzen für Build und Edition. Bei einem verwalteten Gerät kann eine Richtlinie später erneut angewendet werden. Vorlagen und Verhalten beschreibt Microsoft für [Explorer](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer), [Desktop](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-desktop), [Taskleiste](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-taskbar), [Benachrichtigungen](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-wpn) und [Zwischenablage sowie Cloud-Inhalte](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience).

Die übrigen 21 Optionen sind Einstellungen des Benutzerkontos. Ihre Registry-Abbildung kann sich je nach Windows-Version ändern. Der Systemcheck öffnet passende [Windows-Einstellungsseiten](https://learn.microsoft.com/en-us/windows/apps/develop/launch/launch-settings-app). Bei Spielen im Fenstermodus sind die [Grafikeinstellungen je Spiel](https://support.microsoft.com/en-us/windows/hardware/display-graphics/optimizations-for-windowed-games-in-windows-11) sinnvoller als eine pauschale Änderung für jedes Spiel.

## Wie liest man die Messwerte?

**Systembenchmark.** Ein einzelner Durchlauf dient zur Orientierung. Für einen Vergleich sind drei oder fünf Durchläufe und derselbe Aufwärmmodus sinnvoll. Ein optionaler Aufwärmlauf zählt nicht für die Wertung. Auf identische Hintergrundprogramme, Stromversorgung, Temperatur und Spielsituation achten. Im Idealfall eine Änderung einzeln prüfen und nach dem Zurücksetzen eine zusätzliche Kontrollmessung durchführen.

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
- p95 und p99 bezeichnen Framezeiten in Millisekunden nach der Nächstrangmethode. Sie sind von den 1%-Low-FPS zu unterscheiden. [CapFrameX erläutert verschiedene Verfahren](https://www.capframex.com/blog/post/Explanation%2520of%2520different%2520performance%2520metrics).
- Die Zähler für mehr als 33,3 und 50 ms erfassen lange Einzelbilder. Der Import wurde unter anderem mit einer [öffentlichen CapFrameX-Testdatei](https://github.com/CXWorld/CapFrameX/blob/master/source/CapFrameX.Test/TestRecordFiles/CapFrameXFileWithHeader.csv) geprüft.

**Netzwerk.** Das Programm sendet nur nach deinem Start ICMP-Anfragen an ein Ziel. Ein Test zum Router beantwortet eine andere Frage als ein Test zu einem Internetdienst. Die Standardroute ist ein Hinweis. Ein VPN, abweichende Routen und blockiertes ICMP können die Auswertung verändern. Es wird kein paralleler Durchsatztest gestartet.

**Geräte.** Die Anzeige trennt [Code 22 für deaktivierte Geräte](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/cm-prob-disabled) von [Code 10 für einen fehlgeschlagenen Gerätestart](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/cm-prob-failed-start). Keine Geräte werden automatisch aktiviert oder deaktiviert.

## Die 44 neuen Einträge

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
| TGF-52-SCREENTEXT | Fenster auf Zusatzmonitoren nicht gruppieren | Konto, ab Build 22631 | Benutzereinstellung |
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
