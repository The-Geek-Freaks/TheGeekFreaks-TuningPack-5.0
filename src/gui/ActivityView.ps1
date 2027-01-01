#Requires -Version 5.1
. (Join-Path $PSScriptRoot '..\core\JournalSchema.ps1')
function Show-TGFActivity {
    param($Owner,[switch]$SelfTest,[string]$Language='')
    Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
    $en=if($Language){$Language -eq 'en'}else{(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)}
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
 Width="940" Height="630" Background="#15141D" Foreground="#F6F5FB" WindowStartupLocation="CenterOwner" FontFamily="Segoe UI" FontSize="14">
 <Grid Margin="24">
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <StackPanel><TextBlock Text="TGF 5.0.2" Foreground="#FF8A61" FontSize="12" FontWeight="Bold"/>
   <TextBlock Name="Heading" FontWeight="SemiBold" FontSize="26"/>
   <TextBlock Name="Info" TextWrapping="Wrap" Foreground="#C5C2D2" Margin="0,6,0,14"/>
  </StackPanel>
  <WrapPanel Grid.Row="1" Margin="0,0,0,12">
   <ComboBox Name="Group" Width="170" Padding="8" Margin="0,0,8,6" DisplayMemberPath="Label"/>
   <ComboBox Name="Action" Width="135" Padding="8" Margin="0,0,8,6"/>
   <ComboBox Name="Outcome" Width="135" Padding="8" Margin="0,0,8,6"/>
   <TextBox Name="Search" MinWidth="178" Padding="8" Margin="0,0,8,6" Background="#282632" Foreground="White"/>
   <Button Name="Reload" Padding="14,6" Margin="0,0,0,6" Foreground="White" Background="#6537C9"/>
  </WrapPanel>
  <DataGrid Name="Rows" Grid.Row="2" IsReadOnly="True" CanUserAddRows="False" CanUserDeleteRows="False" SelectionMode="Single"
   AutoGenerateColumns="False" RowHeight="34" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="#373445" HeadersVisibility="Column"
   Background="#191823" RowBackground="#242230" AlternatingRowBackground="#201E2C" Foreground="White" BorderThickness="0">
   <DataGrid.Columns>
    <DataGridTextColumn Binding="{Binding When}" Width="160"/>
    <DataGridTextColumn Binding="{Binding Category}" Width="125"/>
    <DataGridTextColumn Binding="{Binding Operation}" Width="105"/>
    <DataGridTextColumn Binding="{Binding Title}" Width="*" MinWidth="130"/>
    <DataGridTextColumn Binding="{Binding Outcome}" Width="112"/>
    <DataGridTextColumn Binding="{Binding Count}" Width="75"/>
   </DataGrid.Columns>
  </DataGrid>
  <StackPanel Grid.Row="3" Margin="0,14,0,0">
   <TextBlock Name="Status" Foreground="#BDA8FF" FontWeight="SemiBold"/>
   <TextBox Name="Details" TextWrapping="Wrap" Height="64" VerticalScrollBarVisibility="Auto" IsReadOnly="True" Background="Transparent" Foreground="#DFDDE7" BorderThickness="0" Margin="0,6,0,0"/>
  </StackPanel>
 </Grid>
</Window>
'@
    $w=[Windows.Markup.XamlReader]::Parse($xaml)
    if($Owner){$w.Owner=$Owner}
    $w.MaxWidth=[Windows.SystemParameters]::WorkArea.Width;$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $ui=@{};foreach($n in 'Heading','Info','Group','Action','Outcome','Search','Reload','Rows','Status','Details'){$ui[$n]=$w.FindName($n)}
    $ui.Heading.Text=if($en){'Activity history'}else{'Änderungsjournal'}
    $w.Title=$ui.Heading.Text
    $ui.Info.Text=if($en){'Local history. Select an entry for its ID and session. A profile summary and its individual changes appear separately.'}else{'Lokaler Verlauf. Wähle einen Eintrag für Kennung und Sitzung. Für Profile erscheinen Zusammenfassung und einzelne Änderungen getrennt.'}
    $ui.Reload.Content=if($en){'Refresh'}else{'Aktualisieren'}
    $headers=if($en){'Local time','Type','Action','Entry','Result','Count'}else{'Ortszeit','Typ','Aktion','Eintrag','Ergebnis','Anzahl'}
    for($i=0;$i -lt $headers.Count;$i++){$ui.Rows.Columns[$i].Header=$headers[$i]}
    $ui.Search.ToolTip=if($en){'Find an ID, message or session'}else{'Kennung, Meldung oder Sitzung suchen'}
    foreach($n in 'Group','Action','Outcome','Search'){
        $tip=switch($n){'Group'{$headers[1]} 'Action'{$headers[2]} 'Outcome'{$headers[4]} 'Search'{$ui.Search.ToolTip}}
        [Windows.Automation.AutomationProperties]::SetName($ui[$n],$tip)
    }
    $types=@('','Tweak','Profile','SmartOpt','NIC','HardcoreNIC','Bonding','Plugin','Invalid')
    $labels=if($en){'All types','Tweak','Profile','Smart','Adapter','10 GbE','NIC team','Plugin','Unreadable'}else{'Alle Typen','Tweak','Profil','Smart','Adapter','10 GbE','Netzverbund','Plugin','Unlesbar'}
    $actions=@('','Apply','Undo','Probe')
    $ui.Group.ItemsSource=@(for($i=0;$i -lt $types.Count;$i++){[pscustomobject]@{Id=$types[$i];Label=$labels[$i]}})
    $ui.Action.ItemsSource=if($en){'All actions','Apply','Undo','Check'}else{'Alle Aktionen','Anwenden','Rücknahme','Prüfen'}
    $ui.Outcome.ItemsSource=if($en){'All results','Successful','Failed'}else{'Alle Ergebnisse','Erfolgreich','Fehler'}
    $state=@{Data=@()}
    $filter={
        $q=$ui.Search.Text.Trim()
        $visible=@(foreach($row in $state.Data){
            if($ui.Group.SelectedIndex -gt 0 -and $row.Type -ne $ui.Group.SelectedItem.Id){continue}
            if($ui.Action.SelectedIndex -gt 0 -and $row.Action -ne $actions[$ui.Action.SelectedIndex]){continue}
            if($ui.Outcome.SelectedIndex -gt 0 -and $row.Success -ne ($ui.Outcome.SelectedIndex -eq 1)){continue}
            if($q -and "$($row.Id) $($row.Message) $($row.SessionId)".IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
            $typeIndex=[array]::IndexOf($types,$row.Type)
            $actionIndex=[array]::IndexOf($actions,$row.Action)
            [pscustomobject]@{
                When=if($row.Type -eq 'Invalid'){'—'}else{$row.Timestamp.ToString('yyyy-MM-dd HH:mm:ss')}
                Category=if($typeIndex -gt 0){$labels[$typeIndex]}else{$row.Type}
                Operation=if($actionIndex -gt 0){$ui.Action.Items[$actionIndex]}else{'—'}
                Title=$row.Id;Count=$row.Count;Outcome=$ui.Outcome.Items[$(if($row.Success){1}else{2})]
                Detail=(@($row.Id,$row.SessionId,$row.Message)|Where-Object {$_}) -join '   ·   '
            }
        })
        $ui.Rows.ItemsSource=$visible
        $ui.Details.Text=''
        $ui.Status.Text=if($en){"$($visible.Count) of $($state.Data.Count) entries"}else{"$($visible.Count) von $($state.Data.Count) Einträgen"}
        if($visible.Count){$ui.Rows.SelectedIndex=0}
    }
    $load={
        try{$state.Data=@(Get-TGFJournalEntries -ErrorAction Stop); & $filter}
        catch{$state.Data=@(); & $filter;$ui.Status.Text=$_.Exception.Message}
    }
    foreach($n in 'Group','Action','Outcome'){$ui[$n].SelectedIndex=0;$ui[$n].Add_SelectionChanged($filter)}
    $ui.Search.Add_TextChanged($filter)
    $ui.Reload.Add_Click($load)
    $ui.Rows.Add_SelectionChanged({$ui.Details.Text=[string]$ui.Rows.SelectedItem.Detail})
    if($SelfTest){
        try {
            $state.Data=@([pscustomobject]@{Type='NIC';Id='adapter';Success=$true;Timestamp=Get-Date;Action='Apply';Count=1})
            & $filter
            if($ui.Rows.Items.Count -ne 1){throw 'Missing activity'}
            $ui.Group.SelectedIndex=1
            if($ui.Rows.Items.Count){throw 'Filter failed'}
            $ui.Group.SelectedIndex=4
            if($ui.Rows.Items.Count -ne 1){throw 'NIC filter failed'}
            return @{Success=$true}
        }finally{$w.Close()}
    }
    & $load
    if('TgfToolHost' -as [type]){[void][TgfToolHost]::Show($w)}else{[void]$w.ShowDialog()}
}
