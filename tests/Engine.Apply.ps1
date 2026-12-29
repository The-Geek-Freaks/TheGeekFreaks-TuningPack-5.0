#Requires -Version 5.1
# Prove Apply -> repeated Apply -> Undo with the actual journal serializer.
# No registry/file providers are used for writes, even in elevated test sessions.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
$script:CachedOSInfo = @{ IsW10 = $false; IsW11 = $true; IsLTSC = $false; Build = 26100 }
$sample = Get-TGFTweakCatalog | Where-Object { $_.Id -eq 'TGF-FPS-001' }
if (-not $sample -or @(Get-TGFRegistryPlan $sample.ApplyCommand).Count -ne 1) { throw 'Fixture changed' }
$script:logs = @()
$script:snapshot = $null
$script:current = @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'AutoGameModeEnabled'; Exists = $true; Value = 0; Kind = 'DWord' }
function Assert-TGFWriteAccess {}
function Invoke-TGFSafeCommand { throw 'No fallback command allowed' }
function Read-TGFRegistryValue { $script:current.Clone() }
function Write-TGFRegistryValue { param($Target) $script:current = $Target.Clone() }
function Add-Content { param($LiteralPath,$Value,$Encoding,$ErrorAction) $script:logs += ($Value | ConvertFrom-Json) }
function Get-ChildItem { param($LiteralPath,$Filter,[switch]$File,$ErrorAction) if ($Filter -ne '*.clixml') { throw 'Unexpected inventory' }; @() }
function Test-Path { param($LiteralPath) return $null -ne $script:snapshot }
function Export-Clixml {
    param($LiteralPath,$Depth,[switch]$NoClobber,[Parameter(ValueFromPipeline)]$InputObject)
    process { $script:snapshot = $InputObject.Clone() }
}
function Import-Clixml { param($LiteralPath) $script:snapshot }
function Remove-Item { param($LiteralPath) $script:snapshot = $null }
foreach ($attempt in 1,2) {
    $outcome = Invoke-TGFApply $sample
    if (-not $outcome.Success -or $script:current.Value -ne 1 -or $script:snapshot.Value -ne 0) { throw "Apply failed: $($outcome.Error)" }
}
$outcome = Invoke-TGFUndo $sample
if (-not $outcome.Success -or $script:current.Value -ne 0 -or $script:snapshot) { throw 'Restore failed' }
$outcome = Invoke-TGFUndo $sample
if ($outcome.Success -or $script:current.Value -ne 0) { throw 'Accepted an unsafe second undo' }
if ($script:logs.Count -ne 4 -or $script:logs[3].Success -or $script:logs[0].StateBefore.Value -or -not $script:logs[0].StateAfter.Value) {
    throw 'Journal state does not match applied values'
}
'PASS: repeated apply, original-value restore, missing snapshot and JSON journal'
# Simulate a failure after registry writes. The snapshot must remain recoverable.
function Add-Content { throw 'simulated journal failure' }
$outcome = Invoke-TGFApply $sample -WarningAction SilentlyContinue
if ($outcome.Success -or $script:current.Value -ne 1 -or -not $script:snapshot) { throw 'Failed apply journal lost recovery snapshot' }
$outcome = Invoke-TGFUndo $sample -WarningAction SilentlyContinue
if ($outcome.Success -or $script:current.Value -ne 0 -or -not $script:snapshot) { throw 'Failed undo journal lost recovery snapshot' }
function Add-Content { param($LiteralPath,$Value,$Encoding,$ErrorAction) $script:logs += ($Value | ConvertFrom-Json) }
$outcome = Invoke-TGFUndo $sample
if (-not $outcome.Success -or $script:snapshot) { throw 'Undo retry could not clear recovered snapshot' }
function Invoke-TGFProbe { @{ Success = $false; ErrorMessage = 'simulated probe failure'; State = @{} } }
$outcome = Invoke-TGFApply $sample
if ($outcome.Success -or $script:current.Value -ne 0 -or $script:snapshot) { throw 'Failed pre-probe must prevent writes' }
'PASS: journal failure recovery and probe failure'
