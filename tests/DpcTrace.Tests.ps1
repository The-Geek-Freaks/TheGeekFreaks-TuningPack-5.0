#Requires -Version 5.1
# Fully simulated counters, no profiling or ETW on this machine.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\DpcTrace.ps1')
$script:counter=0;$script:cancelAt=0;$script:sync=@{}
function Start-Sleep {param($Milliseconds)}
$csv="DPC/ISR Type,Module,Function,Duration (us),Count`nDPC,driver.sys,entryA,1000,1`nDPC,driver.sys,entryB,2000,1`nDPC,driver.sys,entryA,3000,1`nISR,other.sys,entry,500,1"
$events=ConvertFrom-TGFDpcEventCsv -Csv $csv
$group=$events.Groups|Where-Object {$_.Type -eq 'DPC' -and $_.Module -eq 'driver.sys'}
if($events.EventCount -ne 4 -or $group.Count -ne 3 -or $group.TotalMs -ne 6 -or $group.PeakMs -ne 3 -or $group.P95Ms -ne 3 -or $events.DurationBasis -ne 'DurationUs'){throw 'DPC event aggregation'}
$de="Type;Module;Function;Actual Duration (ms);Count`nDPC;driver.sys;entry;1,250;1`nISR;other.sys;routine;0,125;1"
$r=ConvertFrom-TGFDpcEventCsv -Csv $de -Format SemicolonComma
if($r.EventCount -ne 2 -or $r.Events[0].DurationMs -ne 1.25 -or $r.Events[1].DurationMs -ne 0.125){throw 'Decimal or unit interpretation'}
$cancelled=$false;try{$null=ConvertFrom-TGFDpcEventCsv -Csv $csv -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true};if(!$cancelled){throw 'CSV import ignored cancellation'}
$p95Rows=@('Type,Module,Function,Inclusive Duration (ms),Count')+@(1..20|ForEach-Object {"DPC,driver.sys,routine,$_,1"})
$p95=ConvertFrom-TGFDpcEventCsv -Csv ($p95Rows -join "`n")
if($p95.Groups[0].P95Ms -ne 19 -or $p95.Groups[0].PeakMs -ne 20 -or $p95.Groups[0].TotalMs -ne 210 -or $p95.DurationBasis -ne 'InclusiveMs'){throw 'Nearest-rank p95'}
foreach($bad in @(
 $csv.Replace('Duration (us)','Unknown'),
 $csv.Replace('driver.sys,entryA,1000,1','driver.sys,entryA,1000,2'),
 $csv.Replace('DPC,driver.sys,entryA,1000,1','DPC,C:\secret\driver.sys,entryA,1000,1'),
 $csv.Replace('DPC,driver.sys,entryA,1000,1','unknown,driver.sys,entryA,1000,1'),
 $csv.Replace('1000,1','1e3,1'),
 $csv.Replace('Duration (us)','Actual Duration (ms),Duration (us)')
)){$rejected=$false;try{$null=ConvertFrom-TGFDpcEventCsv $bad}catch{$rejected=$true};if(!$rejected){throw 'Invalid or aggregated CSV accepted'}}
function Get-TGFDpcCounterReading {
 param($ClassName,$TimeoutSeconds)
 $script:counter++
 if($script:cancelAt -and $script:counter -ge $script:cancelAt){$script:sync.CancelRequested=$true}
 @(
  [pscustomobject]@{Name='_Total';DPCsQueuedPersec=12;InterruptsPersec=30;PercentDPCTime=2;PercentInterruptTime=1}
  [pscustomobject]@{Name='0,0';DPCsQueuedPersec=$script:counter;InterruptsPersec=5;PercentDPCTime=3;PercentInterruptTime=1}
  [pscustomobject]@{Name='0,1';DPCsQueuedPersec=7;InterruptsPersec=9;PercentDPCTime=1;PercentInterruptTime=2}
  [pscustomobject]@{Name='0,_Total';DPCsQueuedPersec=999;InterruptsPersec=999;PercentDPCTime=3;PercentInterruptTime=1}
 )
}
$script:sync=@{CancelRequested=$false}
$r=Start-TGFDpcCounterCheck -Seconds 3 -Sync $script:sync
if(!$r.Success -or $r.Schema -ne 'tgf-dpc-counters-v1' -or $r.Seconds -ne 3 -or $r.Totals.Count -ne 3 -or $r.Processors.Count -ne 2 -or $r.Samples.Count -ne 9 -or $script:counter -ne 4){throw 'Wrong sample accounting'}
if(($r.Processors|Where-Object Processor -eq '0,0').DpcsPerSecondMax -ne 4 -or $r.Note -notmatch 'keine Treiberzuordnung'){throw 'Incorrect counter data'}
foreach($name in '_Total','_TOTAL','_Gesamt','Gesamt'){
 $row=[pscustomobject]@{Name=$name;DPCsQueuedPersec=12;InterruptsPersec=30;PercentDPCTime=2;PercentInterruptTime=1}
 if((ConvertTo-TGFDpcReading $row 1).Processor -cne '_Total'){throw "Gesamtzähler nicht erkannt: $name"}
}
$script:history=@();$script:counter=0
function Get-TGFDpcCounterReading {
 param($ClassName,$TimeoutSeconds)
 $script:history+=@("$ClassName/$TimeoutSeconds")
 if($ClassName -eq 'Win32_PerfFormattedData_Counters_ProcessorInformation'){throw 'Timed out'}
 @([pscustomobject]@{Name='_Gesamt';DPCsQueuedPersec=12;InterruptsPersec=30;PercentDPCTime=2;PercentInterruptTime=1},[pscustomobject]@{Name='0';DPCsQueuedPersec=7;InterruptsPersec=9;PercentDPCTime=1;PercentInterruptTime=2})
}
$fallback=Start-TGFDpcCounterCheck -Seconds 3 -Sync @{}
if(!$fallback.Success -or $fallback.CounterClass -ne 'Win32_PerfFormattedData_PerfOS_Processor' -or $fallback.Totals.Count -ne 3 -or $fallback.Note -notmatch 'Prozessorgruppen' -or $script:history.Count -ne 5 -or $script:history[0] -notlike '*/20' -or $script:history[1] -notlike '*/20' -or $script:history[2] -notlike '*/10'){throw 'Timeout fallback or duration invalid'}
function Get-TGFDpcCounterReading {param($ClassName,$TimeoutSeconds) throw 'Timed out'}
$blocked=$false;try{$null=Start-TGFDpcCounterCheck -Seconds 3 -Sync @{}}catch{$blocked=$_.Exception.Message -like '*Aufwärmen*Zeitlimit*'}
if(!$blocked){throw 'Both unavailable counters did not report meaningful timeout'}
function Get-TGFDpcCounterReading {
 param($ClassName,$TimeoutSeconds)
 $script:counter++
 if($script:cancelAt -and $script:counter -ge $script:cancelAt){$script:sync.CancelRequested=$true}
 @([pscustomobject]@{Name='_Total';DPCsQueuedPersec=12;InterruptsPersec=30;PercentDPCTime=2;PercentInterruptTime=1},[pscustomobject]@{Name='0,0';DPCsQueuedPersec=1;InterruptsPersec=5;PercentDPCTime=3;PercentInterruptTime=1})
}
foreach($invalid in @(
 [pscustomobject]@{Name='0';DPCsQueuedPersec=$null;InterruptsPersec=2;PercentDPCTime=1;PercentInterruptTime=1},
 [pscustomobject]@{Name='0';DPCsQueuedPersec=1;InterruptsPersec=2;PercentDPCTime=101;PercentInterruptTime=1},
 [pscustomobject]@{Name='0';DPCsQueuedPersec=-1;InterruptsPersec=2;PercentDPCTime=1;PercentInterruptTime=1}
)){$blocked=$false;try{$null=ConvertTo-TGFDpcReading $invalid 1}catch{$blocked=$true};if(!$blocked){throw 'Invalid counter accepted'}}
$script:counter=0;$script:cancelAt=2;$script:sync=@{CancelRequested=$false};$blocked=$false
try{$null=Start-TGFDpcCounterCheck -Seconds 3 -Sync $script:sync}catch [OperationCanceledException]{$blocked=$true}
if(!$blocked){throw 'Cancellation failed'}
function Get-TGFDpcWprLocation {'C:\mock\wprui.exe'}
function Start-Process {param($FilePath,$ErrorAction) $script:opened=$FilePath}
$blocked=$false;try{Open-TGFDpcWpr}catch{$blocked=$true};if(!$blocked -or $script:opened){throw 'WPR started without confirmation'}
$r=Open-TGFDpcWpr -Confirmed;if(!$r.Success -or $script:opened -ne 'C:\mock\wprui.exe'){throw 'WPR dispatch failed'}
. (Join-Path $PSScriptRoot '..\src\gui\DpcTraceView.ps1')
if(!(Show-TGFDpcTrace -SelfTest).Success){throw 'DPC view failed'}
'PASS simulated DPC/ISR counters, validation, cancellation, WPR consent and WPF'
