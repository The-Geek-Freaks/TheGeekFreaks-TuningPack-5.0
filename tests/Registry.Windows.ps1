# Windows PowerShell 5.1. Use a guard-owned file, or let an isolated test
# machine generate a new name. Never accept arbitrary caller-provided targets.
[CmdletBinding(DefaultParameterSetName='Owned')]
param(
    [Parameter(Mandatory,ParameterSetName='Owned')][string]$SnapshotFile,
    [Parameter(Mandatory,ParameterSetName='Temporary')][switch]$TemporarySnapshot
)
$ErrorActionPreference = 'Stop'
if ($TemporarySnapshot) {
    $SnapshotFile = [IO.Path]::Combine([IO.Path]::GetTempPath(), 'tgf5-registry-' + [guid]::NewGuid().ToString('N') + '.clixml')
    if (Test-Path -LiteralPath $SnapshotFile) { throw 'Unexpected snapshot collision' }
} else {
    if (-not [IO.Path]::IsPathRooted($SnapshotFile)) { throw 'SnapshotFile must be an absolute owned disposable path' }
    $SnapshotFile = [IO.Path]::GetFullPath($SnapshotFile)
    $guardRoot = [IO.Path]::GetFullPath((Microsoft.PowerShell.Management\Join-Path $env:USERPROFILE '.codex\agent-scratch\'))
    if (-not $SnapshotFile.StartsWith($guardRoot, [StringComparison]::OrdinalIgnoreCase) -or $SnapshotFile -notmatch '\\artifacts\\[a-f0-9]{32}\.clixml$') { throw 'SnapshotFile must be a guard-owned CLIXML artifact' }
}
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src/core/RegistryChanges.ps1')
. (Join-Path $root 'src/core/MouseFix.ps1')
$script:Config = @{ BackupPath = '__isolated_snapshot__' }
$script:SnapshotFile = $SnapshotFile
function Join-Path { param($Path, $ChildPath) if ($Path -eq '__isolated_snapshot__') { return $script:SnapshotFile }; Microsoft.PowerShell.Management\Join-Path $Path $ChildPath }
$testName = 'TGF5-Test-' + [guid]::NewGuid().ToString('N')
$parent = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software', $true)
$testRoot = $null
$createdRoot = $false
try {
    if (!$TemporarySnapshot -and [IO.File]::Exists($SnapshotFile)) { if ((Get-Item -LiteralPath $SnapshotFile).Length -ne 0) { throw 'Snapshot file must be absent or empty' }; [IO.File]::Delete($SnapshotFile) }
    $existingRoot = $parent.OpenSubKey($testName)
    if ($existingRoot) { $existingRoot.Dispose(); throw 'Registry test key already exists' }
    $testRoot = $parent.CreateSubKey($testName)
    $createdRoot = $true
    $script:testHKCU = $testRoot.CreateSubKey('HKCU')
    $script:testHKLM = $testRoot.CreateSubKey('HKLM')
    function Get-TGFRegistryHive { param([string]$Path) if ($Path.StartsWith('HKCU:\', [StringComparison]::OrdinalIgnoreCase)) { return $script:testHKCU }; if ($Path.StartsWith('HKLM:\', [StringComparison]::OrdinalIgnoreCase)) { return $script:testHKLM }; throw 'Unexpected hive' }
    foreach($hive in 'HKCU','HKLM'){
        $resolved=Resolve-TGFNativeRegistryPath ($hive+':\Software\Probe')
        if($resolved -cne "HKCU:\Software\$testName\$hive\Software\Probe"){throw 'Fixture redirection failed. No test writes permitted.'}
    }
    $count = 0
    function Get-ChildItem { param($LiteralPath,$Filter,[switch]$File,$ErrorAction)
        if ($LiteralPath -ne '__isolated_snapshot__' -or $Filter -ne '*.clixml') { throw 'Unexpected snapshot directory' }
        if ([IO.File]::Exists($script:SnapshotFile)) {
            [pscustomobject]@{Name='registrytest.clixml';BaseName='registrytest';FullName=$script:SnapshotFile}
        }
    }
    Microsoft.PowerShell.Management\Get-ChildItem (Microsoft.PowerShell.Management\Join-Path $root 'src/catalog/*.json') | ForEach-Object {
        $data = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($tweak in $data.tweaks) {
            $plan = @(Get-TGFRegistryPlan $tweak.applyCommand)
            if (-not $plan.Count) { continue }
            $before = @($plan | ForEach-Object { Read-TGFRegistryValue $_ })
            if ([IO.File]::Exists($SnapshotFile)) { throw 'Unexpected snapshot already exists' }
            Invoke-TGFRegistryChange -Id 'registrytest' -Plan $plan
            if (-not (Test-TGFRegistryPlan $plan)) { throw "Apply mismatch $($tweak.id)" }
            Invoke-TGFRegistryChange -Id 'registrytest' -Plan $plan
            Invoke-TGFRegistryChange -Id 'registrytest' -Plan $plan -Undo
            if (-not (Test-TGFRegistryPlan $before)) { throw "Restore mismatch $($tweak.id)" }
            $count++
        }
    }
    # Existing values of different types must survive the mouse change exactly.
    Write-TGFRegistryValue @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'MouseSensitivity'; Exists = $true; Kind = 'String'; Value = '7' }
    Write-TGFRegistryValue @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'SmoothMouseXCurve'; Exists = $true; Kind = 'Binary'; Value = [byte[]](3,1,4,1,5) }
    Write-TGFRegistryValue @{ Path = 'HKCU:\Control Panel\Mouse'; Name = 'SmoothMouseYCurve'; Exists = $true; Kind = 'DWord'; Value = 42 }
    foreach ($scale in @(100,125,150,175,200,225,250,300,350)) {
        $plan = @(Get-TGFMousePlan $scale)
        $before = @($plan | ForEach-Object { Read-TGFRegistryValue $_ })
        if ([IO.File]::Exists($SnapshotFile)) { throw 'Unexpected snapshot already exists' }
        Invoke-TGFRegistryChange -Id 'mousetest' -Plan $plan
        if (-not (Test-TGFRegistryPlan $plan)) { throw "Mouse apply mismatch $scale" }
        Invoke-TGFRegistryChange -Id 'mousetest' -Plan $plan -Undo
        if (-not (Test-TGFRegistryPlan $before)) { throw "Mouse restore mismatch $scale" }
    }
    if ([IO.File]::Exists($SnapshotFile)) { throw "Snapshot still present after undo" }
    "PASS: $count registry plans and 9 mouse scales"
} finally {
    if ($script:testHKCU) { $script:testHKCU.Dispose() }
    if ($script:testHKLM) { $script:testHKLM.Dispose() }
    if ($testRoot) { $testRoot.Dispose() }
    if ($parent -and $createdRoot) { if ($testName -notmatch '^TGF5-Test-[a-f0-9]{32}$') { throw 'Invalid cleanup target' }; $parent.DeleteSubKeyTree($testName, $false); if ($parent.OpenSubKey($testName)) { throw 'Registry test key cleanup failed' }; $parent.Dispose() }
    if ($parent -and -not $createdRoot) { $parent.Dispose() }
    # On failure, leave any snapshot for inspection. Its ownership is uncertain.
}
