#Requires -Version 5.1
function ConvertTo-TGFNetworkAdapterChoices {
 param([array]$Adapters,[array]$Routes)
 $items=@(foreach($a in $Adapters){
  if([int]$a.ifIndex -le 0 -or [string]::IsNullOrWhiteSpace([string]$a.Name)){continue}
  $isVirtual=($a.HardwareInterface -ne $true -or ($a.Name+' '+$a.InterfaceDescription) -match '(?i)virtual|vpn|tunnel|wireguard|tailscale|hyper-v|vmware')
  [pscustomobject]@{Index=[int]$a.ifIndex;Guid=[string]$a.InterfaceGuid;Name=[string]$a.Name;Status=[string]$a.Status;Virtual=$isVirtual;Label=('{0} · {1} · Index {2}{3}' -f $a.Name,$a.Status,$a.ifIndex,$(if($isVirtual){' · virtuell/VPN'}else{''}))}
 })
 $eligible=@($items|Where-Object {-not $_.Virtual -and $_.Status -eq 'Up'})
 $ranked=@(@(foreach($r in $Routes){if($r.InterfaceIndex -in $eligible.Index){[pscustomobject]@{Index=[int]$r.InterfaceIndex;Metric=([long]$r.RouteMetric+[long]$r.InterfaceMetric)}}})|Sort-Object Metric,Index)
 $preferred=0
 if($ranked.Count -and @($ranked|Where-Object Metric -eq $ranked[0].Metric|Select-Object -ExpandProperty Index -Unique).Count -eq 1){$preferred=$ranked[0].Index}
 elseif(-not $ranked.Count -and $eligible.Count -eq 1){$preferred=$eligible[0].Index}
 return @{Items=$items;Preferred=$preferred}
}
function Format-TGFNetworkReading {
    param([string]$Action,$Data)
    if ($null -eq $Data) { return 'Keine Einträge vorhanden.' }
    $lines = switch ($Action) {
        {$_ -in 'Idle','Loaded'} {
            "$($Data.Target)   ·   $($Data.Received) von $($Data.Count) Antworten   ·   $($Data.LossPercent) % Verlust"
            if ($Data.Success) {
                "Median $($Data.MedianMs) ms    p95 $($Data.P95Ms) ms"
                if ($null -ne $Data.JitterMs) { "Jitter $($Data.JitterMs) ms aus $($Data.JitterPairs) Antwortpaaren" }
                ''
                foreach ($sample in $Data.Samples) { if ($sample.Success) { "$($sample.Index)     $($sample.LatencyMs) ms" } else { "$($sample.Index)     $($sample.Status)" } }
            } else { $Data.Error }
        }
        'Compare' {
            "Ziel   $($Data.Target)"
            "Median in Ruhe   $($Data.IdleMedianMs) ms"
            "Median bei externer Last   $($Data.LoadedMedianMs) ms"
            "Änderung   $($Data.MedianIncreaseMs) ms"
            "p95   $($Data.IdleP95Ms) → $($Data.LoadedP95Ms) ms"
            ''; $Data.Note
        }
        'Status' {
            'Adapter und Fehler seit Adapterstart'
            foreach ($a in $Data.Adapters) {
                "[$($a.Index)] $($a.Name) · $($a.Status) · $($a.LinkSpeed)"
                "    $($a.Description) · Empfangsfehler $($a.ReceivedErrors) · Sendefehler $($a.SentErrors)"
            }
            ''; 'TCP-Verbindungen'; foreach ($s in $Data.TcpStates) { "$($s.State)    $($s.Count)" }
        }
        'AdapterDetails' {
            "[$($Data.Index)] $($Data.Name) · $($Data.Status)"
            "RSS $($Data.RSS) · TCP Internet-Vorlage $($Data.TcpAutoTuning)"
            "Treibereigenschaften $($Data.Advanced)"
            foreach($property in $Data.Properties) { "$($property.Name) · $($property.Keyword) · $($property.Value)" }
            ''; $Data.Note
        }
        'Advisor' {
            "[$($Data.Index)] $($Data.Name) · $($Data.Status) · $($Data.LinkSpeed)"
            "$($Data.Family) · $($Data.Bus) · Treiber $($Data.Driver)"
            "Fehler seit Adapterstart: Empfang $($Data.RxErrors) · Senden $($Data.TxErrors)"
            ''; 'Empfehlungen'; foreach($tip in $Data.Recommendations){if('TgfLanguage' -as [type]){$tip=[TgfLanguage]::Text([string]$tip)};"• $tip"}
            ''; 'Treiber-Eigenschaften (Experten)'; foreach($p in $Data.Properties){"$($p.DisplayName) · $($p.RegistryKeyword) · $($p.DisplayValue)"}
            ''; "Angebotene Einzeloptionen: $(@($Data.Proposals).Count). Diese sind experimentell; einzeln prüfen."
        }
        {$_ -in 'AdvisorPreview','AdvisorApply','AdvisorUndo'} {$Data.Message}
        'Dns' {
            "$($Data.Target) · Auflösungszeiten"
            $i=0
            foreach ($s in $Data.Samples) { $i++; if ($s.Success) { "$i   $($s.Milliseconds) ms" } else { "$i   Fehler" } }
            ''; $Data.Note
        }
        'Throughput' { "$($Data.Server) · TCP · $($Data.Seconds) s"; '{0:N2} Mbit/s' -f ($Data.BitsPerSecond/1000000); $Data.Note }
        'Mtu' {
            "Größtes bestätigtes IPv4-Paket   $($Data.BestObservedMtu) Byte"
            foreach($probe in $Data.Trials) { "$($probe.MTU)    $($probe.Status)" }
            if ($Data.Success) { $Data.Note } else { $Data.Error }
        }
        'History' {
            foreach ($point in $Data.History) { "$($point.Timestamp)    Median $($point.Result.MedianMs) ms    Verlust $($point.Result.LossPercent) %" }
        }
        'Wlan' {
            $Data.Interfaces
            foreach ($event in $Data.Events) { "$($event.TimeCreated)    $($event.Id)    $($event.Message)" }
        }
        default { $Data | ConvertTo-Json -Depth 10 }
    }
    $text=$lines -join [Environment]::NewLine
    if('TgfLanguage' -as [type]){return [TgfLanguage]::Text($text)}
    return $text
}
function Resolve-TGFNetworkSuggestion {
 param($Suggestion,[array]$Items,[string[]]$ProfileIds)
 if(!$Suggestion){return $null}
 $guid=[guid]::Empty;$index=0
 if(-not [guid]::TryParse([string]$Suggestion.InterfaceGuid,[ref]$guid) -or -not [int]::TryParse([string]$Suggestion.InterfaceIndex,[ref]$index) -or $index -le 0 -or [string]$Suggestion.Profile -cnotin $ProfileIds){return $null}
 $matches=@($Items|Where-Object {$g=[guid]::Empty;[guid]::TryParse([string]$_.Guid,[ref]$g) -and $g -eq $guid -and $_.Index -eq $index -and !$_.Virtual -and $_.Status -eq 'Up'})
 if($matches.Count -ne 1){return $null}
 return [pscustomobject]@{Index=$index;Profile=[string]$Suggestion.Profile}
}
function Add-TGFNetworkAchievement {
 param($Result,[string]$Action,[string]$Core)
 if($Action -cne 'AdvisorApply' -or $Result.Success -isnot [bool] -or !$Result.Success -or $Result.Changed -isnot [bool] -or !$Result.Changed){return}
 . (Join-Path $Core 'SocialFeatures.ps1')
 Add-TGFVerifiedAchievementEvent -Kind Network -EvidenceId 'adapter-option' -Confirmed
}
function Show-TGFNetworkLab {
    param($Owner, [switch]$SelfTest, $SuggestedAdapter)
    Add-Type -AssemblyName PresentationFramework
    $markup = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF Netzwerklabor" Width="1050" Height="760" MinWidth="740" MinHeight="500" Background="#131218" Foreground="#F4F6FF" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="TabItem">
  <Setter Property="Foreground" Value="#DAD6E5"/><Setter Property="Background" Value="#292634"/>
  <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TabItem">
   <Border x:Name="Tab" Padding="16,9" Margin="0,0,6,6" CornerRadius="7" Background="{TemplateBinding Background}" BorderBrush="Transparent" BorderThickness="1">
    <ContentPresenter ContentSource="Header" RecognizesAccessKey="True"/>
   </Border>
   <ControlTemplate.Triggers>
    <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Tab" Property="Background" Value="#49366B"/></Trigger>
    <Trigger Property="IsSelected" Value="True"><Setter TargetName="Tab" Property="Background" Value="#6633DD"/><Setter Property="Foreground" Value="White"/></Trigger>
    <Trigger Property="IsKeyboardFocusWithin" Value="True"><Setter TargetName="Tab" Property="BorderBrush" Value="#CFC3FF"/></Trigger>
   </ControlTemplate.Triggers>
  </ControlTemplate></Setter.Value></Setter>
 </Style>
 <Style TargetType="Button"><Setter Property="Padding" Value="12,7"/><Setter Property="Margin" Value="0,3,7,3"/><Setter Property="Background" Value="#473563"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderThickness" Value="0"/></Style>
 <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/></Style>
</Window.Resources>
<Grid Margin="20,14">
 <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
 <DockPanel Margin="0,0,0,12">
  <StackPanel><TextBlock Text="TGF 5.0.1    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="Bold"/><TextBlock Text="Netzwerk &amp; Adapter" FontSize="25" FontWeight="Bold"/></StackPanel>
 </DockPanel>
 <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" MaxHeight="298" Margin="0,0,0,10">
  <StackPanel>
   <Grid Margin="0,0,0,12"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="155"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel Margin="0,0,8,0"><TextBlock Text="Netzwerkadapter"/><ComboBox x:Name="AdapterPicker" Height="32" MaxDropDownHeight="300" DisplayMemberPath="Label" SelectedValuePath="Index" AutomationProperties.Name="Netzwerkadapter auswählen"/></StackPanel>
    <StackPanel Grid.Column="1" Margin="0,0,8,0"><TextBlock Text="Index manuell (Profis)"/><TextBox x:Name="AdapterIndex" Height="32" Padding="7" AutomationProperties.Name="Index manuell" ToolTip="Bei Auswahl Manuell den Schnittstellenindex eingeben"/></StackPanel>
    <Button Grid.Column="2" x:Name="AdapterRefresh" Content="Adapter neu einlesen" VerticalAlignment="Bottom"/>
   </Grid>
   <TabControl x:Name="Workflows" Background="#211F2B" Foreground="White" BorderThickness="0" Padding="12,9">
    <TabItem Header="Adapter prüfen">
     <StackPanel>
      <TextBlock Text="Wähle dein Ziel und starte die Analyse. Erst nach der Vorschau kannst du eine einzelne Treiberoption ändern." Foreground="#DBD5EB"/>
      <WrapPanel Margin="0,6,0,0"><ComboBox x:Name="AdvisorProfile" Width="262" Height="32" VerticalAlignment="Center" Margin="0,0,9,0" MaxDropDownHeight="340" SelectedValuePath="Tag" AutomationProperties.Name="Analyseprofil"/><Button x:Name="Advisor" Content="Adapter analysieren" Background="#6633DD"/><Button x:Name="AdapterDetails" Content="Adapter-Details"/><Button x:Name="Status" Content="Adapter / TCP"/><Button x:Name="Wlan" Content="WLAN / Verlauf"/></WrapPanel>
      <WrapPanel Margin="0,5,0,0"><ComboBox x:Name="AdvisorProperty" Width="262" Height="32" VerticalAlignment="Center" Margin="0,0,9,0" DisplayMemberPath="Name" AutomationProperties.Name="Angebotene Treiberoption"/><Button x:Name="AdvisorPreview" Content="Option prüfen"/><Button x:Name="AdvisorApply" Content="Einzeln anwenden" Background="#6633DD" IsEnabled="False"/><Button x:Name="AdvisorUndo" Content="Zurücknehmen" IsEnabled="False"/></WrapPanel>
     </StackPanel>
    </TabItem>
    <TabItem Header="Verbindung messen">
     <StackPanel>
      <TextBlock Text="Windows wählt die Route zum Ziel. 127.0.0.1 testet nur diesen PC. Miss dasselbe Ziel erst in Ruhe und dann bei externer Last." Foreground="#DBD5EB"/>
      <WrapPanel Margin="0,7,0,4"><TextBlock Text="Ziel" VerticalAlignment="Center"/><TextBox x:Name="Target" Text="127.0.0.1" Width="262" Padding="7" Margin="8,0,18,0" AutomationProperties.Name="Zieladresse"/><TextBlock Text="Anfragen" VerticalAlignment="Center"/><TextBox x:Name="Number" Width="68" Padding="7" Margin="8,0,0,0" Text="10" AutomationProperties.Name="Anzahl Anfragen"/></WrapPanel>
      <WrapPanel><Button x:Name="Idle" Content="1 · Ruhe-Latenz" Background="#6633DD"/><Button x:Name="Loaded" Content="2 · Externe Last"/><Button x:Name="Compare" Content="3 · Vergleichen"/><Button x:Name="History" Content="Verlust-Verlauf"/><Button x:Name="Mtu" Content="IPv4 DF / MTU"/></WrapPanel>
     </StackPanel>
    </TabItem>
    <TabItem Header="DNS &amp; Sicherung">
     <StackPanel>
      <TextBlock Text="Vergleiche öffentliche Dienste oder miss den Windows-Resolver für einen Hostnamen. Diese Tests ändern keine Einstellungen." Foreground="#DBD5EB"/>
      <WrapPanel Margin="0,6,0,4"><Button x:Name="DnsProviders" Content="DNS-Vergleich öffnen" Background="#6633DD"/><TextBox x:Name="DnsTarget" Text="example.com" Padding="7" Width="210" Margin="8,0,8,0" VerticalAlignment="Center" AutomationProperties.Name="DNS-Testname"/><Button x:Name="Dns" Content="DNS-Zeiten"/></WrapPanel>
      <WrapPanel><Button x:Name="Backup" Content="DNS &amp; MTU sichern"/><Button x:Name="Reset" Content="DNS automatisch beziehen"/><Button x:Name="Restore" Content="Sicherung wiederherstellen"/></WrapPanel>
     </StackPanel>
    </TabItem>
    <TabItem Header="Profi · Durchsatz &amp; QoS">
     <StackPanel>
      <TextBlock Text="Nutze einen eigenen iperf3-Server. Während des Durchsatztests läuft kein Ping im Netzwerklabor." Foreground="#DBD5EB"/>
      <WrapPanel Margin="0,6,0,4"><TextBlock Text="iperf3-Server" VerticalAlignment="Center"/><TextBox x:Name="IperfServer" Width="225" Padding="7" Margin="8,0,8,0" VerticalAlignment="Center" AutomationProperties.Name="iperf3-Server"/><Button x:Name="Throughput" Content="Durchsatz messen"/></WrapPanel>
      <WrapPanel><TextBlock Text="EXE-Pfad" VerticalAlignment="Center"/><TextBox x:Name="Program" Width="246" Padding="7" Margin="8,0,8,0" VerticalAlignment="Center" AutomationProperties.Name="EXE-Pfad für QoS"/><Button x:Name="QosCreate" Content="QoS erstellen"/><Button x:Name="QosList" Content="TGF-QoS anzeigen"/><Button x:Name="QosRemove" Content="QoS entfernen"/></WrapPanel>
     </StackPanel>
    </TabItem>
   </TabControl>
  </StackPanel>
 </ScrollViewer>
 <TextBox Grid.Row="2" x:Name="Output" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="13" Background="#1B1922" BorderThickness="0" Foreground="#F3F1FC" Padding="12" AutomationProperties.Name="Ergebnis"/>
 <DockPanel Grid.Row="3" Margin="0,8,0,0"><Button x:Name="Stop" Content="Abbrechen" IsEnabled="False" DockPanel.Dock="Right"/><Button x:Name="Export" Content="Ergebnis speichern" DockPanel.Dock="Right" ToolTip="Der Export kann Netzwerknamen und Adressen enthalten."/><TextBlock x:Name="Message" Text="Bereit" Foreground="#D1C4F6" VerticalAlignment="Center" Margin="4,0,6,0"/></DockPanel>
</Grid></Window>
'@
    $reader = New-Object System.Xml.XmlNodeReader ([xml]$markup)
    try { $window = [Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Close() }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\AdapterAdvisor.ps1')
    $window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $window.MaxWidth=[Windows.SystemParameters]::WorkArea.Width
    $profilePicker=$window.FindName('AdvisorProfile')
    foreach($profile in @(Get-TGFAdapterProfiles)){
        $option=[Windows.Controls.ComboBoxItem]::new();$option.Content=if('TgfLanguage' -as [type]){[TgfLanguage]::Text($profile.Name)}else{$profile.Name};$option.Tag=$profile.Id;$option.ToolTip=if('TgfLanguage' -as [type]){[TgfLanguage]::Text($profile.Description)}else{$profile.Description};[void]$profilePicker.Items.Add($option)
    }
    $profilePicker.SelectedIndex=0
    if ($SelfTest) { return @{Success=($window.FindName('Workflows').Items.Count -eq 4 -and $profilePicker.Items.Count -ge 25 -and $null -ne $window.FindName('Idle') -and $null -ne $window.FindName('Throughput') -and $null -ne $window.FindName('AdvisorProperty') -and $null -ne $window.FindName('AdapterPicker') -and $null -ne $window.FindName('AdapterIndex')); Window=$window} }
    if ($Owner) { $window.Owner = $Owner }
    $core = Join-Path (Split-Path -Parent $PSScriptRoot) 'core\NetworkLab.ps1'
    . $core
    $controls = @{}
    foreach ($name in @('Target','DnsTarget','IperfServer','Workflows','Number','AdapterPicker','AdapterIndex','AdapterRefresh','Program','Idle','Loaded','Compare','Mtu','Status','AdapterDetails','Advisor','AdvisorProfile','AdvisorProperty','AdvisorPreview','AdvisorApply','AdvisorUndo','Wlan','Dns','DnsProviders','History','Throughput','QosCreate','QosList','QosRemove','Backup','Reset','Restore','Export','Stop','Output','Message')) { $controls[$name] = $window.FindName($name) }
    $translate={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    $controls.Output.Text = @(
        '1   Ruhe-Latenz an einem einzelnen Ziel messen.'
        '2   Dasselbe Ziel bei einer getrennt erzeugten Last erneut messen.'
        '3   Latenzen vergleichen. TGF trennt Ping und eigenen Durchsatztest.'
        ''
        'DNS-Zeiten misst den Systemresolver für deinen Hostnamen. Für den Anbietervergleich DNS-Benchmark öffnen.'
        'Für die MTU-Prüfung eine IPv4-Adresse verwenden. Der LAN-Test braucht iperf3 und einen eigenen Server.'
        'Netzwerkadapter auswählen. Für Profis ist auch ein manueller Index möglich.'
        'QoS, DNS-Rücksetzung und Wiederherstellung benötigen Administratorrechte.'
        'Exportierte Berichte können Adressen und Netzwerknamen enthalten.'
    ) -join [Environment]::NewLine
    $controls.Output.Text=& $translate $controls.Output.Text
    $state = [hashtable]::Synchronized(@{Job=$null;Timer=$null;Idle=$null;Loaded=$null;Last=$null;Action=$null;AdvisorTicket=$null;AdvisorIndex=0;AdvisorProfile='';AdvisorKeyword='';AdapterInitialized=$false;AdapterUpdating=$false;OwnedQos=(New-Object System.Collections.ArrayList)})
    $dnsView=Join-Path $PSScriptRoot 'DnsBenchmarkView.ps1'
    $controls.DnsProviders.Add_Click({
        if ($state.Job) {$controls.Message.Text='Erst den laufenden Netzwerktest abschließen.'; return}
        try {
            . $dnsView
            Show-TGFDnsBenchmark -Owner $window
        } catch { $controls.Message.Text="DNS-Benchmark konnte nicht gestartet werden. $_" }
    }.GetNewClosure())
    $controls.Stop.Add_Click({
        if ($state.Job -and $controls.Stop.IsEnabled) {
            $state.Cancel.CancelRequested=$true
            $controls.Message.Text='Abbruch angefordert'
            $controls.Stop.IsEnabled=$false
            if ($state.Action -notin 'Idle','Loaded','History') { $null=$state.Job.BeginStop($null,$null) }
        }
    })
    $state.Timer=[Windows.Threading.DispatcherTimer]::new()
    $state.Timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $state.Timer.Add_Tick({
        if (-not $state.Handle -or -not $state.Handle.IsCompleted) { return }
        $state.Timer.Stop()
        $job=$state.Job
        try {
            $result=@($job.EndInvoke($state.Handle))
            if ($job.HadErrors) { throw $job.Streams.Error[0] }
            $value=if ($result.Count -eq 1) {$result[0]} else {$result}
            $state.Last=$value
            if ($state.Action -eq 'Idle') {$state.Idle=$value; $state.Loaded=$null}
            if ($state.Action -eq 'Loaded') {$state.Loaded=$value}
            if ($state.Action -eq 'QosCreate' -and $value.Success) {[void]$state.OwnedQos.Add($value.Name)}
            if ($state.Action -eq 'QosRemove' -and $value.Success) {$state.OwnedQos.Remove($value.Name)}
            if ($state.Action -eq 'AdapterList') {
                $list=ConvertTo-TGFNetworkAdapterChoices -Adapters $value.Adapters -Routes $value.Routes
                $previous=[int]$controls.AdapterPicker.SelectedValue
                $state.AdapterUpdating=$true
                try {
                    $manual=[pscustomobject]@{Index=0;Label=if('TgfLanguage' -as [type]){[TgfLanguage]::Text('Manuell · Index selbst eingeben')}else{'Manuell · Index selbst eingeben'}}
                    $controls.AdapterPicker.ItemsSource=@($manual)+@($list.Items)
                    $suggested=if(!$state.AdapterInitialized -and $SuggestedAdapter){Resolve-TGFNetworkSuggestion -Suggestion $SuggestedAdapter -Items $list.Items -ProfileIds @($controls.AdvisorProfile.Items|ForEach-Object {[string]$_.Tag})}else{$null}
                    $wanted=if($state.AdapterInitialized){$previous}elseif($SuggestedAdapter){if($suggested){$suggested.Index}else{0}}else{$list.Preferred}
                    if($wanted -gt 0 -and @($list.Items|Where-Object Index -eq $wanted).Count -eq 1){$controls.AdapterPicker.SelectedValue=[int]$wanted}else{$controls.AdapterPicker.SelectedValue=0}
                    if($suggested){$controls.AdvisorProfile.SelectedValue=$suggested.Profile;$state.SuggestedGuid=[string]$SuggestedAdapter.InterfaceGuid;$state.SuggestedIndex=$suggested.Index}
                    $state.AdapterInitialized=$true
                } finally {$state.AdapterUpdating=$false}
                $state.Last=$null;$state.AdvisorTicket=$null;$controls.AdvisorProperty.ItemsSource=$null;$controls.AdvisorApply.IsEnabled=$false;$controls.AdvisorUndo.IsEnabled=$false
                $controls.Output.Text="Wähle ein Zielprofil und klicke auf »Adapter analysieren«. TGF liest den Verbindungszustand und die vom Treiber angebotenen Werte aus.`r`n`r`nZum Einstieg genügt »Ausgewogen«. Nutze die Vorschau, bevor du eine Option einzeln anwendest. Bei VPNs und virtuellen Adaptern bleiben Ethernet-Änderungen gesperrt.`r`n`r`nDie Messungen in den anderen Bereichen verwenden die Windows-Routen. Der ausgewählte Adapter bestimmt die Analyse und die Sicherung."
                $controls.Message.Text=if([int]$controls.AdapterPicker.SelectedValue -gt 0){'Adapter eingelesen. Bitte Auswahl kontrollieren.'}else{'Kein eindeutiger Standardadapter. Bitte auswählen.'}
            }
            if ($state.Action -eq 'Advisor') {
                $controls.AdvisorProperty.ItemsSource=@($value.Proposals)
                if(@($value.Proposals).Count){$controls.AdvisorProperty.SelectedIndex=0}
            }
            if ($state.Action -eq 'AdvisorPreview') {
                $state.AdvisorTicket=$value
                $controls.AdvisorApply.IsEnabled=($value.Success -and $value.CanApply)
                $controls.AdvisorUndo.IsEnabled=($value.Success -and $value.HasBackup)
            }
            $achievementError=$false
            if($state.Action -in 'AdvisorApply','AdvisorUndo' -and ($value.Changed -or !$value.Success)){
                try {
                    . (Join-Path (Split-Path -Parent $core) 'JournalSchema.ps1')
                    $actionName=if($state.Action -eq 'AdvisorUndo'){'Undo'}else{'Apply'}
                    Write-TGFActivity -Type NIC -Id 'AdapterAdvisor' -Action $actionName -Success ([bool]$value.Success) -Count ([int][bool]$value.Changed)
                } catch { Write-Warning $_ }
            }
            if($state.Action -eq 'AdvisorApply' -and $value.Success -eq $true -and $value.Changed -eq $true){
                try{Add-TGFNetworkAchievement -Result $value -Action $state.Action -Core (Split-Path -Parent $core)}catch{$achievementError=$true}
            }
            if($state.Action -ne 'AdapterList'){$controls.Output.Text=Format-TGFNetworkReading $state.Action $value}
            if($state.Action -eq 'Advisor' -and $state.Idle -and $state.Idle.Success){
                $controls.Output.AppendText("`r`n`r`nLetzte Ruhe-Latenz im Labor: $($state.Idle.Target) · Median $($state.Idle.MedianMs) ms · p95 $($state.Idle.P95Ms) ms. Der tatsächlich verwendete Adapter wurde dabei nicht zugeordnet.")
            }
            if($state.Action -ne 'AdapterList'){$controls.Message.Text=if($state.Action -in 'AdvisorPreview','AdvisorApply','AdvisorUndo' -and !$value.Success){'Nicht abgeschlossen. Ergebnis und gegebenenfalls Sicherung prüfen.'}else{"Abgeschlossen · $($state.ActionTitle)"}}
            if($achievementError){$controls.Message.Text+=' · Erfolgsnachweis konnte nicht gespeichert werden.'}
        } catch {
            $controls.Message.Text=if ($state.Cancel.CancelRequested) { 'Messung abgebrochen.' } else { "Fehler: $_" }
            $controls.Output.Text=$controls.Message.Text
        } finally {
            $job.Dispose(); $controls.Workflows.IsEnabled=$true; $state.Job=$null; $state.Handle=$null; $controls.Stop.IsEnabled=$false
            $controls.AdvisorProfile.IsEnabled=$true;$controls.AdvisorProperty.IsEnabled=$true;$controls.Number.IsEnabled=$true;$controls.AdapterPicker.IsEnabled=$true;$controls.AdapterIndex.IsEnabled=([int]$controls.AdapterPicker.SelectedItem.Index -eq 0);$controls.AdapterRefresh.IsEnabled=$true
            $controls.Advisor.IsEnabled=$true;$controls.AdvisorPreview.IsEnabled=$true
            $controls.AdvisorApply.IsEnabled=([bool]($state.AdvisorTicket -and $state.AdvisorTicket.Success -and $state.AdvisorTicket.CanApply))
            $controls.AdvisorUndo.IsEnabled=([bool]($state.AdvisorTicket -and $state.AdvisorTicket.Success -and $state.AdvisorTicket.HasBackup))
        }
    })
    $run = {
        param([string]$action,[hashtable]$arguments)
        if ($state.Job) { $controls.Message.Text=& $translate 'Eine Messung läuft bereits.'; return }
        if($action -ne 'AdvisorPreview'){$state.AdvisorTicket=$null}
        $state.Action=$action
        $controls.Workflows.IsEnabled=$false
        $actionTitle=switch($action){'AdapterList'{'Netzwerkadapter lesen'}'AdvisorPreview'{'Treiberoption prüfen'}'AdvisorApply'{'Treiberoption anwenden'}'AdvisorUndo'{'Treiberoption zurücknehmen'}default{[string]$controls[$action].Content}}
        $controls.Message.Text=if('TgfLanguage' -as [type]){[TgfLanguage]::Text("In Arbeit · $actionTitle")}else{"In Arbeit · $actionTitle"}
        $state.ActionTitle=$actionTitle
        $controls.Stop.IsEnabled=($action -notin @('QosCreate','QosRemove','Reset','Restore','Backup','Throughput','AdvisorApply','AdvisorUndo'))
        $controls.AdvisorProfile.IsEnabled=$false;$controls.AdvisorProperty.IsEnabled=$false;$controls.Number.IsEnabled=$false;$controls.AdapterPicker.IsEnabled=$false;$controls.AdapterIndex.IsEnabled=$false;$controls.AdapterRefresh.IsEnabled=$false
        $controls.Advisor.IsEnabled=$false;$controls.AdvisorPreview.IsEnabled=$false;$controls.AdvisorApply.IsEnabled=$false;$controls.AdvisorUndo.IsEnabled=$false
        $state.Cancel=[hashtable]::Synchronized(@{CancelRequested=$false})
        $state.Job=[PowerShell]::Create()
        $null=$state.Job.AddScript({
            param($module,$action,$argsMap,$cancel)
            $ErrorActionPreference='Stop'; . $module
            if ($action -in 'Idle','Loaded','History') { $argsMap.CancelState=$cancel }
            $mutex=New-Object System.Threading.Mutex($false,'Local\TGF5-NetworkLab-Active')
            $held=$false
            try {
            if($argsMap.ContainsKey('ExpectedGuid')){
                $expected=[guid]$argsMap.ExpectedGuid;$argsMap.Remove('ExpectedGuid')
                $actual=@(Get-NetAdapter -InterfaceIndex $argsMap.InterfaceIndex -ErrorAction Stop)
                if($actual.Count -ne 1 -or ([guid]$actual[0].InterfaceGuid) -ne $expected -or $actual[0].HardwareInterface -ne $true -or [string]$actual[0].Status -ne 'Up'){throw 'Der vorgeschlagene Adapter hat sich geändert. Auswahl erneut prüfen.'}
            }
            try { $held=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held=$true }
            if (-not $held) { throw 'Ein anderes Netzwerklabor führt bereits eine Messung aus.' }
            switch($action) {
                'Idle' {Get-TGFNetworkLabLatency @argsMap}; 'Loaded' {Get-TGFNetworkLabLatency @argsMap}; 'Mtu' {Get-TGFNetworkLabMtu @argsMap}
                'AdapterList' {
                    # NetAdapter's extended CIM aliases are scoped to this runspace.
                    $adapters=@(Get-NetAdapter -ErrorAction Stop|ForEach-Object {
                        [pscustomobject]@{ifIndex=[int]$_.ifIndex;InterfaceGuid=[string]$_.InterfaceGuid;Name=[string]$_.Name;Status=[string]$_.Status;HardwareInterface=($_.HardwareInterface -eq $true);InterfaceDescription=[string]$_.InterfaceDescription}
                    })
                    $routes=@(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue|Select-Object InterfaceIndex,RouteMetric,InterfaceMetric)
                    @{Adapters=$adapters;Routes=$routes}
                } 'Status' {Get-TGFNetworkLabStatus}; 'AdapterDetails' {Get-TGFNetworkLabAdapterDetails @argsMap}; 'Wlan' {Get-TGFNetworkLabWlan}; 'Dns' {Get-TGFNetworkLabDns @argsMap}; 'History' {Get-TGFNetworkLabHistory @argsMap}
                'Advisor' {Get-TGFAdapterAdvisorData @argsMap}; 'AdvisorPreview' {Invoke-TGFAdapterAdvisor @argsMap}; 'AdvisorApply' {Invoke-TGFAdapterAdvisor @argsMap}; 'AdvisorUndo' {Invoke-TGFAdapterAdvisor @argsMap}
                'Throughput' {Invoke-TGFNetworkLabThroughput @argsMap}; 'QosCreate' {New-TGFNetworkLabQos @argsMap}; 'QosList' {@(Get-TGFNetworkLabQos)}; 'QosRemove' {Remove-TGFNetworkLabQos @argsMap}
                'Backup' {Export-TGFNetworkLabSettings @argsMap}; 'Reset' {Set-TGFNetworkLabDnsAutomatic @argsMap}; 'Restore' {Restore-TGFNetworkLabSettings @argsMap}
            }
            } finally { if ($held) { $mutex.ReleaseMutex() }; $mutex.Dispose() }
        }).AddArgument($core).AddArgument($action).AddArgument($arguments).AddArgument($state.Cancel)
        try { $state.Handle=$state.Job.BeginInvoke(); $state.Timer.Start() }
        catch { $state.Job.Dispose(); $controls.Workflows.IsEnabled=$true; $state.Job=$null; $controls.Stop.IsEnabled=$false; $controls.AdvisorProfile.IsEnabled=$true;$controls.AdvisorProperty.IsEnabled=$true;$controls.Number.IsEnabled=$true;$controls.AdapterPicker.IsEnabled=$true;$controls.AdapterIndex.IsEnabled=([int]$controls.AdapterPicker.SelectedItem.Index -eq 0);$controls.AdapterRefresh.IsEnabled=$true;$controls.Advisor.IsEnabled=$true;$controls.AdvisorPreview.IsEnabled=$true; $controls.Message.Text=$_.Exception.Message }
    }
    $getAdapterIndex={
        if([int]$controls.AdapterPicker.SelectedValue -gt 0){return [int]$controls.AdapterPicker.SelectedValue}
        $index=0;if(-not [int]::TryParse($controls.AdapterIndex.Text,[ref]$index) -or $index -le 0){throw 'Bitte Netzwerkadapter wählen oder bei Manuell einen gültigen Index eingeben.'};return $index
    }
    $controls.AdapterRefresh.Add_Click({if(-not $state.Job){& $run 'AdapterList' @{}}})
    $window.Add_ContentRendered({if(-not $state.AdapterInitialized -and -not $state.Job){& $run 'AdapterList' @{}}})
    foreach ($key in @('Idle','Loaded','Mtu','Status','AdapterDetails','Advisor','Wlan','Dns','History','Throughput','QosList')) {
        $button=$controls[$key]; $button.Tag=$key
        $button.Add_Click({
            $action=[string]$this.Tag; $target=switch($action){'Dns'{$controls.DnsTarget.Text.Trim()}'Throughput'{$controls.IperfServer.Text.Trim()}default{$controls.Target.Text.Trim()}}; $n=0
            if($action -in 'Idle','Loaded','Mtu','History','Dns','Throughput' -and !$target){$controls.Message.Text=& $translate 'Zuerst ein Ziel eingeben.';return}
            switch ($action) {
                {$_ -in @('Idle','Loaded')} {
                    if (-not [int]::TryParse($controls.Number.Text,[ref]$n)) {$controls.Message.Text=& $translate 'Anzahl 5 bis 40 erforderlich.'; return}
                    if ($action -eq 'Loaded' -and [Windows.MessageBox]::Show((& $translate 'Besteht die Last extern? TGF startet parallel keinen Durchsatzlauf.'),(& $translate 'Externe Last'),'YesNo','Question') -ne 'Yes') {return}
                    & $run $action @{Target=$target;Count=$n}
                }
                'AdapterDetails' {try{$n=& $getAdapterIndex}catch{$controls.Message.Text=$_.Exception.Message;return}; & $run $action @{InterfaceIndex=$n}}
                'Advisor' {
                    try{$n=& $getAdapterIndex}catch{$controls.Message.Text=$_.Exception.Message;return}
                    $state.AdvisorTicket=$null;$controls.AdvisorApply.IsEnabled=$false;$controls.AdvisorUndo.IsEnabled=$false;$controls.AdvisorProperty.ItemsSource=$null
                    $args=@{InterfaceIndex=$n;Profile=[string]$controls.AdvisorProfile.SelectedValue}
                    if($state.SuggestedGuid -and $n -eq $state.SuggestedIndex){$args.ExpectedGuid=$state.SuggestedGuid}
                    & $run $action $args
                }
                'Mtu' {& $run $action @{Target=$target}}
                'Dns' {& $run $action @{Target=$target;Count=3}}
                'History' {& $run $action @{Target=$target;Rounds=6;Count=10}}
                'Throughput' {if ([Windows.MessageBox]::Show((& $translate ('iperf3-Durchsatz zum kooperierenden Server {0} starten? Währenddessen läuft kein Ping im Netzwerklabor.' -f $target)),(& $translate 'Durchsatz'),'YesNo','Question') -eq 'Yes') {& $run $action @{Server=$target;Seconds=5}}}
                default {& $run $action @{}}
            }
        } )
    }
    $resetAdvisor={ $state.AdvisorTicket=$null;$controls.AdvisorApply.IsEnabled=$false;$controls.AdvisorUndo.IsEnabled=$false }
    $controls.Workflows.Add_SelectionChanged({
        param($sender,$eventArgs)
        if($eventArgs.OriginalSource -ne $controls.Workflows){return}
        & $resetAdvisor
        $controls.Message.Text=@('Profil wählen und Adapter analysieren.','Ruhe und Last getrennt am selben Ziel messen.','Vergleich, lokale Sicherung und Wiederherstellung.','Für QoS sind Administratorrechte erforderlich.')[$controls.Workflows.SelectedIndex]
    })
    $controls.AdvisorProfile.Add_SelectionChanged({& $resetAdvisor;$controls.AdvisorProperty.ItemsSource=$null})
    $controls.AdvisorProperty.Add_SelectionChanged({& $resetAdvisor})
    $controls.AdapterPicker.Add_SelectionChanged({if(-not $state.AdapterUpdating){$state.SuggestedGuid=$null;$controls.AdapterIndex.IsEnabled=([int]$controls.AdapterPicker.SelectedItem.Index -eq 0);& $resetAdvisor;$controls.AdvisorProperty.ItemsSource=$null;$state.Last=$null;$controls.Output.Text=& $translate 'Adapterauswahl geändert. Analyse erneut starten.';$controls.Message.Text=& $translate 'Adapterauswahl geändert.'}})
    $controls.AdapterIndex.Add_TextChanged({if([int]$controls.AdapterPicker.SelectedValue -eq 0){& $resetAdvisor;$controls.AdvisorProperty.ItemsSource=$null;$state.Last=$null;$controls.Output.Text=& $translate 'Manueller Index geändert. Analyse erneut starten.'}})
    $controls.AdvisorPreview.Add_Click({
        $n=0;$p=$controls.AdvisorProperty.SelectedItem
        if(!$p){$controls.Message.Text=& $translate 'Adapter analysieren und eine Option wählen.';return};try{$n=& $getAdapterIndex}catch{$controls.Message.Text=$_.Exception.Message;return}
        & $resetAdvisor;$state.AdvisorIndex=$n;$state.AdvisorProfile=[string]$controls.AdvisorProfile.SelectedValue;$state.AdvisorKeyword=[string]$p.Keyword
        $args=@{InterfaceIndex=$n;Profile=$state.AdvisorProfile;Keyword=$state.AdvisorKeyword;Action='Preview'}
        if($state.SuggestedGuid -and $n -eq $state.SuggestedIndex){$args.ExpectedGuid=$state.SuggestedGuid}
        & $run 'AdvisorPreview' $args
    })
    foreach($mode in @('Apply','Undo')){
        $button=$controls['Advisor'+$mode];$button.Tag=$mode
        $button.Add_Click({
            $mode=[string]$this.Tag;$ticket=$state.AdvisorTicket
            if(!$ticket -or !$ticket.Success -or !$ticket.Stamp){return}
            $question=if($mode -eq 'Apply'){'Die ausgewählte Treiberoption jetzt ändern?'}else{'Den gesicherten Treiberwert wiederherstellen?'}
            if([Windows.MessageBox]::Show(((& $translate $ticket.Message)+"`n`n"+(& $translate $question)),(& $translate 'Adapteroption bestätigen'),'YesNo','Warning','No') -ne 'Yes'){return}
            $args=@{InterfaceIndex=$state.AdvisorIndex;Profile=$state.AdvisorProfile;Keyword=$state.AdvisorKeyword;Action=$mode;Stamp=$ticket.Stamp;Confirmed=$true}
            if($state.SuggestedGuid -and $state.AdvisorIndex -eq $state.SuggestedIndex){$args.ExpectedGuid=$state.SuggestedGuid}
            & $resetAdvisor;& $run ('Advisor'+$mode) $args
        })
    }
    $controls.Compare.Add_Click({try {$r=Compare-TGFNetworkLabLatency -Idle $state.Idle -Loaded $state.Loaded; $state.Last=$r; $controls.Output.Text=Format-TGFNetworkReading 'Compare' $r; $controls.Message.Text='Messungen verglichen'} catch {$controls.Message.Text="Fehler: $_"}} )
    $controls.Export.Add_Click({if ($null -eq $state.Last) {$controls.Message.Text='Kein Ergebnis vorhanden.'; return}; $dialog=New-Object Microsoft.Win32.SaveFileDialog; $dialog.Filter='JSON|*.json'; if ($dialog.ShowDialog()) {$state.Last | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $dialog.FileName -Encoding UTF8; $controls.Message.Text='Ergebnis gespeichert.'}} )
    $controls.QosCreate.Add_Click({
        if (-not (Test-TGFNetworkLabAdmin)) {$controls.Message.Text='Im Hauptfenster das Netzwerklabor per Rechtsklick als Administrator öffnen.'; return}
        Add-Type -AssemblyName Microsoft.VisualBasic; $rate=[Microsoft.VisualBasic.Interaction]::InputBox((& $translate 'Grenze in Bit pro Sekunde, z. B. 10000000:'),(& $translate 'Temporäre QoS-Regel')); $number=0L
        if (-not [long]::TryParse($rate,[ref]$number)) {return}; $program=$controls.Program.Text.Trim()
        if ([Windows.MessageBox]::Show((& $translate ('QoS für {0} auf {1} Bit/s begrenzen? Die Regel ist bis zum Entfernen oder Neustart aktiv.' -f $program,$number)),'QoS','YesNo','Warning') -eq 'Yes') {& $run 'QosCreate' @{Program=$program;BitsPerSecond=$number}}
    } )
    $controls.QosRemove.Add_Click({
        if (-not (Test-TGFNetworkLabAdmin)) {$controls.Message.Text='Im Hauptfenster das Netzwerklabor per Rechtsklick als Administrator öffnen.'; return}
        Add-Type -AssemblyName Microsoft.VisualBasic; $name=[Microsoft.VisualBasic.Interaction]::InputBox((& $translate 'Vollständiger TGF5-Temporary-Regelname:'),(& $translate 'QoS entfernen')); if (-not $name) {return}
        if ([Windows.MessageBox]::Show((& $translate ('Regel {0} entfernen?' -f $name)),'QoS','YesNo','Warning') -eq 'Yes') {& $run 'QosRemove' @{Name=$name}}
    } )
    foreach ($action in @('Backup','Reset','Restore')) {
        $controls[$action].Tag=$action
        $controls[$action].Add_Click({
            $action=[string]$this.Tag
            if ($action -ne 'Backup' -and -not (Test-TGFNetworkLabAdmin)) {$controls.Message.Text='Im Hauptfenster das Netzwerklabor per Rechtsklick als Administrator öffnen.'; return}
            $index=0
            if ($action -ne 'Restore') {try{$index=& $getAdapterIndex}catch{$controls.Message.Text=$_.Exception.Message;return}}
            if ($action -eq 'Restore') {$dialog=New-Object Microsoft.Win32.OpenFileDialog} else {$dialog=New-Object Microsoft.Win32.SaveFileDialog; $dialog.OverwritePrompt=$true}
            $dialog.Filter='JSON|*.json'; if (-not $dialog.ShowDialog()) {return}
            if ($action -eq 'Reset' -and [Windows.MessageBox]::Show((& $translate ('DNS der Schnittstelle {0} auf automatisch stellen? Vorher wird die Sicherung gespeichert.' -f $index)),'DNS','YesNo','Warning') -ne 'Yes') {return}
            if ($action -eq 'Restore' -and [Windows.MessageBox]::Show((& $translate 'DNS-Quellen und MTU aus dieser Sicherung wiederherstellen?'),(& $translate 'Wiederherstellen'),'YesNo','Warning') -ne 'Yes') {return}
            switch ($action) {'Backup' {& $run $action @{InterfaceIndex=$index;Path=$dialog.FileName}}; 'Reset' {& $run $action @{InterfaceIndex=$index;BackupPath=$dialog.FileName}}; 'Restore' {& $run $action @{Path=$dialog.FileName}}}
        } )
    }
    $window.Add_Closing({param($sender,$eventArgs) if ($state.Job) {$eventArgs.Cancel=$true; $controls.Message.Text='Laufenden Auftrag zuerst abbrechen oder beenden.'}} )
    $window.Add_Closed({$state.Timer.Stop();foreach ($name in @($state.OwnedQos)) {try {Remove-TGFNetworkLabQos -Name $name | Out-Null} catch {Write-Warning "QoS $name konnte nicht entfernt werden: $_"}}} )
    $(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()}) | Out-Null
}
