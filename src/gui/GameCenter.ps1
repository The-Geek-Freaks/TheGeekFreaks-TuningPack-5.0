#Requires -Version 5.1
function Show-TGFGameCenter {
    param($Owner, [switch]$SelfTest)
    if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Das Gaming-Center benötigt einen STA-Thread.' }
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $gameCore = Join-Path (Split-Path -Parent $PSScriptRoot) 'core\GameCenter.ps1'
    . $gameCore
    $gameGuiRoot=$PSScriptRoot
    $gameDisplayCore=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\DisplayLab.ps1'
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Gaming-Center" Width="1000" Height="710" MinWidth="740" MinHeight="500" Background="#131218" Foreground="#F4F6FF" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F4F6FF"/></Style>
 <Style TargetType="Button"><Setter Property="Background" Value="#403164"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="11,8"/><Setter Property="Margin" Value="0,0,8,7"/><Setter Property="BorderBrush" Value="#665C7B"/><Setter Property="Cursor" Value="Hand"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="Tile" CornerRadius="7" Padding="{TemplateBinding Padding}" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Tile" Property="BorderBrush" Value="#C0A2FF"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Tile" Property="BorderBrush" Value="White"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="Tile" Property="Opacity" Value=".46"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Grid Margin="24,18"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.1    /    GAMING &amp; GERÄTE" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Gaming-Center" FontSize="25" FontWeight="Bold"/><TextBlock Text="Profil wählen, Framezeiten vergleichen und Einstellungen gezielt prüfen." Foreground="#CDCBD8" Margin="0,3,0,12"/></StackPanel>
<WrapPanel Grid.Row="1" Margin="0,0,0,12"><Button x:Name="Scan" Content="Spiele suchen"/><Button x:Name="Add" Content="Spiel hinzufügen"/><Button x:Name="Save" Content="Spielprofil speichern"/><Button x:Name="Frame" Content="Framezeiten vergleichen"/><Button x:Name="Overlays" Content="Overlays prüfen"/></WrapPanel>
<Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions><Border Background="#262530" CornerRadius="12" Padding="12" Margin="0,0,8,0"><DockPanel><TextBlock DockPanel.Dock="Top" Text="SPIELE" FontWeight="Bold" Margin="0,0,0,8"/><ListBox x:Name="Games" DisplayMemberPath="Name" Background="#201F29" Foreground="White" BorderThickness="0"/></DockPanel></Border><Border Grid.Column="1" Background="#262530" CornerRadius="12" Padding="16"><ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel>
<Border Background="#31263F" CornerRadius="9" Padding="12" Margin="0,0,0,16"><StackPanel><TextBlock Text="BERICHTE &amp; SPIELOPTIONEN" Foreground="#CBB6FF" FontSize="11" FontWeight="SemiBold" Margin="0,0,0,6"/><Button x:Name="Cyberpunk" Background="#6B35FF" HorizontalAlignment="Stretch" ToolTip="Cyberpunk-2077-Berichte lokal auswerten und einzelne Optionen prüfen"><TextBlock Text="Cyberpunk 2077 · Berichte &amp; Einstellungen" TextWrapping="Wrap" TextAlignment="Center" FontWeight="SemiBold"/></Button><TextBlock Text="Vorhandene Berichte lokal auswerten. TGF startet kein Spiel." TextWrapping="Wrap" Foreground="#CDCBD8" FontSize="12"/></StackPanel></Border>
<TextBlock Text="SPIELDETAILS" Foreground="#B9A4FF" FontWeight="Bold"/><TextBlock x:Name="Details" Text="Wähle ein Spiel aus." TextWrapping="Wrap" Margin="0,10,0,16"/><TextBlock Text="FRAME-BUDGET UND FPS-LIMIT" FontWeight="Bold" Foreground="#B9A4FF"/><TextBlock Text="Monitorfrequenz manuell eingeben oder aktive Anzeige auswählen" TextWrapping="Wrap" Margin="0,8,0,5"/><WrapPanel><Button x:Name="ReadDisplays" Content="Anzeigen lesen"/><ComboBox x:Name="DisplayChoice" MinWidth="260" DisplayMemberPath="Label"/></WrapPanel><TextBlock Text="Monitor-Hz · stabile FPS · Ziel-FPS" Foreground="#CDCBD8" Margin="0,8,0,4"/><WrapPanel><TextBox x:Name="Hz" Width="90" Text="144" Margin="0,0,8,0"/><TextBox x:Name="FPS" Width="90" Text="120" Margin="0,0,8,0"/><TextBox x:Name="TargetFps" Width="90" Text="120" Margin="0,0,8,0"/><Button x:Name="Advice" Content="Berechnen"/></WrapPanel><WrapPanel Margin="0,8,0,0"><CheckBox x:Name="VrrConfirmed" Content="VRR aktiv und unterstützt" Foreground="White" VerticalAlignment="Center" Margin="0,0,12,6"/><TextBlock Text="Reserve %" VerticalAlignment="Center" Margin="0,0,5,6"/><TextBox x:Name="VrrReserve" Text="3" Width="65" Margin="0,0,0,6" ToolTip="Abstand unter der Bildwiederholrate in Prozent"/></WrapPanel><TextBlock x:Name="AdviceResult" TextWrapping="Wrap" Margin="0,8,0,0" Foreground="#CDCBD8"/><TextBlock Text="TEMPORÄRER PROZESS-BOOST" Foreground="#B9A4FF" FontWeight="Bold" Margin="0,14,0,6"/><TextBlock Text="Beim nächsten Start der ausgewählten EXE, solange dieses Fenster geöffnet ist" TextWrapping="Wrap" Foreground="#CDCBD8"/><CheckBox x:Name="UsePriority" Content="Priorität vorübergehend erhöhen" Foreground="White" Margin="0,8,0,3"/><CheckBox x:Name="UsePhysical" Content="Ein logischer Prozessor pro physischem Kern" Foreground="White" Margin="0,0,0,5"/><TextBlock Text="Konservative TGF-Schwelle: mindestens 8 verbleibende Kerne. Anwendung erst bei reagierendem Spielfenster. Bei über 12 Sekunden ohne Reaktion wird zurückgesetzt, sofern keine fremde Änderung vorliegt. Mehrere Prozessorgruppen werden nicht unterstützt." TextWrapping="Wrap" Foreground="#CDCBD8" FontSize="11"/><WrapPanel Margin="0,6,0,0"><Button x:Name="Boost" Content="Nächsten Start überwachen"/><Button x:Name="CancelBoost" Content="Überwachung / Boost beenden"/><Button x:Name="Recovery" Content="Wiederherstellung prüfen"/></WrapPanel><TextBlock Text="GPU FÜR DIESE EXE" Foreground="#B9A4FF" FontWeight="Bold" Margin="0,14,0,6"/><WrapPanel><ComboBox x:Name="GpuChoice" Width="140" SelectedIndex="0" Margin="0,0,8,0"><ComboBoxItem Content="Hohe Leistung"/><ComboBoxItem Content="Energiesparen"/></ComboBox><Button x:Name="GpuApply" Content="GPU speichern"/><Button x:Name="GpuUndo" Content="GPU zurücksetzen"/></WrapPanel><Button x:Name="Graphics" Content="Windows-Grafikeinstellungen öffnen" HorizontalAlignment="Left" Margin="0,8,0,0"/><TextBlock x:Name="OverlayResult" TextWrapping="Wrap" Margin="0,16,0,0" Foreground="#CDCBD8"/></StackPanel></ScrollViewer></Border></Grid>
<TextBlock Grid.Row="3" x:Name="Status" Margin="0,12,0,0" Foreground="#CDCBD8" TextWrapping="Wrap" Text="Launcher-Metadaten werden nur nach Klick gelesen."/></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml)); try { $w=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }; if($Owner){$w.Owner=$Owner}
    $area=[Windows.SystemParameters]::WorkArea
    $w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height)
    $w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height
    $ui=@{}; foreach($name in 'Cyberpunk','Scan','Add','Save','Frame','Overlays','Games','Details','Hz','FPS','Advice','AdviceResult','TargetFps','VrrConfirmed','VrrReserve','ReadDisplays','DisplayChoice','OverlayResult','Status','Boost','CancelBoost','Recovery','UsePriority','UsePhysical','Graphics','GpuChoice','GpuApply','GpuUndo'){$ui[$name]=$w.FindName($name)}
    $showDetails={ . $gameCore; $game=$ui.Games.SelectedItem; if($game){if($game.RefreshHz){$ui.Hz.Text=[string]$game.RefreshHz}; if($game.SustainedFps){$ui.FPS.Text=[string]$game.SustainedFps}; $ui.TargetFps.Text=if($null -ne $game.TargetFps){[string]$game.TargetFps}else{''}; $compat=Get-TGFGameCompatibility -InstallPath $game.InstallPath; $anti=if($compat.Detected.Count){$compat.Detected -join ', '}else{'keine bekannten Ordner erkannt'}; $ui.Details.Text="$($game.Name)`nQuelle: $($game.Source)`nInstallationspfad: $($game.InstallPath)`nEXE: $($game.ExePath)`nAnti-Cheat: $anti`n$($compat.Note)"} }.GetNewClosure()
    $ui.Games.Add_SelectionChanged($showDetails)
    $ui.Scan.Add_Click({ . $gameCore; try { $games=@(Get-TGFGameInventory) + @(Get-TGFAdditionalGameInventory); $ui.Games.Items.Clear(); foreach($profile in @(Get-TGFGameProfileStore)){[void]$ui.Games.Items.Add($profile)}; foreach($game in $games){[void]$ui.Games.Items.Add($game)}; $ui.Status.Text="$($games.Count) installierte Einträge gefunden. Einige Bibliotheken oder Berechtigungen können die Erkennung einschränken." } catch {$ui.Status.Text="Suche fehlgeschlagen: $($_.Exception.Message)"} }.GetNewClosure())
    $ui.Add.Add_Click({ $dialog=New-Object Microsoft.Win32.OpenFileDialog; $dialog.Filter='Anwendungen (*.exe)|*.exe'; if($dialog.ShowDialog($w)){ $file=Get-Item -LiteralPath $dialog.FileName; $game=[pscustomobject]@{Id=('local:'+ $file.FullName);Name=$file.BaseName;Source='Lokal';InstallPath=$file.DirectoryName;ExePath=$file.FullName}; [void]$ui.Games.Items.Add($game); $ui.Games.SelectedItem=$game; $ui.Status.Text='Spiel für diese Sitzung hinzugefügt.' } }.GetNewClosure())
    $ui.Save.Add_Click({
        $game=$ui.Games.SelectedItem
        if(-not $game){$ui.Status.Text='Bitte zuerst ein Spiel auswählen.'; return}
        try {
            $fps=0.0; $hz=0.0
            if(-not [double]::TryParse($ui.FPS.Text,[ref]$fps) -or -not [double]::TryParse($ui.Hz.Text,[ref]$hz) -or $fps -le 0 -or $hz -le 0){throw 'Bitte gültige FPS- und Monitorwerte eingeben.'}
            [void](Get-TGFFrameBudget -RefreshHz $hz -SustainedFps $fps -TargetFps $fps)
            $target=$null
            if(-not [string]::IsNullOrWhiteSpace($ui.TargetFps.Text)){ $number=0.0; if(-not [double]::TryParse($ui.TargetFps.Text,[ref]$number) -or [double]::IsNaN($number) -or [double]::IsInfinity($number) -or $number -lt 1 -or $number -gt 1000){throw 'Ziel-FPS müssen zwischen 1 und 1000 liegen.'}; $target=$number }
            $profiles=@(Get-TGFGameProfileStore | Where-Object { $_.Id -ne $game.Id })
            $profiles+= [pscustomobject]@{Id=$game.Id;Name=$game.Name;Source=$game.Source;InstallPath=$game.InstallPath;ExePath=$game.ExePath;RefreshHz=$hz;SustainedFps=$fps;TargetFps=$target}
            Save-TGFGameProfileStore -Profiles $profiles
            $ui.Status.Text='Spielprofil gespeichert. Die Werte dienen der Beratung und ändern keine Windows-Einstellungen.'
        } catch { $ui.Status.Text="Profil konnte nicht gespeichert werden: $($_.Exception.Message)" }
    }.GetNewClosure())
    if(-not $SelfTest) { try { foreach($profile in @(Get-TGFGameProfileStore)){[void]$ui.Games.Items.Add($profile)} } catch { $ui.Status.Text=$_.Exception.Message } }
    $monitor=@{ Armed=$false; Path=$null; Existing=@(); Event=$null; GuardianId=$null; Priority=$false; Physical=$false; StatusFile=$null; LastStatus=$null; WindowClosed=$false }
    $timer=New-Object Windows.Threading.DispatcherTimer; $timer.Interval=[TimeSpan]::FromSeconds(1)
    $stopMonitor={
        $monitor.Armed=$false
        if($monitor.Event){[void]$monitor.Event.Set()}
        if(-not $monitor.GuardianId){$timer.Stop();if($monitor.Event){$monitor.Event.Dispose();$monitor.Event=$null}}
    }.GetNewClosure()
    $timer.Add_Tick({
        . $gameCore
        if($monitor.GuardianId){
            if($monitor.StatusFile -and (Test-Path -LiteralPath $monitor.StatusFile)) { try { $message=Get-Content -LiteralPath $monitor.StatusFile -Raw -Encoding UTF8 -ErrorAction Stop; if($message){$monitor.LastStatus=$message; if(-not $monitor.WindowClosed){$ui.Status.Text=$message}} } catch {} }
            $guard=Get-Process -Id $monitor.GuardianId -ErrorAction SilentlyContinue
            if(-not $guard){$timer.Stop();$monitor.GuardianId=$null;if($monitor.Event){$monitor.Event.Dispose();$monitor.Event=$null};if(-not $monitor.WindowClosed){$ui.Status.Text=if($monitor.LastStatus){'Helfer beendet. '+$monitor.LastStatus}else{'Helfer beendet. Keine Ausführung bestätigt; Wiederherstellung prüfen.'}};if($monitor.StatusFile -and (Test-Path -LiteralPath $monitor.StatusFile)){Remove-Item -LiteralPath $monitor.StatusFile -ErrorAction SilentlyContinue};$monitor.StatusFile=$null}
            else{$guard.Dispose()};return
        }
        if(-not $monitor.Armed){return}
        try {
            $all=@(Get-TGFGameSessionProcesses -ExePath $monitor.Path)
            $new=@(Get-TGFNewGameProcesses -Current $all -Existing $monitor.Existing)
            if($new.Count -gt 0 -and $all.Count -ne 1){& $stopMonitor;$ui.Status.Text='Mehrere passende Prozesse gefunden. Boost wurde nicht gestartet.';return}
            if($new.Count -eq 1){
                $boost=Start-TGFGameBoost -ExePath $monitor.Path -ProcessId $new[0].Id -CancelEvent $monitor.EventName -PriorityBoost:([bool]$monitor.Priority) -PhysicalCores:([bool]$monitor.Physical) -ReportStatus
                $monitor.Armed=$false;$monitor.GuardianId=$boost.GuardianId;$monitor.StatusFile=$boost.StatusFile;$monitor.LastStatus=$null;$ui.Status.Text=$boost.Note
            }
        } catch {& $stopMonitor;$ui.Status.Text="Überwachung beendet: $($_.Exception.Message)"}
    }.GetNewClosure())
    $ui.Boost.Add_Click({
        . $gameCore
        try {
            if($monitor.Armed -or $monitor.GuardianId){throw 'Eine Überwachung oder ein Boost läuft bereits.'}
            $game=$ui.Games.SelectedItem; if(-not $game -or -not $game.ExePath -or -not (Test-Path -LiteralPath $game.ExePath -PathType Leaf)){throw 'Bitte ein Spiel mit vorhandener EXE auswählen.'}
            $monitor.Priority=[bool]$ui.UsePriority.IsChecked; $monitor.Physical=[bool]$ui.UsePhysical.IsChecked
            if(-not $monitor.Priority -and -not $monitor.Physical){throw 'Bitte mindestens eine temporäre Option auswählen.'}
            $selected=@();if($monitor.Priority){$selected+=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'raise priority to AboveNormal when needed'}else{'Priorität bei Bedarf auf AboveNormal erhöhen'}};if($monitor.Physical){$selected+=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'one logical processor per physical core within the existing affinity'}else{'ein logischer Prozessor je physischem Kern innerhalb der vorhandenen Affinität'}}
            $answer=[Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"On the next launch of $($game.Name) apply: $($selected -join ', '). Original values will be restored unless changed in the meantime."}else{"Beim nächsten Start von $($game.Name) anwenden: $($selected -join ', '). Ursprüngliche Werte werden zurückgesetzt, sofern sie nicht zwischenzeitlich anders geändert wurden."}), $(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Enable game options'}else{'Spieloptionen aktivieren'}), 'YesNo', 'Question', 'No')
            if($answer -ne [Windows.MessageBoxResult]::Yes){return}
            $monitor.Path=[IO.Path]::GetFullPath($game.ExePath); $monitor.Existing=@(Get-TGFGameSessionProcesses -ExePath $monitor.Path | ForEach-Object Key)
            $monitor.EventName='Local\TGF5-Boost-'+[guid]::NewGuid().ToString('N'); $monitor.Event=New-Object Threading.EventWaitHandle($false,[Threading.EventResetMode]::ManualReset,$monitor.EventName)
            $monitor.Armed=$true;$timer.Start();$ui.Status.Text='Überwachung aktiv. Sie gilt nur für den nächsten manuellen Start bei geöffnetem Fenster.'
        } catch {$ui.Status.Text=$_.Exception.Message}
    }.GetNewClosure())
    $ui.CancelBoost.Add_Click({& $stopMonitor;$ui.Status.Text='Überwachung oder Boost wird beendet.'}.GetNewClosure())
    $w.Add_Closed({$monitor.WindowClosed=$true;& $stopMonitor;if(-not $monitor.GuardianId){$timer.Stop()}}.GetNewClosure())
    $ui.Recovery.Add_Click({
        try { $folder=Join-Path $env:LOCALAPPDATA 'TGF5\game-recovery'; if(-not (Test-Path -LiteralPath $folder)){$ui.Status.Text='Keine offenen Wiederherstellungen.';return}; $files=@(Get-ChildItem -LiteralPath $folder -Filter 'priority-*.json' -File); $restored=0; $open=0; foreach($file in $files){try{Restore-TGFGameBoost -RecoveryFile $file.FullName; $restored++}catch{$open++}}; $ui.Status.Text="$restored Wiederherstellungen abgeschlossen, $open noch offen oder durch aktive Helfer überwacht." }catch{$ui.Status.Text=$_.Exception.Message}
    }.GetNewClosure())
    $ui.GpuApply.Add_Click({ . $gameCore; try { $game=$ui.Games.SelectedItem; if(-not $game -or -not $game.ExePath){throw 'Bitte ein Spiel mit bekannter EXE auswählen.'}; $pref=if($ui.GpuChoice.SelectedIndex -eq 1){'PowerSaving'}else{'HighPerformance'}; if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Change GPU preference for $($game.Name)? The current setting will be backed up."}else{"GPU-Präferenz für $($game.Name) ändern? Die bisherige Einstellung wird gesichert."}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'GPU preference'}else{'GPU-Präferenz'}),'YesNo','Question') -ne [Windows.MessageBoxResult]::Yes){return}; [void](Invoke-TGFGameGpuPreference -ExePath $game.ExePath -Preference $pref); $ui.Status.Text=$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'GPU preference saved. The original setting was backed up. Windows and the application choose the actual GPU.'}else{'GPU-Präferenz gespeichert. Die ursprüngliche Einstellung wurde gesichert; Windows und die Anwendung entscheiden über die tatsächliche GPU.'}) } catch {$ui.Status.Text=$_.Exception.Message} }.GetNewClosure())
    $ui.GpuUndo.Add_Click({ . $gameCore; try { $game=$ui.Games.SelectedItem; if(-not $game -or -not $game.ExePath){throw 'Bitte ein Spiel mit bekannter EXE auswählen.'}; [void](Invoke-TGFGameGpuPreference -ExePath $game.ExePath -Undo); $ui.Status.Text='Ursprüngliche GPU-Präferenz wiederhergestellt.' } catch {$ui.Status.Text=$_.Exception.Message} }.GetNewClosure())
    $ui.Graphics.Add_Click({ Start-Process 'ms-settings:display-advancedgraphics' }.GetNewClosure())
    $ui.ReadDisplays.Add_Click({
        . $gameCore
        try {
            if(-not (Test-Path -LiteralPath $gameDisplayCore)){throw 'Anzeigenerkennung nicht verfügbar. Monitor-Hz manuell eingeben.'}
            . $gameDisplayCore
            $choices=@(Get-TGFGameDisplayChoices -Snapshots @(Get-TGFDisplaySnapshot))
            $ui.DisplayChoice.Items.Clear(); foreach($choice in $choices){[void]$ui.DisplayChoice.Items.Add($choice)}
            if($choices.Count -eq 1){$ui.DisplayChoice.SelectedIndex=0}
            $ui.Status.Text=if($choices.Count){'Windows meldet hier ganzzahlige Hz-Werte. Bei mehreren Anzeigen die Anzeige des Spiels auswählen; genaue Hz können manuell eingegeben werden.'}else{'Keine aktive Frequenz gefunden. Monitor-Hz manuell eingeben.'}
        } catch { $ui.Status.Text="Anzeigen konnten nicht gelesen werden: $($_.Exception.Message)" }
    }.GetNewClosure())
    $ui.DisplayChoice.Add_SelectionChanged({if($ui.DisplayChoice.SelectedItem){$ui.Hz.Text=[string]$ui.DisplayChoice.SelectedItem.Hz}}.GetNewClosure())
    $ui.Advice.Add_Click({
        . $gameCore
        try {
            $hz=0.0;$fps=0.0;$target=0.0;$reserve=3.0
            if(-not [double]::TryParse($ui.Hz.Text,[ref]$hz) -or -not [double]::TryParse($ui.FPS.Text,[ref]$fps) -or -not [double]::TryParse($ui.TargetFps.Text,[ref]$target)){throw 'Bitte gültige Zahlen für Hz, stabile FPS und Ziel-FPS eingeben.'}
            if($ui.VrrConfirmed.IsChecked -and -not [double]::TryParse($ui.VrrReserve.Text,[ref]$reserve)){throw 'Bitte eine gültige VRR-Reserve eingeben.'}
            $budget=Get-TGFFrameBudget -RefreshHz $hz -SustainedFps $fps -TargetFps $target -VrrConfirmed:([bool]$ui.VrrConfirmed.IsChecked) -ReservePercent $reserve
            $advice=Get-TGFGameFpsAdvice -RefreshHz $hz -SustainedFps $fps
            $parts=@("Ziel: $($budget.TargetFps) FPS = $([math]::Round($budget.FrameMs,2)) ms pro Bild. Anzeige: $([math]::Round($budget.RefreshMs,2)) ms pro Bildwechsel.","Limit-Ausgangspunkt: $($advice.SuggestedCap) FPS.")
            $parts+= 'Rechnerische Teiler: '+(($budget.Divisors | ForEach-Object {"1/$($_.Divisor): $($_.Fps) FPS"}) -join ' · ')
            if($budget.VrrConfirmed){$parts+= "VRR-Vorschlag · $($budget.VrrCap) FPS bei $($budget.ReservePercent) % Reserve. Die Reserve ist eine TGF-Faustregel. Untergrenze des Monitors prüfen."}
            $parts+= 'FPS-Limit · Möglichst nur einen Limiter verwenden. Ähnlich eingestellte Limits im Spiel, Treiber und RTSS können sich gegenseitig stören.'
            $parts+= 'NVIDIA Reflex · In unterstützten Spielen zuerst die Reflex-Option prüfen. Der Effekt hängt von Spiel und GPU-Auslastung ab.'
            $parts+= $budget.Warnings
            $ui.AdviceResult.Text=$parts -join "`n"
        } catch {$ui.AdviceResult.Text=$_.Exception.Message}
    }.GetNewClosure())
    $ui.Overlays.Add_Click({ . $gameCore; $list=@(Get-TGFGameOverlayInventory | Where-Object Running | ForEach-Object Name); $ui.OverlayResult.Text=if($list.Count){'Laufende Programme: '+($list -join ', ')+'. Overlay im Spiel separat prüfen.'}else{'Keine der geprüften Overlay-Anwendungen läuft.'} }.GetNewClosure())
    $ui.Cyberpunk.Add_Click({
        try {
            $file=Join-Path $gameGuiRoot 'GameTrialsView.ps1'
            if(-not (Test-Path -LiteralPath $file -PathType Leaf)){throw 'Cyberpunk-Berichte sind nicht verfügbar.'}
            . $file
            Show-TGFGameTrials -Owner $w |Out-Null
        } catch { $ui.Status.Text="Cyberpunk-Ansicht konnte nicht geöffnet werden: $($_.Exception.Message)" }
    }.GetNewClosure())
    $ui.Frame.Add_Click({ $file=Join-Path $gameGuiRoot 'FrameView.ps1'; if(Test-Path -LiteralPath $file){. $file; Show-TGFFrameView -Owner $w}else{$ui.Status.Text='Framezeit-Ansicht ist nicht verfügbar.'} }.GetNewClosure())
    if($SelfTest){try { if(-not $ui.Cyberpunk -or [string]$ui.Cyberpunk.Content.Text -ne 'Cyberpunk 2077 · Berichte & Einstellungen'){throw 'Cyberpunk-Zugang fehlt.'}; $game=[pscustomobject]@{Name='Testspiel';Source='Test';InstallPath='Test';ExePath='Test'}; [void]$ui.Games.Items.Add($game); $ui.Games.SelectedItem=$game; $ui.Hz.Text='144'; $ui.FPS.Text='120'; $ui.TargetFps.Text='120'; $ui.Advice.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)); if($ui.AdviceResult.Text -notmatch '1/2: 72 FPS'){throw 'Frame-Budget-Ansicht fehlgeschlagen'}; if($ui.AdviceResult.Text -match 'VRR-Vorschlag'){throw 'VRR ohne Bestätigung'}; $ui.FPS.Text='200'; $ui.VrrConfirmed.IsChecked=$true; $ui.VrrReserve.Text='3'; $ui.Advice.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent)); if($ui.AdviceResult.Text -notmatch 'VRR-Vorschlag · 139 FPS' -or $ui.AdviceResult.Text -notmatch 'NVIDIA Reflex'){throw 'VRR oder Reflex-Hinweis fehlt'}; $a=Get-TGFGameFpsAdvice -RefreshHz 144 -SustainedFps 120; if($a.SuggestedCap -ne 120 -or $ui.Games.Items.Count -ne 1){throw 'Gaming-Center-Selbsttest fehlgeschlagen'}; return @{Success=$true;Games=$ui.Games.Items.Count} } finally { $w.Close() }}
    [void]$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
