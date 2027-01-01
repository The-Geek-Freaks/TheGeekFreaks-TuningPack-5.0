#Requires -Version 5.1
function ConvertTo-TGFTweakViewText {param([string]$Text) if('TgfLanguage' -as [type]){return [TgfLanguage]::Text($Text)};return $Text}
function Format-TGFTweakDetails {
 param($Facts,$First,$Second)
 $risk=switch([string]$Facts.Risiko){'Safe'{'Niedrig'} 'Fast'{'Erhöht'} 'Experimental'{'Experimentell'} default{'Individuell prüfen'}}
 $lines=@(
    "$($Facts.Name)   ·   $($Facts.Id)"
    $Facts.Beschreibung
    ''
    'PRÜFERGEBNISSE'
    "A · $(Get-TGFProofDescription $Facts.Id $First)"
 )
 if($Second){$lines+="B · $(Get-TGFProofDescription $Facts.Id $Second)"}
 $lines+=@('','EINORDNUNG',"$(ConvertTo-TGFTweakViewText $Facts.Prüfung)   ·   $(ConvertTo-TGFTweakViewText 'Risiko') $(ConvertTo-TGFTweakViewText $risk)",$Facts.Hinweis)
 if($Facts.Gesperrt){$lines+='Für Änderungen gesperrt.'}
 elseif($Facts.Anwendung -and $Facts.Anwendung -ne 'Keine statischen Zielwerte'){$lines+=@('','ZIELE',$Facts.Anwendung)}
 if($Facts.Sicherung){$lines+=@('','SICHERUNG',$Facts.Sicherung)}
 $requirements=@($Facts.Build)
 if($Facts.Revision){$requirements+="Revision $($Facts.Revision)"}
 if($Facts.Edition){$requirements+=$Facts.Edition}
 $lines+=@('','VORAUSSETZUNGEN',($requirements -join '   ·   '))
 if($Facts.Konflikte){$lines+=@('','KONFLIKTE AM GLEICHEN ZIEL',($Facts.Konflikte -join ', '))}
 if($Facts.Aliases){$lines+=@('','WEITERE KENNUNGEN',($Facts.Aliases -join ', '))}
 if($Facts.Quelle){$lines+=@('','QUELLE',$Facts.Quelle)}
 (@($lines|ForEach-Object {ConvertTo-TGFTweakViewText ([string]$_)}) -join [Environment]::NewLine)
}
function Show-TGFTweakFacts {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $src=Split-Path -Parent $PSScriptRoot;$core=Join-Path $src 'core\TweakFacts.ps1';$engine=Join-Path $src 'core\TweakEngine.ps1'
 $xml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Tweak-Steckbrief" Width="1000" Height="700" MinWidth="780" MinHeight="500" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner"><Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#573991"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#836FB0"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
 <Style TargetType="ComboBox"><Setter Property="Padding" Value="9,7"/><Setter Property="Background" Value="#E3DDF3"/><Setter Property="Foreground" Value="#211A32"/></Style>
 <Style TargetType="ListBoxItem"><Setter Property="Padding" Value="8,7"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Margin" Value="0,1"/><Setter Property="Template"><Setter.Value>
 <ControlTemplate TargetType="ListBoxItem"><Border x:Name="Row" Background="#201F29" Padding="{TemplateBinding Padding}" CornerRadius="5"><ContentPresenter/></Border>
 <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Row" Property="Background" Value="#373046"/></Trigger><Trigger Property="IsSelected" Value="True"><Setter TargetName="Row" Property="Background" Value="#543886"/></Trigger></ControlTemplate.Triggers></ControlTemplate>
 </Setter.Value></Setter></Style>
 </Window.Resources>
 <Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.2    /    OPTIMIERUNG" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Tweak-Steckbrief" FontSize="26" FontWeight="Bold"/><TextBlock Text="Windows-Versionen vergleichen und Rücknahmen prüfen. Die Ansicht ändert keine Einstellungen." Foreground="#C5C4D8" Margin="0,6,0,12" TextWrapping="Wrap"/></StackPanel><DockPanel Grid.Row="1"><Button x:Name="Load" DockPanel.Dock="Right" Content="Katalog lesen" Padding="12,8" Margin="8,0,0,8"/><ComboBox x:Name="ProofFilter" DockPanel.Dock="Right" Width="165" Margin="8,0,0,8" SelectedIndex="0"><ComboBoxItem Content="Alle" Tag="all"/><ComboBoxItem Content="Unterschiede A/B" Tag="delta"/><ComboBoxItem Content="Zurückgesetzt" Tag="restored"/><ComboBoxItem Content="Fehlgeschlagen" Tag="failed"/><ComboBoxItem Content="Übersprungen" Tag="skipped"/><ComboBoxItem Content="Ohne Nachweis" Tag="missing"/></ComboBox><TextBox x:Name="Search" Background="#25232F" Foreground="#FFFFFF" BorderBrush="#584E73" CaretBrush="#FFFFFF" Padding="8" Margin="0,0,0,8" ToolTip="Name oder Kennung"/></DockPanel><Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions><ListBox x:Name="List" Background="#201F29" Foreground="White" BorderBrush="#373746" Padding="4" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
 <ListBox.ItemTemplate><DataTemplate><StackPanel>
 <TextBlock Text="{Binding Name}" FontSize="14" TextWrapping="Wrap" FontWeight="SemiBold"/>
 <TextBlock Text="{Binding Id}" FontSize="11" Foreground="#B9A4FF" Margin="0,3,0,0" TextWrapping="Wrap"/>
 </StackPanel></DataTemplate></ListBox.ItemTemplate></ListBox><Grid Grid.Column="1" Margin="12,0,0,0"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions><UniformGrid Columns="2" Margin="0,0,0,10"><Border Background="#201F29" BorderBrush="#B9A4FF" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,5,0"><StackPanel><TextBlock Text="PRÜFSYSTEM A" Foreground="#B9A4FF" FontWeight="Bold" FontSize="11"/><TextBlock x:Name="CardA" Text="Kein System gewählt" TextWrapping="Wrap" Margin="0,5,0,0"/></StackPanel></Border><Border Background="#201F29" BorderBrush="#52E2A3" BorderThickness="1" CornerRadius="8" Padding="12" Margin="5,0,0,0"><StackPanel><TextBlock Text="PRÜFSYSTEM B" Foreground="#52E2A3" FontWeight="Bold" FontSize="11"/><TextBlock x:Name="CardB" Text="Kein System gewählt" TextWrapping="Wrap" Margin="0,5,0,0"/></StackPanel></Border></UniformGrid><TextBox x:Name="Details" Grid.Row="1" FontSize="14" TextBlock.LineHeight="21" BorderBrush="#30384A" Background="#201F29" Foreground="White" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Padding="16"/></Grid></Grid><StackPanel Grid.Row="3" Margin="0,12,0,0"><DockPanel>
<Button DockPanel.Dock="Right" x:Name="ReviewLegacy" Visibility="Collapsed" Content="Einzelaktion prüfen" Padding="12,8" Margin="8,0,0,0"/>
<Button DockPanel.Dock="Right" x:Name="Evidence" Content="VM-Nachweis öffnen" Padding="12,8" IsEnabled="False"/>
<UniformGrid Columns="2">
<DockPanel Margin="0,0,10,0"><TextBlock Text="A" Foreground="#C5C4D8" Margin="0,0,8,0" VerticalAlignment="Center"/><ComboBox x:Name="SystemA" DisplayMemberPath="Label" VerticalContentAlignment="Center" ToolTip="Prüfsystem A"/></DockPanel>
<DockPanel Margin="0,0,10,0"><TextBlock Text="B" Foreground="#C5C4D8" Margin="0,0,8,0" VerticalAlignment="Center"/><ComboBox x:Name="SystemB" DisplayMemberPath="Label" VerticalContentAlignment="Center" ToolTip="Vergleichssystem B"/></DockPanel>
</UniformGrid></DockPanel>
<TextBlock x:Name="Status" Text="Katalog auf Knopfdruck lesen." Margin="0,8,0,0" TextWrapping="Wrap" Foreground="#C5C4D8"/></StackPanel></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in 'Load','Search','ProofFilter','SystemA','SystemB','CardA','CardB','List','Details','Evidence','ReviewLegacy','Status'){$ui[$n]=$w.FindName($n)}
 if($SelfTest){try{return @{Success=($null -ne $ui.List -and -not $ui.Evidence.IsEnabled)}}finally{$w.Close()}}
 $state=@{Catalog=@();Evidence=$null;Systems=@();Index=$null;Worker=$null;Handle=$null}
 $formatter=(Get-Command Format-TGFTweakDetails -CommandType Function).ScriptBlock
 $filter={
  . $core
  $q=$ui.Search.Text.Trim();$kind=[string]$ui.ProofFilter.SelectedItem.Tag
  $previous=$ui.List.SelectedItem.Id;$selected=0;$second=$ui.SystemB.SelectedItem.Data
  $rows=[Collections.Generic.List[object]]::new()
  foreach($t in $state.Catalog){
   if($q -and "$($t.Id) $($t.NameDE) $($t.Name) $($t.Category)".IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
   if($kind -eq 'delta'){
    if(!$state.Evidence -or !$second -or !(Compare-TGFVMEvidence $t.Id $state.Evidence $second).Different){continue}
   }elseif($kind -ne 'all' -and (Get-TGFEvidenceFilter $t.Id $state.Evidence) -ne $kind){continue}
   if($t.Id -eq $previous){$selected=$rows.Count}
   $displayName=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English -and $t.Name){$t.Name}else{$t.NameDE}
   $rows.Add([pscustomobject]@{Id=$t.Id;Name=$displayName})
  }
  $ui.List.ItemsSource=$rows.ToArray()
  if($rows.Count){$ui.List.SelectedIndex=$selected}else{$ui.Details.Text=''}
  if($state.Catalog.Count){$ui.Status.Text=(ConvertTo-TGFTweakViewText '{0} von {1} · Filter für A oder Unterschiede zu B. Herkunft ungeprüft. Keine Leistungsmessung.') -f $rows.Count,$state.Catalog.Count}
 }.GetNewClosure()
 $ui.ProofFilter.Add_SelectionChanged({& $filter}.GetNewClosure())
 $ui.Search.Add_TextChanged({& $filter}.GetNewClosure())
 $ui.List.Add_SelectionChanged({$ui.ReviewLegacy.Visibility='Collapsed';$id=$ui.List.SelectedItem.Id;if(-not $id){$ui.Details.Text='';return};try{. (Join-Path $src 'core\RegistryChanges.ps1');. (Join-Path $src 'core\ServiceChanges.ps1');. (Join-Path $src 'core\TaskTargets.ps1');. (Join-Path $src 'core\PowerTargets.ps1');. $core;$f=Get-TGFTweakFacts -Catalog $state.Catalog -Id $id -Evidence $state.Evidence -TargetIndex $state.Index
  if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){
   $source=$state.Catalog|Where-Object Id -eq $id|Select-Object -First 1
   if($source.Name){$f.Name=$source.Name}
   if($source.Description){$f.Beschreibung=$source.Description}
  }
  $text=& $formatter $f $state.Evidence $ui.SystemB.SelectedItem.Data
  $ui.Details.Text=if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}
 if($f.Gesperrt){$ui.ReviewLegacy.Visibility='Visible'}
 $ui.CardA.Text=Get-TGFProofDescription $id $state.Evidence
 $ui.CardB.Text=if($ui.SystemB.SelectedItem){Get-TGFProofDescription $id $ui.SystemB.SelectedItem.Data}else{'Kein System gewählt'}
 foreach($pair in @(@($ui.CardA,$state.Evidence),@($ui.CardB,$ui.SystemB.SelectedItem.Data))){$status=Get-TGFEvidenceFilter $id $pair[1];$pair[0].Foreground=switch($status){'restored'{[Windows.Media.BrushConverter]::new().ConvertFromString('#52E2A3')} 'failed'{[Windows.Media.BrushConverter]::new().ConvertFromString('#FF9E9E')} 'skipped'{[Windows.Media.BrushConverter]::new().ConvertFromString('#F3C980')} default{[Windows.Media.BrushConverter]::new().ConvertFromString('#C5C4D8')}}}
 $ui.Details.ScrollToHome()}catch{$ui.Details.Text=$_.Exception.Message}}.GetNewClosure())
 $ui.SystemA.Add_SelectionChanged({$state.Evidence=$ui.SystemA.SelectedItem.Data;& $filter}.GetNewClosure())
 $ui.SystemB.Add_SelectionChanged({& $filter}.GetNewClosure())
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[timespan]::FromMilliseconds(150)
 $ui.Load.Add_Click({if($state.Worker){return};$ui.Load.IsEnabled=$false;$ui.Status.Text='Katalog wird gelesen …';$state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($engine,$core,$file) $ErrorActionPreference="Stop";. $engine -ReadOnly;. $core;$catalog=@(Get-TGFTweakCatalog);$index=New-TGFTweakTargetIndex $catalog;$evidence=$null;$problem=$null;$systems=@();$files=@(Get-ChildItem -LiteralPath (Split-Path -Parent $file) -Filter "vm-evidence*.json" -File -ErrorAction SilentlyContinue|Where-Object {$_.Name -match "^vm-evidence(?:-[A-Za-z0-9_-]+)?\.json$"}|Sort-Object @{Expression={if($_.Name -eq "vm-evidence.json"){1}else{0}}},Name);foreach($f in $files){try{if($f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Ungültige Nachweisdatei"};$proof=Import-TGFTweakEvidence -Json ([IO.File]::ReadAllText($f.FullName)) -KnownIds @($catalog|ForEach-Object Id);if($f.Name -eq "vm-evidence.json" -and @($systems|Where-Object {$_.Data.Build -eq $proof.Build -and $_.Data.Edition -eq $proof.Edition}).Count){continue};$systems+=[pscustomobject]@{Label=$proof.Label;Data=$proof}}catch{$problem="Mindestens eine Nachweisdatei ungültig."}};@{Catalog=$catalog;Index=$index;Systems=$systems;Problem=$problem}').AddArgument($engine).AddArgument($core).AddArgument((Join-Path $src 'config\vm-evidence.json'));$state.Handle=$state.Worker.BeginInvoke();$timer.Start()}.GetNewClosure())
 $timer.Add_Tick({if(-not $state.Worker -or -not $state.Handle.IsCompleted){return};$timer.Stop();try{$loaded=@($state.Worker.EndInvoke($state.Handle))[-1];if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]};$state.Catalog=@($loaded.Catalog);$state.Index=$loaded.Index;$state.Systems=@($loaded.Systems);$state.Evidence=$null;$ui.SystemA.ItemsSource=$state.Systems;$ui.SystemB.ItemsSource=$state.Systems;if($state.Systems.Count){$ui.SystemA.SelectedIndex=0};if($state.Systems.Count -gt 1){$ui.SystemB.SelectedIndex=1};. (Join-Path $src 'core\RegistryChanges.ps1');. (Join-Path $src 'core\ServiceChanges.ps1');. $core;& $filter;$ui.Evidence.IsEnabled=$true;$ui.Status.Text=if($loaded.Problem){"VM-Nachweis ungültig: $($loaded.Problem)"}elseif($state.Systems.Count){"$($state.Catalog.Count) Einträge, mitgelieferter VM-Nachweis geladen. Herkunft nicht authentifiziert."}else{"$($state.Catalog.Count) Einträge. Kein Nachweis enthalten."}}catch{$ui.Status.Text=$_.Exception.Message}finally{$state.Worker.Dispose();$state.Worker=$null;$ui.Load.IsEnabled=$true}}.GetNewClosure())
 $ui.ReviewLegacy.Add_Click({
  $id=$ui.List.SelectedItem.Id
  if($id -cnotmatch '\ATGF-[A-Z0-9-]{1,100}\z' -or $ui.ReviewLegacy.Visibility -ne 'Visible'){return}
  try{Start-Process -FilePath (Join-Path (Split-Path -Parent $src) 'TGF5.exe') -ArgumentList @('-ReviewTweak',$id) -WindowStyle Hidden -ErrorAction Stop}
  catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.Evidence.Add_Click({$d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='VM-Nachweis (*.json)|*.json';if($d.ShowDialog($w)){try{$file=Get-Item -LiteralPath $d.FileName;if($file.Length -gt 1MB){throw 'Datei zu groß.'};. $core;$proof=Import-TGFTweakEvidence -Json ([IO.File]::ReadAllText($file.FullName)) -KnownIds @($state.Catalog|ForEach-Object Id);$state.Systems+= [pscustomobject]@{Label="$($proof.Label) · extern";Data=$proof};$ui.SystemA.ItemsSource=$null;$ui.SystemB.ItemsSource=$null;$ui.SystemA.ItemsSource=$state.Systems;$ui.SystemB.ItemsSource=$state.Systems;$ui.SystemA.SelectedIndex=$state.Systems.Count-1;if($state.Systems.Count -gt 1){$ui.SystemB.SelectedIndex=0};$ui.Status.Text='Externer Nachweis geladen. Herkunft nicht authentifiziert.';& $filter}catch{$ui.Status.Text=$_.Exception.Message}}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose()}}.GetNewClosure());$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
