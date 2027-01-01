#Requires -Version 5.1
function Show-TGFSessionStartup {
    param($Owner,[switch]$SelfTest)
 $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    Add-Type -AssemblyName PresentationFramework
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\SessionStartup.ps1')
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF · Autostart" Width="1040" Height="795" MinWidth="800" MinHeight="600" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner"><Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.2    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Windows-Start analysieren" FontSize="23" FontWeight="Bold" Margin="0,5,0,10"/><TextBlock Text="Zwei getrennte Zeiträume im Vergleich. Negative Werte bedeuten kürzere Starts. Neustarts nach Installationen und fehlende Zeitwerte bleiben aus der Statistik heraus." TextWrapping="Wrap" Foreground="#CFCBDD"/><WrapPanel Margin="0,10,0,5">
 <TextBlock Text="Starts pro Zeitraum" VerticalAlignment="Center" Margin="0,0,7,0"/>
 <ComboBox x:Name="SampleCount" Padding="8,4" Width="60" Margin="0,0,10,0" AutomationProperties.Name="Starts pro Zeitraum"/>
 <CheckBox x:Name="UseMarker" Content="Ab Markierung" Foreground="White" VerticalAlignment="Center" Margin="0,0,12,0"/>
 <Button x:Name="Mark" Content="Jetzt markieren" Padding="10,6" Margin="0,0,8,0"/>
 <Button x:Name="Refresh" Content="Neu lesen" Padding="10,6" Margin="0,0,8,0"/>
 <Button x:Name="Save" Content="Messwerte speichern" Padding="10,6"/>
</WrapPanel>
<Border Background="#282335" Padding="12,9" CornerRadius="7">
 <StackPanel>
  <TextBlock x:Name="Metrics" FontSize="15" FontWeight="SemiBold" TextWrapping="Wrap"/>
  <TextBlock x:Name="Trend" Foreground="#D7C8FF" TextWrapping="Wrap" Margin="0,4"/>
  <TextBlock x:Name="Worst" Foreground="#E8E3F8" TextWrapping="Wrap"/>
 </StackPanel>
</Border>
</StackPanel>
<ListView x:Name="Entries" Grid.Row="1" Margin="0,12,0,8"><ListView.View><GridView><GridViewColumn Header="Programm" Width="180" DisplayMemberBinding="{Binding Name}"/><GridViewColumn Header="Befehl" Width="430" DisplayMemberBinding="{Binding Command}"/><GridViewColumn Header="Ort" Width="260" DisplayMemberBinding="{Binding Location}"/></GridView></ListView.View></ListView><WrapPanel Grid.Row="2"><Button x:Name="Launch" Content="Auswahl nach 10 Sekunden starten" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Cancel" Content="Start abbrechen" Padding="12,8" IsEnabled="False" Margin="0,0,8,8"/><Button x:Name="Settings" Content="Windows-Anmeldeoptionen" Padding="12,8" Margin="0,0,8,8"/></WrapPanel><DockPanel Grid.Row="3">
<WrapPanel DockPanel.Dock="Top" Margin="0,0,0,6">
 <TextBlock Text="Windows-Ereignisse" Margin="0,0,9,0" VerticalAlignment="Center"/>
 <ComboBox x:Name="Filter" SelectedIndex="0" Padding="7,4" Width="225" AutomationProperties.Name="Ereignisfilter">
  <ComboBoxItem Content="Systemstarts"/>
  <ComboBoxItem Content="Größte Verzögerungen"/>
  <ComboBoxItem Content="Apps und Dienste"/>
  <ComboBoxItem Content="Treiber und Geräte"/>
  <ComboBoxItem Content="Alle Ereignisse"/>
 </ComboBox>
 <TextBlock x:Name="Marker" Margin="16,0,0,0" Foreground="#CEC8E1" VerticalAlignment="Center"/>
</WrapPanel>
<ListView x:Name="Events"><ListView.View><GridView>
 <GridViewColumn Header="Zeit" Width="146" DisplayMemberBinding="{Binding Time}"/>
 <GridViewColumn Header="ID" Width="47" DisplayMemberBinding="{Binding EventId}"/>
 <GridViewColumn Header="Typ" Width="128" DisplayMemberBinding="{Binding Type}"/>
 <GridViewColumn Header="Programm" Width="175" DisplayMemberBinding="{Binding Name}"/>
 <GridViewColumn Header="Dauer ms" Width="88" DisplayMemberBinding="{Binding DurationMs}"/>
 <GridViewColumn Header="Verzögerung ms" Width="118" DisplayMemberBinding="{Binding ImpactMs}"/>
 <GridViewColumn Header="Startpfad ms" Width="100" DisplayMemberBinding="{Binding MainPathMs}"/>
 <GridViewColumn Header="Nachlauf ms" Width="107" DisplayMemberBinding="{Binding PostBootMs}"/>
 <GridViewColumn Header="Explorer ms" Width="96" DisplayMemberBinding="{Binding ExplorerMs}"/>
 <GridViewColumn Header="Start-Apps" Width="85" DisplayMemberBinding="{Binding StartupApps}"/>
 <GridViewColumn Header="Nach Installation" Width="125" DisplayMemberBinding="{Binding AfterInstall}"/>
</GridView></ListView.View></ListView></DockPanel><TextBlock x:Name="Status" Grid.Row="4" Margin="0,12,0,0" Foreground="#B9A4FF" TextWrapping="Wrap" Text="Temporäre Startgruppe: Der ausgewählte Eintrag bleibt unverändert. Timer gilt nur bei offenem Fenster."/></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$window=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){$window.Owner=$Owner};$ui=@{};foreach($n in 'Entries','Events','Launch','Cancel','Settings','Status','SampleCount','UseMarker','Mark','Refresh','Save','Metrics','Trend','Worst','Filter','Marker'){$ui[$n]=$window.FindName($n)}
    $panel=$ui.Launch.Parent
    $delay=[Windows.Controls.Button]::new();$delay.Content='Beim Anmelden verzögern';$delay.Padding='12,8';$delay.Margin='0,0,8,8';$null=$panel.Children.Add($delay)
    $restore=[Windows.Controls.Button]::new();$restore.Content='Autostart wiederherstellen';$restore.Padding='12,8';$restore.Margin='0,0,8,8';$null=$panel.Children.Add($restore)
    $ui.SampleCount.ItemsSource=@(3,5,10);$ui.SampleCount.SelectedIndex=1
    if($SelfTest){try{if(-not $ui.Entries -or -not $ui.Cancel -or -not $ui.Trend -or $ui.Filter.Items.Count -ne 5){throw 'Controls fehlen'};return @{Success=$true}}finally{$window.Close()}}
    $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromSeconds(10);$state=@{Path=$null}
    $ui.Launch.Add_Click({
        $entry=$ui.Entries.SelectedItem
        if(-not $entry){$ui.Status.Text=(& $tr 'Bitte einen Autostarteintrag auswählen.');return}
        $path=Get-TGFStartupExecutable -Command $entry.Command
        if(-not $path){$ui.Status.Text=(& $tr 'Dieser Befehl enthält Argumente oder verweist nicht direkt auf eine vorhandene EXE.');return}
        if([Windows.MessageBox]::Show($(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Start after 10 seconds?`n`n$path`n`nThe original startup entry remains unchanged."}else{"Nach 10 Sekunden starten?`n`n$path`n`nDer ursprüngliche Autostart bleibt bestehen."}),(& $tr 'Temporäre Startgruppe'),'YesNo','Question','No') -ne 'Yes'){return}
        $state.Path=$path;$ui.Launch.IsEnabled=$false;$ui.Cancel.IsEnabled=$true;$ui.Status.Text='Start in 10 Sekunden. Das Fenster muss geöffnet bleiben.';$timer.Start()
    })
    $ui.Cancel.Add_Click({$timer.Stop();$state.Path=$null;$ui.Launch.IsEnabled=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text='Start abgebrochen.'})
    $timer.Add_Tick({$timer.Stop();try{Start-Process -FilePath $state.Path -ErrorAction Stop;$ui.Status.Text='Anwendung gestartet.'}catch{$ui.Status.Text="Start fehlgeschlagen: $_"}finally{$state.Path=$null;$ui.Launch.IsEnabled=$true;$ui.Cancel.IsEnabled=$false}})
    $ui.Settings.Add_Click({try{Start-Process 'ms-settings:signinoptions' -ErrorAction Stop}catch{$ui.Status.Text='Anmeldeoptionen konnten nicht geöffnet werden.'}})
    $delay.Add_Click({
        $entry=$ui.Entries.SelectedItem
        $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $expected="HKU\$sid\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"
        if(-not $entry -or $entry.Location -ine $expected){$ui.Status.Text=(& $tr 'Bitte einen Run-Eintrag des aktuellen Kontos auswählen.');return}
        $path=Get-TGFStartupExecutable $entry.Command
        if(-not $path){$ui.Status.Text=(& $tr 'Nur direkte EXE-Einträge ohne Argumente werden unterstützt.');return}
        $message=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Delay startup?`n`nEntry: $($entry.Name)`nProgram: $path`nAccount: $([Security.Principal.WindowsIdentity]::GetCurrent().Name)`nDelay: 30 seconds`n`nA visible task will be created for this account. The existing entry will be backed up and removed."}else{"Autostart verzögern?`n`nEintrag: $($entry.Name)`nProgramm: $path`nKonto: $([Security.Principal.WindowsIdentity]::GetCurrent().Name)`nVerzögerung: 30 Sekunden`n`nEine sichtbare Aufgabe wird für dieses Konto angelegt. Der bisherige Eintrag wird gesichert und entfernt."}
        if([Windows.MessageBox]::Show($message,(& $tr 'Verzögerter Autostart'),'YesNo','Question','No') -ne 'Yes'){return}
        try{$result=Set-TGFDelayedStartup -Name $entry.Name -Command $entry.Command -DelaySeconds 30;$ui.Status.Text=$result.Message}catch{$ui.Status.Text="Einrichtung fehlgeschlagen: $_"}
    })
    $restore.Add_Click({
        $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.InitialDirectory=Join-Path $env:LOCALAPPDATA 'TGF5\startup-backups';$dialog.Filter='TGF Autostart-Sicherung (*.json)|*.json'
        if(-not $dialog.ShowDialog($window)){return}
        if([Windows.MessageBox]::Show((& $tr 'Verzögerte Aufgabe dieses Kontos entfernen und bei vorhandenem Programm den gesicherten Autostart wiederherstellen?'),(& $tr 'Rücknahme'),'YesNo','Question','No') -ne 'Yes'){return}
        try{$result=Undo-TGFDelayedStartup -Backup $dialog.FileName;$ui.Status.Text=$result.Message}catch{$ui.Status.Text="Rücknahme fehlgeschlagen: $_"}
    })
    function Update-TGFStartupMetrics {
        if(-not $state.Report){return}
        $since=if($ui.UseMarker.IsChecked){$state.Since}else{$null}
        $stats=Get-TGFStartupStatistics -Events $state.Report.Events -Window $ui.SampleCount.SelectedItem -Since $since
        $state.Stats=$stats
        $ui.Metrics.Text=if($stats.Count){
            ('{0}   ·   Median {1:N2} s   ·   P95 {2:N2} s   ·   {3} {4}' -f $stats.Count,($stats.MedianMs/1000),($stats.P95Ms/1000),(& $tr 'Nach Installation'),$stats.AfterInstall)
        }else{& $tr 'Keine gültigen Windows-Startzeiten vorhanden.'}
        $ui.Trend.Text=if($null -ne $stats.DeltaMs){
            ('{0}  {1:N2} s  →  {2:N2} s   ·   {3:+0.00;-0.00;0.00} s  ({4:+0.00;-0.00;0.00} %)' -f (& $tr 'Median pro Zeitraum'),($stats.BeforeMedianMs/1000),($stats.AfterMedianMs/1000),($stats.DeltaMs/1000),$stats.DeltaPercent)
        }else{
            (& $tr 'Vorher')+" $($stats.BeforeCount)/$($stats.Window)   ·   "+(& $tr 'Danach')+" $($stats.AfterCount)/$($stats.Window)   ·   "+(& $tr 'Für einen Vergleich fehlen Systemstarts.')
        }
        $ui.Worst.Text=if($stats.Worst){
            (& $tr 'Größte gemeldete Verzögerung')+'   ·   '+(& $tr $stats.Worst.Type)+'   ·   '+$stats.Worst.Name+'   ·   '+$stats.Worst.ImpactMs+' ms'
        }else{& $tr 'Keine Verzögerungen in den gelesenen Ereignissen.'}
        $ui.Marker.Text=if($state.Since){$state.Since.ToString('g')}else{& $tr 'Keine Markierung gesetzt.'}
        $ui.Save.IsEnabled=$state.Report.Events.Count -gt 0
    }
    function Update-TGFStartupEvents {
        if(-not $state.Report){return}
        $events=$state.Report.Events
        $selected=switch($ui.Filter.SelectedIndex){
            0 {$events | Where-Object EventId -eq 100}
            1 {$events | Where-Object ImpactMs -gt 0 | Sort-Object ImpactMs -Descending}
            2 {$events | Where-Object EventId -in 101,103}
            3 {$events | Where-Object EventId -in 102,109}
            default {$events}
        }
        $ui.Events.ItemsSource=@(foreach($row in $selected){
            $display=$row.PSObject.Copy()
            $display.Type=& $tr $row.Type
            $display
        })
    }
    function Read-TGFStartupReportUI {
        try{
            $state.Report=Get-TGFStartupReport
            $ui.Entries.ItemsSource=$state.Report.Entries
            $state.Since=Get-TGFStartupMarker
            $ui.UseMarker.IsEnabled=$null -ne $state.Since
            $ui.UseMarker.IsChecked=$null -ne $state.Since
            Update-TGFStartupMetrics
            Update-TGFStartupEvents
            if($state.Report.Warnings.Count){$ui.Status.Text=$state.Report.Warnings -join ' · '}
            elseif(-not $state.Path){$ui.Status.Text=& $tr 'Die Ereignisse zeigen Beobachtungen von Windows. Sie belegen keine Ursache. Leere Felder bedeuten fehlende Angaben.'}
        }catch{$ui.Status.Text=$_.Exception.Message}
    }
    $ui.Mark.Add_Click({
        $message=& $tr 'Ab jetzt neue Systemstarts mit den letzten Starts davor vergleichen? Eine frühere Zeitmarkierung wird ersetzt. Windows wird nicht neu gestartet.'
        if([Windows.MessageBox]::Show($message,'TGF 5.0.2','YesNo','Question','No') -ne 'Yes'){return}
        try{
            $state.Since=Set-TGFStartupMarker
            $ui.UseMarker.IsEnabled=$true;$ui.UseMarker.IsChecked=$true
            Update-TGFStartupMetrics
        }catch{$ui.Status.Text=$_.Exception.Message}
    })
    $ui.Filter.Add_SelectionChanged({Update-TGFStartupEvents})
    $ui.SampleCount.Add_SelectionChanged({Update-TGFStartupMetrics})
    $ui.UseMarker.Add_Click({Update-TGFStartupMetrics})
    $ui.Refresh.Add_Click({Read-TGFStartupReportUI})
    $ui.Save.Add_Click({
        if(-not $state.Stats){return}
        try{
            $dialog=[Microsoft.Win32.SaveFileDialog]::new()
            $dialog.Filter='JSON|*.json';$dialog.DefaultExt='.json'
            $dialog.FileName='TGF-Boot-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json'
            if(-not $dialog.ShowDialog()){return}
            $data=[ordered]@{Schema='TGF-Boot/1';CapturedUtc=[DateTimeOffset]::UtcNow.ToString('o');Statistics=$state.Stats;Events=$state.Report.Events}
            $bytes=[Text.Encoding]::UTF8.GetBytes(($data|ConvertTo-Json -Depth 6))
            $stream=[IO.File]::Open($dialog.FileName,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
            $ui.Status.Text=(& $tr 'Messdaten gespeichert.')+' '+$dialog.FileName
        }catch{$ui.Status.Text=$_.Exception.Message}
    })
    $window.Add_Loaded({Read-TGFStartupReportUI})
    $window.Add_Closed({$timer.Stop();$state.Path=$null});$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
