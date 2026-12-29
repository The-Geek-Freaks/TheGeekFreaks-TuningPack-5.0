#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\NetworkLab.ps1')
$comparison=Compare-TGFNetworkLabLatency -Idle @{Success=$true;Target='example.test';MedianMs=10;P95Ms=15} -Loaded @{Success=$true;Target='example.test';MedianMs=28;P95Ms=50}
if($comparison.MedianIncreaseMs -ne 18){throw 'Latency comparison failed'}
try {Compare-TGFNetworkLabLatency -Idle @{Success=$true;Target='a'} -Loaded @{Success=$true;Target='b'};throw 'Different targets accepted'} catch {if($_.Exception.Message -eq 'Different targets accepted'){throw}}
try {Get-TGFNetworkLabMtu -Target 'example.test';throw 'DNS target accepted by IPv4 MTU'} catch {if($_.Exception.Message -eq 'DNS target accepted by IPv4 MTU'){throw}}
try {Invoke-TGFNetworkLabThroughput -Server 'server -p 123';throw 'Unsafe server accepted'} catch {if($_.Exception.Message -eq 'Unsafe server accepted'){throw}}
function Test-TGFNetworkLabAdmin {$true}
function Test-Path {param($LiteralPath,$PathType) $true}
$script:qosCreate=$null; $script:qosRemove=$null
function New-NetQosPolicy {param($Name,$AppPathNameMatchCondition,$ThrottleRateActionBitsPerSecond,$PolicyStore,$ErrorAction) $script:qosCreate=@{Name=$Name;Program=$AppPathNameMatchCondition;Rate=$ThrottleRateActionBitsPerSecond;Store=$PolicyStore}}
function Remove-NetQosPolicy {param($Name,$PolicyStore,$Confirm,$ErrorAction) $script:qosRemove=@{Name=$Name;Store=$PolicyStore}}
$q=New-TGFNetworkLabQos -Program 'C:\Fake\tool.exe' -BitsPerSecond 1000000
if(-not $q.Success -or $script:qosCreate.Store -ne 'ActiveStore' -or $script:qosCreate.Rate -ne 1000000){throw 'QoS creation contract failed'}
Remove-TGFNetworkLabQos -Name $q.Name | Out-Null
if($script:qosRemove.Store -ne 'ActiveStore' -or $script:qosRemove.Name -ne $q.Name){throw 'QoS cleanup contract failed'}
try {Remove-TGFNetworkLabQos -Name 'foreign';throw 'Foreign policy accepted'} catch {if($_.Exception.Message -eq 'Foreign policy accepted'){throw}}
$script:guid=[guid]'7b3ff4eb-b3d0-41bd-b0ff-52c2643b568e';$script:operations=@()
function Get-NetAdapter {param($InterfaceIndex,$ErrorAction) [pscustomobject]@{InterfaceGuid=$script:guid;ifIndex=12;Name='Fixture'} }
function Get-DnsClientServerAddress {param($InterfaceIndex,$AddressFamily,$ErrorAction) if($AddressFamily){[pscustomobject]@{AddressFamily=$AddressFamily}}else{@([pscustomobject]@{AddressFamily=2;ServerAddresses=@('192.0.2.1')},[pscustomobject]@{AddressFamily=23;ServerAddresses=@('2001:db8::1')})}}
function Get-NetIPInterface {param($InterfaceIndex,$ErrorAction) @([pscustomobject]@{AddressFamily='IPv4';NlMtu=1500;Dhcp='Enabled'},[pscustomobject]@{AddressFamily='IPv6';NlMtu=1400;Dhcp='Enabled'})}
function Get-ItemProperty {param($LiteralPath,$ErrorAction) if($LiteralPath -match 'Tcpip6'){[pscustomobject]@{NameServer=''}} else {[pscustomobject]@{NameServer='192.0.2.1'}}}
function Set-Content {param($LiteralPath,$Encoding,[Parameter(ValueFromPipeline)]$Value) process {$script:savedJson=$Value}}
try {Set-TGFNetworkLabDnsAutomatic -InterfaceIndex 12 -BackupPath 'C:\fake.json'; throw 'Existing backup was overwritten'} catch {if($_.Exception.Message -eq 'Existing backup was overwritten'){throw}}
$snapshot=Export-TGFNetworkLabSettings -InterfaceIndex 12 -Path 'C:\fake.json'
if($snapshot.DnsSources.Tcpip -ne 'Manual' -or $snapshot.DnsSources.Tcpip6 -ne 'Automatic' -or -not $script:savedJson){throw 'Snapshot DNS source failed'}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:savedJson}
function Set-DnsClientServerAddress {param($InputObject,$InterfaceIndex,$ServerAddresses,[switch]$ResetServerAddresses,$ErrorAction) $script:operations+=@{Family=$InputObject.AddressFamily;Reset=[bool]$ResetServerAddresses;Servers=$ServerAddresses} }
function Set-NetIPInterface {param($InterfaceIndex,$AddressFamily,$NlMtuBytes,$ErrorAction) $script:operations+=@{Family=$AddressFamily;MTU=$NlMtuBytes} }
$restore=Restore-TGFNetworkLabSettings -Path 'C:\fake.json'
if(-not $restore.Success -or $script:operations.Count -ne 4 -or $script:operations[0].Family -ne 'IPv4' -or $script:operations[0].Servers[0] -ne '192.0.2.1' -or -not $script:operations[1].Reset -or $script:operations[3].MTU -ne 1400){throw 'Restore contract failed'}

function Get-NetAdapter {param($InterfaceIndex,$ErrorAction) [pscustomobject]@{Name='Fixture';ifIndex=$InterfaceIndex;Status='Up'}}
function Get-NetAdapterAdvancedProperty {param($Name,$ErrorAction) [pscustomobject]@{DisplayName='Moderation';RegistryKeyword='*InterruptModeration';DisplayValue='Enabled'}}
function Get-NetAdapterRss {param($Name,$ErrorAction) [pscustomobject]@{Enabled=$true}}
function Get-NetTCPSetting {param($SettingName,$ErrorAction) [pscustomobject]@{AutoTuningLevelLocal='Normal'}}
$detail=Get-TGFNetworkLabAdapterDetails -InterfaceIndex 12
if(-not $detail.Success -or $detail.Properties.Count -ne 1 -or $detail.RSS -ne 'True' -or $detail.TcpAutoTuning -ne 'Normal'){throw 'Adapter detail contract failed'}
function Get-NetAdapterRss {throw 'unavailable'}
function Get-NetTCPSetting {throw 'unavailable'}
$detail=Get-TGFNetworkLabAdapterDetails -InterfaceIndex 12
if($detail.RSS -ne 'Unbekannt' -or $detail.TcpAutoTuning -ne 'Unbekannt'){throw 'Unavailable must remain unknown'}

. (Join-Path $PSScriptRoot '..\src\gui\NetworkLab.ps1')
$adapters=@(
 [pscustomobject]@{ifIndex=5;Name='Ethernet';Status='Up';HardwareInterface=$true;InterfaceDescription='PCI Ethernet'},
 [pscustomobject]@{ifIndex=6;Name='VPN';Status='Up';HardwareInterface=$false;InterfaceDescription='Tailscale'},
 [pscustomobject]@{ifIndex=7;Name='Offline';Status='Disconnected';HardwareInterface=$true;InterfaceDescription='Ethernet'}
)
$routes=@([pscustomobject]@{InterfaceIndex=6;RouteMetric=1;InterfaceMetric=1},[pscustomobject]@{InterfaceIndex=5;RouteMetric=10;InterfaceMetric=5})
$choice=ConvertTo-TGFNetworkAdapterChoices -Adapters $adapters -Routes $routes
if($choice.Items.Count -ne 3 -or $choice.Preferred -ne 5 -or $choice.Items[0].Label -notmatch 'Ethernet.*Up.*Index 5' -or -not $choice.Items[1].Virtual){throw 'Adapter display or default-route selection failed'}
$ambiguous=@($adapters)+@([pscustomobject]@{ifIndex=8;Name='Second';Status='Up';HardwareInterface=$true;InterfaceDescription='Ethernet'})
$sameRoutes=@($routes)+@([pscustomobject]@{InterfaceIndex=8;RouteMetric=10;InterfaceMetric=5})
if((ConvertTo-TGFNetworkAdapterChoices -Adapters $ambiguous -Routes $sameRoutes).Preferred -ne 0){throw 'Ambiguous routes were silently selected'}
$single=ConvertTo-TGFNetworkAdapterChoices -Adapters @($adapters[0]) -Routes @()
if($single.Preferred -ne 5){throw 'Single active physical adapter was not suggested'}
$gui=Show-TGFNetworkLab -SelfTest
if(-not $gui.Success -or -not $gui.Window.FindName('AdapterPicker') -or -not $gui.Window.FindName('AdapterIndex') -or -not $gui.Window.FindName('AdapterRefresh')){throw 'WPF markup failed'}
$gui.Window.Close()
$guiPath=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\src\gui\NetworkLab.ps1'))
$guiSource=[IO.File]::ReadAllText($guiPath).Replace('$PSScriptRoot',("'"+[IO.Path]::GetDirectoryName($guiPath)+"'"))
$auto='$window.Add_ContentRendered({if(-not $state.AdapterInitialized -and -not $state.Job){& $run ''AdapterList'' @{}}})'
if(-not $guiSource.Contains($auto)){throw 'Startup seam missing'}
$guiSource=$guiSource.Replace($auto,'$null=0')
$probe=@'
    $probeTimer=[Windows.Threading.DispatcherTimer]::new();$probeTimer.Interval=[TimeSpan]::FromMilliseconds(100)
    $probeTimer.Add_Tick({
        $probeTimer.Stop()
        try {
            $controls.AdapterPicker.ItemsSource=@([pscustomobject]@{Index=0;Label='Manuell'},[pscustomobject]@{Index=5;Label='Ethernet'},[pscustomobject]@{Index=8;Label='Zweiter Adapter'})
            $controls.AdapterPicker.SelectedValue=5
            $state.AdvisorTicket=@{Success=$true;Stamp='old';CanApply=$true};$controls.AdvisorApply.IsEnabled=$true;$state.Last=@{Old=$true}
            $controls.AdapterPicker.SelectedValue=8
            if($state.AdvisorTicket -or $controls.AdvisorApply.IsEnabled -or $state.Last){throw 'Adapterwechsel behielt Bestätigung'}
            if((& $getAdapterIndex) -ne 8){throw 'Auswahl nicht übernommen'}
            $controls.AdapterPicker.SelectedValue=0;$controls.AdapterIndex.Text='12'
            if((& $getAdapterIndex) -ne 12){throw 'Manueller Index nicht übernommen'}
            $state.AdvisorTicket=@{Success=$true;Stamp='old'};$controls.AdapterIndex.Text='13'
            if($state.AdvisorTicket){throw 'Manuelle Änderung behielt Bestätigung'}
            $controls.AdapterPicker.SelectedValue=5
            if($controls.AdapterIndex.IsEnabled){throw 'Manueller Index bei aktiver Auswahl editierbar'}
            $state.AdvisorTicket=@{Success=$true;Stamp='old';CanApply=$true};$controls.AdvisorApply.IsEnabled=$true
            $controls.Workflows.SelectedIndex=1
            if($state.AdvisorTicket -or $controls.AdvisorApply.IsEnabled){throw 'Bereichswechsel behielt Bestätigung'}
            if($controls.Workflows.Items.Count -ne 4 -or !$controls.DnsTarget.Text -or $controls.IperfServer.Text){throw 'Ungeeignete Vorgaben der Messbereiche'}
            $global:TGFNetworkUiTest='PASS'
        } catch { $global:TGFNetworkUiTest=$_.Exception.Message } finally {$window.Close()}
    }.GetNewClosure())
    $probeTimer.Start()
    $window.ShowActivated=$false;$window.ShowInTaskbar=$false;$window.Opacity=0
    $window.ShowDialog() | Out-Null
'@
$needle='$window.ShowDialog() | Out-Null'
if(-not $guiSource.Contains($needle)){throw 'UI test seam missing'}
$guiSource=$guiSource.Replace($needle,$probe)
. ([scriptblock]::Create($guiSource))
$global:TGFNetworkUiTest='not run'
try {Show-TGFNetworkLab;if($global:TGFNetworkUiTest -cne 'PASS'){throw "Adapter UI behavior: $global:TGFNetworkUiTest"}} finally {Remove-Variable -Name TGFNetworkUiTest -Scope Global -ErrorAction SilentlyContinue}
'PASS mocked latency, safeguards, QoS, DNS/MTU backup/restore, and WPF in memory'
