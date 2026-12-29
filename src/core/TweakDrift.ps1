#Requires -Version 5.1
# Read-only classifier. Call from an isolated runspace after loading TweakEngine -ReadOnly.
if(!(Get-Command Test-TGFRegistryEqual -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
function Test-TGFDriftEqual {
 param($A,$B)
 if($null -eq $A -or $null -eq $B -or $A.Exists -isnot [bool] -or $B.Exists -isnot [bool]){throw 'Ungültiger Registry-Wert.'}
 if($A.Exists -ne $B.Exists){return $false}
 if(-not $A.Exists){return $true}
 if([string]::IsNullOrWhiteSpace([string]$A.Kind) -or [string]::IsNullOrWhiteSpace([string]$B.Kind) -or $null -eq $A.Value -or $null -eq $B.Value){throw 'Registry-Wert unvollständig.'}
 return Test-TGFRegistryEqual $A $B
}
function Compare-TGFDriftPlans {
 param([array]$Plan,[array]$Saved,[array]$Actual)
 if(-not $Plan.Count -or $Plan.Count -ne $Saved.Count -or $Plan.Count -ne $Actual.Count){throw 'Anzahl der Werte stimmt nicht überein.'}
 $target=0;$origin=0;$known=0
 for($i=0;$i -lt $Plan.Count;$i++){
  if($Plan[$i].Path -ine $Saved[$i].Path -or $Plan[$i].Name -ine $Saved[$i].Name -or $Plan[$i].Path -ine $Actual[$i].Path -or $Plan[$i].Name -ine $Actual[$i].Name){throw 'Sicherungsziel stimmt nicht mit dem Katalog überein.'}
  $t=Test-TGFDriftEqual $Plan[$i] $Actual[$i]
  $o=Test-TGFDriftEqual $Saved[$i] $Actual[$i]
  if($t){$target++};if($o){$origin++};if($t -or $o){$known++}
 }
 if($target -eq $Plan.Count){return 'Passend'}
 if($origin -eq $Plan.Count){return 'Ursprung'}
 if($known -eq $Plan.Count -and $target -gt 0 -and $origin -gt 0){return 'Teilweise'}
 return 'Anders'
}
function Assert-TGFDriftJournal {
 $path=$script:Config.JournalPath
 if(-not (Test-Path -LiteralPath $path -PathType Leaf)){return}
 $file=Get-Item -LiteralPath $path -ErrorAction Stop
 if(($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 20MB){throw 'Journal ist nicht lesbar oder zu groß.'}
 foreach($line in @(Get-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop)){
  if([string]::IsNullOrWhiteSpace($line)){continue}
  try{$record=$line|ConvertFrom-Json -ErrorAction Stop}catch{throw 'Journal beschädigt. Keine vollständige Prüfung möglich.'}
  if($record.Success -isnot [bool] -or $record.TweakId -isnot [string] -or $record.Action -notin 'Apply','Undo','Probe'){throw 'Journal unvollständig. Keine vollständige Prüfung möglich.'}
 }
}
function Get-TGFTweakDrift {
 Assert-TGFDriftJournal
 $catalog=@(Get-TGFTweakCatalog)
 $index=@{};foreach($t in $catalog){$index[$t.Id]=$t}
 $rows=@(foreach($id in @(Get-TGFAppliedTweaks)){
  $status='Ungeprüft';$name='Nicht im Katalog';$reason='Keine statisch unterstützte Registry-Änderung.'
  try{
   if($id -notmatch '^[A-Za-z0-9_-]+$' -or -not $index.ContainsKey($id)){throw 'Kennung nicht verfügbar.'}
   $t=$index[$id];$name=if($t.NameDE){$t.NameDE}else{$t.Name}
   $plan=@(Get-TGFRegistryPlan $t.ApplyCommand)
   if($plan.Count){
    $path=Join-Path $script:Config.BackupPath "$id.clixml"
    if(-not (Test-Path -LiteralPath $path -PathType Leaf)){$status='Sicherung fehlt';$reason='Der ursprüngliche Wert ist nicht gesichert.'}
    else{
     $file=Get-Item -LiteralPath $path -ErrorAction Stop
     if(($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 1MB){throw 'Ungültige Sicherungsdatei.'}
     $saved=@(Import-Clixml -LiteralPath $path -ErrorAction Stop)
     $saved=@(ConvertTo-TGFRegistrySnapshot -Id $id -Plan $plan -Saved $saved)
     if($saved.Count -ne $plan.Count){throw 'Sicherung passt nicht.'}
     for($i=0;$i -lt $plan.Count;$i++){
      if($saved[$i].Path -ine $plan[$i].Path -or $saved[$i].Name -ine $plan[$i].Name){throw 'Sicherung passt nicht.'}
     }
     $actual=@(foreach($target in $plan){Read-TGFRegistryValue $target})
     $status=Compare-TGFDriftPlans -Plan $plan -Saved $saved -Actual $actual
     $reason=switch($status){
      'Passend' {'Alle geprüften Werte entsprechen dem TGF-Ziel.'}
      'Ursprung' {'Alle geprüften Werte entsprechen dem gesicherten Ursprungszustand.'}
      'Teilweise' {'Ein Teil entspricht dem Ziel, ein Teil dem Ursprung.'}
      default {'Mindestens ein Wert entspricht weder Ziel noch Ursprung.'}
     }
    }
   }
  }catch{$status='Ungeprüft';$reason='Sicherung oder aktueller Zustand konnte nicht zuverlässig gelesen werden.'}
  [pscustomobject]@{Id=[string]$id;Name=[string]$name;Status=$status;Detail=$reason}
 })
 return @{Success=$true;Rows=$rows;Timestamp=(Get-Date).ToString('o');Note='Momentaufnahme. Ursache und Zeitpunkt einer Abweichung sind unbekannt.'}
}
function ConvertTo-TGFDriftExport {
 param([Parameter(Mandatory)]$Report)
 $allowed=@('Passend','Ursprung','Teilweise','Anders','Sicherung fehlt','Ungeprüft')
 $counts=[ordered]@{};foreach($state in $allowed){$counts[$state]=@($Report.Rows|Where-Object Status -eq $state).Count}
 [pscustomobject]@{Format='tgf-drift-v1';Timestamp=$Report.Timestamp;Counts=$counts;Note='Nur zusammengefasste Statuszahlen. Ursache und Zeitpunkt der Abweichung unbekannt.'}
}