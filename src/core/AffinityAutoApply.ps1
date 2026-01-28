#Requires -Version 5.1
#Requires -RunAsAdministrator

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Automatic Affinity Application
.DESCRIPTION
    Automatically applies interrupt affinity recommendations to devices.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.2
#>

function Invoke-TGFAutoAffinitySetup {
    <#
    .SYNOPSIS
        Automatically apply interrupt affinity recommendations
    .DESCRIPTION
        Scans CPU topology, generates recommendations, finds devices, and applies affinity.
    #>
    [CmdletBinding()]
    param(
        [switch]$DryRun
    )
    
    $result = @{
        Success = $false
        Applied = @()
        Skipped = @()
        Errors = @()
        RequiresReboot = $false
    }
    
    try {
        # Get topology and recommendations
        $topology = Get-TGFCPUTopology
        $recommendations = Get-TGFInterruptAffinityRecommendation
        
        if (-not $recommendations) {
            $result.Errors += "Failed to generate recommendations"
            return $result
        }
        
        # Find devices to configure
        $devices = Get-PnpDevice -Status OK | Where-Object { 
            $_.Class -in @('Display', 'DiskDrive', 'USB', 'Net') -and 
            $_.InstanceId -match '^PCI'
        }
        
        foreach ($device in $devices) {
            $deviceType = $null
            $affinityMask = $null
            
            # Determine device type and get appropriate mask
            if ($device.Class -eq 'Display' -and $device.FriendlyName -match 'NVIDIA|AMD|Intel.*Graphics') {
                $deviceType = "GPU"
                $affinityMask = $recommendations.GPU.Mask
            }
            elseif ($device.Class -eq 'DiskDrive' -and $device.FriendlyName -match 'NVMe') {
                $deviceType = "NVMe"
                $affinityMask = $recommendations.NVMe.Mask
            }
            elseif ($device.Class -eq 'USB' -and $device.FriendlyName -match 'USB.*Controller') {
                $deviceType = "USB"
                $affinityMask = $recommendations.USB_Mouse.Mask
            }
            elseif ($device.Class -eq 'Net' -and $device.FriendlyName -notmatch 'Virtual|Bluetooth') {
                $deviceType = "Network"
                $affinityMask = $recommendations.Network.Mask
            }
            
            if ($deviceType -and $affinityMask) {
                if ($DryRun) {
                    $result.Applied += @{
                        Device = $device.FriendlyName
                        Type = $deviceType
                        Mask = $affinityMask
                        DryRun = $true
                    }
                }
                else {
                    # Apply affinity
                    $applyResult = Set-TGFDeviceInterruptAffinity -DeviceID $device.InstanceId -AffinityMask $affinityMask -Priority 3
                    
                    if ($applyResult.Success) {
                        $result.Applied += @{
                            Device = $device.FriendlyName
                            Type = $deviceType
                            Mask = $affinityMask
                        }
                        $result.RequiresReboot = $true
                    }
                    else {
                        $result.Errors += "Failed to apply affinity to $($device.FriendlyName): $($applyResult.Error)"
                    }
                }
            }
            else {
                $result.Skipped += $device.FriendlyName
            }
        }
        
        $result.Success = ($result.Applied.Count -gt 0)
        
    }
    catch {
        $result.Errors += $_.Exception.Message
    }
    
    return $result
}
