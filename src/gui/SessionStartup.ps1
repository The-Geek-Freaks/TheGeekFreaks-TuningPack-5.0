#Requires -Version 5.1
function Show-TGFSessionStartup {
    param($Owner,[switch]$SelfTest)
 $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    Add-Type -AssemblyName PresentationFramework
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\SessionStartup.ps1')
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF · Autostart" Width="1000" Height="720" MinWidth="800" MinHeight="600" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner"><Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Windows-Start analysieren" FontSize="25" FontWeight="Bold" Margin="0,5,0,10"/><TextBlock Text="Die Liste zeigt gemeldete Autostarts. „Explorer ms“ gibt die Initialisierung beim Systemstart an. Leere Felder bedeuten, dass Windows keinen Wert gemeldet hat." TextWrapping="Wrap" Foreground="#CFCBDD"/></StackPanel><ListView x:Name="Entries" Grid.Row="1" Margin="0,12,0,8"><ListView.View><GridView><GridViewColumn Header="Programm" Width="180" DisplayMemberBinding="{Binding Name}"/><GridViewColumn Header="Befehl" Width="430" DisplayMemberBinding="{Binding Command}"/><GridViewColumn Header="Ort" Width="260" DisplayMemberBinding="{Binding Location}"/></GridView></ListView.View></ListView><WrapPanel Grid.Row="2"><Button x:Name="Launch" Content="Auswahl nach 10 Sekunden starten" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Cancel" Content="Start abbrechen" Padding="12,8" IsEnabled="False" Margin="0,0,8,8"/><Button x:Name="Settings" Content="Windows-Anmeldeoptionen" Padding="12,8" Margin="0,0,8,8"/></WrapPanel><ListView x:Name="Events" Grid.Row="3"><ListView.View><GridView><GridViewColumn Header="Zeit" Width="170" DisplayMemberBinding="{Binding Time}"/><GridViewColumn Header="Typ" Width="110" DisplayMemberBinding="{Binding Type}"/><GridViewColumn Header="Programm" Width="194" DisplayMemberBinding="{Binding Name}"/><GridViewColumn Header="Dauer ms" Width="110" DisplayMemberBinding="{Binding DurationMs}"/><GridViewColumn Header="Startpfad ms" Width="100" DisplayMemberBinding="{Binding MainPathMs}"/><GridViewColumn Header="Explorer ms" Width="96" DisplayMemberBinding="{Binding ExplorerMs}"/><GridViewColumn Header="Verzögerung ms" Width="130" DisplayMemberBinding="{Binding ImpactMs}"/></GridView></ListView.View></ListView><TextBlock x:Name="Status" Grid.Row="4" Margin="0,12,0,0" Foreground="#B9A4FF" TextWrapping="Wrap" Text="Temporäre Startgruppe: Der ausgewählte Eintrag bleibt unverändert. Timer gilt nur bei offenem Fenster."/></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$window=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){$window.Owner=$Owner};$ui=@{};foreach($n in 'Entries','Events','Launch','Cancel','Settings','Status'){$ui[$n]=$window.FindName($n)}
    $panel=$ui.Launch.Parent
    $delay=[Windows.Controls.Button]::new();$delay.Content='Beim Anmelden verzögern';$delay.Padding='12,8';$delay.Margin='0,0,8,8';$null=$panel.Children.Add($delay)
    $restore=[Windows.Controls.Button]::new();$restore.Content='Autostart wiederherstellen';$restore.Padding='12,8';$restore.Margin='0,0,8,8';$null=$panel.Children.Add($restore)
    if($SelfTest){try{if(-not $ui.Entries -or -not $ui.Cancel){throw 'Controls fehlen'};return @{Success=$true}}finally{$window.Close()}}
    $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromSeconds(10);$state=@{Path=$null}
    $ui.Launch.Add_Click({
        $entry=$ui.Entries.SelectedItem
        if(-not $entry){$ui.Status.Text=(& $tr 'Bitte einen Autostarteintrag auswählen.');return}
        $path=Get-TGFStartupExecutable -Command $entry.Command
        if(-not $path){$ui.Status.Text=(& $tr 'Dieser Befehl enthält Argumente oder verweist nicht direkt auf eine vorhandene EXE.');return}
        if([Windows.MessageBox]::Show($(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Start after 10 seconds?`n`n$path`n`nThe original startup entry remains unchanged."}else{"Nach 10 Sekunden starten?`n`n$path`n`nDer ursprüngliche Autostart bleibt bestehen."}),(& $tr 'Temporäre Startgruppe'),'YesNo','Question','No') -ne 'Yes'){return}
        $state.Path=$path;$ui.Launch.IsEnabled=$false;$ui.Cancel.IsEnabled=$true;$ui.Status.Text='Start in 10 Sekunden. Das Fenster muss geöffnet bleiben.';$timer.Start()
    }.GetNewClosure())
    $ui.Cancel.Add_Click({$timer.Stop();$state.Path=$null;$ui.Launch.IsEnabled=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text='Start abgebrochen.'}.GetNewClosure())
    $timer.Add_Tick({$timer.Stop();try{Start-Process -FilePath $state.Path -ErrorAction Stop;$ui.Status.Text='Anwendung gestartet.'}catch{$ui.Status.Text="Start fehlgeschlagen: $_"}finally{$state.Path=$null;$ui.Launch.IsEnabled=$true;$ui.Cancel.IsEnabled=$false}}.GetNewClosure())
    $ui.Settings.Add_Click({try{Start-Process 'ms-settings:signinoptions' -ErrorAction Stop}catch{$ui.Status.Text='Anmeldeoptionen konnten nicht geöffnet werden.'}}.GetNewClosure())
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
    }.GetNewClosure())
    $restore.Add_Click({
        $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.InitialDirectory=Join-Path $env:LOCALAPPDATA 'TGF5\startup-backups';$dialog.Filter='TGF Autostart-Sicherung (*.json)|*.json'
        if(-not $dialog.ShowDialog($window)){return}
        if([Windows.MessageBox]::Show((& $tr 'Verzögerte Aufgabe dieses Kontos entfernen und bei vorhandenem Programm den gesicherten Autostart wiederherstellen?'),(& $tr 'Rücknahme'),'YesNo','Question','No') -ne 'Yes'){return}
        try{$result=Undo-TGFDelayedStartup -Backup $dialog.FileName;$ui.Status.Text=$result.Message}catch{$ui.Status.Text="Rücknahme fehlgeschlagen: $_"}
    }.GetNewClosure())
    $window.Add_Loaded({$report=Get-TGFStartupReport;$ui.Entries.ItemsSource=$report.Entries;$ui.Events.ItemsSource=$report.Events;if($report.Warnings.Count){$ui.Status.Text=$report.Warnings -join ' · '}}.GetNewClosure())
    $window.Add_Closed({$timer.Stop();$state.Path=$null}.GetNewClosure());$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
