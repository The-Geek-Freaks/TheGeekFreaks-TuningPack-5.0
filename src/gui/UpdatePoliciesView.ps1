#Requires -Version 5.1
function Show-TGFUpdatePolicies {
 param($Owner,[switch]$SelfTest)
 $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\UpdatePolicies.ps1'
 . $core
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Windows Update" Width="1050" Height="750" MinWidth="780" MinHeight="540" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="13,8"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.1    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Update-Richtlinien" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><TextBlock Text="Gespeicherte Einstellungen ansehen und einzelne Richtlinien mit Sicherung ändern." Foreground="#C5C3D7" Margin="0,0,0,14"/></StackPanel>
<WrapPanel Grid.Row="1"><Button x:Name="Read" Content="Status lesen"/><Button x:Name="Settings" Content="Windows Update öffnen"/><Button x:Name="Hours" Content="Nutzungszeit in Windows"/><Button x:Name="Standard" Content="Standard / Büro"/></WrapPanel>
<Grid Grid.Row="2" Margin="0,4,0,10"><Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="2*"/></Grid.ColumnDefinitions>
<DataGrid x:Name="Items" AutoGenerateColumns="False" IsReadOnly="True" CanUserAddRows="False" HeadersVisibility="Column" Background="#201F29" Foreground="White" RowBackground="#262530" AlternatingRowBackground="#262530">
<DataGrid.Resources><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#332943"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="7"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="5"/></Style></DataGrid.Resources>
<DataGrid.Columns><DataGridTextColumn Header="Wert" Binding="{Binding Name}" Width="*"/><DataGridTextColumn Header="Inhalt" Binding="{Binding Value}" Width="130"/><DataGridTextColumn Header="Quelle" Binding="{Binding Source}" Width="190"/></DataGrid.Columns></DataGrid>
<Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="16" Margin="12,0,0,0"><StackPanel>
<ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock Text="Nutzungszeit festlegen" FontSize="17" FontWeight="SemiBold"/><TextBlock Text="Automatische Neustarts werden außerhalb dieses Zeitfensters versucht. Ganze Stunden, maximal 18 Stunden." Margin="0,6,0,8"/><ComboBox x:Name="HourPreset" SelectedIndex="0" Margin="0,0,0,8"><ComboBoxItem Content="Eigene Zeiten"/><ComboBoxItem Content="Büro · 08–17"/><ComboBoxItem Content="Gaming · 16–01"/><ComboBoxItem Content="Studio · 10–22"/></ComboBox><WrapPanel><TextBlock Text="Von" Margin="0,8,6,0"/><TextBox x:Name="HourStart" Text="8" Width="45" Padding="5"/><TextBlock Text="bis" Margin="10,8,6,0"/><TextBox x:Name="HourEnd" Text="17" Width="45" Padding="5"/></WrapPanel><Button x:Name="HourPreview" Content="Nutzungszeit prüfen"/><Button x:Name="HourApply" Content="Nutzungszeit anwenden" IsEnabled="False"/><Button x:Name="HourUndo" Content="Nutzungszeit zurücknehmen"/><TextBlock x:Name="HourDetail" Margin="0,0,0,12"/><TextBlock Text="Windows-Update-Treiber" FontSize="17" FontWeight="SemiBold"/><TextBlock Text="Optional Treiberangebote über Qualitätsupdates ausschließen. Sicherheits- und Qualitätsupdates bleiben aktiv." Margin="0,6,0,8"/><Button x:Name="DriversPreview" Content="Treiberregel prüfen"/><Button x:Name="DriversApply" Content="Treiberregel anwenden" IsEnabled="False"/><Button x:Name="DriversUndo" Content="Treiberregel zurücknehmen"/><TextBlock x:Name="DriversDetail" Margin="0,0,0,12"/><TextBlock Text="Funktionsupdates zurückstellen" FontSize="17" FontWeight="SemiBold"/><TextBlock Text="Richtlinien für Qualitäts- und Sicherheitsupdates werden dabei nicht verändert. Nur auf unterstützten, nicht verwalteten Geräten ohne bestehende Zielwerte." Foreground="#CBC5D7" Margin="0,8,0,12"/>
<ComboBox x:Name="Preset" DisplayMemberPath="Label" Padding="8,5" Margin="0,0,0,10" AutomationProperties.Name="Updateprofil"/>
<Button x:Name="Preview" Content="Vorschau"/><Button x:Name="Apply" Content="Profil anwenden" IsEnabled="False"/><Button x:Name="Undo" Content="Eigene Sicherung zurücknehmen"/>
<TextBlock x:Name="Details" Foreground="#CFC8E3" Margin="0,7,0,0"/>
</StackPanel></ScrollViewer></StackPanel></Border></Grid>
<TextBlock Grid.Row="3" Text="Richtlinien-Registry und PolicyManager sind Hinweise auf mögliche Herkunft. Windows, Organisation oder MDM können andere wirksame Vorgaben setzen." Foreground="#BDBBCE" FontSize="12" Margin="0,0,0,8"/>
<TextBlock Grid.Row="4" x:Name="Status" Text="Bereit. Status und Vorschau erfordern deine Auswahl." Foreground="#B9A4FF"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in 'Read','Settings','Hours','Standard','Items','Preset','Preview','Apply','Undo','Details','Status','HourPreset','HourStart','HourEnd','HourPreview','HourApply','HourUndo','HourDetail','DriversPreview','DriversApply','DriversUndo','DriversDetail'){$ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Steuerelement $n fehlt."}}
 $state=@{Preview=$null;Hours=$null;Drivers=$false}
 $ui.Preset.ItemsSource=@(foreach($id in Get-TGFUpdatePresetIds){[pscustomobject]@{Id=$id;Label=$script:TGFUpdatePresets[$id].Label}})
 $hoursInvalidate={$state.Hours=$null;$ui.HourApply.IsEnabled=$false}.GetNewClosure()
 $ui.HourStart.Add_TextChanged({& $hoursInvalidate}.GetNewClosure());$ui.HourEnd.Add_TextChanged({& $hoursInvalidate}.GetNewClosure())
 $ui.HourPreset.Add_SelectionChanged({switch($ui.HourPreset.SelectedIndex){1 {$ui.HourStart.Text='8';$ui.HourEnd.Text='17'} 2 {$ui.HourStart.Text='16';$ui.HourEnd.Text='1'} 3 {$ui.HourStart.Text='10';$ui.HourEnd.Text='22'}};& $hoursInvalidate}.GetNewClosure())
 $ui.HourPreview.Add_Click({$start=0;$end=0;if(-not [int]::TryParse($ui.HourStart.Text,[ref]$start) -or -not [int]::TryParse($ui.HourEnd.Text,[ref]$end)){$ui.HourDetail.Text=(& $tr 'Ganze Stunden angeben.');return};$p=Get-TGFActiveHoursPreview $start $end;$ui.HourDetail.Text=$p.Message;if($p.Success){$state.Hours=$p;$ui.HourApply.IsEnabled=$true}}.GetNewClosure())
 $ui.HourApply.Add_Click({$p=$state.Hours;if(-not $p){return};if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Set active hours from $($p.Start) to $($p.End) and back up the original values?"}else{"Nutzungszeit $($p.Start) bis $($p.End) Uhr setzen und ursprüngliche Werte sichern?"}),(& $tr 'Nutzungszeit'),'YesNo','Question','No') -ne 'Yes'){return};$r=Set-TGFActiveHours $p.Start $p.End;$ui.Status.Text=$r.Message;& $hoursInvalidate}.GetNewClosure())
 $ui.HourUndo.Add_Click({try{$saved=Get-TGFActiveHoursTarget}catch{$ui.Status.Text=$_.Exception.Message;return};if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Restore the saved active hours $($saved.Start) to $($saved.End)?"}else{"Gesicherte Nutzungszeit $($saved.Start) bis $($saved.End) Uhr zurücknehmen?"}),(& $tr 'Rücknahme'),'YesNo','Question','No') -ne 'Yes'){return};$r=Undo-TGFActiveHours;$ui.Status.Text=$r.Message;& $hoursInvalidate}.GetNewClosure())
 $ui.DriversPreview.Add_Click({$state.Drivers=$false;$ui.DriversApply.IsEnabled=$false;$p=Get-TGFDriverUpdatePreview;$ui.DriversDetail.Text=$p.Message;if($p.Success){$state.Drivers=$true;$ui.DriversApply.IsEnabled=$true}}.GetNewClosure())
 $ui.DriversApply.Add_Click({if(-not $state.Drivers){return};if([Windows.MessageBox]::Show($w,(& $tr 'Treiberangebote über Windows Update ausschließen und vorherigen Wert sichern?'),(& $tr 'Treiberregel'),'YesNo','Question','No') -ne 'Yes'){return};$r=Set-TGFDriverUpdateExclusion;$ui.Status.Text=$r.Message;$state.Drivers=$false;$ui.DriversApply.IsEnabled=$false}.GetNewClosure())
 $ui.DriversUndo.Add_Click({if([Windows.MessageBox]::Show($w,(& $tr 'Gesicherte Treiberregel wiederherstellen?'),(& $tr 'Rücknahme'),'YesNo','Question','No') -ne 'Yes'){return};$r=Undo-TGFDriverUpdateExclusion;$ui.Status.Text=$r.Message;$state.Drivers=$false;$ui.DriversApply.IsEnabled=$false}.GetNewClosure())
 $ui.Preset.Add_SelectionChanged({$state.Preview=$null;$ui.Apply.IsEnabled=$false;$ui.Details.Text=(& $tr 'Profil erneut prüfen.')}.GetNewClosure())
 $ui.Read.Add_Click({
  try{try{$saved=Get-TGFActiveHoursTarget;$ui.HourStart.Text=[string]$saved.Start;$ui.HourEnd.Text=[string]$saved.End;$ui.HourDetail.Text="Gesetztes Ziel aus Sicherung: $($saved.Start) bis $($saved.End) Uhr."}catch{$ui.HourDetail.Text='Keine lesbare TGF-Nutzungszeit-Sicherung.'};$ui.Items.ItemsSource=@(Get-TGFUpdatePolicyOverview);$d=Get-TGFUpdateDeviceStatus;$ui.Status.Text=if($d.Known){"Windows Build $($d.Build) · $($d.Edition) · Domäne $($d.Domain) · Cloud $($d.Cloud) · MDM-Hinweis $($d.Mdm)"}else{'Geräteverwaltung nicht eindeutig lesbar. Änderungen bleiben gesperrt.'}}
  catch{$ui.Status.Text="Abfrage fehlgeschlagen: $($_.Exception.Message)"}
 }.GetNewClosure())
 $ui.Settings.Add_Click({try{Start-Process 'ms-settings:windowsupdate' -ErrorAction Stop}catch{$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $ui.Hours.Add_Click({try{Start-Process 'ms-settings:windowsupdate-activehours' -ErrorAction Stop}catch{$ui.Status.Text='Nutzungszeit in den Windows-Update-Einstellungen öffnen.'}}.GetNewClosure())
 $ui.Standard.Add_Click({$state.Preview=$null;$ui.Apply.IsEnabled=$false;$ui.Details.Text='Standard / Büro behält vorhandene Richtlinien und Updatequellen bei. Nutzungszeit in Windows individuell wählen. Es wird nichts geändert.'}.GetNewClosure())
 $ui.Preview.Add_Click({
  $state.Preview=$null;$ui.Apply.IsEnabled=$false
  if(-not $ui.Preset.SelectedItem){$ui.Status.Text=(& $tr 'Profil auswählen.');return}
  $p=Get-TGFUpdatePresetPreview -Id $ui.Preset.SelectedItem.Id
  $ui.Details.Text=$p.Message
  if($p.Success){$state.Preview=$p;$ui.Apply.IsEnabled=$true;$ui.Details.Text+=" Ziel $($p.Days) Tage. Die beiden ursprünglichen Werte werden gesichert."}
 }.GetNewClosure())
 $ui.Apply.Add_Click({
  $p=$state.Preview;if(-not $p -or $ui.Preset.SelectedItem.Id -ne $p.Id){return}
  if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Feature updates may be offered up to $($p.Days) days later. Quality and security update policies are unchanged. Back up the original values and apply?"}else{"$($p.Label). Funktionsupdates werden bis zu $($p.Days) Tage später angeboten. Richtlinien für Qualitäts- und Sicherheitsupdates werden dabei nicht verändert. Ursprungswerte sichern und ändern?"}),(& $tr 'Richtlinie anwenden'),'YesNo','Warning','No') -ne 'Yes'){return}
  $r=Invoke-TGFUpdatePreset -Id $p.Id;$ui.Status.Text=$r.Message;$state.Preview=$null;$ui.Apply.IsEnabled=$false
 }.GetNewClosure())
 $ui.Undo.Add_Click({
  if(-not $ui.Preset.SelectedItem){$ui.Status.Text=(& $tr 'Profil auswählen.');return}
  $id=$ui.Preset.SelectedItem.Id
  if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Restore this policy’s backup? Externally changed values are preserved."}else{"Eigene Sicherung für $($ui.Preset.SelectedItem.Label) zurücknehmen? Extern geänderte Werte bleiben erhalten."}),(& $tr 'Rücknahme'),'YesNo','Question','No') -ne 'Yes'){return}
  $r=Undo-TGFUpdatePreset -Id $id;$ui.Status.Text=$r.Message;$state.Preview=$null;$ui.Apply.IsEnabled=$false
 }.GetNewClosure())
 if($SelfTest){try{if($ui.Preset.Items.Count -ne 3 -or $ui.Apply.IsEnabled){throw 'Initialzustand fehlerhaft'};return @{Success=$true}}finally{$w.Close()}}
 $ui.Preset.SelectedIndex=0
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}