#Requires -Version 5.1
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-zA-Z]+$')][string]$Tool,
    $Owner, [switch]$SelfTest, [string]$PlanPath
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$all = Get-Content -LiteralPath (Join-Path $root 'modules.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$moduleInfo = @($all | Where-Object id -eq $Tool)
if ($moduleInfo.Count -ne 1 -or $moduleInfo[0].script -notmatch '^[A-Za-z0-9]+$' -or
    $moduleInfo[0].entry -notmatch '^Show-TGF[A-Za-z0-9]+$') { throw "Unbekanntes Werkzeug: $Tool" }
$toolSpec = $moduleInfo[0]
if ($toolSpec.admin -and -not $SelfTest) {
    $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Administratorrechte erforderlich.' }
}
$script:ModuleRoot = $root
if ($Tool -eq 'PowerExtras') {
    . (Join-Path $root 'core\ProcessBoost.ps1')
    . (Join-Path $PSScriptRoot 'ProcessBoostView.ps1')
}
if ($Tool -eq 'ActionWorkflow') {
    # Keep nested view functions in the root of the tool runspace so event
    # script blocks still see the translators after the first click.
    . (Join-Path $PSScriptRoot 'WinUtilActionsView.ps1')
    . (Join-Path $PSScriptRoot 'SetupPlanView.ps1')
    . (Join-Path $root 'core\WinUtilImport.ps1')
    . (Join-Path $root 'core\WinUtilActions.ps1')
}
if ($Tool -in 'PrivacyProfiles','ActionWorkflow') {
    . (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
    . (Join-Path $root 'core\SetupPlan.ps1')
}
if ($Tool -in 'Pointer','Experiment','ShellPreferences') {
    . (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly:$SelfTest
    . (Join-Path $root 'core\Planner.ps1')
}
# Dot-source dependencies in the isolated module runspace so WPF event
# closures resolve their functions even after the initial setup scope exits.
$coreFile = Join-Path $root ('core\' + ($toolSpec.script -replace 'View$','') + '.ps1')
if ($Tool -in 'ChocolateyQueue','ShellPreferences','AccountProfiles','PrivacyProfiles','ActionWorkflow','ReviewLab','WinUtil','Gaming','Guided','Maintenance','Services','DefenderStatus','RegistryBackup','Panels','Advisor','Features','Appx','Updates','Sandbox','SystemDiff','Facts','Media','PowerExtras','Events','PrecisionInput','Terminal','Apps','Migration','Drift','Repair','Readiness','GameTrials','Stability','Network','Power','Hardware','Display','Studio','Mixer','Community','Input','Pointer','Tips','Startup','Extended' -and (Test-Path -LiteralPath $coreFile)) {
    . $coreFile
}
$moduleFile = Join-Path $PSScriptRoot ($toolSpec.script + '.ps1')
. $moduleFile
$callArgs = @{ SelfTest = $SelfTest.IsPresent }
if ($Owner) { $callArgs.Owner = $Owner }
if ($PlanPath) {
    if($Tool -eq 'WinUtil'){$callArgs.ActionKey=$PlanPath}
    elseif($Tool -eq 'Online'){$callArgs.InitialKind=$PlanPath}
    elseif($Tool -eq 'Katalog'){$callArgs.SharedProfile=$PlanPath}
    elseif($Tool -eq 'ReviewLab'){$callArgs.InitialId=$PlanPath}
    elseif($Tool -eq 'Setup'){$callArgs.PlanPath=$PlanPath}
    else{throw 'Ein Plan gehört ins Werkzeug Setup-Plan.'}
}
if ($SelfTest) {
    $result = @(& $toolSpec.entry @callArgs)
    $proof = $result | Select-Object -Last 1
    if ($Tool -eq 'Katalog') {
        if ($proof -notlike 'PASS:*') { throw 'Fehler im Katalogfenster.' }
    } elseif ($Tool -eq 'Input') {
        if (-not $proof.Window -or -not $proof.Controls.Count) { throw 'Eingabefenster nicht geladen.' }

    } elseif (-not $proof.Success) { throw "Fehler in $Tool." }
    if ($proof.Window) { $proof.Window.Close() }
    "TGF_OK_$Tool"
} else {
    & $toolSpec.entry @callArgs | Out-Null
}
