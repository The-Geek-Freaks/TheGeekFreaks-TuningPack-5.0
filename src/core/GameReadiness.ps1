#Requires -Version 5.1
function Get-TGFGameReadiness {
    [CmdletBinding()]
    param([ValidateRange(1,5)][int]$SampleSeconds=2)
    $rows=New-Object 'System.Collections.Generic.List[object]'
    function Add-GameCheck($title,$status,$value,$detail) { $rows.Add([pscustomobject]@{Section='Gaming';Title=$title;Status=$status;Value=[string]$value;Detail=[string]$detail}) }
    try {
        $computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        $logical=[int]$computer.NumberOfLogicalProcessors
        if ($logical -lt 1) { throw 'Gesamtzahl der logischen Prozessoren unbekannt.' }
        $before=@{}; foreach($p in @(Get-Process -ErrorAction Stop)) { try { if ($p.Id -le 0 -or $p.ProcessName -in @('Idle','System Idle Process') -or $null -eq $p.TotalProcessorTime -or $null -eq $p.WorkingSet64) { continue }; $before[$p.Id]=@{Ticks=$p.TotalProcessorTime.TotalSeconds;Start=$p.StartTime.ToUniversalTime().Ticks;Ram=$p.WorkingSet64} } catch {} }
        $watch=[Diagnostics.Stopwatch]::StartNew(); Start-Sleep -Seconds $SampleSeconds; $watch.Stop(); $elapsed=$watch.Elapsed.TotalSeconds
        $load=[Collections.Generic.List[object]]::new()
        foreach($p in @(Get-Process -ErrorAction Stop)) { try {
            if ($null -eq $p.TotalProcessorTime -or $null -eq $p.WorkingSet64 -or -not $before.ContainsKey($p.Id) -or $before[$p.Id].Start -ne $p.StartTime.ToUniversalTime().Ticks) { continue }
            $delta=$p.TotalProcessorTime.TotalSeconds-$before[$p.Id].Ticks
            if ($delta -ge 0) { $load.Add([pscustomobject]@{Name=$p.ProcessName;Cpu=[math]::Round(100*$delta/($elapsed*$logical),2);Ram=[math]::Round($p.WorkingSet64/1MB);RamDelta=[math]::Round(($p.WorkingSet64-$before[$p.Id].Ram)/1MB)}) }
        } catch {} }
        if (-not $load.Count) { throw 'Keine vergleichbaren Prozesse.' }
        $sum=($load | Measure-Object Cpu -Sum).Sum
        $top=@($load | Sort-Object Cpu -Descending | Select-Object -First 4)
        $desc=($top | ForEach-Object { "{0}: {1} % CPU / {2} MB RAM (Δ {3} MB)" -f $_.Name,$_.Cpu,$_.Ram,$_.RamDelta }) -join ' · '
        Add-GameCheck 'Hintergrundprozesse' 'Info' ("{0} % CPU erfasst" -f [math]::Round($sum,1)) ("Vergleich derselben Prozesse über etwa {0} Sekunden, bezogen auf {1} logische Prozessoren des Gesamtsystems. Der Leerlaufprozess und Prozesse mit fehlendem Zugriff oder anderer Startzeit fehlen. Größte Messwerte: {2}. RAM zeigt Arbeitssatz am Ende und dessen Änderung." -f $SampleSeconds,$logical,$desc)
    } catch { Add-GameCheck 'Hintergrundprozesse' 'Unknown' '' 'Prozesslast konnte nicht zuverlässig gemessen werden.' }
    try {
        $process=[Diagnostics.Process]::GetCurrentProcess()
        try { $mask=$process.ProcessorAffinity.ToInt64(); $bytes=[BitConverter]::GetBytes($mask); $allowed=0; foreach($byte in $bytes){for($bit=0;$bit -lt 8;$bit++){if(($byte -band (1 -shl $bit)) -ne 0){$allowed++}}} } finally { $process.Dispose() }
        if ($allowed -lt 1 -or $logical -lt 1) { throw 'Prozessorbindung unbekannt.' }
        if ($allowed -ne $logical) { Add-GameCheck 'Prozessorbindung von TGF' 'Info' ("{0} von {1} logischen Prozessoren" -f $allowed,$logical) 'Die aktuelle TGF-Prozessbindung kann die Messung beeinflussen. Bei mehreren Prozessorgruppen beschreibt die Maske nur die zugeordnete Gruppe. Es wurde nichts verändert.' }
    } catch { Add-GameCheck 'Prozessorbindung von TGF' 'Unknown' '' 'Die Prozessorbindung oder Gesamtzahl ist nicht eindeutig lesbar.' }
    try {
        $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        if ([double]$os.TotalVisibleMemorySize -le 0) { throw 'Keine RAM-Daten' }
        $gb=[math]::Round([double]$os.FreePhysicalMemory/1MB,1)
        Add-GameCheck 'Verfügbarer RAM' 'Info' ("{0} GB" -f $gb) 'Momentaufnahme inklusive wiederverwendbarem Cache. Für einen fairen Vergleich vor beiden Messungen prüfen.'
    } catch { Add-GameCheck 'Verfügbarer RAM' 'Unknown' '' 'Windows meldet keinen verfügbaren RAM.' }
    try {
        $engines=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop)
        if (-not $engines.Count) { throw 'Keine GPU-Zähler' }
        foreach($type in @('3D','VideoEncode')) {
            $matches=@($engines | Where-Object { $_.Name -match ('engtype_'+$type+'(?:_|$)') })
            if (-not $matches.Count) { Add-GameCheck ("GPU $type") 'Unknown' '' 'Windows stellt für diesen Engine-Typ keinen Zähler bereit.'; continue }
            $max=($matches | Measure-Object UtilizationPercentage -Maximum).Maximum
            if ($null -eq $max) { Add-GameCheck ("GPU $type") 'Unknown' '' 'GPU-Auslastung wurde nicht gemeldet.'; continue }
            Add-GameCheck ("GPU $type") 'Info' ("Höchster Engine-Zähler: {0} %" -f [math]::Round([double]$max,1)) 'Windows-GPU-Engine-Momentaufnahme. Nicht die gesamte GPU-Auslastung und keine sichere Zuordnung zum Spiel.'
        }
    } catch { foreach($type in @('3D','VideoEncode')) { Add-GameCheck ("GPU $type") 'Unknown' '' 'Windows-GPU-Engine-Zähler sind nicht verfügbar.' } }
    foreach($check in @(
        @{Title='Spielmodus';Path='HKCU:\Software\Microsoft\GameBar';Name='AutoGameModeEnabled';On='Aktiviert';Off='Deaktiviert'},
        @{Title='Windows-Aufzeichnung';Path='HKCU:\System\GameConfigStore';Name='GameDVR_Enabled';On='Aktiviert';Off='Deaktiviert'},
        @{Title='App-Aufzeichnung';Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR';Name='AppCaptureEnabled';On='Aktiviert';Off='Deaktiviert'},
        @{Title='Hintergrundaufnahme';Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR';Name='HistoricalCaptureEnabled';On='Aktiviert';Off='Deaktiviert'}
    )) {
        try {
            $item=Get-ItemProperty -LiteralPath $check.Path -ErrorAction Stop
            $property=$item.PSObject.Properties[$check.Name]
            if ($null -eq $property -or $property.Value -notin @(0,1)) { throw 'Kein eindeutiger Wert' }
            $value=if ([int]$property.Value -eq 1) {$check.On} else {$check.Off}
            Add-GameCheck $check.Title 'Info' $value 'Vom aktuellen Benutzer gespeicherter Windows-Wert. Richtlinien, Windows-Version oder Anwendung können das Verhalten beeinflussen.'
        } catch { Add-GameCheck $check.Title 'Unknown' '' 'Kein eindeutiger Benutzerwert verfügbar. In Windows-Gaming-Einstellungen prüfen.' }
    }
    try {
        $names=@(Get-Process -ErrorAction Stop | Select-Object -ExpandProperty ProcessName -Unique)
        $found=@($names | Where-Object { $_ -in @('GameBar','GameBarFTServer','Discord','NVIDIA Overlay','obs64','RTSS') })
        $value=if ($found.Count) { $found -join ', ' } else { 'Keine der geprüften Anwendungen erkannt' }
        Add-GameCheck 'Overlays und Aufnahme' 'Info' $value 'Nur laufende Prozesse geprüft. Ein laufender Prozess beweist kein aktives Overlay; andere Overlays bleiben möglicherweise unerkannt. Für Vergleiche dieselben Anwendungen offen lassen.'
    } catch { Add-GameCheck 'Overlays und Aufnahme' 'Unknown' '' 'Prozessliste nicht lesbar.' }
    return $rows.ToArray()
}
