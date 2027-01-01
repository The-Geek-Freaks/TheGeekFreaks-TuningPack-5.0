#Requires -Version 5.1
function Format-TGFDpcSummary {
 param($Report,[ValidateSet('import','counters')][string]$Mode,[switch]$English)
 if($Mode -eq 'import'){
  $basis=switch($Report.DurationBasis){'DurationUs'{if($English){'Duration in µs'}else{'Dauer in µs'}} 'ActualMs'{'Actual Duration in ms'} default{'Inclusive Duration in ms'}}
  if($English){return "Imported: $($Report.EventCount) individual events · $basis · p95 by nearest rank. Grouped by type and module."}
  return "Importiert: $($Report.EventCount) Einzelereignisse · $basis · p95 nach Nearest Rank. Gruppiert nach Typ und Modul."
 }
 $total=@($Report.Totals|Select-Object -Last 1)[0]
 if($English){
  $summary="Last total sample · $($total.DpcsPerSecond) DPC/s · $($total.InterruptsPerSecond) interrupts/s · $($Report.Seconds) seconds. The table shows the maximum for each logical processor."
  if($Report.CounterClass -eq 'Win32_PerfFormattedData_PerfOS_Processor'){$summary+=' Windows fallback counters used. Multiple processor groups may be incomplete.'}
 }else{
  $summary="Letzte Gesamtprobe · $($total.DpcsPerSecond) DPC/s · $($total.InterruptsPerSecond) Interrupts/s · $($Report.Seconds) Sekunden. Die Tabelle zeigt das jeweilige Maximum je logischem Prozessor."
  if($Report.CounterClass -eq 'Win32_PerfFormattedData_PerfOS_Processor'){$summary+=' Windows-Ersatzzähler verwendet. Mehrere Prozessorgruppen können unvollständig sein.'}
 }
 return $summary
}
function Show-TGFDpcTrace {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\DpcTrace.ps1'
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · DPC und Interrupts" Width="1040" Height="720" MinWidth="740" MinHeight="500" Background="#0D0D0F" Foreground="#F4F6FF" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="SYSTEM · DIAGNOSE" Foreground="#C4A0FF" FontSize="12" FontWeight="SemiBold"/><TextBlock Text="DPC und Interrupts" FontSize="26" FontWeight="Bold" Margin="0,5,0,6"/><TextBlock Text="Windows-Zähler pro logischem Prozessor erfassen. Es werden keine Einstellungen verändert und keine Spiele gestartet." Foreground="#B0B3C2" TextWrapping="Wrap"/></StackPanel>
<Border Grid.Row="1" Background="#1A1A1E" CornerRadius="12" Padding="14" Margin="0,14,0,14"><StackPanel><TextBlock Text="Was diese Messung zeigt" FontSize="15" FontWeight="SemiBold"/><TextBlock Text="Windows-Zähler zeigen Raten und Zeitanteile, keine einzelnen Latenzen oder Treiber. Für Einzeldauern zunächst separat mit Windows Performance Recorder aufzeichnen und im Performance Analyzer Einzelereignisse als CSV exportieren. Die CSV benötigt Typ, Module, Function, Count=1 und eine Dauerspalte. Die Auswertung gruppiert nach Modul." Foreground="#B0B3C2" TextWrapping="Wrap" Margin="0,5,0,0"/></StackPanel></Border>
<WrapPanel Grid.Row="2" Margin="0,0,0,10"><TextBlock Text="Messdauer" VerticalAlignment="Center" Margin="0,0,8,0"/><ComboBox x:Name="Duration" Width="100" SelectedIndex="1" Margin="0,0,10,6"><ComboBoxItem Content="5 s" Tag="5"/><ComboBoxItem Content="10 s" Tag="10"/><ComboBoxItem Content="20 s" Tag="20"/><ComboBoxItem Content="30 s" Tag="30"/></ComboBox><Button x:Name="Start" Content="Zähler messen" Padding="14,8" Margin="0,0,8,6"/><Button x:Name="Cancel" Content="Abbrechen" Padding="14,8" Margin="0,0,8,6" IsEnabled="False"/><Button x:Name="Export" Content="Bericht speichern" Padding="14,8" Margin="0,0,8,6" IsEnabled="False"/><Button x:Name="Import" Content="WPA-CSV öffnen" Padding="14,8" Margin="0,0,8,6" ToolTip="Einzelereignisse mit Typ, Modul, Funktion, Dauer und Count=1"/><ComboBox x:Name="CsvFormat" Width="235" SelectedIndex="0" Margin="0,0,8,6" ToolTip="Trennzeichen und Dezimalformat der CSV"><ComboBoxItem Content="Komma-Trennung · Dezimalpunkt" Tag="CommaDot"/><ComboBoxItem Content="Semikolon · Dezimalkomma" Tag="SemicolonComma"/></ComboBox><Button x:Name="Wpr" Content="Windows Performance Recorder öffnen" Padding="14,8" Margin="0,0,8,6"/></WrapPanel>
<Grid Grid.Row="3"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions><TextBlock x:Name="Summary" Text="Noch keine Zähler gemessen." TextWrapping="Wrap" Foreground="#B0B3C2" Margin="0,0,0,9"/><DataGrid Grid.Row="1" x:Name="Rows" AutoGenerateColumns="False" IsReadOnly="True" CanUserAddRows="False" HeadersVisibility="Column" Background="#1A1A1E" Foreground="#F4F6FF" RowBackground="#242429" AlternatingRowBackground="#242429" BorderBrush="#383941"><DataGrid.Resources><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#242429"/><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="Padding" Value="8"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="Padding" Value="6"/></Style></DataGrid.Resources><DataGrid.Columns><DataGridTextColumn Header="Prozessor" Binding="{Binding Processor}" Width="*"/><DataGridTextColumn Header="DPC/s max." Binding="{Binding DpcsPerSecondMax}" Width="*"/><DataGridTextColumn Header="Interrupts/s max." Binding="{Binding InterruptsPerSecondMax}" Width="*"/><DataGridTextColumn Header="DPC-Zeit % max." Binding="{Binding DpcPercentMax}" Width="*"/><DataGridTextColumn Header="ISR-Zeit % max." Binding="{Binding InterruptPercentMax}" Width="*"/></DataGrid.Columns></DataGrid><DataGrid Grid.Row="1" x:Name="EventRows" Visibility="Collapsed" AutoGenerateColumns="False" IsReadOnly="True" CanUserAddRows="False" HeadersVisibility="Column" Background="#1A1A1E" Foreground="#F4F6FF" RowBackground="#242429" AlternatingRowBackground="#242429" BorderBrush="#383941"><DataGrid.Resources><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#242429"/><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="Padding" Value="8"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="Padding" Value="6"/></Style></DataGrid.Resources><DataGrid.Columns><DataGridTextColumn Header="Typ" Binding="{Binding Type}" Width="55"/><DataGridTextColumn Header="Modul" Binding="{Binding Module}" Width="2*"/><DataGridTextColumn Header="Ereignisse" Binding="{Binding Count}" Width="*"/><DataGridTextColumn Header="Gesamt ms" Binding="{Binding TotalMs}" Width="*"/><DataGridTextColumn Header="Max. ms" Binding="{Binding PeakMs}" Width="*"/><DataGridTextColumn Header="p95 ms" Binding="{Binding P95Ms}" Width="*"/></DataGrid.Columns></DataGrid></Grid>
<TextBlock Grid.Row="4" x:Name="Status" Margin="0,12,0,0" Foreground="#C4A0FF" TextWrapping="Wrap" Text="Bereit. Die Messung startet erst auf Knopfdruck."/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea;$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in 'Duration','Start','Cancel','Export','Import','CsvFormat','Wpr','Summary','Rows','EventRows','Status'){$ui[$n]=$w.FindName($n);if(!$ui[$n]){throw "Fehlendes Element $n"}}
 if($SelfTest){try{if($ui.Cancel.IsEnabled -or $ui.Export.IsEnabled -or $ui.Duration.Items.Count -ne 4 -or $ui.CsvFormat.Items.Count -ne 2 -or $ui.EventRows.Visibility -ne 'Collapsed'){throw 'Initialzustand'};return @{Success=$true}}finally{$w.Close()}}
 $state=@{Worker=$null;Handle=$null;Sync=$null;Report=$null;Mode=''};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[timespan]::FromMilliseconds(150)
 $ui.Start.Add_Click({
  if($state.Worker){return}
  try{
   $seconds=[int]$ui.Duration.SelectedItem.Tag
   if($seconds -notin 5,10,20,30){throw 'Ungültige Messdauer.'}
   $state.Report=$null;$state.Mode='counter';$ui.Export.IsEnabled=$false;$ui.Rows.ItemsSource=$null;$ui.EventRows.ItemsSource=$null;$ui.Start.IsEnabled=$false;$ui.Duration.IsEnabled=$false;$ui.Import.IsEnabled=$false;$ui.CsvFormat.IsEnabled=$false;$ui.Cancel.IsEnabled=$true
   $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='Starte';Done=0;Total=$seconds})
   $state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($core,$seconds,$sync) $ErrorActionPreference="Stop"; . $core; Start-TGFDpcCounterCheck -Seconds $seconds -Sync $sync').AddArgument($core).AddArgument($seconds).AddArgument($state.Sync)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$ui.Start.IsEnabled=$true;$ui.Duration.IsEnabled=$true;$ui.Import.IsEnabled=$true;$ui.CsvFormat.IsEnabled=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.Import.Add_Click({
  if($state.Worker){return}
  $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='WPA-Einzelereignisse (*.csv)|*.csv';$d.Title='DPC-/ISR-Einzelereignisse auswählen'
  if(!$d.ShowDialog($w)){return}
  try{
   $item=Get-Item -LiteralPath $d.FileName -Force -ErrorAction Stop
   if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.FullName.StartsWith('\\') -or $item.Length -gt 16MB){throw 'Reguläre lokale CSV bis 16 MiB auswählen.'}
   $format=[string]$ui.CsvFormat.SelectedItem.Tag;if($format -notin 'CommaDot','SemicolonComma'){throw 'CSV-Format auswählen.'}
   $state.Report=$null;$state.Mode='import';$ui.Export.IsEnabled=$false;$ui.Rows.ItemsSource=$null;$ui.EventRows.ItemsSource=$null;$ui.Summary.Text='Import wird geprüft …';$ui.Start.IsEnabled=$false;$ui.Import.IsEnabled=$false;$ui.Duration.IsEnabled=$false;$ui.CsvFormat.IsEnabled=$false;$ui.Cancel.IsEnabled=$true
   $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='CSV wird geprüft …'})
   $state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($core,$path,$format,$sync) $ErrorActionPreference="Stop"; $file=[IO.File]::Open($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read);try{if($file.Length -gt 16MB){throw "CSV zu groß"};$reader=[IO.StreamReader]::new($file,[Text.UTF8Encoding]::new($false,$true),$true);try{$csv=$reader.ReadToEnd()}finally{$reader.Dispose()}}finally{$file.Dispose()};. $core;ConvertFrom-TGFDpcEventCsv -Csv $csv -Format $format -Sync $sync').AddArgument($core).AddArgument($item.FullName).AddArgument($format).AddArgument($state.Sync)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$ui.Start.IsEnabled=$true;$ui.Import.IsEnabled=$true;$ui.Duration.IsEnabled=$true;$ui.CsvFormat.IsEnabled=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.Cancel.Add_Click({if($state.Sync){$state.Sync.CancelRequested=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text='Abbruch angefordert …'}}.GetNewClosure())
 $timer.Add_Tick({
  if(!$state.Worker){return};$ui.Status.Text=[string]$state.Sync.Message
  if(!$state.Handle.IsCompleted){return};$timer.Stop()
  try{
   $r=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]};$report=$r|Select-Object -Last 1
   if(!$report.Success){throw 'Ergebnis unvollständig.'}
   if($state.Mode -eq 'import'){
    if($report.Schema -ne 'tgf-dpc-events-v1' -or !$report.Groups.Count){throw 'Keine Einzelereignisse.'}
    $ui.Rows.Visibility='Collapsed';$ui.EventRows.Visibility='Visible';$ui.EventRows.ItemsSource=$report.Groups
    $ui.Summary.Text=Format-TGFDpcSummary -Report $report -Mode import -English:(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    $ui.Status.Text='Lokale CSV ausgewertet. Zeitbereich und Herkunft stammen aus der Datei. Keine Kausalität oder Echtheit behauptet.'
   }else{
    if($report.Schema -ne 'tgf-dpc-counters-v1' -or !$report.Processors.Count){throw 'Unvollständiges Zählerergebnis.'}
    $ui.EventRows.Visibility='Collapsed';$ui.Rows.Visibility='Visible';$ui.Rows.ItemsSource=@($report.Processors|Sort-Object Processor)
    $ui.Summary.Text=Format-TGFDpcSummary -Report $report -Mode counters -English:(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    $ui.Status.Text='Abgeschlossen. Werte sind keine Einzellatenzen und identifizieren keine Treiber.'
   }
   $state.Report=$report;$ui.Export.IsEnabled=$true
  }catch{$ui.Status.Text=if($state.Sync.CancelRequested){'Messung abgebrochen. Kein Bericht erstellt.'}elseif($state.Mode -eq 'import'){"CSV konnte nicht ausgewertet werden. $($_.Exception.Message)"}else{"Zähler nicht verfügbar. $($_.Exception.Message)"}}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$ui.Start.IsEnabled=$true;$ui.Duration.IsEnabled=$true;$ui.Import.IsEnabled=$true;$ui.CsvFormat.IsEnabled=$true;$ui.Cancel.IsEnabled=$false}
 }.GetNewClosure())
 $ui.Export.Add_Click({if(!$state.Report){return};$d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'TGF DPC counters (*.json)|*.json'}else{'TGF DPC-Zähler (*.json)|*.json'};$d.FileName=if($state.Report.Schema -eq 'tgf-dpc-events-v1'){'TGF-DPC-Ereignisse.json'}else{'TGF-DPC-Zaehler.json'};if($d.ShowDialog($w)){try{[IO.File]::WriteAllText($d.FileName,($state.Report|ConvertTo-Json -Depth 8),[Text.UTF8Encoding]::new($false));$ui.Status.Text='Bericht lokal gespeichert.'}catch{$ui.Status.Text=$_.Exception.Message}}}.GetNewClosure())
 $ui.Wpr.Add_Click({try{if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Open Windows Performance Recorder? Configure and start the ETW capture there separately.'}else{'Windows Performance Recorder öffnen? Die ETW-Aufnahme wird dort separat eingerichtet und gestartet.'}),'Performance Recorder','YesNo','Question','No') -ne 'Yes'){return};. $core;$r=Open-TGFDpcWpr -Confirmed;$ui.Status.Text=$r.Message}catch{$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $w.Add_Closing({param($sender,$e)if($state.Worker){$e.Cancel=$true;$state.Sync.CancelRequested=$true;$ui.Status.Text='Messung wird abgebrochen …'}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop()}.GetNewClosure());$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
