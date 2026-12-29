#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\SessionStartup.ps1')
$event=[pscustomobject]@{Id=101;TimeCreated=[datetime]'2026-01-01'}
$event | Add-Member ScriptMethod ToXml { '<Event><EventData><Data Name="FriendlyName">Mock</Data><Data Name="TotalTime">1500</Data><Data Name="DegradationTime">400</Data></EventData></Event>' }
$converted=ConvertFrom-TGFStartupEvent $event
if($converted.Name -ne 'Mock' -or $converted.DurationMs -ne 1500 -or $converted.ImpactMs -ne 400){throw 'Event conversion failed'}
$bootEvent=[pscustomobject]@{Id=100;TimeCreated=[datetime]'2026-01-01'}
$bootEvent | Add-Member ScriptMethod ToXml { '<Event><EventData><Data Name="BootTime">32000</Data><Data Name="MainPathBootTime">22000</Data><Data Name="BootExplorerInitTime">1455</Data></EventData></Event>' }
$boot=ConvertFrom-TGFStartupEvent $bootEvent
if ($boot.DurationMs -ne 32000 -or $boot.MainPathMs -ne 22000 -or $boot.ExplorerMs -ne 1455 -or $null -ne $boot.ImpactMs -or $null -ne $converted.ExplorerMs) { throw 'Boot path misreported as degradation or incorrect Explorer timing' }
. (Join-Path $PSScriptRoot '..\src\core\BenchPlus.ps1')
function Get-WinEvent { $bootEvent }
$summary=Get-TGFBenchPlusBootEvents
if ($summary.BootSeconds -ne 32 -or $summary.ExplorerMs -ne 1455) { throw 'Missing Explorer measurement in benchmark' }
foreach($bad in 'cmd.exe /c hello','%TEMP%\a.exe','C:\a.exe --option','https://example.com/a.exe') {if(Get-TGFStartupExecutable $bad){throw 'Unexpected executable accepted'}}
foreach($bad in @('../bad','evil;cmd','')) {
    $rejected=$false
    try {Set-TGFDelayedStartup -Name $bad -Command 'C:\mock.exe'} catch {$rejected=$true}
    if(-not $rejected){throw 'Invalid startup name accepted'}
}
$rejected=$false
try {Undo-TGFDelayedStartup -Backup 'C:\missing-snapshot.json'} catch {$rejected=$true}
if(-not $rejected){throw 'Missing snapshot accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\SessionStartup.ps1')
if(-not (Show-TGFSessionStartup -SelfTest).Success){throw 'WPF test failed'}
'PASS: event data, executable boundary and WPF markup'
