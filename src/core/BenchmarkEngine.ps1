#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0.1 - Benchmark Engine
.DESCRIPTION
    Comprehensive system benchmark with CPU, GPU, Disk, RAM, and Latency tests.
    Supports before/after comparison and leaderboard upload.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.1
#>

$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Import CDNManager for robust web requests
. (Join-Path $script:ModuleRoot "core\CDNManager.ps1")

# Local Get-TGFSystemInfo (avoid circular dependency with TweakEngine)
function Get-TGFBenchmarkSystemInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $allGpus = Get-CimInstance Win32_VideoController
    $gpu = $allGpus | Where-Object { 
        $_.Name -notmatch 'DisplayLink|USB.*Display|Virtual|Microsoft Basic|Remote Desktop' -and
        $_.Name -match 'NVIDIA|AMD|Radeon|GeForce|Intel|RTX|GTX|RX\s?\d|Arc|Quadro|FirePro|Vega'
    } | Select-Object -First 1
    
    if (-not $gpu) {
        $gpu = $allGpus | Where-Object { 
            $_.Name -notmatch 'DisplayLink|USB.*Display|Virtual|Microsoft Basic|Remote Desktop'
        } | Select-Object -First 1
    }
    if (-not $gpu) { $gpu = $allGpus | Select-Object -First 1 }
    
    $driverMap = @{}
    foreach ($adapter in @($allGpus)) {
        if ($adapter.Name -and $adapter.DriverVersion) { $driverMap[[string]$adapter.Name] = [string]$adapter.DriverVersion }
    }
    $powerPlan = $null
    try { $powerOutput = @(& "$env:SystemRoot\System32\powercfg.exe" /getactivescheme 2>$null); if ($LASTEXITCODE -eq 0) { $powerPlan = ($powerOutput -join ' ').Trim() } } catch { }
    $machineKey = $null
    $volumeKey = $null
    try {
        $machineGuid = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid -ErrorAction Stop).MachineGuid
        $volumeId = [IO.Path]::GetPathRoot($env:TEMP).TrimEnd('\')
        $volume = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$volumeId'" -ErrorAction Stop
        if ($machineGuid -and $volume.VolumeSerialNumber) {
            $sha = [Security.Cryptography.SHA256]::Create()
            try {
                $machineKey = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes("TGF5-benchmark:$machineGuid"))).Replace('-', '')
                $volumeKey = [string]$volume.VolumeSerialNumber
            } finally { $sha.Dispose() }
        }
    } catch { }
    return @{
        MachineKey = $machineKey
        VolumeKey = $volumeKey
        GpuDrivers = $driverMap
        PowerPlan = $powerPlan
        CpuLoadPercent = $cpu.LoadPercentage
        OSName = $os.Caption
        OSVersion = $os.Version
        OSBuild = $os.BuildNumber
        CPU = $cpu.Name
        GPU = $gpu.Name
        RAM = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🥋 CODE KUNG FU: Benchmark Performance Optimizations
# ═══════════════════════════════════════════════════════════════════════════════

# Parallel execution helper using runspaces (for CPU benchmark)
function Invoke-TGFParallel {
    <#
    .SYNOPSIS
        Executes script blocks in parallel using runspace pool.
    .DESCRIPTION
        More efficient than Start-Job for short-lived parallel tasks.
        Uses [RunspaceFactory] for ~10x faster parallel execution.
    #>
    param(
        [scriptblock[]]$ScriptBlocks,
        [int]$ThrottleLimit = [Environment]::ProcessorCount,
        [int]$TimeoutMs = 30000
    )
    
    $pool = [RunspaceFactory]::CreateRunspacePool(1, $ThrottleLimit)
    $pool.Open()
    
    $jobs = @()
    foreach ($sb in $ScriptBlocks) {
        $ps = [PowerShell]::Create()
        $ps.RunspacePool = $pool
        [void]$ps.AddScript($sb)
        $jobs += @{
            PowerShell = $ps
            Handle = $ps.BeginInvoke()
        }
    }
    
    $results = @()
    foreach ($job in $jobs) {
        try {
            if ($job.Handle.AsyncWaitHandle.WaitOne($TimeoutMs)) {
                $results += $job.PowerShell.EndInvoke($job.Handle)
            }
        } finally {
            $job.PowerShell.Dispose()
        }
    }
    
    $pool.Close()
    $pool.Dispose()
    
    return $results
}

# High-precision timer for accurate benchmarking
$script:StopwatchPool = [System.Collections.Concurrent.ConcurrentBag[System.Diagnostics.Stopwatch]]::new()
function Get-TGFStopwatch {
    <#
    .SYNOPSIS
        Gets a recycled or new high-precision stopwatch.
    .DESCRIPTION
        Pools stopwatch instances to reduce GC pressure during benchmarks.
    #>
    $sw = $null
    if (-not $script:StopwatchPool.TryTake([ref]$sw)) {
        $sw = [System.Diagnostics.Stopwatch]::new()
    }
    $sw.Reset()
    return $sw
}

function Push-TGFStopwatch {
    <# Returns a stopwatch to the pool for reuse #>
    param([System.Diagnostics.Stopwatch]$Stopwatch)
    $Stopwatch.Reset()
    $script:StopwatchPool.Add($Stopwatch)
}

# Configuration
$script:BenchmarkConfig = @{
    ResultsPath = Join-Path $env:LOCALAPPDATA "TGF5\benchmarks"
    LeaderboardUrl = "https://tp5.tgfsense.work/leaderboard"
}

# Progress callback for UI updates
$script:BenchmarkProgressCallback = $null

function Set-BenchmarkProgressCallback {
    param([scriptblock]$Callback)
    $script:BenchmarkProgressCallback = $Callback
}

function Update-BenchmarkProgress {
    param(
        [string]$Status,
        [string]$Current,
        [int]$Percent
    )
    if ($script:BenchmarkProgressCallback) {
        & $script:BenchmarkProgressCallback -Status $Status -Current $Current -Percent $Percent
    }
}

#region Anti-Cheat / Unique Identifier
# NOTE: Get-TGFUniqueHardwareId is defined in APIClient.ps1 (canonical source)
# This region uses the function from APIClient.ps1 for consistency

function Get-TGFUserSettings {
    <#
    .SYNOPSIS
        Get or create user benchmark settings (nickname, etc.)
    #>
    $settingsPath = Join-Path $env:LOCALAPPDATA "TGF5\benchmark_user.json"
    
    if (Test-Path $settingsPath) {
        return Get-Content $settingsPath -Raw | ConvertFrom-Json
    }
    
    # Default settings
    return @{
        nickname = ""
        hardwareId = Get-TGFUniqueHardwareId
        registered = $false
    }
}

function Set-TGFBenchmarkNickname {
    param([Parameter(Mandatory)][string]$Nickname)
    
    $settingsPath = Join-Path $env:LOCALAPPDATA "TGF5\benchmark_user.json"
    $settings = Get-TGFUserSettings
    $settings.nickname = $Nickname
    $settings.hardwareId = Get-TGFUniqueHardwareId
    $settings.registered = $true
    
    $settings | ConvertTo-Json | Set-Content $settingsPath -Encoding UTF8
    return $settings
}

#endregion

# Initialize benchmark environment
function Initialize-BenchmarkEnvironment {
    if (-not (Test-Path $script:BenchmarkConfig.ResultsPath)) {
        New-Item -Path $script:BenchmarkConfig.ResultsPath -ItemType Directory -Force | Out-Null
    }
}

# Benchmark result class
class BenchmarkResult {
    [string]$Id
    [datetime]$Timestamp
    [string]$Type  # Before, After, Manual
    [hashtable]$SystemInfo
    [hashtable]$Scores
    [int]$TotalScore
    [string[]]$AppliedTweaks
    [string]$ProfileName
}

#region CPU Benchmark

function Test-CPUBenchmark {
    <#
    .SYNOPSIS
        Real CPU benchmark using runspaces (visible in Task Manager as main process load)
    .DESCRIPTION
        Uses RunspacePool for multi-threaded testing - runs IN-PROCESS so CPU usage
        is visible in Task Manager under the PowerShell process.
    #>
    param(
        [int]$Duration = 5,
        [ValidateRange(1,64)][int]$Workers = [Math]::Min(8, [Environment]::ProcessorCount),
        [scriptblock]$ProgressCallback,
        [hashtable]$CancelState
    )
    
    Write-Host "[CPU] Running CPU benchmark (in-process)..." -ForegroundColor Cyan
    
    $results = @{
        SingleThread = 0
        MultiThread = 0
        Score = 0
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # SINGLE-THREAD TEST (Prime + Matrix ops for real CPU stress)
    # ═══════════════════════════════════════════════════════════════════════════
    $primeCount = 0
    $matrixOps = 0
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $endTime = $stopwatch.ElapsedMilliseconds + ($Duration * 1000)
    
    $num = 2
    while ($stopwatch.ElapsedMilliseconds -lt $endTime) {
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new("Benchmark cancelled") }
        # Prime calculation (integer heavy)
        $isPrime = $true
        $sqrt = [Math]::Sqrt($num)
        for ($i = 2; $i -le $sqrt; $i++) {
            if ($num % $i -eq 0) { $isPrime = $false; break }
        }
        if ($isPrime) { $primeCount++ }
        $num++
        
        # Matrix multiplication (floating point heavy) - every 100 primes
        if ($num % 100 -eq 0) {
            $size = 10
            $a = [double[,]]::new($size, $size)
            $b = [double[,]]::new($size, $size)
            $c = [double[,]]::new($size, $size)
            for ($mi = 0; $mi -lt $size; $mi++) {
                for ($mj = 0; $mj -lt $size; $mj++) {
                    $a[$mi, $mj] = $mi * 1.5 + $mj
                    $b[$mi, $mj] = $mj * 2.3 - $mi
                }
            }
            for ($mi = 0; $mi -lt $size; $mi++) {
                for ($mj = 0; $mj -lt $size; $mj++) {
                    $sum = 0.0
                    for ($mk = 0; $mk -lt $size; $mk++) {
                        $sum += $a[$mi, $mk] * $b[$mk, $mj]
                    }
                    $c[$mi, $mj] = $sum
                }
            }
            $matrixOps++
        }
    }
    $stopwatch.Stop()
    $results.SingleThread = [Math]::Round(($primeCount + $matrixOps * 50) / $Duration)
    
    # ═══════════════════════════════════════════════════════════════════════════
    # MULTI-THREAD TEST (Runspaces - runs in main process, visible in Task Manager)
    # ═══════════════════════════════════════════════════════════════════════════
    $cores = $Workers
    Write-Host "[CPU] Running multi-thread test on $cores cores (in-process)..." -ForegroundColor Cyan
    
    $pool = [RunspaceFactory]::CreateRunspacePool(1, $cores)
    $pool.Open()
    
    $runspaces = @()
    $cpuTestScript = {
        param($dur, $cancel)
        $count = 0
        $matrixOps = 0
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $end = $sw.ElapsedMilliseconds + ($dur * 1000)
        $n = 2
        
        while ($sw.ElapsedMilliseconds -lt $end) {
            if ($cancel -and $cancel.CancelRequested) { return 0 }
            $prime = $true
            $sqrt = [Math]::Sqrt($n)
            for ($i = 2; $i -le $sqrt; $i++) {
                if ($n % $i -eq 0) { $prime = $false; break }
            }
            if ($prime) { $count++ }
            $n++
            
            # Matrix work every 100 iterations
            if ($n % 100 -eq 0) {
                $size = 8
                $a = [double[,]]::new($size, $size)
                $b = [double[,]]::new($size, $size)
                for ($mi = 0; $mi -lt $size; $mi++) {
                    for ($mj = 0; $mj -lt $size; $mj++) {
                        $a[$mi, $mj] = $mi * 1.5 + $mj
                        $b[$mi, $mj] = $mj * 2.3 - $mi
                    }
                }
                for ($mi = 0; $mi -lt $size; $mi++) {
                    for ($mj = 0; $mj -lt $size; $mj++) {
                        $sum = 0.0
                        for ($mk = 0; $mk -lt $size; $mk++) {
                            $sum += $a[$mi, $mk] * $b[$mk, $mj]
                        }
                    }
                }
                $matrixOps++
            }
        }
        return ($count + $matrixOps * 50)
    }
    
    # Start all runspaces
    for ($c = 0; $c -lt $cores; $c++) {
        $ps = [PowerShell]::Create()
        $ps.RunspacePool = $pool
        [void]$ps.AddScript($cpuTestScript).AddArgument($Duration).AddArgument($CancelState)
        $runspaces += @{
            PowerShell = $ps
            Handle = $ps.BeginInvoke()
        }
    }
    
    # Wait for workers and always dispose them when cancelled or failed.
    $multiTotal = 0
    try {
        foreach ($rs in $runspaces) {
            while (-not $rs.Handle.AsyncWaitHandle.WaitOne(100)) {
                if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
            }
            $result = $rs.PowerShell.EndInvoke($rs.Handle)
            if ($rs.PowerShell.HadErrors) { throw 'CPU benchmark worker failed' }
            if ($result -and $result.Count -gt 0) { $multiTotal += [int]$result[0] }
        }
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
    } finally {
        foreach ($rs in $runspaces) {
            if (-not $rs.Handle.IsCompleted) { $rs.PowerShell.Stop() }
            $rs.PowerShell.Dispose()
        }
        $pool.Close()
        $pool.Dispose()
    }

    $results.MultiThread = [Math]::Round($multiTotal / $Duration)
    
    # Score: 30% single, 70% multi
    $results.Score = [Math]::Round(($results.SingleThread * 0.3) + ($results.MultiThread * 0.7))
    
    Write-Host "[CPU] Single: $($results.SingleThread) | Multi: $($results.MultiThread) | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region GPU Benchmark

function Test-TGFHardwareGpuIdentity {
    param([string]$Name)
    if([string]::IsNullOrWhiteSpace($Name)){return $false}
    return ($Name -notmatch '(?i)Microsoft\s+Basic\s+(Display|Render)|Microsoft\s+Remote\s+Display|Microsoft\s+Hyper-V\s+Video|\bWARP\b|\bSoftware\s+Adapter\b')
}
function Test-TGFBenchmarkScore {
    param($Value)
    if($null -eq $Value -or $Value -is [array] -or $Value -is [bool] -or $Value -is [string]){return $false}
    try{$n=[double]$Value;return ($n -gt 0 -and -not [double]::IsNaN($n) -and -not [double]::IsInfinity($n))}catch{return $false}
}
function Get-TGFValidatedBenchmarkComponentScore {
    param($Result,[ValidateSet('CPU','GPU','Disk','RAM','Latency')][string]$Name)
    if(!$Result -or !$Result.Scores){return $null}
    $value=$Result.Scores.$Name
    if(!(Test-TGFBenchmarkScore $value) -or [double]$value -gt 1000){return $null}
    if($Name -eq 'GPU' -and (!(Test-TGFHardwareGpuIdentity $Result.SystemInfo.GPU) -or
       ($Result.Details -and $Result.Details.GPU -and $Result.Details.GPU.Available -eq $false))){return $null}
    return [double]$value
}
function Test-TGFCompleteBenchmark {
    param($Result)
    if(!$Result -or $Result.SchemaVersion -ne 5 -or $Result.Incomplete -or !$Result.Scores -or
       !(Test-TGFBenchmarkScore $Result.TotalScore) -or !(Test-TGFHardwareGpuIdentity $Result.SystemInfo.GPU)){return $false}
    $sum=0.0
    foreach($name in 'CPU','GPU','Disk','RAM','Latency'){
        $value=Get-TGFValidatedBenchmarkComponentScore $Result $name
        if($null -eq $value){return $false}
        $sum+=[double]$value
    }
    # Reject historical incomplete records that falsely claimed completeness.
    if([Math]::Abs($sum-[double]$Result.TotalScore) -gt 0.06){return $false}
    if($Result.Details -and $Result.Details.GPU -and $Result.Details.GPU.Available -eq $false){return $false}
    return $true
}
function ConvertFrom-TGFGpuBenchOutput {
    param([Parameter(Mandatory)][string]$Json)
    $data = $Json | ConvertFrom-Json -ErrorAction Stop
    $throughput = 0.0
    if (-not $data.verified -or -not (Test-TGFHardwareGpuIdentity $data.adapter) -or
        -not [double]::TryParse(($data.million_iterations_per_second.ToString([Globalization.CultureInfo]::InvariantCulture)), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$throughput) -or
        $throughput -le 0 -or [double]::IsNaN($throughput) -or [double]::IsInfinity($throughput) -or
        $data.milliseconds -le 0 -or $data.elements -ne 65536 -or $data.dispatches -ne 16 -or $data.iterations -ne 32 -or $data.samples -ne 7 -or $data.warmup_batches -ne 1) {
        throw 'Invalid GPU benchmark result.'
    }
    return $data
}

function Test-GPUBenchmark {
    param([scriptblock]$ProgressCallback, [hashtable]$CancelState)
    $result = @{ GPUName = ''; RenderScore = 0; Score = $null; Available = $false; Method = 'Direct3D 11 hardware compute'; Unit = 'million shader iterations per second'; Error = $null }
    $exe = Join-Path $PSScriptRoot 'TGF5.GpuBench.exe'
    $process = $null
    $processStarted = $false
    try {
        if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Direct3D benchmark executable is unavailable.' }
        $startInfo = New-Object System.Diagnostics.ProcessStartInfo
        $startInfo.FileName = $exe
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $startInfo.RedirectStandardOutput = $true
        $startInfo.RedirectStandardError = $true
        $startInfo.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $startInfo.StandardErrorEncoding = [System.Text.Encoding]::UTF8
        $process = New-Object System.Diagnostics.Process
        $process.StartInfo = $startInfo
        if (-not $process.Start()) { throw 'Could not start Direct3D benchmark.' }
        $processStarted = $true
        $outputTask = $process.StandardOutput.ReadToEndAsync()
        $errorTask = $process.StandardError.ReadToEndAsync()
        $timer = [Diagnostics.Stopwatch]::StartNew()
        while (-not $process.WaitForExit(100)) {
            if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
            if ($timer.Elapsed.TotalSeconds -gt 15) { throw 'Direct3D benchmark timed out.' }
        }
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
        if ($process.ExitCode -ne 0) { throw "Direct3D benchmark failed: $($errorTask.Result)" }
        $data = ConvertFrom-TGFGpuBenchOutput -Json $outputTask.Result
        $result.GPUName = $data.adapter
        $result.RenderScore = [math]::Round([double]$data.million_iterations_per_second, 2)
        $result.GpuMilliseconds = [double]$data.milliseconds
        $result.Samples = [int]$data.samples
        $result.WarmupBatches = [int]$data.warmup_batches
        $result.Score = [double]$data.million_iterations_per_second / 1000.0
        $result.Available = $true
        $result.Workload = '65536 elements, 16 dispatches and 32 nonlinear integer iterations per dispatch; one warm-up, median of seven GPU timestamp samples, verified by readback. Throughput is workload-specific, not game FPS.'
    } catch [OperationCanceledException] { throw } catch { $result.Error = $_.Exception.Message }
    finally {
        if ($process) { if ($processStarted -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }; $process.Dispose() }
    }
    return $result
}

#endregion

#region Disk Benchmark

function Test-DiskBenchmark {
    <#
    .SYNOPSIS
        Disk I/O benchmark for sequential and random read/write (visible in Task Manager)
    #>
    param(
        [string]$TestPath = $env:TEMP,
        [scriptblock]$ProgressCallback,
        [hashtable]$CancelState
    )
    
    Write-Host "[DISK] Running disk benchmark (visible in Task Manager)..." -ForegroundColor Cyan
    
    $results = @{
        SequentialRead = 0
        SequentialWrite = 0
        RandomRead = 0
        RandomWrite = 0
        DiskType = "Unknown"
        Measurement = "Buffered file I/O in selected test directory; operating system cache may affect results"
        Score = 0
    }
    
    $testFile = Join-Path $TestPath "tgf_benchmark_$([Guid]::NewGuid().ToString('N')).tmp"
    $testSize = 100MB
    $blockSize = 1MB
    
    try {
        # The test path may be on any volume; do not infer it from physical disk 0.
        
        # Sequential Write
        $data = New-Object byte[] $blockSize
        [System.Random]::new().NextBytes($data)
        
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        $fs = [System.IO.File]::Create($testFile)
        for ($i = 0; $i -lt ($testSize / $blockSize); $i++) {
            if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new("Benchmark cancelled") }
            $fs.Write($data, 0, $data.Length)
        }
        $fs.Flush()
        $fs.Close()
        $stopwatch.Stop()
        
        $results.SequentialWrite = [Math]::Round(($testSize / 1MB) / ($stopwatch.Elapsed.TotalSeconds), 2)
        
        # Sequential Read
        $stopwatch.Restart()
        $fs = [System.IO.File]::OpenRead($testFile)
        $buffer = New-Object byte[] $blockSize
        while ($fs.Read($buffer, 0, $buffer.Length) -gt 0) { }
        $fs.Close()
        $stopwatch.Stop()
        
        $results.SequentialRead = [Math]::Round(($testSize / 1MB) / ($stopwatch.Elapsed.TotalSeconds), 2)
        
        # Random Read/Write (4KB blocks)
        $randomBlockSize = 4KB
        $randomOps = 1000
        
        # Random Write
        $fs = [System.IO.File]::Open($testFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Write)
        $smallData = New-Object byte[] $randomBlockSize
        [System.Random]::new().NextBytes($smallData)
        
        $stopwatch.Restart()
        for ($i = 0; $i -lt $randomOps; $i++) {
            if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new("Benchmark cancelled") }
            $pos = Get-Random -Maximum ($testSize - $randomBlockSize)
            $fs.Seek($pos, [System.IO.SeekOrigin]::Begin) | Out-Null
            $fs.Write($smallData, 0, $smallData.Length)
        }
        $fs.Close()
        $stopwatch.Stop()
        
        $results.RandomWrite = [Math]::Round($randomOps / ($stopwatch.Elapsed.TotalSeconds))
        
        # Random Read
        $fs = [System.IO.File]::OpenRead($testFile)
        $stopwatch.Restart()
        for ($i = 0; $i -lt $randomOps; $i++) {
            if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new("Benchmark cancelled") }
            $pos = Get-Random -Maximum ($testSize - $randomBlockSize)
            $fs.Seek($pos, [System.IO.SeekOrigin]::Begin) | Out-Null
            $fs.Read($smallData, 0, $smallData.Length) | Out-Null
        }
        $fs.Close()
        $stopwatch.Stop()
        
        $results.RandomRead = [Math]::Round($randomOps / ($stopwatch.Elapsed.TotalSeconds))
        
        # Calculate score
        $seqScore = ($results.SequentialRead + $results.SequentialWrite) * 2
        $randScore = ($results.RandomRead + $results.RandomWrite) / 10
        $results.Score = [Math]::Round($seqScore + $randScore)
        
    } catch [OperationCanceledException] { throw } catch {
        Write-Warning "Disk benchmark error: $_"
        $results.Score = $null
        $results.Error = $_.Exception.Message
    } finally {
        if ($fs) { $fs.Dispose() }
        if (Test-Path -LiteralPath $testFile) { Remove-Item -LiteralPath $testFile -ErrorAction Stop }
    }
    
    Write-Host "[DISK] SeqR: $($results.SequentialRead)MB/s | SeqW: $($results.SequentialWrite)MB/s | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region RAM Benchmark

function Test-RAMBenchmark {
    param([scriptblock]$ProgressCallback, [hashtable]$CancelState)
    $results = @{ TotalRAM = 0; UsedRAM = 0; Bandwidth = $null; CopySpeed = $null; Latency = $null; Score = $null; Measurement = 'Managed Buffer.BlockCopy throughput, includes runtime and cache effects'; Error = $null }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $results.TotalRAM = [Math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
        $freeMB = $os.FreePhysicalMemory / 1KB
        if ($freeMB -lt 512) { throw 'At least 512 MB free RAM is required.' }
        $size = 32MB
        # Hold both arrays in place and use the same page offset on each run.
        # Otherwise a different allocation may measure a different copy alignment.
        $source = [byte[]]::new($size + 4096)
        $target = [byte[]]::new($size + 4096)
        [Random]::new(52).NextBytes($source)
        $sourcePin = [Runtime.InteropServices.GCHandle]::Alloc($source,'Pinned')
        try {
            $targetPin = [Runtime.InteropServices.GCHandle]::Alloc($target,'Pinned')
            try {
                $read = [int](4096 - ($sourcePin.AddrOfPinnedObject().ToInt64() % 4096))
                $write = [int](4096 - ($targetPin.AddrOfPinnedObject().ToInt64() % 4096))
                [Buffer]::BlockCopy($source, $read, $target, $write, $size)
                $samples = @(foreach ($batch in 1..7) {
                    $source[$read] = [byte]$batch
                    $timer = [Diagnostics.Stopwatch]::StartNew()
                    for ($i = 0; $i -lt 8; $i++) {
                        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
                        [Buffer]::BlockCopy($source, $read, $target, $write, $size)
                    }
                    $timer.Stop()
                    if ($target[$write] -ne $batch -or $target[$write+$size-1] -ne $source[$read+$size-1] -or $timer.Elapsed.TotalSeconds -le 0) { throw 'Memory copy verification failed.' }
                    [Math]::Round((32 * 8) / $timer.Elapsed.TotalSeconds, 2)
                })
            } finally { $targetPin.Free() }
        } finally { $sourcePin.Free() }
        $results.UsedRAM = 64
        $results.CopySamplesMiBs = $samples
        $results.CopySpeed = @($samples | Sort-Object)[3]
        $results.Bandwidth = $results.CopySpeed
        $results.Score = [Math]::Round($results.CopySpeed)
    } catch [OperationCanceledException] { throw } catch { $results.Error = $_.Exception.Message }
    return $results
}

#endregion

function Get-TGFPercentile {
    param([Parameter(Mandatory)][double[]]$Values, [ValidateRange(0,100)][double]$Percentile)
    if (-not $Values.Count) { throw 'No values for percentile.' }
    $sorted = @($Values | Sort-Object)
    $index = [Math]::Max(0, [Math]::Ceiling(($Percentile / 100) * $sorted.Count) - 1)
    return [double]$sorted[$index]
}

#region Latency Benchmark

function Test-LatencyBenchmark {
    <#
    .SYNOPSIS
        Sleep interval and timer resolution benchmark (not DPC latency)
    #>
    param([scriptblock]$ProgressCallback, [hashtable]$CancelState)
    
    Write-Host "[LATENCY] Running latency benchmark..." -ForegroundColor Cyan
    
    $results = @{
        Measurement = "Sleep interval and timer resolution, not DPC latency"
        TimerResolution = 0
        SchedulerLatency = 0
        Score = 0
    }
    
    try {
        # Timer Resolution
        if (-not ("NtDll" -as [type])) { Add-Type @"
using System;
using System.Runtime.InteropServices;
public class NtDll {
    [DllImport("ntdll.dll", SetLastError=true)]
    public static extern int NtQueryTimerResolution(out uint MinRes, out uint MaxRes, out uint CurRes);
}
"@
        }
        
        $minRes = 0
        $maxRes = 0
        $curRes = 0
        $nativeStatus = [NtDll]::NtQueryTimerResolution([ref]$minRes, [ref]$maxRes, [ref]$curRes)
        if ($nativeStatus -ne 0) { throw "NtQueryTimerResolution failed: $nativeStatus" }
        
        $results.TimerResolution = [Math]::Round($curRes / 10000, 2)  # Convert to ms
        
        # Scheduler latency test
        $iterations = 300
        $latencies = @()
        
        for ($i = 0; $i -lt $iterations; $i++) {
            if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new("Benchmark cancelled") }
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            Start-Sleep -Milliseconds 1
            $sw.Stop()
            $latencies += $sw.Elapsed.TotalMilliseconds
        }
        
        $avgLatency = ($latencies | Measure-Object -Average).Average
        $results.SchedulerLatency = [Math]::Round($avgLatency, 3)
        $results.SleepP50Ms = [Math]::Round((Get-TGFPercentile -Values $latencies -Percentile 50), 3)
        $results.SleepP95Ms = [Math]::Round((Get-TGFPercentile -Values $latencies -Percentile 95), 3)
        $results.SleepP99Ms = [Math]::Round((Get-TGFPercentile -Values $latencies -Percentile 99), 3)
        $results.SleepSampleCount = $latencies.Count
        
        # Continuous penalty for p95 wake-up delay. Do not equate timer resolution with performance.
        $overshoot = [Math]::Max(0.0, [double]$results.SleepP95Ms - 1.0)
        $results.Score = [Math]::Round(1000.0 / (1.0 + $overshoot), 3)
        $results.Measurement = '300 PowerShell Sleep(1 ms) intervals. Includes scheduling and interpreter overhead.'

    } catch [OperationCanceledException] { throw } catch {
        Write-Warning "Latency benchmark error: $_"
        $results.Score = $null
        $results.Error = $_.Exception.Message
    }
    
    Write-Host "[LATENCY] Timer: $($results.TimerResolution)ms | Sched: $($results.SchedulerLatency)ms | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region Full Benchmark

function Invoke-TGFBenchmarkSingle {
    <#
    .SYNOPSIS
        Run complete system benchmark with real-time progress updates
    .PARAMETER Type
        Before, After, or Manual
    .PARAMETER SkipGPU
        Skip GPU benchmark (for headless systems)
    .PARAMETER ProgressCallback
        Scriptblock for real-time progress updates
    #>
    param(
        [ValidateSet("Before", "After", "Manual")]
        [string]$Type = "Manual",
        [switch]$SkipGPU,
        [ValidateRange(1,64)][int]$CpuWorkers = [Math]::Min(8, [Environment]::ProcessorCount),
        [scriptblock]$ProgressCallback,
        [hashtable]$CancelState,
        [hashtable]$SystemInfoData
    )
    
    Initialize-BenchmarkEnvironment
    
    Write-Host "`n========================================" -ForegroundColor Magenta
    Write-Host "   TGF5 System Benchmark - $Type" -ForegroundColor Magenta
    Write-Host "========================================`n" -ForegroundColor Magenta
    
    $sysInfo = if ($SystemInfoData) { $SystemInfoData } else { Get-TGFBenchmarkSystemInfo }
    
    # Progress helper
    $updateProgress = {
        param($Phase, $Percent)
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new("Benchmark cancelled") }
        if ($ProgressCallback) { & $ProgressCallback -Phase $Phase -Percent $Percent }
        Write-Host "[PROGRESS] $Phase - $Percent%" -ForegroundColor Yellow
    }
    
    # Run all benchmarks with progress callbacks
    & $updateProgress -Phase "CPU Single-Thread" -Percent 5
    try { $cpuResult = Test-CPUBenchmark -ProgressCallback $updateProgress -CancelState $CancelState -Workers $CpuWorkers } catch [OperationCanceledException] { throw } catch { $cpuResult = @{ Score=$null; Error=$_.Exception.Message } }
    
    & $updateProgress -Phase "GPU Compute Test" -Percent 25
    try { $gpuResult = if (-not $SkipGPU) { Test-GPUBenchmark -ProgressCallback $updateProgress -CancelState $CancelState } else { @{ Score = $null; Available = $false; Error = "Skipped"; Method = "Direct3D 11 hardware compute" } } } catch [OperationCanceledException] { throw } catch { $gpuResult = @{ Score=$null; Available=$false; Error=$_.Exception.Message } }
    
    & $updateProgress -Phase "Disk I/O Test" -Percent 40
    try { $diskResult = Test-DiskBenchmark -ProgressCallback $updateProgress -CancelState $CancelState } catch [OperationCanceledException] { throw } catch { $diskResult = @{ Score=$null; Error=$_.Exception.Message } }
    
    & $updateProgress -Phase "RAM Stress Test" -Percent 55
    try { $ramResult = Test-RAMBenchmark -ProgressCallback $updateProgress -CancelState $CancelState } catch [OperationCanceledException] { throw } catch { $ramResult = @{ Score=$null; Error=$_.Exception.Message } }
    
    & $updateProgress -Phase "Latency Test" -Percent 75
    try { $latencyResult = Test-LatencyBenchmark -ProgressCallback $updateProgress -CancelState $CancelState } catch [OperationCanceledException] { throw } catch { $latencyResult = @{ Score=$null; Error=$_.Exception.Message } }
    
    & $updateProgress -Phase "Finalizing" -Percent 95
    
    # Bounded component indices give each component the same maximum weight.
    $reference = @{ CPU=10000.0; GPU=500.0; Disk=2000.0; RAM=12000.0; Latency=500.0 }
    $parts = @{ CPU=$cpuResult; GPU=$gpuResult; Disk=$diskResult; RAM=$ramResult; Latency=$latencyResult }
    $gpuIdentity = if($gpuResult.GPUName){$gpuResult.GPUName}else{$sysInfo.GPU}
    $scores = @{}; $missing = @()
    foreach ($name in @('CPU','GPU','Disk','RAM','Latency')) {
        $raw = $parts[$name].Score
        if (!(Test-TGFBenchmarkScore $raw) -or ($name -eq 'GPU' -and (!$gpuResult.Available -or !(Test-TGFHardwareGpuIdentity $gpuIdentity)))) { $scores[$name] = $null; $missing += $name }
        else { $scores[$name] = [Math]::Max(0.01,[Math]::Round(1000 * [double]$raw / ([double]$raw + $reference[$name]), 2)) }
    }
    $totalScore = if($missing.Count){$null}else{[Math]::Round((@($scores.Values) | Measure-Object -Sum).Sum, 2)}

    # Profile state is checked before and after the entire series.
    # Create result object
    $result = @{
        Id = [Guid]::NewGuid().ToString()
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Type = $Type
        SystemInfo = @{
            OS = $sysInfo.OSName
            MachineKey = $sysInfo.MachineKey
            VolumeKey = $sysInfo.VolumeKey
            CPU = $sysInfo.CPU
            GPU = if ($gpuResult.GPUName) { $gpuResult.GPUName } else { $sysInfo.GPU }
            RAM = "$($sysInfo.RAM) GB"
            Build = $sysInfo.OSBuild
        }
        Scores = @{
            CPU = $scores.CPU
            GPU = $scores.GPU
            Disk = $scores.Disk
            RAM = $scores.RAM
            Latency = $scores.Latency
        }
        Details = @{
            CPU = $cpuResult
            GPU = $gpuResult
            Disk = $diskResult
            RAM = $ramResult
            Latency = $latencyResult
        }
        TotalScore = $totalScore
        SchemaVersion = 5
        Incomplete = ($missing.Count -gt 0)
        MissingComponents = $missing
        AppliedTweaks = @()
        ProfileName = ""
    }
    
    Write-Host "`n========================================" -ForegroundColor Magenta
    $totalLabel = if ($result.Incomplete) { "INCOMPLETE - NO TOTAL" } else { "TOTAL SCORE" }
    Write-Host "   ${totalLabel}: $totalScore" -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Magenta
    Write-Host "CPU raw: $($cpuResult.Score)" -ForegroundColor White
    Write-Host "GPU raw: $($gpuResult.Score)" -ForegroundColor White
    Write-Host "Disk raw: $($diskResult.Score)" -ForegroundColor White
    Write-Host "RAM raw: $($ramResult.Score)" -ForegroundColor White
    Write-Host "Latency raw: $($latencyResult.Score)" -ForegroundColor White
    Write-Host "========================================`n" -ForegroundColor Magenta
    
    return $result
}


function Test-TGFLocalComponentRun {
    param($Result)
    if(-not $Result -or $Result.SchemaVersion -ne 5 -or $Result.Incomplete -isnot [bool] -or -not $Result.Incomplete -or
       $null -ne $Result.TotalScore -or $null -ne $Result.Scores.GPU -or @($Result.MissingComponents).Count -ne 1 -or
       $Result.MissingComponents[0] -ne 'GPU' -or $Result.RunCount -notin 1,3,5 -or $Result.RunCount -ne $Result.ComparisonConfig.Runs -or
       $Result.Statistics.GPU.ValidRuns -ne 0 -or $Result.Details.GPU.Available -ne $false){return $false}
    if($Result.ComparisonConfig.SkipGPU -ne $true -and (Test-TGFHardwareGpuIdentity $Result.SystemInfo.GPU)){return $false}
    foreach($part in 'CPU','Disk','RAM','Latency'){
        $score=Get-TGFValidatedBenchmarkComponentScore $Result $part
        $stats=$Result.Statistics.$part
        if($null -eq $score -or $stats.ValidRuns -ne $Result.RunCount -or $stats.RequestedRuns -ne $Result.RunCount -or
           $stats.Samples -isnot [array] -or $stats.Samples.Count -ne $Result.RunCount){return $false}
        foreach($sample in $stats.Samples){
            if(-not (Test-TGFBenchmarkScore $sample) -or $sample -gt 1000){return $false}
        }
        $sorted=@($stats.Samples|Sort-Object)
        if($sorted[($sorted.Count-1)/2] -ne $score -or $stats.Median -ne $score -or
           $sorted[0] -ne $stats.Min -or $sorted[-1] -ne $stats.Max){return $false}
    }
    return $true
}
function Get-TGFMeasuredProfile {
    # Never run free-form probes. Only already journalled, readable registry targets are included.
    $reader=[PowerShell]::Create()
    try{
        $null=$reader.AddScript({
            param($root)
            $ErrorActionPreference='Stop'
            . (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
            $ids=@(Get-TGFAppliedTweaks)
            $checked=@{}
            if($ids.Count){
                $catalog=@(Get-TGFTweakCatalog)
                foreach($item in $catalog){
                    if($item.Id -notin $ids -or $item.Quality.Blocked){continue}
                    $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
                    if($plan.Count -and (Test-TGFRegistryPlan $plan)){$checked[$item.Id]=$true}
                }
            }
            $matchesList=@(if($checked.Count){
                foreach($file in Get-ChildItem (Join-Path $root 'profiles') -File -Filter '*.json'){
                    $preset=Get-TGFProfileDefinition $file.BaseName
                    if($preset.tweaks.Count -and -not @($preset.tweaks|Where-Object {-not $checked.ContainsKey($_)}).Count){$file.BaseName}
                }
            })
            @{Known=$true;Ids=@($checked.Keys|Sort-Object);Profiles=@($matchesList|Sort-Object);OtherCount=$ids.Count-$checked.Count}
        }).AddArgument($script:ModuleRoot)
        $items=$reader.Invoke()
        if($reader.HadErrors -or -not $items.Count -or -not $items[-1].Known){return @{Known=$false}}
        return $items[-1]
    }catch{return @{Known=$false}}
    finally{$reader.Dispose()}
}
function Compare-TGFMeasuredProfiles {
    param($Before,$After)
    foreach($snapshot in $Before,$After){
        if(-not $snapshot -or $snapshot.Known -ne $true -or $snapshot.Ids -isnot [array] -or $snapshot.Profiles -isnot [array]){
            return @{Known=$false}
        }
        if(@($snapshot.Ids|Where-Object {$_ -notmatch '^TGF-[A-Za-z0-9_-]{1,120}$'}).Count -or
           @($snapshot.Profiles|Where-Object {$_ -notmatch '^[A-Za-z0-9_-]{1,60}$'}).Count){return @{Known=$false}}
    }
    return @{Known=$true;Added=@($After.Ids|Where-Object {$_ -notin $Before.Ids});Removed=@($Before.Ids|Where-Object {$_ -notin $After.Ids})
             Profiles=@($After.Profiles);OtherCount=$Before.OtherCount+$After.OtherCount}
}

function Start-TGFBenchmark {
    [CmdletBinding()]
    param(
        [ValidateSet('Before','After','Manual')][string]$Type = 'Manual',
        [switch]$SkipGPU,
        [ValidateSet(1,3,5)][int]$Runs = 1,
        [switch]$Warmup,
        [ValidateRange(1,64)][int]$CpuWorkers = [Math]::Min(8, [Environment]::ProcessorCount),
        [scriptblock]$ProgressCallback,
        [hashtable]$CancelState,
        [switch]$CaptureProfile
    )
    if ($CpuWorkers -gt [Environment]::ProcessorCount) { throw 'CpuWorkers exceeds the available logical processors.' }
    if ($Warmup -and $Runs -eq 1) { throw 'Warmup requires 3 or 5 measured runs.' }
    if($CaptureProfile){$profileBefore=Get-TGFMeasuredProfile}
    $systemInfoData = Get-TGFBenchmarkSystemInfo
    if ($Warmup) {
        if ($ProgressCallback) { & $ProgressCallback -Phase 'Warm-up (not scored)' -Percent 0 }
        $null = Invoke-TGFBenchmarkSingle -Type $Type -SkipGPU:$SkipGPU -CpuWorkers $CpuWorkers -CancelState $CancelState -SystemInfoData $systemInfoData
    }
    $allRuns = @()
    for ($run = 1; $run -le $Runs; $run++) {
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
        $runIndex = $run
        $outerProgress = $ProgressCallback
        $runProgress = {
            param($Phase, $Percent)
            if ($outerProgress) { & $outerProgress -Phase "Run $runIndex/$Runs - $Phase" -Percent ([int]((($runIndex - 1) * 100 + $Percent) / $Runs)) }
        }.GetNewClosure()
        $allRuns += Invoke-TGFBenchmarkSingle -Type $Type -SkipGPU:$SkipGPU -CpuWorkers $CpuWorkers -ProgressCallback $runProgress -CancelState $CancelState -SystemInfoData $systemInfoData
    }
    $result = @{}
    foreach ($key in $allRuns[0].Keys) { $result[$key] = $allRuns[0][$key] }
    $result.RunTotals = @($allRuns | ForEach-Object { if (-not $_.Incomplete) { $_.TotalScore } })
    $result.RunCount = $Runs
    $result.Warmup = [bool]$Warmup
    $driver = $null
    if ($systemInfoData.GpuDrivers -and $result.SystemInfo.GPU) { $driver = $systemInfoData.GpuDrivers[[string]$result.SystemInfo.GPU] }
    $result.SystemContext = @{
        OSBuild = $result.SystemInfo.Build
        PowerPlan = $systemInfoData.PowerPlan
        GpuDriver = $driver
        CpuLoadPercent = $systemInfoData.CpuLoadPercent
        CpuLoadDescription = 'Processor load snapshot before benchmark, not an idle measurement'
    }
    if($CaptureProfile){
        $profileAfter=Get-TGFMeasuredProfile
        $pair=Compare-TGFMeasuredProfiles $profileBefore $profileAfter
        if($pair.Known -and !$pair.Added.Count -and !$pair.Removed.Count){
            $result.MeasuredProfile=$profileAfter
            $result.AppliedTweaks=@($profileAfter.Ids)
        }else{$result.MeasuredProfile=@{Known=$false}}
    }
    $result.Statistics = @{}
    $result.Scores = @{}
    $result.Details = @{}
    $missing = @()
    foreach ($name in @('CPU','GPU','Disk','RAM','Latency')) {
        $valid = @($allRuns | Where-Object { (Test-TGFBenchmarkScore $_.Scores[$name]) -and ($name -ne 'GPU' -or ((Test-TGFHardwareGpuIdentity $_.SystemInfo.GPU) -and (!$_.Details.GPU -or $_.Details.GPU.Available -ne $false))) })
        if ($name -eq "GPU" -and @($valid | ForEach-Object { $_.SystemInfo.GPU } | Select-Object -Unique).Count -gt 1) { $valid = @() }
        $chronological = @($valid | ForEach-Object { [double]$_.Scores[$name] })
        $values = @($chronological | Sort-Object)
        $rawValues = @($valid | Where-Object { $null -ne $_.Details[$name].Score } | ForEach-Object { [double]$_.Details[$name].Score })
        if ($values.Count -ne $Runs) {
            $missing += $name
            $result.Scores[$name] = $null
            $result.Details[$name] = if ($valid.Count) { $valid[0].Details[$name] } else { $allRuns[0].Details[$name] }
            $result.Statistics[$name] = @{ ValidRuns=$values.Count; RequestedRuns=$Runs; Median=$null; Min=$null; Max=$null; SpreadPercent=$null; Samples=$chronological; RawSamples=$rawValues }
            continue
        }
        $median = $values[[int][Math]::Floor($values.Count / 2)]
        $result.Scores[$name] = $median
        $closest = @($valid | Sort-Object { [Math]::Abs([double]$_.Scores[$name] - $median) })[0]
        $result.Details[$name] = $closest.Details[$name]
        $spread = if ($median -gt 0) { [Math]::Round(100 * ($values[-1] - $values[0]) / $median, 2) } else { $null }
        $result.Statistics[$name] = @{ ValidRuns=$values.Count; RequestedRuns=$Runs; Median=$median; Min=$values[0]; Max=$values[-1]; SpreadPercent=$spread; Samples=$chronological; RawSamples=$rawValues }
    }
    $result.VariableComponents = @($result.Statistics.Keys | Where-Object { $result.Statistics[$_].SpreadPercent -gt 10 })
    $result.MissingComponents = $missing
    $result.Incomplete = $missing.Count -gt 0
    $result.TotalScore = if($result.Incomplete){$null}else{[Math]::Round((@($result.Scores.Values) | Measure-Object -Sum).Sum, 2)}
    $result.ComparisonConfig = @{
        MachineKey = $result.SystemInfo.MachineKey
        VolumeKey = $result.SystemInfo.VolumeKey
        CPU = $result.SystemInfo.CPU
        GPU = $result.SystemInfo.GPU
        RAM = $result.SystemInfo.RAM
        OSBuild = $result.SystemInfo.Build
        Architecture = [Environment]::Is64BitOperatingSystem.ToString() + '/' + [Environment]::Is64BitProcess.ToString()
        LogicalProcessors = [Environment]::ProcessorCount
        CpuWorkers = $CpuWorkers
        TestVolume = [IO.Path]::GetPathRoot($env:TEMP)
        Runs = $Runs
        Warmup = [bool]$Warmup
        SkipGPU = [bool]$SkipGPU
        Method = 'tgf-benchmark-v5-aligned7-sleep300'
        Scoring = 'Each component 1000*raw/(raw+reference), max 1000; total sums five indices'
    }
    if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
    Initialize-BenchmarkEnvironment
    $resultFile = Join-Path $script:BenchmarkConfig.ResultsPath "benchmark_$($Type.ToLower())_$(Get-Date -Format 'yyyyMMdd_HHmmss_fff')_$([guid]::NewGuid().ToString('N')).json"
    $result | ConvertTo-Json -Depth 15 | Set-Content $resultFile -Encoding UTF8 -ErrorAction Stop
    return $result
}

#endregion

#region Comparison

function Compare-TGFBenchmarks {
    <#
    .SYNOPSIS
        Compare before and after benchmark results
    #>
    
    param([switch]$LocalComponents)
    $resultsPath = $script:BenchmarkConfig.ResultsPath

    $beforeFiles = Get-ChildItem $resultsPath -Filter "benchmark_before_*.json" | Sort-Object LastWriteTime -Descending
    $afterFiles = Get-ChildItem $resultsPath -Filter "benchmark_after_*.json" | Sort-Object LastWriteTime -Descending
    
    if (-not $beforeFiles) {
        return @{ Success = $false; Message = "No 'Before' benchmark found. Run a benchmark with -Type Before first." }
    }
    if (-not $afterFiles) {
        return @{ Success = $false; Message = "No 'After' benchmark found. Run a benchmark with -Type After first." }
    }
    
    if ($afterFiles[0].LastWriteTimeUtc -lt $beforeFiles[0].LastWriteTimeUtc) {
        return @{ Success = $false; Message = "Run a new After benchmark for the current baseline." }
    }
    $before = Get-Content $beforeFiles[0].FullName -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
    $after = Get-Content $afterFiles[0].FullName -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop

    if ($before.SchemaVersion -ne 5 -or $after.SchemaVersion -ne 5) { return @{ Success = $false; Message = "Benchmark methods changed. Run fresh Before and After measurements." } }
    if (-not $before.ComparisonConfig -or -not $after.ComparisonConfig) { return @{ Success = $false; Message = 'Comparison configuration missing.' } }
    foreach ($key in @('MachineKey','VolumeKey','CPU','GPU','RAM','OSBuild','Architecture','LogicalProcessors','CpuWorkers','TestVolume','Runs','Warmup','SkipGPU','Method','Scoring')) {
        $a = $before.ComparisonConfig.$key; $b = $after.ComparisonConfig.$key
        if($key -eq "GPU" -and $LocalComponents -and $before.ComparisonConfig.SkipGPU -eq $true -and $null -eq $a -and $null -eq $b){continue}
        if ($null -eq $a -or $null -eq $b -or [string]$a -cne [string]$b) { return @{ Success = $false; Message = "Benchmark configuration differs: $key" } }
    }
    $partial=$LocalComponents -and (Test-TGFLocalComponentRun $before) -and (Test-TGFLocalComponentRun $after)
    if (-not $partial -and (!(Test-TGFCompleteBenchmark $before) -or !(Test-TGFCompleteBenchmark $after))) {
        return @{ Success = $false; Message = "Incomplete or invalid benchmark results cannot be compared." }
    }
    $warnings = @()
    if (-not $before.SystemContext -or -not $after.SystemContext) { $warnings += 'System context unavailable for one or both measurements.' }
    else {
        foreach ($field in @('PowerPlan','GpuDriver')) {
            $left = $before.SystemContext.$field; $right = $after.SystemContext.$field
            if ($left -and $right -and [string]$left -cne [string]$right) { $warnings += "$field changed between runs." }
            elseif (-not $left -or -not $right) { $warnings += "$field unavailable for one or both measurements." }
        }
    }
    $variable = @(@($before.VariableComponents) + @($after.VariableComponents) | Where-Object { $_ } | Sort-Object -Unique)
    if ($variable.Count) { $warnings += "Hohe Spannweite (>10 % der Indexpunkte relativ zum Median) bei $($variable -join ', '). Ergebnisse auf Wiederholbarkeit prüfen." }
    $rangeInterpretation = @{}
    foreach ($name in @('CPU','GPU','Disk','RAM','Latency')) {
        $x = $before.Statistics.$name; $y = $after.Statistics.$name
        if (-not $x -or -not $y -or $x.ValidRuns -lt 3 -or $y.ValidRuns -lt 3) { $rangeInterpretation[$name] = 'Insufficient repeated samples' }
        elseif ([double]$x.Max -ge [double]$y.Min -and [double]$y.Max -ge [double]$x.Min) { $rangeInterpretation[$name] = 'Sample ranges overlap' }
        else { $rangeInterpretation[$name] = 'Sample ranges do not overlap; not a statistical guarantee' }
    }
    $comparison = @{
        Warnings = $warnings
        RangeInterpretation = $rangeInterpretation
        Before = $before
        After = $after
        Partial = $partial
        ProfileChanges = Compare-TGFMeasuredProfiles $before.MeasuredProfile $after.MeasuredProfile
        Improvements = @{}
        PercentChange = @{}
        Success = $true
    }
    foreach($part in 'CPU','GPU','Disk','RAM','Latency','Total'){
        if($partial -and $part -in 'GPU','Total'){
            $comparison.Improvements[$part]=$null
            $comparison.PercentChange[$part]=$null
            continue
        }
        $a=if($part -eq 'Total'){$before.TotalScore}else{$before.Scores.$part}
        $b=if($part -eq 'Total'){$after.TotalScore}else{$after.Scores.$part}
        $comparison.Improvements[$part]=$b-$a
        $comparison.PercentChange[$part]=[Math]::Round(100.0*($b-$a)/$a,1)
    }
    return $comparison
}

#endregion

#region Leaderboard

function Get-TGFLeaderboard {
    <#
    .SYNOPSIS
        Fetch leaderboard via secure API (HMAC-SHA256)
        Wrapper for Get-TGFLeaderboardAPI from APIClient.ps1
    #>
    param(
        [int]$Top = 50,
        [ValidateSet("Total", "Delta", "CPU", "GPU", "Disk", "RAM", "Latency")]
        [string]$SortBy = "Total"
    )
    
    try {
        # Use new secure API
        $apiResult = Get-TGFLeaderboardAPI -Limit $Top
        
        if ($apiResult.Success -and $apiResult.Data.entries) {
            $entries = @($apiResult.Data.entries)
            
            # Add ranks and awards
            $rank = 1
            foreach ($entry in $entries) {
                $entry.rank = $rank
                $deltaScore = if ($entry.afterScore -and $entry.beforeScore) { $entry.afterScore - $entry.beforeScore } else { 0 }
                $hasDelta = $deltaScore -gt 0
                $entry.award = Get-TGFBenchmarkAward -Rank $rank -HasDelta $hasDelta -DeltaScore $deltaScore
                $rank++
            }
            
            return @{ 
                Success = $true
                Data = @{
                    entries = $entries
                    totalCount = $entries.Count
                    sortedBy = $SortBy
                }
            }
        }
        
        return @{ Success = $false; Error = $apiResult.Error; Data = @{ entries = @() } }
    } catch {
        Write-Warning "Failed to fetch leaderboard: $_"
        return @{ Success = $false; Error = $_.Exception.Message; Data = @{ entries = @() } }
    }
}

function Get-TGFBenchmarkAward {
    <#
    .SYNOPSIS
        Get award/badge based on ranking and delta improvement
    #>
    param(
        [int]$Rank,
        [bool]$HasDelta,
        [int]$DeltaScore
    )
    
    $award = @{
        icon = ""
        title = ""
        color = "#9ca3af"
    }
    
    # Rank awards
    if ($Rank -eq 1) {
        $award.icon = "[1]"
        $award.title = "Champion"
        $award.color = "#ffd700"
    } elseif ($Rank -eq 2) {
        $award.icon = "[2]"
        $award.title = "Runner-up"
        $award.color = "#c0c0c0"
    } elseif ($Rank -eq 3) {
        $award.icon = "[3]"
        $award.title = "Bronze"
        $award.color = "#cd7f32"
    } elseif ($Rank -le 10) {
        $award.icon = "[*]"
        $award.title = "Top 10"
        $award.color = "#facc15"
    }
    
    # Delta improvement awards (special badges)
    if ($HasDelta) {
        if ($DeltaScore -ge 50000) {
            $award.deltaIcon = "[R]"
            $award.deltaTitle = "Mega Boost!"
            $award.deltaColor = "#a855f7"
        } elseif ($DeltaScore -ge 20000) {
            $award.deltaIcon = "[P]"
            $award.deltaTitle = "Power Tuner"
            $award.deltaColor = "#3b82f6"
        } elseif ($DeltaScore -ge 10000) {
            $award.deltaIcon = "[H]"
            $award.deltaTitle = "Hot Tweaker"
            $award.deltaColor = "#ef4444"
        } elseif ($DeltaScore -ge 5000) {
            $award.deltaIcon = "[O]"
            $award.deltaTitle = "Optimizer"
            $award.deltaColor = "#22c55e"
        } elseif ($DeltaScore -gt 0) {
            $award.deltaIcon = "[+]"
            $award.deltaTitle = "Improver"
            $award.deltaColor = "#4ade80"
        }
    }
    
    return $award
}

function Submit-TGFBenchmark {
    <#
    .SYNOPSIS
        Submit benchmark result to leaderboard via secure API (HMAC-SHA256)
        Wrapper for Submit-TGFLeaderboardAPI from APIClient.ps1
    #>
    param(
        [Parameter(Mandatory)]
        [hashtable]$BenchmarkResult,
        [string]$Nickname,
        [switch]$ShareTweaks,
        [hashtable]$ProfileData
    )
    
    if (!(Test-TGFCompleteBenchmark $BenchmarkResult)) {
        return @{ Success = $false; Error = "A complete current benchmark is required for leaderboard submission." }
    }

    # Get or prompt for nickname
    $userSettings = Get-TGFUserSettings
    if (-not $Nickname -and $userSettings.nickname) {
        $Nickname = $userSettings.nickname
    }
    
    if (-not $Nickname) {
        return @{ Success = $false; Error = "Nickname required. Please set your benchmark nickname first." }
    }
    
    # Get unique hardware ID for anti-cheat
    $hardwareId = Get-TGFUniqueHardwareId
    
    # Load existing scores to track before/after
    $existingScores = @{ beforeScore = 0; afterScore = 0 }
    $localPath = Join-Path $script:BenchmarkConfig.ResultsPath "my_score.json"
    if (Test-Path $localPath) {
        try {
            $existing = Get-Content $localPath -Raw | ConvertFrom-Json
            $existingScores.beforeScore = $existing.beforeScore
            $existingScores.afterScore = $existing.afterScore
        } catch { Write-Verbose "Could not load existing scores from $localPath" }
    }
    
    # Update before/after based on benchmark type
    if ($BenchmarkResult.Type -eq "Before") {
        $existingScores.beforeScore = $BenchmarkResult.TotalScore
    } elseif ($BenchmarkResult.Type -eq "After") {
        $existingScores.afterScore = $BenchmarkResult.TotalScore
    }
    
    $submission = @{
        id = $BenchmarkResult.Id
        hardwareId = $hardwareId
        nickname = $Nickname
        timestamp = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssZ")
        systemInfo = $BenchmarkResult.SystemInfo
        scores = $BenchmarkResult.Scores
        totalScore = $BenchmarkResult.TotalScore
        beforeScore = $existingScores.beforeScore
        afterScore = $existingScores.afterScore
        appliedTweaks = if ($ShareTweaks) { $BenchmarkResult.AppliedTweaks } else { @() }
        shareTweaks = $ShareTweaks.IsPresent
        version = "5.0.1"
    }
    
    try {
        # Save locally first (always works)
        $localPath = Join-Path $script:BenchmarkConfig.ResultsPath "my_score.json"
        New-Item -Path (Split-Path $localPath) -ItemType Directory -Force -ErrorAction SilentlyContinue | Out-Null
        $submission | ConvertTo-Json -Depth 10 | Set-Content $localPath -Encoding UTF8
        
        # Save nickname for future uploads
        Set-TGFBenchmarkNickname -Nickname $Nickname | Out-Null
        
        # Use new secure API for upload
        $apiResult = Submit-TGFLeaderboardAPI -BenchmarkResult $BenchmarkResult -Nickname $Nickname -ShareTweaks:$ShareTweaks
        
        if ($apiResult.Success) {
            return @{ 
                Success = $true
                Rank = $apiResult.Rank
                Message = $apiResult.Message
                HardwareId = $hardwareId
            }
        } else {
            # API failed - score saved locally
            return @{ 
                Success = $true
                Rank = "Local"
                Message = "Score saved locally (API unavailable)"
                HardwareId = $hardwareId
                LocalOnly = $true
                Error = $apiResult.Error
            }
        }
    } catch {
        Write-Warning "Failed to submit benchmark: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Get-TGFLeaderboardRank {
    <#
    .SYNOPSIS
        Calculate approximate rank based on score
    #>
    param([int]$Score)
    
    try {
        $leaderboard = Get-TGFLeaderboard -Top 100
        if ($leaderboard.Success -and $leaderboard.Data.entries) {
            $rank = 1
            foreach ($entry in $leaderboard.Data.entries) {
                if ($Score -ge $entry.totalScore) {
                    return $rank
                }
                $rank++
            }
            return $rank
        }
    } catch {
        Write-Warning "Leaderboard rank calculation failed: $_"
    }
    
    return "?"
}

function Import-TGFLeaderboardProfile {
    <#
    .SYNOPSIS
        Import tweaks from a leaderboard entry as a profile
    #>
    param(
        [Parameter(Mandatory)]
        [string]$LeaderboardEntryId,
        [string]$ProfileName
    )
    
    try {
        $url = "$($script:BenchmarkConfig.LeaderboardUrl)/entry/$LeaderboardEntryId.json"
        $entry = Invoke-RestMethod -Uri $url -Method Get -TimeoutSec 15
        
        if (-not $entry.appliedTweaks -or $entry.appliedTweaks.Count -eq 0) {
            return @{ Success = $false; Message = "This user has not shared their tweaks." }
        }
        
        # Create profile from tweaks
        $importedProfile = @{
            name = if ($ProfileName) { $ProfileName } else { "Imported_$($entry.username)_$($entry.totalScore)" }
            description = "Imported from leaderboard - Score: $($entry.totalScore)"
            author = $entry.username
            tweaks = $entry.appliedTweaks
            importedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
            originalScore = $entry.totalScore
        }
        
        # Save profile
        $profilePath = Join-Path $script:ModuleRoot "profiles" "$($importedProfile.name).json"
        $importedProfile | ConvertTo-Json -Depth 10 | Set-Content $profilePath -Encoding UTF8
        
        return @{ 
            Success = $true
            ProfileName = $importedProfile.name
            TweakCount = $entry.appliedTweaks.Count
            OriginalScore = $entry.totalScore
        }
    } catch {
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

#endregion

# Initialize

# Export functions
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Start-TGFBenchmark',
        'Test-CPUBenchmark',
        'Test-GPUBenchmark',
        'Test-DiskBenchmark',
        'Test-RAMBenchmark',
        'Test-LatencyBenchmark',
        'Compare-TGFBenchmarks',
        'Get-TGFLeaderboard',
        'Submit-TGFBenchmark',
        'Import-TGFLeaderboardProfile'
    )
}
