#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ProcessBoost.ps1')
Initialize-TGFProcessBoostNative
$script:initial=$false
function Open-TGFProcessBoostHandle {
 param([int]$Id)
 $h=[pscustomobject]@{Id=$Id;Started=123;Exited=$false;Value=$script:initial;Disposed=$false;Writes=0;FailRead=$false}
 $h|Add-Member ScriptMethod ValidateApply {if($this.Exited){throw 'exited'}}
 $h|Add-Member ScriptMethod Read {if($this.FailRead){throw 'read failed'};return $this.Value}
 $h|Add-Member ScriptMethod Write {param($value) $this.Writes++;$this.Value=[bool]$value}
 $h|Add-Member ScriptMethod Dispose {$this.Disposed=$true}
 return $h
}
$s=New-TGFProcessBoostPreview 321
if($s.Before -or $s.Handle.Writes){throw 'Preview changed state'}
try{Invoke-TGFProcessBoostApply $s;throw 'missing confirmation accepted'}catch{if($_.Exception.Message -eq 'missing confirmation accepted'){throw}}
$r=Invoke-TGFProcessBoostApply $s -Confirmed
if(!$r.Success -or !$s.Handle.Value -or !$s.Applied){throw 'Apply failed'}
$r=Close-TGFProcessBoostSession $s
if(!$r.Success -or $s.Handle.Value -or !$s.Handle.Disposed -or !$s.Closed){throw 'Close did not restore'}
$s=New-TGFProcessBoostPreview 321;$s.Handle.Value=$true
try{Invoke-TGFProcessBoostApply $s -Confirmed;throw 'stale preview accepted'}catch{if($_.Exception.Message -eq 'stale preview accepted'){throw}}
if($s.Handle.Writes){throw 'stale preview wrote'}
$s=New-TGFProcessBoostPreview 321;$null=Invoke-TGFProcessBoostApply $s -Confirmed;$s.Handle.FailRead=$true
try{Close-TGFProcessBoostSession $s;throw 'failed read accepted'}catch{if($_.Exception.Message -eq 'failed read accepted'){throw}}
if($s.Handle.Disposed -or !$s.Applied){throw 'Lost recovery handle'}
$s.Handle.FailRead=$false;$null=Close-TGFProcessBoostSession $s
$s=New-TGFProcessBoostPreview 321
$s.Handle | Add-Member -Force ScriptMethod Write {param($value) $this.Writes++;$this.Value=[bool]$value;throw 'write response failed'}
try{Invoke-TGFProcessBoostApply $s -Confirmed;throw 'write failure accepted'}catch{if($_.Exception.Message -eq 'write failure accepted'){throw}}
if(!$s.Applied -or !$s.Handle.Value){throw 'Possible partial write lost ownership'}
$s.Handle | Add-Member -Force ScriptMethod Write {param($value) $this.Writes++;$this.Value=[bool]$value}
$null=Close-TGFProcessBoostSession $s
if($s.Handle.Value -or !$s.Handle.Disposed){throw 'Partial write recovery failed'}
$s=New-TGFProcessBoostPreview 321;$null=Invoke-TGFProcessBoostApply $s -Confirmed;$s.Handle.Exited=$true;$null=Close-TGFProcessBoostSession $s
if(!$s.Handle.Disposed -or $s.Handle.Writes -ne 1){throw 'Exited process restore failed'}
$s=New-TGFProcessBoostPreview 321;$s.Handle.Value=$true;$s.Before=$true
$r=Invoke-TGFProcessBoostApply $s -Confirmed
if($r.Changed -or $s.Handle.Writes){throw 'Already enabled was changed'}
$null=Close-TGFProcessBoostSession $s
$script:initial=$true
$s=New-TGFProcessBoostPreview 321 -Enabled $false
if(!$s.Before -or $s.After){throw 'Disable preview incorrect'}
$null=Invoke-TGFProcessBoostApply $s -Confirmed
if($s.Handle.Value -or !$s.Applied){throw 'Disable apply failed'}
$null=Undo-TGFProcessBoost $s
if(!$s.Handle.Value -or $s.Applied){throw 'Disable undo failed'}
$null=Invoke-TGFProcessBoostApply $s -Confirmed
$null=Close-TGFProcessBoostSession $s
if(!$s.Handle.Value -or !$s.Handle.Disposed){throw 'Disable close restore failed'}
$s=New-TGFProcessBoostPreview 321 -Enabled $true
$r=Invoke-TGFProcessBoostApply $s -Confirmed
if($r.Changed -or $s.Handle.Writes){throw 'No-op unexpectedly changed enabled process'}
$null=Close-TGFProcessBoostSession $s
. (Join-Path $PSScriptRoot '..\src\gui\ProcessBoostView.ps1')
$r=Show-TGFProcessBoost -SelfTest
if(!$r.Success){throw 'WPF self-test failed'}
'PASS C# compile, WPF construction and mocked process lifecycle'
