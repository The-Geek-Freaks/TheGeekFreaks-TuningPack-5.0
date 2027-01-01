#Requires -Version 5.1
function Show-TGFCommunityStats {
 param($Owner,[switch]$SelfTest,[string]$Language='')
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 $w=[Windows.Window]::new();$w.Title='TGF 5.0.2 · Community';$w.Width=820;$w.Height=600;$w.MinWidth=600;$w.MinHeight=450;$w.WindowStartupLocation='CenterOwner';if($Owner){$w.Owner=$Owner}
 $w.Background='#17161F';$w.Foreground='White';$w.FontFamily='Segoe UI';$w.FontSize=14
 $grid=[Windows.Controls.Grid]::new();$grid.Margin='18';$w.Content=$grid
 foreach($height in 'Auto','Auto','*','Auto'){$row=[Windows.Controls.RowDefinition]::new();$row.Height=[Windows.GridLengthConverter]::new().ConvertFromString($height);$grid.RowDefinitions.Add($row)}
 $en=if($Language){$Language -eq 'en'}else{(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)}
 $title=[Windows.Controls.TextBlock]::new();$title.FontSize=22;$title.FontWeight='Bold';$title.Text=if($en){'Community statistics'}else{'Community-Statistik'};$null=$grid.Children.Add($title)
 $top=[Windows.Controls.StackPanel]::new();$top.Orientation='Horizontal';$top.Margin='0,12,0,10';[Windows.Controls.Grid]::SetRow($top,1);$null=$grid.Children.Add($top)
 $period=[Windows.Controls.ComboBox]::new();$period.Width=160;$period.ItemsSource=if($en){@('Week','Month','All time')}else{@('Woche','Monat','Gesamt')};$period.SelectedIndex=0;$null=$top.Children.Add($period)
 $refresh=[Windows.Controls.Button]::new();$refresh.Content=if($en){'Load statistics'}else{'Statistik laden'};$refresh.Margin='10,0,0,0';$refresh.Padding='10,6';$null=$top.Children.Add($refresh)
 $output=[Windows.Controls.TextBox]::new();$output.IsReadOnly=$true;$output.AcceptsReturn=$true;$output.TextWrapping='Wrap';$output.VerticalScrollBarVisibility='Auto';$output.Background='#272533';$output.Foreground='White';$output.Padding='10';[Windows.Controls.Grid]::SetRow($output,2);$null=$grid.Children.Add($output)
 $status=[Windows.Controls.TextBlock]::new();$status.TextWrapping='Wrap';$status.Margin='0,10,0,0';$status.Text=if($en){'No request has been sent. Only public leaderboard entries are counted; this is not a global user total.'}else{'Noch keine Anfrage. Gezählt werden nur öffentliche Ranglisteneinträge; dies ist keine globale Nutzerzahl.'};[Windows.Controls.Grid]::SetRow($status,3);$null=$grid.Children.Add($status)
 $state=@{Worker=$null;Handle=$null};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $refresh.Add_Click({
  if($state.Worker){return};$refresh.IsEnabled=$false;$period.IsEnabled=$false;$status.Text=if($en){'Loading public lists…'}else{'Öffentliche Listen werden geladen …'}
  try{$state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($core,$period) . (Join-Path $core "TweakEngine.ps1") -ReadOnly; . (Join-Path $core "OnlineHub.ps1"); . (Join-Path $core "TGFCommunityStats.ps1"); Get-TGFCommunityStatistics -Period $period').AddArgument($core).AddArgument(@('week','month','all')[$period.SelectedIndex]);$state.Handle=$state.Worker.BeginInvoke();$timer.Start()}catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$refresh.IsEnabled=$true;$period.IsEnabled=$true;$status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $timer.Add_Tick({
  if(!$state.Worker -or !$state.Handle.IsCompleted){return};$timer.Stop()
  try{$r=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]};$data=$r[-1]
   $lines=@(if($en){'Returned leaderboard entries; up to 100 per category. A person may appear more than once. Values are not independently verified.'}else{'Zurückgegebene Ranglisteneinträge; bis zu 100 je Kategorie. Personen können mehrfach vorkommen. Werte sind nicht unabhängig geprüft.'},'')
   foreach($row in $data.Rows){if(!$row.Success){$lines+= "$($row.Kind): $(if($en){'unavailable'}else{'nicht verfügbar'}) · $($row.Error)";continue};$lines+="$($row.Kind): $($row.Count) / $($row.Limit) · $(if($en){'skipped'}else{'übersprungen'}): $($row.Skipped)";if($null -ne $row.Average){$lines+="  $(if($en){'Mean'}else{'Mittelwert'}): $($row.Average) · $(if($en){'Best'}else{'Bestwert'}): $($row.Best)$(if($row.Kind -eq 'dns'){if($en){' ms · p95 (lower is better)'}else{' ms · p95 (kleiner ist besser)'}}else{if($en){' points'}else{' Punkte'}})"}}
   $output.Text=$lines -join [Environment]::NewLine;$status.Text="UTC: $($data.RetrievedAt) · $($data.Period)"
  }catch{$status.Text=$_.Exception.Message}finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$refresh.IsEnabled=$true;$period.IsEnabled=$true}
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs)if($state.Worker){$eventArgs.Cancel=$true;$status.Text=if($en){'Please wait for the request to finish.'}else{'Bitte warte, bis die Anfrage beendet ist.'}}}.GetNewClosure())
 if($SelfTest){try{return @{Success=($period.Items.Count -eq 3 -and !$state.Worker -and $output.IsReadOnly)}}finally{$w.Close()}}
 if('TgfToolHost' -as [type]){[void][TgfToolHost]::Show($w)}else{[void]$w.ShowDialog()}
}
