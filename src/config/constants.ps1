#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0.1 - Global Constants
.DESCRIPTION
    Centralized constants file to eliminate magic numbers throughout the codebase.
    All hardcoded values should be defined here for maintainability.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.1
#>

# ═══════════════════════════════════════════════════════════════════════════════
# NETWORK & API CONSTANTS
# ═══════════════════════════════════════════════════════════════════════════════

$script:TGFConstants = @{
    # Network timeouts and retries
    Network = @{
        DefaultTimeoutSec = 15
        MaxRetries = 3
        CacheTTLSec = 300           # 5 minutes
        CircuitBreakerThreshold = 5
        CircuitBreakerOpenDurationMin = 2
        ExponentialBackoffBase = 2
    }
    
    # Benchmark scoring weights
    Benchmark = @{
        CPUPrimeIterations = 100000
        GPUVRAMMaxBonus = 800
        DiskTestSizeMB = 100
        DiskBlockSizeKB = 4
        RAMTestSizeMB = 256
        LatencyTestDurationMs = 1000
        RunspacePoolMinThreads = 1
        RunspacePoolMaxThreads = 4
    }
    
    # GPU tier scoring (VRAM-based)
    GPUScoring = @{
        VRAM24GB = 800    # 4090, 7900XTX tier
        VRAM16GB = 700    # 4080, 4070Ti tier
        VRAM12GB = 600    # 4070, 3080 tier
        VRAM8GB = 450     # 3070, 6700XT tier
        VRAM6GB = 300     # 3060, 6600 tier
        VRAM4GB = 200     # Entry dedicated
        VRAM2GB = 100     # iGPU / very old
        Default = 50
        DedicatedBonus = 200
        NVIDIABonus = 50
        AMDBonus = 40
        IntelArcBonus = 30
        DriverFreshBonus90 = 50
        DriverFreshBonus180 = 30
        DriverFreshBonus365 = 10
    }
    
    # Risk level definitions
    RiskLevels = @{
        Safe = "Safe"
        Fast = "Fast"
        Experimental = "Experimental"
    }
    
    # UI Constants
    UI = @{
        DebounceDelayMs = 150
        ThrottleIntervalMs = 100
        LazyLoadBatchSize = 50
        VirtualScrollBufferSize = 20
        AnimationDurationMs = 200
        ToastDurationSec = 3
    }
    
    # File paths (relative to %LOCALAPPDATA%)
    Paths = @{
        AppDataFolder = "TGF5"
        LogsFolder = "logs"
        CacheFolder = "cache"
        BackupFolder = "backups"
        JournalFile = "journal-v51.jsonl"
        SettingsFile = "settings.json"
        ChecksumsFile = "catalog_checksums.json"
    }
    
    # Logging
    Logging = @{
        MaxLogFileSizeMB = 10
        MaxLogFilesKeep = 5
        LogDateFormat = "yyyy-MM-dd HH:mm:ss"
        LogFileNameFormat = "tgf5_{0:yyyyMMdd}.log"
    }
    
    # Profile targets
    ProfileTargets = @{
        Beginner = "beginner"
        Intermediate = "intermediate"
        Pro = "pro"
        Expert = "expert"
    }
    
    # Windows build numbers
    WindowsBuilds = @{
        Win10MinBuild = 19041
        Win11MinBuild = 22000
        Win10LTSCBuild = 19044
    }
}

# Export constants for use in other modules
function Get-TGFConstant {
    <#
    .SYNOPSIS
        Retrieves a constant value by path.
    .PARAMETER Path
        Dot-separated path to constant (e.g., "Network.MaxRetries")
    .EXAMPLE
        Get-TGFConstant -Path "Network.MaxRetries"  # Returns 3
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )
    
    $parts = $Path -split '\.'
    $value = $script:TGFConstants
    
    foreach ($part in $parts) {
        if ($value -is [hashtable] -and $value.ContainsKey($part)) {
            $value = $value[$part]
        } else {
            throw "Constant not found: $Path"
        }
    }
    
    return $value
}

# Shorthand alias
Set-Alias -Name tgfc -Value Get-TGFConstant -Scope Script

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function Get-TGFConstant -Variable TGFConstants
}
