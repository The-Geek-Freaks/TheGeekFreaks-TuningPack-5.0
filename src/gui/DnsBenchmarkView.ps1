#Requires -Version 5.1
function ConvertTo-TGFDnsEnglish {
 param([string]$Text)
 if(-not ('TgfLanguage' -as [type]) -or -not [TgfLanguage]::English){return $Text}
 $exact=@{'Ungefiltert'='Unfiltered';'Sicherheit'='Security';'Familie'='Family';'Werbung'='Ads';'Malwarefilter'='Malware filter';'Werbefilter'='Ad filter';'Unbekannt'='Unknown';'Hauptserver'='Primary';'Ersatzserver'='Secondary';'Netzwechsel'='Network changed';'Private Adresse'='Private address';'Vollständig'='Complete';'Keine Adresse'='No address';'Lücken'='Incomplete';'TLS-Fehler'='TLS error';'Keine Empfehlung: Adapter oder DNS-Konfiguration wechselte während der Messung.'='No recommendation: the adapter or DNS configuration changed during the measurement.';'Keine Empfehlung: Mindestens ein Resolver lieferte für einen öffentlichen Testnamen eine private Adresse. Split-DNS, Filter oder Umleitung sind mögliche Ursachen; dies ist kein Beweis für Manipulation.'='No recommendation: a resolver returned a private address for a public test name. Split DNS, filtering or redirection may explain this; it does not prove tampering.';'Keine Empfehlung: Ähnliche Zeiten können auf gemeinsamen Cache oder DNS-Umleitung hinweisen. Das ist kein Nachweis einer Umleitung.'='No recommendation: similar timings can indicate a shared cache or DNS redirection. This does not prove redirection.';'DoH: Private Antwort auf öffentlichen Testnamen; keine Rangfolge. Split-DNS oder Filter sind mögliche Ursachen.'='DoH: a public test name returned a private address; no ranking. Split DNS or filtering may explain this.';'DoH: Kein Anbieter beantwortete alle fünf Kontrollnamen positiv.'='DoH: no provider returned positive answers for all five test names.';'DoH: Kein klarer Zeitvorteil unter 1 ms; Filterzweck und Anbieterangaben beachten.'='DoH: no clear timing advantage below 1 ms; consider filtering purpose and provider information.'
  'Keine Bestenliste: Adapter oder DNS-Konfiguration wechselte während der Messung.'='No fastest list: the adapter or DNS configuration changed during the measurement.'
  'Keine Bestenliste: Kein Anbieter hat mit Haupt- und Ersatzserver vollständig geantwortet.'='No fastest list: no provider answered completely with both its primary and secondary server.'
  'Vorsicht: Mindestens ein Resolver lieferte eine private Adresse. Bei Umleitung oder Split-DNS sagt die Rangfolge wenig aus.'='Caution: at least one resolver returned a private address. With redirection or split DNS the ranking says little.'
  'Vorsicht: Alle Zeiten liegen sehr dicht beieinander. Ein gemeinsamer Cache oder eine DNS-Umleitung ist möglich; ein Wechsel bringt dann wenig.'='Caution: all timings are very close together. A shared cache or DNS redirection is possible; switching then gains little.'
  'Die schnellsten Anbieter liegen unter 1 ms auseinander. Zweck und Filter dürfen dann entscheiden.'='The fastest providers are less than 1 ms apart. Purpose and filtering may then decide.'
  'Rangfolge nach dem mittleren Median von Haupt- und Ersatzserver. Nur fünf Testnamen; Filterwirkung und Datenschutz sind nicht gemessen.'='Ranked by the mean median of the primary and secondary server. Only five test names; filtering and privacy were not measured.'}
 if($exact.ContainsKey($Text)){return $exact[$Text]}
 $v=$Text.Replace('Ungefiltert:', 'Unfiltered:')
 $subs=[ordered]@{'Keine Empfehlung für '='No recommendation for ';': Beide Server eines Anbieters müssen vollständig antworten. Ausfälle und Filter in der Tabelle prüfen.'=': both servers of a provider must respond completely. Check failures and filters in the table.';'Kein klarer Zeitvorteil für '='No clear timing advantage for ';': Die besten vollständigen Anbieter liegen bei Median und p95 unter 1 ms auseinander. Zweck, Filter und Datenschutz prüfen; UDP ist unverschlüsselt.'=': the best complete providers differ by less than 1 ms in median and p95. Review purpose, filtering and privacy; UDP is unencrypted.';'Vorschlag für '='Suggestion for ';'beide Server vollständig, mittlerer Median '='both servers complete, mean median ';'schlechterer p95 '='higher p95 ';'Nur fünf Testnamen; Filterwirkung und Datenschutz sind nicht gemessen. UDP ist unverschlüsselt.'='Only five test names; filtering effectiveness and privacy were not measured. UDP is unencrypted.';'DoH-Vergleich: '='DoH comparison: ';' ms; nur fünf öffentliche Namen.'=' ms; only five public names.';'ungefiltert'='unfiltered';'Sicherheit'='Security';'Familie'='Family';'Werbung'='Ads'}
 foreach($key in $subs.Keys){$v=$v.Replace($key,$subs[$key])}
 return $v
}
function Show-TGFDnsBenchmark {
    param($Owner,[switch]$SelfTest)
    $translateDns=${function:ConvertTo-TGFDnsEnglish}
    Add-Type -AssemblyName PresentationFramework
    $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="TGF 5.0.2 · DNS-Benchmark" Width="1040" Height="720" MinWidth="740" MinHeight="500"
    FontFamily="Segoe UI" Foreground="#F4F6FF" Background="#131218" FontSize="14" WindowStartupLocation="CenterOwner" UseLayoutRounding="True">
 <Window.Resources>
  <Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F4F6FF"/></Style>

  <Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#2C293B"/><Setter Property="Foreground" Value="#D5CAEE"/><Setter Property="Padding" Value="8,9"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
  <Style TargetType="DataGridCell"><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="DataGridCell"><Border Padding="8,0" Background="{TemplateBinding Background}"><ContentPresenter VerticalAlignment="Center"/></Border></ControlTemplate></Setter.Value></Setter>
    <Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="Background" Value="#4C376C"/><Setter Property="Foreground" Value="White"/></Trigger></Style.Triggers>
  </Style>
  <Style TargetType="TextBlock" x:Key="CellText"><Setter Property="Foreground" Value="#F4F6FF"/><Setter Property="FontSize" Value="13"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 </Window.Resources>
 <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
 <Grid Margin="24,18"><Grid.RowDefinitions>
  <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
 </Grid.RowDefinitions>
 <StackPanel>
  <TextBlock Text="TGF 5.0.2    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/>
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
   <Button x:Name="DoH" Content="DNS over HTTPS"/>
   <Button x:Name="DoT" Content="DNS over TLS"/>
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
 <Border Grid.Row="3" x:Name="FastBox" Padding="14,10" Margin="0,8,0,0" CornerRadius="7" Background="#16302B">
  <StackPanel>
   <DockPanel>
    <Button x:Name="Undo" IsEnabled="False" DockPanel.Dock="Right" Content="Vorherige DNS wiederherstellen" Margin="12,0,0,0" VerticalAlignment="Center" ToolTip="Stellt die Einstellung wieder her, die vor der Übernahme durch TGF aktiv war. Windows fragt nach Administratorrechten."/>
    <TextBlock Text="SCHNELLSTE DIESER MESSUNG" FontSize="11" FontWeight="ExtraBold" Foreground="#52E2A3" VerticalAlignment="Center"/>
   </DockPanel>
   <WrapPanel x:Name="Fast" Margin="0,6,0,0"/>
   <TextBlock x:Name="FastNote" Foreground="#BFE7DA" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0" Text="Nach einer Messung stehen hier die schnellsten Anbieter. Ein Klick übernimmt einen davon nach Rückfrage für den Netzwerkadapter."/>
   <TextBlock x:Name="Current" Foreground="#C5C6D9" FontSize="12" TextWrapping="Wrap" Margin="0,3,0,0"/>
  </StackPanel>
 </Border>
 <ProgressBar Grid.Row="4" x:Name="Progress" Height="4" Margin="0,10,0,10" Maximum="1" Value="0" Foreground="#B58AFC" Background="#282532" BorderThickness="0"/>
 <DataGrid Grid.Row="5" x:Name="Rows" MinHeight="180" MaxHeight="410" Background="#191A22" BorderBrush="#3B3848" HeadersVisibility="Column" AutoGenerateColumns="False"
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
 <TextBox Grid.Row="6" x:Name="Detail" Height="78" Padding="8" Margin="0,8,0,6" Foreground="#E8DEFF" Background="#1E1A2C" BorderThickness="0" TextWrapping="Wrap" IsReadOnly="True" VerticalScrollBarVisibility="Auto" Text="Fünf öffentliche Testnamen. Transport IPv4 oder IPv6 bestimmt den Weg zum Resolver; A oder AAAA bestimmt den Antworttyp. UDP ist unverschlüsselt. Danach prüft Windows die fünf Namen über den Systemresolver."/>
 <TextBlock Grid.Row="7" TextWrapping="Wrap" FontSize="12" Foreground="#BABACE" Text="Nur vollständige Reihen zählen. Die Zahl in „Adapter“ zeigt die konfigurierte Position. Caches, Filter und VPN können das Ergebnis beeinflussen. Die Windows-Kontrolle kann aus dem Cache stammen und zählt separat."/>
 </Grid>
 </ScrollViewer>
</Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup))
    try { $w=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }
    if ($Owner) { $w.Owner=$Owner }
    $w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $w.MaxWidth=[Windows.SystemParameters]::WorkArea.Width
    $ui=@{}
    foreach ($n in 'Profile','Providers','Expert','Number','Transport','Record','Start','DoH','DoT','Stop','Load','Save','Headline','Hint','Progress','Rows','Detail','FastBox','Fast','FastNote','Current','Undo') {
        $ui[$n]=$w.FindName($n)
        if (-not $ui[$n]) { throw "Fehlendes Steuerelement $n" }
    }
    $en=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    $numbers=[Globalization.CultureInfo]::GetCultureInfo($(if($en){'en-US'}else{'de-DE'}))
    $w.Language=[Windows.Markup.XmlLanguage]::GetLanguage($numbers.Name)
    $engine=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\DnsBenchmark.ps1'
    . $engine
    $catalog=Get-TGFDnsCatalog
    $ui.Providers.ItemsSource=@(foreach($id in @($catalog.Keys|Sort-Object)){$provider=$catalog[$id];[pscustomobject]@{Id=$id;Label=((& $translateDns $provider.Name)+' · '+(& $translateDns $provider.Purpose))}})
    $state=@{Worker=$null;Handle=$null;Report=$null;Sync=$null;Mode='UDP';ApplyName='';ApplyUndo=$false}
    $timer=[Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[timespan]::FromMilliseconds(100)
    # Taking over a provider is a separate, confirmed step. The measurement itself never changes a setting.
    $applyEngine=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\DnsApply.ps1'
    $launcher=Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'TGF5.exe'
    $busyKeys=@('Profile','Providers','Expert','Number','Transport','Record','Start','DoH','DoT','Load','Fast','Undo')
    $canRestore={
        . $applyEngine
        Test-TGFDnsRestoreAvailable
    }.GetNewClosure()
    $finish={
        $timer.Stop()
        if ($state.Worker) { $state.Worker.Dispose(); $state.Worker=$null }
        $ui.Stop.IsEnabled=$false
        foreach($key in $busyKeys) { $ui[$key].IsEnabled=$true }
        $ui.Undo.IsEnabled=(& $canRestore)
    }.GetNewClosure()
    # The adapter line is read in the background: the first network query of a session takes seconds
    # and must not freeze the window.
    $statusJob=@{Worker=$null;Handle=$null;Again=$false;Start=$null}
    $statusTimer=[Windows.Threading.DispatcherTimer]::new()
    $statusTimer.Interval=[timespan]::FromMilliseconds(150)
    $statusJob.Start={
        $ui.Current.Text=if($en){'Reading the DNS setting of the adapter…'}else{'DNS-Einstellung des Adapters wird gelesen …'}
        try {
            $statusJob.Worker=[PowerShell]::Create()
            $null=$statusJob.Worker.AddScript('param($engine) $ErrorActionPreference="Stop"; . $engine; Get-TGFDnsApplyStatus').AddArgument($applyEngine)
            $statusJob.Handle=$statusJob.Worker.BeginInvoke()
            $statusTimer.Start()
        } catch {
            if ($statusJob.Worker) { $statusJob.Worker.Dispose(); $statusJob.Worker=$null }
            $ui.Current.Text=$(if($en){'Adapter DNS could not be read. '}else{'Adapter-DNS nicht lesbar. '})+$_.Exception.Message
        }
    }.GetNewClosure()
    $statusTimer.Add_Tick({
        if (-not $statusJob.Worker -or -not $statusJob.Handle.IsCompleted) { return }
        $statusTimer.Stop()
        try {
            $status=@($statusJob.Worker.EndInvoke($statusJob.Handle))[-1]
            if (-not $status) { throw 'Kein Ergebnis.' }
            $parts=@(foreach($family in $status.Families){
                $kind=if($family.Source -eq 'Automatic'){if($en){'automatic'}else{'automatisch'}}else{if($en){'set by hand'}else{'von Hand gesetzt'}}
                $family.Family+' '+$kind+$(if(@($family.Servers).Count){': '+(@($family.Servers) -join ', ')}else{''})
            })
            $ui.Current.Text=$(if($en){'Adapter “{0}” now   ·   {1}'}else{'Adapter „{0}“ jetzt   ·   {1}'}) -f $status.Adapter,($parts -join '   ·   ')
        } catch { $ui.Current.Text=$(if($en){'Adapter DNS could not be read. '}else{'Adapter-DNS nicht lesbar. '})+$_.Exception.Message }
        finally { $statusJob.Worker.Dispose(); $statusJob.Worker=$null }
        # A change that finished while this read was running makes the line stale; read once more.
        if ($statusJob.Again) { $statusJob.Again=$false; & $statusJob.Start }
    }.GetNewClosure())
    $showCurrent={
        $ui.Undo.IsEnabled=(-not $state.Worker) -and (& $canRestore)
        if ($statusJob.Worker) { $statusJob.Again=$true; return }
        & $statusJob.Start
    }.GetNewClosure()
    $startApply={
        param([string]$key,[bool]$undo)
        if ($state.Worker) { return }
        $name='';$previewId=$null
        try {
            . $applyEngine
            if ($undo) {
                $question=if($en){'Restore the DNS settings from before the change? If Windows asks, use the same administrator account you used to apply the change.'}else{'Vorherige DNS-Einstellung wiederherstellen? Falls Windows nachfragt, wähle dasselbe Administratorkonto wie bei der Übernahme.'}
            } else {
                $plan=Get-TGFDnsApplyPreview -ProviderKey $key
                $previewId=$plan.PreviewId
                $name=& $translateDns ([string]$plan.Name)
                if ($plan.Unchanged) { $ui.Hint.Text=$(if($en){'{0} is already set on “{1}”.'}else{'{0} ist auf „{1}“ bereits eingestellt.'}) -f $name,$plan.Adapter; return }
                $lines=@(foreach($family in $plan.Families){
                    $old=if($family.BeforeSource -eq 'Automatic'){$(if($en){'automatic'}else{'automatisch'})+$(if(@($family.BeforeServers).Count){' ('+(@($family.BeforeServers) -join ', ')+')'}else{''})}else{@($family.BeforeServers) -join ', '}
                    '{0}:  {1}   →   {2}' -f $family.Family,$old,(@($family.AppliedServers) -join ', ')
                })
                $purpose=& $translateDns ([string]$plan.Purpose)
                $filtered=$plan.Purpose -ne 'Ungefiltert'
                $measured=if($state.Report -and $state.Report.Transport){[string]$state.Report.Transport}else{'IPv4'}
                $both=@($plan.Families).Count -gt 1
                # Typographic quotes end a double-quoted PowerShell string; these texts use single quotes and -f.
                $nl=[Environment]::NewLine
                if ($en) {
                    $family=if($both){' The addresses of this provider for the other IP family are set as well; they were not measured.'}elseif($plan.Ipv6Untouched){' The provider lists no IPv6 addresses; the IPv6 DNS of the adapter stays as it is.'}else{''}
                    $question=('Set {0} on adapter “{1}”?' -f $name,$plan.Adapter)+$nl+$nl+($lines -join $nl)+$nl+$nl+
                        ('Purpose according to the provider: {0}.' -f $purpose)+$(if($filtered){' Sites this provider blocks will not open.'}else{''})+$nl+
                        ('Measured over {0} (UDP, unencrypted).' -f $measured)+$family+$nl+$nl+
                        'The current setting is saved first. If no test name resolves afterwards, TGF restores it at once. Windows will ask for administrator rights.'
                } else {
                    $family=if($both){' Die Adressen des Anbieters für die andere IP-Familie werden mitgesetzt; sie sind nicht gemessen.'}elseif($plan.Ipv6Untouched){' Der Anbieter nennt keine IPv6-Adressen; der IPv6-DNS des Adapters bleibt, wie er ist.'}else{''}
                    $question=('{0} am Adapter „{1}“ übernehmen?' -f $name,$plan.Adapter)+$nl+$nl+($lines -join $nl)+$nl+$nl+
                        ('Zweck laut Anbieter: {0}.' -f $purpose)+$(if($filtered){' Seiten, die dieser Anbieter sperrt, öffnen sich dann nicht.'}else{''})+$nl+
                        ('Gemessen über {0} (UDP, unverschlüsselt).' -f $measured)+$family+$nl+$nl+
                        'Die jetzige Einstellung wird zuerst gesichert. Löst danach kein Testname auf, stellt TGF sie sofort wieder her. Windows fragt gleich nach Administratorrechten.'
                }
            }
            $title=if($undo){if($en){'Restore DNS'}else{'DNS wiederherstellen'}}else{if($en){'Apply DNS'}else{'DNS übernehmen'}}
            if ([Windows.MessageBox]::Show($w,$question,$title,'YesNo','Question') -ne 'Yes') { return }
        } catch {
            $ui.Headline.Text=$(if($en){'Not changed. '}else{'Nicht geändert. '})+$_.Exception.Message
            return
        }
        $state.Mode='Apply';$state.ApplyName=$name;$state.ApplyUndo=$undo
        foreach($control in $busyKeys) { $ui[$control].IsEnabled=$false }
        $ui.Headline.Text=if($en){'Changing the DNS setting…'}else{'DNS-Einstellung wird geändert …'}
        $ui.Hint.Text=if($en){'Windows asks for administrator rights. The setting is read back and name resolution is tested.'}else{'Windows fragt nach Administratorrechten. Danach wird zurückgelesen und die Namensauflösung geprüft.'}
        $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Total=0;Done=0})
        $elevated=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        $script=@'
param($exe,$arguments,$engine,$key,$undo,$elevated,$previewId)
$ErrorActionPreference='Stop'
if($elevated){
    . $engine
    try{
        if($undo){$r=Restore-TGFDnsProviderServers;return [pscustomobject]@{ExitCode=$(if($r.NoRecord){5}else{0});Message=$r.Message}}
        $r=Set-TGFDnsProviderServers -ProviderKey $key -PreviewId $previewId
        return [pscustomobject]@{ExitCode=$(if($r.Success){0}elseif($r.RolledBack){3}else{4});Message=$r.Message}
    }catch{return [pscustomobject]@{ExitCode=$(if($_.Exception.Data['TgfRestoreFailed']){6}elseif($_.Exception.Data['TgfDrift']){7}else{4});Message=$_.Exception.Message}}
}
$process=Start-Process -FilePath $exe -ArgumentList $arguments -Verb RunAs -WindowStyle Hidden -PassThru -Wait
[pscustomobject]@{ExitCode=[int]$process.ExitCode;Message=$null}
'@
        try {
            $state.Worker=[PowerShell]::Create()
            $null=$state.Worker.AddScript($script).AddArgument($launcher).AddArgument($(if($undo){'-DnsUndo'}else{"-DnsApply $key $previewId"})).AddArgument($applyEngine).AddArgument($key).AddArgument($undo).AddArgument($elevated).AddArgument($previewId)
            $state.Handle=$state.Worker.BeginInvoke()
            $timer.Start()
        } catch { $ui.Headline.Text=$(if($en){'Not changed. '}else{'Nicht geändert. '})+$_.Exception.Message; & $finish }
    }.GetNewClosure()
    $applyDone={
        param($outcome,[string]$problem)
        $name=$state.ApplyName
        if ($problem) {
            $ui.Headline.Text=$(if($en){'Not carried out. Nothing was changed. '}else{'Nicht ausgeführt. Es wurde nichts geändert. '})+$problem
        } else {
            $code=[int]$outcome.ExitCode
            $ui.Headline.Text=switch ($code) {
                0 { if($state.ApplyUndo){if($en){'The previous DNS setting is active again.'}else{'Die vorherige DNS-Einstellung ist wieder aktiv.'}}else{if($en){"$name is now set. The previous setting is saved and can be restored with one click."}else{"$name ist jetzt eingestellt. Die vorherige Einstellung ist gesichert und lässt sich mit einem Klick wiederherstellen."}} }
                3 { if($en){"$name did not resolve any test name on this connection. The previous setting is active again."}else{"$name hat auf diesem Anschluss keinen Testnamen aufgelöst. Die vorherige Einstellung ist wieder aktiv."} }
                5 { if($en){'No saved DNS setting was found. Nothing was changed.'}else{'Keine gesicherte DNS-Einstellung gefunden. Es wurde nichts geändert.'} }
                6 { if($en){'The change failed and the previous setting could not be restored completely. Please check the DNS servers of the adapter in Windows settings.'}else{'Die Änderung ist fehlgeschlagen, und die vorherige Einstellung ließ sich nicht vollständig zurücksetzen. Bitte die DNS-Server des Adapters in den Windows-Einstellungen prüfen.'} }
                7 { if($en){'The adapter or DNS settings changed after the preview. Nothing was changed. Review the current settings and try again.'}else{'Adapter oder DNS-Einstellungen haben sich seit der Vorschau geändert. TGF hat nichts übernommen. Prüfe die aktuellen Werte und versuche es erneut.'} }
                default { if($en){"The change was not completed (code $code). The line below shows what the adapter uses now."}else{"Die Änderung wurde nicht abgeschlossen (Code $code). Die Zeile unten zeigt, was der Adapter jetzt verwendet."} }
            }
            if ($outcome.Message -and $code -notin 0,7) { $ui.Headline.Text+=' '+$outcome.Message }
        }
        $ui.Hint.Text=if($en){'Run the comparison again for timings with the current setting.'}else{'Für Messwerte mit der jetzigen Einstellung den Vergleich erneut starten.'}
        & $showCurrent
    }.GetNewClosure()
    # The self test presses a button of the fastest list without touching the system.
    if ($SelfTest) { $startApply={ param([string]$key,[bool]$undo) $state.ApplyName=$key }.GetNewClosure() }
    $showFast={
        param($data)
        $ui.Fast.Children.Clear()
        # GetNewClosure copies only the variables of the scope it is called in. The click handlers below are
        # created here, so the function they call has to be a local of this block.
        $apply=$startApply
        # The three fastest; the fastest unfiltered provider joins them when all three filter.
        # A report without the list (older file, failed run) yields $null; @($null) would still loop once.
        $shown=@($data.Fastest | Where-Object { $_ })
        if ($data.FastestUnfiltered -and -not @($shown | Where-Object { $_.Purpose -eq 'Ungefiltert' }).Count) { $shown+=$data.FastestUnfiltered }
        foreach ($item in $shown) {
            $caption=New-Object Windows.Controls.StackPanel
            $head=New-Object Windows.Controls.TextBlock
            $head.Text=('{0}  ·  {1}' -f $item.Rank,(& $translateDns ([string]$item.Name)))
            $head.FontWeight='Bold'
            $times=New-Object Windows.Controls.TextBlock
            $times.Text=[string]::Format($numbers,'Median {0:N2} ms  ·  p95 {1:N2} ms  ·  {2}',[double]$item.MedianMs,[double]$item.P95Ms,(& $translateDns ([string]$item.Purpose)))
            $times.FontSize=12;$times.FontWeight='Normal'
            $gain=New-Object Windows.Controls.TextBlock
            $gain.FontSize=12;$gain.FontWeight='Normal';$gain.Foreground='#9FE8C9'
            if ($item.Current) { $gain.Text=if($en){'already set on your adapter'}else{'bereits an deinem Adapter eingestellt'} }
            elseif ($null -eq $item.AdapterGainMs) { $gain.Text=if($en){'click to apply'}else{'klicken zum Übernehmen'} }
            elseif ([double]$item.AdapterGainMs -ge 1) { $gain.Text=[string]::Format($numbers,$(if($en){'{0:N1} ms faster than your DNS  ·  click to apply'}else{'{0:N1} ms schneller als dein DNS  ·  klicken zum Übernehmen'}),[double]$item.AdapterGainMs) }
            else { $gain.Text=if($en){'not faster than your DNS  ·  click to apply'}else{'nicht schneller als dein DNS  ·  klicken zum Übernehmen'} }
            foreach ($line in $head,$times,$gain) { $null=$caption.Children.Add($line) }
            $button=New-Object Windows.Controls.Button
            $button.Content=$caption;$button.Tag=[string]$item.ProviderKey
            $button.Margin='0,0,8,6';$button.Padding='12,7';$button.MinWidth=250;$button.HorizontalContentAlignment='Left'
            $button.IsEnabled=-not $item.Current
            $button.ToolTip=if($en){'Sets this provider on the network adapter. A confirmation and the Windows administrator prompt follow.'}else{'Setzt diesen Anbieter am Netzwerkadapter. Es folgen eine Rückfrage und die Windows-Abfrage für Administratorrechte.'}
            [Windows.Automation.AutomationProperties]::SetName($button,$(if($en){'Apply '}else{'Übernehmen: '})+(& $translateDns ([string]$item.Name)))
            $button.Add_Click({ param($sender,$eventArgs) & $apply ([string]$sender.Tag) $false }.GetNewClosure())
            $null=$ui.Fast.Children.Add($button)
        }
        $ui.FastNote.Text=& $translateDns ([string]$data.FastestNote)
    }.GetNewClosure()
    $ui.Rows.Add_SelectionChanged({
        $row=$ui.Rows.SelectedItem
        if (-not $row) {return}
        $times=foreach ($s in $row.Samples) { if($s.Status -eq 'OK') { '{0}  {1:N2} ms' -f $s.Domain,$s.Ms } elseif($s.Status -eq 'NoData') { $(if($en){"$($s.Domain)  no address"}else{"$($s.Domain)  ohne Adresse"}) } else { "$($s.Domain)  $($s.Status)" } }
        if($row.Role -in 'DoH','DoT'){
            $wire=if($row.Role -ceq 'DoT'){'TLS'}else{'HTTPS'}
            $ui.Detail.Text=if($en){"DNS over $wire · $($row.Purpose) · $($row.Source)"+[Environment]::NewLine+"Five A queries over $wire. No UDP rating or DNS settings changed."+[Environment]::NewLine+($times -join '    ·    ')}else{"DNS über $wire · $($row.Purpose) · $($row.Source)"+[Environment]::NewLine+"Fünf A-Abfragen über $wire. Keine UDP-Wertung oder Änderung der DNS-Einstellungen."+[Environment]::NewLine+($times -join '    ·    ')}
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
    # Small embedded views still need room for the ranking and the first few measurements.
    $revealRows={
        if ($ui.Rows.IsLoaded -and $ui.Rows.Items.Count) {
            $ui.Rows.UpdateLayout()
            $ui.Rows.BringIntoView([Windows.Rect]::new(0,0,1,$ui.Rows.MinHeight))
        }
    }.GetNewClosure()
    $display={
        param($data)
        $state.Report=$data
        $list=@(foreach($row in $data.Results) {
            [pscustomobject]@{
                Server=(& $translateDns $row.Server); Role=(& $translateDns $row.Role); Purpose=if($row.Purpose){& $translateDns $row.Purpose}else{& $translateDns 'Unbekannt'}; Source=$row.Source; Adapter=if($row.Reference){[string]$row.Reference}else{'–'};
                FirstPassMs=$row.FirstPassMs; RepeatMs=$row.RepeatMs; MaxMs=$row.MaxMs
                Answers="$($row.Received) / $($row.Requested)"; Received=$row.Received
                MedianMs=$row.MedianMs; P95Ms=$row.P95Ms; Timeouts=$row.Timeouts; PrivateAddresses=$row.PrivateAddresses; Samples=$row.Samples
                Rating=& $translateDns $(if($data.ContextChanged){'Netzwechsel'}elseif($row.PrivateAddresses -gt 0){'Private Adresse'}elseif($row.Eligible){'Vollständig'}elseif($row.Empty -eq $row.Requested){'Keine Adresse'}else{'Lücken'})
            }
        })
        $ui.Rows.ItemsSource=$list
        $ui.Rows.SelectedIndex=0
        $ui.Headline.Text=if($data.Recommendation){& $translateDns $data.Recommendation}else{& $translateDns $data.Summary}
        $ui.Hint.Text="$($data.Protocol) · $($data.Record) · $($data.Answered) von $($data.Requests) mit Adresse · $($data.Empty) ohne Adresse · $($data.Timeouts) Timeouts · $($data.PrivateAddresses) private Antworten · Windows-Kontrolle $($data.WindowsResolved)/$($data.Domains.Count) Namen"
        if($en){$ui.Hint.Text="$($data.Protocol) · $($data.Record) · $($data.Answered) of $($data.Requests) with addresses · $($data.Empty) without addresses · $($data.Timeouts) timeouts · $($data.PrivateAddresses) private answers · Windows check $($data.WindowsResolved)/$($data.Domains.Count) names"}
        $ui.Progress.Value=1
        $ui.Save.IsEnabled=$true
        & $showFast $data
        & $revealRows
    }.GetNewClosure()
    $displayDoh={
        param($data)
        $state.Report=$null;$ui.Save.IsEnabled=$false
        $protocol=if($data.Schema -ceq 'tgf-dot-v1'){'DoT'}else{'DoH'}
        $ui.Fast.Children.Clear();$ui.FastNote.Text=if($en){"$protocol timings are separate. Use the UDP test to choose system DNS."}else{"$protocol-Zeiten werden getrennt gemessen. Zum Einstellen des System-DNS den UDP-Test wählen."}
        $list=@(foreach($row in $data.Results){
            $private=@($row.Samples|Where-Object Status -eq 'PrivateAddress').Count
            [pscustomobject]@{Server=$row.Server;Role=$protocol;Purpose=(& $translateDns $row.Purpose);Source=$row.Source;Adapter='–';FirstPassMs=$null;RepeatMs=$null;MaxMs=$null;Answers="$($row.Received) / $($row.Requested)";Received=$row.Received;MedianMs=$row.MedianMs;P95Ms=$null;Timeouts=$row.Timeouts;PrivateAddresses=$private;Samples=$row.Samples;Rating=& $translateDns $(if($private){'Private Adresse'}elseif($row.Eligible){'Vollständig'}elseif(@($row.Samples|Where-Object Status -like 'TLS-*').Count){'TLS-Fehler'}elseif(@($row.Samples|Where-Object Status -like 'WinHTTP*').Count){'WinHTTP'}else{'Lücken'})}
        })
        $ui.Rows.ItemsSource=$list;$ui.Rows.SelectedIndex=0
        $ui.Headline.Text=& $translateDns $data.Summary
        $ui.Hint.Text="$protocol · $($data.Answered) von $($data.Requests) positiven Antworten · eigenes Experiment, kein UDP-Ranking. $($data.Note)"
        if($en -and $protocol -ceq 'DoT'){$ui.Hint.Text="DoT · $($data.Answered) of $($data.Requests) positive answers. Includes a new TLS handshake per query. No UDP ranking, filter or privacy assessment."}
        elseif($en){$ui.Hint.Text="DoH · $($data.Answered) of $($data.Requests) positive answers · separate experiment, not a UDP ranking. HTTPS uses Windows certificate checks and the system proxy. The system resolver may resolve DoH hostnames. A new connection is made for each query. Filtering and privacy were not assessed."}
        $ui.Progress.Value=1
        & $revealRows
    }.GetNewClosure()
    $timer.Add_Tick({
        if (-not $state.Worker) { return }
        if ($state.Mode -eq 'Apply') {
            if (-not $state.Handle.IsCompleted) { return }
            try { $outcome=@($state.Worker.EndInvoke($state.Handle))[-1]; if (-not $outcome) { throw 'Kein Ergebnis.' }; & $applyDone $outcome '' }
            catch { & $applyDone $null $_.Exception.Message }
            finally { & $finish }
            return
        }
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
            if($state.Mode -in 'DoH','DoT'){
                if($data.Schema -cne ('tgf-'+$state.Mode.ToLowerInvariant()+'-v1')){throw 'Ungültiges DNS-Ergebnis.'}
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
            if($state.Mode -eq 'UDP'){try{. $engine;$null=Save-TGFDnsRankingCandidate -Result $null}catch{$ui.Hint.Text+=' Lokaler Kandidat konnte nicht sicher entfernt werden: '+$_.Exception.Message}}
        } finally { & $finish }
    }.GetNewClosure())
    $ui.Start.Add_Click({
        if ($state.Worker) { return }
        try { . $engine; $null=Save-TGFDnsRankingCandidate -Result $null }
        catch { $ui.Headline.Text='Messung nicht gestartet: Alter Rankingkandidat konnte nicht sicher entfernt werden.';$ui.Hint.Text=$_.Exception.Message;return }
        $state.Mode='UDP';$state.Report=$null; $ui.Save.IsEnabled=$false
        $ui.Rows.ItemsSource=$null; $ui.Detail.Clear(); $ui.Progress.Value=0
        $ui.Fast.Children.Clear();$ui.FastNote.Text=if($en){'The fastest providers appear here after the measurement.'}else{'Die schnellsten Anbieter stehen hier nach der Messung.'}
        $ui.Headline.Text=if($en){'DNS requests in progress…'}else{'DNS-Anfragen laufen …'}; $ui.Hint.Text=if($en){'Reading DNS configuration for the connected adapter.'}else{'Ermittle die DNS-Konfiguration des verbundenen Adapters.'}
        foreach($key in $busyKeys) { $ui[$key].IsEnabled=$false }
        $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Total=0;Done=0})
        $ui.Stop.IsEnabled=$true
        try {
            $state.Worker=[PowerShell]::Create()
            $null=$state.Worker.AddScript('param($engine,$count,$record,$sync,$profile,$providerIds,$transport) $ErrorActionPreference="Stop"; . $engine; Start-TGFDnsBenchmark -Count $count -Record $record -Sync $sync -Profile $profile -ProviderIds $providerIds -Transport $transport').AddArgument($engine).AddArgument([int]$ui.Number.SelectedItem.Content).AddArgument([string]$ui.Record.SelectedItem.Content).AddArgument($state.Sync).AddArgument([string]$ui.Profile.SelectedItem.Tag).AddArgument([string[]]@($ui.Providers.SelectedItems | ForEach-Object { $_.Id })).AddArgument([string]$ui.Transport.SelectedItem.Content)
            $state.Handle=$state.Worker.BeginInvoke()
            $timer.Start()
        } catch { $ui.Headline.Text=$_.Exception.Message; $ui.Hint.Text=if($en){'Could not start.'}else{'Start fehlgeschlagen.'}; & $finish }
    }.GetNewClosure())
    # Let the user select the exact recipients before sending test names.
    $pickSecure={
        param($protocol,$items,[switch]$Verify)
        $dlg=[Windows.Window]::new()
        $dlg.Title=if($en){"Choose $protocol providers"}else{"$protocol-Anbieter auswählen"}
        if($w.IsVisible){$dlg.Owner=$w};$dlg.WindowStartupLocation='CenterOwner';$dlg.Width=700;$dlg.Height=622
        $dlg.MaxHeight=[Windows.SystemParameters]::WorkArea.Height;$dlg.MaxWidth=[Windows.SystemParameters]::WorkArea.Width
        $dlg.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#171620');$dlg.Foreground=[Windows.Media.Brushes]::White
        $layout=[Windows.Controls.DockPanel]::new();$layout.Margin='20';$dlg.Content=$layout
        $intro=[Windows.Controls.TextBlock]::new();$intro.TextWrapping='Wrap';$intro.Margin='0,0,0,12';$intro.FontSize=14
        $intro.Text=if($en){'Send five public test names to each selected resolver. Measurements include a new connection per query. DNS settings and the public rankings stay unchanged.'}else{'Sende fünf öffentliche Testnamen an jeden ausgewählten Dienst. Jede Messung enthält einen neuen Verbindungsaufbau. DNS-Einstellungen und öffentliche Ranglisten bleiben unverändert.'}
        $intro.Text+=[Environment]::NewLine+$(if($protocol -eq 'DoT'){
         if($en){'TLS over TCP port 853 directly to the listed IPs. Windows checks the certificate and host name.'}else{'TLS über TCP-Port 853 direkt zu den angegebenen IPs. Windows prüft Zertifikat und Hostnamen.'}
        }else{if($en){'HTTPS uses Windows name resolution and the configured system proxy.'}else{'HTTPS nutzt die Namensauflösung von Windows und den konfigurierten Systemproxy.'}})
        [Windows.Controls.DockPanel]::SetDock($intro,'Top');[void]$layout.Children.Add($intro)
        $footer=[Windows.Controls.WrapPanel]::new();$footer.Margin='0,13,0,0';[Windows.Controls.DockPanel]::SetDock($footer,'Bottom')
        [void]$layout.Children.Add($footer)
        $checks=[Collections.Generic.List[object]]::new()
        $buttons=@{}
        foreach($code in 'All','None','Start','Cancel'){
            $b=[Windows.Controls.Button]::new();$b.Padding='13,8';$b.Margin='0,0,8,4'
            $b.Content=if($en){@{All='Select all';None='Clear';Start='Run test';Cancel='Cancel'}[$code]}else{@{All='Alle wählen';None='Leeren';Start='Test starten';Cancel='Abbrechen'}[$code]}
            $buttons[$code]=$b;[void]$footer.Children.Add($b)
        }
        $buttons.Cancel.IsCancel=$true
        $buttons.All.Add_Click({foreach($i in $checks){$i.IsChecked=$true}}.GetNewClosure())
        $buttons.None.Add_Click({foreach($i in $checks){$i.IsChecked=$false}}.GetNewClosure())
        $buttons.Start.Add_Click({if(@($checks|Where-Object IsChecked).Count){$dlg.DialogResult=$true}}.GetNewClosure())
        $list=[Windows.Controls.StackPanel]::new()
        $scroll=[Windows.Controls.ScrollViewer]::new();$scroll.Content=$list;$scroll.VerticalScrollBarVisibility='Auto'
        [void]$layout.Children.Add($scroll)
        $update={ $buttons.Start.IsEnabled=@($checks|Where-Object IsChecked).Count -gt 0 }.GetNewClosure()
        foreach($endpoint in $items){
            $box=[Windows.Controls.CheckBox]::new();$box.Tag=[string]$endpoint.Id;$box.Margin='4,6';$box.Foreground=[Windows.Media.Brushes]::White
            $dest=if($protocol -eq 'DoT'){"$($endpoint.HostName)   ·   $($endpoint.IP)"}else{$endpoint.Uri}
            $box.Content=$endpoint.Name+'   ·   '+(& $translateDns $endpoint.Purpose)+'   ·   '+$dest
            $box.ToolTip=$endpoint.Source
            $checks.Add($box);$box.IsChecked=($endpoint.Id -in 'Cloudflare','Google','Quad9')
            $box.Add_Checked($update);$box.Add_Unchecked($update)
            [void]$list.Children.Add($box)
        }
        & $update
        if($Verify){
            try{
                if(!$buttons.Start.IsEnabled){throw 'Initial provider selection missing.'}
                $buttons.None.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
                if($buttons.Start.IsEnabled){throw 'Empty provider selection accepted.'}
                $buttons.All.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
                return @($checks|Where-Object IsChecked|ForEach-Object Tag)
            }finally{$dlg.Close()}
        }
        if($dlg.ShowDialog() -eq $true){return @($checks|Where-Object IsChecked|ForEach-Object Tag)}
    }.GetNewClosure()
    $startSecure={
        param($protocol)
        if($state.Worker){return}
        try{
            . $engine
            $items=if($protocol -eq 'DoT'){@(Get-TGFDotEndpoints)}else{@(Get-TGFDohEndpoints)}
            $chosen=@(& $pickSecure $protocol $items)
            if(!$chosen.Count){return}
            $state.Mode=$protocol;$state.Report=$null;$ui.Save.IsEnabled=$false;$ui.Rows.ItemsSource=$null;$ui.Detail.Clear();$ui.Progress.Value=0;$ui.Fast.Children.Clear()
            $ui.Headline.Text=if($en){"$protocol requests in progress…"}else{"$protocol-Anfragen laufen …"}
            $ui.Hint.Text=if($en){"$($chosen.Count) selected endpoints. You can cancel this test."}else{"$($chosen.Count) ausgewählte Ziele. Du kannst diesen Test abbrechen."}
            foreach($key in $busyKeys){$ui[$key].IsEnabled=$false}
            $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Total=0;Done=0});$ui.Stop.IsEnabled=$true
            $state.Worker=[PowerShell]::Create()
            $null=$state.Worker.AddScript({
                param($engine,$sync,$protocol,$ids)
                $ErrorActionPreference='Stop'
                . $engine
                if($protocol -ceq 'DoT'){Start-TGFDotBenchmark -Sync $sync -EndpointIds $ids}
                elseif($protocol -ceq 'DoH'){Start-TGFDohBenchmark -Sync $sync -EndpointIds $ids}
            }).AddArgument($engine).AddArgument($state.Sync).AddArgument($protocol).AddArgument($chosen)
            $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
        }catch{$ui.Headline.Text=$_.Exception.Message;$ui.Hint.Text=if($en){'The DNS test could not be started.'}else{'DNS-Test konnte nicht gestartet werden.'};& $finish}
    }.GetNewClosure()
    $ui.DoH.Add_Click({& $startSecure 'DoH'}.GetNewClosure())
    $ui.DoT.Add_Click({& $startSecure 'DoT'}.GetNewClosure())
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
    $ui.Undo.Add_Click({ & $startApply '' $true }.GetNewClosure())
    # Reads the adapter once the window is up; the self test never touches the system.
    if (-not $SelfTest) { $w.Add_ContentRendered({ & $showCurrent }.GetNewClosure()) }
    $w.Add_Closing({
        param($sender,$eventArgs)
        if (-not $state.Worker) { return }
        if ($state.Mode -eq 'Apply') {
            # Never stop the runspace between a DNS write and its readback or rollback.
            $eventArgs.Cancel=$true
            $ui.Hint.Text=if($en){'Wait for the DNS change or restore to finish before closing.'}else{'Bitte warte, bis die DNS-Änderung oder Wiederherstellung abgeschlossen ist.'}
            return
        }
        $state.Sync.CancelRequested=$true
    }.GetNewClosure())
    $w.Add_Closed({$timer.Stop();$statusTimer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose();$state.Worker=$null};if($statusJob.Worker){$statusJob.Worker.Stop();$statusJob.Worker.Dispose();$statusJob.Worker=$null}}.GetNewClosure())
    if($SelfTest) {
        try {
            & $display @{Record='A';Summary='Test';Results=@(@{Server='Test';Role='Position 1';Received=1;Requested=1;Reference=1;Eligible=$true;Samples=@(@{Status='OK';Ms=5;Domain='example.com'})})}
            if($ui.Rows.Items.Count -ne 1 -or $ui.Detail.Text -notmatch 'example.com' -or -not $ui.Save.IsEnabled){throw 'DNS-Anzeige fehlerhaft'}
            if($ui.Fast.Children.Count){throw 'Bestenliste ohne Messwerte.'}
            & $display @{Record='A';Summary='Test';FastestNote='Rangfolge';Fastest=@(@{Rank=1;ProviderKey='Cloudflare';Name='Cloudflare';Purpose='Ungefiltert';MedianMs=9.8;P95Ms=12.1;AdapterGainMs=20.2;Current=$false},@{Rank=2;ProviderKey='Google';Name='Google';Purpose='Ungefiltert';MedianMs=11.0;P95Ms=13.0;AdapterGainMs=$null;Current=$true});Results=@(@{Server='Test';Role='Position 1';Received=1;Requested=1;Reference=1;Eligible=$true;Samples=@(@{Status='OK';Ms=5;Domain='example.com'})})}
            if($ui.Fast.Children.Count -ne 2 -or $ui.Fast.Children[0].Tag -cne 'Cloudflare' -or -not $ui.Fast.Children[0].IsEnabled -or $ui.Fast.Children[1].IsEnabled -or $ui.FastNote.Text -ne 'Rangfolge'){throw 'Bestenliste fehlerhaft'}
            $ui.Fast.Children[0].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
            if($state.ApplyName -cne 'Cloudflare'){throw 'Klick in der Bestenliste ohne Wirkung'}
            & $display @{Record='A';Summary='Test';FastestNote='Rangfolge';Fastest=@(@{Rank=1;ProviderKey='AdGuardFamily';Name='AdGuard Family';Purpose='Familie';MedianMs=9.8;P95Ms=12.1;AdapterGainMs=1.5;Current=$false});FastestUnfiltered=@{Rank=4;ProviderKey='Google';Name='Google';Purpose='Ungefiltert';MedianMs=14.0;P95Ms=19.0;AdapterGainMs=$null;Current=$false};Results=@(@{Server='Test';Role='Position 1';Received=1;Requested=1;Reference=1;Eligible=$true;Samples=@(@{Status='OK';Ms=5;Domain='example.com'})})}
            if($ui.Fast.Children.Count -ne 2 -or $ui.Fast.Children[1].Tag -cne 'Google'){throw 'Ungefilterter Anbieter fehlt neben den Filtern'}
            $w.Content.Measure([Windows.Size]::new(900,480))
            $w.Content.Arrange([Windows.Rect]::new(0,0,900,480))
            $w.Content.UpdateLayout()
            if ($ui.Rows.ActualHeight -lt 160 -or $w.Content.ScrollableHeight -le 0) {throw 'DNS rows or details clipped in a small tool window.'}
            $ids=@(& $pickSecure 'DoT' @(Get-TGFDotEndpoints) -Verify)
            if($ids.Count -ne @(Get-TGFDotEndpoints).Count){throw 'Unexpected TLS recipient selection.'}
            & $displayDoh @{Summary='DoT';Schema='tgf-dot-v1';Results=@(@{Server='Test';Purpose='Test';Received=1;Requested=1;Eligible=$true;Samples=@(@{Status='OK';Ms=5;Domain='example.com'})})}
            if($ui.Rows.Items.Count -ne 1 -or $ui.Detail.Text -notmatch 'DNS (über|over) TLS' -or $ui.Save.IsEnabled -or $state.Report -or $ui.Fast.Children.Count){throw 'DoT results leaked into UDP.'}
            & $displayDoh @{Summary='DoH';Results=@(@{Server='Test';Purpose='Test';Received=1;Requested=1;Eligible=$true;Samples=@(@{Status='OK';Ms=5;Domain='example.com'})})}
            if($ui.Rows.Items.Count -ne 1 -or $ui.Detail.Text -notmatch 'DNS (über|over) HTTPS' -or $ui.Save.IsEnabled -or $state.Report -or $ui.Fast.Children.Count){throw 'DoH-Anzeige vermischt Messverfahren.'}
            return @{Success=$true}
        } finally {$w.Close()}
    }
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
