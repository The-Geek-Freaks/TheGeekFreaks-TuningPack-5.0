#Requires -Version 5.1
function Show-TGFWindowsPlus {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
 . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\WindowsPlus.ps1')
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Windows · Tipps und Werkzeuge" Width="1000" Height="720" MinWidth="800" MinHeight="600" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.1    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Tipps und Werkzeuge" FontSize="25" FontWeight="Bold"/><TextBlock Text="Windows-Einstellungen, Berichte und Tastenkombinationen" Foreground="#CDCBD8" Margin="0,3,0,14"/></StackPanel>
<TextBox x:Name="Search" Grid.Row="1" Padding="10" Margin="0,0,0,12" ToolTip="Suchen" AutomationProperties.Name="Tipps und Tastenkürzel durchsuchen"/>
<Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions><ListBox x:Name="List" Background="#201F29" Foreground="White" DisplayMemberPath="Name"/><Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="18" Margin="14,0,0,0"><DockPanel><Button x:Name="Run" DockPanel.Dock="Bottom" Content="Öffnen" Padding="12" Background="#7040BD" Foreground="White" IsEnabled="False"/><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock x:Name="Title" FontSize="21" FontWeight="SemiBold" TextWrapping="Wrap"/><TextBlock x:Name="Command" Margin="0,10,0,0" Foreground="#B9A4FF" FontSize="16" TextWrapping="Wrap"/><TextBlock x:Name="Detail" Margin="0,14,0,0" TextWrapping="Wrap"/><TextBox x:Name="Output" Margin="0,16,0,0" Background="#201F29" Foreground="White" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" BorderThickness="0"/></StackPanel></ScrollViewer></DockPanel></Border></Grid>
<TextBlock x:Name="Status" Grid.Row="3" Text="Suche nach Funktion oder Tastenkombination." Margin="0,12,0,0" Foreground="#CDCBD8" TextWrapping="Wrap"/></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml)); try {$window=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$window.Owner=$Owner}; $window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{}; foreach($n in 'Search','List','Title','Command','Detail','Output','Run','Status'){$ui[$n]=$window.FindName($n)}
 $tips=@(Get-TGFWindowsPlusTips)
 $refresh={ $q=$ui.Search.Text.Trim(); $ui.List.ItemsSource=@($tips | Where-Object { -not $q -or ("$($_.Name) $($_.Command) $($_.Detail)").IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -ge 0 }); if($ui.List.Items.Count){
     $ui.List.SelectedIndex=0
     $ui.Status.Text="$($ui.List.Items.Count) Treffer · Nach Funktion oder Kürzel suchen."
 } else {
     $ui.Title.Text='Kein Treffer'
     $ui.Command.Text=''
     $ui.Detail.Text='Probiere einen kürzeren Begriff wie Akku, Desktop oder Win.'
     $ui.Output.Clear()
     $ui.Run.IsEnabled=$false
     $ui.Status.Text='Suche ändern oder leeren.'
 } }.GetNewClosure()
 $ui.Search.Add_TextChanged({ & $refresh }.GetNewClosure())
 $ui.List.Add_SelectionChanged({$item=$ui.List.SelectedItem;if($item){$ui.Title.Text=$item.Name;$ui.Command.Text=$item.Command;$ui.Detail.Text=$item.Detail;$ui.Output.Clear();$ui.Run.IsEnabled=[bool]$item.Action}}.GetNewClosure())
 $ui.Run.Add_Click({
  $item=$ui.List.SelectedItem; if(-not $item.Action){return}; $path=$null
  if($item.Action -eq 'driverbackup') { Add-Type -AssemblyName System.Windows.Forms; $folder=New-Object Windows.Forms.FolderBrowserDialog; $folder.Description='Zielordner für Treibersicherung'; if($folder.ShowDialog() -ne 'OK'){return}; $path=$folder.SelectedPath; if([Windows.MessageBox]::Show($(if(("TgfLanguage" -as [type]) -and [TgfLanguage]::English){"Export drivers to '$path'?"}else{"Treiber nach '$path' exportieren?"}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Back up drivers'}else{'Treiber sichern'}),'YesNo','Question','No') -ne 'Yes'){return} }
  if($item.Action -in 'batteryreport','sleepstudy') { $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='HTML-Bericht (*.html)|*.html';$dialog.FileName='TGF-'+$item.Action+'.html';if(-not $dialog.ShowDialog($window)){return};$path=$dialog.FileName }
  if($item.Action -eq 'wlanreport' -and [Windows.MessageBox]::Show($(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Windows will create a Wi-Fi report. Continue?'}else{'Windows erstellt einen WLAN-Bericht. Fortfahren?'}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Wi-Fi report'}else{'WLAN-Bericht'}),'YesNo','Question','No') -ne 'Yes'){return}
  try { $result=Invoke-TGFWindowsPlusAction -Action $item.Action -ReportPath $path; $ui.Output.Text=[string]$result; $ui.Status.Text='Aktion abgeschlossen.' }catch{$ui.Status.Text="Fehler: $_"}
 }.GetNewClosure())
 & $refresh
 if($SelfTest){try {
    $ui.Search.Text='kein-treffer-xyz'
    if($ui.Run.IsEnabled -or $ui.Command.Text -or $ui.Title.Text -ne 'Kein Treffer'){throw 'Alte Aktion bleibt bei leerem Ergebnis sichtbar'}
    $ui.Search.Text='Win +'
    if ($ui.List.Items.Count -lt 12) {throw 'Tastenkombinationen fehlen'}
    $ui.Search.Text='powercfg'; if($ui.List.Items.Count -lt 4){throw 'Suche fehlgeschlagen'}; return @{Success=$true;Tips=$tips.Count} } finally {$window.Close()} }
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
