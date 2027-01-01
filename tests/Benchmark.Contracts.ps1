#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\BenchmarkEngine.ps1')
$sample = '{"adapter":"GPU fixture","milliseconds":1.25,"million_iterations_per_second":123.5,"elements":65536,"dispatches":16,"iterations":32,"samples":7,"warmup_batches":1,"verified":true}'
if ((ConvertFrom-TGFGpuBenchOutput $sample).million_iterations_per_second -ne 123.5) { throw 'GPU measurement parsing failed' }
try { $null = ConvertFrom-TGFGpuBenchOutput ($sample.Replace('"verified":true','"verified":false')); throw 'Invalid sample accepted' } catch { if ($_.Exception.Message -eq 'Invalid sample accepted') { throw } }
function Initialize-BenchmarkEnvironment {}
function Get-TGFBenchmarkSystemInfo { @{OSName='test'; CPU='test'; GPU='test'; RAM=1; OSBuild='test'; MachineKey='machine'; VolumeKey='volume'} }
function Test-CPUBenchmark { param($ProgressCallback) @{ Score=100 } }
function Test-GPUBenchmark { param($ProgressCallback,$CancelState) @{ Score=120; Available=$true } }
function Test-DiskBenchmark { param($ProgressCallback) @{ Score=200 } }
function Test-RAMBenchmark { param($ProgressCallback) @{ Score=300 } }
function Test-LatencyBenchmark { param($ProgressCallback) @{ Score=400 } }
function Set-Content { param($Path,$Encoding,[Parameter(ValueFromPipeline)]$Value) process {} }
$full = Start-TGFBenchmark
$script:verifiedIds=@()
function Get-TGFMeasuredProfile {@{Known=$true;Ids=@($script:verifiedIds);Profiles=@();OtherCount=0}}
$localBefore=Start-TGFBenchmark -Type Before -SkipGPU -CaptureProfile -Runs 3
$script:verifiedIds=@('TGF-DEB-011')
$localAfter=Start-TGFBenchmark -Type After -SkipGPU -CaptureProfile -Runs 3
if((-not (Test-TGFLocalComponentRun $localAfter)) -or (Test-TGFCompleteBenchmark $localAfter)){throw 'Invalid four-component result'}
if ($full.TotalScore -ne 763.19 -or $full.Incomplete -or $full.SchemaVersion -ne 5) { throw 'Complete benchmark result is incorrect' }
function Test-GPUBenchmark { param($ProgressCallback,$CancelState) @{ Score=$null; Available=$false; Error='unavailable' } }
$partial = Start-TGFBenchmark
if (-not $partial.Incomplete -or $partial.MissingComponents -notcontains 'GPU' -or $null -ne $partial.TotalScore -or $null -ne $partial.Scores.GPU -or $null -eq $partial.Scores.CPU) { throw 'Missing component was misreported' }
function Test-GPUBenchmark { param($ProgressCallback,$CancelState) @{ Score=0; Available=$false; GPUName='Microsoft Basic Render Driver' } }
$singleZero=Invoke-TGFBenchmarkSingle -Type Manual
if(!$singleZero.Incomplete -or $null -ne $singleZero.Scores.GPU -or $null -ne $singleZero.TotalScore -or $null -eq $singleZero.Scores.CPU){throw 'Single-run missing GPU treated as valid'}
$zero = Start-TGFBenchmark
if(!$zero.Incomplete -or $zero.MissingComponents -notcontains 'GPU' -or $null -ne $zero.TotalScore -or $null -ne $zero.Scores.GPU -or $null -eq $zero.Scores.CPU){throw 'Zero unavailable GPU treated as valid'}
function Test-GPUBenchmark { param($ProgressCallback,$CancelState) @{ Score=2; Available=$true; GPUName='Microsoft Basic Render Driver' } }
$singleSoftware=Invoke-TGFBenchmarkSingle -Type Manual
if(!$singleSoftware.Incomplete -or $null -ne $singleSoftware.Scores.GPU -or $null -ne $singleSoftware.TotalScore){throw 'Single-run Basic Render treated as hardware'}
$software = Start-TGFBenchmark
if(!$software.Incomplete -or $null -ne $software.Scores.GPU -or $null -ne $software.TotalScore){throw 'Software GPU treated as hardware'}
try { $null=ConvertFrom-TGFGpuBenchOutput $sample.Replace('GPU fixture','Microsoft Basic Render Driver');throw 'Software adapter accepted' } catch { if($_.Exception.Message -eq 'Software adapter accepted'){throw} }
. (Join-Path $PSScriptRoot '..\src\gui\BenchmarkView.ps1')
$legacy=$full.Clone();$legacy.SystemInfo=$full.SystemInfo.Clone();$legacy.SystemInfo.GPU='Microsoft Basic Render Driver'
$legacy.Incomplete=$false;$legacy.Scores=$full.Scores.Clone();$legacy.Scores.GPU=2
$legacy.TotalScore=($legacy.Scores.Values|Measure-Object -Sum).Sum
if((Get-TGFBenchmarkHubTarget $legacy) -ne 'cpu' -or (Get-TGFBenchmarkHubTarget $full) -ne 'system'){throw 'Incorrect leaderboard target'}
$public=ConvertTo-TGFPublicBenchmark $legacy
if($public.Complete -or $null -ne $public.Total -or $null -ne $public.Components.GPU.Score -or $null -ne $public.ComputeMs -or $null -eq $public.Components.CPU.Score -or $public.Components.GPU.Samples.Count){throw 'Invalid legacy GPU leaked to public export'}
function Start-Process {throw 'Hub must not open during initialization'}
$view=Show-TGFBenchmarkView -SelfTest -TestResult $legacy
if(!$view.Success -or $view.Heading -notmatch 'ungültige Messung' -or $view.GpuDisplay -ne '–' -or !$view.HubEnabled){throw 'Invalid legacy GPU shown as scored'}
. (Join-Path $PSScriptRoot '..\src\core\APIClient.ps1')
function Get-TGFUniqueHardwareId {throw 'API gate reached'}
if((Submit-TGFLeaderboardAPI -BenchmarkResult $legacy -Nickname 'fixture').Success){throw 'Legacy Basic GPU uploaded'}
if((Submit-TGFLeaderboardAPI -BenchmarkResult $partial -Nickname 'fixture').Success){throw 'Partial API result uploaded'}
$reached=$false;try{$null=Submit-TGFLeaderboardAPI -BenchmarkResult $full -Nickname 'fixture'}catch{$reached=$_.Exception.Message -eq 'API gate reached'}
if(!$reached){throw 'Valid result blocked at API gate'}
try { Start-TGFBenchmark -CancelState @{CancelRequested=$true}; throw 'Cancellation ignored' } catch { if ($_.Exception.Message -eq 'Cancellation ignored') { throw } }
function Test-CPUBenchmark { param($ProgressCallback,$CancelState) $CancelState.CancelRequested = $true; @{ Score=100 } }
$cancel = [hashtable]::Synchronized(@{CancelRequested=$false})
try { Start-TGFBenchmark -CancelState $cancel; throw 'Mid-run cancellation ignored' } catch { if ($_.Exception.Message -eq 'Mid-run cancellation ignored') { throw } }
if ((Submit-TGFBenchmark -BenchmarkResult $partial -Nickname 'test').Success) { throw 'Incomplete result was submitted' }
if ((Submit-TGFBenchmark -BenchmarkResult $software -Nickname 'test').Success) { throw 'Software GPU result was submitted' }
function Get-ChildItem {
    param($Path, $Filter)
    if ($Filter -like '*before*') { [pscustomobject]@{ FullName='before'; LastWriteTime=[datetime]'2026-01-01'; LastWriteTimeUtc=[datetime]'2026-01-01' } }
    else { [pscustomobject]@{ FullName='after'; LastWriteTime=[datetime]'2026-01-02'; LastWriteTimeUtc=[datetime]'2026-01-02' } }
}
function Get-Content {
    param($Path, [switch]$Raw)
    if ($Path -eq 'before') { $script:mockBefore | ConvertTo-Json -Depth 10 }
    else { $script:mockAfter | ConvertTo-Json -Depth 10 }
}
$script:mockBefore = @{ ComparisonConfig=@{MachineKey='machine';VolumeKey='volume';CPU='test';GPU='test';RAM='1';OSBuild='1';Architecture='x64';LogicalProcessors=8;CpuWorkers=8;TestVolume='C:';Runs=1;Warmup=$false;SkipGPU=$false;Method='tgf-benchmark-v5';Scoring='fixture'}; SchemaVersion=5; Incomplete=$false; Scores=@{CPU=100;GPU=100;Disk=100;RAM=100;Latency=100}; TotalScore=500 }
$script:mockAfter = @{ ComparisonConfig=@{MachineKey='machine';VolumeKey='volume';CPU='test';GPU='test';RAM='1';OSBuild='1';Architecture='x64';LogicalProcessors=8;CpuWorkers=8;TestVolume='C:';Runs=1;Warmup=$false;SkipGPU=$false;Method='tgf-benchmark-v5';Scoring='fixture'}; SchemaVersion=5; Incomplete=$false; Scores=@{CPU=120;GPU=110;Disk=100;RAM=90;Latency=100}; TotalScore=520 }
$script:mockBefore.SystemInfo=@{GPU='test'};$script:mockAfter.SystemInfo=@{GPU='test'}
$comparison = Compare-TGFBenchmarks
if (-not $comparison.Success -or $comparison.Improvements.CPU -ne 20 -or $comparison.PercentChange.RAM -ne -10 -or $comparison.PercentChange.Total -ne 4) { throw 'Comparison arithmetic failed' }
$script:mockBefore.SchemaVersion = 1
if ((Compare-TGFBenchmarks).Success) { throw 'Legacy measurement comparison was accepted' }
$script:mockBefore.SchemaVersion = 5
$script:mockAfter.Incomplete = $true
if ((Compare-TGFBenchmarks).Success) { throw 'Incomplete measurement comparison was accepted' }
$script:mockAfter.Incomplete = $false
$script:mockAfter.Scores.GPU=0
if ((Compare-TGFBenchmarks).Success) { throw 'Legacy zero GPU was accepted' }
$script:mockAfter.Scores.GPU=110;$script:mockAfter.SystemInfo.GPU='Microsoft Basic Render Driver'
if ((Compare-TGFBenchmarks).Success) { throw 'Legacy Basic Render GPU was accepted' }
$script:mockAfter.SystemInfo.GPU='test'
$script:mockAfter.ComparisonConfig.CpuWorkers = 4
if ((Compare-TGFBenchmarks).Success) { throw 'Different CPU worker counts were accepted' }
$script:mockAfter.ComparisonConfig.CpuWorkers = 8
$script:mockAfter.ComparisonConfig.GPU = 'different adapter'
if ((Compare-TGFBenchmarks).Success) { throw 'Different adapters were accepted' }
$script:counter = 0
function Invoke-TGFBenchmarkSingle {
    param($Type,$SkipGPU,$CpuWorkers,$ProgressCallback,$CancelState,$SystemInfoData)
    $script:counter++
    $cpu = @(100,300,200)[$script:counter-1]
    $gpu = if ($script:counter -eq 2) { $null } else { 100 }
    @{ SchemaVersion=5; SystemInfo=@{CPU='cpu';GPU='gpu';RAM='1 GB';Build='test';MachineKey='machine';VolumeKey='volume'}; Scores=@{CPU=$cpu;GPU=$gpu;Disk=50;RAM=60;Latency=70}; Details=@{CPU=@{Raw=$cpu};GPU=@{};Disk=@{};RAM=@{};Latency=@{}} }
}
$multi = Start-TGFBenchmark -Runs 3
if ($multi.Scores.CPU -ne 200 -or $multi.Statistics.CPU.Min -ne 100 -or $multi.Statistics.CPU.Max -ne 300 -or $multi.Statistics.CPU.SpreadPercent -ne 100) { throw 'Multi-run median or spread failed' }
if (-not $multi.Incomplete -or $multi.Statistics.GPU.ValidRuns -ne 2 -or $null -ne $multi.Scores.GPU) { throw 'Failed run not represented as incomplete' }
if ((Get-TGFPercentile -Values (1..100) -Percentile 95) -ne 95) { throw 'Percentile calculation failed' }
$script:mockAfter.ComparisonConfig.GPU = 'test'
$script:mockBefore.SystemContext = @{PowerPlan='A';GpuDriver='1'}
$script:mockAfter.SystemContext = @{PowerPlan='B';GpuDriver='2'}
$stats1 = @{}; $stats2 = @{}
foreach ($name in @('CPU','GPU','Disk','RAM','Latency')) {
    $stats1[$name] = @{ValidRuns=3;Min=100;Max=200}
    $stats2[$name] = @{ValidRuns=3;Min=150;Max=250}
}
$stats2.CPU = @{ValidRuns=3;Min=201;Max=250}
$script:mockBefore.Statistics = $stats1; $script:mockAfter.Statistics = $stats2
$comparison = Compare-TGFBenchmarks
if (-not $comparison.Success -or $comparison.Warnings.Count -ne 2 -or $comparison.RangeInterpretation.GPU -ne 'Sample ranges overlap' -or $comparison.RangeInterpretation.CPU -notlike 'Sample ranges do not overlap*') { throw 'Noise interpretation failed' }
$script:counter = 0
function Invoke-TGFBenchmarkSingle {
    param($Type,$SkipGPU,$CpuWorkers,$ProgressCallback,$CancelState,$SystemInfoData)
    $script:counter++
    $v = $script:counter * 10
    @{ SchemaVersion=5; SystemInfo=@{CPU='cpu';GPU='gpu';RAM='1 GB';Build='test';MachineKey='machine';VolumeKey='volume'}; Scores=@{CPU=$v;GPU=$v;Disk=$v;RAM=$v;Latency=$v}; Details=@{CPU=@{Score=$v};GPU=@{Score=$v};Disk=@{Score=$v};RAM=@{Score=$v};Latency=@{Score=$v}} }
}
$warm = Start-TGFBenchmark -Runs 3 -Warmup
if ($script:counter -ne 4 -or $warm.Scores.CPU -ne 30 -or -not $warm.Warmup -or $warm.Statistics.CPU.RawSamples.Count -ne 3) { throw 'Warm-up was included in measurements or raw samples are missing' }
$script:mockBefore=$localBefore;$script:mockAfter=$localAfter
if((Compare-TGFBenchmarks).Success){throw 'Local-only data entered total comparison'}
$partialReport=Compare-TGFBenchmarks -LocalComponents
if(!$partialReport.Success -or !$partialReport.Partial -or $null -ne $partialReport.Improvements.Total -or
    $null -ne $partialReport.PercentChange.GPU -or $partialReport.Improvements.CPU -ne 0 -or
    ($partialReport.ProfileChanges.Added -join ',') -cne 'TGF-DEB-011'){throw 'Local comparison, total isolation or profile change failed'}
$redacted=ConvertTo-TGFPublicBenchmark $localAfter|ConvertTo-Json -Depth 10
if($redacted -match 'TGF-DEB-011|MeasuredProfile|AppliedTweaks'){throw 'Private profile leaked'}
$script:mockAfter.Statistics.Disk.Samples[1]=0
if((Compare-TGFBenchmarks -LocalComponents).Success){throw 'Invalid disk sample accepted'}
$script:mockAfter.Statistics.Disk.Samples[1]=$script:mockAfter.Scores.Disk
$script:mockAfter.Scores.GPU=120
if((Compare-TGFBenchmarks -LocalComponents).Success){throw 'Unvalidated GPU accepted'}
$script:mockAfter.Scores.GPU=$null
$script:mockAfter.ComparisonConfig.CpuWorkers++
if((Compare-TGFBenchmarks -LocalComponents).Success){throw 'Unequal worker counts accepted in component mode'}
'Benchmark contract tests passed'
