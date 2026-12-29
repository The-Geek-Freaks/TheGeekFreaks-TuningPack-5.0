#Requires -Version 5.1
function Show-TGFWindowsFeatures {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\WindowsFeatures.ps1';. $core
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0 · Windows-Features" Width="980" Height="700" MinWidth="780" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Optionale Windows-Funktionen" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Mehrere Funktionen auswählen. Erst die Vorschau liest Status und Abhängigkeiten." Foreground="#C5C4D8" TextWrapping="Wrap" Margin="0,0,0,14"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions>
<ListBox x:Name="Options" SelectionMode="Extended" DisplayMemberPath="Name" Background="#262530" Foreground="White" BorderBrush="#3B3848"/>
<TextBox x:Name="Output" Grid.Column="1" Background="#262530" Foreground="White" BorderThickness="0" Padding="14" Margin="14,0,0,0" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/></Grid>
<WrapPanel Grid.Row="2" Margin="0,12,0,0"><Button x:Name="Preview" Content="Auswahl prüfen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Apply" Content="Aktivieren" Padding="12,8" Margin="0,0,8,8" IsEnabled="False"/><Button x:Name="Undo" Content="Eigene Änderungen zurücknehmen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Ssh" Content="OpenSSH prüfen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="More" Content="Windows-Optionen öffnen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Finish" Content="Sicherung abschließen" Padding="12,8" Margin="0,0,8,8"/></WrapPanel>
<TextBlock x:Name="Status" Grid.Row="3" Foreground="#B9A4FF" TextWrapping="Wrap" Text="Kein automatischer Neustart. Je nach Edition und Hardware können Funktionen fehlen."/>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in 'Options','Output','Preview','Apply','Undo','Finish','Ssh','More','Status'){$ui[$n]=$w.FindName($n)}
 $ui.Options.ItemsSource=@(Get-TGFFeatureChoices)
 if($SelfTest){try{return @{Success=($ui.Options.Items.Count -eq 16 -and -not $ui.Apply.IsEnabled)}}finally{$w.Close()}}
 $state=@{Worker=$null;Handle=$null;Action=$null;Ids=@();PreviewIds=@()};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $run={param($action,$ids)
  if($state.Worker){return}
  $state.Action=$action;$state.Ids=$ids;$ui.Apply.IsEnabled=$false
  foreach($n in 'Options','Preview','Undo','Finish','Ssh','More'){$ui[$n].IsEnabled=$false}
  $ui.Status.Text='Windows-Featurestatus wird bearbeitet …'
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($core,$action,$ids) $ErrorActionPreference="Stop";. $core;switch($action){Ssh {Get-TGFOpenSSHStatus} Preview {Get-TGFFeaturePreview -Ids $ids} Apply {Invoke-TGFFeatureSelection -Ids $ids -Confirmed} Undo {Undo-TGFFeatureSelection -Confirmed} Finish {Complete-TGFFeatureRecovery -Confirmed}}').AddArgument($core).AddArgument($action).AddArgument($ids)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};foreach($n in 'Options','Preview','Undo','Finish','Ssh','More'){$ui[$n].IsEnabled=$true};$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure()
 $timer.Add_Tick({
  if(-not $state.Worker -or -not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $res=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   if($state.Action -eq 'Ssh'){
    $ui.Output.Text=(($res|ForEach-Object {"$($_.Name) · $($_.Status)"}) -join [Environment]::NewLine)+[Environment]::NewLine+[Environment]::NewLine+'Unter Windows-Optionen lassen sich Client und Server getrennt installieren. SSH-Server können eingehende Verbindungen ermöglichen. Zugang und Firewall vor dem Start prüfen.'
    $ui.Status.Text='Status gelesen. Dienste und Firewall bleiben unverändert.'
   }elseif($state.Action -eq 'Preview'){
    $ui.Output.Text=($res|ForEach-Object {
     $d=@($_.Dependencies|ForEach-Object {"$($_.Id) $($_.State)"})
     "$($_.Name) · $($_.State) · $($_.Message)"+$(if($d.Count){' · '+($d -join ', ')}else{''})
    }) -join [Environment]::NewLine
    $state.PreviewIds=@($state.Ids)
    $ui.Apply.IsEnabled=($res.Count -eq $state.Ids.Count -and @($res|Where-Object {-not $_.Ready}).Count -eq 0)
    $ui.Status.Text='Prüfung abgeschlossen. Aktivieren erfordert eine Bestätigung.'
   }else{
    $item=$res[-1]
    $ui.Output.Text=$item.Message
    if($item.RestartNeeded){$ui.Output.Text += [Environment]::NewLine+'Windows meldet einen erforderlichen Neustart. TGF startet nicht neu.'}
    if($item.Details){$ui.Output.Text += [Environment]::NewLine+(($item.Details|ForEach-Object {"$($_.Id) · $($_.State)"}) -join [Environment]::NewLine)}
    $ui.Status.Text=if($item.Success){'Vorgang abgeschlossen.'}else{'Vorgang unvollständig.'}
   }
  }catch{$ui.Status.Text=$_.Exception.Message}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;foreach($n in 'Options','Preview','Undo','Finish','Ssh','More'){$ui[$n].IsEnabled=$true}}
 }.GetNewClosure())
 $ui.Ssh.Add_Click({& $run 'Ssh' @()}.GetNewClosure())
 $ui.More.Add_Click({try{Start-Process -FilePath 'ms-settings:optionalfeatures' -ErrorAction Stop}catch{$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $ui.Options.Add_SelectionChanged({$state.PreviewIds=@();$ui.Apply.IsEnabled=$false}.GetNewClosure())
 $ui.Preview.Add_Click({$ids=@($ui.Options.SelectedItems|ForEach-Object Id);if(-not $ids.Count){$ui.Status.Text='Funktionen auswählen.';return};& $run 'Preview' $ids}.GetNewClosure())
 $ui.Apply.Add_Click({
  $ids=@($ui.Options.SelectedItems|ForEach-Object Id)
  if(($ids -join ',') -cne ($state.PreviewIds -join ',')){return}
  $summary=($ui.Options.SelectedItems|ForEach-Object Name) -join ', '
  if([Windows.MessageBox]::Show($w,"Folgende Windows-Funktionen aktivieren? $summary. Eine Sicherung wird erstellt. Windows kann einen Neustart benötigen.",'Windows-Features','YesNo','Warning','No') -ne 'Yes'){return}
  & $run 'Apply' $ids
 }.GetNewClosure())
 $ui.Undo.Add_Click({
  if([Windows.MessageBox]::Show($w,'Eigene gesicherte Änderungen zurücknehmen? Bei weiteren Abhängigkeiten wird die Rücknahme gestoppt.','Windows-Features','YesNo','Warning','No') -ne 'Yes'){return}
  & $run 'Undo' @()
 }.GetNewClosure())
 $ui.Finish.Add_Click({
  if([Windows.MessageBox]::Show($w,'Die Sicherung abschließen, nachdem alle ursprünglichen Zustände wiederhergestellt sind?','Windows-Features','YesNo','Question','No') -ne 'Yes'){return}
  & $run 'Finish' @()
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs) if($state.Worker){$eventArgs.Cancel=$true;$ui.Status.Text='Bitte den Windows-Vorgang abschließen lassen.'}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop()}.GetNewClosure())
 $null=$w.ShowDialog()
}
