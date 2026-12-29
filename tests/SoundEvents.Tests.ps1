#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\SoundEvents.ps1')
if($script:TGFSoundEvents.Count -ne 5 -or $script:TGFSoundEvents.Contains('SystemExclamation')){throw 'Unexpected events'}
$script:state=@{Value='%SystemRoot%\Media\ding.wav';Kind='ExpandString'}
function Get-TGFSoundValue {param($Id) return $script:state.Clone()}
function Set-TGFSoundValue {param($Id,$Value,$Kind) $script:state=@{Value=$Value;Kind=$Kind}}
$script:memory=@{}
function Test-TGFSoundBackup {param($Path) $script:memory.ContainsKey($Path)}
function Read-TGFSoundBackup {param($Path) if(-not $script:memory.ContainsKey($Path)){throw 'Missing backup'};[pscustomobject]$script:memory[$Path]}
function Save-TGFSoundBackup {param($Path,$Record) if($script:memory.ContainsKey($Path)){throw 'Existing backup'};$script:memory[$Path]=$Record.Clone()}
function Remove-TGFSoundBackup {param($Path) $script:memory.Remove($Path)}
if((Get-TGFSoundValue DeviceConnect).Kind -ne 'ExpandString'){throw 'Expanded type lost'}
$rows=@(Get-TGFSoundRows);if($rows.Count -ne 5 -or @($rows|Where-Object Status -ne 'Ton zugewiesen').Count){throw 'Rows failed'}
$bad=$false;try {Invoke-TGFSoundChange -Id 'SystemExclamation'}catch{$bad=$true};if(-not $bad){throw 'Unknown event accepted'}
foreach($kind in 'ExpandString','String'){
 $script:state=@{Value='%SystemRoot%\Media\ding.wav';Kind=$kind}
 $r=Invoke-TGFSoundChange -Id DeviceConnect
 if(-not $r.Success -or $script:state.Value -cne '' -or $script:state.Kind -cne $kind -or $script:memory.Count -ne 1){throw 'Mute or type preservation failed'}
 $bad=$false;try {Invoke-TGFSoundChange -Id DeviceConnect}catch{$bad=$true};if(-not $bad -or $script:memory.Count -ne 1){throw 'Repeat apply overwrote backup'}
 $script:state.Value='external.wav'
 $bad=$false;try {Invoke-TGFSoundChange -Id DeviceConnect -Restore}catch{$bad=$true};if(-not $bad -or $script:state.Value -ne 'external.wav' -or $script:memory.Count -ne 1){throw 'External edit was overwritten'}
 $script:state.Value=''
 $r=Invoke-TGFSoundChange -Id DeviceConnect -Restore
 if(-not $r.Success -or $script:state.Value -cne '%SystemRoot%\Media\ding.wav' -or $script:state.Kind -cne $kind -or $script:memory.Count){throw 'Restore failed'}
 $r=Invoke-TGFSoundChange -Id DeviceConnect
 $r=Invoke-TGFSoundChange -Id DeviceConnect -Restore
 if(-not $r.Success -or $script:memory.Count){throw 'Second apply/restore failed'}
}
. (Join-Path $PSScriptRoot '..\src\gui\SoundEventsView.ps1')
if(-not (Show-TGFSoundEvents -SelfTest).Success){throw 'WPF failed'}
'PASS sound event allowlist, type, status and WPF'
