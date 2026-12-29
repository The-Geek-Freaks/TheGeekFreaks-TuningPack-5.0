#Requires -Version 5.1
$script:PowerExtraItems=[ordered]@{
 LockedDisplay=@{Label='Anzeige bei Sperre (Sekunden)';Group='7516b95f-f776-4464-8c53-06167f40cc99';Guid='8ec4b3a5-6868-48c2-be75-4f3044be88a7';Values=@(60,120,300,600,900);Help='Zeit bei gesperrtem PC. Die Sperre bleibt bestehen.'}
 DimBrightness=@{Label='Gedimmte Helligkeit (%)';Group='7516b95f-f776-4464-8c53-06167f40cc99';Guid='f1fbfde2-a960-4165-9f88-50667911ce96';Values=@(10,20,30,40,50,60,70,80,90,100);Help='Nur unterstützte integrierte Displays.'}
 Unattended=@{Label='Standby nach unbeaufsichtigtem Aufwachen (Sekunden)';Group='238c9fa8-0aad-41ed-83f4-97be242c8f20';Guid='7bc4a2f9-d8fc-4469-b07b-33eb785aaca0';Values=@(120,300,600,900,1800);Help='Gilt nach automatischem Aufwachen ohne Benutzer.'}
 Lid=@{Label='Laptopdeckel schließen';Group='4f971e89-eebd-4455-a8de-9e59040e7347';Guid='5ca83367-6e45-459f-a27b-476b1d01c936';Values=@(1,2);Help='1 = Standby, 2 = Ruhezustand.'}
 PowerButton=@{Label='Netzschalter drücken';Group='4f971e89-eebd-4455-a8de-9e59040e7347';Guid='7648efa3-dd9c-4e3e-b566-50f929386280';Values=@(1,2);Help='1 = Standby, 2 = Ruhezustand.'}
 SleepButton=@{Label='Standby-Taste drücken';Group='4f971e89-eebd-4455-a8de-9e59040e7347';Guid='96996bc0-ad50-47ec-923b-6f41874dd9eb';Values=@(1,2);Help='1 = Standby, 2 = Ruhezustand. Hardware erforderlich.'}
}
$script:PowerExtraFolder=Join-Path $env:LOCALAPPDATA 'TGF5\power-extras'
function Initialize-TGFPowerExtraNative {
 if('TGF.PowerExtraNative' -as [type]) {return}
 Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF { public static class PowerExtraNative {
 [DllImport("powrprof.dll")] static extern uint PowerGetActiveScheme(IntPtr root,out IntPtr guid);
 [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr h);
 [DllImport("powrprof.dll")] static extern uint PowerReadACValueIndex(IntPtr root,ref Guid scheme,ref Guid group,ref Guid setting,out uint value);
 [DllImport("powrprof.dll")] static extern uint PowerReadDCValueIndex(IntPtr root,ref Guid scheme,ref Guid group,ref Guid setting,out uint value);
 [DllImport("powrprof.dll")] static extern uint PowerWriteACValueIndex(IntPtr root,ref Guid scheme,ref Guid group,ref Guid setting,uint value);
 [DllImport("powrprof.dll")] static extern uint PowerWriteDCValueIndex(IntPtr root,ref Guid scheme,ref Guid group,ref Guid setting,uint value);
 [DllImport("powrprof.dll")] static extern uint PowerSetActiveScheme(IntPtr root,ref Guid scheme);
 static void Check(uint n){if(n!=0) throw new System.ComponentModel.Win32Exception((int)n);}
 public static Guid Active(){IntPtr p;Check(PowerGetActiveScheme(IntPtr.Zero,out p));try{return (Guid)Marshal.PtrToStructure(p,typeof(Guid));}finally{LocalFree(p);}}
 public static uint Read(Guid s,Guid g,Guid k,bool ac){uint v;Check(ac?PowerReadACValueIndex(IntPtr.Zero,ref s,ref g,ref k,out v):PowerReadDCValueIndex(IntPtr.Zero,ref s,ref g,ref k,out v));return v;}
 public static void Write(Guid s,Guid g,Guid k,bool ac,uint v){Check(ac?PowerWriteACValueIndex(IntPtr.Zero,ref s,ref g,ref k,v):PowerWriteDCValueIndex(IntPtr.Zero,ref s,ref g,ref k,v));}
 public static void Activate(Guid s){Check(PowerSetActiveScheme(IntPtr.Zero,ref s));}
} }
'@ -ErrorAction Stop
}
function Get-TGFPowerExtraPlan { Initialize-TGFPowerExtraNative; [TGF.PowerExtraNative]::Active().ToString() }
function Get-TGFPowerExtraValue {
 param([string]$Setting,[ValidateSet('AC','DC')][string]$Mode,[string]$Plan)
 $item=$script:PowerExtraItems[$Setting];if(-not $item){throw 'Unbekannte Energieoption'}
 Initialize-TGFPowerExtraNative
 [TGF.PowerExtraNative]::Read([guid]$Plan,[guid]$item.Group,[guid]$item.Guid,($Mode -eq 'AC'))
}
function Set-TGFPowerExtraNativeValue {
 param([string]$Setting,[string]$Mode,[string]$Plan,[uint32]$Value)
 $item=$script:PowerExtraItems[$Setting]
 Initialize-TGFPowerExtraNative
 [TGF.PowerExtraNative]::Write([guid]$Plan,[guid]$item.Group,[guid]$item.Guid,($Mode -eq 'AC'),$Value)
}
function Confirm-TGFPowerExtraPlan {
 param([string]$Plan)
 if ((Get-TGFPowerExtraPlan) -ne $Plan) { throw 'Energieplan gewechselt. Keine weiteren Änderungen.' }
}
function Activate-TGFPowerExtraPlan {
 param([string]$Plan)
 Confirm-TGFPowerExtraPlan $Plan
 [TGF.PowerExtraNative]::Activate([guid]$Plan)
}
function Get-TGFPowerExtraPath {
 param([string]$Setting,[string]$Mode,[string]$Plan)
 $guid=[guid]::Empty
 if(-not $script:PowerExtraItems[$Setting] -or $Mode -notin 'AC','DC' -or -not [guid]::TryParse($Plan,[ref]$guid)){throw 'Ungültige Kombination.'}
 Join-Path $script:PowerExtraFolder ("$($guid.ToString())-$Setting-$Mode.json")
}
function Get-TGFPowerExtraSnapshot {
 param([string]$Setting,[ValidateSet('AC','DC')][string]$Mode)
 $plan=Get-TGFPowerExtraPlan
 $value=Get-TGFPowerExtraValue $Setting $Mode $plan
 Confirm-TGFPowerExtraPlan $plan
 @{Plan=$plan;Setting=$Setting;Mode=$Mode;Value=[uint32]$value;Backup=(Test-Path -LiteralPath (Get-TGFPowerExtraPath $Setting $Mode $plan))}
}
function Save-TGFPowerExtraRecord {
 param([string]$Path,$Record)
 [void][IO.Directory]::CreateDirectory($script:PowerExtraFolder)
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Set-TGFPowerExtraValue {
 param([string]$Setting,[ValidateSet('AC','DC')][string]$Mode,[string]$Plan,[uint32]$Expected,[uint32]$Target)
 $item=$script:PowerExtraItems[$Setting];if(-not $item -or $Target -notin $item.Values){throw 'Zielwert nicht erlaubt.'}
 $path=Get-TGFPowerExtraPath $Setting $Mode $Plan
 Confirm-TGFPowerExtraPlan $Plan
 if((Get-TGFPowerExtraValue $Setting $Mode $Plan) -ne $Expected){throw 'Wert zwischenzeitlich geändert.'}
 if($Expected -eq $Target){throw 'Wert bereits gesetzt.'}
 if(Test-Path -LiteralPath $path){throw 'Sicherung vorhanden. Zuerst zurücknehmen.'}
 $record=@{Version=1;Setting=$Setting;Mode=$Mode;Plan=$Plan;Original=$Expected;Applied=$Target}
 Save-TGFPowerExtraRecord $path $record
 $saved=Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
 if($saved.Version -ne 1 -or $saved.Setting -ne $Setting -or $saved.Mode -ne $Mode -or $saved.Plan -ne $Plan -or $null -eq $saved.Original -or $saved.Original -ne $Expected -or $saved.Applied -ne $Target){throw 'Sicherung nicht bestätigt.'}
 Confirm-TGFPowerExtraPlan $Plan
 if((Get-TGFPowerExtraValue $Setting $Mode $Plan) -ne $Expected){throw 'Wert geändert. Sicherung bleibt erhalten.'}
 Confirm-TGFPowerExtraPlan $Plan
 Set-TGFPowerExtraNativeValue $Setting $Mode $Plan $Target
 Activate-TGFPowerExtraPlan $Plan
 if((Get-TGFPowerExtraValue $Setting $Mode $Plan) -ne $Target){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
 @{Success=$true;Backup=$path}
}
function Restore-TGFPowerExtraValue {
 param([string]$Setting,[ValidateSet('AC','DC')][string]$Mode,[string]$Plan)
 $path=Get-TGFPowerExtraPath $Setting $Mode $Plan
 $r=Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
 if($r -is [array] -or $r.Version -ne 1 -or $r.Setting -ne $Setting -or $r.Mode -ne $Mode -or $r.Plan -ne $Plan -or $r.Applied -notin $script:PowerExtraItems[$Setting].Values -or ($r.Original -isnot [int] -and $r.Original -isnot [long]) -or [int64]$r.Original -lt 0 -or [int64]$r.Original -gt [uint32]::MaxValue){throw 'Ungültige Sicherung.'}
 Confirm-TGFPowerExtraPlan $Plan
 $current=Get-TGFPowerExtraValue $Setting $Mode $Plan
 if($current -ne $r.Applied -and $current -ne $r.Original){throw 'Wert extern geändert. Sicherung bleibt erhalten.'}
 if($current -ne $r.Original){
  Confirm-TGFPowerExtraPlan $Plan
  Set-TGFPowerExtraNativeValue $Setting $Mode $Plan ([uint32]$r.Original)
  Activate-TGFPowerExtraPlan $Plan
  if((Get-TGFPowerExtraValue $Setting $Mode $Plan) -ne $r.Original){throw 'Rücknahme nicht bestätigt.'}
 }
 Remove-Item -LiteralPath $path -ErrorAction Stop
 @{Success=$true}
}