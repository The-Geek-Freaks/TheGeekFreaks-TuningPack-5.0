#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\DisplayLab.ps1')
function Get-TGFDisplaySnapshot { @([pscustomobject]@{Adapter='GPU A';Monitors=@('Monitor A');Current='2560 × 1440 · 144 Hz · 32 Bit';Modes=@('2560 × 1440 · 144 Hz · 32 Bit','1920 × 1080 · 60 Hz · 32 Bit')},[pscustomobject]@{Adapter='GPU B';Monitors=@();Current=$null;Modes=@()}) }
function Get-TGFAdvancedColor { @([pscustomobject]@{Available=$true; Supported=$true; Enabled=$true; Bits=10; Monitor='Testmonitor';RefreshHz=59.94;DrrAvailable=$true;DrrEnabled=$true;HdrAvailable=$true;HdrMode=2},[pscustomobject]@{Available=$false;DrrAvailable=$false;HdrAvailable=$false}) }
function Get-Command { param($Name,$CommandType) throw 'simuliert' }
function Test-Path { param($LiteralPath) return $false }
$rows=@(Get-TGFDisplayLab)
if (@($rows | Where-Object Title -match '^(Ausgang|Verfügbare Modi) ').Count -ne 4) { throw 'Zwei Ausgänge müssen jeweils Modus und Modusliste zeigen.' }
if ((@($rows | Where-Object Title -eq 'Ausgang 1')[0]).Detail -notmatch 'GPU A') { throw 'Adapterzuordnung fehlt.' }
if ((@($rows | Where-Object Title -eq 'Verfügbare Modi 2')[0]).Status -ne 'Unknown') { throw 'Leere Modusliste muss unbekannt bleiben.' }
if ((@($rows | Where-Object Title -eq 'Resizable BAR')[0]).Status -ne 'Unknown') { throw 'Resizable BAR darf nicht geschätzt werden.' }
if ((@($rows | Where-Object Title -eq 'Erweiterte Farbe, Anzeigeweg 1')[0]).Value -ne 'Aktiviert') { throw 'Aktiver Farbmodus fehlt.' }
if ((@($rows | Where-Object Title -eq 'Bildwiederholrate, Anzeigeweg 1')[0]).Value -notmatch 'Testmonitor') { throw 'Bildwiederholrate oder Monitorname fehlt.' }
if ((@($rows | Where-Object Title -eq 'Dynamische Bildwiederholrate, Anzeigeweg 1')[0]).Value -ne 'Aktiv') { throw 'DRR-Flag wurde nicht übernommen.' }
if ((@($rows | Where-Object Title -eq 'HDR-Modus, Anzeigeweg 1')[0]).Value -ne 'HDR aktiv') { throw 'HDR-Modus wurde nicht übernommen.' }
if ((@($rows | Where-Object Title -eq 'HDR-Modus, Anzeigeweg 2')[0]).Status -ne 'Unknown') { throw 'Nicht unterstützte HDR-Abfrage muss unbekannt bleiben.' }
if ((@($rows | Where-Object Title -eq 'Erweiterte Farbe, Anzeigeweg 2')[0]).Status -ne 'Unknown') { throw 'Nicht unterstützte Farbabfrage muss unbekannt bleiben.' }
if (@($rows | Where-Object Section -eq 'Cache' | Where-Object Status -eq 'Unknown').Count -ne 3) { throw 'Fehlende Cachepfade müssen unbekannt bleiben.' }
function Get-TGFDisplaySnapshot { throw 'simuliert' }
if ((@(Get-TGFDisplayLab | Where-Object Title -eq 'Anzeigetopologie')[0]).Status -ne 'Unknown') { throw 'Fehlgeschlagene Topologie muss unbekannt bleiben.' }
Write-Output 'PASS: Adapterzuordnung, aktuelle und fehlende Modi, unbekannter Status und Cache-Fehler'
