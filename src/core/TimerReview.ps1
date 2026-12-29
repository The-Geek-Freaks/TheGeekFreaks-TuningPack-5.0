#Requires -Version 5.1
# BCD debug parameters: https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/bcdedit--set
# Local and inherited elements are checked separately; no timer tuning or performance claim.
$script:TGFTimerReviewIds = @{
 'TGF-BCD-001'=@('disabledynamictick'); 'TGF-BCD-002'=@('useplatformtick'); 'TGF-BCD-003'=@('useplatformclock'); 'TGF-BCD-004'=@('tscsyncpolicy')
 'TGF-HCS-003'=@('disabledynamictick'); 'TGF-HCS-004'=@('tscsyncpolicy'); 'TGF-HCS-005'=@('useplatformclock'); 'TGF-HCS-006'=@('useplatformtick')
 'TGF-KERN-011'=@('useplatformtick','disabledynamictick'); 'TGF-LAT-001'=@('disabledynamictick'); 'TGF-LAT-002'=@('useplatformtick'); 'TGF-LAT-003'=@('useplatformclock')
 'TGF-LATE-001'=@('disabledynamictick'); 'TGF-LATE-002'=@('useplatformclock'); 'TGF-LATE-003'=@('useplatformclock'); 'TGF-LATE-004'=@('tscsyncpolicy')
 'TGF-TMR-001'=@('useplatformtick','disabledynamictick'); 'TGF-TMR-002'=@('disabledynamictick'); 'TGF-TMR-003'=@('useplatformclock'); 'TGF-TMR-004'=@('tscsyncpolicy'); 'TGF-TMR-005'=@('useplatformtick')
}
$script:TGFTimerReviewTypes=@{useplatformclock=[uint32]0x260000a2;useplatformtick=[uint32]0x260000a4;disabledynamictick=[uint32]0x260000a5;tscsyncpolicy=[uint32]0x250000a6}
function Test-TGFTimerReviewPath {
 param([string]$Path)
 $part=[IO.Path]::GetFullPath($Path)
 while($part){if(Test-Path -LiteralPath $part){$item=Get-Item -LiteralPath $part -Force -ErrorAction Stop;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Sicherungspfad ist nicht zulässig.'}};$parent=Split-Path -Parent $part;if(-not $parent -or $parent -eq $part){break};$part=$parent}
}
function Get-TGFTimerManagement {
 . (Join-Path $PSScriptRoot 'UpdatePolicies.ps1')
 Get-TGFUpdateDeviceStatus
}
function Test-TGFTimerReviewSafeEnvironment {
 try{
  # Enrollments contains empty system registrations even on clean installations.
  # Check the effective join state and MDM accounts before examining actual enrollment data.
  $d=Get-TGFTimerManagement
  if(!$d.Known -or $d.Cloud -or $d.Domain -or $d.Mdm){throw 'Geräteverwaltung oder Cloud-Status nicht eindeutig ausgeschlossen.'}
  $path='HKLM:\SOFTWARE\Microsoft\Enrollments'
  if(Test-Path -LiteralPath $path -ErrorAction Stop){
   foreach($reg in Get-ChildItem -LiteralPath $path -ErrorAction Stop){
    if($reg.GetValue('DiscoveryServiceFullURL') -or $reg.GetValue('EnrollmentServiceUrl') -or $reg.GetValue('UPN')){throw 'Geräteregistrierung vorhanden.'}
   }
  }
  $drive=[string]$env:SystemDrive
  if($drive -notmatch '^[A-Za-z]:$'){throw 'Systemlaufwerk nicht eindeutig.'}
  $disk=Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='"+$drive+"'") -ErrorAction Stop
  if(@($disk).Count -ne 1 -or $disk.DriveType -ne 3){throw 'Systemlaufwerk ist kein eindeutig lokaler Datenträger.'}
  if(-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)){throw 'Verschlüsselungsstatus nicht nachweisbar.'}
  $volume=@(Get-BitLockerVolume -MountPoint $drive -ErrorAction Stop)
  if($volume.Count -ne 1 -or [string]$volume[0].MountPoint -ine $drive -or [string]$volume[0].VolumeType -ne 'OperatingSystem' -or [string]$volume[0].VolumeStatus -ne 'FullyDecrypted' -or [string]$volume[0].ProtectionStatus -ne 'Off' -or $null -eq $volume[0].EncryptionPercentage -or [int]$volume[0].EncryptionPercentage -ne 0){throw 'Systemlaufwerk nicht eindeutig vollständig unverschlüsselt.'}
  return [pscustomobject]@{Safe=$true;Reason='BitLocker meldet das lokale Systemlaufwerk als vollständig entschlüsselt; keine Verwaltung erkannt. Andere Verschlüsselungssoftware oder Hardwareverschlüsselung wird dadurch nicht ausgeschlossen. Vor der Bestätigung weitere Verschlüsselung ausschließen und Wiederherstellbarkeit sicherstellen.'}
 }catch{return [pscustomobject]@{Safe=$false;Reason=('Nur Diagnose: '+$_.Exception.Message)}}
}
function Get-TGFTimerReviewInheritance {
 param($Store,$Object,[uint32]$Target,[hashtable]$Seen,[int]$Depth=0)
 if($Depth -gt 32 -or $Seen.Count -gt 64){throw 'BCD-Vererbung zu tief oder zu umfangreich.'}
 $id=[string]$Object.Id
 if($Seen.ContainsKey($id)){throw 'BCD-Vererbung enthält einen Zyklus oder Mehrfachverweis.'}
 $Seen[$id]=$true
 $types=Invoke-CimMethod -InputObject $Object -MethodName EnumerateElementTypes -ErrorAction Stop
 if(-not $types.ReturnValue){throw 'BCD-Elementtypen nicht lesbar.'}
 if($Depth -gt 0 -and $Target -in $types.Types){return $true}
 if([uint32]0x14000006 -in $types.Types){
  $inherit=Invoke-CimMethod -InputObject $Object -MethodName GetElement -Arguments @{Type=[uint32]0x14000006} -ErrorAction Stop
  if(-not $inherit.ReturnValue -or $null -eq $inherit.Element.Ids){throw 'BCD-Vererbung nicht eindeutig lesbar.'}
  foreach($parentId in @($inherit.Element.Ids)){
   $guid=[guid]::Empty;if(-not [guid]::TryParse([string]$parentId,[ref]$guid)){throw 'Ungültige BCD-Vererbung.'}
   $open=Invoke-CimMethod -InputObject $Store -MethodName OpenObject -Arguments @{Id=('{'+$guid.ToString()+'}')} -ErrorAction Stop
   if(-not $open.ReturnValue -or -not $open.Object){throw 'Geerbter BCD-Eintrag nicht lesbar.'}
   if(Get-TGFTimerReviewInheritance -Store $Store -Object $open.Object -Target $Target -Seen $Seen -Depth ($Depth+1)){return $true}
  }
 }
 return $false
}
function Get-TGFTimerReviewBcd {
 param([ValidateSet('useplatformclock','useplatformtick','disabledynamictick','tscsyncpolicy')][string]$Name)
 $open=Invoke-CimMethod -Namespace root/wmi -ClassName BcdStore -MethodName OpenStore -Arguments @{File=''} -ErrorAction Stop
 if(-not $open.ReturnValue -or -not $open.Store){throw 'BCD-Speicher nicht lesbar.'}
 $entry=Invoke-CimMethod -InputObject $open.Store -MethodName OpenObject -Arguments @{Id='{fa926493-6f1c-4193-a414-58f0b2456d1e}'} -ErrorAction Stop
 if(-not $entry.ReturnValue -or -not $entry.Object){throw 'Aktueller Windows-Ladeeintrag nicht lesbar.'}
 $guid=[guid]::Empty;if(-not [guid]::TryParse([string]$entry.Object.Id,[ref]$guid) -or $guid -eq [guid]'fa926493-6f1c-4193-a414-58f0b2456d1e'){throw 'Tatsächlicher Ladeeintrag nicht eindeutig identifiziert.'}
 $types=Invoke-CimMethod -InputObject $entry.Object -MethodName EnumerateElementTypes -ErrorAction Stop
 if(-not $types.ReturnValue){throw 'BCD-Elementtypen nicht lesbar.'}
 $type=$script:TGFTimerReviewTypes[$Name];$exists=$type -in $types.Types;$value=$null
 if($exists){
  $element=Invoke-CimMethod -InputObject $entry.Object -MethodName GetElement -Arguments @{Type=$type} -ErrorAction Stop
  if(-not $element.ReturnValue -or -not $element.Element){throw 'BCD-Timerwert nicht lesbar.'}
  if($Name -eq 'tscsyncpolicy'){$raw=$element.Element.Integer;if($null -eq $raw -or [uint64]$raw -notin 0,1,2){throw 'Unbekannte TSC-Synchronisierung.'};$value=@('Default','Legacy','Enhanced')[[int]$raw]}
  else{$raw=$element.Element.Boolean;if($raw -isnot [bool]){throw 'BCD-Timerwert ist kein boolescher Wert.'};$value=if($raw){'yes'}else{'no'}}
 }
 $inherited=Get-TGFTimerReviewInheritance -Store $open.Store -Object $entry.Object -Target $type -Seen @{}
 [pscustomobject]@{Id=$guid.ToString('D');Name=$Name;Exists=[bool]$exists;Value=$value;Inherited=[bool]$inherited}
}
function Get-TGFTimerReviewSnapshotPath {
 param([string]$ObjectId,[string]$Name)
 $guid=[guid]::Empty;if(-not [guid]::TryParse($ObjectId,[ref]$guid) -or -not $script:TGFTimerReviewTypes.ContainsKey($Name)){throw 'Ungültiges Sicherungsziel.'}
 Join-Path (Join-Path $env:LOCALAPPDATA 'TGF5\timer-review') ($guid.ToString('N')+'-'+$Name+'.json')
}
function Read-TGFTimerReviewSnapshot {
 param([string]$Path,[string]$Id,$State)
 Test-TGFTimerReviewPath $Path
 if(-not (Test-Path -LiteralPath $Path -PathType Leaf)){return $null}
 $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($item.Length -gt 8192){throw 'Timer-Sicherung zu groß.'}
 $snapshot=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($snapshot.Version -ne 1 -or $snapshot.Id -cne $Id -or $snapshot.ObjectId -ine $State.Id -or $snapshot.Name -cne $State.Name){throw 'Timer-Sicherung gehört zu einer anderen Aktion oder einem anderen Ladeeintrag.'}
 if(($State.Name -eq 'tscsyncpolicy' -and $snapshot.Value -cnotin 'Default','Legacy','Enhanced') -or ($State.Name -ne 'tscsyncpolicy' -and $snapshot.Value -cnotin 'yes','no')){throw 'Timer-Sicherung enthält einen ungültigen Wert.'}
 return $snapshot
}
function Get-TGFTimerReviewStamp {
 param([string]$Id,[array]$States,$Gate,$Snapshot)
 $payload=[ordered]@{Id=$Id;States=$States;Safe=[bool]$Gate.Safe;Reason=[string]$Gate.Reason;Backup=if($Snapshot){@{Id=$Snapshot.Id;ObjectId=$Snapshot.ObjectId;Name=$Snapshot.Name;Value=$Snapshot.Value}}else{$null}}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($payload|ConvertTo-Json -Depth 7 -Compress));$sha=[Security.Cryptography.SHA256]::Create()
 try{([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-','')}finally{$sha.Dispose()}
}
function Invoke-TGFTimerReviewBcdEdit {
 param([ValidateSet('Delete','Restore')][string]$Operation,$State,[string]$Value)
 if(-not $script:TGFTimerReviewTypes.ContainsKey($State.Name)){throw 'Ungültiger Timerparameter.'}
 $guid=[guid]::Empty;if(-not [guid]::TryParse([string]$State.Id,[ref]$guid)){throw 'Ungültiger Ladeeintrag.'}
 $id='{'+$guid.ToString('D')+'}'
 if($Operation -eq 'Delete'){$arguments=@('/deletevalue',$id,$State.Name)}else{
  if(($State.Name -eq 'tscsyncpolicy' -and $Value -cnotin 'Default','Legacy','Enhanced') -or ($State.Name -ne 'tscsyncpolicy' -and $Value -cnotin 'yes','no')){throw 'Ungültiger ursprünglicher Timerwert.'}
  $arguments=@('/set',$id,$State.Name,$Value)
 }
 $exe=Join-Path ([Environment]::SystemDirectory) 'bcdedit.exe'
 $output=@(& $exe @arguments 2>&1|ForEach-Object {[string]$_});$code=$LASTEXITCODE
 if($code -ne 0){throw ('BCDEdit meldet Exitcode '+$code+'. '+($output -join ' '))}
}
function Get-TGFTimerReviewView {
 param([string]$Id)
 if(-not $script:TGFTimerReviewIds.ContainsKey($Id)){throw 'Diese Katalog-ID ist keine zugelassene Timerprüfung.'}
 $names=@($script:TGFTimerReviewIds[$Id]);$states=@(foreach($name in $names){Get-TGFTimerReviewBcd -Name $name})
 $gate=Test-TGFTimerReviewSafeEnvironment;$snapshot=$null;$path=$null
 if($states.Count -eq 1){$path=Get-TGFTimerReviewSnapshotPath -ObjectId $states[0].Id -Name $states[0].Name;$snapshot=Read-TGFTimerReviewSnapshot -Path $path -Id $Id -State $states[0]}
 $stamp=Get-TGFTimerReviewStamp -Id $Id -States $states -Gate $gate -Snapshot $snapshot
 $apply=($states.Count -eq 1 -and $states[0].Exists -and -not $states[0].Inherited -and $gate.Safe -and -not $snapshot)
 $rows=@($states|ForEach-Object {$_.Name+': '+$(if($_.Exists){$_.Value}else{'lokal nicht gesetzt'})+$(if($_.Inherited){' (zusätzlich geerbte Vorgabe)'}else{''})})
 $message=($rows -join '; ')+'. '+$gate.Reason+' Entfernen betrifft nur den aktuellen Ladeeintrag; Neustart erforderlich. Leistungswirkung nicht belegt.'
 if($states.Count -ne 1){$message+=' Kombinierte Katalogaktion: nur Diagnose.'}
 if($states.Count -eq 1 -and $states[0].Inherited){$message+=' Geerbte Timervorgabe erkannt; keine Änderung.'}
 [pscustomobject]@{States=$states;Gate=$gate;Snapshot=$snapshot;Path=$path;Stamp=$stamp;CanApply=[bool]$apply;HasBackup=($null -ne $snapshot);Message=$message}
}
function Invoke-TGFTimerReview {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Id,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed,[string]$Stamp='')
 try{
  if($Action -eq 'Preview'){$v=Get-TGFTimerReviewView -Id $Id;return [pscustomobject]@{Success=$true;Changed=$false;Message=$v.Message;CanApply=$v.CanApply;HasBackup=$v.HasBackup;Stamp=$v.Stamp}}
  if(-not $Confirmed -or -not $Stamp){throw 'Bestätigung und aktueller Prüfstand sind erforderlich.'}
  return Invoke-TGFSerialized {
   $v=Get-TGFTimerReviewView -Id $Id
   if($Stamp -cne $v.Stamp){throw 'Prüfstand hat sich geändert. Bitte erneut prüfen und bestätigen.'}
   if(-not $v.Gate.Safe -or $v.States.Count -ne 1 -or $v.States[0].Inherited){throw 'Sichere Änderung unter diesen Bedingungen nicht verfügbar.'}
   $state=$v.States[0]
   if($Action -eq 'Apply'){
    if(-not $v.CanApply){throw 'Keine eindeutig entfernbare lokale Timervorgabe oder bereits eine Sicherung vorhanden.'}
    $folder=Split-Path -Parent $v.Path;Test-TGFTimerReviewPath $folder;[void][IO.Directory]::CreateDirectory($folder);Test-TGFTimerReviewPath $v.Path
    $record=[ordered]@{Version=1;Id=$Id;ObjectId=$state.Id;Name=$state.Name;Value=$state.Value}
    $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress));$stream=[IO.File]::Open($v.Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
    try{$again=Get-TGFTimerReviewBcd -Name $state.Name;$safeNow=Test-TGFTimerReviewSafeEnvironment;if(-not $safeNow.Safe -or $again.Id -ine $state.Id -or -not $again.Exists -or $again.Value -cne $state.Value -or $again.Inherited){throw 'BCD oder Sicherheitsstatus wurde zwischenzeitlich geändert.'}}
    catch{return [pscustomobject]@{Success=$false;Changed=$false;Message=('BCD nicht verändert; Sicherung bleibt erhalten: '+$_.Exception.Message);CanApply=$false;HasBackup=$true;Stamp=''}}
    try{Invoke-TGFTimerReviewBcdEdit -Operation Delete -State $state;$after=Get-TGFTimerReviewBcd -Name $state.Name;if($after.Id -ine $state.Id -or $after.Exists -or $after.Inherited){throw 'Entfernung nicht eindeutig bestätigt.'}}
    catch{return [pscustomobject]@{Success=$false;Changed=$true;Message=('BCD-Änderung nicht vollständig bestätigt. Sicherung bleibt erhalten: '+$_.Exception.Message);CanApply=$false;HasBackup=$true;Stamp=''}}
    return [pscustomobject]@{Success=$true;Changed=$true;Message='Lokale Timervorgabe entfernt und gelesen; keine geerbte Vorgabe erkannt. Neustart erforderlich; ursprünglicher Wert gesichert.';CanApply=$false;HasBackup=$true;Stamp=''}
   }
   if(-not $v.Snapshot){throw 'Keine passende Timer-Sicherung vorhanden.'}
   if($state.Exists){
    if($state.Value -cne $v.Snapshot.Value){throw 'Timerwert wurde zwischenzeitlich geändert; Rücknahme gestoppt.'}
    try{Remove-Item -LiteralPath $v.Path -ErrorAction Stop}catch{return [pscustomobject]@{Success=$false;Changed=$false;Message=('Ursprünglicher Wert ist bereits vorhanden; Sicherung konnte nicht freigegeben werden: '+$_.Exception.Message);CanApply=$false;HasBackup=$true;Stamp=''}}
    return [pscustomobject]@{Success=$true;Changed=$false;Message='Ursprünglicher Wert war bereits vorhanden; zugehörige Sicherung freigegeben.';CanApply=$false;HasBackup=$false;Stamp=''}
   }
   $safeNow=Test-TGFTimerReviewSafeEnvironment
   if(-not $safeNow.Safe){return [pscustomobject]@{Success=$false;Changed=$false;Message='Sicherheitsstatus wurde zwischenzeitlich geändert; Sicherung bleibt erhalten.';CanApply=$false;HasBackup=$true;Stamp=''}}
   try{Invoke-TGFTimerReviewBcdEdit -Operation Restore -State $state -Value $v.Snapshot.Value;$after=Get-TGFTimerReviewBcd -Name $state.Name;if($after.Id -ine $state.Id -or -not $after.Exists -or $after.Value -cne $v.Snapshot.Value -or $after.Inherited){throw 'Wiederherstellung nicht eindeutig bestätigt.'}}
   catch{return [pscustomobject]@{Success=$false;Changed=$true;Message=('Rücknahme nicht vollständig bestätigt; Sicherung bleibt erhalten: '+$_.Exception.Message);CanApply=$false;HasBackup=$true;Stamp=''}}
   $snapshotNow=Read-TGFTimerReviewSnapshot -Path $v.Path -Id $Id -State $after
   if(-not $snapshotNow -or $snapshotNow.Value -cne $v.Snapshot.Value){throw 'Sicherung wurde zwischenzeitlich geändert und bleibt erhalten.'}
   try{Remove-Item -LiteralPath $v.Path -ErrorAction Stop}catch{return [pscustomobject]@{Success=$false;Changed=$true;Message=('Ursprünglicher Wert wiederhergestellt, Sicherung bleibt erhalten: '+$_.Exception.Message);CanApply=$false;HasBackup=$true;Stamp=''}}
   return [pscustomobject]@{Success=$true;Changed=$true;Message='Ursprüngliche lokale Timervorgabe wiederhergestellt und Sicherung freigegeben. Neustart erforderlich.';CanApply=$false;HasBackup=$false;Stamp=''}
  }
 }catch{return [pscustomobject]@{Success=$false;Changed=$false;Message=[string]$_.Exception.Message;CanApply=$false;HasBackup=$false;Stamp=''}}
}