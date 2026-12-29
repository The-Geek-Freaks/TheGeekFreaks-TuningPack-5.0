#Requires -Version 5.1
# Exact package identities from the WinUtil 26.12.13 catalog. No imported commands.
function Get-TGFParityAppxDefinitions {
 $path=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\parity-appx.json'
 $file=Get-Item -LiteralPath $path -ErrorAction Stop
 if($file.Length -gt 262144 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Paketkatalog.'}
 $text=[IO.File]::ReadAllText($path,[Text.UTF8Encoding]::new($false,$true)).Replace([string][char]13,'')
 $sha=[Security.Cryptography.SHA256]::Create()
 try{$digest=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))).Replace('-','')}finally{$sha.Dispose()}
 if($digest -cne 'A393A8F3DE879AE5D6D3DFF611B84724AE7AF08BA08D20AE6A3E54A9CD8CE0F4'){throw 'Aktionsdaten stimmen nicht mit der geprüften Version überein.'}
 $data=ConvertFrom-Json -InputObject $text -ErrorAction Stop
 if($data.format -cne 'tgf-parity-appx-v1' -or $data.source -cne 'ChrisTitusTech/winutil 26.12.13' -or $data.entries.Count -ne 34){throw 'Unbekannte Katalogversion.'}
 $keys=@{};$ids=@{}
 foreach($e in $data.entries){
  if($e.key -cnotmatch '\AWPFAppx[A-Za-z0-9._+-]{1,140}\z' -or $e.id -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9._-]{0,148}\z' -or $e.publisher -cnotin @('8wekyb3d8bbwe','yxz26nhyzhsrt','cw5n1h2txyewy') -or $keys.ContainsKey($e.key) -or $ids.ContainsKey($e.id)){throw 'Ungültige Paketdefinition.'}
  $expectedPublisher=if($e.id -ceq 'Clipchamp.Clipchamp'){'yxz26nhyzhsrt'}elseif($e.id -ceq 'MicrosoftWindows.CrossDevice'){'cw5n1h2txyewy'}else{'8wekyb3d8bbwe'}
  if($e.publisher -cne $expectedPublisher){throw 'Ungültiger Herausgeber.'}
  $keys[$e.key]=$true;$ids[$e.id]=$true
 }
 return $data.entries
}
function Get-TGFParityAppx {
 foreach($e in @(Get-TGFParityAppxDefinitions)){
  [pscustomobject]@{
   Key=$e.key;Title=$e.name
   Description=("Paket {0}. Aktuelles Konto, alle Konten oder Bereitstellung separat wählen. App-Daten können verloren gehen, die Inventarsicherung enthält keine App-Daten. Windows prüft Entfernbarkeit, Herausgeber, Signatur und bekannte Abhängigkeiten. WinUtil kann Zusatzaktionen enthalten." -f $e.id) + $(if($e.critical){' Diese App kann Windows-, Konto- oder Spielfunktionen beeinträchtigen.'}else{''})
   CanUndo=$false;Risk='Hoch';Options=@('Aktuelles Konto','Alle Konten','Bereitstellung')
  }
 }
}
function Get-TGFParityRegistered {
 param([ValidateSet('Aktuelles Konto','Alle Konten','Bereitstellung')][string]$Scope)
 if($Scope -eq 'Aktuelles Konto') { return @(Get-AppxPackage -PackageTypeFilter Main,Bundle,Framework,Resource -ErrorAction Stop) }
 return @(Get-AppxPackage -AllUsers -PackageTypeFilter Main,Bundle,Framework,Resource -ErrorAction Stop)
}
function Get-TGFParityProvisioned { @(Get-AppxProvisionedPackage -Online -ErrorAction Stop) }
function Test-TGFParityRegistered {
 param($Entry,[array]$All)
 $same=@($All|Where-Object {$_.Name -ceq $Entry.id})
 $found=@($same|Where-Object {-not $_.IsResourcePackage})
 foreach($p in $found){
  foreach($field in 'Name','PublisherId','IsFramework','IsResourcePackage','NonRemovable','SignatureKind','PackageFullName','Version','Dependencies'){
   if($null -eq $p.PSObject.Properties[$field]){throw "Paketmetadatum fehlt: $field"}
  }
  $pattern='\A'+[regex]::Escape($Entry.id)+'_\d+\.\d+\.\d+\.\d+_(?:neutral|x64|x86|arm|arm64)_~?_'+[regex]::Escape($Entry.publisher)+'\z'
  if($p.PublisherId -cne $Entry.publisher){throw "Paketprüfung $($Entry.id): Herausgeber-ID stimmt nicht mit dem Katalog überein."}
  if($p.IsFramework -or $p.IsResourcePackage){throw "Paketprüfung $($Entry.id): Framework oder Ressourcenpaket wird geschützt."}
  if($p.NonRemovable){throw "Paketprüfung $($Entry.id): Windows kennzeichnet das Paket als nicht entfernbar."}
  if([string]$p.SignatureKind -cnotin @('Store','System')){throw "Paketprüfung $($Entry.id): Windows meldet keinen unterstützten Store- oder System-Signaturtyp."}
  if($p.PackageFullName -cnotmatch $pattern){throw "Paketprüfung $($Entry.id): Vollständiger Paketname entspricht nicht dem erwarteten Identitätsformat."}
 }
 if(!$found.Count){return @()}
 foreach($other in $All){
  if($other.Name -ceq $Entry.id){continue}
  if($null -eq $other.PSObject.Properties['Dependencies']){throw 'Abhängigkeiten des Paketinventars sind nicht vollständig lesbar.'}
  if(@($other.Dependencies|Where-Object {$_.PackageFullName -in @($same|ForEach-Object PackageFullName)}).Count){throw "Ein anderes registriertes Paket hängt von $($Entry.id) ab."}
 }
 $targets=if(@($found|Where-Object IsBundle).Count){@($found|Where-Object IsBundle)}else{$found}
 return @($targets|Sort-Object PackageFullName -Unique)
}
function Get-TGFParityAppxPlan {
 param($Entry,[ValidateSet('Aktuelles Konto','Alle Konten','Bereitstellung')][string]$Scope)
 $all=@(Get-TGFParityRegistered -Scope $Scope)
 if(!$all.Count){throw 'Paketinventar leer oder nicht lesbar.'}
 $registered=@(Test-TGFParityRegistered -Entry $Entry -All $all)
 $targets=@()
 if($Scope -eq 'Bereitstellung'){
  $provisioned=@(Get-TGFParityProvisioned|Where-Object {$_.DisplayName -ceq $Entry.id})
  foreach($p in $provisioned){
   foreach($field in 'DisplayName','PackageName','Version'){if($null -eq $p.PSObject.Properties[$field]){throw "Bereitstellungsmetadatum fehlt: $field"}}
   $pattern='\A'+[regex]::Escape($Entry.id)+'_[A-Za-z0-9._~-]+_'+[regex]::Escape($Entry.publisher)+'\z'
   if($p.PackageName -cnotmatch $pattern){throw 'Bereitgestellte Paketidentität nicht bestätigt.'}
   $evidence=@($registered|Where-Object {[string]$_.Version -ceq [string]$p.Version})
   if(!$evidence.Count){throw 'Keine passende registrierte Version mit bestätigter Signatur und Herausgeber gefunden.'}
   $targets+= [string]$p.PackageName
  }
 }else{$targets=@($registered|ForEach-Object PackageFullName)}
 return @{Entry=$Entry;Scope=$Scope;Targets=@($targets|Sort-Object -Unique)}
}
function Save-TGFParityAppxReceipt {
 param($Plan)
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5\appx-parity-inventory'
 [void][IO.Directory]::CreateDirectory($dir)
 $path=Join-Path $dir ('Appx-'+[guid]::NewGuid().ToString('N')+'.json')
 $record=[ordered]@{Version=1;Captured=(Get-Date).ToString('o');Key=$Plan.Entry.key;Name=$Plan.Entry.id;Scope=$Plan.Scope;Packages=@($Plan.Targets);Note='Nur Paketkennungen. App-Daten und automatische Wiederherstellung sind nicht enthalten.'}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Depth 5))
 $f=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
 return $path
}
function Invoke-TGFParityAppx {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Key,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Option='',[switch]$Confirmed)
 $changed=$false;$receipt=$null;$removed=0
 try{
  if($Option -eq ''){$Option='Aktuelles Konto'}
  if($Option -cnotin @('Aktuelles Konto','Alle Konten','Bereitstellung')){throw 'Bitte einen unterstützten Bereich wählen.'}
  $defs=@(Get-TGFParityAppxDefinitions|Where-Object {$_.key -ceq $Key})
  if($defs.Count -ne 1){throw 'Unbekannte Paketaktion.'};$entry=$defs[0]
  if($Action -eq 'Undo'){throw 'Eine automatische Rücknahme ist nicht verfügbar. Store oder eine bestehende Systemsicherung verwenden.'}
  if($Action -eq 'Apply' -and -not $Confirmed){throw 'Bestätigung erforderlich.'}
  if($Action -eq 'Apply'){Assert-TGFWriteAccess}
  $mutex=[Threading.Mutex]::new($false,'Local\TGF5-AppxManager');$held=$false
  try{
   try{$held=$mutex.WaitOne([TimeSpan]::FromSeconds(5))}catch [Threading.AbandonedMutexException]{$held=$true}
   if(!$held){throw 'Eine andere App-Verwaltung läuft.'}
   $plan=Get-TGFParityAppxPlan -Entry $entry -Scope $Option
   $risk=if($Option -eq 'Bereitstellung'){' Entfernt die Bereitstellung für zukünftige Konten. Bereits registrierte Pakete und App-Daten werden separat behandelt. Für andere bereitgestellte Pakete sind Abhängigkeiten nicht vollständig prüfbar.'}elseif($Option -eq 'Alle Konten'){' Betrifft alle Benutzerkonten. App-Daten können verloren gehen.'}else{' Betrifft das aktuelle Konto. App-Daten können verloren gehen.'}
   if($Action -eq 'Preview'){
    $names=if($plan.Targets.Count){$plan.Targets -join ', '}else{'Keine passenden Pakete gefunden.'}
    return [pscustomobject]@{Success=$true;Message=("Vorschau $($entry.name) · $Option · $($plan.Targets.Count) Paket(e). $names.$risk Inventar ist keine Sicherung der App-Daten. WinUtil-Zusatzaktionen werden nicht übernommen.");Changed=$false;CanApply=($plan.Targets.Count -gt 0)}
   }
   if(!$plan.Targets.Count){return [pscustomobject]@{Success=$true;Message="Keine passende Paketinstallation für $Option vorhanden. Nichts geändert.";Changed=$false}}
   $receipt=Save-TGFParityAppxReceipt $plan
   $again=Get-TGFParityAppxPlan -Entry $entry -Scope $Option
   if(($again.Targets -join '|') -cne ($plan.Targets -join '|')){throw 'Paketinventar hat sich verändert. Kein Paket entfernt.'}
   foreach($package in $plan.Targets){
    $changed=$true
    if($Option -eq 'Bereitstellung'){$null=Remove-AppxProvisionedPackage -Online -PackageName $package -ErrorAction Stop}
    elseif($Option -eq 'Alle Konten'){Remove-AppxPackage -Package $package -AllUsers -ErrorAction Stop}
    else{Remove-AppxPackage -Package $package -ErrorAction Stop}
    $removed++;$changed=$true
    if($Option -eq 'Bereitstellung'){$remaining=@(Get-TGFParityProvisioned|Where-Object PackageName -ceq $package)}
    else{$remaining=@(Get-TGFParityRegistered -Scope $Option|Where-Object PackageFullName -ceq $package)}
    if($remaining.Count){throw 'Windows meldet das Paket weiterhin. Ergebnis ist nicht bestätigt.'}
   }
   return [pscustomobject]@{Success=$true;Message="$removed Paket(e) für $Option entfernt und nicht mehr im entsprechenden Inventar gefunden. Nur Inventar gesichert: $receipt. App-Daten sind nicht gesichert.";Changed=$changed}
  }finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
 }catch{
  $suffix=if($receipt){" Inventarsicherung: $receipt. Bestätigt bearbeitete Pakete: $removed. Nach einem Änderungsversuch kann der Zustand teilweise verändert sein."}else{''}
  return [pscustomobject]@{Success=$false;Message=$_.Exception.Message+$suffix;Changed=$changed}
 }
}
