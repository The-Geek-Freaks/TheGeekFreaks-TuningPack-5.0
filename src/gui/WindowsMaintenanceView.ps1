#Requires -Version 5.1
function Show-TGFWindowsMaintenance {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\WindowsMaintenance.ps1'
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Windows-Wartung" Width="1050" Height="750" MinWidth="780" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,8"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Speicher und Wiederherstellung" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Vorschau und Windows-Werkzeuge öffnen. TGF löscht keine Dateien." Foreground="#C5C3D7" Margin="0,0,0,12"/></StackPanel>
<WrapPanel Grid.Row="1"><TextBlock Text="Älter als Tage" Margin="0,8,7,0"/><TextBox x:Name="Days" Text="7" Width="56" Padding="6" Margin="0,0,10,8" AutomationProperties.Name="Alter in Tagen"/><Button x:Name="Preview" Content="Temp-Vorschau"/><Button x:Name="Storage" Content="Windows-Speicherbereinigung"/><Button x:Name="Points" Content="Wiederherstellungspunkte lesen"/><Button x:Name="Protection" Content="Systemschutz öffnen"/><Button x:Name="Create" Content="Punkt erstellen"/><Button x:Name="Restore" Content="Wiederherstellung öffnen"/></WrapPanel>
<TextBox x:Name="Output" Grid.Row="2" Background="#262530" Foreground="White" BorderThickness="0" Padding="14" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" Text="Noch keine Prüfung. Kein Inhalt wird automatisch geändert."/>
<TextBlock x:Name="Status" Grid.Row="3" Margin="0,12,0,0" Foreground="#B9A4FF" Text="Bereit. Ein Wiederherstellungspunkt ist keine vollständige Datensicherung."/>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Days','Preview','Storage','Points','Protection','Create','Restore','Output','Status'){$ui[$n]=$w.FindName($n)}
 if($SelfTest){try{return @{Success=($null -ne $ui.Preview -and $ui.Days.Text -eq '7')}}finally{$w.Close()}}
 $state=@{Worker=$null;Handle=$null;Action=$null};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $run={param($action,$days)
  if($state.Worker){return}
  $state.Action=$action
  foreach($n in 'Days','Preview','Storage','Points','Protection','Create','Restore'){$ui[$n].IsEnabled=$false}
  $ui.Status.Text='Windows wird abgefragt …'
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($core,$action,$days) $ErrorActionPreference="Stop";. $core;switch($action){Preview {Get-TGFTempPreview -OlderThanDays $days} Points {Get-TGFRestorePointStatus} Create {New-TGFUserRestorePoint -Confirmed}}').AddArgument($core).AddArgument($action).AddArgument($days)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};foreach($n in 'Days','Preview','Storage','Points','Protection','Create','Restore'){$ui[$n].IsEnabled=$true};$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure()
 $timer.Add_Tick({
  if(-not $state.Worker -or -not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $r=@($state.Worker.EndInvoke($state.Handle))[-1]
   if($state.Worker.HadErrors -or -not $r){throw 'Keine verlässliche Antwort.'}
   if($state.Action -eq 'Preview'){
    $lines=@("Temp-Dateien im obersten Ordner, älter als $($r.Days) Tage",("$($r.Rows.Count) Dateien · {0:N2} MiB in der angezeigten Auswahl" -f ($r.TotalBytes/1MB)), '')
    foreach($item in $r.Rows){$lines+=('{0} · {1:N0} Bytes · {2}' -f $item.Name,$item.Bytes,$item.Modified)}
    if($r.More){$lines+='Weitere Dateien sind in dieser Vorschau nicht enthalten.'}
    $lines+=@('',$r.Note)
    $ui.Output.Text=$lines -join [Environment]::NewLine
    $ui.Status.Text='Nur Vorschau. Die Windows-Speicherbereinigung entscheidet nach deiner Auswahl über eine Löschung.'
   }else{
    $points=if($state.Action -eq 'Create'){$r.Status}else{$r}
    $lines=@("Computerschutz: $($points.Protection)","Richtlinie: $($points.Policy)",'')
    foreach($p in $points.Points){$lines+=("#$($p.Sequence) · $($p.Description) · $($p.CreationTime)")}
    if(-not $points.Points.Count){$lines+='Keine Wiederherstellungspunkte gemeldet.'}
    if($points.More){$lines+='Weitere Punkte wurden nicht angezeigt.'}
    $lines+=@('',$points.Note)
    $ui.Output.Text=$lines -join [Environment]::NewLine
    $ui.Status.Text=if($state.Action -eq 'Create'){$r.Message}else{'Windows-Punkte gelesen.'}
   }
  }catch{$ui.Status.Text="Abfrage fehlgeschlagen: $($_.Exception.Message)"}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;foreach($n in 'Days','Preview','Storage','Points','Protection','Create','Restore'){$ui[$n].IsEnabled=$true}}
 }.GetNewClosure())
 $ui.Preview.Add_Click({
  $days=0;if(-not [int]::TryParse($ui.Days.Text,[ref]$days) -or $days -lt 1 -or $days -gt 3650){$ui.Status.Text='Alter zwischen 1 und 3650 Tagen angeben.';return}
  & $run 'Preview' $days
 }.GetNewClosure())
 $ui.Points.Add_Click({& $run 'Points' 0}.GetNewClosure())
 $ui.Create.Add_Click({
  if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Create a new Windows restore point? Windows may reject it if System Protection is unavailable or because of the 24-hour limit.'}else{'Einen neuen Windows-Wiederherstellungspunkt erstellen? Windows kann einen Punkt wegen fehlendem Computerschutz oder der 24-Stunden-Grenze ablehnen.'}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Restore point'}else{'Wiederherstellungspunkt'}),'YesNo','Question','No') -eq 'Yes'){& $run 'Create' 0}
 }.GetNewClosure())
 foreach($id in 'Storage','Protection','Restore'){
  $ui[$id].Tag=$id
  $ui[$id].Add_Click({
   $page=[string]$this.Tag
   $question=switch($page){
    Storage {$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Open Windows storage settings? Cleanup runs only after a further selection there.'}else{'Windows-Speichereinstellungen öffnen? Eine Bereinigung wird erst dort nach weiterer Auswahl ausgeführt.'})}
    Protection {$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Open Windows System Protection? You can check the status for each drive there.'}else{'Windows-Systemschutz öffnen? Dort lässt sich der Status je Laufwerk prüfen.'})}
    Restore {$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Open Windows System Restore? A restore starts only after a further selection in Windows.'}else{'Windows-Systemwiederherstellung öffnen? Eine Wiederherstellung startet erst nach weiterer Auswahl in Windows.'})}
   }
   if([Windows.MessageBox]::Show($w,$question,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Windows maintenance'}else{'Windows-Wartung'}),'YesNo','Question','No') -ne 'Yes'){return}
   try{. $core;$null=Open-TGFMaintenancePage -Page $page -Confirmed;$ui.Status.Text='Windows-Ansicht geöffnet.'}catch{$ui.Status.Text=$_.Exception.Message}
  }.GetNewClosure())
 }
 $w.Add_Closing({param($sender,$eventArgs)if($state.Worker){$eventArgs.Cancel=$true;$ui.Status.Text='Bitte den gestarteten Schritt abschließen lassen.'}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop()}.GetNewClosure())
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}