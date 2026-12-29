#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AdapterAdvisor.ps1')
$props=@([pscustomobject]@{RegistryKeyword='*InterruptModeration';DisplayName='Interrupt Moderation';DisplayValue='Enabled';RegistryValue=@('1');ValidDisplayValues=@('Disabled','Enabled');ValidRegistryValues=@('0','1')})
$p=@(Get-TGFAdapterProposal $props 'latency')
if($p.Count -ne 1 -or $p[0].Current -cne '1' -or $p[0].Proposed -cne '0'){throw 'Driver choice mapping failed'}
$bad=@([pscustomobject]@{RegistryKeyword='*InterruptModeration';DisplayName='test';RegistryValue=@('1');ValidDisplayValues=@('Enabled');ValidRegistryValues=@('0','1')})
if(@(Get-TGFAdapterProposal $bad 'latency').Count){throw 'Ambiguous driver choices accepted'}
if((Get-TGFAdapterFamily 'Realtek adapter' 'PCI\VEN_10EC&DEV_8125&SUBSYS_0000') -cne 'Realtek RTL8125 (PCIe)'){throw 'PCI family failed'}
if((Get-TGFAdapterFamily 'Intel I226-V' 'PCI\VEN_8086&DEV_125C') -cne 'Intel I226'){throw 'Intel family failed'}
if((Get-TGFAdapterProfiles).Count -lt 20){throw 'Expanded profiles missing'}
foreach($case in @(
 @{Pnp='PCI\VEN_8086&DEV_1533&X';Family='Intel I210';Profile='intel1'},
 @{Pnp='PCI\VEN_8086&DEV_10FB&X';Family='Intel 82599';Profile='intel10'},
 @{Pnp='PCI\VEN_10EC&DEV_8168&X';Family='Realtek RTL8168 (PCIe)';Profile='realtek1'},
 @{Pnp='PCI\VEN_10EC&DEV_8126&X';Family='Realtek RTL8126 (PCIe)';Profile='realtek5'},
 @{Pnp='USB\VID_0BDA&PID_8153&X';Family='Realtek RTL8153 (USB)';Profile='realtekusb1'},
 @{Pnp='USB\VID_0BDA&PID_8157&X';Family='Realtek RTL8157 (USB)';Profile='realtekusb5'},
 @{Pnp='PCI\VEN_1D6A&DEV_0001';Family='Marvell / Aquantia PCIe · Familie nicht eindeutig';Profile='marvell'},
 @{Pnp='PCI\VEN_14E4&DEV_0001';Family='Broadcom PCIe · Familie nicht eindeutig';Profile='broadcom'},
 @{Pnp='PCI\VEN_15B3&DEV_0001';Family='NVIDIA / Mellanox PCIe · Familie nicht eindeutig';Profile='mellanox'}
)){
 $family=Get-TGFAdapterFamily 'Intel I226' $case.Pnp
 if($family -cne $case.Family -or -not (Test-TGFAdapterProfileMatch $case.Profile $family $false) -or (Test-TGFAdapterProfileMatch $case.Profile $family $true)){throw "Incorrect matching $($case.Profile)"}
}
if((Get-TGFAdapterFamily 'Intel I226' 'PCI\VEN_8086&DEV_FFFF') -cne 'Intel PCIe · Familie nicht eindeutig'){throw 'Description falsely identified chipset'}
if(Test-TGFAdapterProfileMatch 'intel25' 'Intel PCIe · Familie nicht eindeutig' $false){throw 'Unidentified Intel accepted as 2.5G'}
if(Test-TGFAdapterProfileMatch 'intel25' 'Realtek RTL8125 (PCIe)' $false){throw 'Vendor mismatch accepted'}
$rsc=@([pscustomobject]@{RegistryKeyword='*RscIPv4';DisplayName='RSC IPv4';DisplayValue='Disabled';RegistryValue=@('0');ValidDisplayValues=@('Disabled','Enabled');ValidRegistryValues=@('0','1')})
if(@(Get-TGFAdapterProposal $rsc 'rsc-on').Count -ne 1 -or @(Get-TGFAdapterProposal $rsc 'rsc-off').Count -ne 1){throw 'RSC proposal missing'}
$rsc[0].ValidRegistryValues=@('1','1');if(@(Get-TGFAdapterProposal $rsc 'rsc-on').Count){throw 'Duplicate driver values accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\NetworkLab.ps1')
$gui=Show-TGFNetworkLab -SelfTest
try { $picker=$gui.Window.FindName('AdvisorProfile');if(-not $gui.Success -or $picker.Items.Count -ne (Get-TGFAdapterProfiles).Count -or @($picker.Items|Where-Object Tag -eq 'realtekusb5').Count -ne 1){throw 'Profile picker incomplete'} } finally {$gui.Window.Close()}
function Get-NetAdapter {param($InterfaceIndex,$ErrorAction) [pscustomobject]@{Name='Test';ifIndex=7;InterfaceGuid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';InterfaceDescription='Intel I226-V';PnPDeviceID='PCI\VEN_8086&DEV_125C';HardwareInterface=$true;NdisPhysicalMedium='802.3';Status='Up';LinkSpeed='1 Gbps';DriverVersion='1.0'}}
function Get-NetAdapterAdvancedProperty {param($Name,$ErrorAction) $props|ForEach-Object {$_|Add-Member -NotePropertyName Name -NotePropertyValue 'Test' -Force -PassThru}}
function Get-NetAdapterStatistics {param($Name,$ErrorAction) [pscustomobject]@{ReceivedPacketErrors=2;OutboundPacketErrors=0}}
$analysis=Get-TGFAdapterAdvisorData -InterfaceIndex 7 -Profile latency
if($analysis.SuggestedProfile -cne 'intel25' -or $analysis.Proposals -isnot [array] -or $analysis.Recommendations -match 'keine eindeutig auswertbaren'){throw 'Incorrect one-option advice'}
$unknown=$props[0].PSObject.Copy()
$unknown.RegistryValue=@('999')
if(@(Get-TGFAdapterProposal @($unknown) 'latency').Count){throw 'Unknown driver state cannot be restored'}
if($analysis.Family -cne 'Intel I226' -or $analysis.RxErrors -ne 2 -or @($analysis.Proposals).Count -ne 1 -or $analysis.Virtual){throw 'Adapter analysis failed'}
function Get-NetAdapter {param($InterfaceIndex,$ErrorAction) [pscustomobject]@{Name='Test';ifIndex=7;InterfaceGuid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';InterfaceDescription='Intel Wi-Fi';PnPDeviceID='PCI\VEN_8086&DEV_125C';HardwareInterface=$true;NdisPhysicalMedium='Wireless';Status='Up';LinkSpeed='1 Gbps';DriverVersion='1.0'}}
$wifi=Get-TGFAdapterAdvisorData -InterfaceIndex 7 -Profile 'intel25'
if(@($wifi.Proposals).Count -or $wifi.Bus -ne 'WLAN'){throw 'Ethernet tweaks offered on Wi-Fi'}
function Get-NetAdapter {param($InterfaceIndex,$ErrorAction) [pscustomobject]@{Name='Test';ifIndex=7;InterfaceGuid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';InterfaceDescription='Virtual Ethernet';PnPDeviceID='PCI\VEN_8086&DEV_125C';HardwareInterface=$false;NdisPhysicalMedium='802.3';Status='Up';LinkSpeed='1 Gbps';DriverVersion='1.0'}}
$virtual=Get-TGFAdapterAdvisorData -InterfaceIndex 7 -Profile 'intel25'
if(@($virtual.Proposals).Count -or -not $virtual.Virtual){throw 'Tweaks offered on virtual adapter'}
$script:value='1';$script:backup=$null;$script:writes=0;$script:guid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
function Get-TGFAdapterAdvisorData {
 param([int]$InterfaceIndex,[string]$Profile)
 $prop=[pscustomobject]@{RegistryKeyword='*InterruptModeration';RegistryValue=@($script:value);ValidRegistryValues=@('0','1');ValidDisplayValues=@('Disabled','Enabled')}
 $row=[pscustomobject]@{Keyword='*InterruptModeration';Name='Interrupt Moderation';Current=$script:value;CurrentLabel=$script:value;Proposed='0';ProposedLabel='Disabled';Risk='CPU-Last möglich'}
 [pscustomobject]@{Guid=$script:guid;Virtual=$false;Driver='1.0';Name='Test';Family='Test';Properties=@($prop);Proposals=@($row)}
}
function Read-TGFAdapterAdvisorBackup([string]$Guid,[string]$Keyword) {$script:backup}
function Save-TGFAdapterAdvisorBackup($Record) {$script:backup=$Record}
function Remove-TGFAdapterAdvisorBackup([string]$Guid,[string]$Keyword) {$script:backup=$null}
function Set-TGFAdapterAdvisorProperty($Property,[string]$Value) {$script:writes++;$script:value=$Value}
function Assert-TGFAdapterAdvisorAdmin {}
$params=@{InterfaceIndex=7;Profile='latency';Keyword='*InterruptModeration'}
$preview=Invoke-TGFAdapterAdvisor @params
if(!$preview.Success -or !$preview.CanApply -or !$preview.Stamp){throw "Preview failed: $($preview.Message)"}
$applied=Invoke-TGFAdapterAdvisor @params -Action Apply -Stamp $preview.Stamp -Confirmed
if(!$applied.Success -or $script:value -cne '0' -or !$script:backup){throw "Apply failed: $($applied.Message)"}
$preview=Invoke-TGFAdapterAdvisor @params
if(!$preview.HasBackup -or $preview.CanApply){throw 'Backup not shown'}
$script:value='other'
$undo=Invoke-TGFAdapterAdvisor @params -Action Undo -Stamp $preview.Stamp -Confirmed
if($undo.Success -or $script:writes -ne 1 -or !$script:backup){throw 'Stale preview accepted'}
$preview=Invoke-TGFAdapterAdvisor @params
$undo=Invoke-TGFAdapterAdvisor @params -Action Undo -Stamp $preview.Stamp -Confirmed
if($undo.Success -or $script:writes -ne 1 -or !$script:backup){throw 'Foreign value overwritten'}
$script:value='0';$preview=Invoke-TGFAdapterAdvisor @params
$undo=Invoke-TGFAdapterAdvisor @params -Action Undo -Stamp $preview.Stamp -Confirmed
if(!$undo.Success -or $script:value -cne '1' -or $script:backup){throw "Undo failed: $($undo.Message)"}
'PASS AdapterAdvisor: driver choices, chip IDs, preview, apply, conflict and undo (mocks)'
