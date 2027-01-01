#Requires -Version 5.1
function Show-TGFTweakDrift {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $src=Split-Path -Parent $PSScriptRoot
 $core=Join-Path $src 'core\TweakDrift.ps1'
 $engine=Join-Path $src 'core\TweakEngine.ps1'
 . $core
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Änderungswächter" Width="1060" Height="700" MinWidth="780" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    OPTIMIERUNG" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="TGF-Änderungen überprüfen" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Vergleicht aktive TGF-Registry-Einträge mit ihrem Ziel und der ursprünglichen Sicherung." TextWrapping="Wrap" Foreground="#C5C4D8" Margin="0,0,0,12"/></StackPanel>
<WrapPanel Grid.Row="1"><Button x:Name="Scan" Content="Momentaufnahme lesen" Background="#6B35FF" Foreground="White" Padding="12,8" Margin="0,0,10,10"/><Button x:Name="Export" Content="Zusammenfassung speichern" Background="#392551" Foreground="White" Padding="12,8" Margin="0,0,10,10" IsEnabled="False"/></WrapPanel>
<Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
<DataGrid x:Name="Rows" Background="#201F29" Foreground="White" BorderBrush="#3B3848" HeadersVisibility="Column" AutoGenerateColumns="False" CanUserAddRows="False" IsReadOnly="True" RowHeight="32" AlternatingRowBackground="#262530" RowBackground="#201F29" SelectionMode="Single">
<DataGrid.Resources><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#2C2938"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="7"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="White"/><Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="Background" Value="#473565"/></Trigger></Style.Triggers></Style></DataGrid.Resources>
<DataGrid.Columns><DataGridTextColumn Header="TGF-Kennung" Width="155" Binding="{Binding Id}"/><DataGridTextColumn Header="Eintrag" Width="*" Binding="{Binding Name}"/><DataGridTextColumn Header="Status" Width="120" Binding="{Binding Status}"/></DataGrid.Columns></DataGrid>
<Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="18" Margin="14,0,0,0"><StackPanel><TextBlock x:Name="Detail" FontSize="16" TextWrapping="Wrap"/><TextBlock Text="Eine Abweichung kann verschiedene Ursachen haben. Zeitpunkt und Verursacher sind unbekannt." Foreground="#C5C4D8" TextWrapping="Wrap" Margin="0,15,0,0"/></StackPanel></Border></Grid>
<TextBlock x:Name="Status" Grid.Row="3" Margin="0,12,0,0" Text="Die Prüfung startet erst nach einem Klick." Foreground="#B9A4FF" TextWrapping="Wrap"/>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Rows','Scan','Export','Detail','Status'){$ui[$n]=$w.FindName($n)}
 if($SelfTest){try{return @{Success=($null -ne $ui.Rows -and -not $ui.Export.IsEnabled)}}finally{$w.Close()}}
 $state=@{Worker=$null;Handle=$null;Report=$null};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $ui.Rows.Add_SelectionChanged({$row=$ui.Rows.SelectedItem;if($row){$ui.Detail.Text=(@($row.Name,$row.Status,'',$row.Detail) -join [Environment]::NewLine)}}.GetNewClosure())
 $ui.Scan.Add_Click({
  if($state.Worker){return}
  $state.Report=$null;$ui.Export.IsEnabled=$false;$ui.Rows.ItemsSource=$null;$ui.Scan.IsEnabled=$false;$ui.Status.Text='Registry-Werte werden gelesen …'
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($engine,$core) $ErrorActionPreference="Stop"; . $engine -ReadOnly; . $core; Get-TGFTweakDrift').AddArgument($engine).AddArgument($core)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$ui.Scan.IsEnabled=$true;$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $timer.Add_Tick({
  if(-not $state.Worker -or -not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $r=@($state.Worker.EndInvoke($state.Handle))[-1]
   if($state.Worker.HadErrors -or -not $r.Success){throw 'Prüfung fehlgeschlagen.'}
   $state.Report=$r;$ui.Rows.ItemsSource=@($r.Rows)
   if($ui.Rows.Items.Count){$ui.Rows.SelectedIndex=0}
   $ui.Status.Text="$($ui.Rows.Items.Count) aktive Einträge geprüft. $($r.Note)"
   $ui.Export.IsEnabled=$true
  }catch{$ui.Status.Text='Momentaufnahme konnte nicht zuverlässig gelesen werden.'}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$ui.Scan.IsEnabled=$true}
 }.GetNewClosure())
 $ui.Export.Add_Click({
  if(-not $state.Report){return}
  $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='JSON-Datei (*.json)|*.json';$dialog.FileName='TGF-Aenderungsstatus.json'
  if($dialog.ShowDialog($w)){
   try{ConvertTo-TGFDriftExport $state.Report|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop;$ui.Status.Text='Zusammenfassung ohne Einzelwerte gespeichert.'}catch{$ui.Status.Text='Speichern fehlgeschlagen.'}
  }
 }.GetNewClosure())
 $w.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose()}}.GetNewClosure())
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}