#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AdvancedTools.ps1')
$script:writes=0;$script:client=$false
function Get-CimInstance {param($ClassName,$ErrorAction) [pscustomobject]@{ProductType=if($script:client){1}else{3}}}
function Get-NetAdapter {param($Name,$EA) [pscustomobject]@{Name=$Name;HardwareInterface=$true;Status='Up';InterfaceDescription='Ethernet'}}
function Get-WindowsOptionalFeature {param([switch]$Online,$FeatureName,$EA) [pscustomobject]@{State='Enabled'}}
function Get-Command {param($Name,$EA) if($Name -in @('New-NetLbfoTeam','Get-NetLbfoTeam','Get-VMSwitch','New-VMSwitch','Set-VMSwitchTeam')){return [pscustomobject]@{Name=$Name}}}
function Get-NetLbfoTeam {param($Name,$EA) $null}
function Get-VMSwitch {param($Name,$EA) if($script:created){[pscustomobject]@{EmbeddedTeamingEnabled=$true}}}
function New-NetLbfoTeam {param($Name,$TeamMembers,$TeamingMode,$LoadBalancingAlgorithm,[switch]$Confirm) $script:writes++}
function New-VMSwitch {param($Name,$NetAdapterName,$EnableEmbeddedTeaming,$AllowManagementOS,$EA) $script:writes++;$script:created=$true}
function Set-VMSwitchTeam {param($Name,$LoadBalancingAlgorithm,$EA) $script:balancing=$LoadBalancingAlgorithm}
function Get-VMSwitchTeam {param($Name,$EA) [pscustomobject]@{LoadBalancingAlgorithm=$script:balancing}}
$a=New-TGFNICTeam -TeamName Test -Members @('A','B') -DryRun
if(-not $a.Success -or $a.Method -ne 'LBFO' -or $script:writes){throw 'LBFO preview'}
$a=New-TGFNICTeam -TeamName Test -Members @('A','B') -UseHyperVSET -Mode LACP -DryRun
if($a.Success -or $script:writes){throw 'SET wrongly accepts LACP'}
$a=New-TGFNICTeam -TeamName Test -Members @('A','A') -DryRun
if($a.Success -or $script:writes){throw 'Duplicate adapter accepted'}
$script:client=$true;$a=New-TGFNICTeam -TeamName Test -Members @('A','B') -DryRun
if((Enable-TGFNICBondingLBFO -Force).Success){throw 'Client cmdlets misidentified as local LBFO'}
if($a.Success -or $script:writes){throw 'Client LBFO accepted'}
$script:client=$false;$a=New-TGFNICTeam -TeamName Test -Members @('A','B')
if($a.Success -or $script:writes){throw 'Unconfirmed mutation'}
$a=New-TGFNICTeam -TeamName Test -Members @('A','B') -UseHyperVSET -Mode SwitchIndependent -LoadBalancing HyperVPort -DryRun
if(-not $a.Success -or $script:writes -or $a.Message -notmatch 'HyperVPort'){throw 'SET preview failed'}
$a=New-TGFNICTeam -TeamName Test -Members @('A','B') -UseHyperVSET -Mode SwitchIndependent -LoadBalancing HyperVPort -Confirmed
if($a.Success -or $script:writes -ne 0 -or $a.Message -notmatch 'gesperrt'){throw 'Unrecoverable SET mutation allowed'}
$a=New-TGFNICTeam -TeamName Test -Members @('A','B') -Confirmed
if($a.Success -or $script:writes -ne 0 -or $a.Message -notmatch 'gesperrt'){throw 'Unrecoverable LBFO mutation allowed'}
$a=Remove-TGFNICTeam -TeamName Test -Force
if($a.Success){throw 'Unconfirmed removal allowed'}
$a=Remove-TGFNICTeam -TeamName Test -Force -Confirmed
if($a.Success -or $a.Message -notmatch 'Eigentumsbeleg'){throw 'Unowned removal allowed'}
'PASS mock-only NIC selection, client LBFO, SET mode and confirmation'

# Lifecycle tests use only in-memory mocks, including the backup ledger.
. (Join-Path $PSScriptRoot '..\src\core\NicTeamRecovery.ps1')
& {
 $script:mockRoute=$false;$script:mockDhcp='Disabled';$script:mockVirtual=$false;$script:mockForeign=$false
 function Get-Command {param($Name,$ErrorAction) if($Name -ne 'Get-VMSwitch'){[pscustomobject]@{Name=$Name}}}
 function Get-CimInstance {param($ClassName,$ErrorAction) [pscustomobject]@{ProductType=3}}
 function Get-NetAdapter {param($Name,$ErrorAction) [pscustomobject]@{Name=$Name;HardwareInterface=(!$script:mockVirtual);Status='Up';InterfaceDescription='Ethernet';InterfaceGuid=if($Name -eq 'A'){'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'}else{'aaaaaaaa-bbbb-cccc-dddd-ffffffffffff'};ifIndex=if($Name -eq 'A'){2}else{3}}}
 function Get-NetAdapterBinding {param($Name,[switch]$IncludeHidden,[switch]$AllBindings,$ErrorAction) [pscustomobject]@{ComponentID='ms_tcpip';Enabled=$true}}
 function Get-NetIPAddress {param($InterfaceIndex,$ErrorAction) @()}
 function Get-NetRoute {param($InterfaceIndex,$ErrorAction) if($script:mockRoute){[pscustomobject]@{DestinationPrefix='0.0.0.0/0'}}}
 function Get-DnsClientServerAddress {param($InterfaceIndex,$ErrorAction) [pscustomobject]@{ServerAddresses=@()}}
 function Get-NetIPInterface {param($InterfaceIndex,$ErrorAction) [pscustomobject]@{Dhcp=$script:mockDhcp}}
 function Get-NetLbfoTeam {param($ErrorAction) if($script:mockForeign){[pscustomobject]@{Name='foreign'}}}
 function Get-NetLbfoTeamMember {param($Team,$ErrorAction) [pscustomobject]@{Name='A'}}
 if(@(Get-TGFNicTeamSnapshot @('A','B')).Count -ne 2){throw 'Empty adapter snapshot failed'}
 foreach($condition in 'mockRoute','mockVirtual','mockForeign'){
  Set-Variable -Name $condition -Scope Script -Value $true;$failed=$false;try{$null=Get-TGFNicTeamSnapshot @('A','B')}catch{$failed=$true};if(-not $failed){throw "Unsafe $condition accepted"};Set-Variable -Name $condition -Scope Script -Value $false
 }
 $script:mockDhcp='Enabled';$failed=$false;try{$null=Get-TGFNicTeamSnapshot @('A','B')}catch{$failed=$true};if(-not $failed){throw 'DHCP adapter accepted'}
}
$script:record=$null;$script:teamCreated=$false;$script:foreign=$false;$script:networkChanged=$false
$script:mockSnapshot=@([pscustomobject]@{Name='A';Guid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';Index=2;Description='Adapter A'},[pscustomobject]@{Name='B';Guid='aaaaaaaa-bbbb-cccc-dddd-ffffffffffff';Index=3;Description='Adapter B'})
function Get-TGFNicTeamSnapshot {param($Members) if($script:foreign){throw 'Adapter besitzt benutzerdefinierte Konfiguration.'};return $script:mockSnapshot}
function Get-TGFNicTeamRecordPath {param($Name) 'mock.json'}
function Test-Path {param($LiteralPath) return [bool]$script:record}
function Read-TGFNicTeamRecord {param($Name) $script:record}
function Write-TGFNicTeamRecord {param($Name,$Record,[switch]$Update) $script:record=$Record}
function Remove-TGFNicTeamRecord {param($Name) $script:record=$null}
function Get-NetLbfoTeam {param($Name,$ErrorAction) if($script:teamCreated){[pscustomobject]@{Name='TGF-Test';TeamingMode='SwitchIndependent';LoadBalancingAlgorithm='Dynamic'}}}
function Get-NetAdapter {param($Name,$ErrorAction) [pscustomobject]@{InterfaceGuid='11111111-2222-3333-4444-555555555555';ifIndex=5}}
function Get-NetLbfoTeamMember {param($Team,$ErrorAction) [pscustomobject]@{Name='A'};[pscustomobject]@{Name='B'}}
function Get-TGFNicTeamMemberState {param($Members) @($Members|ForEach-Object {[pscustomobject]@{Name=$_.Name;Guid=$_.Guid;Bindings=@('ms_tcpip|True')}})}
function Get-TGFNicTeamNetworkState {param($Adapter) [pscustomobject][ordered]@{IPs=@();Routes=@();DNS=@();Interfaces=@($(if($script:networkChanged){'changed'}else{'initial'}))}}
function New-NetLbfoTeam {param($Name,$TeamMembers,$TeamingMode,$LoadBalancingAlgorithm,[switch]$Confirm,$ErrorAction) $script:teamCreated=$true}
function Remove-NetLbfoTeam {param($Name,[switch]$Confirm,$ErrorAction) $script:teamCreated=$false}
$params=@{Name='TGF-Test';Members=@('A','B')}
$p=Invoke-TGFNicTeamLifecycle @params -Action Preview
if(-not $p.Success -or -not $p.CanApply -or -not $p.Stamp){throw "Lifecycle preview failed: $($p.Message)"}
$r=Invoke-TGFNicTeamLifecycle @params -Action Apply -Confirmed -Stamp 'stale';if($r.Success -or $script:record){throw 'Stale lifecycle accepted'}
$r=Invoke-TGFNicTeamLifecycle @params -Action Apply -Confirmed -Stamp $p.Stamp
if(-not $r.Success -or -not $r.Changed -or -not $script:teamCreated -or $script:record.State -ne 'Owned'){throw "Lifecycle apply failed: $($r.Message)"}
$p=Invoke-TGFNicTeamLifecycle @params -Action Preview
if(-not $p.Success -or -not $p.HasBackup){throw "Owned preview failed: $($p.Message)"}
$script:networkChanged=$true;$r=Invoke-TGFNicTeamLifecycle @params -Action Undo -Confirmed -Stamp $p.Stamp
if($r.Success -or -not $script:teamCreated -or -not $script:record){throw 'Changed team configuration was removed'}
$retained=$script:record
$script:networkChanged=$false;$p=Invoke-TGFNicTeamLifecycle @params -Action Preview;$r=Invoke-TGFNicTeamLifecycle @params -Action Undo -Confirmed -Stamp $p.Stamp
if(-not $r.Success -or $script:teamCreated -or $script:record){throw "Lifecycle undo failed: $($r.Message)"}
$script:record=$retained
$recovery=Invoke-TGFNicTeamLifecycle @params -Action Preview
if(!$recovery.Success -or !$recovery.HasBackup){throw 'Missing delayed-readback recovery'}
$wrong=Invoke-TGFNicTeamLifecycle @params -Action Undo -Stamp 'stale' -Confirmed
if($wrong.Success -or !$script:record){throw 'Cleared a stale receipt'}
$finish=Invoke-TGFNicTeamLifecycle @params -Action Undo -Stamp $recovery.Stamp -Confirmed
if(!$finish.Success -or $finish.Changed -or $script:record){throw 'Could not close the verified receipt without a repeated removal'}
$script:foreign=$true;$r=Invoke-TGFNicTeamLifecycle @params -Action Preview;if($r.Success -or $script:record){throw 'Configured adapter accepted'}
'PASS mock LBFO lifecycle preview, guarded apply, changed-team refusal and undo'
