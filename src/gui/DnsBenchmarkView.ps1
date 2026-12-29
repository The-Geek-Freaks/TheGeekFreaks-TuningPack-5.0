#Requires -Version 5.1
function ConvertTo-TGFDnsEnglish {
 param([string]$Text)
 if(-not ('TgfLanguage' -as [type]) -or -not [TgfLanguage]::English){return $Text}
 $exact=@{'Ungefiltert'='Unfiltered';'Sicherheit'='Security';'Familie'='Family';'Werbung'='Ads';'Malwarefilter'='Malware filter';'Werbefilter'='Ad filter';'Unbekannt'='Unknown';'Hauptserver'='Primary';'Ersatzserver'='Secondary';'Netzwechsel'='Network changed';'Private Adresse'='Private address';'Vollständig'='Complete';'Keine Adresse'='No address';'Lücken'='Incomplete';'TLS-Fehler'='TLS error';'Keine Empfehlung: Adapter oder DNS-Konfiguration wechselte während der Messung.'='No recommendation: the adapter or DNS configuration changed during the measurement.';'Keine Empfehlung: Mindestens ein Resolver lieferte für einen öffentlichen Testnamen eine private Adresse. Split-DNS, Filter oder Umleitung sind mögliche Ursachen; dies ist kein Beweis für Manipulation.'='No recommendation: a resolver returned a private address for a public test name. Split DNS, filtering or redirection may explain this; it does not prove tampering.';'Keine Empfehlung: Ähnliche Zeiten können auf gemeinsamen Cache oder DNS-Umleitung hinweisen. Das ist kein Nachweis einer Umleitung.'='No recommendation: similar timings can indicate a shared cache or DNS redirection. This does not prove redirection.';'DoH: Private Antwort auf öffentlichen Testnamen; keine Rangfolge. Split-DNS oder Filter sind mögliche Ursachen.'='DoH: a public test name returned a private address; no ranking. Split DNS or filtering may explain this.';'DoH: Kein Anbieter beantwortete alle fünf Kontrollnamen positiv.'='DoH: no provider returned positive answers for all five test names.';'DoH: Kein klarer Zeitvorteil unter 1 ms; Filterzweck und Anbieterangaben beachten.'='DoH: no clear timing advantage below 1 ms; consider filtering purpose and provider information.'}
 if($exact.ContainsKey($Text)){return $exact[$Text]}
 $v=$Text
 $subs=[ordered]@{'Keine Empfehlung für '='No recommendation for ';': Beide Server eines Anbieters müssen vollständig antworten. Ausfälle und Filter in der Tabelle prüfen.'=': both servers of a provider must respond completely. Check failures and filters in the table.';'Kein klarer Zeitvorteil für '='No clear timing advantage for ';': Die besten vollständigen Anbieter liegen bei Median und p95 unter 1 ms auseinander. Zweck, Filter und Datenschutz prüfen; UDP ist unverschlüsselt.'=': the best complete providers differ by less than 1 ms in median and p95. Review purpose, filtering and privacy; UDP is unencrypted.';'Vorschlag für '='Suggestion for ';'beide Server vollständig, mittlerer Median '='both servers complete, mean median ';'schlechterer p95 '='higher p95 ';'Nur fünf Testnamen; Filterwirkung und Datenschutz sind nicht gemessen. UDP ist unverschlüsselt.'='Only five test names; filtering effectiveness and privacy were not measured. UDP is unencrypted.';'DoH-Vergleich: '='DoH comparison: ';' ms; nur fünf öffentliche Namen.'=' ms; only five public names.';'ungefiltert'='unfiltered';'Sicherheit'='Security';'Familie'='Family';'Werbung'='Ads'}
 foreach($key in $subs.Keys){$v=$v.Replace($key,$subs[$key])}
 return $v
}
function Show-TGFDnsBenchmark {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework
    $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="TGF 5.0 · DNS-Benchmark" Width="1040" Height="720" MinWidth="740" MinHeight="500"
    FontFamily="Segoe UI" Foreground="#F4F6FF" Background="#131218" FontSize="14" WindowStartupLocation="CenterOwner" UseLayoutRounding="True">
 <Window.Resources>
  <Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F4F6FF"/></Style>

  <Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#2C293B"/><Setter Property="Foreground" Value="#D5CAEE"/><Setter Property="Padding" Value="8,9"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
  <Style TargetType="DataGridCell"><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="DataGridCell"><Border Padding="8,0" Background="{TemplateBinding Background}"><ContentPresenter VerticalAlignment="Center"/></Border></ControlTemplate></Setter.Value></Setter>
    <Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="Background" Value="#4C376C"/><Setter Property="Foreground" Value="White"/></Trigger></Style.Triggers>
  </Style>
  <Style TargetType="TextBlock" x:Key="CellText"><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="FontSize" Value="13"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 </Window.Resources>
 <Grid Margin="24,18"><Grid.RowDefinitions>
  <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
 </Grid.RowDefinitions>
 <StackPanel>
  <TextBlock Text="TGF 5.0    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/>
  <TextBlock Text="DNS-Benchmark" FontSize="26" FontWeight="Bold" Margin="0,3,0,3"/>
  <TextBlock Text="Vergleicht Haupt- und Ersatzserver mit dem Adapter-DNS. Die Messung ändert keine Einstellungen." TextWrapping="Wrap" Foreground="#C5C6D9"/>
 </StackPanel>
 <WrapPanel Grid.Row="1" Margin="0,16,0,6">
   <TextBlock Text="Zweck" Margin="0,7,8,0"/>
   <ComboBox x:Name="Profile" Width="160" Height="32" Padding="7,5" Margin="0,0,14,6" SelectedIndex="0" AutomationProperties.Name="DNS-Vergleichsprofil">
    <ComboBoxItem Tag="Standard">Schnellvergleich</ComboBoxItem><ComboBoxItem Tag="Ungefiltert">Ungefiltert</ComboBoxItem><ComboBoxItem Tag="Sicherheit">Schutz vor Malware</ComboBoxItem><ComboBoxItem Tag="Familie">Familienfilter</ComboBoxItem><ComboBoxItem Tag="Werbung">Werbung &amp; Tracker</ComboBoxItem><ComboBoxItem Tag="Alle">Profi · alle Dienste</ComboBoxItem>
   </ComboBox>
   <TextBlock Text="Anfragen je Server" Margin="0,7,10,0"/>
   <ComboBox x:Name="Number" Width="76" Height="32" Padding="8,5" Margin="0,0,18,6" SelectedIndex="1" AutomationProperties.Name="Anfragen je Server"><ComboBoxItem>5</ComboBoxItem><ComboBoxItem>10</ComboBoxItem><ComboBoxItem>20</ComboBoxItem><ComboBoxItem>40</ComboBoxItem></ComboBox>
   <TextBlock Text="Transport" Margin="0,7,8,0"/>
   <ComboBox x:Name="Transport" Width="82" Height="32" Padding="6,5" Margin="0,0,12,6" SelectedIndex="0" AutomationProperties.Name="DNS-Transport"><ComboBoxItem>IPv4</ComboBoxItem><ComboBoxItem>IPv6</ComboBoxItem></ComboBox>
   <TextBlock Text="Antworttyp" Margin="0,7,10,0"/>
   <ComboBox x:Name="Record" Width="92" Height="32" Padding="8,5" SelectedIndex="0" Margin="0,0,18,6" AutomationProperties.Name="DNS-Eintragstyp"><ComboBoxItem>A</ComboBoxItem><ComboBoxItem>AAAA</ComboBoxItem></ComboBox>
   <Button x:Name="Start" Content="Vergleich starten" Background="#7950C9" FontWeight="SemiBold"/>
   <Button x:Name="DoH" Content="DoH testen · experimentell"/>
   <Button x:Name="Stop" Content="Abbrechen" IsEnabled="False"/>
   <Button x:Name="Load" Content="JSON öffnen"/>
   <Button x:Name="Save" Content="JSON speichern" IsEnabled="False"/>
   <Expander x:Name="Expert" Header="Profi: Anbieter selbst auswählen" Foreground="#E8DEFF" Margin="8,4,0,6" Width="310">
    <StackPanel><TextBlock Text="Mehrfachauswahl ersetzt die Anbietermenge; der Zweck bestimmt die Empfehlung." TextWrapping="Wrap" FontSize="11"/><ListBox x:Name="Providers" Height="100" SelectionMode="Extended" DisplayMemberPath="Label" Background="#262530" Foreground="White" AutomationProperties.Name="DNS-Anbieter auswählen"/></StackPanel>
   </Expander>
 </WrapPanel>
 <Border Grid.Row="2" Padding="14,11" CornerRadius="7" Background="#2A223E">
  <StackPanel>
   <TextBlock x:Name="Headline" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap" Text="Fünf öffentliche Testnamen · unverschlüsseltes UDP"/>
   <TextBlock x:Name="Hint" Text="Alle Server erhalten dieselben Namen. Klicke anschließend auf eine Zeile für die Einzelzeiten." Foreground="#C7B8E1" TextWrapping="Wrap" Margin="0,4,0,0"/>
  </StackPanel>
 </Border>
 <ProgressBar Grid.Row="3" x:Name="Progress" Height="4" Margin="0,10,0,10" Maximum="1" Value="0" Foreground="#B58AFC" Background="#282532" BorderThickness="0"/>
 <DataGrid Grid.Row="4" x:Name="Rows" Background="#191A22" BorderBrush="#3B3848" HeadersVisibility="Column" AutoGenerateColumns="False"
    CanUserReorderColumns="False" CanUserAddRows="False" IsReadOnly="True" RowHeight="32" RowBackground="#1F202A" AlternatingRowBackground="#242532" SelectionMode="Single"
    HorizontalGridLinesBrush="#303141" GridLinesVisibility="Horizontal" HorizontalScrollBarVisibility="Auto">
   <DataGrid.Columns>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Server" Width="*" MinWidth="209" Binding="{Binding Server}"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Rolle" Width="116" Binding="{Binding Role}"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Zweck" Width="100" Binding="{Binding Purpose}"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Adapter" Width="86" Binding="{Binding Adapter}"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Treffer" Width="100" Binding="{Binding Answers}" SortMemberPath="Received"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Median ms" Width="108" Binding="{Binding MedianMs,StringFormat={}{0:N3},TargetNullValue=–}"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="p95 ms" Width="95" Binding="{Binding P95Ms,StringFormat={}{0:N3},TargetNullValue=–}"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Timeouts" Width="92" Binding="{Binding Timeouts}"/>
    <DataGridTextColumn ElementStyle="{StaticResource CellText}" Header="Wertung" Width="128" Binding="{Binding Rating}"/>
   </DataGrid.Columns>
 </DataGrid>
 <TextBox Grid.Row="5" x:Name="Detail" Height="96" Padding="8" Margin="0,8,0,6" Foreground="#E8DEFF" Background="#1E1A2C" BorderThickness="0" TextWrapping="Wrap" IsReadOnly="True" VerticalScrollBarVisibility="Auto" Text="Fünf öffentliche Testnamen. Transport IPv4 oder IPv6 bestimmt den Weg zum Resolver; A oder AAAA bestimmt den Antworttyp. UDP ist unverschlüsselt. Danach prüft Windows die fünf Namen über den Systemresolver."/>
 <TextBlock Grid.Row="6" TextWrapping="Wrap" FontSize="12" Foreground="#BABACE" Text="Nur vollständige Reihen zählen. Die Zahl in „Adapter“ zeigt die konfigurierte Position. Caches, Filter und VPN können das Ergebnis beeinflussen. Die Windows-Kontrolle kann aus dem Cache stammen und zählt separat."/>
 </Grid>
</Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup))
    try { $w=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }
    if ($Owner) { $w.Owner=$Owner }
    $w.Language=[Windows.Markup.XmlLanguage]::GetLanguage('de-DE')
    $w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $w.MaxWidth=[Windows.SystemParameters]::WorkArea.Width
    $ui=@{}
    foreach ($n in 'Profile','Providers','Expert','Number','Transport','Record','Start','DoH','Stop','Load','Save','Headline','Hint','Progress','Rows','Detail') {
        $ui[$n]=$w.FindName($n)
        if (-not $ui[$n]) { throw "Fehlendes Steuerelement $n" }
    }
    $en=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    $engine=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\DnsBenchmark.ps1'
    . $engine
    $catalog=Get-TGFDnsCatalog
    $ui.Providers.ItemsSource=@(foreach($id in @($catalog.Keys|Sort-Object)){$provider=$catalog[$id];[pscustomobject]@{Id=$id;Label=((ConvertTo-TGFDnsEnglish $provider.Name)+' · '+(ConvertTo-TGFDnsEnglish $provider.Purpose))}})
    $state=@{Worker=$null;Handle=$null;Report=$null;Sync=$null;Mode='UDP'}
    $timer=[Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[timespan]::FromMilliseconds(100)
    $ui.Rows.Add_SelectionChanged({
        $row=$ui.Rows.SelectedItem
        if (-not $row) {return}
        $times=foreach ($s in $row.Samples) { if($s.Status -eq 'OK') { '{0}  {1:N2} ms' -f $s.Domain,$s.Ms } elseif($s.Status -eq 'NoData') { $(if($en){"$($s.Domain)  no address"}else{"$($s.Domain)  ohne Adresse"}) } else { "$($s.Domain)  $($s.Status)" } }
        if($row.Role -eq 'DoH'){
            $ui.Detail.Text=if($en){"DNS over HTTPS · $($row.Purpose) · $($row.Source)"+[Environment]::NewLine+'Five A queries over HTTPS. No UDP rating or DNS settings changed.'+[Environment]::NewLine+($times -join '    ·    ')}else{"DNS über HTTPS · $($row.Purpose) · $($row.Source)"+[Environment]::NewLine+'Fünf A-Abfragen über HTTPS. Keine UDP-Wertung oder Änderung der DNS-Einstellungen.'+[Environment]::NewLine+($times -join '    ·    ')}
            $ui.Detail.ScrollToHome()
            return
        }
        $first=if ($null -ne $row.FirstPassMs) {'{0:N3} ms' -f $row.FirstPassMs} else {'–'}
        $repeat=if ($null -ne $row.RepeatMs) {'{0:N3} ms' -f $row.RepeatMs} else {'–'}
        $maximum=if ($null -ne $row.MaxMs) {'{0:N3} ms' -f $row.MaxMs} else {'–'}
        $windows=foreach($item in $state.Report.WindowsControl){ "$($item.Domain) ($($item.Records))" }
        $ecs=if($row.Server -match '\+ ECS'){'ECS: Der Anbieter kann einen Teilnetz-Hinweis an autoritative DNS-Server weitergeben.'}else{''}
        $linked=if($row.Server -eq 'NextDNS'){'NextDNS: Individuelle Einstellungen können eine Profilbindung bzw. verknüpfte IP benötigen; diese Messung prüft die Bindung nicht.'}else{''}
        $info=@("Zweck: $($row.Purpose) · Anbieterquelle: $($row.Source)",$ecs,$linked)|Where-Object {$_}
        $ui.Detail.Text=(($info -join [Environment]::NewLine) + [Environment]::NewLine + "Filter und Datenschutz wurden nicht gemessen; ähnliche Laufzeiten können auf einen gemeinsamen Cache oder eine DNS-Umleitung hinweisen." + [Environment]::NewLine + "Erste fünf · Median $first      Wiederholungen · Median $repeat      Maximum $maximum" + [Environment]::NewLine + 'Windows · Anzahl Adressen   ' + ($windows -join '   ') + [Environment]::NewLine + ($times -join '    ·    '))
        if($en){
            $info=@("Purpose: $($row.Purpose) · Provider source: $($row.Source)")
            if($ecs){$info+='ECS: the provider may forward a subnet hint to authoritative DNS servers.'}
            if($linked){$info+='NextDNS: custom settings may require a profile or linked IP; this measurement does not verify that link.'}
            $ui.Detail.Text=($info -join [Environment]::NewLine)+[Environment]::NewLine+'Filtering and privacy were not measured. Similar timings may indicate a shared cache or DNS redirection.'+[Environment]::NewLine+"First five · median $first      Repeats · median $repeat      Maximum $maximum"+[Environment]::NewLine+'Windows · address count   '+($windows -join '   ')+[Environment]::NewLine+($times -join '    ·    ')
        }
        $ui.Detail.ScrollToHome()
    }.GetNewClosure())
    $display={
        param($data)
        $state.Report=$data
        $list=@(foreach($row in $data.Results) {
            [pscustomobject]@{
                Server=(ConvertTo-TGFDnsEnglish $row.Server); Role=(ConvertTo-TGFDnsEnglish $row.Role); Purpose=if($row.Purpose){ConvertTo-TGFDnsEnglish $row.Purpose}else{ConvertTo-TGFDnsEnglish 'Unbekannt'}; Source=$row.Source; Adapter=if($row.Reference){[string]$row.Reference}else{'–'};
                FirstPassMs=$row.FirstPassMs; RepeatMs=$row.RepeatMs; MaxMs=$row.MaxMs
                Answers="$($row.Received) / $($row.Requested)"; Received=$row.Received
                MedianMs=$row.MedianMs; P95Ms=$row.P95Ms; Timeouts=$row.Timeouts; PrivateAddresses=$row.PrivateAddresses; Samples=$row.Samples
                Rating=ConvertTo-TGFDnsEnglish $(if($data.ContextChanged){'Netzwechsel'}elseif($row.PrivateAddresses -gt 0){'Private Adresse'}elseif($row.Eligible){'Vollständig'}elseif($row.Empty -eq $row.Requested){'Keine Adresse'}else{'Lücken'})
            }
        })
        $ui.Rows.ItemsSource=$list
        $ui.Rows.SelectedIndex=0
        $ui.Headline.Text=if($data.Recommendation){ConvertTo-TGFDnsEnglish $data.Recommendation}else{ConvertTo-TGFDnsEnglish $data.Summary}
        $ui.Hint.Text="$($data.Protocol) · $($data.Record) · $($data.Answered) von $($data.Requests) mit Adresse · $($data.Empty) ohne Adresse · $($data.Timeouts) Timeouts · $($data.PrivateAddresses) private Antworten · Windows-Kontrolle $($data.WindowsResolved)/$($data.Domains.Count) Namen"
        if($en){$ui.Hint.Text="$($data.Protocol) · $($data.Record) · $($data.Answered) of $($data.Requests) with addresses · $($data.Empty) without addresses · $($data.Timeouts) timeouts · $($data.PrivateAddresses) private answers · Windows check $($data.WindowsResolved)/$($data.Domains.Count) names"}
        $ui.Progress.Value=1
        $ui.Save.IsEnabled=$true
    }.GetNewClosure()
    $displayDoh={
        param($data)
        $state.Report=$null;$ui.Save.IsEnabled=$false
        $list=@(foreach($row in $data.Results){
            $private=@($row.Samples|Where-Object Status -eq 'PrivateAddress').Count
            [pscustomobject]@{Server=$row.Server;Role='DoH';Purpose=(ConvertTo-TGFDnsEnglish $row.Purpose);Source=$row.Source;Adapter='–';FirstPassMs=$null;RepeatMs=$null;MaxMs=$null;Answers="$($row.Received) / $($row.Requested)";Received=$row.Received;MedianMs=$row.MedianMs;P95Ms=$null;Timeouts=$row.Timeouts;PrivateAddresses=$private;Samples=$row.Samples;Rating=ConvertTo-TGFDnsEnglish $(if($private){'Private Adresse'}elseif($row.Eligible){'Vollständig'}elseif(@($row.Samples|Where-Object Status -like 'TLS-*').Count){'TLS-Fehler'}elseif(@($row.Samples|Where-Object Status -like 'WinHTTP*').Count){'WinHTTP'}else{'Lücken'})}
        })
        $ui.Rows.ItemsSource=$list;$ui.Rows.SelectedIndex=0
        $ui.Headline.Text=ConvertTo-TGFDnsEnglish $data.Summary
        $ui.Hint.Text="DoH · $($data.Answered) von $($data.Requests) positiven Antworten · eigenes Experiment, kein UDP-Ranking. $($data.Note)"
        if($en){$ui.Hint.Text="DoH · $($data.Answered) of $($data.Requests) positive answers · separate experiment, not a UDP ranking. HTTPS uses Windows certificate checks and the system proxy. The system resolver may resolve DoH hostnames. A new connection is made for each query. Filtering and privacy were not assessed."}
        $ui.Progress.Value=1
    }.GetNewClosure()
    $finish={
        $timer.Stop()
        if ($state.Worker) { $state.Worker.Dispose(); $state.Worker=$null }
        $ui.Stop.IsEnabled=$false
        foreach($key in 'Profile','Providers','Expert','Number','Transport','Record','Start','DoH','Load') { $ui[$key].IsEnabled=$true }
    }.GetNewClosure()
    $timer.Add_Tick({
        if (-not $state.Worker) { return }
        if ($state.Sync.Total) {
            $ui.Progress.Value=[Math]::Min(1.0,$state.Sync.Done/[double]$state.Sync.Total)
            $ui.Hint.Text=if($en){"$($state.Sync.Done) of $($state.Sync.Total) requests · $($state.Sync.Current)"}else{"$($state.Sync.Done) von $($state.Sync.Total) Anfragen · $($state.Sync.Current)"}
        }
        if (-not $state.Handle.IsCompleted) {return}
        try {
            $data=@($state.Worker.EndInvoke($state.Handle))[-1]
            if ($state.Sync.CancelRequested) {throw 'Abgebrochen.'}
            if ($state.Worker.HadErrors) {throw $state.Worker.Streams.Error[0]}
            if (-not $data.Results) {throw 'Keine Messergebnisse.'}
            if($state.Mode -eq 'DoH'){
                if($data.Schema -cne 'tgf-doh-v1'){throw 'Ungültiges DoH-Ergebnis.'}
                & $displayDoh $data
            }else{
                & $display $data
                try {
                    . $engine
                    $candidate=Save-TGFDnsRankingCandidate -Result $data
                    $ui.Hint.Text+=[Environment]::NewLine+$candidate.Message
                } catch { $ui.Hint.Text+=[Environment]::NewLine+('Lokales Ranking nicht aktualisiert: '+$_.Exception.Message) }

            }

        } catch {
            $ui.Headline.Text=if ($state.Sync.CancelRequested) { if($en){'Measurement canceled.'}else{'Messung abgebrochen.'} } else { if($en){"Measurement failed. $($_.Exception.Message)"}else{"Messung fehlgeschlagen. $($_.Exception.Message)"} }
            $ui.Hint.Text=if($en){'No rating. You can start a new comparison.'}else{'Keine Wertung. Du kannst einen neuen Vergleich starten.'}
            if($state.Mode -ne 'DoH'){try{. $engine;$null=Save-TGFDnsRankingCandidate -Result $null}catch{$ui.Hint.Text+=' Lokaler Kandidat konnte nicht sicher entfernt werden: '+$_.Exception.Message}}
        } finally { & $finish }
    }.GetNewClosure())
    $ui.Start.Add_Click({
        if ($state.Worker) { return }
        try { . $engine; $null=Save-TGFDnsRankingCandidate -Result $null }
        catch { $ui.Headline.Text='Messung nicht gestartet: Alter Rankingkandidat konnte nicht sicher entfernt werden.';$ui.Hint.Text=$_.Exception.Message;return }
        $state.Mode='UDP';$state.Report=$null; $ui.Save.IsEnabled=$false
        $ui.Rows.ItemsSource=$null; $ui.Detail.Clear(); $ui.Progress.Value=0
        $ui.Headline.Text=if($en){'DNS requests in progress…'}else{'DNS-Anfragen laufen …'}; $ui.Hint.Text=if($en){'Reading DNS configuration for the connected adapter.'}else{'Ermittle die DNS-Konfiguration des verbundenen Adapters.'}
        foreach($key in 'Profile','Providers','Expert','Start','DoH','Number','Transport','Record','Load') { $ui[$key].IsEnabled=$false }
        $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Total=0;Done=0})
        $ui.Stop.IsEnabled=$true
        try {
            $state.Worker=[PowerShell]::Create()
            $null=$state.Worker.AddScript('param($engine,$count,$record,$sync,$profile,$providerIds,$transport) $ErrorActionPreference="Stop"; . $engine; Start-TGFDnsBenchmark -Count $count -Record $record -Sync $sync -Profile $profile -ProviderIds $providerIds -Transport $transport').AddArgument($engine).AddArgument([int]$ui.Number.SelectedItem.Content).AddArgument([string]$ui.Record.SelectedItem.Content).AddArgument($state.Sync).AddArgument([string]$ui.Profile.SelectedItem.Tag).AddArgument([string[]]@($ui.Providers.SelectedItems | ForEach-Object { $_.Id })).AddArgument([string]$ui.Transport.SelectedItem.Content)
            $state.Handle=$state.Worker.BeginInvoke()
            $timer.Start()
        } catch { $ui.Headline.Text=$_.Exception.Message; $ui.Hint.Text=if($en){'Could not start.'}else{'Start fehlgeschlagen.'}; & $finish }
    }.GetNewClosure())
    $ui.DoH.Add_Click({
        if($state.Worker){return}
        $notice=if($en){"The experimental DoH comparison sends five public test names over HTTPS to Cloudflare, Google, Quad9, DNS.SB, AdGuard and Control D. Quad9 filters malware; AdGuard also filters ads. Windows may resolve the DoH hostnames using the system resolver and configured system proxy. No DNS settings are changed and no UDP ranking is produced. Run the test?"}else{"Der experimentelle DoH-Vergleich sendet fünf öffentliche Testnamen per HTTPS an cloudflare-dns.com, dns.google, dns.quad9.net, doh.dns.sb, dns.adguard-dns.com und freedns.controld.com. Quad9 filtert Malware, AdGuard auch Werbung. Windows kann die DoH-Hostnamen zunächst über den Systemresolver auflösen und einen konfigurierten Systemproxy verwenden. Es werden keine DNS-Einstellungen geändert und kein UDP-Ranking erstellt. Jetzt testen?"}
        if([Windows.MessageBox]::Show($notice,'DoH-Test','YesNo','Question') -ne 'Yes'){return}
        $state.Mode='DoH';$state.Report=$null;$ui.Save.IsEnabled=$false;$ui.Rows.ItemsSource=$null;$ui.Detail.Clear();$ui.Progress.Value=0
        $ui.Headline.Text=if($en){'DoH requests in progress…'}else{'DoH-Anfragen laufen …'};$ui.Hint.Text=if($en){'HTTPS endpoints are resolved by Windows. The measurement can be canceled.'}else{'HTTPS-Ziele werden über Windows aufgelöst. Die Messung kann abgebrochen werden.'}
        foreach($key in 'Profile','Providers','Expert','Start','DoH','Number','Transport','Record','Load'){$ui[$key].IsEnabled=$false}
        $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Total=0;Done=0});$ui.Stop.IsEnabled=$true
        try{
            $state.Worker=[PowerShell]::Create()
            $null=$state.Worker.AddScript('param($engine,$sync) $ErrorActionPreference="Stop"; . $engine; Start-TGFDohBenchmark -Sync $sync').AddArgument($engine).AddArgument($state.Sync)
            $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
        }catch{$ui.Headline.Text=$_.Exception.Message;$ui.Hint.Text=if($en){'The DoH test could not be started.'}else{'DoH-Test konnte nicht gestartet werden.'};& $finish}
    }.GetNewClosure())
    $ui.Stop.Add_Click({ if ($state.Worker) {$state.Sync.CancelRequested=$true;$ui.Stop.IsEnabled=$false;$ui.Headline.Text=if($en){'Cancellation requested…'}else{'Abbruch angefordert …'}} }.GetNewClosure())
    $ui.Load.Add_Click({
        if ($state.Worker) {return}
        $dialog=[Microsoft.Win32.OpenFileDialog]::new()
        $dialog.Filter='TGF DNS-Messung (*.json)|*.json'
        if (-not $dialog.ShowDialog($w)) {return}
        try {
            $file=Get-Item -LiteralPath $dialog.FileName -ErrorAction Stop
            if ($file.Length -gt 1MB) {throw 'Datei größer als 1 MiB.'}
            . $engine
            $import=Import-TGFDnsBenchmark -Json ([IO.File]::ReadAllText($file.FullName))
            $ui.Record.SelectedIndex=if ($import.Record -eq 'A'){0}else{1}
            $ui.Transport.SelectedIndex=if ($import.Transport -eq 'IPv6'){1}else{0}
            foreach($item in $ui.Profile.Items){if([string]$item.Tag -eq [string]$import.Profile){$ui.Profile.SelectedItem=$item}}
            $ui.Providers.UnselectAll()
            foreach ($item in $ui.Number.Items) { if ([int]$item.Content -eq $import.Count) { $ui.Number.SelectedItem=$item } }
            & $display $import
            $ui.Hint.Text=$(if($en){'File · '}else{'Datei · '})+$ui.Hint.Text
        } catch { $ui.Hint.Text=$(if($en){'Open failed. '}else{'Öffnen fehlgeschlagen. '})+$_.Exception.Message }
    }.GetNewClosure())
    $ui.Save.Add_Click({
        if (-not $state.Report) {return}
        $dialog=[Microsoft.Win32.SaveFileDialog]::new()
        $dialog.Filter='DNS-Messung (*.json)|*.json';$dialog.FileName='TGF-DNS-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json'
        if ($dialog.ShowDialog($w)) {
            try { $state.Report | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop; $ui.Hint.Text=if($en){'Measurement saved.'}else{'Messung gespeichert.'} }
            catch { $ui.Hint.Text=$(if($en){'Save failed. '}else{'Speichern fehlgeschlagen. '})+$_ }
        }
    }.GetNewClosure())
    $w.Add_Closing({param($sender,$eventArgs) if($state.Worker){$state.Sync.CancelRequested=$true} }.GetNewClosure())
    $w.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose();$state.Worker=$null}}.GetNewClosure())
    if($SelfTest) {
        try {
            & $display @{Record='A';Summary='Test';Results=@(@{Server='Test';Role='Position 1';Received=1;Requested=1;Reference=1;Eligible=$true;Samples=@(@{Status='OK';Ms=5;Domain='example.com'})})}
            if($ui.Rows.Items.Count -ne 1 -or $ui.Detail.Text -notmatch 'example.com' -or -not $ui.Save.IsEnabled){throw 'DNS-Anzeige fehlerhaft'}
            & $displayDoh @{Summary='DoH';Results=@(@{Server='Test';Purpose='Test';Received=1;Requested=1;Eligible=$true;Samples=@(@{Status='OK';Ms=5;Domain='example.com'})})}
            if($ui.Rows.Items.Count -ne 1 -or $ui.Detail.Text -notmatch 'DNS (über|over) HTTPS' -or $ui.Save.IsEnabled -or $state.Report){throw 'DoH-Anzeige vermischt Messverfahren.'}
            return @{Success=$true}
        } finally {$w.Close()}
    }
    $null=$w.ShowDialog()
}
