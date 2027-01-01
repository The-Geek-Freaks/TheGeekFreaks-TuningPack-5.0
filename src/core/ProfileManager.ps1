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

# An alpha ID may refer to several different actions. Never infer the user's
# intent from the first catalog file or from a profile's display name.
function Get-TGFImportPlan {
    param([hashtable]$Data, [array]$Catalog)
    if ($Data.name -isnot [string] -or [string]::IsNullOrWhiteSpace($Data.name) -or $Data.name.Length -gt 180) {
        throw 'Invalid profile name'
    }
    $ids = @($Data.tweaks)
    if (-not $ids.Count -or $ids.Count -gt $Catalog.Count) { throw 'Invalid profile size' }
    $index = @{}
    foreach ($t in $Catalog) { $index[$t.Id] = $t }
    $seen = @{}
    foreach ($id in $ids) {
        if ($id -isnot [string] -or $id -cnotmatch '\A[A-Za-z0-9._-]{1,128}\z' -or $seen.ContainsKey($id)) {
            throw 'Invalid or duplicate tweak ID'
        }
        $seen[$id] = $true
    }

    # Fingerprints cover the ordered IDs of the eight shipped January presets.
    # A match offers a second, explicit choice of the replacement preset.
    $alpha = @{
        DebloatPro = '77c2f9124fb8a4045d82059c0ede180ef719ab91d6d81900523107b51d051051'
        GamingLight = '1584acf4bdd97d432d838ff2d931ff4dde566e48aa0fe91990638f7656a943bd'
        LowLatencyPro = '9eb0f604d581a21e4a6d6f4e503bb1cd75c7376c23d324d6dcf20df2b79ba5ab'
        PrivacyHardcore = '40200e8e8e37271dfd6358d9e4a39fd46150f7a4ed4544fd83ee6b731bb85b7b'
        PrivacyLight = '113273f625b6925a162f1ea29b555ef203a1338e14d90fb1bc1fc47ae5b62286'
        SanfterBoost = '8ba82e356cc961ae56b5a9da65286577645596572407485069b6b88f295d8a7a'
        Ultimate = 'e1cd6a86addb291a9f0b9401a7634643ece51ac90825849d69b62ff44c742c49'
        Workstation = 'a5164eda0c6faa0b311ba51c16a6020085156dfdb2ec801de3fa47f160c57912'
    }
    $preset = $null
    if ($Data.id -is [string] -and $alpha.ContainsKey($Data.id)) {
        $sha = [Security.Cryptography.SHA256]::Create()
        try {
            $hash = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($ids -join [char]10)))).Replace('-','')
        } finally { $sha.Dispose() }
        if ($alpha[$Data.id] -eq $hash) { $preset = Get-TGFProfileDefinition -ProfileName $Data.id }
    }

    $missing = @($ids | Where-Object { -not $index.ContainsKey($_) })
    $aliases = @{}
    if ($missing.Count) {
        $csv = Join-Path (Split-Path -Parent $script:ModuleRoot) 'docs\Kennungen-5.0.3.csv'
        foreach ($row in Import-Csv -LiteralPath $csv -Delimiter ';' -Encoding UTF8 -ErrorAction Stop) {
            $old = $row.'ID 5.0.3'
            $new = $row.'ID 5.1'
            if ($seen.ContainsKey($old) -and $index.ContainsKey($new)) {
                if (-not $aliases.ContainsKey($old)) { $aliases[$old] = @() }
                $aliases[$old] += $new
            }
        }
        foreach ($id in $missing) {
            if (-not $aliases.ContainsKey($id)) { throw "Unknown or ambiguous tweak ID: $id" }
        }
    }

    $items = @(foreach ($id in $ids) {
        $ambiguous = $aliases.ContainsKey($id)
        $keys = if ($ambiguous) { $aliases[$id] } else { $id }
        $candidates = @(foreach ($key in $keys) {
            if (-not $key) { continue }
            $t = $index[$key]
            [pscustomobject]@{ Id=$t.Id; Name=$t.Name; NameDE=$t.NameDE; Risk=[string]$t.Risk; Blocked=[bool]$t.Quality.Blocked }
        })
        [pscustomobject]@{ Id=$id; Ambiguous=$ambiguous; Options=$candidates }
    })
    return [pscustomobject]@{
        Items=$items; Ambiguous=$missing; Preset=$preset; Name=$Data.name
        NeedsReview=($missing.Count -gt 0 -or $null -ne $preset)
    }
}

function Resolve-TGFImportPlan {
    param($Plan, [hashtable]$Choices=@{}, [switch]$UseCurrentPreset, [array]$Catalog)
    $chosen = [Collections.Generic.List[string]]::new()
    if ($UseCurrentPreset) {
        if (-not $Plan.Preset -or $Choices.Count) { throw 'This is not an exact alpha preset, or choices conflict.' }
        foreach ($id in $Plan.Preset.tweaks) { $chosen.Add($id) }
    } else {
        foreach ($key in $Choices.Keys) {
            if ($key -notin $Plan.Items.Id) { throw "Unknown migration choice: $key" }
        }
        foreach ($item in $Plan.Items) {
            $id = $item.Id
            if ($Choices.ContainsKey($id)) {
                $value = $Choices[$id]
                if ($value -isnot [string]) { throw "Invalid choice for $id" }
                if ($value -ceq 'skip') { continue }
                if ($value -cnotin $item.Options.Id) { throw "Invalid mapping for $id" }
            } elseif ($item.Ambiguous) { throw "Choose a replacement or skip: $id" }
            else { $value = $id }
            if ($chosen.Contains($value)) { throw "Duplicate target: $value" }
            $chosen.Add($value)
        }
    }
    if (-not $chosen.Count) { throw 'Empty tweak selection' }
    # Exclude active user sessions from this check. They are checked again by
    # Assert-TGFBatchTargets immediately before a separate, explicit Apply.
    $lookup = @{}
    foreach ($t in $Catalog) { $lookup[$t.Id] = $t }
    $targets = @{}
    foreach ($id in $chosen) {
        $t = $lookup[$id]
        if (-not $t -or $t.Quality.Blocked) { throw "Unavailable: $id" }
        foreach ($k in @(Get-TGFTweakTargets $t)) {
            if ($targets.ContainsKey($k)) { throw "Target conflict: $($targets[$k]) / $id" }
            $targets[$k] = $id
        }
    }
    return $chosen.ToArray()
}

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

        [switch]$Preview,
        [hashtable]$MigrationChoices = @{},
        [switch]$UseCurrentPreset,
        [switch]$Apply,
        
        [switch]$CreateRestorePoint
    )
    
    try {
        # Load profile
        $profileData = $null
        
        if ($Path -and (Test-Path -LiteralPath $Path -PathType Leaf)) {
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
        
        $catalog = @(Get-TGFTweakCatalog)
        $plan = Get-TGFImportPlan -Data $profileData -Catalog $catalog
        if ($Preview) { return @{Success=$true; Plan=$plan; Applied=$false} }
        if ($UseCurrentPreset -or $PSBoundParameters.ContainsKey('MigrationChoices')) {
            if ($Apply) { throw 'Review the saved copy before applying it.' }
            $resolved = @(Resolve-TGFImportPlan -Plan $plan -Choices $MigrationChoices -UseCurrentPreset:$UseCurrentPreset -Catalog $catalog)
            $name = if ($UseCurrentPreset) { $plan.Preset.name } else { $plan.Name }
            $profileData = @{id='migrated_'+[guid]::NewGuid().ToString('N'); name="$name (5.0)"; tweaks=$resolved
                category='custom'; createdAt=(Get-Date).ToString('o'); version='5.0'; riskLevel='Custom'}
        } elseif ($plan.Ambiguous.Count) {
            return @{Success=$false; Applied=$false; NeedsMigration=$true; Plan=$plan; Error="Unknown or ambiguous tweak ID: $($plan.Ambiguous[0])"}
        }

        # Save to custom profiles
        $safeName = $profileData.name -replace '[^\w\-]', '_'
        $safeName = $safeName.Substring(0,[Math]::Min(60,$safeName.Length))
        $importPath = Join-Path $script:CustomProfilesPath "$safeName`_imported_$([guid]::NewGuid().ToString('N')).json"
        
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
    
    if (!$script:TGFReadOnly -and (Get-Command Write-TGFActivity -ErrorAction SilentlyContinue)) {
        $profileKey=if($ProfileData.id -is [string] -and $ProfileData.id -cmatch '^[A-Za-z0-9._-]{1,128}$'){$ProfileData.id}else{'custom'}
        Write-TGFActivity -Type Profile -Id $profileKey -Success ($successCount -gt 0 -and !$failCount -and !$skippedCount) -Count $successCount -SessionId $TGFChangeSession
    }
    if ($successCount -gt 0 -and !$failCount -and !$skippedCount -and (Get-Command Write-TGFProfileAchievement -ErrorAction SilentlyContinue)) {
        Write-TGFProfileAchievement -Ids $ProfileData.tweaks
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
