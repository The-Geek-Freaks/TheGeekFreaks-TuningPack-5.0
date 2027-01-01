#Requires -Version 5.1
# Switch Embedded Teaming on Windows Server. Only switches made here,
# with no management port and no attached VM, may be removed.
. (Join-Path $PSScriptRoot 'NicTeamRecovery.ps1')

function Get-TGFSetSwitch {
 param([Parameter(Mandatory)][string]$Name)
 $items=@(Get-VMSwitch -ErrorAction Stop|Where-Object Name -eq $Name)
 if($items.Count -gt 1){throw 'Der Name des Switches ist nicht eindeutig.'}
 if($items.Count){return $items[0]}
}

function Get-TGFSetState {
 param([Parameter(Mandatory)]$Switch,[Parameter(Mandatory)]$Record)
 if(!$Switch -or [string]$Switch.SwitchType -ne 'External' -or
   $Switch.EmbeddedTeamingEnabled -ne $true -or $Switch.AllowManagementOS -ne $false -or
   $Switch.Name -cne $Record.Name -or $Switch.Notes -cne $Record.Marker -or
   [guid]$Switch.Id -eq [guid]::Empty -or [guid]$Switch.Id -ne [guid]$Record.SwitchGuid){throw 'Identität oder Verwaltungsanschluss des Switches hat sich geändert.'}
 $name=$Record.Name
 $ports=@(Get-VMNetworkAdapter -All -ErrorAction Stop|Where-Object {$_.SwitchName -eq $name -or [string]$_.SwitchId -eq [string]$Switch.Id})
 if($ports.Count){throw 'Der Host oder eine VM verwendet den Switch. Keine Entfernung.'}
 $team=Get-VMSwitchTeam -Name $name -ErrorAction Stop
 if([string]$team.TeamingMode -ine 'SwitchIndependent' -or [string]$team.LoadBalancingAlgorithm -notin 'Dynamic','HyperVPort'){throw 'Unbekannter Teammodus des Switches.'}
 $descriptions=@($team.NetAdapterInterfaceDescription|Sort-Object)
 if(($descriptions -join '|') -cne (@($Record.Members.Description|Sort-Object) -join '|')){throw 'Der Switch verwendet inzwischen andere Adapter.'}
 $members=@(Get-TGFNicTeamMemberState $Record.Members)
 $extensions=@(Get-VMSwitchExtension -VMSwitch $Switch -ErrorAction Stop|ForEach-Object {$_.Id.ToString()+'|'+[bool]$_.Enabled}|Sort-Object)
 if(!$extensions.Count){throw 'Erweiterungen des Switches sind nicht lesbar.'}
 return [pscustomobject][ordered]@{
  Name=$name;Id=([guid]$Switch.Id).ToString();Algorithm=[string]$team.LoadBalancingAlgorithm
  MemberState=$members;Extensions=$extensions;Management=[bool]$Switch.AllowManagementOS
  Bandwidth=[string]$Switch.BandwidthReservationMode;Iov=[bool]$Switch.IovEnabled
  SoftwareRsc=[bool]$Switch.SoftwareRscEnabled;PacketDirect=[bool]$Switch.PacketDirectEnabled
 }
}

function Invoke-TGFSetLifecycle {
 [CmdletBinding()]param([string]$Name,[string[]]$Members,
  [ValidateSet('Dynamic','HyperVPort')][string]$Algorithm='Dynamic',
  [ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Stamp,[switch]$Confirmed)
 $r=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Stamp='';Message=''}
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-NicTeam');$held=$false
 try{
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true}
  if(!$held){throw 'Andere Team-Aktion läuft.'}
  $file=Get-TGFNicTeamRecordPath $Name
  if([int](Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).ProductType -notin 2,3){throw 'Diese SET-Aktion setzt Windows Server voraus.'}
  foreach($cmd in 'Get-VMSwitch','New-VMSwitch','Remove-VMSwitch','Get-VMSwitchTeam','Set-VMSwitchTeam','Get-VMNetworkAdapter','Get-VMSwitchExtension'){
   if(!(Get-Command $cmd -ErrorAction SilentlyContinue)){throw 'Installiere Hyper-V samt PowerShell-Modul und starte Windows Server neu.'}
  }
  $switch=Get-TGFSetSwitch $Name
  $record=if(Test-Path -LiteralPath $file){Read-TGFNicTeamRecord -Name $Name -ExpectedMethod SET}else{$null}
  if($record){
   $r.HasBackup=$true
   if($Action -eq 'Apply'){throw 'Für diesen Switch gibt es bereits einen Beleg.'}
   if(!$switch){
    if(!(Test-TGFNicTeamRestored $record)){throw 'Der Switch fehlt. Prüfe die ursprünglichen Adaptereinstellungen.'}
    $r.Stamp=Get-TGFNicTeamHash @('Restored SET',$Name,$record.Members)
    if($Action -eq 'Undo'){
     if(!$Confirmed -or !$Stamp -or $Stamp -cne $r.Stamp){throw 'Prüfe den aktuellen Zustand und bestätige ihn.'}
     Remove-TGFNicTeamRecord $Name;$r.HasBackup=$false
     $r.Message='Ursprünglicher Adapterzustand bestätigt und Beleg abgeschlossen.'
    }else{$r.Message='Der Switch fehlt bereits. Rücknahme schließt den geprüften Beleg ab.'}
    $r.Success=$true;return $r
   }
   if($record.State -cne 'Owned' -or !$record.Expected -or $record.Marker -cnotmatch '^TGF5-SET-[a-f0-9]{32}$'){throw 'Unvollständiger Beleg. Prüfe den Switch, bevor du fortfährst.'}
   $status=Get-TGFSetState $switch $record
   $actual=Get-TGFNicTeamHash $status
   if($actual -cne (Get-TGFNicTeamHash $record.Expected)){throw 'Der Switch wurde außerhalb von TGF geändert. Keine Entfernung.'}
   $r.Stamp=Get-TGFNicTeamHash @('SET Undo',$record.Marker,$actual)
   if($Action -eq 'Preview'){$r.Success=$true;$r.Message='TGF-Switch bestätigt. Keine VM und kein Verwaltungsadapter ist angeschlossen.';return $r}
   if(!$Confirmed -or !$Stamp -or $r.Stamp -cne $Stamp){throw 'Prüfe den aktuellen Zustand und bestätige ihn.'}
   # Remove the reviewed identity, never an arbitrary name supplied in a file.
   $r.Changed=$true
   # The caller already obtained explicit consent for this exact unused switch.
   Remove-VMSwitch -VMSwitch $switch -Confirm:$false -Force -ErrorAction Stop
   if((Get-TGFSetSwitch $Name) -or !(Test-TGFNicTeamRestored -Record $record -Attempts 22)){throw 'Entfernung oder ursprünglicher Adapterzustand noch nicht bestätigt. Der Beleg bleibt erhalten.'}
   Remove-TGFNicTeamRecord $Name;$r.Success=$true;$r.HasBackup=$false
   $r.Message='Switch entfernt und ursprünglicher Adapterzustand bestätigt.'
   return $r
  }
  if($switch -or $Action -eq 'Undo'){throw 'Kein passender TGF-Switch-Beleg gefunden.'}
  if(Get-NetAdapter -Name $Name -ErrorAction SilentlyContinue){throw 'Der Adaptername ist bereits vergeben.'}
  $snapshot=@(Get-TGFNicTeamSnapshot $Members)
  if(@($snapshot.Description|Sort-Object -Unique).Count -ne $snapshot.Count){throw 'Adapter lassen sich nicht eindeutig zuordnen.'}
  $r.Stamp=Get-TGFNicTeamHash @('SET Create',$Name,$Algorithm,$snapshot)
  if($Action -eq 'Preview'){
   $r.Success=$true;$r.CanApply=$true
   $r.Message='Externer Switch nur für VMs. Kein Verwaltungsanschluss. Unabhängigen Zugang offen lassen.'
   return $r
  }
  if(!$Confirmed -or !$Stamp -or $Stamp -cne $r.Stamp){throw 'Prüfe den aktuellen Zustand und bestätige ihn.'}
  $record=@{Version=1;Method='SET';Name=$Name;State='Pending';Members=$snapshot;Marker=('TGF5-SET-'+[guid]::NewGuid().ToString('N'));SwitchGuid=''}
  Write-TGFNicTeamRecord $Name $record
  $r.HasBackup=$true
  if((Get-TGFNicTeamHash @(Get-TGFNicTeamSnapshot $Members)) -cne (Get-TGFNicTeamHash $snapshot)){throw 'Adapterzustand geändert. Beleg bleibt erhalten.'}
  $r.Changed=$true
  $created=New-VMSwitch -Name $Name -NetAdapterName $Members -AllowManagementOS $false -EnableEmbeddedTeaming $true -Notes $record.Marker -ErrorAction Stop
  $record.SwitchGuid=([guid]$created.Id).ToString()
  $switch=Get-TGFSetSwitch $Name
  $record.Expected=Get-TGFSetState $switch $record
  $record.State='Owned'
  Write-TGFNicTeamRecord $Name $record -Update
  if($record.Expected.Algorithm -ine $Algorithm){
   Set-VMSwitchTeam -VMSwitch $switch -NetAdapterName $Members -LoadBalancingAlgorithm $Algorithm -Confirm:$false -ErrorAction Stop
   $record.Expected=Get-TGFSetState (Get-TGFSetSwitch $Name) $record
   Write-TGFNicTeamRecord $Name $record -Update
  }
  if($record.Expected.Algorithm -ine $Algorithm){throw 'Lastverteilung nicht bestätigt. Prüfe den TGF-Switch.'}
  $r.Success=$true;$r.Message='SET-Switch, Adapteridentitäten und Lastverteilung bestätigt.'
 }catch{$r.Message=$_.Exception.Message}finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
 return $r
}
