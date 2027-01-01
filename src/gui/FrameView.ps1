#Requires -Version 5.1
function Show-TGFFrameView {
    param($Owner, [switch]$SelfTest)
    if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'FrameView benötigt einen STA-Thread.' }
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $engine = Join-Path (Split-Path -Parent $PSScriptRoot) 'core\FrameTimes.ps1'
    . $engine
    $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Framezeiten vergleichen" Width="1080" Height="760" MinWidth="740" MinHeight="500" Background="#131218" Foreground="#F4F6FF" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F4F6FF"/></Style></Window.Resources>
<ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><Grid Margin="24,18"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    MESSEN" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Framezeiten vergleichen" FontSize="25" FontWeight="Bold"/><TextBlock Text="Zwei vorhandene CSV-Aufnahmen lokal vergleichen. Es wird kein Spiel gestartet." Foreground="#CDCBD8" Margin="0,3,0,12"/></StackPanel>
<StackPanel Grid.Row="1"><WrapPanel><Button x:Name="LoadA" Content="Aufnahme A öffnen"/><Button x:Name="LoadB" Content="Aufnahme B öffnen"/><TextBlock Text="Messwert" VerticalAlignment="Center" Margin="12,0,8,0"/><ComboBox x:Name="Metric" SelectedIndex="0"><ComboBoxItem Content="Auto"/><ComboBoxItem Content="Present"/><ComboBoxItem Content="CPU"/><ComboBoxItem Content="Display"/><ComboBoxItem Content="Game"/></ComboBox><TextBlock Text="Ziel-FPS" VerticalAlignment="Center" Margin="5,0,8,0"/><ComboBox x:Name="Budget" IsEditable="True" Text="60" Width="105"><ComboBoxItem Content="60"/><ComboBoxItem Content="90"/><ComboBoxItem Content="120"/><ComboBoxItem Content="144"/><ComboBoxItem Content="165"/><ComboBoxItem Content="240"/></ComboBox><Button x:Name="ApplyBudget" Content="Ziel anwenden"/></WrapPanel><Grid Margin="0,10,0,10"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><StackPanel Margin="0,0,8,0"><TextBlock Text="AUFNAHME A · Prozess und Swapchain" Foreground="#CDCBD8" FontSize="11"/><ComboBox x:Name="SelectA" Margin="0,5,0,0"/></StackPanel><StackPanel Grid.Column="1"><TextBlock Text="AUFNAHME B · Prozess und Swapchain" Foreground="#CDCBD8" FontSize="11"/><ComboBox x:Name="SelectB" Margin="0,5,0,0"/></StackPanel></Grid></StackPanel>
<Grid Grid.Row="2" Margin="0,0,0,12"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Border Background="#262530" CornerRadius="12" Padding="14" Margin="0,0,6,0"><StackPanel><TextBlock Text="A · AUSGANGSWERT" Foreground="#B9A4FF" FontWeight="Bold"/><TextBlock x:Name="StatsA" Text="Noch keine Aufnahme geladen" TextWrapping="Wrap" Margin="0,6,0,0"/></StackPanel></Border><Border Grid.Column="1" Background="#262530" CornerRadius="12" Padding="14" Margin="6,0,0,0"><StackPanel><TextBlock Text="B · VERGLEICH" Foreground="#52E2A3" FontWeight="Bold"/><TextBlock x:Name="StatsB" Text="Noch keine Aufnahme geladen" TextWrapping="Wrap" Margin="0,6,0,0"/></StackPanel></Border></Grid>
<Border Grid.Row="3" MinHeight="165" Background="#201F29" CornerRadius="12" Padding="14"><Grid><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><TextBlock Text="FRAMEZEIT-VERLAUF · Maximum je Zeitabschnitt (ms)" Foreground="#CDCBD8" FontSize="11" FontWeight="SemiBold"/><Canvas x:Name="Graph" Grid.Row="1" ClipToBounds="True" Margin="0,12"/><TextBlock Grid.Row="2" Text="A violett · B grün · Zeitachse je Aufnahme über deren eigene Dauer" Foreground="#CDCBD8" FontSize="11"/></Grid></Border>
<StackPanel Grid.Row="4" Margin="0,12,0,0"><TextBlock x:Name="Compare" TextWrapping="Wrap" Foreground="#CDCBD8"/><TextBlock x:Name="Status" Text="CSV-Datei auswählen. Es werden keine Daten hochgeladen." TextWrapping="Wrap" Foreground="#B9A4FF" Margin="0,5,0,0"/></StackPanel></Grid></ScrollViewer></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml)); try { $w=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }
    if ($Owner) { $w.Owner=$Owner }
    $w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $ui=@{}; foreach($name in 'LoadA','LoadB','Metric','Budget','ApplyBudget','SelectA','SelectB','StatsA','StatsB','Graph','Status','Compare') { $ui[$name]=$w.FindName($name) }
    $state=@{ Paths=@{A=$null;B=$null}; Results=@{A=$null;B=$null}; Worker=$null; Async=$null; Slot=$null; Busy=$false; Updating=$false; Pending=$null; Budget=60.0 }
    $render={
        $canvas=$ui.Graph; $canvas.Children.Clear()
        $width=if($canvas.ActualWidth -gt 50){$canvas.ActualWidth}else{800}; $height=if($canvas.ActualHeight -gt 30){$canvas.ActualHeight}else{200}
        $max=1.0; foreach($slot in 'A','B') { $r=$state.Results[$slot]; if($r -and $r.Success) { foreach($v in $r.TimelineMs) { if($v -gt $max){$max=$v} } } }
        foreach ($fraction in 0.25,0.5,0.75) {
            $gridLine = [Windows.Shapes.Line]::new()
            $gridLine.X1=0; $gridLine.X2=$width
            $gridLine.Y1=$fraction*$height; $gridLine.Y2=$gridLine.Y1
            $gridLine.Stroke=[Windows.Media.BrushConverter]::new().ConvertFromString('#30303D')
            [void]$canvas.Children.Add($gridLine)
        }
        $label=New-Object Windows.Controls.TextBlock; $label.Text=('{0:N1} ms' -f $max); $label.Foreground=[Windows.Media.Brushes]::LightGray; $label.FontSize=10; [void]$canvas.Children.Add($label)
        foreach($slot in 'A','B') { $r=$state.Results[$slot]; if(-not $r -or -not $r.Success){continue}; $line=New-Object Windows.Shapes.Polyline; $line.Stroke=if($slot -eq 'A'){[Windows.Media.Brushes]::MediumPurple}else{[Windows.Media.Brushes]::MediumAquamarine}; $line.StrokeThickness=2; $items=@($r.TimelineMs); for($i=0;$i -lt $items.Count;$i++){ $x=if($items.Count -gt 1){$i*$width/($items.Count-1)}else{$width/2}; $y=$height-($items[$i]/$max*$height); $line.Points.Add([Windows.Point]::new($x,$y)) }; [void]$canvas.Children.Add($line) }
        $a=$state.Results.A; $b=$state.Results.B
        if($a -and $a.Success -and $b -and $b.Success) { $appA=([string]$a.Process -replace ' \[(PID|Swapchain) .*$', ''); $appB=([string]$b.Process -replace ' \[(PID|Swapchain) .*$', ''); if($appA -ne '(single capture)' -and $appA -eq $appB -and $a.Metric -eq $b.Metric -and $a.Column -eq $b.Column -and $a.BudgetFps -eq $b.BudgetFps) {
            $ui.Compare.Text=('B − A · Ø {0:+0.0;-0.0;0.0} FPS · 1 % {1:+0.0;-0.0;0.0} FPS · 0,1 % {2:+0.0;-0.0;0.0} FPS · p99 {3:+0.00;-0.00;0.00} ms · über Budget {4:+0.0;-0.0;0.0} Prozentpunkte.' -f ($b.AverageFps-$a.AverageFps),($b.OnePercentLowFps-$a.OnePercentLowFps),($b.PointOnePercentLowFps-$a.PointOnePercentLowFps),($b.P99Ms-$a.P99Ms),($b.BudgetExceededPercent-$a.BudgetExceededPercent))
            $ui.Compare.Text += "`nGleiche Szene, Auflösung, Grafikoptionen und Aufnahmemethode selbst prüfen."
            if($a.Metric -eq 'Game'){
                if(-not $a.GameContext -or -not $b.GameContext){$ui.Compare.Text += ' WARNUNG: summary.json fehlt oder ist nicht lesbar. Einstellungen unbekannt.'}
                else {
                    $different=@(foreach($key in @($a.GameContext.Keys)+@($b.GameContext.Keys)|Sort-Object -Unique){if([string]$a.GameContext[$key] -cne [string]$b.GameContext[$key]){$key}})
                    if($different.Count){$ui.Compare.Text += " WARNUNG: Einstellungen oder Systemdaten unterscheiden sich: $($different -join ', ')."}
                }
            }
            if($a.DurationSec -lt 30 -or $b.DurationSec -lt 30 -or $a.FrameCount -lt 1000 -or $b.FrameCount -lt 1000){$ui.Compare.Text += ' Kurze Aufnahme: 0,1 % und Perzentile sind empfindlich.'}
            if($a.PointOnePercentLowFrames -lt 10 -or $b.PointOnePercentLowFrames -lt 10){$ui.Compare.Text += ' 0,1-%-Low umfasst weniger als 10 Frames.'}
            if([math]::Abs($a.DurationSec-$b.DurationSec) -gt [math]::Max($a.DurationSec,$b.DurationSec)*0.1){$ui.Compare.Text += ' Aufnahmedauer weicht um mehr als 10 % ab.'}
            if($a.Quality.UnavailableRows -or $b.Quality.UnavailableRows){$ui.Compare.Text += ' Fehlende Intervalle wurden ausgeschlossen.'}
        } else { $ui.Compare.Text='Kein direkter Vergleich: Anwendung, Messwert und Ziel-FPS müssen übereinstimmen.' } } else { $ui.Compare.Text='Für einen Vergleich zwei Aufnahmen derselben Anwendung und desselben Messwerts auswählen.' }
    }.GetNewClosure()
    $showResult={ param($slot,$result)
        $state.Results[$slot]=if($result.Success){$result}else{$null}; $text=$ui["Stats$slot"]
        if ($result.Success) {
            $tailInfo = if ($result.FrameCount -lt 1000) { ' · kurze Aufnahme' } else { '' }
            $unit = if ($result.PointOnePercentLowFrames -eq 1) { 'Frame' } else { 'Frames' }
            $rhythm = if ($result.RecurringSpikeIntervalMs) { ' · ca. alle {0:N0} ms' -f $result.RecurringSpikeIntervalMs } else { '' }
            $text.Text = @(
                ('{0} · {1} ({2})' -f $result.Process,$result.Metric,$result.Column)
                $(if($result.Metric -eq 'Game'){'Spiel-Framezeit ohne die separaten Frame-Generation-Spalten';if($result.GameContext){'Auflösung {0} × {1} · Preset {2}' -f $result.GameContext.renderWidth,$result.GameContext.renderHeight,$result.GameContext.presetName}else{'Grafikeinstellungen nicht verfügbar'}})
                ('{0:N1} FPS  ·  1 % Low {1:N1} FPS' -f $result.AverageFps,$result.OnePercentLowFps)
                ('0,1 % Low {0:N1} FPS aus {1} {2}{3}' -f $result.PointOnePercentLowFps,$result.PointOnePercentLowFrames,$unit,$tailInfo)
                ('p95 {0:N2}  ·  p99 {1:N2}  ·  p99,9 {2:N2} ms' -f $result.P95Ms,$result.P99Ms,$result.P999Ms)
                ('Ziel {0:0.##} FPS / {1:N2} ms · {2} Frames ({3:N1} %) darüber' -f $result.BudgetFps,$result.BudgetMs,$result.BudgetExceededFrames,$result.BudgetExceededPercent)
                ('Serienmaxima · {0} Frames · {1:N1} ms Dauer' -f $result.LongestBudgetRunFrames,$result.LongestBudgetRunMs)
                ('Über 33,3 ms  {0}  ·  über 50 ms  {1}' -f $result.StallsOver33_3Ms,$result.StallsOver50Ms)
                ('{0} Spitzen über {1:N1} ms{2}' -f $result.SpikeCount,$result.SpikeThresholdMs,$rhythm)
                ('{0:N1} s  ·  {1} Frames  ·  {2} nicht verfügbar' -f $result.DurationSec,$result.FrameCount,$result.Quality.UnavailableRows)
            ) -join [Environment]::NewLine
            $ui.Status.Text='Auswertung abgeschlossen.'
        } else {
            $text.Text=$result.Error
            $ui.Status.Text=$result.Error
        }
        & $render
    }.GetNewClosure()
    $refresh={ param($slot)
        if($state.Busy -or -not $state.Paths[$slot]){return}; $state.Busy=$true; $state.Slot=$slot; foreach($n in 'LoadA','LoadB','Metric','Budget','ApplyBudget','SelectA','SelectB'){$ui[$n].IsEnabled=$false}; $ui.Status.Text='CSV wird im Hintergrund ausgewertet …'
        $selection=[string]$ui["Select$slot"].SelectedItem; $metric=[string]$ui.Metric.SelectedItem.Content; $worker=[powershell]::Create(); [void]$worker.AddScript('param($engine,$path,$metric,$selection,$budget) . $engine; Import-TGFFrameTimes -Path $path -Metric $metric -Process $selection -BudgetFps $budget').AddArgument($engine).AddArgument($state.Paths[$slot]).AddArgument($metric).AddArgument($selection).AddArgument($state.Budget); $state.Worker=$worker; $state.Async=$worker.BeginInvoke()
    }.GetNewClosure()
    $timer=New-Object Windows.Threading.DispatcherTimer; $timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $timer.Add_Tick({ if(-not $state.Busy -or -not $state.Async.IsCompleted){return}; try { $result=@($state.Worker.EndInvoke($state.Async))[-1]; if(-not $result){throw 'Keine Antwort vom Import.'}; $slot=$state.Slot; $box=$ui["Select$slot"]; $previous=[string]$box.SelectedItem; $state.Updating=$true; $box.Items.Clear(); foreach($choice in $result.Choices){[void]$box.Items.Add($choice)}; if($previous -and $result.Choices -contains $previous){$box.SelectedItem=$previous}elseif($result.Choices.Count -eq 1){$box.SelectedIndex=0}; $state.Updating=$false; & $showResult $slot $result } catch { $state.Updating=$false; $state.Results[$state.Slot]=$null; $ui["Stats$($state.Slot)"].Text='Import fehlgeschlagen.'; & $render; $ui.Status.Text="Import fehlgeschlagen: $($_.Exception.Message)"  } finally { $state.Worker.Dispose(); $state.Worker=$null; $state.Async=$null; $state.Busy=$false; foreach($n in 'LoadA','LoadB','Metric','Budget','ApplyBudget','SelectA','SelectB'){$ui[$n].IsEnabled=$true}; if($state.Pending){$next=$state.Pending; $state.Pending=$null; & $refresh $next} } }.GetNewClosure()); $timer.Start()
    foreach($slot in 'A','B') { $button=$ui["Load$slot"]; $box=$ui["Select$slot"]; $button.Add_Click(({ $dialog=New-Object Microsoft.Win32.OpenFileDialog; $dialog.Filter='CSV-Dateien (*.csv)|*.csv|Alle Dateien (*.*)|*.*'; if($dialog.ShowDialog($w)){ $state.Paths[$slot]=$dialog.FileName; $state.Updating=$true; $ui["Select$slot"].Items.Clear(); $state.Updating=$false; $state.Results[$slot]=$null; $ui["Stats$slot"].Text='Wird geladen …'; & $render; & $refresh $slot } }.GetNewClosure())); $box.Add_SelectionChanged(({ if(-not $state.Updating -and $ui["Select$slot"].SelectedItem){ & $refresh $slot } }.GetNewClosure())) }
    $ui.Metric.Add_SelectionChanged({ if(-not $state.Updating){ $state.Results.A=$null; $state.Results.B=$null; & $render; if($state.Paths.A -and $state.Paths.B){$state.Pending='B'; & $refresh 'A'} elseif($state.Paths.A){& $refresh 'A'} elseif($state.Paths.B){& $refresh 'B'} } }.GetNewClosure())
    $ui.ApplyBudget.Add_Click({
        $value=0.0
        if(-not [double]::TryParse($ui.Budget.Text,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::CurrentCulture,[ref]$value) -or [double]::IsNaN($value) -or [double]::IsInfinity($value) -or $value -lt 1 -or $value -gt 1000){$ui.Status.Text='Bitte ein Ziel zwischen 1 und 1000 FPS eingeben.';return}
        $state.Budget=$value;$state.Results.A=$null;$state.Results.B=$null;& $render
        if($state.Paths.A -and $state.Paths.B){$state.Pending='B'; & $refresh 'A'} elseif($state.Paths.A){& $refresh 'A'} elseif($state.Paths.B){& $refresh 'B'} else {$ui.Status.Text="Ziel: $value FPS"}
    }.GetNewClosure())
    $ui.Graph.Add_SizeChanged({ & $render }.GetNewClosure())
    $w.Add_Closed({ $timer.Stop(); if($state.Worker){$state.Worker.Stop(); $state.Worker.Dispose(); $state.Worker=$null} }.GetNewClosure())
    if($SelfTest) { try { $sample="Application,ProcessID,MsBetweenPresents`ntest.exe,1,10`ntest.exe,1,20`ntest.exe,1,40"; $r=Import-TGFFrameTimes -CsvText $sample; if(-not $r.Success){throw $r.Error}; & $showResult 'A' $r; $sampleB=$sample.Replace('test.exe,1,','test.exe,2,'); $rB=Import-TGFFrameTimes -CsvText $sampleB; & $showResult 'B' $rB; if($ui.StatsA.Text -notmatch '0,1 % Low' -or $ui.StatsB.Text -notmatch 'p99,9' -or $ui.StatsB.Text -notmatch 'Ziel 60 FPS' -or @($ui.Graph.Children | Where-Object { $_ -is [Windows.Shapes.Polyline] }).Count -ne 2 -or $ui.Compare.Text -notmatch 'B − A' -or $ui.Compare.Text -notmatch 'Kurze Aufnahme') {throw 'FrameView self-test failed'}; return @{ Success=$true; FrameCount=$r.FrameCount; GraphItems=$ui.Graph.Children.Count; Compare=$true } } finally { $timer.Stop(); $w.Close() } }
    [void]$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
