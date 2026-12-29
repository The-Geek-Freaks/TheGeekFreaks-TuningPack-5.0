#Requires -Version 5.1
# Offline frame-time CSV analysis. No capture, executable launch, or network access.
# PresentMon definitions: https://github.com/GameTechDev/PresentMon/blob/main/README-ConsoleApplication.md
function Import-TGFFrameTimes {
    [CmdletBinding(DefaultParameterSetName='Path')]
    param(
        [Parameter(Mandatory, ParameterSetName='Path')][string]$Path,
        [Parameter(Mandatory, ParameterSetName='Text')][string]$CsvText,
        [string]$Process,
        [ValidateSet('Auto','Present','Display','CPU','Game')][string]$Metric = 'Auto',
        [ValidateRange(1,1000)][double]$BudgetFps = 60
    )
    try {
        if ($PSCmdlet.ParameterSetName -eq 'Path') {
            $file = Get-Item -LiteralPath $Path -ErrorAction Stop
            if ($file.PSIsContainer -or $file.Length -gt 32MB) { throw 'Die CSV-Datei darf höchstens 32 MiB groß sein.' }
            $CsvText = [IO.File]::ReadAllText($file.FullName, [Text.UTF8Encoding]::new($false,$true))
        }
        if ($CsvText.Length -gt 32MB) { throw 'Die CSV-Datei ist größer als 32 MiB.' }
        if(!(Get-Command Initialize-TGFNative -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
        Initialize-TGFNative
        $headers=[TGF.FrameReader]::Header($CsvText)
        $gameSignature=@('Frame index','Frame time (ms)','DLSS Frame Generation (ms)','FSR3 Frame Generation (ms)','XeSS Frame Generation (ms)','CPU memory (MB)','GPU memory (MB)')
        $isGame=($headers.Count -eq $gameSignature.Count)
        for($i=0;$isGame -and $i -lt $headers.Count;$i++){if($headers[$i] -cne $gameSignature[$i]){$isGame=$false}}
        if($Metric -eq 'Game' -and -not $isGame){throw 'Keine Cyberpunk-2077-Benchmarkaufnahme erkannt.'}
        if($isGame -and $Metric -notin @('Auto','Game')){throw 'Diese Aufnahme enthält nur die Spiel-Framezeit als auswertbare Reihe.'}
        if($isGame){$Metric='Game'}
        if ($Metric -eq 'Auto') {
            if ($headers -contains 'MsBetweenPresents') { $Metric = 'Present' }
            elseif ($headers -contains 'MsBetweenAppStart' -or $headers -contains 'FrameTime') { $Metric = 'CPU' }
            elseif ($headers -contains 'MsBetweenDisplayChange' -or $headers -contains 'DisplayedTime') { $Metric = 'Display' }
            else { throw 'Keine unterstützte Framezeit-Spalte gefunden.' }
        }
        $candidates = switch ($Metric) {
            'Present' { @('MsBetweenPresents') }
            'Display' { @('MsBetweenDisplayChange', 'DisplayedTime') }
            'CPU' { @('MsBetweenAppStart', 'FrameTime') }
            'Game' { @('Frame time (ms)') }
        }
        $column = $null
        foreach ($candidate in $candidates) { if ($headers -contains $candidate) { $column = $candidate; break } }
        if (-not $column) { throw "Keine passende Spalte für $Metric gefunden." }
        $budget=1000.0/$BudgetFps
        $capture=[TGF.FrameReader]::Parse($CsvText,$headers,$column,$Metric,$Process,$budget)
        $choices=$capture.Choices
        if ($choices.Count -gt 1 -and -not $Process) { return @{ Success=$false; Error='Mehrere Prozesse oder Swapchains gefunden. Bitte eine Messreihe auswählen.'; Choices=$choices } }
        if (!$capture.Selected) { return @{ Success=$false; Error='Die ausgewählte Messreihe wurde nicht gefunden.'; Choices=$choices } }
        $Process=$capture.Process
        $selected=$capture.Selected;$unavailable=$capture.Unavailable;$invalid=$capture.Invalid
        $above=$capture.Above;$longestFrames=$capture.LongestFrames;$longestMs=$capture.LongestMs
        $values=$capture.Values
        if ($invalid -gt 0 -or $values.Count -eq 0) { return @{ Success=$false; Error='Die Messung enthält ungültige oder keine verwendbaren Framezeiten.'; Choices=$choices; Quality=@{SelectedRows=$selected; InvalidRows=$invalid; UnavailableRows=$unavailable; UsableRows=$values.Count} } }
        $statistics=[TGF.NativeEngine]::AnalyzeFrames($values)
        $count=$values.Count
        $sum=$statistics[0];$median=$statistics[1]
        $lowCount=[int]$statistics[5];$lowSum=$statistics[6]
        $tail=[int]$statistics[7];$tailSum=$statistics[8]
        $over33=[int]$statistics[9];$over50=[int]$statistics[10]
        $threshold=[math]::Max(33.3, 2*$median)
        $spikes=[int]$statistics[11]
        $interval=if(!$unavailable -and $statistics[12] -gt 0){$statistics[12]}else{$null}
        $bins=[int]$statistics[13]
        $timeline=[double[]]::new($bins)
        [array]::Copy($statistics,14,$timeline,0,$bins)
        $gameContext=$null
        if($isGame -and $PSCmdlet.ParameterSetName -eq 'Path') {
            $summaryPath=Join-Path $file.DirectoryName 'summary.json'
            if(Test-Path -LiteralPath $summaryPath -PathType Leaf){
                try {
                    $summaryFile=Get-Item -LiteralPath $summaryPath -ErrorAction Stop
                    if($summaryFile.Length -gt 1MB){throw 'Zusammenfassung zu groß.'}
                    $summary=Get-Content -LiteralPath $summaryPath -Raw -Encoding UTF8 -ErrorAction Stop |ConvertFrom-Json -ErrorAction Stop
                    if($summary.RootType -ne 'worldBenchmarkSummary' -or -not $summary.Data){throw 'Unbekannte Zusammenfassung.'}
                    $gameContext=@{}
                    foreach($prop in $summary.Data.PSObject.Properties){
                        if($prop.Name -notin @('averageFps','minFps','maxFps','time','frameNumber','systemMemory','gpuMemory','macProductName')){$gameContext[$prop.Name]=$prop.Value}
                    }
                } catch { $gameContext=$null }
            }
        }
        return @{
            Success=$true; TimelineMs=$timeline; DurationSec=$sum / 1000
            TimelineDefinition='Maximum frame time in equal-duration bins; unavailable intervals excluded'
            Choices=$choices; Process=$Process; Metric=$Metric; Column=$column; FrameCount=$count
            SourceColumns=$headers; GameContext=$gameContext
            AverageFps=1000*$count/$sum; MedianMs=$median
            P95Ms=$statistics[2];P99Ms=$statistics[3];P999Ms=$statistics[4]
            StatisticsEngine='Rust 5.0'
            PercentileDefinition='Nearest rank'
            OnePercentLowFps=1000*$lowCount/$lowSum
            OnePercentLowDefinition='1000 / mean of slowest ceil(1% of frames), minimum one frame'
            PointOnePercentLowFps=1000*$tail/$tailSum
            PointOnePercentLowFrames=$tail
            PointOnePercentLowDefinition='1000 / mean of slowest ceil(0.1% of frames), minimum one frame'
            BudgetFps=$BudgetFps; BudgetMs=$budget; BudgetExceededFrames=$above
            BudgetExceededPercent=100.0*$above/$count; LongestBudgetRunFrames=$longestFrames; LongestBudgetRunMs=$longestMs
            StallsOver33_3Ms=$over33; StallsOver50Ms=$over50
            SpikeThresholdMs=$threshold; SpikeCount=$spikes; RecurringSpikeIntervalMs=$interval
            Quality=@{SelectedRows=$selected; InvalidRows=$invalid; UnavailableRows=$unavailable; UsableRows=$count}
        }
    } catch { return @{ Success=$false; Error=$_.Exception.Message; Choices=@() } }
}
