#Requires -Version 5.1
# In-memory switch, ports and receipts only. The physical-host cmdlets below
# are shadowed in this script. No guest or host network is touched.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\EmbeddedTeaming.ps1')
$script:testSwitch=$null;$script:receipt=$null;$script:attached=$false;$script:different=$false
$script:portList=@([pscustomobject]@{Name='A';Description='Spare port A'},[pscustomobject]@{Name='B';Description='Spare port B'})
$script:algorithm='HyperVPort'
function Get-CimInstance {param($ClassName,$ErrorAction) [pscustomobject]@{ProductType=3}}
function Get-TGFNicTeamSnapshot {param($Members) $script:portList}
function Get-TGFNicTeamMemberState {param($Members) $script:portList}
function Get-NetAdapter {param($Name,$ErrorAction)}
function Get-TGFNicTeamRecordPath {param($Name) 'fixture'}
function Test-Path {param($LiteralPath) return ($null -ne $script:receipt)}
function Write-TGFNicTeamRecord {param($Name,$Record,[switch]$Update) $script:receipt=$Record}
function Read-TGFNicTeamRecord {param($Name,$ExpectedMethod) if($ExpectedMethod -ne 'SET'){throw 'Method mismatch'};return $script:receipt}
function Remove-TGFNicTeamRecord {param($Name) $script:receipt=$null}
function Get-VMSwitch {param($ErrorAction) if($script:testSwitch){return $script:testSwitch}}
function Get-VMNetworkAdapter {param([switch]$All,$ErrorAction) if(!$All){throw 'All ports must be checked'};if($script:attached){[pscustomobject]@{SwitchName='TGF-Set'}}}
function Get-VMSwitchTeam {param($Name,$ErrorAction)
 [pscustomobject]@{TeamingMode='SwitchIndependent';LoadBalancingAlgorithm=$script:algorithm;NetAdapterInterfaceDescription=$script:portList.Description}
}
function Get-VMSwitchExtension {param($VMSwitch,$ErrorAction) [pscustomobject]@{Id='test-filter';Enabled=$script:different}}
function New-VMSwitch {param($Name,$NetAdapterName,$AllowManagementOS,$EnableEmbeddedTeaming,$Notes,$ErrorAction)
 if($script:testSwitch -or $AllowManagementOS -ne $false -or !$EnableEmbeddedTeaming -or ($NetAdapterName -join ',') -cne 'A,B'){throw 'Unexpected request'}
 $script:testSwitch=[pscustomobject]@{Name=$Name;Id=[guid]::NewGuid();Notes=$Notes;SwitchType='External';EmbeddedTeamingEnabled=$true;AllowManagementOS=$false}
 return $script:testSwitch
}
function Set-VMSwitchTeam {param($VMSwitch,$NetAdapterName,$LoadBalancingAlgorithm,$Confirm,$ErrorAction)
 if(($NetAdapterName -join ',') -cne 'A,B' -or $VMSwitch.Id -ne $script:testSwitch.Id){throw 'Ambiguous switch selector'}
 $script:algorithm=$LoadBalancingAlgorithm
}
function Remove-VMSwitch {param($VMSwitch,$Confirm,[switch]$Force,$ErrorAction)
 if(!$Force -or $VMSwitch.Id -ne $script:testSwitch.Id -or $script:attached -or $script:different){throw 'Unsafe or interactive removal'}
 $script:testSwitch=$null
}
$p=@{Name='TGF-Set';Members=@('A','B');Algorithm='Dynamic'}
$review=Invoke-TGFSetLifecycle @p
if(!$review.CanApply -or $script:testSwitch){throw ('Preview '+$review.Message)}
if((Invoke-TGFSetLifecycle @p -Action Apply -Stamp $review.Stamp).Success -or $script:testSwitch){throw 'Unconfirmed setup'}
$apply=Invoke-TGFSetLifecycle @p -Action Apply -Stamp $review.Stamp -Confirmed
if(!$apply.Success -or $script:algorithm -ne 'Dynamic' -or $script:receipt.State -ne 'Owned'){throw ('Apply '+$apply.Message)}
$undo=Invoke-TGFSetLifecycle @p
if(!$undo.Success -or !$undo.HasBackup){throw 'Owned preview'}
foreach($change in 'attached','different'){
 Set-Variable -Name $change -Scope Script -Value $true
 $denied=Invoke-TGFSetLifecycle @p -Action Undo -Stamp $undo.Stamp -Confirmed
 if($denied.Success -or $denied.Changed -or !$script:testSwitch -or !$script:receipt){throw ('Ownership guard '+$change)}
 Set-Variable -Name $change -Scope Script -Value $false
}
$finish=Invoke-TGFSetLifecycle @p -Action Undo -Stamp $undo.Stamp -Confirmed
if(!$finish.Success -or $script:receipt -or $script:testSwitch){throw ('Undo '+$finish.Message)}
'PASS switch identity, virtual machine attachment, extension drift, apply and exact removal'
