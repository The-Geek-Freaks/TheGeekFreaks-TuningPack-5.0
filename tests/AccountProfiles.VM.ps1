#Requires -Version 5.1
param([switch]$ConfirmDisposable,[string]$TargetSid)
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'src\core\AccountProfiles.ps1')
$sid=if($TargetSid){$TargetSid}else{[Security.Principal.WindowsIdentity]::GetCurrent().User.Value}
$target=Assert-TGFAccountProfile $sid
Write-Output ('Testing selected loaded local account: '+$target.Name+' / '+$target.Sid)
$choice=$null;$preview=$null
foreach($id in $script:TGFAccountOptions.Keys){$r=Invoke-TGFAccountProfile -Sid $sid -Id $id -Action Preview;if($r.Success -and $r.CanApply){$choice=$id;$preview=$r;break}}
if(!$choice){throw 'No safely testable option; all values already match, are managed, or have journals.'}
$applied=Invoke-TGFAccountProfile -Sid $sid -Id $choice -Action Apply -Stamp $preview.Stamp -Confirmed
if(!$applied.Success){throw ('Apply failed; inspect retained journal: '+$applied.Message)}
$undoPreview=Invoke-TGFAccountProfile -Sid $sid -Id $choice -Action Preview
if(!$undoPreview.Success -or !$undoPreview.CanUndo){throw 'Undo unavailable; inspect retained journal.'}
$undo=Invoke-TGFAccountProfile -Sid $sid -Id $choice -Action Undo -Stamp $undoPreview.Stamp -Confirmed
if(!$undo.Success){throw ('Undo failed; inspect retained journal: '+$undo.Message)}
$after=Invoke-TGFAccountProfile -Sid $sid -Id $choice -Action Preview
if(!$after.Success -or !(Test-TGFAccountEqual $preview.Current $after.Current) -or $after.HasBackup){throw 'Original state or journal removal not verified.'}
'PASS disposable VM account setting and exact undo'
