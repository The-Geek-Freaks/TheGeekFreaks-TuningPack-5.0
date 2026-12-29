#Requires -Version 5.1
# Full simulation. No services, registry, Defender or network are accessed.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ParityServices.ps1')
$all=@(Get-TGFParityServices)
if($all.Count -ne 5 -or @($all|Where-Object {!$_.CanUndo -or $_.Risk -ne 'Hoch'}).Count){throw 'Parity descriptions incomplete'}
$d=Get-TGFParitySvcDefinition WPFTweaksServices
if($d.Services.Count -ne 5 -or ($d.Services|Where-Object Name -eq 'SharedAccess').StartupType -ne 'Disabled'){throw 'Service mapping mismatch'}
$d=Get-TGFParitySvcDefinition WPFTweaksLocation
if($d.Services.Count -ne 1 -or $d.Registry.Count -ne 3){throw 'Location mapping mismatch'}
$d=Get-TGFParitySvcDefinition WPFTweaksTelemetry
if($d.Services.Count -ne 2 -or $d.Registry.Count -ne 14 -or -not $d.Defender -or
   ($d.Registry|Where-Object Name -eq 'PeriodInNanoSeconds').Exists -ne $false){throw 'Telemetry mapping mismatch'}
$d=Get-TGFParitySvcDefinition WPFTweaksSvcHostSplitting 123456
if($d.Registry.Count -ne 1 -or $d.Registry[0].Value -ne 123456){throw 'SvcHost mapping mismatch'}
if((Get-TGFParitySvcDefinition WPFTweaksDisableSearchIndexing).Services[0].Stop -ne $true){throw 'Search stop missing'}
if((Invoke-TGFParityServices -Key 'NotAllowed' -Action Preview).Success){throw 'Unknown key accepted'}
if((Invoke-TGFParityServices -Key WPFTweaksServices -Action Apply).Success){throw 'Missing confirmation accepted'}
$script:values=@{
 'CscService'=@{StartMode='Manual';State='Stopped'}
 'DiagTrack'=@{StartMode='Auto';State='Running'}
 'MapsBroker'=@{StartMode='Auto';State='Stopped'}
 'StorSvc'=@{StartMode='Auto';State='Running'}
 'SharedAccess'=@{StartMode='Auto';State='Stopped'}
}
$script:saved=@{};$script:anchor=$null;$script:writes=0;$script:lastMessages=@()
$script:delayed=@{MapsBroker=@{Exists=$true;Kind='DWord';Value=1}}
$script:failRestore=$false;$script:failSet=$false
function Test-TGFRegistryEqual {param($Actual,$Target)
 if($Actual.Exists -ne $Target.Exists){return $false}
 if(-not $Target.Exists){return $true}
 return $Actual.Kind -eq $Target.Kind -and $Actual.Value -ceq $Target.Value
}
function Get-TGFParitySvcUserSid {'S-1-5-21-TEST'}
function Assert-TGFWriteAccess {}
function Assert-TGFParitySvcUnmanaged {}
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Get-TGFParitySvcStatus {param($Name)
 if(-not $script:values.ContainsKey($Name)){return $null}
 [pscustomobject]@{Name=$Name;StartMode=$script:values[$Name].StartMode;State=$script:values[$Name].State}
}
function Get-TGFParitySvcSaved {param($Name) if($script:saved.ContainsKey($Name)){$script:saved[$Name]} }
function Get-TGFParitySvcDelayed {param($Name)
 if($script:delayed.ContainsKey($Name)){return $script:delayed[$Name].Clone()}
 return @{Exists=$false}
}
function Write-TGFRegistryValue {param($Target,$Expected)
 $service=($Target.Path -split '\\')[-1]
 $before=Get-TGFParitySvcDelayed $service
 if(-not (Test-TGFRegistryEqual $before $Expected)){throw 'Mock compare conflict'}
 if($script:failRestore -and $Target.Exists -and $Target.Value -eq 1){$script:failRestore=$false;throw 'Simulated restore failure'}
 if($Target.Exists){$script:delayed[$service]=@{Exists=$true;Kind=$Target.Kind;Value=$Target.Value}}else{$script:delayed.Remove($service)|Out-Null}
 return 'mock extra pipeline output'
}
function Test-TGFServiceAccess {param($Name,$Running) $true}
function Save-TGFParitySvcService {param($Key,$Plan,$Before)
 $delay=Get-TGFParitySvcDelayed $Plan.Name
 $script:saved[$Plan.Name]=[pscustomobject]@{Id=$Key;Name=$Plan.Name;AppliedType=$Plan.StartupType;StartMode=$Before.StartMode;Running=($Before.State -eq 'Running');DelayedPresent=[bool]$delay.Exists;DelayedAutoStart=if($delay.Exists){[int]$delay.Value}else{0};ParityStartupOnly=$true}
}
function Set-Service {param($Name,$StartupType,$ErrorAction)
 $script:writes++
 $script:values[$Name].StartMode=if($StartupType -eq 'Automatic'){'Auto'}else{$StartupType}
 if($script:failSet -and $Name -eq 'MapsBroker' -and $StartupType -eq 'Manual'){$script:failSet=$false;throw 'Simulated service failure'}
 return 'mock extra service output'
}
function Save-TGFParitySvcAnchor {param($Key,$Record) $script:anchor=[pscustomobject]$Record}
function Test-Path {param($LiteralPath,$PathType) if($LiteralPath -like '*parity-services*') {[bool]$script:anchor}else{$false}}
function Get-Item {param($LiteralPath,$ErrorAction) [pscustomobject]@{Length=10;Attributes=[IO.FileAttributes]::Normal}}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:anchor|ConvertTo-Json -Compress}
function Remove-Item {param($LiteralPath,$ErrorAction)
 if($LiteralPath -like '*parity-services*'){$script:anchor=$null}
 else {$name=[IO.Path]::GetFileNameWithoutExtension($LiteralPath);$script:saved.Remove($name)}
}
$before=Invoke-TGFParityServices WPFTweaksServices Preview
if(-not $before.Success -or $before.Changed -or $script:writes -or $before.Message -notmatch 'MapsBroker: Auto \(verzögerter Start\)'){throw 'Preview modified state or omitted delay'}
$apply=Invoke-TGFParityServices WPFTweaksServices Apply -Confirmed
if(-not $apply.Success -or -not $apply.Changed -or $script:writes -ne 5 -or $script:values.DiagTrack.State -ne 'Running' -or $script:delayed.MapsBroker.Value -ne 0){throw "Startup-only apply failed: $($apply.Message)"}
$original=$script:values.MapsBroker.StartMode
$script:values.MapsBroker.StartMode='Disabled'
$conflict=Invoke-TGFParityServices WPFTweaksServices Undo -Confirmed
if($conflict.Success -or -not $script:anchor){throw 'External conflict must retain anchor'}
$script:values.MapsBroker.StartMode=$original
$undo=Invoke-TGFParityServices WPFTweaksServices Undo -Confirmed
if(-not $undo.Success -or $script:anchor -or $script:values.DiagTrack.StartMode -ne 'Auto' -or $script:values.DiagTrack.State -ne 'Running' -or $script:delayed.MapsBroker.Value -ne 1){throw "Undo failed: $($undo.Message)"}
'PASS pinned definitions, confirmation, startup-only application, external conflict, partial retry and undo with mocks'

$script:reg=@{};$script:regSnapshots=@{};$script:defender=1;$script:memory=1048576
function Get-TGFParitySvcMemoryKB {$script:memory}
function Read-TGFRegistryValue {param($Target) $k=$Target.Path+'|'+$Target.Name;if($script:reg.ContainsKey($k)){$script:reg[$k]}else{@{Path=$Target.Path;Name=$Target.Name;Exists=$false}}}
function Test-TGFRegistryEqual {param($Actual,$Target)
 if($Actual.Exists -ne $Target.Exists){return $false}
 if(-not $Target.Exists){return $true}
 return $Actual.Kind -eq $Target.Kind -and $Actual.Value -ceq $Target.Value
}
function Test-TGFRegistryPlan {param($Plan) foreach($x in $Plan){if(-not (Test-TGFRegistryEqual (Read-TGFRegistryValue $x) $x)){return $false}};return $true}
function Invoke-TGFRegistryChangeCore {param($Id,$Plan,[switch]$Undo)
 if($Undo){
  foreach($old in $script:regSnapshots[$Id]){
   $k=$old.Path+'|'+$old.Name
   if($old.Exists){$script:reg[$k]=$old}else{$script:reg.Remove($k)}
  }
  $script:regSnapshots.Remove($Id)
 }else{
  $old=@(foreach($x in $Plan){Read-TGFRegistryValue $x})
  $script:regSnapshots[$Id]=$old
  foreach($x in $Plan){$k=$x.Path+'|'+$x.Name;if($x.Exists){$script:reg[$k]=$x}else{$script:reg.Remove($k)}}
 }
}
function Test-TGFParitySvcRegistrySnapshot {param($Key) $script:regSnapshots.ContainsKey($Key)}
function Import-Clixml {param($LiteralPath,$ErrorAction) $key=[IO.Path]::GetFileNameWithoutExtension($LiteralPath);$script:regSnapshots[$key]}
function New-Item {param($ItemType,[switch]$Force,$Path,$ErrorAction)}
function Get-TGFParitySvcDefender {$script:defender}
function Set-TGFParitySvcDefender {param([int]$Value) $script:defender=$Value}
$script:Config=@{BackupPath='C:\Fixture'}
$script:values.lfsvc=@{StartMode='Manual';State='Running'}
$one=@(Invoke-TGFParityServices WPFTweaksLocation Apply -Confirmed);if($one.Count -ne 1 -or $one[0] -isnot [pscustomobject]){throw 'Action emitted unexpected output'};$location=$one[0]
if(-not $location.Success -or $script:values.lfsvc.StartMode -ne 'Disabled' -or $script:reg.Count -ne 3){throw "Location failed: $($location.Message)"}
$one=@(Invoke-TGFParityServices WPFTweaksLocation Undo -Confirmed);if($one.Count -ne 1 -or $one[0] -isnot [pscustomobject]){throw 'Action emitted unexpected output'};$locationUndo=$one[0]
if(-not $locationUndo.Success -or $script:values.lfsvc.StartMode -ne 'Manual' -or $script:values.lfsvc.State -ne 'Running' -or $script:reg.Count){throw "Location undo failed: $($locationUndo.Message)"}
$script:values.WerSvc=@{StartMode='Manual';State='Stopped'}
$conflict='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection|AllowTelemetry'
$script:reg[$conflict]=@{Exists=$true;Kind='DWord';Value=3}
$pre=Invoke-TGFParityServices WPFTweaksTelemetry Preview
if(!$pre.Success -or $pre.CanApply -or $pre.Message -notmatch 'Abweichende Richtlinie' -or $pre.Changed){throw 'Policy conflict missing from preview'}
$options=@((Get-TGFParityServices|Where-Object Key -eq 'WPFTweaksTelemetry').Options)
if(($options -join '|') -cne 'Standard|Nur mein Konto'){throw 'Telemetry variant list mismatch'}
$accountPlan=Get-TGFParitySvcDefinition -Key WPFTweaksTelemetry -Option 'Nur mein Konto'
if(!$accountPlan.Registry.Count -or $accountPlan.Services.Count -or $accountPlan.Defender -or @($accountPlan.Registry|Where-Object {$_.Path -notlike 'HKCU:\*' -or $_.Path -match '\\Policies\\'}).Count){throw 'Account variant exceeded scope'}
$account=Invoke-TGFParityServices WPFTweaksTelemetry Preview -Option 'Nur mein Konto'
if(!$account.Success -or !$account.CanApply -or $account.Message -notmatch 'Keine Dienste' -or $script:defender -ne 1){throw 'Account preview did not preserve system policy'}
$account=Invoke-TGFParityServices WPFTweaksTelemetry Apply -Option 'Nur mein Konto' -Confirmed
if(!$account.Success -or !$account.Changed -or $script:reg[$conflict].Value -ne 3 -or $script:defender -ne 1){throw "Account apply failed: $($account.Message)"}
$wrong=Invoke-TGFParityServices WPFTweaksTelemetry Undo -Option Standard -Confirmed
if($wrong.Success -or !$script:anchor){throw 'Standard undo claimed account snapshot'}
$standardPreview=Invoke-TGFParityServices WPFTweaksTelemetry Preview -Option Standard
if(!$standardPreview.Success -or $standardPreview.CanApply -or $standardPreview.HasBackup){throw 'Standard preview claimed account snapshot'}
$external=$accountPlan.Registry[0];$externalKey=$external.Path+'|'+$external.Name
$script:reg[$externalKey]=@{Exists=$true;Kind='DWord';Value=9}
$blockedUndo=Invoke-TGFParityServices WPFTweaksTelemetry Undo -Option 'Nur mein Konto' -Confirmed
if($blockedUndo.Success -or !$script:anchor -or $script:reg[$externalKey].Value -ne 9){throw 'Account undo overwrote external change'}
$script:reg[$externalKey]=$external
$accountUndo=Invoke-TGFParityServices WPFTweaksTelemetry Undo -Option 'Nur mein Konto' -Confirmed
if(!$accountUndo.Success -or $script:anchor -or $script:reg[$conflict].Value -ne 3 -or $script:reg.Count -ne 1){throw "Account undo failed: $($accountUndo.Message)"}
function Assert-TGFParitySvcUnmanaged {throw 'Mock managed device'}
$managed=Invoke-TGFParityServices WPFTweaksTelemetry Apply -Option 'Nur mein Konto' -Confirmed
if($managed.Success -or $script:anchor -or $script:reg.Count -ne 1){throw 'Managed-device gate bypassed'}
function Assert-TGFParitySvcUnmanaged {}
$script:reg.Remove($conflict)
$one=@(Invoke-TGFParityServices WPFTweaksTelemetry Apply -Confirmed);if($one.Count -ne 1 -or $one[0] -isnot [pscustomobject]){throw 'Action emitted unexpected output'};$telemetry=$one[0]
if(-not $telemetry.Success -or $script:defender -ne 2 -or $script:reg.Count -ne 13){throw "Telemetry failed: $($telemetry.Message)"}
$one=@(Invoke-TGFParityServices WPFTweaksTelemetry Undo -Confirmed);if($one.Count -ne 1 -or $one[0] -isnot [pscustomobject]){throw 'Action emitted unexpected output'};$telemetryUndo=$one[0]
if(-not $telemetryUndo.Success -or $script:defender -ne 1 -or $script:reg.Count){throw "Telemetry undo failed: $($telemetryUndo.Message)"}
$one=@(Invoke-TGFParityServices WPFTweaksSvcHostSplitting Apply -Confirmed);if($one.Count -ne 1 -or $one[0] -isnot [pscustomobject]){throw 'Action emitted unexpected output'};$hostResult=$one[0]
if(-not $hostResult.Success -or @($script:reg.Values)[0].Value -ne 1048576){throw "SvcHost failed: $($hostResult.Message)"}
$script:memory=2097152
$one=@(Invoke-TGFParityServices WPFTweaksSvcHostSplitting Undo -Confirmed);if($one.Count -ne 1 -or $one[0] -isnot [pscustomobject]){throw 'Action emitted unexpected output'};$hostUndo=$one[0]
if(-not $hostUndo.Success -or $script:reg.Count){throw "SvcHost undo used current rather than saved RAM: $($hostUndo.Message)"}
'PASS location, telemetry/Defender, QWORD removal and dynamic RAM change with mocked systems'

$script:values.WSearch=@{StartMode='Auto';State='Running'}
function Test-TGFServicePlan {param($Plan) $script:values[$Plan.Name].StartMode -eq $Plan.StartupType -and $script:values[$Plan.Name].State -eq 'Stopped'}
function Invoke-TGFServiceChangeCore {param($Id,$Plan,[switch]$Undo)
 if($Undo) {
  $snapshot=$script:saved[$Plan.Name]
  $script:values[$Plan.Name].StartMode=$snapshot.StartMode
  $script:values[$Plan.Name].State=if($snapshot.Running){'Running'}else{'Stopped'}
  $script:saved.Remove($Plan.Name)
 } else {
  $old=$script:values[$Plan.Name]
  $script:saved[$Plan.Name]=[pscustomobject]@{Id=$Id;Name=$Plan.Name;AppliedType=$Plan.StartupType;StartMode=$old.StartMode;Running=($old.State -eq 'Running');DelayedPresent=$false;DelayedAutoStart=0}
  $script:values[$Plan.Name].StartMode=$Plan.StartupType;$script:values[$Plan.Name].State='Stopped'
 }
}
$one=@(Invoke-TGFParityServices WPFTweaksDisableSearchIndexing Apply -Confirmed);if($one.Count -ne 1 -or $one[0] -isnot [pscustomobject]){throw 'Action emitted unexpected output'};$search=$one[0]
if(-not $search.Success -or $script:values.WSearch.StartMode -ne 'Disabled' -or $script:values.WSearch.State -ne 'Stopped'){throw "Search failed: $($search.Message)"}
$searchUndoResults=@(Invoke-TGFParityServices WPFTweaksDisableSearchIndexing Undo -Confirmed)
if($searchUndoResults.Count -ne 1 -or $searchUndoResults[0] -isnot [pscustomobject]){throw 'Search undo emitted extra pipeline output'}
$searchUndo=$searchUndoResults[0]
if(-not $searchUndo.Success -or $script:values.WSearch.StartMode -ne 'Auto' -or $script:values.WSearch.State -ne 'Running'){throw "Search undo failed: $($searchUndo.Message)"}
'PASS search stop, start-state backup and restoration with mocks'

$script:values.CscService.StartMode='Manual';$script:values.DiagTrack.StartMode='Auto'
$script:values.MapsBroker.StartMode='Auto';$script:values.StorSvc.StartMode='Auto';$script:values.SharedAccess.StartMode='Auto'
$script:delayed.MapsBroker=@{Exists=$true;Kind='DWord';Value=1}
$script:failSet=$true
$results=@(Invoke-TGFParityServices WPFTweaksServices Apply -Confirmed)
if($results.Count -ne 1 -or $results[0].Success -or $results[0].Changed -or $results[0].Message -notmatch 'Änderungen zurückgenommen' -or $results[0].Message -match 'teilweise Änderungen' -or $script:anchor -or $script:values.MapsBroker.StartMode -ne 'Auto' -or $script:delayed.MapsBroker.Value -ne 1){throw 'Failed service change did not restore delayed original cleanly'}
$results=@(Invoke-TGFParityServices WPFTweaksServices Apply -Confirmed)
if($results.Count -ne 1 -or -not $results[0].Success -or $script:delayed.MapsBroker.Value -ne 0){throw 'Delayed startup apply not verified'}
$script:failRestore=$true
$results=@(Invoke-TGFParityServices WPFTweaksServices Undo -Confirmed)
if($results.Count -ne 1 -or $results[0].Success -or -not $script:anchor -or $script:delayed.MapsBroker.Value -ne 0){throw 'Failed delayed restoration must retain snapshot'}
$results=@(Invoke-TGFParityServices WPFTweaksServices Undo -Confirmed)
if($results.Count -ne 1 -or -not $results[0].Success -or $script:anchor -or $script:delayed.MapsBroker.Value -ne 1 -or $script:values.MapsBroker.StartMode -ne 'Auto'){throw 'Retry must recover automatic delayed start'}
'PASS typed delayed automatic state, failure rollback, retained snapshot and retry, exactly one output'

foreach($hasZero in @($false,$true)){
 $script:values.CscService.StartMode='Manual';$script:values.DiagTrack.StartMode='Auto'
 $script:values.MapsBroker.StartMode='Auto';$script:values.StorSvc.StartMode='Auto';$script:values.SharedAccess.StartMode='Auto'
 if($hasZero){$script:delayed.MapsBroker=@{Exists=$true;Kind='DWord';Value=0}}else{$script:delayed.Remove('MapsBroker')|Out-Null}
 $result=@(Invoke-TGFParityServices WPFTweaksServices Apply -Confirmed)
 if($result.Count -ne 1 -or -not $result[0].Success){throw "Auto without delayed-start flag could not apply: $($result[0].Message)"}
 $result=@(Invoke-TGFParityServices WPFTweaksServices Undo -Confirmed)
 if($result.Count -ne 1 -or -not $result[0].Success -or $script:delayed.ContainsKey('MapsBroker') -ne $hasZero){throw 'Original absent/zero delayed-start state not restored'}
 if($hasZero -and $script:delayed.MapsBroker.Value -ne 0){throw 'Zero delayed-start value changed'}
}
'PASS original absent and zero delayed-start preservation'

$script:values.CscService.StartMode='Manual';$script:values.DiagTrack.StartMode='Auto'
$script:values.MapsBroker.StartMode='Auto';$script:values.StorSvc.StartMode='Auto';$script:values.SharedAccess.StartMode='Auto'
$script:delayed.MapsBroker=@{Exists=$true;Kind='DWord';Value=1}
$applied=@(Invoke-TGFParityServices WPFTweaksServices Apply -Confirmed)
if($applied.Count -ne 1 -or -not $applied[0].Success){throw 'Delay conflict setup failed'}
$script:delayed.MapsBroker=@{Exists=$true;Kind='String';Value='external'}
$writesBefore=$script:writes
$rejected=@(Invoke-TGFParityServices WPFTweaksServices Undo -Confirmed)
if($rejected.Count -ne 1 -or $rejected[0].Success -or -not $script:anchor -or $script:writes -ne $writesBefore -or
   $script:delayed.MapsBroker.Kind -ne 'String'){throw 'Foreign delay type was overwritten or partial undo occurred'}
$script:delayed.MapsBroker=@{Exists=$true;Kind='DWord';Value=0}
$restored=@(Invoke-TGFParityServices WPFTweaksServices Undo -Confirmed)
if($restored.Count -ne 1 -or -not $restored[0].Success -or $script:delayed.MapsBroker.Value -ne 1){throw 'Restore after removing conflict failed'}
function Assert-TGFParitySvcUnmanaged {throw 'Mock managed host'}
$writesBefore=$script:writes
$blocked=@(Invoke-TGFParityServices WPFTweaksServices Apply -Confirmed)
if($blocked.Count -ne 1 -or $blocked[0].Success -or $blocked[0].Changed -or $script:writes -ne $writesBefore){throw 'Managed device changed'}
'PASS preflight delay conflict and managed-host refusal without writes'
