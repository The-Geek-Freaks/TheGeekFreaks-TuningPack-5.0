#Requires -Version 5.1
# RegBack Windows 10 1803+: https://learn.microsoft.com/en-us/troubleshoot/windows-client/installing-updates-features-roles/system-registry-no-backed-up-regback-folder
$script:TGFRegBackId='TGF-REGBACK-WINDOWS'
$script:TGFRegBackPath='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager'
$script:TGFRegBackTask='\Microsoft\Windows\Registry\'
function Get-TGFRegistryBackupPlan {
 return @(@{Path=$script:TGFRegBackPath;Name='EnablePeriodicBackup';Value=1;Kind='DWord';Exists=$true})
}
function Get-TGFRegistryBackupStatus {
 $result=@{Success=$true;Setting='Unbekannt';BackupSaved=$false;Task='Unbekannt';TaskLastRun=$null;TaskResult=$null;Files=@();Error=@();Note='Dateigrößen belegen keine vollständige oder wiederherstellbare Sicherung.'}
 try{
  $target=@(Get-TGFRegistryBackupPlan)[0]
  $state=Read-TGFRegistryValue $target
  $result.Setting=if(-not $state.Exists){'Nicht gesetzt'}elseif($state.Kind -ne 'DWord'){'Anderer Typ'}elseif($state.Value -eq 1){'Aktiviert'}else{'Anderer Wert'}
  $backup=Join-Path $script:Config.BackupPath ($script:TGFRegBackId+'.clixml')
  $result.BackupSaved=Test-Path -LiteralPath $backup -PathType Leaf -ErrorAction Stop
 }catch{$result.Success=$false;$result.Error+= 'Registry-Wert oder TGF-Sicherung nicht lesbar.'}
 try{
  $task=Get-ScheduledTask -TaskPath $script:TGFRegBackTask -TaskName 'RegIdleBackup' -ErrorAction Stop
  if(-not $task){throw 'Aufgabe nicht verfügbar'}
  $info=Get-ScheduledTaskInfo -TaskPath $script:TGFRegBackTask -TaskName 'RegIdleBackup' -ErrorAction Stop
  $result.Task=[string]$task.State
  $result.TaskLastRun=$info.LastRunTime
  $result.TaskResult=$info.LastTaskResult
 }catch{$result.Error+='Windows-Aufgabe nicht lesbar oder nicht vorhanden.'}
 $folder=Join-Path $env:SystemRoot 'System32\config\RegBack'
 try{
  $dir=Get-Item -LiteralPath $folder -Force -ErrorAction Stop
  if($dir.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Ordner ist verknüpft.'}
  $result.Files=@(foreach($name in 'DEFAULT','SAM','SECURITY','SOFTWARE','SYSTEM'){
   $path=Join-Path $folder $name
   try{
    $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Datei.'}
    [pscustomobject]@{Name=$name;State=if($item.Length -gt 0){'Vorhanden'}else{'Leer'};Bytes=[long]$item.Length;Modified=$item.LastWriteTime}
   }catch [System.Management.Automation.ItemNotFoundException] {
    [pscustomobject]@{Name=$name;State='Fehlt';Bytes=$null;Modified=$null}
   }catch {
    [pscustomobject]@{Name=$name;State='Unbekannt';Bytes=$null;Modified=$null}
   }
  })
 }catch{$result.Success=$false;$result.Error+='RegBack-Ordner nicht lesbar.'}
 return $result
}
function Set-TGFRegistryBackupOption {
 [CmdletBinding()]param([switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 Assert-TGFWriteAccess
 $plan=@(Get-TGFRegistryBackupPlan)
 if(Test-TGFRegistryPlan $plan){throw 'RegBack ist bereits aktiviert. Es wurde keine Sicherung erstellt.'}
 Invoke-TGFRegistryChange -Id $script:TGFRegBackId -Plan $plan
 if(-not (Test-TGFRegistryPlan $plan)){throw 'Der Wert wurde nicht bestätigt. TGF-Sicherung prüfen.'}
 return @{Success=$true;Message='Windows-RegBack aktiviert. Windows benötigt einen Neustart, bevor die reguläre Sicherung eingerichtet wird. TGF startet nicht neu.'}
}
function Undo-TGFRegistryBackupOption {
 [CmdletBinding()]param([switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 Assert-TGFWriteAccess
 $plan=@(Get-TGFRegistryBackupPlan)
 $path=Join-Path $script:Config.BackupPath ($script:TGFRegBackId+'.clixml')
 if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw 'Keine TGF-Sicherung vorhanden.'}
 if(-not (Test-TGFRegistryPlan $plan)){throw 'Wert zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
 Invoke-TGFRegistryChange -Id $script:TGFRegBackId -Plan $plan -Undo
 return @{Success=$true;Message='Ursprünglicher Registry-Wert wiederhergestellt. Ein Neustart kann erforderlich sein.'}
}
function Test-TGFRegistryBackupOutput {
 param($Status,[datetime]$Since)
 # The scheduler's return code alone is not evidence that Windows wrote the hives.
 foreach($name in 'DEFAULT','SAM','SECURITY','SOFTWARE','SYSTEM'){
  $files=@($Status.Files|Where-Object Name -ceq $name)
  if($files.Count -ne 1 -or $files[0].State -ne 'Vorhanden' -or [long]$files[0].Bytes -le 0 -or
     $files[0].Modified -isnot [datetime] -or $files[0].Modified -lt $Since.AddSeconds(-2)){return $false}
 }
 return $true
}
function Start-TGFRegistryBackupTask {
 [CmdletBinding()]param([switch]$Confirmed,[ValidateRange(1,900)][int]$WaitSeconds=600)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 Assert-TGFWriteAccess
 if(-not (Test-TGFRegistryPlan @(Get-TGFRegistryBackupPlan))){throw 'Windows-RegBack ist nicht aktiviert. Vor dem manuellen Start Windows-Konfiguration und Neustart prüfen.'}
 $task=Get-ScheduledTask -TaskPath $script:TGFRegBackTask -TaskName 'RegIdleBackup' -ErrorAction Stop
 if([string]$task.State -ne 'Ready'){throw 'Windows-Aufgabe ist nicht bereit. Es wurde nichts gestartet.'}
 $before=Get-ScheduledTaskInfo -TaskPath $script:TGFRegBackTask -TaskName 'RegIdleBackup' -ErrorAction Stop
 $started=Get-Date
 Start-ScheduledTask -TaskPath $script:TGFRegBackTask -TaskName 'RegIdleBackup' -ErrorAction Stop
 $watch=[Diagnostics.Stopwatch]::StartNew();$last=$null;$state=$null
 do {
  Start-Sleep -Seconds 1
  $current=Get-ScheduledTask -TaskPath $script:TGFRegBackTask -TaskName 'RegIdleBackup' -ErrorAction Stop
  $last=Get-ScheduledTaskInfo -TaskPath $script:TGFRegBackTask -TaskName 'RegIdleBackup' -ErrorAction Stop
  $state=[string]$current.State
  if($last.LastRunTime -gt $before.LastRunTime -and $state -notin 'Running','Queued'){break}
 }while($watch.Elapsed.TotalSeconds -lt $WaitSeconds)
 $observed=($null -ne $last -and $last.LastRunTime -gt $before.LastRunTime -and $state -notin 'Running','Queued')
 if(-not $observed){
  $status=try{Get-TGFRegistryBackupStatus}catch{$null}
  return @{Success=$false;Pending=$true;Started=$true;Message="Start angefordert; nach $WaitSeconds Sekunden ist der Abschluss nicht eindeutig bestätigt. Aufgabe nicht erneut starten: Status später lesen. Kein Nachweis einer brauchbaren Sicherung.";TaskState=$state;Status=$status}
 }
 $status=Get-TGFRegistryBackupStatus
 if([long]$last.LastTaskResult -ne 0){return @{Success=$false;Pending=$false;Started=$true;Message="Windows-Aufgabe meldet Code $($last.LastTaskResult).";TaskState=$state;Status=$status}}
 $written=Test-TGFRegistryBackupOutput -Status $status -Since $started
 $message=if($written){'Fünf neue, nicht leere RegBack-Dateien gefunden. Die Wiederherstellbarkeit ist ungeprüft.'}
          else{'Die Aufgabe meldet Code 0, aber fünf neue RegBack-Dateien mit Inhalt sind nicht nachweisbar. Systemschutz und Wiederherstellungspunkt prüfen.'}
 return @{Success=$written;TaskCompleted=$true;BackupObserved=$written;Pending=$false;Started=$true;Message=$message;TaskState=$state;Status=$status}
}
