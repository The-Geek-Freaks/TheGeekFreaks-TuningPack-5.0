#Requires -Version 5.1
function Show-TGFPowerLab {
    param($Owner, [switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework
    $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF Power-Labor" Width="1000" Height="760" MinWidth="800" MinHeight="600" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#302D3D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="10,8"/><Setter Property="Margin" Value="3"/></Style><Style TargetType="TextBox"><Setter Property="Background" Value="#25232F"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="6"/><Setter Property="Margin" Value="3"/></Style></Window.Resources>
<Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Power-Labor" FontSize="26" FontWeight="Bold"/><TextBlock Text="Energiepläne, App-Ausnahmen und Ruhezustand mit Sicherung und Rücklesen." Foreground="#B9B5CC" Margin="0,4,0,10"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><StackPanel><TextBlock Text="Netzbetrieb: Energieschema-GUID"/><TextBox x:Name="AcGuid"/></StackPanel><StackPanel Grid.Column="1"><TextBlock Text="Akkubetrieb: Energieschema-GUID"/><TextBox x:Name="DcGuid"/></StackPanel></Grid>
<Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions><StackPanel><TextBlock Text="Vollständiger Pfad zur App-EXE"/><TextBox x:Name="Program"/></StackPanel><Button Grid.Column="1" x:Name="Choose" Content="EXE wählen" VerticalAlignment="Bottom"/></Grid>
<WrapPanel Grid.Row="3" Margin="0,10,0,10"><Button x:Name="Refresh" Content="Status / Pläne"/><Button x:Name="Wake" Content="Wake / Power Requests"/><Button x:Name="AppList" Content="App-Ausnahmen anzeigen"/><Button x:Name="AppAdd" Content="App ausnehmen"/><Button x:Name="AppRestore" Content="App-Ausnahme zurück"/><Button x:Name="HibernateFull" Content="Ruhezustand: voll"/><Button x:Name="HibernateReduced" Content="Ruhezustand: reduziert"/><Button x:Name="HibernateRestore" Content="Ruhezustand zurück"/><Button x:Name="PlanStart" Content="AC/DC-Sitzung starten"/><Button x:Name="PlanStop" Content="Sitzung beenden"/><Button x:Name="Recover" Content="Unterbrechung wiederherstellen"/></WrapPanel>
<TextBox Grid.Row="4" x:Name="Output" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12"/><TextBlock Grid.Row="5" x:Name="Message" Text="Bereit" Foreground="#B9A4FF" Margin="4,10,0,0"/></Grid></Window>
'@
    $reader=New-Object System.Xml.XmlNodeReader ([xml]$markup)
    try {$window=[Windows.Markup.XamlReader]::Load($reader)} finally {$reader.Close()}
    if ($SelfTest) {return @{Success=($null -ne $window.FindName('PlanStart') -and $null -ne $window.FindName('HibernateFull'));Window=$window}}
    if ($Owner) {$window.Owner=$Owner}
    Add-Type -AssemblyName System.Windows.Forms
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\PowerLab.ps1')
    $controls=@{}
    foreach($name in @('AcGuid','DcGuid','Program','Choose','Refresh','Wake','AppList','AppAdd','AppRestore','HibernateFull','HibernateReduced','HibernateRestore','PlanStart','PlanStop','Recover','Output','Message')) {$controls[$name]=$window.FindName($name)}
    $translate={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    $state=@{Session=$null;Timer=$null}
    $display={param($value) $controls.Output.Text=$value | ConvertTo-Json -Depth 10; $controls.Message.Text=& $translate 'Abgeschlossen'}.GetNewClosure()
    $controls.Choose.Add_Click({$dialog=New-Object Microsoft.Win32.OpenFileDialog;$dialog.Filter='Programme|*.exe';if($dialog.ShowDialog()){$controls.Program.Text=$dialog.FileName}}.GetNewClosure())
    $controls.Refresh.Add_Click({try {& $display @{Active=(Get-TGFPowerLabActiveScheme);Plans=@(Get-TGFPowerLabPlans);Hibernate=(Get-TGFPowerLabHibernate);AppSupport=(Get-TGFPowerLabThrottleSupport);RecoveryExists=(Test-Path -LiteralPath $script:TGFPowerLabSessionPath)}} catch {$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    $controls.Wake.Add_Click({try {& $display (Get-TGFPowerLabRequests)}catch{$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    $controls.AppList.Add_Click({try {$controls.Output.Text=Get-TGFPowerLabThrottleList;$controls.Message.Text=& $translate 'Aktuelle Ausnahmen'}catch{$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    $controls.AppAdd.Add_Click({
        try {
            $program=$controls.Program.Text.Trim();$before=Get-TGFPowerLabThrottleList
            $confirm=(& $translate 'Aktuelle Ausnahmen:')+"`n$before`n`n"+(& $translate 'Power Throttling für diese EXE ausnehmen?')+"`n$program`n`n"+(& $translate 'Eine Rücksetzung zur Windows-Voreinstellung wird gesichert.')
            if ([Windows.MessageBox]::Show($confirm,(& $translate 'App-Ausnahme'),'YesNo','Warning') -eq 'Yes') {& $display (Set-TGFPowerLabAppExemption -Program $program)}
        } catch {$controls.Message.Text="Fehler: $_"}
    }.GetNewClosure())
    $controls.AppRestore.Add_Click({try {if([Windows.MessageBox]::Show((& $translate 'Gesicherte App-Ausnahme zur Windows-Voreinstellung zurücksetzen?'),(& $translate 'App-Ausnahme'),'YesNo','Warning') -eq 'Yes'){& $display (Restore-TGFPowerLabAppExemption -Program $controls.Program.Text.Trim())}}catch{$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    foreach($name in @('HibernateFull','HibernateReduced')) {
        $controls[$name].Tag=if($name -eq 'HibernateFull'){'full'}else{'reduced'}
        $controls[$name].Add_Click({try {$type=[string]$this.Tag;$current=Get-TGFPowerLabHibernate;$text=& $translate ('Aktuell: {0}, bekannt: {1}. Auf {2} umstellen? Reduziert unterstützt keinen vollständigen Ruhezustand.' -f $current.Type,$current.Known,$type);if([Windows.MessageBox]::Show($text,(& $translate 'Ruhezustand'),'YesNo','Warning') -eq 'Yes'){& $display (Set-TGFPowerLabHibernateType -Type $type)}}catch{$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    }
    $controls.HibernateRestore.Add_Click({try {if([Windows.MessageBox]::Show((& $translate 'Gesicherten Ruhezustand wiederherstellen?'),(& $translate 'Ruhezustand'),'YesNo','Warning') -eq 'Yes'){& $display (Restore-TGFPowerLabHibernate)}}catch{$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    $controls.PlanStart.Add_Click({
        try {
            if($state.Session){throw 'Sitzung läuft bereits.'}
            $text=(& $translate ('Aktuelles Schema: {0}' -f (Get-TGFPowerLabActiveScheme)))+"`n"+(& $translate ('Netz: {0}' -f $controls.AcGuid.Text))+"`n"+(& $translate ('Akku: {0}' -f $controls.DcGuid.Text))+"`n`n"+(& $translate 'Sitzung starten? Beim Schließen wird das ursprüngliche Schema wiederhergestellt.')
            if([Windows.MessageBox]::Show($text,(& $translate 'AC/DC-Sitzung'),'YesNo','Warning') -ne 'Yes'){return}
            $state.Session=Start-TGFPowerLabPlanSession -AcGuid $controls.AcGuid.Text.Trim() -DcGuid $controls.DcGuid.Text.Trim()
            $state.Timer=New-Object Windows.Threading.DispatcherTimer;$state.Timer.Interval=[TimeSpan]::FromSeconds(5)
            $state.Timer.Add_Tick({
                try {$line=[string][Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus;if($line -in @('Online','Offline')){$result=Update-TGFPowerLabPlanSession -Session $state.Session -LineStatus $line;$controls.Message.Text="AC/DC $line – $($result.Guid)"}else{$controls.Message.Text=& $translate 'Netz-/Akkuzustand unbekannt, keine Umschaltung.'}}
                catch {$state.Timer.Stop();$controls.Message.Text="Umschaltung angehalten: $_"}
            }.GetNewClosure());$state.Timer.Start();$controls.Message.Text=& $translate 'Sitzung gestartet. Umschaltung läuft nur bei geöffnetem Fenster.'
        }catch{$controls.Message.Text="Fehler: $_"}
    }.GetNewClosure())
    $controls.PlanStop.Add_Click({try {if(-not $state.Session){throw 'Keine Sitzung aktiv.'};$state.Timer.Stop();$result=Stop-TGFPowerLabPlanSession -Session $state.Session;$state.Session=$null;& $display $result}catch{$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    $controls.Recover.Add_Click({try {if($state.Session){throw 'Aktive Sitzung zuerst beenden.'};if([Windows.MessageBox]::Show((& $translate 'Gesicherte unterbrochene Sitzung wiederherstellen?'),(& $translate 'Sitzung'),'YesNo','Warning') -eq 'Yes'){& $display (Stop-TGFPowerLabPlanSession)}}catch{$controls.Message.Text="Fehler: $_"}}.GetNewClosure())
    $window.Add_Closing({param($sender,$eventArgs) if($state.Session){try{$state.Timer.Stop();Stop-TGFPowerLabPlanSession -Session $state.Session | Out-Null;$state.Session=$null}catch{$eventArgs.Cancel=$true;$controls.Message.Text="Wiederherstellung fehlgeschlagen: $_"}}}.GetNewClosure())
    $(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()}) | Out-Null
}
