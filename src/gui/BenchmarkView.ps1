#Requires -Version 5.1
if(-not (Get-Command Test-TGFCompleteBenchmark -ErrorAction SilentlyContinue)){
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\BenchmarkEngine.ps1')
}
function Get-TGFBenchmarkHubTarget {
    param([Parameter(Mandatory)]$Result)
    if(Test-TGFCompleteBenchmark $Result){'system'}else{'cpu'}
}
function ConvertTo-TGFPublicBenchmark {
    param([Parameter(Mandatory)]$Result)
    # Share only evaluation data, never the machine key, storage serial, account, paths or private tweak list.
    $metrics = [ordered]@{}
    foreach ($key in 'CPU','GPU','Disk','RAM','Latency') {
        $stats = $Result.Statistics.$key
        $score=Get-TGFValidatedBenchmarkComponentScore $Result $key
        $invalidGpu=$key -eq 'GPU' -and $null -eq $score
        $metrics[$key] = [ordered]@{
            Score=$score; Runs=if($invalidGpu){0}else{$stats.ValidRuns}; Min=if($invalidGpu){$null}else{$stats.Min}; Max=if($invalidGpu){$null}else{$stats.Max}
            SpreadPercent=if($invalidGpu){$null}else{$stats.SpreadPercent}; Samples=if($invalidGpu){@()}else{@($stats.Samples)}; RawSamples=if($invalidGpu){@()}else{@($stats.RawSamples)}
        }
    }
    $complete=Test-TGFCompleteBenchmark $Result
    [pscustomobject]@{
        Schema=$Result.SchemaVersion; Type=$Result.Type; Method=$Result.ComparisonConfig.Method
        Runs=$Result.RunCount; Warmup=$Result.Warmup; Workers=$Result.ComparisonConfig.CpuWorkers
        Complete=$complete; Total=if ($complete) { $Result.TotalScore } else { $null }
        Components=$metrics
        SleepMs=@{ P50=$Result.Details.Latency.SleepP50Ms; P95=$Result.Details.Latency.SleepP95Ms; P99=$Result.Details.Latency.SleepP99Ms }
        ComputeMs=if($null -ne $metrics.GPU.Score){$Result.Details.GPU.GpuMilliseconds}else{$null}; CopyMiBs=$Result.Details.RAM.CopySpeed
        BufferedReadMiBs=$Result.Details.Disk.SequentialRead; BufferedWriteMiBs=$Result.Details.Disk.SequentialWrite
    }
}

function Show-TGFBenchmarkView {
    param($Owner, [switch]$SelfTest, $TestResult)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $engine = Join-Path (Split-Path -Parent $PSScriptRoot) 'core\BenchmarkEngine.ps1'
    $file = Join-Path $PSScriptRoot 'BenchmarkView.xaml'
    $reader = [Xml.XmlNodeReader]::new([xml](Get-Content -LiteralPath $file -Encoding UTF8 -Raw))
    try { $benchWindow = [Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Close() }
    if ($Owner) { $benchWindow.Owner = $Owner }
    $benchWindow.MaxHeight = [Windows.SystemParameters]::WorkArea.Height
    $ui = @{}
    foreach ($name in 'Export','Settings','Runs','Workers','Warmup','SkipGPU','CaptureProfile','Method','Before','After','Compare','Cancel','History','Heading','RawHeading','Summary','Scores','Legend','Context','Notes','Progress','Status') {
        $ui[$name] = $benchWindow.FindName($name)
        if (-not $ui[$name]) { throw "Missing $name" }
    }
    $session = @{ Worker=$null; Handle=$null; Sync=$null; Result=$null; Reference=$null; Updating=$false }
    $hub=[Windows.Controls.Button]::new()
    $hub.Content='Toplisten';$hub.Margin='0,0,10,0';$hub.IsEnabled=$false
    $hub.ToolTip='Vergleichen und die letzte lokale Messung teilen. Keine automatische Übertragung. Die ausgewählte ältere Messung wird nicht übernommen.'
    $launcher=Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'TGF5.exe'
    [Windows.Controls.DockPanel]::SetDock($hub,[Windows.Controls.Dock]::Right)
    $bar=$ui.Export.Parent
    if($bar -isnot [Windows.Controls.DockPanel]){throw 'Benchmark-Kopfzeile fehlt.'}
    $bar.Children.Insert(0,$hub)
    $hub.Add_Click({
        try {
            if(!$session.Result){return}
            $target=Get-TGFBenchmarkHubTarget $session.Result
            Start-Process -FilePath $launcher -ArgumentList @('-Hub',$target) -ErrorAction Stop
        }catch{$ui.Status.Text="Toplisten konnten nicht geöffnet werden. $($_.Exception.Message)"}
    }.GetNewClosure())
    $labels = [ordered]@{CPU='Prozessor';GPU='GPU-Compute';Disk='Datenträger';RAM='RAM-Kopie';Latency='Aufwachzeit'}
    $limit = [Math]::Min(64,[Environment]::ProcessorCount)
    $ui.Workers.ItemsSource = @(1..$limit)
    $ui.Workers.SelectedIndex = [Math]::Min(8,$limit) - 1
    $historyDir = Join-Path $env:LOCALAPPDATA 'TGF5\benchmarks'

    function Present-TGFTestResult {
        param($Measurement,$Comparison)
        if ($Measurement.SchemaVersion -ne 5) { throw 'Andere Messversion. Bitte mit TGF 5.0.2 neu messen.' }
        $session.Result = $Measurement
        $hub.IsEnabled=$true
        if ($Measurement.RunCount -in 1,3,5) { $ui.Runs.SelectedIndex = @(1,3,5).IndexOf([int]$Measurement.RunCount) }
        if ($Measurement.ComparisonConfig.CpuWorkers -ge 1 -and $Measurement.ComparisonConfig.CpuWorkers -le $limit) {
            $ui.Workers.SelectedIndex = [int]$Measurement.ComparisonConfig.CpuWorkers - 1
        }
        $ui.Warmup.IsChecked = ($ui.Warmup.IsEnabled -and [bool]$Measurement.Warmup)
        $ui.SkipGPU.IsChecked = [bool]$Measurement.ComparisonConfig.SkipGPU
        $ui.CaptureProfile.IsChecked = $null -ne $Measurement.MeasuredProfile
        $session.Reference = $Comparison.Before
        $ui.Export.IsEnabled = $true
        $warnings = @()
        if ($Measurement.VariableComponents.Count -and -not $Comparison) {
            $warnings += "Spannweite über 10 % bei $($Measurement.VariableComponents -join ', '). Vor einer Bewertung erneut messen."
        }
        $label = switch ($Measurement.Type) { 'Before' {'Vorher'} 'After' {'Nachher'} default {'Messung'} }
        $complete=Test-TGFCompleteBenchmark $Measurement
        $ui.Heading.Text = if (!$complete) { "$label · Unvollständige oder ungültige Messung" } else { '{0} · {1:N2} / 5.000 Punkte' -f $label,$Measurement.TotalScore }
        $components=Test-TGFLocalComponentRun $Measurement
        $english=('TgfLanguage' -as [type]) -and [TgfLanguage]::English
        if($components){
            $ui.Heading.Text=if($english){'Four components · No GPU or total score'}else{'Vier Bereiche · Keine GPU- oder Gesamtwertung'}
        }
        $ui.Summary.Text = "$($Measurement.Timestamp)    ·    $($Measurement.RunCount) gewertet    ·    $($Measurement.ComparisonConfig.CpuWorkers) CPU-Threads"
        if ($Measurement.Warmup) { $ui.Summary.Text += '    ·    mit Aufwärmlauf' }
        $items = @(foreach ($key in $labels.Keys) {
            $score = Get-TGFValidatedBenchmarkComponentScore $Measurement $key
            $detail = $Measurement.Details.$key
            $stats = $Measurement.Statistics.$key
            $spread = if ($stats.ValidRuns -gt 1 -and $null -ne $stats.SpreadPercent) { '{0:N1} %' -f $stats.SpreadPercent } else { '–' }
            $raw = switch ($key) {
                'CPU' { '1T {0:N0} · Multi {1:N0}' -f $detail.SingleThread,$detail.MultiThread }
                'GPU' { '{0:N4} ms pro GPU-Test' -f $detail.GpuMilliseconds }
                'Disk' { 'Lesen {0:N0} MiB/s' -f $detail.SequentialRead }
                'RAM' { '{0:N0} MiB/s' -f $detail.CopySpeed }
                'Latency' { 'p95 {0:N3} ms' -f $detail.SleepP95Ms }
            }
            $tip = "$($stats.ValidRuns) Läufe · $($stats.Samples -join ' | ')"
            if ($key -eq 'GPU') { $tip += ' · Direct3D 11 Compute, keine Spiele-FPS' }
            if ($key -eq 'Disk') { $tip += " · Schreiben $($detail.SequentialWrite) MiB/s, gepuffert" }
            $reference = 0
            if ($null -eq $score) {
                $raw = 'Nicht verfügbar'
                $tip = [string]$detail.Error
                if(!$components -or $key -ne 'GPU'){$warnings += "$($labels[$key]) fehlt. $tip"}
            } elseif ($Comparison) {
                $reference = [double]$Comparison.Before.Scores.$key
                $raw = '{0:+0.00;-0.00;0.00} Punkte' -f $Comparison.Improvements.$key
                if ($Comparison.RangeInterpretation.$key -eq 'Sample ranges overlap') { $raw += ' · Überlappung' }
                $tip = "Vorher $reference · Nachher $score · $tip"
            }
            [pscustomobject]@{
                Title=$labels[$key]; Score=[double]$score; Display=if ($null -ne $score) { '{0:N1}' -f $score } else {'–'}
                Spread=$spread; Raw=$raw; Tip=$tip; Reference=$reference
                CompareVisible=if ($Comparison) { 'Visible' } else { 'Collapsed' }
            }
        })
        $ui.RawHeading.Text = if ($Comparison) { 'DIFFERENZ' } else { 'MESSWERT' }
        $ui.Scores.ItemsSource = $items
        $lat = $Measurement.Details.Latency
        $ui.Context.Text = "$($Measurement.SystemInfo.CPU) · $($Measurement.SystemInfo.GPU) · Windows $($Measurement.SystemContext.OSBuild) · Treiber $($Measurement.SystemContext.GpuDriver)"
        if ($null -ne $lat.SleepP50Ms) { $ui.Context.Text += [Environment]::NewLine + ('Sleep(1 ms)   p50 {0:N3}   /   p95 {1:N3}   /   p99 {2:N3} ms. Keine DPC-Messung.' -f $lat.SleepP50Ms,$lat.SleepP95Ms,$lat.SleepP99Ms) }
        if ($Measurement.SystemContext.PowerPlan -match '\((.+)\)') { $ui.Context.Text += [Environment]::NewLine + "Energieplan · $($Matches[1])" }
        if ($null -ne $Measurement.SystemContext.CpuLoadPercent) { $ui.Context.Text += "    ·    CPU-Last vor Start $($Measurement.SystemContext.CpuLoadPercent) %" }
        if ($Comparison) {
            if($Comparison.Partial){
                $ui.Heading.Text=if($english){'Before and after · Component scores only'}else{'Vorher und nachher · Nur Einzelwerte'}
            }else{$ui.Heading.Text = 'Nachher gegenüber vorher   {0:+0.00;-0.00;0.00} %' -f $Comparison.PercentChange.Total}
            $ui.Legend.Text = "Violett = nachher · Grün = vorher · Bereiche mit überlappenden Messreihen erlauben keine eindeutige Aussage."
            foreach ($warning in $Comparison.Warnings) {
                $warnings += switch -Regex ($warning) {
                    '^PowerPlan changed' { 'Energieplan hat sich geändert.' }
                    '^GpuDriver changed' { 'GPU-Treiber hat sich geändert.' }
                    'unavailable' { 'Systemkontext teilweise unbekannt.' }
                    default { $warning }
                }
            }
            if ($Measurement.RunCount -eq 1) { $warnings += 'Einzellauf ohne Streuungsangabe. Für einen Vergleich drei oder fünf Läufe wählen.' }
        } else {
            $ui.Legend.Text = 'Spannweite = (Maximum − Minimum) / Median der Punkte. Der Messwert stammt aus dem mittleren Wertungslauf des jeweiligen Bereichs.'
        }
        $ui.Context.ToolTip=$null
        if($Measurement.MeasuredProfile -or $Comparison.Before.MeasuredProfile){
            $change=$Comparison.ProfileChanges
            if($Comparison -and $change.Known){
                $summary=if($english){"Verified registry changes · +$($change.Added.Count) / −$($change.Removed.Count)"}else{"Geprüfte Registry-Änderungen · +$($change.Added.Count) / −$($change.Removed.Count)"}
                $ui.Context.ToolTip=@(foreach($id in $change.Added){"+ $id"};foreach($id in $change.Removed){"− $id"}) -join [Environment]::NewLine
            }elseif(!$Comparison -and $Measurement.MeasuredProfile.Known){
                $summary=if($english){"Verified registry entries · $($Measurement.MeasuredProfile.Ids.Count)"}else{"Geprüfte Registry-Einträge · $($Measurement.MeasuredProfile.Ids.Count)"}
                $ui.Context.ToolTip=@($Measurement.MeasuredProfile.Ids) -join [Environment]::NewLine
            }else{$summary=if($english){'Profile state missing or changed during testing.'}else{'Profilzustand fehlt oder hat sich während der Messung verändert.'}}
            if($Measurement.MeasuredProfile.Known -and $Measurement.MeasuredProfile.Profiles.Count){
                $summary+=$(if($english){'   ·   Matching presets   '}else{'   ·   Passende Profile   '})+($Measurement.MeasuredProfile.Profiles -join ', ')
            }
            $ui.Context.Text+=[Environment]::NewLine+$summary
        }
        $ui.Notes.Text = $warnings -join '  '
    }

    function Update-TGFHistory {
        $session.Updating = $true
        try {
            $entries = @()
            if (Test-Path -LiteralPath $historyDir) {
                $entries = @(foreach ($f in (Get-ChildItem -LiteralPath $historyDir -File -Filter 'benchmark_*.json' | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 50)) {
                    if ($f.Length -gt 2MB) { continue }
                    try {
                        $item = Get-Content -LiteralPath $f.FullName -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
                        if ($item.SchemaVersion -ne 5) { continue }
                        $kind = if ($item.Type -eq 'Before') { 'Vorher' } elseif ($item.Type -eq 'After') { 'Nachher' } else { 'Manuell' }
                        [pscustomobject]@{ Label="$($item.Timestamp) · $kind · $($item.RunCount)×"; Data=$item }
                    } catch { $ui.Status.Text = "Messdatei nicht lesbar: $($f.Name)" }
                })
            }
            $ui.History.Visibility = if ($entries.Count) { 'Visible' } else { 'Collapsed' }
            $ui.History.ItemsSource = $entries
            if ($entries.Count) { $ui.History.SelectedIndex=0; Present-TGFTestResult $entries[0].Data }
        } finally { $session.Updating = $false }
    }

    function Start-TGFSeries {
        param([string]$Kind)
        if ($session.Worker) { return }
        $n = [int]$ui.Runs.SelectedItem.Content
        $workers = [int]$ui.Workers.SelectedItem
        $warm = [bool]$ui.Warmup.IsChecked
        $session.Sync = [hashtable]::Synchronized(@{ Phase='Messung startet…'; Percent=0; CancelRequested=$false })
        $session.Worker = [PowerShell]::Create()
        $null = $session.Worker.AddScript({
            param($engine,$kind,$n,$workers,$warm,$sync,$skipGPU,$profileCheck)
            $ErrorActionPreference='Stop'
            . $engine
            $progress = { param($Phase,$Percent) $sync.Phase=$Phase; $sync.Percent=$Percent }
            $sync.Result=Start-TGFBenchmark -Type $kind -Runs $n -CpuWorkers $workers -Warmup:$warm -ProgressCallback $progress -CancelState $sync -SkipGPU:$skipGPU -CaptureProfile:$profileCheck
        }).AddArgument($engine).AddArgument($Kind).AddArgument($n).AddArgument($workers).AddArgument($warm).AddArgument($session.Sync).AddArgument([bool]$ui.SkipGPU.IsChecked).AddArgument([bool]$ui.CaptureProfile.IsChecked)
        $session.Handle=$session.Worker.BeginInvoke()
        foreach ($key in 'Before','After','Compare','Settings','History','Export') { $ui[$key].IsEnabled=$false };$hub.IsEnabled=$false
        $ui.Cancel.IsEnabled=$true
        $ui.Progress.Value=0
        $tick.Start()
    }
    $tick=[Windows.Threading.DispatcherTimer]::new()
    $tick.Interval=[TimeSpan]::FromMilliseconds(150)
    $tick.Add_Tick({
        $ui.Status.Text = $session.Sync.Phase
        $ui.Progress.Value = $session.Sync.Percent
        if (-not $session.Handle.IsCompleted) { return }
        $tick.Stop()
        try {
            $null=$session.Worker.EndInvoke($session.Handle)
            if (-not $session.Sync.Result) { throw 'Keine Messdaten erhalten.' }
            Update-TGFHistory
            $ui.Progress.Value = 100
            $ui.Status.Text='Messung abgeschlossen und im lokalen Verlauf gespeichert.'
        } catch {
            $ui.Status.Text=if ($session.Sync.CancelRequested) { 'Abgebrochen. Keine neue Messung gespeichert.' } else { "Messfehler: $_" }
        } finally {
            $session.Worker.Dispose(); $session.Worker=$null
            foreach ($key in 'Before','After','Compare','Settings','History') { $ui[$key].IsEnabled=$true }
            $hub.IsEnabled=[bool]$session.Result
            $ui.Cancel.IsEnabled=$false
            $ui.Export.IsEnabled=[bool]$session.Result
        }
    })
    $ui.Cancel.Add_Click({ $session.Sync.CancelRequested=$true; $ui.Cancel.IsEnabled=$false; $session.Sync.Phase='Bricht Messung ab…' })
    $ui.Runs.Add_SelectionChanged({
        $ui.Warmup.IsEnabled = [int]$ui.Runs.SelectedItem.Content -gt 1
        if (-not $ui.Warmup.IsEnabled) { $ui.Warmup.IsChecked=$false }
    })
    $ui.Before.Add_Click({ Start-TGFSeries 'Before' })
    $ui.After.Add_Click({ Start-TGFSeries 'After' })
    $ui.History.Add_SelectionChanged({
        if (-not $session.Updating -and $ui.History.SelectedItem) { Present-TGFTestResult $ui.History.SelectedItem.Data }
    })
    $ui.Compare.ToolTip = 'Vergleicht die jeweils letzte Vorher- und Nachher-Messung mit identischer Konfiguration.'
    $ui.Compare.Add_Click({
        try {
            . $engine
            $comparison=Compare-TGFBenchmarks -LocalComponents
            if (-not $comparison.Success) { throw $comparison.Message }
            Present-TGFTestResult $comparison.After $comparison
            $ui.Status.Text='Vergleich der letzten Vorher- und Nachher-Messung. Gleiche Testbedingungen selbst prüfen.'
        } catch { $ui.Status.Text="Vergleich nicht möglich. $_" }
    })
    $ui.Export.ToolTip = 'JSON mit den Messwerten, ohne Rechnerkennung, Seriennummer, Benutzernamen oder Pfade.'
    $ui.Export.Add_Click({
        try {
            $dialog=[Microsoft.Win32.SaveFileDialog]::new()
            $dialog.Filter='TGF Messwerte (*.json)|*.json'
            $dialog.FileName='TGF-Messwerte-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.json'
            if ($dialog.ShowDialog($benchWindow)) {
                $report = [ordered]@{ Measurement=(ConvertTo-TGFPublicBenchmark $session.Result) }
                if ($session.Reference) { $report.Reference=ConvertTo-TGFPublicBenchmark $session.Reference }
                $report | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop
                $ui.Status.Text='Messwerte exportiert.'
            }
        } catch { $ui.Status.Text="Export fehlgeschlagen. $_" }
    })
    $benchWindow.Add_Closed({
        $tick.Stop()
        if ($session.Worker) {
            $session.Sync.CancelRequested=$true
            try { $null=$session.Worker.EndInvoke($session.Handle) } catch { Write-Verbose $_ }
            $session.Worker.Dispose()
        }
    })
    if ($SelfTest) {
        try {
            $ui.Warmup.IsChecked=$true
            $ui.Runs.SelectedIndex=0
            if ($ui.Warmup.IsEnabled -or $ui.Warmup.IsChecked) { throw 'Invalid warm-up control' }
            $ui.Runs.SelectedIndex=1
            if ($TestResult) {
                Present-TGFTestResult $TestResult
                if ($ui.Scores.Items.Count -ne 5 -or -not $ui.Export.IsEnabled) { throw 'Missing component rows' }
            }
            return @{Success=$true; Workers=$ui.Workers.SelectedItem; Rows=$ui.Scores.Items.Count;Heading=$ui.Heading.Text;HubEnabled=$hub.IsEnabled;GpuDisplay=if($ui.Scores.Items.Count -eq 5){$ui.Scores.Items[1].Display}else{$null}}
        } finally { $benchWindow.Close() }
    }
    Update-TGFHistory
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($benchWindow)}else{$benchWindow.ShowDialog()})
}
