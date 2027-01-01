#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Core Tweak Engine
.DESCRIPTION
    Handles Apply/Undo/Probe operations for all tweaks with full journaling.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

param([switch]$ReadOnly)
$script:TGFReadOnly = $ReadOnly.IsPresent
. (Join-Path $PSScriptRoot 'JournalSchema.ps1')
. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')
. (Join-Path $PSScriptRoot 'MouseFix.ps1')
. (Join-Path $PSScriptRoot 'PowerPlan.ps1')
. (Join-Path $PSScriptRoot 'PowerTargets.ps1')
. (Join-Path $PSScriptRoot 'TaskTargets.ps1')
. (Join-Path $PSScriptRoot 'MemoryTargets.ps1')
. (Join-Path $PSScriptRoot 'FirmwareFacts.ps1')
. (Join-Path $PSScriptRoot 'CatalogQuality.ps1')
. (Join-Path $PSScriptRoot 'SessionRollback.ps1')
. (Join-Path $PSScriptRoot 'ServiceChanges.ps1')

function Assert-TGFWriteAccess {
    $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if ($script:TGFReadOnly -or -not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Apply and undo require an elevated session outside preview mode.'
    }
}

# Import required modules
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Configuration
$script:Config = @{
    JournalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal-v51.jsonl"
    BackupPath = Join-Path $env:LOCALAPPDATA "TGF5\backups"
    CatalogPath = Join-Path $script:ModuleRoot "catalog"
    PluginsPath = Join-Path $script:ModuleRoot "plugins"
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🥋 CODE KUNG FU: Advanced Performance Optimizations
# ═══════════════════════════════════════════════════════════════════════════════

# Compiled Regex Cache - 10x faster than runtime regex compilation
$script:CompiledRegex = @{
    # Anti-cheat patterns (used in every compatibility scan)
    AntiCheat = [regex]::new('EasyAntiCheat|BattlEye|Vanguard|FACEIT|GameGuard|Ricochet', 'Compiled,IgnoreCase')
    # Adobe patterns
    Adobe = [regex]::new('Adobe|Photoshop|Premiere|After Effects|Illustrator|Lightroom', 'Compiled,IgnoreCase')
    # Game patterns
    Games = [regex]::new('Valorant|Fortnite|Apex|PUBG|Rainbow Six|Tarkov|Rust|Genshin', 'Compiled,IgnoreCase')
    # VR patterns
    VR = [regex]::new('SteamVR|Oculus|Meta Quest|Vive|Pimax|Virtual Desktop', 'Compiled,IgnoreCase')
    # Dev tools
    DevTools = [regex]::new('Docker|WSL|VMware|VirtualBox|Hyper-V|Visual Studio', 'Compiled,IgnoreCase')
    # Log timestamp extraction
    LogTimestamp = [regex]::new('^\[(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\]', 'Compiled')
}

# HashSet for O(1) tweak ID lookups (vs O(n) array search)
$script:TweakIdCache = $null
function Get-TGFTweakIdSet {
    if (-not $script:TweakIdCache) {
        $catalog = Get-TGFTweakCatalog
        $script:TweakIdCache = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        foreach ($tweak in $catalog) {
            [void]$script:TweakIdCache.Add($tweak.Id)
        }
    }
    return $script:TweakIdCache
}

# StringBuilder factory for efficient string concatenation in loops
function New-TGFStringBuilder {
    param([int]$Capacity = 1024)
    return [System.Text.StringBuilder]::new($Capacity)
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🛡️ SECURITY: Safe Command Execution (replaces Invoke-Expression)
# ═══════════════════════════════════════════════════════════════════════════════

function Invoke-TGFSafeCommand {
    <#
    .SYNOPSIS
        Safely executes a command string without using Invoke-Expression.
    .DESCRIPTION
        Converts command string to ScriptBlock and executes with error handling.
        Includes command validation and logging for security audit.
    .PARAMETER Command
        The command string to execute.
    .PARAMETER Context
        Optional context for logging (e.g., TweakId).
    .PARAMETER AllowedPatterns
        Optional regex patterns that command must match (whitelist).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Command,
        
        [string]$Context = "Unknown",
        
        [string[]]$AllowedPatterns = @()
    )
    
    # Validate command is not empty
    if ([string]::IsNullOrWhiteSpace($Command)) {
        throw "Empty command provided"
    }
    
    if($Command -match '\b(?:Enable|Disable)-MMAgent\b'){throw 'Memory settings require a verified snapshot.'}
    # Optional whitelist validation
    if ($AllowedPatterns.Count -gt 0) {
        $isAllowed = $false
        foreach ($pattern in $AllowedPatterns) {
            if ($Command -match $pattern) {
                $isAllowed = $true
                break
            }
        }
        if (-not $isAllowed) {
            Write-Warning "[SECURITY] Command blocked - doesn't match allowed patterns: $Context"
            throw "Command not in allowed pattern list"
        }
    }
    
    # Convert to ScriptBlock (safer than Invoke-Expression)
    try {
        $scriptBlock = [ScriptBlock]::Create($Command)
    }
    catch {
        Write-Warning "[SECURITY] Invalid command syntax in $Context`: $_"
        throw "Invalid command syntax: $_"
    }
    
    # Execute with error handling
    try {
        # Propagate PowerShell errors and native command failures.
        $ErrorActionPreference = 'Stop'
        $global:LASTEXITCODE = 0
        $result = & $scriptBlock
        if ($global:LASTEXITCODE -ne 0) { throw "Native command failed with exit code $global:LASTEXITCODE" }
        return $result
    }
    catch {
        Write-Warning "[SECURITY] Command execution failed in $Context`: $_"
        throw
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🔮 BLACK MAGIC: Performance Profiling Infrastructure
# ═══════════════════════════════════════════════════════════════════════════════

$script:PerformanceMetrics = [System.Collections.Concurrent.ConcurrentDictionary[string,object]]::new()

function Measure-TGFOperation {
    <#
    .SYNOPSIS
        Measures execution time of an operation and stores metrics.
    .DESCRIPTION
        Wraps any scriptblock with timing and stores results for analysis.
        Supports nested operations and aggregated statistics.
    #>
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][scriptblock]$Operation,
        [switch]$Silent
    )
    
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $result = & $Operation
        $sw.Stop()
        
        # Store metrics
        $key = $Name
        $existing = $script:PerformanceMetrics.GetOrAdd($key, @{ 
            Count = 0; TotalMs = 0; MinMs = [double]::MaxValue; MaxMs = 0; Errors = 0 
        })
        $existing.Count++
        $existing.TotalMs += $sw.Elapsed.TotalMilliseconds
        $existing.MinMs = [Math]::Min($existing.MinMs, $sw.Elapsed.TotalMilliseconds)
        $existing.MaxMs = [Math]::Max($existing.MaxMs, $sw.Elapsed.TotalMilliseconds)
        
        if (-not $Silent) {
            Write-Verbose "[PERF] $Name completed in $([Math]::Round($sw.Elapsed.TotalMilliseconds, 2))ms"
        }
        
        return $result
    }
    catch {
        $sw.Stop()
        $existing = $script:PerformanceMetrics.GetOrAdd($Name, @{ 
            Count = 0; TotalMs = 0; MinMs = [double]::MaxValue; MaxMs = 0; Errors = 0 
        })
        $existing.Errors++
        throw
    }
}

function Get-TGFPerformanceReport {
    <#
    .SYNOPSIS
        Returns performance metrics for all measured operations.
    #>
    $report = @()
    foreach ($kv in $script:PerformanceMetrics.GetEnumerator()) {
        $m = $kv.Value
        $report += [PSCustomObject]@{
            Operation = $kv.Key
            Count = $m.Count
            TotalMs = [Math]::Round($m.TotalMs, 2)
            AvgMs = if ($m.Count -gt 0) { [Math]::Round($m.TotalMs / $m.Count, 2) } else { 0 }
            MinMs = if ($m.MinMs -eq [double]::MaxValue) { 0 } else { [Math]::Round($m.MinMs, 2) }
            MaxMs = [Math]::Round($m.MaxMs, 2)
            Errors = $m.Errors
        }
    }
    return $report | Sort-Object TotalMs -Descending
}

function Reset-TGFPerformanceMetrics {
    $script:PerformanceMetrics.Clear()
}

# ═══════════════════════════════════════════════════════════════════════════════
# ⚡ ULTRA INSTINCT: Catalog Integrity Checksums
# ═══════════════════════════════════════════════════════════════════════════════

function Get-TGFCatalogChecksum {
    <#
    .SYNOPSIS
        Calculates SHA256 checksum for a catalog file.
    .DESCRIPTION
        Used to verify catalog integrity and detect tampering.
    #>
    param([Parameter(Mandatory)][string]$CatalogPath)
    
    if (-not (Test-Path $CatalogPath)) { return $null }
    
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.IO.File]::ReadAllBytes($CatalogPath)
    $hash = $sha256.ComputeHash($bytes)
    return [BitConverter]::ToString($hash) -replace '-', ''
}

function Test-TGFCatalogIntegrity {
    <#
    .SYNOPSIS
        Verifies all catalog files against stored checksums.
    .DESCRIPTION
        Detects if catalog files have been modified unexpectedly.
        Returns list of modified/corrupted catalogs.
    #>
    $checksumFile = Join-Path $env:LOCALAPPDATA "TGF5\catalog_checksums.json"
    $catalogPath = $script:Config.CatalogPath
    $results = @{ Valid = @(); Modified = @(); New = @() }
    
    # Load stored checksums
    $storedChecksums = @{}
    if (Test-Path $checksumFile) {
        $saved = Get-Content -LiteralPath $checksumFile -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($prop in $saved.PSObject.Properties) { $storedChecksums[$prop.Name] = $prop.Value }
    }
    
    # Check each catalog
    $catalogs = Get-ChildItem $catalogPath -Filter "*.json" -ErrorAction SilentlyContinue
    foreach ($cat in $catalogs) {
        $currentHash = Get-TGFCatalogChecksum -CatalogPath $cat.FullName
        $storedHash = $storedChecksums[$cat.Name]
        
        if (-not $storedHash) {
            $results.New += $cat.Name
        }
        elseif ($currentHash -ne $storedHash) {
            $results.Modified += $cat.Name
        }
        else {
            $results.Valid += $cat.Name
        }
    }
    
    return $results
}

function Update-TGFCatalogChecksums {
    <#
    .SYNOPSIS
        Updates stored checksums for all catalog files.
    .DESCRIPTION
        Call after intentional catalog updates to refresh baseline.
    #>
    $checksumFile = Join-Path $env:LOCALAPPDATA "TGF5\catalog_checksums.json"
    $catalogPath = $script:Config.CatalogPath
    $checksums = @{}
    
    $catalogs = Get-ChildItem $catalogPath -Filter "*.json" -ErrorAction SilentlyContinue
    foreach ($cat in $catalogs) {
        $checksums[$cat.Name] = Get-TGFCatalogChecksum -CatalogPath $cat.FullName
    }
    
    # Ensure directory exists
    $dir = Split-Path $checksumFile -Parent
    if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory -Force | Out-Null }
    
    $checksums | ConvertTo-Json | Set-Content $checksumFile -Encoding UTF8
    return $checksums.Count
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🌀 VOODOO: Tweak Dependency & Conflict Resolution
# ═══════════════════════════════════════════════════════════════════════════════

$script:TweakDependencyGraph = @{
    # Tweak groups that affect each other
    TimerGroup = @('TGF-BCD-001', 'TGF-BCD-002', 'TGF-BCD-003', 'TGF-BCD-004', 'TGF-LATE-001', 'TGF-LATE-002', 'TGF-LATE-003', 'TGF-TMR-*')
    HypervisorGroup = @('TGF-LATE-008', 'TGF-VBS-*', 'TGF-HVCI-*', 'TGF-WSL-*')
    SecurityGroup = @('TGF-SEC-*', 'TGF-DEF-*', 'TGF-MIT-*')
    NetworkGroup = @('TGF-NET-*', 'TGF-NETC-*', 'TGF-NETE-*')
}

function Get-TGFTweakDependencies {
    <#
    .SYNOPSIS
        Analyzes tweak dependencies and returns related tweaks.
    .DESCRIPTION
        Given a tweak ID, returns other tweaks that may be affected or required.
    #>
    param([Parameter(Mandatory)][string]$TweakId)
    
    $related = @()
    
    foreach ($group in $script:TweakDependencyGraph.GetEnumerator()) {
        foreach ($pattern in $group.Value) {
            if ($TweakId -like $pattern -or $TweakId -eq $pattern) {
                # Return all other tweaks in this group
                $related += $group.Value | Where-Object { $_ -ne $pattern -and $_ -notlike '*`*' }
                break
            }
        }
    }
    
    # Also check explicit conflicts in catalog
    $catalog = Get-TGFTweakCatalog
    $tweak = $catalog | Where-Object { $_.Id -eq $TweakId } | Select-Object -First 1
    if ($tweak.conflicts) {
        $related += $tweak.conflicts
    }
    
    return $related | Sort-Object -Unique
}

function Test-TGFTweakConflict {
    <#
    .SYNOPSIS
        Checks if applying a tweak would conflict with already-applied tweaks.
    #>
    param(
        [Parameter(Mandatory)][string]$TweakId,
        [string[]]$AppliedTweaks
    )
    
    $conflicts = @()
    $dependencies = Get-TGFTweakDependencies -TweakId $TweakId
    
    foreach ($dep in $dependencies) {
        if ($dep -in $AppliedTweaks) {
            $conflicts += @{
                TweakId = $TweakId
                ConflictsWith = $dep
                Reason = "Both tweaks affect the same system component"
            }
        }
    }
    
    return $conflicts
}

# ═══════════════════════════════════════════════════════════════════════════════
# 💀 DEAD CODE DETECTOR
# ═══════════════════════════════════════════════════════════════════════════════

function Find-TGFUnusedFunctions {
    <#
    .SYNOPSIS
        Finds potentially unused functions in the codebase.
    .DESCRIPTION
        Scans all .ps1 files and identifies functions that are defined but never called.
        Note: May have false positives for dynamically called functions.
    #>
    param([string]$SearchPath = $script:ModuleRoot)
    
    $allFiles = Get-ChildItem $SearchPath -Recurse -Include "*.ps1" -ErrorAction SilentlyContinue
    $definedFunctions = @{}
    $calledFunctions = @{}
    
    foreach ($file in $allFiles) {
        $content = Get-Content $file.FullName -Raw -ErrorAction SilentlyContinue
        if (-not $content) { continue }
        
        # Find function definitions
        $funcMatches = [regex]::Matches($content, 'function\s+([\w-]+)')
        foreach ($m in $funcMatches) {
            $funcName = $m.Groups[1].Value
            $definedFunctions[$funcName] = $file.Name
        }
        
        # Find function calls (simple heuristic)
        $callMatches = [regex]::Matches($content, '(?<!function\s)([\w]+-TGF[\w]+|TGF[\w]+)')
        foreach ($m in $callMatches) {
            $calledFunctions[$m.Groups[1].Value] = $true
        }
    }
    
    # Find unused
    $unused = @()
    foreach ($func in $definedFunctions.Keys) {
        if (-not $calledFunctions[$func] -and $func -match 'TGF') {
            $unused += [PSCustomObject]@{
                Function = $func
                DefinedIn = $definedFunctions[$func]
            }
        }
    }
    
    return $unused
}

# Cached OS info (avoids repeated WMI queries - ~200ms savings per call)
$script:CachedOSInfo = $null
function Get-TGFCachedOSInfo {
    if (-not $script:CachedOSInfo) {
        $os = Get-CimInstance Win32_OperatingSystem
        $build = [int]$os.BuildNumber
        $script:CachedOSInfo = @{
            Build = $build
            Revision = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name UBR -ErrorAction SilentlyContinue).UBR
            EditionID = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name EditionID -ErrorAction SilentlyContinue).EditionID
            OperatingSystemSKU = $os.OperatingSystemSKU
            Caption = $os.Caption
            IsW10 = $build -ge 17763 -and $build -lt 22000
            IsW11 = $build -ge 22000
            IsLTSC = $os.Caption -match "LTSC|LTSB"
            Version = $os.Version
        }
    }
    return $script:CachedOSInfo
}

# Ensure directories exist
function Initialize-TGFEnvironment {
    $paths = @(
        (Split-Path $script:Config.JournalPath -Parent),
        $script:Config.BackupPath,
        $script:Config.CatalogPath,
        $script:Config.PluginsPath
    )
    foreach ($path in $paths) {
        if (-not (Test-Path $path)) {
            New-Item -Path $path -ItemType Directory -Force | Out-Null
        }
    }
}

# Risk level enum
enum TweakRisk {
    Safe          # S - No risk, easily reversible
    Fast          # F - Minor risk, performance-focused  
    Experimental  # X - High risk, experts only
}

# Tweak recommendation enum
enum TweakRecommendation {
    Recommended
    NotRecommended
    Experimental
    Verify
}

# Tweak definition class
class TGFTweak {
    [string]$Id
    [string]$Name
    [string]$NameDE
    [string]$Description
    [string]$DescriptionDE
    [string]$Category
    [TweakRisk]$Risk
    [TweakRecommendation]$Recommendation
    [string[]]$Tags
    [string[]]$Scope  # W10, W11, LTSC
    [int]$MinBuild
    [int]$MinWindows11Build
    [int]$MaxBuild
    [int]$MinRevision
    [int[]]$RevisionBuilds
    [string[]]$Editions
    [bool]$RequiresReboot
    [string]$ApplyCommand
    [string]$UndoCommand
    [string]$ProbeCommand
    [string]$Confidence  # High, Medium, Low
    [string]$Why
    [string]$WhyDE
    [string]$Notes
    [string]$NotesDE
    [bool]$BeginnerSafe
    [hashtable]$Quality
    [string]$PolicyTemplate
    [string]$SourceUrl

    TGFTweak() {}

    [bool] IsApplicable() {
        # Use cached OS info to avoid repeated WMI queries
        $os = Get-TGFCachedOSInfo
        
        if ($this.MinBuild -gt 0 -and $os.Build -lt $this.MinBuild) { return $false }
        if ($os.IsW11 -and $this.MinWindows11Build -gt 0 -and $os.Build -lt $this.MinWindows11Build) { return $false }
        if ($this.MinRevision -gt 0 -and $os.Build -in $this.RevisionBuilds -and [int]$os.Revision -lt $this.MinRevision) { return $false }
        if ($this.MaxBuild -gt 0 -and $os.Build -gt $this.MaxBuild) { return $false }
        if ($this.Editions.Count -gt 0 -and $os.EditionID -notin $this.Editions) {
            # PRODUCT_ENTERPRISE_S_EVALUATION (0x81) exposes LTSC policy templates.
            # Keep the actual edition for display, licensing and non-policy features.
            if (-not ($this.PolicyTemplate -and $os.IsLTSC -and $os.EditionID -eq 'EnterpriseSEval' -and
                      $os.OperatingSystemSKU -eq 129 -and $this.Editions -contains 'EnterpriseS')) { return $false }
        }
        if ($this.Scope -contains "W10" -and $os.IsW10) { return $true }
        if ($this.Scope -contains "W11" -and $os.IsW11) { return $true }
        if ($this.Scope -contains "LTSC" -and $os.IsLTSC) { return $true }
        
        return $false
    }
}

# Journal entry for tracking changes
class JournalEntry {
    [string]$SessionId
    [datetime]$Timestamp
    [string]$TweakId
    [string]$Action  # Apply, Undo, Probe
    [string]$User
    [string]$Build
    [hashtable]$StateBefore
    [hashtable]$StateAfter
    [bool]$Success
    [string]$ErrorMessage
}

# Write to journal
function Write-TGFJournal {
    param(
        [Parameter(Mandatory)]
        [JournalEntry]$Entry
    )
    
    if (-not $Entry.SessionId) {
        $Entry.SessionId = if ($TGFChangeSession) { $TGFChangeSession } else { [guid]::NewGuid().ToString('N') }
    }
    $journalPath = $script:Config.JournalPath
    $json = $Entry | ConvertTo-Json -Compress -Depth 6
    Add-Content -LiteralPath $journalPath -Value $json -Encoding UTF8 -ErrorAction Stop
}

# Probe current state before applying tweak
function Invoke-TGFProbe {
    param(
        [Parameter(Mandatory)]
        [TGFTweak]$Tweak
    )
    
    $result = @{
        TweakId = $Tweak.Id
        Timestamp = Get-Date
        State = @{}
        Success = $false
    }
    
    try {
        $plan = @(Get-TGFRegistryPlan $Tweak.ApplyCommand)
        if ($plan.Count) {
            $result.State = @{ Value = (Test-TGFRegistryPlan $plan) }
        } elseif ($servicePlan = Get-TGFServicePlan $Tweak.ApplyCommand) {
            $result.State = @{ Value = (Test-TGFServicePlan $servicePlan) }
        } elseif ($powerPlan = Get-TGFPowerTargetPlan $Tweak.ApplyCommand) {
            $result.State = @{ Value = (Test-TGFPowerTargetPlan $powerPlan) }
        } elseif ($taskPlan = Get-TGFTaskTargetPlan $Tweak.ApplyCommand) {
            $result.State = @{ Value = (Test-TGFTaskTargetPlan $taskPlan) }
        } elseif ($memory = Get-TGFMemoryTargetPlan $Tweak.Id $Tweak.ApplyCommand) {
            $result.State = @{ Value = ((Get-TGFMemoryState).($memory.Name) -eq $memory.Enabled) }
        } elseif ($Tweak.Id -cmatch '^TGF-BIOS-0(0[1-9]|1[0-5])$') {
            $result.State = @{ Value = (Get-TGFFirmwareReport -Id $Tweak.Id) }
        } elseif ($Tweak.ProbeCommand -and $Tweak.ProbeCommand -notin @('$true','$false')) {
            $probeResult = Invoke-TGFSafeCommand -Command $Tweak.ProbeCommand -Context "Probe:$($Tweak.Id)"
            $result.State = @{ Value = $probeResult }
        }
        $result.Success = $true
    }
    catch {
        $result.ErrorMessage = $_.Exception.Message
    }
    
    return $result
}

# Apply a tweak
function Invoke-TGFApplyCore {
    param(
        [Parameter(Mandatory)]
        [TGFTweak]$Tweak,
        
        [switch]$DryRun,
        
        [switch]$Force
    )
    
    if ($Tweak.Quality.Blocked) {
        return @{ Success=$false; TweakId=$Tweak.Id; Reason='Blocked'; Error=$Tweak.Quality.Reason }
    }
    if (-not $Tweak.IsApplicable()) {
        return @{ Success = $false; Error = "Not applicable: $($Tweak.Id)"; Reason = 'NotApplicable' }
    }
    if ($Tweak.ApplyCommand -match '^\s*Write-Host\b') {
        return @{ Success = $false; Reason = 'Manual'; Error = $Tweak.ApplyCommand; TweakId = $Tweak.Id }
    }
    if ($Tweak.Id -cmatch '^TGF-BIOS-0(0[1-9]|1[0-5])$') {
        if ($DryRun) { return @{Success=$true;DryRun=$true;ReadOnly=$true;Changed=$false;TweakId=$Tweak.Id;Command=$Tweak.ApplyCommand} }
        return @{Success=$false;Reason='ReadOnly';TweakId=$Tweak.Id;Error='Use Hardware Doctor to read this firmware report.'}
    }
    if ($DryRun) { return @{ Success = $true; DryRun = $true; TweakId = $Tweak.Id; Command = $Tweak.ApplyCommand } }
    Assert-TGFWriteAccess

    # Probe before
    $stateBefore = Invoke-TGFProbe -Tweak $Tweak
    if ($Tweak.ProbeCommand -and -not $stateBefore.Success) { return @{ Success = $false; Error = "Probe failed: $($stateBefore.ErrorMessage)"; TweakId = $Tweak.Id } }
    
    $entry = [JournalEntry]@{
        Timestamp = Get-Date
        TweakId = $Tweak.Id
        Action = "Apply"
        User = $env:USERNAME
        Build = (Get-TGFCachedOSInfo).Build
        StateBefore = $stateBefore.State
        Success = $false
    }
    
    try {
        $plan = @(Get-TGFRegistryPlan $Tweak.ApplyCommand)
        if ($plan.Count) {
            Invoke-TGFRegistryChange -Id $Tweak.Id -Plan $plan
        } elseif ($servicePlan = Get-TGFServicePlan $Tweak.ApplyCommand) {
            $null = Invoke-TGFServiceChange -Id $Tweak.Id -Plan $servicePlan
        } elseif ($powerPlan = Get-TGFPowerTargetPlan $Tweak.ApplyCommand) {
            $null = Invoke-TGFPowerTargetChange -Id $Tweak.Id -Plan $powerPlan
        } elseif ($taskPlan = Get-TGFTaskTargetPlan $Tweak.ApplyCommand) {
            $null = Invoke-TGFTaskTargetChange -Id $Tweak.Id -Plan $taskPlan
        } elseif ($memory = Get-TGFMemoryTargetPlan $Tweak.Id $Tweak.ApplyCommand) {
            $null = Invoke-TGFMemoryTargetChange $memory
        } elseif ($Tweak.ApplyCommand -eq 'Set-TGFUltimatePlan') {
            Set-TGFUltimatePlan -OwnerId $Tweak.Id
        } elseif ($Tweak.ApplyCommand -match '^\s*Stop-Service\b') {
            throw 'Service plan is unsupported. No changes were made.'
        } else {
            $null = Invoke-TGFSafeCommand -Command $Tweak.ApplyCommand -Context "Apply:$($Tweak.Id)"
        }

        # Never turn an explicit negative readback into a successful journal record.
        $stateAfter = Invoke-TGFProbe -Tweak $Tweak
        if ($Tweak.ProbeCommand -and -not $stateAfter.Success) { throw "Probe failed for $($Tweak.Id): $($stateAfter.ErrorMessage)" }
        if (-not $Tweak.RequiresReboot -and $stateAfter.State.Value -is [bool] -and -not $stateAfter.State.Value) {
            throw "State verification failed for $($Tweak.Id)"
        }
        $entry.StateAfter = $stateAfter.State
        $entry.Success = $true
        
        Write-TGFJournal -Entry $entry
        
        return @{
            Success = $true
            TweakId = $Tweak.Id
            RequiresReboot = $Tweak.RequiresReboot
            StateBefore = $stateBefore.State
            StateAfter = $stateAfter.State
        }
    }
    catch {
        $entry.Success = $false
        $entry.ErrorMessage = $_.Exception.Message
        try { Write-TGFJournal -Entry $entry } catch { Write-Warning "Journal write failed: $($_.Exception.Message)" }

        return @{
            Success = $false
            TweakId = $Tweak.Id
            Error = $_.Exception.Message
        }
    }
}

# Undo a tweak
function Invoke-TGFUndoCore {
    param(
        [Parameter(Mandatory)]
        [TGFTweak]$Tweak,
        
        [switch]$DryRun
    )
    
    $plan = @(Get-TGFRegistryPlan $Tweak.ApplyCommand)
    $servicePlan = Get-TGFServicePlan $Tweak.ApplyCommand
    $powerPlan = Get-TGFPowerTargetPlan $Tweak.ApplyCommand
    $taskPlan = Get-TGFTaskTargetPlan $Tweak.ApplyCommand
    $memory = Get-TGFMemoryTargetPlan $Tweak.Id $Tweak.ApplyCommand
    if (-not $memory -and -not $taskPlan -and -not $servicePlan -and -not $powerPlan -and -not $plan.Count -and (-not $Tweak.UndoCommand -or $Tweak.UndoCommand -match '^\s*Write-Host\b')) {
        return @{ Success = $false; Reason = 'Manual'; Error = "No automatic undo for $($Tweak.Id)" }
    }
    if ($DryRun) { return @{ Success = $true; DryRun = $true; TweakId = $Tweak.Id } }
    Assert-TGFWriteAccess
    $stateBefore = Invoke-TGFProbe -Tweak $Tweak
    if ($Tweak.ProbeCommand -and -not $stateBefore.Success -and $Tweak.ApplyCommand -ne 'Set-TGFMouseFix') { return @{ Success = $false; Error = "Probe failed: $($stateBefore.ErrorMessage)"; TweakId = $Tweak.Id } }

    $entry = [JournalEntry]@{
        Timestamp = Get-Date
        TweakId = $Tweak.Id
        Action = "Undo"
        User = $env:USERNAME
        Build = (Get-TGFCachedOSInfo).Build
        StateBefore = $stateBefore.State
        Success = $false
    }
    
    try {
        if ($plan.Count) {
            Invoke-TGFRegistryChange -Id $Tweak.Id -Plan $plan -Undo -KeepSnapshot
        } elseif ($servicePlan) {
            $null = Invoke-TGFServiceChange -Id $Tweak.Id -Plan $servicePlan -Undo -KeepSnapshot
        } elseif ($powerPlan) {
            $null = Invoke-TGFPowerTargetChange -Id $Tweak.Id -Plan $powerPlan -Undo -KeepSnapshot
        } elseif ($taskPlan) {
            $null = Invoke-TGFTaskTargetChange -Id $Tweak.Id -Plan $taskPlan -Undo -KeepSnapshot
        } elseif ($memory) {
            $null = Invoke-TGFMemoryTargetChange $memory -Undo -KeepSnapshot
        } elseif ($Tweak.ApplyCommand -eq 'Set-TGFMouseFix') {
            Undo-TGFMouseFix -KeepSnapshot
        } elseif ($Tweak.ApplyCommand -eq 'Set-TGFUltimatePlan') {
            Undo-TGFUltimatePlan -OwnerId $Tweak.Id
        } elseif ($Tweak.ApplyCommand -match '^\s*Stop-Service\b') {
            throw 'This operation has no service snapshot.'
        } else {
            $null = Invoke-TGFSafeCommand -Command $Tweak.UndoCommand -Context "Undo:$($Tweak.Id)"
        }

        $stateAfter = Invoke-TGFProbe -Tweak $Tweak
        if ($Tweak.ProbeCommand -and -not $stateAfter.Success -and $Tweak.ApplyCommand -ne 'Set-TGFMouseFix') { throw "Probe failed after undo: $($stateAfter.ErrorMessage)" }
        $entry.StateAfter = $stateAfter.State
        $entry.Success = $true
        
        Write-TGFJournal -Entry $entry
        $cleanupWarning = $null
        try {
        if ($plan.Count -or $Tweak.ApplyCommand -eq 'Set-TGFMouseFix') {
            Remove-Item -LiteralPath (Join-Path $script:Config.BackupPath "$($Tweak.Id).clixml") -ErrorAction Stop
        } elseif ($servicePlan) {
            Clear-TGFServiceSnapshot (Join-Path $env:LOCALAPPDATA "TGF5\service-state\$($servicePlan.Name).json")
        } elseif ($powerPlan) {
            Remove-TGFPowerTargetSnapshot (Join-Path $script:TGFPowerTargetFolder "$($Tweak.Id).json")
        } elseif ($taskPlan) {
            Remove-TGFTaskTargetSnapshot (Join-Path $script:TGFTaskTargetFolder "$($Tweak.Id).json")
        } elseif ($memory) {
            Remove-Item -LiteralPath (Get-TGFMemoryTargetPath $memory.Name) -ErrorAction Stop
        }
        } catch {
            # The undo and its journal record are already confirmed. Keep the
            # recovery snapshot and report cleanup separately; do not redo undo.
            $cleanupWarning = (Get-TGFRollbackText 'Rücknahme bestätigt, aber Sicherung konnte nicht entfernt werden. Sicherung vor erneutem Versuch prüfen.')
        }
        return @{
            Success = $true
            TweakId = $Tweak.Id
            RequiresReboot = $Tweak.RequiresReboot
            CleanupPending = [bool]$cleanupWarning
            Warning = $cleanupWarning
        }
    }
    catch {
        $entry.Success = $false
        $entry.ErrorMessage = $_.Exception.Message
        try { Write-TGFJournal -Entry $entry } catch { Write-Warning "Journal write failed: $($_.Exception.Message)" }

        return @{
            Success = $false
            TweakId = $Tweak.Id
            Error = $_.Exception.Message
        }
    }
}

function Invoke-TGFApply {
    param([Parameter(Mandatory)][TGFTweak]$Tweak, [switch]$DryRun, [switch]$Force)
    Invoke-TGFSerialized { Invoke-TGFApplyCore -Tweak $Tweak -DryRun:$DryRun -Force:$Force }
}
function Invoke-TGFUndo {
    param([Parameter(Mandatory)][TGFTweak]$Tweak, [switch]$DryRun)
    Invoke-TGFSerialized { Invoke-TGFUndoCore -Tweak $Tweak -DryRun:$DryRun }
}
# Create system restore point
function New-TGFRestorePoint {
    param(
        [string]$Description = "TGF Tuning Pack 5.0 - Before Apply"
    )
    
    try {
        # Check if System Restore is enabled
        $null = Get-ComputerRestorePoint -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description $Description -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
        return @{ Success = $true; Description = $Description }
    }
    catch {
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

# Export registry backup
function Export-TGFRegistryBackup {
    param(
        [string]$BackupName = "TGF_Backup_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
    )
    
    $backupDir = Join-Path $script:Config.BackupPath $BackupName
    New-Item -Path $backupDir -ItemType Directory -Force | Out-Null
    
    $hives = @(
        @{ Path = "HKLM\SOFTWARE\Policies"; File = "policies_hklm.reg" },
        @{ Path = "HKCU\SOFTWARE\Policies"; File = "policies_hkcu.reg" },
        @{ Path = "HKLM\SYSTEM\CurrentControlSet\Control"; File = "control.reg" },
        @{ Path = "HKLM\SYSTEM\CurrentControlSet\Services"; File = "services.reg" }
    )
    
    $results = @()
    foreach ($hive in $hives) {
        $file = Join-Path $backupDir $hive.File
        try {
            & reg.exe export $hive.Path $file /y 2>$null
            if ($LASTEXITCODE -ne 0) { throw "Registry export failed with exit code $LASTEXITCODE" }
            $results += @{ Hive = $hive.Path; File = $file; Success = $true }
        }
        catch {
            $results += @{ Hive = $hive.Path; Success = $false; Error = $_.Exception.Message }
        }
    }
    
    return @{
        Success = (@($results | Where-Object { -not $_.Success }).Count -eq 0)
        BackupPath = $backupDir
        Results = $results
    }
}

# Get system info for compatibility checks
function Get-TGFSystemInfo {
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    
    # Get real GPU, filtering out virtual/USB display adapters
    $allGpus = Get-CimInstance Win32_VideoController
    $gpu = $allGpus | Where-Object { 
        $_.Name -notmatch 'DisplayLink|USB.*Display|Virtual|Microsoft Basic|Remote Desktop' -and
        $_.Name -match 'NVIDIA|AMD|Radeon|GeForce|Intel|RTX|GTX|RX\s?\d|Arc|Quadro|FirePro|Vega'
    } | Select-Object -First 1
    
    # Fallback: if no "real" GPU found, try any non-DisplayLink/non-Virtual
    if (-not $gpu) {
        $gpu = $allGpus | Where-Object { 
            $_.Name -notmatch 'DisplayLink|USB.*Display|Virtual|Microsoft Basic|Remote Desktop'
        } | Select-Object -First 1
    }
    
    # Final fallback
    if (-not $gpu) { $gpu = $allGpus | Select-Object -First 1 }
    
    $isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] "Administrator")
    
    $rebootPending = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending"
    
    return @{
        OSName = $os.Caption
        OSVersion = $os.Version
        OSBuild = $os.BuildNumber
        IsWindows10 = [int]$os.BuildNumber -ge 17763 -and [int]$os.BuildNumber -lt 22000
        IsWindows11 = [int]$os.BuildNumber -ge 22000
        IsLTSC = $os.Caption -match "LTSC|LTSB"
        IsAdmin = $isAdmin
        RebootPending = $rebootPending
        CPU = $cpu.Name
        GPU = $gpu.Name
        RAM = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
        Architecture = $env:PROCESSOR_ARCHITECTURE
    }
}

# Load tweaks from catalog
function Get-TGFTweakCatalog {
    param(
        [string]$Category,
        [TweakRisk]$MaxRisk,
        [switch]$BeginnerSafeOnly
    )
    
    $catalogPath = $script:Config.CatalogPath
    $tweaks = [Collections.Generic.List[object]]::new()
    $known = @{}

    # Load from JSON files
    $files = @(Get-ChildItem -LiteralPath $catalogPath -Filter "*.json" -File -ErrorAction Stop)
    if (-not $files.Count) { throw "No catalog files found in $catalogPath" }
    foreach ($file in $files) {
        try {
            $data = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            foreach ($item in $data.tweaks) {
                $tweak = [TGFTweak]@{
                    Id = $item.id
                    Name = $item.name
                    NameDE = $item.nameDE
                    Description = $item.description
                    DescriptionDE = $item.descriptionDE
                    Category = $item.category
                    Risk = [TweakRisk]$item.risk
                    Recommendation = [TweakRecommendation]$item.recommendation
                    Tags = $item.tags
                    Scope = $item.scope
                    MinBuild = $item.minBuild
                    MinWindows11Build = $item.minWindows11Build
                    MaxBuild = $item.maxBuild
                    MinRevision = $item.minRevision
                    RevisionBuilds = $item.revisionBuilds
                    Editions = $item.editions
                    RequiresReboot = $item.requiresReboot
                    ApplyCommand = $item.applyCommand
                    UndoCommand = $item.undoCommand
                    ProbeCommand = $item.probeCommand
                    Confidence = $item.confidence
                    Why = $item.why
                    WhyDE = $item.whyDE
                    Notes = $item.notes
                    NotesDE = $item.notesDE
                    BeginnerSafe = $item.beginnerSafe
                    PolicyTemplate = $item.policyTemplate
                    SourceUrl = $item.source
                }
                if (-not $tweak.Id -or $known.ContainsKey($tweak.Id)) { throw "Missing or duplicate ID: $($tweak.Id)" }
                $known[$tweak.Id] = $true
                $tweaks.Add($tweak)
            }
        }
        catch {
            throw "Failed to load catalog file: $($file.Name) - $($_.Exception.Message)"
        }
    }
    
    # Attach the same decisions to CLI, profiles and WPF. Preserve all IDs for migration and undo.
    $quality = Get-TGFCatalogQuality -Catalog $tweaks.ToArray()
    foreach ($tweak in $tweaks) { $tweak.Quality = $quality[$tweak.Id] }

    # Filter
    if ($Category) {
        $tweaks = $tweaks | Where-Object { $_.Category -eq $Category }
    }
    if ($PSBoundParameters.ContainsKey("MaxRisk")) {
        $tweaks = $tweaks | Where-Object { $_.Risk -le $MaxRisk }
    }
    if ($BeginnerSafeOnly) {
        # Beginner view only offers reviewed choices from the built-in starter profiles.
        $reviewed = @{}
        $easy=@(Get-ChildItem (Join-Path $script:ModuleRoot 'profiles') -Filter 'Easy*.json' -File|ForEach-Object BaseName)
        foreach ($name in (@('SanfterBoost','GamingLight','GameVoice','PrivacyLight','AudioProduction','Studio','Streaming','Precision','FileStudio')+$easy)) {
            foreach ($id in (Get-TGFProfileDefinition $name).tweaks) { $reviewed[$id] = $true }
        }
        $tweaks = $tweaks | Where-Object { $reviewed[$_.Id] -and $_.BeginnerSafe -and $_.Risk -eq 'Safe' -and $_.Recommendation -eq 'Recommended' }
    }
    
    return $tweaks
}

function Get-TGFProfileDefinition {
    param([ValidatePattern('^[a-zA-Z0-9_-]+$')][string]$ProfileName)
    $path = Join-Path $script:ModuleRoot "profiles\$ProfileName.json"
    $item = Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    if ($item.id -ne $ProfileName -or -not $item.tweaks.Count) { throw "Invalid profile: $ProfileName" }
    return $item
}

function Write-TGFProfileAchievement {
    param([string[]]$Ids)
    if ($script:TGFReadOnly -or !$Ids.Count) { return }
    try {
        # Two copies of the same selection count once. No user-supplied names,
        # paths or hardware IDs are stored in the local progress file.
        $active=@(Get-TGFAppliedTweaks)
        if (@($Ids | Where-Object {$_ -notin $active}).Count) { return }
        $key=(@($Ids | ForEach-Object {$_.ToUpperInvariant()} | Sort-Object -Unique) -join ',')
        $hash=[Security.Cryptography.SHA256]::Create()
        try { $identity=[BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($key))).Replace('-','') }
        finally { $hash.Dispose() }
        . (Join-Path $PSScriptRoot 'SocialFeatures.ps1')
        Add-TGFVerifiedAchievementEvent -Kind Profile -EvidenceId $identity -Confirmed
    } catch { Write-Warning "Profile progress could not be saved. $_" }
}

function Get-TGFAppliedTweaks {
    param([switch]$Legacy)
    $active = [ordered]@{}
    $source = if ($Legacy) { Join-Path $env:LOCALAPPDATA 'TGF5\journal.jsonl' } else { $script:Config.JournalPath }
    if (Test-Path -LiteralPath $source) {
        $lineNumber = 0
        foreach ($line in (Get-Content -LiteralPath $source -Encoding UTF8 -ErrorAction Stop)) {
            $lineNumber++
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            try { $item = $line | ConvertFrom-Json -ErrorAction Stop } catch { throw ((Get-TGFRollbackText 'Journalzeile {0} ist ungültig; aktive Tweaks können nicht bestimmt werden.') -f $lineNumber) }
            if ($null -eq $item -or $item.Success -isnot [bool] -or $item.TweakId -isnot [string] -or [string]::IsNullOrWhiteSpace($item.TweakId) -or $item.Action -cnotin @('Apply','Undo','Probe')) { throw ((Get-TGFRollbackText 'Journalzeile {0} enthält unvollständige Aktionsdaten; aktive Tweaks können nicht bestimmt werden.') -f $lineNumber) }
            if (-not $item.Success) { continue }
            if ($item.Action -eq 'Undo') { $active.Remove($item.TweakId) }
            if ($item.Action -eq 'Apply') { $active[$item.TweakId] = $item }
        }
    }
    return $active.Keys
}

function Get-TGFRecoveryIds {
    $ids = @{}
    $ultimateOwner=Get-TGFUltimateRecoveryId
    if($ultimateOwner){$ids[$ultimateOwner]=$true}
    if (Test-Path -LiteralPath $script:Config.BackupPath -PathType Container) {
        foreach ($file in @(Get-ChildItem -LiteralPath $script:Config.BackupPath -Filter '*.clixml' -File -ErrorAction Stop)) {
            if ($file.BaseName -notmatch '^[A-Za-z0-9_-]+$' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
            $records = @(Import-Clixml -LiteralPath $file.FullName -ErrorAction Stop)
            if (-not $records.Count) { throw "Invalid recovery snapshot: $($file.Name)" }
            foreach ($record in $records) {
                $defaultKeyboard = $record.Path -ieq 'HKU:\.DEFAULT\Control Panel\Keyboard' -and $record.Name -ieq 'InitialKeyboardIndicators'
                if ((!$defaultKeyboard -and $record.Path -notmatch '^HK(CU|LM):\\') -or $null -eq $record.Name -or $null -eq $record.Exists) { throw "Invalid recovery snapshot: $($file.Name)" }
            }
            $ids[$file.BaseName] = $true
        }
    }
    $serviceDir = Join-Path $env:LOCALAPPDATA 'TGF5\service-state'
    if (Test-Path -LiteralPath $serviceDir -PathType Container) {
        foreach ($file in @(Get-ChildItem -LiteralPath $serviceDir -Filter '*.json' -File -ErrorAction Stop)) {
            if ($file.BaseName -notmatch '^[A-Za-z0-9_.-]+$' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
            $record = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            if ($record.Id -notmatch '^[A-Za-z0-9_-]+$' -or $record.Name -ine $file.BaseName) { throw "Invalid service snapshot: $($file.Name)" }
            $ids[$record.Id] = $true
        }
    }
    if (Test-Path -LiteralPath $script:TGFPowerTargetFolder -PathType Container) {
        foreach ($file in @(Get-ChildItem -LiteralPath $script:TGFPowerTargetFolder -Filter '*.json' -File -ErrorAction Stop)) {
            $record=Read-TGFPowerTargetSnapshot $file.FullName
            if ($record.Id -cne $file.BaseName -or $record.Id -notmatch '^[A-Za-z0-9_-]+$' -or $record.Version -ne 1 -or !$record.Targets.Count) { throw "Ungültige Energiesicherung $($file.Name)" }
            $ids[$file.BaseName]=$true
        }
    }
    if (Test-Path -LiteralPath $script:TGFTaskTargetFolder -PathType Container) {
        foreach ($file in @(Get-ChildItem -LiteralPath $script:TGFTaskTargetFolder -Filter '*.json' -File -ErrorAction Stop)) {
            $record=Read-TGFTaskTargetSnapshot $file.FullName
            if ($record.Id -cne $file.BaseName -or $record.Id -notmatch '^[A-Za-z0-9_-]+$' -or $record.Version -ne 1 -or $record.Path -cnotin $script:TGFAllowedTasks){throw "Ungültige Aufgabensicherung $($file.Name)"}
            $ids[$file.BaseName]=$true
        }
    }
    if (Test-Path -LiteralPath $script:TGFMemoryTargetFolder -PathType Container) {
        foreach ($name in $script:TGFMemoryAliases.Keys) {
            $record=Read-TGFMemoryTargetSnapshot $name
            if ($record) { $ids[$record.Id]=$true }
        }
    }
    return @($ids.Keys)
}
function Get-TGFTweakTargets {
    param($Tweak)
    $registry = @(Get-TGFRegistryPlan $Tweak.ApplyCommand)
    if ($Tweak.ApplyCommand -eq 'Set-TGFMouseFix') { $registry = @(Get-TGFMousePlan 100) }
    if ($registry.Count) {
        foreach ($target in $registry) { "$($target.Path)\$($target.Name)" }
        return
    }
    $service = Get-TGFServicePlan $Tweak.ApplyCommand
    if ($service) { "service/$($service.Name)" }
    elseif ($Tweak.ApplyCommand -eq 'Set-TGFUltimatePlan') { 'power/active' }
    elseif ($task = Get-TGFTaskTargetPlan $Tweak.ApplyCommand) { "task/$($task.Path)" }
    elseif ($memory = Get-TGFMemoryTargetPlan $Tweak.Id $Tweak.ApplyCommand) { "memory/$($memory.Name)" }
    elseif ($power = Get-TGFPowerTargetPlan $Tweak.ApplyCommand) {
        foreach ($target in $power.Targets) { "power/$($target.Mode)/$($target.Group)/$($target.Guid)" }
    }
}

function Get-TGFActiveTargets {
    param([array]$Catalog, [string[]]$ActiveIds)
    $active = @{}; foreach ($id in $ActiveIds) { $active[$id] = $true }
    $targets = @{}
    foreach ($tweak in $Catalog) {
        if (-not $active.ContainsKey($tweak.Id)) { continue }
        foreach ($key in (Get-TGFTweakTargets $tweak)) { $targets[$key] = $tweak.Id }
    }
    return $targets
}

function Assert-TGFBatchTargets {
    param([array]$Catalog, [string[]]$Ids)
    $index = @{}
    foreach ($item in $Catalog) { $index[$item.Id] = $item }
    $owners = Get-TGFActiveTargets -Catalog $Catalog -ActiveIds (@(Get-TGFAppliedTweaks) + @(Get-TGFRecoveryIds))
    foreach ($id in $Ids) {
        if (-not $index.ContainsKey($id)) { throw "Unbekannte Kennung $id" }
        if ($index[$id].Quality.Blocked) { throw "Gesperrt: $id. $($index[$id].Quality.Reason)" }
        foreach ($key in (Get-TGFTweakTargets $index[$id])) {
            if ($owners[$key] -and $owners[$key] -ne $id) {
                throw "Zielkonflikt zwischen $id und $($owners[$key]). Vor dem Anwenden die Auswahl prüfen."
            }
            $owners[$key] = $id
        }
    }
}

# Batch apply profile
function Invoke-TGFProfile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ProfileName,
        
        [switch]$DryRun,
        
        [switch]$CreateRestorePoint,
        
        [hashtable]$CompatibilityResult
    )
    
    $TGFChangeSession = [guid]::NewGuid().ToString("N")
    $profileData = Get-TGFProfileDefinition $ProfileName
    $catalog = @(Get-TGFTweakCatalog)
    $index = @{}
    foreach ($item in $catalog) { $index[$item.Id] = $item }
    $seen = @{}
    foreach ($id in $profileData.tweaks) {
        if (-not $index.ContainsKey($id) -or $seen.ContainsKey($id)) { throw "Missing or duplicate tweak in $ProfileName - $id" }
        $seen[$id] = $true
        if ($profileData.targetAudience -eq 'beginner' -and
            (-not $index[$id].BeginnerSafe -or $index[$id].Risk -ne 'Safe' -or $index[$id].Recommendation -ne 'Recommended')) {
            throw "Unsuitable beginner tweak: $id"
        }
    }
    if (-not $DryRun) {
        Assert-TGFWriteAccess
        Assert-TGFBatchTargets -Catalog $catalog -Ids $profileData.tweaks
    }
    if (-not $CompatibilityResult) { $CompatibilityResult = Get-TGFSystemCompatibility }
    if ($CompatibilityResult.Success -eq $false) { throw "Compatibility check failed: $($CompatibilityResult.Error)" }

    Write-Host "╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║  TGF Tuning Pack 5.0 - Applying Profile: $ProfileName" -ForegroundColor Cyan
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    if ($CreateRestorePoint -and -not $DryRun) {
        Write-Host "`n[*] Creating restore point..." -ForegroundColor Yellow
        $rp = New-TGFRestorePoint -Description "TGF5 - Before $ProfileName"
        if ($rp.Success) {
            Write-Host "[+] Restore point created." -ForegroundColor Green
        } else {
            Write-Warning "Failed to create restore point: $($rp.Error)"
        }
    }
    
    $results = @()
    $skippedTweaks = @()
    
    foreach ($tweakId in $profileData.tweaks) {
        $tweak = $index[$tweakId]
        if (-not $tweak.IsApplicable()) {
            $skippedTweaks += @{ TweakId = $tweakId; Name = $tweak.Name; Reasons = @('Windows version') }
            continue
        }
        if ($tweak) {
            # Check compatibility if result is provided
            if ($CompatibilityResult -and $CompatibilityResult.UnsafeTweaks -and $CompatibilityResult.UnsafeTweaks.Count -gt 0) {
                $compatCheck = Test-TGFTweakCompatibility -TweakId $tweakId -CompatibilityResult $CompatibilityResult
                if (-not $compatCheck.Safe) {
                    Write-Host "`n[⛔] SKIPPING (Incompatible): $($tweak.Name)" -ForegroundColor Red
                    foreach ($reason in $compatCheck.Reasons) {
                        Write-Host "    $reason" -ForegroundColor Yellow
                    }
                    $skippedTweaks += @{
                        TweakId = $tweakId
                        Name = $tweak.Name
                        Reasons = $compatCheck.Reasons
                    }
                    continue
                }
            }
            
            Write-Host "`n[*] Applying: $($tweak.Name)..." -ForegroundColor Cyan
            $result = Invoke-TGFApply -Tweak $tweak -DryRun:$DryRun
            $results += $result
            
            if ($result.Success) {
                Write-Host "[+] Success" -ForegroundColor Green
            } else {
                Write-Host "[-] Failed: $($result.Error)" -ForegroundColor Red
            }
        }
    }
    
    # Summary
    $successCount = @($results | Where-Object { $_.Success }).Count
    $failCount = @($results | Where-Object { -not $_.Success }).Count
    $rebootRequired = @($results | Where-Object { $_.RequiresReboot }).Count -gt 0
    
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║  Summary: $successCount succeeded, $failCount failed" -ForegroundColor Cyan
    if ($skippedTweaks -and $skippedTweaks.Count -gt 0) {
        Write-Host "│  ⚠ $($skippedTweaks.Count) tweaks skipped (incompatible)" -ForegroundColor Yellow
    }
    if ($rebootRequired) {
        Write-Host "║  ⚠ REBOOT REQUIRED for some changes to take effect" -ForegroundColor Yellow
    }
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    $complete=($successCount -gt 0 -and $failCount -eq 0 -and $skippedTweaks.Count -eq 0)
    if (!$DryRun -and !$script:TGFReadOnly) {
        Write-TGFActivity -Type Profile -Id $ProfileName -Success $complete -Count $successCount -SessionId $TGFChangeSession
    }
    if($complete -and !$DryRun){Write-TGFProfileAchievement -Ids $profileData.tweaks}
    return @{
        Profile = $ProfileName
        Success = $complete
        DryRun = [bool]$DryRun
        Results = $results
        SuccessCount = $successCount
        FailCount = $failCount
        SkippedTweaks = $skippedTweaks
        SkippedCount = $skippedTweaks.Count
        RebootRequired = $rebootRequired
    }
}

# Startup Check - Verify applied tweaks are still active
function Test-TGFTweakIntegrity {
    <#
    .SYNOPSIS
        Checks if previously applied tweaks are still in their expected state.
    .DESCRIPTION
        Reads the journal and probes each applied tweak to verify it hasn't been
        reset by Windows Update or other system changes.
    .OUTPUTS
        Array of tweaks that need to be re-applied.
    #>
    
    $journalPath = $script:Config.JournalPath
    if (-not (Test-Path $journalPath)) {
        return @{ Success = $true; TotalChecked = 0; UnknownCount = 0; BrokenTweaks = @(); Message = "No journal found" }
    }
    
    $brokenTweaks = @()
    $checked = 0
    $catalog = Get-TGFTweakCatalog
    
    try {
        $appliedEntries = @(Get-TGFAppliedTweaks)
        foreach ($id in $appliedEntries) {
            $entry = @{ TweakId = $id }
            $tweak = $catalog | Where-Object { $_.Id -eq $entry.TweakId } | Select-Object -First 1
            if ($tweak -and $tweak.ProbeCommand) {
                try {
                    $currentState = Invoke-TGFProbe -Tweak $tweak
                    if (-not $currentState.Success -or $currentState.State.Value -isnot [bool]) { continue }
                    $checked++
                    if (-not $currentState.State.Value) {
                        $brokenTweaks += @{
                            TweakId = $tweak.Id
                            Name = $tweak.Name
                            NameDE = $tweak.NameDE
                            Category = $tweak.Category
                        }
                    }
                } catch {
                    Write-TGFLog -Level "Warning" -Message "Probe failed for $($tweak.Id): $_"
                }
            }
        }
        
        return @{
            Success = $true
            BrokenTweaks = $brokenTweaks
            TotalChecked = $checked
            UnknownCount = $appliedEntries.Count - $checked
            Message = if ($brokenTweaks.Count -gt 0) { "$($brokenTweaks.Count) tweaks need re-application" } else { "No deviation in $checked verified tweaks" }
        }
    } catch {
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Test-TGFTweakApplied {
    <#
    .SYNOPSIS
        Checks if a specific tweak is currently applied based on journal state.
    .DESCRIPTION
        Reads the journal and determines if the last action for the given TweakId
        was "Apply" with Success=true (not followed by an "Undo").
    .PARAMETER TweakId
        The unique identifier of the tweak to check.
    .OUTPUTS
        [bool] $true if tweak is applied, $false otherwise.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$TweakId
    )
    
    return ($TweakId -in @(Get-TGFAppliedTweaks))
}

# Logging System
$script:LogPath = Join-Path $env:LOCALAPPDATA "TGF5\logs"
$script:CurrentLogFile = $null

function Initialize-TGFLogging {
    if (-not (Test-Path $script:LogPath)) {
        New-Item -Path $script:LogPath -ItemType Directory -Force | Out-Null
    }
    $script:CurrentLogFile = Join-Path $script:LogPath "tgf5_$(Get-Date -Format 'yyyyMMdd').log"
}

function Write-TGFLog {
    param(
        [ValidateSet("Info", "Warning", "Error", "Debug")]
        [string]$Level = "Info",
        [Parameter(Mandatory)]
        [string]$Message,
        [string]$Component = "Core"
    )
    
    if ($script:TGFReadOnly) { return }
    if (-not $script:CurrentLogFile) { Initialize-TGFLogging }
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
    $logLine = "[$timestamp] [$Level] [$Component] $Message"
    
    Add-Content -Path $script:CurrentLogFile -Value $logLine -Encoding UTF8
    
    # Also write to console for debugging
    switch ($Level) {
        "Error"   { Write-Host $logLine -ForegroundColor Red }
        "Warning" { Write-Host $logLine -ForegroundColor Yellow }
        "Debug"   { Write-Host $logLine -ForegroundColor Gray }
        default   { Write-Host $logLine -ForegroundColor Cyan }
    }
}

function Get-TGFLogs {
    param(
        [int]$LastNLines = 100,
        [string]$Level,
        [DateTime]$Since
    )
    
    if (-not (Test-Path $script:LogPath)) { return @() }
    
    $logs = Get-ChildItem $script:LogPath -Filter "*.log" | 
        Sort-Object LastWriteTime -Descending |
        ForEach-Object { Get-Content $_.FullName -Tail $LastNLines }
    
    if ($Level) {
        $logs = $logs | Where-Object { $_ -match "\[$Level\]" }
    }
    
    if ($Since) {
        $logs = $logs | Where-Object {
            if ($_ -match "^\[(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})") {
                [DateTime]::Parse($Matches[1]) -ge $Since
            }
        }
    }
    
    return $logs
}

# System Compatibility Scan - Check installed programs and determine safe tweaks
function Get-TGFSystemCompatibility {
    [CmdletBinding()]
    param(
        [switch]$Detailed
    )
    
    $result = @{
        Success = $true
        InstalledPrograms = @()
        DetectedGames = @()
        DetectedAntiCheat = @()
        UnsafeTweaks = @()
        UnsafeTweakDetails = @{}
        Warnings = @()
        Recommendations = @()
    }
    
    try {
        # Get installed programs from registry
        $regPaths = @(
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )
        
        $programs = foreach ($path in $regPaths) {
            Get-ItemProperty $path -EA SilentlyContinue | Where-Object { $_.DisplayName } | Select-Object DisplayName, Publisher, InstallLocation
        }
        $result.InstalledPrograms = $programs | Sort-Object DisplayName -Unique
        
        # Detailed tweak incompatibility rules
        $incompatibilityRules = @(
            # ============ ANTI-CHEAT SYSTEMS ============
            @{ Pattern = "EasyAntiCheat|Easy Anti-Cheat"; Name = "Easy Anti-Cheat"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*", "TGF-VBS-*"); 
               Reason = "⛔ BRICKT: Easy Anti-Cheat - Spiel startet nicht / BAN-Gefahr!" },
            @{ Pattern = "BattlEye"; Name = "BattlEye"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: BattlEye Anti-Cheat - Spiel startet nicht / BAN-Gefahr!" },
            @{ Pattern = "Riot Vanguard|Vanguard"; Name = "Riot Vanguard"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*", "TGF-VBS-*", "TGF-SEC-*"); 
               Reason = "⛔ BRICKT: Valorant/Vanguard - Spiel startet nicht! VBS muss AN sein!" },
            @{ Pattern = "FACEIT"; Name = "FACEIT Anti-Cheat"; 
               TweakPatterns = @("TGF-KERN-*"); 
               Reason = "⛔ BRICKT: FACEIT Anti-Cheat - BAN-Gefahr bei Kernel-Tweaks!" },
            @{ Pattern = "GameGuard|nProtect"; Name = "nProtect GameGuard"; 
               TweakPatterns = @("TGF-KERN-*"); 
               Reason = "⛔ BRICKT: GameGuard - Spiel startet nicht!" },
            @{ Pattern = "Ricochet|Call of Duty"; Name = "Ricochet Anti-Cheat"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: CoD/Ricochet Anti-Cheat - BAN-Gefahr!" },
            
            # ============ GAMES WITH ANTI-CHEAT ============
            @{ Pattern = "Valorant|VALORANT"; Name = "Valorant"; 
               TweakPatterns = @("TGF-VBS-*", "TGF-SEC-*", "TGF-HVCI-*"); 
               Reason = "⛔ BRICKT: Valorant erfordert VBS/Secure Boot!" },
            @{ Pattern = "Genshin Impact"; Name = "Genshin Impact"; 
               TweakPatterns = @("TGF-KERN-*"); 
               Reason = "⛔ BRICKT: Genshin Impact Anti-Cheat!" },
            @{ Pattern = "Fortnite"; Name = "Fortnite"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: Fortnite EAC - BAN-Gefahr!" },
            @{ Pattern = "Apex Legends"; Name = "Apex Legends"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: Apex EAC - BAN-Gefahr!" },
            @{ Pattern = "PUBG|PLAYERUNKNOWN"; Name = "PUBG"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: PUBG Anti-Cheat - BAN-Gefahr!" },
            @{ Pattern = "Rainbow Six|R6 Siege"; Name = "Rainbow Six Siege"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: R6 BattlEye - BAN-Gefahr!" },
            @{ Pattern = "Escape from Tarkov|Tarkov"; Name = "Escape from Tarkov"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: Tarkov BattlEye - BAN-Gefahr!" },
            @{ Pattern = "Rust"; Name = "Rust"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: Rust EAC - BAN-Gefahr!" },
            @{ Pattern = "Dead by Daylight"; Name = "Dead by Daylight"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: DBD EAC - BAN-Gefahr!" },
            @{ Pattern = "Hunt.*Showdown"; Name = "Hunt: Showdown"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: Hunt EAC - BAN-Gefahr!" },
            @{ Pattern = "Lost Ark"; Name = "Lost Ark"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: Lost Ark EAC - BAN-Gefahr!" },
            @{ Pattern = "War Thunder"; Name = "War Thunder"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: War Thunder EAC - BAN-Gefahr!" },
            @{ Pattern = "Destiny 2"; Name = "Destiny 2"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-MIT-*"); 
               Reason = "⛔ BRICKT: Destiny 2 BattlEye - BAN-Gefahr!" },
            @{ Pattern = "Halo Infinite"; Name = "Halo Infinite"; 
               TweakPatterns = @("TGF-KERN-*"); 
               Reason = "⛔ BRICKT: Halo Anti-Cheat!" },
            @{ Pattern = "League of Legends|LoL"; Name = "League of Legends"; 
               TweakPatterns = @("TGF-KERN-*"); 
               Reason = "⚠️ PROBLEME: LoL Anti-Cheat könnte Probleme machen!" },
            
            # ============ ADOBE CREATIVE SUITE ============
            @{ Pattern = "Adobe|Photoshop|Premiere|After Effects|Illustrator|InDesign|Lightroom|Acrobat"; Name = "Adobe Software"; 
               TweakPatterns = @("TGF-SVC-WSEARCH-*", "TGF-EXE-023"); 
               Reason = "⚠️ PROBLEME: Adobe braucht Windows Search Service!" },
            @{ Pattern = "Adobe Creative Cloud"; Name = "Adobe Creative Cloud"; 
               TweakPatterns = @("TGF-SVC-*", "TGF-NET-*"); 
               Reason = "⚠️ PROBLEME: Adobe CC braucht Netzwerk-Services!" },
            
            # ============ VIDEO/AUDIO PRODUCTION ============
            @{ Pattern = "DaVinci Resolve"; Name = "DaVinci Resolve"; 
               TweakPatterns = @("TGF-SVC-WSEARCH-*", "TGF-EXE-023"); 
               Reason = "⚠️ PROBLEME: DaVinci Resolve braucht Windows Search!" },
            @{ Pattern = "OBS Studio|OBS"; Name = "OBS Studio"; 
               TweakPatterns = @("TGF-PWR-GAMEDVR-*", "TGF-PWR-GAMEBAR-*"); 
               Reason = "⚠️ INFO: OBS - Game DVR/Bar Tweaks könnten Capture stören!" },
            @{ Pattern = "Streamlabs"; Name = "Streamlabs"; 
               TweakPatterns = @("TGF-PWR-GAMEDVR-*", "TGF-PWR-GAMEBAR-*"); 
               Reason = "⚠️ INFO: Streamlabs - Game DVR/Bar Tweaks könnten Capture stören!" },
            @{ Pattern = "NVIDIA Broadcast"; Name = "NVIDIA Broadcast"; 
               TweakPatterns = @("TGF-NV-*OVERLAY*", "TGF-NV-*GFE*"); 
               Reason = "⚠️ BRICKT: NVIDIA Broadcast braucht GFE Components!" },
            @{ Pattern = "Voicemeeter|VB-Audio"; Name = "Voicemeeter"; 
               TweakPatterns = @("TGF-AUD-*"); 
               Reason = "⚠️ PROBLEME: Voicemeeter - Audio-Tweaks könnten Routing stören!" },
            @{ Pattern = "FL Studio|Fruity Loops"; Name = "FL Studio"; 
               TweakPatterns = @("TGF-AUD-*", "TGF-LAT-*"); 
               Reason = "⚠️ VORSICHT: FL Studio - Audio/Latenz-Tweaks könnten ASIO stören!" },
            @{ Pattern = "Ableton|Live"; Name = "Ableton Live"; 
               TweakPatterns = @("TGF-AUD-*", "TGF-LAT-*"); 
               Reason = "⚠️ VORSICHT: Ableton - Audio/Latenz-Tweaks könnten ASIO stören!" },
            @{ Pattern = "Cubase|Steinberg"; Name = "Cubase"; 
               TweakPatterns = @("TGF-AUD-*", "TGF-LAT-*"); 
               Reason = "⚠️ VORSICHT: Cubase - Audio/Latenz-Tweaks könnten ASIO stören!" },
            @{ Pattern = "Pro Tools|Avid"; Name = "Pro Tools"; 
               TweakPatterns = @("TGF-AUD-*", "TGF-LAT-*"); 
               Reason = "⚠️ VORSICHT: Pro Tools - Audio/Latenz-Tweaks könnten ASIO stören!" },
            @{ Pattern = "Audacity"; Name = "Audacity"; 
               TweakPatterns = @("TGF-AUD-*"); 
               Reason = "⚠️ INFO: Audacity - Audio-Tweaks könnten Aufnahme beeinflussen!" },
            
            # ============ COMMUNICATION & STREAMING ============
            @{ Pattern = "Discord"; Name = "Discord"; 
               TweakPatterns = @("TGF-PWR-GAMEBAR-*"); 
               Reason = "⚠️ INFO: Discord - Game Bar Overlay Tweak könnte Overlay stören!" },
            @{ Pattern = "Spotify"; Name = "Spotify"; 
               TweakPatterns = @("TGF-DEB-SPOTIFY-*"); 
               Reason = "⚠️ ENTFERNT: Spotify wird deinstalliert!" },
            @{ Pattern = "Zoom"; Name = "Zoom"; 
               TweakPatterns = @("TGF-SVC-*CAMERA*", "TGF-AUD-*"); 
               Reason = "⚠️ PROBLEME: Zoom braucht Kamera/Audio-Services!" },
            @{ Pattern = "Microsoft Teams|Teams"; Name = "Microsoft Teams"; 
               TweakPatterns = @("TGF-SVC-*CAMERA*", "TGF-AUD-*", "TGF-DEB-*TEAMS*"); 
               Reason = "⚠️ PROBLEME: Teams braucht Kamera/Audio-Services!" },
            @{ Pattern = "Skype"; Name = "Skype"; 
               TweakPatterns = @("TGF-SVC-*CAMERA*", "TGF-AUD-*"); 
               Reason = "⚠️ PROBLEME: Skype braucht Kamera/Audio-Services!" },
            
            # ============ CLOUD & SYNC ============
            @{ Pattern = "OneDrive"; Name = "OneDrive"; 
               TweakPatterns = @("TGF-LEG-001", "TGF-LEG-002", "TGF-DEB-ONEDRIVE-*"); 
               Reason = "⚠️ DEAKTIVIERT: OneDrive Sync wird gestoppt!" },
            @{ Pattern = "Dropbox"; Name = "Dropbox"; 
               TweakPatterns = @("TGF-SVC-*SYNC*"); 
               Reason = "⚠️ PROBLEME: Dropbox Sync könnte gestört werden!" },
            @{ Pattern = "Google Drive|Google Backup"; Name = "Google Drive"; 
               TweakPatterns = @("TGF-SVC-*SYNC*"); 
               Reason = "⚠️ PROBLEME: Google Drive Sync könnte gestört werden!" },
            @{ Pattern = "iCloud"; Name = "iCloud"; 
               TweakPatterns = @("TGF-SVC-*SYNC*"); 
               Reason = "⚠️ PROBLEME: iCloud Sync könnte gestört werden!" },
            
            # ============ PRINTER & SCANNER ============
            @{ Pattern = "HP Smart|HP Printer|HP LaserJet|HP DeskJet|HP OfficeJet"; Name = "HP Drucker"; 
               TweakPatterns = @("TGF-LEG-018", "TGF-SVC-SPOOLER-*"); 
               Reason = "⛔ BRICKT: HP Drucker - Druckspooler wird benötigt!" },
            @{ Pattern = "Canon|PIXMA|imageCLASS"; Name = "Canon Drucker"; 
               TweakPatterns = @("TGF-LEG-018", "TGF-SVC-SPOOLER-*"); 
               Reason = "⛔ BRICKT: Canon Drucker - Druckspooler wird benötigt!" },
            @{ Pattern = "Epson|EcoTank|WorkForce"; Name = "Epson Drucker"; 
               TweakPatterns = @("TGF-LEG-018", "TGF-SVC-SPOOLER-*"); 
               Reason = "⛔ BRICKT: Epson Drucker - Druckspooler wird benötigt!" },
            @{ Pattern = "Brother"; Name = "Brother Drucker"; 
               TweakPatterns = @("TGF-LEG-018", "TGF-SVC-SPOOLER-*"); 
               Reason = "⛔ BRICKT: Brother Drucker - Druckspooler wird benötigt!" },
            @{ Pattern = "Samsung Printer|Samsung Xpress"; Name = "Samsung Drucker"; 
               TweakPatterns = @("TGF-LEG-018", "TGF-SVC-SPOOLER-*"); 
               Reason = "⛔ BRICKT: Samsung Drucker - Druckspooler wird benötigt!" },
            @{ Pattern = "Xerox"; Name = "Xerox Drucker"; 
               TweakPatterns = @("TGF-LEG-018", "TGF-SVC-SPOOLER-*"); 
               Reason = "⛔ BRICKT: Xerox Drucker - Druckspooler wird benötigt!" },
            
            # ============ BLUETOOTH DEVICES ============
            @{ Pattern = "Bluetooth|AirPods|Sony WH|JBL|Bose|Jabra|Beats|Galaxy Buds|WF-1000"; Name = "Bluetooth Audio"; 
               TweakPatterns = @("TGF-LEG-021", "TGF-SVC-BTH-*"); 
               Reason = "⛔ BRICKT: Bluetooth-Audio - BT-Dienst wird benötigt!" },
            @{ Pattern = "Xbox.*Controller|DualSense|DualShock|8BitDo"; Name = "Bluetooth Controller"; 
               TweakPatterns = @("TGF-LEG-021", "TGF-SVC-BTH-*"); 
               Reason = "⛔ BRICKT: BT-Controller - Bluetooth-Dienst wird benötigt!" },
            @{ Pattern = "Logitech.*Wireless|MX Master|MX Keys"; Name = "Logitech Wireless"; 
               TweakPatterns = @("TGF-LEG-021", "TGF-SVC-BTH-*"); 
               Reason = "⚠️ PROBLEME: Logitech Wireless - BT könnte benötigt werden!" },
            
            # ============ REMOTE ACCESS ============
            @{ Pattern = "TeamViewer"; Name = "TeamViewer"; 
               TweakPatterns = @("TGF-LEG-019", "TGF-LEG-020"); 
               Reason = "⛔ BRICKT: TeamViewer - Remote Desktop wird benötigt!" },
            @{ Pattern = "AnyDesk"; Name = "AnyDesk"; 
               TweakPatterns = @("TGF-LEG-019", "TGF-LEG-020"); 
               Reason = "⛔ BRICKT: AnyDesk - Remote Desktop wird benötigt!" },
            @{ Pattern = "Parsec"; Name = "Parsec"; 
               TweakPatterns = @("TGF-LEG-019", "TGF-LEG-020"); 
               Reason = "⛔ BRICKT: Parsec - Remote Features werden benötigt!" },
            @{ Pattern = "Chrome Remote Desktop"; Name = "Chrome Remote Desktop"; 
               TweakPatterns = @("TGF-LEG-019", "TGF-LEG-020"); 
               Reason = "⛔ BRICKT: Chrome RD - Remote Features werden benötigt!" },
            @{ Pattern = "RustDesk"; Name = "RustDesk"; 
               TweakPatterns = @("TGF-LEG-019", "TGF-LEG-020"); 
               Reason = "⛔ BRICKT: RustDesk - Remote Features werden benötigt!" },
            @{ Pattern = "Moonlight|Sunshine"; Name = "Moonlight/Sunshine Streaming"; 
               TweakPatterns = @("TGF-LEG-019", "TGF-NET-*"); 
               Reason = "⚠️ PROBLEME: Game Streaming - Netzwerk-Tweaks könnten stören!" },
            
            # ============ VR HARDWARE ============
            @{ Pattern = "SteamVR"; Name = "SteamVR"; 
               TweakPatterns = @("TGF-LAT-008", "TGF-LAT-009", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: SteamVR - Latenz/USB-Tweaks könnten VR stören!" },
            @{ Pattern = "Oculus|Meta Quest"; Name = "Oculus/Meta VR"; 
               TweakPatterns = @("TGF-LAT-008", "TGF-LAT-009", "TGF-USB-*", "TGF-SVC-*"); 
               Reason = "⚠️ PROBLEME: Oculus - VR-Services könnten gestört werden!" },
            @{ Pattern = "Virtual Desktop"; Name = "Virtual Desktop"; 
               TweakPatterns = @("TGF-LAT-008", "TGF-LAT-009", "TGF-NET-*"); 
               Reason = "⚠️ PROBLEME: Virtual Desktop - Netzwerk/Latenz-Tweaks prüfen!" },
            @{ Pattern = "ALVR"; Name = "ALVR"; 
               TweakPatterns = @("TGF-LAT-008", "TGF-LAT-009", "TGF-NET-*"); 
               Reason = "⚠️ PROBLEME: ALVR - Netzwerk/Latenz-Tweaks prüfen!" },
            @{ Pattern = "Vive|HTC"; Name = "HTC Vive"; 
               TweakPatterns = @("TGF-LAT-008", "TGF-LAT-009", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: Vive - USB/Latenz-Tweaks könnten VR stören!" },
            @{ Pattern = "Pimax"; Name = "Pimax VR"; 
               TweakPatterns = @("TGF-LAT-008", "TGF-LAT-009", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: Pimax - USB/Latenz-Tweaks könnten VR stören!" },
            
            # ============ SECURITY SOFTWARE ============
            @{ Pattern = "Norton|Symantec"; Name = "Norton Antivirus"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-DEF-*"); 
               Reason = "⚠️ KONFLIKT: Norton - Security-Tweaks könnten konfligieren!" },
            @{ Pattern = "McAfee"; Name = "McAfee Antivirus"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-DEF-*"); 
               Reason = "⚠️ KONFLIKT: McAfee - Security-Tweaks könnten konfligieren!" },
            @{ Pattern = "Kaspersky"; Name = "Kaspersky"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-DEF-*"); 
               Reason = "⚠️ KONFLIKT: Kaspersky - Security-Tweaks könnten konfligieren!" },
            @{ Pattern = "Bitdefender"; Name = "Bitdefender"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-DEF-*"); 
               Reason = "⚠️ KONFLIKT: Bitdefender - Security-Tweaks könnten konfligieren!" },
            @{ Pattern = "Avast|AVG"; Name = "Avast/AVG"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-DEF-*"); 
               Reason = "⚠️ KONFLIKT: Avast/AVG - Security-Tweaks könnten konfligieren!" },
            @{ Pattern = "ESET|NOD32"; Name = "ESET NOD32"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-DEF-*"); 
               Reason = "⚠️ KONFLIKT: ESET - Security-Tweaks könnten konfligieren!" },
            @{ Pattern = "Malwarebytes"; Name = "Malwarebytes"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-DEF-*"); 
               Reason = "⚠️ KONFLIKT: Malwarebytes - Security-Tweaks könnten konfligieren!" },
            
            # ============ DEVELOPMENT TOOLS ============
            @{ Pattern = "Visual Studio|VS Code|VSCode"; Name = "Visual Studio"; 
               TweakPatterns = @("TGF-SVC-WSEARCH-*", "TGF-EXE-023"); 
               Reason = "⚠️ PROBLEME: VS - Windows Search für Intellisense!" },
            @{ Pattern = "Docker"; Name = "Docker"; 
               TweakPatterns = @("TGF-VBS-*", "TGF-HVCI-*", "TGF-WSL-*"); 
               Reason = "⛔ BRICKT: Docker - Hyper-V/WSL wird benötigt!" },
            @{ Pattern = "WSL|Windows Subsystem"; Name = "WSL"; 
               TweakPatterns = @("TGF-VBS-*", "TGF-HVCI-*", "TGF-WSL-*"); 
               Reason = "⛔ BRICKT: WSL - Virtualisierung wird benötigt!" },
            @{ Pattern = "VMware|Workstation"; Name = "VMware"; 
               TweakPatterns = @("TGF-VBS-*", "TGF-HVCI-*"); 
               Reason = "⚠️ PROBLEME: VMware - Virtualisierungs-Tweaks prüfen!" },
            @{ Pattern = "VirtualBox"; Name = "VirtualBox"; 
               TweakPatterns = @("TGF-VBS-*", "TGF-HVCI-*"); 
               Reason = "⚠️ PROBLEME: VirtualBox - Virtualisierungs-Tweaks prüfen!" },
            @{ Pattern = "Hyper-V"; Name = "Hyper-V"; 
               TweakPatterns = @("TGF-VBS-*", "TGF-HVCI-*"); 
               Reason = "⛔ BRICKT: Hyper-V VMs - Virtualisierung benötigt!" },
            @{ Pattern = "Android Studio|Android Emulator"; Name = "Android Studio"; 
               TweakPatterns = @("TGF-VBS-*", "TGF-HVCI-*"); 
               Reason = "⛔ BRICKT: Android Emulator - Virtualisierung benötigt!" },
            
            # ============ BACKUP & ENCRYPTION ============
            @{ Pattern = "Veeam"; Name = "Veeam Backup"; 
               TweakPatterns = @("TGF-SVC-VSS-*", "TGF-SVC-*BACKUP*"); 
               Reason = "⛔ BRICKT: Veeam - VSS/Backup-Services benötigt!" },
            @{ Pattern = "Acronis"; Name = "Acronis"; 
               TweakPatterns = @("TGF-SVC-VSS-*", "TGF-SVC-*BACKUP*"); 
               Reason = "⛔ BRICKT: Acronis - VSS/Backup-Services benötigt!" },
            @{ Pattern = "Macrium|Reflect"; Name = "Macrium Reflect"; 
               TweakPatterns = @("TGF-SVC-VSS-*", "TGF-SVC-*BACKUP*"); 
               Reason = "⛔ BRICKT: Macrium - VSS/Backup-Services benötigt!" },
            @{ Pattern = "VeraCrypt|TrueCrypt"; Name = "VeraCrypt"; 
               TweakPatterns = @("TGF-KERN-*", "TGF-SEC-*"); 
               Reason = "⚠️ VORSICHT: VeraCrypt - Kernel-Tweaks könnten Encryption stören!" },
            @{ Pattern = "BitLocker"; Name = "BitLocker"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-VBS-*"); 
               Reason = "⚠️ VORSICHT: BitLocker - Security-Tweaks könnten Encryption stören!" },
            
            # ============ GAMING PLATFORMS ============
            @{ Pattern = "Steam"; Name = "Steam"; 
               TweakPatterns = @("TGF-SVC-*STEAM*"); 
               Reason = "⚠️ INFO: Steam installiert - Steam-spezifische Tweaks beachten!" },
            @{ Pattern = "Epic Games"; Name = "Epic Games Launcher"; 
               TweakPatterns = @("TGF-SVC-*EPIC*"); 
               Reason = "⚠️ INFO: Epic Games installiert - EAC in vielen Spielen!" },
            @{ Pattern = "EA App|Origin"; Name = "EA App"; 
               TweakPatterns = @("TGF-SVC-*EA*"); 
               Reason = "⚠️ INFO: EA App - Anti-Cheat in vielen EA Spielen!" },
            @{ Pattern = "Ubisoft|Uplay"; Name = "Ubisoft Connect"; 
               TweakPatterns = @("TGF-SVC-*UBI*"); 
               Reason = "⚠️ INFO: Ubisoft - Anti-Cheat in vielen Ubi Spielen!" },
            @{ Pattern = "Battle.net|Blizzard"; Name = "Battle.net"; 
               TweakPatterns = @("TGF-SVC-*BLIZZ*"); 
               Reason = "⚠️ INFO: Battle.net - Warden Anti-Cheat aktiv!" },
            
            # ============ HARDWARE SOFTWARE ============
            @{ Pattern = "iCUE|Corsair"; Name = "Corsair iCUE"; 
               TweakPatterns = @("TGF-SVC-*", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: iCUE - RGB/Makro könnten nicht funktionieren!" },
            @{ Pattern = "Razer|Synapse"; Name = "Razer Synapse"; 
               TweakPatterns = @("TGF-SVC-*", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: Synapse - RGB/Makro könnten nicht funktionieren!" },
            @{ Pattern = "Logitech G HUB|G Hub"; Name = "Logitech G HUB"; 
               TweakPatterns = @("TGF-SVC-*", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: G HUB - RGB/Makro könnten nicht funktionieren!" },
            @{ Pattern = "SteelSeries|GG"; Name = "SteelSeries GG"; 
               TweakPatterns = @("TGF-SVC-*", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: SteelSeries - RGB/Makro könnten nicht funktionieren!" },
            @{ Pattern = "HyperX|NGENUITY"; Name = "HyperX NGENUITY"; 
               TweakPatterns = @("TGF-SVC-*", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: HyperX - RGB/Makro könnten nicht funktionieren!" },
            @{ Pattern = "NZXT CAM"; Name = "NZXT CAM"; 
               TweakPatterns = @("TGF-SVC-*"); 
               Reason = "⚠️ PROBLEME: NZXT CAM - Monitoring könnte nicht funktionieren!" },
            @{ Pattern = "MSI.*Center|Dragon Center"; Name = "MSI Center"; 
               TweakPatterns = @("TGF-SVC-*"); 
               Reason = "⚠️ PROBLEME: MSI Center - RGB/Fan-Control könnte nicht funktionieren!" },
            @{ Pattern = "ASUS.*Armoury|Armoury Crate"; Name = "ASUS Armoury Crate"; 
               TweakPatterns = @("TGF-SVC-*"); 
               Reason = "⚠️ PROBLEME: Armoury Crate - RGB/Fan-Control könnte nicht funktionieren!" },
            @{ Pattern = "Gigabyte.*Control|RGB Fusion"; Name = "Gigabyte RGB Fusion"; 
               TweakPatterns = @("TGF-SVC-*"); 
               Reason = "⚠️ PROBLEME: RGB Fusion - RGB könnte nicht funktionieren!" },
            @{ Pattern = "ASRock.*Polychrome"; Name = "ASRock Polychrome"; 
               TweakPatterns = @("TGF-SVC-*"); 
               Reason = "⚠️ PROBLEME: Polychrome - RGB könnte nicht funktionieren!" },
            @{ Pattern = "SignalRGB|OpenRGB"; Name = "SignalRGB/OpenRGB"; 
               TweakPatterns = @("TGF-SVC-*", "TGF-USB-*"); 
               Reason = "⚠️ PROBLEME: RGB Software - RGB könnte nicht funktionieren!" },
            @{ Pattern = "Fan Control|Argus Monitor"; Name = "Fan Control Software"; 
               TweakPatterns = @("TGF-SVC-*"); 
               Reason = "⚠️ PROBLEME: Fan Control - Lüftersteuerung könnte nicht funktionieren!" },
            
            # ============ OFFICE & PRODUCTIVITY ============
            @{ Pattern = "Microsoft Office|Office 365|Word|Excel|PowerPoint|Outlook"; Name = "Microsoft Office"; 
               TweakPatterns = @("TGF-SVC-WSEARCH-*", "TGF-EXE-023"); 
               Reason = "⚠️ PROBLEME: Office - Windows Search für Outlook benötigt!" },
            @{ Pattern = "OneNote"; Name = "OneNote"; 
               TweakPatterns = @("TGF-SVC-WSEARCH-*", "TGF-SVC-*SYNC*"); 
               Reason = "⚠️ PROBLEME: OneNote - Search/Sync Services benötigt!" },
            @{ Pattern = "Notion"; Name = "Notion"; 
               TweakPatterns = @("TGF-NET-*"); 
               Reason = "⚠️ INFO: Notion - Braucht Internet-Zugang!" },
            
            # ============ BIOMETRIC & SECURITY HARDWARE ============
            @{ Pattern = "Windows Hello|Fingerprint"; Name = "Windows Hello"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-BIO-*"); 
               Reason = "⛔ BRICKT: Windows Hello - Biometrie-Features benötigt!" },
            @{ Pattern = "YubiKey|Yubico"; Name = "YubiKey"; 
               TweakPatterns = @("TGF-SEC-*", "TGF-USB-*"); 
               Reason = "⚠️ VORSICHT: YubiKey - Security-Tweaks könnten 2FA stören!" }
        )
        
        # Check each rule
        foreach ($rule in $incompatibilityRules) {
            $found = $programs | Where-Object { $_.DisplayName -match $rule.Pattern -or $_.Publisher -match $rule.Pattern }
            if ($found) {
                # Add to detected
                if ($rule.Name -match "Anti-Cheat|Vanguard|BattlEye|EasyAntiCheat") {
                    $result.DetectedAntiCheat += @{ Name = $rule.Name; UnsafeTweaks = $rule.TweakPatterns }
                } elseif ($rule.Name -match "Valorant|Fortnite|PUBG|Apex|Tarkov|Rust") {
                    $result.DetectedGames += $rule.Name
                }
                
                # Add tweak patterns to unsafe list with details
                foreach ($pattern in $rule.TweakPatterns) {
                    if ($result.UnsafeTweaks -notcontains $pattern) {
                        $result.UnsafeTweaks += $pattern
                    }
                    # Store detailed reason for each pattern
                    if (-not $result.UnsafeTweakDetails.ContainsKey($pattern)) {
                        $result.UnsafeTweakDetails[$pattern] = @()
                    }
                    $result.UnsafeTweakDetails[$pattern] += $rule.Reason
                }
                
                $result.Warnings += $rule.Reason
            }
        }
        
        # Detect streaming/recording software
        $streamingApps = @("OBS", "Streamlabs", "XSplit", "NVIDIA Broadcast", "Discord")
        foreach ($app in $streamingApps) {
            $found = $programs | Where-Object { $_.DisplayName -match $app }
            if ($found) {
                $result.Recommendations += "📹 $app erkannt - Game DVR/Overlay Tweaks könnten Streaming stören"
            }
        }
        
        # Generate safe tweak recommendations
        if ((-not $result.DetectedAntiCheat -or $result.DetectedAntiCheat.Count -eq 0) -and (-not $result.UnsafeTweaks -or $result.UnsafeTweaks.Count -eq 0)) {
            $result.Recommendations += "✅ Keine Inkompatibilitäten erkannt - alle Tweaks sollten sicher sein"
        } else {
            $result.Recommendations += "⚠️ $($result.UnsafeTweaks.Count) Tweak-Muster als unsicher markiert"
        }
        
        Write-TGFLog -Level "Info" -Message "Compatibility scan complete: $($result.InstalledPrograms.Count) programs, $($result.UnsafeTweaks.Count) unsafe patterns" -Component "Compatibility"
        
    } catch {
        $result.Success = $false
        $result.Error = $_.Exception.Message
        Write-TGFLog -Level "Error" -Message "Compatibility scan failed: $_" -Component "Compatibility"
    }
    
    return $result
}

# Check if a specific tweak ID matches any unsafe pattern
function Test-TGFTweakCompatibility {
    param(
        [string]$TweakId,
        [hashtable]$CompatibilityResult
    )
    
    if (-not $CompatibilityResult -or -not $CompatibilityResult.UnsafeTweaks) {
        return @{ Safe = $true; Reasons = @() }
    }
    
    $reasons = @()
    $isSafe = $true
    
    foreach ($pattern in $CompatibilityResult.UnsafeTweaks) {
        # Convert wildcard pattern to regex
        $regexPattern = "^" + ($pattern -replace '\*', '.*') + "$"
        if ($TweakId -match $regexPattern) {
            $isSafe = $false
            if ($CompatibilityResult.UnsafeTweakDetails -and $CompatibilityResult.UnsafeTweakDetails.ContainsKey($pattern)) {
                $reasons += $CompatibilityResult.UnsafeTweakDetails[$pattern]
            }
        }
    }
    
    return @{ Safe = $isSafe; Reasons = ($reasons | Select-Object -Unique) }
}

# TCP/NIC Optimizer - Scan and optimize network adapters
function Optimize-TGFNetworkAdapters {
    [CmdletBinding()]
    param(
        [switch]$DryRun,
        [switch]$Gaming,
        [switch]$LowLatency
    )
    
    $result = @{
        Success = $true
        Adapters = @()
        Changes = @()
        Errors = @()
    }
    
    try {
        $adapter = Get-TGFRequiredPhysicalAdapter
        $summary = Invoke-TGFUltraNICTuning -AdapterName $adapter.Name -DryRun:$DryRun -Aggressive:($Gaming -and $LowLatency)
        if (-not $summary) { throw 'Adapter unavailable' }
        $result.Adapters = @($summary)
        $result.Changes = @($summary.Changes)
        $result.Errors = @($summary.Errors)
        $result.Success = $result.Errors.Count -eq 0
        Write-TGFLog -Level "Info" -Message "Network optimization complete: $($result.Adapters.Count) adapters, $($result.Changes.Count) changes" -Component "NetworkOptimizer"
        
    } catch {
        $result.Success = $false
        $result.Errors += $_.Exception.Message
        Write-TGFLog -Level "Error" -Message "Network optimization failed: $_" -Component "NetworkOptimizer"
    }
    
    return $result
}

# Legacy filters remain available for inventory. Hardware changes require one selected device.
function Set-TGFMsiMode {
    [CmdletBinding()]
    param([switch]$DryRun,[switch]$GPU,[switch]$USB,[switch]$NIC,[switch]$All)
    if (-not $DryRun) {
        throw 'Wähle ein PCI-Gerät und prüfe die Treibervorgabe über Invoke-TGFIndividualDeviceMSI. Keine Sammeländerung ausgeführt.'
    }
    if (!(Get-Command Get-TGFMSIXStatus -ErrorAction SilentlyContinue)) {
        . (Join-Path $PSScriptRoot 'AdvancedTools.ps1')
    }
    $devices=@(Get-TGFMSIXStatus | Where-Object {
        $All -or ($GPU -and $_.Type -eq 'GPU') -or ($USB -and $_.Type -eq 'USB') -or ($NIC -and $_.Type -eq 'Network')
    })
    return @{Success=$true;Devices=$devices;Changes=@();Errors=@();DryRun=$true}
}

# Initialize on load
if (-not $script:TGFReadOnly) {
    Initialize-TGFEnvironment
    Initialize-TGFLogging
    Write-TGFLog -Level "Info" -Message "TGF5 TweakEngine loaded" -Component "Init"
}

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Invoke-TGFApply',
        'Invoke-TGFUndo',
        'Invoke-TGFProbe',
        'New-TGFRestorePoint',
        'Export-TGFRegistryBackup',
        'Get-TGFSystemInfo',
        'Get-TGFTweakCatalog',
        'Invoke-TGFProfile',
        'Write-TGFJournal',
        'Test-TGFTweakIntegrity',
        'Test-TGFTweakApplied',
        'Write-TGFLog',
        'Get-TGFLogs',
        'Get-TGFSystemCompatibility',
        'Test-TGFTweakCompatibility',
        'Optimize-TGFNetworkAdapters',
        'Set-TGFMsiMode'
    )
}
