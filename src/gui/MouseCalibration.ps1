param([ValidateSet('de','en')][string]$Language='de',[switch]$SelfTest)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
function Get-TGFMouseDpiEstimate {
 param([double]$Counts,[double]$Centimeters)
 if([double]::IsNaN($Counts) -or [double]::IsInfinity($Counts) -or $Counts -le 0 -or [double]::IsNaN($Centimeters) -or [double]::IsInfinity($Centimeters) -or $Centimeters -lt 0.1 -or $Centimeters -gt 500){throw 'Invalid measurement.'}
 [math]::Round($Counts/($Centimeters/2.54),0)
}

function Initialize-TGFMouseRawInput {
 if('TGF.MouseRawInput' -as [type]){return}
 Add-Type -ReferencedAssemblies @([Windows.Interop.HwndSource].Assembly.Location,[Windows.Threading.Dispatcher].Assembly.Location,'System.dll') -TypeDefinition @"
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace TGF {
 public static class MouseRawInput {
  // WM_INPUT can be delivered hundreds of times per second. Collect just
  // aggregate motion on the WPF window thread while this window has focus.
  public static long X, AbsX, Y, Packets;
  public static string Failure;
  public static void Reset(){X=AbsX=Y=Packets=0; Failure=null;}
  public static readonly System.Windows.Interop.HwndSourceHook Listener = HandleMotion;
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  static IntPtr HandleMotion(IntPtr window,int msg,IntPtr wp,IntPtr lp,ref bool handled) {
   if(msg==255 && wp==IntPtr.Zero && window==GetForegroundWindow() && Failure==null){
    try {
     var move=Read(lp);
     if(move[0]!=0 || move[1]!=0){
      X+=move[0]; AbsX+=Math.Abs((long)move[0]); Y+=Math.Abs((long)move[1]); Packets++;
     }
    } catch(Exception ex) { Failure=ex.Message; }
   }
   return IntPtr.Zero;
  }
  [StructLayout(LayoutKind.Sequential)] struct Device {public ushort Page,Usage;public uint Flags;public IntPtr Target;}
  [DllImport("user32.dll",SetLastError=true)] static extern uint GetRegisteredRawInputDevices(IntPtr p,ref uint n,uint size);
  [DllImport("user32.dll",SetLastError=true)] static extern bool RegisterRawInputDevices(Device[] d,uint n,uint size);
  [DllImport("user32.dll",SetLastError=true)] static extern uint GetRawInputData(IntPtr raw,uint command,IntPtr data,ref uint size,uint header);
  static Device[] Registered(){uint count=0,size=(uint)Marshal.SizeOf(typeof(Device));uint r=GetRegisteredRawInputDevices(IntPtr.Zero,ref count,size);if(r==uint.MaxValue||count>1024)throw new Win32Exception(Marshal.GetLastWin32Error());if(count==0)return new Device[0];IntPtr p=Marshal.AllocHGlobal((int)(count*size));try{r=GetRegisteredRawInputDevices(p,ref count,size);if(r==uint.MaxValue)throw new Win32Exception(Marshal.GetLastWin32Error());var result=new Device[count];for(int i=0;i<result.Length;i++)result[i]=(Device)Marshal.PtrToStructure(IntPtr.Add(p,(int)(i*size)),typeof(Device));return result;}finally{Marshal.FreeHGlobal(p);}}
  public static void Start(IntPtr hwnd){foreach(var d in Registered())if(d.Page==1&&d.Usage==2)throw new InvalidOperationException("Mouse Raw Input already registered in this process.");var x=new[]{new Device{Page=1,Usage=2,Flags=0,Target=hwnd}};if(!RegisterRawInputDevices(x,1,(uint)Marshal.SizeOf(typeof(Device))))throw new Win32Exception(Marshal.GetLastWin32Error());}
  public static void Stop(IntPtr hwnd){foreach(var d in Registered())if(d.Page==1&&d.Usage==2&&d.Target==hwnd){var x=new[]{new Device{Page=1,Usage=2,Flags=1,Target=IntPtr.Zero}};if(!RegisterRawInputDevices(x,1,(uint)Marshal.SizeOf(typeof(Device))))throw new Win32Exception(Marshal.GetLastWin32Error());return;}}
  public static int[] Read(IntPtr raw){uint size=0,header=(uint)(IntPtr.Size==8?24:16);if(GetRawInputData(raw,0x10000003,IntPtr.Zero,ref size,header)==uint.MaxValue||size<header+24||size>4096)throw new InvalidOperationException("Invalid Raw Input packet.");IntPtr p=Marshal.AllocHGlobal((int)size);try{if(GetRawInputData(raw,0x10000003,p,ref size,header)!=size)throw new Win32Exception(Marshal.GetLastWin32Error());if(Marshal.ReadInt32(p,0)!=0)return new[]{0,0};int off=(int)header;if((Marshal.ReadInt16(p,off)&1)!=0)return new[]{0,0};return new[]{Marshal.ReadInt32(p,off+12),Marshal.ReadInt32(p,off+16)};}finally{Marshal.FreeHGlobal(p);}}
 }
}
"@ -ErrorAction Stop
}

Initialize-TGFMouseRawInput
$en=$Language -eq 'en'
$w=[Windows.Window]::new();$w.Title=if($en){'TGF · Mouse calibration'}else{'TGF · Mauskalibrierung'};$w.Width=620;$w.Height=380;$w.WindowStartupLocation='CenterScreen';$w.Background='#131218';$w.Foreground='White'
$panel=[Windows.Controls.StackPanel]::new();$panel.Margin='22';$w.Content=$panel
$note=[Windows.Controls.TextBlock]::new();$note.TextWrapping='Wrap';$note.FontSize=16;$note.Text=if($en){'Estimate only: while this window is active, move the mouse horizontally in one direction over the measured distance. Raw counts do not prove hardware DPI.'}else{'Nur Schätzung: Maus im aktiven Fenster horizontal in eine Richtung über die gemessene Strecke bewegen. Raw-Input-Zähler belegen keine Hardware-DPI.'};[void]$panel.Children.Add($note)
$distance=[Windows.Controls.TextBox]::new();$distance.Width=80;$distance.HorizontalAlignment='Left';$distance.Margin='0,14,0,6';$distance.Text='10';[void]$panel.Children.Add($distance)
$label=[Windows.Controls.TextBlock]::new();$label.Text='cm';[void]$panel.Children.Add($label)
$buttons=[Windows.Controls.WrapPanel]::new();$buttons.Margin='0,12,0,8';[void]$panel.Children.Add($buttons)
$start=[Windows.Controls.Button]::new();$start.Content=if($en){'Start measurement'}else{'Messung starten'};$start.Padding='12,7';$start.Margin='0,0,8,0';[void]$buttons.Children.Add($start)
$stop=[Windows.Controls.Button]::new();$stop.Content=if($en){'Stop and estimate'}else{'Beenden und schätzen'};$stop.Padding='12,7';$stop.IsEnabled=$false;[void]$buttons.Children.Add($stop)
$output=[Windows.Controls.TextBlock]::new();$output.TextWrapping='Wrap';$output.Margin='0,12,0,0';[void]$panel.Children.Add($output)
$state=@{Measuring=$false;Registered=$false;X=0.0;AbsX=0.0;Y=0.0;Failure='';Source=$null;Hook=$null;Handle=[IntPtr]::Zero}
$cleanup={
 $state.Measuring=$false
 $state.X=[TGF.MouseRawInput]::X
 $state.AbsX=[TGF.MouseRawInput]::AbsX
 $state.Y=[TGF.MouseRawInput]::Y
 $state.Failure=[TGF.MouseRawInput]::Failure
 try{if($state.Registered){[TGF.MouseRawInput]::Stop($state.Handle);$state.Registered=$false}}
 finally{if($state.Source -and $state.Hook){$state.Source.RemoveHook($state.Hook);$state.Hook=$null};$start.IsEnabled=$true;$stop.IsEnabled=$false}
}
$start.Add_Click({
 try{
  if(-not $w.IsActive){throw 'Window must be active.'}
  $state.Source=[Windows.PresentationSource]::FromVisual($w);if(-not $state.Source){throw 'Window handle unavailable.'}
  $state.Handle=$state.Source.Handle;$state.X=0.0;$state.AbsX=0.0;$state.Y=0.0;$state.Failure=''
  [TGF.MouseRawInput]::Reset()
  $state.Hook=[TGF.MouseRawInput]::Listener
  $state.Source.AddHook($state.Hook);[TGF.MouseRawInput]::Start($state.Handle);$state.Registered=$true;$state.Measuring=$true;$start.IsEnabled=$false;$stop.IsEnabled=$true
  $output.Text=if($en){'Move horizontally, then press Enter without moving back.'}else{'Waagerecht bewegen und ohne Zurückfahren die Eingabetaste drücken.'}
  $stop.IsDefault=$true
  $null=$stop.Focus()
 }catch{try{& $cleanup}catch{};$output.Text=$_.Exception.Message}
})
$stop.Add_Click({try{& $cleanup;if($state.Failure){throw $state.Failure};$cm=0.0;if(-not [double]::TryParse($distance.Text,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::CurrentCulture,[ref]$cm)){throw 'Invalid distance.'};if([math]::Abs($state.X) -le 0 -or $state.Y -gt [math]::Abs($state.X)*0.3 -or $state.AbsX -gt [math]::Abs($state.X)*1.1){throw $(if($en){'Movement was too vertical, reversed direction or was insufficient.'}else{'Bewegung zu senkrecht, Richtungswechsel oder zu kurz.'})};$estimate=Get-TGFMouseDpiEstimate -Counts ([math]::Abs($state.X)) -Centimeters $cm;$output.Text=if($en){"Estimate: $estimate counts/inch. Not verified hardware DPI."}else{"Schätzung: $estimate Counts/Zoll. Keine bestätigte Hardware-DPI."}}catch{$output.Text=$_.Exception.Message}})
$w.Add_Deactivated({if($state.Measuring){try{& $cleanup}catch{$output.Text=$_.Exception.Message;return};$output.Text=if($en){'Measurement cancelled on focus loss.'}else{'Messung bei Fokusverlust abgebrochen.'}}})
$w.Add_Closing({param($sender,$eventArgs) try{& $cleanup}catch{$eventArgs.Cancel=$true;$output.Text=$_.Exception.Message}})
if($SelfTest){try{if((Get-TGFMouseDpiEstimate -Counts 1000 -Centimeters 2.54) -ne 1000){throw 'Estimate self-test failed.'};return @{Success=$true}}finally{$w.Close()}}
$null=$w.ShowDialog()
