#Requires -Version 5.1
# Each operation has a fixed target and fixed arguments. No path is taken from an imported configuration.
function Invoke-TGFTempSweep {
 [CmdletBinding()]param([string]$Option,[ValidateSet('Preview','Apply','Undo')][string]$Action,
  [string]$PreviewToken='',[switch]$Confirmed)
 if($Action -eq 'Undo'){throw 'Für die endgültige Bereinigung gibt es keine Rücknahme.'}
 $scope=switch -CaseSensitive ($Option){
  'Benutzer-Temp endgültig leeren' {'user'}
  'Windows-Temp endgültig leeren' {'windows'}
  'Beide Temp-Ordner endgültig leeren' {'both'}
  default {throw 'Unbekannter Temp-Bereich.'}
 }
 if($Action -eq 'Apply'){
  if(!$Confirmed -or $PreviewToken -cnotmatch '\A[A-F0-9]{64}\z'){throw 'Vorschau und Bestätigung fehlen.'}
  Assert-TGFWriteAccess
 }else{$PreviewToken=''}
 if(!('TGF.TempCleanup' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'TempCleanup.cs') -ErrorAction Stop}
 $result=[TGF.TempCleanup]::Process($scope,$PreviewToken)
 if($Action -eq 'Preview'){
  return [pscustomobject]@{Success=$true;Changed=$false;Message=("Endgültiges Löschen aller ermittelten Dateien und leeren Ordner, auch in Unterordnern. Keine Wiederherstellung durch TGF. Programme zuerst schließen."+[Environment]::NewLine+$result.Summary);PreviewToken=$result.Fingerprint;CanApply=($result.Files+$result.Folders -gt 0)}
 }
 $detail="$($result.RemovedFiles) Dateien und $($result.RemovedFolders) leere Ordner endgültig entfernt. $($result.RemovedBytes) Bytes laut Dateigrößen. $($result.Skipped) bei der Prüfung ausgelassen, $($result.Retained) danach nicht entfernt."
 return [pscustomobject]@{Success=($result.Retained -eq 0);Changed=($result.RemovedFiles+$result.RemovedFolders -gt 0);Message=$detail}
}
function Get-TGFComponentSteps {
 param([string]$Option)
 $clean=[pscustomobject]@{Title='Datenträgerbereinigung';Exe='cleanmgr.exe';Arguments=('/d '+$env:SystemDrive+' /VERYLOWDISK')}
 $dism=[pscustomobject]@{Title='Windows-Komponenten bereinigen';Exe='dism.exe';Arguments='/Online /Cleanup-Image /StartComponentCleanup /NoRestart'}
 $base=[pscustomobject]@{Title='Windows-Komponenten und Updatebasis bereinigen';Exe='dism.exe';Arguments='/Online /Cleanup-Image /StartComponentCleanup /ResetBase /NoRestart'}
 switch -CaseSensitive ($Option){
  'Datenträgerbereinigung automatisch' {$clean}
  'Komponentenspeicher bereinigen' {$dism}
  'Bereinigung mit ResetBase' {$clean;$base}
  default {throw 'Unbekannte Bereinigung.'}
 }
}
function Start-TGFComponentStep {
 param($Step)
 $path=Join-Path ([Environment]::SystemDirectory) $Step.Exe
 # Cleanmgr can show a final acknowledgement even with /VERYLOWDISK.
 $style=if($Step.Exe -eq 'cleanmgr.exe'){'Normal'}else{'Hidden'}
 $p=Start-Process -FilePath $path -ArgumentList $Step.Arguments -WindowStyle $style -PassThru -Wait -ErrorAction Stop
 try{return [int]$p.ExitCode}finally{$p.Dispose()}
}
function Invoke-TGFComponentCleanup {
 [CmdletBinding()]param([string]$Option,[ValidateSet('Preview','Apply','Undo')][string]$Action,[switch]$Confirmed)
 if($Action -eq 'Undo'){throw 'Die automatische Bereinigung ist nicht rücknehmbar.'}
 $steps=@(Get-TGFComponentSteps $Option)
 $messages=@(foreach($step in $steps){
  if(!(Test-Path -LiteralPath (Join-Path ([Environment]::SystemDirectory) $step.Exe) -PathType Leaf)){throw "Windows-Komponente fehlt: $($step.Exe)"}
  "$($step.Exe) $($step.Arguments)"
 })
 if($steps.Exe -contains 'cleanmgr.exe'){$messages+='Windows kann auch nach der automatischen Bereinigung eine Abschlussmeldung zeigen. Bestätige diese mit OK, damit TGF fortfährt.'}
 if($Option -ceq 'Bereinigung mit ResetBase'){$messages+='Nach ResetBase können bereits installierte Windows-Updates nicht mehr einzeln deinstalliert werden.'}
 if($Action -eq 'Preview'){
  return [pscustomobject]@{Success=$true;Changed=$false;Message=($messages -join [Environment]::NewLine)}
 }
 if(!$Confirmed){throw 'Bestätigung erforderlich.'}
 Assert-TGFWriteAccess
 $outcome=@();$changed=$false
 try{
  $drive=[IO.DriveInfo]::new([IO.Path]::GetPathRoot([Environment]::SystemDirectory))
  $free=$drive.AvailableFreeSpace
  foreach($step in $steps){
   $code=Start-TGFComponentStep $step
   $changed=$true
   $outcome+="$($step.Title) · Exitcode $code"
   if($code -eq 3010){$outcome+='Windows meldet einen ausstehenden Neustart. TGF startet den PC nicht neu.';break}
   if($code -ne 0){throw 'Windows hat den Schritt nicht bestätigt. Weitere Schritte sind angehalten.'}
  }
  $delta=[Math]::Round(($drive.AvailableFreeSpace-$free)/1MB,1)
  $outcome+="Änderung des freien Platzes auf $($drive.Name) während des Laufs: $delta MiB."
  return [pscustomobject]@{Success=$true;Changed=$changed;Message=($outcome -join [Environment]::NewLine)}
 }catch{
  $outcome+=$_.Exception.Message
  return [pscustomobject]@{Success=$false;Changed=$changed;Message=($outcome -join [Environment]::NewLine)}
 }
}
