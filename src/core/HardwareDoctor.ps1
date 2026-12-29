#Requires -Version 5.1
function ConvertFrom-TGFCpuSetBytes {
    param([byte[]]$Bytes)
    $sets=@(); $offset=0
    while ($offset + 8 -le $Bytes.Length) {
        $size=[BitConverter]::ToUInt32($Bytes,$offset); $type=[BitConverter]::ToUInt32($Bytes,$offset+4)
        if ($size -lt 8 -or $offset + $size -gt $Bytes.Length) { throw 'Ungültige CPU-Set-Daten.' }
        if ($type -eq 0 -and $size -ge 20) { $sets += [pscustomobject]@{Group=[BitConverter]::ToUInt16($Bytes,$offset+12); Logical=$Bytes[$offset+14]; Core=$Bytes[$offset+15]; Numa=$Bytes[$offset+17]; Efficiency=$Bytes[$offset+18]} }
        $offset += $size
    }
    return $sets
}
function Get-TGFWindowsCpuSets {
    if (-not ('TGF.CpuTopology' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF { public static class CpuTopology {
  [DllImport("kernel32.dll", SetLastError=true)]
  public static extern bool GetSystemCpuSetInformation(IntPtr buffer, uint size, out uint required, IntPtr process, uint flags);
} }
'@ -ErrorAction Stop
    }
    [uint32]$required=0
    $null=[TGF.CpuTopology]::GetSystemCpuSetInformation([IntPtr]::Zero,0,[ref]$required,[IntPtr]::Zero,0)
    if ($required -eq 0 -or $required -gt 16777216) { throw 'CPU-Set-Größe nicht verfügbar.' }
    $buffer=[Runtime.InteropServices.Marshal]::AllocHGlobal([int]$required)
    try {
        if (-not [TGF.CpuTopology]::GetSystemCpuSetInformation($buffer,$required,[ref]$required,[IntPtr]::Zero,0)) { throw 'CPU-Sets nicht verfügbar.' }
        $bytes=New-Object byte[] $required; [Runtime.InteropServices.Marshal]::Copy($buffer,$bytes,0,[int]$required)
        return @(ConvertFrom-TGFCpuSetBytes -Bytes $bytes)
    } finally { [Runtime.InteropServices.Marshal]::FreeHGlobal($buffer) }
}
function ConvertTo-TGFStorageHealth {
    param($Disk,$Counter)
    $name=if ($Disk.FriendlyName) { [string]$Disk.FriendlyName } else { 'Datenträger' }
    $values=New-Object 'System.Collections.Generic.List[string]'
    $notes=New-Object 'System.Collections.Generic.List[string]'
    $alerts=0
    if ($null -ne $Counter.Wear -and [double]$Counter.Wear -ge 0 -and [double]$Counter.Wear -le 100) { $values.Add("Verschleiß $($Counter.Wear) %") } else { $notes.Add('Verschleiß nicht verfügbar oder ungültig') }
    if ($null -ne $Counter.Temperature -and [double]$Counter.Temperature -ge -20 -and [double]$Counter.Temperature -le 150) { $values.Add("Temperatur $($Counter.Temperature) °C") } else { $notes.Add('Temperatur nicht verfügbar oder ungültig') }
    if ($null -ne $Counter.PowerOnHours -and [double]$Counter.PowerOnHours -ge 0) { $values.Add("Betriebsstunden $($Counter.PowerOnHours)") } else { $notes.Add('Betriebsstunden nicht verfügbar') }
    foreach($kind in @('Read','Write')) {
        $total=$Counter.("${kind}ErrorsTotal"); $uncorrected=$Counter.("${kind}ErrorsUncorrected")
        $label=if ($kind -eq 'Read') {'Lesen'} else {'Schreiben'}
        if ($null -ne $total -and $null -ne $uncorrected -and [double]$uncorrected -gt [double]$total) { $notes.Add("${label}: Fehlerzähler widersprüchlich"); continue }
        if ($null -ne $uncorrected -and [double]$uncorrected -ge 0) { $values.Add("$label nicht korrigiert: $uncorrected"); if([double]$uncorrected -gt 0){$alerts++} }
        elseif ($null -ne $total -and [double]$total -ge 0) { $values.Add("$label gesamt: $total"); $notes.Add("${label}: nicht korrigierte Fehler nicht gemeldet") }
        else { $notes.Add("${label}: Fehlerzähler nicht verfügbar") }
    }
    $status=if ($alerts) {'Check'} elseif ($values.Count) {'Info'} else {'Unknown'}
    $detail='Windows Storage Reliability Counter; Daten hängen von Laufwerk, Controller und Treiber ab. Verschleiß und Fehlerzähler sind keine vollständige SMART-Diagnose.'
    if ($notes.Count) { $detail += ' ' + ($notes -join '; ') + '.' }
    return [pscustomobject]@{Section='Speicher';Title='Zuverlässigkeitszähler';Status=$status;Value=("{0} · {1}" -f $name,($(if($values.Count){$values -join ' · '}else{'Keine Werte gemeldet'})));Detail=$detail}
}
function Get-TGFHardwareDoctor {
    [CmdletBinding()]
    param()
    $rows=New-Object 'System.Collections.Generic.List[object]'
    function Add-HardwareRow($section,$title,$status,$value,$detail) {
        $rows.Add([pscustomobject]@{Section=$section;Title=$title;Status=$status;Value=[string]$value;Detail=[string]$detail})
    }
    try {
        $processors=@(Get-CimInstance Win32_Processor -ErrorAction Stop)
        if (-not $processors.Count) { throw 'Keine CPU-Daten gemeldet.' }
        foreach($cpu in $processors) {
            Add-HardwareRow 'CPU' 'Prozessor' 'Info' ("{0} · {1} Kerne / {2} Threads" -f $cpu.Name,$cpu.NumberOfCores,$cpu.NumberOfLogicalProcessors) 'Von Windows gemeldete physische Kerne und logische Prozessoren.'
            Add-HardwareRow 'CPU' 'Takt' 'Info' ("{0} MHz aktuell · {1} MHz maximal" -f $cpu.CurrentClockSpeed,$cpu.MaxClockSpeed) 'CIM-Momentaufnahme. Der gemeldete Wert beweist keine Drosselung.'
        }
    } catch { Add-HardwareRow 'CPU' 'Prozessor' 'Unknown' '' 'CPU-Informationen sind nicht verfügbar.' }
    try {
        $sets=@(Get-TGFWindowsCpuSets)
        if (-not $sets.Count) { throw 'Keine CPU-Sets gemeldet.' }
        $nodes=@($sets | ForEach-Object { "{0}:{1}" -f $_.Group,$_.Numa } | Sort-Object -Unique).Count
        $classes=@($sets | Select-Object -ExpandProperty Efficiency -Unique | Sort-Object)
        $description=if ($classes.Count -gt 1) { "{0} Effizienzklassen" -f $classes.Count } else { 'Eine gemeldete Effizienzklasse' }
        Add-HardwareRow 'CPU' 'Hybrid- und NUMA-Topologie' 'Info' ("{0} CPU-Sets · {1} Gruppen/Knoten · {2}" -f $sets.Count,$nodes,$description) 'GetSystemCpuSetInformation meldet Effizienzklassen und NUMA-Knotennummern. Die Klassen selbst sind keine herstellerunabhängige P-/E-Kern-Zuordnung.'
    } catch { Add-HardwareRow 'CPU' 'Hybrid- und NUMA-Topologie' 'Unknown' '' 'Windows-CPU-Set-Daten sind nicht verfügbar.' }
    try {
        $memory=@(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
        if (-not $memory.Count) { throw 'Keine Module' }
        foreach($stick in $memory) {
            $speed=if ($stick.Speed) { "$($stick.Speed) MT/s" } else { 'unbekannt' }
            $configured=if ($stick.ConfiguredClockSpeed) { "$($stick.ConfiguredClockSpeed) MT/s" } else { 'unbekannt' }
            Add-HardwareRow 'RAM' 'Speichermodul' 'Info' ("{0} · {1} GB · gemeldet {2} · konfiguriert {3}" -f $stick.DeviceLocator,[math]::Round($stick.Capacity/1GB,1),$speed,$configured) 'Werte aus SMBIOS. XMP- oder EXPO-Profil und tatsächlich nutzbare Geschwindigkeit können abweichen.'
        }
    } catch { Add-HardwareRow 'RAM' 'Speichermodule' 'Unknown' '' 'Modul- oder Slotdaten sind nicht verfügbar.' }
    try {
        $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $visible=[double]$os.TotalVisibleMemorySize; $free=[double]$os.FreePhysicalMemory
        if ($visible -le 0) { throw 'Keine Speicherkapazität' }
        Add-HardwareRow 'RAM' 'Verfügbarer Speicher' 'Info' ("{0} GB von {1} GB" -f [math]::Round($free/1MB,1),[math]::Round($visible/1MB,1)) 'Momentaufnahme des verfügbaren physischen Speichers, inklusive wiederverwendbarem Cache.'
        $commit=Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop
        if ($commit.CommitLimit -gt 0) { Add-HardwareRow 'RAM' 'Commit-Auslastung' 'Info' ("{0} %" -f [math]::Round(100*[double]$commit.CommittedBytes/[double]$commit.CommitLimit,1)) 'Momentaufnahme aus committed bytes und commit limit. Ein hoher Wert allein belegt kein Problem.' }
        else { Add-HardwareRow 'RAM' 'Commit-Auslastung' 'Unknown' '' 'Commit-Grenze nicht verfügbar.' }
    } catch { Add-HardwareRow 'RAM' 'Speicherauslastung' 'Unknown' '' 'Speicher- oder Commit-Zähler nicht verfügbar.' }
    try {
        $files=@(Get-CimInstance Win32_PageFileUsage -ErrorAction Stop)
        if ($files.Count) { Add-HardwareRow 'RAM' 'Auslagerungsdateien' 'Info' ("{0} · {1} MB aktuell" -f $files.Count,(($files | Measure-Object CurrentUsage -Sum).Sum)) 'Summe der aktuellen Nutzung. Die Größe allein sagt nichts über Leistung aus.' }
        else { Add-HardwareRow 'RAM' 'Auslagerungsdateien' 'Unknown' '' 'Windows meldet keine Daten zu Auslagerungsdateien.' }
    } catch { Add-HardwareRow 'RAM' 'Auslagerungsdateien' 'Unknown' '' 'Informationen nicht verfügbar.' }
    try {
        $top=@(Get-Process -ErrorAction Stop | Sort-Object WorkingSet64 -Descending | Select-Object -First 3)
        if ($top.Count) { $text=($top | ForEach-Object { "{0}: {1} MB" -f $_.ProcessName,[math]::Round($_.WorkingSet64/1MB) }) -join ' · '; Add-HardwareRow 'RAM' 'Größte Arbeitssätze' 'Info' $text 'Drei aktuell größte Prozess-Arbeitssätze. Werte ändern sich laufend.' }
        else { throw 'Keine Prozesse' }
    } catch { Add-HardwareRow 'RAM' 'Größte Arbeitssätze' 'Unknown' '' 'Prozessdaten sind nicht verfügbar.' }
    try {
        $gpu=@(Get-CimInstance Win32_VideoController -ErrorAction Stop)
        if (-not $gpu.Count) { throw 'Keine Grafikdaten' }
        foreach($g in $gpu) {
            Add-HardwareRow 'GPU' 'Grafikgerät und Treiber' 'Info' ("{0} · Treiber {1}" -f $g.Name,$g.DriverVersion) 'Von Windows gemeldeter Grafiktreiber. Nicht jeder Adapter meldet alle Eigenschaften.'
            if ($g.CurrentRefreshRate -gt 1) { Add-HardwareRow 'GPU' 'Bildwiederholrate' 'Info' ("{0} Hz" -f $g.CurrentRefreshRate) 'Gemeldeter aktiver Grafikmodus. Bei mehreren Monitoren können Werte abweichen.' }
        }
        if (-not @($gpu | Where-Object { $_.CurrentRefreshRate -gt 1 }).Count) { Add-HardwareRow 'GPU' 'Bildwiederholrate' 'Unknown' '' 'Keine aktive Bildwiederholrate gemeldet.' }
    } catch { Add-HardwareRow 'GPU' 'Grafikgerät' 'Unknown' '' 'Grafikdaten nicht verfügbar.' }
    try {
        $gpuMemory=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory -ErrorAction Stop)
        if (-not $gpuMemory.Count) { throw 'Keine GPU-Speicherzähler' }
        foreach($m in $gpuMemory) { Add-HardwareRow 'GPU' 'GPU-Speichernutzung' 'Info' ("Dediziert {0} MB · geteilt {1} MB" -f [math]::Round($m.DedicatedUsage/1MB),[math]::Round($m.SharedUsage/1MB)) 'Windows-GPUAdapterMemory-Zähler. Die Zuordnung zu Gerätenamen wird hier nicht behauptet.' }
    } catch { Add-HardwareRow 'GPU' 'GPU-Speichernutzung' 'Unknown' '' 'Windows meldet keine GPU-Speicherzähler.' }
    try {
        $engines=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop | Where-Object { $_.UtilizationPercentage -gt 0 })
        if ($engines.Count) { $top=@($engines | Sort-Object UtilizationPercentage -Descending | Select-Object -First 3); foreach($engine in $top) { $kind=if ($engine.Name -match 'engtype_([^_]+)') { $Matches[1] } else { 'Engine' }; Add-HardwareRow 'GPU' 'Aktive GPU-Engine' 'Info' ("{0}: {1} %" -f $kind,$engine.UtilizationPercentage) 'Momentaufnahme eines Windows-GPU-Engine-Zählers, ohne eindeutige Gerätezuordnung.' } }
        else { Add-HardwareRow 'GPU' 'GPU-Engines' 'Info' 'Keine Auslastung gemeldet' 'Windows meldet keine Engine mit positiver Auslastung in dieser Momentaufnahme.' }
        $processEngines=@($engines | Where-Object { $_.Name -match '^pid_\d+_' } | Sort-Object UtilizationPercentage -Descending | Select-Object -First 5)
        foreach($engine in $processEngines) {
            if ($engine.Name -match '^pid_(\d+)_.*engtype_([^_]+)') {
                $processId=[int]$Matches[1]; $kind=$Matches[2]
                $process=Get-Process -Id $processId -ErrorAction SilentlyContinue
                $name=if($process){$process.ProcessName}else{'Prozess nicht mehr vorhanden'}
                Add-HardwareRow 'GPU' 'GPU-Nutzung je Prozess' 'Info' ("{0} · {1}: {2} %" -f $name,$kind,$engine.UtilizationPercentage) 'Momentaufnahme je GPU-Engine. Mehrere Einträge eines Prozesses sind möglich und werden nicht zu einer Gesamtlast addiert.'
            }
        }
    } catch { Add-HardwareRow 'GPU' 'GPU-Engines' 'Unknown' '' 'GPU-Engine-Leistungszähler sind nicht verfügbar.' }
    try {
        $smi=Get-Command nvidia-smi.exe -CommandType Application -ErrorAction Stop | Select-Object -First 1
        $lines=@(& $smi.Source '--query-gpu=index,name,memory.used,memory.total,temperature.gpu,pcie.link.gen.current,pcie.link.width.current,utilization.encoder' '--format=csv,noheader,nounits' 2>&1)
        if ($LASTEXITCODE -ne 0 -or -not $lines.Count) { throw 'nvidia-smi nicht verfügbar' }
        $read=0
        foreach($line in $lines) {
            $v=@($line -split ',\s*'); if ($v.Count -ne 8) { continue }; $read++
            Add-HardwareRow 'GPU' 'NVIDIA-Telemetrie' 'Info' ("{0} · VRAM {1}/{2} MB · {3} °C · PCIe Gen {4} x{5} · Encoder {6} %" -f $v[1],$v[2],$v[3],$v[4],$v[5],$v[6],$v[7]) 'Passive Momentaufnahme über nvidia-smi. N/A bedeutet, dass Treiber oder GPU den Wert nicht melden.'
        }
        if (-not $read) { throw 'Keine lesbaren GPU-Zeilen' }
    } catch { Add-HardwareRow 'GPU' 'NVIDIA-Telemetrie' 'Unknown' '' 'nvidia-smi ist nicht verfügbar oder meldet keine Werte.' }
    try {
        $disks=@(Get-PhysicalDisk -ErrorAction Stop)
        if (-not $disks.Count) { throw 'Keine Datenträger' }
        foreach($disk in $disks) { Add-HardwareRow 'Speicher' 'Physischer Datenträger' 'Info' ("{0} · {1} · {2} · {3}" -f $disk.FriendlyName,$disk.MediaType,$disk.BusType,$disk.HealthStatus) 'Von Windows Storage gemeldeter Zustand. Modell, Firmware und Gesundheitswerte hängen vom Treiber ab.' }
    } catch { Add-HardwareRow 'Speicher' 'Physische Datenträger' 'Unknown' '' 'Windows Storage liefert keine Datenträgerdaten.' }
    try {
        $firmware=@(Get-CimInstance Win32_DiskDrive -ErrorAction Stop)
        $known=@($firmware | Where-Object { $_.FirmwareRevision })
        if (-not $known.Count) { throw 'Keine Firmwaredaten' }
        foreach ($diskInfo in $known) { Add-HardwareRow 'Speicher' 'Laufwerksfirmware' 'Info' ("{0} · {1}" -f $diskInfo.Model,$diskInfo.FirmwareRevision) 'Firmwareversion laut Windows. USB-Adapter oder Treiber können die Anzeige verhindern.' }
    } catch { Add-HardwareRow 'Speicher' 'Laufwerksfirmware' 'Unknown' '' 'Keine Firmwareversion von Windows gemeldet.' }
    if ($disks.Count) {
        foreach($disk in $disks) {
            try {
                $counters=@($disk | Get-StorageReliabilityCounter -ErrorAction Stop)
                if ($counters.Count -ne 1) { throw 'Kein eindeutiger Zähler.' }
                $rows.Add((ConvertTo-TGFStorageHealth -Disk $disk -Counter $counters[0]))
            } catch { Add-HardwareRow 'Speicher' 'Zuverlässigkeitszähler' 'Unknown' ([string]$disk.FriendlyName) 'Keine eindeutigen Zähler verfügbar. Bei fehlenden Rechten die Kachel Hardware Doctor per Rechtsklick als Administrator öffnen. Manche Controller liefern keine Werte.' }
        }
    } else { Add-HardwareRow 'Speicher' 'Zuverlässigkeitszähler' 'Unknown' '' 'Keine Datenträgerdaten verfügbar.' }
    try {
        $trim=@(& fsutil.exe behavior query DisableDeleteNotify 2>&1)
        if ($LASTEXITCODE -ne 0) { throw 'TRIM-Abfrage fehlgeschlagen' }
        $joined=($trim -join ' ')
        $enabled=if ($joined -match '=\s*0') {'Für mindestens ein Dateisystem aktiviert'} elseif ($joined -match '=\s*1') {'Deaktiviert gemeldet'} else {'Nicht eindeutig lesbar'}
        Add-HardwareRow 'Speicher' 'TRIM-Konfiguration' 'Info' $enabled 'Windows-Dateisystemkonfiguration. Ein tatsächlicher TRIM-Durchlauf wird dadurch nicht nachgewiesen.'
    } catch { Add-HardwareRow 'Speicher' 'TRIM-Konfiguration' 'Unknown' '' 'TRIM-Konfiguration nicht verfügbar.' }
    try {
        $perf=@(Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -ErrorAction Stop | Where-Object { $_.Name -ne '_Total' })
        if (-not $perf.Count) { throw 'Keine Leistungszähler' }
        foreach($diskPerf in $perf) {
            if ([double]$diskPerf.DiskTransfersPersec -gt 0) { Add-HardwareRow 'Speicher' 'Datenträger-I/O-Latenz' 'Info' ("{0} · {1} ms" -f $diskPerf.Name,[math]::Round(1000*[double]$diskPerf.AvgDisksecPerTransfer,2)) 'Windows-Zähler AvgDisksecPerTransfer für laufende E/A. Kein Benchmark und keine Aussage bei Inaktivität.' }
            else { Add-HardwareRow 'Speicher' 'Datenträger-I/O-Latenz' 'Unknown' ([string]$diskPerf.Name) 'Keine E/A in der Messperiode gemeldet.' }
        }
    } catch { Add-HardwareRow 'Speicher' 'Datenträger-I/O-Latenz' 'Unknown' '' 'Windows-Datenträgerzähler nicht verfügbar.' }
    foreach($query in @(@{Log='System';Provider='Microsoft-Windows-WHEA-Logger';Title='WHEA-Ereignisse'},@{Log='System';Provider='Display';Title='Grafiktreiber-Ereignisse'})) {
        try {
            $events=@(Get-WinEvent -FilterHashtable @{LogName=$query.Log;ProviderName=$query.Provider;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 1000 -ErrorAction Stop)
            $recent=@($events | Where-Object { $_.TimeCreated -ge (Get-Date).AddDays(-7) }).Count
            Add-HardwareRow 'Ereignisse' $query.Title 'Info' ("7 Tage: {0} · 30 Tage: {1}" -f $recent,$events.Count) 'Bis zu 1.000 passende Ereignisse, keine automatische Fehlerursache. Ereignisanzeige für Einzelheiten verwenden.'
        } catch { if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') { Add-HardwareRow 'Ereignisse' $query.Title 'Info' '7 Tage: 0 · 30 Tage: 0' 'Keine passenden Einträge im abgefragten Protokoll.' } else { Add-HardwareRow 'Ereignisse' $query.Title 'Unknown' '' 'Ereignisprotokoll oder Anbieter nicht zugänglich.' } }
    }
    foreach($query in @(@{Log='System';Provider='Display';Id=4101;Title='GPU-Treiber-Neustarts'},@{Log='Application';Provider='Windows Error Reporting';Id=1001;Title='LiveKernelEvent-Berichte'})) {
        try {
            $events=@(Get-WinEvent -FilterHashtable @{LogName=$query.Log;ProviderName=$query.Provider;Id=$query.Id;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 1000 -ErrorAction Stop)
            if ($query.Title -eq 'LiveKernelEvent-Berichte') { $events=@($events | Where-Object { $_.Message -match 'LiveKernelEvent' }) }
            $recent=@($events | Where-Object { $_.TimeCreated -ge (Get-Date).AddDays(-7) }).Count
            Add-HardwareRow 'Ereignisse' $query.Title 'Info' ("7 Tage: {0} · 30 Tage: {1}" -f $recent,$events.Count) 'Bis zu 1.000 passende Ereignisse geprüft. Kein Ereignis beweist allein die Fehlerursache; ältere oder gelöschte Protokolle fehlen.'
        } catch { if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') { Add-HardwareRow 'Ereignisse' $query.Title 'Info' '7 Tage: 0 · 30 Tage: 0' 'Keine passenden Einträge im abgefragten Protokoll.' } else { Add-HardwareRow 'Ereignisse' $query.Title 'Unknown' '' 'Ereignisprotokoll oder Anbieter nicht zugänglich.' } }
    }
    try {
        $processorCounters=@(Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'" -OperationTimeoutSec 3 -ErrorAction Stop)
        if (-not $processorCounters.Count) { throw 'Keine Prozessormomentaufnahme.' }
        $cpuCounter=$processorCounters[0]
        Add-HardwareRow 'CPU' 'Windows-Prozessorzähler' 'Info' ("{0} MHz · {1} % der Maximalfrequenz · Leistungslimit {2} %" -f $cpuCounter.ProcessorFrequency,$cpuCounter.PercentofMaximumFrequency,$cpuCounter.PercentPerformanceLimit) 'Momentaufnahme der Windows-Prozessorzähler. Leistungsgrenze oder Frequenz erklären keine Ursache für Drosselung.'
    } catch { Add-HardwareRow 'CPU' 'Windows-Prozessorzähler' 'Unknown' '' 'Windows-Prozessorzähler nicht verfügbar.' }
    try {
        $arrays=@(Get-CimInstance Win32_PhysicalMemoryArray -OperationTimeoutSec 3 -ErrorAction Stop)
        if (-not $arrays.Count) { throw 'Keine Speicher-Arraydaten.' }
        $slots=($arrays | Measure-Object MemoryDevices -Sum).Sum
        if (-not $slots) { throw 'Keine Slotzahl gemeldet.' }
        Add-HardwareRow 'RAM' 'Speicher-Slots' 'Info' ("{0} Slots laut SMBIOS · {1} Module gemeldet" -f $slots,$memory.Count) 'SMBIOS-Daten können verlöteten Speicher oder virtuelle Geräte enthalten und sind nicht immer vollständig.'
        $capacities=@($memory | Where-Object { $_.Capacity -gt 0 } | Select-Object -ExpandProperty Capacity -Unique)
        if ($capacities.Count -gt 1) { Add-HardwareRow 'RAM' 'Modulkapazitäten' 'Info' 'Unterschiedliche Kapazitäten gemeldet' 'Windows meldet Speichermodule verschiedener Größe. Eine Leistungs- oder Kanalbewertung ist daraus allein nicht möglich.' }
        elseif ($capacities.Count -eq 1) { Add-HardwareRow 'RAM' 'Modulkapazitäten' 'Info' 'Gleiche gemeldete Kapazitäten' 'Gleiche Kapazitäten belegen weder Dual-Channel noch ein bestimmtes RAM-Profil.' }
        else { Add-HardwareRow 'RAM' 'Modulkapazitäten' 'Unknown' '' 'Keine Modulkapazitäten verfügbar.' }
    } catch { Add-HardwareRow 'RAM' 'Speicher-Slots und Modulkapazitäten' 'Unknown' '' 'Slot- oder Moduldaten sind nicht verfügbar.' }
    $sensorFound=$false
    foreach($provider in @(@{Namespace='root\LibreHardwareMonitor';Label='LibreHardwareMonitor'},@{Namespace='root\OpenHardwareMonitor';Label='Open Hardware Monitor'})) {
        try {
            $hardware=@(Get-CimInstance -Namespace $provider.Namespace -ClassName Hardware -OperationTimeoutSec 3 -ErrorAction Stop)
            $sensors=@(Get-CimInstance -Namespace $provider.Namespace -ClassName Sensor -OperationTimeoutSec 3 -ErrorAction Stop)
            foreach($sensor in $sensors) {
                if ($sensor.SensorType -notin @('Temperature','Power','Clock','Load') -or $null -eq $sensor.Value) { continue }
                $parent=$hardware | Where-Object { $_.Identifier -eq $sensor.Parent -and $_.HardwareType -match '^(CPU|GpuNvidia|GpuAti|GpuAmd|GpuIntel)$' } | Select-Object -First 1
                if (-not $parent) { continue }
                $section=if ($parent.HardwareType -eq 'CPU') {'CPU'} else {'GPU'}
                $unit=switch ($sensor.SensorType) { 'Temperature' {'°C'} 'Power' {'W'} 'Clock' {'MHz'} 'Load' {'%'} }
                Add-HardwareRow $section ("Sensor: {0}" -f $sensor.Name) 'Info' ("{0} {1}" -f [math]::Round([double]$sensor.Value,1),$unit) ("Quelle: {0} · Gerät: {1}. Sensorbezeichnung und Momentanwert stammen vom Anbieter." -f $provider.Label,$parent.Name)
                $sensorFound=$true
            }
        } catch { }
    }
    if (-not $sensorFound) { Add-HardwareRow 'CPU' 'Hardwaremonitor-Sensoren' 'Unknown' '' 'Keine passenden Sensoren von bereits laufendem LibreHardwareMonitor oder Open Hardware Monitor verfügbar. Es wird keine Software gestartet.' }
    return $rows.ToArray()
}
