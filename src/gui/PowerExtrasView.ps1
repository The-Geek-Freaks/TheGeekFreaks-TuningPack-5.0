#Requires -Version 5.1
function Show-TGFPowerExtras {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\PowerExtras.ps1'
 . $core
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Energieoptionen" Width="870" Height="600" MinWidth="720" MinHeight="480" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,9"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Weitere Energieoptionen" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><TextBlock Text="Netz und Akku getrennt. Es wird nur der aktive Energieplan bearbeitet." Foreground="#C5C3D7" Margin="0,0,0,15"/></StackPanel>
<WrapPanel Grid.Row="1"><ComboBox x:Name="Option" Width="340" DisplayMemberPath="Label" Padding="8,5" Margin="0,0,10,8" AutomationProperties.Name="Energieoption"/><ComboBox x:Name="Mode" Width="120" Padding="8,5" Margin="0,0,10,8" SelectedIndex="0" AutomationProperties.Name="Betriebsart"><ComboBoxItem Content="Netzbetrieb" Tag="AC"/><ComboBoxItem Content="Akku" Tag="DC"/></ComboBox><Button x:Name="Read" Content="Wert lesen"/><Button x:Name="AppBoost" Content="Priorität einzelner Apps" Margin="8,0,0,8"/></WrapPanel>
<Border Grid.Row="2" Background="#262530" CornerRadius="8" Padding="18" Margin="0,8,0,12"><StackPanel>
<TextBlock x:Name="Description" FontSize="15"/><TextBlock x:Name="Current" Margin="0,14,0,10" FontWeight="SemiBold"/>
<WrapPanel><TextBlock Text="Zielwert" VerticalAlignment="Center" Margin="0,0,10,0"/><ComboBox x:Name="Target" Width="130" Padding="8,5" Margin="0,0,10,8" AutomationProperties.Name="Zielwert"/><Button x:Name="Apply" Content="Änderung prüfen" IsEnabled="False"/><Button x:Name="Undo" Content="Wiederherstellen" IsEnabled="False"/></WrapPanel>
<TextBlock Text="1 und 2 stehen bei Tasten und Deckel für Standby und Ruhezustand. Nur Werte auswählen, die auf dem Gerät funktionieren. Anwendungs- oder Gruppenrichtlinien können Vorrang haben." Foreground="#C4BFD5" Margin="0,12,0,0"/>
</StackPanel></Border>
<TextBlock Grid.Row="3" x:Name="Status" Text="Eine Option wählen und Wert lesen." Foreground="#B9A4FF"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Option','Mode','Read','Description','Current','Target','Apply','Undo','AppBoost','Status'){$ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Steuerelement $n fehlt."}}
 $english=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
 $ui.AppBoost.Content=if($english){'Per-app priority boost'}else{'Priorität einzelner Apps'}
 $ui.AppBoost.Add_Click({
  try{
   Show-TGFProcessBoost -Owner $w
  }catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $settings=$script:PowerExtraItems
 $state=@{Snapshot=$null}
 $ui.Option.ItemsSource=@(foreach($k in $script:PowerExtraItems.Keys){[pscustomobject]@{Id=$k;Label=if($english){[TgfLanguage]::Text($script:PowerExtraItems[$k].Label)}else{$script:PowerExtraItems[$k].Label}}})
 $invalidate={
  $state.Snapshot=$null;$ui.Apply.IsEnabled=$false;$ui.Undo.IsEnabled=$false;$ui.Current.Text='Noch nicht gelesen.'
  if($ui.Option.SelectedItem){$item=$settings[$ui.Option.SelectedItem.Id];$ui.Description.Text=$item.Help;$ui.Target.ItemsSource=$item.Values;$ui.Target.SelectedIndex=0}
 }.GetNewClosure()
 $ui.Option.Add_SelectionChanged({& $invalidate}.GetNewClosure());$ui.Mode.Add_SelectionChanged({& $invalidate}.GetNewClosure())
 $ui.Read.Add_Click({
  & $invalidate
  try{. $core; $mode=[string]$ui.Mode.SelectedItem.Tag;$snap=Get-TGFPowerExtraSnapshot -Setting $ui.Option.SelectedItem.Id -Mode $mode;$state.Snapshot=$snap;$ui.Current.Text="Aktuell $($snap.Value) · Plan $($snap.Plan) · $mode";$ui.Apply.IsEnabled=(-not $snap.Backup);$ui.Undo.IsEnabled=$snap.Backup;$ui.Status.Text=if($snap.Backup){'Sicherung vorhanden. Zuerst wiederherstellen.'}else{'Verfügbare Einstellung gelesen.'}}
  catch{$ui.Status.Text="Wert nicht verfügbar. $($_.Exception.Message)"}
 }.GetNewClosure())
 $ui.Apply.Add_Click({
  $snap=$state.Snapshot;if(-not $snap -or $null -eq $ui.Target.SelectedItem){return}
  $target=[uint32]$ui.Target.SelectedItem
  $question="$($ui.Option.SelectedItem.Label) · $($snap.Mode)" + [Environment]::NewLine + "Plan $($snap.Plan)" + [Environment]::NewLine + "$($snap.Value) → $target" + [Environment]::NewLine + $(if($english){'Back up the original setting and apply this change?'}else{'Originalwert sichern und ändern?'})
  if([Windows.MessageBox]::Show($w,$question,$(if($english){'Power option'}else{'Energieoption'}),'YesNo','Question','No') -ne 'Yes'){return}
  try{. $core; $null=Set-TGFPowerExtraValue -Setting $snap.Setting -Mode $snap.Mode -Plan $snap.Plan -Expected $snap.Value -Target $target;$ui.Status.Text='Wert geändert und zurückgelesen.'}catch{$ui.Status.Text=$_.Exception.Message}finally{$message=$ui.Status.Text; $ui.Read.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent));$ui.Status.Text=$message+' '+$ui.Status.Text}
 }.GetNewClosure())
 $ui.Undo.Add_Click({
  $snap=$state.Snapshot;if(-not $snap){return}
  if([Windows.MessageBox]::Show($w,$(if($english){"Restore the saved value for $($ui.Option.SelectedItem.Label), $($snap.Mode), plan $($snap.Plan)?"}else{"Sicherung für $($ui.Option.SelectedItem.Label), $($snap.Mode), Plan $($snap.Plan) wiederherstellen?"}),$(if($english){'Undo'}else{'Rücknahme'}),'YesNo','Question','No') -ne 'Yes'){return}
  try{. $core; $null=Restore-TGFPowerExtraValue -Setting $snap.Setting -Mode $snap.Mode -Plan $snap.Plan;$ui.Status.Text='Ursprünglicher Wert wiederhergestellt.'}catch{$ui.Status.Text=$_.Exception.Message}finally{$message=$ui.Status.Text; $ui.Read.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent));$ui.Status.Text=$message+' '+$ui.Status.Text}
 }.GetNewClosure())
 if($SelfTest){try{$ui.Option.SelectedIndex=0; $ui.Option.SelectedIndex=3; if ($ui.Target.Items.Count -ne 2){throw "Zielauswahl fehlt"};if($ui.Option.Items.Count -ne 6 -or $ui.Apply.IsEnabled -or $ui.Undo.IsEnabled){throw 'Initialzustand fehlerhaft'};return @{Success=$true}}finally{$w.Close()}}
 $ui.Option.SelectedIndex=0
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}