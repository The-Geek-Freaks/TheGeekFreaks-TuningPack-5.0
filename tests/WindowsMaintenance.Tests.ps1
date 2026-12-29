#Requires -Version 5.1
# Memory-only mocks. Never enumerate or delete real files or create a restore point.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\WindowsMaintenance.ps1')
$script:count=0;$script:lastDescription=''
function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction) [pscustomobject]@{PSIsContainer=$true;Attributes=[IO.FileAttributes]::Directory}}
function Get-ChildItem {param($LiteralPath,[switch]$File,[switch]$Force,$ErrorAction)
 @(
  [pscustomobject]@{Name='old.tmp';Length=50;LastWriteTime=(Get-Date).AddDays(-10);Attributes=[IO.FileAttributes]::Normal}
  [pscustomobject]@{Name='recent.tmp';Length=20;LastWriteTime=(Get-Date).AddDays(-1);Attributes=[IO.FileAttributes]::Normal}
  [pscustomobject]@{Name='link.tmp';Length=40;LastWriteTime=(Get-Date).AddDays(-10);Attributes=[IO.FileAttributes]::ReparsePoint}
 )
}
$r=Get-TGFTempPreview -OlderThanDays 7
if($r.Rows.Count -ne 1 -or $r.Rows[0].Name -ne 'old.tmp' -or $r.TotalBytes -ne 50 -or $r.Note -notmatch 'löscht.*nicht'){throw 'Temp preview incorrect'}
function Get-ItemProperty {param($LiteralPath,$ErrorAction) [pscustomobject]@{DisableSR=1}}
function Get-ComputerRestorePoint {param($ErrorAction)
 [pscustomobject]@{SequenceNumber=1;Description='Before';CreationTime='20260101000000.000000+000'}
 if($script:count){[pscustomobject]@{SequenceNumber=2;Description=$script:lastDescription;CreationTime='20260102000000.000000+000'}}
}
function Checkpoint-Computer {param($Description,$RestorePointType,$ErrorAction) $script:count++;$script:lastDescription=$Description}
$r=Get-TGFRestorePointStatus
if(-not $r.Success -or $r.Points.Count -ne 1 -or $r.Protection -notmatch 'unbekannt' -or $r.Policy -notmatch 'deaktiviert'){throw 'Protection state misreported'}
$failed=$false;try {New-TGFUserRestorePoint}catch{$failed=$true}
if(-not $failed -or $script:count){throw 'Restore point without consent'}
$r=New-TGFUserRestorePoint -Confirmed
if(-not $r.Success -or $r.Point.Sequence -ne 2){throw 'New point not verified'}
function Checkpoint-Computer {param($Description,$RestorePointType,$ErrorAction)}
$r=New-TGFUserRestorePoint -Confirmed
if($r.Success -or $r.Message -notmatch 'keinen.*bestätigt'){throw 'Unobserved point falsely confirmed'}
$script:opened=@()
function Start-Process {param($FilePath,$ErrorAction) $script:opened+=$FilePath}
$failed=$false;try {Open-TGFMaintenancePage -Page Storage}catch{$failed=$true}
if(-not $failed -or $script:opened.Count){throw 'Page opened without consent'}
$null=Open-TGFMaintenancePage -Page Storage -Confirmed
if($script:opened[0] -cne 'ms-settings:storagesense'){throw 'Incorrect Windows page'}
. (Join-Path $root 'gui\WindowsMaintenanceView.ps1')
if(-not (Show-TGFWindowsMaintenance -SelfTest).Success){throw 'WPF self-test failed'}
'PASS isolated temp preview, links skipped, protection policy, restore verification, Windows UI target and WPF'