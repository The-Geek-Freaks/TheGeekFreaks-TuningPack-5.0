#Requires -Version 5.1
# Read-only temp preview; deletion uses the Windows interactive UI only.
function Get-TGFTempPreview {
 [CmdletBinding()]param([ValidateRange(1,3650)][int]$OlderThanDays=7,[ValidateRange(1,5000)][int]$Limit=1000)
 $root=[IO.Path]::GetFullPath($env:TEMP)
 $item=Get-Item -LiteralPath $root -Force -ErrorAction Stop
 if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Windows-Tempordner ist nicht verfügbar oder eine Verknüpfung.'}
 $cutoff=(Get-Date).AddDays(-$OlderThanDays)
 $source=@(Get-ChildItem -LiteralPath $root -File -Force -ErrorAction Stop|Where-Object {
  -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -and $_.LastWriteTime -lt $cutoff
 }|Sort-Object LastWriteTime)
 $selected=@($source|Select-Object -First $Limit|ForEach-Object {
  [pscustomobject]@{Name=[string]$_.Name;Bytes=[long]$_.Length;Modified=$_.LastWriteTime}
 })
 return @{Success=$true;Rows=$selected;TotalBytes=[long](($selected|Measure-Object -Property Bytes -Sum).Sum);More=($source.Count -gt $selected.Count);Days=$OlderThanDays;Note='Nur eine Vorschau direkter Dateien. Inhalt, Besitz und Verwendbarkeit sind unbekannt. TGF löscht diese Dateien nicht.'}
}
function Get-TGFRestorePointStatus {
 $points=@(Get-ComputerRestorePoint -ErrorAction Stop|Sort-Object SequenceNumber -Descending)
 $rows=@(foreach($p in ($points|Select-Object -First 100)){
  [pscustomobject]@{Sequence=[long]$p.SequenceNumber;Description=[string]$p.Description;CreationTime=[string]$p.CreationTime}
 })
 $policy='Nicht feststellbar'
 try {
  $key=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore' -ErrorAction Stop
  if($null -ne $key.PSObject.Properties['DisableSR']){
   $policy=if($key.DisableSR -eq 1){'Per Richtlinie deaktiviert'}elseif($key.DisableSR -eq 0){'Richtlinie deaktiviert Systemwiederherstellung nicht'}else{'Unbekannter Richtlinienwert'}
  }else{$policy='Keine Deaktivierungsrichtlinie ausgelesen'}
 }catch{$policy='Keine Richtlinie ausgelesen oder Zugriff nicht möglich'}
 return @{Success=$true;Points=$rows;More=($points.Count -gt 100);Protection='Pro Laufwerk unbekannt';Policy=$policy;Note='Eine leere Liste und ein fehlender Richtlinienwert belegen nicht, dass Computerschutz aktiv ist. Die Windows-Systemschutzseite zeigt den Status je Laufwerk.'}
}
function New-TGFUserRestorePoint {
 [CmdletBinding()]param([switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 $before=Get-TGFRestorePointStatus
 $ids=@($before.Points|ForEach-Object Sequence)
 $name='TGF 5.0 '+[guid]::NewGuid().ToString('N').Substring(0,12)
 Checkpoint-Computer -Description $name -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
 $after=Get-TGFRestorePointStatus
 $found=@($after.Points|Where-Object {$_.Description -ceq $name -and $_.Sequence -notin $ids})
 if($found.Count -ne 1){return @{Success=$false;Message='Windows hat keinen neuen eindeutigen Wiederherstellungspunkt bestätigt. Systemschutz und 24-Stunden-Grenze prüfen.';Status=$after}}
 return @{Success=$true;Message='Neuer Windows-Wiederherstellungspunkt wurde in der Liste bestätigt.';Point=$found[0];Status=$after}
}
function Open-TGFMaintenancePage {
 [CmdletBinding()]param([ValidateSet('Storage','SystemProtection','Restore')][string]$Page,[switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 switch($Page){
  'Storage' {$path='ms-settings:storagesense'}
  'SystemProtection' {$path=Join-Path ([Environment]::SystemDirectory) 'SystemPropertiesProtection.exe'}
  'Restore' {$path=Join-Path ([Environment]::SystemDirectory) 'rstrui.exe'}
 }
 if($Page -ne 'Storage' -and -not (Test-Path -LiteralPath $path -PathType Leaf)){throw 'Windows-Werkzeug nicht verfügbar.'}
 Start-Process -FilePath $path -ErrorAction Stop
 return @{Success=$true;Message='Windows-Ansicht geöffnet. Weitere Aktionen erfolgen erst dort.'}
}