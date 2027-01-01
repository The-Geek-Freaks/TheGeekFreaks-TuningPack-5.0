# Windows can report firmware and inventory facts. Only a hardware sensor may supply a CPU temperature.
function Get-TGFInstalledFirmware {
    if(!('TGF.FirmwareMode' -as [type])){
        Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace TGF { public static class FirmwareMode {
 [DllImport("kernel32.dll",SetLastError=true)]
 public static extern bool GetFirmwareType(out uint mode);
} }
'@ -ErrorAction Stop
    }
    [uint32]$mode=0
    if([TGF.FirmwareMode]::GetFirmwareType([ref]$mode)){
        switch($mode){1 {'BIOS'} 2 {'UEFI'}}
    }
}
function Get-TGFFirmwareFacts {
    [CmdletBinding()]param([object[]]$HardwareRows=@(),[switch]$English,[string]$OnlyId)
    function Get-TGFFirmwareText([string]$de,[string]$en){if($English){$en}else{$de}}
    function Format-TGFFirmwareFlag($value){
        if($value -is [bool]){if($value){Get-TGFFirmwareText 'Ein' 'On'}else{Get-TGFFirmwareText 'Aus' 'Off'}}
    }
    function New-TGFFirmwareRow([int]$index,[string]$name,[string]$help,[scriptblock]$read){
        $id='TGF-BIOS-{0:000}' -f $index
        if($OnlyId -and $id -cne $OnlyId){return}
        $value=try{[string](& $read)}catch{''}
        $ok=![string]::IsNullOrWhiteSpace($value)
        [pscustomobject]@{
            Id=$id;Section='BIOS / UEFI';Title=$name;Detail=$help
            Status=$(if($ok){'Info'}else{'Unknown'})
            Value=$(if($ok){$value}else{Get-TGFFirmwareText 'Nicht gemeldet' 'Not reported'})
        }
    }
    New-TGFFirmwareRow 1 'BIOS / UEFI' (Get-TGFFirmwareText 'Version und Freigabedatum aus SMBIOS. Vor einem Update Modell und Board-Revision abgleichen.' 'SMBIOS version and release date. Check the exact model and board revision before updating.') {
        $b=Get-CimInstance Win32_BIOS -Property Manufacturer,SMBIOSBIOSVersion,ReleaseDate -OperationTimeoutSec 4 -ErrorAction Stop
        if($b.SMBIOSBIOSVersion){
            $parts=@($b.Manufacturer,$b.SMBIOSBIOSVersion)
            if($b.ReleaseDate -is [datetime]){$parts+=$b.ReleaseDate.ToString('yyyy-MM-dd')}
            ($parts|Where-Object {$_}) -join ' · '
        }
    }
    New-TGFFirmwareRow 2 'Secure Boot' (Get-TGFFirmwareText 'Windows meldet den Zustand des sicheren Starts. Bei fehlenden Rechten kann die Abfrage leer bleiben.' 'Windows reports the Secure Boot state. The query may require administrator privileges.') {
        try{Format-TGFFirmwareFlag (SecureBoot\Confirm-SecureBootUEFI -ErrorAction Stop)}catch{
            $s=Get-ItemPropertyValue -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -Name UEFISecureBootEnabled -ErrorAction Stop
            if($s -is [int] -and $s -in 0,1){Format-TGFFirmwareFlag ([bool]$s)}
        }
    }
    New-TGFFirmwareRow 3 'TPM' (Get-TGFFirmwareText 'Windows prüft, ob ein TPM vorhanden und einsatzbereit ist. Schlüssel und Besitzerdaten werden nicht angezeigt.' 'Windows reports whether a TPM is present and ready. Keys and ownership data are omitted.') {
        $t=TrustedPlatformModule\Get-Tpm -ErrorAction Stop
        if($t.TpmPresent -is [bool]){
            if(!$t.TpmPresent){Get-TGFFirmwareText 'Kein TPM erkannt' 'No TPM detected'}
            elseif($t.TpmReady){Get-TGFFirmwareText 'Vorhanden und bereit' 'Present and ready'}
            else{Get-TGFFirmwareText 'Vorhanden, Bereitschaft prüfen' 'Present, check readiness'}
        }
    }
    New-TGFFirmwareRow 4 (Get-TGFFirmwareText 'Virtualisierung' 'Virtualization') (Get-TGFFirmwareText 'Ein aktiver Hypervisor kann die Angaben der Host-Firmware im Gast verdecken.' 'An active hypervisor can mask the host firmware settings inside a guest.') {
        $system=Get-CimInstance Win32_ComputerSystem -Property HypervisorPresent -OperationTimeoutSec 4 -ErrorAction Stop
        if($system.HypervisorPresent){Get-TGFFirmwareText 'Hypervisor aktiv' 'Hypervisor active'}
        else{(@(Get-CimInstance Win32_Processor -Property VirtualizationFirmwareEnabled -OperationTimeoutSec 4 -ErrorAction Stop | ForEach-Object {Format-TGFFirmwareFlag $_.VirtualizationFirmwareEnabled})) -join ' / '}
    }
    New-TGFFirmwareRow 5 'Resizable BAR' (Get-TGFFirmwareText 'Prüfe die BAR-Angabe in der Geräteinformation des Grafiktreibers. Modell, VRAM-Größe und PCIe-Generation belegen die Aktivierung nicht.' 'Check the BAR status in the graphics driver information. The GPU name, VRAM size and PCIe generation cannot confirm activation.') {}
    New-TGFFirmwareRow 6 (Get-TGFFirmwareText 'Startmodus' 'Boot mode') (Get-TGFFirmwareText 'Von Windows für diesen Start erkannt. Ein Wechsel zwischen BIOS und UEFI kann das System am Start hindern.' 'Windows reports the current boot mode. Changing between BIOS and UEFI can prevent startup.') {Get-TGFInstalledFirmware}
    New-TGFFirmwareRow 7 'RAM · XMP / EXPO' (Get-TGFFirmwareText 'Konfigurierte Werte aus SMBIOS je Speichermodul. Ob XMP oder EXPO aktiv ist, zeigt das UEFI.' 'Configured SMBIOS speed per memory module. Check UEFI to see whether XMP or EXPO is enabled.') {
        (@(Get-CimInstance Win32_PhysicalMemory -Property ConfiguredClockSpeed -OperationTimeoutSec 4 -ErrorAction Stop|Where-Object {$_.ConfiguredClockSpeed -gt 0 -and $_.ConfiguredClockSpeed -lt 65535}|ForEach-Object {[string]$_.ConfiguredClockSpeed})) -join ' / '
    }
    New-TGFFirmwareRow 8 (Get-TGFFirmwareText 'Windows-Energieplan' 'Windows power plan') (Get-TGFFirmwareText 'Das ist der aktive Windows-Plan. Separate Leistungsprofile der Firmware können zusätzlich gelten.' 'The current Windows plan. The firmware may impose additional limits.') {
        (Get-CimInstance -Namespace root\cimv2\power -ClassName Win32_PowerPlan -Filter 'IsActive = TRUE' -OperationTimeoutSec 4 -ErrorAction Stop).ElementName
    }
    New-TGFFirmwareRow 9 (Get-TGFFirmwareText 'Windows-Schnellstart' 'Windows Fast Startup') (Get-TGFFirmwareText 'Windows-Vorgabe für hybrides Herunterfahren. Fast Boot im UEFI ist davon unabhängig.' 'Windows preference for hybrid shutdown. The UEFI Fast Boot option is separate.') {
        $fast=Get-ItemPropertyValue -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name HiberbootEnabled -ErrorAction Stop
        if($fast -is [int] -and $fast -in 0,1){Format-TGFFirmwareFlag ([bool]$fast)}
    }
    New-TGFFirmwareRow 10 (Get-TGFFirmwareText 'Speichercontroller' 'Storage controllers') (Get-TGFFirmwareText 'Treiberbezeichnungen der erkannten Speichercontroller. Die SATA- oder RAID-Einstellung im UEFI kann davon abweichen.' 'Detected storage controller names. The SATA or RAID setting in UEFI may differ.') {
        (@(Get-CimInstance Win32_PnPEntity -Filter "PNPClass='HDC' OR PNPClass='SCSIAdapter'" -Property Name -OperationTimeoutSec 4 -ErrorAction Stop|ForEach-Object Name|Sort-Object -Unique)) -join ' · '
    }
    New-TGFFirmwareRow 11 (Get-TGFFirmwareText 'Laufwerke · Bus' 'Drive buses') (Get-TGFFirmwareText 'Windows kann hinter einem RAID- oder VM-Controller einen virtuellen Bus melden.' 'A RAID or VM controller can expose a virtual bus instead of the physical drive interface.') {
        (@(Get-PhysicalDisk -ErrorAction Stop|ForEach-Object {"$($_.FriendlyName) [$($_.BusType)]"})) -join ' · '
    }
    New-TGFFirmwareRow 12 'PCIe · GPU' (Get-TGFFirmwareText 'Aktueller Link aus der Treibertelemetrie. Im Leerlauf kann die Verbindung langsamer sein.' 'Current link from driver telemetry. Link speed can drop at idle.') {
        (@($HardwareRows|Where-Object {$_.Section -eq 'GPU' -and $_.Value -match 'PCIe Gen [0-9]+ x[0-9]+'}|ForEach-Object {[regex]::Match($_.Value,'PCIe Gen [0-9]+ x[0-9]+').Value})) -join ' · '
    }
    New-TGFFirmwareRow 13 (Get-TGFFirmwareText 'CPU-Temperatur' 'CPU temperature') (Get-TGFFirmwareText 'Nur CPU-Sensoren eines laufenden Hardwaremonitors. ACPI-Zonen können andere Bauteile messen.' 'Only CPU sensors from a running hardware monitor. ACPI thermal zones may belong to other components.') {
        (@($HardwareRows|Where-Object {$_.Section -eq 'CPU' -and $_.Title -like 'Sensor: *' -and $_.Value -like '* °C'}|ForEach-Object {$_.Title.Substring(8)+' '+$_.Value})) -join ' · '
    }
    New-TGFFirmwareRow 14 'Spread Spectrum' (Get-TGFFirmwareText 'Eine Momentaufnahme des CPU-Takts gibt keinen Aufschluss über die Taktspreizung. Prüfe bei Bedarf das Board-Handbuch.' 'An instantaneous CPU clock does not identify clock spreading. Consult the board manual for this option.') {}
    New-TGFFirmwareRow 15 (Get-TGFFirmwareText 'Mainboard' 'Motherboard') (Get-TGFFirmwareText 'Hersteller, Modell und Revision aus Windows. Eine VM kann eigene Modellnamen liefern.' 'Vendor, model and revision reported by Windows. A VM may report virtual hardware.') {
        $board=Get-CimInstance Win32_BaseBoard -Property Manufacturer,Product,Version -OperationTimeoutSec 4 -ErrorAction Stop|Select-Object -First 1
        (@($board.Manufacturer,$board.Product,$board.Version)|Where-Object {$_ -and $_ -notmatch '^(Default string|To be filled by O\.E\.M\.|Not Specified)$'}) -join ' · '
    }
}

function Get-TGFFirmwareReport {
    [CmdletBinding()]param([Parameter(Mandatory)][ValidatePattern('\ATGF-BIOS-0(0[1-9]|1[0-5])\z')][string]$Id)
    $data=@()
    if($Id -in 'TGF-BIOS-012','TGF-BIOS-013'){
        . (Join-Path $PSScriptRoot 'HardwareDoctor.ps1')
        $data=@(Get-TGFHardwareDoctor)
    }
    $english=('TgfLanguage' -as [type]) -and [TgfLanguage]::English
    Get-TGFFirmwareFacts -HardwareRows $data -OnlyId $Id.ToUpperInvariant() -English:$english
}
