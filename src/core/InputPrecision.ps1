#Requires -Version 5.1
# SystemParametersInfoW per https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow
$script:InputPrecisionOptions=[ordered]@{
 HoverWidth=@{Title='Hover-Rechteck Breite';Unit='Pixel';Get=0x62;Set=0x63;Mode='ui';Min=1;Max=100;Detail='Breite des Bereichs für WM_MOUSEHOVER. Anwendungen können eigene Werte verwenden.'}
 HoverHeight=@{Title='Hover-Rechteck Höhe';Unit='Pixel';Get=0x64;Set=0x65;Mode='ui';Min=1;Max=100;Detail='Höhe des Bereichs für WM_MOUSEHOVER. Anwendungen können eigene Werte verwenden.'}
 ClickLockTime=@{Title='Klickeinrasten Verzögerung';Unit='ms';Get=0x2008;Set=0x2009;Mode='pointer';Min=200;Max=5000;Detail='Nur bei eingeschaltetem Klickeinrasten wirksam.'}
 FocusWidth=@{Title='Fokusrahmen links und rechts';Unit='Pixel';Get=0x200E;Set=0x200F;Mode='value';Min=1;Max=20;Detail='Breite der senkrechten Ränder bei DrawFocusRect.'}
 FocusHeight=@{Title='Fokusrahmen oben und unten';Unit='Pixel';Get=0x2010;Set=0x2011;Mode='value';Min=1;Max=20;Detail='Höhe der waagerechten Ränder bei DrawFocusRect.'}
 MessageDuration=@{Title='Benachrichtigungsdauer';Unit='Sekunden';Get=0x2016;Set=0x2017;Mode='value';Min=5;Max=300;Detail='Windows-Anzeigedauer. Längere Zeiten können die Lesbarkeit verbessern.'}
 FlashCount=@{Title='Taskleisten-Blinkanzahl';Unit='mal';Get=0x2004;Set=0x2005;Mode='value';Min=1;Max=20;Detail='Anzahl für Fenster, die Aufmerksamkeit anfordern.'}
 ClearTypeContrast=@{Title='ClearType-Kontrast';Unit='';Get=0x200C;Set=0x200D;Mode='value';Min=1000;Max=2200;Detail='Nur relevant für ClearType. Monitore unterscheiden sich.'}
}
$script:InputPrecisionBackup=Join-Path $env:LOCALAPPDATA 'TGF5\input-precision'
function Initialize-TGFInputPrecision {
 if('TGF.InputPrecision' -as [type]){return}
 Add-Type -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace TGF { public static class InputPrecision {
 [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)]
 static extern bool Read(uint action,uint arg,out uint value,uint flags);
 [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)]
 static extern bool Write(uint action,uint arg,IntPtr value,uint flags);
 public static uint Get(uint action){uint value;if(!Read(action,0,out value,0))throw new Win32Exception(Marshal.GetLastWin32Error());return value;}
 public static void Set(uint action,uint value,string mode){
  IntPtr p=IntPtr.Zero;uint ui=0;
  try {
   if(mode=="ui")ui=value;
   else if(mode=="value")p=new IntPtr((long)value);
   else if(mode=="pointer"){p=Marshal.AllocHGlobal(4);Marshal.WriteInt32(p,unchecked((int)value));}
   else throw new ArgumentException("mode");
   if(!Write(action,ui,p,3))throw new Win32Exception(Marshal.GetLastWin32Error());
  }finally{if(mode=="pointer" && p!=IntPtr.Zero)Marshal.FreeHGlobal(p);}
 }
} }
"@
}
function Get-TGFInputPrecisionValue {
 param([Parameter(Mandatory)][string]$Id)
 $item=$script:InputPrecisionOptions[$Id];if(-not $item){throw 'Unbekannte Option.'}
 Initialize-TGFInputPrecision
 [uint32][TGF.InputPrecision]::Get($item.Get)
}
function Set-TGFInputPrecisionNative {
 param([string]$Id,[uint32]$Value)
 $item=$script:InputPrecisionOptions[$Id];if(-not $item){throw 'Unbekannte Option.'}
 Initialize-TGFInputPrecision
 [TGF.InputPrecision]::Set($item.Set,$Value,$item.Mode)
}
function Get-TGFInputPrecisionBackupPath {
 param([string]$Id)
 if(-not $script:InputPrecisionOptions[$Id]){throw 'Unbekannte Option.'}
 Join-Path $script:InputPrecisionBackup ($Id+'.json')
}
function Write-TGFInputPrecisionBackup {
 param([string]$Path,$Record)
 $null=New-Item -ItemType Directory -Force -Path $script:InputPrecisionBackup -ErrorAction Stop
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Set-TGFInputPrecisionValue {
 param([Parameter(Mandatory)][string]$Id,[Parameter(Mandatory)][uint32]$Value,[Parameter(Mandatory)][uint32]$Expected)
 $item=$script:InputPrecisionOptions[$Id];$path=Get-TGFInputPrecisionBackupPath $Id
 if($Value -lt $item.Min -or $Value -gt $item.Max){throw 'Wert außerhalb des angebotenen Bereichs.'}
 if(Test-Path -LiteralPath $path){throw 'Zuerst die vorhandene Sicherung wiederherstellen.'}
 $current=Get-TGFInputPrecisionValue $Id
 if($current -ne $Expected){throw 'Wert zwischenzeitlich geändert. Erneut lesen.'}
 if($current -eq $Value){throw 'Der Zielwert ist bereits gesetzt.'}
 Write-TGFInputPrecisionBackup -Path $path -Record @{Version=1;Id=$Id;Original=$current;Applied=$Value}
 if((Get-TGFInputPrecisionValue $Id) -ne $current){throw 'Wert änderte sich. Sicherung bleibt zur Prüfung erhalten.'}
 Set-TGFInputPrecisionNative $Id $Value
 if((Get-TGFInputPrecisionValue $Id) -ne $Value){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
 @{Success=$true;Backup=$path}
}
function Undo-TGFInputPrecisionValue {
 param([Parameter(Mandatory)][string]$Id)
 $path=Get-TGFInputPrecisionBackupPath $Id
 $record=Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json
 if($record.Version -ne 1 -or $record.Id -cne $Id -or $record.Original -isnot [int] -and $record.Original -isnot [long] -or $record.Applied -isnot [int] -and $record.Applied -isnot [long] -or $record.Original -lt 0 -or $record.Original -gt [uint32]::MaxValue -or $record.Applied -lt 0 -or $record.Applied -gt [uint32]::MaxValue -or $record.Original -eq $record.Applied){throw 'Sicherung ist ungültig.'}
 $current=Get-TGFInputPrecisionValue $Id
 if($current -ne $record.Original -and $current -ne $record.Applied){throw 'Wert wurde anderweitig geändert. Sicherung bleibt erhalten.'}
 if($current -ne $record.Original){Set-TGFInputPrecisionNative $Id ([uint32]$record.Original)}
 if((Get-TGFInputPrecisionValue $Id) -ne $record.Original){throw 'Wiederherstellung nicht bestätigt.'}
 Remove-Item -LiteralPath $path -ErrorAction Stop
 @{Success=$true}
}