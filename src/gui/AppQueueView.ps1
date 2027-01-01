#Requires -Version 5.1
function Show-TGFAppQueue {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $engine=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\AppQueue.ps1'
 . $engine
 $xaml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Apps und Warteschlange" Width="1000" Height="740" MinWidth="780" MinHeight="560" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366B"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="10,7"/><Setter Property="Margin" Value="0,0,8,7"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/></Style></Window.Resources>
<Grid Margin="22"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Apps &amp; Warteschlange" FontSize="24" FontWeight="Bold"/><TextBlock Text="Lokale App-Auswahl. „Bestand lesen“ fragt WinGet ab und kann Paketquellen kontaktieren. Store-Apps benötigen den WinGet-Standardbereich." Foreground="#C5C4D8" Margin="0,4,0,12"/></StackPanel>
<DockPanel Grid.Row="1"><Button x:Name="Updates" DockPanel.Dock="Right" Content="Updates prüfen" Margin="8,0,0,10"/><Button x:Name="Inventory" DockPanel.Dock="Right" Content="Bestand lesen" ToolTip="Liest erkannte Pakete über WinGet. Dabei können Paketquellen kontaktiert werden." Margin="8,0,0,10"/><ComboBox x:Name="InventoryFilter" DockPanel.Dock="Right" Width="155" SelectedIndex="0" Margin="8,0,0,10" AutomationProperties.Name="Inventarfilter"><ComboBoxItem Content="Alle"/><ComboBoxItem Content="Installiert"/><ComboBoxItem Content="Update verfügbar"/><ComboBoxItem Content="Nicht erkannt"/><ComboBoxItem Content="Unbekannt"/></ComboBox><Button x:Name="ClearSelection" DockPanel.Dock="Right" Content="Auswahl leeren" Margin="8,0,0,10"/><Button x:Name="Only" DockPanel.Dock="Right" Content="Nur Auswahl" Margin="8,0,0,10"/><TextBox x:Name="Search"  Padding="8" Margin="0,0,0,10" AutomationProperties.Name="Apps durchsuchen" ToolTip="Name, Gruppe oder Paket-ID eingeben"/></DockPanel>
<ListBox Grid.Row="2" x:Name="Apps" Background="#201F29" Foreground="White" SelectionMode="Extended" DisplayMemberPath="Label" AutomationProperties.Name="Apps auswählen"/>
<WrapPanel Grid.Row="3" Margin="0,12,0,0"><TextBlock Text="Aktion" Margin="0,8,8,0"/><ComboBox x:Name="Action" Width="130" SelectedIndex="0" Margin="0,0,12,6"><ComboBoxItem Content="Installieren"/><ComboBoxItem Content="Aktualisieren"/><ComboBoxItem Content="Deinstallieren"/></ComboBox><TextBlock Text="Bereich" Margin="0,8,8,0"/><ComboBox x:Name="Scope" Width="155" SelectedIndex="0" Margin="0,0,12,6"><ComboBoxItem Content="WinGet-Standard"/><ComboBoxItem Content="Benutzer"/><ComboBoxItem Content="Computer"/></ComboBox><Button x:Name="Run" Content="Auswahl ausführen"/><Button x:Name="Stop" Content="Nach Paket stoppen" IsEnabled="False"/></WrapPanel>
<WrapPanel Grid.Row="4"><Button x:Name="Presets" Content="App-Profile"/><Button x:Name="SelectUpdates" Content="Sichtbare Updates auswählen"/><Button x:Name="Import" Content="Liste öffnen"/><Button x:Name="Export" Content="Auswahl speichern"/></WrapPanel>
<StackPanel Grid.Row="5"><TextBlock x:Name="Status" Text="Bereit. Mehrfachauswahl mit Strg oder Umschalt." Foreground="#B9A4FF" TextWrapping="Wrap" Margin="0,3,0,4"/><TextBox x:Name="Results" Height="90" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#201F29" Foreground="White"/></StackPanel>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Search','Apps','Only','ClearSelection','Inventory','Updates','SelectUpdates','Presets','InventoryFilter','Action','Scope','Run','Stop','Import','Export','Status','Results'){$ui[$n]=$w.FindName($n)}
 $catalog=Get-TGFQueueCatalog
 $queueOrder=${function:Get-TGFQueueOrder}
 $state=@{Worker=$null;Handle=$null;Sync=$null;Selection=@{};Only=$false;Refreshing=$false;Inventory=$null;Mode=$null}
 $state.Locations=@{}
 $state.Versions=@{}
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[timespan]::FromMilliseconds(150)
 $vendorEngine=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\VendorPackage.ps1'
 $vendorButton=[Windows.Controls.Button]::new();$vendorButton.Content='Alternative Quelle prüfen';$vendorButton.ToolTip='Für unterstützte Pakete Quelle und Version vor einem separaten Download prüfen.';$null=$ui.Run.Parent.Children.Add($vendorButton)
 $vendorEnglish=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
 if($vendorEnglish){$vendorButton.Content='Review alternative source';$vendorButton.ToolTip='Review the source and version before a separate download for supported packages.'}
 $vendorButton.Add_Click({
  if($state.Worker){return}
  $ids=@($state.Selection.Keys)
  if($ids.Count -ne 1 -or $ui.Action.SelectedIndex -ne 0){$ui.Status.Text=if($vendorEnglish){'Select exactly one app and Install.'}else{'Bitte genau eine App und Installieren auswählen.'};return}
  try{
   . $vendorEngine
   $package=Get-TGFVendorPackage -Id $ids[0]
   if(-not $package){throw $(if($vendorEnglish){'No verified vendor download is available for this package.'}else{'Für dieses Paket ist kein geprüfter Herstellerdownload verfügbar.'})}
   $message=if($package.Mirror){
    if($vendorEnglish){"Download HxD 2.5 from the FileEagle mirror? The installer is unsigned. The ZIP must match the SHA-256 in the Microsoft WinGet manifest. TGF also checks the extracted file. WinGet settings do not apply.`n`n$($package.Url)`nSHA-256: $($package.SHA256)"}
    else{"HxD 2.5 vom Spiegelserver FileEagle herunterladen? Das Setup ist unsigniert. Das ZIP muss der SHA-256-Prüfsumme im WinGet-Manifest von Microsoft entsprechen. TGF prüft zusätzlich die entpackte Datei. Die WinGet-Einstellungen gelten hier nicht.`n`n$($package.Url)`nSHA-256: $($package.SHA256)"}
   }elseif($vendorEnglish){"Download from the vendor?`n`n$($package.Name) · $($package.Version)`n$($package.Url)`nSHA-256: $($package.SHA256)`n`nThe vendor version may differ from WinGet. WinGet verification is not changed. WinGet scope, version and location choices do not apply. The verified download will be shown before any further action."}else{"Vom Hersteller herunterladen?`n`n$($package.Name) · $($package.Version)`n$($package.Url)`nSHA-256: $($package.SHA256)`n`nDie Herstellerversion kann von WinGet abweichen. Die WinGet-Prüfung bleibt unverändert. WinGet-Bereich, Version und Installationsort gelten hier nicht. Der geprüfte Download wird vor jeder weiteren Aktion angezeigt."}
   if([Windows.MessageBox]::Show($message,$(if($vendorEnglish){'Review alternative source'}else{'Alternative Quelle prüfen'}),'YesNo','Question','No') -ne 'Yes'){return}
   $state.Mode='Vendor';$state.VendorId=$ids[0];$vendorButton.IsEnabled=$false;$ui.Run.IsEnabled=$false
   $ui.Status.Text=if($vendorEnglish){'Downloading and verifying…'}else{'Download und Prüfung laufen …'}
   $state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($engine,$id) $ErrorActionPreference="Stop"; . $engine; Save-TGFVendorPackage -Id $id').AddArgument($vendorEngine).AddArgument($ids[0]);$state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{$ui.Status.Text=if($vendorEnglish){"Vendor download failed: $($_.Exception.Message)"}else{"Herstellerdownload fehlgeschlagen: $($_.Exception.Message)"};if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$state.Mode=$null;$vendorButton.IsEnabled=$true;$ui.Run.IsEnabled=$true}
 }.GetNewClosure())
 $locationButton=[Windows.Controls.Button]::new();$locationButton.Content='Installationsort für eine App';$locationButton.ToolTip='Wähle genau eine App und einen vorhandenen Ordner. Gilt nur für den nächsten Lauf.'
 $null=$ui.Run.Parent.Children.Add($locationButton)
 $versionButton=[Windows.Controls.Button]::new();$versionButton.Content='Versionen prüfen';$versionButton.ToolTip='Versionen eines einzelnen Community-Pakets laden und bewusst auswählen.';$null=$ui.Run.Parent.Children.Add($versionButton)
 $versionButton.Add_Click({
  if($state.Worker){return};$ids=@($state.Selection.Keys)
  if($ids.Count -ne 1 -or $catalog[$ids[0]].Source -ne 'winget' -or $ui.Action.SelectedIndex -ne 0){$ui.Status.Text='Bitte genau eine Community-App zur Installation auswählen.';return}
  $state.Mode='Versions';$state.VersionId=$ids[0];$ui.Status.Text='WinGet-Versionsliste wird geladen …';$versionButton.IsEnabled=$false;$ui.Run.IsEnabled=$false
  try{$state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($engine,$id) $ErrorActionPreference="Stop"; . $engine; Get-TGFWinGetVersions -Id $id -Catalog (Get-TGFQueueCatalog)').AddArgument($engine).AddArgument($ids[0]);$state.Handle=$state.Worker.BeginInvoke();$timer.Start()}
  catch{$ui.Status.Text=$_.Exception.Message;if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$state.Mode=$null;$versionButton.IsEnabled=$true;$ui.Run.IsEnabled=$true}
 }.GetNewClosure())
 $locationButton.Add_Click({
  $ids=@($state.Selection.Keys)
  if($ids.Count -ne 1){$ui.Status.Text='Bitte genau eine App auswählen.';return}
  if($ui.Action.SelectedIndex -eq 2 -or $catalog[$ids[0]].Source -ne 'winget'){$ui.Status.Text='Installationsort ist nur für Community-Installationen verfügbar.';return}
  Add-Type -AssemblyName System.Windows.Forms
  $dialog=[Windows.Forms.FolderBrowserDialog]::new()
  try {if($dialog.ShowDialog() -eq 'OK'){$null=Get-TGFQueueArguments -Id $ids[0] -Action install -Scope default -Catalog $catalog -Location $dialog.SelectedPath;$state.Locations=@{};$state.Locations[$ids[0]]=$dialog.SelectedPath;$ui.Status.Text="Installationsort für $($catalog[$ids[0]].Name): $($dialog.SelectedPath)"}}
  catch{$ui.Status.Text=$_.Exception.Message}finally{$dialog.Dispose()}
 }.GetNewClosure())
 $refresh={
  $q=$ui.Search.Text.Trim();$state.Refreshing=$true
  try{$ui.Apps.Items.Clear()
   foreach($item in @($catalog.Values|Sort-Object Name)){
    if($state.Only -and -not $state.Selection.ContainsKey($item.Id)){continue}
    $inv=if($state.Inventory){$state.Inventory[$item.Id]}else{$null}
    $filter=[string]$ui.InventoryFilter.SelectedItem.Content
    if($filter -ne 'Alle'){
     if(-not $inv){continue}
     if($filter -eq 'Installiert' -and -not $inv.Installed){continue}
     if($filter -eq 'Unbekannt' -and $inv.Status -notin @('Unbekannt','Update unbekannt','Version unbekannt')){continue}
     if($filter -notin @('Installiert','Unbekannt') -and $inv.Status -ne $filter){continue}
    }
    $category=if($vendorEnglish){[TgfLanguage]::Text([string]$item.Group)}else{$item.Group}
    if($q -and ("$($item.Name) $($item.Id) $($item.Group) $category").IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
    $row=[pscustomobject]@{Id=$item.Id;Status=if($inv){$inv.Status}else{'Unbekannt'};Label=("$($item.Name) · $($item.Id) · $($item.Group) · $($item.Source)" + $(if($inv){" · $($inv.Status) · $($inv.Version)"}else{" · Status unbekannt"}))}
    if($vendorEnglish){
     $label=if($inv){[TgfLanguage]::Text([string]$inv.Status)+' · '+[TgfLanguage]::Text([string]$inv.Version)}else{'Status unknown'}
     $row.Label="$($item.Name) · $($item.Id) · $category · $($item.Source) · $label"
    }
    [void]$ui.Apps.Items.Add($row)
    if($state.Selection.ContainsKey($item.Id)){$ui.Apps.SelectedItems.Add($row)}
   }
  }finally{$state.Refreshing=$false}
  $ui.Status.Text=if($vendorEnglish){"$($state.Selection.Count) selected · $($ui.Apps.Items.Count) shown"}else{"$($state.Selection.Count) ausgewählt · $($ui.Apps.Items.Count) angezeigt"}
 }.GetNewClosure()
 $ui.Apps.Add_SelectionChanged({param($sender,$eventArgs) if($state.Refreshing){return};foreach($v in $eventArgs.RemovedItems){$state.Selection.Remove($v.Id)};foreach($v in $eventArgs.AddedItems){$state.Selection[$v.Id]=$true};$ui.Status.Text="$($state.Selection.Count) ausgewählt"}.GetNewClosure())
 $ui.Only.Add_Click({
  $state.Only=-not $state.Only
  $ui.Only.Content=if($state.Only){'Alle Apps'}else{'Nur Auswahl'}
  $ui.Search.Clear()
  & $refresh
 }.GetNewClosure())
 $ui.ClearSelection.Add_Click({$state.Selection=@{};$state.Only=$false;$ui.Only.Content='Nur Auswahl';& $refresh}.GetNewClosure())
 $ui.Search.Add_TextChanged({& $refresh}.GetNewClosure())
 $ui.InventoryFilter.Add_SelectionChanged({& $refresh}.GetNewClosure())
 $ui.Presets.Add_Click({
  if($state.Worker){return}
  try{. $engine;$presets=@(Get-TGFAppPresets -Catalog $catalog)}catch{$ui.Status.Text="App-Profile nicht verfügbar: $($_.Exception.Message)";return}
  $dialog=[Windows.Window]::new();$dialog.Title='App-Profil ansehen';if(!$SelfTest){$dialog.Owner=$w}
  $dialog.Width=710;$dialog.Height=620;$dialog.MinWidth=570;$dialog.MinHeight=460
  $dialog.MaxHeight=[Windows.SystemParameters]::WorkArea.Height;$dialog.WindowStartupLocation='CenterOwner'
  $dialog.Background='#191A22';$dialog.Foreground='White'
  $layout=[Windows.Controls.DockPanel]::new();$layout.Margin='18';$dialog.Content=$layout
  $top=[Windows.Controls.StackPanel]::new();[Windows.Controls.DockPanel]::SetDock($top,'Top');$null=$layout.Children.Add($top)
  $heading=[Windows.Controls.TextBlock]::new();$heading.Text='Profil auswählen und Inhalt prüfen';$heading.FontSize=20;$heading.FontWeight='SemiBold';$heading.Margin='0,0,0,8';$null=$top.Children.Add($heading)
  $choice=[Windows.Controls.ComboBox]::new();$choice.DisplayMemberPath='Name';$choice.ItemsSource=$presets;$choice.Padding='8,5';$choice.Margin='0,0,0,8';[Windows.Automation.AutomationProperties]::SetName($choice,'App-Profil');$null=$top.Children.Add($choice)
  $description=[Windows.Controls.TextBlock]::new();$description.TextWrapping='Wrap';$description.Margin='0,0,0,8';$null=$top.Children.Add($description)
  $skip=[Windows.Controls.CheckBox]::new();$skip.Content='Eindeutig installiert erkannte Apps überspringen';$skip.Foreground=[Windows.Media.Brushes]::White;$skip.IsChecked=$true;$skip.Margin='0,2,0,8';$null=$top.Children.Add($skip)
  $hint=[Windows.Controls.TextBlock]::new();$hint.Text='Es wird nur die Auswahl geändert. Ohne aktuelles Inventar ist der Status unbekannt, daher werden diese Apps nicht übersprungen.';$hint.TextWrapping='Wrap';$hint.Margin='0,0,0,10';$null=$top.Children.Add($hint)
  $bar=[Windows.Controls.WrapPanel]::new();$bar.Margin='0,12,0,0';[Windows.Controls.DockPanel]::SetDock($bar,'Bottom');$null=$layout.Children.Add($bar)
  $abort=[Windows.Controls.Button]::new();$abort.Content='Abbrechen';$abort.IsCancel=$true
  $add=[Windows.Controls.Button]::new();$add.Content='Zur Auswahl ergänzen'
  $replace=[Windows.Controls.Button]::new();$replace.Content='Auswahl ersetzen'
  $null=$bar.Children.Add($abort);$null=$bar.Children.Add($add);$null=$bar.Children.Add($replace)
  $list=[Windows.Controls.ListBox]::new();$list.Background='#252630';$list.Foreground='White';$list.Padding='5';$null=$layout.Children.Add($list)
  $popup=@{Rows=@();Mode=$null;Engine=$engine;Catalog=$catalog;Inventory=$state.Inventory}
  $show={
   $popup.Rows=@();$list.Items.Clear()
   if(-not $choice.SelectedItem){return}
   $description.Text=$choice.SelectedItem.Description
   try{
    . $popup.Engine
    $popup.Rows=@(Get-TGFAppPresetPreview -Preset $choice.SelectedItem -Catalog $popup.Catalog -Inventory $popup.Inventory -SkipInstalled:([bool]$skip.IsChecked))
    foreach($row in $popup.Rows){
     $decision=if($row.Included){'Auswählen'}else{'Überspringen'}
     $null=$list.Items.Add("$($row.Name) · $($row.Id) · $($row.Source) · $($row.Status) · $decision")
    }
   }catch {$description.Text="Vorschau nicht verfügbar: $($_.Exception.Message)"}
  }.GetNewClosure()
  $choice.Add_SelectionChanged({& $show}.GetNewClosure())
  $skip.Add_Checked({& $show}.GetNewClosure());$skip.Add_Unchecked({& $show}.GetNewClosure())
  $add.Add_Click({if($popup.Rows.Count){$popup.Mode='Add';$dialog.DialogResult=$true}}.GetNewClosure())
  $replace.Add_Click({if($popup.Rows.Count){$popup.Mode='Replace';$dialog.DialogResult=$true}}.GetNewClosure())
  $choice.SelectedIndex=0
  if($SelfTest){
   try{
    foreach($i in 0..($presets.Count-1)){
     $choice.SelectedIndex=$i
     if($list.Items.Count -ne $presets[$i].Packages.Count){throw "Leere App-Vorschau. $($description.Text)"}
    }
    $state.PresetsChecked=$true
   }finally{$dialog.Close()}
   return
  }
  if($dialog.ShowDialog() -ne $true){return}
  try{$next=@(Merge-TGFAppPresetSelection -Selection @($state.Selection.Keys) -Rows $popup.Rows -Mode $popup.Mode -Catalog $catalog)}catch{$ui.Status.Text=$_.Exception.Message;return}
  $selected=@($popup.Rows|Where-Object Included)
  $state.Selection=@{};foreach($id in $next){$state.Selection[$id]=$true};$state.Only=$true;$ui.Only.Content='Alle Apps';$ui.Search.Clear();$ui.InventoryFilter.SelectedIndex=0
  & $refresh
  $skipped=@($popup.Rows|Where-Object {-not $_.Included}).Count
  $template='App-Profil vorgemerkt · {0} übernommen · {1} als installiert erkannt übersprungen. Nichts installiert.'
  $ui.Status.Text=($(if($vendorEnglish){[TgfLanguage]::Text($template)}else{$template}) -f $selected.Count,$skipped)
 }.GetNewClosure())
 $startInventory={
  param([string]$kind)
  if($state.Worker){return}
  if($kind -eq 'Updates'){
   $warning='Das optionale Microsoft.WinGet.Client-Modul fragt Paketquellen ab. Dessen aktuelle Dokumentation weist darauf hin, dass Quellenvereinbarungen dabei als akzeptiert registriert werden können. Eine Internetverbindung kann genutzt werden. Fortfahren?'
   if($vendorEnglish){$warning='The optional Microsoft.WinGet.Client module queries online sources. Checking for updates may record acceptance of the source terms. Continue?'}
   if([Windows.MessageBox]::Show($w,$warning,$(if($vendorEnglish){'Check for updates'}else{'Updates prüfen'}),'YesNo','Warning','No') -ne 'Yes'){return}
  }
  $state.Mode=if($kind -eq 'Updates'){'InventoryUpdates'}else{'InventoryFast'}
  $state.Inventory=$null
  foreach($n in 'Inventory','Updates','SelectUpdates','Presets','InventoryFilter','Apps','Search','Only','ClearSelection','Import','Export','Action','Scope','Run'){$ui[$n].IsEnabled=$false}
  $ui.Status.Text=if($kind -eq 'Updates'){'Updateinformationen werden gelesen …'}else{'WinGet-Export wird gelesen. Quellen können abgefragt werden …'}
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($engine,$kind) $ErrorActionPreference="Stop"; . $engine; $catalog=Get-TGFQueueCatalog; if($kind -eq "Updates"){return @{Items=(Get-TGFAppInventory -Catalog $catalog);Note="Updateinformationen aus Microsoft.WinGet.Client."}} else {Get-TGFAppInventoryFast -Catalog $catalog}').AddArgument($engine).AddArgument($kind)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{
   $ui.Status.Text="Inventar nicht verfügbar: $($_.Exception.Message)"
   if($state.Worker){$state.Worker.Dispose();$state.Worker=$null}
   $state.Mode=$null
   foreach($n in 'Inventory','Updates','SelectUpdates','Presets','InventoryFilter','Apps','Search','Only','ClearSelection','Import','Export','Action','Scope','Run'){$ui[$n].IsEnabled=$true}
  }
 }.GetNewClosure()
 $ui.Inventory.Add_Click({& $startInventory 'Fast'}.GetNewClosure())
 $ui.Updates.Add_Click({& $startInventory 'Updates'}.GetNewClosure())
 $ui.SelectUpdates.Add_Click({
  if($state.Worker -or -not $state.Inventory){$ui.Status.Text='Zuerst Updates prüfen.';return}
  $matching=@($ui.Apps.Items|Where-Object {$_.Status -eq 'Update verfügbar'})
  if(-not $matching.Count){$ui.Status.Text='Keine sichtbaren Updates gemeldet.';return}
  $state.Selection=@{};foreach($item in $matching){$state.Selection[$item.Id]=$true}
  $ui.Action.SelectedIndex=1
  & $refresh
  $template='{0} sichtbare Updates ausgewählt. Die vorherige Auswahl wurde ersetzt.'
  $ui.Status.Text=($(if($vendorEnglish){[TgfLanguage]::Text($template)}else{$template}) -f $matching.Count)
 }.GetNewClosure())
 $timer.Add_Tick({
  if(-not $state.Worker){return}
  if($state.Mode -eq 'Vendor'){
   if(-not $state.Handle.IsCompleted){return};$timer.Stop()
   try{
    $result=@($state.Worker.EndInvoke($state.Handle))|Select-Object -Last 1
    if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
    if(-not $result -or $result.Id -ne $state.VendorId -or -not $result.File){throw 'Kein gültiges Download-Ergebnis.'}
    $ui.Results.AppendText("$($result.Id) · $($result.Version) · $($result.File)"+[Environment]::NewLine)
    $verb=if($result.Portable){if($vendorEnglish){'Open folder'}else{'Ordner öffnen'}}else{if($vendorEnglish){'Start visible setup'}else{'Sichtbares Setup starten'}}
    $message=if($vendorEnglish){"Verified download:`n$($result.File)`n`n$verb?"}else{"Geprüfter Download:`n$($result.File)`n`n$verb?"}
    if($result.Mirror){
     $warning=if($vendorEnglish){'This installer has no digital signature. Both SHA-256 checks passed.'}else{'Dieses Setup hat keine digitale Signatur. Beide SHA-256-Prüfungen waren erfolgreich.'}
     $message=$warning+[Environment]::NewLine+[Environment]::NewLine+$message
    }
    $ui.Status.Text=if($vendorEnglish){"Verified download: $($result.File)"}else{"Geprüfter Download: $($result.File)"}
    if([Windows.MessageBox]::Show($message,$verb,'YesNo','Question','No') -eq 'Yes'){
     . $vendorEngine
     Start-TGFVendorPackage -Id $result.Id -File $result.File -Confirmed
     $ui.Status.Text=if($vendorEnglish){'Setup or folder opened. Installation has not been verified.'}else{'Setup oder Ordner geöffnet. Die Installation wurde nicht überprüft.'}
    }
   }catch{$ui.Status.Text=if($vendorEnglish){"Vendor operation failed: $($_.Exception.Message)"}else{"Herstellervorgang fehlgeschlagen: $($_.Exception.Message)"}}
   finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$state.Mode=$null;$vendorButton.IsEnabled=$true;$ui.Run.IsEnabled=$true}
   return
  }
  if($state.Mode -eq 'Versions'){
   if(-not $state.Handle.IsCompleted){return};$timer.Stop()
   try {
    $versions=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]};if(-not $versions.Count){throw 'Keine Versionen gefunden.'}
    $dialog=[Windows.Window]::new();$dialog.Title='WinGet-Version auswählen';$dialog.Width=500;$dialog.Height=440;$dialog.Owner=$w;$dialog.Background='#191A22';$dialog.Foreground='White'
    $layout=[Windows.Controls.DockPanel]::new();$layout.Margin='18';$dialog.Content=$layout
    $notice=[Windows.Controls.TextBlock]::new();$notice.TextWrapping='Wrap';$notice.Text='Ältere Versionen können Sicherheitslücken enthalten. Nur eine bewusst geprüfte Version auswählen.';[Windows.Controls.DockPanel]::SetDock($notice,'Top');$null=$layout.Children.Add($notice)
    $button=[Windows.Controls.Button]::new();$button.Content='Ausgewählte Version übernehmen';$button.Margin='0,12,0,0';[Windows.Controls.DockPanel]::SetDock($button,'Bottom');$null=$layout.Children.Add($button)
    $list=[Windows.Controls.ListBox]::new();$list.Margin='0,12,0,0';foreach($version in $versions){$null=$list.Items.Add([string]$version)};$null=$layout.Children.Add($list)
    $button.Add_Click({if($list.SelectedItem){$dialog.DialogResult=$true}}.GetNewClosure())
    if($dialog.ShowDialog() -eq $true){$state.Versions=@{};$state.Versions[$state.VersionId]=[string]$list.SelectedItem;$ui.Status.Text="Version für $($state.VersionId): $($list.SelectedItem)"}else{$ui.Status.Text='Versionsauswahl abgebrochen.'}
   }catch{$ui.Status.Text="Versionsprüfung fehlgeschlagen: $($_.Exception.Message)"}
   finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$state.Mode=$null;$versionButton.IsEnabled=$true;$ui.Run.IsEnabled=$true}
   return
  }
  if($state.Mode -in @('InventoryFast','InventoryUpdates')){
   if(-not $state.Handle.IsCompleted){return}
   $timer.Stop()
   try {
    $out=@($state.Worker.EndInvoke($state.Handle))
    if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
    $inventory=$out|Where-Object {$_ -is [hashtable]}|Select-Object -Last 1
    if(-not $inventory -or -not $inventory.Items -or $inventory.Items -isnot [hashtable]){throw 'Kein strukturiertes Inventar erhalten.'}
    $state.Inventory=$inventory.Items;& $refresh
    $ui.Status.Text="$($inventory.Note) Nicht erkannte Pakete sind nicht sicher abwesend."
    if($inventory.Sources -and (-not $inventory.Sources.winget -or -not $inventory.Sources.msstore)){$ui.Status.Text+=' Mindestens eine Quelle war nicht verfügbar.'}
   }catch {$state.Inventory=$null;$ui.Status.Text="Inventar nicht verfügbar: $($_.Exception.Message)"}
   finally {$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$state.Mode=$null;foreach($n in 'Inventory','Updates','SelectUpdates','Presets','InventoryFilter','Apps','Search','Only','ClearSelection','Import','Export','Action','Scope','Run'){$ui[$n].IsEnabled=$true}}
   return
  }
  while($state.Sync.Results.Count){$row=$state.Sync.Results.Dequeue();$ui.Results.AppendText("$($row.Name) · $($row.Id) · $($row.Status)"+[Environment]::NewLine)}
  $ui.Status.Text="$($state.Sync.Current) / $($state.Sync.Total) · $($state.Sync.Name)"
  if($state.Sync.PackageStarted -and ([datetime]::UtcNow-$state.Sync.PackageStarted).TotalSeconds -ge 60){
   $ui.Status.Text+=$(if($vendorEnglish){' · Still waiting for WinGet. Check for installer prompts behind this window.'}else{' · Warte auf WinGet. Prüfe, ob hinter diesem Fenster ein Installer auf deine Eingabe wartet.'})
  }
  if(-not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{$null=$state.Worker.EndInvoke($state.Handle);while($state.Sync.Results.Count){$row=$state.Sync.Results.Dequeue();$ui.Results.AppendText("$($row.Name) · $($row.Id) · $($row.Status)"+[Environment]::NewLine)};if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]};$ui.Status.Text=$state.Sync.Message}
  catch{$ui.Status.Text="Fehler: $($_.Exception.Message)"}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$state.Inventory=$null;$state.Selection=@{};$state.Locations=@{};$state.Versions=@{};$locationButton.IsEnabled=$true;$versionButton.IsEnabled=$true;$vendorButton.IsEnabled=$true;$state.Only=$false;$ui.Only.Content='Nur Auswahl';$ui.InventoryFilter.SelectedIndex=0;$ui.Run.IsEnabled=$true;$ui.Stop.IsEnabled=$false;foreach($n in 'Apps','Search','Only','ClearSelection','Inventory','Updates','SelectUpdates','Presets','InventoryFilter','Import','Export','Action','Scope'){$ui[$n].IsEnabled=$true};$state.Mode=$null;$message=$ui.Status.Text;& $refresh;$ui.Status.Text=$message+$(if($vendorEnglish){' · Refresh the inventory.'}else{' · Inventar erneut prüfen.'})}
 }.GetNewClosure())
 $ui.Run.Add_Click({
  $ids=@($state.Selection.Keys|Sort-Object);if(-not $ids.Count){$ui.Status.Text='Bitte mindestens eine App auswählen.';return}
  $action=@('install','upgrade','uninstall')[$ui.Action.SelectedIndex]
  $ids=@(& $queueOrder -Ids $ids -Action $action)
  $scope=@('default','user','machine')[$ui.Scope.SelectedIndex]
  if($state.Versions.Count -and $ids.Count -ne 1){$ui.Status.Text='Bitte für eine gewählte Version nur eine App auswählen.';return}
  try {foreach($key in @($state.Locations.Keys)){if($key -notin $ids){$state.Locations.Remove($key)}};foreach($key in @($state.Versions.Keys)){if($key -notin $ids){$state.Versions.Remove($key)}};foreach($id in $ids){$null=Get-TGFQueueArguments -Id $id -Action $action -Scope $scope -Catalog $catalog -Location $state.Locations[$id] -Version $state.Versions[$id]}}
  catch {$ui.Status.Text=$_.Exception.Message;return}
  if($action -eq 'uninstall'){
   try{$null=Test-TGFAppQueueRemoval -Ids $ids -Inventory $state.Inventory -Catalog $catalog -Scope $scope}
   catch{$ui.Status.Text=$_.Exception.Message;return}
  }
  $verb=switch($action){'install'{'installieren'} 'upgrade'{'aktualisieren'} default{'deinstallieren'}}
  $nl=[Environment]::NewLine
  $confirm=[Windows.Window]::new()
  $confirm.Owner=$w;$confirm.Title='Paketauswahl prüfen';$confirm.Width=600;$confirm.Height=475
  $confirm.MaxHeight=[Windows.SystemParameters]::WorkArea.Height;$confirm.WindowStartupLocation='CenterOwner'
  $confirm.Background='#191A22';$confirm.Foreground='White'
  $layout=[Windows.Controls.DockPanel]::new();$layout.Margin='18';$confirm.Content=$layout
  $info=[Windows.Controls.TextBlock]::new();$info.TextWrapping='Wrap';$info.Margin='0,0,0,12'
  $info.Text="$($ids.Count) Pakete $verb · $($ui.Scope.Text)"+$nl+'Alle unten aufgeführten Pakete sind ausgewählt, auch wenn sie in der Suche ausgeblendet sind. WinGet kann Lizenz- und Installationsdialoge öffnen.'
  if(@($ids|Where-Object {$catalog[$_].Source -eq 'msstore'}).Count){$info.Text += $nl+$nl+'Microsoft Store kann eigene Quellenbedingungen anzeigen und die zweibuchstabige Region an Microsoft übertragen. Bitte die Bedingungen selbst lesen und entscheiden.'}
  foreach($id in $state.Locations.Keys){$info.Text += $nl+"Installationsort für $id`: $($state.Locations[$id])"}
  foreach($id in $state.Versions.Keys){$info.Text += $nl+"Ausdrücklich gewählte Version für $id`: $($state.Versions[$id]) · ältere Versionen können Sicherheitslücken enthalten."}
  if($action -eq 'uninstall'){$info.Text += $nl+$nl+'Deinstallation kann App-Daten dauerhaft löschen. Die Auswahl muss kontrolliert werden. Der Installer entscheidet über Umfang und Rücknahme.'}
  if($vendorEnglish){
   $verbEN=@('Install','Update','Uninstall')[$ui.Action.SelectedIndex]
   $scopeEN=@('Default','User','Machine')[$ui.Scope.SelectedIndex]
   $confirm.Title='Review package selection'
   $info.Text="$verbEN · $($ids.Count) selected · $scopeEN"+$nl+'This includes selected apps hidden by the search filter. WinGet may open licensing or installation prompts.'
   if(@($ids|Where-Object {$catalog[$_].Source -eq 'msstore'}).Count){$info.Text+=$nl+'Microsoft Store may request your agreement to source terms and send your two-letter region code to Microsoft. Review the terms before deciding.'}
   foreach($id in $state.Locations.Keys){$info.Text+=$nl+"Folder for $id · $($state.Locations[$id])"}
   foreach($id in $state.Versions.Keys){$info.Text+=$nl+"Selected version for $id · $($state.Versions[$id]). Older releases may have security vulnerabilities."}
   if($action -eq 'uninstall'){$info.Text+=$nl+'Uninstalling may permanently delete app data. Review your selection. Each installer determines what can be recovered.'}
  }
  if($action -eq 'install' -and 'Guru3D.Afterburner' -in $ids){
   if('Microsoft.VCRedist.2015+.x86' -in $ids){
    $info.Text+=$nl+$(if($vendorEnglish){'The selected Visual C++ x86 runtime will run before MSI Afterburner.'}else{'Die gewählte Visual-C++-Laufzeit für x86 wird vor MSI Afterburner installiert.'})
   }else{
    $info.Text+=$nl+$(if($vendorEnglish){'MSI Afterburner can fail to start without mfc140.dll. If the runtime is missing, cancel and also select Microsoft.VCRedist.2015+.x86.'}else{'MSI Afterburner kann ohne mfc140.dll nicht starten. Fehlt die Laufzeit, brich hier ab und wähle zusätzlich Microsoft.VCRedist.2015+.x86.'})
   }
  }
  [Windows.Controls.DockPanel]::SetDock($info,'Top');$null=$layout.Children.Add($info)
  $buttons=[Windows.Controls.WrapPanel]::new();$buttons.Margin='0,12,0,0'
  $no=[Windows.Controls.Button]::new();$no.Content='Abbrechen';$no.IsCancel=$true
  $yes=[Windows.Controls.Button]::new();$yes.Content='Bestätigen und starten'
  if($vendorEnglish){$no.Content='Cancel';$yes.Content='Confirm and start'}
  $yes.Add_Click({$confirm.DialogResult=$true}.GetNewClosure())
  $null=$buttons.Children.Add($no);$null=$buttons.Children.Add($yes)
  [Windows.Controls.DockPanel]::SetDock($buttons,'Bottom');$null=$layout.Children.Add($buttons)
  $list=[Windows.Controls.ListBox]::new();$list.Background='#252630';$list.Foreground='White'
  foreach($id in $ids){$status=if($state.Inventory){$state.Inventory[$id]}else{$null};$version=if($status){$status.Version}elseif($vendorEnglish){'Unknown'}else{'Unbekannt'};$null=$list.Items.Add("$($catalog[$id].Name) · $id · $($catalog[$id].Source) · Version $version")}
  $null=$layout.Children.Add($list)
  if($confirm.ShowDialog() -ne $true){return}
  $state.Mode='Queue'
  foreach($n in 'Apps','Search','Only','ClearSelection','Inventory','Updates','SelectUpdates','Presets','InventoryFilter','Import','Export','Action','Scope','Run'){$ui[$n].IsEnabled=$false}
  $ui.Results.Clear();$state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Results=[Collections.Queue]::Synchronized([Collections.Queue]::new());Current=0;Total=$ids.Count;Name=''})
  try{$locationButton.IsEnabled=$false;$versionButton.IsEnabled=$false;$vendorButton.IsEnabled=$false;$state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($engine,$ids,$action,$scope,$sync,$inventory,$locations,$versions) $ErrorActionPreference="Stop"; . $engine; Start-TGFAppQueue -Ids $ids -Action $action -Scope $scope -Sync $sync -Inventory $inventory -Locations $locations -Versions $versions').AddArgument($engine).AddArgument($ids).AddArgument($action).AddArgument($scope).AddArgument($state.Sync).AddArgument($state.Inventory).AddArgument($state.Locations).AddArgument($state.Versions);$state.Handle=$state.Worker.BeginInvoke();$ui.Stop.IsEnabled=$true;$timer.Start()}
  catch{$ui.Status.Text=$_.Exception.Message;$locationButton.IsEnabled=$true;$versionButton.IsEnabled=$true;$vendorButton.IsEnabled=$true;if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};$state.Mode=$null;foreach($n in 'Apps','Search','Only','ClearSelection','Inventory','Updates','SelectUpdates','Presets','InventoryFilter','Import','Export','Action','Scope','Run'){$ui[$n].IsEnabled=$true}}
 }.GetNewClosure())
 $ui.Stop.Add_Click({if($state.Sync){$state.Sync.CancelRequested=$true;$ui.Stop.IsEnabled=$false;$ui.Status.Text='Abbruch nach dem laufenden Paket vorgemerkt.'}}.GetNewClosure())
 $ui.Export.Add_Click({$ids=@($state.Selection.Keys|Sort-Object);if(!$ids.Count){$ui.Status.Text='Keine Auswahl.';return};$d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='TGF App-Liste (*.json)|*.json';$d.FileName='TGF-Apps.json';if($d.ShowDialog($w)){try{@{format='tgf-apps-v1';packages=$ids}|ConvertTo-Json -Depth 3|Set-Content -LiteralPath $d.FileName -Encoding UTF8 -ErrorAction Stop;$ui.Status.Text='Liste gespeichert.'}catch{$ui.Status.Text=$_.Exception.Message}}}.GetNewClosure())
 $ui.Import.Add_Click({$d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='TGF App-Liste (*.json)|*.json';if($d.ShowDialog($w)){try{$file=Get-Item -LiteralPath $d.FileName -ErrorAction Stop;if($file.Length -gt 1MB){throw 'Datei zu groß.'};$ids=@(ConvertFrom-TGFAppQueueJson -Json (Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8) -Catalog $catalog);$state.Selection=@{};$ui.Search.Clear();$state.Only=$true;$ui.Only.Content='Alle Apps';foreach($id in $ids){$state.Selection[$id]=$true};& $refresh}catch{$ui.Status.Text=$_.Exception.Message}}}.GetNewClosure())
 $w.Add_Closing({param($sender,$e) if($state.Worker){if($state.Sync){$state.Sync.CancelRequested=$true};$e.Cancel=$true;$ui.Status.Text='Laufenden Vorgang zuerst abschließen.'}}.GetNewClosure())
 if($SelfTest){try{
 if(-not $vendorButton -or $state.Worker){throw 'Herstellerdownload darf beim Öffnen nicht ausgeführt werden.'}
 $state.Selection['7zip.7zip']=$true
 $vendorButton.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
 if($state.Worker -or $timer.IsEnabled -or $ui.Status.Text -notmatch 'kein geprüfter|No verified vendor'){throw "Unexpected alternate-source behavior: $($ui.Status.Text)"}
 $state.Selection.Clear()
 $ui.Presets.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
 if(!$state.PresetsChecked -or $state.Selection.Count){throw "App-Vorschau konnte nicht geprüft werden. $($ui.Status.Text)"}
 & $refresh;if(-not $ui.Presets -or @(Get-TGFAppPresets -Catalog $catalog).Count -ne 7){throw 'App-Profile fehlen'};if($state.Worker -or $state.Inventory -or $ui.Inventory.Content -ne 'Bestand lesen'){throw 'Inventar darf beim Öffnen nicht abgerufen werden'};$ui.Search.Text='7zip';if($ui.Apps.Items.Count -lt 1){throw 'Suche fehlt'};$ui.Apps.SelectedIndex=0;$chosen=$ui.Apps.SelectedItem.Id;$ui.Search.Text='keintreffer';if(-not $state.Selection.ContainsKey($chosen)){throw 'Auswahl beim Filtern verloren'};$ui.Search.Clear();if(-not $state.Selection.ContainsKey($chosen) -or $ui.Apps.SelectedItems.Count -ne 1){throw 'Auswahl wurde nicht wiederhergestellt'};$ui.Only.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent));if($ui.Apps.Items.Count -ne 1){throw 'Auswahlfilter fehlerhaft'}
 $ui.ClearSelection.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent));if($state.Selection.Count -or $ui.Apps.Items.Count -ne $catalog.Count){throw 'Leeren fehlerhaft'}
 $state.Inventory=ConvertTo-TGFAppInventory -Packages @([pscustomobject]@{Id='7zip.7zip';Source='winget';InstalledVersion='24.01';IsUpdateAvailable=$true}) -Catalog $catalog
 $ui.InventoryFilter.SelectedIndex=2
 if($ui.Apps.Items.Count -ne 1 -or $ui.Apps.Items[0].Id -ne '7zip.7zip' -or $ui.Apps.Items[0].Label -notmatch '24.01'){throw 'Inventarfilter fehlerhaft'}
 $ui.Apps.SelectedIndex=0;$ui.InventoryFilter.SelectedIndex=3
 if(-not $state.Selection.ContainsKey('7zip.7zip')){throw 'Gefilterte Auswahl verloren'}
 $ui.InventoryFilter.SelectedIndex=2
 $ui.SelectUpdates.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
 if($state.Selection.Count -ne 1 -or -not $state.Selection.ContainsKey('7zip.7zip') -or $ui.Action.SelectedIndex -ne 1){throw 'Update-Auswahl fehlgeschlagen'}
 return @{Success=$true}}finally{$w.Close()}}
 & $refresh
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
