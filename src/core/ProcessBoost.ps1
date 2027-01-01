#Requires -Version 5.1
# A handle owns only this dialog's temporary change; nothing is persisted.
function Initialize-TGFProcessBoostNative {
 if(-not ('TGF.ProcessBoostHandle' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'ProcessBoost.cs') -ErrorAction Stop}
}
function Open-TGFProcessBoostHandle {param([int]$Id) Initialize-TGFProcessBoostNative;[TGF.ProcessBoostHandle]::Open($Id)}
function Get-TGFProcessBoostCandidates {
 $names=@('notepad','mspaint','wordpad','winword','excel','powerpnt','firefox','chrome','msedge','code')
 @(Get-Process -Name $names -ErrorAction SilentlyContinue | Where-Object {$_.Id -ne $PID -and $_.MainWindowHandle -ne [IntPtr]::Zero -and $_.MainWindowTitle} | Sort-Object ProcessName,Id | ForEach-Object {[pscustomobject]@{Id=$_.Id;Name=$_.ProcessName;Title=$_.MainWindowTitle;Label=('{0} [{1}] — {2}' -f $_.ProcessName,$_.Id,$_.MainWindowTitle)}})
}
function New-TGFProcessBoostPreview {
 param([Parameter(Mandatory)][int]$Id,[bool]$Enabled=$true)
 $h=Open-TGFProcessBoostHandle $Id
 try{$current=[bool]$h.Read();return [pscustomobject]@{Handle=$h;Id=$h.Id;Started=$h.Started;Before=$current;After=$Enabled;Applied=$false;Closed=$false}}catch{$h.Dispose();throw}
}
function Invoke-TGFProcessBoostApply {
 param([Parameter(Mandatory)]$Session,[switch]$Confirmed)
 if(!$Confirmed){throw 'Confirmation required.'};if($Session.Closed -or $Session.Applied){throw 'Preview no longer valid.'}
 $h=$Session.Handle
 if($h.Exited){throw 'Process exited.'}
 $h.ValidateApply()
 if([bool]$h.Read() -ne [bool]$Session.Before){throw 'Process state changed since preview.'}
 if([bool]$Session.Before -eq [bool]$Session.After){return [pscustomobject]@{Success=$true;Changed=$false;Message='Already set.'}}
 # Ownership is retained before the write in case readback fails.
 $Session.Applied=$true
 $h.Write([bool]$Session.After)
 if([bool]$h.Read() -ne [bool]$Session.After){throw 'Readback failed; session retained for recovery.'}
 [pscustomobject]@{Success=$true;Changed=$true;Message='Dynamic priority boost changed temporarily.'}
}
function Undo-TGFProcessBoost {
 param([Parameter(Mandatory)]$Session)
 if($Session.Closed){return [pscustomobject]@{Success=$true;Changed=$false;Message='Session already closed.'}}
 $h=$Session.Handle
 if($h.Exited){$Session.Applied=$false;return [pscustomobject]@{Success=$true;Changed=$false;Message='Process exited; setting no longer exists.'}}
 if(!$Session.Applied){return [pscustomobject]@{Success=$true;Changed=$false;Message='No change to restore.'}}
 $now=[bool]$h.Read()
 if($now -eq [bool]$Session.Before){$Session.Applied=$false;return [pscustomobject]@{Success=$true;Changed=$false;Message='Original state is already present.'}}
 if($now -ne [bool]$Session.After){throw 'External change detected; no restore performed.'}
 $h.Write([bool]$Session.Before)
 if([bool]$h.Read() -ne [bool]$Session.Before){throw 'Restore readback failed; session retained.'}
 $Session.Applied=$false
 [pscustomobject]@{Success=$true;Changed=$true;Message='Original boost setting restored.'}
}
function Close-TGFProcessBoostSession {
 param([Parameter(Mandatory)]$Session)
 if($Session.Closed){return}
 $result=Undo-TGFProcessBoost $Session
 if(!$result.Success){throw 'Restore failed.'}
 $Session.Handle.Dispose();$Session.Closed=$true
 return $result
}
