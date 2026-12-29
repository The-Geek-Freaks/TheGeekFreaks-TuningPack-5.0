#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\CoolingReview.ps1')
$script:value=0;$script:scheme='381b4222-f694-41f0-9685-ff5bb260df2e';$script:backup=$null;$script:writes=0
function Get-TGFPowerTargetState($Plan) {
 $row=$Plan.Targets[0]
 [pscustomobject]@{Scheme=$script:scheme;Targets=@([pscustomobject]@{Mode=$row.Mode;Group=$row.Group;Guid=$row.Guid;Value=$script:value;Wanted=$row.Wanted})}
}
function Get-TGFCoolingBackup($Spec) {$script:backup}
function Invoke-TGFSerialized([scriptblock]$Operation) {& $Operation}
function Assert-TGFWriteAccess {}
function Invoke-TGFPowerTargetChange($Id,$Plan,[switch]$Undo) {
 $script:writes++
 if($Undo){$script:value=$script:backup.Targets[0].Value;$script:backup=$null}
 else{$s=Get-TGFPowerTargetState $Plan;$script:backup=@{Version=1;Id=$Id;Scheme=$s.Scheme;Targets=$s.Targets};$script:value=$Plan.Targets[0].Wanted}
}
$params=@{Id='TGF-PWE-014';Option='Netzbetrieb · Aktiv'}
$p=Invoke-TGFCoolingReview @params
if(!$p.Success -or !$p.CanApply -or !$p.Stamp){throw "Preview failed: $($p.Message)"}
$a=Invoke-TGFCoolingReview @params -Action Apply -Confirmed -Stamp $p.Stamp
if(!$a.Success -or !$a.Changed -or $script:value -ne 1 -or !$script:backup){throw "Apply failed: $($a.Message)"}
$p=Invoke-TGFCoolingReview @params
if(!$p.HasBackup -or $p.CanApply){throw 'Backup not shown'}
$script:scheme='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
$a=Invoke-TGFCoolingReview @params -Action Undo -Confirmed -Stamp $p.Stamp
if($a.Success -or !$script:backup -or $script:writes -ne 1){throw 'Changed scheme accepted'}
$script:scheme='381b4222-f694-41f0-9685-ff5bb260df2e'
$p=Invoke-TGFCoolingReview @params
$a=Invoke-TGFCoolingReview @params -Action Undo -Confirmed -Stamp $p.Stamp
if(!$a.Success -or $script:value -ne 0 -or $script:backup){throw "Undo failed: $($a.Message)"}
$p=Invoke-TGFCoolingReview @params
$script:value=1
$a=Invoke-TGFCoolingReview @params -Action Apply -Confirmed -Stamp $p.Stamp
if($a.Success -or $script:writes -ne 2){throw 'Stale stamp accepted'}
if((Get-TGFCoolingSpec 'Akkubetrieb · Passiv').Wanted -ne 0 -or (Get-TGFCoolingSpec 'Akkubetrieb · Aktiv').Mode -ne 'DC'){throw 'Option mapping incorrect'}
$script:value=9
$p=Invoke-TGFCoolingReview @params
if($p.Success){throw 'Unsupported value accepted'}
'PASS CoolingReview: options, preview, apply, undo, scheme change and stale stamp'
