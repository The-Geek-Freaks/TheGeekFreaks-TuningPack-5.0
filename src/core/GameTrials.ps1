#Requires -Version 5.1
# Local benchmark files and reversible per-game switches. No injection or changes to protected games.
. (Join-Path $PSScriptRoot 'FrameTimes.ps1')
$script:TGFGameSwitches=[ordered]@{
    RayTracedReflections='Raytracing-Reflexionen'
    RayTracedSunShadows='Raytracing-Sonnenschatten'
    RayTracedLocalShadows='Lokale Raytracing-Schatten'
    FilmGrain='Filmkörnung'
    ChromaticAberration='Chromatische Aberration'
    DepthOfField='Tiefenschärfe'
}
$script:TGFGameSettings=Join-Path $env:LOCALAPPDATA 'CD Projekt Red\Cyberpunk 2077\UserSettings.json'
$script:TGFGameTrialDir=Join-Path $env:LOCALAPPDATA 'TGF5\game-trials'
$script:TGFGameResults=Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'CD Projekt Red\Cyberpunk 2077\benchmarkResults'
function Get-TGFGameSettingMatch {
    param([string]$Text,[string]$Setting)
    if(-not $script:TGFGameSwitches.Contains($Setting)){throw 'Unbekannte Spieloption.'}
    $pattern='"name"\s*:\s*"'+[regex]::Escape($Setting)+'"\s*,\s*"type"\s*:\s*"bool"\s*,\s*"value"\s*:\s*(?<state>true|false)\s*[,}]'
    $hits=[regex]::Matches($Text,$pattern)
    if($hits.Count -ne 1){throw "Einstellung fehlt oder ist mehrdeutig. $Setting"}
    $hits[0].Groups['state']
}
function Read-TGFGameSettings {
    $file=Get-Item -LiteralPath $script:TGFGameSettings -ErrorAction Stop
    if($file.Length -gt 2MB -or $file.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unerwartete Einstellungsdatei.'}
    $text=[Text.UTF8Encoding]::new($false,$true).GetString([IO.File]::ReadAllBytes($file.FullName))
    $data=$text.TrimStart([char]0xfeff) | ConvertFrom-Json -ErrorAction Stop
    if(-not $data.data){throw 'Unbekanntes Format der Spieleinstellungen.'}
    return $text
}
function Write-TGFGameSettings {
    param([string]$Text,[string]$Expected)
    if(Get-Process -Name 'Cyberpunk2077' -ErrorAction SilentlyContinue){throw 'Spiel für die Änderung vollständig beenden.'}
    $tmp=$script:TGFGameSettings+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    $owned=$false
    try {
        $raw=[Text.UTF8Encoding]::new($false).GetBytes($Text)
        $stream=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        $owned=$true
        try {$stream.Write($raw,0,$raw.Length);$stream.Flush($true)} finally {$stream.Dispose()}
        if(-not [string]::Equals((Read-TGFGameSettings),$Expected,[StringComparison]::Ordinal)){throw 'Externe Änderungen erkannt. Erneut prüfen.'}
        if(Get-Process -Name 'Cyberpunk2077' -ErrorAction SilentlyContinue){throw 'Spiel ist bereits aktiv.'}
        # File.Replace needs a real backup path in Windows PowerShell, even when a journal exists.
        $backup=$tmp+'.old'
        [IO.File]::Replace($tmp,$script:TGFGameSettings,$backup)
        if(-not [string]::Equals((Read-TGFGameSettings),$Text,[StringComparison]::Ordinal)){throw "Rücklesen fehlgeschlagen. Sicherung $backup"}
        if([IO.File]::Exists($backup)){[IO.File]::Delete($backup)}
    } finally {if($owned -and [IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
}
function Get-TGFGameTrialPath {
    param([string]$Setting)
    if(-not $script:TGFGameSwitches.Contains($Setting)){throw 'Unbekannte Spieloption.'}
    Join-Path $script:TGFGameTrialDir ($Setting+'.json')
}
function Set-TGFGameOption {
    [CmdletBinding()]param([string]$Setting,[bool]$Enabled,[switch]$Restore,[bool]$Expected)
    $journal=Get-TGFGameTrialPath $Setting
    if(Get-Process -Name 'Cyberpunk2077' -ErrorAction SilentlyContinue){throw 'Cyberpunk 2077 zuerst beenden.'}
    $before=Read-TGFGameSettings
    $state=Get-TGFGameSettingMatch $before $Setting
    if(-not $Restore -and $PSBoundParameters.ContainsKey('Expected') -and ($state.Value -eq 'true') -ne $Expected){throw 'Die Einstellung hat sich geändert. Erneut prüfen.'}
    if($Restore){
        $record=Get-Content -LiteralPath $journal -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json
        if($record.Schema -ne 1 -or $record.Setting -cne $Setting -or $record.Previous -isnot [bool] -or $record.Applied -isnot [bool] -or $record.Previous -eq $record.Applied){throw 'Ungültige Optionssicherung.'}
        $Enabled=$record.Previous
    } else {
        if(Test-Path -LiteralPath $journal){throw 'Erst die offene Sicherung zurücknehmen.'}
        if($Enabled -eq ($state.Value -eq 'true')){throw 'Der Zielwert ist bereits aktiv.'}
        if($Setting -like 'RayTraced*' -and $before -notmatch '"name"\s*:\s*"RayTracing"\s*,\s*"type"\s*:\s*"bool"\s*,\s*"value"\s*:\s*true'){throw 'Raytracing ist im Spiel nicht aktiv.'}
        $record=[ordered]@{Schema=1;Setting=$Setting;Previous=($state.Value -eq 'true');Applied=$Enabled;CreatedAt=(Get-Date).ToString('o')}
        $null=[IO.Directory]::CreateDirectory($script:TGFGameTrialDir)
        $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress))
        $stream=[IO.File]::Open($journal,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try {$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)} finally {$stream.Dispose()}
    }
    $value=$Enabled.ToString().ToLowerInvariant()
    if($state.Value -cne $value){
        $after=$before.Remove($state.Index,$state.Length).Insert($state.Index,$value)
        Write-TGFGameSettings -Text $after -Expected $before
    }
    if ((Get-TGFGameSettingMatch (Read-TGFGameSettings) $Setting).Value -cne $value){throw 'Zielwert nicht bestätigt.'}
    if($Restore){[IO.File]::Delete($journal)}
    [pscustomobject]@{Setting=$Setting;Enabled=$Enabled;Verified=$true;Restored=[bool]$Restore}
}
function Read-TGFGameBenchmark {
    param([Parameter(Mandatory)][string]$Directory,[ValidateRange(1,1000)][double]$BudgetFps=90)
    $file=Get-Item -LiteralPath (Join-Path $Directory 'summary.json') -ErrorAction Stop
    if ($file.Length -gt 1MB){throw 'Unerwartet große Zusammenfassung.'}
    $summary=Get-Content -LiteralPath $file.FullName -Encoding UTF8 -Raw -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
    $d=$summary.Data
    if ($summary.RootType -ne 'worldBenchmarkSummary' -or [double]$d.averageFps -le 0 -or [double]$d.time -le 0 -or [int]$d.frameNumber -lt 1 -or $d.renderWidth -lt 1 -or $d.renderHeight -lt 1){throw 'Ungültiges Benchmark-Ergebnis.'}
    $r=Import-TGFFrameTimes -Path (Join-Path $Directory 'frames.csv') -BudgetFps $BudgetFps
    if(-not $r.Success){throw $r.Error}
    if($r.Metric -ne 'Game'){throw 'Diese Frame-Datei gehört nicht zur Spielzusammenfassung.'}
    if([math]::Abs($r.FrameCount-$d.frameNumber) -gt 1 -or [math]::Abs($r.DurationSec-$d.time) -gt 0.1*$d.time){throw 'Spieldaten und Framezeiten passen nicht zusammen.'}
    if ($file.Directory.Name -notmatch '^benchmark_\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}$'){throw 'Unbekannter Zeitstempel im Ordnernamen.'}
    if ([math]::Abs($r.AverageFps-$d.averageFps) -gt [math]::Max(1,$d.averageFps*.02)) {throw 'FPS und Framezeiten passen nicht zusammen.'}
    $settings=[ordered]@{}
    foreach($field in $d.PSObject.Properties){
        if($field.Name -in 'averageFps','minFps','maxFps','time','frameNumber','presetName','presetLocalizedName'){continue}
        if ($field.Name -notmatch '^[a-zA-Z0-9_]+$' -or $field.Value -is [array] -or $field.Value -is [pscustomobject]) {throw 'Ungültiges Konfigurationsfeld.'}
        $settings[$field.Name]=$field.Value
    }
    [pscustomobject][ordered]@{
        Run=$file.Directory.Name; Game='Cyberpunk 2077'; Version=$d.gameVersion; GPU=$d.gpuName
        Resolution="$($d.renderWidth) × $($d.renderHeight)"; Preset=$d.presetName
        Fps=[math]::Round([double]$d.averageFps,3); OneLow=[math]::Round($r.OnePercentLowFps,3)
        TailLow=[math]::Round($r.PointOnePercentLowFps,3); P99Ms=[math]::Round($r.P99Ms,3)
        AboveBudgetPct=[math]::Round($r.BudgetExceededPercent,2); BudgetFps=$BudgetFps
        LongestOverBudgetMs=[math]::Round($r.LongestBudgetRunMs,2)
        Frames=[int]$r.FrameCount; DurationSec=[math]::Round([double]$d.time,3)
        Settings=[pscustomobject]$settings
    }
}
function Compare-TGFGameBenchmarks {
    param([Parameter(Mandatory)]$A,[Parameter(Mandatory)]$B,[Parameter(Mandatory)]$A2)
    if(@(@($A.Run,$B.Run,$A2.Run)|Sort-Object -Unique).Count -ne 3){throw 'Drei verschiedene Aufnahmen für A, B und A2 wählen.'}
    if($A.Run -ge $B.Run -or $B.Run -ge $A2.Run){throw 'Die Läufe müssen zeitlich in der Reihenfolge A, B und A2 liegen.'}
    $keys=@(@($A.Settings.PSObject.Properties.Name)+@($B.Settings.PSObject.Properties.Name)+@($A2.Settings.PSObject.Properties.Name)|Sort-Object -Unique)
    $changes=@()
    foreach($key in $keys){
        if(-not $A.Settings.PSObject.Properties[$key] -or -not $B.Settings.PSObject.Properties[$key] -or -not $A2.Settings.PSObject.Properties[$key]){throw "Konfigurationsangabe fehlt. $key"}
        if ($A.Settings.$key -cne $A2.Settings.$key) {throw "Kontrolllauf weicht in $key ab."}
        if ($A.Settings.$key -cne $B.Settings.$key){$changes+=$key}
    }
    if ($changes.Count -gt 1 -or @($changes|Where-Object {$_ -notin 'rayTracedReflections','rayTracedSunShadows','rayTracedLocalShadows','rayTracedLightingQuality','DLSSQuality','DLSSPreset','verticalSync','fpsClamp'}).Count) {throw "Vergleich nicht eindeutig. Abweichungen bei $($changes -join ', ')."}
    foreach ($r in @($A,$B,$A2)){
        if ($r.BudgetFps -ne $A.BudgetFps -or $r.Fps -le 0 -or $r.DurationSec -lt 20 -or [math]::Abs($r.DurationSec-$A.DurationSec) -gt .05*$A.DurationSec){throw 'Kurze oder ungleiche Aufnahmen bzw. verschiedene FPS-Ziele.'}
    }
    $metrics=@(foreach($name in 'Fps','OneLow','TailLow','P99Ms','AboveBudgetPct'){
        $baseline=([double]$A.$name+[double]$A2.$name)/2
        $delta=[double]$B.$name-$baseline
        $drift=[math]::Abs([double]$A.$name-[double]$A2.$name)
        $pct=if ($baseline -gt 0){[math]::Round(100*$delta/$baseline,2)}else{$null}
        $effect=if($name -eq 'AboveBudgetPct'){$delta}else{$pct}
        $unclear=[math]::Abs($delta) -le $drift -or [math]::Abs($effect) -lt 1 -or ($name -eq 'TailLow' -and [math]::Min($A.Frames,[math]::Min($B.Frames,$A2.Frames)) -lt 10000)
        $better=if($name -in 'P99Ms','AboveBudgetPct'){$delta -lt 0}else{$delta -gt 0}
        [pscustomobject]@{Metric=$name;Before=$A.$name;Test=$B.$name;Control=$A2.$name;Baseline=[math]::Round($baseline,3);Delta=[math]::Round($delta,3);DeltaPct=$pct;Drift=[math]::Round($drift,3);Signal=if($unclear){'Offen'}elseif($better){'Besser'}else{'Schlechter'}}
    })
    $ref=($A.Fps+$A2.Fps)/2
    $baseGap=[math]::Round(100*[math]::Abs($A.Fps-$A2.Fps)/$ref,2)
    if(-not $changes.Count -or $baseGap -gt 5){foreach($m in $metrics){$m.Signal='Offen'}}
    [pscustomobject]@{Metrics=$metrics;ChangedSettings=$changes;BaselineDriftPct=$baseGap
        Verdict=if(-not $changes.Count){'Kein Grafikwechsel belegt. Ein Effekt lässt sich daraus nicht ableiten.'}elseif($baseGap -gt 5){'Kontrollläufe zu unterschiedlich. Keine belastbare Aussage.'}elseif($metrics[0].Signal -eq 'Offen'){'Kein eindeutiger FPS-Vorteil in dieser Reihe.'}elseif($metrics[0].Signal -eq 'Besser'){'Mehr FPS in dieser Reihe. Bildqualität und langsame Frames prüfen.'}else{'Weniger FPS in dieser Reihe. Ursprungszustand bevorzugen.'}
        Note='Eine Testphase zwischen zwei Kontrollen liefert einen Hinweis. Andere Einflüsse bleiben möglich. CPU-Bindung und Hintergrundlast sind in der Spiel-CSV nicht erfasst.'
    }
}
