#Requires -Version 5.1
function Show-TGFTcpLab {
 [CmdletBinding()]param($Owner,[switch]$SelfTest)
 if([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'){throw 'TCP- und UDP-Labor benötigt einen STA-Thread.'}
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\TcpLab.ps1'
 . $core
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · TCP- und UDP-Labor" Width="900" Height="620" MinWidth="620" MinHeight="430" WindowStartupLocation="CenterOwner" Background="#131218" Foreground="#FAF9FF" FontFamily="Segoe UI" FontSize="14">
<Window.Resources><Style TargetType="Button"><Setter Property="Padding" Value="12,7"/><Setter Property="Margin" Value="0,0,8,7"/><Setter Property="Background" Value="#49366B"/><Setter Property="Foreground" Value="White"/></Style></Window.Resources>
<Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
 <StackPanel><TextBlock Text="TGF 5.0.2    /    NETZWERK" Foreground="#FF893E" FontSize="11" FontWeight="Bold"/><TextBlock Text="TCP- und UDP-Labor" FontSize="26" FontWeight="Bold"/><TextBlock Text="Globale Einzeloptionen · experimentelle Werte nur bewusst vergleichen" Foreground="#CDCBD8" TextWrapping="Wrap" Margin="0,3,0,12"/></StackPanel>
 <Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><StackPanel Margin="0,0,10,8"><TextBlock Text="Einstellung"/><ComboBox x:Name="Option" DisplayMemberPath="Name"/></StackPanel><StackPanel Grid.Column="1" Margin="0,0,0,8"><TextBlock Text="Gewünschter Wert"/><ComboBox x:Name="Value"/></StackPanel></Grid>
 <Border Grid.Row="2" Background="#201F29" BorderBrush="#3B3848" BorderThickness="1" CornerRadius="12" Padding="14"><ScrollViewer VerticalScrollBarVisibility="Auto"><TextBlock x:Name="Details" TextWrapping="Wrap" Foreground="#FAF9FF"/></ScrollViewer></Border>
 <WrapPanel Grid.Row="3" Margin="0,12,0,0"><Button x:Name="Preview" Content="Vorschau prüfen"/><Button x:Name="Apply" Content="Einzeln anwenden" Background="#6836F8" IsEnabled="False"/><Button x:Name="Undo" Content="Gesicherten Wert zurücknehmen" IsEnabled="False"/></WrapPanel>
 <TextBlock Grid.Row="4" x:Name="Status" Foreground="#CDCBD8" Text="Bereit. Keine Einstellung geändert." TextWrapping="Wrap"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}
 $u=@{};foreach($n in 'Option','Value','Details','Preview','Apply','Undo','Status'){$u[$n]=$w.FindName($n);if(!$u[$n]){throw "Fehlendes Element $n"}}
 $state=@{Ticket=$null;Worker=$null;Handle=$null;Mode='';Key='';Value=''}
 $translate={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
 $u.Option.ItemsSource=@(foreach($option in @(Get-TGFTcpLabOptions)){
  [pscustomobject]@{Key=$option.Key;Name=(& $translate $option.Name);Values=$option.Values;Description=(& $translate $option.Description)}
 })
 $reset={ $state.Ticket=$null;$u.Apply.IsEnabled=$false;$u.Undo.IsEnabled=$false }
 $u.Option.Add_SelectionChanged({
  & $reset;$selected=$u.Option.SelectedItem
  if($selected){$u.Value.ItemsSource=@($selected.Values);$u.Value.SelectedIndex=0;$u.Details.Text=$selected.Description+"`n`n"+$(if('TgfLanguage' -as [type]){[TgfLanguage]::Text('Miss vor und nach einer Änderung dasselbe Ziel unter vergleichbaren Bedingungen. Ping und Durchsatz nacheinander messen. Keine Messung startet automatisch.')}else{'Miss vor und nach einer Änderung dasselbe Ziel unter vergleichbaren Bedingungen. Ping und Durchsatz nacheinander messen. Keine Messung startet automatisch.'})}
 })
 $u.Value.Add_SelectionChanged({& $reset})
 $u.Option.SelectedIndex=0
 if($SelfTest){try{return @{Success=($u.Option.Items.Count -eq 14 -and !$u.Apply.IsEnabled -and !$u.Undo.IsEnabled);FirstOption=$u.Option.Items[0].Name;FirstDescription=$u.Option.Items[0].Description}}finally{$w.Close()}}
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $run={param([string]$mode)
  if($state.Worker -or !$u.Option.SelectedItem -or !$u.Value.SelectedItem){return}
  $key=[string]$u.Option.SelectedItem.Key;$value=[string]$u.Value.SelectedItem;$stamp=''
  if($mode -ne 'Preview'){
   if(!$state.Ticket -or !$u[$mode].IsEnabled){return}
   $stamp=[string]$state.Ticket.Stamp
   $frage=if($mode -eq 'Apply'){'Diese Einstellung für den ganzen PC anwenden?'}else{'Den gesicherten Ausgangswert wiederherstellen?'}
   if([Windows.MessageBox]::Show(($(if('TgfLanguage' -as [type]){[TgfLanguage]::Text([string]$state.Ticket.Message)}else{$state.Ticket.Message})+"`n`n"+$(if('TgfLanguage' -as [type]){[TgfLanguage]::Text($frage)}else{$frage})),$(if('TgfLanguage' -as [type]){[TgfLanguage]::Text('Einstellung bestätigen')}else{'Einstellung bestätigen'}),'YesNo','Warning','No') -ne 'Yes'){return}
  }
  & $reset;$state.Mode=$mode;$state.Key=$key;$state.Value=$value
  $u.Option.IsEnabled=$false;$u.Value.IsEnabled=$false;$u.Preview.IsEnabled=$false
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript({param($file,$key,$value,$mode,$stamp) $ErrorActionPreference='Stop';. $file;Invoke-TGFTcpLabOption -Key $key -Value $value -Action $mode -Stamp $stamp -Confirmed:($mode -ne 'Preview')}).AddArgument($core).AddArgument($key).AddArgument($value).AddArgument($mode).AddArgument($stamp)
   $state.Handle=$state.Worker.BeginInvoke();$u.Status.Text=& $translate 'Wird geprüft …';$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$u.Option.IsEnabled=$true;$u.Value.IsEnabled=$true;$u.Preview.IsEnabled=$true;$u.Status.Text=$_.Exception.Message}
 }
 $timer.Add_Tick({
  if(!$state.Worker -or !$state.Handle.IsCompleted){return};$timer.Stop()
  try{
   $out=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   if($out.Count -ne 1 -or $out[0].Success -isnot [bool]){throw 'Ergebnis unklar. Zustand vor Wiederholung prüfen.'}
   $r=$out[0];$display=[string]$r.Message
   if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){
    if($state.Mode -eq 'Preview' -and $r.Success){$display=if($r.HasBackup){'A saved original value is available for restoration.'}elseif($r.CanApply){'The selected value can be applied after confirmation.'}else{'The selected value is already active or no change is available.'}}
    elseif($r.Success){$display='The network value was read back. No reset or restart was initiated.'}
    else{$display=& $translate $display}
   }
   $u.Details.Text=$display
   if($state.Mode -eq 'Preview' -and $r.Success -and $r.Stamp){$state.Ticket=$r;$u.Apply.IsEnabled=$r.CanApply;$u.Undo.IsEnabled=$r.HasBackup}
   $message=if(!$r.Success){'Nicht abgeschlossen. Zustand und Sicherung prüfen.'}elseif($state.Mode -eq 'Preview'){'Vorschau abgeschlossen. Keine Änderung ausgeführt.'}elseif($r.Changed){'Wert zurückgelesen. Für eine weitere Aktion neu prüfen.'}else{'Keine Änderung erforderlich.'};$u.Status.Text=& $translate $message
  }catch{$u.Status.Text=$_.Exception.Message}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$u.Option.IsEnabled=$true;$u.Value.IsEnabled=$true;$u.Preview.IsEnabled=$true}
 })
 foreach($mode in 'Preview','Apply','Undo'){$u[$mode].Tag=$mode;$u[$mode].Add_Click({& $run ([string]$this.Tag)})}
 $w.Add_Closing({param($sender,$eventArgs) if($state.Worker){$eventArgs.Cancel=$true;$u.Status.Text=& $translate 'Laufenden Auftrag bitte abwarten.'}})
 try{$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})}finally{$timer.Stop()}
}
