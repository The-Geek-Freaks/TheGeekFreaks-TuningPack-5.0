#Requires -Version 5.1
# Windows pointer settings, not hardware DPI: SystemParametersInfo SPI_GET/SETMOUSE and SPI_GET/SETMOUSESPEED.
$script:TGFMousePluginJournal=Join-Path $env:LOCALAPPDATA 'TGF5\mouse-plugin\pending.json'
function Initialize-TGFMousePluginNative {
 if(-not ('TGF.MousePluginNative' -as [type])){
  Add-Type -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace TGF {
 public static class MousePluginNative {
  [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)] static extern bool Ptr(uint a,uint p,IntPtr v,uint f);
  [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)] static extern bool Array(uint a,uint p,int[] v,uint f);
  static void Check(bool v){if(!v)throw new Win32Exception(Marshal.GetLastWin32Error());}
  public static int[] Read(){int speed;IntPtr p=Marshal.AllocHGlobal(4);try{Check(Ptr(0x70,0,p,0));speed=Marshal.ReadInt32(p);}finally{Marshal.FreeHGlobal(p);}int[] mouse=new int[3];Check(Array(3,0,mouse,0));return new[]{speed,mouse[0],mouse[1],mouse[2]};}
  public static void SetSpeed(int n){Check(Ptr(0x71,0,new IntPtr(n),3));}
  public static void SetMouse(int[] n){Check(Array(4,0,n,3));}
 }
}
"@ -ErrorAction Stop
 }
}
function Get-TGFMousePluginState {
 Initialize-TGFMousePluginNative
 $v=[TGF.MousePluginNative]::Read()
 if($v.Count -ne 4 -or $v[0] -lt 1 -or $v[0] -gt 20 -or $v[3] -notin 0,1,2){throw 'Windows mouse state is invalid.'}
 [pscustomobject]@{Speed=[int]$v[0];Mouse=@([int]$v[1],[int]$v[2],[int]$v[3])}
}
function Set-TGFMousePluginState {
 param($State,$Expected)
 Initialize-TGFMousePluginNative
 $current=Get-TGFMousePluginState
 if($Expected -and -not (Test-TGFMousePluginEqual $current $Expected)){throw 'Mouse state changed before write.'}
 if($current.Speed -ne $State.Speed){[TGF.MousePluginNative]::SetSpeed([int]$State.Speed)}
 if(($current.Mouse -join ',') -cne ($State.Mouse -join ',')){[TGF.MousePluginNative]::SetMouse([int[]]$State.Mouse)}
}
function Get-TGFMousePluginStamp {
 param($Current,$Target)
 $payload=[ordered]@{Sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;Current=$Current;Target=$Target}|ConvertTo-Json -Compress -Depth 5
 $hash=[Security.Cryptography.SHA256]::Create();try{([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($payload)))).Replace('-','')}finally{$hash.Dispose()}
}
function Test-TGFMousePluginEqual {param($A,$B) return ($A.Speed -eq $B.Speed -and ($A.Mouse -join ',') -ceq ($B.Mouse -join ','))}
function Test-TGFMousePluginPath {
 param([string]$Path)
 $part=[IO.Path]::GetFullPath($Path)
 while($part){if(Test-Path -LiteralPath $part){$i=Get-Item -LiteralPath $part -Force -ErrorAction Stop;if($i.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked journal path.'}};$parent=Split-Path -Parent $part;if(-not $parent -or $parent -eq $part){break};$part=$parent}
}
function Read-TGFMousePluginJournal {
 Test-TGFMousePluginPath $script:TGFMousePluginJournal
 if(-not (Test-Path -LiteralPath $script:TGFMousePluginJournal -PathType Leaf)){return $null}
 $item=Get-Item -LiteralPath $script:TGFMousePluginJournal -Force -ErrorAction Stop
 if($item.Length -gt 8192){throw 'Invalid mouse backup.'}
 $r=Get-Content -LiteralPath $script:TGFMousePluginJournal -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($r.Version -ne 1 -or $r.Sid -cne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value){throw 'Backup belongs to another account.'}
 foreach($v in @($r.Before,$r.After)){if($v.Speed -isnot [int] -or $v.Speed -lt 1 -or $v.Speed -gt 20 -or $v.Mouse -isnot [array] -or $v.Mouse.Count -ne 3 -or @($v.Mouse|Where-Object {$_ -isnot [int]}).Count -or $v.Mouse[2] -notin 0,1,2){throw 'Invalid mouse backup.'}}
 return $r
}
function Invoke-TGFMousePlugin {
 [CmdletBinding()]param([ValidateSet('Status','Preview','Apply','Undo')][string]$Mode='Status',[ValidateRange(1,20)][int]$Speed=10,[ValidateSet('Keep','Off')][string]$Acceleration='Keep',[switch]$Confirmed,[string]$Stamp='',[ValidateSet('de','en')][string]$Language='de')
 $en=$Language -eq 'en'
 try{
  if($Mode -in 'Apply','Undo' -and -not $Confirmed){throw $(if($en){'Explicit confirmation required.'}else{'Ausdrückliche Bestätigung erforderlich.'})}
  if($Mode -in 'Apply','Undo'){
   if(-not (Get-Command Invoke-TGFSerialized -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
   return Invoke-TGFSerialized {
    $before=Get-TGFMousePluginState;$saved=Read-TGFMousePluginJournal
    if($Mode -eq 'Apply'){
     if($saved){throw $(if($en){'Undo the existing backup first.'}else{'Vorhandene Sicherung zuerst zurücknehmen.'})}
     $after=[pscustomobject]@{Speed=$Speed;Mouse=if($Acceleration -eq 'Off'){@([int]$before.Mouse[0],[int]$before.Mouse[1],0)}else{@($before.Mouse)}}
     if(-not $Stamp -or $Stamp -cne (Get-TGFMousePluginStamp $before $after)){throw $(if($en){'Preview is missing or stale.'}else{'Vorschau fehlt oder ist veraltet.'})}
     if(Test-TGFMousePluginEqual $before $after){return [pscustomobject]@{Success=$true;Changed=$false;Message=$(if($en){'Already set.'}else{'Bereits eingestellt.'});CanApply=$false;HasBackup=$false;State=$before}}
     $dir=Split-Path -Parent $script:TGFMousePluginJournal;Test-TGFMousePluginPath $dir;[void][IO.Directory]::CreateDirectory($dir);Test-TGFMousePluginPath $script:TGFMousePluginJournal
     $record=@{Version=1;Sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;Before=$before;After=$after}
     $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress -Depth 5));$stream=[IO.File]::Open($script:TGFMousePluginJournal,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
     try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
     if(-not (Test-TGFMousePluginEqual $before (Get-TGFMousePluginState))){throw 'State changed; backup retained.'}
     try{Set-TGFMousePluginState -State $after -Expected $before;$now=Get-TGFMousePluginState;if(-not (Test-TGFMousePluginEqual $now $after)){throw 'Readback failed.'}}
     catch{return [pscustomobject]@{Success=$false;Changed=$true;Message=$(if($en){'Change not confirmed. Backup retained; review current state.'}else{'Änderung nicht bestätigt. Sicherung bleibt erhalten; aktuellen Zustand prüfen.'});CanApply=$false;HasBackup=$true;State=$null}}
     return [pscustomobject]@{Success=$true;Changed=$true;Message=$(if($en){'Pointer settings applied and verified. Hardware DPI is unchanged.'}else{'Zeigereinstellungen angewendet und geprüft. Hardware-DPI bleiben unverändert.'});CanApply=$false;HasBackup=$true;State=$now}
    }
    if(-not $saved){throw $(if($en){'No backup exists.'}else{'Keine Sicherung vorhanden.'})}
    if(-not (Test-TGFMousePluginEqual $before $saved.After)){throw $(if($en){'Settings changed externally; backup retained.'}else{'Einstellungen wurden extern geändert; Sicherung bleibt erhalten.'})}
    try{Set-TGFMousePluginState -State $saved.Before -Expected $before;$now=Get-TGFMousePluginState;if(-not (Test-TGFMousePluginEqual $now $saved.Before)){throw 'Readback failed.'}}
    catch{return [pscustomobject]@{Success=$false;Changed=$true;Message=$(if($en){'Restore not confirmed; backup retained.'}else{'Wiederherstellung nicht bestätigt; Sicherung bleibt erhalten.'});CanApply=$false;HasBackup=$true;State=$null}}
    $again=Read-TGFMousePluginJournal;if(-not $again -or -not (Test-TGFMousePluginEqual $again.Before $saved.Before) -or -not (Test-TGFMousePluginEqual $again.After $saved.After)){throw 'Backup changed during restore.'}
    Remove-Item -LiteralPath $script:TGFMousePluginJournal -ErrorAction Stop
    return [pscustomobject]@{Success=$true;Changed=$true;Message=$(if($en){'Original pointer settings restored.'}else{'Ursprüngliche Zeigereinstellungen wiederhergestellt.'});CanApply=$true;HasBackup=$false;State=$now}
   }
  }
  $current=Get-TGFMousePluginState;$backup=Read-TGFMousePluginJournal
  $target=[pscustomobject]@{Speed=$Speed;Mouse=if($Acceleration -eq 'Off'){@([int]$current.Mouse[0],[int]$current.Mouse[1],0)}else{@($current.Mouse)}}
  $message=if($en){"Current speed $($current.Speed)/20; acceleration value $($current.Mouse[2]). Target $Speed/20; $Acceleration. Hardware DPI is not measured."}else{"Aktuell Geschwindigkeit $($current.Speed)/20; Beschleunigungswert $($current.Mouse[2]). Ziel $Speed/20; $Acceleration. Hardware-DPI werden nicht gemessen."}
  return [pscustomobject]@{Success=$true;Changed=$false;Message=$message;CanApply=(-not $backup -and -not (Test-TGFMousePluginEqual $current $target));HasBackup=($null -ne $backup);State=$current;Stamp=(Get-TGFMousePluginStamp $current $target)}
 }catch{$failure=$_.Exception.Message;$hasBackup=$false;try{$hasBackup=Test-Path -LiteralPath $script:TGFMousePluginJournal -PathType Leaf -ErrorAction Stop}catch{};return [pscustomobject]@{Success=$false;Changed=$false;Message=$failure;CanApply=$false;HasBackup=[bool]$hasBackup;State=$null}}
}