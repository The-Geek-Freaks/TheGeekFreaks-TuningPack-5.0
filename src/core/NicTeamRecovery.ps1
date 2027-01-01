#Requires -Version 5.1
# Shared adapter eligibility and snapshots. The SET lifecycle lives in EmbeddedTeaming.ps1.
$script:TGFNicTeamDir=Join-Path $env:LOCALAPPDATA 'TGF5\nic-team'
function Get-TGFNicTeamRecordPath([string]$Name){if($Name -cnotmatch '^TGF-[A-Za-z0-9_-]{1,11}$'){throw 'Teamname muss mit TGF- beginnen und höchstens 15 Zeichen haben.'};Join-Path $script:TGFNicTeamDir ($Name+'.json')}
# Windows adds link-local addresses, on-link routes and three IPv6 discovery
# addresses even on a spare port. Never exempt a manual address or gateway.
function Test-TGFNicTeamAutomaticIP($Row){
 if([string]$Row.PrefixOrigin -cne 'WellKnown'){return $false}
 if([string]$Row.AddressFamily -eq 'IPv4'){return ([string]$Row.IPAddress -match '^169\.254\.\d{1,3}\.\d{1,3}$')}
 return ([string]$Row.AddressFamily -eq 'IPv6' -and [string]$Row.IPAddress -match '^fe80:')
}
function Test-TGFNicTeamAutomaticRoute($Row){
 if([string]$Row.Protocol -ne 'Local' -or [string]$Row.NextHop -notin '0.0.0.0','::'){return $false}
 return ([string]$Row.DestinationPrefix -match '^(fe80::/64|fe80:[a-f0-9:]+/128|ff00::/8|224\.0\.0\.0/4|255\.255\.255\.255/32|169\.254\.0\.0/16|169\.254\.\d{1,3}\.\d{1,3}/32)$')
}
function Get-TGFNicTeamSnapshot {
 param([string[]]$Members)
 $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
 if([int]$os.ProductType -notin @(2,3)){throw 'LBFO ist nur auf Windows Server unterstützt.'}
 foreach($cmd in 'Get-NetAdapter','Get-NetAdapterBinding','Get-NetIPAddress','Get-NetRoute','Get-DnsClientServerAddress','Get-NetIPInterface','Get-NetLbfoTeam','Get-NetLbfoTeamMember','New-NetLbfoTeam','Remove-NetLbfoTeam'){if(-not (Get-Command $cmd -ErrorAction SilentlyContinue)){throw "Benötigter Befehl fehlt: $cmd"}}
 if($Members.Count -lt 2 -or $Members.Count -gt 8 -or @($Members|Sort-Object -Unique).Count -ne $Members.Count){throw 'Zwei bis acht unterschiedliche Adapter erforderlich.'}
 $teams=@(Get-NetLbfoTeam -ErrorAction Stop);$switchMembers=@()
 if(Get-Command Get-VMSwitch -ErrorAction SilentlyContinue){$switches=@(Get-VMSwitch -ErrorAction Stop);foreach($sw in $switches){if($sw.SwitchType -eq 'External'){$switchMembers+=@($sw.NetAdapterInterfaceDescription);if($sw.EmbeddedTeamingEnabled){$switchMembers+=@((Get-VMSwitchTeam -VMSwitch $sw -ErrorAction Stop).NetAdapterInterfaceDescription)}}}}
 $snap=@(foreach($name in $Members){
  if([string]::IsNullOrWhiteSpace($name) -or $name -match '[*?\[\]]'){throw 'Ungültiger Adaptername.'}
  $a=@(Get-NetAdapter -Name $name -ErrorAction Stop);if($a.Count -ne 1 -or $a[0].Name -cne $name -or $a[0].HardwareInterface -ne $true -or [string]$a[0].Status -ne 'Up' -or ($a[0].Name+' '+$a[0].InterfaceDescription) -match '(?i)virtual|vpn|tunnel|wireguard|tailscale|hyper-v|vmware|wi-?fi|wireless|802\.11'){throw 'Adapter ist nicht eindeutig physisch und aktiv.'}
  $guid=[guid]::Empty;if(-not [guid]::TryParse([string]$a[0].InterfaceGuid,[ref]$guid)){throw 'Adapter-GUID fehlt.'};$index=[int]$a[0].ifIndex;if($index -le 0){throw 'Adapterindex fehlt.'}
  if($a[0].InterfaceDescription -in $switchMembers){throw 'Adapter ist bereits einem externen Switch zugeordnet.'}
  foreach($team in $teams){if(@(Get-NetLbfoTeamMember -Team $team.Name -ErrorAction Stop|Where-Object Name -eq $name).Count){throw 'Adapter gehört bereits zu einem Team.'}}
  $ips=@(Get-NetIPAddress -InterfaceIndex $index -ErrorAction Stop|Where-Object {!(Test-TGFNicTeamAutomaticIP $_)})
  $routes=@(Get-NetRoute -InterfaceIndex $index -ErrorAction Stop|Where-Object {!(Test-TGFNicTeamAutomaticRoute $_)})
  $dns=@(Get-DnsClientServerAddress -InterfaceIndex $index -ErrorAction Stop|ForEach-Object {$_.ServerAddresses}|Where-Object {$_})
  if(($dns -join ',') -ceq 'fec0:0:0:ffff::1,fec0:0:0:ffff::2,fec0:0:0:ffff::3'){$dns=@()}
 $interfaces=@(Get-NetIPInterface -InterfaceIndex $index -ErrorAction Stop)
  if($ips.Count -or $routes.Count -or $dns.Count -or -not $interfaces.Count -or @($interfaces|Where-Object {[string]$_.Dhcp -ne 'Disabled'}).Count){throw 'Adapter besitzt IP-, Routen-, DNS- oder DHCP-Konfiguration. Keine Änderung.'}
  # Reject vendor filters, virtual switches and existing teaming bindings.
  $bindings=@(Get-NetAdapterBinding -Name $name -IncludeHidden -AllBindings -ErrorAction Stop)
  if(-not $bindings.Count){throw 'Adapterbindungen nicht lesbar.'}
  if(@($bindings|Where-Object {$_.Enabled -and $_.ComponentID -notin @('ms_tcpip','ms_tcpip6','ms_msclient','ms_server','ms_rdma_ndk','ms_netbios','ms_lltdio','ms_ndiscap','ms_pppoe','ms_lldp','ms_rspndr','ms_ndisuio','ms_netbt','ms_wfplwf_lower','ms_pacer','ms_wfplwf_upper','ms_l1vhlwf')}).Count){throw 'Zusätzliche aktive Adapterbindung; keine Änderung.'}
  $bindingState=@($bindings|ForEach-Object {'{0}|{1}' -f $_.ComponentID,[bool]$_.Enabled}|Sort-Object)
  $interfaceState=@($interfaces|ForEach-Object {'{0}|{1}|{2}|{3}|{4}' -f $_.AddressFamily,$_.Dhcp,$_.NlMtu,$_.InterfaceMetric,$_.AutomaticMetric}|Sort-Object)
  [pscustomobject]@{Name=$name;Guid=$guid.ToString();Index=$index;Description=[string]$a[0].InterfaceDescription;Interfaces=$interfaceState;Bindings=$bindingState}
 })
 return @($snap|Sort-Object Name)
}
function Get-TGFNicTeamHash($Value){$sha=[Security.Cryptography.SHA256]::Create();try{[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($Value|ConvertTo-Json -Depth 7 -Compress)))).Replace('-','')}finally{$sha.Dispose()}}
function Write-TGFNicTeamRecord($Name,$Record,[switch]$Update){
 $dir=[IO.DirectoryInfo]::new($script:TGFNicTeamDir);$p=$dir;while($p){if($p.Exists -and ($p.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Verknüpfter Sicherungspfad.'};$p=$p.Parent};[void][IO.Directory]::CreateDirectory($dir.FullName)
 $path=Get-TGFNicTeamRecordPath $Name;$bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Depth 7 -Compress))
 if(-not $Update){$f=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()};return}
 $temp=$path+'.'+[guid]::NewGuid().ToString('N')+'.tmp';$f=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
 try{[IO.File]::Replace($temp,$path,[System.Management.Automation.Language.NullString]::Value)}finally{if([IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
}
function Read-TGFNicTeamRecord([string]$Name,[ValidateSet('LBFO','SET')][string]$ExpectedMethod='LBFO'){$path=Get-TGFNicTeamRecordPath $Name;$file=Get-Item -LiteralPath $path -ErrorAction Stop;if($file.Length -gt 32768 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Teambeleg.'};$r=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop;if($r.Version -ne 1 -or $r.Name -cne $Name -or $r.Method -cne $ExpectedMethod -or $r.Members -isnot [array] -or $r.Members.Count -lt 2 -or $r.Members.Count -gt 8){throw 'Teambeleg passt nicht.'};return $r}
function Remove-TGFNicTeamRecord([string]$Name){[IO.File]::Delete((Get-TGFNicTeamRecordPath $Name))}
function Get-TGFNicTeamNetworkState($Adapter){
 $index=[int]$Adapter.ifIndex;if($index -le 0){throw 'Teamindex fehlt.'}
 if(Get-Command Get-VMSwitch -ErrorAction SilentlyContinue){foreach($sw in @(Get-VMSwitch -ErrorAction Stop)){if($sw.SwitchType -eq 'External' -and [string]$sw.NetAdapterInterfaceDescription -eq [string]$Adapter.InterfaceDescription){throw 'Team ist mit einem externen Switch verbunden.'}}}
 $ips=@(Get-NetIPAddress -InterfaceIndex $index -ErrorAction Stop|Where-Object {!(Test-TGFNicTeamAutomaticIP $_)}|ForEach-Object {'{0}|{1}|{2}|{3}|{4}' -f $_.AddressFamily,$_.IPAddress,$_.PrefixLength,$_.PrefixOrigin,$_.SuffixOrigin}|Sort-Object)
 $routes=@(Get-NetRoute -InterfaceIndex $index -ErrorAction Stop|Where-Object {!(Test-TGFNicTeamAutomaticRoute $_)}|ForEach-Object {'{0}|{1}|{2}|{3}|{4}' -f $_.AddressFamily,$_.DestinationPrefix,$_.NextHop,$_.RouteMetric,$_.Protocol}|Sort-Object)
 $dns=@(Get-DnsClientServerAddress -InterfaceIndex $index -ErrorAction Stop|ForEach-Object {'{0}|{1}' -f $_.AddressFamily,(@($_.ServerAddresses) -join ',')}|Sort-Object)
 $ipif=@(Get-NetIPInterface -InterfaceIndex $index -ErrorAction Stop|ForEach-Object {'{0}|{1}|{2}|{3}' -f $_.AddressFamily,$_.Dhcp,$_.NlMtu,$_.InterfaceMetric}|Sort-Object)
 if(-not $ipif.Count){throw 'Team-Netzwerkzustand nicht lesbar.'}
 return [pscustomobject][ordered]@{IPs=$ips;Routes=$routes;DNS=$dns;Interfaces=$ipif}
}
function Get-TGFNicTeamMemberState($Members){
 return @(foreach($member in @($Members|Sort-Object Name)){
  $items=@(Get-NetAdapter -Name $member.Name -ErrorAction Stop)
  if($items.Count -ne 1 -or [guid]$items[0].InterfaceGuid -ne [guid]$member.Guid){throw 'Teammitglied wurde ersetzt oder ist nicht eindeutig.'}
  $bindings=@(Get-NetAdapterBinding -Name $member.Name -IncludeHidden -AllBindings -ErrorAction Stop)
  if(!$bindings.Count){throw 'Teammitglied-Bindungen nicht lesbar.'}
  [pscustomobject][ordered]@{Name=[string]$member.Name;Guid=([guid]$member.Guid).ToString();Bindings=@($bindings|ForEach-Object {'{0}|{1}' -f $_.ComponentID,[bool]$_.Enabled}|Sort-Object)}
 })
}
function Get-TGFNicTeamOwnedStamp($Name,$Record){
 if($Record.State -ne 'Owned'){throw 'Unvollständiger Eigentumsbeleg. Manuell prüfen.'}
 $team=Get-NetLbfoTeam -Name $Name -ErrorAction Stop;$adapter=Get-NetAdapter -Name $Name -ErrorAction Stop
 if([guid]$adapter.InterfaceGuid -ne [guid]$Record.TeamGuid -or [string]$team.TeamingMode -ine $Record.Mode -or [string]$team.LoadBalancingAlgorithm -ine $Record.Algorithm){throw 'Teamidentität oder Konfiguration hat sich geändert.'}
 $actual=@(Get-NetLbfoTeamMember -Team $Name -ErrorAction Stop|ForEach-Object Name|Sort-Object);$wanted=@($Record.Members|ForEach-Object Name|Sort-Object)
 if(($actual -join '|') -cne ($wanted -join '|')){throw 'Teammitglieder haben sich geändert.'}
 if(!$Record.MemberState -or (Get-TGFNicTeamHash @(Get-TGFNicTeamMemberState $Record.Members)) -cne (Get-TGFNicTeamHash @($Record.MemberState))){throw 'Teammitglied oder Bindungen verändert. Keine Entfernung.'}
 if(!$Record.TeamNetwork -or (Get-TGFNicTeamHash (Get-TGFNicTeamNetworkState $adapter)) -cne (Get-TGFNicTeamHash $Record.TeamNetwork)){throw 'Netzwerkkonfiguration des Teams hat sich geändert. Keine Entfernung.'}
 return Get-TGFNicTeamHash @($Record.Name,$Record.TeamGuid,$actual,$Record.Mode,$Record.Algorithm,$Record.TeamNetwork)
}
# Windows temporarily reports a disconnected link while undoing the team.
# Retry only the readback. The removal must never run a second time.
function Test-TGFNicTeamRestored {
 param($Record,[int]$Attempts=1)
 $wanted=@($Record.Members|ForEach-Object Name|Sort-Object)
 $expected=Get-TGFNicTeamHash @($Record.Members)
 for($i=0;$i -lt $Attempts;$i++){
  if($i){Start-Sleep -Milliseconds 850}
  try{
   $actual=@(Get-TGFNicTeamSnapshot $wanted)
   if((Get-TGFNicTeamHash $actual) -ceq $expected){return $true}
  }catch{if($i -eq $Attempts-1){throw}}
 }
 return $false
}
function Invoke-TGFNicTeamLifecycle {
 [CmdletBinding()]param([string]$Name,[string[]]$Members,[ValidateSet('SwitchIndependent','LACP','Static')][string]$Mode='SwitchIndependent',[ValidateSet('Dynamic','HyperVPort','IPAddresses','MacAddresses','TransportPorts')][string]$Algorithm='Dynamic',[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Stamp,[switch]$Confirmed)
 $r=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Stamp='';Message=''};$mutex=[Threading.Mutex]::new($false,'Local\TGF5-NicTeam');$held=$false
 try{
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true};if(!$held){throw 'Andere Team-Aktion läuft.'}
  $path=Get-TGFNicTeamRecordPath $Name;$exists=Test-Path -LiteralPath $path;$record=if($exists){Read-TGFNicTeamRecord $Name}else{$null};$r.HasBackup=[bool]$record
  if($record -and $Action -in 'Preview','Undo' -and !@(Get-NetLbfoTeam -ErrorAction Stop|Where-Object Name -eq $Name).Count){
   if(!(Test-TGFNicTeamRestored $record)){throw 'Team fehlt. Vorherigen Adapterzustand prüfen. Der Beleg bleibt erhalten.'}
   $r.Stamp=Get-TGFNicTeamHash @('Restored',$Name,$record.Members)
   if($Action -eq 'Undo'){
    if(!$Confirmed -or !$Stamp -or $Stamp -cne $r.Stamp){throw 'Bestätigung oder aktueller Prüfwert fehlt.'}
    Remove-TGFNicTeamRecord $Name;$r.HasBackup=$false
    $r.Message='Ursprünglicher Adapterzustand bestätigt und Beleg abgeschlossen.'
   }else{$r.Message='Das Team fehlt bereits. Die ursprüngliche Konfiguration wurde bestätigt. Rücknahme schließt nur den Beleg ab.'}
   $r.Success=$true;return $r
  }
  if($Action -eq 'Preview' -and $record){$r.Stamp=Get-TGFNicTeamOwnedStamp $Name $record;$r.Success=$true;$r.Message='TGF-Teambeleg und Teamidentität bestätigt. Rücknahme kann geprüft werden.';return $r}
  if($Action -eq 'Undo'){
   if(!$Confirmed -or !$record -or $record.State -ne 'Owned'){throw 'Bestätigung oder eindeutiger Eigentumsbeleg fehlt.'}
   $currentHash=Get-TGFNicTeamOwnedStamp $Name $record
   if(!$Stamp -or $Stamp -cne $currentHash){throw 'Vorschau veraltet. Erneut prüfen.'}
   $r.Changed=$true;Remove-NetLbfoTeam -Name $Name -Confirm:$false -ErrorAction Stop
   if(Get-NetLbfoTeam -Name $Name -ErrorAction SilentlyContinue){throw 'Entfernung nicht bestätigt.'}
   if(!(Test-TGFNicTeamRestored -Record $record -Attempts 22)){throw 'Adapterzustand nicht wiederhergestellt. Beleg bleibt erhalten.'}
   Remove-TGFNicTeamRecord $Name;$r.Success=$true;$r.HasBackup=$false;$r.Message='Team entfernt und ursprünglicher Adapterzustand geprüft.';return $r
  }
  $snapshot=@(Get-TGFNicTeamSnapshot $Members)
  if(Get-NetLbfoTeam -Name $Name -ErrorAction SilentlyContinue){throw 'Teamname bereits belegt.'}
  $r.Stamp=Get-TGFNicTeamHash @($Name,$Mode,$Algorithm,$snapshot);$r.CanApply=(-not $exists)
  if($Action -eq 'Preview'){$r.Success=$true;$r.Message='Nur ungenutzte Zusatzadapter ohne DHCP oder eigene IP-, Routen- oder DNS-Einträge. Den unabhängigen Zugang offen lassen.';return $r}
  if(!$Confirmed -or !$Stamp -or $Stamp -cne $r.Stamp -or $exists){throw 'Bestätigung fehlt, Vorschau veraltet oder Beleg vorhanden.'}
  $record=@{Version=1;Name=$Name;Method='LBFO';Mode=$Mode;Algorithm=$Algorithm;State='Pending';Members=$snapshot;TeamGuid=''}
  Write-TGFNicTeamRecord $Name $record;$r.HasBackup=$true
  $again=@(Get-TGFNicTeamSnapshot $Members);if((Get-TGFNicTeamHash $snapshot) -cne (Get-TGFNicTeamHash $again)){throw 'Adapterzustand geändert. Beleg bleibt erhalten.'}
  $r.Changed=$true;New-NetLbfoTeam -Name $Name -TeamMembers $Members -TeamingMode $Mode -LoadBalancingAlgorithm $Algorithm -Confirm:$false -ErrorAction Stop|Out-Null
  $team=Get-NetLbfoTeam -Name $Name -ErrorAction Stop;$adapter=Get-NetAdapter -Name $Name -ErrorAction Stop;$guid=[guid]::Empty
  if(-not [guid]::TryParse([string]$adapter.InterfaceGuid,[ref]$guid) -or [string]$team.TeamingMode -ine $Mode -or [string]$team.LoadBalancingAlgorithm -ine $Algorithm){throw 'Team nicht eindeutig bestätigt. Beleg bleibt erhalten.'}
  $membersActual=@(Get-NetLbfoTeamMember -Team $Name -ErrorAction Stop|ForEach-Object Name|Sort-Object);$membersWant=@($snapshot|ForEach-Object Name|Sort-Object);if(($membersActual -join '|') -cne ($membersWant -join '|')){throw 'Teammitglieder nicht bestätigt. Beleg bleibt erhalten.'}
  $record.TeamGuid=$guid.ToString();$record.MemberState=@(Get-TGFNicTeamMemberState $snapshot);$record.TeamNetwork=Get-TGFNicTeamNetworkState $adapter;$record.State='Owned';Write-TGFNicTeamRecord $Name $record -Update
  $r.Success=$true;$r.Message='LBFO-Team und Eigentumsbeleg bestätigt.'
 }catch{$r.Message=$_.Exception.Message}finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()};return $r
}
