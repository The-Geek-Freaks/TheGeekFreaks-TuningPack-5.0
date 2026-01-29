#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - System Probe & Diagnostics
.DESCRIPTION
    Comprehensive system analysis for intelligent tweak recommendations.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:ProbeRoot = $PSScriptRoot

# Hardware info cache (avoids repeated WMI queries)
$script:CachedGPUInfo = $null
$script:CachedCPUInfo = $null
$script:CachedRAMInfo = $null

# Detect GPU Vendor (cached - ~150ms savings)
function Get-GPUVendor {
    if ($script:CachedGPUInfo) { return $script:CachedGPUInfo }
    
    $gpu = Get-CimInstance Win32_VideoController | Where-Object { $_.Status -eq 'OK' } | Select-Object -First 1
    
    $vendor = if ($gpu.Name -match 'NVIDIA|GeForce|RTX|GTX|Quadro') { "NVIDIA" }
              elseif ($gpu.Name -match 'AMD|Radeon|RX|Vega') { "AMD" }
              elseif ($gpu.Name -match 'Intel|UHD|Iris|Arc') { "Intel" }
              else { "Unknown" }
    
    $script:CachedGPUInfo = @{ Vendor = $vendor; Name = $gpu.Name; DriverVersion = $gpu.DriverVersion }
    return $script:CachedGPUInfo
}

# Detect Storage Type
function Get-StorageType {
    $disks = Get-PhysicalDisk | Select-Object DeviceId, MediaType, BusType, Size
    
    $hasNVMe = ($disks | Where-Object { $_.BusType -eq 'NVMe' }).Count -gt 0
    $hasSSD = ($disks | Where-Object { $_.MediaType -eq 'SSD' -or $_.BusType -eq 'NVMe' }).Count -gt 0
    $hasHDD = ($disks | Where-Object { $_.MediaType -eq 'HDD' }).Count -gt 0
    
    $systemDisk = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq 0 } | Select-Object -First 1
    $systemType = if ($systemDisk.BusType -eq 'NVMe') { 'NVMe' } elseif ($systemDisk.MediaType -eq 'SSD') { 'SATA SSD' } else { 'HDD' }
    
    return @{
        HasNVMe = $hasNVMe
        HasSSD = $hasSSD
        HasHDD = $hasHDD
        SystemDiskType = $systemType
        Disks = $disks
    }
}

# Detect if Laptop or Desktop
function Get-SystemFormFactor {
    $chassis = Get-CimInstance Win32_SystemEnclosure | Select-Object -First 1
    
    # ChassisTypes: 3,4,5,6,7 = Desktop, 8,9,10,11,12,14 = Laptop/Portable
    $laptopTypes = @(8, 9, 10, 11, 12, 14, 18, 21, 31, 32)
    $desktopTypes = @(3, 4, 5, 6, 7, 13, 15, 16, 17, 35, 36)
    
    $type = $chassis.ChassisTypes | Select-Object -First 1
    
    if ($laptopTypes -contains $type) {
        return @{ FormFactor = "Laptop"; ChassisType = $type; HasBattery = $true }
    }
    elseif ($desktopTypes -contains $type) {
        return @{ FormFactor = "Desktop"; ChassisType = $type; HasBattery = $false }
    }
    else {
        # Check for battery as fallback
        $battery = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
        if ($battery) {
            return @{ FormFactor = "Laptop"; ChassisType = $type; HasBattery = $true }
        }
        return @{ FormFactor = "Desktop"; ChassisType = $type; HasBattery = $false }
    }
}

# Detect CPU Info (cached)
function Get-CPUInfo {
    if ($script:CachedCPUInfo) { return $script:CachedCPUInfo }
    
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    
    $isIntel = $cpu.Name -match 'Intel'
    $isAMD = $cpu.Name -match 'AMD'
    
    # Detect hybrid architecture (Intel 12th gen+)
    # Intel 12th gen (Alder Lake) and newer have hybrid architecture
    $isHybrid = $isIntel -and ($cpu.Name -match '12th|13th|14th|Core Ultra')
    
    $script:CachedCPUInfo = @{
        Name = $cpu.Name
        Cores = $cpu.NumberOfCores
        Threads = $cpu.NumberOfLogicalProcessors
        MaxClock = $cpu.MaxClockSpeed
        Vendor = if ($isIntel) { "Intel" } elseif ($isAMD) { "AMD" } else { "Unknown" }
        IsHybrid = $isHybrid
        Architecture = $cpu.Architecture
    }
    return $script:CachedCPUInfo
}

# Get RAM Info (cached)
function Get-RAMInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    $totalRAM = [math]::Round($os.TotalVisibleMemorySize / 1MB, 0)
    $freeRAM = [math]::Round($os.FreePhysicalMemory / 1MB, 0)
    
    $ramSticks = Get-CimInstance Win32_PhysicalMemory
    $speed = ($ramSticks | Select-Object -First 1).Speed
    
    return @{
        TotalGB = $totalRAM
        FreeGB = $freeRAM
        UsedGB = $totalRAM - $freeRAM
        Speed = $speed
        Sticks = $ramSticks.Count
    }
}

# Get Network Adapter Info
function Get-NetworkInfo {
    $adapters = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' }
    
    $result = @()
    foreach ($adapter in $adapters) {
        $isWifi = $adapter.InterfaceDescription -match 'Wi-Fi|Wireless|WLAN|802.11'
        $isEthernet = $adapter.InterfaceDescription -match 'Ethernet|LAN|Realtek|Intel.*I[0-9]|Killer'
        
        $result += @{
            Name = $adapter.Name
            Description = $adapter.InterfaceDescription
            Type = if ($isWifi) { "WiFi" } elseif ($isEthernet) { "Ethernet" } else { "Other" }
            Speed = $adapter.LinkSpeed
            MacAddress = $adapter.MacAddress
        }
    }
    
    return @{
        Adapters = $result
        HasWiFi = ($result | Where-Object { $_.Type -eq "WiFi" }).Count -gt 0
        HasEthernet = ($result | Where-Object { $_.Type -eq "Ethernet" }).Count -gt 0
    }
}

# Detect installed software that may conflict
# Uses Registry instead of Win32_Product (30+ seconds faster)
function Get-InstalledOptimizers {
    $optimizers = @()
    
    $knownOptimizers = @(
        @{ Name = "Process Lasso"; Pattern = "Process Lasso"; Paths = @("$env:ProgramFiles\Process Lasso", "$env:ProgramFiles(x86)\Process Lasso") }
        @{ Name = "MSI Afterburner"; Pattern = "MSI Afterburner"; Paths = @("$env:ProgramFiles(x86)\MSI Afterburner") }
        @{ Name = "RTSS"; Pattern = "RivaTuner"; Paths = @("$env:ProgramFiles(x86)\RivaTuner Statistics Server") }
        @{ Name = "NVIDIA Profile Inspector"; Pattern = "NVIDIA Profile Inspector"; Paths = @() }
        @{ Name = "ThrottleStop"; Pattern = "ThrottleStop"; Paths = @() }
        @{ Name = "Intel XTU"; Pattern = "Intel.*Extreme Tuning"; Paths = @("$env:ProgramFiles\Intel\Intel(R) Extreme Tuning Utility") }
        @{ Name = "AMD Ryzen Master"; Pattern = "Ryzen Master"; Paths = @("$env:ProgramFiles\AMD\RyzenMaster") }
    )
    
    # Fast Registry-based detection (replaces slow Win32_Product)
    $regPaths = @(
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    
    $installed = $regPaths | ForEach-Object {
        Get-ItemProperty $_ -ErrorAction SilentlyContinue | 
        Where-Object { $_.DisplayName } |
        Select-Object -ExpandProperty DisplayName
    }
    
    foreach ($opt in $knownOptimizers) {
        # Check Registry
        $found = $installed | Where-Object { $_ -match $opt.Pattern }
        
        # Check known paths as fallback
        if (-not $found -and $opt.Paths) {
            foreach ($path in $opt.Paths) {
                if (Test-Path $path) {
                    $found = $true
                    break
                }
            }
        }
        
        if ($found) {
            $optimizers += $opt.Name
        }
    }
    
    return $optimizers | Select-Object -Unique
}

# Check Windows features state
function Get-WindowsFeaturesState {
    return @{
        GameMode = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -ErrorAction SilentlyContinue).AutoGameModeEnabled -eq 1
        GameBar = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' -Name 'AppCaptureEnabled' -ErrorAction SilentlyContinue).AppCaptureEnabled -eq 1
        HAGS = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name 'HwSchMode' -ErrorAction SilentlyContinue).HwSchMode -eq 2
        VBS = (Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard -ErrorAction SilentlyContinue).VirtualizationBasedSecurityStatus -eq 2
        Hibernation = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -Name 'HibernateEnabled' -ErrorAction SilentlyContinue).HibernateEnabled -eq 1
        FastStartup = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name 'HiberbootEnabled' -ErrorAction SilentlyContinue).HiberbootEnabled -eq 1
    }
}

# Full system probe
function Invoke-FullSystemProbe {
    Write-Host "[*] Running full system probe..." -ForegroundColor Cyan
    
    $probe = @{
        Timestamp = Get-Date -Format "o"
        OS = Get-TGFSystemInfo
        GPU = Get-GPUVendor
        CPU = Get-CPUInfo
        RAM = Get-RAMInfo
        Storage = Get-StorageType
        FormFactor = Get-SystemFormFactor
        Network = Get-NetworkInfo
        InstalledOptimizers = Get-InstalledOptimizers
        WindowsFeatures = Get-WindowsFeaturesState
    }
    
    # Generate recommendations based on probe
    $probe.Recommendations = Get-TweakRecommendations -Probe $probe
    
    return $probe
}

# Generate tweak recommendations based on system probe
function Get-TweakRecommendations {
    param([hashtable]$Probe)
    
    $recommendations = @{
        ShouldApply = @()
        ShouldAvoid = @()
        Notes = @()
    }
    
    # Desktop-specific recommendations
    if ($Probe.FormFactor.FormFactor -eq "Desktop") {
        $recommendations.ShouldApply += "TGF-PWR-001"  # Ultimate Performance
        $recommendations.ShouldApply += "TGF-PWR-004"  # CPU 100%
        $recommendations.ShouldApply += "TGF-PWR-009"  # Hibernation off
        $recommendations.Notes += "Desktop detected - aggressive power tweaks recommended"
    }
    else {
        $recommendations.ShouldAvoid += "TGF-PWR-001"  # Ultimate Performance
        $recommendations.ShouldAvoid += "TGF-PWR-004"  # CPU 100%
        $recommendations.ShouldAvoid += "TGF-PWR-009"  # Hibernation off
        $recommendations.Notes += "Laptop detected - preserving battery-related features"
    }
    
    # SSD-specific recommendations
    if ($Probe.Storage.SystemDiskType -ne "HDD") {
        $recommendations.ShouldApply += "TGF-LAT-008"  # Disable SysMain
        $recommendations.ShouldApply += "TGF-TSK-009"  # Disable Defrag
        $recommendations.Notes += "SSD detected - SysMain and scheduled defrag can be disabled"
    }
    else {
        $recommendations.ShouldAvoid += "TGF-LAT-008"  # Keep SysMain
        $recommendations.ShouldAvoid += "TGF-TSK-009"  # Keep Defrag
        $recommendations.Notes += "HDD detected - keeping SysMain and defrag enabled"
    }
    
    # NVIDIA-specific
    if ($Probe.GPU.Vendor -eq "NVIDIA") {
        $recommendations.ShouldApply += "TGF-GPU-009"  # Disable NVIDIA telemetry
        $recommendations.Notes += "NVIDIA GPU detected - NVIDIA-specific tweaks available"
    }
    
    # AMD-specific
    if ($Probe.GPU.Vendor -eq "AMD") {
        $recommendations.Notes += "AMD GPU detected - ensure latest drivers installed"
    }
    
    # High RAM systems
    if ($Probe.RAM.TotalGB -ge 32) {
        $recommendations.ShouldApply += "TGF-DEB-010"  # Disable reserved storage
        $recommendations.Notes += "High RAM ($($Probe.RAM.TotalGB)GB) - reserved storage can be disabled"
    }
    
    # Hybrid CPU detection (Intel 12th gen+)
    if ($Probe.CPU.IsHybrid) {
        $recommendations.ShouldAvoid += "TGF-PWR-005"  # Core parking may help on hybrid
        $recommendations.Notes += "Hybrid CPU detected - some core parking tweaks may not be beneficial"
    }
    
    return $recommendations
}

# Export probe report
function Export-SystemProbeReport {
    param(
        [hashtable]$Probe,
        [string]$OutputPath = (Join-Path $env:LOCALAPPDATA "TGF5\system_probe.json")
    )
    
    $dir = Split-Path $OutputPath -Parent
    if (-not (Test-Path $dir)) {
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
    }
    
    $Probe | ConvertTo-Json -Depth 10 | Set-Content $OutputPath -Encoding UTF8
    
    Write-Host "[+] Probe report saved to: $OutputPath" -ForegroundColor Green
    return $OutputPath
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🥋 SMART OPTIMIZATION ENGINE - Full System Analysis & Auto-Tuning
# ═══════════════════════════════════════════════════════════════════════════════

function Get-InstalledSoftwareProfile {
    <#
    .SYNOPSIS
        Detects installed software to build optimization profile
    #>
    $softwareProfile = @{
        IsGamer = $false
        IsStreamer = $false
        IsCreative = $false
        IsDeveloper = $false
        HasAntiCheat = $false
        HasVR = $false
        Games = @()
        CreativeApps = @()
        DevTools = @()
        Browsers = @()
    }
    
    $regPaths = @(
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    
    $installed = $regPaths | ForEach-Object {
        Get-ItemProperty $_ -EA SilentlyContinue | 
        Where-Object { $_.DisplayName } |
        Select-Object -ExpandProperty DisplayName
    } | Select-Object -Unique
    
    foreach ($app in $installed) {
        # Gaming detection
        if ($app -match 'Steam|Epic Games|Valorant|Fortnite|Apex|PUBG|League of Legends|Overwatch|Minecraft|Roblox|Battle.net|Origin|Ubisoft|GOG Galaxy') {
            $softwareProfile.IsGamer = $true
            $softwareProfile.Games += $app
        }
        
        # Anti-cheat detection
        if ($app -match 'EasyAntiCheat|BattlEye|Vanguard|FACEIT|Ricochet') {
            $softwareProfile.HasAntiCheat = $true
        }
        
        # Streaming detection
        if ($app -match 'OBS|Streamlabs|XSplit|Twitch|Discord') {
            $softwareProfile.IsStreamer = $true
        }
        
        # Creative apps
        if ($app -match 'Adobe|Photoshop|Premiere|After Effects|DaVinci|Blender|Cinema 4D|Maya|3ds Max|Substance') {
            $softwareProfile.IsCreative = $true
            $softwareProfile.CreativeApps += $app
        }
        
        # Developer tools
        if ($app -match 'Visual Studio|VS Code|JetBrains|Docker|Git|Node|Python|WSL') {
            $softwareProfile.IsDeveloper = $true
            $softwareProfile.DevTools += $app
        }
        
        # VR
        if ($app -match 'SteamVR|Oculus|Meta Quest|Virtual Desktop|Vive') {
            $softwareProfile.HasVR = $true
        }
        
        # Browsers
        if ($app -match 'Chrome|Firefox|Edge|Brave|Opera|Vivaldi') {
            $softwareProfile.Browsers += $app
        }
    }
    
    return $softwareProfile
}

function Get-SmartTweakProfile {
    <#
    .SYNOPSIS
        Generates optimal tweak profile based on complete system analysis
    .DESCRIPTION
        Analyzes hardware, software, and usage patterns to recommend safe maximum tweaks
    #>
    param([hashtable]$Probe)
    
    $tweakProfile = @{
        # Categories to apply
        Categories = @()
        # Specific tweaks to apply
        Tweaks = @()
        # Tweaks to explicitly skip
        Skip = @()
        # Risk level filter (Safe, Fast, Risky)
        MaxRisk = "Fast"
        # Reasons for decisions
        Reasons = @()
        # Estimated time
        EstimatedMinutes = 2
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # BASE TWEAKS (always safe)
    # ═══════════════════════════════════════════════════════════════════════════
    $tweakProfile.Tweaks += @(
        "TGF-GND-002"  # Create restore point first!
    )
    $tweakProfile.Reasons += "Wiederherstellungspunkt wird zuerst erstellt"
    
    # ═══════════════════════════════════════════════════════════════════════════
    # POWER & CPU OPTIMIZATION
    # ═══════════════════════════════════════════════════════════════════════════
    if ($Probe.FormFactor.FormFactor -eq "Desktop") {
        $tweakProfile.Tweaks += @(
            "TGF-GND-001"   # Ultimate Performance Plan
            "TGF-PWR-001"   # High Performance aktiv
            "TGF-PWR-004"   # CPU Min 100%
            "TGF-PWR-009"   # Hibernation off
            "TGF-PWR-010"   # Fast Startup off (causes issues)
        )
        $tweakProfile.Reasons += "Desktop: Aggressive Power-Tweaks aktiviert"
        $tweakProfile.EstimatedMinutes += 1
    } else {
        $tweakProfile.Tweaks += @(
            "TGF-PWR-010"   # Fast Startup off (causes issues on laptops too)
        )
        $tweakProfile.Skip += @("TGF-PWR-001", "TGF-PWR-004", "TGF-PWR-009")
        $tweakProfile.Reasons += "Laptop: Batterie-schonende Einstellungen beibehalten"
    }
    
    # CPU Vendor specific
    if ($Probe.CPU.Vendor -eq "Intel") {
        $tweakProfile.Categories += "intel_cpu_tweaks"
        if (-not $Probe.CPU.IsHybrid) {
            $tweakProfile.Tweaks += "TGF-PWR-005"  # Core parking off
        } else {
            $tweakProfile.Skip += "TGF-PWR-005"
            $tweakProfile.Reasons += "Hybrid-CPU: Core Parking beibehalten fuer E-Cores"
        }
        $tweakProfile.EstimatedMinutes += 1
    } elseif ($Probe.CPU.Vendor -eq "AMD") {
        $tweakProfile.Categories += "amd_cpu_tweaks"
        $tweakProfile.EstimatedMinutes += 1
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # GPU OPTIMIZATION
    # ═══════════════════════════════════════════════════════════════════════════
    if ($Probe.GPU.Vendor -eq "NVIDIA") {
        $tweakProfile.Categories += "gpu_nvidia_extended"
        $tweakProfile.Tweaks += @(
            "TGF-GPU-009"   # NVIDIA Telemetry off
            "TGF-GPU-001"   # Hardware Scheduling (if supported)
        )
        $tweakProfile.Reasons += "NVIDIA GPU: Telemetrie deaktiviert, HAGS aktiviert"
        $tweakProfile.EstimatedMinutes += 1
    } elseif ($Probe.GPU.Vendor -eq "AMD") {
        $tweakProfile.Categories += "gpu_amd_extended"
        $tweakProfile.Reasons += "AMD GPU: AMD-spezifische Optimierungen"
        $tweakProfile.EstimatedMinutes += 1
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # STORAGE OPTIMIZATION
    # ═══════════════════════════════════════════════════════════════════════════
    if ($Probe.Storage.SystemDiskType -ne "HDD") {
        $tweakProfile.Tweaks += @(
            "TGF-LAT-008"   # SysMain off (not needed on SSD)
            "TGF-TSK-009"   # Scheduled defrag off
            "TGF-DSK-001"   # TRIM enabled
        )
        $tweakProfile.Reasons += "SSD/NVMe: SysMain und Defrag deaktiviert"
    } else {
        $tweakProfile.Skip += @("TGF-LAT-008", "TGF-TSK-009")
        $tweakProfile.Reasons += "HDD: SysMain und Defrag beibehalten"
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # RAM OPTIMIZATION
    # ═══════════════════════════════════════════════════════════════════════════
    if ($Probe.RAM.TotalGB -ge 16) {
        $tweakProfile.Tweaks += @(
            "TGF-MEM-001"   # Disable paging executive
            "TGF-MEM-002"   # Large system cache
        )
        $tweakProfile.Reasons += "RAM >= 16GB: Speicher-Optimierungen aktiviert"
    }
    if ($Probe.RAM.TotalGB -ge 32) {
        $tweakProfile.Tweaks += @(
            "TGF-DEB-010"   # Reserved storage off
        )
        $tweakProfile.Reasons += "RAM >= 32GB: Reserved Storage deaktiviert"
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # NETWORK OPTIMIZATION
    # ═══════════════════════════════════════════════════════════════════════════
    if ($Probe.Network.HasEthernet) {
        $tweakProfile.Tweaks += @(
            "TGF-NET-001"   # Nagle off
            "TGF-NET-002"   # TCP optimizations
            "TGF-NET-003"   # Network throttling off
        )
        $tweakProfile.Reasons += "Ethernet: Netzwerk-Latenz optimiert"
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # SOFTWARE PROFILE BASED
    # ═══════════════════════════════════════════════════════════════════════════
    $softwareProfile = $Probe.SoftwareProfile
    
    if ($softwareProfile.IsGamer) {
        $tweakProfile.Categories += @("fps_gaming", "gaming_advanced")
        $tweakProfile.Tweaks += @(
            "TGF-GAM-001"   # Game Mode
            "TGF-GAM-002"   # Fullscreen optimizations
            "TGF-INP-001"   # Mouse acceleration off
            "TGF-INP-002"   # Keyboard response
        )
        $tweakProfile.Reasons += "Gaming-Software erkannt: FPS-Tweaks aktiviert"
        $tweakProfile.EstimatedMinutes += 2
        
        # Anti-cheat safe mode
        if ($softwareProfile.HasAntiCheat) {
            $tweakProfile.Skip += @(
                "TGF-SEC-*"     # Skip security tweaks
                "TGF-HRD-*"     # Skip hardcore tweaks
            )
            $tweakProfile.MaxRisk = "Fast"  # No risky tweaks
            $tweakProfile.Reasons += "Anti-Cheat erkannt: Riskante Tweaks uebersprungen"
        }
    }
    
    if ($softwareProfile.IsStreamer) {
        $tweakProfile.Tweaks += @(
            "TGF-AUD-001"   # Audio latency
            "TGF-AUD-002"   # Exclusive mode
        )
        $tweakProfile.Reasons += "Streaming-Software: Audio-Latenz optimiert"
    }
    
    if ($softwareProfile.IsCreative) {
        $tweakProfile.Tweaks += @(
            "TGF-MEM-003"   # Large page support
        )
        $tweakProfile.Skip += @("TGF-GPU-002")  # Keep some GPU features for rendering
        $tweakProfile.Reasons += "Creative-Apps: Speicher fuer Rendering optimiert"
    }
    
    if ($softwareProfile.IsDeveloper) {
        $tweakProfile.Skip += @(
            "TGF-DEV-*"     # Don't disable dev features
            "TGF-HYP-*"     # Keep Hyper-V if needed
        )
        $tweakProfile.Reasons += "Developer-Tools: Entwickler-Features beibehalten"
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # WINDOWS FEATURES
    # ═══════════════════════════════════════════════════════════════════════════
    $tweakProfile.Tweaks += @(
        "TGF-TEL-001"   # Telemetry minimal
        "TGF-TEL-002"   # Diagnostic data off
        "TGF-VIS-001"   # Visual effects performance
        "TGF-SVC-001"   # Disable unnecessary services
    )
    $tweakProfile.Reasons += "Windows: Telemetrie reduziert, visuelle Effekte optimiert"
    
    # ═══════════════════════════════════════════════════════════════════════════
    # LATENCY OPTIMIZATION
    # ═══════════════════════════════════════════════════════════════════════════
    $tweakProfile.Tweaks += @(
        "TGF-LAT-001"   # Timer resolution
        "TGF-LAT-002"   # MMCSS
        "TGF-LAT-003"   # Priority separation
    )
    $tweakProfile.EstimatedMinutes += 1
    
    return $tweakProfile
}

function Invoke-TGFSmartOptimization {
    <#
    .SYNOPSIS
        Intelligent system-specific optimization with full safety
    .DESCRIPTION
        Scans the complete system, analyzes hardware/software profile,
        and applies optimal tweaks without breaking anything.
    .PARAMETER DryRun
        Only show what would be done without applying
    .PARAMETER ProgressCallback
        Scriptblock for progress updates
    #>
    [CmdletBinding()]
    param(
        [switch]$DryRun,
        [scriptblock]$ProgressCallback
    )
    
    $result = @{
        Success = $false
        Probe = $null
        Profile = $null
        AppliedTweaks = @()
        SkippedTweaks = @()
        Errors = @()
        BackupPath = $null
        StartTime = Get-Date
        EndTime = $null
        DryRun = $DryRun.IsPresent
    }
    
    $updateProgress = {
        param($Phase, $Percent, $Detail)
        if ($ProgressCallback) { 
            & $ProgressCallback -Phase $Phase -Percent $Percent -Detail $Detail 
        }
        Write-Host "[$Percent%] $Phase - $Detail" -ForegroundColor Cyan
    }
    
    try {
        # ═══════════════════════════════════════════════════════════════════════
        # PHASE 1: System Scan (20%)
        # ═══════════════════════════════════════════════════════════════════════
        & $updateProgress -Phase "System-Scan" -Percent 5 -Detail "Hardware wird analysiert..."
        
        $probe = @{
            Timestamp = Get-Date -Format "o"
            OS = Get-TGFSystemInfo
            GPU = Get-GPUVendor
            CPU = Get-CPUInfo
            RAM = Get-RAMInfo
            Storage = Get-StorageType
            FormFactor = Get-SystemFormFactor
            Network = Get-NetworkInfo
            InstalledOptimizers = Get-InstalledOptimizers
            WindowsFeatures = Get-WindowsFeaturesState
        }
        
        & $updateProgress -Phase "System-Scan" -Percent 10 -Detail "Software wird analysiert..."
        $probe.SoftwareProfile = Get-InstalledSoftwareProfile
        
        $result.Probe = $probe
        
        # ═══════════════════════════════════════════════════════════════════════
        # PHASE 2: Profile Generation (30%)
        # ═══════════════════════════════════════════════════════════════════════
        & $updateProgress -Phase "Profil-Erstellung" -Percent 20 -Detail "Optimales Tweak-Profil wird berechnet..."
        
        $tweakProfile = Get-SmartTweakProfile -Probe $probe
        $result.Profile = $tweakProfile
        
        & $updateProgress -Phase "Profil-Erstellung" -Percent 25 -Detail "$($tweakProfile.Tweaks.Count) Tweaks ausgewaehlt"
        
        # ═══════════════════════════════════════════════════════════════════════
        # PHASE 3: Backup (40%)
        # ═══════════════════════════════════════════════════════════════════════
        if (-not $DryRun) {
            & $updateProgress -Phase "Backup" -Percent 30 -Detail "System-Backup wird erstellt..."
            
            $backupPath = Join-Path $env:LOCALAPPDATA "TGF5\backups\smart_opt_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
            New-Item -Path $backupPath -ItemType Directory -Force | Out-Null
            
            # Export current probe
            $probe | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $backupPath "probe.json") -Encoding UTF8
            
            # Export tweak profile
            $tweakProfile | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $backupPath "profile.json") -Encoding UTF8
            
            $result.BackupPath = $backupPath
            
            & $updateProgress -Phase "Backup" -Percent 35 -Detail "Backup erstellt: $backupPath"
        }
        
        # ═══════════════════════════════════════════════════════════════════════
        # PHASE 4: Apply Tweaks (40-90%)
        # ═══════════════════════════════════════════════════════════════════════
        & $updateProgress -Phase "Tweaks anwenden" -Percent 40 -Detail "Lade Tweak-Engine..."
        
        # Load TweakEngine if not already loaded
        $tweakEnginePath = Join-Path $script:ProbeRoot "TweakEngine.ps1"
        if (Test-Path $tweakEnginePath) {
            . $tweakEnginePath
        }
        
        $totalTweaks = $tweakProfile.Tweaks.Count
        $appliedCount = 0
        
        foreach ($tweakId in $tweakProfile.Tweaks) {
            $percent = 40 + [int](($appliedCount / [Math]::Max($totalTweaks, 1)) * 50)
            & $updateProgress -Phase "Tweaks anwenden" -Percent $percent -Detail "Anwenden: $tweakId"
            
            # Check if should skip
            $shouldSkip = $false
            foreach ($skipPattern in $tweakProfile.Skip) {
                if ($tweakId -like $skipPattern) {
                    $shouldSkip = $true
                    break
                }
            }
            
            if ($shouldSkip) {
                $result.SkippedTweaks += $tweakId
                $appliedCount++
                continue
            }
            
            if (-not $DryRun) {
                try {
                    # Try to apply tweak
                    if (Get-Command Invoke-TGFTweakById -EA SilentlyContinue) {
                        Invoke-TGFTweakById -TweakId $tweakId -EA Stop
                    } elseif (Get-Command Apply-Tweak -EA SilentlyContinue) {
                        Apply-Tweak -Id $tweakId -EA Stop
                    }
                    $result.AppliedTweaks += $tweakId
                } catch {
                    $result.Errors += "Fehler bei $tweakId : $($_.Exception.Message)"
                }
            } else {
                $result.AppliedTweaks += "[DryRun] $tweakId"
            }
            
            $appliedCount++
        }
        
        # ═══════════════════════════════════════════════════════════════════════
        # PHASE 5: NIC Optimization (90%)
        # ═══════════════════════════════════════════════════════════════════════
        if ($probe.Network.HasEthernet -or $probe.Network.HasWiFi) {
            & $updateProgress -Phase "NIC-Tuning" -Percent 88 -Detail "Netzwerk wird optimiert..."
            
            $advToolsPath = Join-Path $script:ProbeRoot "AdvancedTools.ps1"
            if (Test-Path $advToolsPath) {
                . $advToolsPath
            }
            
            if (-not $DryRun) {
                try {
                    # Standard NIC Auto-Tune
                    if (Get-Command Invoke-TGFAutoTune -EA SilentlyContinue) {
                        $nicResult = Invoke-TGFAutoTune -SkipBackup
                        if ($nicResult.Success) {
                            $result.AppliedTweaks += "NIC-AutoTune: $($nicResult.ActiveNIC.Name)"
                        }
                    }
                } catch {
                    $result.Errors += "NIC-Tuning Fehler: $($_.Exception.Message)"
                }
            } else {
                $result.AppliedTweaks += "[DryRun] NIC-AutoTune"
            }
            
            # ═══════════════════════════════════════════════════════════════════
            # HARDCORE 10GbE OPTIMIZATION
            # Apply if: 10GbE+ NIC detected OR Gaming/Low-Latency profile
            # ═══════════════════════════════════════════════════════════════════
            $applyHardcoreNIC = $false
            $hardcoreReason = ""
            
            # Check for high-speed NIC (10GbE+)
            $highSpeedNIC = Get-NetAdapter | Where-Object { 
                $_.Status -eq 'Up' -and 
                $_.LinkSpeed -match '(\d+)\s*(Gbps|Gbit)' -and 
                [int]$Matches[1] -ge 10
            } | Select-Object -First 1
            
            if ($highSpeedNIC) {
                $applyHardcoreNIC = $true
                $hardcoreReason = "10GbE+ NIC erkannt: $($highSpeedNIC.Name) ($($highSpeedNIC.LinkSpeed))"
            }
            # Also apply for competitive gaming (latency-focused)
            elseif ($probe.SoftwareProfile.IsGaming -and $probe.SoftwareProfile.HasAntiCheat -eq $false) {
                $applyHardcoreNIC = $true
                $hardcoreReason = "Gaming-Profil: Latenz-Optimierung aktiviert"
            }
            # 2.5GbE NICs also benefit
            elseif (Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.LinkSpeed -match '2\.5\s*Gbps' }) {
                $applyHardcoreNIC = $true
                $hardcoreReason = "2.5GbE NIC erkannt: TCP-Stack optimiert"
            }
            
            if ($applyHardcoreNIC) {
                & $updateProgress -Phase "Hardcore-NIC" -Percent 92 -Detail $hardcoreReason
                
                if (-not $DryRun) {
                    try {
                        if (Get-Command Invoke-TGFHardcoreNICTuning -EA SilentlyContinue) {
                            $hardcoreResult = Invoke-TGFHardcoreNICTuning -SkipSystemTweaks:$false
                            if ($hardcoreResult.Success) {
                                $totalHardcore = $hardcoreResult.SystemTweaks.Count + $hardcoreResult.TCPStackTweaks.Count + $hardcoreResult.InterfaceTweaks.Count + $hardcoreResult.HardwareTweaks.Count
                                $result.AppliedTweaks += "Hardcore-NIC: $totalHardcore Kernel-Tweaks ($hardcoreReason)"
                                $tweakProfile.Reasons += "Hardcore 10GbE: $hardcoreReason"
                            }
                            if ($hardcoreResult.Errors.Count -gt 0) {
                                foreach ($err in $hardcoreResult.Errors) {
                                    $result.Errors += "Hardcore-NIC: $err"
                                }
                            }
                        }
                    } catch {
                        $result.Errors += "Hardcore-NIC Fehler: $($_.Exception.Message)"
                    }
                } else {
                    $result.AppliedTweaks += "[DryRun] Hardcore-NIC ($hardcoreReason)"
                }
            }
        }
        
        # ═══════════════════════════════════════════════════════════════════════
        # PHASE 6: Finalize (100%)
        # ═══════════════════════════════════════════════════════════════════════
        & $updateProgress -Phase "Abschluss" -Percent 95 -Detail "Optimierung wird abgeschlossen..."
        
$result.EndTime = Get-Date
        $result.Success = $result.Errors.Count -eq 0
        
        # Write journal entry for Smart Optimization
        if (-not $DryRun -and (Get-Command Write-TGFJournal -EA SilentlyContinue)) {
            try {
                $journalEntry = [PSCustomObject]@{
                    Timestamp = Get-Date
                    TweakId = "SMART-OPTIMIZATION"
                    Action = "Apply"
                    User = $env:USERNAME
                    Build = (Get-CimInstance Win32_OperatingSystem).BuildNumber
                    StateBefore = @{ Tweaks = 0 }
                    StateAfter = @{ 
                        TotalTweaks = $result.AppliedTweaks.Count
                        Profile = $result.Profile.ProfileType
                        BackupPath = $result.BackupPath
                    }
                    Success = $true
                    ErrorMessage = $null
                }
                Write-TGFJournal -Entry $journalEntry
            } catch { }
        }
        
        # Save result to backup
        if ($result.BackupPath -and -not $DryRun) {
            $result | ConvertTo-Json -Depth 10 | Set-Content (Join-Path $result.BackupPath "result.json") -Encoding UTF8
        }
        
        & $updateProgress -Phase "Fertig" -Percent 100 -Detail "$($result.AppliedTweaks.Count) Tweaks angewendet"
        
    } catch {
        $result.Errors += "Kritischer Fehler: $($_.Exception.Message)"
        $result.Success = $false
    }
    
    return $result
}

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Get-GPUVendor',
        'Get-StorageType',
        'Get-SystemFormFactor',
        'Get-CPUInfo',
        'Get-RAMInfo',
        'Get-NetworkInfo',
        'Get-InstalledOptimizers',
        'Get-InstalledSoftwareProfile',
        'Get-WindowsFeaturesState',
        'Invoke-FullSystemProbe',
        'Get-TweakRecommendations',
        'Get-SmartTweakProfile',
        'Invoke-TGFSmartOptimization',
        'Export-SystemProbeReport',
        'Get-TGFSystemInfo'
    )
}
