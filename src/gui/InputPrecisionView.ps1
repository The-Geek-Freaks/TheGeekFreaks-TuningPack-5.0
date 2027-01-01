#Requires -Version 5.1
function Show-TGFInputPrecision {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\InputPrecision.ps1'
 . $core
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Eingabe und Anzeige" Width="950" Height="680" MinWidth="760" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    GAMING &amp; GERÄTE" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Präzise Werte" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Windows-Werte einlesen und einzeln ändern." Foreground="#C5C4D8" Margin="0,0,0,14"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<ListBox x:Name="Options" DisplayMemberPath="Title" Background="#262530" Foreground="White" BorderBrush="#3B3848"/>
<Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="18" Margin="14,0,0,0"><StackPanel>
<TextBlock x:Name="Title" FontSize="20" FontWeight="SemiBold" TextWrapping="Wrap"/><TextBlock x:Name="Description" Margin="0,10,0,10" TextWrapping="Wrap"/>
<TextBlock x:Name="Current" Foreground="#B9A4FF" FontWeight="SemiBold" Margin="0,0,0,10"/>
<TextBlock x:Name="Range" Margin="0,0,0,7"/><TextBox x:Name="Target" Width="130" HorizontalAlignment="Left" Padding="8" Margin="0,0,0,12" AutomationProperties.Name="Neuer Wert"/>
<WrapPanel><Button x:Name="Change" Content="Wert prüfen und anwenden" Background="#6B35FF" Foreground="White" Padding="12,8" Margin="0,0,8,8" IsEnabled="False"/><Button x:Name="Undo" Content="Ursprung wiederherstellen" Background="#392551" Foreground="White" Padding="12,8" IsEnabled="False"/></WrapPanel>
<TextBlock x:Name="Detail" TextWrapping="Wrap" Foreground="#C5C4D8" Margin="0,10,0,0"/>
</StackPanel></Border></Grid>
<DockPanel Grid.Row="2" Margin="0,12,0,0"><Button x:Name="Refresh" Content="Erneut lesen" DockPanel.Dock="Right" Padding="12,8"/><TextBlock x:Name="Status" Text="Eine Option auswählen." Foreground="#B9A4FF" TextWrapping="Wrap"/></DockPanel>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Options','Title','Description','Current','Range','Target','Change','Undo','Refresh','Status','Detail'){$ui[$n]=$w.FindName($n)}
 $state=@{Current=$null}
 $ui.Options.ItemsSource=@(foreach($id in $script:InputPrecisionOptions.Keys){$option=$script:InputPrecisionOptions[$id];[pscustomobject]@{Id=$id;Title=$option.Title;Detail=$option.Detail;Min=$option.Min;Max=$option.Max;Unit=$option.Unit}})
 if($SelfTest){try {return @{Success=($ui.Options.Items.Count -eq 8 -and -not $ui.Change.IsEnabled -and -not $ui.Undo.IsEnabled)}}finally{$w.Close()}}
 $refresh={
  $item=$ui.Options.SelectedItem;if(-not $item){return}
  $ui.Title.Text=$item.Title;$ui.Description.Text=$item.Detail;$ui.Change.IsEnabled=$false;$ui.Undo.IsEnabled=$false;$state.Current=$null
  $ui.Range.Text="Angebotener Bereich: $($item.Min) bis $($item.Max) $($item.Unit)"
  try {
   . $core
   $state.Current=Get-TGFInputPrecisionValue $item.Id
   $ui.Current.Text="Aktuell: $($state.Current) $($item.Unit)";$ui.Target.Text=[string]$state.Current
   $saved=Test-Path -LiteralPath (Get-TGFInputPrecisionBackupPath $item.Id)
   $ui.Change.IsEnabled=-not $saved;$ui.Undo.IsEnabled=$saved
   $ui.Detail.Text=if($saved){'Sicherung vorhanden. Zuerst den Ursprungswert wiederherstellen.'}else{'Vor der Änderung wird der Ursprungswert gesichert.'}
   $ui.Status.Text='Wert von Windows gelesen.'
  } catch {$ui.Current.Text='Nicht verfügbar';$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure()
 $ui.Options.Add_SelectionChanged({& $refresh}.GetNewClosure())
 $ui.Refresh.Add_Click({& $refresh}.GetNewClosure())
 $ui.Change.Add_Click({
  $item=$ui.Options.SelectedItem
  if(-not $item -or $null -eq $state.Current){return}
  [uint32]$target=0
  if(-not [uint32]::TryParse($ui.Target.Text,[ref]$target) -or $target -lt $item.Min -or $target -gt $item.Max){$ui.Status.Text='Bitte einen ganzzahligen Wert im angezeigten Bereich eingeben.';return}
  if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"$($item.Title): $($state.Current) → $target $($item.Unit). Apply?"}else{"$($item.Title): $($state.Current) → $target $($item.Unit). Anwenden?"}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Windows value'}else{'Windows-Wert'}),'YesNo','Question','No') -ne 'Yes'){return}
  try{. $core;$null=Set-TGFInputPrecisionValue -Id $item.Id -Value $target -Expected $state.Current;& $refresh}
  catch {$msg=$_.Exception.Message;& $refresh;$ui.Status.Text=$msg}
 }.GetNewClosure())
 $ui.Undo.Add_Click({
  $item=$ui.Options.SelectedItem;if(-not $item){return}
  if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Restore the original value for $($item.Title)?"}else{"Ursprungswert für $($item.Title) wiederherstellen?"}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Restore'}else{'Rücknahme'}),'YesNo','Question','No') -ne 'Yes'){return}
  try{. $core;$null=Undo-TGFInputPrecisionValue -Id $item.Id;& $refresh}catch{$msg=$_.Exception.Message;& $refresh;$ui.Status.Text=$msg}
 }.GetNewClosure())
 $ui.Options.SelectedIndex=0
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}