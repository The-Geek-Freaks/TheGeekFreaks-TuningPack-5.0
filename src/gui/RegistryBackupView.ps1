#Requires -Version 5.1
function Show-TGFRegistryBackup {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $src=Split-Path -Parent $PSScriptRoot
 $core=Join-Path $src 'core\RegistryBackup.ps1';$engine=Join-Path $src 'core\TweakEngine.ps1'
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Windows-Registry-Sicherung" Width="980" Height="700" MinWidth="780" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,8"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Windows-Registry-Sicherung" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Vorhandene Windows-Sicherung prüfen und bei Bedarf konfigurieren. TGF erstellt keinen eigenen Zeitplan." Foreground="#C5C3D7" Margin="0,0,0,12"/></StackPanel>
<WrapPanel Grid.Row="1"><Button x:Name="Read" Content="Status lesen"/><Button x:Name="Enable" Content="RegBack einschalten" IsEnabled="False"/><Button x:Name="Undo" Content="Einstellung zurücknehmen" IsEnabled="False"/><Button x:Name="Run" Content="Windows-Aufgabe starten" IsEnabled="False"/></WrapPanel>
<TextBox x:Name="Output" Grid.Row="2" Background="#262530" Foreground="White" BorderThickness="0" Padding="14" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Text="Noch keine Abfrage. Status lesen startet keine Sicherung."/>
<TextBlock x:Name="Status" Grid.Row="3" Margin="0,12,0,0" Foreground="#B9A4FF" Text="Windows empfiehlt bei beschädigter Registrierung einen Systemwiederherstellungspunkt. Dateigröße allein belegt keine erfolgreiche Wiederherstellung."/>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height;$w.MaxWidth=[Windows.SystemParameters]::WorkArea.Width
 $ui=@{};foreach($n in 'Read','Enable','Undo','Run','Output','Status'){$ui[$n]=$w.FindName($n)}
 $tr={param([string]$text) if('TgfLanguage' -as [type]){return [TgfLanguage]::Text($text)};return $text}
 $ui.Output.Text=& $tr $ui.Output.Text
 if($SelfTest){try{return @{Success=($null -ne $ui.Read -and -not $ui.Enable.IsEnabled -and -not $ui.Undo.IsEnabled -and -not $ui.Run.IsEnabled)}}finally{$w.Close()}}
 $state=@{Worker=$null;Handle=$null;Last=$null;Action=$null};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $format={
  param($r)
  $lines=@(
   ((& $tr 'RegBack-Einstellung')+' · '+(& $tr $r.Setting))
   ((& $tr 'Windows-Aufgabe')+' · '+$r.Task)
   ((& $tr 'Letzter Lauf')+' · '+$r.TaskLastRun)
   ((& $tr 'Letzter Windows-Code')+' · '+$r.TaskResult)
   ((& $tr 'TGF-Sicherung für die Einstellung')+' · '+(& $tr $(if($r.BackupSaved){'vorhanden'}else{'nicht vorhanden'})))
   ''
   'RegBack-Dateien · nur Metadaten'
  )
  foreach($file in $r.Files){$lines+=('{0,-10} {1,-10} {2} Bytes · {3}' -f $file.Name,(& $tr $file.State),$file.Bytes,$file.Modified)}
  if($r.Error.Count){$lines+='';$lines+=$r.Error}
  $lines+=''
  $lines+='Microsoft beschreibt das ältere RegBack-Verfahren für Windows 10 ab 1803. Die Wirkung kann auf anderen Versionen und Editionen abweichen.'
  $lines+='Nach dem Einschalten ist laut Microsoft ein Neustart nötig. TGF startet nicht neu.'
  $lines+='Ein erfolgreicher Aufgabencode oder vorhandene Dateien garantieren keine Integrität oder Wiederherstellbarkeit.'
  $lines+='Microsoft empfiehlt bei defekter Registry einen Systemwiederherstellungspunkt. Daten- und Systemabbildsicherungen separat bereithalten.'
  $ui.Output.Text=($lines|ForEach-Object {& $tr $_}) -join [Environment]::NewLine
  $ui.Enable.IsEnabled=($r.Success -and $r.Setting -ne 'Aktiviert' -and -not $r.BackupSaved)
  $ui.Undo.IsEnabled=($r.BackupSaved -and $r.Setting -eq 'Aktiviert')
  $ui.Run.IsEnabled=($r.Success -and $r.Setting -eq 'Aktiviert' -and $r.Task -eq 'Ready')
 }.GetNewClosure()
 $run={param($action)
  if($state.Worker){return}
  $state.Action=$action
  foreach($n in 'Read','Enable','Undo','Run'){$ui[$n].IsEnabled=$false}
  $ui.Status.Text='Windows wird gelesen oder die bestätigte Aufgabe ausgeführt …'
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($engine,$core,$action) $ErrorActionPreference="Stop"; . $engine -ReadOnly:($action -eq "Read"); . $core; switch($action) { Read {Get-TGFRegistryBackupStatus} Enable {$r=Set-TGFRegistryBackupOption -Confirmed; @{Result=$r;Status=(Get-TGFRegistryBackupStatus)}} Undo {$r=Undo-TGFRegistryBackupOption -Confirmed; @{Result=$r;Status=(Get-TGFRegistryBackupStatus)}} Run {$r=Start-TGFRegistryBackupTask -Confirmed; @{Result=$r;Status=(Get-TGFRegistryBackupStatus)}} }').AddArgument($engine).AddArgument($core).AddArgument($action)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$ui.Read.IsEnabled=$true;$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure()
 $timer.Add_Tick({
  if(-not $state.Worker -or -not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $out=@($state.Worker.EndInvoke($state.Handle))[-1]
   if($state.Worker.HadErrors -or -not $out){throw 'Keine verlässliche Antwort.'}
   $status=if($state.Action -eq 'Read'){$out}else{$out.Status}
   if(-not $status){throw 'Status fehlt.'}
   $state.Last=$status;& $format $status
   $ui.Status.Text=if($state.Action -eq 'Read'){'Status gelesen. Abweichungen und Dateigrößen erklären keine Ursache.'}else{& $tr $out.Result.Message}
  }catch{$state.Last=$null;$ui.Status.Text=$_.Exception.Message}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$ui.Read.IsEnabled=$true}
 }.GetNewClosure())
 $ui.Read.Add_Click({& $run 'Read'}.GetNewClosure())
 $ui.Enable.Add_Click({
  if(-not $state.Last){return}
  $message='Windows-RegBack einschalten? Der ursprüngliche Registry-Wert wird gesichert. Laut Microsoft benötigt das ältere Verfahren einen Neustart. TGF startet nicht neu.'
  if([Windows.MessageBox]::Show($w,(& $tr $message),(& $tr 'RegBack einschalten'),'YesNo','Warning','No') -eq 'Yes'){& $run 'Enable'}
 }.GetNewClosure())
 $ui.Undo.Add_Click({
  if(-not $state.Last){return}
  if([Windows.MessageBox]::Show($w,(& $tr 'Den gesicherten ursprünglichen RegBack-Registry-Wert wiederherstellen?'),(& $tr 'Einstellung zurücknehmen'),'YesNo','Question','No') -eq 'Yes'){& $run 'Undo'}
 }.GetNewClosure())
 $ui.Run.Add_Click({
  if(-not $state.Last){return}
  $message='Die vorhandene Windows-Aufgabe RegIdleBackup einmal starten? Sie kann Datenträgerzugriffe verursachen. TGF erstellt keinen Zeitplan und ändert den Aufgabenzustand nicht.'
  if([Windows.MessageBox]::Show($w,(& $tr $message),(& $tr 'Windows-Sicherung starten'),'YesNo','Warning','No') -eq 'Yes'){& $run 'Run'}
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs)if($state.Worker){$eventArgs.Cancel=$true;$ui.Status.Text='Bitte den gestarteten Schritt abschließen lassen.'}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop()}.GetNewClosure())
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}