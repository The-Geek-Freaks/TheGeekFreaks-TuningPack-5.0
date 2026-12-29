#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\HardwareDoctor.ps1')
$disk=[pscustomobject]@{FriendlyName='Testlaufwerk'}
$counter=[pscustomobject]@{Wear=4;Temperature=32;PowerOnHours=100;ReadErrorsTotal=5;ReadErrorsUncorrected=1;WriteErrorsTotal=0;WriteErrorsUncorrected=0}
$health=ConvertTo-TGFStorageHealth -Disk $disk -Counter $counter
if ($health.Status -ne 'Check' -or $health.Value -notmatch 'Betriebsstunden 100' -or $health.Value -notmatch 'Lesen nicht korrigiert: 1') { throw 'Betriebsstunden oder Fehlerzustand fehlt.' }
$counter.ReadErrorsUncorrected=8
$health=ConvertTo-TGFStorageHealth -Disk $disk -Counter $counter
if ($health.Detail -notmatch 'widersprüchlich' -or $health.Status -eq 'Check') { throw 'Widersprüchliche Zähler wurden als gültig interpretiert.' }
$missing=[pscustomobject]@{Wear=$null;Temperature=$null;PowerOnHours=$null;ReadErrorsTotal=$null;ReadErrorsUncorrected=$null;WriteErrorsTotal=$null;WriteErrorsUncorrected=$null}
$health=ConvertTo-TGFStorageHealth -Disk $disk -Counter $missing
if ($health.Status -ne 'Unknown' -or $health.Detail -notmatch 'nicht verfügbar') { throw 'Fehlende Zähler müssen unbekannt bleiben.' }
$bytes=New-Object byte[] 40
$bytes[0]=20; $bytes[12]=1; $bytes[14]=2; $bytes[15]=3; $bytes[17]=4; $bytes[18]=5
$bytes[20]=20; $bytes[32]=2; $bytes[34]=3; $bytes[35]=4; $bytes[37]=6; $bytes[38]=7
$cpuSets=@(ConvertFrom-TGFCpuSetBytes -Bytes $bytes)
if ($cpuSets.Count -ne 2 -or $cpuSets[0].Group -ne 1 -or $cpuSets[0].Numa -ne 4 -or $cpuSets[1].Efficiency -ne 7) { throw 'CPU-Set-Daten falsch ausgewertet.' }
$invalid=New-Object byte[] 8; $invalid[0]=30
$rejected=$false
try { $null=ConvertFrom-TGFCpuSetBytes -Bytes $invalid } catch { $rejected=$true }
if (-not $rejected) { throw 'Beschädigte CPU-Set-Daten wurden akzeptiert.' }
function Get-TGFWindowsCpuSets { throw 'simuliert' }
function Get-CimInstance { param($ClassName) throw 'simuliert' }
function Get-Process { throw 'simuliert' }
function Get-PhysicalDisk { throw 'simuliert' }
function Get-StorageReliabilityCounter { process { throw 'simuliert' } }
function Get-WinEvent { param($FilterHashtable,$MaxEvents) throw 'simuliert' }
function fsutil.exe { $global:LASTEXITCODE=1 }
function Get-Command { param($Name,$CommandType) throw 'simuliert' }
$rows=@(Get-TGFHardwareDoctor)
if ($rows.Count -lt 10) { throw 'Fehlerhafte Quellen dürfen andere Bereiche nicht abbrechen.' }
foreach($row in $rows) {
    if ($row.Status -notin @('Info','OK','Check','Unknown')) { throw 'Ungültiger Status.' }
    foreach($name in @('Section','Title','Status','Value','Detail')) { if (-not $row.PSObject.Properties[$name]) { throw "Feld fehlt: $name" } }
    if ($row.Status -eq 'Unknown' -and [string]::IsNullOrWhiteSpace($row.Detail)) { throw 'Unbekannter Wert ohne Begründung.' }
}
if (@($rows | Where-Object Status -eq Unknown).Count -lt 10) { throw 'Nicht verfügbare Quellen müssen als unbekannt erscheinen.' }
function Get-CimInstance {
    param($ClassName,$Namespace,$OperationTimeoutSec,$Filter)
    if ($Namespace -eq 'root\LibreHardwareMonitor' -and $ClassName -eq 'Hardware') { return [pscustomobject]@{Identifier='/cpu/0';HardwareType='CPU';Name='Test CPU'} }
    if ($Namespace -eq 'root\LibreHardwareMonitor' -and $ClassName -eq 'Sensor') { return [pscustomobject]@{Parent='/cpu/0';SensorType='Temperature';Name='CPU Package';Value=42.5} }
    throw 'simuliert'
}
$rows=@(Get-TGFHardwareDoctor)
$sensor=@($rows | Where-Object Title -eq 'Sensor: CPU Package')
if ($sensor.Count -ne 1 -or $sensor[0].Value -notmatch '^42[.,]5 °C$' -or $sensor[0].Detail -notmatch 'LibreHardwareMonitor') { throw 'Sensorquelle oder Wert wurde falsch übernommen.' }
Write-Output 'PASS: unabhängige Fehler, strukturierte Ergebnisse und unbekannte Werte'
