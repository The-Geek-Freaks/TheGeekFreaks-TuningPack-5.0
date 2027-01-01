#Requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory)][string]$MappingCsv,[Parameter(Mandatory)][string]$ReportCsv)
$ErrorActionPreference='Stop'
if($env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest' -or $env:TGF_LAB_ROUNDTRIP -cne '1'){throw 'Nur TGF5-LAB / TGFTest mit TGF_LAB_ROUNDTRIP=1.'}
if(Test-Path -LiteralPath $ReportCsv){throw 'Bericht existiert bereits.'}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
$rows=@(Import-Csv -LiteralPath $MappingCsv -Delimiter ';' -Encoding UTF8|Where-Object {$_.Herkunft -ceq '5.0.3-alpha' -and $_.'VMs mit Änderung und Rücknahme am 28.12.2026' -ceq '0'})
if(!$rows.Count){throw 'Keine passenden Alpha-Zeilen.'}
$catalog=@{};foreach($item in @(Get-TGFTweakCatalog)){if($catalog.ContainsKey($item.Id)){throw 'Doppelte Katalogkennung.'};$catalog[$item.Id]=$item}
$run=[guid]::NewGuid().ToString('N');$root='HKCU:\Software\TGF5-AlphaSandbox-'+$run
$base=Join-Path $env:LOCALAPPDATA ('TGF5-AlphaSandbox-'+$run)
if((Test-Path -LiteralPath $root) -or (Test-Path -LiteralPath $base)){throw 'Testbereich existiert bereits.'}
[void][IO.Directory]::CreateDirectory($base);$script:Config.BackupPath=$base
$out=[Collections.Generic.List[object]]::new();$fatal=$false
try{
 [void](New-Item -Path $root -ErrorAction Stop)
 foreach($row in $rows){
  $id=[string]$row.'Kennung 5.0';$status='skipped';$reason='Kein statischer Registry-Einzel- oder Mehrfachplan.'
  try{
   $item=$catalog[$id];$source=@(if($item){Get-TGFRegistryPlan $item.ApplyCommand})
   if($source.Count){
    $plan=@(foreach($entry in $source){
     if($entry.Path -notmatch '^HK(CU|LM):\\[^\x00]+$'){throw 'Nicht unterstützter Registry-Pfad.'}
     $hive=$Matches[1];$suffix=$entry.Path.Substring(6)
     if($entry.Name -match '[\x00\\]' -or $entry.Exists -isnot [bool] -or ($entry.Exists -and $entry.Kind -cnotin 'DWord','String')){throw 'Nicht unterstütztes Registry-Ziel.'}
     if($suffix -match '(?:^|\\)\.\.?(?:\\|$)' -or $suffix.Contains(':')){throw 'Ungültiger Registry-Pfad.'}
     $mapped=$root+'\'+$hive+'\'+$suffix
     if(!$mapped.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Ziel außerhalb Testbereich.'}
     $copy=@{Path=$mapped;Name=[string]$entry.Name;Exists=$entry.Exists};if($entry.Exists){$copy.Kind=$entry.Kind;$copy.Value=$entry.Value};$copy
    })
    foreach($entry in $plan){[void](New-Item -Path $entry.Path -Force -ErrorAction Stop)}
    $before=@(foreach($entry in $plan){Read-TGFRegistryValue $entry})
    if(@($before|Where-Object {$_.Exists}).Count){throw 'Testwert war nicht leer.'}
    if(@($plan|Where-Object {$_.Exists}).Count -eq 0){$reason='Nur Löschziele; leerer Sandbox-Ausgangszustand.'}
    else{
     try{Invoke-TGFRegistryChange -Id $id -Plan $plan;if(!(Test-TGFRegistryPlan $plan)){throw 'Apply nicht bestätigt.'}}catch{$reason='Apply fehlgeschlagen: '+$_.Exception.Message;$status='failed'}
     $snapshot=Join-Path $base ($id+'.clixml')
     if(Test-Path -LiteralPath $snapshot){try{Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo}catch{$fatal=$true;$reason='Undo fehlgeschlagen: '+$_.Exception.Message;$status='failed'}}
     for($i=0;$i -lt $plan.Count;$i++){if(!(Test-TGFRegistryEqual (Read-TGFRegistryValue $plan[$i]) $before[$i])){$fatal=$true;$status='failed';$reason='Sandbox-Ausgangswert nicht wiederhergestellt.'}}
     if(Test-Path -LiteralPath $snapshot){$fatal=$true;$status='failed';$reason='Sandbox-Journal verblieben.'}
     if($status -ne 'failed'){$status='sandbox-restored';$reason='Umgeleiteter Plan angewendet und zurückgelesen; kein Live-Wirksamkeitsnachweis.'}
    }
   }
  }catch{$status='failed';$reason=$_.Exception.Message;$fatal=$true}
  $out.Add([pscustomobject]@{AlphaID=$row.'Kennung 5.0.3-alpha';AktuelleID=$id;Status=$status;Grund=$reason})
  if($fatal){break}
 }
}finally{
 if(!$fatal){
  if($root -notmatch '^HKCU:\\Software\\TGF5-AlphaSandbox-[a-f0-9]{32}$'){throw 'Ungültiger Bereinigungspfad.'}
  if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction Stop}
  if(Test-Path -LiteralPath $root){throw 'Sandbox nicht entfernt.'}
  if(@(Get-ChildItem -LiteralPath $base -Force).Count){throw 'Testjournal ist nicht leer und bleibt erhalten.'}
  Remove-Item -LiteralPath $base -Force -ErrorAction Stop
 }
}
$out|Export-Csv -LiteralPath $ReportCsv -Delimiter ';' -NoTypeInformation -Encoding UTF8
if($fatal){throw ('Abbruch; Sandbox und Journal erhalten: '+$root+' / '+$base)}
if(@($out | Where-Object Status -eq 'failed').Count -or !@($out | Where-Object Status -eq 'sandbox-restored').Count){throw 'Mindestens eine Sandbox-Prüfung fehlgeschlagen oder kein Erfolg belegt.'}
