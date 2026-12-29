#Requires -Version 5.1
function Get-TGFObsLogAnalysis {
    param([Parameter(Mandatory)][string]$Text)
    $result=@{Rendering=@();Encoding=@();Network=@();Encoder=@();Video=@();Audio=@();Invalid=0}
    $categories=@{
        'lagged frames due to rendering lag/stalls'='Rendering'
        'skipped frames due to encoding lag'='Encoding'
        'dropped frames due to insufficient bandwidth/connection stalls'='Network'
    }
    $pattern='(?i)number of (?<kind>lagged frames due to rendering lag/stalls|skipped frames due to encoding lag|dropped frames due to insufficient bandwidth/connection stalls):\s*(?<count>\d{1,15})(?:\s*/\s*(?<total>\d{1,15}))?\s*\(\s*(?<pct>\d{1,3}(?:[.,]\d+)?)\s*%\)'
    foreach($line in ($Text -split "`r?`n")) {
        if($line -match $pattern) {
            $kind=$categories[$Matches.kind]
            $dropped=[long]$Matches['count']
            $total=if($Matches.total){[long]$Matches.total}else{$null}
            $pct=[double]::Parse($Matches.pct.Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)
            if ($pct -gt 100 -or ($null -ne $total -and ($total -le 0 -or $dropped -gt $total))) {$result.Invalid++;continue}
            $result[$kind]+=@{Count=$dropped;Total=$total;Percent=$pct}
        }
        if($line -match '(?i)encoder[^:]*:\s*(.{1,120})'){ $result.Encoder+= $Matches[1] }
        if($line -match '(?i)(base|output) resolution:\s*([0-9]+x[0-9]+)|fps:\s*([0-9./]+)'){ $result.Video+= $line.Trim() }
        if($line -match '(?i)(sample rate|audio buffering|audio monitoring device):\s*(.{1,100})'){ $result.Audio+= $Matches[2] }
    }
    return $result
}
function Format-TGFObsAnalysis {
    param([Parameter(Mandatory)]$Report)
    $kinds=[ordered]@{
        Rendering=@('Rendering','GPU-Reserve, Szenenkomplexität, Browserquellen und das FPS-Limit im Spiel prüfen.')
        Encoding=@('Encoding','Encoder-Auslastung prüfen. Ausgabe-FPS, Auflösung und Encoder-Preset einzeln betrachten.')
        Network=@('Übertragung','Bitrate, Upload, Netzwerkkabel und Zielserver prüfen. Die Zahl beschreibt die Ausgabe von OBS, keinen ICMP-Paketverlust.')
    }
    $lines=foreach($key in $kinds.Keys) {
        $items=@($Report[$key])
        $kinds[$key][0].ToUpperInvariant()
        if(-not $items.Count){'Im Log fehlt diese Angabe.'}
        $problem=$false
        foreach($sample in $items){
            $total=if ($null -ne $sample.Total) {" von $($sample.Total)"}else{''}
            '{0}{1} Frames · {2:N2} %' -f $sample.Count,$total,$sample.Percent
            if ($sample.Count -gt 0){$problem=$true}
        }
        if ($problem){$kinds[$key][1]}
        ''
    }
    if ($Report.Invalid){$lines+="Unplausible Angaben übersprungen · $($Report.Invalid)"}
    $lines+='Mehrere Logabschnitte werden getrennt angezeigt. Die Zähler können sich überschneiden.'
    if($Report.Encoder.Count){$lines+='Encoder · '+($Report.Encoder -join ', ')}
    if($Report.Video.Count){$lines+='Video · '+($Report.Video -join [Environment]::NewLine)}
    if($Report.Audio.Count){$lines+='Audio · '+($Report.Audio -join ', ')}
    return $lines -join [Environment]::NewLine
}
function Import-TGFStudioTraceCsv {
    param([Parameter(Mandatory)][string]$Path)
    $f=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($f.Length -gt 32MB){throw 'CSV ist größer als 32 MiB.'}
    $header=Get-Content -LiteralPath $Path -Encoding UTF8 -TotalCount 1 -ErrorAction Stop
    if(-not $header){throw 'CSV enthält keine Kopfzeile.'}
    $delimiter=if($header.Contains(';')){';'}else{','}
    $rows=@(Import-Csv -LiteralPath $Path -Encoding UTF8 -Delimiter $delimiter -ErrorAction Stop)
    if(-not $rows.Count){throw 'CSV enthält keine Messwerte.'}
    $names=@($rows[0].PSObject.Properties.Name)
    $driver=@($names|Where-Object {$_ -match '^(Module|Module Name|Image Name|Driver)$'})|Select-Object -First 1
    $durations=@($names|Where-Object {$_ -match '^Duration \((us|µs|μs|ms|s)\)$'})
    if(-not $driver -or $durations.Count -ne 1){throw 'WPA-CSV benötigt eine Modul- und genau eine Dauer-Spalte mit Einheit.'}
    $duration=$durations[0]
    $factor=switch -Regex ($duration) { '\(ms\)$' {1000.0; break} '\(s\)$' {1000000.0; break} default {1.0} }
    $result=@{}; foreach($row in $rows){
        $v=0.0; $raw=([string]$row.$duration).Trim()
        if($delimiter -eq ';'){$raw=$raw.Replace(',','.')}
        if(-not [double]::TryParse($raw,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::InvariantCulture,[ref]$v) -or [double]::IsNaN($v) -or [double]::IsInfinity($v) -or $v -lt 0){throw 'Ungültige Dauer in WPA-CSV.'}
        $v *= $factor
        if([double]::IsInfinity($v)){throw 'Dauer außerhalb des Wertebereichs.'}
        $name=([string]$row.$driver).Trim();if(-not $name){throw 'Modulname fehlt in WPA-CSV.'}
        if(-not $result[$name]){$result[$name]=@{Count=0;TotalUs=0.0;MaxUs=0.0}}
        $result[$name].Count++;$result[$name].TotalUs+=$v
        if([double]::IsInfinity($result[$name].TotalUs)){throw 'Dauersumme außerhalb des Wertebereichs.'}
        $result[$name].MaxUs=[math]::Max($v,$result[$name].MaxUs)
    }
    $items = @(foreach($key in $result.Keys){[pscustomobject]@{Module=$key;Count=$result[$key].Count;TotalUs=$result[$key].TotalUs;MaxUs=$result[$key].MaxUs}}); return $items | Sort-Object TotalUs -Descending
}
function Get-TGFStudioInventory {
    $asio=@(); foreach($path in 'HKLM:\SOFTWARE\ASIO','HKLM:\SOFTWARE\WOW6432Node\ASIO'){if(Test-Path -LiteralPath $path){$asio+=@(Get-ChildItem -LiteralPath $path | Select-Object -ExpandProperty PSChildName)}}
    $audio=@(Get-CimInstance Win32_SoundDevice -ErrorAction SilentlyContinue | Select-Object Name,Status,Manufacturer)
    return @{ASIO=@($asio|Select-Object -Unique);Audio=$audio;WPR=[bool](Get-Command wpr.exe -ErrorAction SilentlyContinue);WPA=[bool](Get-Command wpa.exe -ErrorAction SilentlyContinue)}
}
function Get-TGFStudioLoopbackDelay {
    param([double[]]$Reference,[double[]]$Recorded,[ValidateRange(8000,384000)][int]$SampleRate,[ValidateRange(1,10000)][int]$MaxDelayMs=1000)
    if($Reference.Count -lt 8 -or $Recorded.Count -lt $Reference.Count){throw 'Zu wenige Samples.'}
    $max=[math]::Min($Recorded.Count-$Reference.Count,[int]($SampleRate*$MaxDelayMs/1000)); if($Reference.Count*$max -gt 50000000){throw 'Messung zu groß. Kürzeren Referenzausschnitt verwenden.'}
    $energy=0.0;foreach($x in $Reference){$energy+=$x*$x};if($energy -le 1e-12){throw 'Referenz enthält kein Signal.'}
    $best=-1.0;$lag=-1;for($i=0;$i -le $max;$i++){ $cross=0.0;$recordEnergy=0.0;for($j=0;$j -lt $Reference.Count;$j++){ $y=$Recorded[$i+$j];$cross+=$Reference[$j]*$y;$recordEnergy+=$y*$y };if($recordEnergy -gt 1e-12){$score=[math]::Abs($cross/[math]::Sqrt($energy*$recordEnergy));if($score -gt $best){$best=$score;$lag=$i}} }
    if($lag -lt 0 -or $best -lt 0.5){throw 'Kein ausreichend ähnliches Signal gefunden.'}; return @{DelaySamples=$lag;DelayMs=1000.0*$lag/$SampleRate;Correlation=$best;Method='Normalisierte Kreuzkorrelation; Gesamtweg inklusive Geräte und Puffer'}
}
function Import-TGFStudioWav {
    param([Parameter(Mandatory)][string]$Path)
    $item=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($item.Length -gt 20MB -or $item.Length -lt 44){throw 'WAV-Datei muss 44 Bytes bis 20 MiB groß sein.'}
    $stream=[IO.File]::OpenRead($item.FullName);$reader=[IO.BinaryReader]::new($stream)
    try {
        if(([Text.Encoding]::ASCII.GetString($reader.ReadBytes(4))) -ne 'RIFF'){throw 'RIFF fehlt.'}
        $size=$reader.ReadUInt32();if($size+8 -gt $stream.Length){throw 'Unvollständige WAV-Datei.'}
        if(([Text.Encoding]::ASCII.GetString($reader.ReadBytes(4))) -ne 'WAVE'){throw 'WAVE fehlt.'}
        $format=$null;$payload=$null
        while($stream.Position+8 -le [math]::Min($stream.Length,$size+8)){
            $id=[Text.Encoding]::ASCII.GetString($reader.ReadBytes(4));$length=$reader.ReadUInt32();$end=$stream.Position+[long]$length
            if($end -gt $stream.Length -or $end -gt $size+8){throw 'WAV-Block unvollständig.'}
            if($id -eq 'fmt '){if($length -lt 16){throw 'Ungültiges WAV-Format.'};$format=@{Type=$reader.ReadUInt16();Channels=$reader.ReadUInt16();Rate=$reader.ReadUInt32();ByteRate=$reader.ReadUInt32();Align=$reader.ReadUInt16();Bits=$reader.ReadUInt16()}}
            elseif($id -eq 'data'){$payload=$reader.ReadBytes([int]$length)}
            $stream.Position=$end+($length % 2)
        }
        if(-not $format -or -not $payload -or $format.Type -ne 1 -or $format.Bits -ne 16 -or $format.Channels -ne 1 -or $format.Align -ne 2 -or $format.Rate -lt 8000 -or $format.Rate -gt 384000 -or $payload.Length % 2){throw 'Unterstützt wird unkomprimiertes PCM, 16 Bit, Mono.'}
        $samples=[double[]]::new($payload.Length/2);for($i=0;$i -lt $samples.Count;$i++){$samples[$i]=[BitConverter]::ToInt16($payload,$i*2)/32768.0}
        return @{SampleRate=[int]$format.Rate;Samples=$samples;DurationSeconds=$samples.Count/[double]$format.Rate}
    } finally {$reader.Dispose();$stream.Dispose()}
}
function Measure-TGFStudioWavLoopback {
    param([Parameter(Mandatory)][string]$ReferencePath,[Parameter(Mandatory)][string]$RecordedPath,[ValidateRange(1,10000)][int]$MaxDelayMs=1000)
    $ref=Import-TGFStudioWav $ReferencePath;$recorded=Import-TGFStudioWav $RecordedPath
    if($ref.SampleRate -ne $recorded.SampleRate){throw 'WAV-Abtastraten stimmen nicht überein.'}
    Get-TGFStudioLoopbackDelay -Reference $ref.Samples -Recorded $recorded.Samples -SampleRate $ref.SampleRate -MaxDelayMs $MaxDelayMs
}
function Get-TGFObsConfiguration {
    param([Parameter(Mandatory)][string]$Text)
    $allowed=@{ Video=@('BaseCX','BaseCY','OutputCX','OutputCY','FPSCommon','FPSInt','FPSNum','FPSDen','ScaleType'); Output=@('Mode'); SimpleOutput=@('StreamEncoder','RecEncoder','RecQuality','VBitrate','ABitrate','RecFormat2'); AdvOut=@('Encoder','RecEncoder','RecFormat2','Rescale','RescaleRes','RecRescale','RecRescaleRes') }
    $result=@{};$section=''
    foreach($line in ($Text -split "`r?`n")){
        if($line -match '^\s*\[([^\]]+)\]\s*$'){$section=$Matches[1];continue}
        if($allowed.ContainsKey($section) -and $line -match '^\s*([^=]+?)\s*=\s*(.*?)\s*$'){$key=$Matches[1];if($key -in $allowed[$section]){if(-not $result[$section]){$result[$section]=@{}};$result[$section][$key]=$Matches[2]}}
    }
    return $result
}
function Get-TGFObsSceneSummary {
    param([Parameter(Mandatory)][string]$Json)
    if($Json.Length -gt 10MB){throw 'Szenendatei ist größer als 10 MiB.'}
    $data=ConvertFrom-Json -InputObject $Json -ErrorAction Stop
    $sources=@($data.sources);$groups=@($sources | Group-Object id | Sort-Object Count -Descending)
    $camera=@($sources | Where-Object {$_.id -match 'dshow_input|av_capture_input'})
    $games=@($sources | Where-Object {$_.id -match '^game_capture'})
    $duplicates=@($camera | Group-Object { [string]$_.settings.video_device_id } | Where-Object {$_.Name -and $_.Count -gt 1} | ForEach-Object { $_.Count })
    return @{TotalSources=$sources.Count;Types=@($groups | ForEach-Object {@{Type=$_.Name;Count=$_.Count}});CameraSources=$camera.Count;GameCaptureSources=$games.Count;DuplicateDeviceGroups=$duplicates.Count;Warnings=@(if($duplicates.Count){'Mehrere Kameraquellen verweisen auf dasselbe Gerät. Prüfe, ob sie gleichzeitig aktiv sind.'};if($games.Count -gt 1){'Mehrere Game-Capture-Quellen vorhanden. Gleichzeitige Nutzung prüfen.'})}
}
function Get-TGFObsEncoderGuidance {
    param([hashtable]$Configuration,[string[]]$GpuNames)
    $stream=[string]$Configuration.SimpleOutput.StreamEncoder
    if($Configuration.Output.Mode -eq 'Advanced'){$stream=[string]$Configuration.AdvOut.Encoder}
    $gpu=($GpuNames -join ' ')
    $tips=@()
    if($gpu -match 'NVIDIA' -and $stream -match 'x264'){$tips+='NVIDIA-GPU erkannt und x264 ausgewählt. NVENC als Alternative in OBS prüfen und mit identischer Szene testen.'}
    if($gpu -match 'AMD|Radeon' -and $stream -match 'x264'){$tips+='AMD-GPU erkannt und x264 ausgewählt. Hardware-Encoding in OBS prüfen und vergleichen.'}
    if(-not $stream){$tips+='Encoder ist in den ausgewählten OBS-Einstellungen nicht angegeben.'}
    if(-not $tips.Count){$tips+='Encoder mit der OBS-Statistik auf ausgelassene Frames prüfen.'}
    return $tips
}
function Start-TGFStudioTrace {
    [CmdletBinding()]param()
    $wpr=Get-Command wpr.exe -ErrorAction Stop
    $status=& $wpr.Source -status 2>&1
    if($LASTEXITCODE -ne 0 -or ($status -join ' ') -notmatch '(?i)WPR is not recording'){throw 'Eine WPR-Aufzeichnung ist bereits aktiv oder der Status ist nicht eindeutig. Vorhandene Aufzeichnungen bleiben unberührt.'}
    $instance='TGFStudio'+[guid]::NewGuid().ToString('N')
    $result=& $wpr.Source -start CPU -filemode -instancename $instance 2>&1
    if($LASTEXITCODE -ne 0){throw "WPR konnte nicht gestartet werden: $result"}
    return @{Instance=$instance;Started=Get-Date}
}
function Stop-TGFStudioTrace {
    [CmdletBinding()]param([Parameter(Mandatory)][hashtable]$Session,[Parameter(Mandatory)][string]$Path)
    if($Session.Instance -notmatch '^TGFStudio[a-f0-9]{32}$'){throw 'Ungültige Aufzeichnungskennung.'}
    if([IO.Path]::GetExtension($Path) -ine '.etl' -or (Test-Path -LiteralPath $Path)){throw 'Bitte einen neuen ETL-Dateinamen wählen.'}
    $wpr=Get-Command wpr.exe -ErrorAction Stop
    $output=& $wpr.Source -stop $Path -instancename $Session.Instance 2>&1
    if($LASTEXITCODE -ne 0){throw "WPR konnte nicht gespeichert werden: $output"}
    if(-not (Test-Path -LiteralPath $Path -PathType Leaf)){throw 'WPR meldete Erfolg, die ETL-Datei fehlt.'}
    return @{Success=$true;Path=$Path}
}
