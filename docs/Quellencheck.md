# Windows-Fundstücke für TGF Tuning Pack 5.0.2

Recherche vom 28. Dezember 2026. Diese Notizen erklären, welche Vorschläge im Programm gelandet sind und wie sich ihre Grenzen prüfen lassen. Den beobachteten Nutzen einer Einstellung und die technische Möglichkeit, sie zu ändern, bewertet das Pack getrennt.

## Nachprüfung vom 1. Januar 2027

- **Speicherkomprimierung** · Der [Praxistest von TweakTown](https://www.tweaktown.com/guides/11644/i-turned-off-memory-compression-on-my-pc-and-the-numbers-told-a-different-story/index.html) und die [Diskussion bei ElevenForum](https://www.elevenforum.com/t/enable-or-disable-memory-compression-in-windows-10-and-windows-11.3555/) zeigen, warum Messungen und der individuelle Ausgangszustand zählen. TGF nutzt die dokumentierten [MMAgent-Schalter](https://learn.microsoft.com/en-us/powershell/module/mmagent/enable-mmagent) und prüft das [Ergebnis](https://learn.microsoft.com/en-us/powershell/module/mmagent/get-mmagent). In der Windows-10-VM war die erste Rückmeldung teilweise veraltet.
- **Widgets** · Microsoft beschreibt [AllowNewsAndInterests](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-newsandinterests) als Geräterichtlinie. Ein [Praxisbericht zu Zugriffsfehlern](https://github.com/meetrevision/playbook/issues/243) passt zu unserem Test auf Windows 11 Pro 26100.9711. TGF prüft, ob der Ausgangszustand erhalten blieb. Die Zugriffsrechte des Registry-Schlüssels bleiben unangetastet.
- **App-Wiederherstellung** · Windows kann [nicht mehr referenzierte Pakete entfernen](https://learn.microsoft.com/en-gb/windows/msix/package/package-lifetime). Die App-Auswahl unterscheidet deshalb die Registrierung der exakten Version von einer Neuinstallation. Ein [vertrauenswürdiger Signaturtyp](https://learn.microsoft.com/en-us/uwp/api/windows.applicationmodel.packagesignaturekind) ersetzt die Prüfung von Paketkennung und Herausgeber nicht.
- **UEFI und Grafikkarte** · [GetFirmwareType](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-getfirmwaretype) liefert den aktuellen Bootmodus. Bei [Resizable BAR](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/resizable-bar-support) reicht der Name der Grafikkarte als Nachweis nicht aus.

## Wo anfangen?

| Ziel | Pfad im Programm | Was sich damit prüfen oder ändern lässt |
| --- | --- | --- |
| Ruhiger arbeiten | System & Netz → Desktop & Eingabe | Einzelne Zeiger-, Tastatur- und Animationseffekte mit Sicherung |
| Startmenü aufräumen | Tweak-Katalog → Windows-Fundstücke | Kürzlich hinzugefügte Apps, Website-Empfehlungen und häufig verwendete Apps |
| Explorer und Netzlaufwerke | Tweak-Katalog → Windows-Fundstücke | Löschbestätigung, Bibliotheken ohne Index, Suche nach verschobenen Zielen |
| Ruckler einordnen | Gaming-Center → Frame-Budget | VRR-Reserve berechnen, aktive Limiter und Reflex prüfen |
| Adapter prüfen | Netzwerklabor → Adapter / TCP → Adapter-Details | Schnittstellenindex ablesen und in das Feld „Anzahl / Schnittstellenindex“ eintragen. Treiberdaten, RSS und TCP-Vorlage einsehen |
| Schlechte Aufnahmen einordnen | Studio Doctor → OBS-Protokoll | Getrennte Hinweise für Rendering, Encoding und Übertragung |

## Welche Forumstipps halten einem Gegencheck stand?

### Startmenü und Taskleiste

[My Digital Life](https://forums.mydigitallife.net/threads/windows-11-tweaks-fixes-and-modifications-overview.83744/page-81) diskutiert unter anderem die Empfehlungen in Windows 11 LTSC. [Deskmodder](https://www.deskmodder.de/wiki/index.php?title=Windows_11_Startmen%C3%BC_und_die_Einstellungen) nennt mehrere Richtlinien für das neue Startmenü. Die verfügbaren Menüs hängen von Edition und freigeschalteten Funktionen ab.

Die [Microsoft-Dokumentation zu Start](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-start) unterscheidet den kompletten Bereich „Empfohlen“ von personalisierten Websites. Die neue Website-Option betrifft nur Letztere. TGF bietet sie ab Build 22631 an, damit ein älterer 22H2-Build ohne das benötigte kumulative Update ausgeschlossen bleibt. Der Wert 2 für „Häufig verwendete Apps“ erzwingt das Ausblenden der Liste. Für die freie Wahl in Windows die Richtlinie im Pack zurücknehmen.

Bei der Kategorieansicht und kleinen Taskleistenschaltflächen nennt Microsoft für die Richtlinien weiterhin eine Vorschau. Die lokalen Windows-Vorlagen können diese Einträge bereits enthalten. TGF öffnet daher die passende Einstellungsseite und gibt keinen Registry-Schreibzugriff frei. Existiert die Funktion dort nicht, bleibt sie auf diesem Build offen. Die alte Größenänderung über TaskbarSi ist laut [Deskmodder](https://www.deskmodder.de/blog/2022/12/29/windows-11-taskleiste-in-der-groesse-aendern-ist-noch-versteckt/) versionsabhängig.

### Was bei schnellen Monitoren zählt

Im [Blur-Busters-Forum zu Freesync und Framelimits](https://forums.blurbusters.com/viewtopic.php?t=12305) werden feste Abstände zur maximalen Bildrate diskutiert. Der [zweite Thread zu mehreren Limitern](https://forums.blurbusters.com/viewtopic.php?p=85293) beschreibt mögliche Wechselwirkungen ähnlich eingestellter Begrenzungen.

Der VRR-Rechner arbeitet nur bei bestätigtem VRR. Die einstellbare Reserve von zunächst 3 Prozent ist eine TGF-Faustregel. Sie unterscheidet sich von einem festen Abstand von drei Bildern pro Sekunde. Bei 144 Hz und ausreichend stabilen FPS ergeben 3 Prozent rechnerisch 139 FPS, bei 240 Hz 232 FPS. Liegt die angegebene stabile Bildrate tiefer, begrenzt sie den Vorschlag. Die Untergrenze des Monitors und die Genauigkeit des Limiters bleiben offen. TGF ändert keine Spiel- oder Treibergrenze.

Bei unterstützten Spielen lohnt sich der Blick auf [NVIDIA Reflex](https://www.nvidia.com/en-gb/geforce/news/reflex-low-latency-platform/). Ein Limiter im Spiel, ein Treiberlimit und RTSS können gleichzeitig aktiv sein. Die Prozessliste allein kann das nicht feststellen. Windows bietet für kompatible Spiele im Fenstermodus [eine Einstellung pro Anwendung](https://support.microsoft.com/en-au/windows/hardware/display-graphics/optimizations-for-windowed-games-in-windows-11).

### Audio und OBS

Ein [echtes OBS-Forenprotokoll](https://obsproject.com/forum/threads/new-obs-lag.184652/) enthält die Zahl übersprungener Bilder als Bruch aus betroffenen und gesamten Frames. Die neue Erkennung unterstützt beide Schreibweisen sowie Dezimalkommas. Fehlende Zeilen bleiben als fehlende Angaben sichtbar. Werte verschiedener Ausgänge oder Abschnitte werden nicht addiert.

- Bei **Rendering** zuerst die Grafikauslastung, die Anzahl aufwendiger Quellen und die verfügbare Renderzeit betrachten.
- Bei **Encoding** den Encoder, die Auflösung und die Ausgabe-FPS einordnen. Eine hohe GPU-Last kann auch bei separatem Hardware-Encoder relevant sein. Siehe [OBS zur Encoding-Leistung](https://obsproject.com/kb/encoding-performance-troubleshooting).
- Bei **Übertragung** die Bitrate, die Verbindung und den Streaming-Endpunkt prüfen. OBS zählt verworfene Ausgabeframes. Eine ICMP-Verlustquote lässt sich daraus nicht ableiten. Siehe [OBS zur Verbindung](https://obsproject.com/kb/stream-connection-troubleshooting) und [Diskussion der Zähler](https://obsproject.com/forum/threads/what-does-exact-meaning-of-dropped-frames-and-how-it-is-calculated.184013/).

### Netzwerk

[Microsoft zur Interruptmoderation](https://learn.microsoft.com/en-us/windows-hardware/drivers/network/interrupt-moderation) beschreibt, dass Netzwerkkarten Ereignisse bündeln können. Eine Abschaltung kann bei bestimmten Lasten die Reaktionszeit verkürzen und gleichzeitig die CPU stärker beschäftigen. Die [Hinweise zur Adapteroptimierung](https://learn.microsoft.com/en-us/windows-server/networking/technologies/network-subsystem/net-sub-performance-tuning-nics) beziehen sich teilweise auf Server und sind keine universellen Desktop-Vorgaben.

Der frühere Leistungswert in den Profi-Werkzeugen zeigt jetzt, wie viele von sieben Merkmalgruppen der Treiber meldet. Aktives Wake-on-LAN, EEE oder LSO beweist keinen Fehler. Die Internet-TCP-Vorlage kann von anderen aktiven Verbindungen abweichen. Die reguläre Adapterroutine lässt Interruptmoderation und Wake-on-LAN unberührt. Die erweiterte Routine lässt globale TCP-, Firewall- und Multimedia-Einstellungen in Ruhe. Änderungen an Schnittstellen können Verbindungen unterbrechen. Aggressive RSC- und QoS-Änderungen sind von der bisherigen Adaptersicherung nicht vollständig erfasst.

## Warum wurden weitere Kennungen gesperrt?

| Fund | Beurteilung | Entscheidung |
| --- | --- | --- |
| SystemResponsiveness auf 0 | Laut Microsoft werden Werte unter 10 auf 20 gesetzt. Damit entfällt die behauptete CPU-Freigabe. | Entsprechende Einzel- und Sammelaktionen gesperrt |
| GPU Priority oder SFIO Priority bei MMCSS | Beide Felder sind in Microsofts Beschreibung als ungenutzt ausgewiesen. Für die hohe Planungsklasse wird die Aufgabenpriorität zudem als 2 behandelt. | Betroffene Sammelaktionen bleiben für die Rücknahme identifizierbar |
| Plattformuhr, Plattformtick, dynamischer Tick und TSC-Synchronisierung | Microsoft bezeichnet die zugehörigen Startoptionen als Hilfen zur Fehlersuche. Die Schalter liefern keine garantierte Timerauflösung. | 21 historische Kennungen für diese Startoptionen gesperrt |
| UserPreferencesMask als festes Bytefeld | Ein pauschaler Ersatz verändert mehrere Optionen gleichzeitig. | Drei Sammelaktionen gesperrt. Die Einzeloptionen verwenden die Windows-API. |

Die maßgeblichen Referenzen sind [Microsoft zu MMCSS](https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service), [BCDEdit](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/bcdedit--set) und [SystemParametersInfoW](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow). Insgesamt betreffen die neuen Sperren 40 Kennungen. Diese Zahl schließt doppelte und kombinierte Aktionen ein.

## Die 13 neuen Benutzerrichtlinien

Die 13 Ziele wurden mit den lokalen Windows-Richtlinienvorlagen abgeglichen. Die Ausgabe unterstützt die zwölf mit Pro kompatiblen Ziele auf den passenden Builds. Die Desktop-Blickpunkt-Richtlinie ist Enterprise, Education und unterstützten IoT-Editionen vorbehalten. Für Windows Home bleiben diese Richtlinien gesperrt. Die 16 direkten Desktop-Optionen verwenden einen eigenen API-Weg.

| Kennung ab TGF-RES- | Zweck und möglicher Nachteil |
| --- | --- |
| START-WEB | Persönliche Website-Empfehlungen im Startmenü ausblenden. Entfernt personalisierte Website-Vorschläge im Bereich „Empfohlen“. Andere Empfehlungen bleiben möglich. TGF bietet den Schalter konservativ ab Windows 11 23H2 an. |
| START-NEW | Zuletzt hinzugefügte Apps im Startmenü ausblenden. Blendet die Liste neu installierter Apps aus. Über die Suche und die App-Liste bleiben die Programme erreichbar. |
| START-FREQUENT | Häufig verwendete Apps im Startmenü ausblenden. Blendet die Liste aus und sperrt den zugehörigen Schalter in den Einstellungen bis zur Rücknahme. Das betrifft die Anzeige der Liste. |
| EXPLORER-DELETE | Vor dem Löschen im Explorer nachfragen. Zeigt auch beim Verschieben in den Papierkorb eine Bestätigung. Das schützt vor versehentlichem Löschen im Explorer. Andere Dateimanager können eigene Regeln verwenden. |
| EXPLORER-LINKS | Lange Zielsuche bei defekten NTFS-Verknüpfungen vermeiden. Windows verzichtet bei einer defekten Verknüpfung auf die umfassende Suche auf dem Ziellaufwerk. Verschobene Ziele müssen dann unter Umständen von Hand neu verknüpft werden. |
| LIBRARY-NAS | Bibliotheken für nicht indizierte Netzwerkordner vereinfachen. Reduziert Anordnungsansichten und Suchfilter in Windows-Bibliotheken für umgeleitete oder nicht indizierte Ordner. Wirkt auf alle Bibliotheken. Der Suchdienst bleibt unverändert. |
| THUMB-CACHE | Vorschaubilder nicht zwischenspeichern. Schaltet die Zwischenspeicherung von Miniaturansichten über die Explorer-Richtlinie ab. Das kann Medienordner beim erneuten Öffnen verlangsamen. Bereits vorhandene Dateien werden nicht gelöscht. |
| DIALOG-HISTORY | Dateiverlauf in klassischen Dateidialogen ausblenden. Gilt nur für Programme mit dem alten Windows-Dateidialog im XP-Stil. Moderne Dialoge und eigene Verläufe der Programme bleiben unberührt. |
| ANIMATIONS | Animationen klassischer Steuerelemente abschalten. Reduziert Animationen in unterstützten Windows-Steuerelementen. Programme mit eigener Oberfläche können weiterhin animieren. Eine gesetzte Richtlinie kann einzelne Effektschalter überlagern. |
| DWM | Fensteranimationen beim Minimieren und Maximieren abschalten. Unterbindet vom Desktopfenster-Manager gesteuerte Übergänge beim Verkleinern, Vergrößern und Wiederherstellen von Fenstern. Kein Nachweis für mehr Spiele-FPS. |
| PINNING | Angeheftete Ziele in Sprunglisten fixieren. Verhindert sowohl das Anheften als auch das Lösen von Dateien und Ordnern in Sprunglisten. Vorhandene Ziele bleiben erhalten. Für Änderungen zuerst die Richtlinie zurücknehmen. |
| BALLOONS | Klassische Sprechblasen für ältere Programme bevorzugen. Verhindert bei älteren Desktopanwendungen die Umwandlung von Sprechblasen in moderne Benachrichtigungen. Das betrifft nur Programme, die diese alte Technik verwenden. |
| SPOTLIGHT | Windows-Blickpunkt als Desktop-Hintergrund ausblenden. Entfernt die Hintergrundoption „Windows-Blickpunkt“ in unterstützten Enterprise-, Education- und IoT-Editionen. Der Sperrbildschirm bleibt unberührt. |

Die Quelle steht beim jeweiligen Eintrag. Weitere Referenzen sind die Microsoft-Vorlagen für [Datei-Explorer](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer), [Explorer-Effekte](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-explorer), [Desktopfenster-Manager](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-dwm), [Sprunglisten](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-taskbar) und [Blickpunkt](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowspotlightcollection).

### Rücknahme und Grenzen

**Richtlinien** werden im Tweak-Katalog über „Rücknahme“ aus dem gesicherten Ursprungszustand zurückgesetzt. Auf verwalteten Rechnern können zentrale Richtlinien die Auswahl später erneut übersteuern. Die Ansicht zeigt die im Profil gespeicherten Werte. Eine erneute Anmeldung kann nötig sein.

**Desktop & Eingabe** verwendet pro Option eine Sicherung unter %LOCALAPPDATA%\TGF5\desktop-options. Zuerst eine Funktion auswählen, den gelesenen Zustand prüfen und bei Bedarf einzeln bestätigen. „Ursprung wiederherstellen“ steht im gleichen Fenster. Auswahl- und Überblendeffekte hängen von den übergeordneten Animationseinstellungen, der App und dem Windows-Design ab. Das Rücklesen kontrolliert den Windows-Wert. Bei einem Ja/Nein-Wert ist nicht erkennbar, wer ihn zwischenzeitlich auf denselben Zustand gesetzt hat.

Die Recherche nutzt öffentlich verfügbare Diskussionen als Hinweise. Anmeldepflichtige oder blockierte Inhalte wurden nicht als Belege verwendet. Die Änderungen wurden mit simulierten Zuständen und Oberflächentests geprüft. Es gab in dieser Ausbaurunde keine Spielstarts, Leistungstests, Live-Umschaltungen oder neuen Messungen der PC-Leistung.
