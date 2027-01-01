# TGF Tuning Pack 5.0.2 und WinUtil 26.12.13

## Was lässt sich aus einem Export weiterverwenden?

**Windows-Abläufe** liest die bekannten Auswahlschlüssel. Der Test [ActionWorkflow.Tests.ps1](../tests/ActionWorkflow.Tests.ps1) prüft 136 einzeln übernommene Kennungen und die Zuordnung aller 241 Programmschlüssel aus dem gezeigten Stand. 16 Einträge gelangen direkt in den Setup-Plan. Die übrigen 120 werden zu eigenständig prüfbaren TGF-Aktionen. Das umfasst auch Diagnose- und Verwaltungsansichten. Eine importierte Auswahl gibt keinen Befehl frei.

1. Wähle **Windows-Setup → Windows-Abläufe** und öffne das JSON oder eine Vorlage.
2. Prüfe den Setup-Plan und die verbleibenden Aktionen. TGF zeigt Ziel, Risiko und Optionen pro Schritt an. Erst nach der Vorschau kannst du eine Änderung bestätigen.
3. Speichere die Reihenfolge mit **Ablauf speichern**. Freigaben und der Durchführungsstatus bleiben außerhalb der Datei. Im **PC-Umzug** exportiert **Gesamten Ablauf speichern** die ursprüngliche Auswahl mit allen bekannten Schritten.
4. Über **Apps & Warteschlange** verwaltest du 245 Paket-IDs mit WinGet. **Chocolatey-Pakete** bietet für 222 dieser Apps eine zweite Zuordnung. Paketverfügbarkeit, Lizenz, Version und Installationsort können sich je Quelle unterscheiden.

Die Abbildung einer Quellkennung belegt den vorhandenen TGF-Bedienweg. Entscheidend für die tatsächliche Wirkung sind die Schritte und Voraussetzungen in den folgenden Tabellen.

## Funktionsvergleich

Referenz ist der veröffentlichte [WinUtil-Stand 26.12.13](https://github.com/ChrisTitusTech/winutil/releases/tag/26.12.13). Die Zuordnung bezieht sich auf diesen Katalog. Sie belegt keine pauschale Gleichwertigkeit und keinen Geschwindigkeitsvorteil.

| Aufgabe | TGF Tuning Pack 5.0.2 | Was du beachten solltest |
| --- | --- | --- |
| [Windows-ISO](https://winutil.christitus.com/guides/win11creator/) | Editionsauswahl, WIM- oder ESD-Export, Treiber, optionale AppX-Entfernung und Plandatei. | Der Plan ist eine separate Datei. Ergebnis, Startart sowie Treiber- und Paketänderungen sind für das Zielabbild einzeln zu prüfen. |
| [Einrichtung](https://winutil.christitus.com/guides/automation/) | [Integrierter Offline-Konfigurator](../src/gui/ConfiguratorView.ps1), grafische Vorschau und Kommandozeile mit Freigabe über den Datei-Hash. | Unter 1.775 Kennungen stehen 653 kontrollierte Registry-Aktionen im Editor bereit. Die Zielprüfung kann weitere Einträge ausschließen. Fremde Skripte werden nicht aus Plänen übernommen. WinGet zeigt gegebenenfalls eigene Lizenzbedingungen an. |
| [Apps](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/applications.json) | 241 Zuordnungen, darunter ChatGPT und WhatsApp über die Quelle msstore. Insgesamt 245 Paket-IDs mit Installations- und Aktualisierungswarteschlange sowie sieben auswählbaren App-Vorlagen. | Der Import prüft die Quelle. Die Installation hängt von WinGet, Store, Paketversion, Region und Lizenz ab. Eine installierte Version wird nicht für jedes Paket ermittelt. |
| [Windows-Features](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/feature.json) und Apps | 16 Komponenten, 36 optionale Apps im aktuellen Konto, Paket- und Abhängigkeitsprüfung, Inventarsicherung und Weg zurück zum Store. | Die Sicherung enthält keine privaten App-Daten. Keine Wiederherstellung aller Benutzerprofile. |
| [Windows Update](https://winutil.christitus.com/guides/updates/) | Drei Vorgaben für die Zurückstellung von Funktionsupdates um 30, 90 oder 365 Tage sowie eine gesonderte Einstellung für Treiberupdates. Gespeicherte Werte, Richtlinien-Registry und mögliche MDM-Quellen werden getrennt dargestellt. | Eine vorhandene Richtlinie blockiert den Schreibzugriff. Die effektive Rangfolge zentraler Vorgaben kann lokal unklar bleiben. |
| [Reparatur](https://winutil.christitus.com/guides/getting-started/) | Fünf DISM-/SFC-Schritte, zwei Zeitdienst- und zwei WinGet-Aktionen sowie die Windows-Problembehandlung. Bei Fehlern stoppt die Folge. | Ein erfolgreicher Prozessabschluss ist kein umfassender Gesundheitsnachweis. |
| [Tweaks](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/tweaks.json) | Steckbriefe, Zielkonflikte, Sitzungsjournal, Rücknahme und Abweichungsprüfung für statische Registry-Ziele. | Es gibt keine automatische Gleichsetzung aller WinUtil-Befehle mit einem TGF-Tweak. Nicht jeder Katalogeintrag ist ausführbar oder reversibel. |

### Neue Einzeloptionen

**Windows-KI verwalten** bietet auf unterstützten Windows-11-Versionen drei zusätzliche [Paint-Richtlinien](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai). Du kannst Cocreator, generatives Füllen und den Bildersteller einzeln deaktivieren. Die Einstellung gilt für alle Konten. Eine vorhandene Richtlinie bleibt erhalten. Die Rücknahme prüft zuerst den gesicherten Zustand.

**Windows Update** kann den Download-Cache sichern, den Wiederanlauf der Dienste prüfen und anschließend online suchen. Bei einem Suchfehler bleibt der Speicherort des gesicherten Cache sichtbar. TGF kann außerdem den WinHTTP-Proxy anzeigen, die letzten zehn Einträge im Updateverlauf lesen und prüfen, ob der Windows Update Agent einen Neustart verlangt. Andere Komponenten können zusätzlich einen Neustart benötigen. Diese drei Abfragen ändern keine Einstellungen.

### Tweak-Prüfung und Rücknahme

Die Ansicht zeigt 65 gesperrte Altkennungen: 58 bieten eine prüfbare Einzelaktion oder begrenzte Alternative, sieben bleiben Diagnose. Mehrere Kennungen können dieselbe Einstellung betreffen. Die folgenden Grenzen gelten auch dann, wenn die Vorschau erfolgreich war.

- **Startparameter.** Die 21 Timer-Kennungen lesen den aktuellen Ladeeintrag. Zurücksetzen entfernt ausschließlich ausdrücklich gesetzte lokale Timerparameter. Zwei frühere Kombinationen werden in einzelne Parameter aufgeteilt. Die Änderung ist nur für eindeutig geeignete Systeme verfügbar. Prüfe Wiederherstellbarkeit und weitere Verschlüsselungssoftware. [BCDEdit](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/bcdedit--set) dokumentiert diese Optionen für die Fehlersuche.
- **Multimedia.** TGF bietet die Aufgabenklasse sowie eine CPU-Reserve von 10 bis 90 Prozent in Zehnerschritten an. Der alte Wert null wird wie 20 behandelt. Die früheren GPU- und E/A-Prioritätsfelder bleiben unangetastet; als getrennte Alternative ist die Aufgabenpriorität für registrierte Games-Threads wählbar. [Microsoft zu MMCSS](https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service)
- **Grafik und Desktop.** Für VRR, Fensterspiele und eine ausgewählte lokale EXE ändert TGF nur das betreffende Textfeld. Diese interne Speicherung ist kein zugesicherter Windows-Vertrag. Prüfe die Wirkung in den Grafikeinstellungen. Eine gesonderte Shadercache-Aktion verschiebt ausgewählte geschlossene Dateien begrenzt in Quarantäne. Die visuellen Effekte nutzen einzelne [SystemParametersInfo-Schalter](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow).
- **Taskleiste, Dienste und Energie.** TGF nutzt getrennte Geräterichtlinien für Windows 10 und 11. Die beiden Diagnosehosts dürfen nur im bereits gestoppten Zustand von manuell auf deaktiviert umgestellt werden. Das kann die Problembehandlung beeinträchtigen. [Power Throttling](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-power#powerthrottlingturnoff) betrifft die Hintergrundarbeit.

## Einstieg und verfügbare Bereiche

Die aktuelle Modulliste umfasst **64 registrierte Module**, darunter **63 Hauptkarten** und eine über das Gaming-Center erreichbare Ansicht. Sie enthält eigene Ansichten für Apps, Windows-Features, Dienste, Update-Richtlinien, Reparatur, Installationsmedien und Umzug. Die Anzahl zählt auch Analyse- und Anleitungsansichten. Sie besagt nicht, dass alle Einträge Aktionen ausführen.

**Einfach starten** bündelt 16 geführte Profile. 26 weitere Profile ergänzen die Auswahl. Die Vorschau zeigt die vorgesehenen Einstellungen vor ihrer Bestätigung. **Apps & Warteschlange** bietet sieben App-Vorlagen für Basis, Browser und Büro, Gaming, Kreativarbeit, Streaming und Audio, Entwicklung sowie Werkzeuge. Eine Vorlage verändert zunächst nur die Auswahl. Ohne aktuelles Inventar bleibt der Installationsstatus unbekannt.

**Dienste vergleichen** zeigt Starttyp und Abhängigkeiten für die gezielte Prüfung. **Speicher & Wiederherstellung** bietet eine Vorschau für temporäre Dateien und das Anlegen eines Wiederherstellungspunkts. Ein Wiederherstellungspunkt ist von den Windows-Einstellungen abhängig und ersetzt keine vollständige Sicherung.

## WinUtil-Presets im PC-Umzug

Die Tabelle beschreibt den **reinen Setup-Plan**. Mit **Gesamten Ablauf speichern** bleiben die einzeln zu prüfenden Windows-Aktionen zusätzlich erhalten.

**PC-Umzug → Auswahl importieren** liest eine exportierte Auswahl. **Preset prüfen** verwendet die [Originalgruppen aus Version 26.12.13](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/preset.json). Der Plan wird erst über **TGF-Setupplan speichern** exportiert. Es wird dabei nichts angewendet.

| WinUtil-Preset | Einträge | Vollständig zugeordnet | Teilziele oder optionale Apps |
| --- | ---: | ---: | --- |
| Standard | 12 | 3 | Bei 2 Gruppen sind Teilziele einzeln auswählbar |
| Minimal | 4 | 1 | Keine zusätzlichen Teilziele in dieser Zuordnung |
| Advanced | 17 | 3 | Bei 2 Gruppen sind Teilziele einzeln auswählbar |
| AppxDefault | 18 | 0 | 16 Apps einzeln zur Entfernung vormerkbar |

Die übrigen Schlüssel bleiben mit ihrem Prüfstatus sichtbar. Bei teilweisen Registry-Übereinstimmungen sind Pfad, Name, Typ und Wert des übernommenen TGF-Plans identisch. Nur ausdrücklich gewählte Teilziele gelangen in den Plan. Bei AppX betrifft die TGF-Vormerkung das **aktuelle Konto**. WinUtil kann andere Konten oder zusätzliche Aktionen einbeziehen. Paketdaten und erneute Installation sind nicht garantiert.

Die WinUtil-Zuordnung ist ein Abgleich für den genannten Release. Die Prüfung umfasst keine unbekannten WinUtil-Skripte. Die Zielversion, Rechte, Abhängigkeiten und Konflikte bleiben vor einer Anwendung in TGF zu prüfen.

## Einzelaktionen in TGF 5.0.2

Öffne **Windows-Setup → Windows-Aktionen**, suche nach dem Namen oder der Originalkennung und wähle eine Option. Mit **Vorschau prüfen** siehst du die verfügbaren Angaben zum Ziel. Ein weiterer Klick und die Bestätigung sind für den Start erforderlich. Die Freigabe ist an das Windows-Konto, die Auswahl und das Prüfergebnis gebunden. Nach einer Änderung erst erneut prüfen, dann gegebenenfalls **Zurücknehmen** wählen. Hat die Aktion mehrere Varianten, wähle dafür die ursprünglich verwendete Variante.

Aus **PC-Umzug** gelangst du mit **Einzelaktion prüfen** direkt zum passenden Eintrag. Der Bereichsfilter der Einzelaktionen umfasst nur die dort verfügbaren Teile einer Vorlage. Die übrigen Einträge übernimmt der Setup-Plan. Unter Windows muss das bestätigende Konto die gewünschten Benutzereinstellungen besitzen. Bei einem Kontowechsel durch die Rechteabfrage gelten HKCU und die Sicherungen für das erhöhte Konto.

| Gruppe | Anzahl | Umfang |
| --- | ---: | --- |
| Windows & Desktop | 34 | Browser-Richtlinien, Explorer, Anzeige, NumLock, Taskleiste, Ein- und Ausschaltvarianten sowie getrennte Explorer-Aktualisierung |
| Dienste | 5 | Dienstgruppe, Standort, Telemetrie, Suchindex und Aufteilung der Diensthosts. Einige Optionen beeinflussen systemweite Dienste und die Defender-Probeneinreichung. |
| Energie & Netzwerk | 11 | DNS mit elf Varianten, IPv6-Komponenten, Energiepläne, Ruhezustand, Speicher, Wiederherstellungspunkt und Temp-Quarantäne |
| Werkzeuge & Reparatur | 28 | 14 klassische Windows-Ansichten, Benutzerkonten, DISM, Netzreparatur, NTP, Windows Update, WinGet, SSH, RegBack, NFS, Startmenü und PowerShell-Profil |
| Programme | 5 | Widgets, Windows-KI, OneDrive, Edge und O&O ShutUp10++ |
| Schutz & Zugriff | 3 | BitLocker-Status, RDP-Warndialog und programmspezifische Netzsperre |
| Windows-Apps | 34 | Paketprüfung für das aktuelle Konto, alle Konten und die Bereitstellung für künftige Benutzer |

Die 120 Einzelaktionen decken die früheren 32 fehlenden Zuordnungen, 49 Verweise, zehn Gruppen mit Teilzielen und 29 AppX-Auswahlen ab. Das ist eine Zählung der Bedienwege. Welche Wirkung Windows zulässt, hängt unter anderem von Edition, installierten Paketen, Richtlinien und Abhängigkeiten ab. Ein Dialogstart ist kein Nachweis einer geänderten Einstellung.

Die 120 Aktionen ergeben 316 auswählbare Varianten einschließlich der Kontooption für Telemetrie und der beiden zusätzlichen Schalter für CoreAI und das lokale Edge-Modell. Die ursprüngliche Zuordnung umfasst 313 Varianten. [Installationsquellen und Rücknahme im Detail](Handbuch.md#installation-und-wiederherstellung)

## Die 20 zuvor abweichenden Funktionen

Im Auswahlfeld unter **Windows-Setup → Windows-Aktionen** zeigt **Hinweise zur Umsetzung (20)** genau diese Einträge. Jeder Eintrag erklärt direkt im Fenster, welche Wirkung er hat. Die Vorschau allein führt keine Aktion aus. Eine Variante mit größerer Reichweite muss ausdrücklich ausgewählt werden.

| Bereich | So verwendest du die neuen Varianten |
| --- | --- |
| Netzwerk | **Winsock und TCP/IP zurücksetzen** startet die beiden Windows-Schritte. Der klassische Reset prüft die Rechte von NSI 26 und fordert vor dem kurzzeitigen Löschrecht für Administratoren eine zweite Bestätigung. Nach dem Neustart prüft die Vorschau den Schlüssel und die Netzwerkverbindung. Beide TCP/IP-Varianten bieten zusätzlich die getrennt bestätigte Neuinstallation der Adapter mit anschließender Prüfung nach einem manuellen Neustart. |
| IPv6 und Teredo | **Alle Adapter** umfasst die sichtbaren Adapter. Versteckte Tunnel- und Debug-Schnittstellen bleiben unangetastet. **Komponenten und netsh** setzt auch den Teredo-Modus. TGF vergleicht vor der Rücknahme die gesicherten Zustände. |
| Energie | Die Einzeloption entfernt ausschließlich den gesicherten TGF-Plan. **Alle Windows-Pläne zurücksetzen** exportiert zuvor jeden Plan. Bei der Rücknahme werden geänderte Pläne mit gleicher Kennung als Kopie importiert, wenn die Sicherung eindeutig ist. Nicht alle Metadaten lassen sich garantieren. |
| Temporäre Dateien | Die Quarantäne bleibt die rücknehmbare Standardwahl. Daneben lassen sich die beiden regulären Temp-Ordner einzeln oder gemeinsam endgültig leeren. TGF berücksichtigt Unterordner, prüft die Dateikennung und lässt unter anderem belegte Dateien, Verknüpfungen, Hardlinks und die Quarantäne stehen. Eine veraltete Vorschau muss wiederholt werden. |
| Datenträgerbereinigung | Der Windows-Dialog bleibt die erste Option. **Bereinigung mit ResetBase** kombiniert die [automatische Datenträgerbereinigung](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cleanmgr) mit der [DISM-Komponentenbereinigung](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/clean-up-the-winsxs-folder). Bereits installierte Updates können nach ResetBase nicht mehr einzeln entfernt werden. Bestätige eine Windows-Abschlussmeldung, damit TGF fortfährt. |
| Windows Update | Download-Cache, DataStore, Signaturcache, alte BITS-Dateien und Update-Log haben eigene Schritte. Vorhandene Ordner bleiben bei der Umbenennung erhalten. Der Abbruch eigener BITS-Aufträge ist endgültig. Richtlinien, Sicherheitsdienste, Rechte anderer Benutzer und Proxy bleiben erhalten. Die lokale Suche arbeitet mit dem vorhandenen, möglicherweise veralteten Katalog. |
| NFS | Die Auswahl umfasst Client, Verwaltung, Status und Dateimodus 755 ohne Rechteausweitung. Vor einem Neustart von NfsClnt und NfsRdr müssen NFS-Freigaben getrennt sein. Kerberos und anonyme Identitäten bleiben erhalten. |
| PowerShell-Profil | CTT Offline und CTT Lokal sichern das bestehende Konsolenprofil. Lokal ergänzt einen Farb-Prompt. Ein selbst angelegtes Farbschema bleibt bei Rücknahme erhalten. Die ursprüngliche Variante muss zur Sicherung passen. Es gibt keine automatische Installation von Schriftarten oder Drittmodulen. |
| Razer und Logitech | Sichere bekannte signierte Installer einzeln oder verschiebe den gesamten Herstellerordner in einen Nachbarordner. Die Rücknahme ersetzt nur den eigenen leeren Ersatzordner. Neue fremde Dateien blockieren die Rücknahme. Die beiden Razer-Treiberrichtlinien gelten systemweit. |
| Store-Suche | Die zweite Variante sperrt Lesen und Schreiben für vorhandene store*.db-Dateien. Der Ordner bleibt lesbar. Bereits offene Datei-Handles können bestehende Rechte behalten. |
| Widgets und KI | Die Widgets-Richtlinie lässt die App installiert. Für Copilot und Microsoft 365 stehen auch getrennte Optionen für die Bereitstellung bei neuen Konten zur Verfügung. Die Wiederbereitstellung prüft dasselbe Originalpaket wie die Ansicht Windows-Apps und erfordert eine zusätzliche Bestätigung. Für CoreAI stehen eine Statusabfrage und eine getrennte Änderung des Paketstatus mit Rücknahme zur Verfügung. Windows kann die Änderung ablehnen. Die Optionen für Edge und Paint ändern eigene Richtlinien. Geschützte Windows-Pakete bleiben erhalten. |
| Edge und OneDrive | TGF respektiert Deinstallationssperren. WinGet kann fehlende Programme neu installieren. OneDrive-Synchronisierung und die OneSyncSvc-Vorlage sind getrennte Optionen. Die Vorlage kann auch die Mail- und Kontaktsynchronisierung künftiger Instanzen beeinträchtigen. Profilreste bleiben erhalten. |
| Adobe | Als Alternative zur Firewallregel gibt es eine lokale hosts-Option für 595 Statistikadressen. Der Filter bewahrt vorhandene Einträge und verweigert die Rücknahme nach fremden Änderungen. Zertifikats-, Aktivierungs- und Drittanbieterdomänen aus der externen Liste werden nicht eingespielt. |
| RDP und BitLocker | Die RDP-Dialogvariante kann geändert und eine alte Erstbestätigung zurückgesetzt werden. TGF bestätigt keine unbekannte Verbindung für den Benutzer. BitLocker zeigt Status und Schutztypen. Das Pack deaktiviert keine Laufwerkverschlüsselung. |

**Quellen und Lizenz.** Der [CTT-Profilstand](https://github.com/ChrisTitusTech/powershell-profile/tree/daa7ba227573de2a97739f15762f2ec231817925) wird mit [MIT-Lizenz](../src/config/ctt-profile-LICENSE.txt) und festen Prüfsummen ausgeliefert. Die manuell gestarteten Profilfunktionen `winutil`, `winutildev` und `Update-Profile` können externe Inhalte nachladen oder ausführen. Beim Laden der TGF-Profilvariante wird kein Installer gestartet. Die [Quellliste des Statistikfilters](https://github.com/Ruddernation-Designs/Adobe-URL-Block-List/blob/60857b5ce688978a5438de84fa910bbafac51b03/hosts) ist auf den fest geprüften Namensraum `adobestats.io` beschränkt.

**Wiederherstellung.** Ein Wechsel des BCD-Menüs kann den BitLocker-Wiederherstellungsschlüssel erfordern. Erst anwenden, wenn dieser verfügbar ist. Für das Erstellen eines Wiederherstellungspunktes gelten die [Windows-Bedingungen](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/checkpoint-computer?view=powershell-5.1).

Clipchamp verwendet laut einem [Paketinventar aus Windows 11](https://github.com/undergroundwires/privacy.sexy/issues/459) den Herausgebercode `yxz26nhyzhsrt`. Dieser wird ausschließlich für `Clipchamp.Clipchamp` akzeptiert. Seine lokalen Dateien können für Schnittprojekte wichtig sein. [Microsoft erläutert die Clipchamp-Datenspeicherung](https://support.microsoft.com/en-us/clipchamp/why-does-clipchamp-store-temporary-files-on-my-computer). Paketdaten sind durch die TGF-Inventarsicherung nicht gesichert.

Für einen vergleichbaren Betrieb über mehrere Rechner sind eine Prüfung des konkreten Zielsystems und kontrollierte Wiederholungen nötig. Der Setupplan ist eine überprüfbare Auswahldatei. Ein unbeaufsichtigter Ablauf, der jede WinUtil-Aktion automatisch nachbildet, ist damit nicht belegt.

## Installationsmedium und Plan gemeinsam bereitstellen

**Windows-ISO** kann neben ausgewählten Treibern und einer eingeschränkten Antwortdatei optional ein passendes TGF-Bundle und einen Setupplan in das Offlineabbild aufnehmen. Nach der Installation liegt der Ordner unter `C:\ProgramData\TGF5\Setup`. Die beiliegende Datei `TGF-Plan-oeffnen.cmd` startet TGF mit `-OpenPlan` und öffnet die Vorschau. Die enthaltene Konfiguration wird nicht automatisch angewendet.

Treiberintegration, AppX-Entfernung im Abbild und die spätere Plananwendung sind unterschiedliche Schritte. Verfügbarkeit und Wirkung hängen vom Quellabbild und vom Zielgerät ab. Die lokale Installationsprüfung einer erstellten ISO belegt nicht jede mögliche Kombination.

## Wie weit die Übernahme reicht

Der Import ordnet die 241 App-Schlüssel aus dieser WinUtil-Version zu. Das Format unterstützt eine einzelne Kennung, eine Liste und die dokumentierten älteren gruppierten Auswahlen. Von 69 Tweak-Schlüsseln stimmen elf vollständig mit freigegebenen lokalen Registry-Zielen überein. Fünf der 33 Einträge im Bereich Features, Reparaturen und Systemseiten lassen sich als Gruppen optionaler Windows-Komponenten übernehmen. Aus zehn weiteren Gruppen lassen sich 26 einzelne Teilziele ausdrücklich auswählen. TGF vergleicht Pfad, Name, Typ und Wert vor der Übernahme erneut. Die Teilziele müssen einzeln ausgewählt werden. Die übrigen Schlüssel können einzeln im Werkzeug geprüft werden. Der direkte Aufruf lädt nur die Zeile. Der lokale Editor prüft die Auswahl erneut.

Die Bestandsabfrage verwendet einen strukturierten [WinGet-Export](https://learn.microsoft.com/en-us/windows/package-manager/winget/export). Die Updateabfrage benötigt Microsoft.WinGet.Client. Die lokale Neuregistrierung greift auf ein vorhandenes AppX-Manifest zurück. Eine Wiederherstellung entfernter Pakete oder fremder Kontodaten ist damit nicht gewährleistet. Zur ISO-Erstellung kann eine eingeschränkte Antwortdatei für Sprache, Eingabe, Region, Zeitzone und Editionsauswahl erstellt werden. Konten, Startskripte und Datenträgereinteilung bleiben davon unberührt.

## Bewusst unterschiedliche Abläufe

Die [Windows-Registry-Sicherung](https://learn.microsoft.com/en-us/troubleshoot/windows-client/installing-updates-features-roles/system-registry-no-backed-up-regback-folder) verwendet die vorhandene Windows-Aufgabe. Die Oberfläche zeigt den letzten Lauf, Dateigrößen und fehlende Dateien. Microsoft beschreibt dieses Verhalten für Windows 10. Das Setzen des Registry-Werts allein belegt weder für Windows 10 noch für Windows 11 eine spätere erfolgreiche Sicherung. Ein vollständiges Systemabbild bleibt separat erforderlich.

Die drei NFS-Clientkomponenten können über die Windows-Features eingerichtet werden. Die WinUtil-Befehle zur Änderung von Authentifizierung und anonymer Benutzerzuordnung werden nicht ausgeführt. Eine separate [OpenSSH-Serverinstallation](https://learn.microsoft.com/en-us/windows-server/administration/openssh/openssh_install_firstuse) kann eine eingehende Firewallregel aktivieren. Der Dienststart verlangt eine weitere Auswahl. Der normale Import startet weder den SSH-Server noch fremde Skripte und speichert keine Anmeldedaten.

## Eigene Verbesserungen in diesem Build

**Änderungswächter.** Nach einem Windows-Update oder einer Neuinstallation eines Treibers kann der gespeicherte TGF-Zustand vom aktuellen Rechner abweichen. Die Momentaufnahme unterscheidet „Passend“, „Ursprung“, „Teilweise“, „Anders“, fehlende Sicherungen und ungeprüfte Fälle. Eine abweichende Einstellung belegt keinen Verursacher. Das Modul arbeitet auf Knopfdruck, ohne Hintergrunddienst. Sein Export enthält nur Zeitpunkt und zusammengefasste Anzahlen.

**Schutz vor dem Überschreiben neuer Werte.** Bei einer statischen Registry-Rücknahme prüft TGF vor dem ersten Schreiben alle Werte des Eintrags. Stimmt ein Wert weder mit dem Ziel noch mit dem gesicherten Ursprung überein, bleibt die Sicherung erhalten. Bei den TGF-Mauskurven wird die tatsächliche Kurve auch nach einem Wechsel der Anzeigeskalierung berücksichtigt. Frei verstellbare Eingaberegler haben eine eigene Rücknahme.

**Umzug aus WinUtil.** TGF erkennt WinUtil-Appauswahlen anhand der [Schlüsselbildung beim Build](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/Compile.ps1) und des [Exportformats](https://github.com/ChrisTitusTech/winutil/blob/26.12.13/functions/public/Invoke-WPFImpex.ps1). Ein erkannter Paketname wird mit dem Zielinventar abgeglichen. Nur fehlende, bekannte Paket-IDs kommen in die exportierbare App-Liste. Unbekannte Einträge und fremde Befehle gelangen nicht in die Warteschlange. Die gesonderte WinUtil-Konfigurationsprüfung kann geprüfte Tweaks und Features für einen Setupplan vormerken. Nur zwei explizit zugeordnete Store-IDs werden über die Store-Quelle übernommen. Die Zuordnung ist an den genannten Release gebunden.

**Projektübernahme.** Die Datei `src/config/app-mapping.json` enthält Schlüssel, Namen, Kategorien, Paketkennungen und für Store-Pakete die Quelle aus dem oben genannten WinUtil-Katalog. Die [MIT-Lizenz](WinUtil-LICENSE.txt) liegt bei. Fremde Skripte und Installationsargumente werden nicht in ausführbare Setuppläne übernommen.

## Was die Gegenproben aufgedeckt haben

- Eine alte Taskleistenfunktion schrieb dasselbe Ziel doppelt. Alle drei historischen Kennungen zeigen jetzt auf einen gemeinsamen Wert. Eine doppelte Altsicherung wird nur bei übereinstimmenden Originalwerten zusammengefasst.
- Ein alter Reparaturknopf konnte einen gelöschten Windows-Update-Cache melden, obwohl einzelne Schritte fehlgeschlagen waren. Beide alten Schnellzugriffe führen jetzt zur kontrollierten Reparaturansicht. Die alte Löschroutine entfällt.
- Bei einer Zwischenänderung am selben Registry-Ziel würde eine blinde Rücknahme den neueren Wert vernichten. Diese Konstellation ist jetzt ein expliziter Konflikt.
- Eine Suche konnte bereits ausgewählte Pakete verbergen. „Nur Auswahl“ und die vollständige, scrollbar dargestellte Auftragsliste machen die Auswahl vor dem Start sichtbar.
- Windows Terminal akzeptiert Kommentare und abschließende Kommas. Das Umschreiben des gesamten Dokuments könnte Profile oder Formatierung verändern. TGF bearbeitet ausschließlich den ausgewählten globalen Schlüssel, verweigert mehrdeutige Einträge und bewahrt fremde Änderungen an anderen Feldern.

## Windows-Prüfung für 5.0.2

Die [Prüfmatrix mit allen 316 Varianten](Windows-Aktionen-5.0.2.csv) enthält den letzten Befund pro Windows-Ausgabe aus dem Gesamtlauf und gezielten Nachtests. 143 verschiedene Varianten wurden auf mindestens einem System angewendet und mit bestätigtem Ausgangszustand zurückgenommen, 69 davon auf allen drei. Diese Zahlen betreffen die Windows-Aktionen. Der Tweak-Katalog hat eine eigene Zählung.

| Windows | Geändert und zurückgenommen | Bereits gesetzt | Nur Vorschau | Voraussetzungen fehlten | Gesonderte Befunde |
| --- | ---: | ---: | ---: | ---: | ---: |
| 10 Pro | 106 | 5 | 117 | 84 | 4 |
| 11 Pro | 138 | 7 | 134 | 28 | 9 |
| 11 LTSC Eval | 78 | 6 | 100 | 127 | 5 |

Die Matrix verwendet englische Statuswerte. **Restored** bedeutet Änderung und geprüfte Rücknahme, **Already** den schon vorhandenen Zielwert, **Preview** nur die Vorschau und **Unavailable** eine fehlende Voraussetzung oder ein ungeeignetes Ziel. Die Spalte „Rücknahmetyp“ beschreibt die allgemeine Funktion. Über die tatsächlich verfügbare Rücknahme entscheiden der Gerätestand und der Beleg für die einzelne Aktion.

- **UndoStep** kennzeichnet die vier Schritte, die selbst ein PowerShell-Profil wieder entfernen. Windows PowerShell, PowerShell 7 und beide CTT-Varianten wurden einzeln geprüft.
- **Protected** bedeutet, dass Windows 11 Pro 26100.9711 die Widget-Richtlinie beziehungsweise den CoreAI-Paketstatus abgelehnt hat. Der vorherige Zustand blieb erhalten. Der Starttyp von WSAIFabricSvc ließ sich ändern und wiederherstellen. Der Ablauf **KI einschränken** prüft sechs getrennte Ziele. Er entfernt das geschützte Systempaket nicht.
- **RestoredInbox** gilt für die Start Experiences App auf Windows 11 Pro. Nach der Entfernung war das ursprüngliche Bundle 2021.398.10.0 nicht mehr im lokalen Inventar. Das von Windows mitgelieferte, signierte Bundle 2021.380.0.0 wurde separat installiert. Dieses Bundle und sein Hauptpaket ließen sich anschließend exakt entfernen und wiederherstellen. Eine Neuinstallation stellt keine persönlichen App-Daten wieder her.
- **RestoredOffline** gilt für die Hyper-V-Verwaltung unter LTSC. Nach dem Neustart bestätigte DISM an einer separaten Kopie den Ausgangszustand beider ausgewählten Komponenten und aller erfassten Abhängigkeiten. Die abschließende Quittierung im alten Gast blieb offen.
- **Read** und **Restarted** stehen für eine Abfrage und einen geprüften Dienstneustart.

Die Gesamtläufe begannen unter Windows 10 Pro 19045.3803, Windows 11 Pro 26100.9711 und Windows 11 LTSC Evaluation 26100.1742. Einige Nachtests fanden nach Windows-Updates oder in einer frischen Instanz derselben Edition statt. Die [Testskripte für Aktionen](../tests/WindowsActions.VM.ps1), die [Paketprüfung](../tests/AppxRoundtrip.VM.ps1) und der [DNS-Test](../tests/DnsRoundtrip.VM.ps1) sind für isolierte Testgäste vorgesehen.

Im NFS-Test unter Windows 11 Pro wurden Client und Verwaltung installiert, Konfiguration und Dateimodus 755 gelesen sowie Client und Treiber neu gestartet. Der Dateimodus entsprach schon dem Ziel. Nach dem von Windows angeforderten Neustart war noch eine Komponente aktiv. Beim Fortsetzen der Rücknahme wurden alle drei Komponenten als deaktiviert bestätigt und die Sicherung abgeschlossen.

## Ergebnisse aus früheren Windows-Läufen

Bei der ersten LTSC-Prüfung einer früheren 5.0-Fassung gab es vier fehlgeschlagene Schreibversuche für Widgets und Nachrichten. Die Sperre gilt für alle sechs betroffenen Katalogvarianten einschließlich kombinierter Aktionen. Die Katalogansicht verweist auf die [Windows-Taskleisteneinstellungen](https://support.microsoft.com/en-gb/windows/experience/stay-up-to-date-with-news-and-interests).

Die damalige Wiederholung prüfte die zu diesem Zeitpunkt 362 für Setup-Pläne freigegebenen reinen Benutzer-Registry-Aktionen. 297 davon änderten mindestens einen Wert und stellten die gesicherten Werte wieder her. 17 entsprachen bereits dem Ziel, 48 waren nicht anwendbar. Keine offene Registry-Sicherung. Der [Nachweis](../src/config/vm-evidence.json) gilt für den getesteten Windows-Build. Er prüft Werte, Datentyp und vorherige Abwesenheit. Oberflächeneffekte, Leistungsgewinne und die vollständige Entfernung neu entstandener leerer Registry-Schlüssel werden damit nicht belegt.

Im **Nutzungsberater** lassen sich relevante Rollen speichern und vor Anwendung eines Plans prüfen. Der **PC-Umzug** trennt konservativ übertragbare Explorer-Einstellungen von hardware- und systemgebundenen Einträgen. Der **Systemvergleich** macht spätere Änderungen sichtbar. Der **Stabilitätscheck** ordnet Ereignisse und Journal zeitlich zu. Zeitliche Nähe allein belegt keine Ursache.


## Prüfstand nach den ergänzenden Tests vom 1. Januar 2027

Die erweiterten Prüfläufe erfassen jeden Katalogeintrag mit seinem Prüfgrund. In den Steckbriefen lassen sich Windows 10 Pro, Windows 11 Pro und Windows 11 Enterprise LTSC Evaluation vergleichen. Die Statuszeile „Nur Vorschau“ belegt keine tatsächliche Änderung. Eine erfolgreiche Rücknahme bezieht sich auf den geprüften Zustand der Werte, Dienste, Aufgaben oder Energieoptionen. Der aktive Energieplan wird zurückgestellt. Ein für die erneute Verwendung angelegtes Schema kann erhalten bleiben.

| Geprüfter Gast | Kennungen mit bestätigter Änderung und Rücknahme | Übrige Kennungen |
| --- | ---: | ---: |
| [Windows 10 Pro 19045.3803](../src/config/vm-evidence-10pro.json) | 829 | 946 |
| [Windows 11 Pro 26100.4349 und 26100.9711](../src/config/vm-evidence-11pro.json) | 858 | 917 |
| [Windows 11 Enterprise LTSC Evaluation 26100.1742](../src/config/vm-evidence-ltsc.json) | 867 | 908 |

Insgesamt sind 897 verschiedene Kennungen auf mindestens einem Gast mit Rücknahme bestätigt, davon 796 auf allen drei. Diese Tabelle kombiniert die Messungen vom 28. Dezember mit den nachgeprüften Einträgen vom 1. Januar. Bei schon gesetzten Zielwerten bezeichnen „registry-seeded“ und „memory-seeded“ einen eigens vorbereiteten Ausgangszustand mit anschließender Wiederherstellung des Originals. Mehrere Kennungen können dieselbe Einstellung betreffen. Die übrigen Fälle enthalten unter anderem Anleitungen, Vorschauen, bereits gesetzte Werte und fehlende Geräte. Die Zahlen beziehen sich auf den korrigierten Stand nach gezielten Wiederholungen.
