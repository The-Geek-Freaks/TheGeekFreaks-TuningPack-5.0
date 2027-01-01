#Requires -Version 5.1
function Show-TGFDisplayLab {
    [CmdletBinding()]
    param($Owner, [switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\DisplayLab.ps1'
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Display Lab" Width="1080" Height="720" MinWidth="850" MinHeight="580" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#392551"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,8"/><Setter Property="Margin" Value="0,0,8,0"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    GAMING &amp; GERÄTE" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Display Lab" FontSize="26" FontWeight="Bold"/><TextBlock Text="Monitore, Grafikmodi und Shader-Caches · schreibgeschützte Übersicht" Foreground="#BCBBD1" Margin="0,4,0,16"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><DataGrid x:Name="Items" Background="#201F29" Foreground="#F6F5FB" BorderBrush="#3B3848" HeadersVisibility="Column" AutoGenerateColumns="False" CanUserAddRows="False" CanUserDeleteRows="False" IsReadOnly="True" RowHeight="32" AlternatingRowBackground="#262530" RowBackground="#201F29" SelectionMode="Single" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="#323143">
<DataGrid.Resources>
<Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#2C2938"/><Setter Property="Foreground" Value="#CDC9DF"/><Setter Property="Padding" Value="7,8"/></Style>
<Style TargetType="DataGridCell"><Setter Property="BorderThickness" Value="0"/><Setter Property="Foreground" Value="#F4F3FC"/><Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="Background" Value="#473565"/></Trigger></Style.Triggers></Style>
<Style x:Key="Entry" TargetType="TextBlock"><Setter Property="VerticalAlignment" Value="Center"/><Setter Property="TextTrimming" Value="CharacterEllipsis"/><Setter Property="Margin" Value="7,0"/><Setter Property="FontSize" Value="13"/></Style>
<Style x:Key="State" TargetType="TextBlock" BasedOn="{StaticResource Entry}"><Style.Triggers>
<DataTrigger Binding="{Binding Status}" Value="Check"><Setter Property="Foreground" Value="#F3BE6F"/></DataTrigger>
<DataTrigger Binding="{Binding Status}" Value="OK"><Setter Property="Foreground" Value="#6BE7BB"/></DataTrigger>
</Style.Triggers></Style>
</DataGrid.Resources>
<DataGrid.Columns>
<DataGridTextColumn Header="Bereich" Width="105" Binding="{Binding Section}" ElementStyle="{StaticResource Entry}"/>
<DataGridTextColumn Header="Prüfung" Width="188" Binding="{Binding Title}" ElementStyle="{StaticResource Entry}"/>
<DataGridTextColumn Header="Status" Width="80" Binding="{Binding Status}" ElementStyle="{StaticResource State}"/>
<DataGridTextColumn Header="Wert" Width="*" Binding="{Binding Value}" ElementStyle="{StaticResource Entry}"/>
</DataGrid.Columns></DataGrid>
<Border Grid.Column="1" Background="#201F29" Margin="14,0,0,0" Padding="18" CornerRadius="8"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock Text="Einzelheiten" FontSize="18" FontWeight="SemiBold"/><ScrollViewer MaxHeight="360" VerticalScrollBarVisibility="Auto"><TextBlock x:Name="Details" Text="Eine Prüfung auswählen, um Einzelheiten zu sehen." TextWrapping="Wrap" Margin="0,12,0,14" Foreground="#D7D5E4"/></ScrollViewer><Button x:Name="Settings" Content="Windows-Einstellungen öffnen" HorizontalAlignment="Left" IsEnabled="False"/></StackPanel></ScrollViewer></Border></Grid>
<DockPanel Grid.Row="2" Margin="0,14,0,0"><Button x:Name="Refresh" Content="Erneut prüfen" DockPanel.Dock="Right"/><TextBlock x:Name="Status" VerticalAlignment="Center" Foreground="#BCBBD1" Text="Bereit"/></DockPanel></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml))
    try { $window=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }
    if ($Owner) { $window.Owner=$Owner }
    $window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $ui=@{}; foreach($name in @('Items','Details','Refresh','Status','Settings')) { $ui[$name]=$window.FindName($name) }
    if ($SelfTest) {
        $ui.Items.ItemsSource=@([pscustomobject]@{Section='CPU';Title='Test';Status='Info';Value='Bereit';Detail='Prüfung';SettingsUri='ms-settings:display'})
        if ($ui.Items.Items.Count -ne 1) { throw 'Display-Ansicht konnte Testdaten nicht anzeigen.' }
        return @{Success=$true;Rows=$ui.Items.Items.Count}
    }
    $state=[hashtable]::Synchronized(@{PowerShell=$null;Async=$null})
    $timer=New-Object Windows.Threading.DispatcherTimer; $timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $start={
        if ($state.PowerShell) { return }
        $ui.Refresh.IsEnabled=$false; $ui.Status.Text='Anzeigedaten werden gelesen …'
        $ps=[PowerShell]::Create(); $null=$ps.AddScript('param($core) . $core; Get-TGFDisplayLab').AddArgument($core)
        $state.PowerShell=$ps; $state.Async=$ps.BeginInvoke(); $timer.Start()
    }.GetNewClosure()
    $timer.Add_Tick({
        if (-not $state.Async -or -not $state.Async.IsCompleted) {return}; $timer.Stop()
        try { $data=@($state.PowerShell.EndInvoke($state.Async)); if ($state.PowerShell.Streams.Error.Count) {throw $state.PowerShell.Streams.Error[0]}; $ui.Items.ItemsSource=$data; if ($data.Count) { $ui.Items.SelectedIndex=0 }; $template='Prüfung abgeschlossen · {0} Einträge'; $ui.Status.Text=($(if('TgfLanguage' -as [type]){[TgfLanguage]::Text($template)}else{$template}) -f $data.Count) }
        catch { $ui.Status.Text='Anzeigedaten konnten nicht vollständig gelesen werden.' }
        finally { $state.PowerShell.Dispose(); $state.PowerShell=$null; $state.Async=$null; $ui.Refresh.IsEnabled=$true }
    }.GetNewClosure())
    $ui.Items.Add_SelectionChanged({$row=$ui.Items.SelectedItem; if($row){$ui.Details.Text="$($row.Title)`n$($row.Value)`n`n$($row.Detail)"; $ui.Settings.IsEnabled=(@('ms-settings:display','ms-settings:display-advanced','ms-settings:display-advancedgraphics') -contains [string]$row.SettingsUri)}}.GetNewClosure())
    $ui.Settings.Add_Click({$uri=[string]$ui.Items.SelectedItem.SettingsUri; if(@('ms-settings:display','ms-settings:display-advanced','ms-settings:display-advancedgraphics') -contains $uri){try{Start-Process $uri -ErrorAction Stop}catch{$ui.Status.Text='Einstellungen konnten nicht geöffnet werden.'}}}.GetNewClosure())
    $ui.Refresh.Add_Click({& $start}.GetNewClosure())
    $window.Add_ContentRendered({& $start}.GetNewClosure())
    $window.Add_Closed({$timer.Stop();if($state.PowerShell){$state.PowerShell.Stop();$state.PowerShell.Dispose()}}.GetNewClosure())
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
