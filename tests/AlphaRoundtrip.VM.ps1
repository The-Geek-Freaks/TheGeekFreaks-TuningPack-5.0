#Requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory)][string]$MappingCsv,[Parameter(Mandatory)][string]$ReportCsv)
$ErrorActionPreference='Stop'
if($env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest' -or $env:TGF_LAB_ROUNDTRIP -cne '1'){throw 'Nur TGF5-LAB / TGFTest mit TGF_LAB_ROUNDTRIP=1.'}
if(Test-Path -LiteralPath $ReportCsv){throw 'Bericht existiert bereits.'}
$allowed=@{'TGF-ACC-014'=@{Path='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced';Name='HideIcons';Kind='DWord';Value=0;Alternate=1};'TGF-HCK-020'=@{Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced';Name='SeparateProcess';Kind='DWord';Value=1;Alternate=0};'TGF-TBR-006'=@{Path='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Advanced';Name='ShowCortanaButton';Kind='DWord';Value=0;Alternate=1};'TGF-INP-013'=@{Path='HKCU:\Control Panel\Desktop';Name='WheelScrollLines';Kind='String';Value='3';Alternate='2'};'TGF-VIS-014'=@{Path='HKCU:\Control Panel\Desktop';Name='DragFullWindows';Kind='String';Value='1';Alternate='0'}}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
$rows=@(Import-Csv -LiteralPath $MappingCsv -Delimiter ';' -Encoding UTF8|Where-Object {$_.Herkunft -ceq '5.0.3-alpha' -and $_.'VMs mit Änderung und Rücknahme am 28.12.2026' -ceq '0'})
$catalog=@{};foreach($item in @(Get-TGFTweakCatalog)){$catalog[$item.Id]=$item}
$base=Join-Path $env:LOCALAPPDATA ('TGF5-AlphaRoundtrip-'+[guid]::NewGuid().ToString('N'))
if(Test-Path -LiteralPath $base){throw 'Testjournal existiert bereits; erst manuell prüfen.'}
[void][IO.Directory]::CreateDirectory($base)
$presetBase=Join-Path $base 'preset';$targetBase=Join-Path $base 'target'
[void][IO.Directory]::CreateDirectory($presetBase);[void][IO.Directory]::CreateDirectory($targetBase)
$script:Config.BackupPath=$targetBase
$out=[Collections.Generic.List[object]]::new()
foreach($row in $rows){
 $id=[string]$row.'Kennung 5.0';$status='skipped';$reason='Nicht in der engen HKCU-Testfreigabe.';$fatal=$false
 try{
  if($allowed.ContainsKey($id)){
   $item=$catalog[$id];if(!$item -or $item.Quality.Blocked){throw 'Katalogeintrag fehlt oder ist gesperrt.'}
   $plan=@(Get-TGFRegistryPlan $item.ApplyCommand);$target=$allowed[$id]
   if($plan.Count -ne 1 -or $plan[0].Path -cne $target.Path -or $plan[0].Name -cne $target.Name -or !$plan[0].Exists -or $plan[0].Kind -cne $target.Kind -or $plan[0].Value -cne $target.Value){throw 'Zielplan weicht von Testfreigabe ab.'}
   $before=Read-TGFRegistryValue $plan[0]
   . {
    $presetId=$id+'-PRESET';$preset=@{Path=$target.Path;Name=$target.Name;Kind=$target.Kind;Value=$target.Alternate;Exists=$true};$presetUsed=$false
    if(Test-TGFRegistryEqual $before $plan[0]){
     try{$script:Config.BackupPath=$presetBase;Invoke-TGFRegistryChange -Id $presetId -Plan @($preset);$presetUsed=$true}catch{throw ('Testvorgabe fehlgeschlagen; Journal prüfen: '+$_.Exception.Message)}finally{$script:Config.BackupPath=$targetBase}
     if(!(Test-TGFRegistryPlan @($preset))){throw 'Testvorgabe nicht bestätigt; Journal bleibt erhalten.'}
    }
    $failure=$null
    try{Invoke-TGFRegistryChange -Id $id -Plan $plan;if(!(Test-TGFRegistryPlan $plan)){throw 'Anwendung nicht bestätigt.'}}catch{$failure=$_.Exception.Message}
    $journal=Join-Path $targetBase ($id+'.clixml');$presetJournal=Join-Path $presetBase ($presetId+'.clixml')
    if(Test-Path -LiteralPath $journal){try{Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo}catch{$failure='Rücknahme fehlgeschlagen: '+$_.Exception.Message;$fatal=$true}}
    if($presetUsed -and !$fatal){try{$script:Config.BackupPath=$presetBase;Invoke-TGFRegistryChange -Id $presetId -Plan @($preset) -Undo}catch{$failure='Testvorgabe nicht zurückgenommen: '+$_.Exception.Message;$fatal=$true}finally{$script:Config.BackupPath=$targetBase}}
    $after=Read-TGFRegistryValue $plan[0]
    if(!(Test-TGFRegistryEqual $before $after) -or (Test-Path -LiteralPath $journal) -or (Test-Path -LiteralPath $presetJournal)){$failure='Ursprung oder Journal nicht wiederhergestellt.';$fatal=$true}
    if($failure){$status='failed';$reason=$failure}else{$status='restored';$reason='Änderung und Ursprung durch Readback bestätigt.'}
   }
  }
 }catch{$status='failed';$reason=$_.Exception.Message;$fatal=$true}
 $out.Add([pscustomobject]@{AlphaID=$row.'Kennung 5.0.3-alpha';AktuelleID=$id;Status=$status;Grund=$reason})
 if($fatal){break}
}
$out|Export-Csv -LiteralPath $ReportCsv -Delimiter ';' -NoTypeInformation -Encoding UTF8
if($fatal){throw 'Abbruch: Ergebnis und Testjournal prüfen.'}
$restored=@($out | Where-Object Status -eq 'restored' | ForEach-Object AktuelleID | Sort-Object -Unique)
if($restored.Count -ne $allowed.Count -or @($allowed.Keys | Where-Object {$_ -cnotin $restored}).Count){throw 'Nicht alle freigegebenen Ziele wurden erfolgreich geprüft.'}
