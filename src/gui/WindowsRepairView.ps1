#Requires -Version 5.1
function Show-TGFWindowsRepair {
 param($Owner,[switch]$SelfTest)
 $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\WindowsRepair.ps1'
 . $core
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Windows-Prüfung und Reparatur" Width="1010" Height="740" MinWidth="780" MinHeight="540" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,9"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Systemprüfung und Reparatur" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><TextBlock Text="Schritte einzeln auswählen. Die Ausgabe und der jeweilige Exitcode bleiben sichtbar." Foreground="#C5C3D7" Margin="0,0,0,14"/></StackPanel>
<WrapPanel Grid.Row="1"><Button x:Name="Troubleshoot" Content="Problembehandlung"/><Button x:Name="NetworkReset" Content="Netzwerk-Reset in Windows"/><Button x:Name="WingetStore" Content="App Installer im Store"/><Button x:Name="Start" Content="Auswahl prüfen" Background="#6B35FF"/><Button x:Name="Stop" Content="Nach Schritt abbrechen" IsEnabled="False"/></WrapPanel>
<Border Grid.Row="2" Background="#262530" CornerRadius="8" Padding="14" Margin="0,5,0,10"><WrapPanel>
<CheckBox x:Name="CheckHealth" Content="DISM CheckHealth" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="ScanHealth" Content="DISM ScanHealth" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="RestoreHealth" Content="DISM RestoreHealth · Reparatur" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="VerifyOnly" Content="SFC VerifyOnly" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="ScanNow" Content="SFC ScanNow · Reparatur" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="TimeStatus" Content="Zeitstatus" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="TimeResync" Content="Zeit synchronisieren" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="WingetStatus" Content="WinGet-Diagnose" Foreground="White" Margin="0,0,18,8"/><CheckBox x:Name="WingetRepair" Content="WinGet-Reparatur" Foreground="White" Margin="0,0,18,8"/>
</WrapPanel></Border>
<TextBox Grid.Row="3" x:Name="Output" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#201F29" Foreground="White" FontFamily="Consolas" Padding="12" Text="Noch kein Schritt ausgeführt. CheckHealth liest den vorhandenen Status. ScanHealth und VerifyOnly prüfen. RestoreHealth und ScanNow können reparieren."/>
<TextBlock Grid.Row="4" x:Name="Status" Text="Bereit. Das Öffnen der Windows-Einstellungen führt hier keine Reparatur aus." Margin="0,12,0,0" Foreground="#B9A4FF"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Troubleshoot','NetworkReset','WingetStore','Start','Stop','CheckHealth','ScanHealth','RestoreHealth','VerifyOnly','ScanNow','TimeStatus','TimeResync','WingetStatus','WingetRepair','Output','Status'){$ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Steuerelement $n fehlt."}}
 $actions=$script:WindowsRepairActions
 $state=@{Worker=$null;Handle=$null;Sync=$null}
 if($SelfTest){try{foreach($key in $actions.Keys){if($ui[$key].IsChecked){throw 'Initialauswahl muss leer sein.'}};if($ui.Stop.IsEnabled){throw 'Abbruch initial aktiv.'};return @{Success=$true}}finally{$w.Close()}}
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(200)
 $ui.Troubleshoot.Add_Click({
  if($state.Worker){return}
  if([Windows.MessageBox]::Show($w,(& $tr 'Windows-Einstellungen zur Problembehandlung öffnen? Die Windows-Problembehandlung kann nach eigener Auswahl Änderungen vorschlagen oder ausführen.'),(& $tr 'Problembehandlung'),'YesNo','Question','No') -ne 'Yes'){return}
  try{. $core;$null=Open-TGFRepairPage -Page NetworkHelp -Confirmed;$ui.Status.Text=(& $tr 'Windows-Problembehandlung geöffnet.')}catch{$ui.Status.Text="Öffnen fehlgeschlagen: $($_.Exception.Message)"}
 }.GetNewClosure())
 $ui.NetworkReset.Add_Click({
  if($state.Worker){return}
  if([Windows.MessageBox]::Show($w,(& $tr 'Windows-Netzwerkeinstellungen öffnen? Ein später dort ausgewählter Netzwerk-Reset kann Adapter und VPN-Konfigurationen entfernen und die Verbindung trennen. TGF führt den Reset nicht selbst aus.'),(& $tr 'Netzwerkeinstellungen'),'YesNo','Warning','No') -ne 'Yes'){return}
  try{. $core;$null=Open-TGFRepairPage -Page NetworkReset -Confirmed;$ui.Status.Text=(& $tr 'Netzwerkeinstellungen geöffnet. Reset gegebenenfalls in Windows auswählen.')}catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.WingetStore.Add_Click({
  if($state.Worker){return}
  if([Windows.MessageBox]::Show($w,(& $tr 'Die Microsoft-Store-Seite für App Installer öffnen?'),'Microsoft Store','YesNo','Question','No') -ne 'Yes'){return}
  try{. $core;$null=Open-TGFRepairPage -Page WingetStore -Confirmed;$ui.Status.Text=(& $tr 'Store-Seite geöffnet. Installation oder Aktualisierung erfolgt erst dort.')}catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.Start.Add_Click({
  if($state.Worker){return}
  . $core
  $selected=@($actions.Keys|Where-Object {$ui[$_].IsChecked})
  if(-not $selected.Count){$ui.Status.Text=(& $tr 'Mindestens einen Schritt auswählen.');return}
  if(-not (Test-TGFRepairAdmin)){$ui.Status.Text=(& $tr 'Administratorrechte erforderlich. Werkzeug über die Admin-Kachel öffnen.');return}
  $labels=@($selected|ForEach-Object {& $tr $actions[$_].Label}) -join ', '
  $repair=@($selected|Where-Object {$actions[$_].Repair}).Count -gt 0
  $message=$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Selected steps: $labels"}else{"Ausgewählte Schritte: $labels"}) + [Environment]::NewLine + (& $tr 'Die Prüfung kann mehrere Minuten dauern und CPU sowie Datenträger belasten.')
  if($repair){$message += [Environment]::NewLine + (& $tr 'Reparaturschritte können Windows-Dateien ändern. DISM RestoreHealth kann Windows Update als Quelle verwenden.')}
  if('TimeResync' -in $selected){$message += [Environment]::NewLine + (& $tr 'Die Systemzeit kann sich ändern. Die konfigurierte Zeitquelle bleibt erhalten.')}
  if('WingetRepair' -in $selected){$message += [Environment]::NewLine + (& $tr 'WinGet-Reparatur benötigt PowerShell 7 und ein vorhandenes Microsoft-signiertes Client-Modul. Die Reparatur kann Pakete aus dem Internet laden und App Installer ändern.')}
  $message += [Environment]::NewLine + (& $tr 'Nach Schritt abbrechen beendet den laufenden Befehl nicht vorzeitig.')
  if([Windows.MessageBox]::Show($w,$message,(& $tr 'Schritte starten'),'YesNo','Warning','No') -ne 'Yes'){return}
  $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='Starte …'})
  $ui.Output.Text='';$ui.Start.IsEnabled=$false;$ui.Troubleshoot.IsEnabled=$false;$ui.NetworkReset.IsEnabled=$false;$ui.WingetStore.IsEnabled=$false
  foreach($key in $actions.Keys){$ui[$key].IsEnabled=$false}
  $ui.Stop.IsEnabled=$true
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($core,$actions,$sync) $ErrorActionPreference="Stop"; . $core; Invoke-TGFWindowsRepairSeries -Actions $actions -Sync $sync').AddArgument($core).AddArgument($selected).AddArgument($state.Sync)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{$ui.Status.Text=$_.Exception.Message;if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$ui.Start.IsEnabled=$true;$ui.Troubleshoot.IsEnabled=$true;$ui.NetworkReset.IsEnabled=$true;$ui.WingetStore.IsEnabled=$true;$ui.Stop.IsEnabled=$false;foreach($key in $actions.Keys){$ui[$key].IsEnabled=$true}}
 }.GetNewClosure())
 $ui.Stop.Add_Click({if($state.Worker){$state.Sync.CancelRequested=$true;$ui.Stop.IsEnabled=$false;$ui.Status.Text=(& $tr 'Nach dem laufenden Schritt wird abgebrochen.')}}.GetNewClosure())
 $timer.Add_Tick({
  if(-not $state.Worker){return}
  $ui.Status.Text=$state.Sync.Message
  if(-not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $result=@($state.Worker.EndInvoke($state.Handle))[-1]
   if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   $lines=foreach($step in $result.Results){
    "$($step.Label) · Exitcode $($step.ExitCode)"
    $step.Interpretation
    if($step.Output){$step.Output}
    if($step.ErrorText){"Fehlerausgabe: $($step.ErrorText)"}
    ''
   }
   $ui.Output.Text=($lines -join [Environment]::NewLine)
   $ui.Status.Text=$result.Message
  }catch{$ui.Status.Text="Fehler: $($_.Exception.Message)"}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$ui.Start.IsEnabled=$true;$ui.Troubleshoot.IsEnabled=$true;$ui.NetworkReset.IsEnabled=$true;$ui.WingetStore.IsEnabled=$true;$ui.Stop.IsEnabled=$false;foreach($key in $actions.Keys){$ui[$key].IsEnabled=$true}}
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs) if($state.Worker){$eventArgs.Cancel=$true;$ui.Status.Text='Laufenden Schritt abschließen lassen. Weitere Schritte können abgebrochen werden.'}}.GetNewClosure())
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}