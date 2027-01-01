#Requires -Version 5.1
# The preview and the save both use the same JSON snapshot. No click in this
# dialog executes a tweak. Only current catalog IDs can be saved.
function Show-TGFProfileMigration {
    param([Parameter(Mandatory)]$Plan, $Owner, [switch]$English, [switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $markup = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
 xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Width="910" Height="665" MinWidth="610" MinHeight="460" WindowStartupLocation="CenterOwner"
 Background="#131218" Foreground="#F6F5FF" FontFamily="Segoe UI" FontSize="14">
 <Window.Resources>
  <Style TargetType="Button"><Setter Property="Background" Value="#342F43"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="15,8"/><Setter Property="Margin" Value="4"/><Setter Property="BorderThickness" Value="0"/></Style>
  <Style TargetType="RadioButton"><Setter Property="Foreground" Value="#F6F5FF"/><Setter Property="Margin" Value="4,5,12,5"/></Style>
  <Style TargetType="ListBoxItem"><Setter Property="Padding" Value="8,6"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/></Style>
 </Window.Resources>
 <Grid Margin="24,18">
  <Grid.RowDefinitions>
   <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
   <RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
  </Grid.RowDefinitions>
  <StackPanel>
   <TextBlock Text="TGF 5.0    /    PROFILE" Foreground="#FF924B" FontSize="12" FontWeight="Bold"/>
   <TextBlock x:Name="TitleText" FontSize="23" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" Margin="0,4"/>
   <TextBlock x:Name="Intro" Foreground="#CDCBD8" TextWrapping="Wrap" Margin="0,0,0,9"/>
  </StackPanel>
  <WrapPanel Grid.Row="1">
   <RadioButton x:Name="Current" GroupName="route"/>
   <RadioButton x:Name="Custom" GroupName="route"/>
  </WrapPanel>
  <DockPanel Grid.Row="2" Margin="0,7">
   <Button x:Name="Skip" DockPanel.Dock="Right"/>
   <Button x:Name="Next" DockPanel.Dock="Right"/>
   <TextBlock x:Name="Count" TextWrapping="Wrap" VerticalAlignment="Center" FontWeight="SemiBold" Foreground="#B4A0FF"/>
  </DockPanel>
  <ListBox x:Name="Rows" Grid.Row="3" Background="#201D29" BorderBrush="#454051" Foreground="#F6F5FF"
     ScrollViewer.HorizontalScrollBarVisibility="Disabled" VirtualizingPanel.IsVirtualizing="True" DisplayMemberPath="Label"/>
  <StackPanel x:Name="Edit" Grid.Row="4" Margin="0,10,0,0">
   <TextBlock x:Name="Hint" TextWrapping="Wrap" FontWeight="SemiBold" Margin="0,0,0,6"/>
   <ComboBox x:Name="Choice" DisplayMemberPath="Label" MinHeight="33" Padding="8,5" MaxDropDownHeight="260"/>
  </StackPanel>
  <DockPanel Grid.Row="5" Margin="0,12,0,0">
   <Button x:Name="Save" DockPanel.Dock="Right" Background="#6B35FF" IsDefault="True"/>
   <Button x:Name="Cancel" DockPanel.Dock="Right" IsCancel="True"/>
   <TextBlock x:Name="Status" VerticalAlignment="Center" Foreground="#FFD59E" TextWrapping="Wrap"/>
  </DockPanel>
 </Grid>
</Window>
'@
    $w = [Windows.Markup.XamlReader]::Parse($markup)
    if ($Owner) { $w.Owner=$Owner }
    $w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $w.MaxWidth=[Windows.SystemParameters]::WorkArea.Width
    $ui=@{}
    foreach ($key in 'TitleText','Intro','Current','Custom','Skip','Next','Count','Rows','Edit','Hint','Choice','Status','Save','Cancel') {
        $ui[$key]=$w.FindName($key)
    }
    $en=[bool]$English
    $w.Title = if($en){'Import an older TGF profile'}else{'Älteres TGF-Profil übernehmen'}
    $ui.TitleText.Text=$Plan.Name
    $ui.Intro.Text=if($en){'Several alpha IDs had more than one meaning. The current preset has different contents. Review it or choose the targets yourself. Saving creates a copy without applying changes.'}else{'Einige Alpha-Kennungen hatten mehrere Bedeutungen. Die heutige Vorlage ist anders zusammengestellt. Prüfe sie oder ordne die Ziele selbst zu. Speichern erstellt eine Kopie und ändert keine Einstellung.'}
    $ui.Current.Content=if($en){'Use current 5.0 preset'}else{'Heutige 5.0-Vorlage übernehmen'}
    $ui.Custom.Content=if($en){'Review original entries'}else{'Ursprüngliche Einträge prüfen'}
    $ui.Skip.Content=if($en){'Skip unresolved'}else{'Offene auslassen'}
    $ui.Next.Content=if($en){'Next unresolved'}else{'Nächster Konflikt'}
    $ui.Save.Content=if($en){'Save a copy'}else{'Kopie speichern'}
    $ui.Cancel.Content=if($en){'Cancel'}else{'Abbrechen'}
    $note=if($en){'Original file stays unchanged.'}else{'Die Originaldatei bleibt unverändert.'}
    $skipLabel=if($en){'Skip this entry'}else{'Eintrag auslassen'}
    $chooseLabel=if($en){'Choose a meaning'}else{'Bedeutung wählen'}
    $catalog=@(Get-TGFTweakCatalog)
    $index=@{};foreach ($t in $catalog){ $index[$t.Id]=$t }
    $label={
        param($item)
        $name=if($en){$item.Name}else{$item.NameDE}
        "$name   ·   $($item.Id)   ·   $($item.Risk)"
    }.GetNewClosure()
    $presetRows=@(if($Plan.Preset){foreach($id in $Plan.Preset.tweaks){[pscustomobject]@{Label=(& $label $index[$id])}}})
    $entries=@(foreach($item in $Plan.Items){
        $options=@(foreach($option in $item.Options){
            if(!$option.Blocked){[pscustomobject]@{Id=$option.Id;Label=(& $label $option)}}
        })
        $block=if($options.Count){''}elseif($en){' (blocked)'}else{' (gesperrt)'}
        $options+= [pscustomobject]@{Id='skip';Label=$skipLabel+$block}
        $selected=if($item.Ambiguous){$null}else{$options[0]}
        $display=if($selected){$selected.Label}else{$chooseLabel}
        [pscustomobject]@{Id=$item.Id; Options=$options; Value=$selected; Label=("$($item.Id)   →   "+$display)}
    })
    $state=@{Updating=$false;Result=$null}
    $count={
        $open=@($entries|Where-Object {!$_.Value}).Count
        $skipped=@($entries|Where-Object {$_.Value.Id -eq 'skip'}).Count
        $keep=$entries.Count-$open-$skipped
        $use=$ui.Current.IsChecked -eq $true
        $ui.Count.Text=if($use){
            if($en){"Current preset · $($presetRows.Count) entries instead of $($entries.Count)"}else{"Aktuelle Vorlage · $($presetRows.Count) statt $($entries.Count) Einträge"}
        }elseif($en){"$keep selected · $open unresolved · $skipped skipped"}else{"$keep ausgewählt · $open offen · $skipped ausgelassen"}
        $ui.Save.IsEnabled=($use -or ($open -eq 0 -and $keep -gt 0))
        $ui.Next.IsEnabled=$ui.Skip.IsEnabled=(!$use -and $open -gt 0)
        $ui.Status.Text=$note
    }.GetNewClosure()
    $focus={
        $next=$entries|Where-Object {!$_.Value}|Select-Object -First 1
        if($next){$ui.Rows.SelectedItem=$next;$ui.Rows.ScrollIntoView($next)}
    }.GetNewClosure()
    $edit={
        if($state.Updating -or $ui.Current.IsChecked){return}
        $row=$ui.Rows.SelectedItem
        $state.Updating=$true
        try{
            $ui.Choice.ItemsSource=$row.Options
            $ui.Choice.SelectedItem=$row.Value
            $ui.Hint.Text="$($row.Id)   ·   $chooseLabel"
            [Windows.Automation.AutomationProperties]::SetName($ui.Choice,$ui.Hint.Text)
        }finally{$state.Updating=$false}
    }.GetNewClosure()
    $refresh={
        $use=$ui.Current.IsChecked -eq $true
        $state.Updating=$true
        try{
            if($use){$ui.Edit.Visibility='Collapsed';$ui.Rows.ItemsSource=$presetRows}
            else{$ui.Edit.Visibility='Visible';$ui.Rows.ItemsSource=$entries}
            foreach($key in 'Next','Skip'){$ui[$key].Visibility=$(if($use){'Collapsed'}else{'Visible'})}
            $ui.Rows.SelectedIndex=0
        }finally{$state.Updating=$false}
        if(!$use){& $focus; & $edit}
        & $count
    }.GetNewClosure()
    $ui.Rows.Add_SelectionChanged($edit)
    $ui.Choice.Add_SelectionChanged({
        $row=$ui.Rows.SelectedItem
        if($state.Updating -or !$row -or !$ui.Choice.SelectedItem -or $ui.Current.IsChecked){return}
        $state.Updating=$true
        try{
            $row.Value=$ui.Choice.SelectedItem
            $row.Label="$($row.Id)   →   $($row.Value.Label)"
            $ui.Rows.Items.Refresh()
            $ui.Rows.SelectedItem=$row
        }finally{$state.Updating=$false}
        & $count
    }.GetNewClosure())
    $ui.Next.Add_Click($focus)
    $ui.Skip.Add_Click({
        $state.Updating=$true
        try {
            foreach($row in $entries){
                if(!$row.Value){$row.Value=$row.Options[-1];$row.Label="$($row.Id)   →   $($row.Value.Label)"}
            }
            $ui.Rows.Items.Refresh()
        }finally{$state.Updating=$false}
        & $edit; & $count
    }.GetNewClosure())
    $ui.Save.Add_Click({
        $use=$ui.Current.IsChecked -eq $true
        $choices=@{}
        if(!$use){foreach($row in $entries){$choices[$row.Id]=$row.Value.Id}}
        try{
            $null=Resolve-TGFImportPlan -Plan $Plan -Catalog $catalog -UseCurrentPreset:$use -Choices $choices
            $state.Result=@{UseCurrentPreset=$use;MigrationChoices=$choices}
            if(!$SelfTest){$w.DialogResult=$true}
        }catch{$ui.Status.Text=$_.Exception.Message}
    }.GetNewClosure())
    $ui.Current.IsChecked=($null -ne $Plan.Preset)
    $ui.Custom.IsChecked=!$ui.Current.IsChecked
    if(!$Plan.Preset){$ui.Current.Visibility='Collapsed'}
    $ui.Current.Add_Checked($refresh);$ui.Custom.Add_Checked($refresh)
    & $refresh
    if($SelfTest){
        try {
            if ($Plan.Preset -and $ui.Rows.Items.Count -ne $Plan.Preset.tweaks.Count){throw 'Preset preview missing'}
            $ui.Custom.IsChecked=$true
            if ($Plan.Ambiguous.Count -and $ui.Save.IsEnabled){throw 'Unresolved choices were accepted'}
            if ($Plan.Ambiguous.Count){
                $ui.Next.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
                $ui.Choice.SelectedIndex=0
                $ui.Skip.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
            }
            if($Plan.Preset){$ui.Current.IsChecked=$true}
            if(!$ui.Save.IsEnabled){throw 'No selection'}
            $ui.Save.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
            if(!$state.Result){throw ('Save check failed: '+$ui.Status.Text)}
            return $state.Result
        } finally { $w.Close() }
    }
    if ($w.ShowDialog() -eq $true) {return $state.Result}
}
