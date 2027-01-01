#Requires -Version 5.1
function Show-TGFConfigurator {
    param($Owner,[switch]$SelfTest,[switch]$ReturnPlan)
    Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
    $src=Split-Path -Parent $PSScriptRoot
    $core=Join-Path $src 'core'
    $appRoot=Split-Path -Parent $src
    . (Join-Path $core 'Configurator.ps1')
    . (Join-Path $core 'SetupPlan.ps1')
    $en=('TgfLanguage' -as [type]) -and [TgfLanguage]::English
    function Get-EditorText([string]$text){
        if($en){return [TgfLanguage]::Text($text)}
        return $text
    }
    $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Title="TGF 5.0.2 · Offline-Konfigurator" Width="1150" Height="790" MinWidth="780" MinHeight="540" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#3A2D57"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,8"/><Setter Property="Margin" Value="0,3,7,3"/><Setter Property="BorderThickness" Value="0"/></Style>
 <Style TargetType="TextBlock"><Setter Property="VerticalAlignment" Value="Center"/><Setter Property="TextWrapping" Value="Wrap"/></Style>
 <Style TargetType="ComboBox"><Setter Property="Padding" Value="8,5"/><Setter Property="Margin" Value="0,3,8,3"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 <Style TargetType="TextBox"><Setter Property="Padding" Value="7,6"/><Setter Property="Background" Value="#292634"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#5E5774"/></Style>
 <Style TargetType="ListBoxItem"><Setter Property="Padding" Value="10,8"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/></Style>
</Window.Resources>
<Grid Margin="22,16"><Grid.RowDefinitions>
 <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
</Grid.RowDefinitions>
<DockPanel>
 <StackPanel DockPanel.Dock="Right" VerticalAlignment="Center"><TextBlock Text="Windows-Ziel" FontSize="12" Foreground="#C3BED3"/><ComboBox x:Name="Platform" Width="255" DisplayMemberPath="Label" AutomationProperties.Name="Windows-Ziel"/></StackPanel>
 <StackPanel Margin="0,0,14,0"><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" Foreground="#FF893E" FontWeight="ExtraBold" FontSize="11"/>
 <TextBlock Text="Offline-Konfigurator" FontSize="25" FontWeight="SemiBold" Margin="0,3,0,3"/>
 <TextBlock Text="Stell deinen Plan zusammen. Erst die Prüfung auf dem Ziel-PC kann Änderungen freigeben." Foreground="#CBC6DC"/></StackPanel>
</DockPanel>
<WrapPanel x:Name="Tools" Grid.Row="1" Margin="0,12,0,6">
 <ComboBox x:Name="Section" DisplayMemberPath="Label" Width="188" AutomationProperties.Name="Bereich"/>
 <TextBlock Text="Suche" Margin="4,0,8,0" Foreground="#CDC5DF"/>
 <TextBox x:Name="Search" MinWidth="158" Width="185" VerticalAlignment="Center" AutomationProperties.Name="Suche" ToolTip="Name, Beschreibung oder Kennung"/>
 <Button x:Name="Reset" Content="Filter zurücksetzen" Margin="7,3,10,3"/>
 <ComboBox x:Name="Group" DisplayMemberPath="Label" Width="191" AutomationProperties.Name="Kategorie"/>
 <ComboBox x:Name="Risk" DisplayMemberPath="Label" Width="127" AutomationProperties.Name="Risiko"/>
 <CheckBox x:Name="Ready" Content="Nur verfügbar" Foreground="White" VerticalAlignment="Center" Margin="2,6,6,6"/>
</WrapPanel>
<Grid x:Name="Workspace" Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="47*"/><ColumnDefinition Width="53*"/></Grid.ColumnDefinitions>
 <DockPanel Margin="0,0,10,0">
  <DockPanel DockPanel.Dock="Top" Margin="0,0,6,6">
   <CheckBox x:Name="SelectedOnly" Content="Nur Auswahl" Foreground="White" DockPanel.Dock="Right"/>
   <TextBlock x:Name="Count" Foreground="#D7C6FF" AutomationProperties.LiveSetting="Polite"/>
  </DockPanel>
  <ListBox x:Name="Catalog" Background="#201D29" Foreground="White" BorderBrush="#484259" ScrollViewer.HorizontalScrollBarVisibility="Disabled"
   SelectionMode="Single" VirtualizingPanel.IsVirtualizing="True" VirtualizingPanel.VirtualizationMode="Recycling" AutomationProperties.Name="Katalog">
   <ListBox.ItemTemplate><DataTemplate>
    <StackPanel><TextBlock Text="{Binding Title}" FontWeight="SemiBold"/><TextBlock Text="{Binding Tag}" Foreground="#C7B7E9" Margin="0,2,0,0" FontSize="12"/></StackPanel>
   </DataTemplate></ListBox.ItemTemplate>
  </ListBox>
 </DockPanel>
 <Border Grid.Column="1" Background="#22202D" CornerRadius="9" Padding="14">
  <DockPanel>
   <WrapPanel DockPanel.Dock="Bottom" Margin="0,7,0,0">
    <Button x:Name="ToggleAll" Content="Alle umschalten"/>
    <Button x:Name="Select" Content="Ergänzen" Background="#7442C1"/>
    <Button x:Name="Replace" Content="Auswahl ersetzen"/>
   </WrapPanel>
   <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
    <StackPanel Margin="0,0,8,0">
     <TextBlock x:Name="Title" FontSize="18" FontWeight="SemiBold"/>
     <TextBlock x:Name="Explanation" Margin="0,6,0,8" Foreground="#D4D0E5"/>
     <TextBlock x:Name="Warning" Foreground="#FFBE8B" Margin="0,0,0,6"/>
     <StackPanel x:Name="Members"/>
     <TextBox x:Name="Details" Background="Transparent" BorderThickness="0" Padding="0" IsReadOnly="True" TextWrapping="Wrap" Foreground="#D4D0E5" AutomationProperties.Name="Einzelheiten"/>
    </StackPanel>
   </ScrollViewer>
  </DockPanel>
 </Border>
</Grid>
<Border Grid.Row="2" x:Name="Transfer" Visibility="Collapsed" Background="#201D29" CornerRadius="9" Padding="15">
 <DockPanel>
  <TextBlock DockPanel.Dock="Top" Text="JSON einfügen oder deine Auswahl als Text kopieren. Ein Import ersetzt die bisherige Auswahl erst nach erfolgreicher Prüfung." Margin="0,0,0,10"/>
  <WrapPanel DockPanel.Dock="Bottom" Margin="0,10,0,0">
   <Button x:Name="FromText" Content="Text übernehmen" Background="#7442C1"/>
   <Button x:Name="ToText" Content="Auswahl als Text anzeigen"/>
   <Button x:Name="CopyText" Content="Text kopieren"/>
   <Button x:Name="Back" Content="Zurück zum Plan"/>
  </WrapPanel>
  <TextBox x:Name="Json" FontFamily="Consolas" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" AutomationProperties.Name="Konfigurationstext"/>
 </DockPanel>
</Border>
<StackPanel Grid.Row="3" Margin="0,9,0,6">
 <ProgressBar x:Name="Busy" Height="4" IsIndeterminate="True" Foreground="#A77BFF" Background="#332D42" BorderThickness="0"/>
 <DockPanel Margin="0,7,0,4">
  <Button x:Name="Plan" DockPanel.Dock="Right" Content="Meine Auswahl" Margin="8,0,0,0"/>
  <TextBlock Text="Planname" Margin="0,0,8,0"/>
  <TextBox x:Name="Name" Width="180" Text="TGF 5.0.2" MaxLength="120" AutomationProperties.Name="Planname" Margin="0,0,12,0"/>
  <TextBlock x:Name="Summary" Foreground="#D7C6FF" FontWeight="SemiBold"/>
 </DockPanel>
 <TextBlock x:Name="Status" Text="Lokaler Katalog wird geladen…" Foreground="#CCAFFF" AutomationProperties.LiveSetting="Polite"/>
</StackPanel>
<WrapPanel Grid.Row="4" x:Name="Actions">
 <Button x:Name="Review" Content="Speichern und prüfen" Background="#7442C1"/>
 <Button x:Name="Save" Content="JSON speichern"/>
 <Button x:Name="Open" Content="JSON öffnen"/>
 <Button x:Name="Text" Content="JSON als Text"/>
 <Button x:Name="Clear" Content="Auswahl leeren"/>
</WrapPanel>
</Grid></Window>
'@
    $reader=[Xml.XmlNodeReader]::new([xml]$markup)
    try{$window=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){$window.Owner=$Owner}
    $area=[Windows.SystemParameters]::WorkArea
    $window.MinWidth=[Math]::Min($window.MinWidth,$area.Width);$window.MinHeight=[Math]::Min($window.MinHeight,$area.Height)
    $window.MaxWidth=$area.Width;$window.MaxHeight=$area.Height
    $ed=@{}
    foreach($match in [regex]::Matches($markup,'x:Name="(\w+)"')){
        $key=$match.Groups[1].Value
        $ed[$key]=$window.FindName($key)
        if(-not $ed[$key]){throw "Editor control missing: $key"}
    }
    $ctx=@{Index=$null;Pick=(New-TGFEditorSelection);Drafts=@{};Worker=$null;Handle=$null;Ready=$false;Checks=@();Updating=$false;File=$null;Initial=$false}
    $areas=[ordered]@{profiles='Profile';tweaks='Tweaks';packages='Apps installieren';appPresets='App-Vorlagen';features='Windows-Features';removeApps='Apps entfernen';updates='Updates';selection='Meine Auswahl'}
    $ed.Section.ItemsSource=@(foreach($k in $areas.Keys){[pscustomobject]@{Id=$k;Label=(Get-EditorText $areas[$k])}})
    $ed.Platform.ItemsSource=@(
        [pscustomobject]@{Label=(Get-EditorText 'Alle Windows-Versionen');Build=0}
        [pscustomobject]@{Label='Windows 10 Pro · 22H2';Build=19045;Edition='Professional'}
        [pscustomobject]@{Label='Windows 10 Home · 22H2';Build=19045;Edition='Core'}
        [pscustomobject]@{Label='Windows 11 Pro · 24H2';Build=26100;Edition='Professional'}
        [pscustomobject]@{Label='Windows 11 Pro · 25H2';Build=26200;Edition='Professional'}
        [pscustomobject]@{Label='Windows 11 Home · 24H2';Build=26100;Edition='Core'}
        [pscustomobject]@{Label='Windows 11 Home · 25H2';Build=26200;Edition='Core'}
        [pscustomobject]@{Label='Windows 11 Enterprise LTSC 2024';Build=26100;Edition='EnterpriseS'}
    )
    $ed.Risk.ItemsSource=@(foreach($k in 'Alle Risiken','Safe','Fast','Experimental'){[pscustomobject]@{Id=$k;Label=(Get-EditorText $k)}})
    $ed.Platform.SelectedIndex=$ed.Section.SelectedIndex=$ed.Risk.SelectedIndex=0
    if($SelfTest){
        try{
            return @{Success=($ed.Platform.Items.Count -eq 8 -and $ed.Section.Items.Count -eq 8 -and $ed.Risk.Items.Count -eq 4 -and $ed.Json.AcceptsReturn -and $ed.Review -and $ed.Save)}
        }finally{$window.Close()}
    }
    function Show-EditorMessage([string]$text,[bool]$errorState=$false){
        $ed.Status.Foreground=if($errorState){'#FFC28F'}else{'#CDBAFF'}
        $ed.Status.Text=Get-EditorText $text
    }
    function Update-EditorTotals {
        $p=$ctx.Pick
        $total=$p.tweaks.Count+$p.packages.Count+$p.features.Count+$p.removeApps.Count+$p.updates.Count
        $ed.Summary.Text=if($en){"$total selected · $($p.tweaks.Count) tweaks · $($p.packages.Count) apps · $($p.removeApps.Count) removals"}
                         else{"$total ausgewählt · $($p.tweaks.Count) Tweaks · $($p.packages.Count) Apps · $($p.removeApps.Count) Entfernungen"}
        $issues=@(Get-TGFEditorIssues $ctx.Index $p $ed.Platform.SelectedItem -English:$en)
        $ed.Clear.IsEnabled=$total -gt 0
        $ed.Save.IsEnabled=$ed.Review.IsEnabled=$total -gt 0 -and -not $issues.Count -and [bool]$ed.Name.Text.Trim()
        $ed.ToText.IsEnabled=$ed.Save.IsEnabled
        if($issues.Count){Show-EditorMessage ($issues[0]+$(if($issues.Count -gt 1){" (+$($issues.Count-1))"})) $true}
        elseif($total -and !$ed.Name.Text.Trim()){Show-EditorMessage 'Bitte einen Plannamen eingeben.' $true}
        else{Show-EditorMessage 'Bereit. Es wurde nichts angewendet.'}
    }
    function Update-EditorSelectionButtons {
        $picked=@($ctx.Checks|Where-Object {$_.IsChecked -and $_.IsEnabled})
        $ed.Replace.IsEnabled=$ed.Select.IsEnabled=$picked.Count -gt 0
        $ed.Select.Content=(Get-EditorText 'Ergänzen')+" ($($picked.Count))"
    }
    function Show-EditorDetail {
        $row=$ed.Catalog.SelectedItem
        $ctx.Checks=@();$ed.Members.Children.Clear()
        $ed.Title.Text=$ed.Explanation.Text=$ed.Warning.Text=$ed.Details.Text=''
        $ed.ToggleAll.Visibility=$ed.Replace.Visibility='Collapsed';$ed.Select.IsEnabled=$false
        if(-not $row){$ed.Select.Content=Get-EditorText 'Auswählen';return}
        $d=$row.Data
        $ed.Title.Text=$row.Title
        $ed.Explanation.Text=$row.Description
        if($row.Kind -in 'profiles','appPresets'){
            $kind=if($row.Kind -eq 'profiles'){'tweaks'}else{'packages'}
            $ed.ToggleAll.Visibility=$ed.Replace.Visibility='Visible'
            $draftKey=$row.Kind+'/'+$row.Id
            if(-not $ctx.Drafts.ContainsKey($draftKey)){$ctx.Drafts[$draftKey]=@{}}
            $draft=$ctx.Drafts[$draftKey]
            $ed.Warning.Text=if($kind -eq 'packages'){Get-EditorText 'Auswahl ersetzen betrifft nur Installationen. Der App-Bestand auf dem Ziel-PC ist unbekannt.'}
                elseif($d.guided){Get-EditorText 'Geführtes Einsteigerprofil. Prüfe die Schritte vor der Auswahl.'}
                else{Get-EditorText 'Auswahl ersetzen betrifft nur die gewählten Tweaks. Apps und andere Bereiche bleiben erhalten.'}
            foreach($id in $d[$kind]){
                $member=$ctx.Index[$kind][$id]
                $check=[Windows.Controls.CheckBox]::new()
                $check.Foreground='White';$check.Margin='0,4,0,6';$check.Tag=$member
                $check.IsEnabled=$member.Allowed
                $check.IsChecked=$member.Allowed -and $draft.ContainsKey($id)
                $label=[Windows.Controls.TextBlock]::new()
                $label.TextWrapping='Wrap'
                $label.Text=$member.Title+'   ·   '+$id
                if(-not $member.Allowed){$label.Text+=[Environment]::NewLine+$member.Reason}
                elseif($ctx.Pick[$kind].ContainsKey($id)){$label.Text+='   ✓'}
                $check.Content=$label
                $check.ToolTip=if($member.Reason){$member.Reason}else{$member.Description}
                [Windows.Automation.AutomationProperties]::SetName($check,$member.Title)
                $check.Add_Click({
                    $current=$ed.Catalog.SelectedItem
                    $items=$ctx.Drafts[$current.Kind+'/'+$current.Id]
                    if($this.IsChecked){$items[$this.Tag.Id]=$true}else{$items.Remove($this.Tag.Id)}
                    Update-EditorSelectionButtons
                })
                $ctx.Checks+=$check
                $null=$ed.Members.Children.Add($check)
            }
            $ed.ToggleAll.IsEnabled=@($ctx.Checks|Where-Object IsEnabled).Count -gt 0
            Update-EditorSelectionButtons
            return
        }
        $ed.Select.IsEnabled=$row.Allowed -or $row.Selected
        $ed.Select.Content=if($row.Selected){Get-EditorText 'Aus dem Plan entfernen'}else{Get-EditorText 'Zum Plan hinzufügen'}
        $ed.Warning.Text=$row.Reason
        if($row.Kind -eq 'removeApps'){$ed.Warning.Text=Get-EditorText 'Merkt eine Deinstallation vor. Prüfe Bestand und Folgen auf dem Ziel-PC.'}
        if($row.Kind -eq 'updates'){$ed.Warning.Text=Get-EditorText 'Die Auswahl ersetzt die bisherige Update-Vorgabe.'}
        if($row.Kind -eq 'tweaks'){
            $t=if($en){$d.en}else{$d}
            $ed.Details.Text=@(
                $t.quality+'   ·   '+$row.Risk
                $t.reason
                if($t.notes){$t.notes}
                if($d.scope.Count){'Windows   ·   '+($d.scope -join ', ')}
                if($d.minBuild){'Build ≥ '+$d.minBuild}
                if($d.minWindows11Build){'Windows 11 ≥ '+$d.minWindows11Build}
                if($d.maxBuild){'Build ≤ '+$d.maxBuild}
                if($d.minRevision){'Revision ≥ '+$d.minRevision+'   ·   '+($d.revisionBuilds -join ', ')}
                if($d.editions.Count){$d.editions -join ', '}
                if($d.reboot){Get-EditorText 'Neustart möglicherweise erforderlich.'}
                ''
                $t.undo
                foreach($part in $d.targetValues){$part.target+' → '+$part.value+' ('+$part.kind+')'}
                if($d.source){'';$d.source}
            ) -join [Environment]::NewLine
        }else{$ed.Details.Text=@($row.Id,$d.source)|Where-Object {$_}|Out-String}
    }
    function Update-EditorTarget {
        $platform=$ed.Platform.SelectedItem
        foreach($row in $ctx.Index.tweaks.Values){
            $row.Allowed=$row.Data.selectable -and (Test-TGFEditorTarget $row.Data $platform)
            $row.Reason=if(-not $row.Data.selectable){if($en){$row.Data.en.omission}else{$row.Data.omission}}
                elseif(-not $row.Allowed){Get-EditorText 'Auf dem ausgewählten Windows-Ziel nicht verfügbar.'}else{''}
        }
    }
    function Show-EditorRows {
        if(-not $ctx.Ready -or $ctx.Updating){return}
        $ctx.Updating=$true
        try{
            $kind=$ed.Section.SelectedItem.Id
            $id=$ed.Catalog.SelectedItem.Id
            $query=$ed.Search.Text.Trim()
            $entries=if($kind -eq 'selection'){
                foreach($key in 'tweaks','packages','features','removeApps','updates'){
                    foreach($choice in $ctx.Pick[$key].Keys|Sort-Object){$ctx.Index[$key][$choice]}
                }
            }else{$ctx.Index[$kind].Values}
            $selected=$null
            $rows=@(foreach($row in $entries){
                if($query -and $row.Search.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
                if($kind -in 'profiles','tweaks' -and $ed.Group.SelectedIndex -gt 0 -and $row.Group -ne $ed.Group.SelectedItem.Id){continue}
                if($kind -eq 'tweaks'){
                    if($ed.Risk.SelectedIndex -gt 0 -and $row.Risk -ne $ed.Risk.SelectedItem.Id){continue}
                    if($ed.Ready.IsChecked -and -not $row.Allowed){continue}
                }
                $preset=$kind -in 'profiles','appPresets'
                $row.Selected=-not $preset -and $ctx.Pick[$row.Kind].ContainsKey($row.Id)
                if(-not $preset -and $kind -ne 'selection' -and $ed.SelectedOnly.IsChecked -and -not $row.Selected){continue}
                $prefix=if($row.Selected){'✓  '}elseif(-not $row.Allowed){'—  '}else{''}
                $row.Tag=$prefix+$row.Id
                if($row.Group){$row.Tag+='   ·   '+(Get-EditorText $row.Group)}
                if($row.Risk){$row.Tag+='   ·   '+$row.Risk}
                if($kind -eq 'selection'){$row.Tag+='   ·   '+(Get-EditorText $areas[$row.Kind])}
                if($row.Id -eq $id){$selected=$row}
                $row
            })
            if($kind -eq 'profiles'){$rows=@($rows|Sort-Object @{Expression={$_.Data.guided};Descending=$true},Title)}
            $ed.Count.Text=if($en){"$($rows.Count) results"}else{"$($rows.Count) Treffer"}
            $ed.Catalog.ItemsSource=$null;$ed.Catalog.ItemsSource=$rows
            if($selected){$ed.Catalog.SelectedItem=$selected}
            elseif($rows.Count){$ed.Catalog.SelectedIndex=0}
            if($ed.Catalog.SelectedItem){$ed.Catalog.ScrollIntoView($ed.Catalog.SelectedItem)}
        }finally{$ctx.Updating=$false}
        Show-EditorDetail
        Update-EditorTotals
    }
    function Set-EditorSection {
        if(-not $ctx.Ready){return}
        $ctx.Updating=$true
        try{
            $kind=$ed.Section.SelectedItem.Id
            $ed.Search.Text=''
            $ed.Ready.Visibility=$ed.Risk.Visibility=if($kind -eq 'tweaks'){'Visible'}else{'Collapsed'}
            $ed.Group.Visibility=if($kind -in 'profiles','tweaks'){'Visible'}else{'Collapsed'}
            $ed.SelectedOnly.Visibility=if($kind -in 'profiles','appPresets','selection'){'Collapsed'}else{'Visible'}
            if($kind -in 'profiles','tweaks'){
                $ed.Group.ItemsSource=@(
                    [pscustomobject]@{Id='';Label=(Get-EditorText 'Alle Bereiche')}
                    foreach($name in @($ctx.Index[$kind].Values|ForEach-Object {$_.Group}|Sort-Object -Unique)){
                        [pscustomobject]@{Id=$name;Label=(Get-EditorText $name)}
                    }
                )
                $ed.Group.SelectedIndex=0
            }
        }finally{$ctx.Updating=$false}
        Show-EditorRows
    }
    function Set-EditorPick([bool]$replace){
        $row=$ed.Catalog.SelectedItem
        if(-not $row){return}
        $next=$ctx.Pick.Clone()
        if($row.Kind -in 'profiles','appPresets'){
            $kind=if($row.Kind -eq 'profiles'){'tweaks'}else{'packages'}
            $added=@($ctx.Checks|Where-Object {$_.IsEnabled -and $_.IsChecked})
            if(-not $added.Count){return}
            $next[$kind]=if($replace){@{}}else{$ctx.Pick[$kind].Clone()}
            foreach($check in $added){$next[$kind][$check.Tag.Id]=$true}
        }else{
            $kind=$row.Kind
            $next[$kind]=$ctx.Pick[$kind].Clone()
            if($row.Selected){$next[$kind].Remove($row.Id);$ctx.Pick=$next;Show-EditorRows;return}
            if(-not $row.Allowed){return}
            if($kind -eq 'updates'){$next[$kind].Clear()}
            $next[$kind][$row.Id]=$true
        }
        $issues=@(Get-TGFEditorIssues $ctx.Index $next $ed.Platform.SelectedItem -English:$en)
        if($issues.Count){Show-EditorMessage $issues[0] $true;return}
        $ctx.Pick=$next
        Show-EditorRows
    }
    function Get-EditorJson {
        ConvertTo-TGFEditorJson $ed.Name.Text $ctx.Index $ctx.Pick $ed.Platform.SelectedItem -English:$en
    }
    function Set-EditorTransfer([bool]$open){
        $ed.Transfer.Visibility=if($open){'Visible'}else{'Collapsed'}
        $ed.Workspace.Visibility=if($open){'Collapsed'}else{'Visible'}
        $ed.Tools.IsEnabled=$ed.Actions.IsEnabled=$ed.Platform.IsEnabled=$ed.Plan.IsEnabled=-not $open
        if($open){$null=$ed.Json.Focus()}
    }
    function Import-EditorPlan([string]$text){
        $parsed=Read-TGFEditorSelection $text $ctx.Index $ed.Platform.SelectedItem -English:$en
        $ctx.Pick=$parsed.Selection
        $ctx.Drafts.Clear()
        $ed.Name.Text=$parsed.Name
        Set-EditorTransfer $false
        $ed.Section.SelectedIndex=$ed.Section.Items.Count-1
        $ed.Search.Text=''
        Show-EditorRows
        Show-EditorMessage 'Plan geladen. Es wurde nichts angewendet.'
    }
    function Save-EditorPlan([bool]$review){
        try{
            $text=Get-EditorJson
            $dialog=[Microsoft.Win32.SaveFileDialog]::new()
            $dialog.Filter='TGF Setup (*.json)|*.json';$dialog.DefaultExt='.json'
            $dialog.FileName='TGF-Setup-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json'
            if(-not $dialog.ShowDialog()){return}
            $path=Save-TGFEditorDocument $dialog.FileName $text
            Show-EditorMessage ((Get-EditorText 'Gespeichert')+'   ·   '+$path)
            if(-not $review){return}
            if($ReturnPlan){$ctx.File=$path;$window.Close();return}
            # Open only the installed TGF launcher. It requests elevation and starts in preview mode.
            $exe=Join-Path $appRoot 'TGF5.exe'
            Start-Process -FilePath $exe -ArgumentList ('-OpenPlan "'+$path+'"') -WorkingDirectory $appRoot -WindowStyle Hidden -ErrorAction Stop
        }catch{Show-EditorMessage $_.Exception.GetBaseException().Message $true}
    }
    $typing=[Windows.Threading.DispatcherTimer]::new()
    $typing.Interval=[TimeSpan]::FromMilliseconds(160)
    $typing.Add_Tick({$typing.Stop();Show-EditorRows})
    $ed.Search.Add_TextChanged({if(-not $ctx.Updating){$typing.Stop();$typing.Start()}})
    $ed.Platform.Add_SelectionChanged({if($ctx.Ready){Update-EditorTarget;Show-EditorRows}})
    $ed.Section.Add_SelectionChanged({Set-EditorSection})
    $ed.Catalog.Add_SelectionChanged({if(-not $ctx.Updating){Show-EditorDetail}})
    $ed.Group.Add_SelectionChanged({Show-EditorRows})
    $ed.Risk.Add_SelectionChanged({Show-EditorRows})
    $ed.Ready.Add_Click({Show-EditorRows})
    $ed.SelectedOnly.Add_Click({Show-EditorRows})
    $ed.Reset.Add_Click({
        $ctx.Updating=$true;$ed.Search.Text='';$ed.SelectedOnly.IsChecked=$ed.Ready.IsChecked=$false
        $ed.Group.SelectedIndex=$ed.Risk.SelectedIndex=0;$ctx.Updating=$false;Show-EditorRows
    })
    $ed.Select.Add_Click({Set-EditorPick $false})
    $ed.Replace.Add_Click({Set-EditorPick $true})
    $ed.ToggleAll.Add_Click({
        $row=$ed.Catalog.SelectedItem
        $draft=$ctx.Drafts[$row.Kind+'/'+$row.Id]
        $on=@($ctx.Checks|Where-Object {$_.IsEnabled -and -not $_.IsChecked}).Count -gt 0
        foreach($check in $ctx.Checks){
            if($check.IsEnabled){
                $check.IsChecked=$on
                if($on){$draft[$check.Tag.Id]=$true}else{$draft.Remove($check.Tag.Id)}
            }
        }
        Update-EditorSelectionButtons
    })
    $ed.Name.Add_TextChanged({if($ctx.Ready){Update-EditorTotals}})
    $ed.Plan.Add_Click({$ed.Section.SelectedIndex=$ed.Section.Items.Count-1;$ed.Search.Text='';Show-EditorRows})
    $ed.Clear.Add_Click({$ctx.Pick=New-TGFEditorSelection;$ctx.Drafts.Clear();Show-EditorRows})
    $ed.Save.Add_Click({Save-EditorPlan $false})
    $ed.Review.Add_Click({Save-EditorPlan $true})
    $ed.Open.Add_Click({
        $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='TGF Setup (*.json)|*.json'
        if(-not $dialog.ShowDialog()){return}
        try{Import-EditorPlan (Read-TGFSetupDocument $dialog.FileName).Text}
        catch{Show-EditorMessage $_.Exception.GetBaseException().Message $true}
    })
    $ed.Text.Add_Click({Set-EditorTransfer $true})
    $ed.Back.Add_Click({Set-EditorTransfer $false})
    $ed.ToText.Add_Click({
        try{$ed.Json.Text=Get-EditorJson;$ed.Json.SelectAll();$null=$ed.Json.Focus()}
        catch{Show-EditorMessage $_.Exception.GetBaseException().Message $true}
    })
    $ed.CopyText.Add_Click({
        try{if($ed.Json.Text){[Windows.Clipboard]::SetText($ed.Json.Text);Show-EditorMessage 'Text kopiert.'}}
        catch{Show-EditorMessage $_.Exception.Message $true}
    })
    $ed.FromText.Add_Click({
        try{Import-EditorPlan $ed.Json.Text}
        catch{Show-EditorMessage $_.Exception.GetBaseException().Message $true}
    })
    $ed.Tools.IsEnabled=$ed.Workspace.IsEnabled=$ed.Actions.IsEnabled=$ed.Platform.IsEnabled=$ed.Plan.IsEnabled=$false
    $loading=[Windows.Threading.DispatcherTimer]::new()
    $loading.Interval=[TimeSpan]::FromMilliseconds(125)
    $loading.Add_Tick({
        if(-not $ctx.Handle.IsCompleted){return}
        $loading.Stop()
        try{
            $result=$ctx.Worker.EndInvoke($ctx.Handle)
            if($ctx.Worker.HadErrors){throw $ctx.Worker.Streams.Error[0]}
            $ctx.Index=$result[$result.Count-1]
            if(-not $ctx.Index.profiles.Count -or -not $ctx.Index.tweaks.Count){throw 'Der Katalog ist unvollständig.'}
            Update-EditorTarget
            $ctx.Ready=$true
            $ed.Tools.IsEnabled=$ed.Workspace.IsEnabled=$ed.Actions.IsEnabled=$ed.Platform.IsEnabled=$ed.Plan.IsEnabled=$true
            Set-EditorSection
        }catch{Show-EditorMessage $_.Exception.GetBaseException().Message $true}
        finally{
            $ed.Busy.Visibility='Collapsed'
            $ctx.Worker.Dispose();$ctx.Worker=$null
        }
    })
    $window.Add_Loaded({
        if($ctx.Initial){return}
        $ctx.Initial=$true
        try{
            $ctx.Worker=[PowerShell]::Create()
            $null=$ctx.Worker.AddScript({
                param($core,$englishMode)
                $ErrorActionPreference='Stop'
                . (Join-Path $core 'TweakEngine.ps1') -ReadOnly
                . (Join-Path $core 'SetupPlan.ps1')
                . (Join-Path $core 'Configurator.ps1')
                New-TGFEditorIndex (Get-TGFConfiguratorCatalog) -English:$englishMode
            }).AddArgument($core).AddArgument($en)
            $ctx.Handle=$ctx.Worker.BeginInvoke();$loading.Start()
        }catch{
            if($ctx.Worker){$ctx.Worker.Dispose();$ctx.Worker=$null}
            $ed.Busy.Visibility='Collapsed';Show-EditorMessage $_.Exception.Message $true
        }
    })
    $window.Add_Closed({
        $loading.Stop();$typing.Stop()
        if($ctx.Worker){$ctx.Worker.Stop();$ctx.Worker.Dispose();$ctx.Worker=$null}
    })
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
    if($ReturnPlan -and $ctx.File){return $ctx.File}
}
