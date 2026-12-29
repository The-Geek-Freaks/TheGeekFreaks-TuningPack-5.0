#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\Diagnostics.ps1')
function Get-CimInstance { param($ClassName,$Filter) switch ($ClassName) {
    'Win32_PnPEntity' {
        [pscustomobject]@{Name='Webcam';ConfigManagerErrorCode=10;Present=$true}
        [pscustomobject]@{Name='Paused';ConfigManagerErrorCode=22;Present=$true}
        [pscustomobject]@{Name='Gone';ConfigManagerErrorCode=45;Present=$false}
    }
    'Win32_OperatingSystem' { [pscustomobject]@{Caption='Windows';BuildNumber='1';TotalVisibleMemorySize=8MB;FreePhysicalMemory=2MB} } 'Win32_LogicalDisk' { [pscustomobject]@{Size=100;FreeSpace=20} } 'Win32_VideoController' { [pscustomobject]@{Name='GPU';DriverVersion='1';CurrentRefreshRate=144} } 'Win32_NetworkAdapterConfiguration' { [pscustomobject]@{DNSServerSearchOrder=@('test');DHCPEnabled=$true} } default { @() } } }
function Get-Partition { param($DriveLetter) [pscustomobject]@{} }
function Get-Volume { process { [pscustomobject]@{HealthStatus='Healthy'} } }
function Get-NetRoute { param($DestinationPrefix) @([pscustomobject]@{InterfaceIndex=1;RouteMetric=1},[pscustomobject]@{InterfaceIndex=2;RouteMetric=10}) }
function Get-NetIPInterface { param($AddressFamily) @([pscustomobject]@{InterfaceIndex=1;InterfaceMetric=100;NlMtu=1400},[pscustomobject]@{InterfaceIndex=2;InterfaceMetric=1;NlMtu=1500}) }
function Get-NetAdapter { param($InterfaceIndex) [pscustomobject]@{HardwareInterface=($InterfaceIndex -eq 2);InterfaceGuid=[guid]'11111111-1111-1111-1111-111111111111'} }
function Test-Path { param($LiteralPath) $false }
function Get-ItemProperty { param($LiteralPath) [pscustomobject]@{} }
function powercfg.exe { $global:LASTEXITCODE=0; 'GUID: 11111111-1111-1111-1111-111111111111 (Ausbalanciert)' }
$items=@(Get-TGFDiagnostics)
function Find-Item($name) { $items | Where-Object Title -eq $name | Select-Object -First 1 }
if ((Find-Item 'DNS-Konfiguration').Value -ne 'Automatisch über DHCP') { throw 'DNS DHCP mode missing' }
if ((Find-Item 'IPv4-MTU').Value -ne '1500 Byte') { throw 'Route and interface metrics were not combined' }
if ((Find-Item 'IPv4-Standardroute').Value -ne 'Physischer Adapter') { throw 'Wrong adapter selected' }
if ((Find-Item 'Bildwiederholrate').Value -ne '144 Hz') { throw 'Refresh rate missing' }
if ((Find-Item 'Aktiver Energiesparplan').Value -ne 'Ausbalanciert') { throw 'Power plan name not extracted' }
if ((Find-Item 'Zustand des Systemvolumes').Status -ne 'OK') { throw 'Healthy volume not reported' }
if ((Find-Item 'Geräte mit Fehlern').Value -ne '1 betroffen' -or (Find-Item 'Geräte mit Fehlern').Detail -notmatch 'Webcam' -or (Find-Item 'Deaktivierte Geräte').Value -ne '1 deaktiviert') { throw 'Disabled or absent devices were misclassified' }
Write-Output 'PASS: combined route metrics, MTU, refresh rate, power plan and volume health'