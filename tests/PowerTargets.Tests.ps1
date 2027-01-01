#Requires -Version 5.1
# Memory-only tests. No powercfg, PowrProf API, registry or file mutation.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $PSScriptRoot '..\src\core\PowerTargets.ps1')
$all=@(Get-TGFTweakCatalog)
$power=@($all|Where-Object {Get-TGFPowerTargetPlan $_.ApplyCommand})
if($power.Count -ne 64){throw "Power catalog recognition changed: $($power.Count)"}
foreach($expected in @(@('TGF-LAT-022','PERFCHECK'),@('TGF-LAT-025','PROCTHROTTLEMAX'))){
 $entry=@($power|Where-Object Id -ceq $expected[0])
 $target=Get-TGFPowerTargetPlan $entry[0].ApplyCommand
 if($entry.Count -ne 1 -or $target.Targets.Count -ne 1 -or $target.Targets[0].Guid -ne $expected[1] -or $target.Targets[0].Wanted -ne 100 -or $target.Targets[0].Mode -ne 'AC'){throw "Invalid catalog power target $($expected[0])"}
}
# The legacy /change options map minutes to the exact power setting in seconds.
$timeoutIds=@('TGF-PWE-004','TGF-PWE-005','TGF-PWE-008','TGF-PWE-009','TGF-PWR-003-POWER-PLAN-EXTENDED','TGF-PWR-004-POWER-PLAN-EXTENDED','TGF-PWR-005-POWER-PLAN-EXTENDED')
foreach($id in $timeoutIds){if(@($power|Where-Object Id -ceq $id).Count -ne 1){throw "Timeout missing: $id"}}
$change=Get-TGFPowerTargetPlan 'powercfg -change -monitor-timeout-ac 5; powercfg.exe /x monitor-timeout-dc 10'
if($change.Targets.Count -ne 2 -or $change.Targets[0].Wanted -ne 300 -or $change.Targets[1].Wanted -ne 600 -or $change.Targets[1].Mode -ne 'DC' -or $change.Targets[0].Guid -ne '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'){throw 'Timeout unit or setting mapping failed'}
foreach($entry in @(
 @('disk','0012ee47-9041-4b5d-9b77-535fba8b1442','6738e2c4-e8a5-4a42-b16a-e040e769756e'),
 @('standby','238c9fa8-0aad-41ed-83f4-97be242c8f20','29f6c1db-86da-48c5-9fdb-f2b67b1f44da'),
 @('hibernate','238c9fa8-0aad-41ed-83f4-97be242c8f20','9d7815a6-7ee4-497e-8888-515a05f02364')
)){$p=Get-TGFPowerTargetPlan ("powercfg /change {0}-timeout-ac 1" -f $entry[0]);if($p.Targets[0].Group -ne $entry[1] -or $p.Targets[0].Guid -ne $entry[2] -or $p.Targets[0].Wanted -ne 60){throw "Timeout GUID mismatch $($entry[0])"}}
foreach($s in @('powercfg /change monitor-timeout-ac 71582789','powercfg /change monitor-timeout-ac -1','powercfg /change monitor-timeout-ac 1; whoami','powercfg /change monitor-timeout-ac 1; powercfg /change monitor-timeout-ac 2','powercfg /change foo-timeout-ac 1','powercfg /hibernate off','powercfg /change monitor-timeout-ac 1; powercfg /setactive scheme_current')){if(Get-TGFPowerTargetPlan $s){throw "Unsafe timeout accepted: $s"}}
$a=Get-TGFPowerTargetPlan 'powercfg /SETACVALUEINDEX SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 100; powercfg /SETDCVALUEINDEX SCHEME_CURRENT SUB_PROCESSOR PROCTHROTTLEMIN 50; powercfg /SETACTIVE SCHEME_CURRENT'
if(-not $a -or $a.Targets.Count -ne 2 -or $a.Targets[1].Mode -ne 'DC' -or $a.Targets[0].Wanted -ne 100){throw 'Parser failed'}
foreach($s in @('powercfg /setacvalueindex scheme_current a b 5','powercfg /setacvalueindex scheme_current a b 5; whoami; powercfg /setactive scheme_current','powercfg /setacvalueindex scheme_current a b 5; powercfg /setacvalueindex scheme_current a b 4; powercfg /setactive scheme_current','powercfg /setacvalueindex other a b 4; powercfg /setactive scheme_current')){if(Get-TGFPowerTargetPlan $s){throw 'Unsafe command accepted'}}
$translated=ConvertFrom-TGFPowerTargetAliases @(
 '    GUID der Energieeinstellung: be337238-0d82-4146-a960-4f3749d470c7 (Boost)',
 '      GUID-Alias: PERFBOOSTMODE',
 '  Power Setting GUID: 0cc5b647-c1df-4637-891a-dec35c318583 (Minimum)',
 '      GUID Alias: CPMINCORES',
 '  GUID Alias: IGNORED')
if($translated.PERFBOOSTMODE -ne 'be337238-0d82-4146-a960-4f3749d470c7' -or $translated.CPMINCORES -ne '0cc5b647-c1df-4637-891a-dec35c318583' -or $translated.ContainsKey('IGNORED')){throw 'Wrong hidden alias parsing'}
$aliases=ConvertFrom-TGFPowerTargetAliases @('54533251-82be-4824-96c1-47b60b740d00  SUB_PROCESSOR','893dee8e-2bef-41e0-89c6-b55d0929964c    PROCTHROTTLEMIN')
if((Resolve-TGFPowerTarget SUB_PROCESSOR $aliases) -ne $aliases.SUB_PROCESSOR){throw 'Alias resolution failed'}
$bad=$false;try {Resolve-TGFPowerTarget 'UNKNOWN' $aliases}catch{$bad=$true};if(-not $bad){throw 'Unknown alias accepted'}
$script:aliasCalls=0;$script:failAliases=$true;$script:TGFPowerTargetAliasCache=$null
function Invoke-TGFPowerTargetAliasQuery { $script:aliasCalls++;if($script:failAliases){throw 'Mock unavailable'};return @('54533251-82be-4824-96c1-47b60b740d00  SUB_PROCESSOR') }
$bad=$false;try {Get-TGFPowerTargetAliases}catch{$bad=$true}
if(-not $bad -or $script:TGFPowerTargetAliasCache){throw 'Failed aliases cached'}
$script:failAliases=$false;$one=Get-TGFPowerTargetAliases;$one.SUB_PROCESSOR='changed';$two=Get-TGFPowerTargetAliases
if($script:aliasCalls -ne 2 -or $two.SUB_PROCESSOR -ne '54533251-82be-4824-96c1-47b60b740d00'){throw 'Successful aliases were not safely cached'}
$script:memory=@{};$script:values=@(20,30);$script:scheme='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';$script:failure=$false
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Get-TGFPowerTargetState {param($Plan)
 $rows=@(for($i=0;$i -lt $Plan.Targets.Count;$i++){[pscustomobject]@{Mode=$Plan.Targets[$i].Mode;Group='11111111-1111-1111-1111-111111111111';Guid='22222222-2222-2222-2222-222222222222';Value=$script:values[$i];Wanted=$Plan.Targets[$i].Wanted}})
 [pscustomobject]@{Scheme=$script:scheme;Targets=$rows}
}
function Set-TGFPowerTargetValues {param($Scheme,$Targets,$Field)
 for($i=0;$i -lt $Targets.Count;$i++){$script:values[$i]=[uint32]$Targets[$i].$Field;if($script:failure){$script:failure=$false;throw 'Simulated failure'}}
}
function Test-Path {param($LiteralPath,$PathType) $script:memory.ContainsKey($LiteralPath)}
function Get-ChildItem {param($LiteralPath,$Filter,[switch]$File,$ErrorAction) @()}
function Save-TGFPowerTargetSnapshot {param($Path,$Record) $script:memory[$Path]=($Record|ConvertTo-Json -Depth 6|ConvertFrom-Json)}
function Read-TGFPowerTargetSnapshot {param($Path) $script:memory[$Path]}
function Remove-TGFPowerTargetSnapshot {param($Path) $script:memory.Remove($Path)}
$r=Invoke-TGFPowerTargetChange -Id ONE -Plan $a
if(-not $r.Success -or $values[0] -ne 100 -or $values[1] -ne 50 -or $memory.Count -ne 1){throw 'Apply failed'}
$r=Invoke-TGFPowerTargetChange -Id ONE -Plan $a
if(-not $r.Success -or $memory.Count -ne 1){throw 'Reapplication replaced the snapshot'}
$r=Invoke-TGFPowerTargetChange -Id ONE -Plan $a -Undo
if(-not $r.Success -or $values[0] -ne 20 -or $values[1] -ne 30 -or $memory.Count){throw 'Undo failed'}
$null=Invoke-TGFPowerTargetChange -Id ONE -Plan $a
$script:values[0]=77;$bad=$false
try{Invoke-TGFPowerTargetChange -Id ONE -Plan $a -Undo}catch{$bad=$true}
if(-not $bad -or $values[0] -ne 77 -or $memory.Count -ne 1){throw 'External change overwritten'}
$script:values=@(100,50);$script:scheme='bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';$bad=$false
try{Invoke-TGFPowerTargetChange -Id ONE -Plan $a -Undo}catch{$bad=$true}
if(-not $bad -or $memory.Count -ne 1){throw 'Changed scheme accepted'}
$script:scheme='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';$null=Invoke-TGFPowerTargetChange -Id ONE -Plan $a -Undo
$script:failure=$true;$bad=$false
try{Invoke-TGFPowerTargetChange -Id TWO -Plan $a}catch{$bad=$true}
if(-not $bad -or $values[0] -ne 20 -or $values[1] -ne 30 -or $memory.Count -ne 1){throw 'Partial failure recovery failed'}
'PASS typed power parsing, aliases, original state, conflict and simulated recovery'
& {
 function Get-TGFPowerTargetState {param($Plan)
    [pscustomobject]@{Scheme=$script:scheme;Targets=@([pscustomobject]@{
        Mode='AC';Group='54533251-82be-4824-96c1-47b60b740d00'
        Guid='4d2b0152-7d5c-498b-88e2-34345392a2c5';Value=$script:values[0];Wanted=100
    })}
 }
 $script:memory=@{}
 $script:values=@(30)
 $plan=Get-TGFPowerTargetPlan ($power|Where-Object Id -ceq 'TGF-LAT-022').ApplyCommand
 $row=(Get-TGFPowerTargetState $plan).Targets[0]
 $row.Wanted=0
 $file=Join-Path $script:TGFPowerTargetFolder 'TGF-LAT-022.json'
 Save-TGFPowerTargetSnapshot $file @{Id='TGF-LAT-022';Version=1;Scheme=$script:scheme;Targets=@($row)}
 $script:values[0]=100
 $bad=$false
 try{Invoke-TGFPowerTargetChange -Id TGF-LAT-022 -Plan $plan -Undo}catch{$bad=$true}
 if(!$bad -or $script:values[0] -ne 100 -or !$script:memory.Count){throw 'Old receipt allowed overwriting a new setting'}
 $script:values[0]=30
 $null=Invoke-TGFPowerTargetChange -Id TGF-LAT-022 -Plan $plan -Undo
 if($script:values[0] -ne 30 -or $script:memory.Count){throw 'Failed to recover the original time check interval'}
}
'PASS legacy PERFCHECK recovery and drift guard'

# Exercise the new /change route using the same in-memory transaction mocks.
$script:memory=@{};$script:values=@(900,1200);$script:scheme='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'
$null=Invoke-TGFPowerTargetChange -Id TIMEOUT -Plan $change
if($values[0] -ne 300 -or $values[1] -ne 600){throw 'Timeout apply failed'}
$script:values[0]=301;$blocked=$false
try{Invoke-TGFPowerTargetChange -Id TIMEOUT -Plan $change -Undo}catch{$blocked=$true}
if(-not $blocked -or $values[0] -ne 301 -or $memory.Count -ne 1){throw 'Timeout drift was not blocked'}
$script:values[0]=300
$null=Invoke-TGFPowerTargetChange -Id TIMEOUT -Plan $change -Undo
if($values[0] -ne 900 -or $values[1] -ne 1200 -or $memory.Count){throw 'Timeout undo failed'}
'PASS timeout apply, drift guard and exact undo (in-memory)'
