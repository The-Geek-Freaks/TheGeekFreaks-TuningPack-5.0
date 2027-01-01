#Requires -Version 5.1
# Exercise the release catalog and the public export contracts without changing Windows.
$ErrorActionPreference = 'Stop'
$root = Join-Path (Split-Path -Parent $PSScriptRoot) 'src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'core\SetupWizard.ps1')
. (Join-Path $root 'gui\StartCenter.ps1')
. (Join-Path $root 'gui\BenchmarkView.ps1')
$all = @(Get-TGFTweakCatalog)
$index = @{}
foreach ($item in $all) { $index[$item.Id] = $item }
$targets = @{}
foreach ($item in $all) {
    foreach ($target in @(Get-TGFTweakTargets $item)) {
        if (-not $targets.ContainsKey($target)) { $targets[$target]=@() }
        $targets[$target] += $item.Id
    }
}
$new = @($all | Where-Object Id -like 'TGF-52-*')
if ($new.Count -ne 44) { throw 'New entries missing' }
foreach ($item in $new) {
    $plan = @(Get-TGFRegistryPlan $item.ApplyCommand)
    if ($plan.Count -ne 1 -or $item.MinBuild -lt 17763 -or -not $item.DescriptionDE) { throw "Invalid entry $($item.Id)" }
    $key = "$($plan[0].Path)\$($plan[0].Name)"
    if ($targets[$key].Count -gt 1) { throw "Duplicate target $key" }
}
$script:CachedOSInfo = @{ IsW11=$false; IsW10=$true; Build=19045; EditionID='Professional' }
if (-not $index['TGF-52-SCREENTEXT'].IsApplicable()) { throw 'Windows 10 secondary taskbar grouping missing' }
$script:CachedOSInfo = @{ IsW11=$true; IsW10=$false; Build=22000; EditionID='Core' }
if ($index['TGF-52-LOCK'].IsApplicable() -or $index['TGF-52-SCREENTEXT'].IsApplicable()) { throw 'Build or edition gate ignored' }
$script:CachedOSInfo = @{ IsW11=$true; IsW10=$false; Build=26100; EditionID='Professional' }
if (-not $index['TGF-52-LOCK'].IsApplicable() -or -not $index['TGF-52-SCREENTEXT'].IsApplicable() -or $index['TGF-52-WELCOME'].IsApplicable()) { throw 'Incorrect Windows Pro gating' }
$script:CachedOSInfo.EditionID = 'Enterprise'
if (-not $index['TGF-52-WELCOME'].IsApplicable()) { throw 'Enterprise setting missing' }
foreach ($name in 'Studio','Streaming','Precision','FileStudio') {
    $data = Get-TGFProfileDefinition $name
    $draft = Read-TGFSelectionProfile -Json ($data | ConvertTo-Json -Depth 8) -Index $index
    if (($draft.tweaks -join ',') -ne ($data.tweaks -join ',')) { throw "Profile import failed $name" }
}
$filtered = Read-TGFSelectionProfile -Json '{"name":"test","tweaks":["TGF-FPS-001"],"extra":"ignored"}' -Index $index
if ($filtered.ContainsKey('extra')) { throw 'Unexpected fields retained' }
foreach ($bad in '["TGF-FPS-001","TGF-FPS-001"]','["missing"]','"TGF-FPS-001"','[]') {
    $rejected=$false
    try { $null = Read-TGFSelectionProfile -Json ('{"name":"test","tweaks":'+$bad+'}') -Index $index } catch { $rejected=$true }
    if (-not $rejected) { throw 'Invalid selection accepted' }
}
if ((Get-RecommendedProfile -Answers @{1='streaming';2='beginner'}).ProfileId -ne 'Streaming') { throw 'Wizard dropped the streaming use case' }
$b = @{ Type='Before'; SchemaVersion=5; SystemInfo=@{MachineKey='private';VolumeKey='private'}; ComparisonConfig=@{MachineKey='private';TestVolume='private';CpuWorkers=4}; Incomplete=$true; TotalScore=1000; Statistics=@{}; Details=@{}; Scores=@{}; AppliedTweaks=@('private') }
$export = ConvertTo-TGFPublicBenchmark $b
if ($null -ne $export.Total -or ($export | ConvertTo-Json -Depth 10) -match 'private|MachineKey|VolumeKey|TestVolume|AppliedTweaks') { throw 'Invalid measurement export' }
$ui = Show-TGFBenchmarkView -SelfTest -TestResult $b
if (-not $ui.Success -or $ui.Rows -ne 5) { throw 'Missing result components in UI' }
'PASS: 44 unique targets, Windows editions, profile imports, wizard, export boundaries and WPF score rows'
