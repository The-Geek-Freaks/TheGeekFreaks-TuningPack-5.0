#Requires -Version 5.1
function ConvertTo-TGFDiagnosticDisplayRow {
    param($Row)
    $display=$Row.PSObject.Copy()
    if(-not ('TgfLanguage' -as [type]) -or -not [TgfLanguage]::English){return $display}
    $sections=@('System','Speicher','Energie','Autostart','Geräte','Grafik','Netzwerk')
    $titles=@('Windows','Arbeitsspeicher','Windows and memory','Freier Speicher auf Systemlaufwerk','Aktiver Energiesparplan','Ausstehender Neustart','Autostart-Einträge','Geräte mit Fehlern','Deaktivierte Geräte','Grafiktreiber','Zustand des Systemvolumes','IPv4-Standardroute','IPv4-MTU','DNS-Konfiguration','Bildwiederholrate')
    $details=@('Von Windows gemeldetes Betriebssystem.','Aktuell verfügbarer Arbeitsspeicher. Windows verwendet freien Speicher auch als Cache.','Freier Speicher auf dem Windows-Systemlaufwerk.','Aktiver Energiesparplan laut Windows.','Windows-Update, Komponentenwartung und vorgemerkte Dateioperationen werden geprüft. Die Anzeige allein belegt keine akute Störung.','Von Windows gemeldete Einträge. Weitere Autostart-Mechanismen sind möglich.','Keine betroffenen angeschlossenen Geräte gemeldet.','Code 22 kennzeichnet deaktivierte Geräte. Die Diagnose zählt sie getrennt und aktiviert keine Geräte.','Von Windows gemeldete Treiberversion.','Von Windows gemeldeter Volume-Zustand. Dies ist keine vollständige Laufwerksdiagnose.','Standardroute über einen physischen Netzwerkadapter.','Die Standardroute nutzt einen virtuellen Adapter oder Tunnel. Das kann zu einer VPN-Verbindung gehören.','MTU der gewählten Schnittstelle laut Windows.','Windows meldet keine MTU.','IPv4-Schnittstellenkonfiguration. Richtlinien, VPN oder verschlüsseltes DNS können die tatsächliche Auflösung beeinflussen.','Von Windows für den Grafikmodus gemeldeter Wert. Mehrere Monitore können abweichen.')
    if($Row.Section -cin $sections){$display.Section=[TgfLanguage]::Text([string]$Row.Section)}
    if($Row.Title -cin $titles){$display.Title=[TgfLanguage]::Text([string]$Row.Title)}
    if($Row.Detail -cin $details){$display.Detail=[TgfLanguage]::Text([string]$Row.Detail)}
    return $display
}
function Show-TGFDiagnosticsView {
    [CmdletBinding()]
    param($Owner, [switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $core = Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
    $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Systemdiagnose" Width="1050" Height="720" MinWidth="850" MinHeight="600" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#392551"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,8"/><Setter Property="Margin" Value="0,0,8,0"/></Style><Style TargetType="TextBox"><Setter Property="Padding" Value="8"/><Setter Property="Background" Value="#262530"/><Setter Property="Foreground" Value="White"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.1    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Systemdiagnose" FontSize="26" FontWeight="Bold"/><TextBlock Text="Windows-Zustand prüfen und Netzwerk gezielt messen" Foreground="#BCBBD1" Margin="0,4,0,16"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<DataGrid x:Name="Items" Background="#201F29" Foreground="#F6F5FB" BorderBrush="#3B3848" HeadersVisibility="Column" AutoGenerateColumns="False" CanUserAddRows="False" CanUserDeleteRows="False" IsReadOnly="True" RowHeight="32" AlternatingRowBackground="#262530" RowBackground="#201F29" SelectionMode="Single" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="#323143">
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
<Border Grid.Column="1" Background="#201F29" Margin="14,0,0,0" Padding="18" CornerRadius="8"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock Text="Einzelheiten" FontSize="18" FontWeight="SemiBold"/><TextBlock x:Name="Details" Text="Eine Prüfung auswählen, um Einzelheiten zu sehen." TextWrapping="Wrap" Margin="0,12,0,14" Foreground="#D7D5E4"/><Button x:Name="Settings" Content="Windows-Einstellungen öffnen" HorizontalAlignment="Left" IsEnabled="False"/></StackPanel></ScrollViewer></Border></Grid>
<Border Grid.Row="2" Background="#201F29" CornerRadius="8" Margin="0,16,0,0" Padding="16"><StackPanel><TextBlock Text="Netzwerk messen" FontSize="18" FontWeight="SemiBold"/><TextBlock Text="Sendet erst nach deinem Start ICMP-Pakete an das angegebene Ziel. Kein Durchsatztest." Foreground="#BCBBD1" Margin="0,5,0,10" TextWrapping="Wrap"/><DockPanel><Button x:Name="Ping" Content="Messung starten" DockPanel.Dock="Right" Margin="10,0,0,0"/><ComboBox x:Name="Count" Width="72" DockPanel.Dock="Right" Margin="10,0,0,0" SelectedIndex="1"><ComboBoxItem Content="5"/><ComboBoxItem Content="10"/><ComboBoxItem Content="20"/><ComboBoxItem Content="40"/></ComboBox><TextBox x:Name="Target" ToolTip="Hostname oder IP-Adresse"/></DockPanel><TextBlock Text="Ziel eingeben, z. B. einen eigenen Router oder Server" Foreground="#BCBBD1" FontSize="12" Margin="0,5,0,0"/><TextBlock x:Name="NetworkResult" Text="Noch keine Messung gestartet." TextWrapping="Wrap" Margin="0,10,0,0"/></StackPanel></Border>
<TextBlock x:Name="Dpc" Grid.Row="3" Text="DPC/ISR-Momentaufnahme wird geprüft …" Foreground="#BCBBD1" TextWrapping="Wrap" Margin="0,14,0,0"/><DockPanel Grid.Row="4" Margin="0,14,0,0"><Button x:Name="Refresh" Content="Erneut prüfen" DockPanel.Dock="Right"/><TextBlock x:Name="Status" VerticalAlignment="Center" Foreground="#BCBBD1" Text="Bereit"/></DockPanel></Grid></Window>
'@
    $reader=[System.Xml.XmlReader]::Create([System.IO.StringReader]::new($xaml))
    try { $window=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }
    if ($Owner) { $window.Owner=$Owner }
    $window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $ui=@{}; foreach($name in @('Items','Details','Settings','Ping','Count','Target','NetworkResult','Dpc','Refresh','Status')) { $ui[$name]=$window.FindName($name) }
    if ($SelfTest) {
        $ui.Items.ItemsSource=@([pscustomobject]@{Section='System';Title='Test';Status='OK';Value='Bereit';Detail='Prüfung';SettingsUri='ms-settings:about'})
        $ui.NetworkResult.Text='Antworten: 10/10 · Median: 8 ms · P95: 12 ms · Jitter: 2 ms · Verlust: 0 %'
        if ($ui.Items.Items.Count -ne 1 -or $ui.NetworkResult.Text -notmatch 'Median') { throw 'Diagnoseansicht-Selbsttest fehlgeschlagen.' }
        return @{ Success=$true; Rows=$ui.Items.Items.Count; NetworkMetrics=$true }
    }
    $state=[hashtable]::Synchronized(@{Busy=$false; PowerShell=$null; Async=$null; Kind=$null; Cancel=[hashtable]::Synchronized(@{CancelRequested=$false})})
    $timer=New-Object Windows.Threading.DispatcherTimer; $timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $start={ param($kind,$target,$count)
        if ($state.Busy) { return }
        $state.Busy=$true; $state.Kind=$kind; $ui.Refresh.IsEnabled=$false; $ui.Ping.IsEnabled=$false
        $ui.Status.Text=if ($kind -eq 'Scan') {'Systemdiagnose läuft …'} else {'Netzwerkmessung läuft …'}
        $ps=[PowerShell]::Create()
        $job=@'
param($core,$kind,$target,$count,$cancel)
. (Join-Path $core 'Diagnostics.ps1')
. (Join-Path $core 'NetworkQuality.ps1')
if ($kind -eq 'Network') { return Get-TGFNetworkQuality -Target $target -Count $count -CancelState $cancel }
$rows=@(Get-TGFDiagnostics)
try { $cpu=Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'" -ErrorAction Stop | Select-Object -First 1; if (-not $cpu) { throw 'Nicht verfügbar' }; $dpc="DPC/ISR-Momentaufnahme: DPC $($cpu.PercentDPCTime) %, Interrupts $($cpu.PercentInterruptTime) %, $($cpu.InterruptsPersec) Interrupts/s. Keine Treiberlatenz-Messung." } catch { $dpc='DPC/ISR-Momentaufnahme nicht verfügbar. Keine Treiberlatenz-Messung.' }
return @{Rows=$rows;Dpc=$dpc}
'@
        $null=$ps.AddScript($job).AddArgument($core).AddArgument($kind).AddArgument($target).AddArgument($count).AddArgument($state.Cancel)
        $state.PowerShell=$ps; $state.Async=$ps.BeginInvoke(); $timer.Start()
    }.GetNewClosure()
    $timer.Add_Tick({
        if (-not $state.Async -or -not $state.Async.IsCompleted) { return }; $timer.Stop()
        try {
            $data=@($state.PowerShell.EndInvoke($state.Async)) | Select-Object -Last 1
            if ($state.PowerShell.Streams.Error.Count -gt 0) { throw $state.PowerShell.Streams.Error[0] }
            if ($state.Kind -eq 'Scan') { $rows=@($data.Rows|ForEach-Object {ConvertTo-TGFDiagnosticDisplayRow $_});$ui.Items.ItemsSource=$rows; $alert=$rows | Where-Object Status -eq 'Check' | Select-Object -First 1; if ($alert) { $ui.Items.SelectedItem=$alert } else { $ui.Items.SelectedIndex=0 }; $ui.Dpc.Text=$data.Dpc; $template='Prüfung abgeschlossen · {0} Einträge';$ui.Status.Text=($(if('TgfLanguage' -as [type]){[TgfLanguage]::Text($template)}else{$template}) -f @($data.Rows).Count) }
            else {
                function Format-Ms($v) { if ($null -eq $v) {'nicht verfügbar'} else {"$v ms"} }
                $ui.NetworkResult.Text="Antworten: $($data.Received)/$($data.Count) · Median: $(Format-Ms $data.MedianMs) · P95: $(Format-Ms $data.P95Ms) · Jitter: $(Format-Ms $data.JitterMs) · Verlust: $($data.LossPercent) %`n$($data.Method)"
                if ($data.Error) { $ui.NetworkResult.Text += "`n$($data.Error)" }; $ui.Status.Text='Netzwerkmessung abgeschlossen.'
            }
        } catch { $ui.Status.Text='Prüfung fehlgeschlagen. Bitte erneut versuchen.'; if ($state.Kind -eq 'Network') {$ui.NetworkResult.Text='Netzwerkmessung fehlgeschlagen. Ziel und Verbindung prüfen.'} }
        finally { $state.PowerShell.Dispose(); $state.PowerShell=$null; $state.Async=$null; $state.Busy=$false; $ui.Refresh.IsEnabled=$true; $ui.Ping.IsEnabled=$true }
    }.GetNewClosure())
    $settingsAllowlist=@('ms-settings:about','ms-settings:storagesense','ms-settings:powersleep','ms-settings:windowsupdate','ms-settings:startupapps','ms-settings:devices','ms-settings:display-advancedgraphics','ms-settings:display','ms-settings:display-advanced','ms-settings:network')
    $ui.Items.Add_SelectionChanged({ $row=$ui.Items.SelectedItem; if ($row) { $ui.Details.Text="$($row.Title)`n$($row.Value)`n`n$($row.Detail)"; $ui.Settings.IsEnabled=($settingsAllowlist -contains [string]$row.SettingsUri) } }.GetNewClosure())
    $ui.Settings.Add_Click({ $uri=[string]$ui.Items.SelectedItem.SettingsUri; if ($settingsAllowlist -contains $uri) { try { Start-Process $uri -ErrorAction Stop } catch { $ui.Status.Text='Windows-Einstellungen konnten nicht geöffnet werden.' } } }.GetNewClosure())
    $ui.Refresh.Add_Click({ & $start 'Scan' '' 0 }.GetNewClosure())
    $ui.Ping.Add_Click({ $target=$ui.Target.Text.Trim(); if (-not $target) { $ui.NetworkResult.Text='Bitte zuerst einen Hostnamen oder eine IP-Adresse eingeben.'; return }; & $start 'Network' $target ([int]$ui['Count'].SelectedItem.Content) }.GetNewClosure())
    $window.Add_Closed({ $state.Cancel.CancelRequested=$true; $timer.Stop(); if ($state.PowerShell) { $state.PowerShell.Stop(); $state.PowerShell.Dispose() } }.GetNewClosure())
    $window.Add_ContentRendered({ & $start 'Scan' '' 0 }.GetNewClosure())
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
