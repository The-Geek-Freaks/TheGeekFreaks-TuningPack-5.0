#Requires -Version 5.1
function Show-TGFTerminalOptions {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\TerminalOptions.ps1'
 . $core
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Windows Terminal" Width="1000" Height="706" MinWidth="780" MinHeight="480" WindowStartupLocation="CenterOwner" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,9"/><Setter Property="Margin" Value="0,0,9,7"/></Style>
 <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="Foreground" Value="#EAE9F5"/></Style>
</Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.1    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Windows Terminal" FontSize="26" FontWeight="Bold" Margin="0,5,0,5"/><TextBlock Text="Kopieren, Tabs und Fenster für das aktuelle Windows-Konto anpassen. Profile und Befehle bleiben erhalten." Foreground="#C8C5D8" Margin="0,0,0,16"/></StackPanel>
<WrapPanel Grid.Row="1" Margin="0,0,0,7"><TextBlock Text="Ausgabe" Margin="0,7,10,0"/><ComboBox x:Name="Edition" Width="205" DisplayMemberPath="Title" Padding="8,6" Margin="0,0,14,6" AutomationProperties.Name="Terminal-Ausgabe"/><TextBox x:Name="Search" Width="245" Padding="8,6" Margin="0,0,10,6" ToolTip="Suchen" AutomationProperties.Name="Optionen durchsuchen"/><Button x:Name="Read" Content="Erneut einlesen"/></WrapPanel>
<Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="4*"/><ColumnDefinition Width="5*"/></Grid.ColumnDefinitions>
<ListBox x:Name="List" DisplayMemberPath="Title" Foreground="White" Background="#201F29" BorderBrush="#3B3848" ScrollViewer.HorizontalScrollBarVisibility="Disabled" AutomationProperties.Name="Terminal-Optionen">
<ListBox.ItemContainerStyle><Style TargetType="ListBoxItem"><Setter Property="Padding" Value="9,7"/><Setter Property="Foreground" Value="White"/></Style></ListBox.ItemContainerStyle>
</ListBox>
<Border Grid.Column="1" Background="#23242F" CornerRadius="10" Padding="18" Margin="14,0,0,0"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel>
<TextBlock x:Name="Group" Foreground="#C8AFFA" FontWeight="SemiBold"/>
<TextBlock x:Name="Title" FontSize="21" FontWeight="SemiBold" Margin="0,5,0,5"/>
<TextBlock x:Name="Key" FontFamily="Consolas" Foreground="#CDCBD8"/>
<TextBlock x:Name="Help" Margin="0,16,0,14"/>
<TextBlock Text="Gespeicherter Wert" FontSize="12" Foreground="#CDCBD8"/>
<TextBlock x:Name="Current" FontWeight="SemiBold" Margin="0,5,0,14"/>
<TextBlock Text="Gewünschter Wert" FontSize="12" Foreground="#CDCBD8"/>
<ComboBox x:Name="To" Padding="7,5" Margin="0,6,0,14" DisplayMemberPath="Label" AutomationProperties.Name="Zielwert"/>
<WrapPanel><Button x:Name="Change" Content="Änderung prüfen" Background="#734FBC" IsEnabled="False"/><Button x:Name="Restore" Content="Zurücknehmen" IsEnabled="False"/></WrapPanel>
<TextBlock Text="Nur diese Option wird gesichert. Einzelne Einstellungen werden erst nach dem Öffnen eines neuen Terminalfensters sichtbar. Ältere Terminalversionen können einzelne Optionen ignorieren." Foreground="#C2BED6" FontSize="13" Margin="0,10,0,0"/>
</StackPanel></ScrollViewer></Border>
</Grid>
<TextBlock x:Name="Status" Grid.Row="3" Margin="0,14,0,0" Foreground="#B9A4FF"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup))
 try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}
 $w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Edition','Search','Read','List','Group','Title','Key','Help','Current','To','Change','Restore','Status'){
  $ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Fehlendes Element $n"}
 }
 $items=@(foreach($id in $script:TerminalOptions.Keys){$x=$script:TerminalOptions[$id];[pscustomobject]@{Id=$id;Title=$x[1];Group=$x[0];Help=$x[2]}})
 $ui.Edition.ItemsSource=@([pscustomobject]@{Id='Stable';Title='Windows Terminal'},[pscustomobject]@{Id='Preview';Title='Windows Terminal Preview'},[pscustomobject]@{Id='Unpackaged';Title='Ungepackte Version'})
 $ui.Edition.SelectedIndex=0
 if(-not $SelfTest){
  foreach($edition in $ui.Edition.Items){if(Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA $script:TerminalFiles[$edition.Id]) -PathType Leaf){$ui.Edition.SelectedItem=$edition;break}}
 }
 $state=@{Token=$null;Test=[bool]$SelfTest;Backup=$false}
 $refresh={
  $ui.Change.IsEnabled=$false;$ui.Restore.IsEnabled=$false;$state.Token=$null;$state.Backup=$false
  $ui.To.ItemsSource=$null;$ui.Current.Text='';$ui.Status.Text=''
  $item=$ui.List.SelectedItem
  $ui.Title.Text=$item.Title;$ui.Group.Text=$item.Group;$ui.Key.Text=$item.Id;$ui.Help.Text=$item.Help
  if(-not $item){$ui.Status.Text='Keine passende Option gefunden.';return}
  try{
   . $core
   $def=Get-TGFTerminalDefinition $ui.Edition.SelectedItem.Id $item.Id
   $ui.To.ItemsSource=@(foreach($pair in $def.Choices.GetEnumerator()){[pscustomobject]@{Token=$pair.Key;Label=$pair.Value}})
   if($state.Test){$text='{"copyOnSelect":false}'}else{$text=Read-TGFTerminalFile $def}
   $state.Token=Get-TGFPreferenceValue $def $text
   $ui.Current.Text=if($state.Token -in '@missing','null'){'Standard der Terminalversion'}elseif($def.Choices.Contains($state.Token)){$def.Choices[$state.Token]}else{$state.Token}
   $state.Backup=-not $state.Test -and (Test-Path -LiteralPath $def.Backup -PathType Leaf)
   $ui.Restore.IsEnabled=$state.Backup
   $ui.Status.Text=if($state.Backup){'Eine Sicherung liegt vor. Vor weiterer Änderung zuerst zurücknehmen.'}else{'Zielwert auswählen. Erst die Bestätigung schreibt in die Datei.'}
   $ui.To.SelectedIndex=-1
  }catch{$ui.Current.Text='Nicht verfügbar';$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure()
 $filter={
  $q=$ui.Search.Text.Trim()
  $ui.List.ItemsSource=@($items|Where-Object { !$q -or ("$($_.Id) $($_.Title) $($_.Group) $($_.Help)").IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -ge 0 })
  if($ui.List.Items.Count){$ui.List.SelectedIndex=0}else{& $refresh}
 }.GetNewClosure()
 $ui.List.Add_SelectionChanged({ & $refresh }.GetNewClosure())
 $ui.Edition.Add_SelectionChanged({ & $refresh }.GetNewClosure())
 $ui.Search.Add_TextChanged({ & $filter }.GetNewClosure())
 $ui.Read.Add_Click({ & $refresh }.GetNewClosure())
 $ui.To.Add_SelectionChanged({
  $ui.Change.IsEnabled=($null -ne $state.Token -and -not $state.Backup -and $null -ne $ui.To.SelectedItem -and $state.Token -cne $ui.To.SelectedItem.Token)
 }.GetNewClosure())
 $modify={
  param([bool]$undo)
  if($state.Test -or !$state.Token -or !$ui.List.SelectedItem){return}
  $item=$ui.List.SelectedItem;$edition=$ui.Edition.SelectedItem
  $next=if($undo){$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Restore saved value'}else{'Gesicherten Wert wiederherstellen'})}else{$ui.To.SelectedItem.Label}
  $prompt=$edition.Title+' · '+$item.Title+[Environment]::NewLine+$ui.Current.Text+' → '+$next+[Environment]::NewLine+$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Save to settings.json?'}else{'In settings.json speichern?'})
  if([Windows.MessageBox]::Show($w,$prompt,'Windows Terminal','YesNo','Question','No') -ne 'Yes'){return}
  try{
   . $core
   $null=Set-TGFTerminalPreference -Edition $edition.Id -Key $item.Id -Expected $state.Token -Target $ui.To.SelectedItem.Token -Undo:$undo
   & $refresh
   $ui.Status.Text='Änderung gespeichert und überprüft. '+$ui.Status.Text
  }catch{$reason=$_.Exception.Message;& $refresh;$ui.Status.Text=$reason}
 }.GetNewClosure()
 $ui.Change.Add_Click({& $modify $false}.GetNewClosure())
 $ui.Restore.Add_Click({& $modify $true}.GetNewClosure())
 & $filter
 if($SelfTest){try{
    if($ui.List.Items.Count -ne 21 -or $state.Token -cne 'false'){throw "Initialzustand fehlerhaft. $($ui.Status.Text)"}
    $ui.Search.Text='tabWidthMode';$ui.To.SelectedIndex=2
    if($ui.List.Items.Count -ne 1 -or $ui.To.SelectedItem.Token -ne '"compact"' -or -not $ui.Change.IsEnabled){throw 'Auswahl fehlerhaft.'}
    $ui.Search.Text='zzznichtgefunden'
    if($ui.Change.IsEnabled -or $state.Token){throw 'Alte Auswahl weiterhin aktiv.'}
    return @{Success=$true}
 }finally{$w.Close()}}
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
