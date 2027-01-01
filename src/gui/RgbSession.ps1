#Requires -Version 5.1
param([ValidateSet('de','en')][string]$Language='de',[switch]$SelfTest)
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
$en=$Language -eq 'en'
$t=if($en){@{Title='RGB foreground session';Info='Compatible Windows LampArray devices only. Windows decides control priority. Colors may be approximated. The previous effect cannot be recovered by this tool.';Color='Color (#RRGGBB)';Start='Review and start';Stop='Stop';Ready='Ready. No devices have been changed.';Question='Set this color on available compatible devices for up to 60 seconds? Control ends when this window loses focus or closes. The previous effect is not guaranteed to return.';Confirm='Confirm RGB session';Running='Foreground session active. Stop, close, or switch windows to end.';Invalid='Enter a color as #RRGGBB.';None='No available compatible LampArray device was found.';End='Session ended. Windows decides subsequent lighting behavior.';Error='RGB unavailable';Result='Devices accepting the request'} }else{@{Title='RGB-Vordergrundsitzung';Info='Nur kompatible Windows-LampArray-Geräte. Windows entscheidet über die Steuerung. Farben können angenähert werden. Der vorherige Effekt kann von diesem Werkzeug nicht ausgelesen werden.';Color='Farbe (#RRGGBB)';Start='Prüfen und starten';Stop='Stoppen';Ready='Bereit. Keine Geräte wurden verändert.';Question='Diese Farbe bis zu 60 Sekunden auf verfügbaren kompatiblen Geräten setzen? Die Kontrolle endet, wenn dieses Fenster den Fokus verliert oder geschlossen wird. Die Rückkehr des vorherigen Effekts ist nicht garantiert.';Confirm='RGB-Sitzung bestätigen';Running='Vordergrundsitzung aktiv. Stoppen, schließen oder das Fenster wechseln beendet sie.';Invalid='Farbe als #RRGGBB eingeben.';None='Kein verfügbares kompatibles LampArray-Gerät gefunden.';End='Sitzung beendet. Windows entscheidet über das anschließende Lichtverhalten.';Error='RGB nicht verfügbar';Result='Geräte mit angenommener Anfrage'} }
$markup='<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="620" Height="430" MinWidth="400" MinHeight="330" Background="#0D0D0F" Foreground="#F4F6FF" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterScreen"><Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><TextBlock x:Name="TitleText" FontSize="24" FontWeight="Bold"/><TextBlock Grid.Row="1" x:Name="Info" TextWrapping="Wrap" Foreground="#B0B3C2" Margin="0,10,0,15"/><StackPanel Grid.Row="2"><TextBlock x:Name="Label"/><TextBox x:Name="Color" Text="#FF3311" Margin="0,6,0,12" Padding="8" MaxLength="7"/><WrapPanel><Button x:Name="Start" Padding="12,8" Margin="0,0,8,0"/><Button x:Name="Stop" Padding="12,8" IsEnabled="False"/></WrapPanel></StackPanel><TextBlock Grid.Row="3" x:Name="Status" TextWrapping="Wrap" Margin="0,18,0,0"/><TextBlock Grid.Row="4" Text="TGF 5.0.1" Foreground="#B0B3C2"/></Grid></Window>'
$r=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($r)}finally{$r.Dispose()}
$u=@{};foreach($n in 'TitleText','Info','Label','Color','Start','Stop','Status'){$u[$n]=$w.FindName($n);if(!$u[$n]){throw 'Missing UI control'}}
$w.Title=$t.Title;$u.TitleText.Text=$t.Title;$u.Info.Text=$t.Info;$u.Label.Text=$t.Color;$u.Start.Content=$t.Start;$u.Stop.Content=$t.Stop;$u.Status.Text=$t.Ready
function Test-TGFLampCanSet($Device){
 # Foreground LampArray works on Windows 10, which lacks the newer
 # IsAvailable API. Never override a device that reports it is unavailable.
 if(!$Device -or !$Device.IsEnabled){return $false}
 foreach($property in 'IsConnected','IsAvailable'){
  if($Device.PSObject.Properties[$property] -and !$Device.$property){return $false}
 }
 return $true
}
function New-TGFLampColor([type]$LampType,[string]$Hex){
 if($Hex -cnotmatch '^#[0-9A-Fa-f]{6}$'){throw 'Invalid color'}
 # Use the actual WinRT projection expected by SetColor on this OS.
 $parameter=$LampType.GetMethod('SetColor').GetParameters()[0].ParameterType
 $color=[Activator]::CreateInstance($parameter)
 $color.A=255
 $color.R=[Convert]::ToByte($Hex.Substring(1,2),16)
 $color.G=[Convert]::ToByte($Hex.Substring(3,2),16)
 $color.B=[Convert]::ToByte($Hex.Substring(5,2),16)
 return $color
}
if($SelfTest){
 try{
  if($u.Stop.IsEnabled -or !$u.Start.IsEnabled -or $u.Color.Text -notmatch '^#[0-9A-Fa-f]{6}$'){throw 'Invalid initial state'}
  Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
  $lampType=[Windows.Devices.Lights.LampArray,Windows.Devices.Lights,ContentType=WindowsRuntime]
  $sample=New-TGFLampColor $lampType '#FF3311'
  if(!(Test-TGFLampCanSet ([pscustomobject]@{IsEnabled=$true})) -or
     (Test-TGFLampCanSet ([pscustomobject]@{IsEnabled=$false})) -or
     (Test-TGFLampCanSet ([pscustomobject]@{IsEnabled=$true;IsAvailable=$false})) -or
     (Test-TGFLampCanSet ([pscustomobject]@{IsEnabled=$true;IsConnected=$false}))){throw 'Lamp availability check failed'}
  if($sample.A -ne 255 -or $sample.R -ne 255 -or $sample.G -ne 51 -or $sample.B -ne 17){throw 'Incorrect color conversion'}
  [pscustomobject]@{Success=$true;Language=$Language}
  return
 }finally{$w.Close()}
}
function Wait-TGFRgbOperation($operation,[type]$resultType){
 $m=@([System.WindowsRuntimeSystemExtensions].GetMethods()|Where-Object {$_.Name -eq 'AsTask' -and $_.IsGenericMethodDefinition -and $_.GetGenericArguments().Count -eq 1 -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'})
 if($m.Count -ne 1){throw 'Windows Runtime async bridge unavailable'}
 $task=$m[0].MakeGenericMethod($resultType).Invoke($null,@($operation));if(!$task.Wait(5000)){throw 'Windows Runtime operation timed out'};return $task.GetAwaiter().GetResult()
}
$state=@{Active=$false;Devices=@()};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromSeconds(60)
$finish={if(!$state.Active){return};$state.Active=$false;$timer.Stop();$state.Devices=@();$u.Start.IsEnabled=$true;$u.Stop.IsEnabled=$false;$u.Color.IsEnabled=$true;$u.Status.Text=$t.End;if($w.IsVisible){$w.Close()}}
$timer.Add_Tick({& $finish});$w.Add_Deactivated({& $finish});$w.Add_Closed({& $finish});$u.Stop.Add_Click({& $finish})
$u.Start.Add_Click({
 $hex=$u.Color.Text.Trim();if($hex -notmatch '^#[0-9A-Fa-f]{6}$'){$u.Status.Text=$t.Invalid;return}
 if([Windows.MessageBox]::Show($w,$t.Question+"`n`n"+$hex,$t.Confirm,'YesNo','Question','No') -ne 'Yes'){return}
 try{
  Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
  $lamp=[Windows.Devices.Lights.LampArray,Windows.Devices.Lights,ContentType=WindowsRuntime]
  $di=[Windows.Devices.Enumeration.DeviceInformation,Windows.Devices.Enumeration,ContentType=WindowsRuntime]
  $collection=[Windows.Devices.Enumeration.DeviceInformationCollection,Windows.Devices.Enumeration,ContentType=WindowsRuntime]
  $items=@(Wait-TGFRgbOperation ($di::FindAllAsync($lamp::GetDeviceSelector())) $collection)
  if(!$items.Count){$u.Status.Text=$t.None;return}
  $rgb=New-TGFLampColor $lamp $hex
  $devices=@()
  foreach($item in $items){
   if(!$w.IsActive){return}
   $device=Wait-TGFRgbOperation ($lamp::FromIdAsync($item.Id)) $lamp
   if(Test-TGFLampCanSet $device){$devices+=,$device}
  }
  if(!$devices.Count){$u.Status.Text=$t.None;return};if(!$w.IsActive){$u.Status.Text=$t.End;return}
  $state.Devices=$devices;$state.Active=$true;$u.Start.IsEnabled=$false;$u.Stop.IsEnabled=$true;$u.Color.IsEnabled=$false;$timer.Start();$count=0
  foreach($device in $devices){if(!$w.IsActive -or !$state.Active){break};if(Test-TGFLampCanSet $device){$device.SetColor($rgb);$count++}}
  if(!$count){$timer.Stop();$state.Active=$false;$state.Devices=@();$u.Start.IsEnabled=$true;$u.Stop.IsEnabled=$false;$u.Color.IsEnabled=$true;$u.Status.Text=$t.None;return}
  $u.Status.Text=$t.Running+"`n"+$t.Result+': '+$count
 }catch{& $finish;$u.Status.Text=$t.Error+': '+$_.Exception.Message}
})
$null=$w.ShowDialog()
