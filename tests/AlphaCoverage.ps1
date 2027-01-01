#Requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory)][string]$MappingCsv,[string]$OutputCsv,[switch]$SelfTest)
$ErrorActionPreference='Stop'
function Get-AlphaCoverageRow {
 param($Row,$Index)
 $alpha=[string]$Row.'Kennung 5.0.3-alpha'; $id=[string]$Row.'Kennung 5.0'; $alt=[string]$Row.'Alternative 5.0'
 $item=$Index[$id]; $status='Nicht zugeordnet'; $reason='Aktuelle Kennung fehlt oder ist nicht eindeutig.'; $path=''
 if($item){
  $command=[string]$item.ApplyCommand
  if($item.Quality.Blocked){$status='Gesperrt';$reason=[string]$item.Quality.Reason}
  elseif(@(Get-TGFRegistryPlan $command).Count){$status='Registry-Pfad';$path='RegistryChanges';$reason='Statischer Registry-Plan erkannt; Anwendung und Rücknahme nicht geprüft.'}
  elseif(Get-TGFServicePlan $command){$status='Dienst-Pfad';$path='ServiceChanges';$reason='Statischer Dienst-Plan erkannt; Anwendung und Rücknahme nicht geprüft.'}
  elseif(Get-TGFTaskTargetPlan $command){$status='Aufgaben-Pfad';$path='TaskTargets';$reason='Statischer Aufgaben-Plan erkannt; Anwendung und Rücknahme nicht geprüft.'}
  elseif(Get-TGFPowerTargetPlan $command){$status='Energie-Pfad';$path='PowerTargets';$reason='Statischer Energie-Plan erkannt; Anwendung und Rücknahme nicht geprüft.'}
  elseif($command -match '^\s*Write-Host\b'){$status='Anleitung';$reason='Manuelle Anleitung; keine automatische Anwendung belegt.'}
  else{$status='Manuell prüfen';$reason='Kein unterstützter statischer Standardplan erkannt; Spezialpfad oder Vorschau gesondert prüfen.'}
 }
 [pscustomobject]@{AlphaID=$alpha;Datei=[string]$Row.Datei;AktuelleID=$id;AlternativeID=$alt;Status=$status;Pfad=$path;Grund=$reason;HistorischerNachweis='Kein restored am 28.12.2026';Win10=[string]$Row.'Win10 Pro · Grund';Win11=[string]$Row.'Win11 Pro · Grund';LTSC=[string]$Row.'Win11 LTSC · Grund'}
}
if($SelfTest){return}
$src=Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1') -ReadOnly
$rows=@(Import-Csv -LiteralPath $MappingCsv -Delimiter ';' -Encoding UTF8)
$required=@('Herkunft','Kennung 5.0.3-alpha','Kennung 5.0','VMs mit Änderung und Rücknahme am 28.12.2026')
if(!$rows.Count -or @($required|Where-Object {$_ -cnotin $rows[0].PSObject.Properties.Name}).Count){throw 'Abgleich-CSV fehlt oder hat unbekannte Spalten.'}
$index=@{}; foreach($item in @(Get-TGFTweakCatalog)){if($index.ContainsKey($item.Id)){throw "Doppelte aktuelle Kennung: $($item.Id)"};$index[$item.Id]=$item}
$selected=@($rows|Where-Object {$_.'Herkunft' -ceq '5.0.3-alpha' -and $_.'VMs mit Änderung und Rücknahme am 28.12.2026' -ceq '0'})
$result=@(foreach($row in $selected){Get-AlphaCoverageRow $row $index})
if($OutputCsv){if(Test-Path -LiteralPath $OutputCsv){throw 'Ausgabedatei existiert bereits.'};$result|Export-Csv -LiteralPath $OutputCsv -Delimiter ';' -NoTypeInformation -Encoding UTF8}
else{$result}
