#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Profile Manager
.DESCRIPTION
    Complete profile management: export, import, create, edit, share profiles.
    Includes benchmark profile data and leaderboard integration.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:ModuleRoot = Split-Path -Parent $PSScriptRoot
$script:ProfilesPath = Join-Path $script:ModuleRoot "profiles"
$script:CustomProfilesPath = Join-Path $env:LOCALAPPDATA "TGF5\custom_profiles"
$script:ActiveProfilePath = Join-Path $env:LOCALAPPDATA "TGF5\active_profile.json"

# Ensure directories exist
if (-not (Test-Path $script:CustomProfilesPath)) {
    New-Item -Path $script:CustomProfilesPath -ItemType Directory -Force | Out-Null
}

# ═══════════════════════════════════════════════════════════════════════════════
# PROFILE DATA STRUCTURE
# ═══════════════════════════════════════════════════════════════════════════════

function New-TGFProfileTemplate {
    <#
    .SYNOPSIS
        Create a new empty profile template
    #>
    param(
        [string]$Name = "Custom Profile",
        [string]$Author = $env:USERNAME
    )
    
    return @{
        version = "1.0"
        formatVersion = 2
        id = "custom_$(Get-Date -Format 'yyyyMMddHHmmss')_$([guid]::NewGuid().ToString().Substring(0,8))"
        name = $Name
        nameDE = $Name
        description = "Custom profile created by $Author"
        descriptionDE = "Benutzerdefiniertes Profil erstellt von $Author"
        author = $Author
        createdAt = (Get-Date).ToString("o")
        modifiedAt = (Get-Date).ToString("o")
        category = "custom"
        riskLevel = "Safe"
        targetAudience = "all"
        estimatedTime = "5-10 minutes"
        requiresReboot = $false
        
        # Core tweak list
        tweaks = @()
        excludedTweaks = @()
        
        # System settings snapshot
        systemSettings = @{
            powerPlan = $null
            dnsServers = @()
            nicSettings = @{}
            scheduledTasksDisabled = @()
            firewallRules = @()
        }
        
        # Hardware-specific settings
        hardwareSettings = @{
            cpuAffinity = @{}
            msiDevices = @()
            gpuSettings = @{}
        }
        
        # Metadata for sharing
        metadata = @{
            cpuVendor = $null
            cpuName = $null
            gpuVendor = $null
            gpuName = $null
            ramGB = 0
            isLaptop = $false
            windowsBuild = $null
        }
        
        # Benchmark results when this profile was active
        benchmarkResults = @{
            cpuScore = 0
            networkLatency = 0
            timestamp = $null
        }
        
        tags = @("custom")
        preApplyChecks = @("isAdmin")
        postApplyActions = @()
        warnings = @()
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
function ConvertTo-TGFProfileHashtable {
    param($Value)
    if ($Value -is [System.Management.Automation.PSCustomObject]) {
        $result = @{}
        foreach ($property in $Value.PSObject.Properties) { $result[$property.Name] = ConvertTo-TGFProfileHashtable $property.Value }
        return $result
    }
    if ($Value -is [array]) { return ,@($Value | ForEach-Object { ConvertTo-TGFProfileHashtable $_ }) }
    return $Value
}

function ConvertFrom-TGFProfileJson {
    param([Parameter(ValueFromPipeline = $true)][string]$Json)
    process { ConvertTo-TGFProfileHashtable (ConvertFrom-Json -InputObject $Json -ErrorAction Stop) }
}
# ACTIVE PROFILE TRACKING
# ═══════════════════════════════════════════════════════════════════════════════

function Get-TGFActiveProfile {
    <#
    .SYNOPSIS
        Get the currently active profile with all applied settings
    #>
    [CmdletBinding()]
    param()
    
    if (Test-Path $script:ActiveProfilePath) {
        try {
            return Get-Content $script:ActiveProfilePath -Raw | ConvertFrom-TGFProfileJson
        } catch {
            Write-Warning "Failed to load active profile: $_"
        }
    }
    
    return $null
}

function Set-TGFActiveProfile {
    <#
    .SYNOPSIS
        Set the currently active profile
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$ProfileData
    )
    
    $ProfileData.modifiedAt = (Get-Date).ToString("o")
    $ProfileData | ConvertTo-Json -Depth 10 | Set-Content -Path $script:ActiveProfilePath -Encoding UTF8
    
    return @{ Success = $true; Path = $script:ActiveProfilePath }
}

# ═══════════════════════════════════════════════════════════════════════════════
# PROFILE EXPORT (FULL SNAPSHOT)
# ═══════════════════════════════════════════════════════════════════════════════

function Export-TGFProfile {
    <#
    .SYNOPSIS
        Export current system state as a shareable profile
    .DESCRIPTION
        Captures all applied tweaks, system settings, hardware config, and benchmark data
    .PARAMETER Name
        Profile name
    .PARAMETER IncludeBenchmark
        Include benchmark results
    .PARAMETER OutputPath
        Custom output path (default: custom_profiles folder)
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        
        [string]$Description = "",
        
        [switch]$IncludeBenchmark,
        
        [string]$OutputPath
    )
    
    $profileObj = New-TGFProfileTemplate -Name $Name -Author $env:USERNAME
    $profileObj.description = $Description
    $profileObj.descriptionDE = $Description
    
    try {
        $profileObj.tweaks = @(Get-TGFAppliedTweaks)
        if (-not $profileObj.tweaks.Count) { throw "Noch keine aktiven Tweaks zum Exportieren." }

        # Capture power plan
        $activePlan = powercfg /getactivescheme 2>$null
        if ($activePlan -match "GUID:\s*(\S+)") {
            $profileObj.systemSettings.powerPlan = $Matches[1]
        }
        
        # Capture DNS settings
        $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
        foreach ($adapter in $adapters) {
            $dns = Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -EA SilentlyContinue
            if ($dns.ServerAddresses) {
                $profileObj.systemSettings.dnsServers = @($dns.ServerAddresses)
                break
            }
        }
        
        # Capture disabled scheduled tasks (TGF-related)
        $disabledTasks = Get-ScheduledTask | Where-Object { 
            $_.State -eq "Disabled" -and $_.TaskPath -match "Microsoft|Windows" 
        } | Select-Object -ExpandProperty TaskName -First 50
        $profileObj.systemSettings.scheduledTasksDisabled = @($disabledTasks)
        
        # Capture TGF firewall rules
        $fwRules = Get-NetFirewallRule -DisplayName "TGF5*" -EA SilentlyContinue | 
            Select-Object DisplayName, Direction, Action, Enabled
        $profileObj.systemSettings.firewallRules = @($fwRules)
        
        # Capture hardware info
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $gpu = Get-CimInstance Win32_VideoController | Where-Object { $_.AdapterRAM -gt 0 } | Select-Object -First 1
        $ram = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB
        $chassis = (Get-CimInstance Win32_SystemEnclosure).ChassisTypes[0]
        
        $profileObj.metadata.cpuVendor = if ($cpu.Manufacturer -match "AMD") { "AMD" } elseif ($cpu.Manufacturer -match "Intel") { "Intel" } else { "Unknown" }
        $profileObj.metadata.cpuName = $cpu.Name
        $profileObj.metadata.gpuVendor = if ($gpu.Name -match "NVIDIA") { "NVIDIA" } elseif ($gpu.Name -match "AMD|Radeon") { "AMD" } else { "Intel" }
        $profileObj.metadata.gpuName = $gpu.Name
        $profileObj.metadata.ramGB = [math]::Round($ram, 0)
        $profileObj.metadata.isLaptop = $chassis -in @(9, 10, 14)
        $profileObj.metadata.windowsBuild = [System.Environment]::OSVersion.Version.Build
        
        # Capture MSI device status
        $msiDevices = Get-TGFMSIXStatus -EA SilentlyContinue | Where-Object { $_.MSIEnabled }
        $profileObj.hardwareSettings.msiDevices = @($msiDevices | Select-Object DeviceID, Type)
        
        # Include benchmark if requested
        if ($IncludeBenchmark) {
            $benchPath = Join-Path $env:LOCALAPPDATA "TGF5\benchmark_results.json"
            if (Test-Path $benchPath) {
                $bench = Get-Content $benchPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $profileObj.benchmarkResults = @{
                    cpuScore = $bench.cpuScore
                    networkLatency = $bench.networkLatency
                    timestamp = $bench.timestamp
                }
            }
        }
        
        # Determine risk level based on tweaks
        $catalog = Get-TGFTweakCatalog
        $risks = $catalog | Where-Object { $_.Id -in $profileObj.tweaks } | Select-Object -ExpandProperty Risk
        if ($risks -contains "Experimental") {
            $profileObj.riskLevel = "Experimental"
            $profileObj.requiresReboot = $true
        } elseif ($risks -contains "Fast") {
            $profileObj.riskLevel = "Fast"
            $profileObj.requiresReboot = $true
        }
        
        # Set output path
        if (-not $OutputPath) {
            $safeName = $Name -replace '[^\w\-]', '_'
            $OutputPath = Join-Path $script:CustomProfilesPath "$($safeName)_$([Guid]::NewGuid().ToString("N").Substring(0,8)).json"
        }
        
        # Save profile
        $profileObj | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $OutputPath -Encoding UTF8 -ErrorAction Stop
        
        # Also set as active profile
        $null = Set-TGFActiveProfile -ProfileData $profileObj
        
        return @{
            Success = $true
            Profile = $profileObj
            Path = $OutputPath
            TweakCount = $profileObj.tweaks.Count
        }
    }
    catch {
        return @{
            Success = $false
            Error = $_.Exception.Message
        }
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# PROFILE IMPORT
# ═══════════════════════════════════════════════════════════════════════════════

function Import-TGFProfile {
    <#
    .SYNOPSIS
        Import a profile from file or JSON string
    .PARAMETER Path
        Path to profile JSON file
    .PARAMETER JsonString
        Profile as JSON string (for leaderboard import)
    .PARAMETER Apply
        Immediately apply the profile after import
    .PARAMETER CreateRestorePoint
        Create restore point before applying
    #>
    [CmdletBinding()]
    param(
        [string]$Path,
        
        [string]$JsonString,
        
        [switch]$Apply,
        
        [switch]$CreateRestorePoint
    )
    
    try {
        # Load profile
        $profileData = $null
        
        if ($Path -and (Test-Path $Path)) {
            $profileData = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-TGFProfileJson
        } elseif ($JsonString) {
            $profileData = $JsonString | ConvertFrom-TGFProfileJson
        } else {
            throw "No valid profile source provided"
        }
        
        if ($profileData.AppliedTweaks -and -not $profileData.tweaks) {
            $profileData.tweaks = @($profileData.AppliedTweaks)
            $profileData.name = 'TGF5 Legacy'
        }
        # Validate profile structure
        if (-not $profileData.tweaks -or -not $profileData.name) {
            throw "Invalid profile format: missing required fields"
        }
        
        $catalogIds = @{}
        foreach ($tweak in Get-TGFTweakCatalog) { $catalogIds[$tweak.Id] = $true }
        $duplicates = @{}
        foreach ($id in $profileData.tweaks) {
            if ($id -isnot [string] -or -not $catalogIds.ContainsKey($id) -or $duplicates.ContainsKey($id)) {
                throw "Unknown or ambiguous tweak ID: $id"
            }
            $duplicates[$id] = $true
        }

        # Save to custom profiles
        $safeName = $profileData.name -replace '[^\w\-]', '_'
        $importPath = Join-Path $script:CustomProfilesPath "$safeName`_imported_$(Get-Date -Format 'yyyyMMdd_HHmmss_fff').json"
        
        # Update metadata
        $profileData.modifiedAt = (Get-Date).ToString("o")
        if (-not $profileData.id) {
            $profileData.id = "imported_$(Get-Date -Format 'yyyyMMddHHmmss')"
        }
        
        $profileData | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $importPath -Encoding UTF8 -ErrorAction Stop
        
        $result = @{
            Success = $true
            Profile = $profileData
            ImportedPath = $importPath
            TweakCount = $profileData.tweaks.Count
            Applied = $false
        }
        
        # Apply if requested
        if ($Apply) {
            Assert-TGFBatchTargets -Catalog @(Get-TGFTweakCatalog) -Ids $profileData.tweaks
            if ($CreateRestorePoint) {
                $null = New-TGFRestorePoint -Description "TGF5 Before Profile Import: $($profileData.name)"
            }
            
            $applyResult = Invoke-TGFProfileFromData -ProfileData $profileData
            $result.Applied = $applyResult.Success
            $result.Success = $applyResult.Success
            $result.ApplyResult = $applyResult
            
            if ($applyResult.Success) {
                Set-TGFActiveProfile -ProfileData $profileData | Out-Null
            }
        }
        
        return $result
    }
    catch {
        return @{
            Success = $false
            Error = $_.Exception.Message
        }
    }
}

function Invoke-TGFProfileFromData {
    <#
    .SYNOPSIS
        Apply a profile from hashtable data
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$ProfileData
    )
    
    $successCount = 0
    $failCount = 0
    $skippedCount = 0
    $index = @{}
    $catalog = @(Get-TGFTweakCatalog)
    foreach ($tweak in $catalog) { $index[$tweak.Id] = $tweak }
    if (-not $ProfileData.tweaks.Count) { throw 'Empty tweak selection' }
    $seen = @{}
    $missingIds = @(foreach ($id in $ProfileData.tweaks) {
        if ($id -isnot [string] -or -not $index.ContainsKey($id) -or $seen.ContainsKey($id)) { $id }
        else { $seen[$id] = $true }
    })
    if ($missingIds.Count -gt 0) {
        return @{ Success = $false; SuccessCount = 0; FailCount = 0; SkippedCount = $missingIds.Count; TotalTweaks = $ProfileData.tweaks.Count; MissingIds = $missingIds }
    }

    Assert-TGFBatchTargets -Catalog $catalog -Ids $ProfileData.tweaks
    $compatibility = Get-TGFSystemCompatibility
    if (-not $compatibility.Success) { throw 'Compatibility scan failed.' }
    $TGFChangeSession = [guid]::NewGuid().ToString('N')
    foreach ($tweakId in $ProfileData.tweaks) {
        $tweak = $index[$tweakId]
        if (-not (Test-TGFTweakCompatibility -TweakId $tweakId -CompatibilityResult $compatibility).Safe) {
            $skippedCount++
            continue
        }
        
        if (-not $tweak) {
            $skippedCount++
            continue
        }
        
        try {
            $result = Invoke-TGFApply -Tweak $tweak
            if ($result.Success) {
                $successCount++
            } else {
                $failCount++
            }
        } catch {
            $failCount++
        }
    }
    
    # Exported machine-specific details are informational. Only catalog IDs are applied.
    return @{
        Success = ($failCount -eq 0 -and $skippedCount -eq 0)
        SuccessCount = $successCount
        FailCount = $failCount
        SkippedCount = $skippedCount
        TotalTweaks = $ProfileData.tweaks.Count
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# CUSTOM PROFILE MANAGEMENT
# ═══════════════════════════════════════════════════════════════════════════════

function Get-TGFCustomProfiles {
    <#
    .SYNOPSIS
        Get all custom/imported profiles
    #>
    [CmdletBinding()]
    param()
    
    $profiles = @()
    
    if (Test-Path $script:CustomProfilesPath) {
        $files = Get-ChildItem -Path $script:CustomProfilesPath -Filter "*.json"
        
        foreach ($file in $files) {
            try {
                $loadedProfile = Get-Content $file.FullName -Raw | ConvertFrom-Json
                $profiles += [PSCustomObject]@{
                    Id = $loadedProfile.id
                    Name = $loadedProfile.name
                    Author = $loadedProfile.author
                    TweakCount = $loadedProfile.tweaks.Count
                    RiskLevel = $loadedProfile.riskLevel
                    CreatedAt = $loadedProfile.createdAt
                    ModifiedAt = $loadedProfile.modifiedAt
                    Path = $file.FullName
                    HasBenchmark = ($loadedProfile.benchmarkResults.cpuScore -gt 0)
                    BenchmarkScore = $loadedProfile.benchmarkResults.cpuScore
                    Category = $loadedProfile.category
                }
            } catch {
                Write-Warning "Failed to load profile: $($file.Name)"
            }
        }
    }
    
    return $profiles | Sort-Object ModifiedAt -Descending
}

function Remove-TGFCustomProfile {
    <#
    .SYNOPSIS
        Delete a custom profile
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ProfileId
    )
    
    $profiles = Get-TGFCustomProfiles
    $target = $profiles | Where-Object { $_.Id -eq $ProfileId }
    
    if ($target -and (Test-Path $target.Path)) {
        Remove-Item $target.Path -Force
        return @{ Success = $true }
    }
    
    return @{ Success = $false; Error = "Profile not found" }
}

function New-TGFCustomProfile {
    <#
    .SYNOPSIS
        Create a new custom profile with selected tweaks
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        
        [string]$Description = "",
        
        [Parameter(Mandatory)]
        [string[]]$TweakIds,
        
        [string[]]$Tags = @("custom")
    )
    
    $newProfile = New-TGFProfileTemplate -Name $Name
    $newProfile.description = $Description
    $newProfile.descriptionDE = $Description
    $newProfile.tweaks = @($TweakIds)
    $newProfile.tags = @($Tags)
    
    # Determine risk level
    $catalog = Get-TGFTweakCatalog
    $risks = $catalog | Where-Object { $_.Id -in $TweakIds } | Select-Object -ExpandProperty Risk
    if ($risks -contains "Experimental") {
        $newProfile.riskLevel = "Experimental"
    } elseif ($risks -contains "Fast") {
        $newProfile.riskLevel = "Fast"
    }
    
    # Save
    $safeName = $Name -replace '[^\w\-]', '_'
    $path = Join-Path $script:CustomProfilesPath "$($safeName)_$([Guid]::NewGuid().ToString("N").Substring(0,8)).json"
    $newProfile | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop
    
    return @{
        Success = $true
        Profile = $newProfile
        Path = $path
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# BENCHMARK PROFILE INTEGRATION
# ═══════════════════════════════════════════════════════════════════════════════

function Get-TGFBenchmarkProfileData {
    <#
    .SYNOPSIS
        Get profile data formatted for benchmark submission
    .DESCRIPTION
        Returns a compact profile snapshot to be included with benchmark results
    #>
    [CmdletBinding()]
    param()
    
    $activeProfile = Get-TGFActiveProfile
    
    if (-not $activeProfile) {
        $appliedTweaks = @(Get-TGFAppliedTweaks)
        $activeProfile = @{
            name = "Current System State"
            tweaks = @($appliedTweaks)
            author = $env:USERNAME
        }
    }
    
    # Get hardware info
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpu = Get-CimInstance Win32_VideoController | Where-Object { $_.AdapterRAM -gt 0 } | Select-Object -First 1
    $ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 0)
    
    return @{
        profileId = $activeProfile.id
        profileName = $activeProfile.name
        profileAuthor = $activeProfile.author
        tweakCount = $activeProfile.tweaks.Count
        tweakIds = $activeProfile.tweaks
        riskLevel = $activeProfile.riskLevel
        
        # Hardware for comparison
        hardware = @{
            cpu = $cpu.Name
            cpuCores = $cpu.NumberOfCores
            cpuThreads = $cpu.NumberOfLogicalProcessors
            gpu = $gpu.Name
            ramGB = $ram
            windowsBuild = [System.Environment]::OSVersion.Version.Build
        }
        
        # Compact settings summary
        settings = @{
            powerPlan = $activeProfile.systemSettings.powerPlan
            dnsConfigured = ($activeProfile.systemSettings.dnsServers.Count -gt 0)
            tasksDisabled = $activeProfile.systemSettings.scheduledTasksDisabled.Count
            msiEnabled = $activeProfile.hardwareSettings.msiDevices.Count
        }
        
        timestamp = (Get-Date).ToString("o")
    }
}

function Import-TGFLeaderboardProfile {
    <#
    .SYNOPSIS
        Import a profile from leaderboard entry
    .PARAMETER LeaderboardEntry
        The leaderboard entry object containing profile data
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$LeaderboardEntry
    )
    
    if (-not $LeaderboardEntry.profileData) {
        return @{ Success = $false; Error = "Leaderboard entry has no profile data" }
    }
    
    $profileData = $LeaderboardEntry.profileData
    
    # Convert to full profile format
    $fullProfile = New-TGFProfileTemplate -Name "$($profileData.profileName) (by $($profileData.profileAuthor))"
    $fullProfile.author = $profileData.profileAuthor
    $fullProfile.tweaks = @($profileData.tweakIds)
    $fullProfile.riskLevel = $profileData.riskLevel
    $fullProfile.category = "leaderboard"
    $fullProfile.tags = @("leaderboard", "imported", "benchmark")
    
    # Add benchmark info
    $fullProfile.benchmarkResults = @{
        cpuScore = $LeaderboardEntry.cpuScore
        networkLatency = $LeaderboardEntry.networkLatency
        timestamp = $LeaderboardEntry.timestamp
    }
    
    # Add hardware info
    if ($profileData.hardware) {
        $fullProfile.metadata = @{
            cpuName = $profileData.hardware.cpu
            gpuName = $profileData.hardware.gpu
            ramGB = $profileData.hardware.ramGB
            windowsBuild = $profileData.hardware.windowsBuild
        }
    }
    
    # Add settings
    if ($profileData.settings) {
        $fullProfile.systemSettings.powerPlan = $profileData.settings.powerPlan
    }
    
    # Save and return
    return Import-TGFProfile -JsonString ($fullProfile | ConvertTo-Json -Depth 10)
}
