#Requires -Version 5.1
function Show-TGFMigrationPlan {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 . (Join-Path $core 'MigrationPlan.ps1')
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · PC-Umzug" Width="1000" Height="710" MinWidth="800" MinHeight="580" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner"><Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="PC-Umzug" FontSize="26" FontWeight="Bold"/><TextBlock Text="WinUtil-Auswahl oder WinGet-Export mit einem WinGet-Zielinventar vergleichen. Die Paketliste installiert nichts." Foreground="#C5C4D8" Margin="0,6,0,14" TextWrapping="Wrap"/></StackPanel><WrapPanel Grid.Row="1"><Button x:Name="Inventory" Content="Inventar erstellen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Source" Content="Quelle öffnen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Target" Content="Ziel öffnen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Profile" Content="TGF-Profil öffnen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Load" Content="Plan öffnen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="WinUtil" Content="Auswahl importieren" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="SaveWorkflow" Content="Gesamten Ablauf speichern" Padding="12,8" Margin="0,0,8,8" IsEnabled="False"/><Button x:Name="WinUtilSave" Content="TGF-Setupplan speichern" Padding="12,8" Margin="0,0,8,8" IsEnabled="False"/><Button x:Name="WinUtilParts" Content="Teilziele auswählen" Padding="12,8" Margin="0,0,8,8" IsEnabled="False"/><ComboBox x:Name="WinUtilPreset" Width="155" Padding="7,5" Margin="0,0,8,8" SelectedIndex="0" AutomationProperties.Name="Windows-Vorlage auswählen"><ComboBoxItem Content="Standard"/><ComboBoxItem Content="Minimal"/><ComboBoxItem Content="Advanced"/><ComboBoxItem Content="AppxDefault"/></ComboBox><Button x:Name="WinUtilPresetLoad" Content="Preset prüfen" Padding="12,8" Margin="0,0,8,8"/></WrapPanel><DataGrid RowHeight="32" x:Name="Rows" Grid.Row="2" AutoGenerateColumns="False" IsReadOnly="True" CanUserAddRows="False" Background="#201F29" Foreground="White" RowBackground="#201F29" AlternatingRowBackground="#262530" HeadersVisibility="Column"><DataGrid.Resources><Style x:Key="Entry" TargetType="TextBlock"><Setter Property="Foreground" Value="White"/><Setter Property="Margin" Value="7,0"/><Setter Property="VerticalAlignment" Value="Center"/></Style><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#2C2938"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="8,9"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="White"/></Style></DataGrid.Resources><DataGrid.Columns><DataGridTextColumn ElementStyle="{StaticResource Entry}" Header="Paket oder Auswahl" Width="*" Binding="{Binding Id}"/><DataGridTextColumn ElementStyle="{StaticResource Entry}" Header="Abgleich" Width="150" Binding="{Binding Status}"/><DataGridTextColumn ElementStyle="{StaticResource Entry}" Header="Hinweis" Width="300" Binding="{Binding Reason}"/></DataGrid.Columns></DataGrid><WrapPanel Grid.Row="3" Margin="0,14,0,0"><Button x:Name="GoTo" Visibility="Collapsed" Content="Passende Ansicht öffnen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Save" Content="Plan speichern" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Apps" Content="Fehlende Apps exportieren" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="ExportProfile" Content="Nur portable Tweaks exportieren" Padding="12,8"/></WrapPanel><StackPanel Grid.Row="4"><TextBlock x:Name="Status" Margin="0,12,0,0" Foreground="#B9A4FF" TextWrapping="Wrap" Text="Quelle als WinGet-Export oder WinUtil-Auswahl öffnen. Als Ziel den WinGet-Export des zweiten PCs wählen."/><TextBox x:Name="WinUtilDetail" Height="70" Margin="0,6,0,0" Foreground="White" Background="#262530" TextWrapping="Wrap" IsReadOnly="True" VerticalScrollBarVisibility="Auto" Text="Eine Zeile für den vollständigen Hinweis auswählen."/></StackPanel></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()};if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $ui=@{};foreach($n in 'Inventory','Source','Target','Profile','Load','WinUtil','WinUtilSave','SaveWorkflow','WinUtilParts','WinUtilPreset','WinUtilPresetLoad','Rows','WinUtilDetail','GoTo','Save','Apps','ExportProfile','Status'){$ui[$n]=$w.FindName($n)}
 $destinations=Get-TGFMigrationDestinations
 $launcher=Join-Path (Split-Path -Parent (Split-Path -Parent $core)) 'TGF5.exe'
 if($SelfTest){try{return @{Success=($null -ne $ui.GoTo -and $null -ne $ui.Rows -and $null -ne $ui.Apps -and $null -ne $ui.SaveWorkflow -and $null -ne $ui.WinUtilParts -and $null -ne $ui.WinUtilPreset -and $null -ne $ui.WinUtilDetail)}}finally{$w.Close()}}
 . (Join-Path $core 'TweakEngine.ps1') -ReadOnly
 $tweakCatalog=@(Get-TGFTweakCatalog)
 $knownTweaks=@($tweakCatalog|Where-Object {-not $_.Quality.Blocked -and $_.ApplyCommand -notmatch '^\s*Write-Host\b'}|ForEach-Object {$_.Id});$knownApps=@(Get-TGFMigrationCatalog)
 $state=@{Source=$null;Target=$null;Profile=$null;WinUtilPlan=$null;WinUtilJson=$null;PartialOptions=@();Partial=@()}
 $inventory=@{Process=$null;Path=$null}
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[timespan]::FromMilliseconds(250)
 $timer.Add_Tick({
    if(-not $inventory.Process -or -not $inventory.Process.HasExited){return}
    $timer.Stop()
    try{
       $exit=$inventory.Process.ExitCode
       if($exit -ne 0){throw "WinGet meldet Exitcode $exit."}
       $file=Get-Item -LiteralPath $inventory.Path -ErrorAction Stop
       if($file.Length -gt 4MB){throw 'Export über 4 MiB.'}
       $readback=ConvertFrom-TGFMigrationSource ([IO.File]::ReadAllText($file.FullName)) -Target
       $ui.Status.Text="Inventar gespeichert · $($readback.Packages.Count) erkannte Pakete. Als Quelle oder Ziel öffnen."
    } catch { $ui.Status.Text="Inventar nicht bestätigt. $($_.Exception.Message)" }
    finally {$inventory.Process.Dispose();$inventory.Process=$null;$ui.Inventory.IsEnabled=$true}
 }.GetNewClosure())
 $ui.Inventory.Add_Click({
    if($inventory.Process){return}
    $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='WinGet-Inventar (*.json)|*.json';$dialog.FileName='WinGet-Inventar.json'
    if($dialog.ShowDialog($w) -ne $true){return}
    if(Test-Path -LiteralPath $dialog.FileName){$ui.Status.Text='Bitte einen neuen Dateinamen wählen.';return}
    if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Run WinGet to create a software inventory? WinGet may contact the package source. The JSON file contains program names or package identifiers.'}else{'WinGet zum Erstellen einer Softwareliste aufrufen? WinGet kann die Paketquelle kontaktieren. Die JSON-Datei enthält Programmnamen bzw. Paketkennungen.'}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Create inventory'}else{'Inventar erstellen'}),'YesNo','Question','No') -ne 'Yes'){return}
    try {
       $exe=Get-Command winget.exe -CommandType Application -ErrorAction Stop | Select-Object -First 1
       $inventory.Path=$dialog.FileName
       $inventory.Process=Start-Process -FilePath $exe.Source -ArgumentList @('export','--source','winget','--output',('"'+$inventory.Path+'"')) -PassThru -ErrorAction Stop
       $ui.Inventory.IsEnabled=$false;$ui.Status.Text='WinGet erstellt das Inventar …';$timer.Start()
    } catch {$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs) if($inventory.Process){$eventArgs.Cancel=$true;$ui.Status.Text='WinGet bitte erst beenden.'}}.GetNewClosure())
 $refresh={
    $ui.SaveWorkflow.IsEnabled=$false;$ui.WinUtilSave.IsEnabled=$false;$ui.WinUtilParts.IsEnabled=$false
    $state.WinUtilPlan=$null;$state.WinUtilJson=$null;$ui.GoTo.Visibility='Collapsed'
    $entries=@()
    if($state.Source -and $state.Target){$entries+=@(Compare-TGFMigration $state.Source $state.Target $knownApps)}
    if($state.Profile){$entries+=@(Get-TGFMigrationProfileAssessment $state.Profile $tweakCatalog)}
    $ui.Rows.ItemsSource=$entries
    if($state.Profile){$count=@($entries|Where-Object Status -eq 'Portabel').Count;$ui.Status.Text="$count portable Tweaks. Hardware- und systemgebundene Einträge sind markiert. Zielkompatibilität bleibt zu prüfen."}
    elseif($state.Source -and $state.Target){$ui.Status.Text="$(@($entries|Where-Object Status -eq 'Fehlt').Count) fehlende Pakete · $(@($entries|Where-Object Status -eq 'Unbekannt').Count) ungeklärte Auswahlen."}
 }.GetNewClosure()
 $read={ $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='JSON-Datei (*.json)|*.json';if(-not $dialog.ShowDialog($w)){return $null};$f=Get-Item -LiteralPath $dialog.FileName -ErrorAction Stop;if($f.Length -gt 4MB){throw 'Datei ist zu groß.'};[IO.File]::ReadAllText($f.FullName,[Text.UTF8Encoding]::new($false,$true)) }.GetNewClosure()
 foreach($kind in 'Source','Target','Profile','Load'){$ui[$kind].Tag=$kind;$ui[$kind].Add_Click({try{$json=& $read;if($null -eq $json){return};switch($this.Tag){Source {$state.Source=ConvertFrom-TGFMigrationSource $json};Target {$state.Target=ConvertFrom-TGFMigrationSource $json -Target};Profile {$state.Profile=ConvertFrom-TGFMigrationProfile $json $knownTweaks};Load {$plan=Import-TGFMigrationManifest $json $knownTweaks;$state.Source=@{Packages=$plan.sourcePackages;Unknown=$plan.unknown};$state.Target=@{Packages=$plan.targetPackages};$state.Profile=$plan.profile}};$ui.Status.Text='Datei geöffnet.';& $refresh}catch{$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())}
 $write={param($data,$name) $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='JSON-Datei (*.json)|*.json';$dialog.FileName=$name;if($dialog.ShowDialog($w)){$data|ConvertTo-Json -Depth 10|Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop;$ui.Status.Text='Datei gespeichert.'}}.GetNewClosure()
 $ui.WinUtil.Add_Click({
    try{
       $state.WinUtilPlan=$null;$state.WinUtilJson=$null;$state.Partial=@();$state.PartialOptions=@();$ui.SaveWorkflow.IsEnabled=$false;$ui.WinUtilSave.IsEnabled=$false;$ui.WinUtilParts.IsEnabled=$false
       $ui.Rows.ItemsSource=$null
       . (Join-Path $core 'WinUtilImport.ps1')
       $openWinUtil=[Microsoft.Win32.OpenFileDialog]::new()
       $openWinUtil.Filter='WinUtil (*.json)|*.json'
       if($openWinUtil.ShowDialog($w) -ne $true){return}
       $json=Read-TGFWinUtilJsonFile $openWinUtil.FileName
       . (Join-Path $core 'SetupPlan.ps1')
       . (Join-Path $core 'WinUtilImport.ps1')
       $converted=ConvertFrom-TGFWinUtilPlan -Json $json -Catalog $tweakCatalog
       $state.WinUtilJson=$json;$ui.SaveWorkflow.IsEnabled=$true;$state.PartialOptions=@($converted.PartialOptions);$ui.WinUtilParts.IsEnabled=($state.PartialOptions.Count -gt 0)
       $ui.Rows.ItemsSource=@($converted.Rows)
       $accepted=@($converted.Rows|Where-Object Status -eq 'Vollständig').Count
       $other=$converted.Rows.Count-$accepted
       $state.WinUtilPlan=$converted.Plan
       $ui.WinUtilSave.IsEnabled=($converted.Plan.tweaks.Count+$converted.Plan.features.Count+$converted.Plan.packages.Count+$converted.Plan.removeApps.Count -gt 0)
       $ui.Status.Text="$accepted vollständig zugeordnet · $other teilweise, widersprüchlich oder ungeprüft. Keine Einstellung angewendet. WinUtil 26.12.13."
    }catch{$ui.Status.Text="Auswahl konnte nicht importiert werden. $($_.Exception.Message)"}
 }.GetNewClosure())
 $ui.WinUtilPresetLoad.Add_Click({
    $state.WinUtilPlan=$null;$state.WinUtilJson=$null;$state.Partial=@();$state.PartialOptions=@()
    $ui.SaveWorkflow.IsEnabled=$false;$ui.WinUtilSave.IsEnabled=$false;$ui.WinUtilParts.IsEnabled=$false;$ui.Rows.ItemsSource=$null
    try{
       . (Join-Path $core 'SetupPlan.ps1'); . (Join-Path $core 'WinUtilImport.ps1')
       $name=[string]$ui.WinUtilPreset.SelectedItem.Content
       $preset=@(Get-TGFWinUtilPreset -Name $name)
       $json=ConvertTo-Json -InputObject $preset -Compress
       $converted=ConvertFrom-TGFWinUtilPlan -Json $json -Catalog $tweakCatalog
       $state.WinUtilJson=$json;$ui.SaveWorkflow.IsEnabled=$true;$state.WinUtilPlan=$converted.Plan;$state.Partial=@();$state.PartialOptions=@($converted.PartialOptions)
       $ui.Rows.ItemsSource=@($converted.Rows)
       $ui.WinUtilParts.IsEnabled=($state.PartialOptions.Count -gt 0)
       $ui.WinUtilSave.IsEnabled=($converted.Plan.tweaks.Count+$converted.Plan.features.Count+$converted.Plan.packages.Count+$converted.Plan.removeApps.Count -gt 0)
       $ui.Status.Text="Windows-Vorlage $name · $($converted.Rows.Count) Einträge geprüft. Keine App-Entfernung oder Teilwirkung ohne Einzelauswahl."
    }catch{$ui.Status.Text="Preset konnte nicht gelesen werden: $($_.Exception.Message)"}
 }.GetNewClosure())
 $ui.Rows.Add_SelectionChanged({
    $row=$ui.Rows.SelectedItem
    $ui.GoTo.Visibility='Collapsed'
    $ui.WinUtilDetail.Text=if($row){"$($row.Id) · $($row.Status)"+[Environment]::NewLine+[string]$row.Reason}else{'Eine Zeile für den vollständigen Hinweis auswählen.'}
    if($row -and $state.WinUtilJson -and $destinations.ContainsKey($row.Id)){
       $target=$destinations[$row.Id]
       $ui.GoTo.Content='Einzelaktion prüfen'
       $ui.GoTo.Visibility='Visible'
       $ui.WinUtilDetail.Text+=[Environment]::NewLine+'Einzelaktion prüfen zeigt die konkrete Funktion mit ihren Optionen und Grenzen. Die Ausführung muss dort bestätigt werden.'
    }
 }.GetNewClosure())
 $ui.GoTo.Add_Click({
    try{
       $row=$ui.Rows.SelectedItem
       if(!$state.WinUtilJson -or !$row -or !$destinations.ContainsKey($row.Id)){return}
       $target=$destinations[$row.Id]
       Start-Process -FilePath $launcher -ArgumentList @('-WinUtilAction',$target.Id) -WindowStyle Hidden -ErrorAction Stop
    }catch{$ui.Status.Text="Ansicht konnte nicht geöffnet werden. $($_.Exception.Message)"}
 }.GetNewClosure())
 $ui.WinUtilParts.Add_Click({
    if(-not $state.WinUtilJson -or -not $state.PartialOptions.Count){return}
    $popup=[Windows.Window]::new()
    $popup.Title='Teilziele einzeln auswählen';$popup.Owner=$w;$popup.Width=850;$popup.Height=610;$popup.MinWidth=600;$popup.MinHeight=430;$popup.WindowStartupLocation='CenterOwner';$popup.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#201F29');$popup.Foreground=[Windows.Media.Brushes]::White
    $grid=[Windows.Controls.Grid]::new();$grid.Margin='18';$popup.Content=$grid
    foreach($height in 'Auto','*','Auto','Auto'){$row=[Windows.Controls.RowDefinition]::new();$row.Height=[Windows.GridLengthConverter]::new().ConvertFromString($height);$grid.RowDefinitions.Add($row)}
    $intro=[Windows.Controls.TextBlock]::new();$intro.Text='Nur ausgewählte, identische Registrypläne oder ausdrücklich markierte App-Entfernungen werden vorgemerkt. Weitere Schritte aus dem Quellprofil bleiben separat. Mehrfachauswahl mit Strg oder Umschalt.';$intro.TextWrapping='Wrap';$intro.Foreground=[Windows.Media.Brushes]::White;$intro.Margin='0,0,0,10';$grid.Children.Add($intro)|Out-Null
    $list=[Windows.Controls.ListBox]::new();$list.SelectionMode='Extended';$list.DisplayMemberPath='Label';$list.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#262530');$list.Foreground=[Windows.Media.Brushes]::White
    [Windows.Controls.Grid]::SetRow($list,1);$grid.Children.Add($list)|Out-Null
    foreach($item in $state.PartialOptions){[void]$list.Items.Add($item);if($item.Token -cin $state.Partial){[void]$list.SelectedItems.Add($item)}}
    $detail=[Windows.Controls.TextBox]::new();$detail.IsReadOnly=$true;$detail.TextWrapping='Wrap';$detail.VerticalScrollBarVisibility='Auto';$detail.Height=90;$detail.Margin='0,8,0,8';$detail.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#262530');$detail.Foreground=[Windows.Media.Brushes]::White;$detail.Text='Ein Teilziel anklicken, um Wirkung und Einschränkung zu lesen.'
    [Windows.Controls.Grid]::SetRow($detail,2);$grid.Children.Add($detail)|Out-Null
    $list.Add_SelectionChanged({$item=$list.SelectedItem;if($item){$detail.Text=($item.Label+[Environment]::NewLine+$item.Description+[Environment]::NewLine+'WinUtil: '+$item.SourceReason)}}.GetNewClosure())
    $ok=[Windows.Controls.Button]::new();$ok.Content='Ausgewählte Teilziele in Plan übernehmen';$ok.Padding='12,8';$ok.HorizontalAlignment='Left';[Windows.Controls.Grid]::SetRow($ok,3);$grid.Children.Add($ok)|Out-Null
    $ok.Add_Click({$popup.DialogResult=$true}.GetNewClosure())
    if($popup.ShowDialog() -ne $true){return}
    try{
       $selected=@($list.SelectedItems|ForEach-Object {$_.Token})
       $removals=@($selected|Where-Object {$_ -match '\|APPX:'})
       if($removals.Count -and [Windows.MessageBox]::Show($w,$(if(("TgfLanguage" -as [type]) -and [TgfLanguage]::English){"Add $($removals.Count) app removals for the current account to the setup plan? WinUtil may affect other accounts and additional actions. Changes are applied later after a separate review."}else{"$($removals.Count) App-Entfernungen für das aktuelle Konto im Setupplan vormerken? WinUtil kann andere Konten und Zusatzaktionen betreffen. Die Anwendung erfolgt später nach gesonderter Prüfung."}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'App removals'}else{'App-Entfernungen'}),'YesNo','Warning','No') -ne 'Yes'){return}
       . (Join-Path $core 'SetupPlan.ps1'); . (Join-Path $core 'WinUtilImport.ps1')
       $converted=ConvertFrom-TGFWinUtilPlan -Json $state.WinUtilJson -Catalog $tweakCatalog -PartialChoices $selected
       $state.Partial=$selected;$state.WinUtilPlan=$converted.Plan;$state.PartialOptions=@($converted.PartialOptions)
       $ui.Rows.ItemsSource=@($converted.Rows)
       $ui.WinUtilSave.IsEnabled=($converted.Plan.tweaks.Count+$converted.Plan.features.Count+$converted.Plan.packages.Count+$converted.Plan.removeApps.Count -gt 0)
       $ui.Status.Text="$($selected.Count) Teilziele gewählt. Teilübernahme ist unvollständig. Plan im TGF-Konfigurator prüfen."
    }catch{$ui.Status.Text="Teilübernahme fehlgeschlagen: $($_.Exception.Message)"}
 }.GetNewClosure())
 $ui.SaveWorkflow.Add_Click({
    try{
       if(!$state.WinUtilJson){return}
       . (Join-Path $core 'SetupPlan.ps1')
       . (Join-Path $core 'WinUtilActions.ps1')
       . (Join-Path $core 'WinUtilImport.ps1')
       . (Join-Path $core 'ActionWorkflow.ps1')
       $allActions=@(Get-TGFParityCatalog)
       $flow=ConvertFrom-TGFActionWorkflow -Text $state.WinUtilJson -Actions $allActions -Catalog $tweakCatalog
       $save=[Microsoft.Win32.SaveFileDialog]::new()
       $save.Filter='JSON (*.json)|*.json';$save.FileName='TGF-Windows.json'
       if($save.ShowDialog($w)){
          if(Test-Path -LiteralPath $save.FileName){throw 'Bitte neuen Dateinamen wählen.'}
          Write-TGFWorkflowFile -Path $save.FileName -Json (ConvertTo-TGFActionWorkflow $flow $allActions)
          $ui.Status.Text=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Open the saved file in Windows workflows. It contains the original selection, with separate review for each local action.'}else{'Öffne die Datei unter Windows-Abläufe. Sie enthält die ursprüngliche Auswahl mit getrennter Prüfung der einzelnen TGF-Aktionen.'}
       }
    }catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.WinUtilSave.Add_Click({
    try{
       if(-not $state.WinUtilPlan){throw 'Zuerst WinUtil-Konfiguration prüfen.'}
       & $write $state.WinUtilPlan 'TGF-Setupplan-Import.json'
    }catch{$ui.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $ui.Save.Add_Click({try{if(-not $state.Source -or -not $state.Target){throw 'Quelle und Ziel zuerst öffnen.'};& $write (New-TGFMigrationManifest $state.Source $state.Target $state.Profile) 'PC-Umzug.json'}catch{$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $ui.Apps.Add_Click({try{if(-not $state.Source -or -not $state.Target){throw 'Quelle und Ziel zuerst öffnen.'};$items=@(Compare-TGFMigration $state.Source $state.Target $knownApps|Where-Object Status -eq 'Fehlt'|ForEach-Object Id);if(-not $items.Count){throw 'Kein fehlendes Paket mit bekannter WinGet-ID.'};& $write @{format='tgf-apps-v1';packages=$items} 'Fehlende-Apps.json'}catch{$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $ui.ExportProfile.Add_Click({try{if(-not $state.Profile){throw 'Zuerst ein TGF-Profil öffnen.'};$safe=@(Get-TGFMigrationProfileAssessment $state.Profile $tweakCatalog|Where-Object Status -eq 'Portabel'|ForEach-Object Id);if(-not $safe.Count){throw 'Keine portablen Tweaks erkannt.'};& $write @{formatVersion=2;name=($state.Profile.name+' portabel');tweaks=$safe} 'TGF-Profil-portabel.json'}catch{$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
