#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\BenchPlus.ps1')
$r=Invoke-TGFCompressionBenchmark -SizeMiB 1
if(-not $r.Verified -or $r.CompressMiBs -le 0 -or $r.DecompressMiBs -le 0){throw 'Compression test failed'}
$cancelled=$false
try { Invoke-TGFCompressionBenchmark -SizeMiB 1 -CancelState @{CancelRequested=$true} } catch [OperationCanceledException] {$cancelled=$true}
if(-not $cancelled){throw 'Cancellation failed'}
$memory=@(Invoke-TGFMemorySweep)
if($memory.Count -ne 3 -or @($memory|Where-Object {$_.CopyMiBs -le 0 -or $_.RandomAccessNs -le 0}).Count){throw 'RAM measurement failed'}
$estimate=Get-TGFRecordingRequirement -MegabitsPerSecond 100
if([math]::Abs($estimate.MinimumMiBs-11.92) -gt .01){throw 'Bitrate conversion failed'}
$assessment=Get-TGFRecordingAssessment -RatesMiBs @(10,20,30) -RequiredMiBs 10
if($assessment.MinimumMiBs -ne 10 -or $assessment.AverageIntervalMiBs -ne 20 -or $assessment.MinimumReservePercent -ne 0 -or $assessment.SamplesMiBs.Count -ne 3){throw 'Recording assessment failed'}
$failed=$false;try {Get-TGFRecordingAssessment -RatesMiBs @(10,-1) -RequiredMiBs 10} catch {$failed=$true};if(-not $failed){throw 'Invalid recording samples accepted'}
& {
    $script:mockWrites=0;$script:mockDisposed=$false;$script:mockRemoved=$false
    function Get-Item { param($LiteralPath) [pscustomobject]@{PSIsContainer=$true;Attributes=[IO.FileAttributes]::Directory;FullName='C:\owned-test'} }
    function New-TGFRecordingStream { param($Path)
        $s=[pscustomobject]@{}
        $s|Add-Member ScriptMethod Write { param($buffer,$offset,$count) $script:mockWrites++ }
        $s|Add-Member ScriptMethod Flush { param($flush) }
        $s|Add-Member ScriptMethod Dispose { $script:mockDisposed=$true }
        return $s
    }
    function Test-Path { param($LiteralPath) return $true }
    function Remove-Item { param($LiteralPath) if($LiteralPath -notmatch 'TGF-Recording-[a-f0-9]{32}\.tmp$'){throw 'Invalid cleanup target'};$script:mockRemoved=$true }
    $outcome=Invoke-TGFRecordingDiskTest -Directory 'C:\owned-test' -BitrateMbps 100 -Seconds 10 -MaxMiB 3
    if($outcome.WrittenMiB -ne 3 -or $outcome.SamplesMiBs.Count -ne 3 -or $outcome.LimitReason -ne 'Dateigrößenlimit' -or -not $script:mockDisposed -or -not $script:mockRemoved){throw 'Mock recording flow failed'}
    $script:mockDisposed=$false;$script:mockRemoved=$false
    $cancelled=$false;try {Invoke-TGFRecordingDiskTest -Directory 'C:\owned-test' -CancelState @{CancelRequested=$true}} catch [OperationCanceledException] {$cancelled=$true}
    if(-not $cancelled -or -not $script:mockDisposed -or -not $script:mockRemoved){throw 'Recording cancel cleanup failed'}
}
$disk=Invoke-TGFDiskBench -Directory $env:TEMP -SizeMiB 1 -QueueDepth 32
if($disk.RandomReadIops -le 0 -or $disk.QueueDepth -ne 32){throw 'Disk measurement failed'}
. (Join-Path $PSScriptRoot '..\src\core\BenchPlusDirect.ps1')
$before=@(Get-ChildItem -LiteralPath $env:TEMP -Filter 'TGF-Direct-*.tmp' | Select-Object -ExpandProperty FullName)
foreach($depth in 1,32){$direct=Invoke-TGFDirectDisk -Directory $env:TEMP -SizeMiB 1 -QueueDepth $depth;if($direct.Operations -ne 1024 -or $direct.Reads -ne 512 -or $direct.Writes -ne 512 -or $direct.WarmupOperations -ne 64 -or $direct.Passes -ne 4 -or $direct.IOPS -le 0 -or $direct.MinimumIOPS -le 0 -or $direct.MaximumIOPS -lt $direct.MinimumIOPS -or $direct.Seconds -le 0){throw 'Direct I/O invariants failed'}}
$after=@(Get-ChildItem -LiteralPath $env:TEMP -Filter 'TGF-Direct-*.tmp' | Select-Object -ExpandProperty FullName)
if(@(Compare-Object $before $after).Count){throw 'Direct I/O temporary file left behind'}
. (Join-Path $PSScriptRoot '..\src\gui\BenchPlus.ps1')
if(-not (Show-TGFBenchPlus -SelfTest).Success){throw 'WPF test failed'}
'PASS: verified Deflate round trip, cancellation and WPF markup'
