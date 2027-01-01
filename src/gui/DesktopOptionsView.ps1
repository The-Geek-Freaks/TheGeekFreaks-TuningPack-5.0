#Requires -Version 5.1
function Show-TGFDesktopOptions {
 param($Owner,[switch]$SelfTest)
 $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\DesktopOptions.ps1'
 . $core
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Desktop und Eingabe" Width="950" Height="680" MinWidth="760" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Windows-Optionen" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Einzelne Windows-Optionen lesen, ändern und zurücknehmen." Foreground="#C5C4D8" Margin="0,0,0,14"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<ListBox x:Name="Options" DisplayMemberPath="Title" Background="#262530" Foreground="White" BorderBrush="#3B3848" ScrollViewer.HorizontalScrollBarVisibility="Disabled" AutomationProperties.Name="Bedienungsoptionen">
 <ListBox.ItemContainerStyle><Style TargetType="ListBoxItem"><Setter Property="Padding" Value="10,7"/><Setter Property="Foreground" Value="White"/></Style></ListBox.ItemContainerStyle>
</ListBox>
<Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="18" Margin="14,0,0,0"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel>
<TextBlock x:Name="Title" FontSize="20" FontWeight="SemiBold" TextWrapping="Wrap"/><TextBlock x:Name="Description" Margin="0,10,0,10" TextWrapping="Wrap"/>
<TextBlock x:Name="Current" Foreground="#B9A4FF" FontWeight="SemiBold" Margin="0,0,0,14"/>
<WrapPanel><Button x:Name="Change" Content="Umschalten" Background="#6B35FF" Foreground="White" Padding="12,8" Margin="0,0,8,8" IsEnabled="False"/><Button x:Name="Undo" Content="Ursprung wiederherstellen" Background="#392551" Foreground="White" Padding="12,8" IsEnabled="False"/></WrapPanel>
<TextBlock x:Name="Detail" TextWrapping="Wrap" Foreground="#C5C4D8" Margin="0,10,0,0"/>
</StackPanel></ScrollViewer></Border></Grid>
<DockPanel Grid.Row="2" Margin="0,12,0,0"><Button x:Name="Refresh" Content="Erneut lesen" DockPanel.Dock="Right" Padding="12,8"/><TextBlock x:Name="Status" Text="Eine Option auswählen." Foreground="#B9A4FF" TextWrapping="Wrap"/></DockPanel>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Options','Title','Description','Current','Change','Undo','Refresh','Status','Detail'){$ui[$n]=$w.FindName($n)}
 $state=@{Current=$null}
 $ui.Options.ItemsSource=@(foreach($id in $script:DesktopOptions.Keys){[pscustomobject]@{Id=$id;Title=$script:DesktopOptions[$id].Title;Detail=$script:DesktopOptions[$id].Detail}})
 if($SelfTest){try {return @{Success=($ui.Options.Items.Count -eq 16 -and -not $ui.Change.IsEnabled -and -not $ui.Undo.IsEnabled)}}finally{$w.Close()}}
 $refresh={
  $item=$ui.Options.SelectedItem;if(-not $item){return}
  $ui.Detail.Text='';$ui.Change.Content=(& $tr 'Umschalten');$ui.Title.Text=$item.Title;$ui.Description.Text=$item.Detail;$ui.Change.IsEnabled=$false;$ui.Undo.IsEnabled=$false;$state.Current=$null
  try {
   . $core
   $state.Current=Get-TGFDesktopOption $item.Id
   $ui.Current.Text=if($state.Current){(& $tr 'Aktuell eingeschaltet')}else{(& $tr 'Aktuell ausgeschaltet')}
   $saved=Test-Path -LiteralPath (Get-TGFDesktopBackupPath $item.Id)
   $ui.Change.Content=if($state.Current){(& $tr 'Ausschalten')}else{(& $tr 'Einschalten')}
   $ui.Change.IsEnabled=-not $saved;$ui.Undo.IsEnabled=$saved
   $ui.Detail.Text=if($saved){(& $tr 'Sicherung vorhanden. Zuerst den Ursprungswert wiederherstellen.')}else{(& $tr 'Vor der Änderung wird der Ursprungswert gesichert.')}
   $ui.Status.Text=(& $tr 'Wert von Windows gelesen.')
  } catch {$ui.Current.Text=(& $tr 'Nicht verfügbar');$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure()
 $ui.Options.Add_SelectionChanged({& $refresh}.GetNewClosure())
 $ui.Refresh.Add_Click({& $refresh}.GetNewClosure())
 $ui.Change.Add_Click({
  $item=$ui.Options.SelectedItem
  if(-not $item -or $null -eq $state.Current){return}
  $to=-not $state.Current
  $what=if($to){'einschalten'}else{'ausschalten'}
  if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"$(if($to){'Turn on'}else{'Turn off'}) $(& $tr $item.Title)?"}else{"$($item.Title) $what?"}),(& $tr 'Windows-Option'),'YesNo','Question','No') -ne 'Yes'){return}
  try{. $core;$null=Set-TGFDesktopOption -Id $item.Id -Value $to -Expected $state.Current;& $refresh}
  catch {$msg=$_.Exception.Message;& $refresh;$ui.Status.Text=$msg}
 }.GetNewClosure())
 $ui.Undo.Add_Click({
  $item=$ui.Options.SelectedItem;if(-not $item){return}
  if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Restore the original value for $(& $tr $item.Title)?"}else{"Ursprungswert für $($item.Title) wiederherstellen?"}),(& $tr 'Rücknahme'),'YesNo','Question','No') -ne 'Yes'){return}
  try{. $core;$null=Undo-TGFDesktopOption -Id $item.Id;& $refresh}catch{$msg=$_.Exception.Message;& $refresh;$ui.Status.Text=$msg}
 }.GetNewClosure())
 $ui.Options.SelectedIndex=0
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}