#Requires -Version 5.1
# Documented SPI switches, individually backed up. No UserPreferencesMask byte writes.
$script:TGFVisualRules=[ordered]@{
 'TGF-UIR-012'=@('SelectionFade')
 'TGF-VIS-002-VISUAL-EFFECTS'=@('MenuFade','SelectionFade')
 'TGF-VIS-001-VISUAL-UI'=@('MenuAnimation','MenuFade','SelectionFade','TooltipAnimation','ComboAnimation','ListSmooth')
}
$script:TGFVisualCodes=@{
 MenuAnimation=@(0x1002,0x1003);MenuFade=@(0x1012,0x1013);SelectionFade=@(0x1014,0x1015)
 TooltipAnimation=@(0x1016,0x1017);ComboAnimation=@(0x1004,0x1005);ListSmooth=@(0x1006,0x1007)
}
$script:TGFVisualDir=Join-Path $env:LOCALAPPDATA 'TGF5\visual-preferences'
function Initialize-TGFVisualApi {
 if('TGF.VisualSpi' -as [type]){return}
 Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF { public static class VisualSpi {
 [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)] [return:MarshalAs(UnmanagedType.Bool)] static extern bool Read(uint action,uint arg,out int result,uint flags);
 [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)] [return:MarshalAs(UnmanagedType.Bool)] static extern bool Write(uint action,uint arg,IntPtr value,uint flags);
 public static bool Get(uint action){int value;if(!Read(action,0,out value,0))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());return value!=0;}
 public static void Set(uint action,bool enabled){if(!Write(action,0,enabled?new IntPtr(1):IntPtr.Zero,3))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());}
} }
'@ -ErrorAction Stop
}
function Get-TGFVisualValue {param([string]$Name) if(-not $script:TGFVisualCodes.ContainsKey($Name)){throw 'Unbekannte Anzeigeoption.'};Initialize-TGFVisualApi;return [TGF.VisualSpi]::Get($script:TGFVisualCodes[$Name][0])}
function Set-TGFVisualValue {param([string]$Name,[bool]$Value) if(-not $script:TGFVisualCodes.ContainsKey($Name)){throw 'Unbekannte Anzeigeoption.'};Initialize-TGFVisualApi;[TGF.VisualSpi]::Set($script:TGFVisualCodes[$Name][1],$Value)}
function Get-TGFVisualBackupPath {param([string]$Id) Join-Path $script:TGFVisualDir ($Id+'.json')}
function Read-TGFVisualBackup {
 param([string]$Id)
 $path=Get-TGFVisualBackupPath $Id;if(-not (Test-Path -LiteralPath $path)){return $null}
 $f=Get-Item -LiteralPath $path -ErrorAction Stop;if($f.Length -gt 16384 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Sicherung.'}
 $data=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($data.Version -ne 1 -or $data.Id -cne $Id -or $null -eq $data.Values){throw 'Ungültige Sicherung.'}
 $names=@($data.Values.PSObject.Properties.Name);$rules=@($script:TGFVisualRules[$Id])
 if($names.Count -ne $rules.Count -or @($names|Where-Object {$_ -notin $rules}).Count){throw 'Ungültige Sicherungswerte.'}
 $values=@{};foreach($name in $rules){if($data.Values.$name -isnot [bool]){throw 'Ungültiger Sicherungswert.'};$values[$name]=[bool]$data.Values.$name}
 return $values
}
function Save-TGFVisualBackup {
 param([string]$Id,[hashtable]$Values)
 [void][IO.Directory]::CreateDirectory($script:TGFVisualDir)
 $bytes=[Text.Encoding]::UTF8.GetBytes((@{Version=1;Id=$Id;Values=$Values}|ConvertTo-Json -Depth 4 -Compress))
 $file=[IO.File]::Open((Get-TGFVisualBackupPath $Id),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$file.Write($bytes,0,$bytes.Length);$file.Flush($true)}finally{$file.Dispose()}
}
function Remove-TGFVisualBackup {param([string]$Id) [IO.File]::Delete((Get-TGFVisualBackupPath $Id))}
function Get-TGFVisualState {
 param([string]$Id)
 if(-not $script:TGFVisualRules.Contains($Id)){throw 'Nicht unterstützte Kennung.'}
 $values=@{};foreach($name in $script:TGFVisualRules[$Id]){$values[$name]=[bool](Get-TGFVisualValue $name)}
 $backups=@{};foreach($key in $script:TGFVisualRules.Keys){$backup=Read-TGFVisualBackup $key;if($backup){$backups[$key]=$backup}}
 return @{Values=$values;Backups=$backups}
}
function Get-TGFVisualStamp {
 param([string]$Id,$State)
 $parts=@($Id);foreach($key in @($State.Values.Keys|Sort-Object)){$parts+= "$key=$($State.Values[$key])"}
 foreach($key in @($State.Backups.Keys|Sort-Object)){$parts+="backup=$key";foreach($name in @($State.Backups[$key].Keys|Sort-Object)){$parts+="$name=$($State.Backups[$key][$name])"}}
 $hash=[Security.Cryptography.SHA256]::Create();try{return [BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes(($parts -join '|')))).Replace('-','')}finally{$hash.Dispose()}
}
function Invoke-TGFVisualPreference {
 [CmdletBinding()]param([string]$Id,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed,[string]$Stamp)
 $result=[pscustomobject]@{Success=$false;Changed=$false;Message='';CanApply=$false;HasBackup=$false;Stamp=''}
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-VisualPreferences');$held=$false
 try {
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true};if(-not $held){throw 'Eine andere Änderung läuft.'}
  $state=Get-TGFVisualState $Id;$result.Stamp=Get-TGFVisualStamp $Id $state;$result.HasBackup=$state.Backups.ContainsKey($Id)
  $overlap=@($state.Backups.Keys|Where-Object {$_ -ne $Id -and @($script:TGFVisualRules[$_]|Where-Object {$_ -in $script:TGFVisualRules[$Id]}).Count})
  $result.CanApply=(-not $result.HasBackup -and -not $overlap.Count -and @($state.Values.Values|Where-Object {$_ -eq $true}).Count -gt 0)
  if($Action -eq 'Preview'){$result.Success=$true;$result.Message=if($overlap.Count){'Überlappende Sicherung zuerst zurücknehmen.'}elseif($result.HasBackup){'Sicherung vorhanden. Rücknahme möglich.'}elseif($result.CanApply){'Gezielte Animationseinstellungen können ausgeschaltet werden.'}else{'Ausgewählte Einstellungen sind bereits ausgeschaltet.'};return $result}
  if(-not $Confirmed -or -not $Stamp -or $Stamp -cne $result.Stamp){throw 'Bestätigung fehlt oder Zustand hat sich geändert. Erneut prüfen.'}
  if($Action -eq 'Apply'){
   if(-not $result.CanApply){throw 'Änderung nicht verfügbar oder überlappende Sicherung vorhanden.'}
   Save-TGFVisualBackup $Id $state.Values;$result.HasBackup=$true
   foreach($name in $script:TGFVisualRules[$Id]){if($state.Values[$name]){$result.Changed=$true;Set-TGFVisualValue $name $false;if(Get-TGFVisualValue $name){throw 'Rücklesen fehlgeschlagen.'}}}
   $result.Success=$true;$result.HasBackup=$true;$result.Message='Einstellungen geändert. Ursprungswerte sind gesichert.'
  } else {
   if(-not $result.HasBackup){throw 'Keine Sicherung vorhanden.'}
   $original=$state.Backups[$Id]
   foreach($name in $script:TGFVisualRules[$Id]){if($state.Values[$name] -and -not $original[$name]){throw 'Zwischenzeitlich geänderte Einstellung. Sicherung bleibt erhalten.'}}
   foreach($name in $script:TGFVisualRules[$Id]){if($original[$name] -and -not $state.Values[$name]){$result.Changed=$true;Set-TGFVisualValue $name $true;if(-not (Get-TGFVisualValue $name)){throw 'Rücknahme nicht bestätigt. Sicherung bleibt erhalten.'}}}
   Remove-TGFVisualBackup $Id;$result.Success=$true;$result.HasBackup=$false;$result.Message='Ursprungswerte wiederhergestellt.'
  }
 }catch{$result.Message=$_.Exception.Message+' Sicherungen bleiben bei Fehlern erhalten.'}
 finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
 return $result
}
