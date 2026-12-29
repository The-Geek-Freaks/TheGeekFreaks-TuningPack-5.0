#Requires -Version 5.1
# Fixed Windows destinations. Never accept a command, argument or URI from a profile.
function Get-TGFSystemPanelCatalog {
 @(
 @{Id='Computer';Name='Computerverwaltung';Category='System';Kind='msc';Target='compmgmt.msc';Build=17763;Note='Geräte, Datenträger und Ereignisse verwalten. Einzelne Aktionen benötigen Administratorrechte.'}
 @{Id='Control';Name='Systemsteuerung';Category='System';Kind='exe';Target='control.exe';Build=17763;Note='Klassische Windows-Systemsteuerung öffnen.'}
 @{Id='Mouse';Name='Mauseigenschaften';Category='Eingabe';Kind='cpl';Target='main.cpl';Build=17763;Note='Tasten, Zeigeroptionen und Hardware prüfen.'}
 @{Id='Network';Name='Netzwerkverbindungen';Category='Netzwerk';Kind='cpl';Target='ncpa.cpl';Build=17763;Note='Adapter anzeigen. Änderungen können eine aktive Verbindung unterbrechen.'}
 @{Id='Power';Name='Energieoptionen';Category='System';Kind='cpl';Target='powercfg.cpl';Build=17763;Note='Energiepläne und Verhalten der Netzschalter prüfen.'}
 @{Id='Printer';Name='Geräte und Drucker';Category='Geräte';Kind='shell';Target='shell:::{A8A91A66-3A7D-4424-8D24-04E180695C7A}';Build=17763;Note='Windows-Ansicht für Geräte und Drucker öffnen.'}
 @{Id='Programs';Name='Programme und Features';Category='System';Kind='cpl';Target='appwiz.cpl';Build=17763;Note='Installierte klassische Anwendungen und Windows-Features anzeigen.'}
 @{Id='Region';Name='Region';Category='System';Kind='cpl';Target='intl.cpl';Build=17763;Note='Regionale Formate prüfen.'}
 @{Id='Security';Name='Sicherheit und Wartung';Category='System';Kind='cpl';Target='wscui.cpl';Build=17763;Note='Windows-Meldungen und Wartungsstatus öffnen.'}
 @{Id='Sound';Name='Sound-Systemsteuerung';Category='Studio';Kind='cpl';Target='mmsys.cpl';Build=17763;Note='Wiedergabe- und Aufnahmegeräte auswählen.'}
 @{Id='Properties';Name='Systemeigenschaften';Category='System';Kind='cpl';Target='sysdm.cpl';Build=17763;Note='Systemname, Hardware und erweiterte Systemeigenschaften prüfen.'}
 @{Id='DateTime';Name='Datum und Uhrzeit';Category='System';Kind='cpl';Target='timedate.cpl';Build=17763;Note='Datum, Uhrzeit und Zeitzone prüfen.'}
 @{Id='Firewall';Name='Windows-Firewall';Category='Netzwerk';Kind='cpl';Target='firewall.cpl';Build=17763;Note='Firewallstatus und Regeln anzeigen. Änderungen wirken auf Netzwerkzugriff.'}
 @{Id='Restore';Name='Systemwiederherstellung';Category='Wiederherstellung';Kind='exe';Target='rstrui.exe';Build=17763;Note='Windows-Assistent öffnen. Eine Wiederherstellung wird erst dort nach weiterer Auswahl gestartet.'}
 @{Id='GameMode';Name='Spielmodus';Category='Gaming';Kind='uri';Target='ms-settings:gaming-gamemode';Build=17763;Note='Windows-Spielmodus prüfen.'}
 @{Id='GameCapture';Name='Spielaufzeichnungen';Category='Gaming';Kind='uri';Target='ms-settings:gaming-gamedvr';Build=17763;Note='Aufnahme und Hintergrundaufzeichnung prüfen.'}
 @{Id='GameBar';Name='Xbox Game Bar';Category='Gaming';Kind='uri';Target='ms-settings:gaming-gamebar';Build=17763;Note='Game-Bar-Einstellungen prüfen. Die Seite hängt von Windows und installierter App ab.'}
 @{Id='Graphics';Name='Grafik pro App';Category='Gaming';Kind='uri';Target='ms-settings:display-advancedgraphics';Build=22000;Note='Grafikprozessor und Optimierungen pro Spiel prüfen.'}
 @{Id='Display';Name='Erweiterte Anzeige';Category='Gaming';Kind='uri';Target='ms-settings:display-advanced';Build=17763;Note='Auflösung und Bildwiederholrate in Windows prüfen.'}
 @{Id='Internet';Name='Netzwerk und Internet';Category='Netzwerk';Kind='uri';Target='ms-settings:network';Build=17763;Note='Verbindungsstatus und Adapter öffnen.'}
 @{Id='Ethernet';Name='Ethernet';Category='Netzwerk';Kind='uri';Target='ms-settings:network-ethernet';Build=17763;Note='Ethernet-Verbindungen und Eigenschaften öffnen.'}
 @{Id='Wifi';Name='WLAN';Category='Netzwerk';Kind='uri';Target='ms-settings:network-wifi';Build=17763;Note='WLAN-Einstellungen öffnen, sofern ein WLAN-Adapter verfügbar ist.'}
 @{Id='Vpn';Name='VPN';Category='Netzwerk';Kind='uri';Target='ms-settings:network-vpn';Build=17763;Note='VPN-Verbindungen anzeigen.'}
 @{Id='Updates';Name='Windows Update';Category='Updates';Kind='uri';Target='ms-settings:windowsupdate';Build=17763;Note='Windows Update öffnen. Es werden hier keine Updates gestartet.'}
 @{Id='UpdateHistory';Name='Updateverlauf';Category='Updates';Kind='uri';Target='ms-settings:windowsupdate-history';Build=17763;Note='Installationsverlauf von Windows Update öffnen.'}
 @{Id='Recovery';Name='Wiederherstellung';Category='Wiederherstellung';Kind='uri';Target='ms-settings:recovery';Build=17763;Note='Wiederherstellungsoptionen anzeigen. Ein Reset startet nur durch weitere Auswahl in Windows.'}
 @{Id='Storage';Name='Speicher';Category='System';Kind='uri';Target='ms-settings:storagesense';Build=17763;Note='Speichernutzung und Bereinigungsoptionen öffnen.'}
 @{Id='Startup';Name='Autostart-Apps';Category='System';Kind='uri';Target='ms-settings:startupapps';Build=17763;Note='Windows-Ansicht der Autostart-Apps öffnen.'}
 @{Id='Audio';Name='Lautstärkemixer';Category='Studio';Kind='uri';Target='ms-settings:apps-volume';Build=17763;Note='Ausgabe und Lautstärke für Anwendungen öffnen.'}
 @{Id='Privacy';Name='Mikrofonberechtigungen';Category='Studio';Kind='uri';Target='ms-settings:privacy-microphone';Build=17763;Note='Mikrofonzugriff für Apps prüfen.'}
 )|ForEach-Object {[pscustomobject]$_}
}
function Get-TGFPanelBuild {
 $build=(Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber
 $n=0;if(-not [int]::TryParse([string]$build,[ref]$n)){throw 'Windows-Build unbekannt.'}
 return $n
}
function Test-TGFPanelRegistration {
 $key=[Microsoft.Win32.Registry]::ClassesRoot.OpenSubKey('ms-settings')
 try {return [bool]$key}finally{if($key){$key.Dispose()}}
}
function Get-TGFPanelAvailability {
 param([Parameter(Mandatory)]$Panel)
 try {
  if((Get-TGFPanelBuild) -lt $Panel.Build){return @{Available=$false;Status='Windows-Version nicht unterstützt.'}}
  if($Panel.Kind -eq 'uri'){
   if(-not (Test-TGFPanelRegistration)){return @{Available=$false;Status='Windows-Einstellungen sind nicht registriert.'}}
   if(-not (Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('Windows')) 'explorer.exe') -PathType Leaf)){return @{Available=$false;Status='Windows-Explorer fehlt.'}}
   return @{Available=$true;Status='Windows-Einstellungen registriert. Die einzelne Seite kann editionsabhängig fehlen.'}
  }
  $sys=[Environment]::SystemDirectory
  $exe=if($Panel.Kind -eq 'msc'){'mmc.exe'}elseif($Panel.Kind -eq 'shell'){'explorer.exe'}elseif($Panel.Kind -eq 'cpl'){'control.exe'}else{$Panel.Target}
  $exePath=if($Panel.Kind -eq 'shell'){Join-Path ([Environment]::GetFolderPath('Windows')) 'explorer.exe'}else{Join-Path $sys $exe}
  if(-not (Test-Path -LiteralPath $exePath -PathType Leaf)){return @{Available=$false;Status='Windows-Programm fehlt.'}}
  if($Panel.Kind -in 'cpl','msc' -and -not (Test-Path -LiteralPath (Join-Path $sys $Panel.Target) -PathType Leaf)){return @{Available=$false;Status='Windows-Komponente fehlt.'}}
  return @{Available=$true;Status='Windows-Komponente vorhanden.'}
 }catch{return @{Available=$false;Status='Verfügbarkeit konnte nicht gelesen werden.'}}
}
function Find-TGFSystemPanels {
 param([string]$Query='', [string]$Category='Alle')
 $q=$Query.Trim()
 @(Get-TGFSystemPanelCatalog |Where-Object {
  ($Category -eq 'Alle' -or $_.Category -eq $Category) -and
  (-not $q -or ($_.Name+' '+$_.Category+' '+$_.Note).IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -ge 0)
 })
}
function Open-TGFSystemPanel {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Id,[switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 $hits=@(Get-TGFSystemPanelCatalog|Where-Object Id -ceq $Id)
 if($hits.Count -ne 1){throw 'Unbekanntes Ziel.'}
 $panel=$hits[0];$check=Get-TGFPanelAvailability $panel
 if(-not $check.Available){throw $check.Status}
 $sys=[Environment]::SystemDirectory
 $exe=if($panel.Kind -eq 'msc'){'mmc.exe'}elseif($panel.Kind -in 'shell','uri'){'explorer.exe'}elseif($panel.Kind -eq 'cpl'){'control.exe'}else{$panel.Target}
 $args=if($panel.Kind -in 'cpl','msc'){@((Join-Path $sys $panel.Target))}elseif($panel.Kind -in 'shell','uri'){@($panel.Target)}else{@()}
 $exePath=if($panel.Kind -in 'shell','uri'){Join-Path ([Environment]::GetFolderPath('Windows')) 'explorer.exe'}else{Join-Path $sys $exe}
 if($args.Count){Start-Process -FilePath $exePath -ArgumentList $args -ErrorAction Stop}
 else {Start-Process -FilePath $exePath -ErrorAction Stop}
 return @{Success=$true;Message='Windows-Ansicht wurde geöffnet.'}
}