#Requires -Version 5.1
# Simulation only. No catalog command is evaluated and no system resource is changed.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$false;Build=26200;Revision=8655;EditionID='Professional'}
$all=@(Get-TGFTweakCatalog)
if($all.Count -lt 1600 -or @($all.Id|Sort-Object -Unique).Count -ne $all.Count){throw 'Katalog unvollständig oder Kennung doppelt'}
$script:calls=@();$script:logs=@();$script:probe=$true;$script:fail=$false;$testedFailure=@{}
function Assert-TGFWriteAccess {}
function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo,[switch]$KeepSnapshot) if($script:fail){throw 'simulated failure'};$script:calls+=if($Undo){'registry-undo'}else{'registry-apply'}}
function Invoke-TGFServiceChange {param($Id,$Plan,[switch]$Undo,[switch]$KeepSnapshot) if($script:fail){throw 'simulated failure'};$script:calls+=if($Undo){'service-undo'}else{'service-apply'}}
function Invoke-TGFPowerTargetChange {param($Id,$Plan,[switch]$Undo,[switch]$KeepSnapshot) if($script:fail){throw 'simulated failure'};$script:calls+=if($Undo){'power-undo'}else{'power-apply'}}
function Invoke-TGFTaskTargetChange {param($Id,$Plan,[switch]$Undo,[switch]$KeepSnapshot) if($script:fail){throw 'simulated failure'};$script:calls+=if($Undo){'task-undo'}else{'task-apply'}}
function Invoke-TGFMemoryTargetChange {param($Plan,[switch]$Undo,[switch]$KeepSnapshot) if($script:fail){throw 'simulated failure'};$script:calls+=if($Undo){'memory-undo'}else{'memory-apply'}}
function Invoke-TGFPowerCfg {throw 'No Windows power calls allowed in the dispatch test'}
function Set-TGFUltimatePlan {
 param([string]$OwnerId)
 if($script:fail){throw 'simulated failure'}
 $script:calls+=('ultimate-apply/'+$OwnerId)
}
function Undo-TGFUltimatePlan {
 param([string]$OwnerId)
 if($script:fail){throw 'simulated failure'}
 $script:calls+=('ultimate-undo/'+$OwnerId)
}
function Invoke-TGFSafeCommand {param($Command,$Context) if($script:fail){throw 'simulated failure'};$script:calls+='generic';return $true}
function Invoke-TGFProbe {param($Tweak) return @{Success=$true;State=@{Value=[bool]$script:probe}}}
function Write-TGFJournal {param($Entry) $script:logs+=$Entry}
function Remove-Item {param($LiteralPath,$ErrorAction) $script:calls+='snapshot-remove'}
function Clear-TGFServiceSnapshot {param($Path) $script:calls+='snapshot-remove'}
function Undo-TGFMouseFix {param([switch]$KeepSnapshot) $script:calls+='mouse-undo'}
$counts=@{Blocked=0;Manual=0;Unavailable=0;Registry=0;Service=0;Power=0;Task=0;Memory=0;Ultimate=0;Generic=0;UnsupportedService=0;NoUndo=0;DryRun=0}
foreach($t in $all){
 $script:calls=@();$script:logs=@();$script:probe=$true
 $applicable=$t.IsApplicable();$manual=$t.ApplyCommand -match '^\s*Write-Host\b'
 $registry=@(Get-TGFRegistryPlan $t.ApplyCommand);$service=Get-TGFServicePlan $t.ApplyCommand
 $dry=Invoke-TGFApplyCore -Tweak $t -DryRun -Force
 if($script:calls.Count -or $script:logs.Count){throw "DryRun löst Aktion aus: $($t.Id)"}
 if($t.Quality.Blocked){$counts.Blocked++;if($dry.Success -or $dry.Reason -ne 'Blocked'){throw "Sperre versagt: $($t.Id)"};continue}
 if(-not $applicable){$counts.Unavailable++;if($dry.Success -or $dry.Reason -ne 'NotApplicable'){throw "Versionsgrenze versagt: $($t.Id)"};continue}
 if($manual){$counts.Manual++;if($dry.Success -or $dry.Reason -ne 'Manual'){throw "Anleitung als Aktion: $($t.Id)"};continue}
 if(-not $dry.Success -or -not $dry.DryRun){throw "Vorschau fehlerhaft: $($t.Id)"};$counts.DryRun++
 $kind=if($registry.Count){'Registry'}elseif($service){'Service'}elseif(Get-TGFPowerTargetPlan $t.ApplyCommand){'Power'}elseif(Get-TGFTaskTargetPlan $t.ApplyCommand){'Task'}elseif(Get-TGFMemoryTargetPlan $t.Id $t.ApplyCommand){'Memory'}elseif($t.ApplyCommand -ceq 'Set-TGFUltimatePlan'){'Ultimate'}elseif($t.ApplyCommand -match '^\s*Stop-Service\b'){'UnsupportedService'}else{'Generic'}
 $counts[$kind]++
 $undo=Invoke-TGFUndoCore -Tweak $t -DryRun
 $hasUndo=($registry.Count -or $service -or $kind -in 'Power','Task' -or ($t.UndoCommand -and $t.UndoCommand -notmatch '^\s*Write-Host\b'))
 if([bool]$undo.Success -ne [bool]$hasUndo -or $script:calls.Count -or $script:logs.Count){throw "Rücknahmevorschau falsch: $($t.Id)"}
 # Only statically represented changes and two named, reversible helpers reach the
 # non-dry-run dispatcher. Arbitrary legacy scripts are catalogued but never run.
 if($kind -eq 'Generic' -and $t.ApplyCommand -notin 'Set-TGFMouseFix','Set-TGFUltimatePlan'){
  if(-not $t.UndoCommand -or $t.UndoCommand -match '^\s*Write-Host\b'){$counts.NoUndo++}
  continue
 }
 $r=Invoke-TGFApplyCore -Tweak $t -Force
 if($kind -eq 'UnsupportedService'){
  if($r.Success -or $script:calls.Count){throw "Unbekannter Dienst ausgeführt: $($t.Id)"}
  continue
 }
 if(-not $r.Success -or $script:logs.Count -ne 1 -or -not $script:logs[0].Success){throw "Simulation meldet Fehler: $($t.Id) $($r.Error)"}
 $expected=if($kind -eq 'Registry'){'registry-apply'}elseif($kind -eq 'Service'){'service-apply'}elseif($kind -eq 'Power'){'power-apply'}elseif($kind -eq 'Task'){'task-apply'}elseif($kind -eq 'Memory'){'memory-apply'}elseif($kind -eq 'Ultimate'){'ultimate-apply/'+$t.Id}else{'generic'}
 if($script:calls.Count -ne 1 -or $script:calls[0] -ne $expected){throw "Falscher Dispatcher: $($t.Id)"}
 if($kind -eq 'Ultimate'){
  $script:calls=@();$script:logs=@();$script:probe=$false
  $u=Invoke-TGFUndoCore -Tweak $t
  if(!$u.Success -or $script:calls.Count -ne 1 -or $script:calls[0] -cne ('ultimate-undo/'+$t.Id)){throw "Power plan undo owner mismatch $($t.Id)"}
  $script:probe=$true
 }
 if(-not $testedFailure.ContainsKey($kind)){
  $script:fail=$true;$script:logs=@();$failed=Invoke-TGFApplyCore -Tweak $t -Force;$script:fail=$false
  if($failed.Success -or $script:logs.Count -ne 1 -or $script:logs[0].Success){throw "Fehlerstatus verloren: $($t.Id)"}
  $testedFailure[$kind]=$t.Id
 }
 $script:probe=$false
 $r=Invoke-TGFApplyCore -Tweak $t -Force
 if(-not $t.RequiresReboot -and $r.Success){throw "Negative Zustandsprüfung akzeptiert: $($t.Id)"}
}
if($counts.Memory -ne 9 -or !$testedFailure.ContainsKey('Memory')){throw 'Missing memory dispatch tests'}
if(!$counts.Ultimate -or !$testedFailure.ContainsKey('Ultimate')){throw 'Missing power plan dispatch tests'}
$counts|ConvertTo-Json -Compress
'PASS isolated dispatch, dry-run, block, manual and negative readback checks'
