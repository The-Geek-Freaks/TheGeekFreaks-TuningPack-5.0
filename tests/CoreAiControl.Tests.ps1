#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\CoreAiControl.ps1')
$script:name='MicrosoftWindows.Client.CoreAI_1.0.0.0_x64__cw5n1h2txyewy';$script:disabled=$false;$script:receipt=$null;$script:writes=0;$script:denied=$false;$script:foreign=$false
function Get-TGFCoreAiState {if($script:foreign){throw 'CoreAI-Fremdstatus Tampered ist aktiv.'};[pscustomobject]@{FullName=$script:name;Disabled=$script:disabled}}
function Set-TGFCoreAiDisabled {param($FullName,[bool]$Disabled) $script:writes++;if($script:denied){throw 'Windows denied request'};$script:disabled=$Disabled}
function Get-TGFCoreAiReceipt {$script:receipt}
function Save-TGFCoreAiReceipt($State) {$script:receipt=[pscustomobject]@{Record=[pscustomobject]@{FullName=$State.FullName};Text='fixture'}}
function Lock-TGFCoreAiReceipt([string]$Expected) {if($Expected -cne 'fixture'){throw 'Conflict'};return [IO.MemoryStream]::new()}
function Remove-TGFCoreAiLockedReceipt($Stream) {$script:receipt=$null}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized([scriptblock]$Operation) {& $Operation}
$p=Invoke-TGFCoreAiControl Preview
if(!$p.Success -or !$p.CanApply -or $p.Changed -or $script:writes){throw 'Preview failed'}
$a=Invoke-TGFCoreAiControl Apply
if($a.Success -or $script:writes){throw 'Confirmation bypass'}
$script:foreign=$true;$a=Invoke-TGFCoreAiControl Apply -Confirmed
if($a.Success -or $script:writes -or $script:receipt){throw 'Foreign status bypass'}
$script:foreign=$false;$script:denied=$true;$a=Invoke-TGFCoreAiControl Apply -Confirmed
if($a.Success -or !$a.Changed -or !$a.HasBackup -or !$a.OriginConfirmed -or !$script:receipt -or $a.Message -notmatch 'denied'){throw 'OS rejection hidden or receipt lost'}
$script:denied=$false;$u=Invoke-TGFCoreAiControl Undo -Confirmed
if(!$u.Success -or $script:receipt -or $script:disabled){throw 'Recovery after rejected apply failed'}
$a=Invoke-TGFCoreAiControl Apply -Confirmed
if(!$a.Success -or !$a.Changed -or !$script:disabled -or !$script:receipt){throw 'Apply/readback failed'}
$script:name='MicrosoftWindows.Client.CoreAI_2.0.0.0_x64__cw5n1h2txyewy';$u=Invoke-TGFCoreAiControl Undo -Confirmed
if($u.Success -or !$script:receipt -or !$script:disabled){throw 'Changed package version accepted'}
$script:name='MicrosoftWindows.Client.CoreAI_1.0.0.0_x64__cw5n1h2txyewy';$u=Invoke-TGFCoreAiControl Undo -Confirmed
if(!$u.Success -or !$u.Changed -or $script:disabled -or $script:receipt){throw 'Undo/readback failed'}
'PASS CoreAI preview, consent, foreign state, rejection, receipt, version and undo (mocks)'
