#Requires -Version 5.1
# All adapter and Teredo APIs are mocked. No native network calls.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\ParitySystem.ps1')
. (Join-Path $root 'src\core\ParityNetwork.ps1')
$script:adapters=@(
 [pscustomobject]@{Name='A';InterfaceGuid=[guid]'11111111-1111-1111-1111-111111111111'}
 [pscustomobject]@{Name='B';InterfaceGuid=[guid]'22222222-2222-2222-2222-222222222222'}
)
$script:bindings=@(
 [pscustomobject]@{Name='A';ComponentID='ms_tcpip6';Enabled=$true}
 [pscustomobject]@{Name='A';ComponentID='ms_tcpip';Enabled=$true}
 [pscustomobject]@{Name='B';ComponentID='ms_tcpip6';Enabled=$false}
 [pscustomobject]@{Name='B';ComponentID='ms_tcpip';Enabled=$true}
 [pscustomobject]@{Name='6to4 Adapter';ComponentID='ms_tcpip6';Enabled=$true}
)
$script:disabled=0;$script:enabled=0
function Get-NetAdapter {param([switch]$IncludeHidden,$ErrorAction) $script:adapters;if($IncludeHidden){[pscustomobject]@{Name='6to4 Adapter';InterfaceGuid=[guid]'33333333-3333-3333-3333-333333333333'}}}
function Get-NetAdapterBinding {param([switch]$IncludeHidden,[switch]$AllBindings,$ErrorAction) $script:bindings}
function Get-TGFRequiredPhysicalAdapter {$script:adapters[0]}
function Disable-NetAdapterBinding {param($InputObject,[switch]$Confirm,$ErrorAction) $script:disabled++;$InputObject.Enabled=$false}
function Enable-NetAdapterBinding {param($InputObject,[switch]$Confirm,$ErrorAction) $script:enabled++;$InputObject.Enabled=$true}
function Get-TGFParityIPv6State {@{Exists=$true;Value=32}}
$one=@(Get-TGFParityBindingSnapshot -Scope 'Aktiver Adapter')
$all=@(Get-TGFParityBindingSnapshot -Scope 'Alle Adapter')
if($one.Count -ne 1 -or $all.Count -ne 2 -or $all[1].Enabled){throw 'Scope or prior disabled state failed'}
$p=New-TGFParityNetworkPreview -Key WPFTweaksDisableIPv6 -Scope 'Alle Adapter'
$p2=New-TGFParityNetworkPreview -Key WPFTweaksDisableIPv6 -Scope 'Alle Adapter'
if($p.Token -cne $p2.Token){throw 'Identical adapter previews produced different tokens'}
$decoded=ConvertFrom-TGFParityNetworkToken -Token $p.Token -Key WPFTweaksDisableIPv6 -Scope 'Alle Adapter'
if($decoded.Bindings.Count -ne 2 -or $p.Message -notmatch 'A' -or $p.Message -notmatch 'B'){throw 'Adapter preview incomplete'}
Set-TGFParityBindings -Rows $decoded.Bindings
if($script:bindings[0].Enabled -or $script:disabled -ne 1 -or $script:bindings[2].Enabled){throw 'Binding apply was not exact'}
Set-TGFParityBindings -Rows $decoded.Bindings -Undo
if(-not $script:bindings[0].Enabled -or $script:enabled -ne 1 -or $script:bindings[2].Enabled){throw 'Prior disabled binding was not preserved'}
$script:bindings[1].Enabled=$false;$bad=$false
try{Set-TGFParityBindings -Rows $decoded.Bindings}catch{$bad=$true}
if(-not $bad -or $script:disabled -ne 1){throw 'External binding change overwritten'}
$script:bindings[1].Enabled=$true
$script:bindings[0].Enabled=$false;$bad=$false
try{ConvertFrom-TGFParityNetworkToken -Token $p.Token -Key WPFTweaksDisableIPv6 -Scope 'Alle Adapter'}catch{$bad=$true}
if(-not $bad){throw 'Stale preview accepted'}
$script:bindings[0].Enabled=$true
function Get-NetTeredoConfiguration {param($PolicyStore,$ErrorAction) [pscustomobject]@{Type='Client';ServerName='fixture';RefreshIntervalSeconds=30;ClientPort=0}}
$t=New-TGFParityNetworkPreview -Key WPFTweaksTeredo -Scope 'Komponenten und netsh'
$accepted=ConvertFrom-TGFParityNetworkToken -Token $t.Token -Key WPFTweaksTeredo -Scope 'Komponenten und netsh'
if($accepted.Teredo.Type -ne 'Client'){throw 'Teredo state missing'}
function Get-NetTeredoConfiguration {param($PolicyStore,$ErrorAction) [pscustomobject]@{Type='Client';ServerName='changed';RefreshIntervalSeconds=30;ClientPort=0}}
$bad=$false;try{ConvertFrom-TGFParityNetworkToken -Token $t.Token -Key WPFTweaksTeredo -Scope 'Komponenten und netsh'}catch{$bad=$true}
if(-not $bad){throw 'Teredo change ignored'}
# Exercise the system dispatcher with mocked Registry, snapshot, adapters and netsh.
$script:Config=@{BackupPath='C:\Fake'}
$script:mask=32;$script:stored=$null;$script:registrySaved=$null;$script:teredo='Client';$script:netshCalls=0
function Assert-TGFWriteAccess {}
function Get-TGFParityIPv6State {@{Exists=$true;Value=$script:mask}}
function Test-TGFRegistryPlan {param($Plan) $script:mask -eq $Plan[0].Value}
function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo)
 if($Undo){$script:mask=$script:registrySaved.Value;$script:registrySaved=$null}
 else {$script:registrySaved=@{Path=$Plan[0].Path;Name=$Plan[0].Name;Exists=$true;Kind='DWord';Value=$script:mask};$script:mask=$Plan[0].Value}
}
function Import-Clixml {param($LiteralPath,$ErrorAction) $script:registrySaved}
function Test-Path {param($LiteralPath,$PathType) if($LiteralPath -like '*.clixml'){return [bool]$script:registrySaved};return [bool]$script:stored}
function Write-TGFParitySnapshot {param($Key,$Data) $script:stored=[pscustomobject]$Data}
function Read-TGFParitySnapshot {param($Key) $script:stored}
function Remove-TGFParitySystemSnapshot {param($Key) $script:stored=$null}
function Get-NetTeredoConfiguration {param($PolicyStore,$ErrorAction) [pscustomobject]@{Type=$script:teredo;ServerName='fixture';RefreshInterval=30;ClientPort=0}}
function Set-TGFParityTeredoType {param($Type) $script:netshCalls++;$script:teredo=$Type}
$p=Invoke-TGFParitySystem -Key WPFTweaksDisableIPv6 -Action Preview -Option 'Alle Adapter'
if(-not $p.PreviewToken -or -not $p.Success){throw 'Dispatcher binding preview failed'}
$r=Invoke-TGFParitySystem -Key WPFTweaksDisableIPv6 -Action Apply -Option 'Alle Adapter' -PreviewToken $p.PreviewToken -Confirmed
if(-not $r.Success -or $script:mask -ne 255 -or $script:bindings[0].Enabled -or -not $script:stored){throw 'Dispatcher binding apply failed'}
$r=Invoke-TGFParitySystem -Key WPFTweaksDisableIPv6 -Action Undo -Confirmed
if(-not $r.Success -or $script:mask -ne 32 -or -not $script:bindings[0].Enabled -or $script:bindings[2].Enabled -or $script:stored){throw 'Dispatcher binding recovery failed'}
$p=Invoke-TGFParitySystem -Key WPFTweaksTeredo -Action Preview -Option 'Komponenten und netsh'
$r=Invoke-TGFParitySystem -Key WPFTweaksTeredo -Action Apply -Option 'Komponenten und netsh' -PreviewToken $p.PreviewToken -Confirmed
if(-not $r.Success -or $script:mask -ne 33 -or $script:teredo -ne 'Disabled' -or $script:netshCalls -ne 1){throw 'Dispatcher Teredo apply failed'}
$r=Invoke-TGFParitySystem -Key WPFTweaksTeredo -Action Undo -Confirmed
if(-not $r.Success -or $script:mask -ne 32 -or $script:teredo -ne 'Client' -or $script:netshCalls -ne 2 -or $script:stored){throw 'Dispatcher Teredo recovery failed'}
'PASS isolated adapter scope, exact binding restoration, stale preview, Teredo and dispatcher'