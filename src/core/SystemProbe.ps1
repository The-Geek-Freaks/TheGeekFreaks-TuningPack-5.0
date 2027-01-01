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
            LinkBitsPerSecond = if($adapter.TransmitLinkSpeed -is [ValueType]){[uint64]$adapter.TransmitLinkSpeed}else{[uint64]0}
            Physical = ($adapter.HardwareInterface -eq $true)
            InterfaceIndex = [int]$adapter.ifIndex
            InterfaceGuid = [string]$adapter.InterfaceGuid
            MacAddress = $adapter.MacAddress
        }
    }
    
    return @{
        Adapters = $result
        HasWiFi = @($result | Where-Object { $_.Type -eq "WiFi" }).Count -gt 0
        HasEthernet = @($result | Where-Object { $_.Type -eq "Ethernet" }).Count -gt 0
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
        Software = Get-InstalledSoftwareProfile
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
    $profile = Get-SmartTweakProfile -Probe $Probe
    return @{ ShouldApply = $profile.Tweaks; ShouldAvoid = $profile.Skip; Notes = $profile.Reasons }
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
    param([hashtable]$Probe)
    $data = Get-TGFProfileDefinition 'SanfterBoost'
    $avoid = @()
    $reasons = @('Gentle Boost')
    $reasonsDE = @('Sanfter Boost')
    if ($Probe.FormFactor.HasBattery) {
        $avoid += 'TGF-FPS-005'
        $reasonsDE += 'Akku erkannt. Der aktive Energiesparplan bleibt erhalten.'
        $reasons += 'Battery detected. Keep the current power plan.'
    }
    if ($Probe.Software.IsStreamer) {
        $avoid += 'TGF-FPS-002'
        $reasonsDE += 'Aufnahmesoftware erkannt. Spieleaufnahme bleibt unverändert.'
        $reasons += 'Recording software detected. Keep game capture settings.'
    }
    if ($Probe.Software.IsGamer) {
        # Add just Game Mode. Mouse behavior remains a deliberate choice.
        $reasonsDE += 'Spiele erkannt. Der Spielmodus wird berücksichtigt.'
        $reasons += 'Games detected. Include Game Mode.'
        $data.tweaks = @($data.tweaks) + 'TGF-FPS-001'
    }
    if ($Probe.Software.IsCreative -or $Probe.Software.IsStreamer) {
        $data.tweaks = @($data.tweaks) + @((Get-TGFProfileDefinition 'EasyClips').tweaks)
        $reasonsDE += 'Kreativ- oder Streaming-Software erkannt. Hinweise und Aufnahmeoptionen prüfen.'
        $reasons += 'Creative or streaming software detected: review notification and capture preferences.'
    }
    if ($Probe.Software.IsDeveloper) {
        $data.tweaks = @($data.tweaks) + @((Get-TGFProfileDefinition 'EasyFiles').tweaks)
        $reasonsDE += 'Entwicklungssoftware erkannt. Dateinamen und Explorer-Einstellungen werden zur Prüfung vorgeschlagen; Entwicklerfunktionen bleiben erhalten.'
        $reasons += 'Development software detected. File names and Explorer preferences are proposed for review; development features remain unchanged.'
    }
    if ($Probe.Software.HasAntiCheat) {
        $reasonsDE += 'Anti-Cheat erkannt. Kompatibilitätsprüfung beachten; sie garantiert keine Freigabe durch den Spielehersteller.'
        $reasons += 'Anti-cheat detected. Review compatibility; this does not guarantee approval by the game vendor.'
    }
    if ($Probe.CPU.Name) { $reasonsDE += ('CPU: {0}. Keine automatische Takt- oder Treiberänderung.' -f $Probe.CPU.Name); $reasons += ('CPU: {0}. No automatic clock or driver changes.' -f $Probe.CPU.Name) }
    if ($Probe.GPU.Name) { $reasonsDE += ('GPU: {0}. Grafikeinstellungen einzeln prüfen.' -f $Probe.GPU.Name); $reasons += ('GPU: {0}. Review graphics settings individually.' -f $Probe.GPU.Name) }
    if ($Probe.RAM.TotalGB) { $reasonsDE += ('Arbeitsspeicher: {0} GB. Keine automatische Änderung an Auslagerungsdatei oder Speichertakt.' -f $Probe.RAM.TotalGB); $reasons += ('Memory: {0} GB. No automatic paging file or memory clock changes.' -f $Probe.RAM.TotalGB) }
    if ($Probe.Storage.SystemDiskType) { $reasonsDE += ('Systemlaufwerk: {0}. Keine automatische Laufwerksoptimierung.' -f $Probe.Storage.SystemDiskType); $reasons += ('System drive: {0}. No automatic drive optimization.' -f $Probe.Storage.SystemDiskType) }
    if ($Probe.CPU.Vendor -or $Probe.GPU.Vendor -or $Probe.Storage.SystemDiskType -or $Probe.RAM.TotalGB) {
        $reasonsDE += 'Hardwaredaten erkannt; sie lösen keine automatischen Treiber-, Takt-, Speicher- oder Dienständerungen aus.'
        $reasons += 'Hardware information detected; it does not trigger automatic driver, clock, memory or service changes.'
    }
    if ($Probe.FormFactor.HasBattery) {
        $data.tweaks = @($data.tweaks) + @((Get-TGFProfileDefinition 'EasyLaptop').tweaks)
        $reasonsDE += 'Das leise Laptop-Profil wird berücksichtigt.'
        $reasons += 'Battery detected: review the quiet laptop profile; power plan remains unchanged.'
    } else {
        $reasonsDE += 'Der Energiesparplan wird nicht automatisch gewechselt.'
        $reasons += 'Desktop or unknown form factor: no automatic power plan change.' }
    $networkAdvice=@(foreach($adapter in @($Probe.Network.Adapters)){
        $guid=[guid]::Empty;$bps=[uint64]0
        if($adapter.LinkBitsPerSecond){$bps=[uint64]$adapter.LinkBitsPerSecond}
        elseif([string]$adapter.Speed -match '^\s*(\d+(?:[.,]\d+)?)\s*Gbps\s*$'){
            $number=0.0;if([double]::TryParse($Matches[1].Replace(',','.'),[Globalization.NumberStyles]::AllowDecimalPoint,[Globalization.CultureInfo]::InvariantCulture,[ref]$number)){$bps=[uint64]($number*1000000000)}
        }
        if($adapter.Physical -eq $true -and $adapter.Type -eq 'Ethernet' -and $adapter.InterfaceIndex -gt 0 -and [guid]::TryParse([string]$adapter.InterfaceGuid,[ref]$guid) -and $bps -ge 10000000000){
            [pscustomobject]@{InterfaceIndex=[int]$adapter.InterfaceIndex;InterfaceGuid=$guid.ToString();Name=[string]$adapter.Name;LinkBitsPerSecond=$bps;Profile='throughput';ReasonDE='10-Gbit/s- oder schnellere Ethernet-Verbindung: Adapter-Durchsatzprofil im Netzwerklabor einzeln prüfen; keine automatische Änderung.';ReasonEN='10 Gbit/s or faster Ethernet link: review the adapter throughput profile individually; no automatic change.'}
        }
    })
    if ($networkAdvice.Count) {
        $reasonsDE += 'Schnelle Verbindung erkannt. Adapteränderungen erfordern eine eigene Freigabe.'
        $reasons += 'Fast network link detected. Adapter changes require separate approval.'
    }
    return @{
        ProfileType = $data.id; Categories = @(); Tweaks = @($data.tweaks | Select-Object -Unique)
        Skip = $avoid; MaxRisk = 'Safe'; Reasons = $reasons; ReasonsDE = $reasonsDE; NetworkAdvice=$networkAdvice; EstimatedMinutes = 2
    }
}

function Invoke-TGFSmartOptimization {
    [CmdletBinding()]
    param([switch]$DryRun, [scriptblock]$ProgressCallback, [string[]]$ApprovedIds, [switch]$AllowWithoutRestorePoint, [string]$ApprovedNetwork='')
    $result = @{
        Success = $false; Probe = $null; Profile = $null; AppliedTweaks = @()
        SkippedTweaks = @(); Errors = @(); BackupPath = $null
        StartTime = Get-Date; EndTime = $null; DryRun = $DryRun.IsPresent
        NeedsRestoreConsent = $false; RestoreMessage = $null; RestorePoint = $null
    }
    try {
        if (-not (Get-Command Get-TGFTweakCatalog -ErrorAction SilentlyContinue)) {
            . (Join-Path $script:ProbeRoot 'TweakEngine.ps1')
        }
        $result.Probe = Invoke-FullSystemProbe
        $result.Profile = Get-SmartTweakProfile -Probe $result.Probe
        $catalog = @(Get-TGFTweakCatalog)
        $compatibility = Get-TGFSystemCompatibility
        if (-not $compatibility -or -not $compatibility.Success) { throw 'Compatibility scan failed' }
        $eligible=@()
        foreach($candidate in $result.Profile.Tweaks){
            if($candidate -in $result.Profile.Skip){continue}
            $item=@($catalog|Where-Object {$_.Id -eq $candidate})
            if($item.Count -ne 1){continue}
            $gate=Test-TGFTweakCompatibility -TweakId $candidate -CompatibilityResult $compatibility
            if($gate.Safe -and $item[0].IsApplicable() -and $item[0].Risk.ToString() -eq 'Safe' -and -not $item[0].Quality.Blocked){$eligible+= $candidate}
        }
        $result.Plan=@($eligible)
        $result.Labels=@{}
        foreach($item in $catalog){
            if($item.Id -in $eligible){$result.Labels[$item.Id]=@{DE=$item.NameDE;EN=$item.Name}}
        }
        if(-not $DryRun -and (!$ApprovedIds -or (($eligible -join '|') -cne ($ApprovedIds -join '|')))){throw 'The approved plan is missing or changed. Review the preview again.'}
        if ($ApprovedNetwork -and !$DryRun) {
            if(!(Get-Command Get-TGFSmartNicProposal -ErrorAction SilentlyContinue)){. (Join-Path $script:ProbeRoot 'AdvancedTools.ps1')}
            $network=Get-TGFSmartNicProposal $result.Profile.NetworkAdvice
            if(!$network -or $ApprovedNetwork -cne $network.Stamp){throw 'The network plan changed. Review it again.'}
        }
        if (-not $DryRun -and -not $AllowWithoutRestorePoint) {
            try {
                if (-not (Get-Command New-TGFUserRestorePoint -ErrorAction SilentlyContinue)) {
                    . (Join-Path $script:ProbeRoot 'WindowsMaintenance.ps1')
                }
                $restore = New-TGFUserRestorePoint -Confirmed
                if (-not $restore.Success) { throw [string]$restore.Message }
                $result.RestorePoint = $restore.Point
                $result.RestoreMessage = [string]$restore.Message
            } catch {
                $result.NeedsRestoreConsent = $true
                $result.RestoreMessage = $_.Exception.Message
                $result.Errors += ('Wiederherstellungspunkt nicht bestätigt / Restore point not confirmed: ' + $result.RestoreMessage)
                return $result
            }
        }
        if (-not $DryRun -and $AllowWithoutRestorePoint) {
            $result.RestoreMessage = 'Ohne bestätigten Wiederherstellungspunkt ausdrücklich fortgesetzt / Explicitly continued without a confirmed restore point.'
        }
        $total = $result.Profile.Tweaks.Count
        $index = 0
        $TGFChangeSession = [guid]::NewGuid().ToString('N')
        foreach ($id in $result.Profile.Tweaks) {
            $index++
            if ($ProgressCallback) {
                & $ProgressCallback -Phase 'Tweaks' -Percent ([int](100 * $index / [Math]::Max(1, $total))) -Detail $id
            }
            if($id -in $result.Profile.Skip){$result.SkippedTweaks += $id;continue}
            $matches = @($catalog | Where-Object { $_.Id -eq $id })
            if ($matches.Count -ne 1) {
                $result.Errors += "Tweak $id is missing or ambiguous in catalog"
                continue
            }
            $tweak = $matches[0]
            if ($id -notin $eligible) { $result.SkippedTweaks += $id; continue }
            $check = Test-TGFTweakCompatibility -TweakId $id -CompatibilityResult $compatibility
            if (-not $check.Safe -or -not $tweak.IsApplicable() -or $tweak.Risk.ToString() -ne 'Safe' -or $tweak.Quality.Blocked) {
                $result.SkippedTweaks += $id
                continue
            }
            $outcome = Invoke-TGFApply -Tweak $tweak -DryRun:$DryRun
            if ($outcome.Success) {
                if ($DryRun) { $result.AppliedTweaks += "[DryRun] $id" }
                else { $result.AppliedTweaks += $id }
            } else {
                $result.Errors += "Tweak $id failed: $($outcome.Error) $($outcome.Reason)"
            }
        }
        if($ApprovedNetwork -and !$DryRun -and !$result.Errors.Count -and $result.AppliedTweaks.Count -gt 0){
            if($ProgressCallback){& $ProgressCallback -Phase 'Network' -Percent 100 -Detail $network.Name}
            $result.Network=Invoke-TGFHardcoreNICTuning -AdapterName $network.Name -ExpectedStamp $ApprovedNetwork
            $result.BackupPath=$result.Network.BackupPath
            if(!$result.Network.Success){
                $result.Errors+=@($result.Network.Errors)
                if(!$result.Errors.Count){$result.Errors+='Adapter change not confirmed.'}
            }
        }
        $result.Success = ($result.Errors.Count -eq 0 -and $result.AppliedTweaks.Count -gt 0)
        if (-not $result.AppliedTweaks.Count) { $result.Errors += 'No matching tweaks' }
    } catch {
        $result.Errors += "Optimization failed: $($_.Exception.Message)"
    } finally { $result.EndTime = Get-Date }
    if(!$DryRun -and $TGFChangeSession -and !$script:TGFReadOnly -and (Get-Command Write-TGFActivity -ErrorAction SilentlyContinue)){
        Write-TGFActivity -Type SmartOpt -Id 'Smart' -Action Apply -Success $result.Success -Count $result.AppliedTweaks.Count -SessionId $TGFChangeSession -Message $result.RestoreMessage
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
