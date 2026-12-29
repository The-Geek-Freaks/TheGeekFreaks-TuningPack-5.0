#Requires -Version 5.1
function Get-TGFWindowsPlusTips {
 @(
 @{Name='Audioausgabe'; Command='Win + Strg + V'; Detail='Audioausgabe und Lautstärkemixer öffnen'; Action='ms-settings:sound'}
 @{Name='HDR umschalten'; Command='Win + Alt + B'; Detail='HDR auf unterstützten Systemen umschalten'}
 @{Name='Zwischenablage'; Command='Win + V'; Detail='Zwischenablageverlauf öffnen'; Action='ms-settings:clipboard'}
 @{Name='Fensterlayouts'; Command='Win + Z'; Detail='Fensterlayouts auswählen'; Action='ms-settings:multitasking'}
 @{Name='Fenster verschieben'; Command='Win + Umschalt + Pfeil'; Detail='Fenster auf anderen Monitor verschieben'}
 @{Name='Virtueller Desktop'; Command='Win + Strg + D'; Detail='Neuen virtuellen Desktop anlegen'}
 @{Name='Zuverlässigkeitsverlauf'; Command='perfmon /rel'; Detail='Abstürze und Ereignisse grafisch ansehen'; Action='perfmon'}
 @{Name='Ressourcenmonitor'; Command='resmon'; Detail='Aktuelle Systemlast prüfen'; Action='resmon'}
 @{Name='Aufweckursache'; Command='powercfg /lastwake'; Detail='Letzten Aufweckgrund ausgeben'; Action='lastwake'}
 @{Name='Energieanforderungen'; Command='powercfg /requests'; Detail='Aktive Energieanforderungen anzeigen'; Action='requests'}
 @{Name='Akkubericht'; Command='powercfg /batteryreport'; Detail='Akkubericht in eine selbst gewählte Datei schreiben'; Action='batteryreport'}
 @{Name='SleepStudy'; Command='powercfg /sleepstudy'; Detail='Bericht über unterstützten Standby-Modus erstellen'; Action='sleepstudy'}
 @{Name='WLAN-Bericht'; Command='netsh wlan show wlanreport'; Detail='Windows-WLAN-Bericht erzeugen'; Action='wlanreport'}
 @{Name='Autostartordner'; Command='shell:startup'; Detail='Persönlichen Autostartordner öffnen'; Action='shell:startup'}
 @{Name='Alle Apps'; Command='shell:AppsFolder'; Detail='Installierte Apps anzeigen'; Action='shell:AppsFolder'}
 @{Name='Explorer und Tabs'; Command='Win + E · Strg + T'; Detail='Ordneroptionen öffnen. Je nach Windows-Build lässt sich das Verhalten für vom Desktop geöffnete Ordner festlegen.'; Action='folders'}
 @{Name='Maus und Doppelklick'; Command='Mauseinstellungen'; Detail='Zeigergeschwindigkeit, Scrollen und Doppelklick einstellen'; Action='ms-settings:mousetouchpad'}
 @{Name='Tastatur'; Command='Tastatureinstellungen'; Detail='Wiederholungsverhalten in Windows einstellen'; Action='keyboard'}
 @{Name='Speicheroptimierung'; Command='Speicher'; Detail='Speicheroptimierung und Zeitplan einstellen'; Action='ms-settings:storagesense'}
 @{Name='Anzeige'; Command='Erweiterte Anzeige'; Detail='Monitorfrequenz und Anzeigeeinstellungen prüfen'; Action='ms-settings:display-advanced'}
 @{Name='Akku und Netzbetrieb'; Command='Energie'; Detail='Energieplan und Akkunutzung prüfen'; Action='ms-settings:powersleep'}
 @{Name='Autostart'; Command='Autostart'; Detail='Startprogramme und ihre Auswirkungen prüfen'; Action='ms-settings:startupapps'}
 @{Name='Drucktaste'; Command='Tastatur'; Detail='Drucktaste für die Bildschirmausschnitte unter Bedienungshilfen konfigurieren'; Action='ms-settings:easeofaccess-keyboard'}
 @{Name='Monitore und Fensterpositionen'; Command='Anzeige'; Detail='Mehrere Anzeigen und Fensterpositionen unter Windows verwalten'; Action='ms-settings:display'}
 @{Name='App-Neustart nach Anmeldung'; Command='Anmeldeoptionen'; Detail='Windows-Option für automatisch neu startende Apps ändern'; Action='ms-settings:signinoptions'}
 @{Name='Energie pro Anwendung'; Command='Task-Manager'; Detail='Effizienzmodus je Prozess im Task-Manager steuern'; Action='taskmgr'}
 @{Name='Autostart verzögern'; Command='Aufgabenplanung'; Detail='Eigene Startaufgabe mit Verzögerung anlegen oder bearbeiten'; Action='taskschd'}
 @{Name='Ruhezustand'; Command='Energieoptionen'; Detail='Ruhezustand und Netzschalter in den Energieoptionen verwalten'; Action='poweroptions'}
 @{Name='Netz- und Akkubetrieb'; Command='Energieoptionen'; Detail='Erweiterte Energieplaneinstellungen für Netz- und Akkubetrieb öffnen'; Action='poweroptions'}
 @{Name='Explorer-Tab schließen'; Command='Strg + W'; Detail='Schließt den aktiven Tab im Datei-Explorer.'}
 @{Name='Explorer-Tab wechseln'; Command='Strg + Tab'; Detail='Wechselt zum nächsten Tab im Datei-Explorer.'}
 @{Name='Fenster andocken'; Command='Win + Pfeiltasten'; Detail='Fensterlayouts, Andockleiste und Größenanpassung konfigurieren.'; Action='ms-settings:multitasking'}
 @{Name='Desktop wechseln'; Command='Win + Strg + Pfeil links / rechts'; Detail='Wechselt zwischen virtuellen Desktops. Damit lassen sich Spiel und Produktionsfenster trennen.'}
 @{Name='Aufgabenansicht'; Command='Win + Tab'; Detail='Zeigt offene Fenster und virtuelle Desktops. Fenster lassen sich dort auf einen anderen Desktop ziehen.'}
 @{Name='Projektionsmodus'; Command='Win + P'; Detail='Wählt zwischen einem Bildschirm, Duplizieren und Erweitern. Vor einer Präsentation die Ausgabe kontrollieren.'}
 @{Name='Bildschirmausschnitt'; Command='Win + Umschalt + S'; Detail='Öffnet die Bereichsauswahl für ein Bildschirmfoto. Für Supportanfragen nur den benötigten Ausschnitt wählen.'}
 @{Name='Task-Manager'; Command='Strg + Umschalt + Esc'; Detail='Zeigt die Auslastung einzelner Prozesse. Vor einer Vergleichsmessung die Hintergrundlast prüfen.'; Action='taskmgr'}
 @{Name='Game Bar'; Command='Win + G'; Detail='Öffnet die Game Bar, falls sie installiert und verfügbar ist. Für einen Vergleich den Overlay-Zustand beibehalten.'}
 @{Name='Schnelleinstellungen'; Command='Win + A'; Detail='Öffnet unter Windows 11 die Schnelleinstellungen. Bei einem Notebook vor dem Test den Energiesparmodus prüfen.'}
 @{Name='Benachrichtigungen'; Command='Win + N'; Detail='Öffnet unter Windows 11 die Benachrichtigungen und den Kalender. Vor einer Bildschirmfreigabe den Modus „Nicht stören“ prüfen.'}
 @{Name='Zwischen App-Fenstern wechseln'; Command='Strg + Klick auf das Taskleistensymbol'; Detail='Blättert durch zusammengefasste Fenster derselben App.'}
 @{Name='Desktop einblenden'; Command='Win + D'; Detail='Zeigt den Desktop. Dieselbe Kombination holt die Fenster wieder zurück.'}
 @{Name='Treiber sichern'; Command='pnputil /export-driver'; Detail='Treiber von Drittanbietern in einen gewählten Ordner exportieren'; Action='driverbackup'}
 ) | ForEach-Object { [pscustomobject]$_ }
}
function Invoke-TGFWindowsPlusAction {
 param([Parameter(Mandatory)][string]$Action,[string]$ReportPath)
 $settings=@('ms-settings:sound','ms-settings:clipboard','ms-settings:multitasking','ms-settings:mousetouchpad','ms-settings:storagesense','ms-settings:signinoptions','ms-settings:display-advanced','ms-settings:powersleep','ms-settings:startupapps','ms-settings:easeofaccess-keyboard','ms-settings:display','shell:startup','shell:AppsFolder')
 if($Action -in $settings){ Start-Process -FilePath 'explorer.exe' -ArgumentList $Action -ErrorAction Stop; return }
 switch($Action){
 'folders' { Start-Process -FilePath 'control.exe' -ArgumentList 'folders' -ErrorAction Stop }
 'keyboard' { Start-Process -FilePath 'control.exe' -ArgumentList 'keyboard' -ErrorAction Stop }
 'perfmon' { Start-Process -FilePath 'perfmon.exe' -ArgumentList '/rel' -ErrorAction Stop }
 'resmon' { Start-Process -FilePath 'resmon.exe' -ErrorAction Stop }
 'taskmgr' { Start-Process -FilePath 'taskmgr.exe' -ErrorAction Stop }
 'taskschd' { Start-Process -FilePath 'taskschd.msc' -ErrorAction Stop }
 'poweroptions' { Start-Process -FilePath 'control.exe' -ArgumentList 'powercfg.cpl' -ErrorAction Stop }
 'driverbackup' { if(-not $ReportPath -or -not (Test-Path -LiteralPath $ReportPath -PathType Container)){throw 'Vorhandenen Zielordner auswählen.'}; $out=& "$env:SystemRoot\System32\pnputil.exe" /export-driver '*' $ReportPath 2>&1; if($LASTEXITCODE -ne 0){throw "Treiberexport fehlgeschlagen: $($out -join ' ')"}; return ($out -join "`n") }
 'lastwake' { $out=& "$env:SystemRoot\System32\powercfg.exe" /lastwake 2>&1; if($LASTEXITCODE -ne 0){throw "powercfg Fehler $LASTEXITCODE"}; return ($out -join "`n") }
 'requests' { $out=& "$env:SystemRoot\System32\powercfg.exe" /requests 2>&1; if($LASTEXITCODE -ne 0){throw "powercfg Fehler $LASTEXITCODE"}; return ($out -join "`n") }
 {$_ -in 'batteryreport','sleepstudy'} { if(-not $ReportPath -or [IO.Path]::GetExtension($ReportPath) -ine '.html'){throw 'HTML-Ziel auswählen.'}; $out=& "$env:SystemRoot\System32\powercfg.exe" "/$Action" /output $ReportPath 2>&1; if($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $ReportPath)){throw "Bericht fehlgeschlagen: $($out -join ' ')"}; return "Gespeichert: $ReportPath" }
 'wlanreport' { $out=& "$env:SystemRoot\System32\netsh.exe" wlan show wlanreport 2>&1; if($LASTEXITCODE -ne 0){throw "WLAN-Bericht fehlgeschlagen: $($out -join ' ')"}; return ($out -join "`n") }
 default { throw 'Unbekannte Aktion.' }
 }
}
