#Requires -Version 5.1
# Optional Windows adapter reinstallation for the two TCP/IP actions.
# A successful command is a request to reboot. Only a new boot can confirm a rebound.
function Get-TGFAdapterRepairInventory {
 $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
 $physical=@(Get-NetAdapter -Physical -ErrorAction Stop|Sort-Object PnPDeviceID)
 $others=@(Get-NetAdapter -ErrorAction Stop|Where-Object {!$_.HardwareInterface})
 $items=@(foreach($a in $physical){
  $i=[int]$a.ifIndex
  $ip=@(Get-NetIPInterface -InterfaceIndex $i -AddressFamily IPv4 -ErrorAction SilentlyContinue)
  $addresses=@(Get-NetIPAddress -InterfaceIndex $i -ErrorAction SilentlyContinue |Sort-Object IPAddress)
  $routers=@(Get-NetRoute -InterfaceIndex $i -ErrorAction SilentlyContinue|Where-Object {$_.DestinationPrefix -in '0.0.0.0/0','::/0'}|Sort-Object NextHop)
  $dns=@(Get-DnsClientServerAddress -InterfaceIndex $i -ErrorAction Stop|ForEach-Object ServerAddresses)
  $customDns=$false
  foreach($family in 'Tcpip','Tcpip6'){
   $path='HKLM:\SYSTEM\CurrentControlSet\Services\'+$family+'\Parameters\Interfaces\'+([guid]$a.InterfaceGuid).ToString('B')
   if(Test-Path -LiteralPath $path){$properties=Get-ItemProperty -LiteralPath $path -ErrorAction Stop;if(![string]::IsNullOrWhiteSpace([string]$properties.NameServer)){$customDns=$true}}
  }
  $manual=@($addresses|Where-Object {$_.PrefixOrigin -eq 'Manual'}).Count -gt 0
  [pscustomobject][ordered]@{
   Device=[string]$a.PnPDeviceID;Name=[string]$a.Name;Driver=[string]$a.InterfaceDescription;Guid=[string]$a.InterfaceGuid
   Dhcp=($ip.Count -eq 1 -and $ip[0].Dhcp -eq 'Enabled');Manual=$manual;CustomDns=$customDns
   Addresses=@($addresses|ForEach-Object {"$($_.IPAddress)/$($_.PrefixLength)"})
   Gateways=@($routers|ForEach-Object NextHop);Dns=$dns;Up=($a.Status -eq 'Up')
  }
 })
 [pscustomobject][ordered]@{
  Format='tgf-network-v1';Boot=$os.LastBootUpTime.ToUniversalTime().Ticks.ToString()
  Remote=[bool]($env:SESSIONNAME -like 'RDP-*' -or (Get-Variable PSSenderInfo -ValueOnly -ErrorAction SilentlyContinue))
  VirtualCount=$others.Count;Adapters=$items
 }
}
function Get-TGFAdapterRepairLast {
 param([string]$Directory)
 if(!(Test-Path -LiteralPath $Directory)){return}
 $file=Get-ChildItem -LiteralPath $Directory -Filter 'adapter-*.json' -File -ErrorAction Stop |
  Where-Object Name -cmatch '^adapter-\d{18}-[a-f0-9]{32}\.json$' |Sort-Object Name -Descending|Select-Object -First 1
 if(!$file){return}
 Test-TGFParityNoLink $file.FullName
 if($file.Length -gt 1048576){throw 'Ungültiges Netzwerkprotokoll.'}
 $data=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($data.Format -cne 'tgf-network-v1' -or $data.Boot -cnotmatch '^\d{18}$' -or !$data.Adapters.Count){throw 'Ungültiges Netzwerkprotokoll.'}
 $receipt=$file.FullName+'.accepted'
 Test-TGFParityNoLink $receipt
 $accepted=$false
 if(Test-Path -LiteralPath $receipt -PathType Leaf){
  $f=Get-Item -LiteralPath $receipt -Force -ErrorAction Stop
  if($f.Length -eq 64){$accepted=[IO.File]::ReadAllText($receipt) -ceq (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash}
 }
 [pscustomobject]@{Saved=$data;Accepted=$accepted;Name=$file.Name}
}
function Get-TGFAdapterRepairPlan {
 param([string]$Option,[string]$Directory)
 Test-TGFParityNoLink $Directory
 $last=Get-TGFAdapterRepairLast $Directory
 $device=Get-TGFAdapterRepairInventory
 $restarted=$last -and $last.Saved.Boot -ne $device.Boot
 $pending=$last -and !$restarted
 $sameMode=$last -and $last.Saved.Option -ceq $Option
 $restored=$false
 $route=@($device.Adapters|Where-Object {$_.Up -and $_.Gateways.Count -and $_.Addresses.Count -and $_.Dns.Count}).Count -gt 0
 $status=@('Die erweiterte Reparatur richtet alle Netzwerkadapter neu ein. Die Verbindung bricht ab. Ein manueller Neustart ist erforderlich.')
 if($Option -ceq 'Winsock und TCP/IP zurücksetzen'){$status+='Vorher wird der Winsock-Katalog zurückgesetzt.'}
 if($last){
  if($pending){$status+='Noch kein Neustart seit dem letzten Versuch. Keine weitere Reparatur starten.'}
  elseif(!$sameMode){$status+='Für die letzte Reparatur wurde eine andere Auswahl verwendet.'}
  elseif(!$last.Accepted){$status+='Der Abschluss des letzten Windows-Befehls ist nicht bestätigt.'}
  else{
   $ids=@($device.Adapters|ForEach-Object Device)
   $missing=@($last.Saved.Adapters|Where-Object {!$_.Device -or $_.Device -notin $ids})
   $restored=(!$missing.Count -and $route)
   if($restored){$status+='Nach dem Neustart sind die erfassten Adapter wieder vorhanden. Eine Verbindung mit Gateway und DNS ist aktiv.'}
   else{$status+='Nach dem Neustart fehlen Adapter, Gateway oder DNS. Treiber und Netzwerkeinstellungen prüfen.'}
  }
 }
 $eligible=!$pending
 if($device.Remote){$eligible=$false;$status+='In einer Remotesitzung ist die Adapterreparatur gesperrt.'}
 if(!$device.Adapters.Count -or $device.VirtualCount -or @($device.Adapters|Where-Object {!$_.Device -or !$_.Dhcp -or $_.Manual -or $_.CustomDns}).Count){
  $eligible=$false;$status+='Für diesen Reparaturweg sind eindeutig erkannte DHCP-Adapter ohne virtuelle Adapter, feste IP oder eigene DNS-Server erforderlich.'
 }
 $status+='VPN, virtuelle Switches und manuelle Einstellungen können verloren gehen. Das lokale Inventar ist keine vollständige Sicherung.'
 $status+=('Adapter · '+(@($device.Adapters|ForEach-Object Name) -join ', '))
 $inputJson=ConvertTo-Json -InputObject @($Option,$device,$last.Name,$last.Accepted) -Compress -Depth 7
 $token=Get-TGFParityBytesHash ([Text.Encoding]::UTF8.GetBytes($inputJson))
 [pscustomobject]@{
  Success=$true;Changed=$false;Message=$status -join [Environment]::NewLine;PreviewToken=$token;CanApply=$eligible
  HasBackup=$false;Reconnected=$restored;RestartPending=[bool]$pending;Snapshot=$device
  ImplicitToken=('adapter-reset|'+$token);ImplicitNames='Alle Netzwerkadapter werden neu eingerichtet. Nur direkt am PC ausführen. Die Verbindung wird getrennt.'
 }
}
function Write-TGFAdapterRepairFile {
 param([string]$Path,[byte[]]$Data)
 Test-TGFParityNoLink $Path
 $stream=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$stream.Write($Data,0,$Data.Length);$stream.Flush($true)}finally{$stream.Dispose()}
}
function Save-TGFAdapterRepairInventory {
 param([string]$Directory,$Inventory)
 Test-TGFParityNoLink $Directory
 [void][IO.Directory]::CreateDirectory($Directory)
 $path=Join-Path $Directory ('adapter-'+[datetime]::UtcNow.Ticks+'-'+[guid]::NewGuid().ToString('N')+'.json')
 $data=[Text.Encoding]::UTF8.GetBytes(($Inventory|ConvertTo-Json -Depth 7))
 Write-TGFAdapterRepairFile $path $data
 $hash=Get-TGFParityBytesHash $data
 if((Get-FileHash -LiteralPath $path).Hash -cne $hash){throw 'Netzwerkinventar konnte nicht bestätigt werden.'}
 [pscustomobject]@{Path=$path;Hash=$hash}
}
function Invoke-TGFAdapterReinstallNative {
 $exe=Join-Path ([Environment]::SystemDirectory) 'netcfg.exe'
 $sig=Get-AuthenticodeSignature -FilePath $exe -ErrorAction Stop
 if($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?i)(^|,\s*)O=Microsoft Corporation(,|$)'){throw 'Windows-Netzwerkprogramm konnte nicht bestätigt werden.'}
 $result=@(& $exe /d 2>&1|ForEach-Object {[string]$_})
 [pscustomobject]@{Code=$LASTEXITCODE;Output=$result -join [Environment]::NewLine}
}
function Invoke-TGFAdapterRepair {
 [CmdletBinding()]param([ValidateSet('Preview','Apply')][string]$Action,[string]$Option,[string]$PreviewToken,[string]$ImplicitApproval,[switch]$Confirmed)
 if($Option -cnotin @('TCP/IP zurücksetzen','Winsock und TCP/IP zurücksetzen')){throw 'Keine TCP/IP-Option ausgewählt.'}
 $directory=Join-Path $env:LOCALAPPDATA 'TGF5\network-repair'
 if($Action -eq 'Preview'){return Get-TGFAdapterRepairPlan $Option $directory}
 if(!$Confirmed -or !$PreviewToken -or $ImplicitApproval -cne ('adapter-reset|'+$PreviewToken)){throw 'Adapterreparatur separat bestätigen.'}
 Assert-TGFWriteAccess
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-AdapterRepair');$held=$false;$changed=$false
 try{
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true}
  if(!$held){throw 'Eine Adapterreparatur läuft bereits.'}
  $plan=Get-TGFAdapterRepairPlan $Option $directory
  if(!$plan.CanApply -or $plan.PreviewToken -cne $PreviewToken){throw 'Netzwerkzustand geändert. Vorschau erneut prüfen.'}
  $plan.Snapshot | Add-Member -NotePropertyName Option -NotePropertyValue $Option
  $saved=Save-TGFAdapterRepairInventory $directory $plan.Snapshot
  $path=$saved.Path;$hash=$saved.Hash
  if($Option -ceq 'Winsock und TCP/IP zurücksetzen'){
   $changed=$true
   $ws=Invoke-TGFParityNative -Executable 'netsh.exe' -Arguments @('winsock','reset')
   if($null -eq $ws.ExitCode -or $ws.ExitCode -ne 0){throw 'Winsock meldet einen Fehler. Die Adapter bleiben unverändert.'}
  }
  $changed=$true
  $r=Invoke-TGFAdapterReinstallNative
  if($null -eq $r.Code -or $r.Code -notin @(0,3010)){throw ('Windows hat die Adapterreparatur nicht bestätigt. Exitcode '+$r.Code)}
  Write-TGFAdapterRepairFile ($path+'.accepted') ([Text.Encoding]::ASCII.GetBytes($hash))
  return [pscustomobject]@{Success=$true;Changed=$true;RestartPending=$true;ExitCode=$r.Code;Message=('Windows hat die Adapterreparatur angenommen. Speichere deine Arbeit, starte den PC neu und prüfe dieselbe Vorschau erneut.'+[Environment]::NewLine+$path)}
 }catch{return [pscustomobject]@{Success=$false;Changed=$changed;Message=$_.Exception.Message}}
 finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
