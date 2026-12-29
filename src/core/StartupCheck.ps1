#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Startup Check Module
.DESCRIPTION
    Checks if Windows Update or other changes have reverted applied tweaks.
    Automatically detects broken tweaks and offers to re-apply them.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:StartupCheckRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Session state file location
$script:SessionStatePath = Join-Path $env:LOCALAPPDATA "TGF5\session_state.json"
$script:LogPath = Join-Path $env:LOCALAPPDATA "TGF5\logs"

# Ensure directories exist
function Initialize-TGFDirectories {
    $dirs = @(
        (Join-Path $env:LOCALAPPDATA "TGF5"),
        (Join-Path $env:LOCALAPPDATA "TGF5\logs"),
        (Join-Path $env:LOCALAPPDATA "TGF5\backups"),
        (Join-Path $env:LOCALAPPDATA "TGF5\sessions")
    )
    
    foreach ($dir in $dirs) {
        if (-not (Test-Path $dir)) {
            New-Item -Path $dir -ItemType Directory -Force | Out-Null
        }
    }
}

# Logger function - wrapper to avoid duplicate with TweakEngine
# Uses TweakEngine's Write-TGFLog if available, otherwise local implementation
function Write-StartupLog {
    param(
        [Parameter(Mandatory)]
        [string]$Message,
        
        [ValidateSet("INFO", "WARN", "ERROR", "DEBUG")]
        [string]$Level = "INFO",
        
        [string]$Component = "StartupCheck"
    )
    
    # Try to use TweakEngine's logger if available
    if (Get-Command Write-TGFLog -ErrorAction SilentlyContinue) {
        $tweakLevel = switch ($Level) { "INFO" { "Info" } "WARN" { "Warning" } "ERROR" { "Error" } "DEBUG" { "Debug" } default { "Info" } }
        Write-TGFLog -Level $tweakLevel -Message $Message -Component $Component
        return
    }
    
    # Fallback: local logging
    Initialize-TGFDirectories
    
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logFile = Join-Path $script:LogPath "tgf5_$(Get-Date -Format 'yyyy-MM-dd').log"
    $logEntry = "[$timestamp] [$Level] [$Component] $Message"
    
    Add-Content -Path $logFile -Value $logEntry -Encoding UTF8
    
    if ($env:TGF_DEBUG -eq "1") {
        $color = switch ($Level) { "INFO" { "White" } "WARN" { "Yellow" } "ERROR" { "Red" } "DEBUG" { "Gray" } }
        Write-Host $logEntry -ForegroundColor $color
    }
}

# Save current session state
function Save-TGFSessionState {
    param(
        [Parameter(Mandatory)]
        [hashtable]$AppliedTweaks
    )
    
    Initialize-TGFDirectories
    
    $state = @{
        Timestamp = (Get-Date).ToString("o")
        WindowsBuild = [System.Environment]::OSVersion.Version.Build
        AppliedTweaks = $AppliedTweaks
        LastKnownGoodState = @{}
    }
    
    # For each applied tweak, probe and store current state
    $catalog = @(Get-TGFTweakCatalog)
    foreach ($tweakId in $AppliedTweaks.Keys) {
        $tweak = @($catalog | Where-Object { $_.Id -eq $tweakId }) | Select-Object -First 1
        if (-not $tweak -or -not $tweak.ProbeCommand) { continue }
        $probeResult = Invoke-TGFProbe -Tweak $tweak -EA SilentlyContinue
        if ($probeResult) {
            $state.LastKnownGoodState[$tweakId] = $probeResult
        }
    }
    
    $state | ConvertTo-Json -Depth 10 | Set-Content $script:SessionStatePath -Encoding UTF8
    Write-StartupLog -Message "Session state saved with $($AppliedTweaks.Count) tweaks" -Level "INFO" -Component "StartupCheck"
}

# Load previous session state
function Get-TGFSessionState {
    if (Test-Path $script:SessionStatePath) {
        try {
            $state = Get-Content $script:SessionStatePath -Raw | ConvertFrom-Json
            Write-StartupLog -Message "Loaded session state from $(Split-Path $script:SessionStatePath -Leaf)" -Level "DEBUG" -Component "StartupCheck"
            return $state
        }
        catch {
            Write-StartupLog -Message "Failed to load session state: $_" -Level "ERROR" -Component "StartupCheck"
            return $null
        }
    }
    return $null
}

# Check for broken tweaks (reverted by Windows Update, etc.)
function Test-TGFBrokenTweaks {
    [CmdletBinding()]
    param(
        [switch]$Detailed
    )
    
    Write-StartupLog -Message "Starting broken tweak check..." -Level "INFO" -Component "StartupCheck"
    
    $sessionState = Get-TGFSessionState
    if (-not $sessionState) {
        Write-StartupLog -Message "No previous session state found" -Level "INFO" -Component "StartupCheck"
        return @{
            HasBrokenTweaks = $false
            BrokenTweaks = @()
            Message = "No previous session state found. This appears to be a fresh installation."
        }
    }
    
    $brokenTweaks = @()
    $checkedCount = 0
    
    $catalog = @(Get-TGFTweakCatalog)
    foreach ($tweakId in $sessionState.AppliedTweaks.PSObject.Properties.Name) {
        $checkedCount++
        
        # Get expected state from session
        $expectedState = $sessionState.LastKnownGoodState.$tweakId
        
        # Probe current state
        $tweak = @($catalog | Where-Object { $_.Id -eq $tweakId }) | Select-Object -First 1
        if (-not $tweak -or -not $tweak.ProbeCommand) { continue }
        $currentState = Invoke-TGFProbe -Tweak $tweak -EA SilentlyContinue
        
        # Compare states
        if ($expectedState -and $currentState) {
            if ($expectedState.Success -and $currentState.Success -and (($expectedState.State.Value | ConvertTo-Json -Depth 10 -Compress) -ne ($currentState.State.Value | ConvertTo-Json -Depth 10 -Compress))) {
                $brokenTweaks += @{
                    TweakId = $tweakId
                    ExpectedState = "Applied"
                    CurrentState = "Reverted"
                    Reason = "Windows Update or manual change may have reverted this tweak"
                }
                Write-StartupLog -Message "Broken tweak detected: $tweakId" -Level "WARN" -Component "StartupCheck"
            }
        }
    }
    
    $result = @{
        HasBrokenTweaks = ($brokenTweaks.Count -gt 0)
        BrokenTweaks = $brokenTweaks
        CheckedCount = $checkedCount
        BrokenCount = $brokenTweaks.Count
        LastSessionTimestamp = $sessionState.Timestamp
        PreviousBuild = $sessionState.WindowsBuild
        CurrentBuild = [System.Environment]::OSVersion.Version.Build
    }
    
    # Check if Windows build changed
    if ($sessionState.WindowsBuild -ne [System.Environment]::OSVersion.Version.Build) {
        $result.BuildChanged = $true
        $result.Message = "Windows build changed from $($sessionState.WindowsBuild) to $([System.Environment]::OSVersion.Version.Build). Some tweaks may need to be re-applied."
        Write-StartupLog -Message "Windows build changed! Previous: $($sessionState.WindowsBuild), Current: $([System.Environment]::OSVersion.Version.Build)" -Level "WARN" -Component "StartupCheck"
    }
    
    if ($brokenTweaks.Count -gt 0) {
        Write-StartupLog -Message "Found $($brokenTweaks.Count) broken tweaks out of $checkedCount checked" -Level "WARN" -Component "StartupCheck"
    } else {
        Write-StartupLog -Message "All $checkedCount tweaks are intact" -Level "INFO" -Component "StartupCheck"
    }
    
    return $result
}

# Re-apply broken tweaks
function Repair-TGFBrokenTweaks {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [array]$BrokenTweaks,
        
        [switch]$Force,
        [switch]$DryRun
    )
    
    Write-StartupLog -Message "Starting repair of $($BrokenTweaks.Count) broken tweaks..." -Level "INFO" -Component "StartupCheck"
    
    $results = @()
    
    $catalog = @(Get-TGFTweakCatalog)
    foreach ($broken in $BrokenTweaks) {
        $tweakId = $broken.TweakId
        
        if ($DryRun) {
            Write-StartupLog -Message "[DRY RUN] Would re-apply: $tweakId" -Level "INFO" -Component "StartupCheck"
            $results += @{
                TweakId = $tweakId
                Action = "DryRun"
                Success = $true
            }
            continue
        }
        
        try {
            $tweak = @($catalog | Where-Object { $_.Id -eq $tweakId }) | Select-Object -First 1
            if (-not $tweak) { throw "Tweak not found: $tweakId" }
            $applyResult = Invoke-TGFApply -Tweak $tweak -Force:$Force
            $results += @{
                TweakId = $tweakId
                Action = "Repaired"
                Success = $applyResult.Success
                Error = $applyResult.Error
            }
            
            if ($applyResult.Success) {
                Write-StartupLog -Message "Successfully repaired: $tweakId" -Level "INFO" -Component "StartupCheck"
            } else {
                Write-StartupLog -Message "Failed to repair: $tweakId - $($applyResult.Error)" -Level "ERROR" -Component "StartupCheck"
            }
        }
        catch {
            $results += @{
                TweakId = $tweakId
                Action = "Failed"
                Success = $false
                Error = $_.Exception.Message
            }
            Write-StartupLog -Message "Exception repairing $tweakId : $_" -Level "ERROR" -Component "StartupCheck"
        }
    }
    
    return @{
        RepairedCount = ($results | Where-Object { $_.Success }).Count
        FailedCount = ($results | Where-Object { -not $_.Success }).Count
        Results = $results
    }
}

# Get debug logs
function Get-TGFDebugLogs {
    param(
        [int]$Days = 7,
        [int]$TailLines = 100
    )
    
    $logs = Get-ChildItem $script:LogPath -Filter "tgf5_*.log" -EA SilentlyContinue |
        Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-$Days) } |
        Sort-Object LastWriteTime -Descending
    
    if ($logs.Count -eq 0) {
        return "No logs found in the last $Days days."
    }
    
    $latestLog = $logs[0]
    $content = Get-Content $latestLog.FullName -Tail $TailLines
    
    return @{
        LogFile = $latestLog.FullName
        TotalLogFiles = $logs.Count
        Content = $content
    }
}

# Export debug info for bug reports
function Export-TGFDebugInfo {
    param(
        [string]$OutputPath = (Join-Path $env:USERPROFILE "Desktop\TGF5_Debug_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt")
    )
    
    Write-StartupLog -Message "Exporting debug info..." -Level "INFO" -Component "StartupCheck"
    
    $info = @"
========================================
TGF TUNING PACK 5.0 - DEBUG REPORT
========================================
Generated: $(Get-Date)
========================================

SYSTEM INFORMATION:
-------------------
OS: $([System.Environment]::OSVersion.VersionString)
Build: $([System.Environment]::OSVersion.Version.Build)
Architecture: $(if ([System.Environment]::Is64BitOperatingSystem) { 'x64' } else { 'x86' })
PowerShell: $($PSVersionTable.PSVersion)
Admin: $([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

HARDWARE:
---------
$(Get-CimInstance Win32_Processor | Select-Object -First 1 | ForEach-Object { "CPU: $($_.Name)" })
$(Get-CimInstance Win32_VideoController | Select-Object -First 1 | ForEach-Object { "GPU: $($_.Name)" })
RAM: $([math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)) GB

SESSION STATE:
--------------
$(if (Test-Path $script:SessionStatePath) { Get-Content $script:SessionStatePath -Raw } else { "No session state found" })

RECENT LOGS:
------------
$((Get-TGFDebugLogs -TailLines 50).Content -join "`n")

========================================
END OF DEBUG REPORT
========================================
"@

    $info | Set-Content $OutputPath -Encoding UTF8
    Write-StartupLog -Message "Debug info exported to: $OutputPath" -Level "INFO" -Component "StartupCheck"
    
    return @{
        Path = $OutputPath
        Success = $true
    }
}

# Run startup check (called when GUI starts)
function Invoke-TGFStartupCheck {
    [CmdletBinding()]
    param(
        [switch]$Silent
    )
    
    Write-StartupLog -Message "=== TGF Tuning Pack 5.0 Starting ===" -Level "INFO" -Component "StartupCheck"
    Write-StartupLog -Message "Windows Build: $([System.Environment]::OSVersion.Version.Build)" -Level "INFO" -Component "StartupCheck"
    
    $result = Test-TGFBrokenTweaks
    
    if (-not $Silent -and $result.HasBrokenTweaks) {
        Write-Warning "TGF5: Found $($result.BrokenCount) tweaks that may have been reverted!"
        Write-Warning "Run 'Repair-TGFBrokenTweaks' to restore them."
    }
    
    return $result
}

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Write-StartupLog',
        'Save-TGFSessionState',
        'Get-TGFSessionState',
        'Test-TGFBrokenTweaks',
        'Repair-TGFBrokenTweaks',
        'Get-TGFDebugLogs',
        'Export-TGFDebugInfo',
        'Invoke-TGFStartupCheck',
        'Initialize-TGFDirectories'
    )
}
