#Requires -Version 5.1
function Show-TGFServiceOverview {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $src=Split-Path -Parent $PSScriptRoot
 $core=Join-Path $src 'core'
 . (Join-Path $core 'ServiceOverview.ps1')
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Dienstvergleich" Width="1180" Height="800" MinWidth="860" MinHeight="570" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="13,8"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Dienstvergleich" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><TextBlock Text="Vergleicht die Starttypen mit einer lokalen Referenzliste. Prüfe vor dem Ändern die Abhängigkeiten." Foreground="#C5C3D7" Margin="0,0,0,14"/></StackPanel>
<WrapPanel Grid.Row="1"><Button x:Name="Read" Content="Dienste lesen"/><Button x:Name="Cancel" Content="Abbrechen" IsEnabled="False"/><TextBlock Text="Filter" VerticalAlignment="Center" Margin="10,0,8,7"/><ComboBox x:Name="Filter" Width="140" SelectedIndex="0" Padding="7,5" Margin="0,0,9,8"><ComboBoxItem Content="Alle"/><ComboBoxItem Content="Abweichung"/><ComboBoxItem Content="Identisch"/><ComboBoxItem Content="Fehlt"/><ComboBoxItem Content="Unbekannt"/></ComboBox><TextBox x:Name="Search" Width="220" Padding="8,5" Margin="0,0,9,8" AutomationProperties.Name="Dienstsuche"/><Button x:Name="Export" Content="Auswahl exportieren" IsEnabled="False"/></WrapPanel>
<Grid Grid.Row="2" Margin="0,4,0,10"><Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
<DataGrid x:Name="Rows" AutoGenerateColumns="False" CanUserAddRows="False" HeadersVisibility="Column" Background="#201F29" Foreground="White" RowBackground="#262530" AlternatingRowBackground="#262530">
<DataGrid.Resources><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#332943"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="7"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="5"/></Style></DataGrid.Resources>
<DataGrid.Columns>
<DataGridTemplateColumn Header="Prüfen" Width="64"><DataGridTemplateColumn.CellTemplate><DataTemplate><CheckBox IsEnabled="{Binding CanExport}" IsChecked="{Binding Select,Mode=TwoWay,UpdateSourceTrigger=PropertyChanged}" HorizontalAlignment="Center"/></DataTemplate></DataGridTemplateColumn.CellTemplate></DataGridTemplateColumn>
<DataGridTextColumn Header="Dienst" Binding="{Binding Name}" Width="110" IsReadOnly="True"/><DataGridTextColumn Header="Ist" Binding="{Binding Actual}" Width="80" IsReadOnly="True"/><DataGridTextColumn Header="Referenz" Binding="{Binding Reference}" Width="90" IsReadOnly="True"/><DataGridTextColumn Header="Status" Binding="{Binding State}" Width="85" IsReadOnly="True"/><DataGridTextColumn Header="Vergleich" Binding="{Binding Difference}" Width="105" IsReadOnly="True"/><DataGridTextColumn Header="Abhängige" Binding="{Binding Dependents}" Width="*" IsReadOnly="True"/>
</DataGrid.Columns></DataGrid>
<Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="16" Margin="12,0,0,0"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock x:Name="Title" FontSize="18" FontWeight="SemiBold" Text="Einzelheiten"/><TextBlock x:Name="Details" Foreground="#D8D2E5" Margin="0,10,0,0" Text="Einen Dienst auswählen."/></StackPanel></ScrollViewer></Border>
</Grid>
<TextBlock Grid.Row="3" Text="Ein Export enthält nur eine vorhandene TGF-Kennung. Er ändert keine Dienste. Der TGF-Katalog prüft die Auswahl vor einer möglichen Anwendung erneut." Foreground="#BDBBCE" FontSize="12" Margin="0,0,0,8"/>
<TextBlock Grid.Row="4" x:Name="Status" Text="Bereit. Die Abfrage startet nach deiner Auswahl." Foreground="#B9A4FF"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Read','Cancel','Filter','Search','Export','Rows','Title','Details','Status'){$ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Steuerelement $n fehlt."}}
 $state=@{Rows=@();Catalog=@();Worker=$null;Handle=$null;Sync=$null}
 $refresh={
  $filter=[string]$ui.Filter.SelectedItem.Content;$q=$ui.Search.Text.Trim()
  $ui.Rows.ItemsSource=@($state.Rows|Where-Object {($filter -eq 'Alle' -or $_.Difference -eq $filter) -and (-not $q -or "$($_.Name) $($_.Purpose) $($_.Detail)".IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -ge 0)})
 }.GetNewClosure()
 $ui.Filter.Add_SelectionChanged({& $refresh}.GetNewClosure());$ui.Search.Add_TextChanged({& $refresh}.GetNewClosure())
 $ui.Rows.Add_SelectionChanged({$row=$ui.Rows.SelectedItem;if($row){$ui.Title.Text="$($row.Name) · $($row.Purpose)";$ui.Details.Text=$row.Detail}}.GetNewClosure())
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $ui.Read.Add_Click({
  if($state.Worker){return}
  $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='Starte ...'})
  $ui.Read.IsEnabled=$false;$ui.Export.IsEnabled=$false;$ui.Cancel.IsEnabled=$true
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($core,$sync) $ErrorActionPreference="Stop"; . (Join-Path $core "TweakEngine.ps1") -ReadOnly; . (Join-Path $core "ServiceOverview.ps1"); $baseline=Get-TGFServiceBaseline; $catalog=@(Get-TGFTweakCatalog); $rows=@(Get-TGFServiceComparison -Baseline $baseline -Catalog $catalog -Sync $sync); @{Rows=$rows;Catalog=$catalog}').AddArgument($core).AddArgument($state.Sync)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{$ui.Status.Text=$_.Exception.Message;if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$ui.Read.IsEnabled=$true;$ui.Cancel.IsEnabled=$false}
 }.GetNewClosure())
 $timer.Add_Tick({
  if(-not $state.Worker){return}
  if($state.Sync.Message){$ui.Status.Text=$state.Sync.Message}
  if(-not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $result=@($state.Worker.EndInvoke($state.Handle))[-1]
   if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   if(-not $result -or $null -eq $result.Rows){throw 'Kein Ergebnis.'}
   $state.Rows=@($result.Rows);$state.Catalog=@($result.Catalog)
   & $refresh
   $ui.Export.IsEnabled=@($state.Rows|Where-Object CanExport).Count -gt 0
   $ui.Status.Text="$($state.Rows.Count) Referenzdienste gelesen. Eine Abweichung ist keine Leistungsempfehlung."
  }catch{$state.Rows=@();$state.Catalog=@();& $refresh;$ui.Status.Text="Abfrage fehlgeschlagen: $($_.Exception.Message)"}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$ui.Read.IsEnabled=$true;$ui.Cancel.IsEnabled=$false}
 }.GetNewClosure())
 $ui.Cancel.Add_Click({if($state.Worker){$state.Sync.CancelRequested=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text='Abbruch angefordert.'}}.GetNewClosure())
 $ui.Export.Add_Click({
  if($state.Worker){return}
  try{
   $null=$ui.Rows.CommitEdit()
   $profile=New-TGFServiceProfile -Rows $state.Rows -Catalog $state.Catalog
   if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'The TGF selection concerns Windows Search. Disabling it later affects search and the Outlook index. The file contains only an identifier and makes no changes yet. Export it?'}else{'Die TGF-Auswahl betrifft die Windows-Suche. Eine spätere Deaktivierung beeinträchtigt die Suche und den Outlook-Index. Die Datei enthält nur eine Kennung und ändert noch nichts. Exportieren?'}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Export selection'}else{'Auswahl exportieren'}),'YesNo','Warning','No') -ne 'Yes'){return}
   $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='TGF Profil (*.json)|*.json';$dialog.FileName='TGF-Dienstpruefung.json'
   if($dialog.ShowDialog($w)){$profile|ConvertTo-Json -Depth 4|Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop;$ui.Status.Text='Profil exportiert. Es wurde kein Dienst geändert.'}
  }catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs) if($state.Worker){$state.Sync.CancelRequested=$true}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose();$state.Worker=$null}}.GetNewClosure())
 if($SelfTest){try {if($ui.Cancel.IsEnabled -or $ui.Export.IsEnabled -or $state.Worker){throw 'Initialzustand falsch'};return @{Success=$true}}finally{$w.Close()}}
 & $refresh
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}