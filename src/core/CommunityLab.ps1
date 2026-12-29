#Requires -Version 5.1
# Offline-only, allowlisted community export. No hardware identifiers leave this module.
function Get-TGFCommunityClass {
    param([string]$Name,[ValidateSet('CPU','GPU')][string]$Kind)
    if($Kind -eq 'GPU' -and $Name -match '(?i)\bRTX\s*(30|40|50)\d{2}\b'){return ('NVIDIA RTX '+$Matches[1]+'00')}
    if($Kind -eq 'GPU' -and $Name -match '(?i)\b(NVIDIA|GeForce|Quadro|RTX|GTX)\b'){return 'NVIDIA'}
    if($Kind -eq 'CPU' -and $Name -match '(?i)\bRyzen\s+([3579])\s+([1-9])\d{3}(?!\d)'){return ('AMD Ryzen '+$Matches[1]+' '+$Matches[2]+'000')}
    if($Name -match '(?i)\b(AMD|Radeon|Ryzen|Threadripper|EPYC)\b'){return 'AMD'}
    if($Name -match '(?i)\b(Intel|Core|Xeon|Arc)\b'){return 'Intel'}
    return 'Other'
}
function ConvertTo-TGFCommunityReport {
    param([Parameter(Mandatory)]$Benchmark,[switch]$IncludeTweaks,[string[]]$KnownTweakIds=@())
    if($Benchmark.SchemaVersion -ne 5 -or $Benchmark.Incomplete -or -not $Benchmark.ComparisonConfig){throw 'Ein vollständiger Benchmark mit Schema 5 ist erforderlich.'}
    $cfg=$Benchmark.ComparisonConfig
    if($cfg.Method -ne 'tgf-benchmark-v5-aligned7-sleep300'){throw 'Unbekannte Benchmark-Methode.'}
    if([int]$cfg.CpuWorkers -lt 1 -or [int]$cfg.CpuWorkers -gt 64 -or [int]$cfg.Runs -notin @(1,3,5) -or $cfg.Warmup -isnot [bool]){throw 'Ungültige Benchmark-Konfiguration.'}
    if([string]$cfg.RAM -notmatch '^\s*(\d+(?:[.,]\d+)?)\s*GB\s*$'){throw 'Ungültige RAM-Angabe.'}
    $ram=[double]::Parse($Matches[1].Replace(',','.'),[Globalization.CultureInfo]::InvariantCulture)
    if($ram -le 0 -or $ram -gt 4096 -or [string]$cfg.OSBuild -notmatch '^\d{4,6}$'){throw 'Ungültige Hardwareangabe.'}
    $scores=[ordered]@{}; foreach($name in 'CPU','GPU','Disk','RAM','Latency') {
        $value=$Benchmark.Scores.$name; if($null -eq $value){throw "Messwert $name fehlt."}; $v=0.0
        if(-not [double]::TryParse([string]$value,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::InvariantCulture,[ref]$v) -or [double]::IsNaN($v) -or [double]::IsInfinity($v) -or $v -lt 0 -or $v -gt 1000){throw "Messwert $name ist ungültig."}; $scores[$name]=$v
    }
    $ids=@(); if($IncludeTweaks){$known=@{}; foreach($id in $KnownTweakIds){if($id -match '^TGF-[A-Z0-9-]{1,60}$'){$known[$id]=$true}}; $ids=@($Benchmark.AppliedTweaks | Where-Object { $_ -is [string] -and $known.ContainsKey($_) } | Sort-Object -Unique)}
    return [ordered]@{format='tgf-community-v1';cpuClass=(Get-TGFCommunityClass -Name $cfg.CPU -Kind CPU);gpuClass=(Get-TGFCommunityClass -Name $cfg.GPU -Kind GPU);ramGB=$ram;windowsBuild=[string]$cfg.OSBuild;cpuWorkers=[int]$cfg.CpuWorkers;method='tgf-benchmark-v5-aligned7-sleep300';runs=[int]$cfg.Runs;warmup=[bool]$cfg.Warmup;scores=$scores;tweaksShared=[bool]$IncludeTweaks;tweakIds=$ids}
}
function Test-TGFCommunityReport {
    param($Report)
    $allowed=@('format','cpuClass','gpuClass','ramGB','windowsBuild','cpuWorkers','method','runs','warmup','scores','tweaksShared','tweakIds','seriesId','phase')
    if(-not $Report -or @($Report.PSObject.Properties.Name | Where-Object {$_ -notin $allowed}).Count){throw 'Unbekanntes Feld im Community-Bericht.'}
    if($Report.format -cne 'tgf-community-v1' -or $Report.cpuClass -cnotmatch '^(AMD|Intel|Other|AMD Ryzen [3579] [1-9]000)$' -or $Report.gpuClass -cnotmatch '^(AMD|Intel|NVIDIA|Other|NVIDIA RTX (3000|4000|5000))$' -or $Report.method -cne 'tgf-benchmark-v5-aligned7-sleep300'){throw 'Unbekanntes Format oder nicht unterstützte Klassifizierung.'}
    if($Report.windowsBuild -isnot [string] -or $Report.windowsBuild -notmatch '^\d{4,6}$' -or $Report.warmup -isnot [bool]){throw 'Ungültige Konfiguration.'}
    if($Report.cpuWorkers -isnot [int] -and $Report.cpuWorkers -isnot [long]){throw 'Ungültige Worker-Zahl.'}; if($Report.cpuWorkers -lt 1 -or $Report.cpuWorkers -gt 64 -or $Report.runs -notin @(1,3,5)){throw 'Ungültige Laufzahl.'}
    if($Report.ramGB -isnot [valuetype] -or $Report.ramGB -le 0 -or $Report.ramGB -gt 4096){throw 'Ungültiger RAM-Wert.'}
    if(@($Report.scores.PSObject.Properties.Name | Where-Object {$_ -notin @('CPU','GPU','Disk','RAM','Latency')}).Count){throw 'Unbekannter Messwert.'}
    foreach($name in 'CPU','GPU','Disk','RAM','Latency'){ $v=$Report.scores.$name; if($v -isnot [valuetype] -or $v -is [bool] -or [double]::IsNaN([double]$v) -or [double]::IsInfinity([double]$v) -or $v -lt 0 -or $v -gt 1000){throw "Ungültiger Messwert $name."} }
    if($Report.tweaksShared -isnot [bool] -or (-not $Report.tweaksShared -and @($Report.tweakIds).Count -gt 0)){throw 'Ungültige Tweak-Freigabe.'}; if(@($Report.tweakIds).Count -gt 2000){throw 'Zu viele Tweak-IDs.'}; foreach($id in @($Report.tweakIds)){if($id -isnot [string] -or $id -cnotmatch '^TGF-[A-Z0-9-]{1,60}$'){throw 'Ungültige Tweak-ID.'}}
    if($Report.seriesId -or $Report.phase){if($Report.seriesId -notmatch '^[a-f0-9]{32}$' -or $Report.phase -cnotin @('Before','After')){throw 'Ungültige Vergleichsserie.'}}
    return $true
}
function Import-TGFCommunityReports {
    param([Parameter(Mandatory)][string[]]$JsonTexts)
    if($JsonTexts.Count -gt 1000){throw 'Höchstens 1000 Berichte auf einmal.'}
    $seen=@{}; $records=@(); $rejected=0; $duplicates=0
    foreach($json in $JsonTexts){try {
        if($json.Length -gt 262144){throw 'Bericht zu groß.'}; $r=$json | ConvertFrom-Json -ErrorAction Stop; [void](Test-TGFCommunityReport $r)
        $canonical=[ordered]@{}; foreach($key in @('format','cpuClass','gpuClass','ramGB','windowsBuild','cpuWorkers','method','runs','warmup','scores','tweaksShared','tweakIds','seriesId','phase')){if($null -ne $r.$key){$canonical[$key]=$r.$key}}; $canonical.scores=[ordered]@{CPU=$r.scores.CPU;GPU=$r.scores.GPU;Disk=$r.scores.Disk;RAM=$r.scores.RAM;Latency=$r.scores.Latency}; $canonical.tweakIds=@($r.tweakIds | Sort-Object -Unique); $bytes=[Text.Encoding]::UTF8.GetBytes(($canonical | ConvertTo-Json -Depth 8 -Compress)); $sha=[Security.Cryptography.SHA256]::Create();try{$digest=[BitConverter]::ToString($sha.ComputeHash($bytes))}finally{$sha.Dispose()}; if($seen.ContainsKey($digest)){$duplicates++;continue};$seen[$digest]=$true;$records+= $r
    }catch{$rejected++}}
    $groups=@{}; foreach($r in $records){$key=('{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}|{8}|{9}' -f $r.windowsBuild,$r.cpuClass,$r.gpuClass,$r.ramGB,$r.cpuWorkers,$r.method,$r.runs,$r.warmup,$r.tweaksShared,(@($r.tweakIds | Sort-Object) -join ','));if(-not $groups.ContainsKey($key)){$groups[$key]=[Collections.Generic.List[object]]::new()};$groups[$key].Add($r)}
    $cohorts=@(foreach($key in $groups.Keys){$items=$groups[$key];$medians=@{};foreach($name in 'CPU','GPU','Disk','RAM','Latency'){$vals=@($items | ForEach-Object {[double]$_.scores.$name} | Sort-Object);$n=$vals.Count;$medians[$name]=if($n%2){$vals[[int][math]::Floor($n/2)]}else{($vals[$n/2-1]+$vals[$n/2])/2}};[pscustomobject]@{Key=$key;Count=$items.Count;Medians=$medians}})
    return @{Records=$records;Cohorts=$cohorts;Accepted=$records.Count;Rejected=$rejected;Duplicates=$duplicates;Warning='Selbst gemeldete, ungeprüfte Daten. Hardwareklassen sind grob; verschiedene Geräte können zusammenfallen.'}
}
function New-TGFCommunityPair {
    param([Parameter(Mandatory)]$Before,[Parameter(Mandatory)]$After,[switch]$IncludeTweaks,[string[]]$KnownTweakIds=@())
    if($Before.Type -ne 'Before' -or $After.Type -ne 'After'){throw 'Vorher- und Nachher-Messung müssen als solche ausgewiesen sein.'}
    foreach($key in 'MachineKey','VolumeKey','CPU','GPU','RAM','OSBuild','Architecture','LogicalProcessors','CpuWorkers','TestVolume','Runs','Warmup','SkipGPU','Method','Scoring') {
        $a=$Before.ComparisonConfig.$key; $b=$After.ComparisonConfig.$key
        if($null -eq $a -or $null -eq $b -or [string]$a -cne [string]$b){throw "Messungen sind nicht vergleichbar ($key)."}
    }
    $beforeReport=ConvertTo-TGFCommunityReport -Benchmark $Before -IncludeTweaks:$IncludeTweaks -KnownTweakIds $KnownTweakIds
    $afterReport=ConvertTo-TGFCommunityReport -Benchmark $After -IncludeTweaks:$IncludeTweaks -KnownTweakIds $KnownTweakIds
    $id=[guid]::NewGuid().ToString('N'); $beforeReport.seriesId=$id; $beforeReport.phase='Before'; $afterReport.seriesId=$id; $afterReport.phase='After'
    return @($beforeReport,$afterReport)
}
function Get-TGFCommunityPairEffects {
    param([array]$Records)
    $effects=@(); foreach($group in @($Records | Where-Object {$_.seriesId} | Group-Object seriesId)) {
        $before=@($group.Group | Where-Object phase -eq 'Before'); $after=@($group.Group | Where-Object phase -eq 'After'); if($before.Count -ne 1 -or $after.Count -ne 1){continue}
        $a=$before[0];$b=$after[0];$compatible=$true
        foreach($key in 'cpuClass','gpuClass','ramGB','windowsBuild','cpuWorkers','method','runs','warmup'){if([string]$a.$key -cne [string]$b.$key){$compatible=$false;break}}
        if(-not $compatible){continue};$delta=@{};foreach($name in 'CPU','GPU','Disk','RAM','Latency'){$delta[$name]=[double]$b.scores.$name-[double]$a.scores.$name}
        $effects+=[pscustomobject]@{SeriesId=$group.Name;Delta=$delta;Warning='Selbst gemeldete Paarung; gleiche Hardware und Bedingungen sind nicht unabhängig überprüft.'}
    }; return $effects
}
function Get-TGFCommunityTweakEffects {
    param([array]$Records,[string[]]$KnownTweakIds=@())
    $pairs=@(Get-TGFCommunityPairEffects -Records $Records); $groups=@{}
    foreach($pair in $pairs){
        $members=@($Records | Where-Object {$_.seriesId -eq $pair.SeriesId}); $before=@($members | Where-Object phase -eq 'Before'); $after=@($members | Where-Object phase -eq 'After')
        if($before.Count -ne 1 -or $after.Count -ne 1 -or -not $before[0].tweaksShared -or -not $after[0].tweaksShared){continue}
        $a=$before[0];$b=$after[0];$new=@($b.tweakIds | Where-Object {$_ -notin @($a.tweakIds)} | Sort-Object -Unique)
        $removed=@($a.tweakIds | Where-Object {$_ -notin @($b.tweakIds)} | Sort-Object -Unique)
        foreach($id in $new){ if($id -cnotin $KnownTweakIds){continue}; $key=('{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}|{8}|{9}' -f $id,$a.windowsBuild,$a.cpuClass,$a.gpuClass,$a.ramGB,$a.cpuWorkers,$a.method,$a.runs,$a.warmup,(@($a.tweakIds | Sort-Object) -join ',')); if(-not $groups.ContainsKey($key)){$groups[$key]=[Collections.Generic.List[object]]::new()}; $groups[$key].Add([pscustomobject]@{Delta=$pair.Delta;OtherChanges=($new.Count+$removed.Count-1)}) }
    }
    foreach($key in $groups.Keys){$items=$groups[$key];$median=@{};foreach($name in 'CPU','GPU','Disk','RAM','Latency'){$vals=@($items | ForEach-Object {[double]$_.Delta[$name]} | Sort-Object);$n=$vals.Count;$median[$name]=if($n%2){$vals[[int][math]::Floor($n/2)]}else{($vals[$n/2-1]+$vals[$n/2])/2}};[pscustomobject]@{Key=$key;Count=$items.Count;MedianDelta=$median;MultipleChanges=@($items | Where-Object {$_.OtherChanges -gt 0}).Count;Warning='Zusammenhang, kein Kausalbeweis; selbst gemeldete Daten.'}}
}

# Library accepts only minimised records; a paired ID cannot have two differing phases.
function Merge-TGFCommunityLibrary {
    param([array]$Existing,[string[]]$JsonTexts)
    if(@($Existing).Count -gt 1000 -or @($JsonTexts).Count -gt 1000){throw 'Höchstens 1000 Berichte.'}
    $texts=@($Existing |ForEach-Object {ConvertTo-Json -InputObject $_ -Depth 8 -Compress}) + @($JsonTexts)
    if($texts.Count -gt 1000){throw 'Zusammen höchstens 1000 Berichte je Import.'}
    $unique=Import-TGFCommunityReports -JsonTexts $texts
    if($unique.Rejected){throw "$($unique.Rejected) ungültige Berichte. Bibliothek bleibt unverändert."}
    if($unique.Records.Count -gt 1000){throw 'Die Bibliothek unterstützt höchstens 1000 Berichte.'}
    $phases=@{}
    foreach($r in $unique.Records){
        if($r.seriesId){
            $key="$($r.seriesId)|$($r.phase)"
            if($phases.ContainsKey($key)){throw 'Eine Vergleichsserie enthält widersprüchliche Berichte für dieselbe Phase.'}
            $phases[$key]=$true
        }
    }
    return @{Records=@($unique.Records);Added=$unique.Accepted-@($Existing).Count;Duplicates=$unique.Duplicates}
}
function Get-TGFCommunitySingleEffects {
    param([array]$Records,[string[]]$KnownTweakIds=@())
    $groups=@{}
    foreach($pair in @(Get-TGFCommunityPairEffects -Records $Records)){
        $members=@($Records | Where-Object {$_.seriesId -eq $pair.SeriesId})
        $a=@($members|Where-Object phase -eq 'Before')[0];$b=@($members|Where-Object phase -eq 'After')[0]
        if(-not $a.tweaksShared -or -not $b.tweaksShared){continue}
        $new=@($b.tweakIds|Where-Object {$_ -notin @($a.tweakIds)}|Sort-Object -Unique)
        $removed=@($a.tweakIds|Where-Object {$_ -notin @($b.tweakIds)}|Sort-Object -Unique)
        if($new.Count -ne 1 -or $removed.Count -ne 0 -or $new[0] -cnotin $KnownTweakIds){continue}
        $base=@($a.tweakIds|Sort-Object) -join ','
        $key='{0}|Build {1}|{2}|{3}|RAM {4} GB|Threads {5}|{6}|Läufe {7}|Warmup {8}|Basis {9}' -f $new[0],$a.windowsBuild,$a.cpuClass,$a.gpuClass,$a.ramGB,$a.cpuWorkers,$a.method,$a.runs,$a.warmup,$base
        if(-not $groups.ContainsKey($key)){$groups[$key]=[Collections.Generic.List[object]]::new()}
        $groups[$key].Add($pair)
    }
    foreach($key in @($groups.Keys|Sort-Object)){
        $items=$groups[$key];$stats=@{}
        foreach($name in 'CPU','GPU','Disk','RAM','Latency'){
            $values=@($items|ForEach-Object {[double]$_.Delta[$name]}|Sort-Object);$n=$values.Count
            $median=if($n%2){$values[[int][math]::Floor($n/2)]}else{($values[$n/2-1]+$values[$n/2])/2}
            $stats[$name]=@{Median=$median;Min=$values[0];Max=$values[-1]}
        }
        [pscustomobject]@{Key=$key;Count=$items.Count;Stats=$stats;SeriesIds=@($items|ForEach-Object SeriesId);Note='Selbstangaben, eine neue bekannte Kennung, keine entfernten Kennungen. Weitere Änderungen sind nicht ausgeschlossen. Kein Kausalbeweis.'}
    }
}
function Get-TGFCommunityLibraryPath { Join-Path $env:LOCALAPPDATA 'TGF5\community-library-v1.json' }
function Read-TGFCommunityLibrary {
    param([string]$Path=(Get-TGFCommunityLibraryPath))
    if(-not (Test-Path -LiteralPath $Path -PathType Leaf)){return @()}
    $file=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($file.Length -gt 8MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Bibliothek.'}
    $data=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
    if($data.format -cne 'tgf-community-library-v1' -or $data.records -isnot [array] -or @($data.PSObject.Properties.Name|Where-Object {$_ -notin 'format','records'}).Count){throw 'Unbekanntes Bibliotheksformat.'}
    $texts=@($data.records|ForEach-Object {ConvertTo-Json -InputObject $_ -Depth 8 -Compress})
    $result=Merge-TGFCommunityLibrary -Existing @() -JsonTexts $texts
    if($result.Duplicates){throw 'Die Bibliothek enthält doppelte Datensätze.'}
    return $result.Records
}
function Save-TGFCommunityLibrary {
    param([string[]]$JsonTexts,[string]$Path=(Get-TGFCommunityLibraryPath))
    $mutex=[Threading.Mutex]::new($false,'Local\TGF5-CommunityLibrary')
    $held=$false
    try {
    try {$held=$mutex.WaitOne([TimeSpan]::FromSeconds(5))}catch [Threading.AbandonedMutexException] {$held=$true}
    if(-not $held){throw 'Die Bibliothek wird gerade verwendet.'}
    $parent=Split-Path -Parent $Path
    $existing=@(Read-TGFCommunityLibrary -Path $Path)
    $merged=Merge-TGFCommunityLibrary -Existing $existing -JsonTexts $JsonTexts
    if($merged.Added -eq 0){return $merged}
    $payload=[ordered]@{format='tgf-community-library-v1';records=@($merged.Records)}|ConvertTo-Json -Depth 10
    $bytes=[Text.UTF8Encoding]::new($true).GetBytes($payload)
    if($bytes.Length -gt 8MB){throw 'Bibliothek ist größer als 8 MiB.'}
    $null=New-Item -ItemType Directory -Path $parent -Force -ErrorAction Stop
    $temp="$Path.$([guid]::NewGuid().ToString('N')).tmp";$backup=$temp+'.old';$owned=$false
    try {
        $fs=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$owned=$true
        try{$fs.Write($bytes,0,$bytes.Length);$fs.Flush($true)}finally{$fs.Dispose()}
        if(Test-Path -LiteralPath $Path){[IO.File]::Replace($temp,$Path,$backup);if([IO.File]::Exists($backup)){[IO.File]::Delete($backup)}}
        else{[IO.File]::Move($temp,$Path)}
    }finally{if($owned -and [IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
    return $merged
    } finally {if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
