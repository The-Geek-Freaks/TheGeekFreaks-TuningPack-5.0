# Isolated regression tests. No system tweaks are run.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
foreach ($file in @('src/core/ProfileManager.ps1', 'src/core/StartupCheck.ps1')) {
    $tokens = $null; $errors = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $file), [ref]$tokens, [ref]$errors)
    if ($errors.Count) { throw $errors[0] }
    foreach ($fn in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { Invoke-Expression $fn.Extent.Text }
}
$script:calls = 0
function Get-TGFTweakCatalog { @([pscustomobject]@{ Id = 'present'; ProbeCommand = 'mock' }) }
function Assert-TGFBatchTargets { param($Catalog,$Ids) if ($Ids -contains "missing") { throw "bad preflight" } }
function Get-TGFSystemCompatibility { @{ Success = $true } }
function Test-TGFTweakCompatibility { @{ Safe = $true } }
function Invoke-TGFApply { param($Tweak, $Force) $script:calls++; @{ Success = $true } }
function Invoke-TGFProbe { param($Tweak) @{ Success = $true; State = @{ Value = 1 } } }
function Write-StartupLog { param($Message, $Level, $Component) }
$result = Invoke-TGFProfileFromData -ProfileData @{ tweaks = @('present', 'missing') }
if ($result.Success -or $script:calls -ne 0 -or $result.MissingIds[0] -ne 'missing') { throw 'Unknown ID must reject before any changes' }
$result = Invoke-TGFProfileFromData -ProfileData @{ tweaks = @('present') }
if (-not $result.Success -or $script:calls -ne 1) { throw 'Known ID failed' }
$json = '{"name":"x","tweaks":["present"],"systemSettings":{"powerPlan":null}}' | ConvertFrom-TGFProfileJson
if ($json -isnot [hashtable] -or $json.systemSettings -isnot [hashtable]) { throw 'Profile JSON conversion failed' }
$repair = Repair-TGFBrokenTweaks -BrokenTweaks @(@{TweakId='present'})
if ($repair.FailedCount -ne 0 -or $script:calls -ne 2) { throw 'Repair did not resolve catalog ID' }
'Profile regression tests passed'
