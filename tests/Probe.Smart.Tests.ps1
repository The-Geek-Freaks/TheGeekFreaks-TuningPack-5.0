# Isolated regression test. Run with powershell.exe -File tests\Probe.Smart.Tests.ps1
$path = Join-Path (Split-Path $PSScriptRoot -Parent) 'src\core\SystemProbe.ps1'
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw $errors[0] }
$fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-TGFSmartOptimization' }, $true)
. ([scriptblock]::Create($fn.Extent.Text))
function Invoke-FullSystemProbe { @{} }
function Get-SmartTweakProfile { @{ Tweaks = @('good', 'bad', 'missing', 'unsafe') } }
function Get-TGFTweakCatalog {
    foreach ($id in @('good', 'bad', 'unsafe')) {
        $item = [pscustomobject]@{ Id = $id }
        $item | Add-Member ScriptMethod IsApplicable { $true }
        $item
    }
}
function Get-TGFSystemCompatibility { @{ Success = $true } }
function Test-TGFTweakCompatibility { param($TweakId, $CompatibilityResult) @{ Safe = ($TweakId -ne 'unsafe') } }
function Invoke-TGFApply { param($Tweak, $DryRun) @{ Success = ($Tweak.Id -eq 'good'); Error = 'mock failure' } }
$result = Invoke-TGFSmartOptimization
if ($result.Success -or $result.AppliedTweaks.Count -ne 1 -or $result.Errors.Count -ne 2 -or $result.SkippedTweaks.Count -ne 1) {
    throw 'Smart optimization did not report applied, failed, missing and incompatible tweaks correctly'
}
Write-Output 'PASS smart optimization outcomes'
