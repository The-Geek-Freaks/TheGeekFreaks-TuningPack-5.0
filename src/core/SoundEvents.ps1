#Requires -Version 5.1
# HKCU only. Existing .Current default values, fixed event list, no playback.
$script:TGFSoundEvents=[ordered]@{
 DeviceConnect=@{App='.Default';Name='Gerät verbinden'}
 DeviceDisconnect=@{App='.Default';Name='Gerät trennen'}
 MailBeep=@{App='.Default';Name='Neue E-Mail'}
 PrintComplete=@{App='.Default';Name='Druck abgeschlossen'}
 EmptyRecycleBin=@{App='Explorer';Name='Papierkorb leeren'}
}
$script:TGFSoundBackup=Join-Path $env:LOCALAPPDATA 'TGF5\sound-events'
function Get-TGFSoundValue {
 param([string]$Id)
 $item=$script:TGFSoundEvents[$Id];if(-not $item){throw 'Unbekanntes Ereignis.'}
 $path="AppEvents\Schemes\Apps\$($item.App)\$Id\.Current"
 $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($path,$false)
 if(-not $key){return $null}
 try {if($key.GetValueNames() -notcontains ''){return $null};$kind=$key.GetValueKind('');if($kind -notin @([Microsoft.Win32.RegistryValueKind]::String,[Microsoft.Win32.RegistryValueKind]::ExpandString)){return $null};return @{Value=[string]$key.GetValue('',$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames);Kind=$kind.ToString()}}finally{$key.Dispose()}
}
function Set-TGFSoundValue {
 param([string]$Id,[string]$Value,[string]$Kind)
 $item=$script:TGFSoundEvents[$Id];if(-not $item -or $Kind -notin 'String','ExpandString'){throw 'Ungültige Änderung.'}
 $path="AppEvents\Schemes\Apps\$($item.App)\$Id\.Current"
 $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($path,$true);if(-not $key){throw 'Ereignis ist nicht verfügbar.'}
 try {if($key.GetValueNames() -notcontains ''){throw 'Ereigniswert fehlt.'};$key.SetValue('',$Value,[Microsoft.Win32.RegistryValueKind]::$Kind)}finally{$key.Dispose()}
}
function Get-TGFSoundRows {
 foreach($id in $script:TGFSoundEvents.Keys){$v=Get-TGFSoundValue $id;$backup=Join-Path $script:TGFSoundBackup ($id+'.json');[pscustomobject]@{Id=$id;Name=$script:TGFSoundEvents[$id].Name;Status=if(-not $v){'Nicht verfügbar'}elseif(Test-Path -LiteralPath $backup){'Sicherung vorhanden'}elseif($v.Value -eq ''){'Stumm'}else{'Ton zugewiesen'}; Available=[bool]$v; BackedUp=(Test-Path -LiteralPath $backup)}}
}
function Test-TGFSoundBackup {param([string]$Path) Test-Path -LiteralPath $Path}
function Read-TGFSoundBackup {
 param([string]$Path)
 $f=Get-Item -LiteralPath $Path -ErrorAction Stop
 if($f.Length -gt 16384 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Sicherung.'}
 Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
}
function Save-TGFSoundBackup {
 param([string]$Path,$Record)
 [void][IO.Directory]::CreateDirectory($script:TGFSoundBackup)
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $file=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$file.Write($bytes,0,$bytes.Length);$file.Flush($true)}finally{$file.Dispose()}
}
function Remove-TGFSoundBackup {param([string]$Path) [IO.File]::Delete($Path)}
function Invoke-TGFSoundChange {
 [CmdletBinding()]param([string]$Id,[switch]$Restore)
 if(-not $script:TGFSoundEvents.Contains($Id)){throw 'Unbekanntes Ereignis.'}
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-SoundEvents');$held=$false
 try {
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true};if(-not $held){throw 'Eine andere Änderung läuft.'}
  $path=Join-Path $script:TGFSoundBackup ($Id+'.json');$current=Get-TGFSoundValue $Id;if(-not $current){throw 'Ereigniswert nicht verfügbar.'}
  if($Restore){
   $b=Read-TGFSoundBackup $path
   if($b.Version -ne 1 -or $b.Id -cne $Id -or $b.Value -isnot [string] -or $b.Kind -notin 'String','ExpandString'){throw 'Ungültige Sicherung.'}
   if($current.Value -ceq $b.Value -and $current.Kind -ceq $b.Kind){Remove-TGFSoundBackup $path;return @{Success=$true;Message='Originalwert war bereits vorhanden. Sicherung abgeschlossen.'}}
   if($current.Value -cne '' -or $current.Kind -cne $b.Kind){throw 'Der Wert wurde extern geändert. Sicherung bleibt erhalten.'}
   Set-TGFSoundValue $Id $b.Value $b.Kind
   $check=Get-TGFSoundValue $Id;if(-not $check -or $check.Value -cne $b.Value -or $check.Kind -cne $b.Kind){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
   Remove-TGFSoundBackup $path;return @{Success=$true;Message='Ursprünglicher Ereignisklang wiederhergestellt.'}
  }
  if(Test-TGFSoundBackup $path){throw 'Sicherung vorhanden. Zuerst wiederherstellen.'};if($current.Value -eq ''){throw 'Ereignis ist bereits stumm.'}
  Save-TGFSoundBackup $path @{Version=1;Id=$Id;Value=$current.Value;Kind=$current.Kind}
  $check=Get-TGFSoundValue $Id;if(-not $check -or $check.Value -cne $current.Value -or $check.Kind -cne $current.Kind){throw 'Wert zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
  Set-TGFSoundValue $Id '' $current.Kind
  $check=Get-TGFSoundValue $Id;if(-not $check -or $check.Value -cne '' -or $check.Kind -cne $current.Kind){throw 'Stummschaltung nicht bestätigt. Sicherung bleibt erhalten.'}
  return @{Success=$true;Message='Ereignis stummgeschaltet. Sicherung vorhanden.'}
 } finally {if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
