#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\Diagnostics.ps1')
function Get-CimInstance { param($ClassName, $Filter) throw 'simulated collection failure' }
function Get-Partition { param($DriveLetter) throw 'simulated volume failure' }
function Get-NetRoute { param($DestinationPrefix) throw 'simulated route failure' }
function powercfg.exe { $global:LASTEXITCODE = 1 }
function Test-Path { param($LiteralPath) throw 'simulated registry failure' }
function Get-ItemProperty { param($LiteralPath, $Name) throw 'simulated registry failure' }
$items = @(Get-TGFDiagnostics)
if ($items.Count -lt 7) { throw 'Expected independent diagnostics despite collection failures' }
foreach ($item in $items) {
    if ($item.Status -ne 'Unknown') { throw "Failure incorrectly reported as $($item.Status): $($item.Title)" }
    foreach ($field in @('Section','Title','Status','Value','Detail','SettingsUri')) {
        if (-not $item.PSObject.Properties[$field]) { throw "Missing field: $field" }
    }
    if ([string]::IsNullOrWhiteSpace($item.Detail)) { throw 'Missing failure reason' }
}
Write-Output 'PASS: collector failures remain independent, structured, and Unknown'