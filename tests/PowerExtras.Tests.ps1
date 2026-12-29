#Requires -Version 5.1
# Only mocks, no power API or disk writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\PowerExtras.ps1')
$script:testPlan='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
$script:value=120
$script:writes=0
$script:removed=$false
function Get-TGFPowerExtraPlan {$script:testPlan}
function Get-TGFPowerExtraValue {param($Setting,$Mode,$Plan) $script:value}
function Set-TGFPowerExtraNativeValue {param($Setting,$Mode,$Plan,$Value) $script:value=$Value;$script:writes++}
function Activate-TGFPowerExtraPlan {param($Plan) Confirm-TGFPowerExtraPlan $Plan}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) '{"Version":1,"Setting":"LockedDisplay","Mode":"AC","Plan":"aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa","Original":60,"Applied":120}'}
function Remove-Item {param($LiteralPath,$ErrorAction) $script:removed=$true}
$restored=Restore-TGFPowerExtraValue -Setting LockedDisplay -Mode AC -Plan $script:testPlan
if(-not $restored.Success -or $script:value -ne 60 -or $script:writes -ne 1 -or -not $script:removed){throw 'Restore failed'}
$script:value=300;$script:writes=0;$script:removed=$false
$rejected=$false;try {Restore-TGFPowerExtraValue -Setting LockedDisplay -Mode AC -Plan $script:testPlan}catch{$rejected=$true}
if(-not $rejected -or $script:writes -or $script:removed){throw 'External change overwritten'}
$rejected=$false;try {Restore-TGFPowerExtraValue -Setting LockedDisplay -Mode AC -Plan 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'}catch{$rejected=$true}
if(-not $rejected -or $script:writes){throw 'Wrong plan accepted'}
$rejected=$false;try {Set-TGFPowerExtraValue -Setting Lid -Mode DC -Plan $script:testPlan -Expected 300 -Target 0}catch{$rejected=$true}
if(-not $rejected -or $script:writes){throw 'Dangerous lid target accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\PowerExtrasView.ps1')
if(-not (Show-TGFPowerExtras -SelfTest).Success){throw 'WPF failed'}
'PASS plan and value conflict guards, restore, lid bounds and WPF'

& {
 $script:journal=@{}
 function Test-Path {param($LiteralPath) $script:journal.ContainsKey($LiteralPath)}
 function Save-TGFPowerExtraRecord {param($Path,$Record) $script:journal[$Path]=($Record|ConvertTo-Json -Compress)}
 function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:journal[$LiteralPath]}
 function Remove-Item {param($LiteralPath,$ErrorAction) $script:journal.Remove($LiteralPath)}
 foreach($id in $script:PowerExtraItems.Keys){foreach($mode in 'AC','DC'){
    $script:value=0;$goal=$script:PowerExtraItems[$id].Values[0]
    $r=Set-TGFPowerExtraValue -Setting $id -Mode $mode -Plan $script:testPlan -Expected 0 -Target $goal
    if(-not $r.Success -or $value -ne $goal -or $journal.Count -ne 1){throw "Missing apply $id $mode"}
    $r=Restore-TGFPowerExtraValue -Setting $id -Mode $mode -Plan $script:testPlan
    if(-not $r.Success -or $value -ne 0 -or $journal.Count){throw "Restore failed $id $mode"}
 }}
}
'PASS six AC/DC settings with write, backup, readback and restore in memory'
