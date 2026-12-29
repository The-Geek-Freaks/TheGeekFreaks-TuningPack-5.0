#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AppGraphicsReview.ps1')
$script:state=@{Exists=$true;Kind='String';Value=' Other = x ; GpuPreference = 1 ;X=keep;';WireBytes=$null};$script:backup=$null;$script:conflict=$false;$script:writes=0
function Get-TGFAppGpuBuild {22621}
function Get-TGFAppGpuFileExists([string]$Path) {$true}
function Test-TGFAppGpuConflict([string]$Path) {$script:conflict}
function Read-TGFAppGpuBackup([string]$Path) {$script:backup}
function Save-TGFAppGpuBackup($Record) {$script:backup=$Record}
function Remove-TGFAppGpuBackup([string]$Path) {$script:backup=$null}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized([scriptblock]$Operation) {& $Operation}
function Read-TGFRegistryValue($Target) {$script:state.Clone()}
function Test-TGFRegistryEqual($a,$b) {if($a.Exists -ne $b.Exists){return $false};if(!$a.Exists){return $true};return $a.Kind -ceq $b.Kind -and $a.Value -ceq $b.Value}
function Write-TGFRegistryValue($Target,$Expected) {
 if(!(Test-TGFRegistryEqual $script:state $Expected)){throw 'CAS mismatch'}
 $script:writes++;$script:state=@{Exists=$Target.Exists;Kind=$Target.Kind;Value=$Target.Value;WireBytes=$null}
}
$params=@{Id='TGF-GPU-010-GPU-GRAPHICS';Path='C:\Spiele\Beispiel.exe';Option='Hochleistung'}
$original=$script:state.Value
$p=Invoke-TGFAppGraphicsReview @params
if(!$p.Success -or !$p.CanApply -or !$p.Stamp){throw "Preview: $($p.Message)"}
$a=Invoke-TGFAppGraphicsReview @params -Action Apply -Confirmed -Stamp $p.Stamp
if(!$a.Success -or !$a.Changed -or $script:state.Value -cne ' Other = x ; GpuPreference = 2 ;X=keep;'){throw "Apply: $($a.Message)"}
$script:state.Value+='Foreign=added;'
$u=Invoke-TGFAppGraphicsReview @params
$a=Invoke-TGFAppGraphicsReview @params -Action Undo -Confirmed -Stamp $u.Stamp
if(!$a.Success -or $script:state.Value -cne ($original+'Foreign=added;')){throw "Undo merge: $($a.Message)"}
$script:state=@{Exists=$false;Kind='';Value='';WireBytes=$null}
$p=Invoke-TGFAppGraphicsReview @params
$a=Invoke-TGFAppGraphicsReview @params -Action Apply -Confirmed -Stamp $p.Stamp
if(!$a.Success){throw "Apply missing: $($a.Message)"}
$u=Invoke-TGFAppGraphicsReview @params
$a=Invoke-TGFAppGraphicsReview @params -Action Undo -Confirmed -Stamp $u.Stamp
if(!$a.Success -or $script:state.Exists){throw "Undo missing: $($a.Message)"}
$script:state=@{Exists=$true;Kind='String';Value='Other=1;';WireBytes=$null}
$p=Invoke-TGFAppGraphicsReview @params
$script:state.Value='Other=2;'
$a=Invoke-TGFAppGraphicsReview @params -Action Apply -Confirmed -Stamp $p.Stamp
if($a.Success -or $script:backup){throw 'Stale stamp accepted'}
$p=Invoke-TGFAppGraphicsReview @params
$a=Invoke-TGFAppGraphicsReview @params -Action Apply -Confirmed -Stamp $p.Stamp
$script:state.Value='Other=2;GpuPreference=0;'
$u=Invoke-TGFAppGraphicsReview @params
$a=Invoke-TGFAppGraphicsReview @params -Action Undo -Confirmed -Stamp $u.Stamp
if($a.Success -or !$script:backup){throw 'Foreign field modification overwritten'}
$script:conflict=$true
$u=Invoke-TGFAppGraphicsReview @params
$a=Invoke-TGFAppGraphicsReview @params -Action Undo -Confirmed -Stamp $u.Stamp
if($a.Success -or !$script:backup){throw 'Other backup overwritten'}
foreach($raw in @('GpuPreference=1;GpuPreference=2;','GpuPreference=1073741824;','malformed')){
 $bad=$false;try{$null=Get-TGFAppGpuParts $raw}catch{$bad=$true};if(!$bad){throw "Bad value accepted: $raw"}
}
'PASS AppGraphicsReview: merge, undo, missing original, stale preview and conflicts'
