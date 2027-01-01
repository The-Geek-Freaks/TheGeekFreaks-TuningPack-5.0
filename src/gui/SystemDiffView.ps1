#Requires -Version 5.1
function Show-TGFSystemDiff {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\SystemDiff.ps1'
 . $core
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Windows-Zustandsvergleich" Width="1100" Height="750" MinWidth="800" MinHeight="540" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="13,8"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.1    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Windows-Zustandsvergleich" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><TextBlock Text="Lokale Momentaufnahmen für Treiber, Dienste, Updates und Autostart vergleichen." Foreground="#C5C3D7" Margin="0,0,0,14"/></StackPanel>
<WrapPanel Grid.Row="1"><Button x:Name="CaptureA" Content="A erfassen"/><Button x:Name="LoadA" Content="A öffnen"/><Button x:Name="SaveA" Content="A speichern" IsEnabled="False"/><Button x:Name="CaptureB" Content="B erfassen"/><Button x:Name="LoadB" Content="B öffnen"/><Button x:Name="SaveB" Content="B speichern" IsEnabled="False"/><Button x:Name="Cancel" Content="Abbrechen" IsEnabled="False"/></WrapPanel>
<WrapPanel Grid.Row="2" Margin="0,4,0,10"><TextBlock Text="Bereich" VerticalAlignment="Center" Margin="0,0,8,0"/><ComboBox x:Name="Filter" Width="180" Padding="8,5" SelectedIndex="0"><ComboBoxItem Content="Alle"/><ComboBoxItem Content="Windows"/><ComboBoxItem Content="Drivers"/><ComboBoxItem Content="Power"/><ComboBoxItem Content="Startup"/><ComboBoxItem Content="Services"/><ComboBoxItem Content="Hotfixes"/><ComboBoxItem Content="Tweaks"/></ComboBox><TextBlock x:Name="Summary" Margin="14,0,0,0" VerticalAlignment="Center" Foreground="#B9A4FF"/></WrapPanel>
<DataGrid Grid.Row="3" x:Name="Rows" AutoGenerateColumns="False" IsReadOnly="True" CanUserAddRows="False" HeadersVisibility="Column" Background="#201F29" Foreground="White" RowBackground="#262530" AlternatingRowBackground="#262530">
<DataGrid.Resources><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#332943"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="7"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="5"/></Style></DataGrid.Resources>
<DataGrid.Columns><DataGridTextColumn Header="Bereich" Binding="{Binding Area}" Width="110"/><DataGridTextColumn Header="Kennung" Binding="{Binding Key}" Width="225"/><DataGridTextColumn Header="Änderung" Binding="{Binding Change}" Width="115"/><DataGridTextColumn Header="Vorher" Binding="{Binding Before}" Width="*"/><DataGridTextColumn Header="Nachher" Binding="{Binding After}" Width="*"/></DataGrid.Columns></DataGrid>
<TextBlock Grid.Row="4" x:Name="Status" Text="Bereit. Keine Momentaufnahme wurde erstellt." Margin="0,12,0,0" Foreground="#B9A4FF"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in 'CaptureA','LoadA','SaveA','CaptureB','LoadB','SaveB','Cancel','Filter','Summary','Rows','Status'){$ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Steuerelement $n fehlt."}}
 $state=@{A=$null;B=$null;Rows=@();Worker=$null;Handle=$null;Sync=$null;Slot=$null}
 $refresh={
  $state.Rows=@()
  if($state.A -and $state.B){$state.Rows=@(Compare-TGFSystemDiffSnapshot -Before $state.A -After $state.B)}
  $filter=[string]$ui.Filter.SelectedItem.Content
  $ui.Rows.ItemsSource=@($state.Rows|Where-Object {$filter -eq 'Alle' -or $_.Area -eq $filter})
  $ui.Summary.Text=if($state.A -and $state.B){"$($state.Rows.Count) Änderungen oder unbekannte Bereiche"}else{'A und B auswählen.'}
  $ui.SaveA.IsEnabled=[bool]$state.A;$ui.SaveB.IsEnabled=[bool]$state.B
 }.GetNewClosure()
 $ui.Filter.Add_SelectionChanged({& $refresh}.GetNewClosure())
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $timer.Add_Tick({
  if(-not $state.Worker){return}
  $ui.Status.Text=$state.Sync.Message
  if(-not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $snapshot=@($state.Worker.EndInvoke($state.Handle))[-1]
   if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   $state[$state.Slot]=$snapshot
   & $refresh
   $unknown=@($snapshot.Areas.Keys|Where-Object {-not $snapshot.Areas[$_].Success}).Count
   $ui.Status.Text="Momentaufnahme $($state.Slot) gespeichert · $unknown Bereiche nicht verfügbar."
  }catch{$ui.Status.Text="Erfassung fehlgeschlagen: $($_.Exception.Message)"}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$ui.CaptureA.IsEnabled=$true;$ui.CaptureB.IsEnabled=$true;$ui.LoadA.IsEnabled=$true;$ui.LoadB.IsEnabled=$true;$ui.Cancel.IsEnabled=$false}
 }.GetNewClosure())
 foreach($slot in 'A','B'){
  $button=$ui["Capture$slot"];$button.Tag=$slot
  $button.Add_Click({
   if($state.Worker){return}
   $state.Slot=[string]$this.Tag;$state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='Starte ...'})
   foreach($name in 'CaptureA','CaptureB','LoadA','LoadB'){$ui[$name].IsEnabled=$false};$ui.Cancel.IsEnabled=$true
   try{$state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($core,$sync) $ErrorActionPreference="Stop"; . $core; New-TGFSystemDiffSnapshot -Sync $sync').AddArgument($core).AddArgument($state.Sync);$state.Handle=$state.Worker.BeginInvoke();$timer.Start()}
   catch{$ui.Status.Text=$_.Exception.Message;if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};foreach($name in 'CaptureA','CaptureB','LoadA','LoadB'){$ui[$name].IsEnabled=$true};$ui.Cancel.IsEnabled=$false}
  }.GetNewClosure())
  $button=$ui["Load$slot"];$button.Tag=$slot
  $button.Add_Click({
   if($state.Worker){return}
   $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='TGF Momentaufnahme (*.json)|*.json'
   if(-not $dialog.ShowDialog($w)){return}
   try{$f=Get-Item -LiteralPath $dialog.FileName -ErrorAction Stop;if($f.Length -gt 8MB){throw 'Datei größer als 8 MiB.'};$snapshot=Import-TGFSystemDiffSnapshot -Json ([IO.File]::ReadAllText($f.FullName));$state[[string]$this.Tag]=$snapshot;& $refresh;$ui.Status.Text="Momentaufnahme $($this.Tag) geöffnet."}
   catch{$ui.Status.Text="Öffnen fehlgeschlagen: $($_.Exception.Message)"}
  }.GetNewClosure())
  $button=$ui["Save$slot"];$button.Tag=$slot
  $button.Add_Click({
   $snapshot=$state[[string]$this.Tag];if(-not $snapshot){return}
   $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='TGF Momentaufnahme (*.json)|*.json';$dialog.FileName="TGF-Zustand-$($this.Tag).json"
   if($dialog.ShowDialog($w)){
    try{$validated=Import-TGFSystemDiffSnapshot -Json ($snapshot|ConvertTo-Json -Depth 9 -Compress);$validated|ConvertTo-Json -Depth 9|Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop;$ui.Status.Text="Momentaufnahme $($this.Tag) gespeichert."}
    catch{$ui.Status.Text="Speichern fehlgeschlagen: $($_.Exception.Message)"}
   }
  }.GetNewClosure())
 }
 $ui.Cancel.Add_Click({if($state.Worker){$state.Sync.CancelRequested=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text='Abbruch angefordert.'}}.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs) if($state.Worker){$state.Sync.CancelRequested=$true}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose();$state.Worker=$null}}.GetNewClosure())
 if($SelfTest){try {if($ui.SaveA.IsEnabled -or $ui.SaveB.IsEnabled -or $ui.Cancel.IsEnabled){throw 'Initialzustand falsch'};return @{Success=$true}}finally{$w.Close()}}
 & $refresh
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}