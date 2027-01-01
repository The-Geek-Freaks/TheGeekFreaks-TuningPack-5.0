#Requires -Version 5.1
function Show-TGFHardwareDoctor {
    [CmdletBinding()]
    param($Owner, [switch]$SelfTest, [string]$FirmwareId='')
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\HardwareDoctor.ps1'
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Hardware Doctor" Width="1080" Height="720" MinWidth="850" MinHeight="580" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#392551"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,8"/><Setter Property="Margin" Value="0,0,8,0"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    GAMING &amp; GERÄTE" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Hardware Doctor" FontSize="26" FontWeight="Bold"/><TextBlock Text="CPU, Arbeitsspeicher, Grafik und Datenträger · schreibgeschützte Momentaufnahme" Foreground="#BCBBD1" Margin="0,4,0,16"/></StackPanel>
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
<Border Grid.Column="1" Background="#201F29" Margin="14,0,0,0" Padding="18" CornerRadius="8"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock Text="Einzelheiten" FontSize="18" FontWeight="SemiBold"/><TextBlock x:Name="Details" Text="Eine Prüfung auswählen, um Einzelheiten zu sehen." TextWrapping="Wrap" Margin="0,12,0,14" Foreground="#D7D5E4"/></StackPanel></ScrollViewer></Border></Grid>
<DockPanel Grid.Row="2" Margin="0,14,0,0"><CheckBox x:Name="Firmware" VerticalAlignment="Center" Foreground="#EBE5FF" DockPanel.Dock="Left" Margin="0,0,20,0" Content="BIOS / UEFI"/><Button x:Name="Refresh" Content="Erneut prüfen" DockPanel.Dock="Right"/><TextBlock x:Name="Status" VerticalAlignment="Center" Foreground="#BCBBD1" Text="Bereit"/></DockPanel></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml))
    try { $window=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }
    if ($Owner) { $window.Owner=$Owner }
    $window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $ui=@{}; foreach($name in @('Items','Details','Refresh','Status','Firmware')) { $ui[$name]=$window.FindName($name) }
    $english=('TgfLanguage' -as [type]) -and [TgfLanguage]::English
    $ui.Firmware.IsChecked=[bool]$FirmwareId
    $ui.Firmware.ToolTip=if($english){'Show 15 firmware checks and device details'}else{'15 Firmware-Prüfungen und Geräteinformationen anzeigen'}
    if ($SelfTest) {
        $ui.Items.ItemsSource=@([pscustomobject]@{Section='CPU';Title='Test';Status='Info';Value='Bereit';Detail='Prüfung'})
        if ($ui.Items.Items.Count -ne 1) { throw 'Hardware-Ansicht konnte Testdaten nicht anzeigen.' }
        return @{Success=$true;Rows=$ui.Items.Items.Count}
    }
    $state=[hashtable]::Synchronized(@{PowerShell=$null;Async=$null})
    $timer=New-Object Windows.Threading.DispatcherTimer; $timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $start={
        if ($state.PowerShell) { return }
        $ui.Refresh.IsEnabled=$ui.Firmware.IsEnabled=$false
        $ui.Status.Text=if($english){'Reading hardware information…'}else{'Hardwaredaten werden gelesen …'}
        $ps=[PowerShell]::Create()
        $null=$ps.AddScript({
            param($core,$firmware,$english)
            . $core
            $data=@(Get-TGFHardwareDoctor)
            if($firmware){
                . (Join-Path (Split-Path $core -Parent) 'FirmwareFacts.ps1')
                Get-TGFFirmwareFacts -HardwareRows $data -English:$english
            }else{$data}
        }).AddArgument($core).AddArgument([bool]$ui.Firmware.IsChecked).AddArgument($english)
        $state.PowerShell=$ps; $state.Async=$ps.BeginInvoke(); $timer.Start()
    }.GetNewClosure()
    $timer.Add_Tick({
        if (-not $state.Async -or -not $state.Async.IsCompleted) {return}; $timer.Stop()
        try { $data=@($state.PowerShell.EndInvoke($state.Async)); if ($state.PowerShell.Streams.Error.Count) {throw $state.PowerShell.Streams.Error[0]}; $ui.Items.ItemsSource=$data
            $ui.Details.Text=''
            if ($data.Count) {
                $selected=@($data|Where-Object {$FirmwareId -and $_.Id -ceq $FirmwareId})
                $ui.Items.SelectedItem=if($selected.Count -eq 1){$selected[0]}else{$data[0]}
                $ui.Items.ScrollIntoView($ui.Items.SelectedItem)
            }
            $template='Prüfung abgeschlossen · {0} Einträge'; $ui.Status.Text=($(if('TgfLanguage' -as [type]){[TgfLanguage]::Text($template)}else{$template}) -f $data.Count) }
        catch { $ui.Status.Text='Hardwaredaten konnten nicht vollständig gelesen werden.' }
        finally { $state.PowerShell.Dispose(); $state.PowerShell=$null; $state.Async=$null; $ui.Refresh.IsEnabled=$ui.Firmware.IsEnabled=$true }
    }.GetNewClosure())
    $ui.Items.Add_SelectionChanged({$row=$ui.Items.SelectedItem; if($row){$ui.Details.Text="$($row.Title)`n$($row.Value)`n`n$($row.Detail)"}}.GetNewClosure())
    $ui.Firmware.Add_Click({& $start}.GetNewClosure())
    $ui.Refresh.Add_Click({& $start}.GetNewClosure())
    $window.Add_ContentRendered({& $start}.GetNewClosure())
    $window.Add_Closed({$timer.Stop();if($state.PowerShell){$state.PowerShell.Stop();$state.PowerShell.Dispose()}}.GetNewClosure())
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
