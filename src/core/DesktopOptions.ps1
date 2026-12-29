#Requires -Version 5.1
# Official SPI boolean actions. https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow
$script:DesktopOptions=[ordered]@{
 ClientAnimation=@{Title='Animationen im Fensterinhalt';Get=0x1042;Set=0x1043;Detail='Erlaubt Animationen und kurze Übergänge im Inhaltsbereich unterstützter Anwendungen. Manche Programme steuern eigene Effekte.'}
 SmoothLists=@{Title='Weiches Scrollen in Listen';Get=0x1006;Set=0x1007;Detail='Betrifft klassische Windows-Listenfelder. Browser und Spiele können selbst scrollen.'}
 HotTracking=@{Title='Elemente unter dem Mauszeiger hervorheben';Get=0x100E;Set=0x100F;Detail='Markiert unterstützte Menüeinträge beim Überfahren mit der Maus.'}
 GradientCaptions=@{Title='Farbverlauf in klassischen Titelleisten';Get=0x1008;Set=0x1009;Detail='Nur sichtbar in unterstützten klassischen Darstellungen. Moderne Designs können den Wert ignorieren.'}
 MenuFade=@{Title='Menüs überblenden';Get=0x1012;Set=0x1013;Detail='Wählt Überblenden statt Schieben, sofern Menüanimationen eingeschaltet sind.'}
 TooltipFade=@{Title='Tooltipps überblenden';Get=0x1018;Set=0x1019;Detail='Wählt Überblenden statt Schieben, sofern die Tooltipp-Animation eingeschaltet ist.'}
 MouseVanish=@{Title='Mauszeiger beim Tippen ausblenden';Get=0x1020;Set=0x1021;Detail='Der Zeiger erscheint bei Mausbewegung wieder.'}
 MouseSonar=@{Title='Mauszeiger mit Strg hervorheben';Get=0x101C;Set=0x101D;Detail='Beim Loslassen von Strg zeigt Windows Kreise.'}
 ClickLock=@{Title='Maus-Klickeinrasten';Get=0x101E;Set=0x101F;Detail='Eine gehaltene Maustaste rastet vorübergehend ein.'}
 KeyboardCues=@{Title='Tastaturhinweise anzeigen';Get=0x100A;Set=0x100B;Detail='Menü-Tastaturkürzel werden angezeigt.'}
 DropShadow=@{Title='Menüschatten';Get=0x1024;Set=0x1025;Detail='Wirkt nur bei Fenstern mit passendem Stil.'}
 MenuAnimation=@{Title='Menüanimation';Get=0x1002;Set=0x1003;Detail='Bestimmt, ob Menüs animiert werden.'}
 TooltipAnimation=@{Title='Tooltipp-Animation';Get=0x1016;Set=0x1017;Detail='Bestimmt, ob Tooltipps animiert werden.'}
 SelectionFade=@{Title='Menüauswahl ausblenden';Get=0x1014;Set=0x1015;Detail='Menüauswahl klingt nach dem Schließen aus.'}
 ComboAnimation=@{Title='Listenanimation';Get=0x1004;Set=0x1005;Detail='Öffnen von Kombinationsfeldern animieren.'}
 CursorShadow=@{Title='Mauszeigerschatten';Get=0x101A;Set=0x101B;Detail='Zeichnet einen Schatten um den Zeiger.'}
}
$script:DesktopBackup=Join-Path $env:LOCALAPPDATA 'TGF5\desktop-options'
function Initialize-TGFDesktopSpi {
 if('TGF.DesktopSpi' -as [type]){return}
 Add-Type -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace TGF { public static class DesktopSpi {
 [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)]
 static extern bool Read(uint action,uint arg,out int value,uint flags);
 [DllImport("user32.dll", EntryPoint="SystemParametersInfoW", SetLastError=true)]
 static extern bool Write(uint action,uint arg,IntPtr value,uint flags);
 public static bool Get(uint action){int value;if(!Read(action,0,out value,0))throw new Win32Exception(Marshal.GetLastWin32Error());return value!=0;}
 public static void Set(uint action,bool value){if(!Write(action,0,new IntPtr(value?1:0),3))throw new Win32Exception(Marshal.GetLastWin32Error());}
} }
"@
}
function Get-TGFDesktopOption {
 param([Parameter(Mandatory)][string]$Id)
 $item=$script:DesktopOptions[$Id];if(-not $item){throw 'Unbekannte Option.'}
 Initialize-TGFDesktopSpi
 [TGF.DesktopSpi]::Get($item.Get)
}
function Set-TGFDesktopNative {
 param([string]$Id,[bool]$Value)
 $item=$script:DesktopOptions[$Id];if(-not $item){throw 'Unbekannte Option.'}
 Initialize-TGFDesktopSpi
 [TGF.DesktopSpi]::Set($item.Set,$Value)
}
function Get-TGFDesktopBackupPath {
 param([string]$Id)
 if(-not $script:DesktopOptions[$Id]){throw 'Unbekannte Option.'}
 Join-Path $script:DesktopBackup ($Id+'.json')
}
function Set-TGFDesktopOption {
 param([Parameter(Mandatory)][string]$Id,[Parameter(Mandatory)][bool]$Value,[Parameter(Mandatory)][bool]$Expected)
 $path=Get-TGFDesktopBackupPath $Id
 if(Test-Path -LiteralPath $path){throw 'Zuerst die vorhandene Sicherung wiederherstellen.'}
 $current=Get-TGFDesktopOption $Id
 if($current -ne $Expected){throw 'Die Option wurde inzwischen geändert. Bitte neu einlesen.'}
 if($current -eq $Value){throw 'Der Wert ist bereits gesetzt.'}
 $null=New-Item -ItemType Directory -Force -Path $script:DesktopBackup -ErrorAction Stop
 $record=@{Version=1;Id=$Id;Original=$current;Applied=$Value}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
 if((Get-TGFDesktopOption $Id) -ne $current){throw 'Wert änderte sich. Sicherung bleibt zur Prüfung erhalten.'}
 Set-TGFDesktopNative $Id $Value
 if((Get-TGFDesktopOption $Id) -ne $Value){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
 return @{Success=$true;Backup=$path}
}
function Undo-TGFDesktopOption {
 param([Parameter(Mandatory)][string]$Id)
 $path=Get-TGFDesktopBackupPath $Id
 $record=Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($record -is [array] -or $record.Version -ne 1 -or $record.Id -cne $Id -or $record.Original -isnot [bool] -or $record.Applied -isnot [bool] -or $record.Original -eq $record.Applied){throw 'Sicherung ist ungültig.'}
 $current=Get-TGFDesktopOption $Id
 if($current -ne $record.Original){Set-TGFDesktopNative $Id $record.Original}
 if((Get-TGFDesktopOption $Id) -ne $record.Original){throw 'Wiederherstellung nicht bestätigt.'}
 Remove-Item -LiteralPath $path -ErrorAction Stop
 @{Success=$true}
}