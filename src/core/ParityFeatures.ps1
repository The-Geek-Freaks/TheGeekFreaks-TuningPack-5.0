#Requires -Version 5.1
foreach ($module in 'SystemPanels.ps1','WindowsFeatures.ps1','RegistryBackup.ps1','WindowsRepair.ps1') { . (Join-Path $PSScriptRoot $module) }
# Fixed feature dispatch. Upstream: https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/feature.json
$script:TGFParityPanels = [ordered]@{
 WPFPanelComputer='Computer'; WPFPanelControl='Control'; WPFPanelMouse='Mouse'; WPFPanelNetwork='Network'; WPFPanelPower='Power'; WPFPanelPrinter='Printer'; WPFPanelPrograms='Programs'; WPFPanelRegion='Region'; WPFPanelSecurity='Security'; WPFPanelSound='Sound'; WPFPanelSystem='Properties'; WPFPanelTimedate='DateTime'; WPFPanelFirewall='Firewall'; WPFPanelRestore='Restore'
}
$script:TGFParityEntries = [ordered]@{
 WPFPanelAutologin=@('Automatische Anmeldung','Öffnet die Windows-Benutzerkonten; TGF liest und speichert keine Zugangsdaten.','Niedrig',@())
 WPFFeatureInstall=@('Windows-Features','Ausgewählte Windows-Komponenten aktivieren; ein Neustart kann erforderlich sein.','Mittel',@('NetFx3','NetFx4-AdvSrvs','Microsoft-Hyper-V-All','HypervisorPlatform','Microsoft-Hyper-V-Tools-All','VirtualMachinePlatform','Microsoft-Windows-Subsystem-Linux','Containers-DisposableClientVM','MediaPlayback','WindowsMediaPlayer','LegacyComponents','DirectPlay','Printing-PrintToPDFServices-Features'))
 WPFFeaturenfs=@('NFS-Client','Windows-NFS-Clientkomponenten aktivieren. Authentifizierung und Benutzerzuordnung bleiben unverändert. Der Dienstneustart kann NFS-Verbindungen unterbrechen.','Mittel',@('Client','Client und Verwaltung','NFS-Konfiguration anzeigen','NFS-Dateimodus 755 ohne Rechteausweitung','NFS-Clientdienst neu starten'))
 WPFFeatureRegBackup=@('Windows-RegBack','Periodische Windows-Registrierungssicherung konfigurieren; Neustart kann nötig sein. Keine geprüfte Wiederherstellbarkeit garantiert.','Mittel',@('Aktivieren','Sicherung starten'))
 WPFFeatureEnableLegacyRecovery=@('Legacy-Startmenü aktivieren','Startmenü des aktuellen Windows-Starts ändern. Ein Neustart ist erforderlich; bei aktivem BitLocker kann der Wiederherstellungsschlüssel verlangt werden.','Hoch',@())
 WPFFeatureDisableLegacyRecovery=@('Legacy-Startmenü deaktivieren','Startmenü des aktuellen Windows-Starts ändern. Ein Neustart ist erforderlich; bei aktivem BitLocker kann der Wiederherstellungsschlüssel verlangt werden.','Hoch',@())
 WPFWinUtilSSHServer=@('OpenSSH-Server','OpenSSH installieren oder Dienst verwalten. Windows erstellt bei der Installation die aktivierte Firewallregel OpenSSH-Server-In-TCP. Der Dienst wird nicht automatisch gestartet.','Hoch',@('Status','Installieren','Dienst starten','Dienst stoppen'))
 WPFFixesNTPPool=@('Zeitdienst','Zeitdienststatus, bestätigter Dienststart, Synchronisierung oder NTP-Pool konfigurieren. Die Pool-Adresse wird durch Netzwerkanfragen kontaktiert. Domänen und Zeitdienst-Richtlinien werden nicht überschrieben.','Hoch',@('Status','Zeitdienst starten','Synchronisieren','NTP-Pool konfigurieren'))
 WPFFixesUpdate=@('Windows Update','Update-Dienste und Caches reparieren, Suche anstoßen, signierte Komponenten registrieren oder eigene BITS-Aufträge abbrechen. Die Onlinesuche und der Reparaturlauf nutzen das Netzwerk. Der Abbruch eigener BITS-Aufträge ist endgültig. Der Datastore enthält den Updateverlauf. Caches bleiben als umbenannte Ordner erhalten.','Hoch',@('Einstellungen','Dienste neu starten','Download-Cache zurücksetzen','Update-Datastore zurücksetzen','Update-Signaturcache zurücksetzen','Alte BITS-Warteschlange sichern','Altes Update-Protokoll sichern','WSUS-Clientkennungen zurücksetzen','Update-Suche starten','Update-Komponenten registrieren','Eigene BITS-Aufträge abbrechen','Lokalen Updatekatalog prüfen','WinHTTP-Proxy anzeigen','Update-Verlauf prüfen','Update-Neustartstatus prüfen','Download-Cache reparieren und Updates suchen'))
 WPFFixesNetwork=@('Netzwerk','Einstellungen, DNS-Cache leeren oder Winsock zurücksetzen. Winsock- und TCP/IP-Reset können Netzwerkzugriff unterbrechen, sind nicht automatisch rücknehmbar und benötigen Neustart.','Hoch',@('Einstellungen','DNS-Cache leeren','Winsock zurücksetzen','TCP/IP zurücksetzen','Winsock und TCP/IP zurücksetzen'))
 WPFFixesWinget=@('WinGet prüfen und reparieren','WinGet prüfen, mit vorhandenem Modul reparieren oder ohne Modul den App Installer für das aktuelle Konto neu registrieren. Die separate Online-Einrichtung lädt das geprüfte Microsoft-Paket.','Hoch',@('Diagnose','Reparieren','App Installer installieren oder aktualisieren'))
 WPFPanelDISM=@('Windows-Abbild und Systemdateien','DISM- und SFC-Prüfungen oder Reparaturen; Reparaturen können Windows Update nutzen.','Hoch',@('CheckHealth','ScanHealth','RestoreHealth','VerifyOnly','ScanNow'))
 WPFWinUtilInstallPSProfile=@('PowerShell-Profil installieren','Ergänzt das gewählte Profil um Start-TGF5 oder installiert das mitgelieferte CTT-Profil für PowerShell 7. Beide CTT-Varianten sichern das aktuelle Profil. CTT Lokal ergänzt einen Farb-Prompt. Kein automatischer Download.','Mittel',@('Windows PowerShell','PowerShell 7','CTT Offline (PowerShell 7)','CTT Lokal (PowerShell 7)'))
 WPFWinUtilUninstallPSProfile=@('PowerShell-Profil entfernen','Stellt das von TGF gesicherte ursprüngliche Profil wieder her; zwischenzeitliche Änderungen verhindern die Rücknahme.','Mittel',@('Windows PowerShell','PowerShell 7','CTT Offline (PowerShell 7)','CTT Lokal (PowerShell 7)'))
}
function Get-TGFParityFeatures {
 foreach($key in $script:TGFParityPanels.Keys){
  $panel=@(Get-TGFSystemPanelCatalog | Where-Object Id -CEQ $script:TGFParityPanels[$key])
  [pscustomobject]@{Key=$key;Title=[string]$panel[0].Name;Description=[string]$panel[0].Note;CanUndo=$false;Risk='Niedrig';Options=@()}
 }
 foreach($key in $script:TGFParityEntries.Keys){$e=$script:TGFParityEntries[$key];[pscustomobject]@{Key=$key;Title=$e[0];Description=$e[1];CanUndo=($key -in 'WPFFeatureInstall','WPFFeaturenfs','WPFFeatureRegBackup','WPFFixesNTPPool','WPFFixesUpdate','WPFFeatureEnableLegacyRecovery','WPFFeatureDisableLegacyRecovery','WPFWinUtilInstallPSProfile');Risk=$e[2];Options=@($e[3])}}
}
function Remove-TGFParitySnapshot {
 param([string]$Path,[string]$Expected)
 Test-TGFParityNoLink $Path
 $current=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop
 if($current -cne $Expected){throw 'Sicherung wurde zwischenzeitlich geändert und bleibt erhalten.'}
 Remove-Item -LiteralPath $Path -ErrorAction Stop
}
function Move-TGFParityUpdateDownload {
 $source=Join-Path $env:SystemRoot 'SoftwareDistribution\Download'
 Test-TGFParityNoLink $source
 $item=Get-Item -LiteralPath $source -Force -ErrorAction Stop
 if(-not $item.PSIsContainer){throw 'Windows-Update-Downloadordner ist kein Verzeichnis.'}
 $target=$source+'.TGF5.'+[guid]::NewGuid().ToString('N')
 if(Test-Path -LiteralPath $target){throw 'Ziel für Cache-Sicherung existiert bereits.'}
 [IO.Directory]::Move($source,$target)
 if((Test-Path -LiteralPath $source) -or -not (Test-Path -LiteralPath $target -PathType Container)){throw ('Cache-Verschiebung nicht eindeutig bestätigt; Quelle '+$source+' und Sicherungsziel '+$target+' prüfen.')}
 return $target
}
function Move-TGFParityUpdateComponent {
 param([ValidateSet('DataStore','Catroot2')][string]$Kind)
 $source=if($Kind -eq 'DataStore'){Join-Path $env:SystemRoot 'SoftwareDistribution\DataStore'}else{Join-Path $env:SystemRoot 'System32\catroot2'}
 Test-TGFParityNoLink $source
 $item=Get-Item -LiteralPath $source -Force -ErrorAction Stop
 if(-not $item.PSIsContainer){throw 'Windows-Update-Verzeichnis fehlt oder ist keine Dateiablage.'}
 $target=$source+'.TGF5.'+[guid]::NewGuid().ToString('N')
 if(Test-Path -LiteralPath $target){throw 'Sicherungsziel existiert bereits.'}
 [IO.Directory]::Move($source,$target)
 if((Test-Path -LiteralPath $source) -or -not (Test-Path -LiteralPath $target -PathType Container)){throw ('Verschiebung unklar. Quelle '+$source+' und Sicherungsziel '+$target+' prüfen.')}
 return $target
}
function ConvertFrom-TGFNetshBytes {
 param([byte[]]$Bytes,[int]$OemCodePage=[Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)
 # Redirected netsh output is UTF-8 on newer Windows 11 images and OEM on
 # older Windows 10 images. Decode the original bytes before matching the steps.
 if(!$Bytes.Length){return ''}
 try{return [Text.UTF8Encoding]::new($false,$true).GetString($Bytes).TrimStart([char]0xfeff)}
 catch [Text.DecoderFallbackException]{return [Text.Encoding]::GetEncoding($OemCodePage).GetString($Bytes)}
}
function Invoke-TGFParityIpResetNative {
 param([Parameter(Mandatory)][string]$ResetLog)
 # netsh writes its own per-step log in addition to the captured console transcript.
 if([IO.Path]::GetDirectoryName($ResetLog) -ine (Join-Path $env:LOCALAPPDATA 'TGF5\network-repair') -or
    [IO.Path]::GetFileName($ResetLog) -cnotmatch '^netsh-[a-f0-9]{32}\.txt$' -or
    (Test-Path -LiteralPath $ResetLog)){throw 'Ungültiges Ziel für das Windows-Protokoll.'}
 $exe=Join-Path ([Environment]::SystemDirectory) 'netsh.exe'
 $info=[Diagnostics.ProcessStartInfo]::new()
 $info.FileName=$exe;$info.Arguments='int ip reset "'+$ResetLog+'"';$info.UseShellExecute=$false;$info.CreateNoWindow=$true
 $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
 $process=[Diagnostics.Process]::new();$process.StartInfo=$info
 $stdout=[IO.MemoryStream]::new();$stderr=[IO.MemoryStream]::new()
 try{
  if(!$process.Start()){throw 'netsh konnte nicht gestartet werden.'}
  $readOut=$process.StandardOutput.BaseStream.CopyToAsync($stdout)
  $readErr=$process.StandardError.BaseStream.CopyToAsync($stderr)
  $process.WaitForExit()
  [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($readOut,$readErr))
  $output=(ConvertFrom-TGFNetshBytes $stdout.ToArray())+[Environment]::NewLine+(ConvertFrom-TGFNetshBytes $stderr.ToArray())
  return [pscustomobject]@{ExitCode=$process.ExitCode;Output=$output}
 }finally{$process.Dispose();$stdout.Dispose();$stderr.Dispose()}
}
function Invoke-TGFParityIpReset {
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5\network-repair'
 Test-TGFParityNoLink $dir
 [void][IO.Directory]::CreateDirectory($dir)
 Test-TGFParityNoLink $dir
 $log=Join-Path $dir ('tcpip-'+[guid]::NewGuid().ToString('N')+'.log')
 $stream=[IO.File]::Open($log,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{
  $nativeLog=Join-Path $dir ('netsh-'+[guid]::NewGuid().ToString('N')+'.txt')
  try{$r=Invoke-TGFParityIpResetNative -ResetLog $nativeLog;$text=[string]$r.Output}
  catch{$text='netsh konnte nicht vollständig ausgeführt werden: '+$_.Exception.Message;$r=[pscustomobject]@{ExitCode=-1}}
  $bytes=[Text.Encoding]::UTF8.GetBytes($text);$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)
 }finally{$stream.Dispose()}
 $hasOutput=-not [string]::IsNullOrWhiteSpace($text)
 $nativeText='';$nativeProblem=''
 try {
  if([IO.File]::Exists($nativeLog)){
   Test-TGFParityNoLink $nativeLog
   $nativeInfo=Get-Item -LiteralPath $nativeLog -Force -ErrorAction Stop
   if($nativeInfo.PSIsContainer -or $nativeInfo.Length -gt 1048576){throw 'Windows-Protokoll ist kein reguläres Protokoll bis 1 MiB.'}
   $nativeText=[IO.File]::ReadAllText($nativeLog)
  }else{$nativeProblem=' Windows-Protokoll fehlt; der Ablauf kann nicht vollständig bestätigt werden.'}
 }catch{$nativeProblem=' Windows-Protokoll konnte nicht sicher gelesen werden; der Ablauf kann nicht vollständig bestätigt werden.'}
 $allText=$text+[Environment]::NewLine+$nativeText
 $failed=$allText -match '(?i)\b(failed|error|denied|fehler|fehlgeschlagen|verweigert)\b'
 $logDetails=if([IO.File]::Exists($nativeLog)){' Windows-Protokoll: '+$nativeLog+'.'}else{''}
 $denied=if($allText -match '(?i)access\s+is\s+denied|zugriff\s+(?:wurde\s+)?verweigert'){' Windows meldet bei mindestens einem Schritt „Zugriff verweigert“; der Reset ist unvollständig. Windows-Berechtigungen und Protokoll prüfen.'}else{''}
  return [pscustomobject]@{Success=($r.ExitCode -eq 0 -and $hasOutput -and -not $failed -and -not $nativeProblem);Changed=$true;Message=('TCP/IP-Reset Exitcode '+$r.ExitCode+'.'+$denied+$nativeProblem+$logDetails+' Neustart kann erforderlich sein; ein funktionierendes Netzwerk ist nicht nachgewiesen. Vollständige Windows-Ausgabe auf Fehler prüfen: '+$log+'. '+$text)}
}
function Invoke-TGFParityNfsAdmin {
 param([switch]$Apply755)
 $exe=Join-Path ([Environment]::SystemDirectory) 'nfsadmin.exe'
 if(!(Test-Path -LiteralPath $exe -PathType Leaf)){throw 'NFS-Clientverwaltung fehlt. Zuerst Client und Verwaltung aktivieren.'}
 $argsList=@('client','localhost')
 if($Apply755){$argsList+=@('config','fileaccess=755')}
 $lines=@(& $exe @argsList 2>&1 |ForEach-Object {[string]$_})
 if($LASTEXITCODE -ne 0){throw "nfsadmin meldet Exitcode $LASTEXITCODE. $($lines -join ' ')"}
 return ($lines -join [Environment]::NewLine).Trim()
}
function ConvertFrom-TGFNfsAccess {
 param([string]$Text)
 $triples=[regex]::Matches($Text,'(?m):[ \t]*([r-][w-][x-])[ \t]*\r?$')
 if($triples.Count -ne 3){throw 'nfsadmin meldet keinen eindeutigen Dateimodus. Keine Änderung.'}
 $octal=foreach($part in $triples){
  $mode=$part.Groups[1].Value
  4*[int]($mode[0] -eq 'r')+2*[int]($mode[1] -eq 'w')+[int]($mode[2] -eq 'x')
 }
 return ($octal -join '')
}
function Get-TGFParityNfsConfiguration {
 if(Get-Command Get-NfsClientConfiguration -ErrorAction SilentlyContinue){
  $value=Get-NfsClientConfiguration -ErrorAction Stop
  if(!$value){throw 'NFS-Clientkonfiguration nicht verfügbar.'}
  return $value
 }
 $text=Invoke-TGFParityNfsAdmin
 return [pscustomobject]@{DefaultAccessMode=ConvertFrom-TGFNfsAccess $text;NativeText=$text}
}
function Get-TGFParityNfsStatus {
 $config=Get-TGFParityNfsConfiguration
 if($config.NativeText){return ("NFS-Dateimodus · "+$config.DefaultAccessMode+[Environment]::NewLine+$config.NativeText)}
 return (($config | Format-List * | Out-String).Trim())
}
function Invoke-TGFParityNfsMode755 {
 $current=Get-TGFParityNfsConfiguration
 $mode=[string]$current.DefaultAccessMode
 if($mode -notmatch '^[0-7]{3}$'){throw 'NFS-Dateimodus nicht eindeutig als drei Oktalziffern lesbar; keine Änderung.'}
 $original=[Convert]::ToInt32($mode,8);$target=[Convert]::ToInt32('755',8)
 if(($original -band $target) -ne $target){throw ('NFS-Modus '+$mode+' ist strenger als 755; Rechteausweitung wird blockiert.')}
 if($mode -eq '755'){return [pscustomobject]@{Success=$true;Message='NFS-Dateimodus ist bereits 755; keine Änderung.';Changed=$false}}
 $fresh=Get-TGFParityNfsConfiguration
 if([string]$fresh.DefaultAccessMode -cne $mode){throw 'NFS-Dateimodus wurde zwischenzeitlich geändert.'}
 try{
  if($current.NativeText){$null=Invoke-TGFParityNfsAdmin -Apply755}
  else{Set-NfsClientConfiguration -DefaultAccessMode 755 -Confirm:$false -ErrorAction Stop|Out-Null}
  $after=Get-TGFParityNfsConfiguration
 }
 catch{return [pscustomobject]@{Success=$false;Message=('NFS-Dateimodus nicht bestätigt; vorher '+$mode+'. Teiländerung möglich. '+$_.Exception.Message);Changed=$true}}
 if([string]$after.DefaultAccessMode -cne '755'){return [pscustomobject]@{Success=$false;Message=('NFS-Dateimodus nicht bestätigt; vorher '+$mode+', jetzt '+$after.DefaultAccessMode+'.');Changed=$true}}
 return [pscustomobject]@{Success=$true;Message=('NFS-Dateimodus von '+$mode+' auf 755 eingeschränkt. Keine neue Berechtigung erteilt; Authentifizierung und anonyme Identitäten unverändert. Eine automatische Rücknahme wäre eine Rechteausweitung.');Changed=$true}
}
function Test-TGFParityNfsIdle {
 $exe=Join-Path ([Environment]::SystemDirectory) 'mount.exe'
 if(!(Test-Path -LiteralPath $exe -PathType Leaf)){return $false}
 $output=@(& $exe 2>&1|ForEach-Object {([string]$_).Trim()}|Where-Object {$_})
 # Empty mount lists contain a localized column header and a line of dashes.
 return ($LASTEXITCODE -eq 0 -and $output.Count -eq 2 -and $output[0] -notmatch '[:\\]' -and $output[1] -match '^-{8,}$')
}
function Get-TGFParityNfsRestartBlock {
 $client=Get-Service -Name 'NfsClnt' -ErrorAction Stop
 $driver=Get-Service -Name 'NfsRdr' -ErrorAction Stop
 if($client.Status -ne 'Running' -or $driver.Status -ne 'Running'){return 'Client und NFS-Treiber müssen für einen Neustart bereits laufen.'}
 if(!$client.CanStop -or !$driver.CanStop){return 'Client oder Treiber kann gerade nicht beendet werden.'}
 $deps=@(@($client.DependentServices)+@($driver.DependentServices)|Where-Object {$_ -and $_.Name -ne 'NfsClnt' -and $_.Status -ne 'Stopped'})
 if($deps.Count){return 'Aktive abhängige Dienste verhindern den Neustart: '+($deps.Name -join ', ')}
 if(!(Test-TGFParityNfsIdle)){return 'NFS-Freigaben sind eingebunden oder der Zustand ist unklar. Prüfe die Verbindungen und trenne sie vor einem Neustart.'}
}
function Invoke-TGFParityNfsServiceRestart {
 $block=Get-TGFParityNfsRestartBlock
 if($block){return [pscustomobject]@{Success=$false;Message=$block;Changed=$false}}
 $failures=@()
 # NfsClnt can terminate immediately when started against an old NfsRdr.
 # Stop in dependency order. Always bring the driver back before the client.
 foreach($name in 'NfsClnt','NfsRdr'){
  try{
   Stop-Service -Name $name -ErrorAction Stop
   if((Get-Service -Name $name -ErrorAction Stop).Status -ne 'Stopped'){throw 'Gestoppter Zustand nicht bestätigt.'}
  }catch{$failures+="$name · $($_.Exception.Message)";break}
 }
 foreach($name in 'NfsRdr','NfsClnt'){
  try{
   if((Get-Service -Name $name -ErrorAction Stop).Status -ne 'Running'){Start-Service -Name $name -ErrorAction Stop}
   if((Get-Service -Name $name -ErrorAction Stop).Status -ne 'Running'){throw 'Wiederanlauf nicht bestätigt.'}
  }catch{$failures+="$name · $($_.Exception.Message)"}
 }
 if($failures.Count){return [pscustomobject]@{Success=$false;Message=('NFS-Neustart unvollständig. Dienststatus und NFS-Verbindungen prüfen. '+($failures -join ' '));Changed=$true}}
 return [pscustomobject]@{Success=$true;Message='NFS-Client und Treiber wurden neu gestartet. Beide laufen wieder.';Changed=$true}
}
function Get-TGFParityUpdateServiceStartMode {
 param([ValidateSet('bits','wuauserv')][string]$Name)
 $s=@(Get-CimInstance -ClassName Win32_Service -Filter "Name='$Name'" -ErrorAction Stop)
 if($s.Count -ne 1 -or $s[0].Name -ine $Name -or $s[0].StartMode -notin 'Auto','Manual','Disabled'){throw "Starttyp von $Name ist nicht eindeutig lesbar."}
 return [string]$s[0].StartMode
}
function Invoke-TGFParityUpdateRepair {
 $before=@{};$started=[Collections.Generic.List[string]]::new();$details=[Collections.Generic.List[string]]::new();$changed=$false;$success=$false;$errorText=''
 try{
  foreach($name in 'bits','wuauserv'){
   $service=Get-Service -Name $name -ErrorAction Stop;$status=[string]$service.Status
   $mode=Get-TGFParityUpdateServiceStartMode $name
   if($status -notin 'Running','Stopped'){throw "Dienst $name ist im Übergangszustand ($status)."}
   if($mode -eq 'Disabled'){throw "Dienst $name ist deaktiviert. Der Starttyp wird nicht geändert."}
   $before[$name]=@{Status=$status;Mode=$mode}
  }
  foreach($name in 'bits','wuauserv'){
   if([string](Get-Service -Name $name -ErrorAction Stop).Status -ne $before[$name].Status -or (Get-TGFParityUpdateServiceStartMode $name) -ne $before[$name].Mode){throw "Dienstzustand geändert: $name. Cache-Reparatur nicht gestartet."}
  }
  $changed=$true # A thrown cache operation can still have partially changed Windows.
  $cache=Invoke-TGFParityUpdateCacheReset -Kind Download
  $changed=([bool]$cache.Changed);$details.Add('Schritt 1: '+$cache.Message)
  if(!$cache.Success){throw 'Cache-Reparatur nicht abgeschlossen; Update-Suche nicht gestartet.'}
  foreach($name in 'bits','wuauserv'){
   $current=Get-Service -Name $name -ErrorAction Stop
   if([string]$current.Status -ne $before[$name].Status -or (Get-TGFParityUpdateServiceStartMode $name) -ne $before[$name].Mode){throw "Dienststatus abweichend: $name. Update-Suche nicht gestartet."}
  }
  # WUA search needs wuauserv; BITS is demand-started by Windows, not by this repair.
  if($before.wuauserv.Status -eq 'Stopped'){
   $started.Add('wuauserv');$changed=$true
   Start-Service -Name 'wuauserv' -ErrorAction Stop
   if([string](Get-Service -Name 'wuauserv' -ErrorAction Stop).Status -ne 'Running'){throw 'Dienst wuauserv konnte nicht bestätigt gestartet werden.'}
  }
  if([string](Get-Service -Name 'wuauserv' -ErrorAction Stop).Status -ne 'Running' -or (Get-TGFParityUpdateServiceStartMode 'wuauserv') -ne $before.wuauserv.Mode){throw 'Dienststatus abweichend: wuauserv. Update-Suche nicht gestartet.'}
  $bitsState=[string](Get-Service -Name 'bits' -ErrorAction Stop).Status;$bitsMode=Get-TGFParityUpdateServiceStartMode 'bits'
  if($bitsState -notin 'Running','Stopped' -or $bitsMode -eq 'Disabled'){throw 'BITS ist deaktiviert oder im Übergangszustand. Update-Suche nicht gestartet.'}
  if(($bitsState -ne $before.bits.Status -or $bitsMode -ne $before.bits.Mode) -and -not ($before.bits.Status -eq 'Stopped' -and $before.bits.Mode -eq 'Manual' -and $bitsMode -in 'Manual','Auto')){throw 'Dienststatus abweichend: bits. Update-Suche nicht gestartet.'}
  $scan=Invoke-TGFParityUpdateScan;$details.Add('Schritt 2: '+$scan.Message);$changed=$changed -or [bool]$scan.Changed
  if(!$scan.Success){throw 'Update-Suche nicht erfolgreich bestätigt.'}
  $success=$true
 }catch{$errorText=$_.Exception.Message;$success=$false}
 for($i=$started.Count-1;$i -ge 0;$i--){
  $name=$started[$i]
  try{
   $service=Get-Service -Name $name -ErrorAction Stop
   if((Get-TGFParityUpdateServiceStartMode $name) -ne $before[$name].Mode){throw 'Starttyp zwischenzeitlich geändert; kein Eingriff.'}
   if([string]$service.Status -eq 'Running'){Stop-Service -Name $name -ErrorAction Stop}
   elseif([string]$service.Status -ne 'Stopped'){throw "Übergangszustand $($service.Status); kein Eingriff."}
   if([string](Get-Service -Name $name -ErrorAction Stop).Status -ne 'Stopped'){throw 'Gestoppter Ausgangszustand nicht bestätigt.'}
  }catch{$success=$false;$errorText+=' Dienst '+$name+' nicht zurückgesetzt: '+$_.Exception.Message}
 }
 foreach($name in @($before.Keys)){
  try{
   $service=Get-Service -Name $name -ErrorAction Stop;$status=[string]$service.Status;$mode=Get-TGFParityUpdateServiceStartMode $name
   if($status -eq $before[$name].Status -and $mode -eq $before[$name].Mode){continue}
   if($name -eq 'bits' -and $before.bits.Status -eq 'Stopped' -and $before.bits.Mode -eq 'Manual' -and $status -in 'Running','Stopped' -and $mode -in 'Manual','Auto'){
    $details.Add("BITS: vorher $($before.bits.Status)/$($before.bits.Mode), jetzt $status/$mode. Windows oder eine andere Aktion kann den Dienstzustand geändert haben; TGF setzt ihn nicht zurück.")
    continue
   }
   throw "Status $status/$mode, erwartet $($before[$name].Status)/$($before[$name].Mode)."
  }
  catch{$success=$false;$errorText+=' Dienststatus abweichend: '+$name+' '+$_.Exception.Message}
 }
 if($errorText){$details.Add($errorText)}
 if($success){$details.Add('Dienstzustände und Starttypen geprüft; BITS wurde für die Suche nicht separat gestartet.')}
 return [pscustomobject]@{Success=$success;Message=($details -join [Environment]::NewLine);Changed=$changed}
}
function Test-TGFParityRegistryKeyHasContent {
 param([string]$Path)
 if(-not (Test-Path -LiteralPath $Path -ErrorAction Stop)){return $false}
 $key=Get-Item -LiteralPath $Path -ErrorAction Stop
 $names=@($key.GetValueNames())
 $named=@($names|Where-Object {$_ -ne ''})
 $defaultValue=if('' -in $names){$key.GetValue('')}else{$null}
 return ($named.Count -gt 0 -or -not [string]::IsNullOrEmpty([string]$defaultValue) -or @($key.GetSubKeyNames()).Count -gt 0)
}
function Invoke-TGFParityWsusIdentityReset {
 param([switch]$Undo)
 $computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
 if($computer.PartOfDomain){throw 'Domänencomputer: WSUS-Clientkennungen werden nicht verändert.'}
 foreach($path in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate','HKLM:\SOFTWARE\Microsoft\Provisioning\OMADM\Accounts'){
  if(Test-TGFParityRegistryKeyHasContent -Path $path){throw 'Windows-Update-Richtlinie oder MDM-Verwaltung vorhanden; Kennungen bleiben unverändert.'}
 }
 $path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate'
 $plan=@(foreach($name in 'AccountDomainSid','PingID','SusClientId'){@{Path=$path;Name=$name;Exists=$false}})
 if(-not $Undo -and (Test-TGFRegistryPlan $plan)){return [pscustomobject]@{Success=$true;Message='Die drei alten Clientkennungen sind bereits nicht vorhanden; keine Sicherung angelegt.';Changed=$false}}
 Invoke-TGFRegistryChange -Id 'TGF-PARITY-WSUS-ID' -Plan $plan -Undo:$Undo
 if(-not $Undo -and -not (Test-TGFRegistryPlan $plan)){throw 'Clientkennungen wurden nicht vollständig entfernt; Sicherung prüfen.'}
 return [pscustomobject]@{Success=$true;Message=$(if($Undo){'Gesicherte WSUS-Clientkennungen wurden wiederhergestellt.'}else{'Alte WSUS-Clientkennungen entfernt und gesichert. Windows kann sie erneut erzeugen; Update-Richtlinien bleiben unverändert.'});Changed=$true}
}
function New-TGFParityOnlineProcess { return New-Object Diagnostics.Process }
function Invoke-TGFParityOnlineScanProcess {
 param([ValidateRange(1,300)][int]$TimeoutSeconds=90)
 # Fixed child payload: default configured update service, online search only; no installation.
 $payload=@"
`$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new(`$false)
try {
 `$session=New-Object -ComObject Microsoft.Update.Session -ErrorAction Stop
 `$searcher=`$session.CreateUpdateSearcher();`$searcher.Online=`$true
 `$result=`$searcher.Search('IsInstalled=0 and IsHidden=0')
 `$warnings=@(foreach(`$w in `$result.Warnings){[pscustomobject]@{HResult=('0x'+([int]`$w.HResult).ToString('X8'));Message=[string]`$w.Message}});`$warnings=@(`$warnings|Select-Object -First 10)
 [pscustomobject]@{Kind='result';ResultCode=[int]`$result.ResultCode;Count=[int]`$result.Updates.Count;Warnings=`$warnings}|ConvertTo-Json -Compress -Depth 4
} catch {
 `$e=`$_.Exception;`$codes=@();`$detail=`$e.Message
 while(`$e){`$codes+=('0x'+([int]`$e.HResult).ToString('X8'));`$e=`$e.InnerException}
 [pscustomobject]@{Kind='error';Codes=`$codes;Detail=`$detail}|ConvertTo-Json -Compress -Depth 4
}
"@
 $childTokens=$null;$childErrors=$null
 [void][Management.Automation.Language.Parser]::ParseInput($payload,[ref]$childTokens,[ref]$childErrors)
 if($childErrors.Count){throw ('Interner Suchprozess hat ungültige Syntax: '+($childErrors.Message -join '; '))}
 $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($payload))
 $info=[Diagnostics.ProcessStartInfo]::new()
 $info.FileName=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
 $info.Arguments='-NoLogo -NoProfile -NonInteractive -EncodedCommand '+$encoded
 $info.UseShellExecute=$false;$info.CreateNoWindow=$true;$info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
 $info.StandardOutputEncoding=[Text.Encoding]::UTF8;$info.StandardErrorEncoding=[Text.Encoding]::UTF8
 $proc=New-TGFParityOnlineProcess;$proc.StartInfo=$info
 try{
  if(-not $proc.Start()){throw 'Prozess für Windows-Update-Suche konnte nicht gestartet werden.'}
  $outTask=$proc.StandardOutput.ReadToEndAsync();$errTask=$proc.StandardError.ReadToEndAsync()
  if(-not $proc.WaitForExit($TimeoutSeconds*1000)){
   $killError=$null
   try{$proc.Kill();if(-not $proc.WaitForExit(2000)){$killError='Prozessende nicht bestätigt.'}}catch{$killError=$_.Exception.Message}
   return [pscustomobject]@{TimedOut=$true;ExitCode=$null;Output='';ErrorText=$killError}
  }
  if(-not $outTask.Wait(2000) -or -not $errTask.Wait(2000)){return [pscustomobject]@{TimedOut=$false;ExitCode=$proc.ExitCode;Output='';ErrorText='Prozessausgabe nicht vollständig gelesen.'}}
  return [pscustomobject]@{TimedOut=$false;ExitCode=$proc.ExitCode;Output=[string]$outTask.Result;ErrorText=[string]$errTask.Result}
 }finally{$proc.Dispose()}
}
function Invoke-TGFParityBoundedOnlineScan {
 try{$child=Invoke-TGFParityOnlineScanProcess}catch{return [pscustomobject]@{Success=$false;Changed=$true;Message=('Update-Suche nicht vollständig bestätigt; Windows Update kann bereits im Hintergrund arbeiten. '+$_.Exception.Message)}}
 if($child.TimedOut){return [pscustomobject]@{Success=$false;Changed=$true;Message=('Update-Suche nach 90 Sekunden abgebrochen. Der eigene Suchprozess wurde beendet oder das Beenden angefordert; Windows Update kann noch im Hintergrund arbeiten. Keine Updates wurden von TGF installiert. '+$child.ErrorText)}}
 if($child.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace([string]$child.Output)){return [pscustomobject]@{Success=$false;Changed=$true;Message=('Suchprozess lieferte kein auswertbares Ergebnis. Exitcode '+$child.ExitCode+'. '+$child.ErrorText)}}
 try{$result=$child.Output|ConvertFrom-Json -ErrorAction Stop}catch{return [pscustomobject]@{Success=$false;Changed=$true;Message='Suchprozess lieferte ein ungültiges Ergebnis. Windows-Update-Status prüfen.'}}
 if($result.Kind -eq 'error'){
  $codes=@($result.Codes);$detail=[string]$result.Detail
  if('0x8024402C' -in $codes){$detail='Windows Update kann den Servernamen nicht auflösen oder über den konfigurierten Proxy nicht erreichen. Netzwerk, DNS und Proxy prüfen; es wurde nichts umgestellt.'}
  return [pscustomobject]@{Success=$false;Changed=$true;Message=('Update-Suche fehlgeschlagen ('+($codes -join ', ')+'): '+$detail)}
 }
 if($result.Kind -ne 'result' -or $null -eq $result.ResultCode -or $null -eq $result.Count -or [int]$result.Count -lt 0){return [pscustomobject]@{Success=$false;Changed=$true;Message='Suchprozess lieferte unvollständige Ergebnisdaten.'}}
 $warnings=@($result.Warnings|Where-Object {$null -ne $_}|ForEach-Object {[string]$_.HResult+' '+[string]$_.Message})
 if([int]$result.ResultCode -ne 2 -or $warnings.Count){return [pscustomobject]@{Success=$false;Changed=$true;Message=('Update-Suche nicht vollständig erfolgreich; Windows-Ergebniscode '+$result.ResultCode+', Treffer '+$result.Count+'. '+($warnings -join '; '))}}
 return [pscustomobject]@{Success=$true;Changed=$true;Message=('Online-Updatesuche abgeschlossen; verfügbare Einträge: '+$result.Count+'. Es wurden keine Updates installiert.')}
}
function Invoke-TGFParityUpdateScan {
 param([switch]$Offline)
 if(-not $Offline){return Invoke-TGFParityBoundedOnlineScan}
 try{
  $session=New-Object -ComObject Microsoft.Update.Session -ErrorAction Stop
  $searcher=$session.CreateUpdateSearcher()
  if($Offline){$searcher.Online=$false}
  $result=$searcher.Search("IsInstalled=0 and IsHidden=0")
  if($result.ResultCode -ne 2){return [pscustomobject]@{Success=$false;Message=('Update-Suche nicht vollständig erfolgreich; Windows-Ergebniscode '+$result.ResultCode+'.');Changed=$true}}
  if($Offline){return [pscustomobject]@{Success=$true;Message="Lokaler Updatekatalog · $($result.Updates.Count) ausstehende Einträge. Keine Onlinesuche, der Bestand kann veraltet sein.";Changed=$false}}
  return [pscustomobject]@{Success=$true;Message=('Update-Suche abgeschlossen; verfügbare Einträge: '+$result.Updates.Count+'. Es wurden keine Updates installiert.');Changed=$true}
 }catch{
  $exception=$_.Exception;$codes=@();$detail=$exception.Message
  while($exception){$codes+=('0x'+([int]$exception.HResult).ToString('X8'));$exception=$exception.InnerException}
  if('0x8024402C' -in $codes){$detail='Windows Update kann den Servernamen nicht auflösen oder über den konfigurierten Proxy nicht erreichen. Netzwerk, DNS und Proxy prüfen; es wurde nichts umgestellt.'}
  return [pscustomobject]@{Success=$false;Message=('Update-Suche fehlgeschlagen ('+($codes -join ', ')+'): '+$detail);Changed=$false}
 }
}
function Test-TGFParityDllExport {
 param([string]$Path)
 if(-not ('TGF.ParityExports' -as [type])){
  Add-Type -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace TGF {
 public static class ParityExports {
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr LoadLibraryExW(string path, IntPtr file, uint flags);
  [DllImport("kernel32.dll", CharSet=CharSet.Ansi, SetLastError=true)] static extern IntPtr GetProcAddress(IntPtr module, string name);
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool FreeLibrary(IntPtr module);
  public static bool HasRegisterExport(string path) {
   IntPtr module=LoadLibraryExW(path,IntPtr.Zero,1);
   if(module==IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
   try { return GetProcAddress(module,"DllRegisterServer")!=IntPtr.Zero; }
   finally { FreeLibrary(module); }
  }
 }
}
"@ -ErrorAction Stop
 }
 return [TGF.ParityExports]::HasRegisterExport($Path)
}
function Get-TGFParityUpdateHistory {
 $session=New-Object -ComObject Microsoft.Update.Session -ErrorAction Stop
 $searcher=$session.CreateUpdateSearcher()
 $total=[int]$searcher.GetTotalHistoryCount()
 if($total -lt 0){throw 'Windows-Update-Verlauf meldet eine ungültige Anzahl.'}
 if($total -eq 0){return [pscustomobject]@{Success=$true;Message='Windows Update meldet keinen Verlauf. Ein leerer Verlauf beweist keinen fehlerfreien Zustand.';Changed=$false}}
 $count=[Math]::Min(10,$total)
 $entries=@($searcher.QueryHistory(0,$count))
 if($entries.Count -ne $count){throw 'Windows-Update-Verlauf nicht vollständig gelesen.'}
 $lines=@(foreach($entry in $entries){
  $result=switch([int]$entry.ResultCode){2{'Erfolgreich'} 3{'Mit Fehlern'} 4{'Fehlgeschlagen'} 5{'Abgebrochen'} default{'Unbekannt'}}
  $code='0x'+([int]$entry.HResult).ToString('X8')
  '{0:yyyy-MM-dd HH:mm} | {1} | {2} | {3}' -f $entry.Date,$result,$code,[string]$entry.Title
 })
 return [pscustomobject]@{Success=$true;Message=('Letzte '+$count+' von '+$total+' Updateereignissen:'+[Environment]::NewLine+($lines -join [Environment]::NewLine));Changed=$false}
}
function Get-TGFParityUpdateRebootState {
 $state=New-Object -ComObject Microsoft.Update.SystemInfo -ErrorAction Stop
 if($null -eq $state.RebootRequired){throw 'Windows-Update-Neustartstatus nicht verfügbar.'}
 $message=if([bool]$state.RebootRequired){'Windows Update meldet einen ausstehenden Neustart.'}else{'Windows Update meldet derzeit keinen ausstehenden Neustart. Andere Komponenten können dennoch einen Neustart benötigen.'}
 return [pscustomobject]@{Success=$true;Message=$message;Changed=$false}
}
function Get-TGFParityWinHttpProxy {
 $r=Invoke-TGFParityNative -Executable 'netsh.exe' -Arguments @('winhttp','show','advproxy')
 if($r.ExitCode -eq 0 -and -not [string]::IsNullOrWhiteSpace([string]$r.Output)){return [pscustomobject]@{Success=$true;Message=('Erweiterte WinHTTP-Proxyeinstellung:'+[Environment]::NewLine+$r.Output);Changed=$false}}
 $r=Invoke-TGFParityNative -Executable 'netsh.exe' -Arguments @('winhttp','show','proxy')
 if($r.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace([string]$r.Output)){throw 'WinHTTP-Proxyeinstellung konnte nicht gelesen werden.'}
 return [pscustomobject]@{Success=$true;Message=('Erweiterte WinHTTP-Abfrage nicht verfügbar; einfache Proxyeinstellung:'+[Environment]::NewLine+$r.Output);Changed=$false}
}
function Invoke-TGFParityRegisterDll {
 param([string]$Path)
 $exe=Join-Path ([Environment]::SystemDirectory) 'regsvr32.exe'
 $p=Start-Process -FilePath $exe -ArgumentList @('/s',('"'+$Path+'"')) -Wait -PassThru -ErrorAction Stop
 return [int]$p.ExitCode
}
function Test-TGFParityWuApiCom {
 $session=$null;$searcher=$null
 try{
  $session=New-Object -ComObject Microsoft.Update.Session -ErrorAction Stop
  $searcher=$session.CreateUpdateSearcher()
  if(!$searcher){throw 'UpdateSearcher nicht verfügbar.'}
  return 'WUA-COM-Sitzung und Suchobjekt lassen sich erstellen; eine Updatesuche wurde nicht durchgeführt.'
 }catch{return ('WUA-COM-Test fehlgeschlagen: '+$_.Exception.Message)}
 finally{
  if($searcher -and [Runtime.InteropServices.Marshal]::IsComObject($searcher)){[void][Runtime.InteropServices.Marshal]::ReleaseComObject($searcher)}
  if($session -and [Runtime.InteropServices.Marshal]::IsComObject($session)){[void][Runtime.InteropServices.Marshal]::ReleaseComObject($session)}
 }
}
function Test-TGFParityWuApiReady {
 # Prove the registered COM interface works before touching this protected component.
 $session=$null;$searcher=$null
 try{
  $session=New-Object -ComObject Microsoft.Update.Session -ErrorAction Stop
  $searcher=$session.CreateUpdateSearcher()
  $count=$searcher.GetTotalHistoryCount()
  return ($count -is [int] -and $count -ge 0)
 }catch{return $false}
 finally{
  if($searcher -and [Runtime.InteropServices.Marshal]::IsComObject($searcher)){[void][Runtime.InteropServices.Marshal]::ReleaseComObject($searcher)}
  if($session -and [Runtime.InteropServices.Marshal]::IsComObject($session)){[void][Runtime.InteropServices.Marshal]::ReleaseComObject($session)}
 }
}
function Invoke-TGFParityRegisterUpdateDlls {
 $workingApi=$false
 $names=@('atl.dll','urlmon.dll','mshtml.dll','shdocvw.dll','browseui.dll','jscript.dll','vbscript.dll','scrrun.dll','msxml.dll','msxml3.dll','msxml6.dll','actxprxy.dll','softpub.dll','wintrust.dll','dssenh.dll','rsaenh.dll','gpkcsp.dll','sccbase.dll','slbcsp.dll','cryptdlg.dll','oleaut32.dll','ole32.dll','shell32.dll','initpki.dll','wuapi.dll','wuaueng.dll','wuaueng1.dll','wucltui.dll','wups.dll','wups2.dll','wuweb.dll','qmgr.dll','qmgrprxy.dll','wucltux.dll','muweb.dll','wuwebv.dll')
 $ok=0;$missing=0;$attempts=0;$skipped=[Collections.Generic.List[string]]::new();$failed=[Collections.Generic.List[string]]::new()
 foreach($name in $names){
  $path=Join-Path ([Environment]::SystemDirectory) $name
  if(-not (Test-Path -LiteralPath $path -PathType Leaf)){$missing++;continue}
  try{
   Test-TGFParityNoLink $path
   $signature=Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
   if($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '(?i)(^|,\s*)O=Microsoft Corporation(,|$)'){throw 'Signatur nicht eindeutig Microsoft.'}
   if(-not (Test-TGFParityDllExport -Path $path)){$skipped.Add($name);continue}
   if($name -eq 'wuapi.dll' -and (Test-TGFParityWuApiReady)){$workingApi=$true;continue}
   $attempts++;$code=Invoke-TGFParityRegisterDll -Path $path
   if($code -ne 0){throw ('Exitcode '+$code)}
   $ok++
  }catch{$failed.Add($name+': '+$_.Exception.Message)}
 }
 $diagnosis=if($workingApi){' wuapi.dll war bereits registriert. Die Windows-Update-API hat den lokalen Verlauf gelesen. Keine erneute Registrierung dieser DLL.'}else{''}
 if(@($failed|Where-Object {$_ -match '^wuapi\.dll:'}).Count){
  $diagnosis=' '+(Test-TGFParityWuApiCom)+' Die wuapi-Registrierung bleibt als fehlgeschlagen ausgewiesen. regsvr32 /s liefert hier keinen detaillierten HRESULT; keine Ursache aus dem Prozess-Exitcode ableiten.'
 }
 return [pscustomobject]@{Success=(($ok -gt 0 -or $workingApi) -and $failed.Count -eq 0);Changed=($attempts -gt 0);Message=('Registrierung: '+$ok+' erfolgreich, '+$missing+' nicht vorhanden, '+$skipped.Count+' ohne DllRegisterServer übersprungen ('+($skipped -join ', ')+'), '+$failed.Count+' fehlgeschlagen. '+($failed -join '; ')+'. Ein funktionierendes Update ist damit nicht bewiesen.'+$diagnosis)}
}
function Invoke-TGFParityBitsCancel {
 $jobs=@(Get-BitsTransfer -ErrorAction Stop)
 if(-not $jobs.Count){return [pscustomobject]@{Success=$true;Message='Keine BITS-Aufträge des aktuellen Benutzers vorhanden.';Changed=$false}}
 $ids=@($jobs|ForEach-Object {[string]$_.JobId})
 $done=0
 try{foreach($job in $jobs){Remove-BitsTransfer -BitsJob $job -Confirm:$false -ErrorAction Stop;$done++}}
 catch{return [pscustomobject]@{Success=$false;Message=('BITS-Abbruch unvollständig: '+$done+' von '+$jobs.Count+' Aufträgen verarbeitet. '+$_.Exception.Message);Changed=($done -gt 0)}}
 $left=@(Get-BitsTransfer -ErrorAction Stop|Where-Object {[string]$_.JobId -in $ids})
 return [pscustomobject]@{Success=($left.Count -eq 0);Message=('BITS-Aufträge dieses Benutzers: '+$jobs.Count+' bearbeitet, '+$left.Count+' davon noch vorhanden. Abgebrochene Übertragungen sind nicht automatisch wiederherstellbar.');Changed=($done -gt 0)}
}
function Move-TGFParityLegacyBitsQueue {
 $base=Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'Microsoft\Network\Downloader'
 Test-TGFParityNoLink $base
 if(-not (Test-Path -LiteralPath $base -PathType Container)){return 'Kein alter BITS-Warteschlangenordner vorhanden'}
 $files=@(Get-ChildItem -LiteralPath $base -Filter 'qmgr*.dat' -File -Force -ErrorAction Stop)
 if(-not $files.Count){return 'Keine alten qmgr-DAT-Dateien vorhanden'}
 foreach($file in $files){if($file.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfte BITS-Warteschlangendatei gefunden; Vorgang gestoppt.'}}
 $moved=[Collections.Generic.List[string]]::new()
 foreach($file in $files){
  $target=$file.FullName+'.TGF5.'+[guid]::NewGuid().ToString('N')
  try{[IO.File]::Move($file.FullName,$target);if(-not (Test-Path -LiteralPath $target -PathType Leaf)){throw 'Sicherungsdatei fehlt.'};$moved.Add($target)}
  catch{throw ('BITS-Warteschlange teilweise verschoben. Bereits erhalten: '+($moved -join ', ')+'. Ziel prüfen: '+$target+'. '+$_.Exception.Message)}
 }
 return ($moved -join ', ')
}
function Move-TGFParityLegacyUpdateLog {
 $source=Join-Path $env:SystemRoot 'WindowsUpdate.log'
 Test-TGFParityNoLink $source
 if(-not (Test-Path -LiteralPath $source -PathType Leaf)){return [pscustomobject]@{Success=$true;Message='Kein altes WindowsUpdate.log vorhanden.';Changed=$false}}
 $target=$source+'.TGF5.'+[guid]::NewGuid().ToString('N')
 [IO.File]::Move($source,$target)
 if(-not (Test-Path -LiteralPath $target -PathType Leaf)){throw ('Protokollverschiebung nicht bestätigt; Ziel prüfen: '+$target)}
 return [pscustomobject]@{Success=$true;Message=('Altes Update-Protokoll erhalten unter '+$target+'.');Changed=$true}
}
function Invoke-TGFParityUpdateCacheReset {
 param([ValidateSet('Download','DataStore','Catroot2','Qmgr')][string]$Kind='Download')
 $services=if($Kind -eq 'Catroot2'){@('bits','wuauserv','cryptsvc')}else{@('bits','wuauserv')}
 $before=@(foreach($name in $services){Get-Service -Name $name -ErrorAction Stop})
 if(@($before|Where-Object {$_.Status -notin 'Running','Stopped'}).Count){throw 'Update-Dienste befinden sich im Übergangszustand.'}
 $originalStates=@{};foreach($service in $before){$originalStates[[string]$service.Name]=[string]$service.Status}
 if($Kind -eq 'Catroot2'){
  $crypt=@($before|Where-Object Name -eq 'cryptsvc')[0]
  if($crypt.Status -eq 'Running'){
   $blocking=@($crypt.DependentServices|Where-Object {$null -ne $_ -and $_.Status -ne 'Stopped'}|ForEach-Object {[string]$_.Name})
   if($blocking.Count){throw ('Signaturcache unverändert: cryptsvc hat aktive abhängige Dienste ('+($blocking -join ', ')+'). Sicherheitsdienste werden nicht gestoppt.')}
  }
 }
 $stopped=[Collections.Generic.List[string]]::new();$retained=$null;$errorText=$null
 try{
  foreach($service in $before){
   $fresh=Get-Service -Name $service.Name -ErrorAction Stop
   if($fresh.Status -ne $service.Status){throw ('Dienstzustand geändert: '+$service.Name)}
   if($service.Status -eq 'Running'){$stopped.Add([string]$service.Name);Stop-Service -Name $service.Name -ErrorAction Stop;if((Get-Service -Name $service.Name -ErrorAction Stop).Status -ne 'Stopped'){throw ('Dienst nicht gestoppt: '+$service.Name)}}
  }
  $retained=if($Kind -eq 'Download'){Move-TGFParityUpdateDownload}elseif($Kind -eq 'Qmgr'){Move-TGFParityLegacyBitsQueue}else{Move-TGFParityUpdateComponent -Kind $Kind}
 }catch{$errorText=$_.Exception.Message}
 foreach($name in $stopped){try{Start-Service -Name $name -ErrorAction Stop;if((Get-Service -Name $name -ErrorAction Stop).Status -ne 'Running'){throw 'Nicht gestartet.'}}catch{$errorText+=(' Dienst '+$name+' nicht wieder angelaufen: '+$_.Exception.Message)}}
 foreach($name in $services){
  try{$current=Get-Service -Name $name -ErrorAction Stop;if([string]$current.Status -ne $originalStates[$name]){$errorText+=(' Dienst '+$name+' hat jetzt Status '+$current.Status+' statt '+$originalStates[$name]+'; kein zusätzlicher Eingriff.')}}
  catch{$errorText+=(' Dienstzustand '+$name+' nicht prüfbar: '+$_.Exception.Message)}
 }
 if($errorText){return [pscustomobject]@{Success=$false;Message=('Update-Cache-Rücksetzung unvollständig. Erhaltener Ordner: '+$(if($retained){$retained}else{'nicht bestätigt'})+'. '+$errorText);Changed=($stopped.Count -gt 0 -or $null -ne $retained)}}
 if($Kind -eq 'Qmgr' -and $retained -match '^Kein'){return [pscustomobject]@{Success=$true;Message=($retained+'. Ursprünglich laufende Dienste wurden wieder gestartet.');Changed=($stopped.Count -gt 0)}}
 return [pscustomobject]@{Success=$true;Message=('Update-Cache gesichert unter '+$retained+'. Ursprünglich laufende Dienste wurden wieder gestartet. Die Updatefunktion ist damit nicht bewiesen; Sicherungen werden nicht automatisch gelöscht.');Changed=$true}
}
function Get-TGFParityProfilePaths {
 param([string]$Option)
 if($Option -notin 'Windows PowerShell','PowerShell 7'){throw 'Bitte Windows PowerShell oder PowerShell 7 auswählen.'}
 $folder=if($Option -eq 'Windows PowerShell'){'WindowsPowerShell'}else{'PowerShell'}
 $leaf=if($Option -eq 'Windows PowerShell'){'winps'}else{'pwsh7'}
 $documents=[Environment]::GetFolderPath('MyDocuments')
 if(-not $documents){throw 'Dokumentenordner nicht verfügbar.'}
 [pscustomobject]@{Profile=(Join-Path (Join-Path $documents $folder) 'Microsoft.PowerShell_profile.ps1');Snapshot=(Join-Path $script:Config.BackupPath ('TGF-PARITY-PROFILE-'+$leaf+'.json'));Exe=(Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'TGF5.exe')}
}
function Test-TGFParityNoLink {
 param([string]$Path)
 $part=[IO.Path]::GetFullPath($Path)
 while($part){if(Test-Path -LiteralPath $part){$item=Get-Item -LiteralPath $part -Force -ErrorAction Stop;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw ('Verknüpfter Pfad nicht erlaubt: '+$part)}};$parent=Split-Path -Parent $part;if(-not $parent -or $parent -eq $part){break};$part=$parent}
}
function Get-TGFParityBytesHash {
 param([byte[]]$Bytes)
 $hash=[Security.Cryptography.SHA256]::Create()
 try{([BitConverter]::ToString($hash.ComputeHash($Bytes))).Replace('-','')}finally{$hash.Dispose()}
}
function Invoke-TGFParityProfileChange {
 param([string]$Option,[switch]$Undo)
 Invoke-TGFSerialized {
  $paths=Get-TGFParityProfilePaths $Option
  Test-TGFParityNoLink $paths.Profile;Test-TGFParityNoLink $paths.Snapshot
  if($Undo){
   $item=Get-Item -LiteralPath $paths.Snapshot -Force -ErrorAction Stop
   if($item.Length -gt 16777216){throw 'Profilsicherung zu groß.'}
   $snapshotText=Get-Content -LiteralPath $paths.Snapshot -Raw -Encoding UTF8 -ErrorAction Stop
   $snap=$snapshotText|ConvertFrom-Json -ErrorAction Stop
   if($snap.Version -ne 1 -or $snap.Profile -cne $paths.Profile -or $snap.Existed -isnot [bool] -or $snap.Hash -notmatch '^[A-F0-9]{64}$'){throw 'Profilsicherung ungültig.'}
   if(-not (Test-Path -LiteralPath $paths.Profile -PathType Leaf)){throw 'Profil wurde entfernt; Rücknahme gestoppt.'}
   $stream=[IO.File]::Open($paths.Profile,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
   try{
    if($stream.Length -gt 8388608){throw 'Profil zu groß.'};$current=New-Object byte[] ([int]$stream.Length);$read=$stream.Read($current,0,$current.Length);if($read -ne $current.Length){throw 'Profil nicht vollständig lesbar.'}
    if((Get-TGFParityBytesHash $current) -cne $snap.Hash){throw 'Profil wurde zwischenzeitlich geändert; Rücknahme gestoppt.'}
    $original=[Convert]::FromBase64String([string]$snap.Original)
    $stream.Position=0;$stream.SetLength(0);$stream.Write($original,0,$original.Length);$stream.Flush($true)
   }finally{$stream.Dispose()}
   if(-not $snap.Existed){Remove-Item -LiteralPath $paths.Profile -ErrorAction Stop}
   if($snap.Existed -and (Get-TGFParityBytesHash ([IO.File]::ReadAllBytes($paths.Profile))) -cne (Get-TGFParityBytesHash $original)){throw 'Ursprüngliches Profil wurde nicht bestätigt; Sicherung bleibt erhalten.'}
   try{Remove-TGFParitySnapshot -Path $paths.Snapshot -Expected $snapshotText}catch{return [pscustomobject]@{Success=$false;Message=('Profil wiederhergestellt, aber Sicherung bleibt erhalten: '+$_.Exception.Message);Changed=$true}}
   return [pscustomobject]@{Success=$true;Message='Ursprüngliches Profil wiederhergestellt und eigene Sicherung freigegeben.';Changed=$true}
  }
  Test-TGFParityNoLink $paths.Exe
  if(-not (Test-Path -LiteralPath $paths.Exe -PathType Leaf)){throw 'Lokales TGF5.exe fehlt; keine Profiländerung.'}
  $hasSnapshot=Test-Path -LiteralPath $paths.Snapshot
  $parent=Split-Path -Parent $paths.Profile
  if(-not (Test-Path -LiteralPath $parent)){[void][IO.Directory]::CreateDirectory($parent)}
  Test-TGFParityNoLink $paths.Profile
  $existed=Test-Path -LiteralPath $paths.Profile -PathType Leaf
  $mode=if($existed){[IO.FileMode]::Open}else{[IO.FileMode]::CreateNew}
  $stream=[IO.File]::Open($paths.Profile,$mode,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
  try{
   if($stream.Length -gt 8388608){throw 'Profil zu groß.'};$original=New-Object byte[] ([int]$stream.Length);$read=$stream.Read($original,0,$original.Length);if($read -ne $original.Length){throw 'Profil nicht vollständig lesbar.'}
   if(@($original | Where-Object {$_ -eq 0}).Count){throw 'UTF-16- oder Binärprofil wird nicht automatisch geändert.'}
   $exe64=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($paths.Exe))
   $exeHash=Get-TGFParityBytesHash ([IO.File]::ReadAllBytes($paths.Exe))
   $block="`r`n# TGF5 managed profile begin`r`nfunction global:Start-TGF5 { `$p = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('$exe64')); if ((Get-FileHash -LiteralPath `$p -Algorithm SHA256).Hash -ne '$exeHash') { throw 'TGF5.exe wurde geändert; Profil neu einrichten.' }; & `$p }`r`n# TGF5 managed profile end`r`n"
   $append=[Text.Encoding]::ASCII.GetBytes($block)
   $combined=New-Object byte[] ($original.Length+$append.Length);[Array]::Copy($original,0,$combined,0,$original.Length);[Array]::Copy($append,0,$combined,$original.Length,$append.Length)
   $snap=[pscustomobject]@{Version=1;Profile=$paths.Profile;Existed=$existed;Original=[Convert]::ToBase64String($original);Hash=(Get-TGFParityBytesHash $combined)}
   if($hasSnapshot){
    $previous=Get-Content -LiteralPath $paths.Snapshot -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
    if($previous.Version -ne 1 -or $previous.Profile -cne $snap.Profile -or $previous.Existed -ne $snap.Existed -or $previous.Original -cne $snap.Original -or $previous.Hash -cne $snap.Hash){throw 'Bestehende Profilsicherung passt nicht zum Ausgangszustand; nichts überschrieben.'}
   }else{
    $bytes=[Text.Encoding]::UTF8.GetBytes(($snap|ConvertTo-Json -Compress))
    $save=[IO.File]::Open($paths.Snapshot,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$save.Write($bytes,0,$bytes.Length);$save.Flush($true)}finally{$save.Dispose()}
   }
   $stream.Position=0;$stream.SetLength(0);$stream.Write($combined,0,$combined.Length);$stream.Flush($true)
  }finally{$stream.Dispose()}
  if((Get-TGFParityBytesHash ([IO.File]::ReadAllBytes($paths.Profile))) -cne $snap.Hash){throw 'Profil nicht vollständig bestätigt; Sicherung bleibt erhalten.'}
  return [pscustomobject]@{Success=$true;Message='Lokale TGF-Version im Profil ergänzt. Start-TGF5 startet nur nach explizitem Aufruf; Sicherung vorhanden.';Changed=$true}
 }
}
function Get-TGFParityBcdObject {
 $open=Invoke-CimMethod -Namespace root/wmi -ClassName BcdStore -MethodName OpenStore -Arguments @{File=''} -ErrorAction Stop
 if(-not $open.ReturnValue -or -not $open.Store){throw 'BCD-Systemspeicher konnte nicht geöffnet werden.'}
 $obj=Invoke-CimMethod -InputObject $open.Store -MethodName OpenObject -Arguments @{Id='{fa926493-6f1c-4193-a414-58f0b2456d1e}'} -ErrorAction Stop
 if(-not $obj.ReturnValue -or -not $obj.Object){throw 'Aktueller Windows-Starteintrag nicht lesbar.'}
 return $obj.Object
}
function Get-TGFParityBcdState {
 $obj=Get-TGFParityBcdObject
 $types=Invoke-CimMethod -InputObject $obj -MethodName EnumerateElementTypes -ErrorAction Stop
 if(-not $types.ReturnValue){throw 'BCD-Elemente nicht lesbar.'}
 $exists=([uint32]0x250000c2 -in $types.Types)
 $value=$null
 if($exists){$result=Invoke-CimMethod -InputObject $obj -MethodName GetElement -Arguments @{Type=[uint32]0x250000c2} -ErrorAction Stop;if(-not $result.ReturnValue -or $null -eq $result.Element.Integer){throw 'BCD-Menüwert nicht lesbar.'};$value=[uint64]$result.Element.Integer;if($value -notin 0,1){throw 'Unbekannter BCD-Menüwert.'}}
 [pscustomobject]@{Id=[string]$obj.Id;Exists=$exists;Value=$value}
}
function Set-TGFParityBcdState {
 param($State)
 $obj=Get-TGFParityBcdObject
 if([string]$obj.Id -ine [string]$State.Id){throw 'Aktueller Starteintrag wurde gewechselt.'}
 $result=if($State.Exists){Invoke-CimMethod -InputObject $obj -MethodName SetIntegerElement -Arguments @{Type=[uint32]0x250000c2;Integer=[uint64]$State.Value} -ErrorAction Stop}else{Invoke-CimMethod -InputObject $obj -MethodName DeleteElement -Arguments @{Type=[uint32]0x250000c2} -ErrorAction Stop}
 if(-not $result.ReturnValue){throw 'BCD-Änderung wurde abgelehnt.'}
 $after=Get-TGFParityBcdState
 if($after.Id -ine $State.Id -or $after.Exists -ne $State.Exists -or ($after.Exists -and $after.Value -ne $State.Value)){throw 'BCD-Rücklesen fehlgeschlagen; Sicherung bleibt erhalten.'}
}
function Invoke-TGFParityBcdChange {
 param([int]$Target,[switch]$Undo)
 Invoke-TGFSerialized {
  $file=Join-Path $script:Config.BackupPath 'TGF-PARITY-BCD.json'
  Test-TGFParityNoLink $file
  $before=Get-TGFParityBcdState
  if($Undo){
   $item=Get-Item -LiteralPath $file -Force -ErrorAction Stop
   if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'BCD-Sicherung ist ein Link.'}
   $snapshotText=Get-Content -LiteralPath $file -Raw -Encoding UTF8 -ErrorAction Stop
   $saved=$snapshotText|ConvertFrom-Json -ErrorAction Stop
   if($saved.Version -ne 1 -or $saved.Id -ine $before.Id -or $saved.Target -notin 0,1 -or $saved.Exists -isnot [bool] -or ($saved.Exists -and $saved.Value -notin 0,1)){throw 'BCD-Sicherung ungültig oder Starteintrag gewechselt.'}
   if(-not $before.Exists -or $before.Value -ne $saved.Target){throw 'BCD-Menüwert wurde zwischenzeitlich geändert; Rücknahme gestoppt.'}
   Set-TGFParityBcdState $saved
   try{Remove-TGFParitySnapshot -Path $file -Expected $snapshotText}catch{return [pscustomobject]@{Success=$false;Message=('BCD wiederhergestellt, aber Sicherung bleibt erhalten: '+$_.Exception.Message);Changed=$true}}
   return [pscustomobject]@{Success=$true;Message='Ursprünglicher BCD-Menüwert wiederhergestellt und eigene Sicherung freigegeben. Neustart erforderlich.';Changed=$true}
  }
  if($before.Exists -and $before.Value -eq $Target){return [pscustomobject]@{Success=$true;Message='BCD-Menüwert bereits gesetzt; keine Sicherung angelegt.';Changed=$false}}
  $record=[pscustomobject]@{Version=1;Id=$before.Id;Exists=$before.Exists;Value=$before.Value;Target=$Target}
  if(Test-Path -LiteralPath $file){
   $previous=Get-Content -LiteralPath $file -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
   if($previous.Version -ne 1 -or $previous.Id -ine $record.Id -or $previous.Exists -isnot [bool] -or $previous.Exists -ne $record.Exists -or ($record.Exists -and $previous.Value -ne $record.Value) -or $previous.Target -ne $Target){throw 'Bestehende BCD-Sicherung passt nicht zum Ausgangszustand; nichts überschrieben.'}
  }else{
   $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress))
   $stream=[IO.File]::Open($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
  }
  $fresh=Get-TGFParityBcdState
  if($fresh.Id -ine $before.Id -or $fresh.Exists -ne $before.Exists -or ($fresh.Exists -and $fresh.Value -ne $before.Value)){throw 'BCD wurde zwischenzeitlich geändert; Sicherung bleibt erhalten.'}
  try{Set-TGFParityBcdState ([pscustomobject]@{Id=$before.Id;Exists=$true;Value=$Target})}catch{throw ('BCD-Änderung unvollständig; Sicherung bleibt erhalten. '+$_.Exception.Message)}
  return [pscustomobject]@{Success=$true;Message='BCD-Menüwert bestätigt. Neustart erforderlich; Sicherung zur Rücknahme bleibt erhalten.';Changed=$true}
 }
}
function Get-TGFParityServiceStatusLabel {
 param($Status)
 switch ([string]$Status) {
  'Stopped' {'Gestoppt'}
  'Running' {'Wird ausgeführt'}
  'StartPending' {'Start wird ausgeführt'}
  'StopPending' {'Beenden wird ausgeführt'}
  'Paused' {'Angehalten'}
  'PausePending' {'Anhalten wird ausgeführt'}
  'ContinuePending' {'Fortsetzen wird ausgeführt'}
  default {'Unbekannt ('+[string]$Status+')'}
 }
}
function Remove-TGFParityNtpSnapshot {
 param([array]$Plan)
 $path=Join-Path $script:Config.BackupPath 'TGF-PARITY-NTP.clixml'
 Test-TGFParityNoLink $path
 $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($item.PSIsContainer -or $item.Length -gt 1048576){throw 'NTP-Sicherung ungültig.'}
 $hash=(Get-TGFParityBytesHash ([IO.File]::ReadAllBytes($path)))
 $saved=@(Import-Clixml -LiteralPath $path -ErrorAction Stop)
 if($saved.Count -ne $Plan.Count){throw 'NTP-Sicherung enthält unerwartete Einträge.'}
 for($i=0;$i -lt $Plan.Count;$i++){if($saved[$i].Path -ine $Plan[$i].Path -or $saved[$i].Name -ine $Plan[$i].Name){throw 'NTP-Sicherung betrifft andere Werte.'}}
 if(-not (Test-TGFRegistryPlan $saved)){throw 'Ursprüngliche Zeitdienstwerte nicht vollständig wiederhergestellt.'}
 Test-TGFParityNoLink $path
 if((Get-TGFParityBytesHash ([IO.File]::ReadAllBytes($path))) -cne $hash){throw 'NTP-Sicherung wurde zwischenzeitlich geändert.'}
 Remove-Item -LiteralPath $path -ErrorAction Stop
}
function Invoke-TGFParityNative {
 param([ValidateSet('netsh.exe','w32tm.exe')][string]$Executable,[string[]]$Arguments)
 $path=Join-Path ([Environment]::SystemDirectory) $Executable
 $output=@(& $path @Arguments 2>&1 | ForEach-Object {[string]$_})
 [pscustomobject]@{ExitCode=$LASTEXITCODE;Output=($output -join [Environment]::NewLine)}
}
function Get-TGFParityFeatureIds {
 param([string]$Key,[string]$Option)
 $ids=if($Key -eq 'WPFFeaturenfs'){if($Option -eq 'Client'){@('ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure')}else{@('ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure','NFS-Administration')}}else{switch($Option){'WindowsMediaPlayer'{@('MediaPlayback',$Option)} 'DirectPlay'{@('LegacyComponents',$Option)} default {@($Option)}}}
 Resolve-TGFFeatureSelection -Ids $ids
}
function Format-TGFParityFeatureStatus {
 param($ids,$check)
   $msg=($check|ForEach-Object {"$($_.Id) · $($_.State) · $($_.Message)"}) -join [Environment]::NewLine
   if($check.Count -ne $ids.Count -or @($check|Where-Object {!$_.Ready}).Count){throw "Windows-Funktion nicht bereit. $msg"}
   return $msg
}
function Get-TGFParityFeatureSummary {
 param([string]$Key,[string]$Option)
 if($script:TGFParityPanels.Contains($Key)){
  $panel=Get-TGFSystemPanelCatalog|Where-Object Id -ceq $script:TGFParityPanels[$Key]
  $state=Get-TGFPanelAvailability $panel
  if(!$state.Available){throw $state.Status}
  return $state.Status
 }
 switch($Key){
  {$_ -in 'WPFFeatureEnableLegacyRecovery','WPFFeatureDisableLegacyRecovery'} {
   $b=Get-TGFParityBcdState
   return "Aktuelles Startmenü · $(if(!$b.Exists){'Windows-Standard'}elseif($b.Value -eq 0){'Legacy'}else{'Standard'})"
  }
  {$_ -in 'WPFFeatureInstall','WPFFeaturenfs'} {
   if($Key -eq 'WPFFeaturenfs' -and $Option -in 'NFS-Konfiguration anzeigen','NFS-Dateimodus 755 ohne Rechteausweitung'){return Get-TGFParityNfsStatus}
   $ids=@(Get-TGFParityFeatureIds $Key $Option)
   $check=@(Get-TGFFeaturePreview -Ids $ids)
   return Format-TGFParityFeatureStatus $ids $check
  }
  'WPFFeatureRegBackup' {
   $state=Get-TGFRegistryBackupStatus
   return "RegBack · $($state.Setting) · Aufgabe $($state.Task) · Sicherung vorhanden: $($state.BackupSaved)"
  }
  'WPFFixesNTPPool' {
   $svc=Get-Service -Name W32Time -ErrorAction Stop
   return "Windows-Zeitdienst · $($svc.Status)"
  }
  'WPFFixesUpdate' {
   if($Option -eq 'Eigene BITS-Aufträge abbrechen'){
    $jobs=@(Get-BitsTransfer -ErrorAction Stop|Sort-Object JobId)
    return "Eigene Aufträge · $($jobs.Count)"+[Environment]::NewLine+(($jobs|ForEach-Object {"$($_.JobId) · $($_.DisplayName)"}) -join [Environment]::NewLine)
   }
   if($Option -eq 'Update-Signaturcache zurücksetzen'){
    $dependents=@((Get-Service cryptsvc -ErrorAction Stop).DependentServices|Where-Object Status -ne 'Stopped'|ForEach-Object Name)
    if($dependents.Count){throw "Signaturcache bleibt erhalten. Folgende Dienste verwenden den Kryptografiedienst: $($dependents -join ', ')."}
   }
   return (@(Get-Service -Name BITS,wuauserv -ErrorAction Stop|Sort-Object Name|ForEach-Object {"$($_.Name) · $($_.Status)"}) -join [Environment]::NewLine)
  }
  'WPFWinUtilSSHServer' {
   return (@(Get-TGFOpenSSHStatus|ForEach-Object {"$($_.Name) · $($_.Status)"}) -join [Environment]::NewLine)
  }
  {$_ -in 'WPFWinUtilInstallPSProfile','WPFWinUtilUninstallPSProfile'} {
   $p=Get-TGFParityProfilePaths $Option
   $hash=if(Test-Path -LiteralPath $p.Profile -PathType Leaf){
    Test-TGFParityNoLink $p.Profile
    if((Get-Item -LiteralPath $p.Profile -Force).Length -gt 8MB){throw 'Profil zu groß.'}
    Get-TGFParityBytesHash ([IO.File]::ReadAllBytes($p.Profile))
   }else{'Nicht vorhanden'}
   return "$($p.Profile) · $hash · Sicherung vorhanden: $(Test-Path -LiteralPath $p.Snapshot -PathType Leaf)"
  }
  default {return "Auswahl · $Option"}
 }
}
function Invoke-TGFParityFeatures {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Key,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Option='',[switch]$Confirmed,[string]$PreviewToken='',[string]$ImplicitApproval='')
 try {
  $entry=@(Get-TGFParityFeatures | Where-Object Key -CEQ $Key)
  if($entry.Count -ne 1){throw 'Unbekannte Aktion.'}
  $e=$entry[0]
  if($Option -and $Option -cnotin $e.Options){throw 'Unbekannte Option.'}
  if($Key -ceq 'WPFFixesWinget' -and $Option -ceq 'App Installer installieren oder aktualisieren'){
   if($Action -eq 'Undo'){throw 'Eine Paketinstallation kann hier nicht zurückgenommen werden.'}
   . (Join-Path $PSScriptRoot 'WinGetBootstrap.ps1')
   return Invoke-TGFWinGetBootstrap -Action $Action -Confirmed:$Confirmed
  }
  if($Key -cin 'WPFWinUtilInstallPSProfile','WPFWinUtilUninstallPSProfile' -and $Option -cin 'CTT Offline (PowerShell 7)','CTT Lokal (PowerShell 7)'){
   . (Join-Path $PSScriptRoot 'ParityProfile.ps1')
   return Invoke-TGFParityProfile -Key $Key -Option $Option -Action $Action -Confirmed:$Confirmed
  }
  if($Key -eq 'WPFFeaturenfs' -and $Action -eq 'Undo' -and $Option -notin 'Client','Client und Verwaltung'){throw 'Diese Auswahl hat keine NFS-Rücknahme.'}
  if($Action -eq 'Preview'){
   if(!$Option -and $e.Options.Count){$Option=$e.Options[0]}
   if($Key -eq 'WPFFeaturenfs' -and $Option -eq 'NFS-Clientdienst neu starten'){
    $block=Get-TGFParityNfsRestartBlock
    $message=if($block){$block}else{'Startet den NFS-Clientdienst und den Treiber NfsRdr neu. Währenddessen keine neuen NFS-Verbindungen öffnen.'}
    return [pscustomobject]@{Success=$true;CanApply=(!$block);HasBackup=$false;Message=$message;Changed=$false}
   }
    if($Key -eq 'WPFFeatureInstall' -or ($Key -eq 'WPFFeaturenfs' -and $Option -in 'Client','Client und Verwaltung')){
    $ids=@(Get-TGFParityFeatureIds $Key $Option)
    $source=if($Option -ceq 'NetFx3'){'[WindowsUpdate]'}else{''}
    $check=@(Get-TGFFeaturePreview -Ids $ids -Source $source)
    $state=Format-TGFParityFeatureStatus $ids $check
    $impact=@(Get-TGFFeatureImpactSnapshot -Ids $ids)
    $token=Get-TGFFeatureImpactToken -Rows $impact
    $possible=@($impact|Where-Object {$_.Id -notin $ids -and $_.Original -ne 'Enabled'})
    if($possible.Count){$state+=[Environment]::NewLine+'Windows kann zusätzliche Komponenten aktivieren. Vorherigen Zustand sichern.'+[Environment]::NewLine+($possible.Id -join ', ')}
    $implicit='';$names='';$resume=$false
    $pending=Test-Path -LiteralPath $script:TGFFeatureJournal
    $owned=$false
    if($pending){
     $record=Read-TGFFeatureSnapshot
      $legacyNfs=($Key -ceq 'WPFFeaturenfs' -and !$record.OwnerKey)
      $owned=(@($record.Items|Where-Object {$_.Id -notin $ids -or $_.Original -notin 'Disabled','DisabledWithPayloadRemoved'}).Count -eq 0 -and ($legacyNfs -or ($record.OwnerKey -ceq $Key -and $record.OwnerOption -ceq $Option -and $record.Selection -is [array] -and $record.Selection.Count -eq $ids.Count -and @(Compare-Object @($record.Selection) $ids -CaseSensitive).Count -eq 0)))
      if($owned){
       $resume=$record.Phase -ceq 'ApplyPending' -and [string]$record.Source -ceq $source
       if($resume){$state+=[Environment]::NewLine+'Aktivierung nach dem Neustart fortsetzen und prüfen.'}
       $enabled=@($impact|Where-Object Original -eq Enabled|ForEach-Object Id)
       $children=@($record.Impact|Where-Object {$_ -and $_.Id -in $record.OwnedImplicit -and $_.Id -in $enabled -and $_.Original -ne 'Enabled' -and $_.Id -notin $record.Items.Id})
       if($children.Count){
        $implicit=Get-TGFFeatureImpactToken -Rows $children
        $names=$children.Id -join ', '
        $state+=[Environment]::NewLine+'Mitaktivierte Komponenten vor Rücknahme separat bestätigen.'+[Environment]::NewLine+$names
       }
      }
      $note=if($owned){'Rücknahme deaktiviert nur gesicherte Komponenten. Aktive Abhängigkeiten prüfen; ein Neustart kann erforderlich sein.'}else{'Eine andere Auswahl ist gesichert. Prüfe Windows-Funktionen oder wähle die zugehörige Variante.'}
     $state+=[Environment]::NewLine+$note+' '+($record.Items.Id -join ', ')+' · '+$record.CreatedAt
    }
    $ready=$resume -or (!$pending -and @($check|Where-Object {$_.State -in 'Disabled','DisabledWithPayloadRemoved'}).Count -gt 0)
    return [pscustomobject]@{Success=$true;Message=$state;CanApply=$ready;HasBackup=$owned;Changed=$false;PreviewToken=$token;ImplicitToken=$implicit;ImplicitNames=$names}
   }
   $state=Get-TGFParityFeatureSummary $Key $Option
   return [pscustomobject]@{Success=$true;Message=($e.Description+[Environment]::NewLine+$state);Changed=$false}
  }
  if(-not $Confirmed){throw 'Explizite Bestätigung erforderlich.'}
  if($Action -eq 'Undo' -and -not $e.CanUndo){throw 'Für diese Aktion ist keine automatische Rücknahme verfügbar.'}
  if($script:TGFParityPanels.Contains($Key)){$r=Open-TGFSystemPanel -Id $script:TGFParityPanels[$Key] -Confirmed;return [pscustomobject]@{Success=[bool]$r.Success;Message=[string]$r.Message;Changed=$false}}
  switch -CaseSensitive ($Key) {
   {$_ -in 'WPFFeatureEnableLegacyRecovery','WPFFeatureDisableLegacyRecovery'} {
    $target=if($Key -eq 'WPFFeatureEnableLegacyRecovery'){0}else{1}
    return Invoke-TGFParityBcdChange -Target $target -Undo:($Action -eq 'Undo')
   }
   {$_ -in 'WPFWinUtilInstallPSProfile','WPFWinUtilUninstallPSProfile'} {
    if(-not $Option){throw 'Bitte ein PowerShell-Profil auswählen.'}
    return Invoke-TGFParityProfileChange -Option $Option -Undo:($Action -eq 'Undo' -or $Key -eq 'WPFWinUtilUninstallPSProfile')
   }
   'WPFPanelAutologin' {
    $exe=Join-Path ([Environment]::SystemDirectory) 'netplwiz.exe'
    if(-not (Test-Path -LiteralPath $exe -PathType Leaf)){throw 'Windows-Benutzerkonten sind nicht verfügbar.'}
    Start-Process -FilePath $exe -ErrorAction Stop
    return [pscustomobject]@{Success=$true;Message='Windows-Benutzerkonten geöffnet. Zugangsdaten werden von TGF nicht erfasst.';Changed=$false}
   }
   {$_ -in 'WPFFeatureInstall','WPFFeaturenfs'} {
    if(-not $Option){throw 'Bitte eine Komponente auswählen.'}
    if($Key -eq 'WPFFeaturenfs' -and $Option -eq 'NFS-Konfiguration anzeigen'){return [pscustomobject]@{Success=$true;Message=(Get-TGFParityNfsStatus);Changed=$false}}
    if($Key -eq 'WPFFeaturenfs' -and $Option -eq 'NFS-Dateimodus 755 ohne Rechteausweitung'){return Invoke-TGFParityNfsMode755}
    if($Key -eq 'WPFFeaturenfs' -and $Option -eq 'NFS-Clientdienst neu starten'){return Invoke-TGFParityNfsServiceRestart}
    $ids=@(Get-TGFParityFeatureIds $Key $Option)
    if($Action -eq 'Undo'){
     $record=Read-TGFFeatureSnapshot
     if(@($record.Items|Where-Object {$_.Id -notin $ids -or $_.Original -notin 'Disabled','DisabledWithPayloadRemoved'}).Count){throw 'Sicherung passt nicht zur Feature-Auswahl.'}
     $wasEnabled=@(Get-TGFFeaturePreview -Ids $record.Items.Id|Where-Object State -eq 'Enabled').Count -gt 0
     try{
       $rollback=@{Confirmed=$true;ExpectedImpact=$PreviewToken;ApproveImplicit=[bool]$ImplicitApproval;ExpectedImplicit=$ImplicitApproval}
       if($Key -eq 'WPFFeaturenfs' -and !$record.OwnerKey){$rollback.NfsSelection=$ids}
       else{$rollback.OwnedSelection=$ids;$rollback.OwnerKey=$Key;$rollback.OwnerOption=$Option}
       $r=Undo-TGFFeatureSelection @rollback
       if($r.NeedsImplicitApproval){return [pscustomobject]@{Success=$false;Message=$r.Message;Changed=$false}}
      return [pscustomobject]@{Success=[bool]$r.Success;Message=$r.Message;Changed=$wasEnabled}
     }catch{return [pscustomobject]@{Success=$false;Message=$_.Exception.Message;Changed=$true}}
    }
    if($PreviewToken -cnotmatch '\A[A-F0-9]{64}\z'){throw 'Vorschau der betroffenen Komponenten erforderlich.'}
    $before=@(Get-TGFFeaturePreview -Ids $ids)
    $resume=Test-Path -LiteralPath $script:TGFFeatureJournal
    $r=Invoke-TGFFeatureSelection -Ids $ids -OwnerKey $Key -OwnerOption $Option -Confirmed -Continue:$resume -UseWindowsUpdate:($Option -ceq 'NetFx3') -ExpectedImpact $PreviewToken
    $changed=(@($r.Details | Where-Object { $null -ne $_ }).Count -gt 0 -or ($r.Success -and @($before|Where-Object State -ne 'Enabled').Count -gt 0))
    return [pscustomobject]@{Success=[bool]$r.Success;Message=([string]$r.Message + $(if($r.RestartNeeded){' Neustart erforderlich.'}else{''}));Changed=$changed}
   }
   'WPFFeatureRegBackup' {
    if($Action -eq 'Undo'){$r=Undo-TGFRegistryBackupOption -Confirmed}
    elseif($Option -eq 'Aktivieren'){$r=Set-TGFRegistryBackupOption -Confirmed}
    elseif($Option -eq 'Sicherung starten'){$r=Start-TGFRegistryBackupTask -Confirmed}
    else{throw 'Bitte eine RegBack-Aktion auswählen.'}
    $changed=if($Option -eq 'Sicherung starten'){[bool]$r.Started}else{[bool]$r.Success}
    return [pscustomobject]@{Success=[bool]$r.Success;Message=[string]$r.Message;Changed=$changed}
   }
   'WPFFixesUpdate' {
    if($Action -eq 'Undo' -and $Option -ne 'WSUS-Clientkennungen zurücksetzen'){throw 'Nur die WSUS-Clientkennungen können automatisch zurückgenommen werden; bitte diese Option auswählen.'}
    if($Option -eq 'WSUS-Clientkennungen zurücksetzen'){return Invoke-TGFParityWsusIdentityReset -Undo:($Action -eq 'Undo')}
    if($Option -eq 'Einstellungen'){$r=Open-TGFSystemPanel -Id 'Updates' -Confirmed;return [pscustomobject]@{Success=[bool]$r.Success;Message=[string]$r.Message;Changed=$false}}
    if($Option -eq 'Download-Cache zurücksetzen'){return Invoke-TGFParityUpdateCacheReset}
    if($Option -eq 'Download-Cache reparieren und Updates suchen'){return Invoke-TGFParityUpdateRepair}
    if($Option -eq 'Update-Datastore zurücksetzen'){return Invoke-TGFParityUpdateCacheReset -Kind DataStore}
    if($Option -eq 'Update-Signaturcache zurücksetzen'){return Invoke-TGFParityUpdateCacheReset -Kind Catroot2}
    if($Option -eq 'Alte BITS-Warteschlange sichern'){return Invoke-TGFParityUpdateCacheReset -Kind Qmgr}
    if($Option -eq 'Altes Update-Protokoll sichern'){return Move-TGFParityLegacyUpdateLog}
    if($Option -eq 'Update-Suche starten'){return Invoke-TGFParityUpdateScan}
    if($Option -eq 'WinHTTP-Proxy anzeigen'){return Get-TGFParityWinHttpProxy}
    if($Option -eq 'Update-Verlauf prüfen'){return Get-TGFParityUpdateHistory}
    if($Option -eq 'Update-Neustartstatus prüfen'){return Get-TGFParityUpdateRebootState}
    if($Option -eq 'Lokalen Updatekatalog prüfen'){return Invoke-TGFParityUpdateScan -Offline}
    if($Option -eq 'Update-Komponenten registrieren'){return Invoke-TGFParityRegisterUpdateDlls}
    if($Option -eq 'Eigene BITS-Aufträge abbrechen'){return Invoke-TGFParityBitsCancel}
    if($Option -ne 'Dienste neu starten'){throw 'Bitte eine Update-Aktion auswählen.'}
    $before=@(foreach($name in 'wuauserv','bits'){Get-Service -Name $name -ErrorAction Stop})
    if(@($before|Where-Object {$_.Status -notin 'Running','Stopped'}).Count){throw 'Mindestens ein Dienst befindet sich in einem Übergangszustand.'}
    $restarted=@()
    try{
     foreach($service in $before){if($service.Status -eq 'Running'){$restarted+=@($service.Name);Restart-Service -Name $service.Name -ErrorAction Stop}}
     $after=@(foreach($name in 'wuauserv','bits'){Get-Service -Name $name -ErrorAction Stop})
     for($i=0;$i -lt $before.Count;$i++){if($before[$i].Status -ne $after[$i].Status){throw 'Dienstzustand nach Neustart abweichend; Windows-Dienste prüfen.'}}
    }catch{return [pscustomobject]@{Success=$false;Message=('Dienstneustart nicht vollständig bestätigt. Betroffene Dienste prüfen: '+($restarted -join ', ')+'. '+$_.Exception.Message);Changed=($restarted.Count -gt 0)}}
    return [pscustomobject]@{Success=$true;Message=('Dienstzustände bestätigt; neu gestartet: '+$(if($restarted.Count){$restarted -join ', '}else{'keiner, beide waren gestoppt'})+'. Ein erfolgreiches Update ist damit nicht bewiesen.');Changed=($restarted.Count -gt 0)}
   }
   'WPFFixesNetwork' {
    if($Option -eq 'Einstellungen'){$r=Open-TGFSystemPanel -Id 'Internet' -Confirmed;return [pscustomobject]@{Success=[bool]$r.Success;Message=[string]$r.Message;Changed=$false}}
    if($Option -eq 'DNS-Cache leeren'){Clear-DnsClientCache -ErrorAction Stop;return [pscustomobject]@{Success=$true;Message='Windows hat das Leeren des DNS-Clientcaches angenommen. Neue Anfragen können den Cache sofort wieder füllen.';Changed=$true}}
    if($Option -eq 'Winsock und TCP/IP zurücksetzen'){
     $winsock=Invoke-TGFParityNative -Executable 'netsh.exe' -Arguments @('winsock','reset')
     if($winsock.ExitCode -ne 0){return [pscustomobject]@{Success=$false;Message=('Winsock-Reset fehlgeschlagen (Exitcode '+$winsock.ExitCode+'); TCP/IP wurde nicht gestartet. Neustart und Windows-Protokoll prüfen. '+$winsock.Output);Changed=$true}}
     try{$ip=Invoke-TGFParityIpReset}catch{return [pscustomobject]@{Success=$false;Message=('Winsock-Reset angenommen, TCP/IP-Reset nicht bestätigt: '+$_.Exception.Message);Changed=$true}}
     return [pscustomobject]@{Success=[bool]$ip.Success;Message=('Winsock-Reset angenommen. '+$ip.Message);Changed=$true}
    }
    if($Option -eq 'TCP/IP zurücksetzen'){return Invoke-TGFParityIpReset}
    if($Option -eq 'Winsock zurücksetzen'){$r=Invoke-TGFParityNative -Executable 'netsh.exe' -Arguments @('winsock','reset');return [pscustomobject]@{Success=($r.ExitCode -eq 0);Message=('Winsock-Reset: Exitcode '+$r.ExitCode+'. Ein Neustart ist erforderlich; entfernte Erweiterungen können nicht automatisch wiederhergestellt werden. '+$r.Output);Changed=$true}}
    throw 'Bitte eine Netzwerk-Aktion auswählen.'
   }
   'WPFFixesNTPPool' {
    $service=Get-Service -Name 'W32Time' -ErrorAction Stop
    if($Action -ne 'Undo' -and $Option -eq 'Zeitdienst starten'){
     if([string]$service.Status -eq 'Running'){return [pscustomobject]@{Success=$true;Message='Windows-Zeitdienst läuft bereits; keine Änderung.';Changed=$false}}
     if([string]$service.Status -ne 'Stopped'){throw ('Windows-Zeitdienst befindet sich im Übergangszustand: '+(Get-TGFParityServiceStatusLabel $service.Status)+'.')}
     try{Start-Service -Name 'W32Time' -ErrorAction Stop;$after=Get-Service -Name 'W32Time' -ErrorAction Stop}
     catch{return [pscustomobject]@{Success=$false;Message=('Zeitdienststart nicht bestätigt; Dienststatus prüfen. '+$_.Exception.Message);Changed=$true}}
     if([string]$after.Status -ne 'Running'){return [pscustomobject]@{Success=$false;Message=('Zeitdienststart nicht bestätigt. Aktueller Status: '+(Get-TGFParityServiceStatusLabel $after.Status)+'.');Changed=$true}}
     return [pscustomobject]@{Success=$true;Message='Windows-Zeitdienst läuft. Starttyp und Zeitquelle wurden nicht geändert.';Changed=$true}
    }
    if($Action -ne 'Undo' -and $Option -eq 'Status' -and [string]$service.Status -ne 'Running'){
     return [pscustomobject]@{Success=$true;Message=('Windows-Zeitdienst läuft nicht. Aktueller Status: '+(Get-TGFParityServiceStatusLabel $service.Status)+'. Für Zeitquelle und Synchronisierung den Zeitdienst bei Bedarf ausdrücklich starten.');Changed=$false}
    }
    if([string]$service.Status -ne 'Running'){throw ('Windows-Zeitdienst läuft nicht (Status: '+(Get-TGFParityServiceStatusLabel $service.Status)+'). Bitte zuerst „Zeitdienst starten“ auswählen.')}
    if($Action -eq 'Undo' -or $Option -eq 'NTP-Pool konfigurieren'){
     $computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
     if($computer.PartOfDomain){throw 'Domänencomputer: Zeitquelle wird nicht überschrieben.'}
     if(Test-Path -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\W32Time' -ErrorAction Stop){throw 'Zeitdienst-Richtlinie vorhanden; Änderung gesperrt.'}
     $plan=@(@{Path='HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters';Name='NtpServer';Value='0.pool.ntp.org,0x8 1.pool.ntp.org,0x8 2.pool.ntp.org,0x8';Kind='String';Exists=$true},@{Path='HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters';Name='Type';Value='NTP';Kind='String';Exists=$true})
     if($Action -ne 'Undo' -and (Test-TGFRegistryPlan $plan)){return [pscustomobject]@{Success=$true;Message='NTP-Pool bereits konfiguriert; keine neue Sicherung angelegt.';Changed=$false}}
     if($Action -ne 'Undo' -and (Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'TGF-PARITY-NTP.clixml'))){throw 'Bestehende NTP-Sicherung vorhanden; Ziel weicht ab. Nichts überschrieben.'}
     Invoke-TGFRegistryChange -Id 'TGF-PARITY-NTP' -Plan $plan -Undo:($Action -eq 'Undo') -KeepSnapshot
     try{$refresh=Invoke-TGFParityNative -Executable 'w32tm.exe' -Arguments @('/config','/update')}catch{return [pscustomobject]@{Success=$false;Message=('Zeitdienstaktualisierung fehlgeschlagen; Registry wurde geändert, Sicherung bleibt für erneuten Versuch erhalten. '+$_.Exception.Message);Changed=$true}}
     if($refresh.ExitCode -ne 0){return [pscustomobject]@{Success=$false;Message=('Zeitdienst konnte Konfiguration nicht übernehmen; Registry wurde geändert, Sicherung bleibt für erneuten Versuch erhalten. Exitcode '+$refresh.ExitCode);Changed=$true}}
     if($Action -eq 'Undo'){
      try{Remove-TGFParityNtpSnapshot -Plan $plan}catch{return [pscustomobject]@{Success=$false;Message=('Zeitdienst aktualisiert, aber Sicherung bleibt erhalten: '+$_.Exception.Message);Changed=$true}}
      return [pscustomobject]@{Success=$true;Message='Ursprüngliche Zeitdienstwerte bestätigt und übernommen; eigene Sicherung freigegeben. Eine erfolgreiche Synchronisierung ist damit nicht bewiesen.';Changed=$true}
     }
     return [pscustomobject]@{Success=$true;Message='Zeitdienst hat Konfiguration übernommen. Eine erfolgreiche Synchronisierung ist damit nicht bewiesen; Sicherung bleibt erhalten.';Changed=$true}
    }
    if($Option -notin 'Status','Synchronisieren'){throw 'Bitte eine Zeitdienst-Aktion auswählen.'}
    $step=if($Option -eq 'Status'){'TimeStatus'}else{'TimeResync'}
    $r=Invoke-TGFWindowsRepairStep -Action $step
    return [pscustomobject]@{Success=[bool]$r.Completed;Message=([string]$r.Interpretation+' '+[string]$r.Output+' '+[string]$r.ErrorText).Trim();Changed=($step -eq 'TimeResync')}
   }
   {$_ -in 'WPFFixesWinget','WPFPanelDISM'} {
    if(-not $Option){throw 'Bitte eine Aktion auswählen.'}
    if($Key -eq 'WPFFixesWinget' -and $Option -eq 'Diagnose'){
     $installer=@(Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction Stop|Where-Object {$_.PublisherId -ceq '8wekyb3d8bbwe'})
     $client=@(Get-Module -ListAvailable -Name Microsoft.WinGet.Client)
     $version=if($installer.Count -eq 1){[string]$installer[0].Version}else{'nicht eindeutig installiert'}
     return [pscustomobject]@{Success=$true;Message="App Installer · $version. WinGet-Clientmodule · $($client.Count). Ohne Clientmodul versucht die Reparatur die Windows-Registrierung für das aktuelle Konto.";Changed=$false}
    }
    $step=if($Key -eq 'WPFFixesWinget'){'WingetRepair'}else{$Option}
    $r=Invoke-TGFWindowsRepairStep -Action $step
    return [pscustomobject]@{Success=[bool]$r.Completed;Message=([string]$r.Interpretation + ' ' + [string]$r.Output + ' ' + [string]$r.ErrorText).Trim();Changed=([bool]$r.Completed -and $step -in 'RestoreHealth','ScanNow','TimeResync','WingetRepair')}
   }
   'WPFWinUtilSSHServer' {
    if(-not $Option){throw 'Bitte eine Aktion auswählen.'}
    if($Option -eq 'Installieren'){
     $cap=@(Get-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' -ErrorAction Stop)
     if($cap.Count -ne 1 -or $cap[0].Name -cne 'OpenSSH.Server~~~~0.0.1.0'){throw 'OpenSSH-Capability nicht eindeutig verfügbar.'}
     if($cap[0].State -eq 'Installed'){return [pscustomobject]@{Success=$true;Message='OpenSSH-Server bereits installiert; keine Änderung.';Changed=$false}}
     if($cap[0].State -ne 'NotPresent'){throw ('OpenSSH-Capability nicht installierbar: '+$cap[0].State)}
     try{$install=Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' -ErrorAction Stop}catch{return [pscustomobject]@{Success=$false;Message=('Installation nicht bestätigt. Capability und Firewallregel prüfen; teilweise Änderungen sind möglich. '+$_.Exception.Message);Changed=$true}}
     $after=@(Get-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0' -ErrorAction Stop)
     $fw=try{$rule=@(Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction Stop);if($rule.Count -eq 1){'Firewallregel: '+$rule[0].Enabled}else{'Firewallregel nicht eindeutig lesbar'}}catch{'Firewallregel nicht lesbar oder nicht vorhanden'}
     $ok=($after.Count -eq 1 -and $after[0].State -eq 'Installed')
     return [pscustomobject]@{Success=$ok;Message=('OpenSSH-Zustand: '+$after[0].State+'. '+$fw+'. Dienst wurde von TGF nicht gestartet.'+$(if($install.RestartNeeded){' Neustart erforderlich.'}else{''}));Changed=$true}
    }
    $service=Get-Service -Name 'sshd' -ErrorAction SilentlyContinue
    if(!$service){
     if($Option -ne 'Status'){throw 'OpenSSH-Server ist nicht installiert oder der Dienst ist nicht verfügbar.'}
     $cap=@(Get-TGFOpenSSHStatus|Where-Object Name -eq 'OpenSSH.Server')
     return [pscustomobject]@{Success=($cap.Count -eq 1);Message="OpenSSH-Server · $($cap[0].Status). Kein Dienst registriert.";Changed=$false}
    }
    if($Option -eq 'Status'){return [pscustomobject]@{Success=$true;Message=('OpenSSH-Dienst: '+$service.Status+'. Firewallregeln wurden nicht verändert.');Changed=$false}}
    $wanted=if($Option -eq 'Dienst starten'){'Running'}else{'Stopped'}
    if([string]$service.Status -eq $wanted){return [pscustomobject]@{Success=$true;Message=('OpenSSH-Dienst bereits '+$wanted+'.');Changed=$false}}
    if($wanted -eq 'Running'){Start-Service -Name 'sshd' -ErrorAction Stop}else{Stop-Service -Name 'sshd' -ErrorAction Stop}
    $service=Get-Service -Name 'sshd' -ErrorAction Stop
    if([string]$service.Status -ne $wanted){throw ('OpenSSH-Dienst meldet '+$service.Status+'.')}
    return [pscustomobject]@{Success=$true;Message=('OpenSSH-Dienst: '+$service.Status+'. Firewallregeln wurden nicht verändert.');Changed=$true}
   }
   default {throw 'Für diese Aktion ist noch keine sichere Ausführung implementiert. Es wurde nichts geändert.'}
  }
 }catch{return [pscustomobject]@{Success=$false;Message=[string]$_.Exception.Message;Changed=$false}}
}
