#Requires -Version 5.1
# In-memory mocks. No real Registry or filesystem mutations.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\GraphicsPreferences.ps1')
$script:build=22621;$script:locked=$false;$script:writes=0;$script:backup=@{}
$script:state=@{Path=$script:TGFGraphicsTarget.Path;Name=$script:TGFGraphicsTarget.Name;Exists=$true;Kind='String';Value=' Other = x ; VRROptimizeEnable = 0 ;';WireBytes=$null}
function Get-TGFGraphicsBuild {$script:build}
function Get-TGFGraphicsConflict {$script:locked}
function Read-TGFGraphicsBackup {param($Field) if($script:backup.ContainsKey($Field)){return $script:backup[$Field]};return $null}
function Save-TGFGraphicsBackup {param($Record) if($script:backup.ContainsKey($Record.Field)){throw 'Backup exists'};$script:backup[$Record.Field]=$Record}
function Remove-TGFGraphicsBackup {param($Field) $script:backup.Remove($Field)}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param([scriptblock]$Operation) & $Operation}
function Read-TGFRegistryValue {param($Target) $script:state.Clone()}
function Test-TGFRegistryEqual {param($Actual,$Target)
 if($Actual.Exists -ne $Target.Exists){return $false}
 if(-not $Target.Exists){return $true}
 return $Actual.Kind -eq $Target.Kind -and $Actual.Value -ceq $Target.Value
}
function Write-TGFRegistryValue {param($Target,$Expected)
 if(-not (Test-TGFRegistryEqual $script:state $Expected)){throw 'Concurrent change'}
 $script:writes++
 $script:state=@{Path=$Target.Path;Name=$Target.Name;Exists=$Target.Exists;Kind=$Target.Kind;Value=$Target.Value;WireBytes=$null}
}
if($script:TGFGraphicsMap.Count -ne 5){throw 'Wrong ID coverage'}
foreach($id in $script:TGFGraphicsMap.Keys){
 $p=Invoke-TGFGraphicsPreference -Id $id -Action Preview
 if(-not $p.Success -or -not $p.Stamp){throw "Preview failed for $id : $($p.Message)"}
}
$script:build=22000
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
if($r.Success -or $r.CanApply){throw 'Windows 11 22H2 gate failed'}
$script:build=22621
$bad=@(
 'SwapEffectUpgradeEnable=1;SwapEffectUpgradeEnable=0;'
 'VRROptimizeEnable=2;'
 'Other=ok; not-a-field'
 'VRROptimizeEnable=1;vRrOptimizeEnable=1;'
)
foreach($inputValue in $bad){
 $failed=$false;try{$null=ConvertFrom-TGFGraphicsValue $inputValue}catch{$failed=$true}
 if(-not $failed){throw "Bad input accepted: $inputValue"}
}
$raw='  X =  a=b  ; SwapEffectUpgradeEnable = 0 ;  Foo=9;'
$want='  X =  a=b  ; SwapEffectUpgradeEnable = 1 ;  Foo=9;'
if((Set-TGFGraphicsField $raw 'SwapEffectUpgradeEnable' '1') -cne $want){throw 'Whitespace or foreign field lost'}
$original=$script:state.Value
$p=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Apply -Stamp $p.Stamp -Confirmed
if(-not $r.Success -or -not $r.Changed -or -not $r.HasBackup -or $script:state.Value -cne ($original+'SwapEffectUpgradeEnable=1;')){throw "Apply failed: $($r.Message)"}
# Alias of identical field shares its backup and cannot overwrite it.
$alias=Invoke-TGFGraphicsPreference -Id TGF-GPU-012 -Action Preview
if(-not $alias.Success -or -not $alias.HasBackup -or $alias.CanApply){throw 'Alias did not share backup'}
# Apply the second independent field; later undo the first without overwriting the second.
$p2=Invoke-TGFGraphicsPreference -Id TGF-GAM-006 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-GAM-006 -Action Apply -Stamp $p2.Stamp -Confirmed
if(-not $r.Success -or $script:state.Value -notmatch 'VRROptimizeEnable = 1'){throw "Second field apply failed: $($r.Message)"}
$u=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
$script:locked=$true;$count=$script:writes
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Undo -Stamp $u.Stamp -Confirmed
if($r.Success -or $script:writes -ne $count -or -not $script:backup.ContainsKey('SwapEffectUpgradeEnable')){throw 'Whole-value backup conflict did not protect undo'}
$script:locked=$false
$u=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Undo -Stamp $u.Stamp -Confirmed
if(-not $r.Success -or $script:state.Value -match 'SwapEffectUpgradeEnable' -or $script:state.Value -notmatch 'VRROptimizeEnable = 1'){throw "Undo destroyed other field: $($r.Message)"}
$u=Invoke-TGFGraphicsPreference -Id TGF-GAM-006 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-GAM-006 -Action Undo -Stamp $u.Stamp -Confirmed
if(-not $r.Success -or $script:state.Value -cne $original){throw "Second undo failed: $($script:state.Value) $($r.Message)"}
# Opposite target under an owned field cannot replace its backup. Same-value alias can restore it.
$p=Invoke-TGFGraphicsPreference -Id TGF-GAM-006 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-GAM-006 -Action Apply -Stamp $p.Stamp -Confirmed
$opposite=Invoke-TGFGraphicsPreference -Id TGF-GPU-005-GPU-EXTENDED -Action Preview
if($opposite.Success -or -not $opposite.HasBackup -or $opposite.CanApply){throw 'Opposite target did not conflict'}
$u=Invoke-TGFGraphicsPreference -Id TGF-PWR-VRR-001 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-PWR-VRR-001 -Action Undo -Stamp $u.Stamp -Confirmed
if(-not $r.Success -or $script:state.Value -cne $original){throw 'Same-value alias cannot safely restore'}
# Missing value is removed again when no other fields changed.
$script:state.Exists=$false;$script:state.Value='';$script:state.Kind=''
$p=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Apply -Stamp $p.Stamp -Confirmed
$u=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Undo -Stamp $u.Stamp -Confirmed
if(-not $r.Success -or $script:state.Exists){throw 'Originally missing value was not removed'}
# Stale preview, competing TGF owner and unsupported types never write.
$script:state.Exists=$true;$script:state.Kind='String';$script:state.Value='Other=x;'
$p=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
$script:state.Value='Other=y;';$w=$script:writes
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Apply -Stamp $p.Stamp -Confirmed
if($r.Success -or $script:writes -ne $w){throw "Stale preview accepted: success=$($r.Success) writes=$script:writes before=$w stampBefore=$($p.Stamp) stampNow=$($r.Stamp) msg=$($r.Message)"}
$script:locked=$true;$p=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
if(-not $p.Success -or $p.CanApply){throw 'Competing backup not detected'}
$script:locked=$false;$script:state.Kind='DWord'
$r=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
if($r.Success){throw 'Wrong Registry type accepted'}
# Exercise the real snapshot validator with filesystem APIs mocked.
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'core\GraphicsPreferences.ps1'),[ref]$tokens,[ref]$errors)
if($errors.Count){throw 'Parser error'}
$definition=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Read-TGFGraphicsBackup'},$true)
Invoke-Expression $definition.Extent.Text
function Test-Path {param($LiteralPath,$PathType) $true}
function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction) [pscustomobject]@{PSIsContainer=$false;Attributes=[IO.FileAttributes]::Normal;Length=100}}
$script:mockRecord=@{Version=1;Field='SwapEffectUpgradeEnable';OwnerId='TGF-DX-003';Applied='1';OriginalExists=$true;OriginalRaw='A=9;';AppliedRaw='A=9;SwapEffectUpgradeEnable=1;'}
function Import-Clixml {param($LiteralPath,$ErrorAction) $script:mockRecord}
$record=Read-TGFGraphicsBackup 'SwapEffectUpgradeEnable'
if(-not $record -or $record.OriginalRaw -cne 'A=9;'){throw 'Valid backup rejected'}
$script:mockRecord.OwnerId='TGF-GAM-006';$failed=$false
try{Read-TGFGraphicsBackup 'SwapEffectUpgradeEnable'}catch{$failed=$true}
if(-not $failed){throw 'Backup ownership mismatch accepted'}
$script:mockRecord.OwnerId='TGF-DX-003';$script:mockRecord.AppliedRaw='A=10;SwapEffectUpgradeEnable=1;';$failed=$false
try{Read-TGFGraphicsBackup 'SwapEffectUpgradeEnable'}catch{$failed=$true}
if(-not $failed){throw 'Backup rewriting a foreign segment accepted'}
'PASS five IDs, Windows gate, exact merge, aliases, independent undo, missing value, conflict, stale stamps and snapshot validation'