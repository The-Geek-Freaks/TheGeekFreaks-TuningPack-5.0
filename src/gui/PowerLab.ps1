#Requires -Version 5.1
function Show-TGFPowerLab {
    param($Owner, [switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, System.Windows.Forms
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\PowerLab.ps1')
    $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Energie &amp; Akku" Width="980" Height="740" MinWidth="750" MinHeight="540" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#372D50"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="13,8"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Margin" Value="0,3,8,3"/></Style>
 <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 <Style TargetType="TextBox"><Setter Property="Background" Value="#25232F"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="7,5"/><Setter Property="BorderBrush" Value="#544B64"/></Style>
 <Style TargetType="ComboBox"><Setter Property="Padding" Value="8,5"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 <Style TargetType="TabItem"><Setter Property="Padding" Value="13,8"/><Setter Property="Foreground" Value="#191720"/><Setter Property="Background" Value="#D9D4EB"/></Style>
</Window.Resources>
<Grid Margin="24,18"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel>
 <TextBlock Text="TGF 5.0.1    /    SYSTEM &amp; NETZ" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold"/>
 <TextBlock Text="Energie &amp; Akku" FontSize="25" FontWeight="SemiBold" Margin="0,3,0,12"/>
 <Border Background="#262332" CornerRadius="9" Padding="14,10" Margin="0,0,0,16">
  <StackPanel>
   <DockPanel><TextBlock x:Name="Remaining" DockPanel.Dock="Right" FontWeight="SemiBold" Foreground="#C3ADFF"/><TextBlock Text="PC wach halten" FontSize="17" FontWeight="SemiBold"/></DockPanel>
   <WrapPanel Margin="0,5">
    <ComboBox x:Name="Minutes" IsEditable="True" Width="90" AutomationProperties.Name="Minuten"/>
    <TextBlock Text="Minuten" Margin="8,0,16,0"/>
    <CheckBox x:Name="Screen" Content="Bildschirm anlassen" VerticalAlignment="Center" Foreground="White" Margin="0,0,16,0"/>
    <Button x:Name="Hold" Content="Wachmodus starten" Background="#7442C1"/>
    <Button x:Name="Release" Content="Beenden" IsEnabled="False"/>
   </WrapPanel>
   <TextBlock Text="Gilt für 1 bis 1.440 Minuten, längstens bis zum Schließen. Sperre und manuelles Energiesparen bleiben möglich. Windows kann die Anfrage im Akkubetrieb früher beenden." FontSize="12" Foreground="#C8C4DA"/>
  </StackPanel>
 </Border>
</StackPanel>
<Grid Grid.Row="1"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
<TabControl Background="#1E1C28" BorderThickness="0" Padding="12" Foreground="#F6F5FB">
 <TabItem Header="Pläne wechseln"><StackPanel TextElement.Foreground="#F6F5FB">
  <WrapPanel Margin="0,0,0,8">
   <ComboBox x:Name="Mode" SelectedIndex="0" Width="228" AutomationProperties.Name="Wechselbedingung"><ComboBoxItem Content="Aktivität und Leerlauf"/><ComboBoxItem Content="Netz und Akku"/></ComboBox>
   <TextBlock x:Name="DelayLabel" Text="Leerlauf ab (Minuten)" Margin="14,0,8,0"/>
   <ComboBox x:Name="Delay" Width="82" AutomationProperties.Name="Leerlauf ab (Minuten)"/>
  </WrapPanel>
  <Grid><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
   <StackPanel Margin="0,0,10,0"><TextBlock x:Name="First" Text="Bei Eingabe" Margin="0,0,0,4"/><ComboBox x:Name="AcGuid" DisplayMemberPath="Label" AutomationProperties.Name="Erster Energieplan"/></StackPanel>
   <StackPanel Grid.Column="1"><TextBlock x:Name="Second" Text="Im Leerlauf" Margin="0,0,0,4"/><ComboBox x:Name="DcGuid" DisplayMemberPath="Label" AutomationProperties.Name="Zweiter Energieplan"/></StackPanel>
  </Grid>
  <WrapPanel Margin="0,9,0,0"><Button x:Name="PlanStart" Content="Sitzung starten" Background="#7442C1"/><Button x:Name="PlanStop" Content="Sitzung beenden" IsEnabled="False"/><Button x:Name="Recover" Content="Unterbrechung wiederherstellen"/></WrapPanel>
 </StackPanel></TabItem>
 <TabItem Header="App-Ausnahmen"><StackPanel TextElement.Foreground="#F6F5FB">
  <TextBlock Text="Eine lokale EXE von der Windows-Energiedrosselung ausnehmen. Das Programm wird dabei nicht gestartet." Margin="0,0,0,9"/>
  <DockPanel><Button DockPanel.Dock="Right" x:Name="Choose" Content="EXE wählen" Margin="10,0,0,0"/><TextBox x:Name="Program" AutomationProperties.Name="Vollständiger Pfad zur App-EXE"/></DockPanel>
  <WrapPanel Margin="0,9,0,0"><Button x:Name="AppList" Content="App-Ausnahmen anzeigen"/><Button x:Name="AppAdd" Content="App ausnehmen"/><Button x:Name="AppRestore" Content="App-Ausnahme zurück"/></WrapPanel>
 </StackPanel></TabItem>
 <TabItem Header="Ruhezustand"><StackPanel TextElement.Foreground="#F6F5FB">
  <TextBlock Text="Der reduzierte Modus unterstützt nur den Schnellstart. Bei unbekanntem Typ oder eigener Dateigröße wird nichts geändert." Margin="0,0,0,9"/>
  <WrapPanel><Button x:Name="HibernateFull" Content="Ruhezustand: voll"/><Button x:Name="HibernateReduced" Content="Ruhezustand: reduziert"/><Button x:Name="HibernateRestore" Content="Ruhezustand zurück"/></WrapPanel>
 </StackPanel></TabItem>
</TabControl>
<DockPanel Grid.Row="1" Margin="0,10,0,0">
 <WrapPanel DockPanel.Dock="Top" Margin="0,0,0,6"><Button x:Name="Refresh" Content="Status / Pläne"/><Button x:Name="Wake" Content="Aufweckursachen und Energieanfragen"/></WrapPanel>
 <TextBox x:Name="Output" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="13" AutomationProperties.Name="Ergebnis"/>
</DockPanel>
</Grid>
<TextBlock Grid.Row="2" x:Name="Message" Text="Bereit" Foreground="#CBB6FF" Margin="0,10,0,0"/>
</Grid></Window>
'@
    $reader=New-Object System.Xml.XmlNodeReader ([xml]$markup)
    try {$window=[Windows.Markup.XamlReader]::Load($reader)} finally {$reader.Close()}
    if ($Owner) {$window.Owner=$Owner}
    $controls=@{}
    foreach($match in [regex]::Matches($markup,'x:Name="(\w+)"')){
        $name=$match.Groups[1].Value
        $controls[$name]=$window.FindName($name)
        if(-not $controls[$name]){throw "PowerLab control missing: $name"}
    }
    $translate={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    $controls.Minutes.ItemsSource=@(5,15,30,60,90,120,240,480,720,1440)
    $controls.Minutes.SelectedIndex=2
    $controls.Delay.ItemsSource=@(1,2,5,10,15,30,60,120)
    $controls.Delay.SelectedIndex=2
    $state=@{Session=$null;Timer=[Windows.Threading.DispatcherTimer]::new();Request=$null;Clock=[Windows.Threading.DispatcherTimer]::new()}
    function Sync-TGFPlanFields {
        $idle=$controls.Mode.SelectedIndex -eq 0
        $controls.DelayLabel.Visibility=$controls.Delay.Visibility=if($idle){'Visible'}else{'Collapsed'}
        $controls.First.Text=if($idle){& $translate 'Bei Eingabe'}else{& $translate 'Netzbetrieb'}
        $controls.Second.Text=if($idle){& $translate 'Im Leerlauf'}else{& $translate 'Akkubetrieb'}
    }
    function Update-TGFPowerControls {
        $running=$null -ne $state.Session
        foreach($key in 'Mode','AcGuid','DcGuid','Delay'){$controls[$key].IsEnabled=-not $running}
        $controls.Recover.IsEnabled=-not $running -and (Test-Path -LiteralPath $script:TGFPowerLabSessionPath)
        $controls.PlanStart.IsEnabled=-not $running -and -not $controls.Recover.IsEnabled -and
            $controls.AcGuid.SelectedIndex -ge 0 -and $controls.DcGuid.SelectedIndex -ge 0 -and
            $controls.AcGuid.SelectedItem.Id -ne $controls.DcGuid.SelectedItem.Id
        $controls.PlanStop.IsEnabled=$running
        $active=$null -ne $state.Request
        foreach($key in 'Minutes','Screen','Hold'){$controls[$key].IsEnabled=-not $active}
        $controls.Release.IsEnabled=$active
    }
    function Stop-TGFHold {
        $state.Clock.Stop()
        if($state.Request){$state.Request.Dispose();$state.Request=$null}
        $controls.Remaining.Text=& $translate 'Wachmodus aus'
        Update-TGFPowerControls
    }
    function Show-TGFPowerPlans {
        $active=Get-TGFPowerLabActiveScheme
        $items=@(foreach($p in Get-TGFPowerLabPlans){
            $label=($p.Description -split [regex]::Escape($p.Guid),2)[-1].Trim().TrimEnd('*').Trim().TrimStart('(').TrimEnd(')')
            if(-not $label){$label=$p.Guid}
            [pscustomobject]@{Id=$p.Guid;Label="$label   ·   $($p.Guid.Substring(0,8))"}
        })
        if(-not $state.Session){
            $controls.AcGuid.ItemsSource=$items;$controls.DcGuid.ItemsSource=$items
            $controls.AcGuid.SelectedItem=($items | Where-Object Id -eq $active | Select-Object -First 1)
            $controls.DcGuid.SelectedItem=($items | Where-Object Id -ne $active | Select-Object -First 1)
        }
        $controls.Output.Text=@($items|ForEach-Object{if($_.Id -eq $active){"●  "+$_.Label}else{"    "+$_.Label}}) -join [Environment]::NewLine
        Update-TGFPowerControls
        $controls.Message.Text=if($controls.Recover.IsEnabled){& $translate 'Offene Sitzung gefunden. Zuerst wiederherstellen.'}
            elseif($items.Count -lt 2){& $translate 'Windows bietet nur einen Energieplan. Für den Wechsel sind zwei nötig.'}
            else{& $translate 'Die Umschaltung läuft nur in diesem Fenster. Beim Schließen wird der ursprüngliche Plan wiederhergestellt.'}
    }
    $controls.Mode.Add_SelectionChanged({Sync-TGFPlanFields})
    $controls.AcGuid.Add_SelectionChanged({Update-TGFPowerControls})
    $controls.DcGuid.Add_SelectionChanged({Update-TGFPowerControls})
    if ($SelfTest) {
        $controls.Mode.SelectedIndex=1
        $hidden=$controls.Delay.Visibility -eq 'Collapsed'
        $controls.Mode.SelectedIndex=0
        return @{Success=($hidden -and $controls.Delay.Visibility -eq 'Visible' -and $controls.Minutes.SelectedItem -eq 30 -and $controls.HibernateFull -and $controls.PlanStart -and $controls.Hold);Window=$window}
    }
    $state.Clock.Interval=[TimeSpan]::FromMilliseconds(500)
    $state.Clock.Add_Tick({
        if(-not $state.Request -or -not $state.Request.Active -or $state.Request.RemainingSeconds -le 0){Stop-TGFHold;return}
        $controls.Remaining.Text=(& $translate 'Verbleibend')+'  '+[TimeSpan]::FromSeconds($state.Request.RemainingSeconds).ToString('hh\:mm\:ss')
    })
    $controls.Hold.Add_Click({
        try{
            if($state.Request){return}
            $minutes=0
            if(-not [int]::TryParse($controls.Minutes.Text,[ref]$minutes) -or $minutes -lt 1 -or $minutes -gt 1440){
                throw (& $translate 'Bitte 1 bis 1.440 ganze Minuten eingeben.')
            }
            $state.Request=Start-TGFPowerRequest -Minutes $minutes -Display:([bool]$controls.Screen.IsChecked)
            $state.Clock.Start();Update-TGFPowerControls
        }catch{$controls.Message.Text=$_.Exception.Message}
    })
    $controls.Release.Add_Click({Stop-TGFHold})
    $controls.Refresh.Add_Click({try{Show-TGFPowerPlans}catch{$controls.Message.Text=$_.Exception.Message}})
    $controls.Wake.Add_Click({
        try{
            $result=Get-TGFPowerLabRequests
            $controls.Output.Text=@(foreach($key in '/requests','/lastwake','/waketimers'){"powercfg $key";$result[$key].Output;''}) -join [Environment]::NewLine
        }catch{$controls.Message.Text=$_.Exception.Message}
    })
    $display={param($value) $controls.Output.Text=$value | ConvertTo-Json -Depth 10; $controls.Message.Text=& $translate 'Abgeschlossen'}
    $controls.Choose.Add_Click({$dialog=New-Object Microsoft.Win32.OpenFileDialog;$dialog.Filter='Programme|*.exe';if($dialog.ShowDialog()){$controls.Program.Text=$dialog.FileName}})
    $controls.AppList.Add_Click({try {$controls.Output.Text=Get-TGFPowerLabThrottleList;$controls.Message.Text=& $translate 'Aktuelle Ausnahmen'}catch{$controls.Message.Text=& $translate $_.Exception.Message}})
    $controls.AppAdd.Add_Click({
        try {
            $program=$controls.Program.Text.Trim();$before=Get-TGFPowerLabThrottleList
            $confirm=(& $translate 'Aktuelle Ausnahmen:')+"`n$before`n`n"+(& $translate 'Power Throttling für diese EXE ausnehmen?')+"`n$program`n`n"+(& $translate 'Eine Rücksetzung zur Windows-Voreinstellung wird gesichert.')
            if ([Windows.MessageBox]::Show($confirm,(& $translate 'App-Ausnahme'),'YesNo','Warning','No') -eq 'Yes') {& $display (Set-TGFPowerLabAppExemption -Program $program)}
        } catch {$controls.Message.Text=& $translate $_.Exception.Message}
    })
    $controls.AppRestore.Add_Click({try {if([Windows.MessageBox]::Show((& $translate 'Gesicherte App-Ausnahme zur Windows-Voreinstellung zurücksetzen?'),(& $translate 'App-Ausnahme'),'YesNo','Warning','No') -eq 'Yes'){& $display (Restore-TGFPowerLabAppExemption -Program $controls.Program.Text.Trim())}}catch{$controls.Message.Text=& $translate $_.Exception.Message}})
    foreach($name in @('HibernateFull','HibernateReduced')) {
        $controls[$name].Tag=if($name -eq 'HibernateFull'){'full'}else{'reduced'}
        $controls[$name].Add_Click({try {$type=[string]$this.Tag;$current=Get-TGFPowerLabHibernate;$text=& $translate ('Aktuell: {0}, bekannt: {1}. Auf {2} umstellen? Reduziert unterstützt keinen vollständigen Ruhezustand.' -f $current.Type,$current.Known,$type);if([Windows.MessageBox]::Show($text,(& $translate 'Ruhezustand'),'YesNo','Warning','No') -eq 'Yes'){& $display (Set-TGFPowerLabHibernateType -Type $type)}}catch{$controls.Message.Text=& $translate $_.Exception.Message}})
    }
    $controls.HibernateRestore.Add_Click({try {if([Windows.MessageBox]::Show((& $translate 'Gesicherten Ruhezustand wiederherstellen?'),(& $translate 'Ruhezustand'),'YesNo','Warning','No') -eq 'Yes'){& $display (Restore-TGFPowerLabHibernate)}}catch{$controls.Message.Text=& $translate $_.Exception.Message}})
    function Invoke-TGFPlanTick {
        if(-not $state.Session){return}
        try{
            $line=[string][Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus
            $seconds=if($state.Session.Mode -eq 'Idle'){[TGF.PowerSession]::IdleSeconds()}else{0}
            $choice=Resolve-TGFPowerLabChoice $state.Session $line $seconds
            if(-not $choice){$controls.Message.Text=& $translate 'Netz-/Akkuzustand unbekannt, keine Umschaltung.';return}
            $result=Update-TGFPowerLabPlanSession $state.Session $choice
            $activeLabel=if($choice -eq 'Online'){$controls.AcGuid.SelectedItem.Label}else{$controls.DcGuid.SelectedItem.Label}
            $controls.Message.Text=(& $translate 'Aktiver Energieplan')+'   ·   '+$activeLabel
        }catch{$state.Timer.Stop();$controls.Message.Text=& $translate $_.Exception.Message}
    }
    $state.Timer.Interval=[TimeSpan]::FromSeconds(5)
    $state.Timer.Add_Tick({Invoke-TGFPlanTick})
    $controls.PlanStart.Add_Click({
        try{
            if($state.Session){return}
            $idle=$controls.Mode.SelectedIndex -eq 0
            $mode=if($idle){'Idle'}else{'Battery'}
            $prompt=@($controls.First.Text+'  ·  '+$controls.AcGuid.SelectedItem.Label
                      $controls.Second.Text+'  ·  '+$controls.DcGuid.SelectedItem.Label
                      if($idle){$controls.DelayLabel.Text+'  ·  '+$controls.Delay.SelectedItem}
                      ''
                      & $translate 'Sitzung starten? Beim Schließen wird das ursprüngliche Schema wiederhergestellt.') -join [Environment]::NewLine
            if([Windows.MessageBox]::Show($prompt,(& $translate 'Energie & Akku'),'YesNo','Question','No') -ne 'Yes'){return}
            if($idle){Initialize-TGFPowerSession}
            $state.Session=Start-TGFPowerLabPlanSession -AcGuid $controls.AcGuid.SelectedItem.Id -DcGuid $controls.DcGuid.SelectedItem.Id -Mode $mode -IdleMinutes $controls.Delay.SelectedItem
            Update-TGFPowerControls
            $state.Timer.Start();Invoke-TGFPlanTick
        }catch{$controls.Message.Text=& $translate $_.Exception.Message}
    })
    $controls.PlanStop.Add_Click({
        try {
            if(-not $state.Session){return}
            $state.Timer.Stop()
            $null=Stop-TGFPowerLabPlanSession -Session $state.Session
            $state.Session=$null
            Show-TGFPowerPlans
        }catch{$controls.Message.Text=& $translate $_.Exception.Message}
    })
    $controls.Recover.Add_Click({
        try{
            if($state.Session){return}
            if([Windows.MessageBox]::Show((& $translate 'Gesicherte unterbrochene Sitzung wiederherstellen?'),(& $translate 'Sitzung'),'YesNo','Warning','No') -eq 'Yes'){
                $null=Stop-TGFPowerLabPlanSession
                Show-TGFPowerPlans
            }
        }catch{$controls.Message.Text=& $translate $_.Exception.Message}
    })
    $window.Add_Closing({
        param($sender,$eventArgs)
        if($state.Session){
            $state.Timer.Stop()
            try{$null=Stop-TGFPowerLabPlanSession -Session $state.Session;$state.Session=$null}
            catch{
                $controls.Message.Text=& $translate $_.Exception.Message
                $prompt=$controls.Message.Text+[Environment]::NewLine+(& $translate 'Sicherung behalten und ohne weitere Änderung schließen?')
                $eventArgs.Cancel=[Windows.MessageBox]::Show($prompt,'TGF 5.0.1','YesNo','Warning','No') -ne 'Yes'
            }
        }
        if(-not $eventArgs.Cancel){Stop-TGFHold}
    })
    Stop-TGFHold
    Sync-TGFPlanFields
    try{Show-TGFPowerPlans}catch{$controls.Message.Text=& $translate $_.Exception.Message}
    try{if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$null=$window.ShowDialog()}}
    finally{$state.Timer.Stop();$state.Clock.Stop();if($state.Request){$state.Request.Dispose()}}
}
