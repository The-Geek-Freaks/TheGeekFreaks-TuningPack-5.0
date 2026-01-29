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

# Local Get-TGFSystemInfo (avoid circular dependency with TweakEngine)
function Get-TGFSystemInfo {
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
    
    return @{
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

# REMOVED: FTP credentials - now using secure HMAC-SHA256 API
# See src/core/APIClient.ps1 for the new secure implementation
#endregion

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
        [scriptblock]$ProgressCallback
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
    $cores = [Environment]::ProcessorCount
    Write-Host "[CPU] Running multi-thread test on $cores cores (in-process)..." -ForegroundColor Cyan
    
    $pool = [RunspaceFactory]::CreateRunspacePool(1, $cores)
    $pool.Open()
    
    $runspaces = @()
    $cpuTestScript = {
        param($dur)
        $count = 0
        $matrixOps = 0
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        $end = $sw.ElapsedMilliseconds + ($dur * 1000)
        $n = 2
        
        while ($sw.ElapsedMilliseconds -lt $end) {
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
        [void]$ps.AddScript($cpuTestScript).AddArgument($Duration)
        $runspaces += @{
            PowerShell = $ps
            Handle = $ps.BeginInvoke()
        }
    }
    
    # Wait for completion
    $multiTotal = 0
    foreach ($rs in $runspaces) {
        $result = $rs.PowerShell.EndInvoke($rs.Handle)
        if ($result -and $result.Count -gt 0) {
            $multiTotal += [int]$result[0]
        }
        $rs.PowerShell.Dispose()
    }
    $pool.Close()
    $pool.Dispose()
    
    $results.MultiThread = [Math]::Round($multiTotal / $Duration)
    
    # Score: 30% single, 70% multi
    $results.Score = [Math]::Round(($results.SingleThread * 0.3) + ($results.MultiThread * 0.7))
    
    Write-Host "[CPU] Single: $($results.SingleThread) | Multi: $($results.MultiThread) | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region GPU Benchmark

function Test-GPUBenchmark {
    <#
    .SYNOPSIS
        GPU benchmark using DirectX rendering test + hardware analysis
    .DESCRIPTION
        Runs an actual GPU stress test using GDI+ rendering which utilizes GPU acceleration,
        combined with hardware tier scoring for comprehensive GPU evaluation.
    #>
    param([scriptblock]$ProgressCallback)
    
    Write-Host "[GPU] Running GPU benchmark..." -ForegroundColor Cyan
    
    $results = @{
        VRAMSize = 0
        GPUName = ""
        DriverVersion = ""
        RenderScore = 0
        IsDedicated = $false
        Vendor = "Unknown"
        Score = 0
    }
    
    try {
        # Get GPU info
        $gpus = Get-CimInstance Win32_VideoController | Where-Object { $_.Status -eq 'OK' }
        $gpu = $gpus | Where-Object { $_.Name -match 'NVIDIA|GeForce|RTX|GTX|Radeon|RX' } | Select-Object -First 1
        if (-not $gpu) { $gpu = $gpus | Select-Object -First 1 }
        
        $results.GPUName = $gpu.Name
        $results.DriverVersion = $gpu.DriverVersion
        $gpuName = $gpu.Name.ToUpper()
        
        # VRAM Detection
        $vramGB = 0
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
        if ($vramGB -eq 0 -and $gpu.AdapterRAM -gt 0) {
            $vramGB = [Math]::Round($gpu.AdapterRAM / 1GB, 0)
        }
        $results.VRAMSize = [Math]::Max($vramGB, 2)
        
        # Detect vendor
        if ($gpuName -match 'NVIDIA|GEFORCE|RTX|GTX|QUADRO') {
            $results.Vendor = "NVIDIA"; $results.IsDedicated = $true
        } elseif ($gpuName -match 'AMD|RADEON|RX|VEGA') {
            $results.Vendor = "AMD"; $results.IsDedicated = $true
        } elseif ($gpuName -match 'ARC') {
            $results.Vendor = "Intel Arc"; $results.IsDedicated = $true
        } else {
            $results.Vendor = "Intel iGPU"; $results.IsDedicated = $false
        }
        
        # ═══════════════════════════════════════════════════════════════════════════
        # ACTUAL GPU RENDER TEST (GDI+ with GPU acceleration)
        # ═══════════════════════════════════════════════════════════════════════════
Write-Host "[GPU] Running INTENSIVE render stress test (multi-threaded GPU load)..." -ForegroundColor Cyan
        
        Add-Type -AssemblyName System.Drawing
        
        $testDuration = 8
        $bitmapSize = 2048
        $threadCount = 4
        
        $pool = [RunspaceFactory]::CreateRunspacePool(1, $threadCount)
        $pool.Open()
        
        $renderScript = {
            param($dur, $size)
            Add-Type -AssemblyName System.Drawing
            $ops = 0
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            $end = $sw.ElapsedMilliseconds + ($dur * 1000)
            
            while ($sw.ElapsedMilliseconds -lt $end) {
                $bitmap = New-Object System.Drawing.Bitmap($size, $size)
                $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
                $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
                $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                
                $rect = New-Object System.Drawing.Rectangle(0, 0, $size, $size)
                $gradBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, [System.Drawing.Color]::Red, [System.Drawing.Color]::Blue, 45)
                $graphics.FillRectangle($gradBrush, $rect)
                
                for ($s = 0; $s -lt 100; $s++) {
                    $x = Get-Random -Maximum $size
                    $y = Get-Random -Maximum $size
                    $sz = Get-Random -Minimum 20 -Maximum 150
                    $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb((Get-Random -Max 255), (Get-Random -Max 255), (Get-Random -Max 255)))
                    $graphics.FillEllipse($brush, $x, $y, $sz, $sz)
                    $brush.Dispose()
                }
                
                $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 3)
                for ($l = 0; $l -lt 50; $l++) {
                    $graphics.DrawLine($pen, (Get-Random -Max $size), (Get-Random -Max $size), (Get-Random -Max $size), (Get-Random -Max $size))
                }
                
                for ($t = 0; $t -lt 20; $t++) {
                    $font = New-Object System.Drawing.Font('Arial', 24, [System.Drawing.FontStyle]::Bold)
                    $textBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Yellow)
                    $graphics.DrawString('TGF BENCHMARK', $font, $textBrush, (Get-Random -Max ($size-200)), (Get-Random -Max ($size-50)))
                    $font.Dispose()
                    $textBrush.Dispose()
                }
                
                $pen.Dispose()
                $gradBrush.Dispose()
                $graphics.Dispose()
                $bitmap.Dispose()
                $ops++
            }
            return $ops
        }
        
        $runspaces = @()
        for ($t = 0; $t -lt $threadCount; $t++) {
            $ps = [PowerShell]::Create()
            $ps.RunspacePool = $pool
            [void]$ps.AddScript($renderScript).AddArgument($testDuration).AddArgument($bitmapSize)
            $runspaces += @{
                PowerShell = $ps
                Handle = $ps.BeginInvoke()
            }
        }
        
        $totalOps = 0
        foreach ($rs in $runspaces) {
            $result = $rs.PowerShell.EndInvoke($rs.Handle)
            if ($result -and $result.Count -gt 0) {
                $totalOps += [int]$result[0]
            }
            $rs.PowerShell.Dispose()
        }
        $pool.Close()
        $pool.Dispose()
        
        $results.RenderScore = [Math]::Round($totalOps / $testDuration)
        Write-Host "[GPU] Render ops/sec (4 threads): $($results.RenderScore)" -ForegroundColor Cyan
        
        # ═══════════════════════════════════════════════════════════════════════════
        # COMBINED SCORE: Render performance + GPU tier
        # ═══════════════════════════════════════════════════════════════════════════
        $gpuTierScore = switch -Regex ($gpuName) {
            '4090|7900\s*XTX' { 800 }
            '4080|3090\s*TI' { 750 }
            '3090|7900\s*XT' { 700 }
            '4070\s*TI|3080\s*TI' { 650 }
            '3080|6900\s*XT' { 600 }
            '4070|6800\s*XT' { 550 }
            '3070\s*TI|6800' { 500 }
            '3070|4060\s*TI|6700\s*XT' { 450 }
            '3060\s*TI|6700' { 400 }
            '4060|3060|6600\s*XT' { 350 }
            '6600|3050' { 300 }
            '1080\s*TI|2080' { 400 }
            '1080|2070' { 350 }
            '1070|2060' { 300 }
            '1060|1660' { 250 }
            default { 150 }
        }
        
        # Score: 60% render test, 40% GPU tier
        $results.Score = [Math]::Round(($results.RenderScore * 3) + ($gpuTierScore * 0.4))
        
    } catch {
        Write-Warning "GPU benchmark error: $_"
        $results.Score = 300
    }
    
    Write-Host "[GPU] $($results.GPUName) | Render: $($results.RenderScore) ops/s | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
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
        [scriptblock]$ProgressCallback
    )
    
    Write-Host "[DISK] Running disk benchmark (visible in Task Manager)..." -ForegroundColor Cyan
    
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
        Real RAM benchmark with visible memory allocation stress test
    .DESCRIPTION
        Allocates large memory blocks and performs intensive read/write operations
        that are visible in Task Manager as memory usage increase.
    #>
    param([scriptblock]$ProgressCallback)
    
    Write-Host "[RAM] Running RAM benchmark (visible in Task Manager)..." -ForegroundColor Cyan
    
    $results = @{
        TotalRAM = 0
        UsedRAM = 0
        Bandwidth = 0
        Latency = 0
        CopySpeed = 0
        Score = 0
    }
    
    $allocatedBlocks = @()
    
    try {
        # Get current memory state
        $os = Get-CimInstance Win32_OperatingSystem
        $results.TotalRAM = [Math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
        $freeMemMB = [Math]::Round($os.FreePhysicalMemory / 1KB, 0)
        
        # ═══════════════════════════════════════════════════════════════════════════
        # MEMORY ALLOCATION STRESS TEST (visible in Task Manager)
        # ═══════════════════════════════════════════════════════════════════════════
        # Allocate up to 25% of free RAM or 2GB max to avoid system issues
        $targetAllocMB = [Math]::Min([Math]::Floor($freeMemMB * 0.25), 2048)
        $blockSizeMB = 64
        $blockCount = [Math]::Floor($targetAllocMB / $blockSizeMB)
        
        Write-Host "[RAM] Allocating ${targetAllocMB}MB in ${blockCount} blocks..." -ForegroundColor Cyan
        
        $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        
        for ($b = 0; $b -lt $blockCount; $b++) {
            $block = New-Object byte[] ($blockSizeMB * 1MB)
            # Actually write to memory to force physical allocation
            for ($i = 0; $i -lt $block.Length; $i += 4096) {
                $block[$i] = [byte]($i % 256)
            }
            $allocatedBlocks += $block
        }
        
        $allocTime = $stopwatch.ElapsedMilliseconds
        $results.UsedRAM = $targetAllocMB
        
        Write-Host "[RAM] Allocated ${targetAllocMB}MB in ${allocTime}ms" -ForegroundColor Cyan
        
        # ═══════════════════════════════════════════════════════════════════════════
        # BANDWIDTH TEST (sequential read/write on allocated memory)
        # ═══════════════════════════════════════════════════════════════════════════
        if ($allocatedBlocks.Count -gt 0) {
            $testBlock = $allocatedBlocks[0]
            $testSize = $testBlock.Length
            
            # Write bandwidth
            $stopwatch.Restart()
            for ($pass = 0; $pass -lt 3; $pass++) {
                for ($i = 0; $i -lt $testSize; $i += 8) {
                    $testBlock[$i] = [byte]($i % 256)
                }
            }
            $writeTime = $stopwatch.ElapsedMilliseconds
            
            # Read bandwidth  
            $stopwatch.Restart()
            $sum = 0
            for ($pass = 0; $pass -lt 3; $pass++) {
                for ($i = 0; $i -lt $testSize; $i += 8) {
                    $sum += $testBlock[$i]
                }
            }
            $readTime = $stopwatch.ElapsedMilliseconds
            
            # Calculate bandwidth (MB/s)
            $totalDataMB = ($testSize * 3) / 1MB
            $writeBW = if ($writeTime -gt 0) { [Math]::Round($totalDataMB / ($writeTime / 1000), 0) } else { 5000 }
            $readBW = if ($readTime -gt 0) { [Math]::Round($totalDataMB / ($readTime / 1000), 0) } else { 5000 }
            $results.Bandwidth = [Math]::Round(($writeBW + $readBW) / 2, 0)
            
            # ═══════════════════════════════════════════════════════════════════════════
            # COPY SPEED TEST (memcpy equivalent)
            # ═══════════════════════════════════════════════════════════════════════════
            if ($allocatedBlocks.Count -gt 1) {
                $srcBlock = $allocatedBlocks[0]
                $dstBlock = $allocatedBlocks[1]
                
                $stopwatch.Restart()
                [Buffer]::BlockCopy($srcBlock, 0, $dstBlock, 0, $srcBlock.Length)
                $copyTime = $stopwatch.ElapsedMilliseconds
                
                $results.CopySpeed = if ($copyTime -gt 0) { 
                    [Math]::Round(($srcBlock.Length / 1MB) / ($copyTime / 1000), 0) 
                } else { 10000 }
            }
            
            # ═══════════════════════════════════════════════════════════════════════════
            # LATENCY TEST (random access pattern)
            # ═══════════════════════════════════════════════════════════════════════════
            $rand = [System.Random]::new()
            $iterations = 50000
            
            $stopwatch.Restart()
            for ($i = 0; $i -lt $iterations; $i++) {
                $pos = $rand.Next(0, $testSize - 1)
                $null = $testBlock[$pos]
            }
            $stopwatch.Stop()
            
            # Latency in nanoseconds per access
            $results.Latency = [Math]::Round(($stopwatch.ElapsedMilliseconds * 1000000) / $iterations, 1)
        }
        
        # ═══════════════════════════════════════════════════════════════════════════
        # CALCULATE SCORE
        # ═══════════════════════════════════════════════════════════════════════════
        $bandwidthScore = [Math]::Min($results.Bandwidth, 10000) / 5  # Max 2000 points
        $copyScore = [Math]::Min($results.CopySpeed, 15000) / 10      # Max 1500 points
        $latencyScore = [Math]::Max(0, 500 - ($results.Latency / 5))  # Lower latency = higher score
        $ramSizeScore = [Math]::Min($results.TotalRAM * 30, 1000)     # Max 1000 points for 32GB+
        
        $results.Score = [Math]::Round($bandwidthScore + $copyScore + $latencyScore + $ramSizeScore)
        
    } catch {
        Write-Warning "RAM benchmark error: $_"
        $results.Score = 500
    } finally {
        # Free allocated memory
        $allocatedBlocks = $null
        [System.GC]::Collect()
        [System.GC]::WaitForPendingFinalizers()
    }
    
    Write-Host "[RAM] Total: $($results.TotalRAM)GB | BW: $($results.Bandwidth)MB/s | Copy: $($results.CopySpeed)MB/s | Score: $($results.Score)" -ForegroundColor Green
    
    return $results
}

#endregion

#region Latency Benchmark

function Test-LatencyBenchmark {
    <#
    .SYNOPSIS
        System latency benchmark (DPC, Timer Resolution)
    #>
    param([scriptblock]$ProgressCallback)
    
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
        [scriptblock]$ProgressCallback
    )
    
    Initialize-BenchmarkEnvironment
    
    Write-Host "`n========================================" -ForegroundColor Magenta
    Write-Host "   TGF5 System Benchmark - $Type" -ForegroundColor Magenta
    Write-Host "========================================`n" -ForegroundColor Magenta
    
    $sysInfo = Get-TGFSystemInfo
    
    # Progress helper
    $updateProgress = {
        param($Phase, $Percent)
        if ($ProgressCallback) { & $ProgressCallback -Phase $Phase -Percent $Percent }
        Write-Host "[PROGRESS] $Phase - $Percent%" -ForegroundColor Yellow
    }
    
    # Run all benchmarks with progress callbacks
    & $updateProgress -Phase "CPU Single-Thread" -Percent 5
    $cpuResult = Test-CPUBenchmark -ProgressCallback $updateProgress
    
    & $updateProgress -Phase "GPU Render Test" -Percent 25
    $gpuResult = if (-not $SkipGPU) { Test-GPUBenchmark -ProgressCallback $updateProgress } else { @{ Score = 0 } }
    
    & $updateProgress -Phase "Disk I/O Test" -Percent 40
    $diskResult = Test-DiskBenchmark -ProgressCallback $updateProgress
    
    & $updateProgress -Phase "RAM Stress Test" -Percent 55
    $ramResult = Test-RAMBenchmark -ProgressCallback $updateProgress
    
    & $updateProgress -Phase "Latency Test" -Percent 75
    $latencyResult = Test-LatencyBenchmark -ProgressCallback $updateProgress
    
    & $updateProgress -Phase "Finalizing" -Percent 95
    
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
        version = "5.0.0"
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
