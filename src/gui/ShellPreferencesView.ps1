#Requires -Version 5.1
function Show-TGFShellPreferences {
 [CmdletBinding()]param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 if(!(Get-Command Invoke-TGFShellPreference -ErrorAction SilentlyContinue)){. (Join-Path $core 'ShellPreferences.ps1')}
 $en=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2" Width="990" Height="662" MinWidth="630" MinHeight="460" Background="#15141B" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Padding" Value="14,9"/><Setter Property="Margin" Value="0,6,8,2"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Background" Value="#342F43"/><Setter Property="BorderBrush" Value="#574E69"/><Setter Property="Foreground" Value="White"/>
 <Style.Triggers><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value=".48"/></Trigger><Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#12121B"/></Trigger></Style.Triggers></Style>
 <Style TargetType="ListBoxItem"><Setter Property="Padding" Value="10,8"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Style.Triggers>
 <Trigger Property="IsSelected" Value="True"><Setter Property="Foreground" Value="#100E19"/></Trigger>
 <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#100E19"/></Trigger></Style.Triggers></Style>
</Window.Resources>
<Grid Margin="22"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
<StackPanel Margin="0,0,0,14"><TextBlock x:Name="Title" FontSize="24" FontWeight="Bold"/><TextBlock x:Name="Info" TextWrapping="Wrap" Foreground="#CCC6DD" Margin="0,5,0,0"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="4*" MinWidth="225"/><ColumnDefinition Width="6*"/></Grid.ColumnDefinitions>
<DockPanel Margin="0,0,16,0">
 <TextBlock x:Name="FilterLabel" Foreground="#CEB9FF" DockPanel.Dock="Top" Margin="0,0,0,6"/>
 <TextBox x:Name="Filter" DockPanel.Dock="Top" Padding="8,7" Margin="0,0,0,8" Background="#25222D" Foreground="White" CaretBrush="White" BorderBrush="#564E68"/>
 <ComboBox x:Name="Groups" DockPanel.Dock="Top" DisplayMemberPath="Label" Padding="6,7" Margin="0,0,0,10"/>
 <TextBlock x:Name="Total" DockPanel.Dock="Bottom" Margin="0,8,0,0" Foreground="#CCC6DD"/>
 <ListBox x:Name="Settings" Background="#1B1923" Foreground="#FAF9FF" BorderBrush="#393644" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
  <ListBox.ItemTemplate><DataTemplate><TextBlock Text="{Binding Label}" TextWrapping="Wrap"/></DataTemplate></ListBox.ItemTemplate>
 </ListBox>
</DockPanel>
<Border Grid.Column="1" CornerRadius="12" Background="#211E2B" Padding="18" BorderBrush="#3C3647" BorderThickness="1">
 <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
 <StackPanel>
  <TextBlock x:Name="Group" Foreground="#FF9B5B" FontSize="12" FontWeight="Bold"/>
  <TextBlock x:Name="OptionTitle" TextWrapping="Wrap" FontSize="22" FontWeight="SemiBold" Margin="0,5,0,14"/>
  <TextBlock x:Name="ChoiceLabel" Foreground="#CEB9FF" Margin="0,0,0,6"/>
  <ComboBox x:Name="Values" DisplayMemberPath="Label" Padding="7,8" Margin="0,0,0,10"/>
  <TextBlock x:Name="Rollout" TextWrapping="Wrap" Foreground="#C8C0D9" Margin="0,2,0,12"/>
  <TextBox x:Name="Output" MinHeight="134" MaxHeight="240" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#15141B" BorderBrush="#4B455D" Foreground="White" Padding="12" Margin="0,0,0,8"/>
  <WrapPanel><Button x:Name="Preview"/><Button x:Name="Apply" Background="#693BEB"/><Button x:Name="Undo"/></WrapPanel>
 </StackPanel>
 </ScrollViewer>
</Border>
</Grid></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}
 $area=[Windows.SystemParameters]::WorkArea;$w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height;$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height)
 $u=@{};foreach($n in 'Title','Info','Filter','FilterLabel','Settings','Values','Output','Preview','Apply','Undo','Groups','Group','Total','OptionTitle','ChoiceLabel','Rollout'){$u[$n]=$w.FindName($n)}
 $u.Title.Text=if($en){'Desktop, Start & taskbar'}else{'Desktop, Start & Taskleiste'}
 $w.Title='TGF 5.0.2 · '+$u.Title.Text
 $u.Info.Text=if($en){'Preview changes for the signed-in account. Each backup keeps the original value or the Windows default.'}else{'Prüfe die Änderung für das angemeldete Konto. Die Sicherung merkt sich auch, wenn Windows bisher den Standard verwendet hat.'}
 $u.Preview.Content=if($en){'Preview'}else{'Vorschau'};$u.Apply.Content=if($en){'Apply'}else{'Anwenden'};$u.Undo.Content=if($en){'Undo'}else{'Rücknahme'}
 $u.FilterLabel.Text=if($en){'Find a setting'}else{'Einstellung suchen'}
 $u.ChoiceLabel.Text=if($en){'Your selection'}else{'Deine Auswahl'}
 [Windows.Automation.AutomationProperties]::SetName($u.Filter,$u.FilterLabel.Text)
 [Windows.Automation.AutomationProperties]::SetName($u.Values,$u.ChoiceLabel.Text)
 $groups=[ordered]@{all='Alle Bereiche';explorer='Explorer';taskbar='Taskleiste';start='Startmenü';windows='Fenster';desktop='Desktop'}
 if($en){$groups=[ordered]@{all='All sections';explorer='Explorer';taskbar='Taskbar';start='Start menu';windows='Windows';desktop='Desktop'}}
 $defs=@(Get-TGFShellDefinitions)
 $u.Groups.ItemsSource=@(foreach($k in $groups.Keys){[pscustomobject]@{Key=$k;Label=$groups[$k]}})
 $rows=@(foreach($d in $defs){[pscustomobject]@{Id=$d.Id;Label=$(if($en){$d.Name}else{$d.NameDE});Search="$($d.Name) $($d.NameDE) $($d.ValueName)";Definition=$d}})
 $state=@{Stamp='';Id='';Value=0}
 $reset={$state.Stamp='';$u.Apply.IsEnabled=$false;$u.Undo.IsEnabled=$false;$u.Output.Text=if($en){'Select Preview to check availability, current state and backup.'}else{'Mit „Vorschau“ prüfst du Verfügbarkeit, aktuellen Wert und Sicherung.'}}.GetNewClosure()
 $filter={
  $needle=$u.Filter.Text.Trim();$group=$u.Groups.SelectedItem.Key
  $visible=@($rows|Where-Object {($group -eq 'all' -or $_.Definition.Group -eq $group) -and $_.Search.IndexOf($needle,[StringComparison]::OrdinalIgnoreCase) -ge 0})
  $u.Settings.ItemsSource=$visible;$u.Total.Text="$($visible.Count) / $($rows.Count)"
  $u.Preview.IsEnabled=$visible.Count -gt 0
  if($visible.Count){$u.Settings.SelectedIndex=0}else{$u.Values.ItemsSource=$null;$u.Group.Text='';$u.OptionTitle.Text=if($en){'No matching settings'}else{'Keine passenden Einstellungen'};$u.Rollout.Text='';$u.Output.Text='';$u.Apply.IsEnabled=$false;$u.Undo.IsEnabled=$false;$state.Stamp=''}
 }.GetNewClosure()
 $u.Settings.Add_SelectionChanged({
  $d=$u.Settings.SelectedItem.Definition;if(!$d){return}
  $u.Group.Text=$groups[$d.Group].ToUpperInvariant();$u.OptionTitle.Text=$u.Settings.SelectedItem.Label
  $labels=if($en){$d.Labels}else{$d.LabelsDE}
  $u.Values.ItemsSource=@(for($i=0;$i -lt $d.Values.Count;$i++){[pscustomobject]@{Value=$d.Values[$i];Label=$labels[$i]}})
  $u.Values.SelectedIndex=0;& $reset
  $u.Rollout.Text=if($d.Existing){
    if($en){'Phased rollout. First make sure the setting is visible in Windows and select a value there. No hidden features are enabled.'}else{'Schrittweise Freigabe. Prüfe, ob die Option bereits in Windows sichtbar ist, und wähle sie dort einmal aus. Versteckte Funktionen bleiben unverändert.'}
  }elseif($en){'Windows may need a new Explorer session or sign-in to display the change.'}else{'Je nach Option musst du den Explorer neu starten oder dich neu anmelden, damit die Änderung sichtbar wird.'}
 }.GetNewClosure())
 $u.Values.Add_SelectionChanged($reset)
 $u.Preview.Add_Click({
  & $reset;if(!$u.Settings.SelectedItem -or !$u.Values.SelectedItem){return}
  $id=$u.Settings.SelectedItem.Id;$value=[int]$u.Values.SelectedItem.Value
  $r=Invoke-TGFShellPreference -Id $id -Value $value -Language $(if($en){'en'}else{'de'})
  $u.Output.Text=$r.Message
  if($r.Success -and $r.Stamp){$state.Stamp=$r.Stamp;$state.Id=$id;$state.Value=$value;$u.Apply.IsEnabled=[bool]$r.CanApply;$u.Undo.IsEnabled=[bool]$r.CanUndo}
 }.GetNewClosure())
 $change={param($action)
  if(!$state.Stamp){return}
  $prompt=if($action -eq 'Undo'){if($en){'Restore the saved value?'}else{'Gesicherten Wert wiederherstellen?'}}elseif($en){'Apply this change?'}else{'Diese Änderung anwenden?'}
  if([Windows.MessageBox]::Show($w,$prompt+[Environment]::NewLine+$u.OptionTitle.Text+[Environment]::NewLine+$u.Output.Text,$w.Title,'YesNo','Question','No') -ne 'Yes'){return}
  $r=Invoke-TGFShellPreference -Id $state.Id -Value $state.Value -Action $action -Stamp $state.Stamp -Confirmed -Language $(if($en){'en'}else{'de'})
  & $reset;$u.Output.Text=$r.Message
 }.GetNewClosure()
 $u.Apply.Add_Click({& $change 'Apply'}.GetNewClosure());$u.Undo.Add_Click({& $change 'Undo'}.GetNewClosure())
 $u.Filter.Add_TextChanged($filter);$u.Groups.Add_SelectionChanged($filter);$u.Groups.SelectedIndex=0
 if($SelfTest){try{
  if($u.Settings.Items.Count -ne $defs.Count -or $u.Apply.IsEnabled -or $u.Undo.IsEnabled){throw 'Initial state failed'}
  $u.Filter.Text='LaunchTo'
  if($u.Settings.Items.Count -ne 1 -or $u.Values.Items.Count -ne 4){throw 'Option filter failed'}
  $u.Filter.Text='';$u.Groups.SelectedIndex=2
  if($u.Settings.Items.Count -lt 2 -or $u.Settings.SelectedItem.Definition.Group -ne 'taskbar'){throw 'Group filter failed'}
  return @{Success=$true}
 }finally{$w.Close()}}
 $null=if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()}
}
