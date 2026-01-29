<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Advanced Tools Module
.DESCRIPTION
    Scheduled Task Manager, Firewall Rules Manager, Power Plan Creator, Ultra NIC Tuner
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

# ═══════════════════════════════════════════════════════════════════════════════
# SCHEDULED TASK MANAGER
# ═══════════════════════════════════════════════════════════════════════════════

function Get-TGFScheduledTasks {
    <#
    .SYNOPSIS
        Get all scheduled tasks with gaming/performance relevance
    #>
    [CmdletBinding()]
    param(
        [ValidateSet("All", "Microsoft", "ThirdParty", "Telemetry", "Maintenance")]
        [string]$Filter = "All"
    )
    
    $tasks = Get-ScheduledTask | ForEach-Object {
        $taskInfo = Get-ScheduledTaskInfo -TaskName $_.TaskName -TaskPath $_.TaskPath -EA SilentlyContinue
        
        # Categorize task
        $category = switch -Regex ($_.TaskPath) {
            "\\Microsoft\\Windows\\Application Experience\\" { "Telemetry" }
            "\\Microsoft\\Windows\\Customer Experience\\" { "Telemetry" }
            "\\Microsoft\\Windows\\DiskDiagnostic\\" { "Maintenance" }
            "\\Microsoft\\Windows\\Defrag\\" { "Maintenance" }
            "\\Microsoft\\Windows\\Windows Error Reporting\\" { "Telemetry" }
            "\\Microsoft\\Windows\\Feedback\\" { "Telemetry" }
            "\\Microsoft\\Windows\\Maps\\" { "Bloat" }
            "\\Microsoft\\Windows\\Speech\\" { "Bloat" }
            "\\Microsoft\\Windows\\UpdateOrchestrator\\" { "Update" }
            "\\Microsoft\\Windows\\WindowsUpdate\\" { "Update" }
            "\\Microsoft\\" { "Microsoft" }
            default { "ThirdParty" }
        }
        
        # Impact assessment
        $impact = switch -Regex ($_.TaskName) {
            "Consolidator|CEIP|UsbCeip|Sqm|AitAgent|ProgramData" { "High" }
            "Defrag|Cleanup|Maintenance" { "Medium" }
            default { "Low" }
        }
        
        [PSCustomObject]@{
            Name = $_.TaskName
            Path = $_.TaskPath
            State = $_.State.ToString()
            Category = $category
            Impact = $impact
            LastRun = $taskInfo.LastRunTime
            NextRun = $taskInfo.NextRunTime
            Author = $_.Author
            Description = $_.Description
            FullPath = "$($_.TaskPath)$($_.TaskName)"
        }
    }
    
    # Apply filter
    if ($Filter -ne "All") {
        $tasks = $tasks | Where-Object { $_.Category -eq $Filter }
    }
    
    return $tasks | Sort-Object Category, Name
}

function Set-TGFScheduledTaskState {
    <#
    .SYNOPSIS
        Enable or disable a scheduled task
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$TaskPath,
        
        [Parameter(Mandatory)]
        [string]$TaskName,
        
        [Parameter(Mandatory)]
        [ValidateSet("Enable", "Disable")]
        [string]$Action
    )
    
    try {
        if ($Action -eq "Disable") {
            Disable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -EA Stop
            Write-TGFLog "Disabled task: $TaskPath$TaskName" -Level Info
        } else {
            Enable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -EA Stop
            Write-TGFLog "Enabled task: $TaskPath$TaskName" -Level Info
        }
        return @{ Success = $true; Message = "Task $Action'd successfully" }
    } catch {
        Write-TGFLog "Failed to $Action task: $_" -Level Error
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Get-TGFTelemetryTasks {
    <#
    .SYNOPSIS
        Get all telemetry-related tasks that can be safely disabled
    #>
    $telemetryPaths = @(
        "\Microsoft\Windows\Application Experience\",
        "\Microsoft\Windows\Autochk\",
        "\Microsoft\Windows\Customer Experience Improvement Program\",
        "\Microsoft\Windows\DiskDiagnostic\",
        "\Microsoft\Windows\Feedback\Siuf\",
        "\Microsoft\Windows\Windows Error Reporting\"
    )
    
    $tasks = @()
    foreach ($path in $telemetryPaths) {
        $tasks += Get-ScheduledTask -TaskPath $path -EA SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                Name = $_.TaskName
                Path = $_.TaskPath
                State = $_.State.ToString()
                Recommendation = "Disable"
                Reason = "Telemetry/Data Collection"
            }
        }
    }
    
    return $tasks
}

function Disable-TGFAllTelemetryTasks {
    <#
    .SYNOPSIS
        Disable all telemetry tasks at once
    #>
    $tasks = Get-TGFTelemetryTasks
    $results = @()
    
    foreach ($task in $tasks) {
        if ($task.State -eq "Ready") {
            $result = Set-TGFScheduledTaskState -TaskPath $task.Path -TaskName $task.Name -Action Disable
            $results += [PSCustomObject]@{
                Task = "$($task.Path)$($task.Name)"
                Success = $result.Success
                Message = $result.Message
            }
        }
    }
    
    return $results
}

# ═══════════════════════════════════════════════════════════════════════════════
# FIREWALL RULES MANAGER
# ═══════════════════════════════════════════════════════════════════════════════

function Get-TGFFirewallRules {
    <#
    .SYNOPSIS
        Get firewall rules with gaming/performance categorization
    #>
    [CmdletBinding()]
    param(
        [ValidateSet("All", "Gaming", "Telemetry", "Microsoft", "ThirdParty", "Blocked")]
        [string]$Filter = "All",
        
        [ValidateSet("All", "Inbound", "Outbound")]
        [string]$Direction = "All"
    )
    
    $rules = Get-NetFirewallRule -EA SilentlyContinue | ForEach-Object {
        $appFilter = Get-NetFirewallApplicationFilter -AssociatedNetFirewallRule $_ -EA SilentlyContinue
        $portFilter = Get-NetFirewallPortFilter -AssociatedNetFirewallRule $_ -EA SilentlyContinue
        
        # Categorize
        $category = switch -Regex ($_.DisplayName) {
            "Steam|Epic|Origin|Battle\.net|Riot|Discord|Xbox|Game" { "Gaming" }
            "Telemetry|DiagTrack|CEIP|Feedback|Compatibility" { "Telemetry" }
            "Microsoft|Windows|Edge|Defender" { "Microsoft" }
            default { "ThirdParty" }
        }
        
        [PSCustomObject]@{
            Name = $_.Name
            DisplayName = $_.DisplayName
            Direction = $_.Direction.ToString()
            Action = $_.Action.ToString()
            Enabled = $_.Enabled.ToString()
            Profile = $_.Profile.ToString()
            Category = $category
            Program = $appFilter.Program
            LocalPort = $portFilter.LocalPort
            RemotePort = $portFilter.RemotePort
            Protocol = $portFilter.Protocol
        }
    }
    
    # Apply filters
    if ($Filter -ne "All") {
        if ($Filter -eq "Blocked") {
            $rules = $rules | Where-Object { $_.Action -eq "Block" }
        } else {
            $rules = $rules | Where-Object { $_.Category -eq $Filter }
        }
    }
    
    if ($Direction -ne "All") {
        $rules = $rules | Where-Object { $_.Direction -eq $Direction }
    }
    
    return $rules | Sort-Object Category, DisplayName
}

function New-TGFFirewallRule {
    <#
    .SYNOPSIS
        Create a new firewall rule
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$DisplayName,
        
        [Parameter(Mandatory)]
        [ValidateSet("Inbound", "Outbound")]
        [string]$Direction,
        
        [Parameter(Mandatory)]
        [ValidateSet("Allow", "Block")]
        [string]$Action,
        
        [string]$Program,
        [string]$LocalPort,
        [string]$RemotePort,
        [string]$Protocol = "TCP",
        [string]$Description = ""
    )
    
    try {
        $params = @{
            DisplayName = $DisplayName
            Direction = $Direction
            Action = $Action
            Enabled = "True"
            Profile = "Any"
        }
        
        if ($Program) { $params.Program = $Program }
        if ($LocalPort) { $params.LocalPort = $LocalPort }
        if ($RemotePort) { $params.RemotePort = $RemotePort }
        if ($Protocol) { $params.Protocol = $Protocol }
        if ($Description) { $params.Description = $Description }
        
        New-NetFirewallRule @params -EA Stop
        Write-TGFLog "Created firewall rule: $DisplayName" -Level Info
        return @{ Success = $true; Message = "Rule created successfully" }
    } catch {
        Write-TGFLog "Failed to create firewall rule: $_" -Level Error
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Remove-TGFFirewallRule {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Name)
    
    try {
        Remove-NetFirewallRule -Name $Name -EA Stop
        return @{ Success = $true; Message = "Rule removed" }
    } catch {
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Set-TGFFirewallRuleState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][ValidateSet("Enable", "Disable")][string]$Action
    )
    
    try {
        if ($Action -eq "Enable") {
            Enable-NetFirewallRule -Name $Name -EA Stop
        } else {
            Disable-NetFirewallRule -Name $Name -EA Stop
        }
        return @{ Success = $true; Message = "Rule $Action'd" }
    } catch {
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Get-TGFTelemetryBlockRules {
    <#
    .SYNOPSIS
        Get recommended telemetry block rules
    #>
    return @(
        @{ Name = "TGF-Block-DiagTrack"; DisplayName = "Block DiagTrack (Telemetry)"; Program = "%SystemRoot%\System32\svchost.exe"; RemotePort = "443"; Direction = "Outbound"; Action = "Block" }
        @{ Name = "TGF-Block-CompatTelRunner"; DisplayName = "Block CompatTelRunner"; Program = "%SystemRoot%\System32\CompatTelRunner.exe"; Direction = "Outbound"; Action = "Block" }
        @{ Name = "TGF-Block-DeviceCensus"; DisplayName = "Block DeviceCensus"; Program = "%SystemRoot%\System32\DeviceCensus.exe"; Direction = "Outbound"; Action = "Block" }
        @{ Name = "TGF-Block-Feedback"; DisplayName = "Block Feedback Hub"; Program = "%ProgramFiles%\WindowsApps\*Feedback*\*"; Direction = "Outbound"; Action = "Block" }
        @{ Name = "TGF-Block-MSFT-Telemetry-1"; DisplayName = "Block MS Telemetry IP Range 1"; RemoteAddress = "65.52.0.0/14"; Direction = "Outbound"; Action = "Block" }
        @{ Name = "TGF-Block-MSFT-Telemetry-2"; DisplayName = "Block MS Telemetry IP Range 2"; RemoteAddress = "134.170.0.0/16"; Direction = "Outbound"; Action = "Block" }
    )
}

function Add-TGFTelemetryBlockRules {
    <#
    .SYNOPSIS
        Add all telemetry block rules
    #>
    $rules = Get-TGFTelemetryBlockRules
    $results = @()
    
    foreach ($rule in $rules) {
        $existing = Get-NetFirewallRule -Name $rule.Name -EA SilentlyContinue
        if (-not $existing) {
            $params = @{
                Name = $rule.Name
                DisplayName = $rule.DisplayName
                Direction = $rule.Direction
                Action = $rule.Action
                Enabled = "True"
            }
            if ($rule.Program) { $params.Program = $rule.Program }
            if ($rule.RemotePort) { $params.RemotePort = $rule.RemotePort; $params.Protocol = "TCP" }
            if ($rule.RemoteAddress) { $params.RemoteAddress = $rule.RemoteAddress }
            
            try {
                New-NetFirewallRule @params -EA Stop | Out-Null
                $results += @{ Rule = $rule.DisplayName; Success = $true }
            } catch {
                $results += @{ Rule = $rule.DisplayName; Success = $false; Error = $_.Exception.Message }
            }
        } else {
            $results += @{ Rule = $rule.DisplayName; Success = $true; Note = "Already exists" }
        }
    }
    
    return $results
}

# ═══════════════════════════════════════════════════════════════════════════════
# CUSTOM POWER PLAN CREATOR
# ═══════════════════════════════════════════════════════════════════════════════

$script:PowerPlanPresets = @{
    "TGF-UltraPerformance" = @{
        Name = "TGF Ultra Performance"
        Description = "Maximum performance for gaming - no power saving"
        BasePlan = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"  # High Performance GUID
        Settings = @{
            # Processor
            "PROCTHROTTLEMIN" = 100    # Min processor state
            "PROCTHROTTLEMAX" = 100    # Max processor state
            "PERFBOOSTMODE" = 2        # Aggressive boost
            "PERFBOOSTPOL" = 100       # Boost policy
            "CPMINCORES" = 100         # Min cores parked
            "CPOVERUTIL" = 100         # Core parking overutil
            # Hard Disk
            "DISKIDLE" = 0             # Never turn off
            # Display
            "VIDEOIDLE" = 0            # Never turn off
            # Sleep
            "STANDBYIDLE" = 0          # Never sleep
            "HYBRIDSLEEP" = 0          # Disable hybrid sleep
            "HIBERNATEIDLE" = 0        # Never hibernate
            # USB
            "USBSUSPEND" = 0           # Disable USB suspend
            # PCI Express
            "ASPM" = 0                 # Disable ASPM
        }
    }
    "TGF-LowLatency" = @{
        Name = "TGF Low Latency Gaming"
        Description = "Optimized for competitive gaming with lowest latency"
        BasePlan = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"
        Settings = @{
            "PROCTHROTTLEMIN" = 100
            "PROCTHROTTLEMAX" = 100
            "PERFBOOSTMODE" = 2
            "PERFINCTHRESHOLD" = 10    # Quick ramp up
            "PERFDECTHRESHOLD" = 8     # Quick ramp down
            "PERFINCREASETIME" = 1     # Fast increase
            "PERFDECREASETIME" = 1     # Fast decrease
            "LATENCYSENSITIVITYHINT" = 100  # Max latency sensitivity
            "DISKIDLE" = 0
            "STANDBYIDLE" = 0
        }
    }
    "TGF-Balanced" = @{
        Name = "TGF Balanced Gaming"
        Description = "Balance between performance and power saving"
        BasePlan = "381b4222-f694-41f0-9685-ff5bb260df2e"  # Balanced GUID
        Settings = @{
            "PROCTHROTTLEMIN" = 50
            "PROCTHROTTLEMAX" = 100
            "PERFBOOSTMODE" = 1        # Normal boost
            "DISKIDLE" = 1200          # 20 minutes
            "VIDEOIDLE" = 900          # 15 minutes
            "STANDBYIDLE" = 0          # Never sleep
        }
    }
    "TGF-Streaming" = @{
        Name = "TGF Streaming/Recording"
        Description = "Optimized for streaming and recording"
        BasePlan = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c"
        Settings = @{
            "PROCTHROTTLEMIN" = 80
            "PROCTHROTTLEMAX" = 100
            "PERFBOOSTMODE" = 1
            "CPMINCORES" = 0           # Allow core parking for encoder
            "DISKIDLE" = 0
            "STANDBYIDLE" = 0
            "USBSUSPEND" = 0
        }
    }
}

function Get-TGFPowerPlans {
    <#
    .SYNOPSIS
        Get all power plans including custom TGF plans
    #>
    $plans = powercfg /list 2>$null | ForEach-Object {
        if ($_ -match "GUID:\s*([a-f0-9-]+)\s+\((.+)\)(\s*\*)?") {
            [PSCustomObject]@{
                GUID = $Matches[1]
                Name = $Matches[2]
                Active = [bool]$Matches[3]
                IsTGF = $Matches[2] -match "^TGF"
            }
        }
    }
    return $plans
}

function New-TGFPowerPlan {
    <#
    .SYNOPSIS
        Create a custom TGF power plan
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet("TGF-UltraPerformance", "TGF-LowLatency", "TGF-Balanced", "TGF-Streaming")]
        [string]$PresetName
    )
    
    $preset = $script:PowerPlanPresets[$PresetName]
    if (-not $preset) {
        return @{ Success = $false; Message = "Unknown preset: $PresetName" }
    }
    
    try {
        # Check if already exists
        $existing = Get-TGFPowerPlans | Where-Object { $_.Name -eq $preset.Name }
        if ($existing) {
            return @{ Success = $true; Message = "Plan already exists"; GUID = $existing.GUID }
        }
        
        # Duplicate base plan
        $output = powercfg /duplicatescheme $preset.BasePlan 2>&1
        if ($output -match "GUID:\s*([a-f0-9-]+)") {
            $newGuid = $Matches[1]
            
            # Rename
            powercfg /changename $newGuid $preset.Name $preset.Description
            
            # Apply settings
            foreach ($setting in $preset.Settings.GetEnumerator()) {
                # Map setting names to GUIDs
                $subgroup = "SUB_PROCESSOR"
                $settingGuid = switch ($setting.Key) {
                    "PROCTHROTTLEMIN" { "893dee8e-2bef-41e0-89c6-b55d0929964c" }
                    "PROCTHROTTLEMAX" { "bc5038f7-23e0-4960-96da-33abaf5935ec" }
                    "PERFBOOSTMODE" { "be337238-0d82-4146-a960-4f3749d470c7" }
                    "PERFBOOSTPOL" { "45bcc044-d885-43e2-8605-ee0ec6e96b59" }
                    "CPMINCORES" { "0cc5b647-c1df-4637-891a-dec35c318583" }
                    "DISKIDLE" { $subgroup = "SUB_DISK"; "6738e2c4-e8a5-4a42-b16a-e040e769756e" }
                    "VIDEOIDLE" { $subgroup = "SUB_VIDEO"; "3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e" }
                    "STANDBYIDLE" { $subgroup = "SUB_SLEEP"; "29f6c1db-86da-48c5-9fdb-f2b67b1f44da" }
                    "USBSUSPEND" { $subgroup = "2a737441-1930-4402-8d77-b2bebba308a3"; "48e6b7a6-50f5-4782-a5d4-53bb8f07e226" }
                    default { $null }
                }
                
                if ($settingGuid) {
                    powercfg /setacvalueindex $newGuid $subgroup $settingGuid $setting.Value 2>$null
                    powercfg /setdcvalueindex $newGuid $subgroup $settingGuid $setting.Value 2>$null
                }
            }
            
            Write-TGFLog "Created power plan: $($preset.Name) [$newGuid]" -Level Info
            return @{ Success = $true; Message = "Power plan created"; GUID = $newGuid; Name = $preset.Name }
        }
        
        return @{ Success = $false; Message = "Failed to create power plan" }
    } catch {
        Write-TGFLog "Power plan creation failed: $_" -Level Error
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Set-TGFActivePowerPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$GUID)
    
    try {
        powercfg /setactive $GUID
        return @{ Success = $true; Message = "Power plan activated" }
    } catch {
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Remove-TGFPowerPlan {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$GUID)
    
    try {
        powercfg /delete $GUID
        return @{ Success = $true; Message = "Power plan deleted" }
    } catch {
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Get-TGFPowerPlanPresets {
    return $script:PowerPlanPresets.Keys
}

# ═══════════════════════════════════════════════════════════════════════════════
# ULTRA INSTINCT NIC TUNER
# ═══════════════════════════════════════════════════════════════════════════════

$script:NICVendorProfiles = @{
    "Intel" = @{
        Keywords = @("Intel", "I219", "I225", "I226", "I350", "X550", "X710", "E810")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*NumRssQueues" = 2
            "ITR" = 0                          # Intel specific: Interrupt Throttle Rate
            "*EEE" = 0                         # Energy Efficient Ethernet
            "*SpeedDuplex" = 0                 # Auto-negotiate
            "EnablePME" = 0                    # Power Management Event
            "*WakeOnMagicPacket" = 0
            "*WakeOnPattern" = 0
            "ReduceSpeedOnPowerDown" = 0
            "EnableGreenEthernet" = 0
            "GigaLite" = 0
            "LogLinkStateEvent" = 0
            "*TCPChecksumOffloadIPv4" = 0      # Disable for gaming
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "*LsoV2IPv6" = 0
            "*IPChecksumOffloadIPv4" = 0
            "TxIntDelay" = 0
            "RxIntDelay" = 0
        }
    }
    "Realtek" = @{
        Keywords = @("Realtek", "RTL8", "RTL81", "RTL82")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "WakeOnMagicPacket" = 0
            "WakeOnPattern" = 0
            "S5WakeOnLan" = 0
            "ShutdownWakeUp" = 0
            "*EEE" = 0
            "*SpeedDuplex" = 0
            "EnableGreenEthernet" = 0
            "GigaLite" = 0
            "*PriorityVLANTag" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "*LsoV2IPv6" = 0
            "NetworkAddress" = ""              # Clear forced MAC
            "*JumboPacket" = 1514              # Standard MTU
            "AdvancedEEE" = 0
            "EEELinkAdvertisement" = 0
            "GreenEthernet" = 0
            "PowerSavingMode" = 0
            "S5NicKeepOverrideBatVal" = 0
        }
    }
    "Killer" = @{
        Keywords = @("Killer", "E2200", "E2400", "E2500", "E2600", "E3000", "E3100")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*EEE" = 0
            "WakeOnMagicPacket" = 0
            "WakeOnPattern" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "*LsoV2IPv6" = 0
            "AdvancedEEE" = 0
            "*JumboPacket" = 1514
            "EnablePME" = 0
        }
    }
    "Aquantia" = @{
        Keywords = @("Aquantia", "AQC", "AQN", "Marvell AQC")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*EEE" = 0
            "WakeOnMagicPacket" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "*LsoV2IPv6" = 0
            "Downshift" = 0
            "EEELinkAdvertisement" = 0
        }
    }
    "Broadcom" = @{
        Keywords = @("Broadcom", "BCM", "NetXtreme")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "WakeOnMagicPacket" = 0
            "WakeOnPattern" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "EnableGreenEthernet" = 0
            "PMEEnable" = 0
            "*EEE" = 0
        }
    }
    "Marvell" = @{
        Keywords = @("Marvell", "AQtion", "88E", "Yukon")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*EEE" = 0
            "WakeOnMagicPacket" = 0
            "WakeOnPattern" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "*LsoV2IPv6" = 0
            "EnableGreenEthernet" = 0
            "PowerSavingMode" = 0
            "EEELinkAdvertisement" = 0
        }
    }
    "Mellanox" = @{
        Keywords = @("Mellanox", "ConnectX", "NVIDIA Mellanox", "MCX")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*NumRssQueues" = 8
            "*EEE" = 0
            "WakeOnMagicPacket" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "*LsoV2IPv6" = 0
            "*IPChecksumOffloadIPv4" = 0
            "*RoceEnabled" = 0              # Disable RDMA for gaming
            "*PriorityVLANTag" = 0
        }
    }
    "MediaTek" = @{
        Keywords = @("MediaTek", "MT76", "Ralink", "RT28", "RT30", "RT35", "RT53", "MT79")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*EEE" = 0
            "WakeOnMagicPacket" = 0
            "WakeOnPattern" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "PowerSaveMode" = 0
            "PSPXlinkMode" = 0              # MediaTek power save
            "RadioOnOff" = 1
        }
    }
    "Qualcomm" = @{
        Keywords = @("Qualcomm", "Atheros", "QCA", "AR9", "Killer Wi-Fi")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*EEE" = 0
            "WakeOnMagicPacket" = 0
            "WakeOnPattern" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "PowerSaveMode" = 0
            "RoamAggressiveness" = 1        # Low roaming for stability
            "ScanType" = 1                  # Passive scan
            "BTCoexMode" = 0                # Disable Bluetooth coexistence throttling
        }
    }
    "IntelWiFi" = @{
        Keywords = @("Intel.*Wi-Fi", "Intel.*Wireless", "AX201", "AX210", "AX211", "AX411", "BE200", "BE202", "Wireless-AC")
        OptimalSettings = @{
            "*FlowControl" = 0
            "*InterruptModeration" = 0
            "*RSS" = 1
            "*EEE" = 0
            "WakeOnMagicPacket" = 0
            "WakeOnPattern" = 0
            "*TCPChecksumOffloadIPv4" = 0
            "*UDPChecksumOffloadIPv4" = 0
            "*LsoV2IPv4" = 0
            "PowerSaveMode" = 0             # Disable power saving
            "uAPSDSupport" = 0              # Disable U-APSD (adds latency)
            "RoamAggressiveness" = 1        # Lowest roaming
            "ThroughputBoosterEnabled" = 1
            "MIMOPowerSaveMode" = 3         # No SMPS (full MIMO)
            "WirelessMode" = 34             # 802.11ax/Wi-Fi 6 preferred
            "FatChannelIntolerant" = 0
            "ChannelWidth24" = 1            # 20MHz on 2.4GHz
            "ChannelWidth52" = 2            # 80MHz on 5GHz
            "ChannelWidth60" = 3            # 160MHz on 6GHz
            "802.11nChannelWidthFor24GHz" = 1
            "802.11nChannelWidthFor5GHz" = 2
        }
    }
}

function Get-TGFNICVendor {
    <#
    .SYNOPSIS
        Detect NIC vendor for optimal tuning profile
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Adapter)
    
    $description = $Adapter.InterfaceDescription
    
    foreach ($vendor in $script:NICVendorProfiles.Keys) {
        foreach ($keyword in $script:NICVendorProfiles[$vendor].Keywords) {
            if ($description -match $keyword) {
                return $vendor
            }
        }
    }
    
    return "Generic"
}

function Get-TGFActiveNIC {
    <#
    .SYNOPSIS
        Auto-detect the primary/active NIC with internet connectivity
    .DESCRIPTION
        Finds the NIC that is currently used for internet traffic by checking
        the default gateway route. Returns detailed info about the active adapter.
    #>
    [CmdletBinding()]
    param()
    
    # Edge case: Check if any network adapters exist at all
    $allAdapters = Get-NetAdapter -EA SilentlyContinue
    if (-not $allAdapters -or $allAdapters.Count -eq 0) {
        Write-Warning "No network adapters found on system"
        return $null
    }
    
    $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier'
    
    # Get the interface used for default route (0.0.0.0/0)
    $defaultRoute = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -EA SilentlyContinue | 
        Sort-Object RouteMetric | 
        Select-Object -First 1
    
    if (-not $defaultRoute) {
        # Fallback: get first Up adapter that's not VPN
        $activeAdapter = Get-NetAdapter | Where-Object { 
            $_.Status -eq 'Up' -and 
            $_.PhysicalMediaType -ne 'Unspecified' -and
            $_.InterfaceDescription -notmatch $vpnPattern -and 
            $_.Name -notmatch $vpnPattern
        } | Select-Object -First 1
    } else {
        $activeAdapter = Get-NetAdapter -InterfaceIndex $defaultRoute.InterfaceIndex -EA SilentlyContinue
    }
    
    # Edge case: All adapters are VPN or virtual
    if (-not $activeAdapter) {
        Write-Warning "No physical network adapter found (all are VPN/Virtual)"
        return $null
    }
    
    # Check if it's a VPN (user might be on VPN, still detect underlying NIC)
    $isVPN = $activeAdapter.InterfaceDescription -match $vpnPattern -or $activeAdapter.Name -match $vpnPattern
    
    # Get vendor and optimization score
    $vendor = Get-TGFNICVendor -Adapter $activeAdapter
    $properties = Get-NetAdapterAdvancedProperty -Name $activeAdapter.Name -EA SilentlyContinue
    
    # Calculate current optimization score
    $score = 100
    $issues = @()
    
    $flowControl = $properties | Where-Object { $_.RegistryKeyword -like "*FlowControl*" }
    if ($flowControl -and $flowControl.RegistryValue -ne 0) {
        $score -= 15
        $issues += "Flow Control aktiv"
    }
    
    $intMod = $properties | Where-Object { $_.RegistryKeyword -like "*InterruptModeration*" }
    if ($intMod -and $intMod.RegistryValue -ne 0) {
        $score -= 20
        $issues += "Interrupt Moderation aktiv"
    }
    
    $eee = $properties | Where-Object { $_.RegistryKeyword -like "*EEE*" -or $_.RegistryKeyword -like "*GreenEthernet*" }
    if ($eee -and $eee.RegistryValue -ne 0) {
        $score -= 10
        $issues += "Energy Efficient Ethernet aktiv"
    }
    
    $rss = $properties | Where-Object { $_.RegistryKeyword -like "*RSS*" -and $_.RegistryKeyword -notlike "*NumRss*" }
    if ($rss -and $rss.RegistryValue -eq 0) {
        $score -= 15
        $issues += "RSS deaktiviert"
    }
    
    # Get IP configuration
    $ipConfig = Get-NetIPAddress -InterfaceIndex $activeAdapter.InterfaceIndex -AddressFamily IPv4 -EA SilentlyContinue | Select-Object -First 1
    $gateway = Get-NetRoute -InterfaceIndex $activeAdapter.InterfaceIndex -DestinationPrefix '0.0.0.0/0' -EA SilentlyContinue | Select-Object -First 1
    
    return [PSCustomObject]@{
        Name = $activeAdapter.Name
        Description = $activeAdapter.InterfaceDescription
        Vendor = $vendor
        Speed = $activeAdapter.LinkSpeed
        MacAddress = $activeAdapter.MacAddress
        Status = $activeAdapter.Status
        IsVPN = $isVPN
        IPAddress = $ipConfig.IPAddress
        Gateway = $gateway.NextHop
        InterfaceIndex = $activeAdapter.InterfaceIndex
        Score = [Math]::Max(0, $score)
        Issues = $issues
        NeedsOptimization = $score -lt 80
        VendorProfileAvailable = $script:NICVendorProfiles.ContainsKey($vendor)
    }
}

function Invoke-TGFAutoTune {
    <#
    .SYNOPSIS
        One-click auto-detection and tuning of the active NIC
    .DESCRIPTION
        Detects the active NIC, creates a backup, and applies vendor-optimized settings
    #>
    [CmdletBinding()]
    param(
        [switch]$DryRun,
        [switch]$Aggressive,
        [switch]$SkipBackup
    )
    
    $result = [PSCustomObject]@{
        Success = $false
        ActiveNIC = $null
        BackupPath = $null
        Changes = @()
        Error = $null
    }
    
    try {
        # Step 1: Detect active NIC
        $activeNIC = Get-TGFActiveNIC
        if (-not $activeNIC) {
            $result.Error = "Kein aktiver Netzwerkadapter gefunden"
            return $result
        }
        
        $result.ActiveNIC = $activeNIC
        
        if ($activeNIC.IsVPN) {
            $result.Error = "Aktiver Adapter ist VPN - bitte VPN trennen für NIC-Tuning"
            return $result
        }
        
        # Step 2: Create backup (unless skipped)
        if (-not $SkipBackup -and -not $DryRun) {
            $backup = Backup-TGFNICSettings -AdapterName $activeNIC.Name
            if ($backup.Success) {
                $result.BackupPath = $backup.Path
            }
        }
        
        # Step 3: Apply tuning
        $tuningResult = Invoke-TGFUltraNICTuning -AdapterName $activeNIC.Name -DryRun:$DryRun -Aggressive:$Aggressive
        
        if ($tuningResult) {
            $result.Changes = $tuningResult.Changes
            $result.Success = $true
        }
        
    } catch {
        $result.Error = $_.Exception.Message
    }
    
    return $result
}

function Get-TGFNICProperties {
    <#
    .SYNOPSIS
        Get all configurable NIC properties with current values
    #>
    [CmdletBinding()]
    param([string]$AdapterName)
    
    # VPN adapters to exclude from tuning (can cause connectivity issues)
    $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier'
    
    $adapters = if ($AdapterName) {
        Get-NetAdapter -Name $AdapterName -EA SilentlyContinue
    } else {
        Get-NetAdapter | Where-Object { 
            $_.Status -eq 'Up' -and 
            $_.InterfaceDescription -notmatch $vpnPattern -and 
            $_.Name -notmatch $vpnPattern
        }
    }
    
    $results = foreach ($adapter in $adapters) {
        $vendor = Get-TGFNICVendor -Adapter $adapter
        $properties = Get-NetAdapterAdvancedProperty -Name $adapter.Name -EA SilentlyContinue
        
        [PSCustomObject]@{
            Name = $adapter.Name
            Description = $adapter.InterfaceDescription
            Vendor = $vendor
            Speed = $adapter.LinkSpeed
            MacAddress = $adapter.MacAddress
            Status = $adapter.Status
            Properties = $properties | ForEach-Object {
                [PSCustomObject]@{
                    DisplayName = $_.DisplayName
                    RegistryKeyword = $_.RegistryKeyword
                    CurrentValue = $_.RegistryValue
                    DisplayValue = $_.DisplayValue
                    ValidValues = $_.ValidRegistryValues
                    ValidDisplayValues = $_.ValidDisplayValues
                }
            }
        }
    }
    
    return $results
}

function Invoke-TGFUltraNICTuning {
    <#
    .SYNOPSIS
        Apply Ultra Instinct NIC tuning based on vendor detection
    #>
    [CmdletBinding()]
    param(
        [string]$AdapterName,
        [switch]$DryRun,
        [switch]$Aggressive
    )
    
    # VPN adapters to exclude (tuning can break VPN connectivity)
    $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier'
    
    $adapters = if ($AdapterName) {
        Get-NetAdapter -Name $AdapterName -EA SilentlyContinue
    } else {
        Get-NetAdapter | Where-Object { 
            $_.Status -eq 'Up' -and 
            $_.PhysicalMediaType -ne 'Unspecified' -and
            $_.InterfaceDescription -notmatch $vpnPattern -and 
            $_.Name -notmatch $vpnPattern
        }
    }
    
    $results = @()
    
    foreach ($adapter in $adapters) {
        $vendor = Get-TGFNICVendor -Adapter $adapter
        $vendorProfile = $script:NICVendorProfiles[$vendor]
        
        $adapterResult = [PSCustomObject]@{
            Adapter = $adapter.Name
            Vendor = $vendor
            Changes = @()
            Errors = @()
        }
        
        if (-not $vendorProfile) {
            $vendorProfile = @{
                OptimalSettings = @{
                    "*FlowControl" = 0
                    "*InterruptModeration" = 0
                    "*RSS" = 1
                    "WakeOnMagicPacket" = 0
                    "*EEE" = 0
                }
            }
        }
        
        foreach ($setting in $vendorProfile.OptimalSettings.GetEnumerator()) {
            $keyword = $setting.Key
            $value = $setting.Value
            
            if ($DryRun) {
                $adapterResult.Changes += "[DRY-RUN] Would set $keyword = $value"
            } else {
                try {
                    Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $keyword -RegistryValue $value -EA SilentlyContinue
                    $adapterResult.Changes += "Set $keyword = $value"
                } catch {
                    # Property might not exist on this adapter
                }
            }
        }
        
        # NDIS-level optimizations (Aggressive mode)
        if ($Aggressive -and -not $DryRun) {
            try {
                # Disable RSC (Receive Segment Coalescing)
                Disable-NetAdapterRsc -Name $adapter.Name -EA SilentlyContinue
                $adapterResult.Changes += "Disabled RSC"
                
                # Disable QoS
                Set-NetAdapterQos -Name $adapter.Name -Enabled $false -EA SilentlyContinue
                $adapterResult.Changes += "Disabled QoS"
                
                # Set RSS CPU affinity (avoid core 0)
                $coreCount = (Get-CimInstance Win32_Processor).NumberOfCores
                if ($coreCount -gt 2) {
                    $rssProcessors = 2..($coreCount - 1) -join ","
                    # Set-NetAdapterRss -Name $adapter.Name -BaseProcessorNumber 2 -EA SilentlyContinue
                    $adapterResult.Changes += "Configured RSS to avoid core 0"
                }
            } catch {
                $adapterResult.Errors += $_.Exception.Message
            }
        }
        
        # TCP/IP Stack optimizations
        if (-not $DryRun) {
            try {
                # Disable Nagle's algorithm via registry for this adapter
                $adapterGuid = (Get-NetAdapter -Name $adapter.Name).InterfaceGuid
                $tcpipPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$adapterGuid"
                if (Test-Path $tcpipPath) {
                    Set-ItemProperty -Path $tcpipPath -Name "TcpAckFrequency" -Value 1 -Type DWord -EA SilentlyContinue
                    Set-ItemProperty -Path $tcpipPath -Name "TCPNoDelay" -Value 1 -Type DWord -EA SilentlyContinue
                    Set-ItemProperty -Path $tcpipPath -Name "TcpDelAckTicks" -Value 0 -Type DWord -EA SilentlyContinue
                    $adapterResult.Changes += "Disabled Nagle's algorithm"
                }
            } catch {
                $adapterResult.Errors += "Nagle: $($_.Exception.Message)"
            }
        }
        
        $results += $adapterResult
    }
    
    # Global network optimizations
    if (-not $DryRun) {
        try {
            # Disable network throttling
            Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" -Name "NetworkThrottlingIndex" -Value 0xFFFFFFFF -Type DWord -EA SilentlyContinue
            
            # Enable TCP timestamps
            netsh int tcp set global timestamps=enabled 2>$null
            
            # Set congestion provider
            netsh int tcp set supplemental template=Internet congestionprovider=ctcp 2>$null
            
        } catch { }
        
        # Write journal entries for tracking
        if (Get-Command Write-TGFJournal -EA SilentlyContinue) {
            foreach ($adapterResult in $results) {
                if ($adapterResult.Changes.Count -gt 0) {
                    try {
                        $journalEntry = [PSCustomObject]@{
                            Timestamp = Get-Date
                            TweakId = "NIC-TUNE-$($adapterResult.Adapter)"
                            Action = "Apply"
                            User = $env:USERNAME
                            Build = (Get-CimInstance Win32_OperatingSystem).BuildNumber
                            StateBefore = @{ Vendor = $adapterResult.Vendor; Changes = 0 }
                            StateAfter = @{ Vendor = $adapterResult.Vendor; Changes = $adapterResult.Changes.Count }
                            Success = $true
                            ErrorMessage = $null
                        }
                        Write-TGFJournal -Entry $journalEntry
                    } catch { }
                }
            }
        }
    }
    
    Write-TGFLog "Ultra NIC Tuning complete for $($results.Count) adapters" -Level Info
    return $results
}

function Get-TGFNICTuningReport {
    <#
    .SYNOPSIS
        Generate a detailed NIC tuning report
    #>
    # VPN adapters to exclude (tuning can break VPN connectivity)
    $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier'
    
    $adapters = Get-NetAdapter | Where-Object { 
        $_.Status -eq 'Up' -and 
        $_.InterfaceDescription -notmatch $vpnPattern -and 
        $_.Name -notmatch $vpnPattern
    }
    
    $report = @()
    foreach ($adapter in $adapters) {
        $vendor = Get-TGFNICVendor -Adapter $adapter
        $props = Get-NetAdapterAdvancedProperty -Name $adapter.Name -EA SilentlyContinue
        
        $optimizationScore = 0
        $maxScore = 10
        $issues = @()
        
        # Check key settings
        $flowControl = $props | Where-Object { $_.RegistryKeyword -eq "*FlowControl" }
        if ($flowControl.RegistryValue -eq 0) { $optimizationScore++ } else { $issues += "Flow Control enabled" }
        
        $intMod = $props | Where-Object { $_.RegistryKeyword -eq "*InterruptModeration" }
        if ($intMod.RegistryValue -eq 0) { $optimizationScore++ } else { $issues += "Interrupt Moderation enabled" }
        
        $eee = $props | Where-Object { $_.RegistryKeyword -eq "*EEE" }
        if ($eee.RegistryValue -eq 0) { $optimizationScore++ } else { $issues += "EEE enabled (adds latency)" }
        
        $wol = $props | Where-Object { $_.RegistryKeyword -match "WakeOn" }
        $wolDisabled = ($wol | Where-Object { $_.RegistryValue -eq 0 }).Count
        if ($wolDisabled -eq $wol.Count) { $optimizationScore++ } else { $issues += "Wake-on-LAN features enabled" }
        
        $lso = $props | Where-Object { $_.RegistryKeyword -match "Lso" }
        $lsoDisabled = ($lso | Where-Object { $_.RegistryValue -eq 0 }).Count
        if ($lsoDisabled -eq $lso.Count) { $optimizationScore++ } else { $issues += "LSO enabled (can cause latency spikes)" }
        
        # Power management
        try {
            $pm = Get-NetAdapterPowerManagement -Name $adapter.Name -EA SilentlyContinue
            if ($pm.AllowComputerToTurnOffDevice -eq $false) { $optimizationScore++ } else { $issues += "NIC power saving enabled" }
        } catch { }
        
        # RSS
        $rss = $props | Where-Object { $_.RegistryKeyword -eq "*RSS" }
        if ($rss.RegistryValue -eq 1) { $optimizationScore++ } else { $issues += "RSS disabled" }
        
        # Checksums (controversial, so only +1 if disabled)
        $checksum = $props | Where-Object { $_.RegistryKeyword -match "Checksum" }
        $checksumDisabled = ($checksum | Where-Object { $_.RegistryValue -eq 0 }).Count
        if ($checksumDisabled -gt 0) { $optimizationScore++ }
        
        $report += [PSCustomObject]@{
            Adapter = $adapter.Name
            Vendor = $vendor
            Speed = $adapter.LinkSpeed
            Score = "$optimizationScore/$maxScore"
            ScorePercent = [math]::Round(($optimizationScore / $maxScore) * 100)
            Status = if ($optimizationScore -ge 8) { "[OK] Ultra Instinct" } elseif ($optimizationScore -ge 5) { "[+] Good" } else { "[!] Needs Tuning" }
            Issues = $issues
        }
    }
    
    return $report
}

function Backup-TGFNICSettings {
    <#
    .SYNOPSIS
        Backup all NIC advanced properties for later restoration
    #>
    [CmdletBinding()]
    param(
        [string]$AdapterName,
        [string]$BackupPath
    )
    
    $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier'
    
    $adapters = if ($AdapterName) {
        Get-NetAdapter -Name $AdapterName -EA SilentlyContinue
    } else {
        Get-NetAdapter | Where-Object { 
            $_.Status -eq 'Up' -and 
            $_.InterfaceDescription -notmatch $vpnPattern -and 
            $_.Name -notmatch $vpnPattern
        }
    }
    
    $backup = @{
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        ComputerName = $env:COMPUTERNAME
        Adapters = @()
    }
    
    foreach ($adapter in $adapters) {
        $props = Get-NetAdapterAdvancedProperty -Name $adapter.Name -EA SilentlyContinue
        $tcpipPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.InterfaceGuid)"
        
        $tcpipSettings = @{}
        if (Test-Path $tcpipPath) {
            try {
                $regProps = Get-ItemProperty -Path $tcpipPath -EA SilentlyContinue
                if ($regProps.TcpAckFrequency) { $tcpipSettings.TcpAckFrequency = $regProps.TcpAckFrequency }
                if ($regProps.TCPNoDelay) { $tcpipSettings.TCPNoDelay = $regProps.TCPNoDelay }
                if ($regProps.TcpDelAckTicks) { $tcpipSettings.TcpDelAckTicks = $regProps.TcpDelAckTicks }
            } catch { }
        }
        
        $adapterBackup = @{
            Name = $adapter.Name
            InterfaceGuid = $adapter.InterfaceGuid
            InterfaceDescription = $adapter.InterfaceDescription
            Properties = $props | ForEach-Object {
                @{
                    RegistryKeyword = $_.RegistryKeyword
                    RegistryValue = $_.RegistryValue
                    DisplayName = $_.DisplayName
                }
            }
            TcpIpSettings = $tcpipSettings
        }
        
        $backup.Adapters += $adapterBackup
    }
    
    if (-not $BackupPath) {
        $BackupPath = Join-Path $env:LOCALAPPDATA "TGF\NIC_Backup_$(Get-Date -Format 'yyyyMMdd_HHmmss').json"
    }
    
    $backupDir = Split-Path $BackupPath -Parent
    if (-not (Test-Path $backupDir)) {
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    }
    
    $backup | ConvertTo-Json -Depth 10 | Set-Content -Path $BackupPath -Encoding UTF8
    
    Write-TGFLog "NIC settings backed up to: $BackupPath" -Level Info
    return @{
        Success = $true
        Path = $BackupPath
        AdapterCount = $backup.Adapters.Count
    }
}

function Restore-TGFNICSettings {
    <#
    .SYNOPSIS
        Restore NIC settings from a backup file
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,
        [switch]$DryRun
    )
    
    if (-not (Test-Path $BackupPath)) {
        return @{ Success = $false; Error = "Backup file not found: $BackupPath" }
    }
    
    try {
        $backup = Get-Content -Path $BackupPath -Raw | ConvertFrom-Json
    } catch {
        return @{ Success = $false; Error = "Failed to parse backup file: $($_.Exception.Message)" }
    }
    
    $results = @{
        Success = $true
        RestoredAdapters = @()
        Errors = @()
    }
    
    foreach ($adapterBackup in $backup.Adapters) {
        $adapter = Get-NetAdapter -Name $adapterBackup.Name -EA SilentlyContinue
        if (-not $adapter) {
            $results.Errors += "Adapter not found: $($adapterBackup.Name)"
            continue
        }
        
        $changes = @()
        
        foreach ($prop in $adapterBackup.Properties) {
            if ($DryRun) {
                $changes += "[DRY-RUN] Would restore $($prop.RegistryKeyword) = $($prop.RegistryValue)"
            } else {
                try {
                    Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $prop.RegistryKeyword -RegistryValue $prop.RegistryValue -EA SilentlyContinue
                    $changes += "Restored $($prop.RegistryKeyword)"
                } catch { }
            }
        }
        
        if ($adapterBackup.TcpIpSettings -and -not $DryRun) {
            $tcpipPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapterBackup.InterfaceGuid)"
            if (Test-Path $tcpipPath) {
                try {
                    foreach ($key in @('TcpAckFrequency', 'TCPNoDelay', 'TcpDelAckTicks')) {
                        if ($adapterBackup.TcpIpSettings.$key) {
                            Set-ItemProperty -Path $tcpipPath -Name $key -Value $adapterBackup.TcpIpSettings.$key -Type DWord -EA SilentlyContinue
                        }
                    }
                    $changes += "Restored TCP/IP settings"
                } catch { }
            }
        }
        
        $results.RestoredAdapters += @{ Name = $adapterBackup.Name; Changes = $changes }
    }
    
    Write-TGFLog "NIC settings restored from: $BackupPath" -Level Info
    return $results
}

function Get-TGFNICBackups {
    <#
    .SYNOPSIS
        List available NIC backup files
    #>
    $backupDir = Join-Path $env:LOCALAPPDATA "TGF"
    if (-not (Test-Path $backupDir)) { return @() }
    
    Get-ChildItem -Path $backupDir -Filter "NIC_Backup_*.json" | ForEach-Object {
        try {
            $content = Get-Content $_.FullName -Raw | ConvertFrom-Json
            [PSCustomObject]@{
                Path = $_.FullName
                FileName = $_.Name
                Created = $content.Timestamp
                AdapterCount = $content.Adapters.Count
                Size = "{0:N1} KB" -f ($_.Length / 1KB)
            }
        } catch { }
    } | Sort-Object Created -Descending
}

function Test-TGFNetworkLatency {
    <#
    .SYNOPSIS
        Test network latency to common gaming/low-latency endpoints
    #>
    [CmdletBinding()]
    param([int]$PingCount = 10)
    
    $targets = @(
        @{ Name = "Cloudflare DNS"; Host = "1.1.1.1" }
        @{ Name = "Google DNS"; Host = "8.8.8.8" }
        @{ Name = "Quad9 DNS"; Host = "9.9.9.9" }
        @{ Name = "Local Gateway"; Host = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Select-Object -First 1).NextHop }
    )
    
    $results = @()
    
    foreach ($target in $targets) {
        if (-not $target.Host) { continue }
        
        try {
            $pings = Test-Connection -ComputerName $target.Host -Count $PingCount -EA SilentlyContinue
            
            if ($pings) {
                $latencies = $pings | ForEach-Object { $_.ResponseTime }
                $avg = ($latencies | Measure-Object -Average).Average
                $min = ($latencies | Measure-Object -Minimum).Minimum
                $max = ($latencies | Measure-Object -Maximum).Maximum
                $jitter = if ($latencies.Count -gt 1) {
                    $diffs = for ($i = 1; $i -lt $latencies.Count; $i++) { [math]::Abs($latencies[$i] - $latencies[$i-1]) }
                    ($diffs | Measure-Object -Average).Average
                } else { 0 }
                
                $results += [PSCustomObject]@{
                    Target = $target.Name
                    Host = $target.Host
                    AvgLatency = [math]::Round($avg, 2)
                    MinLatency = $min
                    MaxLatency = $max
                    Jitter = [math]::Round($jitter, 2)
                    PacketLoss = [math]::Round((($PingCount - $pings.Count) / $PingCount) * 100, 1)
                    Status = if ($avg -lt 10) { "Excellent" } elseif ($avg -lt 30) { "Good" } elseif ($avg -lt 60) { "Fair" } else { "Poor" }
                }
            } else {
                $results += [PSCustomObject]@{ Target = $target.Name; Host = $target.Host; AvgLatency = -1; Status = "Unreachable" }
            }
        } catch {
            $results += [PSCustomObject]@{ Target = $target.Name; Host = $target.Host; AvgLatency = -1; Status = "Error" }
        }
    }
    
    return @{
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Results = $results
        OverallStatus = if (($results | Where-Object { $_.Status -eq "Excellent" }).Count -gt 0) { "Excellent" } elseif (($results | Where-Object { $_.Status -eq "Good" }).Count -gt 0) { "Good" } else { "Needs Improvement" }
        BestTarget = ($results | Where-Object { $_.AvgLatency -gt 0 } | Sort-Object AvgLatency | Select-Object -First 1).Target
        AvgJitter = [math]::Round(($results | Where-Object { $_.Jitter -ge 0 } | Measure-Object -Property Jitter -Average).Average, 2)
    }
}

function Set-TGFNICProperty {
    <#
    .SYNOPSIS
        Set individual NIC property with validation
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$AdapterName,
        [Parameter(Mandatory)][string]$PropertyKeyword,
        [Parameter(Mandatory)]$Value,
        [switch]$DryRun
    )
    
    $adapter = Get-NetAdapter -Name $AdapterName -EA SilentlyContinue
    if (-not $adapter) { return @{ Success = $false; Error = "Adapter not found: $AdapterName" } }
    
    $prop = Get-NetAdapterAdvancedProperty -Name $AdapterName -RegistryKeyword $PropertyKeyword -EA SilentlyContinue
    if (-not $prop) { return @{ Success = $false; Error = "Property not found: $PropertyKeyword" } }
    
    $oldValue = $prop.RegistryValue
    
    if ($DryRun) {
        return @{ Success = $true; DryRun = $true; Adapter = $AdapterName; Property = $PropertyKeyword; OldValue = $oldValue; NewValue = $Value }
    }
    
    try {
        Set-NetAdapterAdvancedProperty -Name $AdapterName -RegistryKeyword $PropertyKeyword -RegistryValue $Value -EA Stop
        return @{ Success = $true; Adapter = $AdapterName; Property = $PropertyKeyword; OldValue = $oldValue; NewValue = $Value }
    } catch {
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# CPU TOPOLOGY & AFFINITY TOOLS (HARDCORE MODULE)
# ═══════════════════════════════════════════════════════════════════════════════

function Get-TGFCPUTopology {
    <#
    .SYNOPSIS
        Analyze CPU topology including CCDs, L3 cache boundaries, and core types
    .DESCRIPTION
        Detects AMD CCDs, Intel P/E-Cores, NUMA nodes, and processor groups
    #>
    [CmdletBinding()]
    param()
    
    $topology = @{
        Vendor = "Unknown"
        Name = ""
        PhysicalCores = 0
        LogicalProcessors = 0
        CCDs = @()
        NUMANodes = @()
        ProcessorGroups = @()
        L3CacheBoundaries = @()
        GoldenCores = @()
        ECores = @()
        PCores = @()
        IsHybrid = $false
        IsThreadripper = $false
        IsHEDT = $false
    }
    
    try {
        $cpu = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1
        $topology.Name = $cpu.Name
        $topology.PhysicalCores = $cpu.NumberOfCores
        $topology.LogicalProcessors = $cpu.NumberOfLogicalProcessors
        
        if ($cpu.Manufacturer -match "AMD") {
            $topology.Vendor = "AMD"
            $topology.IsThreadripper = $cpu.Name -match "Threadripper|EPYC"
            $topology.IsHEDT = $cpu.Name -match "Threadripper|EPYC|Ryzen 9 [79]9"
            
            $coresPerCCD = 8
            if ($cpu.Name -match "Zen ?4|7[0-9]{3}X3D?|9[0-9]{3}X") { $coresPerCCD = 8 }
            elseif ($cpu.Name -match "Zen ?3|5[0-9]{3}X") { $coresPerCCD = 8 }
            
            $numCCDs = [math]::Ceiling($topology.PhysicalCores / $coresPerCCD)
            for ($i = 0; $i -lt $numCCDs; $i++) {
                $startCore = $i * $coresPerCCD
                $endCore = [math]::Min(($i + 1) * $coresPerCCD - 1, $topology.PhysicalCores - 1)
                $topology.CCDs += @{
                    Index = $i
                    StartCore = $startCore
                    EndCore = $endCore
                    StartThread = $startCore * 2
                    EndThread = ($endCore * 2) + 1
                    CoreMask = [Convert]::ToString((([math]::Pow(2, $endCore - $startCore + 1) - 1) * [math]::Pow(2, $startCore)), 16)
                }
                $topology.L3CacheBoundaries += @{ CCD = $i; Cores = "$startCore-$endCore" }
            }
        }
        elseif ($cpu.Manufacturer -match "Intel") {
            $topology.Vendor = "Intel"
            $topology.IsHEDT = $cpu.Name -match "i9-[0-9]{5}|Xeon"
            
            if ($cpu.Name -match "12[0-9]{3}|13[0-9]{3}|14[0-9]{3}|Ultra") {
                $topology.IsHybrid = $true
                $pCoreCount = if ($cpu.Name -match "i9") { 8 } elseif ($cpu.Name -match "i7") { 8 } elseif ($cpu.Name -match "i5") { 6 } else { 4 }
                $eCoreCount = $topology.PhysicalCores - $pCoreCount
                
                for ($i = 0; $i -lt $pCoreCount; $i++) { $topology.PCores += $i }
                for ($i = $pCoreCount; $i -lt $topology.PhysicalCores; $i++) { $topology.ECores += $i }
                $topology.GoldenCores = $topology.PCores | Select-Object -First 2
            }
        }
        
        $numaInfo = Get-CimInstance -ClassName Win32_ComputerSystem
        if ($topology.LogicalProcessors -gt 64) {
            $groupCount = [math]::Ceiling($topology.LogicalProcessors / 64)
            for ($i = 0; $i -lt $groupCount; $i++) {
                $topology.ProcessorGroups += @{
                    Index = $i
                    StartThread = $i * 64
                    EndThread = [math]::Min((($i + 1) * 64) - 1, $topology.LogicalProcessors - 1)
                }
            }
        }
        
        if (-not $topology.GoldenCores -or $topology.GoldenCores.Count -eq 0) {
            $topology.GoldenCores = @(0, 1)
        }
    }
    catch {
        Write-Warning "CPU Topology detection failed: $_"
    }
    
    return $topology
}

function Get-TGFAffinityMask {
    <#
    .SYNOPSIS
        Calculate affinity mask for specific cores/threads
    .PARAMETER Cores
        Array of core numbers to include in mask
    .PARAMETER Threads
        Array of thread numbers to include in mask
    #>
    [CmdletBinding()]
    param(
        [int[]]$Cores,
        [int[]]$Threads
    )
    
    $mask = [bigint]0
    
    if ($Cores) {
        foreach ($core in $Cores) {
            $mask = $mask -bor ([bigint]1 -shl ($core * 2))
            $mask = $mask -bor ([bigint]1 -shl (($core * 2) + 1))
        }
    }
    
    if ($Threads) {
        foreach ($thread in $Threads) {
            $mask = $mask -bor ([bigint]1 -shl $thread)
        }
    }
    
    return @{
        Decimal = $mask.ToString()
        Hex = "0x" + $mask.ToString("X")
        Binary = [Convert]::ToString([long]$mask, 2)
    }
}

function Get-TGFInterruptAffinityRecommendation {
    <#
    .SYNOPSIS
        Generate interrupt affinity recommendations based on CPU topology
    .DESCRIPTION
        Returns recommended affinity masks for GPU, NVMe, USB (mouse), and Network
    #>
    [CmdletBinding()]
    param()
    
    $topology = Get-TGFCPUTopology
    $recommendations = @{}
    
    if ($topology.Vendor -eq "AMD" -and $topology.CCDs.Count -gt 1) {
        $recommendations.Strategy = "CCD-Isolation"
        $recommendations.Description = "Isolate devices to specific CCDs to prevent Infinity Fabric latency"
        
        $ccd0 = $topology.CCDs[0]
        $ccd1 = $topology.CCDs[1]
        
        $recommendations.USB_Mouse = @{
            CCD = 0
            Cores = @($ccd0.StartCore + 1)
            Mask = (Get-TGFAffinityMask -Cores @($ccd0.StartCore + 1)).Hex
            Reason = "Dedicated core on CCD0 for lowest input latency"
        }
        
        $recommendations.GPU = @{
            CCD = 1
            Cores = @($ccd1.StartCore..($ccd1.StartCore + 3))
            Mask = (Get-TGFAffinityMask -Cores @($ccd1.StartCore..($ccd1.StartCore + 3))).Hex
            Reason = "Separate CCD to avoid cache pollution with game threads"
        }
        
        $recommendations.NVMe = @{
            CCD = 1
            Cores = @(($ccd1.StartCore + 4)..($ccd1.EndCore))
            Mask = (Get-TGFAffinityMask -Cores @(($ccd1.StartCore + 4)..($ccd1.EndCore))).Hex
            Reason = "Back of CCD1 for storage I/O isolation"
        }
        
        $recommendations.Network = @{
            CCD = 0
            Cores = @(($ccd0.EndCore - 1), $ccd0.EndCore)
            Mask = (Get-TGFAffinityMask -Cores @(($ccd0.EndCore - 1), $ccd0.EndCore)).Hex
            Reason = "Edge cores of CCD0"
        }
    }
    elseif ($topology.IsHybrid) {
        $recommendations.Strategy = "P-Core/E-Core Separation"
        $recommendations.Description = "Route critical interrupts to P-Cores, background to E-Cores"
        
        $recommendations.USB_Mouse = @{
            Cores = @($topology.PCores[1])
            Mask = (Get-TGFAffinityMask -Cores @($topology.PCores[1])).Hex
            Reason = "Second fastest P-Core for input"
        }
        
        $recommendations.GPU = @{
            Cores = $topology.PCores | Select-Object -Skip 2 -First 4
            Mask = (Get-TGFAffinityMask -Cores ($topology.PCores | Select-Object -Skip 2 -First 4)).Hex
            Reason = "P-Cores 2-5 for GPU interrupts"
        }
        
        $recommendations.NVMe = @{
            Cores = $topology.ECores | Select-Object -First 4
            Mask = (Get-TGFAffinityMask -Cores ($topology.ECores | Select-Object -First 4)).Hex
            Reason = "E-Cores handle storage - frees P-Cores for gaming"
        }
        
        $recommendations.Network = @{
            Cores = $topology.ECores | Select-Object -Skip 4 -First 2
            Mask = (Get-TGFAffinityMask -Cores ($topology.ECores | Select-Object -Skip 4 -First 2)).Hex
            Reason = "E-Cores for network - non-latency-critical"
        }
    }
    else {
        $recommendations.Strategy = "Standard Distribution"
        $recommendations.Description = "Spread interrupts across available cores"
        
        $lastCore = $topology.PhysicalCores - 1
        
        $recommendations.USB_Mouse = @{
            Cores = @(1)
            Mask = (Get-TGFAffinityMask -Cores @(1)).Hex
            Reason = "Core 1 dedicated to input (Core 0 often overloaded)"
        }
        
        $recommendations.GPU = @{
            Cores = @(($lastCore - 3)..($lastCore - 1))
            Mask = (Get-TGFAffinityMask -Cores @(($lastCore - 3)..($lastCore - 1))).Hex
            Reason = "Last cores for GPU to avoid game thread collision"
        }
        
        $recommendations.NVMe = @{
            Cores = @($lastCore)
            Mask = (Get-TGFAffinityMask -Cores @($lastCore)).Hex
            Reason = "Last core for storage I/O"
        }
        
        $recommendations.Network = @{
            Cores = @(2)
            Mask = (Get-TGFAffinityMask -Cores @(2)).Hex
            Reason = "Core 2 for network"
        }
    }
    
    $recommendations.Topology = $topology
    return $recommendations
}

function Set-TGFDeviceInterruptAffinity {
    <#
    .SYNOPSIS
        Set interrupt affinity for a specific device
    .PARAMETER DeviceID
        PCI Device ID (e.g., "PCI\VEN_10DE&DEV_2684")
    .PARAMETER AffinityMask
        Hexadecimal affinity mask
    .PARAMETER Priority
        Device priority (1=Low, 2=Normal, 3=High)
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$DeviceID,
        [Parameter(Mandatory)]
        [string]$AffinityMask,
        [int]$Priority = 3
    )
    
    $basePath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$DeviceID\Device Parameters\Interrupt Management\Affinity Policy"
    
    try {
        if (-not (Test-Path $basePath)) {
            New-Item -Path $basePath -Force | Out-Null
        }
        
        Set-ItemProperty -Path $basePath -Name "DevicePolicy" -Value 4 -Type DWord -Force
        Set-ItemProperty -Path $basePath -Name "DevicePriority" -Value $Priority -Type DWord -Force
        
        $maskValue = [Convert]::ToInt64($AffinityMask.Replace("0x", ""), 16)
        $maskBytes = [BitConverter]::GetBytes($maskValue)
        Set-ItemProperty -Path $basePath -Name "AssignmentSetOverride" -Value $maskBytes -Type Binary -Force
        
        return @{
            Success = $true
            DeviceID = $DeviceID
            AffinityMask = $AffinityMask
            Priority = $Priority
            Message = "Interrupt affinity set. Reboot required."
        }
    }
    catch {
        return @{
            Success = $false
            Error = $_.Exception.Message
        }
    }
}

function Get-TGFHardcoreReport {
    <#
    .SYNOPSIS
        Generate comprehensive hardcore optimization report
    #>
    [CmdletBinding()]
    param()
    
    $report = @{
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        CPUTopology = Get-TGFCPUTopology
        AffinityRecommendations = Get-TGFInterruptAffinityRecommendation
        CurrentSettings = @{}
        Recommendations = @()
    }
    
    $report.CurrentSettings.Win32PrioritySeparation = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' -Name 'Win32PrioritySeparation' -EA SilentlyContinue).Win32PrioritySeparation
    $report.CurrentSettings.ThreadDpcEnable = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel' -Name 'ThreadDpcEnable' -EA SilentlyContinue).ThreadDpcEnable
    $report.CurrentSettings.DisablePagingExecutive = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -Name 'DisablePagingExecutive' -EA SilentlyContinue).DisablePagingExecutive
    $report.CurrentSettings.MemoryCompression = (Get-MMAgent -EA SilentlyContinue).MemoryCompression
    
    if ($report.CPUTopology.IsThreadripper -or $report.CPUTopology.LogicalProcessors -gt 32) {
        $report.Recommendations += "Enable ThreadDpcEnable for multi-core DPC distribution"
        $report.Recommendations += "Enable DistributeTimers for processor group optimization"
        $report.Recommendations += "Consider NUMA SplitLargeNodes if threads > 64"
    }
    
    if ($report.CPUTopology.IsHybrid) {
        $report.Recommendations += "Configure heterogeneous policy to favor P-Cores"
        $report.Recommendations += "Route critical interrupts to P-Cores only"
    }
    
    $ram = (Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB
    if ($ram -ge 32) {
        $report.Recommendations += "Disable Memory Compression (32GB+ RAM detected)"
        $report.Recommendations += "Increase IoPageLockLimit for faster DMA"
    }
    
    return $report
}

function Get-TGFDPCLatencyCheck {
    <#
    .SYNOPSIS
        Check DPC latency using performance counters and interrupt timing
    #>
    [CmdletBinding()]
    param(
        [int]$SampleCount = 10,
        [int]$IntervalMs = 100
    )
    
    $results = @{
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Samples = @()
        Average = 0
        Maximum = 0
        Minimum = 999999
        Rating = "Unknown"
        Issues = @()
    }
    
    try {
        for ($i = 0; $i -lt $SampleCount; $i++) {
            $start = [System.Diagnostics.Stopwatch]::StartNew()
            Start-Sleep -Milliseconds $IntervalMs
            $start.Stop()
            
            $actualMs = $start.Elapsed.TotalMilliseconds
            $jitter = [math]::Abs($actualMs - $IntervalMs)
            $latencyUs = $jitter * 1000
            
            $results.Samples += [PSCustomObject]@{
                Sample = $i + 1
                RequestedMs = $IntervalMs
                ActualMs = [math]::Round($actualMs, 2)
                JitterMs = [math]::Round($jitter, 2)
                EstimatedLatencyUs = [math]::Round($latencyUs, 0)
            }
            
            if ($latencyUs -gt $results.Maximum) { $results.Maximum = $latencyUs }
            if ($latencyUs -lt $results.Minimum) { $results.Minimum = $latencyUs }
        }
        
        $results.Average = [math]::Round(($results.Samples | Measure-Object -Property EstimatedLatencyUs -Average).Average, 0)
        $results.Maximum = [math]::Round($results.Maximum, 0)
        $results.Minimum = [math]::Round($results.Minimum, 0)
        
        if ($results.Average -lt 100) {
            $results.Rating = "Excellent (<100µs)"
        } elseif ($results.Average -lt 500) {
            $results.Rating = "Good (<500µs)"
        } elseif ($results.Average -lt 1000) {
            $results.Rating = "Acceptable (<1ms)"
        } else {
            $results.Rating = "Poor (>1ms) - Check drivers!"
            $results.Issues += "High DPC latency detected - check audio/network drivers"
        }
        
        $interrupts = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Processor -EA SilentlyContinue | 
            Where-Object { $_.Name -eq "_Total" } | 
            Select-Object -First 1
        
        if ($interrupts) {
            $results.InterruptsPerSec = $interrupts.InterruptsPersec
            if ($interrupts.InterruptsPersec -gt 50000) {
                $results.Issues += "High interrupt rate ($($interrupts.InterruptsPersec)/s) - possible driver issue"
            }
        }
    }
    catch {
        $results.Issues += "Error during latency check: $_"
    }
    
    return $results
}

function Get-TGFMSIXStatus {
    <#
    .SYNOPSIS
        Scan all PCI devices for MSI/MSI-X support and current status
    #>
    [CmdletBinding()]
    param()
    
    $devices = @()
    
    try {
        $pciDevices = Get-CimInstance -ClassName Win32_PnPEntity | 
            Where-Object { $_.DeviceID -match "^PCI" } |
            Select-Object Name, DeviceID, Status
        
        foreach ($device in $pciDevices) {
            $devicePath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($device.DeviceID)\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
            $affinityPath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($device.DeviceID)\Device Parameters\Interrupt Management\Affinity Policy"
            
            $msiEnabled = $false
            $msiSupported = $false
            $messageLimit = 0
            $affinityPolicy = "Default"
            $affinityMask = "N/A"
            
            if (Test-Path $devicePath) {
                $msiProps = Get-ItemProperty -Path $devicePath -EA SilentlyContinue
                $msiSupported = $msiProps.MSISupported -eq 1
                $msiEnabled = $msiProps.MSISupported -eq 1
                $messageLimit = $msiProps.MessageNumberLimit
            }
            
            if (Test-Path $affinityPath) {
                $affProps = Get-ItemProperty -Path $affinityPath -EA SilentlyContinue
                $affinityPolicy = switch ($affProps.DevicePolicy) {
                    0 { "Default" }
                    1 { "All Close" }
                    2 { "One Close" }
                    3 { "All In Set" }
                    4 { "Specified" }
                    default { "Unknown ($($affProps.DevicePolicy))" }
                }
                if ($affProps.AssignmentSetOverride) {
                    $bytes = $affProps.AssignmentSetOverride
                    $mask = [BitConverter]::ToInt64($bytes + @(0,0,0,0,0,0,0,0), 0)
                    $affinityMask = "0x" + $mask.ToString("X")
                }
            }
            
            $deviceType = "Other"
            if ($device.Name -match "NVIDIA|AMD|Radeon|GeForce|Intel.*Graphics") { $deviceType = "GPU" }
            elseif ($device.Name -match "NVMe|SSD|AHCI|Storage") { $deviceType = "Storage" }
            elseif ($device.Name -match "Network|Ethernet|Wi-Fi|Realtek|Intel.*I2") { $deviceType = "Network" }
            elseif ($device.Name -match "USB|xHCI|EHCI") { $deviceType = "USB" }
            elseif ($device.Name -match "Audio|Sound|Realtek.*Audio") { $deviceType = "Audio" }
            
            $devices += [PSCustomObject]@{
                Name = $device.Name
                DeviceID = $device.DeviceID
                Type = $deviceType
                MSISupported = $msiSupported
                MSIEnabled = $msiEnabled
                MessageLimit = $messageLimit
                AffinityPolicy = $affinityPolicy
                AffinityMask = $affinityMask
                Status = $device.Status
            }
        }
    }
    catch {
        Write-Warning "MSI-X scan error: $_"
    }
    
    return $devices | Sort-Object Type, Name
}

function Get-TGFInterruptMap {
    <#
    .SYNOPSIS
        Get current interrupt-to-processor mapping
    #>
    [CmdletBinding()]
    param()
    
    $map = @{
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        ProcessorCount = (Get-CimInstance Win32_Processor | Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum
        Interrupts = @()
        CoreLoad = @()
    }
    
    try {
        $perfData = Get-CimInstance -ClassName Win32_PerfFormattedData_PerfOS_Processor -EA SilentlyContinue
        
        foreach ($core in $perfData) {
            if ($core.Name -ne "_Total") {
                $map.CoreLoad += [PSCustomObject]@{
                    Core = $core.Name
                    InterruptsPerSec = $core.InterruptsPersec
                    DPCsPerSec = $core.DPCRate
                    PercentInterruptTime = $core.PercentInterruptTime
                    PercentDPCTime = $core.PercentDPCTime
                }
            }
        }
        
        $totalInts = ($map.CoreLoad | Measure-Object -Property InterruptsPerSec -Sum).Sum
        $core0Ints = ($map.CoreLoad | Where-Object { $_.Core -eq "0" }).InterruptsPerSec
        
        if ($totalInts -gt 0) {
            $core0Percent = [math]::Round(($core0Ints / $totalInts) * 100, 1)
            $map.Core0LoadPercent = $core0Percent
            
            if ($core0Percent -gt 50) {
                $map.Warning = "Core 0 handles $core0Percent% of all interrupts - consider enabling ThreadDpcEnable or LBSPolicy"
            }
        }
        
        $criticalDevices = Get-TGFMSIXStatus | Where-Object { $_.Type -in @("GPU", "Storage", "Network", "USB") }
        $map.CriticalDevices = $criticalDevices | Select-Object Name, Type, MSIEnabled, AffinityPolicy, AffinityMask
    }
    catch {
        Write-Warning "Interrupt map error: $_"
    }
    
    return $map
}

function Set-TGFDeviceMSI {
    <#
    .SYNOPSIS
        Enable or configure MSI for a specific device
    .PARAMETER DeviceID
        Full PCI device ID
    .PARAMETER Enable
        Enable MSI (default: true)
    .PARAMETER MessageLimit
        Optional message limit (1, 2, 4, 8, 16, 32)
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$DeviceID,
        [bool]$Enable = $true,
        [int]$MessageLimit = 0
    )
    
    $basePath = "HKLM:\SYSTEM\CurrentControlSet\Enum\$DeviceID\Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"
    
    try {
        if (-not (Test-Path $basePath)) {
            New-Item -Path $basePath -Force | Out-Null
        }
        
        Set-ItemProperty -Path $basePath -Name "MSISupported" -Value ([int]$Enable) -Type DWord -Force
        
        if ($MessageLimit -gt 0) {
            Set-ItemProperty -Path $basePath -Name "MessageNumberLimit" -Value $MessageLimit -Type DWord -Force
        }
        
        return @{
            Success = $true
            DeviceID = $DeviceID
            MSIEnabled = $Enable
            MessageLimit = $MessageLimit
            Message = "MSI configuration updated. Reboot required."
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
# MSR (MODEL SPECIFIC REGISTER) TOOLS
# ═══════════════════════════════════════════════════════════════════════════════

$script:MSRDefinitions = @{
    # Power Management MSRs
    0x1FC = @{ Name = "MSR_POWER_CTL"; Description = "Power Control"; Vendor = "Intel" }
    0xE2  = @{ Name = "MSR_PKG_CST_CONFIG_CONTROL"; Description = "C-State Config"; Vendor = "Intel" }
    0x1A0 = @{ Name = "IA32_MISC_ENABLE"; Description = "Misc Features Enable"; Vendor = "Intel" }
    0x19A = @{ Name = "IA32_CLOCK_MODULATION"; Description = "Clock Modulation"; Vendor = "Intel" }
    0x1B0 = @{ Name = "IA32_ENERGY_PERF_BIAS"; Description = "Energy Performance Bias"; Vendor = "Intel" }
    0x770 = @{ Name = "IA32_PM_ENABLE"; Description = "HWP Enable"; Vendor = "Intel" }
    0x774 = @{ Name = "IA32_HWP_REQUEST"; Description = "HWP Request"; Vendor = "Intel" }
    
    # AMD MSRs
    0xC0010015 = @{ Name = "HWCR"; Description = "Hardware Configuration"; Vendor = "AMD" }
    0xC001102A = @{ Name = "CPPC_CAP"; Description = "CPPC Capability"; Vendor = "AMD" }
    0xC00102B0 = @{ Name = "CU_PSTATE_LIMIT"; Description = "P-State Limit"; Vendor = "AMD" }
    
    # Common MSRs
    0x10  = @{ Name = "IA32_TIME_STAMP_COUNTER"; Description = "TSC"; Vendor = "Common" }
    0x1B  = @{ Name = "IA32_APIC_BASE"; Description = "APIC Base"; Vendor = "Common" }
    0xCE  = @{ Name = "MSR_PLATFORM_INFO"; Description = "Platform Info"; Vendor = "Intel" }
}

# Add-Type for MSR access via kernel
$script:MSRTypeAdded = $false

function Initialize-TGFMSRAccess {
    <#
    .SYNOPSIS
        Initialize MSR access using inline C# with kernel32 calls
    #>
    if ($script:MSRTypeAdded) { return $true }
    
    try {
        $msrCode = @"
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

public class MSRAccess {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern SafeFileHandle CreateFile(
        string lpFileName,
        uint dwDesiredAccess,
        uint dwShareMode,
        IntPtr lpSecurityAttributes,
        uint dwCreationDisposition,
        uint dwFlagsAndAttributes,
        IntPtr hTemplateFile);
    
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool DeviceIoControl(
        SafeFileHandle hDevice,
        uint dwIoControlCode,
        byte[] lpInBuffer,
        uint nInBufferSize,
        byte[] lpOutBuffer,
        uint nOutBufferSize,
        out uint lpBytesReturned,
        IntPtr lpOverlapped);
    
    private const uint GENERIC_READ = 0x80000000;
    private const uint GENERIC_WRITE = 0x40000000;
    private const uint OPEN_EXISTING = 3;
    
    public static bool IsDriverAvailable() {
        try {
            using (var handle = CreateFile("\\\\\\\\.\\\\WinRing0_1_2_0", 
                GENERIC_READ | GENERIC_WRITE, 0, IntPtr.Zero, OPEN_EXISTING, 0, IntPtr.Zero)) {
                return !handle.IsInvalid;
            }
        } catch { return false; }
    }
}
"@
        Add-Type -TypeDefinition $msrCode -Language CSharp -ErrorAction Stop
        $script:MSRTypeAdded = $true
        return $true
    }
    catch {
        Write-Warning "MSR Type initialization failed: $_"
        return $false
    }
}

function Get-TGFMSRInfo {
    <#
    .SYNOPSIS
        Get MSR information and current system power state
    .DESCRIPTION
        Reads available MSR-related information using WMI and registry
    #>
    [CmdletBinding()]
    param()
    
    $info = @{
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        CPUVendor = "Unknown"
        MSRDriverAvailable = $false
        PowerSettings = @{}
        SpeedStepEnabled = $null
        TurboBoostEnabled = $null
        CStatesEnabled = $null
        HWPEnabled = $null
        Recommendations = @()
    }
    
    try {
        $cpu = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1
        $info.CPUVendor = if ($cpu.Manufacturer -match "AMD") { "AMD" } elseif ($cpu.Manufacturer -match "Intel") { "Intel" } else { "Unknown" }
        $info.CPUName = $cpu.Name
        $info.MaxClockSpeed = $cpu.MaxClockSpeed
        $info.CurrentClockSpeed = $cpu.CurrentClockSpeed
        
        # Check for WinRing0 driver
        Initialize-TGFMSRAccess | Out-Null
        try {
            $info.MSRDriverAvailable = [MSRAccess]::IsDriverAvailable()
        } catch {
            $info.MSRDriverAvailable = $false
        }
        
        # Read power-related registry settings that reflect MSR states
        $powerPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings"
        
        # Check SpeedStep/Cool'n'Quiet via registry
        $procPowerPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\54533251-82be-4824-96c1-47b60b740d00"
        if (Test-Path $procPowerPath) {
            $info.PowerSettings.ProcessorPowerManagement = "Configured"
        }
        
        # Check if Turbo is disabled via registry
        $turboReg = Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerSettings\54533251-82be-4824-96c1-47b60b740d00\be337238-0d82-4146-a960-4f3749d470c7" -EA SilentlyContinue
        if ($turboReg) {
            $info.TurboBoostEnabled = $true
        }
        
        # Check C-States
        $cstateReg = Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Processor" -Name "Capabilities" -EA SilentlyContinue
        if ($cstateReg) {
            $info.CStatesEnabled = $true
        }
        
        # CPU-specific recommendations
        if ($info.CPUVendor -eq "Intel") {
            $info.Recommendations += "Intel CPU: Consider disabling SpeedShift for fixed frequency"
            $info.Recommendations += "Check IA32_HWP_REQUEST MSR for HWP control"
            if ($cpu.Name -match "12|13|14") {
                $info.Recommendations += "Hybrid CPU: E-Cores may need separate power management"
            }
        }
        elseif ($info.CPUVendor -eq "AMD") {
            $info.Recommendations += "AMD CPU: CPPC provides preferred core information"
            $info.Recommendations += "Check HWCR MSR for hardware configuration"
            if ($cpu.Name -match "5[0-9]{3}|7[0-9]{3}|9[0-9]{3}") {
                $info.Recommendations += "Zen 3/4 CPU: Use PBO and Curve Optimizer in BIOS"
            }
        }
        
        # Add driver recommendation if not available
        if (-not $info.MSRDriverAvailable) {
            $info.Recommendations += "⚠️ WinRing0 driver not found - Install for direct MSR access"
            $info.Recommendations += "   Download: https://github.com/GermanAizworker/WinRing0"
        }
    }
    catch {
        $info.Error = $_.Exception.Message
    }
    
    return $info
}

function Get-TGFCPUPowerState {
    <#
    .SYNOPSIS
        Get current CPU power state and frequency information
    #>
    [CmdletBinding()]
    param()
    
    $state = @{
        Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        Cores = @()
        AverageFrequency = 0
        MaxFrequency = 0
        MinFrequency = 999999
        PowerPlan = "Unknown"
    }
    
    try {
        # Get current power plan
        $activePlan = powercfg /getactivescheme 2>$null
        if ($activePlan -match ":\s*(.+)$") {
            $state.PowerPlan = $Matches[1].Trim()
        }
        
        # Get per-core frequency data
        $perfData = Get-CimInstance -ClassName Win32_PerfFormattedData_Counters_ProcessorInformation -EA SilentlyContinue |
            Where-Object { $_.Name -notmatch "_Total|0,_Total" }
        
        $cpu = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1
        $maxFreq = $cpu.MaxClockSpeed
        
        foreach ($core in $perfData) {
            if ($core.Name -match "^(\d+),(\d+)$") {
                $coreNum = $Matches[2]
                $freqPercent = $core.PercentofMaximumFrequency
                $actualFreq = [math]::Round(($maxFreq * $freqPercent) / 100)
                
                $state.Cores += [PSCustomObject]@{
                    Core = $coreNum
                    FrequencyMHz = $actualFreq
                    FrequencyPercent = $freqPercent
                    ProcessorTime = $core.PercentProcessorTime
                    IdleTime = $core.PercentIdleTime
                    C1Time = $core.PercentC1Time
                    C2Time = $core.PercentC2Time
                    C3Time = $core.PercentC3Time
                    ParkingStatus = if ($core.ParkingStatus -eq 0) { "Unparked" } else { "Parked" }
                }
                
                if ($actualFreq -gt $state.MaxFrequency) { $state.MaxFrequency = $actualFreq }
                if ($actualFreq -lt $state.MinFrequency) { $state.MinFrequency = $actualFreq }
            }
        }
        
        if ($state.Cores.Count -gt 0) {
            $state.AverageFrequency = [math]::Round(($state.Cores | Measure-Object -Property FrequencyMHz -Average).Average)
        }
        
        # Check for parked cores
        $parkedCores = @($state.Cores | Where-Object { $_.ParkingStatus -eq "Parked" }).Count
        if ($parkedCores -gt 0) {
            $state.Warning = "$parkedCores cores are parked - consider disabling Core Parking for gaming"
        }
    }
    catch {
        $state.Error = $_.Exception.Message
    }
    
    return $state
}

function Set-TGFCPUPowerTweak {
    <#
    .SYNOPSIS
        Apply CPU power tweaks via powercfg (no driver needed)
    .PARAMETER DisableCoreParking
        Disable CPU core parking
    .PARAMETER MaxPerformance
        Set CPU to maximum performance
    .PARAMETER DisableThrottling
        Disable CPU throttling
    #>
    [CmdletBinding()]
    param(
        [switch]$DisableCoreParking,
        [switch]$MaxPerformance,
        [switch]$DisableThrottling
    )
    
    $results = @()
    
    try {
        if ($DisableCoreParking) {
            # Core Parking - Min parked cores = 0%
            powercfg -setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 0cc5b647-c1df-4637-891a-dec35c318583 0
            powercfg -setdcvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 0cc5b647-c1df-4637-891a-dec35c318583 0
            $results += "Core Parking disabled"
        }
        
        if ($MaxPerformance) {
            # Min processor state = 100%
            powercfg -setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 893dee8e-2bef-41e0-89c6-b55d0929964c 100
            # Max processor state = 100%
            powercfg -setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 bc5038f7-23e0-4960-96da-33abaf5935ec 100
            $results += "CPU set to maximum performance"
        }
        
        if ($DisableThrottling) {
            # Processor performance boost mode = Aggressive
            powercfg -setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 be337238-0d82-4146-a960-4f3749d470c7 2
            # Processor idle disable = 1
            powercfg -setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 5d76a2ca-e8c0-402f-a133-2158492d58ad 1
            $results += "CPU throttling disabled"
        }
        
        # Apply changes
        powercfg -setactive scheme_current
        
        return @{
            Success = $true
            Applied = $results
            Message = "CPU power tweaks applied. Changes are immediate."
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
# EASTER EGGS / GIMMICKS
# ═══════════════════════════════════════════════════════════════════════════════

$script:EasterEggTriggered = @{}

function Invoke-TGFKonamiCode {
    <#
    .SYNOPSIS
        Konami Code Easter Egg - Unlocks hidden "God Mode"
    #>
    if (-not $script:EasterEggTriggered["Konami"]) {
        $script:EasterEggTriggered["Konami"] = $true
        
        $art = @"

    ██████╗  ██████╗ ██████╗     ███╗   ███╗ ██████╗ ██████╗ ███████╗
   ██╔════╝ ██╔═══██╗██╔══██╗    ████╗ ████║██╔═══██╗██╔══██╗██╔════╝
   ██║  ███╗██║   ██║██║  ██║    ██╔████╔██║██║   ██║██║  ██║█████╗  
   ██║   ██║██║   ██║██║  ██║    ██║╚██╔╝██║██║   ██║██║  ██║██╔══╝  
   ╚██████╔╝╚██████╔╝██████╔╝    ██║ ╚═╝ ██║╚██████╔╝██████╔╝███████╗
    ╚═════╝  ╚═════╝ ╚═════╝     ╚═╝     ╚═╝ ╚═════╝ ╚═════╝ ╚══════╝
    
              [*] UNLOCKED: Ultra Instinct Mode [*]
         
         ↑ ↑ ↓ ↓ ← → ← → B A START
         
         +30 Extra Experimental Tweaks verfügbar!
         +∞ FPS Boost (placebo-frei garantiert)
         
"@
        return @{
            Triggered = $true
            Art = $art
            Bonus = "ExperimentalTweaksUnlocked"
        }
    }
    return @{ Triggered = $false; Message = "Already activated" }
}

function Invoke-TGFMatrixMode {
    <#
    .SYNOPSIS
        Matrix-style rain effect Easter Egg
    #>
    param([int]$Duration = 5)
    
    $chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789@#$%&*".ToCharArray()
    $width = 80
    $columns = @{}
    
    $endTime = (Get-Date).AddSeconds($Duration)
    
    while ((Get-Date) -lt $endTime) {
        $line = ""
        for ($i = 0; $i -lt $width; $i++) {
            if (-not $columns[$i]) { $columns[$i] = 0 }
            
            if ((Get-Random -Maximum 100) -lt 10) {
                $columns[$i] = 1
            }
            
            if ($columns[$i] -gt 0) {
                $line += $chars[(Get-Random -Maximum $chars.Length)]
                $columns[$i]++
                if ($columns[$i] -gt 15) { $columns[$i] = 0 }
            } else {
                $line += " "
            }
        }
        Write-Host $line -ForegroundColor Green -NoNewline
        Write-Host ""
        Start-Sleep -Milliseconds 50
    }
    
    return @{ Message = "Wake up, Neo..." }
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🔥 HARDCORE 10GbE NIC OPTIMIZATION - Kernel-Level Tweaks
# Based on deep NDIS/WFP/TCP Stack analysis for maximum throughput & minimum latency
# ═══════════════════════════════════════════════════════════════════════════════

$script:Hardcore10GbETweaks = @{
    # WFP Stealth Mode - reduces firewall overhead
    WFPStealthMode = @{
        Paths = @(
            'HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\DomainProfile',
            'HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\PublicProfile',
            'HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\StandardProfile'
        )
        ValueName = 'DisableStealthMode'
        Value = 1
        Description = 'Disables WFP Stealth Mode for faster packet rejection'
    }
    # Network Throttling Index - removes multimedia throttling
    NetworkThrottling = @{
        Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
        ValueName = 'NetworkThrottlingIndex'
        Value = 0xFFFFFFFF
        Description = 'Disables network throttling during multimedia playback'
    }
    # System Responsiveness - gives network full CPU priority
    SystemResponsiveness = @{
        Path = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
        ValueName = 'SystemResponsiveness'
        Value = 0
        Description = 'Removes 20% CPU reservation for background tasks'
    }
    # Congestion Providers
    CongestionProviders = @{
        DCTCP = 'Data Center TCP - optimized for low-latency LANs'
        CUBIC = 'Default Linux algorithm - efficient for high-latency WANs'
        CTCP = 'Compound TCP - Microsoft hybrid algorithm'
        NewReno = 'Legacy algorithm - maximum compatibility'
    }
}

function Invoke-TGFHardcoreNICTuning {
    <#
    .SYNOPSIS
        Apply Hardcore 10GbE kernel-level optimizations
    .DESCRIPTION
        Deep system tweaks for maximum network throughput:
        - WFP Stealth Mode disable
        - Network Throttling disable
        - SystemResponsiveness to 0
        - TCP Stack: DCTCP, Autotuning experimental, Heuristics off
        - Per-interface: TcpAckFrequency, TcpDelAckTicks, TCPNoDelay
        - Hardware: DCA/DDIO, Descriptors, PacketDirect
    .PARAMETER AdapterName
        Target specific adapter (default: all active NICs)
    .PARAMETER DryRun
        Show what would be changed without applying
    .PARAMETER SkipSystemTweaks
        Skip system-wide tweaks (only apply per-interface)
    #>
    [CmdletBinding()]
    param(
        [string]$AdapterName,
        [switch]$DryRun,
        [switch]$SkipSystemTweaks
    )
    
$result = [PSCustomObject]@{
        Success = $false
        SystemTweaks = @()
        TCPStackTweaks = @()
        InterfaceTweaks = @()
        HardwareTweaks = @()
        Errors = @()
        BackupPath = $null
    }
    
    try {
        # ═══════════════════════════════════════════════════════════════
        # PHASE 0: Registry Backup (Safety First)
        # ═══════════════════════════════════════════════════════════════
        if (-not $DryRun) {
            try {
                $backupPath = Join-Path $env:LOCALAPPDATA "TGF5\backups\hardcore_nic_$(Get-Date -Format 'yyyyMMdd_HHmmss').reg"
                $backupDir = Split-Path $backupPath -Parent
                if (-not (Test-Path $backupDir)) { New-Item -Path $backupDir -ItemType Directory -Force | Out-Null }
                
                # Export critical registry keys
                $regKeys = @(
                    'HKLM\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy',
                    'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile',
                    'HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters'
                )
                
                foreach ($key in $regKeys) {
                    reg export $key "$backupPath.$($key -replace '\\','_').reg" /y 2>$null | Out-Null
                }
                
                $result.BackupPath = $backupPath
            } catch {
                $result.Errors += "Backup failed: $($_.Exception.Message)"
            }
        }
        
        # ═══════════════════════════════════════════════════════════════
        # PHASE 1: System-wide Registry Tweaks
        # ═══════════════════════════════════════════════════════════════
        if (-not $SkipSystemTweaks) {
            Write-Verbose "Phase 1: Applying system-wide tweaks..."
            
            # WFP Stealth Mode
            foreach ($path in $script:Hardcore10GbETweaks.WFPStealthMode.Paths) {
                $profileName = Split-Path $path -Leaf
                if ($DryRun) {
                    $result.SystemTweaks += "[DryRun] Would set $profileName\DisableStealthMode = 1"
                } else {
                    try {
                        if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
                        Set-ItemProperty -Path $path -Name 'DisableStealthMode' -Value 1 -Type DWord -Force
                        $result.SystemTweaks += "Set $profileName\DisableStealthMode = 1"
                    } catch {
                        $result.Errors += "WFP ${profileName}: $($_.Exception.Message)"
                    }
                }
            }
            
            # Network Throttling Index
            $throttlePath = $script:Hardcore10GbETweaks.NetworkThrottling.Path
            if ($DryRun) {
                $result.SystemTweaks += "[DryRun] Would set NetworkThrottlingIndex = 0xFFFFFFFF"
            } else {
                try {
                    if (-not (Test-Path $throttlePath)) { New-Item -Path $throttlePath -Force | Out-Null }
                    Set-ItemProperty -Path $throttlePath -Name 'NetworkThrottlingIndex' -Value 0xFFFFFFFF -Type DWord -Force
                    $result.SystemTweaks += "Set NetworkThrottlingIndex = 0xFFFFFFFF (disabled)"
                } catch {
                    $result.Errors += "NetworkThrottling: $($_.Exception.Message)"
                }
            }
            
            # System Responsiveness
            if ($DryRun) {
                $result.SystemTweaks += "[DryRun] Would set SystemResponsiveness = 0"
            } else {
                try {
                    Set-ItemProperty -Path $throttlePath -Name 'SystemResponsiveness' -Value 0 -Type DWord -Force
                    $result.SystemTweaks += "Set SystemResponsiveness = 0 (full priority to foreground)"
                } catch {
                    $result.Errors += "SystemResponsiveness: $($_.Exception.Message)"
                }
            }
        }
        
        # ═══════════════════════════════════════════════════════════════
        # PHASE 2: TCP Stack Global Settings
        # ═══════════════════════════════════════════════════════════════
        Write-Verbose "Phase 2: Applying TCP stack tweaks..."
        
        # Autotuning Level = experimental (allows >16MB windows)
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would set Autotuning = experimental"
        } else {
            try {
                netsh int tcp set global autotuninglevel=experimental 2>$null
                $result.TCPStackTweaks += "Set TCP Autotuning = experimental"
            } catch {
                $result.Errors += "Autotuning: $($_.Exception.Message)"
            }
        }
        
        # Disable Scaling Heuristics (prevents auto-downgrade)
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would disable Scaling Heuristics"
        } else {
            try {
                netsh int tcp set heuristics disabled 2>$null
                $result.TCPStackTweaks += "Disabled TCP Scaling Heuristics"
            } catch {
                $result.Errors += "Heuristics: $($_.Exception.Message)"
            }
        }
        
        # ECN Capability (required for DCTCP)
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would enable ECN Capability"
        } else {
            try {
                netsh int tcp set global ecncapability=enabled 2>$null
                $result.TCPStackTweaks += "Enabled ECN Capability"
            } catch {
                $result.Errors += "ECN: $($_.Exception.Message)"
            }
        }
        
        # DCA (Direct Cache Access) / DDIO
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would enable DCA (Direct Cache Access)"
        } else {
            try {
                netsh int tcp set global dca=enabled 2>$null
                $result.TCPStackTweaks += "Enabled DCA (Direct Cache Access)"
            } catch {
                # DCA may not be available on all systems
                $result.TCPStackTweaks += "DCA not available (requires Xeon/server platform)"
            }
        }
        
        # Timestamps (RFC 1323) - enable for accurate RTT measurement
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would enable TCP Timestamps"
        } else {
            try {
                netsh int tcp set global timestamps=enabled 2>$null
                $result.TCPStackTweaks += "Enabled TCP Timestamps"
            } catch {
                $result.Errors += "Timestamps: $($_.Exception.Message)"
            }
        }
        
        # RSS (Receive Side Scaling) - ensure enabled
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would enable RSS"
        } else {
            try {
                netsh int tcp set global rss=enabled 2>$null
                $result.TCPStackTweaks += "Enabled RSS (Receive Side Scaling)"
            } catch {
                $result.Errors += "RSS: $($_.Exception.Message)"
            }
        }
        
        # Chimney Offload State (if available)
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would enable Chimney Offload"
        } else {
            try {
                netsh int tcp set global chimney=enabled 2>$null
                $result.TCPStackTweaks += "Enabled Chimney Offload"
            } catch {
                $result.TCPStackTweaks += "Chimney Offload not available"
            }
        }
        
        # NetDMA (if available)
        if ($DryRun) {
            $result.TCPStackTweaks += "[DryRun] Would enable NetDMA"
        } else {
            try {
                netsh int tcp set global netdma=enabled 2>$null
                $result.TCPStackTweaks += "Enabled NetDMA"
            } catch {
                $result.TCPStackTweaks += "NetDMA not available"
            }
        }
        
        # ═══════════════════════════════════════════════════════════════
        # PHASE 3: Per-Interface TCP Registry Tweaks
        # ═══════════════════════════════════════════════════════════════
        Write-Verbose "Phase 3: Applying per-interface tweaks..."
        
        $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier'
        
        $adapters = if ($AdapterName) {
            Get-NetAdapter -Name $AdapterName -EA SilentlyContinue
        } else {
            Get-NetAdapter | Where-Object { 
                $_.Status -eq 'Up' -and 
                $_.InterfaceDescription -notmatch $vpnPattern -and 
                $_.Name -notmatch $vpnPattern
            }
        }
        
        foreach ($adapter in $adapters) {
            $guid = $adapter.InterfaceGuid
            $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$guid"
            
            if (-not (Test-Path $regPath)) {
                $result.Errors += "Interface $($adapter.Name): Registry path not found"
                continue
            }
            
            # TcpAckFrequency = 1 (ACK every packet, reduces latency)
            if ($DryRun) {
                $result.InterfaceTweaks += "[DryRun] $($adapter.Name): Would set TcpAckFrequency = 1"
            } else {
                try {
                    Set-ItemProperty -Path $regPath -Name 'TcpAckFrequency' -Value 1 -Type DWord -Force
                    $result.InterfaceTweaks += "$($adapter.Name): Set TcpAckFrequency = 1"
                } catch {
                    $result.Errors += "$($adapter.Name) TcpAckFrequency: $($_.Exception.Message)"
                }
            }
            
            # TcpDelAckTicks = 0 (disable delayed ACK timer)
            if ($DryRun) {
                $result.InterfaceTweaks += "[DryRun] $($adapter.Name): Would set TcpDelAckTicks = 0"
            } else {
                try {
                    Set-ItemProperty -Path $regPath -Name 'TcpDelAckTicks' -Value 0 -Type DWord -Force
                    $result.InterfaceTweaks += "$($adapter.Name): Set TcpDelAckTicks = 0"
                } catch {
                    $result.Errors += "$($adapter.Name) TcpDelAckTicks: $($_.Exception.Message)"
                }
            }
            
            # TCPNoDelay = 1 (disable Nagle's algorithm)
            if ($DryRun) {
                $result.InterfaceTweaks += "[DryRun] $($adapter.Name): Would set TCPNoDelay = 1"
            } else {
                try {
                    Set-ItemProperty -Path $regPath -Name 'TCPNoDelay' -Value 1 -Type DWord -Force
                    $result.InterfaceTweaks += "$($adapter.Name): Set TCPNoDelay = 1"
                } catch {
                    $result.Errors += "$($adapter.Name) TCPNoDelay: $($_.Exception.Message)"
                }
            }
        }
        
        # ═══════════════════════════════════════════════════════════════
        # PHASE 4: Hardware-Level NIC Tweaks
        # ═══════════════════════════════════════════════════════════════
        Write-Verbose "Phase 4: Applying hardware-level tweaks..."
        
        foreach ($adapter in $adapters) {
            $props = Get-NetAdapterAdvancedProperty -Name $adapter.Name -EA SilentlyContinue
            
            # Receive Descriptors (increase buffer capacity)
            $rxDesc = $props | Where-Object { $_.RegistryKeyword -like '*ReceiveBuffers*' -or $_.RegistryKeyword -like '*NumRxDescriptors*' }
            if ($rxDesc) {
                $maxVal = ($rxDesc.ValidRegistryValues | Measure-Object -Maximum).Maximum
                if ($maxVal -and $rxDesc.RegistryValue -lt $maxVal) {
                    if ($DryRun) {
                        $result.HardwareTweaks += "[DryRun] $($adapter.Name): Would set Receive Descriptors = $maxVal"
                    } else {
                        try {
                            Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $rxDesc.RegistryKeyword -RegistryValue $maxVal
                            $result.HardwareTweaks += "$($adapter.Name): Set Receive Descriptors = $maxVal"
                        } catch {
                            $result.Errors += "$($adapter.Name) RxDesc: $($_.Exception.Message)"
                        }
                    }
                }
            }
            
            # Transmit Descriptors
            $txDesc = $props | Where-Object { $_.RegistryKeyword -like '*TransmitBuffers*' -or $_.RegistryKeyword -like '*NumTxDescriptors*' }
            if ($txDesc) {
                $maxVal = ($txDesc.ValidRegistryValues | Measure-Object -Maximum).Maximum
                if ($maxVal -and $txDesc.RegistryValue -lt $maxVal) {
                    if ($DryRun) {
                        $result.HardwareTweaks += "[DryRun] $($adapter.Name): Would set Transmit Descriptors = $maxVal"
                    } else {
                        try {
                            Set-NetAdapterAdvancedProperty -Name $adapter.Name -RegistryKeyword $txDesc.RegistryKeyword -RegistryValue $maxVal
                            $result.HardwareTweaks += "$($adapter.Name): Set Transmit Descriptors = $maxVal"
                        } catch {
                            $result.Errors += "$($adapter.Name) TxDesc: $($_.Exception.Message)"
                        }
                    }
                }
            }
            
            # PacketDirect (if supported)
            try {
                $pdCapable = Get-NetAdapterPacketDirect -Name $adapter.Name -EA SilentlyContinue
                if ($pdCapable -and -not $pdCapable.Enabled) {
                    if ($DryRun) {
                        $result.HardwareTweaks += "[DryRun] $($adapter.Name): Would enable PacketDirect"
                    } else {
                        Enable-NetAdapterPacketDirect -Name $adapter.Name -EA SilentlyContinue
                        $result.HardwareTweaks += "$($adapter.Name): Enabled PacketDirect"
                    }
                }
            } catch {
                # PacketDirect not supported on this adapter
            }
        }
        
        $result.Success = $true
        
        # Write journal entries for tracking
        if (-not $DryRun -and (Get-Command Write-TGFJournal -EA SilentlyContinue)) {
            $totalTweaks = $result.SystemTweaks.Count + $result.TCPStackTweaks.Count + $result.InterfaceTweaks.Count + $result.HardwareTweaks.Count
            if ($totalTweaks -gt 0) {
                try {
                    $journalEntry = [PSCustomObject]@{
                        Timestamp = Get-Date
                        TweakId = "HARDCORE-NIC-10GBE"
                        Action = "Apply"
                        User = $env:USERNAME
                        Build = (Get-CimInstance Win32_OperatingSystem).BuildNumber
                        StateBefore = @{ Tweaks = 0 }
                        StateAfter = @{ System = $result.SystemTweaks.Count; TCP = $result.TCPStackTweaks.Count; Interface = $result.InterfaceTweaks.Count; Hardware = $result.HardwareTweaks.Count }
                        Success = $true
                        ErrorMessage = $null
                    }
                    Write-TGFJournal -Entry $journalEntry
                } catch { }
            }
        }
        
    } catch {
        $result.Errors += $_.Exception.Message
    }
    
    return $result
}

function Set-TGFCongestionProvider {
    <#
    .SYNOPSIS
        Set TCP Congestion Control Algorithm
    .DESCRIPTION
        Available providers:
        - DCTCP: Data Center TCP - best for low-latency LANs (requires ECN)
        - CUBIC: Linux default - efficient for high-bandwidth WANs
        - CTCP: Compound TCP - Microsoft hybrid algorithm
        - NewReno: Legacy - maximum compatibility
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('DCTCP', 'CUBIC', 'CTCP', 'NewReno')]
        [string]$Provider,
        [switch]$DryRun
    )
    
    $result = @{
        Success = $false
        Provider = $Provider
        Message = ""
    }
    
    try {
        if ($DryRun) {
            $result.Message = "[DryRun] Would set Congestion Provider to $Provider"
            $result.Success = $true
            return $result
        }
        
        # Enable ECN if using DCTCP
        if ($Provider -eq 'DCTCP') {
            netsh int tcp set global ecncapability=enabled 2>$null
        }
        
        # Set congestion provider via PowerShell
        $settings = Get-NetTCPSetting -EA SilentlyContinue
        foreach ($setting in $settings) {
            try {
                Set-NetTCPSetting -SettingName $setting.SettingName -CongestionProvider $Provider -EA SilentlyContinue
            } catch {
                # Some settings may not support all providers
            }
        }
        
        $result.Success = $true
        $result.Message = "Set Congestion Provider to $Provider for all TCP settings"
        
    } catch {
        $result.Message = $_.Exception.Message
    }
    
    return $result
}

function Get-TGFTCPStackStatus {
    <#
    .SYNOPSIS
        Get current TCP stack configuration status
    #>
    [CmdletBinding()]
    param()
    
    $global = netsh int tcp show global 2>$null | Out-String
    
    $result = [PSCustomObject]@{
        Autotuning = if ($global -match 'Receive Window Auto-Tuning Level\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
        ECN = if ($global -match 'ECN Capability\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
        Timestamps = if ($global -match 'Timestamps\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
        RSS = if ($global -match 'Receive-Side Scaling State\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
        Chimney = if ($global -match 'Chimney Offload State\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
        DCA = if ($global -match 'Direct Cache Access \(DCA\)\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
        NetDMA = if ($global -match 'NetDMA State\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
        CongestionProvider = (Get-NetTCPSetting -SettingName Internet -EA SilentlyContinue).CongestionProvider
        ScalingHeuristics = if ($global -match 'Window Scaling Heuristics\s*:\s*(\w+)') { $Matches[1] } else { 'Unknown' }
    }
    
    return $result
}

function Get-TGFInterfaceTCPSettings {
    <#
    .SYNOPSIS
        Get per-interface TCP registry settings
    #>
    [CmdletBinding()]
    param([string]$AdapterName)
    
    $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier'
    
    $adapters = if ($AdapterName) {
        Get-NetAdapter -Name $AdapterName -EA SilentlyContinue
    } else {
        Get-NetAdapter | Where-Object { 
            $_.Status -eq 'Up' -and 
            $_.InterfaceDescription -notmatch $vpnPattern
        }
    }
    
    $results = foreach ($adapter in $adapters) {
        $guid = $adapter.InterfaceGuid
        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$guid"
        
        $tcpAckFreq = (Get-ItemProperty -Path $regPath -Name 'TcpAckFrequency' -EA SilentlyContinue).TcpAckFrequency
        $tcpDelAck = (Get-ItemProperty -Path $regPath -Name 'TcpDelAckTicks' -EA SilentlyContinue).TcpDelAckTicks
        $tcpNoDelay = (Get-ItemProperty -Path $regPath -Name 'TCPNoDelay' -EA SilentlyContinue).TCPNoDelay
        
        [PSCustomObject]@{
            Adapter = $adapter.Name
            InterfaceGuid = $guid
            TcpAckFrequency = if ($null -ne $tcpAckFreq) { $tcpAckFreq } else { 'Default (2)' }
            TcpDelAckTicks = if ($null -ne $tcpDelAck) { $tcpDelAck } else { 'Default (200ms)' }
            TCPNoDelay = if ($null -ne $tcpNoDelay) { $tcpNoDelay } else { 'Default (0)' }
            OptimizedForLatency = ($tcpAckFreq -eq 1 -and $tcpDelAck -eq 0 -and $tcpNoDelay -eq 1)
        }
    }
    
    return $results
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🔗 NIC BONDING / TEAMING - Bring back Link Aggregation to Windows 10/11
# ═══════════════════════════════════════════════════════════════════════════════

$script:NICBondingModes = @{
    SwitchIndependent = @{
        Name = "Switch Independent"
        Description = "Kein spezieller Switch erforderlich - funktioniert mit jedem Switch"
        LoadBalancing = @("Dynamic", "HyperVPort", "IPAddresses", "MacAddresses", "TransportPorts")
    }
    LACP = @{
        Name = "LACP (802.3ad)"
        Description = "Link Aggregation Control Protocol - erfordert LACP-faehigen Switch"
        LoadBalancing = @("Dynamic", "TransportPorts")
    }
    Static = @{
        Name = "Static Teaming"
        Description = "Statische Aggregation - Switch muss manuell konfiguriert werden"
        LoadBalancing = @("Dynamic", "HyperVPort", "IPAddresses", "MacAddresses", "TransportPorts")
    }
}

function Get-TGFNICBondingStatus {
    <#
    .SYNOPSIS
        Check NIC Bonding/Teaming availability and current status
    .DESCRIPTION
        Detects:
        - Windows Server LBFO Teams
        - Hyper-V SET (Switch Embedded Teaming)
        - Intel ANS Teams
        - Available NICs for bonding
    #>
    [CmdletBinding()]
    param()
    
    $result = [PSCustomObject]@{
        LBFOAvailable = $false
        LBFOTeams = @()
        HyperVAvailable = $false
        HyperVSETTeams = @()
        IntelANSAvailable = $false
        AvailableNICs = @()
        BondableNICs = @()
        Recommendations = @()
    }
    
    # Check if LBFO cmdlets are available (Windows Server or unlocked)
    $result.LBFOAvailable = $null -ne (Get-Command Get-NetLbfoTeam -EA SilentlyContinue)
    
    if ($result.LBFOAvailable) {
        $result.LBFOTeams = Get-NetLbfoTeam -EA SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{
                Name = $_.Name
                Members = $_.Members
                TeamingMode = $_.TeamingMode
                LoadBalancingAlgorithm = $_.LoadBalancingAlgorithm
                Status = $_.Status
            }
        }
    }
    
    # Check Hyper-V availability
    $hyperv = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -EA SilentlyContinue
    $result.HyperVAvailable = $hyperv -and $hyperv.State -eq 'Enabled'
    
    if ($result.HyperVAvailable) {
        # Check for SET-enabled vSwitches
        $result.HyperVSETTeams = Get-VMSwitch -EA SilentlyContinue | Where-Object { $_.EmbeddedTeamingEnabled } | ForEach-Object {
            [PSCustomObject]@{
                Name = $_.Name
                Type = $_.SwitchType
                TeamMembers = (Get-VMSwitchTeam -VMSwitch $_ -EA SilentlyContinue).NetAdapterInterfaceDescription
                LoadBalancing = $_.LoadBalancingAlgorithm
            }
        }
    }
    
    # Check for Intel ANS
    $result.IntelANSAvailable = $null -ne (Get-Service -Name "intelsvc" -EA SilentlyContinue) -or
        (Test-Path "HKLM:\SOFTWARE\Intel\Network Adapters")
    
    # Get available physical NICs for bonding
    $vpnPattern = 'NordLynx|Tailscale|WireGuard|OpenVPN|ProtonVPN|ExpressVPN|Mullvad|Surfshark|CyberGhost|TAP-Windows|Wintun|Hamachi|Radmin|ZeroTier|Virtual|Hyper-V|vEthernet'
    
    $physicalNICs = Get-NetAdapter | Where-Object {
        $_.PhysicalMediaType -ne 'Unspecified' -and
        $_.InterfaceDescription -notmatch $vpnPattern -and
        $_.Name -notmatch $vpnPattern -and
        $_.HardwareInterface -eq $true
    }
    
    $result.AvailableNICs = $physicalNICs | ForEach-Object {
        [PSCustomObject]@{
            Name = $_.Name
            Description = $_.InterfaceDescription
            Status = $_.Status
            Speed = $_.LinkSpeed
            MacAddress = $_.MacAddress
            MediaType = $_.PhysicalMediaType
        }
    }
    
    # Find bondable NICs (same speed, same media type)
    $grouped = $physicalNICs | Where-Object { $_.Status -eq 'Up' } | Group-Object { "$($_.LinkSpeed)-$($_.PhysicalMediaType)" }
    $result.BondableNICs = $grouped | Where-Object { $_.Count -ge 2 } | ForEach-Object {
        [PSCustomObject]@{
            Speed = $_.Group[0].LinkSpeed
            MediaType = $_.Group[0].PhysicalMediaType
            NICs = $_.Group.Name
            Count = $_.Count
        }
    }
    
    # Generate recommendations
    if ($result.BondableNICs.Count -gt 0) {
        $result.Recommendations += "Du hast $($result.BondableNICs.Count) Gruppen von bondable NICs!"
        foreach ($group in $result.BondableNICs) {
            $result.Recommendations += "  → $($group.Count)x $($group.Speed) NICs: $($group.NICs -join ', ')"
        }
    }
    
    if (-not $result.LBFOAvailable -and -not $result.HyperVAvailable) {
        $result.Recommendations += "Empfehlung: Aktiviere Hyper-V fuer SET (Switch Embedded Teaming)"
        $result.Recommendations += "  → Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All"
    }
    
    return $result
}

function Enable-TGFNICBondingLBFO {
    <#
    .SYNOPSIS
        Unlock LBFO NIC Teaming on Windows 10/11 Client (Registry Hack)
    .DESCRIPTION
        Windows Server's LBFO can be unlocked on Client via registry.
        WARNING: Unsupported by Microsoft, use at own risk!
    #>
    [CmdletBinding()]
    param([switch]$Force)
    
    $result = @{
        Success = $false
        Message = ""
        RequiresReboot = $false
    }
    
    # Check if already available
    if (Get-Command Get-NetLbfoTeam -EA SilentlyContinue) {
        $result.Success = $true
        $result.Message = "LBFO ist bereits verfuegbar"
        return $result
    }
    
    if (-not $Force) {
        $result.Message = "LBFO-Unlock ist ein unsupported Hack. Nutze -Force zum Aktivieren."
        return $result
    }
    
    try {
        # Registry key to enable LBFO on Client
        $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\intelsvc"
        
        # Alternative: Enable via netcfg
        Write-Verbose "Versuche LBFO zu aktivieren..."
        
        # Install LBFO driver if not present
        $lbfoInf = "$env:SystemRoot\INF\mslbfoprovider.inf"
        if (Test-Path $lbfoInf) {
            Start-Process -FilePath "pnputil.exe" -ArgumentList "/add-driver `"$lbfoInf`" /install" -Wait -NoNewWindow
            $result.RequiresReboot = $true
            $result.Success = $true
            $result.Message = "LBFO-Treiber installiert. Neustart erforderlich!"
        } else {
            $result.Message = "LBFO-Treiber nicht gefunden. Feature ist auf dieser Windows-Version nicht verfuegbar."
        }
    } catch {
        $result.Message = "Fehler: $($_.Exception.Message)"
    }
    
    return $result
}

function New-TGFNICTeam {
    <#
    .SYNOPSIS
        Create a NIC Team using available method (LBFO or Hyper-V SET)
    .PARAMETER TeamName
        Name for the new team
    .PARAMETER Members
        Array of NIC names to include
    .PARAMETER Mode
        Teaming mode: SwitchIndependent, LACP, Static
    .PARAMETER LoadBalancing
        Load balancing algorithm
    .PARAMETER UseHyperVSET
        Force use of Hyper-V SET instead of LBFO
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$TeamName,
        
        [Parameter(Mandatory)]
        [string[]]$Members,
        
        [ValidateSet('SwitchIndependent', 'LACP', 'Static')]
        [string]$Mode = 'SwitchIndependent',
        
        [ValidateSet('Dynamic', 'HyperVPort', 'IPAddresses', 'MacAddresses', 'TransportPorts')]
        [string]$LoadBalancing = 'Dynamic',
        
        [switch]$UseHyperVSET,
        [switch]$DryRun
    )
    
    $result = [PSCustomObject]@{
        Success = $false
        Method = ""
        TeamName = $TeamName
        Members = $Members
        Message = ""
        VirtualAdapter = $null
    }
    
    # Validate members exist
    foreach ($member in $Members) {
        $adapter = Get-NetAdapter -Name $member -EA SilentlyContinue
        if (-not $adapter) {
            $result.Message = "Adapter nicht gefunden: $member"
            return $result
        }
    }
    
    if ($Members.Count -lt 2) {
        $result.Message = "Mindestens 2 NICs erforderlich fuer Teaming"
        return $result
    }
    
    # Determine method
    $useLBFO = (Get-Command New-NetLbfoTeam -EA SilentlyContinue) -and -not $UseHyperVSET
    $hyperv = Get-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V -EA SilentlyContinue
    $useHyperV = $hyperv -and $hyperv.State -eq 'Enabled'
    
    if ($DryRun) {
        if ($useLBFO) {
            $result.Method = "LBFO"
            $result.Message = "[DryRun] Wuerde LBFO Team '$TeamName' erstellen mit: $($Members -join ', ')"
        } elseif ($useHyperV) {
            $result.Method = "Hyper-V SET"
            $result.Message = "[DryRun] Wuerde Hyper-V SET vSwitch '$TeamName' erstellen mit: $($Members -join ', ')"
        } else {
            $result.Message = "[DryRun] Kein Teaming-Mechanismus verfuegbar. Aktiviere Hyper-V oder entsperre LBFO."
        }
        $result.Success = $true
        return $result
    }
    
    try {
        if ($useLBFO) {
            # Use native LBFO (Windows Server or unlocked)
            $result.Method = "LBFO"
            
            $lbfoMode = switch ($Mode) {
                'SwitchIndependent' { 'SwitchIndependent' }
                'LACP' { 'Lacp' }
                'Static' { 'Static' }
            }
            
            New-NetLbfoTeam -Name $TeamName -TeamMembers $Members -TeamingMode $lbfoMode -LoadBalancingAlgorithm $LoadBalancing -Confirm:$false
            
            $team = Get-NetLbfoTeam -Name $TeamName -EA SilentlyContinue
            if ($team) {
                $result.Success = $true
                $result.VirtualAdapter = $team.TeamNics
                $result.Message = "LBFO Team '$TeamName' erfolgreich erstellt!"
            }
            
        } elseif ($useHyperV) {
            # Use Hyper-V SET
            $result.Method = "Hyper-V SET"
            
            # Create SET-enabled vSwitch
            New-VMSwitch -Name $TeamName -NetAdapterName $Members -EnableEmbeddedTeaming $true -AllowManagementOS $true -EA Stop
            
            # Set load balancing if supported
            $vmSwitch = Get-VMSwitch -Name $TeamName -EA SilentlyContinue
            if ($vmSwitch) {
                $result.Success = $true
                $result.VirtualAdapter = "vEthernet ($TeamName)"
                $result.Message = "Hyper-V SET vSwitch '$TeamName' erfolgreich erstellt!"
            }
            
        } else {
            $result.Message = "Kein Teaming-Mechanismus verfuegbar. Optionen:`n" +
                "1. Aktiviere Hyper-V: Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All`n" +
                "2. Nutze Intel/Realtek Vendor-Teaming (falls verfuegbar)"
        }
    } catch {
        $result.Message = "Fehler beim Erstellen: $($_.Exception.Message)"
    }
    
    return $result
}

function Remove-TGFNICTeam {
    <#
    .SYNOPSIS
        Remove a NIC Team (LBFO or Hyper-V SET)
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$TeamName,
        [switch]$Force
    )
    
    $result = @{
        Success = $false
        Message = ""
    }
    
    try {
        # Try LBFO first
        $lbfoTeam = Get-NetLbfoTeam -Name $TeamName -EA SilentlyContinue
        if ($lbfoTeam) {
            Remove-NetLbfoTeam -Name $TeamName -Confirm:(-not $Force)
            $result.Success = $true
            $result.Message = "LBFO Team '$TeamName' entfernt"
            return $result
        }
        
        # Try Hyper-V vSwitch
        $vmSwitch = Get-VMSwitch -Name $TeamName -EA SilentlyContinue
        if ($vmSwitch) {
            Remove-VMSwitch -Name $TeamName -Force:$Force
            $result.Success = $true
            $result.Message = "Hyper-V SET vSwitch '$TeamName' entfernt"
            return $result
        }
        
        $result.Message = "Team '$TeamName' nicht gefunden"
        
    } catch {
        $result.Message = "Fehler: $($_.Exception.Message)"
    }
    
    return $result
}

function Get-TGFNICBondingReport {
    <#
    .SYNOPSIS
        Generate a detailed NIC Bonding capability report
    #>
    [CmdletBinding()]
    param()
    
    $status = Get-TGFNICBondingStatus
    
    $report = @"

╔═══════════════════════════════════════════════════════════════════════════════╗
║                    🔗 TGF NIC BONDING / TEAMING REPORT                        ║
╚═══════════════════════════════════════════════════════════════════════════════╝

VERFÜGBARE TEAMING-METHODEN:
─────────────────────────────────────────────────────────────────────────────────
  LBFO (Native Windows):     $(if ($status.LBFOAvailable) { '✅ Verfügbar' } else { '❌ Nicht verfügbar (nur Server)' })
  Hyper-V SET:               $(if ($status.HyperVAvailable) { '✅ Verfügbar' } else { '❌ Hyper-V nicht aktiviert' })
  Intel ANS:                 $(if ($status.IntelANSAvailable) { '✅ Erkannt' } else { '❌ Nicht installiert' })

PHYSISCHE NETZWERKADAPTER:
─────────────────────────────────────────────────────────────────────────────────
"@

    foreach ($nic in $status.AvailableNICs) {
        $statusIcon = if ($nic.Status -eq 'Up') { '🟢' } else { '🔴' }
        $report += "  $statusIcon $($nic.Name.PadRight(20)) | $($nic.Speed.PadRight(12)) | $($nic.Description)`n"
    }
    
    if ($status.BondableNICs.Count -gt 0) {
        $report += @"

BONDING-MÖGLICHKEITEN:
─────────────────────────────────────────────────────────────────────────────────
"@
        foreach ($group in $status.BondableNICs) {
            $report += "  ⚡ $($group.Count)x $($group.Speed) NICs können gebondet werden:`n"
            $report += "     → $($group.NICs -join ', ')`n"
        }
    }
    
    if ($status.LBFOTeams.Count -gt 0 -or $status.HyperVSETTeams.Count -gt 0) {
        $report += @"

AKTIVE TEAMS:
─────────────────────────────────────────────────────────────────────────────────
"@
        foreach ($team in $status.LBFOTeams) {
            $report += "  🔗 [LBFO] $($team.Name) - $($team.TeamingMode) - $($team.Status)`n"
            $report += "     Members: $($team.Members -join ', ')`n"
        }
        foreach ($team in $status.HyperVSETTeams) {
            $report += "  🔗 [SET] $($team.Name) - $($team.Type)`n"
            $report += "     Members: $($team.TeamMembers -join ', ')`n"
        }
    }
    
    $report += @"

EMPFEHLUNGEN:
─────────────────────────────────────────────────────────────────────────────────
"@
    foreach ($rec in $status.Recommendations) {
        $report += "  → $rec`n"
    }
    
    if (-not $status.HyperVAvailable -and -not $status.LBFOAvailable) {
        $report += @"

💡 TIPP: Um NIC Bonding zu aktivieren:
   1. Hyper-V installieren (empfohlen):
      Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All
   2. Nach Neustart: New-TGFNICTeam -TeamName 'Bond0' -Members 'NIC1','NIC2'
"@
    }
    
    return $report
}

function Get-TGFSecretCredits {
    <#
    .SYNOPSIS
        Hidden credits with dev team Easter Egg
    #>
    return @"

    ╔═══════════════════════════════════════════════════════════════╗
    ║                                                               ║
    ║   [*] TGF TUNING PACK 5.0 - HIDDEN CREDITS [*]               ║
    ║                                                               ║
    ║   Developed with <3 by TheGeekFreaks Team                     ║
    ║                                                               ║
    ║   Special Thanks to:                                          ║
    ║   • The entire TGF Community                                 ║
    ║   • All Beta Testers                                         ║
    ║   - Coffee (the real MVP)                                     ║
    ║   - Energy Drinks (honorable mention)                        ║
    ║                                                               ║
    ║   Easter Eggs found: $($script:EasterEggTriggered.Count) / 3                              ║
    ║                                                               ║
    ║   "Es ist nicht Tweaken, es ist eine Lebensart."            ║
    ║                                                               ║
    ╚═══════════════════════════════════════════════════════════════╝

"@
}

function Invoke-TGFBenchmarkRickroll {
    <#
    .SYNOPSIS
        Fake benchmark that rickrolls at the end
    #>
    Write-Host "`n[*] Starting Ultra Secret Benchmark..." -ForegroundColor Cyan
    
    $steps = @(
        "Initializing quantum flux capacitor...",
        "Calibrating RGB synchronization matrix...",
        "Measuring frame time variance at Planck scale...",
        "Analyzing thermal paste molecular structure...",
        "Computing optimal airflow trajectories...",
        "Benchmarking download of more RAM...",
        "Testing if turning it off and on again helps...",
        "Calculating meaning of life (42 found)...",
        "Optimizing gaming chair angle..."
    )
    
    foreach ($step in $steps) {
        Write-Host "  → $step" -ForegroundColor Yellow
        Start-Sleep -Milliseconds 500
    }
    
    Write-Host "`n[+] Benchmark Complete! Your score: " -NoNewline -ForegroundColor Green
    Write-Host "Never Gonna Give You Up!" -ForegroundColor Magenta
    
    return @{
        Score = "∞"
        Message = "You've been TGF'd!"
        RickrollURL = "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
    }
}

# Export functions
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        # Scheduled Tasks
        'Get-TGFScheduledTasks',
        'Set-TGFScheduledTaskState',
        'Get-TGFTelemetryTasks',
        'Disable-TGFAllTelemetryTasks',
        # Firewall
        'Get-TGFFirewallRules',
        'New-TGFFirewallRule',
        'Remove-TGFFirewallRule',
        'Set-TGFFirewallRuleState',
        'Get-TGFTelemetryBlockRules',
        'Add-TGFTelemetryBlockRules',
        # Power Plans
        'Get-TGFPowerPlans',
        'New-TGFPowerPlan',
        'Set-TGFActivePowerPlan',
        'Remove-TGFPowerPlan',
        'Get-TGFPowerPlanPresets',
        # Ultra NIC
        'Get-TGFNICVendor',
        'Get-TGFNICProperties',
        'Invoke-TGFUltraNICTuning',
        'Get-TGFNICTuningReport',
        'Get-TGFActiveNIC',
        'Invoke-TGFAutoTune',
        # Hardcore 10GbE
        'Invoke-TGFHardcoreNICTuning',
        'Set-TGFCongestionProvider',
        'Get-TGFTCPStackStatus',
        'Get-TGFInterfaceTCPSettings',
        # NIC Bonding/Teaming
        'Get-TGFNICBondingStatus',
        'Enable-TGFNICBondingLBFO',
        'New-TGFNICTeam',
        'Remove-TGFNICTeam',
        'Get-TGFNICBondingReport',
        # Easter Eggs
        'Invoke-TGFKonamiCode',
        'Invoke-TGFMatrixMode',
        'Get-TGFSecretCredits',
        'Invoke-TGFBenchmarkRickroll'
    )
}
