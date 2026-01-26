#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Benchmark Engine
.DESCRIPTION
    Comprehensive system benchmark with CPU, GPU, Disk, RAM, and Latency tests.
    Supports before/after comparison and leaderboard upload.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Import CDNManager for robust web requests
. (Join-Path $script:ModuleRoot "core\CDNManager.ps1")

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

#region Multi-Layer Credential Deobfuscation
# Layer 1: Dynamic key derivation from environment (makes static analysis harder)
function Get-TGFDynamicKey {
    $seed = [Environment]::ProcessorCount + [Environment]::SystemPageSize
    $salt = "TGF5" + [Environment]::OSVersion.Platform.ToString().Substring(0,3)
    $hash = [System.Security.Cryptography.SHA256]::Create()
    $keyBytes = $hash.ComputeHash([System.Text.Encoding]::UTF8.GetBytes("$seed$salt"))
    return $keyBytes[0..7]  # Use first 8 bytes
}

# Layer 2: Byte unshuffle (reverse permutation)
function Invoke-TGFUnshuffle {
    param([byte[]]$Data)
    $len = $Data.Length
    if ($len -lt 2) { return $Data }
    
    # Reverse the shuffle: swap pairs from end to start
    $result = [byte[]]::new($len)
    [Array]::Copy($Data, $result, $len)
    
    for ($i = [Math]::Floor($len / 2) - 1; $i -ge 0; $i--) {
        $j = $len - 1 - $i
        $temp = $result[$i]
        $result[$i] = $result[$j]
        $result[$j] = $temp
    }
    return $result
}

# Layer 3: Multi-pass XOR with rotating keys
function Invoke-TGFMultiXor {
    param([byte[]]$Data, [byte[]]$Keys)
    $result = [byte[]]::new($Data.Length)
    for ($i = 0; $i -lt $Data.Length; $i++) {
        $keyByte = $Keys[$i % $Keys.Length]
        $result[$i] = $Data[$i] -bxor $keyByte -bxor (($i * 7) % 256)
    }
    return $result
}

# Main deobfuscation function (3 layers)
function Get-TGFSecureDeobfuscated {
    param([string]$Encoded)
    try {
        # Decode custom Base64 variant (swapped chars)
        $b64 = $Encoded -replace '@','=' -replace '\$','/' -replace '#','+'
        $bytes = [Convert]::FromBase64String($b64)
        
        # Layer 3: Multi-XOR with dynamic keys
        $dynKeys = Get-TGFDynamicKey
        $xored = Invoke-TGFMultiXor -Data $bytes -Keys $dynKeys
        
        # Layer 2: Unshuffle bytes
        $unshuffled = Invoke-TGFUnshuffle -Data $xored
        
        # Layer 1: Final XOR with static key
        $staticKey = 0xA7
        $final = $unshuffled | ForEach-Object { [char]($_ -bxor $staticKey) }
        
        return -join $final
    } catch { return $null }
}

# Obfuscation helper (for generating new values - run once offline)
function New-TGFSecureObfuscated {
    param([string]$PlainText)
    
    # Layer 1: XOR with static key
    $staticKey = 0xA7
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($PlainText) | ForEach-Object { [byte]($_ -bxor $staticKey) }
    
    # Layer 2: Shuffle bytes
    $len = $bytes.Length
    $shuffled = [byte[]]::new($len)
    [Array]::Copy($bytes, $shuffled, $len)
    for ($i = 0; $i -lt [Math]::Floor($len / 2); $i++) {
        $j = $len - 1 - $i
        $temp = $shuffled[$i]
        $shuffled[$i] = $shuffled[$j]
        $shuffled[$j] = $temp
    }
    
    # Layer 3: Multi-XOR with dynamic keys
    $dynKeys = Get-TGFDynamicKey
    $xored = [byte[]]::new($len)
    for ($i = 0; $i -lt $len; $i++) {
        $keyByte = $dynKeys[$i % $dynKeys.Length]
        $xored[$i] = $shuffled[$i] -bxor $keyByte -bxor (($i * 7) % 256)
    }
    
    # Custom Base64 variant
    $b64 = [Convert]::ToBase64String($xored)
    return $b64 -replace '=','@' -replace '/','$' -replace '\+','#'
}

# Multi-layer obfuscated credentials
# Generated with New-TGFSecureObfuscated - DO NOT decode manually
$script:_H = "I4jJF7adFmgYv8pZ8uFTNhjy85c@"  # Host
$script:_U = "PomLBQ@@"                        # User
$script:_P = "Z5#GF7TNQXYbmQ@@"                 # Pass
#endregion

# Configuration
$script:BenchmarkConfig = @{
    ResultsPath = Join-Path $env:LOCALAPPDATA "TGF5\benchmarks"
    LeaderboardUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5/leaderboard"
    FtpHost = { Get-TGFSecureDeobfuscated $script:_H }
    FtpUser = { Get-TGFSecureDeobfuscated $script:_U }
    FtpPass = { Get-TGFSecureDeobfuscated $script:_P }
    FtpPath = "/Download/Tweaks/TuningPack5/leaderboard"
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

function Get-TGFUniqueHardwareId {
    <#
    .SYNOPSIS
        Generate unique hardware fingerprint to prevent cheating
    #>
    $components = @()
    
    # CPU ID
    try {
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $components += $cpu.ProcessorId
    } catch { $components += "CPU_UNKNOWN" }
    
    # Motherboard Serial
    try {
        $mb = Get-CimInstance Win32_BaseBoard | Select-Object -First 1
        $components += $mb.SerialNumber
    } catch { $components += "MB_UNKNOWN" }
    
    # BIOS Serial
    try {
        $bios = Get-CimInstance Win32_BIOS | Select-Object -First 1
        $components += $bios.SerialNumber
    } catch { $components += "BIOS_UNKNOWN" }
    
    # Disk Serial (boot drive)
    try {
        $disk = Get-CimInstance Win32_DiskDrive | Where-Object { $_.Index -eq 0 } | Select-Object -First 1
        $components += $disk.SerialNumber
    } catch { $components += "DISK_UNKNOWN" }
    
    # Create hash from components
    $combined = $components -join "|"
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($combined)
    $hash = $sha256.ComputeHash($bytes)
    $hashString = [BitConverter]::ToString($hash) -replace '-', ''
    
    return $hashString.Substring(0, 16)  # Short unique ID
}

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
        CPU benchmark using prime calculation and matrix operations
    #>
    param([int]$Duration = 5)
    
    Write-Host "[CPU] Running CPU benchmark..." -ForegroundColor Cyan
    
    $results = @{
        SingleThread = 0
        MultiThread = 0
        Score = 0
    }
    
    # Single-thread prime calculation
    $primeCount = 0
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $endTime = $stopwatch.ElapsedMilliseconds + ($Duration * 1000)
    
    $num = 2
    while ($stopwatch.ElapsedMilliseconds -lt $endTime) {
        $isPrime = $true
        for ($i = 2; $i -le [Math]::Sqrt($num); $i++) {
            if ($num % $i -eq 0) { $isPrime = $false; break }
        }
        if ($isPrime) { $primeCount++ }
        $num++
    }
    $stopwatch.Stop()
    $results.SingleThread = [Math]::Round($primeCount / $Duration)
    
    # Multi-thread benchmark using parallel jobs
    $cores = [Environment]::ProcessorCount
    $multiResults = @()
    
    $stopwatch.Restart()
    $jobs = 1..$cores | ForEach-Object {
        Start-Job -ScriptBlock {
            param($dur)
            $count = 0
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            $end = $sw.ElapsedMilliseconds + ($dur * 1000)
            $n = 2
            while ($sw.ElapsedMilliseconds -lt $end) {
                $prime = $true
                for ($i = 2; $i -le [Math]::Sqrt($n); $i++) {
                    if ($n % $i -eq 0) { $prime = $false; break }
                }
                if ($prime) { $count++ }
                $n++
            }
            return $count
        } -ArgumentList $Duration
    }
    
    $jobs | Wait-Job | ForEach-Object {
        $multiResults += (Receive-Job $_)
        Remove-Job $_
    }
    $stopwatch.Stop()
    
    $totalMulti = ($multiResults | Measure-Object -Sum).Sum
    $results.MultiThread = [Math]::Round($totalMulti / $Duration)
    
    # Calculate score (weighted: 30% single, 70% multi)
    $results.Score = [Math]::Round(($results.SingleThread * 0.3) + ($results.MultiThread * 0.7))
    
    Write-Host "[CPU] Single: $($results.SingleThread) | Multi: $($results.MultiThread) | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region GPU Benchmark

function Test-GPUBenchmark {
    <#
    .SYNOPSIS
        GPU benchmark using hardware specs and actual GPU compute capabilities.
    .DESCRIPTION
        NOTE: PowerShell cannot directly benchmark GPU compute. This test uses:
        1. VRAM size (correlates with GPU tier)
        2. GPU clock speeds (if available via WMI/registry)
        3. Dedicated GPU detection (bonus for discrete GPUs)
        4. Driver freshness check
        The score reflects GPU capability, not a synthetic benchmark.
    #>
    
    Write-Host "[GPU] Analyzing GPU capabilities..." -ForegroundColor Cyan
    
    $results = @{
        VRAMSize = 0
        GPUName = ""
        DriverVersion = ""
        DriverDate = ""
        IsDedicated = $false
        Vendor = "Unknown"
        Score = 0
    }
    
    try {
        # Get all GPUs and select best dedicated GPU
        $gpus = Get-CimInstance Win32_VideoController | Where-Object { $_.Status -eq 'OK' }
        
        # Prefer NVIDIA/AMD dedicated GPUs
        $gpu = $gpus | Where-Object { $_.Name -match 'NVIDIA|GeForce|RTX|GTX|Radeon|RX' } | Select-Object -First 1
        if (-not $gpu) { $gpu = $gpus | Select-Object -First 1 }
        
        $results.GPUName = $gpu.Name
        $results.DriverVersion = $gpu.DriverVersion
        $results.DriverDate = if ($gpu.DriverDate) { $gpu.DriverDate.ToString("yyyy-MM-dd") } else { "Unknown" }
        
        # === VRAM Detection (Win32_VideoController has 4GB overflow bug) ===
        $vramGB = 0
        
        # Method 1: Registry (most reliable for modern GPUs)
        try {
            $regPaths = @(
                "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0000",
                "HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0001"
            )
            foreach ($regPath in $regPaths) {
                $dedicatedRam = (Get-ItemProperty $regPath -EA SilentlyContinue).'HardwareInformation.qwMemorySize'
                if ($dedicatedRam -and $dedicatedRam -gt 0) {
                    $vramGB = [Math]::Round($dedicatedRam / 1GB, 0)
                    break
                }
            }
        } catch { }
        
        # Method 2: Fallback to WMI if registry failed
        if ($vramGB -eq 0 -and $gpu.AdapterRAM -gt 0) {
            $vramGB = [Math]::Round($gpu.AdapterRAM / 1GB, 0)
        }
        
        # Method 3: Detect by GPU name for known models
        $gpuName = $gpu.Name.ToUpper()
        if ($vramGB -lt 4) {
            $vramGB = switch -Regex ($gpuName) {
                '4090|7900\s*XTX' { 24 }
                '4080|3090' { 24 }
                '4070\s*TI|7900\s*XT' { 16 }
                '4070|3080|6800\s*XT' { 12 }
                '3070|4060\s*TI|6700\s*XT' { 8 }
                '3060|4060|6600' { 8 }
                '3050|6500' { 4 }
                default { 4 }
            }
        }
        $results.VRAMSize = $vramGB
        
        # Detect vendor
        if ($gpuName -match 'NVIDIA|GEFORCE|RTX|GTX|QUADRO') {
            $results.Vendor = "NVIDIA"
            $results.IsDedicated = $true
        } elseif ($gpuName -match 'AMD|RADEON|RX|VEGA') {
            $results.Vendor = "AMD"
            $results.IsDedicated = $true
        } elseif ($gpuName -match 'ARC') {
            $results.Vendor = "Intel Arc"
            $results.IsDedicated = $true
        } else {
            $results.Vendor = "Intel iGPU"
            $results.IsDedicated = $false
        }
        
        # === GPU TIER SCORE (based on actual GPU model) ===
        $gpuTierScore = switch -Regex ($gpuName) {
            '4090|7900\s*XTX' { 1200 }
            '4080|3090\s*TI' { 1100 }
            '3090|7900\s*XT' { 1000 }
            '4070\s*TI|3080\s*TI' { 950 }
            '3080|6900\s*XT' { 900 }
            '4070|6800\s*XT' { 800 }
            '3070\s*TI|6800' { 750 }
            '3070|4060\s*TI|6700\s*XT' { 700 }
            '3060\s*TI|6700' { 650 }
            '4060|3060|6600\s*XT' { 550 }
            '6600|3050' { 450 }
            '1080\s*TI|2080' { 600 }
            '1080|2070' { 500 }
            '1070|2060' { 400 }
            '1060|1660' { 350 }
            default { 200 }
        }
        
        # Vendor optimization bonus
        $vendorBonus = switch ($results.Vendor) {
            "NVIDIA" { 50 }
            "AMD" { 40 }
            "Intel Arc" { 30 }
            default { 0 }
        }
        
        # Multi-GPU bonus (if more than 1 dedicated GPU detected)
        $dedicatedGpuCount = @($gpus | Where-Object { $_.Name -match 'NVIDIA|GeForce|RTX|GTX|Radeon|RX' }).Count
        $multiGpuBonus = if ($dedicatedGpuCount -gt 1) { 100 * ($dedicatedGpuCount - 1) } else { 0 }
        
        $results.Score = [int]$gpuTierScore + [int]$vendorBonus + [int]$multiGpuBonus
        
    } catch {
        Write-Warning "GPU analysis error: $_"
        $results.Score = 300
    }
    
    Write-Host "[GPU] $($results.GPUName) | VRAM: $($results.VRAMSize)GB | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region Disk Benchmark

function Test-DiskBenchmark {
    <#
    .SYNOPSIS
        Disk I/O benchmark for sequential and random read/write
    #>
    param([string]$TestPath = $env:TEMP)
    
    Write-Host "[DISK] Running disk benchmark..." -ForegroundColor Cyan
    
    $results = @{
        SequentialRead = 0
        SequentialWrite = 0
        RandomRead = 0
        RandomWrite = 0
        DiskType = "Unknown"
        Score = 0
    }
    
    $testFile = Join-Path $TestPath "tgf_benchmark_$([Guid]::NewGuid().ToString('N')).tmp"
    $testSize = 100MB
    $blockSize = 1MB
    
    try {
        # Detect disk type from system disk
        $diskInfo = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq 0 } | Select-Object -First 1
        $results.DiskType = if ($diskInfo.MediaType -eq "SSD") { "SSD" } elseif ($diskInfo.MediaType -eq "NVMe") { "NVMe" } else { "HDD" }
        
        # Sequential Write
        $data = New-Object byte[] $blockSize
        [System.Random]::new().NextBytes($data)
        
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        $fs = [System.IO.File]::Create($testFile)
        for ($i = 0; $i -lt ($testSize / $blockSize); $i++) {
            $fs.Write($data, 0, $data.Length)
        }
        $fs.Flush()
        $fs.Close()
        $stopwatch.Stop()
        
        $results.SequentialWrite = [Math]::Round(($testSize / 1MB) / ($stopwatch.ElapsedMilliseconds / 1000), 2)
        
        # Sequential Read
        $stopwatch.Restart()
        $fs = [System.IO.File]::OpenRead($testFile)
        $buffer = New-Object byte[] $blockSize
        while ($fs.Read($buffer, 0, $buffer.Length) -gt 0) { }
        $fs.Close()
        $stopwatch.Stop()
        
        $results.SequentialRead = [Math]::Round(($testSize / 1MB) / ($stopwatch.ElapsedMilliseconds / 1000), 2)
        
        # Random Read/Write (4KB blocks)
        $randomBlockSize = 4KB
        $randomOps = 1000
        
        # Random Write
        $fs = [System.IO.File]::Open($testFile, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Write)
        $smallData = New-Object byte[] $randomBlockSize
        [System.Random]::new().NextBytes($smallData)
        
        $stopwatch.Restart()
        for ($i = 0; $i -lt $randomOps; $i++) {
            $pos = Get-Random -Maximum ($testSize - $randomBlockSize)
            $fs.Seek($pos, [System.IO.SeekOrigin]::Begin) | Out-Null
            $fs.Write($smallData, 0, $smallData.Length)
        }
        $fs.Close()
        $stopwatch.Stop()
        
        $results.RandomWrite = [Math]::Round($randomOps / ($stopwatch.ElapsedMilliseconds / 1000))
        
        # Random Read
        $fs = [System.IO.File]::OpenRead($testFile)
        $stopwatch.Restart()
        for ($i = 0; $i -lt $randomOps; $i++) {
            $pos = Get-Random -Maximum ($testSize - $randomBlockSize)
            $fs.Seek($pos, [System.IO.SeekOrigin]::Begin) | Out-Null
            $fs.Read($smallData, 0, $smallData.Length) | Out-Null
        }
        $fs.Close()
        $stopwatch.Stop()
        
        $results.RandomRead = [Math]::Round($randomOps / ($stopwatch.ElapsedMilliseconds / 1000))
        
        # Calculate score
        $seqScore = ($results.SequentialRead + $results.SequentialWrite) * 2
        $randScore = ($results.RandomRead + $results.RandomWrite) / 10
        $results.Score = [Math]::Round($seqScore + $randScore)
        
    } catch {
        Write-Warning "Disk benchmark error: $_"
        $results.Score = 500
    } finally {
        if (Test-Path $testFile) { Remove-Item $testFile -Force -ErrorAction SilentlyContinue }
    }
    
    Write-Host "[DISK] SeqR: $($results.SequentialRead)MB/s | SeqW: $($results.SequentialWrite)MB/s | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region RAM Benchmark

function Test-RAMBenchmark {
    <#
    .SYNOPSIS
        RAM benchmark for bandwidth and latency
    #>
    
    Write-Host "[RAM] Running RAM benchmark..." -ForegroundColor Cyan
    
    $results = @{
        TotalRAM = 0
        Bandwidth = 0
        Latency = 0
        Score = 0
    }
    
    try {
        # Get current memory state
        $os = Get-CimInstance Win32_OperatingSystem
        $results.TotalRAM = [Math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
        
        # Memory bandwidth test
        $testSize = 100MB
        $data = New-Object byte[] $testSize
        $dest = New-Object byte[] $testSize
        
        # Fill with random data
        [System.Random]::new().NextBytes($data)
        
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        [Array]::Copy($data, $dest, $testSize)
        $stopwatch.Stop()
        
        $results.Bandwidth = [Math]::Round(($testSize / 1MB) / ($stopwatch.ElapsedMilliseconds / 1000), 2)
        
        # Latency test (random access)
        $iterations = 100000
        $stopwatch.Restart()
        for ($i = 0; $i -lt $iterations; $i++) {
            $pos = Get-Random -Maximum ($testSize - 1)
            $null = $data[$pos]  # Read access for latency test
        }
        $stopwatch.Stop()
        
        $results.Latency = [Math]::Round(($stopwatch.ElapsedMilliseconds * 1000000) / $iterations, 2)  # nanoseconds
        
        # Calculate score
        $bandwidthScore = $results.Bandwidth * 10
        $latencyScore = [Math]::Max(0, 1000 - ($results.Latency / 10))
        $ramSizeScore = [Math]::Min($results.TotalRAM * 50, 1600)  # Max 32GB bonus
        
        $results.Score = [Math]::Round($bandwidthScore + $latencyScore + $ramSizeScore)
        
    } catch {
        Write-Warning "RAM benchmark error: $_"
        $results.Score = 500
    }
    
    Write-Host "[RAM] Total: $($results.TotalRAM)GB | BW: $($results.Bandwidth)GB/s | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region Latency Benchmark

function Test-LatencyBenchmark {
    <#
    .SYNOPSIS
        System latency benchmark (DPC, Timer Resolution)
    #>
    
    Write-Host "[LATENCY] Running latency benchmark..." -ForegroundColor Cyan
    
    $results = @{
        TimerResolution = 0
        SchedulerLatency = 0
        Score = 0
    }
    
    try {
        # Timer Resolution
        Add-Type @"
using System;
using System.Runtime.InteropServices;
public class NtDll {
    [DllImport("ntdll.dll", SetLastError=true)]
    public static extern int NtQueryTimerResolution(out uint MinRes, out uint MaxRes, out uint CurRes);
}
"@
        
        $minRes = 0
        $maxRes = 0
        $curRes = 0
        [NtDll]::NtQueryTimerResolution([ref]$minRes, [ref]$maxRes, [ref]$curRes) | Out-Null
        
        $results.TimerResolution = [Math]::Round($curRes / 10000, 2)  # Convert to ms
        
        # Scheduler latency test
        $iterations = 1000
        $latencies = @()
        
        for ($i = 0; $i -lt $iterations; $i++) {
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            Start-Sleep -Milliseconds 1
            $sw.Stop()
            $latencies += $sw.Elapsed.TotalMilliseconds
        }
        
        $avgLatency = ($latencies | Measure-Object -Average).Average
        $results.SchedulerLatency = [Math]::Round($avgLatency, 3)
        
        # Calculate score (lower latency = higher score)
        $timerScore = [Math]::Max(0, 500 - ($results.TimerResolution * 300))
        $schedScore = [Math]::Max(0, 500 - (($results.SchedulerLatency - 1) * 100))
        
        $results.Score = [Math]::Round($timerScore + $schedScore)
        
    } catch {
        Write-Warning "Latency benchmark error: $_"
        $results.Score = 500
    }
    
    Write-Host "[LATENCY] Timer: $($results.TimerResolution)ms | Sched: $($results.SchedulerLatency)ms | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region Full Benchmark

function Start-TGFBenchmark {
    <#
    .SYNOPSIS
        Run complete system benchmark
    .PARAMETER Type
        Before, After, or Manual
    .PARAMETER SkipGPU
        Skip GPU benchmark (for headless systems)
    #>
    param(
        [ValidateSet("Before", "After", "Manual")]
        [string]$Type = "Manual",
        [switch]$SkipGPU
    )
    
    Initialize-BenchmarkEnvironment
    
    Write-Host "`n========================================" -ForegroundColor Magenta
    Write-Host "   TGF5 System Benchmark - $Type" -ForegroundColor Magenta
    Write-Host "========================================`n" -ForegroundColor Magenta
    
    $sysInfo = Get-TGFSystemInfo
    
    # Run all benchmarks
    $cpuResult = Test-CPUBenchmark
    $gpuResult = if (-not $SkipGPU) { Test-GPUBenchmark } else { @{ Score = 0 } }
    $diskResult = Test-DiskBenchmark
    $ramResult = Test-RAMBenchmark
    $latencyResult = Test-LatencyBenchmark
    
    # Calculate total score - ensure all values are numbers not arrays
    $cpuScore = if ($cpuResult.Score -is [array]) { $cpuResult.Score[0] } else { [int]$cpuResult.Score }
    $gpuScore = if ($gpuResult.Score -is [array]) { $gpuResult.Score[0] } else { [int]$gpuResult.Score }
    $diskScore = if ($diskResult.Score -is [array]) { $diskResult.Score[0] } else { [int]$diskResult.Score }
    $ramScore = if ($ramResult.Score -is [array]) { $ramResult.Score[0] } else { [int]$ramResult.Score }
    $latencyScore = if ($latencyResult.Score -is [array]) { $latencyResult.Score[0] } else { [int]$latencyResult.Score }
    $totalScore = $cpuScore + $gpuScore + $diskScore + $ramScore + $latencyScore
    
    # Get applied tweaks if this is an "After" benchmark
    $appliedTweaks = @()
    if ($Type -eq "After") {
        $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal.jsonl"
        if (Test-Path $journalPath) {
            $appliedTweaks = Get-Content $journalPath | 
                ForEach-Object { ($_ | ConvertFrom-Json).TweakId } | 
                Select-Object -Unique
        }
    }
    
    # Create result object
    $result = @{
        Id = [Guid]::NewGuid().ToString()
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Type = $Type
        SystemInfo = @{
            OS = $sysInfo.OSName
            CPU = $sysInfo.CPU
            GPU = $sysInfo.GPU
            RAM = "$($sysInfo.RAM) GB"
            Build = $sysInfo.OSBuild
        }
        Scores = @{
            CPU = $cpuResult.Score
            GPU = $gpuResult.Score
            Disk = $diskResult.Score
            RAM = $ramResult.Score
            Latency = $latencyResult.Score
        }
        Details = @{
            CPU = $cpuResult
            GPU = $gpuResult
            Disk = $diskResult
            RAM = $ramResult
            Latency = $latencyResult
        }
        TotalScore = $totalScore
        AppliedTweaks = $appliedTweaks
        ProfileName = ""
    }
    
    # Save result
    $resultFile = Join-Path $script:BenchmarkConfig.ResultsPath "benchmark_$($Type.ToLower())_$(Get-Date -Format 'yyyyMMdd_HHmmss').json"
    $result | ConvertTo-Json -Depth 10 | Set-Content $resultFile -Encoding UTF8
    
    Write-Host "`n========================================" -ForegroundColor Magenta
    Write-Host "   TOTAL SCORE: $totalScore" -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Magenta
    Write-Host "CPU:     $($cpuResult.Score)" -ForegroundColor White
    Write-Host "GPU:     $($gpuResult.Score)" -ForegroundColor White
    Write-Host "Disk:    $($diskResult.Score)" -ForegroundColor White
    Write-Host "RAM:     $($ramResult.Score)" -ForegroundColor White
    Write-Host "Latency: $($latencyResult.Score)" -ForegroundColor White
    Write-Host "========================================`n" -ForegroundColor Magenta
    
    return $result
}

#endregion

#region Comparison

function Compare-TGFBenchmarks {
    <#
    .SYNOPSIS
        Compare before and after benchmark results
    #>
    
    $resultsPath = $script:BenchmarkConfig.ResultsPath
    
    $beforeFiles = Get-ChildItem $resultsPath -Filter "benchmark_before_*.json" | Sort-Object LastWriteTime -Descending
    $afterFiles = Get-ChildItem $resultsPath -Filter "benchmark_after_*.json" | Sort-Object LastWriteTime -Descending
    
    if ($beforeFiles.Count -eq 0) {
        return @{ Success = $false; Message = "No 'Before' benchmark found. Run a benchmark with -Type Before first." }
    }
    if ($afterFiles.Count -eq 0) {
        return @{ Success = $false; Message = "No 'After' benchmark found. Run a benchmark with -Type After first." }
    }
    
    $before = Get-Content $beforeFiles[0].FullName -Raw | ConvertFrom-Json
    $after = Get-Content $afterFiles[0].FullName -Raw | ConvertFrom-Json
    
    $comparison = @{
        Before = $before
        After = $after
        Improvements = @{
            CPU = $after.Scores.CPU - $before.Scores.CPU
            GPU = $after.Scores.GPU - $before.Scores.GPU
            Disk = $after.Scores.Disk - $before.Scores.Disk
            RAM = $after.Scores.RAM - $before.Scores.RAM
            Latency = $after.Scores.Latency - $before.Scores.Latency
            Total = $after.TotalScore - $before.TotalScore
        }
        PercentChange = @{
            CPU = if ($before.Scores.CPU -gt 0) { [Math]::Round((($after.Scores.CPU - $before.Scores.CPU) / $before.Scores.CPU) * 100, 1) } else { 0 }
            GPU = if ($before.Scores.GPU -gt 0) { [Math]::Round((($after.Scores.GPU - $before.Scores.GPU) / $before.Scores.GPU) * 100, 1) } else { 0 }
            Disk = if ($before.Scores.Disk -gt 0) { [Math]::Round((($after.Scores.Disk - $before.Scores.Disk) / $before.Scores.Disk) * 100, 1) } else { 0 }
            RAM = if ($before.Scores.RAM -gt 0) { [Math]::Round((($after.Scores.RAM - $before.Scores.RAM) / $before.Scores.RAM) * 100, 1) } else { 0 }
            Latency = if ($before.Scores.Latency -gt 0) { [Math]::Round((($after.Scores.Latency - $before.Scores.Latency) / $before.Scores.Latency) * 100, 1) } else { 0 }
            Total = if ($before.TotalScore -gt 0) { [Math]::Round((($after.TotalScore - $before.TotalScore) / $before.TotalScore) * 100, 1) } else { 0 }
        }
        Success = $true
    }
    
    return $comparison
}

#endregion

#region Leaderboard

function Get-TGFLeaderboard {
    <#
    .SYNOPSIS
        Fetch leaderboard from FTP/CDN - scans all benchmark files
        Each hardware ID only appears once (latest entry)
    #>
    param(
        [int]$Top = 50,
        [ValidateSet("Total", "Delta", "CPU", "GPU", "Disk", "RAM", "Latency")]
        [string]$SortBy = "Total"
    )
    
    $entriesHash = @{}  # Use hashtable to ensure one entry per hardware ID
    
    try {
        # List files via FTP (deobfuscate credentials)
        $ftpHost = & $script:BenchmarkConfig.FtpHost
        $ftpUser = & $script:BenchmarkConfig.FtpUser
        $ftpPass = & $script:BenchmarkConfig.FtpPass
        $ftpPath = "/Download/Tweaks/TuningPack5/leaderboard/"
        
        Write-Host "[Leaderboard] Connecting to FTP..." -ForegroundColor Cyan
        
        $ftpRequest = [System.Net.FtpWebRequest]::Create("ftp://$ftpHost$ftpPath")
        $ftpRequest.Method = [System.Net.WebRequestMethods+Ftp]::ListDirectory
        $ftpRequest.Credentials = New-Object System.Net.NetworkCredential($ftpUser, $ftpPass)
        $ftpRequest.UsePassive = $true
        $ftpRequest.KeepAlive = $false
        
        $response = $ftpRequest.GetResponse()
        $reader = New-Object System.IO.StreamReader($response.GetResponseStream())
        $allFiles = $reader.ReadToEnd()
        $reader.Close()
        $response.Close()
        
        Write-Host "[Leaderboard] Files found: $allFiles" -ForegroundColor Gray
        
        $fileList = $allFiles -split "`r?`n" | Where-Object { $_ -match "benchmark_.*\.json$" -or $_ -match "\.json$" }
        
        Write-Host "[Leaderboard] Benchmark files: $($fileList.Count)" -ForegroundColor Cyan
        
        # Download each benchmark file via HTTPS
        foreach ($file in $fileList) {
            $fileName = $file.Trim()
            if (-not $fileName -or $fileName -notmatch "\.json$") { continue }
            
            try {
                $fileUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5/leaderboard/$fileName"
                Write-Host "[Leaderboard] Fetching: $fileUrl" -ForegroundColor Gray
                $entry = Invoke-TGFWebRequest -Uri $fileUrl -TimeoutSec 10 -MaxRetries 1
                
                if (-not $entry.hardwareId) { continue }
                
                # Calculate delta if both before and after exist
                $deltaScore = 0
                $hasDelta = $false
                if ($entry.beforeScore -gt 0 -and $entry.afterScore -gt 0) {
                    $deltaScore = $entry.afterScore - $entry.beforeScore
                    $hasDelta = $true
                }
                
                # Only keep latest entry per hardware ID (overwrites older)
                $entriesHash[$entry.hardwareId] = @{
                    id = $entry.hardwareId
                    nickname = $entry.nickname
                    totalScore = [int]$entry.totalScore
                    beforeScore = [int]$entry.beforeScore
                    afterScore = [int]$entry.afterScore
                    deltaScore = $deltaScore
                    hasDelta = $hasDelta
                    systemInfo = $entry.systemInfo
                    appliedTweaks = $entry.appliedTweaks
                    shareTweaks = $entry.shareTweaks
                    timestamp = $entry.timestamp
                }
                
                Write-Host "[Leaderboard] Added: $($entry.nickname) - $($entry.totalScore)" -ForegroundColor Green
            } catch {
                Write-Warning "Failed to fetch $fileName : $_"
            }
        }
        
        # Convert hashtable to array
        $entries = @($entriesHash.Values)
        
        Write-Host "[Leaderboard] Total unique entries: $($entries.Count)" -ForegroundColor Cyan
        
        # Sort entries
        switch ($SortBy) {
            "Delta" { $entries = $entries | Where-Object { $_.hasDelta } | Sort-Object -Property deltaScore -Descending }
            default { $entries = $entries | Sort-Object -Property totalScore -Descending }
        }
        
        # Take top N
        $entries = @($entries | Select-Object -First $Top)
        
        # Add ranks and awards
        $rank = 1
        foreach ($entry in $entries) {
            $entry.rank = $rank
            $entry.award = Get-TGFBenchmarkAward -Rank $rank -HasDelta $entry.hasDelta -DeltaScore $entry.deltaScore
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
        Submit benchmark result to leaderboard via FTP
    #>
    param(
        [Parameter(Mandatory)]
        [hashtable]$BenchmarkResult,
        [string]$Nickname,
        [switch]$ShareTweaks
    )
    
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
    
    # Calculate delta
    $deltaScore = 0
    if ($existingScores.beforeScore -gt 0 -and $existingScores.afterScore -gt 0) {
        $deltaScore = $existingScores.afterScore - $existingScores.beforeScore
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
        deltaScore = $deltaScore
        appliedTweaks = if ($ShareTweaks) { $BenchmarkResult.AppliedTweaks } else { @() }
        shareTweaks = $ShareTweaks.IsPresent
        version = "5.0.0"
    }
    
    try {
        # Save locally first (always works)
        $localPath = Join-Path $script:BenchmarkConfig.ResultsPath "my_score.json"
        $submission | ConvertTo-Json -Depth 10 | Set-Content $localPath -Encoding UTF8
        
        # Save nickname for future uploads
        Set-TGFBenchmarkNickname -Nickname $Nickname | Out-Null
        
        # Try FTP Upload (deobfuscate credentials)
        $ftpHost = & $script:BenchmarkConfig.FtpHost
        $ftpUser = & $script:BenchmarkConfig.FtpUser
        $ftpPass = & $script:BenchmarkConfig.FtpPass
        
        # Upload directly to leaderboard folder (simpler path)
        $ftpUri = "ftp://$ftpHost/Download/Tweaks/TuningPack5/leaderboard/benchmark_$hardwareId.json"
        
        try {
            $ftpRequest = [System.Net.FtpWebRequest]::Create($ftpUri)
            $ftpRequest.Method = [System.Net.WebRequestMethods+Ftp]::UploadFile
            $ftpRequest.Credentials = New-Object System.Net.NetworkCredential($ftpUser, $ftpPass)
            $ftpRequest.UseBinary = $true
            $ftpRequest.UsePassive = $true
            $ftpRequest.KeepAlive = $false
            
            $jsonBytes = [System.Text.Encoding]::UTF8.GetBytes(($submission | ConvertTo-Json -Depth 10))
            $ftpRequest.ContentLength = $jsonBytes.Length
            
            $requestStream = $ftpRequest.GetRequestStream()
            $requestStream.Write($jsonBytes, 0, $jsonBytes.Length)
            $requestStream.Close()
            
            $response = $ftpRequest.GetResponse()
            Write-Host "FTP Upload successful: $($response.StatusDescription)" -ForegroundColor Green
            $response.Close()
            
            # Now update the central leaderboard.json
            try {
                # Download current leaderboard
                $lbUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5/leaderboard.json"
                $lbResp = Invoke-WebRequest -Uri $lbUrl -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
                $lbData = $lbResp.Content | ConvertFrom-Json
                
                # Get or create entries array
                $entries = @()
                if ($lbData.entries) { $entries = @($lbData.entries) }
                
                # Create new entry for leaderboard
                # Get CPU/GPU from result or fetch fresh if missing
                $cpuName = $BenchmarkResult.SystemInfo.CPU
                $gpuName = $BenchmarkResult.SystemInfo.GPU
                if (-not $cpuName -or -not $gpuName) {
                    try {
                        $freshInfo = Get-TGFSystemInfo
                        if (-not $cpuName) { $cpuName = $freshInfo.CPU }
                        if (-not $gpuName) { $gpuName = $freshInfo.GPU }
                    } catch { }
                }
                
                $newEntry = @{
                    nickname = $Nickname
                    score = $BenchmarkResult.TotalScore
                    cpu = $cpuName
                    gpu = $gpuName
                    tweaks = if ($ShareTweaks -and $BenchmarkResult.AppliedTweaks) { $BenchmarkResult.AppliedTweaks.Count } else { 0 }
                    date = (Get-Date).ToString("yyyy-MM-dd")
                    hardwareId = $hardwareId
                }
                
                # Remove existing entry for this hardware ID (update instead of duplicate)
                $entries = @($entries | Where-Object { $_.hardwareId -ne $hardwareId })
                
                # Add new entry
                $entries += $newEntry
                
                # Sort by score descending and keep top 100
                $entries = @($entries | Sort-Object -Property { if ($_.score) { [int]$_.score } else { 0 } } -Descending | Select-Object -First 100)
                
                # Create updated leaderboard
                $updatedLB = @{ entries = $entries }
                $lbJson = $updatedLB | ConvertTo-Json -Depth 10
                
                # Upload updated leaderboard.json
                $lbFtpUri = "ftp://$ftpHost/Download/Tweaks/TuningPack5/leaderboard.json"
                $lbRequest = [System.Net.FtpWebRequest]::Create($lbFtpUri)
                $lbRequest.Method = [System.Net.WebRequestMethods+Ftp]::UploadFile
                $lbRequest.Credentials = New-Object System.Net.NetworkCredential($ftpUser, $ftpPass)
                $lbRequest.UseBinary = $true
                $lbRequest.UsePassive = $true
                $lbRequest.KeepAlive = $false
                
                $lbBytes = [System.Text.Encoding]::UTF8.GetBytes($lbJson)
                $lbRequest.ContentLength = $lbBytes.Length
                
                $lbStream = $lbRequest.GetRequestStream()
                $lbStream.Write($lbBytes, 0, $lbBytes.Length)
                $lbStream.Close()
                
                $lbResponse = $lbRequest.GetResponse()
                Write-Host "Leaderboard updated: $($lbResponse.StatusDescription)" -ForegroundColor Green
                $lbResponse.Close()
            } catch {
                Write-Warning "Could not update central leaderboard: $_"
            }
            
            return @{ 
                Success = $true
                Rank = "Uploaded!"
                Message = "Score uploaded successfully!"
                HardwareId = $hardwareId
            }
        } catch {
            Write-Warning "FTP Upload failed: $_ - Score saved locally instead"
            return @{ 
                Success = $true
                Rank = "Local"
                Message = "Score saved locally (FTP unavailable)"
                HardwareId = $hardwareId
                LocalOnly = $true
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
Initialize-BenchmarkEnvironment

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
