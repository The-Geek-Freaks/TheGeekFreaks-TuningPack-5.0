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
