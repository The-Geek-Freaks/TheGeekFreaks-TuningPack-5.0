#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'core\FirmwareFacts.ps1')
. (Join-Path $root 'gui\HardwareDoctorView.ps1')
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$false;Build=26200;Revision=8655;EditionID='Professional'}
$items=@(Get-TGFTweakCatalog|Where-Object Id -like 'TGF-BIOS-*')
if($items.Count -ne 15){throw 'Firmware catalog changed'}
function Get-CimInstance {
    param($ClassName,$Filter,$Namespace,$Property,$OperationTimeoutSec)
    switch($ClassName){
        'Win32_BIOS' {[pscustomobject]@{Manufacturer='Lab';SMBIOSBIOSVersion='A5';ReleaseDate=[datetime]'2026-03-01';SerialNumber='never-export'}}
        'Win32_BaseBoard' {[pscustomobject]@{Manufacturer='Vendor';Product='Board';Version='Default string'}}
        'Win32_ComputerSystem' {[pscustomobject]@{HypervisorPresent=$true}}
        'Win32_PhysicalMemory' {[pscustomobject]@{ConfiguredClockSpeed=0}}
        default {throw 'fixture unavailable'}
    }
}
function Get-TGFInstalledFirmware {'UEFI'}
function Get-PhysicalDisk {throw 'fixture unavailable'}
function Get-ItemPropertyValue {throw 'fixture unavailable'}
function SecureBoot\Confirm-SecureBootUEFI {$false}
function TrustedPlatformModule\Get-Tpm {[pscustomobject]@{TpmPresent=$true;TpmReady=$true}}
$sensors=@([pscustomobject]@{Title='Sensor: CPU Package';Section='CPU';Value='45 °C'},[pscustomobject]@{Title='ACPI';Section='CPU';Value='99 °C'})
foreach($english in $false,$true){
    $rows=@(Get-TGFFirmwareFacts -HardwareRows $sensors -English:$english)
    if($rows.Count -ne 15 -or @($rows|Where-Object {$_.Id -cnotin $items.Id -or !$_.Title -or !$_.Value -or !$_.Detail}).Count){throw 'Incomplete report'}
    if($rows[0].Value -ne 'Lab · A5 · 2026-03-01' -or ($rows|ConvertTo-Json) -like '*never-export*'){throw 'Firmware metadata disclosure'}
    if($rows[4].Status -ne 'Unknown' -or $rows[5].Value -ne 'UEFI' -or $rows[6].Status -ne 'Unknown' -or $rows[11].Status -ne 'Unknown' -or $rows[12].Value -ne 'CPU Package 45 °C'){throw 'False device inference'}
    if($rows[3].Value -cne $(if($english){'Hypervisor active'}else{'Hypervisor aktiv'})){throw 'Invalid localization'}
}
if((Get-TGFFirmwareReport -Id 'TGF-BIOS-015').Value -ne 'Vendor · Board'){throw 'Board fallback failed'}
if((Invoke-TGFProbe $items[0]).State.Value.Id -ne $items[0].Id){throw 'Inactive diagnostic'}
foreach($item in $items){
    if($item.ApplyCommand -cne ('Get-TGFFirmwareReport -Id '+$item.Id)){throw 'Report binding is missing'}
    $dry=Invoke-TGFApplyCore $item -DryRun
    if($item.Quality.Blocked){if($dry.Success -or $dry.Reason -cne 'Blocked'){throw 'Blocked firmware action'};continue}
    if(!$dry.Success -or !$dry.DryRun -or !$dry.ReadOnly -or $dry.Changed -or (Invoke-TGFApplyCore $item).Reason -ne 'ReadOnly'){throw 'Firmware is a write target'}
}
$ok=Show-TGFHardwareDoctor -SelfTest -FirmwareId TGF-BIOS-001
if(!$ok.Success){throw 'Firmware window missing'}
'PASS 15 DE/EN firmware items, hardware evidence and unavailable sensors'
