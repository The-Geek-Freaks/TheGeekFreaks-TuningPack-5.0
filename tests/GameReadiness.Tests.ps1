#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\GameReadiness.ps1')
$script:step=0
function Start-Sleep { param($Seconds) $script:step++ }
function Get-Process { @([pscustomobject]@{Id=1;ProcessName='Testprozess';TotalProcessorTime=[TimeSpan]::FromSeconds($script:step);StartTime=[datetime]'2020-01-01';WorkingSet64=(100+$script:step)*1MB},[pscustomobject]@{Id=0;ProcessName='Idle';TotalProcessorTime=[TimeSpan]::FromSeconds(100*$script:step);StartTime=[datetime]'2020-01-01';WorkingSet64=1MB}) }
function Get-CimInstance { param($ClassName) if($ClassName -eq 'Win32_ComputerSystem'){return [pscustomobject]@{NumberOfLogicalProcessors=48}}; if($ClassName -eq 'Win32_OperatingSystem'){return [pscustomobject]@{TotalVisibleMemorySize=8MB;FreePhysicalMemory=2MB}}; if($ClassName -eq 'Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine'){return [pscustomobject]@{Name='pid_1_engtype_3D';UtilizationPercentage=23}}; throw 'Nicht verfügbar' }
function Get-ItemProperty { param($LiteralPath) throw 'Nicht verfügbar' }
$rows=@(Get-TGFGameReadiness -SampleSeconds 1)
if ((@($rows | Where-Object Title -eq 'Hintergrundprozesse')[0]).Detail -notmatch 'Δ 1 MB') { throw 'RAM-Differenz fehlt.' }
if ((@($rows | Where-Object Title -eq 'Hintergrundprozesse')[0]).Detail -notmatch '48 logische Prozessoren' -or (@($rows | Where-Object Title -eq 'Hintergrundprozesse')[0]).Detail -match 'Idle:') { throw 'Gesamtsystem oder Leerlaufprozess falsch berücksichtigt.' }
if ((@($rows | Where-Object Title -eq 'GPU 3D')[0]).Value -notmatch '23') { throw 'GPU-Wert fehlt.' }
if ((@($rows | Where-Object Title -eq 'GPU VideoEncode')[0]).Status -ne 'Unknown') { throw 'Fehlender GPU-Zähler darf nicht null sein.' }
if ((@($rows | Where-Object Title -eq 'Spielmodus')[0]).Status -ne 'Unknown') { throw 'Fehlender Registrywert darf nicht geraten werden.' }
if ((@($rows | Where-Object Title -eq 'App-Aufzeichnung')[0]).Status -ne 'Unknown' -or (@($rows | Where-Object Title -eq 'Hintergrundaufnahme')[0]).Status -ne 'Unknown') { throw 'Fehlende Aufnahme-Flags dürfen nicht geraten werden.' }
function Get-CimInstance { param($ClassName) throw 'Nicht verfügbar' }
$rows=@(Get-TGFGameReadiness -SampleSeconds 1)
if ((@($rows | Where-Object Title -eq 'GPU 3D')[0]).Status -ne 'Unknown') { throw 'GPU-Abfragefehler muss unbekannt bleiben.' }
Write-Output 'PASS: Prozessdifferenz, GPU-Messwert und fehlende Quellen'
