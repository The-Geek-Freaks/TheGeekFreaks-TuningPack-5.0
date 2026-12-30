#Requires -Version 5.1
# In-memory registry and snapshots only; no host writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\RegistryChanges.ps1')
. (Join-Path $PSScriptRoot '..\src\core\PointerSettings.ps1')
$script:Config=@{BackupPath='C:\Mock\Backup'};$script:memory=@{};$script:files=@{};$script:targets=@{};$script:failTarget=$false
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param([scriptblock]$Operation) & $Operation}
function Get-ChildItem {param($LiteralPath,$Filter,[switch]$File,$ErrorAction) @()}
function Test-Path {param($LiteralPath) return $script:files.ContainsKey($LiteralPath)}
function Read-TGFRegistryValue {param($Target) $key=$Target.Name;if($script:memory.ContainsKey($key)){return $script:memory[$key].Clone()};return @{Path=$Target.Path;Name=$key;Exists=$false}}
function Write-TGFRegistryValue {param($Target,$Expected) if($Expected -and !(Test-TGFRegistryEqual (Read-TGFRegistryValue $Target) $Expected)){throw 'Simulated compare conflict'};if($Target.Exists){$script:memory[$Target.Name]=$Target.Clone()}else{$script:memory.Remove($Target.Name)}}
function Export-Clixml {param($LiteralPath,$Depth,[switch]$NoClobber,[Parameter(ValueFromPipeline)]$InputObject) begin{$all=@()} process{$all+=,$InputObject.Clone()} end{$script:files[$LiteralPath]=$all}}
function Import-Clixml {param($LiteralPath,$ErrorAction) return $script:files[$LiteralPath]}
function Remove-Item {param($LiteralPath,$ErrorAction) $script:files.Remove($LiteralPath)}
function Read-TGFUserRegistryTarget {param($Id,$Plan) if(!$script:targets.ContainsKey($Id)){return $null};return ,@($script:targets[$Id]|ForEach-Object {$_.Clone()})}
function Write-TGFUserRegistryTarget {param($Id,$Plan,$Previous) if($script:failTarget){throw 'Simulated target save failure'};$script:targets[$Id]=@($Plan|ForEach-Object {$_.Clone()})}
function Remove-TGFUserRegistryTarget {param($Id) $script:targets.Remove($Id)}
$id='TGF-USER-KEYSPEED';$original=Get-TGFPointerTarget -Id $id -Value 5;$script:memory[$original.Name]=$original.Clone()
$null=Set-TGFPointerSetting -Id $id -Value 20
$null=Set-TGFPointerSetting -Id $id -Value 25
if($script:memory[$original.Name].Value -cne '25' -or $script:targets[$id][0].Value -cne '25'){throw 'Repeat apply not tracked'}
$foreign=Get-TGFPointerTarget -Id $id -Value 12;$script:memory[$foreign.Name]=$foreign.Clone()
try{$null=Set-TGFPointerSetting -Id $id -Value 12 -Undo;throw 'Foreign undo accepted'}catch{if($_.Exception.Message -eq 'Foreign undo accepted'){throw}}
try{$null=Set-TGFPointerSetting -Id $id -Value 28;throw 'Foreign reapply accepted'}catch{if($_.Exception.Message -eq 'Foreign reapply accepted'){throw}}
if($script:memory[$original.Name].Value -cne '12' -or !$script:targets.ContainsKey($id)){throw 'Foreign state or target changed'}
$script:memory[$original.Name]=(Get-TGFPointerTarget -Id $id -Value 25)
$null=Set-TGFPointerSetting -Id $id -Value 0 -Undo
if($script:memory[$original.Name].Value -cne '5' -or $script:targets.ContainsKey($id) -or $script:files.Count){throw 'Original or cleanup failed'}
# Older snapshots carry no trusted target. Do not infer it from the slider.
$old=Get-TGFPointerTarget -Id $id -Value 5;$script:files[(Join-Path $script:Config.BackupPath ($id+'.clixml'))]=@($old)
$script:memory[$old.Name]=(Get-TGFPointerTarget -Id $id -Value 20)
try{$null=Set-TGFPointerSetting -Id $id -Value 20 -Undo;throw 'Legacy foreign state accepted'}catch{if($_.Exception.Message -eq 'Legacy foreign state accepted'){throw}}
if($script:memory[$old.Name].Value -cne '20'){throw 'Legacy state overwritten'}
# Explicit new apply establishes an owned target while preserving original backup.
$null=Set-TGFPointerSetting -Id $id -Value 24
$null=Set-TGFPointerSetting -Id $id -Value 0 -Undo
if($script:memory[$old.Name].Value -cne '5'){throw 'Legacy original not preserved'}
# If recording the target fails, revert only our attempted registry change.
$script:failTarget=$true;$script:memory[$old.Name]=(Get-TGFPointerTarget -Id $id -Value 5)
try{$null=Set-TGFPointerSetting -Id $id -Value 29;throw 'Target save failure ignored'}catch{if($_.Exception.Message -eq 'Target save failure ignored'){throw}}
if($script:memory[$old.Name].Value -cne '5'){throw 'Failed target write not compensated'}
'PASS repeated pointer apply, exact undo, foreign conflicts, legacy recovery and target-write failure'

# A failed update of an existing target must retain both previous value and target.
$script:failTarget=$false;$script:files.Clear();$script:targets.Clear();$script:memory[$old.Name]=(Get-TGFPointerTarget -Id $id -Value 5)
$null=Set-TGFPointerSetting -Id $id -Value 18
$script:failTarget=$true
try{$null=Set-TGFPointerSetting -Id $id -Value 22;throw 'Repeat target failure ignored'}catch{if($_.Exception.Message -eq 'Repeat target failure ignored'){throw}}
if($script:memory[$old.Name].Value -cne '18' -or $script:targets[$id][0].Value -cne '18'){throw 'Previous applied target was not retained'}
$script:failTarget=$false;$null=Set-TGFPointerSetting -Id $id -Value 0 -Undo
if($script:memory[$old.Name].Value -cne '5'){throw 'Undo after failed update did not restore original'}
# Cleanup failure after successful restore must not claim that the value is still changed.
$null=Set-TGFPointerSetting -Id $id -Value 17
function Remove-Item {param($LiteralPath,$ErrorAction) throw 'simulated snapshot cleanup failure'}
try{$null=Set-TGFPointerSetting -Id $id -Value 0 -Undo;throw 'Cleanup failure ignored'}catch{if($_.Exception.Message -notmatch 'Wert wiederhergestellt'){throw}}
if($script:memory[$old.Name].Value -cne '5' -or !$script:files.Count){throw 'Restored value or remaining backup not reported correctly'}
'PASS failed target replacement retains previous target, cleanup failure reports restored value'
