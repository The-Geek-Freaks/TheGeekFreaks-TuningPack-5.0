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
        'Get-WindowsFeaturesState',
        'Invoke-FullSystemProbe',
        'Get-TweakRecommendations',
        'Export-SystemProbeReport'
    )
}
