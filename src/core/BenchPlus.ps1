#Requires -Version 5.1
function Invoke-TGFCompressionBenchmark {
    param([ValidateRange(1,64)][int]$SizeMiB=8,[hashtable]$CancelState)
    Add-Type -AssemblyName System.IO.Compression
    $inputBytes=[byte[]]::new($SizeMiB*1MB)
    [Random]::new(500).NextBytes($inputBytes)
    if ($CancelState.CancelRequested) { throw [OperationCanceledException]::new('Abgebrochen') }
    $packed=[IO.MemoryStream]::new()
    try {
        $timer=[Diagnostics.Stopwatch]::StartNew()
        $zip=[IO.Compression.DeflateStream]::new($packed,[IO.Compression.CompressionLevel]::Optimal,$true)
        try { $zip.Write($inputBytes,0,$inputBytes.Length) } finally { $zip.Dispose() }
        $timer.Stop(); $compressSeconds=$timer.Elapsed.TotalSeconds
        $packed.Position=0; $unpacked=[IO.MemoryStream]::new()
        try {
            $timer.Restart(); $reader=[IO.Compression.DeflateStream]::new($packed,[IO.Compression.CompressionMode]::Decompress,$true)
            try { $reader.CopyTo($unpacked) } finally { $reader.Dispose() }; $timer.Stop()
            $output=$unpacked.ToArray()
            if ($output.Length -ne $inputBytes.Length) { throw 'Länge stimmt nicht.' }
            $hash=[Security.Cryptography.SHA256]::Create()
            try { if ([Convert]::ToBase64String($hash.ComputeHash($output)) -ne [Convert]::ToBase64String($hash.ComputeHash($inputBytes))) { throw 'Datenprüfung fehlgeschlagen.' } } finally { $hash.Dispose() }
            [pscustomobject]@{ Algorithm='Deflate'; SizeMiB=$SizeMiB; CompressedBytes=$packed.Length; CompressMiBs=[math]::Round($SizeMiB/$compressSeconds,2); DecompressMiBs=[math]::Round($SizeMiB/$timer.Elapsed.TotalSeconds,2); Verified=$true }
        } finally { $unpacked.Dispose() }
    } finally { $packed.Dispose() }
}
function Get-TGFBenchPlusBootEvents {
    param([ValidateRange(1,100)][int]$Count=10,[switch]$Summary)
    . (Join-Path $PSScriptRoot 'SessionStartup.ps1')
    try {
        $boots=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Diagnostics-Performance/Operational';Id=100} -MaxEvents $Count -ErrorAction Stop | ForEach-Object {ConvertFrom-TGFStartupEvent $_})
        if($Summary){
            $stats=Get-TGFStartupStatistics -Events $boots
            $stats | Select-Object Count,AfterInstall,MedianMs,P95Ms,MainMedianMs,PostMedianMs,ExplorerMedianMs,BeforeCount,AfterCount,BeforeMedianMs,AfterMedianMs,DeltaMs,DeltaPercent
        }
        foreach($boot in $boots){
            [pscustomobject]@{
                Timestamp=$boot.Time; BootSeconds=if ($null -ne $boot.DurationMs) { [math]::Round($boot.DurationMs/1000,2) };
                ExplorerMs=$boot.ExplorerMs; MainPathMs=$boot.MainPathMs; PostBootMs=$boot.PostBootMs
                StartupApps=$boot.StartupApps; AfterInstall=$boot.AfterInstall
                Method='Windows Diagnostics-Performance, Ereignis 100'
            }
        }
    } catch { throw 'Keine lesbaren Windows-Startmessungen (Ereignis 100). Protokoll und Berechtigungen prüfen.' }
}
function Get-TGFVideoTools {
    $default = Get-Command ffmpeg.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($default) { [pscustomobject]@{ Label='FFmpeg · System'; Path=$default.Source } }
    $pf = [Environment]::GetFolderPath('ProgramFiles')
    foreach ($pattern in 'Steinberg\Cubase *\Externals\FFmpeg\*\ffmpeg.exe','Topaz Labs LLC\Topaz Video AI\ffmpeg.exe') {
        foreach ($candidate in @(Get-ChildItem -Path (Join-Path $pf $pattern) -File -ErrorAction SilentlyContinue)) {
            if ($candidate.FullName -eq $default.Source) { continue }
            $label = if ($pattern -like 'Steinberg*') { "Cubase · FFmpeg $($candidate.Directory.Name)" } else { 'Topaz Video AI · FFmpeg' }
            [pscustomobject]@{Label=$label;Path=$candidate.FullName}
        }
    }
}

function Resolve-TGFVideoTool {
    param([string]$Path)
    if (-not $Path) { return (Get-Command ffmpeg.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
    if ($Path -notmatch '^[A-Za-z]:\\' -or [IO.Path]::GetFileName($Path) -ine 'ffmpeg.exe' -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw 'Lokale ffmpeg.exe auswählen.'
    }
    return [IO.Path]::GetFullPath($Path)
}

function Get-TGFBenchPlusEncoders {
    param([string]$FFmpegPath)
    $ffmpeg = Resolve-TGFVideoTool $FFmpegPath
    if (-not $ffmpeg) { return @{Available=$false;Message='FFmpeg nicht installiert';Encoders=@()} }
    $lines=@(& $ffmpeg -hide_banner -encoders 2>&1)
    if($LASTEXITCODE -ne 0){return @{Available=$false;Message='Encoderliste konnte nicht gelesen werden';Encoders=@()}}
    $names=@($lines | ForEach-Object { if ("$_" -match '^\s*V\S*\s+(\S+)') {$Matches[1]} })
    return @{Available=$true;Message='Installierte FFmpeg-Encoder. Ein Eintrag garantiert keine verfügbare Hardware.';Encoders=$names}
}

function Invoke-TGFMemorySweep {
    param([hashtable]$CancelState)
    foreach($size in @(1MB,8MB,32MB)) {
        if($CancelState.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
        $a=[byte[]]::new($size);$b=[byte[]]::new($size);[Random]::new(500).NextBytes($a)
        [Buffer]::BlockCopy($a,0,$b,0,$size)
        $watch=[Diagnostics.Stopwatch]::StartNew();for($i=0;$i -lt 8;$i++){[Buffer]::BlockCopy($a,0,$b,0,$size)};$watch.Stop()
        $copy=($size/1MB*8)/$watch.Elapsed.TotalSeconds
        $rng=[Random]::new(4);$sum=0;$watch.Restart();for($i=0;$i -lt 20000;$i++){$sum+=$a[$rng.Next($size)]};$watch.Stop()
        [pscustomobject]@{SizeMiB=$size/1MB;CopyMiBs=[math]::Round($copy,1);RandomAccessNs=[math]::Round($watch.Elapsed.TotalSeconds*1e9/20000,1);Method='Managed BlockCopy und zufälliger Zugriff inklusive Laufzeit- und Zufallszahlaufwand';Checksum=$sum}
    }
}

function Invoke-TGFDiskBench {
    param([Parameter(Mandatory)][string]$Directory,[ValidateSet(1,32)][int]$QueueDepth=1,[ValidateRange(1,256)][int]$SizeMiB=32,[hashtable]$CancelState)
    $folder=Get-Item -LiteralPath $Directory -ErrorAction Stop
    if(-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Bitte einen regulären Ordner auswählen.'}
    $path=Join-Path $folder.FullName ('TGF-Bench-'+[guid]::NewGuid().ToString('N')+'.tmp')
    $stream=$null;$owned=$false
    try {
        $stream=[IO.FileStream]::new($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::ReadWrite,4096,[IO.FileOptions]::Asynchronous);$owned=$true
        $buffer=[byte[]]::new(1MB);[Random]::new(8).NextBytes($buffer)
        $sw=[Diagnostics.Stopwatch]::StartNew();for($i=0;$i -lt $SizeMiB;$i++){if($CancelState.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')};$stream.Write($buffer,0,$buffer.Length)};$stream.Flush($true);$sw.Stop();$seq=$SizeMiB/$sw.Elapsed.TotalSeconds
        $rng=[Random]::new(7);$samples=@();$total=0;$watch=[Diagnostics.Stopwatch]::StartNew()
        for($batch=0;$batch -lt 16;$batch++){
            if($CancelState.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
            # FileStream shares one file position, therefore each queued read uses a separate handle.
            $handles=@();$tasks=@();$began=$false
            try {
                for($j=0;$j -lt $QueueDepth;$j++){
                    $h=[IO.FileStream]::new($path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite,4096,[IO.FileOptions]::Asynchronous);$handles+= $h
                    $h.Position=4096*$rng.Next(0,$SizeMiB*256);$b=[byte[]]::new(4096);$tasks+= $h.ReadAsync($b,0,4096)
                }
                [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$tasks);$began=$true
                foreach($task in $tasks){if($task.Result -ne 4096){throw 'Unvollständiger Lesevorgang.'};$total++}
            } finally {foreach($h in $handles){$h.Dispose()}}
        }
        $watch.Stop();$readIops=$total/$watch.Elapsed.TotalSeconds
        $total=0;$watch.Restart()
        for($batch=0;$batch -lt 16;$batch++){
            if($CancelState.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
            $handles=@();$tasks=@()
            try {
                for($j=0;$j -lt $QueueDepth;$j++){
                    $h=[IO.FileStream]::new($path,[IO.FileMode]::Open,[IO.FileAccess]::Write,[IO.FileShare]::ReadWrite,4096,[IO.FileOptions]::Asynchronous);$handles+= $h
                    $h.Position=4096*$rng.Next(0,$SizeMiB*256);$b=[byte[]]::new(4096);$tasks+= $h.WriteAsync($b,0,4096)
                }
                [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]$tasks);$total+=$tasks.Count
            } finally {foreach($h in $handles){$h.Dispose()}}
        }
        $watch.Stop();[pscustomobject]@{QueueDepth=$QueueDepth;SizeMiB=$SizeMiB;SequentialWriteMiBs=[math]::Round($seq,2);RandomReadIops=[math]::Round($readIops,1);RandomWriteIops=[math]::Round($total/$watch.Elapsed.TotalSeconds,1);Method='Gepuffertes Windows-Dateisystem, 4 KiB zufällige Zugriffe. Cache und Handle-Erzeugung beeinflussen Werte.'}
    } finally {if($stream){$stream.Dispose()};if($owned -and (Test-Path -LiteralPath $path)){Remove-Item -LiteralPath $path -ErrorAction Stop}}
}

function Get-TGFRecordingRequirement {
    param([ValidateRange(1,100000)][double]$MegabitsPerSecond)
    [pscustomobject]@{BitrateMbps=$MegabitsPerSecond;MinimumMiBs=[math]::Round($MegabitsPerSecond*1000000/8/1MB,2);HourlyGiB=[math]::Round($MegabitsPerSecond*1000000/8*3600/1GB,2);Note='Aus gewählter Bitrate berechnet. Auflösung allein bestimmt die notwendige Datenrate nicht.'}
}

function Get-TGFRecordingAssessment {
    param([Parameter(Mandatory)][double[]]$RatesMiBs,[Parameter(Mandatory)][double]$RequiredMiBs)
    if (-not $RatesMiBs.Count -or $RequiredMiBs -le 0 -or @($RatesMiBs | Where-Object { $_ -lt 0 -or [double]::IsNaN($_) -or [double]::IsInfinity($_) }).Count) { throw 'Ungültige Messwerte.' }
    $minimum=($RatesMiBs | Measure-Object -Minimum).Minimum
    $mean=($RatesMiBs | Measure-Object -Average).Average
    [pscustomobject]@{
        MinimumMiBs=[math]::Round($minimum,2); AverageIntervalMiBs=[math]::Round($mean,2)
        RequiredMiBs=[math]::Round($RequiredMiBs,2)
        MinimumReservePercent=[math]::Round(100*($minimum/$RequiredMiBs-1),1)
        SamplesMiBs=$RatesMiBs
        Note='Kurze Stichprobe mit synchronisiertem Schreiben. Keine Aussage über dauerhafte 4K- oder 8K-Aufnahmen, SSD-Cache, parallele Last oder andere Codecs.'
    }
}

function New-TGFRecordingStream {
    param([string]$Path)
    [IO.FileStream]::new($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None,1MB,[IO.FileOptions]::WriteThrough)
}
function Invoke-TGFRecordingDiskTest {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Directory,[ValidateRange(1,100000)][double]$BitrateMbps=100,[ValidateRange(1,10)][int]$Seconds=5,[ValidateRange(1,128)][int]$MaxMiB=128,[hashtable]$CancelState)
    $folder=Get-Item -LiteralPath $Directory -ErrorAction Stop
    if(-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Bitte einen regulären Zielordner wählen.'}
    $file=Join-Path $folder.FullName ('TGF-Recording-'+[guid]::NewGuid().ToString('N')+'.tmp')
    $stream=$null;$owned=$false
    try {
        $stream=New-TGFRecordingStream -Path $file;$owned=$true
        $buffer=[byte[]]::new(1MB);[Random]::new(502).NextBytes($buffer)
        $rates=[Collections.Generic.List[double]]::new();$clock=[Diagnostics.Stopwatch]::StartNew();$written=0
        while($written -lt $MaxMiB -and $clock.Elapsed.TotalSeconds -lt $Seconds){
            if($CancelState.CancelRequested){throw [OperationCanceledException]::new('Aufnahmetest abgebrochen.')}
            $interval=[Diagnostics.Stopwatch]::StartNew();$stream.Write($buffer,0,$buffer.Length);$stream.Flush($true);$interval.Stop()
            if($interval.Elapsed.TotalSeconds -le 0){throw 'Zeitmessung nicht verfügbar.'}
            $rates.Add(1.0/$interval.Elapsed.TotalSeconds);$written++
        }
        $clock.Stop();$evaluation=Get-TGFRecordingAssessment -RatesMiBs $rates.ToArray() -RequiredMiBs ($BitrateMbps*1000000/8/1MB)
        $evaluation | Add-Member -NotePropertyName BitrateMbps -NotePropertyValue $BitrateMbps
        $evaluation | Add-Member -NotePropertyName ElapsedSeconds -NotePropertyValue ([math]::Round($clock.Elapsed.TotalSeconds,2))
        $evaluation | Add-Member -NotePropertyName WrittenMiB -NotePropertyValue $written
        $evaluation | Add-Member -NotePropertyName SustainedMiBs -NotePropertyValue ([math]::Round($written/$clock.Elapsed.TotalSeconds,2))
        $evaluation | Add-Member -NotePropertyName LimitReason -NotePropertyValue $(if($written -ge $MaxMiB){'Dateigrößenlimit'}else{'Zeitlimit'})
        return $evaluation
    } finally {
        if($stream){$stream.Dispose()}
        if($owned -and (Test-Path -LiteralPath $file)){Remove-Item -LiteralPath $file -ErrorAction Stop}
    }
}

function Invoke-TGFEncoderBench {
    param([ValidateSet('libx264','h264_nvenc','hevc_nvenc','h264_amf','h264_qsv')][string]$Encoder='libx264',[ValidateSet('3840x2160','7680x4320')][string]$Resolution='3840x2160',[ValidateRange(1,5)][int]$Seconds=1,[hashtable]$CancelState,[string]$FFmpegPath)
    $exe=Resolve-TGFVideoTool $FFmpegPath
    if (-not $exe) { throw 'Keine lokale FFmpeg-Installation gefunden.' }
    $info=[Diagnostics.ProcessStartInfo]::new();$info.FileName=$exe;$info.Arguments="-nostdin -hide_banner -loglevel error -f lavfi -i testsrc2=size=$Resolution`:rate=30 -t $Seconds -an -c:v $Encoder -f null -";$info.UseShellExecute=$false;$info.CreateNoWindow=$true;$info.RedirectStandardError=$true
    $process=[Diagnostics.Process]::new();$process.StartInfo=$info;$started=$false
    try {
        if(-not $process.Start()){throw 'FFmpeg konnte nicht gestartet werden.'};$started=$true;$stderr=$process.StandardError.ReadToEndAsync();$sw=[Diagnostics.Stopwatch]::StartNew()
        while(-not $process.WaitForExit(100)){if($CancelState.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')};if($sw.Elapsed.TotalSeconds -gt 120){throw 'Zeitüberschreitung.'}}
        $sw.Stop();if ($process.ExitCode -ne 0) {
            if ($stderr.Result -match 'required nvenc API version') { throw 'Dieser FFmpeg-Build benötigt eine neuere NVENC-Schnittstelle. Eine kompatible FFmpeg-Version auswählen oder libx264 zum CPU-Test verwenden.' }
            throw "Encoder fehlgeschlagen: $($stderr.Result)"
        }
        [pscustomobject]@{Encoder=$Encoder;Resolution=$Resolution;Frames=30*$Seconds;ElapsedSeconds=[math]::Round($sw.Elapsed.TotalSeconds,2);FramesPerSecond=[math]::Round(30*$Seconds/$sw.Elapsed.TotalSeconds,1);Method='FFmpeg testsrc2; Ausgabe verworfen, keine Spieldaten oder Datenträgerleistung'}
    } finally {if($started -and -not $process.HasExited){$process.Kill();$process.WaitForExit()};$process.Dispose()}
}

function Invoke-TGFAppStartupBenchmark {
    param([Parameter(Mandatory)][string]$Executable,[ValidateRange(1,60)][int]$TimeoutSeconds=15)
    $item=Get-Item -LiteralPath $Executable -ErrorAction Stop
    if($item.PSIsContainer -or $item.Extension -ine '.exe'){throw 'Bitte eine ausführbare Datei auswählen.'}
    $timer=[Diagnostics.Stopwatch]::StartNew();$process=Start-Process -FilePath $item.FullName -PassThru
    try {
        $ready=$process.WaitForInputIdle($TimeoutSeconds*1000);$timer.Stop()
        [pscustomobject]@{Application=$item.Name;Ready=$ready;Milliseconds=if($ready){[math]::Round($timer.Elapsed.TotalMilliseconds)}else{$null};Method='Zeit bis WaitForInputIdle, startet die Anwendung und lässt sie geöffnet. Bereits laufende Instanzen und Anwendungen ohne GUI können das Ergebnis beeinflussen.'}
    } finally {$process.Dispose()}
}

function Invoke-TGFDiskSpdDirect {
    param([Parameter(Mandatory)][string]$Directory,[ValidateSet(1,32)][int]$QueueDepth=1,[ValidateRange(4,256)][int]$SizeMiB=32)
    $tool=Get-Command diskspd.exe -ErrorAction Stop
    $folder=Get-Item -LiteralPath $Directory -ErrorAction Stop
    if(-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Zielordner.'}
    $path=Join-Path $folder.FullName ('TGF-DiskSpd-'+[guid]::NewGuid().ToString('N')+'.tmp')
    $owned=$false
    try {
        # DiskSpd creates the unique file. -Sh disables software and hardware write caching.
        if(Test-Path -LiteralPath $path){throw 'Testdatei existiert bereits.'}
        $owned=$true
        $result=@(& $tool.Source "-c${SizeMiB}M" '-d5' '-W0' '-C0' '-b4K' '-r' '-w50' "-o$QueueDepth" '-t1' '-Sh' $path 2>&1)
        if($LASTEXITCODE -ne 0){throw "DiskSpd fehlgeschlagen: $($result -join ' ')"}
        [pscustomobject]@{QueueDepth=$QueueDepth;SizeMiB=$SizeMiB;Method='DiskSpd, direkte 4-KiB-Zugriffe, 50% Lesen/Schreiben, 5 Sekunden';Output=($result -join [Environment]::NewLine)}
    } finally {if($owned -and (Test-Path -LiteralPath $path)){Remove-Item -LiteralPath $path -ErrorAction Stop}}
}
