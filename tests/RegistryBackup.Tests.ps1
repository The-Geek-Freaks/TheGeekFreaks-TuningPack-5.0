#Requires -Version 5.1
# In-memory Windows mocks only. Never read or modify the actual registry, task or RegBack directory.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\RegistryBackup.ps1')
$script:Config=@{BackupPath='C:\Fake'}
$plan=@(Get-TGFRegistryBackupPlan)
if($plan.Count -ne 1 -or $plan[0].Name -ne 'EnablePeriodicBackup' -or $plan[0].Value -ne 1 -or $plan[0].Kind -ne 'DWord'){throw 'Incorrect Windows setting'}
$script:enabled=$false;$script:backup=$false;$script:changes=0;$script:started=0;$script:query=0
function Assert-TGFWriteAccess {}
function Test-TGFRegistryPlan {param($Plan) $script:enabled}
function Test-Path {param($LiteralPath,$PathType,$ErrorAction) $script:backup}
function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo)
 if($Id -ne 'TGF-REGBACK-WINDOWS'){throw 'Wrong ID'}
 $script:changes++;if($Undo){$script:enabled=$false;$script:backup=$false}else{$script:enabled=$true;$script:backup=$true}
}
$failed=$false;try {Set-TGFRegistryBackupOption}catch{$failed=$true}
if(-not $failed -or $script:changes){throw 'Missing consent accepted'}
$r=Set-TGFRegistryBackupOption -Confirmed
if(-not $r.Success -or -not $script:enabled -or -not $script:backup){throw 'Mock activation failed'}
$r=Undo-TGFRegistryBackupOption -Confirmed
if(-not $r.Success -or $script:enabled -or $script:backup){throw 'Mock restoration failed'}
$script:backup=$true;$failed=$false
try{Undo-TGFRegistryBackupOption -Confirmed}catch{$failed=$true}
if(-not $failed -or -not $script:backup){throw 'Foreign setting overwritten'}
$script:enabled=$true
function Read-TGFRegistryValue {param($Target) if($Target.Name -ne 'EnablePeriodicBackup'){throw 'Missing status target'};@{Exists=$true;Kind='DWord';Value=1}}
function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction)
 if($LiteralPath -like '*\SAM'){throw [System.Management.Automation.ItemNotFoundException]::new('Fixture missing')}
 if($LiteralPath -like '*\SECURITY'){throw [UnauthorizedAccessException]::new('Fixture denied')}
 if($LiteralPath -like '*\RegBack'){return [pscustomobject]@{Attributes=[IO.FileAttributes]::Directory;PSIsContainer=$true}}
 return [pscustomobject]@{Attributes=[IO.FileAttributes]::Normal;PSIsContainer=$false;Length=if($LiteralPath -like '*\SOFTWARE'){0}else{42};LastWriteTime=[datetime]'2026-01-01'}
}
function Get-ScheduledTask {param($TaskPath,$TaskName,$ErrorAction) @{State='Ready'}}
function Get-ScheduledTaskInfo {param($TaskPath,$TaskName,$ErrorAction) @{LastRunTime=[datetime]'2026-01-01';LastTaskResult=0}}
$status=Get-TGFRegistryBackupStatus
if(-not $status.Success -or $status.Setting -ne 'Aktiviert' -or $status.Files.Count -ne 5 -or @($status.Files|Where-Object State -eq 'Leer').Count -ne 1 -or @($status.Files|Where-Object State -eq 'Fehlt').Count -ne 1 -or @($status.Files|Where-Object State -eq 'Unbekannt').Count -ne 1){throw 'File metadata classification failed'}
function Get-ScheduledTask {param($TaskPath,$TaskName,$ErrorAction) if($TaskPath -ne '\Microsoft\Windows\Registry\' -or $TaskName -ne 'RegIdleBackup'){throw 'Wrong task'};@{State='Ready'}}
function Get-ScheduledTaskInfo {param($TaskPath,$TaskName,$ErrorAction) $script:query++;@{LastRunTime=if($script:query -gt 1){[datetime]'2026-01-02'}else{[datetime]'2026-01-01'};LastTaskResult=0}}
function Start-ScheduledTask {param($TaskPath,$TaskName,$ErrorAction) $script:started++}
function Start-Sleep {param($Seconds)}
$script:fixtureRows=@(foreach($name in 'DEFAULT','SAM','SECURITY','SOFTWARE','SYSTEM'){[pscustomobject]@{Name=$name;State='Vorhanden';Bytes=100;Modified=(Get-Date)}})
function Get-TGFRegistryBackupStatus {@{Success=$true;Files=$script:fixtureRows;Error=@();Note='Fixture'}}
if(Test-TGFRegistryBackupOutput @{Files=@()} (Get-Date)){throw 'Missing files accepted'}
$fixtureRows[0].Bytes=0
if(Test-TGFRegistryBackupOutput (Get-TGFRegistryBackupStatus) (Get-Date)){throw 'Empty hive accepted'}
$fixtureRows[0].Bytes=100
if(Test-TGFRegistryBackupOutput (Get-TGFRegistryBackupStatus) (Get-Date).AddDays(1)){throw 'Old files accepted'}
$failed=$false;try{Start-TGFRegistryBackupTask}catch{$failed=$true}
if(-not $failed -or $script:started){throw 'Task started without consent'}
$r=Start-TGFRegistryBackupTask -Confirmed
if(-not $r.Success -or !$r.TaskCompleted -or !$r.BackupObserved -or $script:started -ne 1 -or $script:query -ne 2){throw 'Mock task readback failed'}
function Get-ScheduledTaskInfo {param($TaskPath,$TaskName,$ErrorAction) @{LastRunTime=[datetime]'2026-01-01';LastTaskResult=0}}
$r=Start-TGFRegistryBackupTask -Confirmed -WaitSeconds 1
if($r.Success -or -not $r.Pending -or -not $r.Started -or $r.Message -notmatch 'nicht erneut starten' -or $script:started -ne 2){throw 'Timeout misreported as success or unstarted'}
function Get-ScheduledTask {param($TaskPath,$TaskName,$ErrorAction) @{State='Disabled'}}
$failed=$false;try{Start-TGFRegistryBackupTask -Confirmed}catch{$failed=$true}
if(-not $failed -or $script:started -ne 2){throw 'Disabled task started'}
. (Join-Path $root 'gui\RegistryBackupView.ps1')
if(-not (Show-TGFRegistryBackup -SelfTest).Success){throw 'WPF self-test failed'}
'PASS exact RegBack target, consent, mock snapshot/restore, changed value, task state and readback, WPF'
