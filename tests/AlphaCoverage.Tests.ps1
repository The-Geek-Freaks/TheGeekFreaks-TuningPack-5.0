#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'AlphaCoverage.ps1') -MappingCsv 'unused' -SelfTest
function Get-TGFRegistryPlan($c){if($c -eq 'reg'){@{Path='HKCU:\X'}}}
function Get-TGFServicePlan($c){$c -eq 'service'}
function Get-TGFTaskTargetPlan($c){$c -eq 'task'}
function Get-TGFPowerTargetPlan($c){$c -eq 'power'}
$row=[pscustomobject]@{'Kennung 5.0.3-alpha'='OLD';'Kennung 5.0'='NEW';'Alternative 5.0'='ALT';Datei='a.json'}
foreach($case in @(@('reg','Registry-Pfad'),@('service','Dienst-Pfad'),@('task','Aufgaben-Pfad'),@('power','Energie-Pfad'),@('Write-Host hi','Anleitung'),@('unknown','Manuell prüfen'))){
 $index=@{NEW=[pscustomobject]@{Id='NEW';ApplyCommand=$case[0];Quality=[pscustomobject]@{Blocked=$false;Reason=''}}};$r=Get-AlphaCoverageRow $row $index
 if($r.Status -cne $case[1] -or $r.AlternativeID -cne 'ALT'){throw "Wrong classification: $($case[0])"}
}
$index.NEW.Quality.Blocked=$true;$index.NEW.Quality.Reason='blocked';if((Get-AlphaCoverageRow $row $index).Status -cne 'Gesperrt'){throw 'Blocked path lost'}
if((Get-AlphaCoverageRow $row @{}).Status -cne 'Nicht zugeordnet'){throw 'Missing ID lost'}
'PASS synthetic classifications; no Windows operations'
