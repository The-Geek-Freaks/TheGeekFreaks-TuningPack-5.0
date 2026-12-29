#Requires -Version 5.1
function Initialize-TGFDisplayApi {
    if ('TGF.DisplayNative' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF {
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct DISPLAY_DEVICE {
  public int cb; [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string DeviceName;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceString;
  public int StateFlags; [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceID;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=128)] public string DeviceKey;
 }
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct DEVMODE {
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
  public short dmSpecVersion,dmDriverVersion,dmSize,dmDriverExtra; public int dmFields;
  public int dmPositionX,dmPositionY,dmDisplayOrientation,dmDisplayFixedOutput;
  public short dmColor,dmDuplex,dmYResolution,dmTTOption,dmCollate;
  [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
  public short dmLogPixels; public int dmBitsPerPel,dmPelsWidth,dmPelsHeight,dmDisplayFlags,dmDisplayFrequency;
  public int dmICMMethod,dmICMIntent,dmMediaType,dmDitherType,dmReserved1,dmReserved2,dmPanningWidth,dmPanningHeight;
 }
 public static class DisplayNative {
  // A PowerShell null string can be bound as an empty string. Win32 requires a null pointer for adapters.
  public static bool Adapter(uint index,ref DISPLAY_DEVICE device) { return EnumDisplayDevices(null,index,ref device,0); }
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumDisplayDevices(string name,uint index,ref DISPLAY_DEVICE device,uint flags);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern bool EnumDisplaySettings(string name,int mode,ref DEVMODE data);
 }
}
'@ -ErrorAction Stop
}
function Get-TGFDisplaySnapshot {
    Initialize-TGFDisplayApi
    $result=@()
    for ($i=0; $i -lt 64; $i++) {
        $adapter=New-Object TGF.DISPLAY_DEVICE; $adapter.cb=[Runtime.InteropServices.Marshal]::SizeOf($adapter)
        if (-not [TGF.DisplayNative]::Adapter($i,[ref]$adapter)) { break }
        if (($adapter.StateFlags -band 1) -eq 0) { continue }
        $monitors=@()
        for ($j=0; $j -lt 32; $j++) {
            $monitor=New-Object TGF.DISPLAY_DEVICE; $monitor.cb=[Runtime.InteropServices.Marshal]::SizeOf($monitor)
            if (-not [TGF.DisplayNative]::EnumDisplayDevices($adapter.DeviceName,$j,[ref]$monitor,0)) { break }
            if (($monitor.StateFlags -band 1) -ne 0) { $monitors += $monitor.DeviceString }
        }
        $current=New-Object TGF.DEVMODE; $current.dmSize=[Runtime.InteropServices.Marshal]::SizeOf($current)
        $hasCurrent=[TGF.DisplayNative]::EnumDisplaySettings($adapter.DeviceName,-1,[ref]$current)
        $modes=New-Object 'System.Collections.Generic.List[string]'
        for ($n=0; $n -lt 4096; $n++) {
            $mode=New-Object TGF.DEVMODE; $mode.dmSize=[Runtime.InteropServices.Marshal]::SizeOf($mode)
            if (-not [TGF.DisplayNative]::EnumDisplaySettings($adapter.DeviceName,$n,[ref]$mode)) { break }
            if ($mode.dmPelsWidth -gt 0 -and $mode.dmPelsHeight -gt 0 -and $mode.dmDisplayFrequency -gt 1) { $modes.Add(("{0} × {1} · {2} Hz · {3} Bit" -f $mode.dmPelsWidth,$mode.dmPelsHeight,$mode.dmDisplayFrequency,$mode.dmBitsPerPel)) }
        }
        $result += [pscustomobject]@{SourceName=$adapter.DeviceName;Adapter=$adapter.DeviceString;Monitors=$monitors;Current=if($hasCurrent){"{0} × {1} · {2} Hz · {3} Bit" -f $current.dmPelsWidth,$current.dmPelsHeight,$current.dmDisplayFrequency,$current.dmBitsPerPel}else{$null};Modes=@($modes | Select-Object -Unique)}
    }
    return $result
}
function Get-TGFAdvancedColor {
    if (-not ('TGF.AdvancedDisplay' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF {
 [StructLayout(LayoutKind.Sequential)] public struct Luid { public uint low; public int high; }
 [StructLayout(LayoutKind.Explicit, Size=72)] public struct DisplayPath {
  [FieldOffset(0)] public Luid sourceAdapter; [FieldOffset(8)] public uint sourceId;
  [FieldOffset(20)] public Luid targetAdapter; [FieldOffset(28)] public uint targetId;
  [FieldOffset(48)] public uint refreshNumerator; [FieldOffset(52)] public uint refreshDenominator;
  [FieldOffset(68)] public uint pathFlags;
 }
 [StructLayout(LayoutKind.Explicit, Size=64)] public struct DisplayMode { }
 [StructLayout(LayoutKind.Sequential)] public struct AdvancedColor {
  public uint type; public uint size; public Luid adapter; public uint id;
  public uint flags; public uint colorEncoding; public uint bitsPerColorChannel;
 }
 [StructLayout(LayoutKind.Sequential)] public struct AdvancedColor2 {
  public uint type; public uint size; public Luid adapter; public uint id;
  public uint flags; public uint colorEncoding; public uint bitsPerColorChannel; public uint activeColorMode;
 }
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct SourceName {
  public uint type; public uint size; public Luid adapter; public uint id;
  [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string name;
 }
 [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)] public struct TargetName {
  public uint type; public uint size; public Luid adapter; public uint id;
  public uint flags; public uint technology; public ushort manufacturer; public ushort product; public uint connector;
  [MarshalAs(UnmanagedType.ByValTStr,SizeConst=64)] public string friendly;
  [MarshalAs(UnmanagedType.ByValTStr,SizeConst=128)] public string path;
 }
 public static class AdvancedDisplay {
  [DllImport("user32.dll")] public static extern int GetDisplayConfigBufferSizes(uint flags, out uint paths, out uint modes);
  [DllImport("user32.dll")] public static extern int QueryDisplayConfig(uint flags, ref uint paths, [Out] DisplayPath[] pathArray, ref uint modes, [Out] DisplayMode[] modeArray, IntPtr topology);
  [DllImport("user32.dll")] public static extern int DisplayConfigGetDeviceInfo(ref AdvancedColor info);
  [DllImport("user32.dll", EntryPoint="DisplayConfigGetDeviceInfo")] public static extern int GetAdvancedColor2(ref AdvancedColor2 info);
  [DllImport("user32.dll", EntryPoint="DisplayConfigGetDeviceInfo")] public static extern int GetSource(ref SourceName info);
  [DllImport("user32.dll", EntryPoint="DisplayConfigGetDeviceInfo")] public static extern int GetTarget(ref TargetName info);
 }
}
'@ -ErrorAction Stop
    }
    [uint32]$paths=0; [uint32]$modes=0
    $flags=0x42; $drrAvailable=$true
    $rc=[TGF.AdvancedDisplay]::GetDisplayConfigBufferSizes($flags,[ref]$paths,[ref]$modes)
    if ($rc -ne 0) { $flags=2; $drrAvailable=$false; $rc=[TGF.AdvancedDisplay]::GetDisplayConfigBufferSizes($flags,[ref]$paths,[ref]$modes) }
    if ($rc -ne 0 -or $paths -eq 0 -or $paths -gt 256 -or $modes -gt 4096) { throw 'Aktive Anzeigewege nicht verfügbar.' }
    $pa=New-Object 'TGF.DisplayPath[]' $paths; $ma=New-Object 'TGF.DisplayMode[]' $modes
    $rc=[TGF.AdvancedDisplay]::QueryDisplayConfig($flags,[ref]$paths,$pa,[ref]$modes,$ma,[IntPtr]::Zero)
    if ($rc -ne 0 -and $drrAvailable) {
        $flags=2; $drrAvailable=$false
        $rc=[TGF.AdvancedDisplay]::GetDisplayConfigBufferSizes($flags,[ref]$paths,[ref]$modes)
        if ($rc -eq 0 -and $paths -gt 0 -and $paths -le 256 -and $modes -le 4096) { $pa=New-Object 'TGF.DisplayPath[]' $paths; $ma=New-Object 'TGF.DisplayMode[]' $modes; $rc=[TGF.AdvancedDisplay]::QueryDisplayConfig($flags,[ref]$paths,$pa,[ref]$modes,$ma,[IntPtr]::Zero) } else { $rc=87 }
    }
    if ($rc -ne 0) { throw 'Aktive Anzeigewege konnten nicht gelesen werden.' }
    $result=@(); for($i=0;$i -lt $paths;$i++) {
        $info=New-Object TGF.AdvancedColor; $info.type=9; $info.size=[Runtime.InteropServices.Marshal]::SizeOf($info); $info.adapter=$pa[$i].targetAdapter; $info.id=$pa[$i].targetId
        $rc=[TGF.AdvancedDisplay]::DisplayConfigGetDeviceInfo([ref]$info)
        $info2=New-Object TGF.AdvancedColor2; $info2.type=15; $info2.size=[Runtime.InteropServices.Marshal]::SizeOf($info2); $info2.adapter=$pa[$i].targetAdapter; $info2.id=$pa[$i].targetId
        $rc2=[TGF.AdvancedDisplay]::GetAdvancedColor2([ref]$info2)
        $source=New-Object TGF.SourceName; $source.type=1; $source.size=[Runtime.InteropServices.Marshal]::SizeOf($source); $source.adapter=$pa[$i].sourceAdapter; $source.id=$pa[$i].sourceId
        $target=New-Object TGF.TargetName; $target.type=2; $target.size=[Runtime.InteropServices.Marshal]::SizeOf($target); $target.adapter=$pa[$i].targetAdapter; $target.id=$pa[$i].targetId
        $sourceResult=[TGF.AdvancedDisplay]::GetSource([ref]$source); $targetResult=[TGF.AdvancedDisplay]::GetTarget([ref]$target)
        $hz=if ($pa[$i].refreshDenominator -gt 0) { [math]::Round([double]$pa[$i].refreshNumerator / $pa[$i].refreshDenominator,3) } else { $null }
        $result += [pscustomobject]@{Available=($rc -eq 0);Supported=[bool]($info.flags -band 1);Enabled=[bool]($info.flags -band 2);Bits=$info.bitsPerColorChannel;Source=if($sourceResult -eq 0){$source.name}else{$null};Monitor=if($targetResult -eq 0){$target.friendly}else{$null};RefreshHz=$hz;DrrAvailable=$drrAvailable;DrrEnabled=[bool]($pa[$i].pathFlags -band 0x10);HdrAvailable=($rc2 -eq 0);HdrMode=if($rc2 -eq 0){[int]$info2.activeColorMode}else{$null}}
    }
    return $result
}
function Get-TGFDisplayLab {
    $rows=New-Object 'System.Collections.Generic.List[object]'
    function Add-DisplayRow($section,$title,$status,$value,$detail,$uri) { $rows.Add([pscustomobject]@{Section=$section;Title=$title;Status=$status;Value=[string]$value;Detail=[string]$detail;SettingsUri=[string]$uri}) }
    try {
        $displays=@(Get-TGFDisplaySnapshot)
        if (-not $displays.Count) { throw 'Keine aktiven Anzeigen gemeldet.' }
        $number=0
        foreach($display in $displays) {
            $number++
            $monitors=if ($display.Monitors.Count) { $display.Monitors -join ', ' } else { 'Monitorname nicht gemeldet' }
            $current=if ($display.Current) {$display.Current} else {'Aktueller Modus nicht verfügbar'}
            Add-DisplayRow 'Anzeige' ("Ausgang {0}" -f $number) 'Info' $current ("Grafikadapter: {0}`nMonitor: {1}`nDie Ausgabezuordnung und der aktive Modus stammen aus EnumDisplayDevices und EnumDisplaySettings." -f $display.Adapter,$monitors) 'ms-settings:display-advanced'
            $status=if ($display.Modes.Count) {'Info'} else {'Unknown'}
            $modes=if ($display.Modes.Count) {$display.Modes -join "`n"} else {'Keine Modi gemeldet.'}
            Add-DisplayRow 'Anzeige' ("Verfügbare Modi {0}" -f $number) $status ("{0} Modi" -f $display.Modes.Count) $modes 'ms-settings:display-advanced'
        }
    } catch { Add-DisplayRow 'Anzeige' 'Anzeigetopologie' 'Unknown' '' 'Windows-Anzeigeinformationen konnten nicht gelesen werden.' 'ms-settings:display' }
    try {
        $colors=@(Get-TGFAdvancedColor); if (-not $colors.Count) { throw 'Keine aktiven Anzeigewege.' }
        $i=0; foreach($color in $colors) {
            $i++
            $matching=@($displays | Where-Object { $_.SourceName -and $_.SourceName -eq $color.Source })
            $monitor=if ($color.Monitor) { $color.Monitor } elseif ($matching.Count -and $matching[0].Monitors.Count) { $matching[0].Monitors -join ', ' } else { 'Monitor nicht zugeordnet' }
            if ($color.DrrAvailable) { $drr=if($color.DrrEnabled){'Aktiv'}else{'Nicht aktiviert'}; Add-DisplayRow 'Anzeige' ("Dynamische Bildwiederholrate, Anzeigeweg {0}" -f $i) 'Info' $drr 'Windows meldet, ob dieser Anzeigeweg dynamisches Umschalten konfiguriert. Das ist keine Aussage über VRR beim Spielen.' 'ms-settings:display-advanced' } else { Add-DisplayRow 'Anzeige' ("Dynamische Bildwiederholrate, Anzeigeweg {0}" -f $i) 'Unknown' '' 'Die dafür nötige Windows-Abfrage ist nicht verfügbar.' 'ms-settings:display-advanced' }
            if ($color.HdrAvailable -and $color.HdrMode -in @(0,1,2)) { $hdr=if($color.HdrMode -eq 2){'HDR aktiv'}elseif($color.HdrMode -eq 1){'WCG aktiv'}else{'SDR aktiv'}; Add-DisplayRow 'Grafik' ("HDR-Modus, Anzeigeweg {0}" -f $i) 'Info' $hdr 'Aktueller Windows-Farbmodus laut Advanced Color Info 2. Der Wert bestätigt keine HDR-Ausgabe einer einzelnen Anwendung.' 'ms-settings:display' } else { Add-DisplayRow 'Grafik' ("HDR-Modus, Anzeigeweg {0}" -f $i) 'Unknown' '' 'Diese Windows-Version oder der Treiber stellt Advanced Color Info 2 nicht bereit.' 'ms-settings:display' }
            if ($null -ne $color.RefreshHz -and $color.RefreshHz -gt 0) { Add-DisplayRow 'Anzeige' ("Bildwiederholrate, Anzeigeweg {0}" -f $i) 'Info' ("{0} Hz · {1}" -f $color.RefreshHz,$monitor) 'Windows QueryDisplayConfig meldet die Bildwiederholrate des aktiven Anzeigewegs als Bruch. Dynamische Bildwiederholrate und VRR lassen sich daraus nicht zuverlässig bestimmen.' 'ms-settings:display-advanced' }
            if (-not $color.Available) { Add-DisplayRow 'Grafik' ("Erweiterte Farbe, Anzeigeweg {0}" -f $i) 'Unknown' '' 'Der Treiber meldet keinen Farbst​atus für diesen Anzeigeweg.' 'ms-settings:display'; continue }
            $value=if ($color.Enabled) { 'Aktiviert' } elseif ($color.Supported) { 'Unterstützt, derzeit deaktiviert' } else { 'Nicht als unterstützt gemeldet' }
            Add-DisplayRow 'Grafik' ("Erweiterte Farbe, Anzeigeweg {0}" -f $i) 'Info' $value ("{0} · Windows Advanced Color meldet {1} Bit je Farbkanal. Dieser Wert allein bestätigt keine HDR-Wiedergabe einer Anwendung." -f $monitor,$color.Bits) 'ms-settings:display'
        }
    } catch { Add-DisplayRow 'Grafik' 'Erweiterte Farbe' 'Unknown' '' 'Windows oder der Anzeigetreiber meldet keinen auswertbaren Advanced-Color-Zustand.' 'ms-settings:display' }
    Add-DisplayRow 'Grafik' 'Variable Bildwiederholrate (VRR)' 'Unknown' '' 'Der tatsächliche VRR-Zustand wird nicht zuverlässig erkannt. In den Grafiktreiber- oder Windows-Einstellungen prüfen.' 'ms-settings:display'
    Add-DisplayRow 'Grafik' 'Resizable BAR' 'Unknown' '' 'Windows meldet hier keinen verlässlichen Resizable-BAR-Status. Hersteller-Treibertool oder Firmware-Informationen prüfen.' 'ms-settings:display-advancedgraphics'
    try {
        $smi=Get-Command nvidia-smi.exe -CommandType Application -ErrorAction Stop | Select-Object -First 1
        $values=@(& $smi.Source '-q' '-d' 'MEMORY' 2>&1)
        if ($LASTEXITCODE -ne 0 -or -not $values.Count) { throw 'BAR1-Werte nicht verfügbar.' }
        $found=0; $gpu=0; $inBar=$false
        foreach ($line in $values) {
            if ($line -match '^GPU\s+') { $gpu++; $inBar=$false; continue }
            if ($line -match '^\s*BAR1 Memory Usage\s*$') { $inBar=$true; continue }
            if ($inBar -and $line -match '^\s*Total\s*:\s*(\d+)\s*(MiB|MB)\s*$') {
                $found++; Add-DisplayRow 'Grafik' 'NVIDIA BAR1-Kapazität' 'Info' ("NVIDIA GPU {0} · {1} {2}" -f $gpu,$Matches[1],$Matches[2]) 'BAR1-Größe laut nvidia-smi. Dieser Wert beweist den Resizable-BAR-Zustand nicht.' 'ms-settings:display-advancedgraphics'; $inBar=$false
            }
        }
        if (-not $found) { throw 'BAR1-Werte nicht lesbar.' }
    } catch { Add-DisplayRow 'Grafik' 'NVIDIA BAR1-Kapazität' 'Unknown' '' 'Kein auswertbarer BAR1-Wert über nvidia-smi verfügbar.' '' }
    Add-DisplayRow 'Grafik' 'Spiele und Fenstermodus' 'Info' 'Windows-Grafikeinstellungen öffnen' 'Pro Spiel können Grafikprozessor und Optimierungen für Spiele im Fenstermodus in Windows eingestellt werden. Die Verfügbarkeit hängt von Windows und Gerät ab.' 'ms-settings:display-advancedgraphics'
    $paths=@(@{Name='DirectX';Path=(Join-Path $env:LOCALAPPDATA 'D3DSCache')},@{Name='NVIDIA DXCache';Path=(Join-Path $env:LOCALAPPDATA 'NVIDIA\DXCache')},@{Name='NVIDIA GLCache';Path=(Join-Path $env:LOCALAPPDATA 'NVIDIA\GLCache')})
    foreach($cache in $paths) {
        try {
            if (-not (Test-Path -LiteralPath $cache.Path)) { Add-DisplayRow 'Cache' $cache.Name 'Unknown' '' 'Verzeichnis nicht vorhanden oder nicht zugänglich.' ''; continue }
            $files=@(Get-ChildItem -LiteralPath $cache.Path -File -Recurse -ErrorAction Stop | Where-Object { -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) })
            $size=($files | Measure-Object Length -Sum).Sum
            Add-DisplayRow 'Cache' $cache.Name 'Info' ("{0} MB · {1} Dateien" -f [math]::Round($size/1MB,1),$files.Count) 'Nur vorhandene Dateien gezählt. Der Cache wird nicht verändert.' ''
        } catch { Add-DisplayRow 'Cache' $cache.Name 'Unknown' '' 'Cache-Größe nicht vollständig lesbar.' '' }
    }
    return $rows.ToArray()
}
