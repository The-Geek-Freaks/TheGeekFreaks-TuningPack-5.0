#Requires -Version 5.1
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\InputLab.ps1')
if (-not (Get-Command Get-TGFMousePlan -ErrorAction SilentlyContinue)) { . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\MouseFix.ps1') }
function Show-TGFInputLab {
    [CmdletBinding()] param($Owner, [switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    if (-not ('TGF.InputLab.RawMouse' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Text;
using System.Runtime.InteropServices;
namespace TGF.InputLab {
 public class RawMouse {
  [StructLayout(LayoutKind.Sequential)] struct Device { public ushort Page,Usage; public uint Flags; public IntPtr Target; }
  [DllImport("user32.dll", SetLastError=true)] static extern bool RegisterRawInputDevices(Device[] d,uint n,uint size);
  [DllImport("user32.dll", SetLastError=true)] static extern uint GetRawInputData(IntPtr h,uint c,IntPtr p,ref uint size,uint header);
  [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern uint GetRawInputDeviceInfo(IntPtr device,uint command,StringBuilder data,ref uint size);
  class Series { public readonly List<double> Samples=new List<double>(), Movements=new List<double>(); public long Last; }
  readonly Dictionary<IntPtr,Series> series=new Dictionary<IntPtr,Series>();
  public void Register(IntPtr hwnd) { var d=new Device {Page=1,Usage=2,Target=hwnd}; if(!RegisterRawInputDevices(new[]{d},1,(uint)Marshal.SizeOf(typeof(Device)))) throw new System.ComponentModel.Win32Exception(); }
  public void Stop() { var d=new Device {Page=1,Usage=2,Flags=1,Target=IntPtr.Zero}; RegisterRawInputDevices(new[]{d},1,(uint)Marshal.SizeOf(typeof(Device))); }
  public void Reset() { series.Clear(); }
  public void Accept(IntPtr h) { uint n=0, head=(uint)(IntPtr.Size==8?24:16); if(GetRawInputData(h,0x10000003,IntPtr.Zero,ref n,head)!=0 || n<head+24 || n>4096) return; IntPtr p=Marshal.AllocHGlobal((int)n); try { if(GetRawInputData(h,0x10000003,p,ref n,head)!=n || Marshal.ReadInt32(p)!=0) return; IntPtr device=Marshal.ReadIntPtr(p,8); Series s; if(!series.TryGetValue(device,out s)) {s=new Series(); series.Add(device,s);} long t=Stopwatch.GetTimestamp(); if(s.Last!=0 && s.Samples.Count<20000) s.Samples.Add((t-s.Last)*1000.0/Stopwatch.Frequency); s.Last=t; int x=Marshal.ReadInt32(p,(int)head+12),y=Marshal.ReadInt32(p,(int)head+16); if(s.Movements.Count<20000) s.Movements.Add(Math.Sqrt((double)x*x+(double)y*y)); } finally { Marshal.FreeHGlobal(p); } }
  public IntPtr[] Devices { get {var a=new IntPtr[series.Count]; series.Keys.CopyTo(a,0); return a;} }
  public string Name(IntPtr device) { uint n=0; GetRawInputDeviceInfo(device,0x20000007,null,ref n); if(n==0||n>4096) return "Unbekannt"; var s=new StringBuilder((int)n); return GetRawInputDeviceInfo(device,0x20000007,s,ref n)==uint.MaxValue?"Unbekannt":s.ToString(); }
  public double[] Samples(IntPtr device) { Series s; return series.TryGetValue(device,out s)?s.Samples.ToArray():new double[0]; }
  public double[] Movements(IntPtr device) { Series s; return series.TryGetValue(device,out s)?s.Movements.ToArray():new double[0]; }
 }
}
'@
    }
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · USB und Eingabe" Width="1080" Height="760" MinWidth="850" MinHeight="600" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner"><Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#392551"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,7"/><Setter Property="Margin" Value="0,0,8,0"/></Style><Style TargetType="TextBox"><Setter Property="Background" Value="#262530"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="8"/></Style><Style TargetType="TabItem"><Setter Property="Padding" Value="12,8"/></Style></Window.Resources><Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.1    /    GAMING &amp; GERÄTE" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="USB und Eingabe" FontSize="26" FontWeight="Bold" Margin="0,0,0,14"/></StackPanel><TabControl Grid.Row="1" Background="#201F29"><TabItem Header="USB-Geräte"><Grid Margin="12"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><TextBlock Text="Geräte und übergeordnete Knoten. Verbindungsgeschwindigkeit wird nur bei verlässlichem Nachweis angezeigt." TextWrapping="Wrap" Foreground="#D7D5E4"/><TreeView x:Name="Devices" Grid.Row="1" Background="#262530" Foreground="White" Margin="0,12"/><StackPanel Grid.Row="2" Orientation="Horizontal"><Button x:Name="Refresh" Content="Aktualisieren"/><Button x:Name="DeviceManager" Content="Geräte-Manager öffnen"/><TextBlock Text="Energieverwaltung: Gerät wählen und Eigenschaften öffnen." Foreground="#D7D5E4" VerticalAlignment="Center"/></StackPanel></Grid></TabItem><TabItem Header="Mausmessung"><StackPanel Margin="16"><TextBlock Text="Maus im aktiven Fenster bewegen. Raw Input misst Ereignisabstände, keine eingestellte USB-Pollingrate." TextWrapping="Wrap" Foreground="#D7D5E4"/><Button x:Name="Reset" Content="Messung zurücksetzen" HorizontalAlignment="Left" Margin="0,12"/><TextBlock x:Name="Rate" Text="Noch keine Bewegung gemessen" FontSize="17"/><Canvas x:Name="Plot" Height="190" Background="#262530" Margin="0,16" ClipToBounds="True"/><TextBlock Text="Balken: relative Bewegungsgröße je eingegangenem Ereignis" Foreground="#D7D5E4"/></StackPanel></TabItem><TabItem Header="Tastatur"><StackPanel Margin="16"><TextBlock Text="Feld fokussieren und eine Taste gedrückt halten. Nur Zeitabstände werden ausgewertet, keine Tasten gespeichert." TextWrapping="Wrap" Foreground="#D7D5E4"/><TextBox x:Name="KeyFocus" Margin="0,14" IsReadOnly="True" Text="Hier klicken und Taste gedrückt halten"/><TextBlock x:Name="KeyResult" Text="Noch keine Wiederholung gemessen" FontSize="17"/></StackPanel></TabItem><TabItem Header="TGF Mauskurven"><StackPanel Margin="16"><TextBlock Text="Originalkurven des TGF Mouse Tuning Pack. Anzeige ohne Änderung an Windows." TextWrapping="Wrap" Foreground="#D7D5E4"/><ComboBox x:Name="Scale" Width="150" HorizontalAlignment="Left" Margin="0,12"/><Canvas x:Name="Curve" Height="230" Background="#262530"/><TextBlock x:Name="CurveData" Foreground="#D7D5E4" Margin="0,12"/></StackPanel></TabItem></TabControl><TextBlock x:Name="Status" Grid.Row="2" Margin="0,12,0,0" Foreground="#BDBBD0" Text="Bereit"/></Grid></Window>
'@
    $xaml=$xaml.Replace('<TabControl Grid.Row=', '<TabControl x:Name="Tabs" Grid.Row=')
    $window=[Windows.Markup.XamlReader]::Parse($xaml)
    if ($Owner) { $window.Owner=$Owner }
    $ui=@{}; foreach($name in 'Devices','Refresh','DeviceManager','Reset','Rate','Plot','KeyFocus','KeyResult','Scale','Curve','CurveData','Status') { $ui[$name]=$window.FindName($name) }
    $mouseChoice=[Windows.Controls.ComboBox]::new(); $mouseChoice.Margin='0,4,0,8'; $mouseChoice.ToolTip='Gerät auswählen, das während der Messung bewegt wurde'; $ui.Rate.Parent.Children.Insert(2,$mouseChoice)
    $history=[Windows.Controls.TextBox]::new(); $history.IsReadOnly=$true; $history.AcceptsReturn=$true; $history.TextWrapping='Wrap'; $history.VerticalScrollBarVisibility='Auto'; $history.Text='Ereignisse werden geladen …'; $history.Margin=12
    $historyTab=[Windows.Controls.TabItem]::new(); $historyTab.Header='Geräteereignisse'; $historyTab.Content=$history; $null=$window.FindName('Tabs').Items.Add($historyTab)
    $state=@{Mouse=[TGF.InputLab.RawMouse]::new(); Hook=$null; Source=$null; LastKey=0L; Keys=[collections.generic.list[double]]::new(); Scanner=$null; ScanAsync=$null}
    $corePath=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\InputLab.ps1'
    $refresh={
        try {
            if($state.Scanner) { return }
            $state.Scanner=[PowerShell]::Create(); $null=$state.Scanner.AddScript('param($path) . $path; $rows=@(Get-TGFInputDevices); $events=@(); $problem=$null; try {$events=@(Get-TGFInputDeviceEvents)} catch {$problem=$_.Exception.Message}; [pscustomobject]@{Rows=$rows; Events=$events; Problem=$problem}').AddArgument($corePath)
            $state.ScanAsync=$state.Scanner.BeginInvoke(); $ui.Refresh.IsEnabled=$false; $ui.Status.Text='Geräte werden eingelesen …'
        } catch { $ui.Status.Text="Geräteliste konnte nicht gelesen werden: $($_.Exception.Message)"; if($state.Scanner) {$state.Scanner.Dispose(); $state.Scanner=$null}; $ui.Refresh.IsEnabled=$true }
    }.GetNewClosure()
    $finishScan={
        try {
            $report=@($state.Scanner.EndInvoke($state.ScanAsync)); if($state.Scanner.HadErrors) { throw $state.Scanner.Streams.Error[0] }; $rows=@($report[0].Rows); $ui.Devices.Items.Clear(); $nodes=@{}
            foreach($row in $rows) { $node=[Windows.Controls.TreeViewItem]::new(); $node.Header="$($row.Name) [$($row.Status)] · Geschwindigkeit: $($row.Speed)"; $node.Tag=$row; $nodes[$row.Id]=$node }
            foreach($row in $rows) { $node=$nodes[$row.Id]; if($row.Parent -and $nodes.ContainsKey([string]$row.Parent) -and $row.Parent -ne $row.Id) { $null=$nodes[[string]$row.Parent].Items.Add($node) } else { $null=$ui.Devices.Items.Add($node) } }
            $template='{0} Geräte. Nicht aktive Einträge sind kein zeitlich belegter Trennungsverlauf.'
            $ui.Status.Text=($(if('TgfLanguage' -as [type]){[TgfLanguage]::Text($template)}else{$template}) -f $rows.Count)
            $shared=@(Get-TGFInputSharedControllers $rows); $sharedText=if($shared.Count) { "Gemeinsame Controller für Kamera/Audio/Capture (keine Bandbreitenmessung):`r`n" + (($shared | ForEach-Object {"$($_.Controller): $($_.Devices -join ', ')"}) -join "`r`n") + "`r`n`r`n" } else { 'Keine Zuordnung mehrerer Kamera-, Audio- oder Capture-Endpunkte zu einem Controller nachgewiesen.' + "`r`n`r`n" }
            if($report[0].Problem) { $history.Text=$sharedText+"Ereignisprotokoll nicht verfügbar: $($report[0].Problem)" } else { $history.Text=$sharedText+"Windows-Protokoll, letzte 14 Tage, höchstens 500 Ereignisse insgesamt. Entfernen eines Geräteknotens beweist kein physisches Abziehen.`r`n`r`n" + ((@($report[0].Events) | ForEach-Object {"$($_.Time) · $($_.Action) · $($_.Id)"}) -join "`r`n") }
        } catch { $ui.Status.Text="Geräteliste konnte nicht gelesen werden: $($_.Exception.Message)" }
        finally { $state.Scanner.Dispose(); $state.Scanner=$null; $state.ScanAsync=$null; $ui.Refresh.IsEnabled=$true }
    }.GetNewClosure()
    $ui.Refresh.Add_Click({ & $refresh }.GetNewClosure())
    $ui.DeviceManager.Content='Geräteeigenschaften öffnen'
    $ui.DeviceManager.Add_Click({ try { $selected=$ui.Devices.SelectedItem; if(-not $selected -or -not $selected.Tag.Id) { $ui.Status.Text='Bitte zuerst ein Gerät auswählen.'; return }; $id=[string]$selected.Tag.Id; if($id -match '["\r\n]') {throw 'Ungültige Geräte-ID'}; Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\rundll32.exe') -ArgumentList "devmgr.dll,DeviceProperties_RunDLL /DeviceID `"$id`"" } catch { $ui.Status.Text='Geräteeigenschaften konnten nicht geöffnet werden.' } }.GetNewClosure())
    $ui.Reset.Add_Click({ $state.Mouse.Reset(); $mouseChoice.Items.Clear(); $ui.Rate.Text='Noch keine Bewegung gemessen'; $ui.Plot.Children.Clear() }.GetNewClosure())
    foreach($scale in 100,125,150,175,200,225,250,300,350) { $null=$ui.Scale.Items.Add($scale) }
    $ui.Scale.Add_SelectionChanged({ $points=@(Get-TGFInputCurvePoints ([int]$ui.Scale.SelectedItem)); $ui.Curve.Children.Clear(); $line=[Windows.Shapes.Polyline]::new(); $line.Stroke=[Windows.Media.Brushes]::MediumPurple; $line.StrokeThickness=3; $maxX=[double]$points[-1].X; $maxY=[double]$points[-1].Y; foreach($p in $points) {$line.Points.Add([Windows.Point]::new(15+600*$p.X/$maxX,215-200*$p.Y/$maxY))}; $null=$ui.Curve.Children.Add($line); $ui.CurveData.Text="5 Originalpunkte · Skalierung $($ui.Scale.SelectedItem) %" }.GetNewClosure())
    $ui.Scale.SelectedIndex=0
    $ui.KeyFocus.Add_PreviewKeyDown({ param($sender,$event) $now=[Diagnostics.Stopwatch]::GetTimestamp(); if($event.IsRepeat -and $state.LastKey -ne 0) { $state.Keys.Add(($now-$state.LastKey)*1000.0/[Diagnostics.Stopwatch]::Frequency); $s=Get-TGFInputIntervals $state.Keys.ToArray(); $ui.KeyResult.Text="Wiederholungen: $($s.Count) · Median: $($s.Median) ms · P95: $($s.P95) ms" }; $state.LastKey=$now; $event.Handled=$true }.GetNewClosure())
    $ui.KeyFocus.Add_LostKeyboardFocus({ $state.LastKey=0; $state.Keys.Clear() }.GetNewClosure())
    $window.Add_SourceInitialized({ $state.Source=[Windows.Interop.HwndSource]::FromHwnd(([Windows.Interop.WindowInteropHelper]::new($window)).Handle); $state.Hook=[Windows.Interop.HwndSourceHook]{param($hwnd,$msg,$w,$l,[ref]$handled) if($msg -eq 0x00ff) {$state.Mouse.Accept($l)}; [IntPtr]::Zero }.GetNewClosure(); $state.Source.AddHook($state.Hook); try {$state.Mouse.Register($state.Source.Handle)} catch {$ui.Status.Text="Raw Input nicht verfügbar: $($_.Exception.Message)"} }.GetNewClosure())
    $timer=[Windows.Threading.DispatcherTimer]::new(); $timer.Interval=[timespan]::FromMilliseconds(500)
    $timer.Add_Tick({ if($state.ScanAsync -and $state.ScanAsync.IsCompleted) { & $finishScan }; foreach($handle in $state.Mouse.Devices) { $found=$false; foreach($item in $mouseChoice.Items) { if($item.Tag -eq $handle) {$found=$true;break} }; if(-not $found) {$item=[Windows.Controls.ComboBoxItem]::new();$item.Tag=$handle;$item.Content=$state.Mouse.Name($handle);$null=$mouseChoice.Items.Add($item);if($mouseChoice.SelectedIndex -lt 0){$mouseChoice.SelectedIndex=0}} }; if(-not $mouseChoice.SelectedItem) {return}; $handle=[IntPtr]$mouseChoice.SelectedItem.Tag; $s=Get-TGFInputIntervals ($state.Mouse.Samples($handle)); if($s.Count) { $ui.Rate.Text="Messereignisse: $($s.Count) · $($s.Hertz) Hz · Median $($s.Median) ms · P95 $($s.P95) ms"; if($s.Count -ge 20000) {$ui.Rate.Text += " · Messgrenze erreicht, bitte zurücksetzen"}; $values=@($state.Mouse.Movements($handle) | Select-Object -Last 100); $ui.Plot.Children.Clear(); $max=($values | Measure-Object -Maximum).Maximum; if($max -gt 0) { for($i=0;$i -lt $values.Count;$i++){ $bar=[Windows.Shapes.Rectangle]::new(); $bar.Width=5; $bar.Height=160*$values[$i]/$max; $bar.Fill=[Windows.Media.Brushes]::MediumPurple; [Windows.Controls.Canvas]::SetLeft($bar,8+$i*7); [Windows.Controls.Canvas]::SetTop($bar,175-$bar.Height); $null=$ui.Plot.Children.Add($bar) } } } }.GetNewClosure())
    $window.Add_ContentRendered({ & $refresh; $timer.Start() }.GetNewClosure())
    $window.Add_Closed({ $timer.Stop(); if($state.Scanner) {$state.Scanner.Stop(); $state.Scanner.Dispose(); $state.Scanner=$null}; $state.Mouse.Stop(); if($state.Source -and $state.Hook) {$state.Source.RemoveHook($state.Hook)} }.GetNewClosure())
    if ($SelfTest) { return [pscustomobject]@{Window=$window; Controls=$ui} }
    $null=$window.ShowDialog()
}
