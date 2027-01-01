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
$details=@(Get-TGFBenchPlusBootEvents -Summary)
if($details.Count -ne 2 -or $details[0].MedianMs -ne 32000 -or $null -ne $details[0].DeltaMs){throw 'Missing boot summary or false comparison'}
$runs=@()
foreach($i in 0..5){
    $runs+=[pscustomobject]@{EventId=100;Time=([datetime]'2026-01-01').AddDays($i);DurationMs=@(11000,10000,9000,6000,8000,7000)[$i];PostBootMs=4000;AfterInstall=$false}
}
$runs+=[pscustomobject]@{EventId=100;Time=[datetime]'2026-01-09';DurationMs=250000;AfterInstall=$true}
$runs+=[pscustomobject]@{EventId=100;Time=[datetime]'2026-01-08';DurationMs=$null}
foreach($i in 101..110){
    $item=[pscustomobject]@{Id=$i;TimeCreated=[datetime]'2026-01-07'}
    $item|Add-Member ScriptMethod ToXml {'<Event><EventData><Data Name="Name">Example</Data><Data Name="DegradationTime">240</Data><Data Name="TotalTime">bad</Data></EventData></Event>'}
    $decoded=ConvertFrom-TGFStartupEvent $item
    if($decoded.EventId -ne $i -or $decoded.Name -ne 'Example' -or $decoded.ImpactMs -ne 240 -or $null -ne $decoded.DurationMs){throw "Wrong event $i"}
    $runs+=$decoded
}
$stats=Get-TGFStartupStatistics $runs 3
if($stats.Count -ne 6 -or $stats.AfterInstall -ne 1 -or $stats.MedianMs -ne 8500 -or $stats.P95Ms -ne 11000 -or $stats.PostMedianMs -ne 4000 -or $stats.DelayCount -ne 10 -or $stats.DeltaMs -ne -3000 -or $stats.DeltaPercent -ne -30){throw 'Bad distribution, installation filtering or period comparison'}
$cut=Get-TGFStartupStatistics $runs 3 ([datetime]'2026-01-05')
if($cut.AfterCount -ne 2 -or $cut.BeforeCount -ne 3 -or $null -ne $cut.DeltaPercent){throw 'Overlapping or padded periods'}
if($null -ne (Get-TGFStartupStatistics @()).P95Ms){throw 'Empty data presented as zero'}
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
