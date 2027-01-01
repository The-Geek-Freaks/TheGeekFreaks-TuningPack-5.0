#Requires -Version 5.1
function Show-TGFSystemPanels {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\SystemPanels.ps1';. $core
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Windows-Schnellzugriff" Width="980" Height="700" MinWidth="780" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Windows-Werkzeuge finden" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Suche nach Windows-Einstellungen und klassischen Werkzeugen. Die Auswahl verändert nichts." Foreground="#C5C4D8" TextWrapping="Wrap" Margin="0,0,0,14"/></StackPanel>
<Grid Grid.Row="1" Margin="0,0,0,12"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><TextBox x:Name="Search" Padding="8" Margin="0,0,10,0" ToolTip="Suchen" AutomationProperties.Name="Windows-Werkzeuge suchen"/><ComboBox x:Name="Category" Grid.Column="1" Padding="8" AutomationProperties.Name="Kategorie"/></Grid>
<Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><ListBox x:Name="List" DisplayMemberPath="Name" Background="#262530" Foreground="White" BorderBrush="#3B3848"/>
<Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="18" Margin="14,0,0,0"><DockPanel><Button x:Name="Open" DockPanel.Dock="Bottom" Content="Windows-Ansicht öffnen" Background="#6B35FF" Foreground="White" Padding="12,8" IsEnabled="False"/><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock x:Name="Title" FontSize="20" FontWeight="SemiBold" TextWrapping="Wrap"/><TextBlock x:Name="Detail" Margin="0,12,0,0" TextWrapping="Wrap"/><TextBlock x:Name="Availability" Foreground="#B9A4FF" Margin="0,14,0,0" TextWrapping="Wrap"/></StackPanel></ScrollViewer></DockPanel></Border></Grid>
<TextBlock x:Name="Status" Grid.Row="3" Margin="0,12,0,0" Text="Eine Ansicht auswählen." Foreground="#B9A4FF" TextWrapping="Wrap"/>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Search','Category','List','Open','Title','Detail','Availability','Status'){$ui[$n]=$w.FindName($n)}
 $ui.Category.ItemsSource=@('Alle')+@((Get-TGFSystemPanelCatalog|Select-Object -ExpandProperty Category -Unique|Sort-Object))
 if($SelfTest){try{return @{Success=($ui.Category.Items.Count -ge 5 -and -not $ui.Open.IsEnabled)}}finally{$w.Close()}}
 $refresh={
  $ui.Open.IsEnabled=$false;$ui.Title.Text='';$ui.Detail.Text='';$ui.Availability.Text=''
  $ui.List.ItemsSource=@(Find-TGFSystemPanels -Query $ui.Search.Text -Category ([string]$ui.Category.SelectedItem))
  if($ui.List.Items.Count){$ui.List.SelectedIndex=0;$ui.Status.Text="$($ui.List.Items.Count) Treffer."}else{$ui.Title.Text='Kein Treffer';$ui.Status.Text='Suche oder Kategorie ändern.'}
 }.GetNewClosure()
 $ui.List.Add_SelectionChanged({
  $item=$ui.List.SelectedItem
  if(-not $item){$ui.Open.IsEnabled=$false;return}
  . $core
  $result=Get-TGFPanelAvailability $item
  $ui.Title.Text=$item.Name;$ui.Detail.Text=$item.Note;$ui.Availability.Text=$result.Status;$ui.Open.IsEnabled=$result.Available
 }.GetNewClosure())
 $ui.Search.Add_TextChanged({& $refresh}.GetNewClosure())
 $ui.Category.Add_SelectionChanged({& $refresh}.GetNewClosure())
 $ui.Open.Add_Click({
  $item=$ui.List.SelectedItem;if(-not $item){return}
  try{. $core;$result=Open-TGFSystemPanel -Id $item.Id -Confirmed;$ui.Status.Text=$result.Message}catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.Category.SelectedIndex=0
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}