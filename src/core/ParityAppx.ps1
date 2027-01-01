#Requires -Version 5.1
. (Join-Path $PSScriptRoot 'StoreReinstall.ps1')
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
   Key=$e.key;Title=$e.name;StoreId=[string]$e.store
   Description=("Paket {0}. Aktuelles Konto, alle Konten oder Bereitstellung separat wählen. App-Daten können verloren gehen, die Inventarsicherung enthält keine App-Daten. Windows prüft Entfernbarkeit, Herausgeber, Signatur und bekannte Abhängigkeiten. Bei unterstützten Microsoft-Paketen kann Windows auch eine vertrauenswürdige Developer-Signatur melden. Das Quellprofil kann weitere Aktionen enthalten." -f $e.id) + $(if($e.critical){' Diese App kann Windows-, Konto- oder Spielfunktionen beeinträchtigen.'}else{''})
   CanUndo=$true;Risk='Hoch';Options=@('Aktuelles Konto','Alle Konten','Bereitstellung')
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
  $signature=[string]$p.SignatureKind
  if($signature -ceq 'Developer'){
   # These Microsoft identities were observed with a trusted developer signature in the test VMs.
   # Developer means a trusted signature, not necessarily a development build.
   if($Entry.id -cnotin @('Microsoft.OutlookForWindows','MSTeams','MicrosoftCorporationII.QuickAssist','Microsoft.Windows.DevHome','Microsoft.MicrosoftOfficeHub') -or
      $null -eq $p.PSObject.Properties['IsDevelopmentMode'] -or $p.IsDevelopmentMode -isnot [bool] -or $p.IsDevelopmentMode){throw "Paketprüfung $($Entry.id): Signaturtyp Developer ist für dieses Paket oder diese Installationsart nicht bestätigt."}
   if($Entry.id -ceq 'Microsoft.MicrosoftOfficeHub' -and ([string]$p.Status -ine 'Ok' -or !(Test-TGFParityProvisionPayload $p))){
    throw 'Microsoft 365 · Originalpaket auf dem Systemlaufwerk nicht eindeutig bestätigt.'
   }
  }elseif($signature -cne 'Store'){throw "Paketprüfung $($Entry.id): Windows meldet keinen unterstützten Store-Signaturtyp; systemsignierte Pakete bleiben geschützt."}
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
function Get-TGFParityAppxIdentities {
 param($Entry,[array]$Packages)
 # A bundle and its architecture-specific main package can have different versions.
 # Keep both exact names. No package identifier from this list is run as a command.
 return (@($Packages|Where-Object {$_.Name -ceq $Entry.id -and !$_.IsResourcePackage}|ForEach-Object PackageFullName|Sort-Object -Unique) -join '|')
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
 return @{Entry=$Entry;Scope=$Scope;Targets=@($targets|Sort-Object -Unique);Identities=(Get-TGFParityAppxIdentities $Entry $all)}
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
function Get-TGFParityAppxOwner { [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
function Get-TGFParityAppxUndoPath {
 param($Entry)
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5\appx-parity-undo'
 if(Test-Path -LiteralPath $dir){$d=Get-Item -LiteralPath $dir -Force -ErrorAction Stop;if(!$d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Rücknahmeordner.'}}
 return (Join-Path $dir ($Entry.key+'.json'))
}
function Read-TGFParityAppxUndo {
 param($Entry)
 $path=Get-TGFParityAppxUndoPath $Entry
 if(!(Test-Path -LiteralPath $path)){return $null}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 8192 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Rücknahmebeleg.'}
 $v=[IO.File]::ReadAllText($path,[Text.UTF8Encoding]::new($false,$true))|ConvertFrom-Json -ErrorAction Stop
 $pattern='\A'+[regex]::Escape($Entry.id)+'_\d+\.\d+\.\d+\.\d+_(?:neutral|x64|x86|arm|arm64)_~?_'+[regex]::Escape($Entry.publisher)+'\z'
 if($v.Version -eq 2){
  if($v.Identities -isnot [string] -or $v.Package -cnotin ($v.Identities -split '\|') -or @($v.Identities -split '\|'|Where-Object {$_ -cnotmatch $pattern}).Count){throw 'Rücknahmebeleg passt nicht zu Konto oder Paket.'}
 }
 if($v.Version -notin 1,2 -or $v.Key -cne $Entry.key -or $v.Sid -cne (Get-TGFParityAppxOwner) -or $v.Family -cne ($Entry.id+'_'+$Entry.publisher) -or $v.Package -cnotmatch $pattern -or $v.State -cnotin @('pending','removed')){throw 'Rücknahmebeleg passt nicht zu Konto oder Paket.'}
 return $v
}
function Write-TGFParityAppxUndo {
 param($Entry,$Record,[switch]$Commit)
 $path=Get-TGFParityAppxUndoPath $Entry
 if(!$Commit){[void][IO.Directory]::CreateDirectory((Split-Path -Parent $path));$null=Get-TGFParityAppxUndoPath $Entry}
 if($Commit){
  $current=Read-TGFParityAppxUndo $Entry
  if(!$current -or $current.State -cne 'pending' -or $current.Package -cne $Record.Package -or $current.Sid -cne $Record.Sid -or $current.Identities -cne $Record.Identities){throw 'Rücknahmebeleg wurde verändert.'}
  # Commit in place after verified removal. An interrupted or damaged record fails closed.
  $mode=[IO.FileMode]::Truncate
 }else{$mode=[IO.FileMode]::CreateNew}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $f=[IO.File]::Open($path,$mode,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
}
function Remove-TGFParityAppxUndo {param($Entry) Remove-Item -LiteralPath (Get-TGFParityAppxUndoPath $Entry) -ErrorAction Stop}
function Get-TGFParityAppxUndoCheck {
 param($Entry,$Record)
 if(!$Record -or $Record.State -cnotin @('pending','removed')){return @{Available=$false;Reason='Kein bestätigter eigener Entfernungsbeleg vorhanden.'}}
 $current=@(Get-TGFParityRegistered -Scope 'Aktuelles Konto'|Where-Object {$_.Name -ceq $Entry.id -and -not $_.IsResourcePackage})
 if($current.Count){
  if(@($current|Where-Object {$_.PackageFullName -ceq $Record.Package}).Count -eq 1 -and (($Record.Version -eq 2 -and $Record.Identities -ceq (Get-TGFParityAppxIdentities $Entry $current)) -or ($Record.Version -eq 1 -and $current.Count -eq 1))){
   $checked=@(Test-TGFParityRegistered -Entry $Entry -All @(Get-TGFParityRegistered -Scope 'Aktuelles Konto'))
   if($checked.Count -eq 1 -and $checked[0].PackageFullName -ceq $Record.Package){return @{Available=$true;AlreadyRegistered=$true;Reason=$(if($Record.State -ceq 'pending'){'Entfernung nicht bestätigt. Ursprüngliches Paket ist unverändert registriert; nur den eigenen offenen Beleg abschließen. Nur fortfahren, wenn der frühere Windows-Vorgang beendet ist.'}else{'Ursprüngliches Paket ist bereits registriert; nur den eigenen Beleg abschließen.'})}}
  }
  return @{Available=$false;Reason='Das aktuelle Konto enthält bereits eine andere Paketversion; automatische Rücknahme gesperrt.'}
 }
 if($Record.State -ceq 'pending'){return @{Available=$false;Reason='Entfernung nicht bestätigt und ursprüngliches Paket nicht vorhanden. Keine automatische Wiederherstellung; Zustand manuell prüfen.'}}
 $all=@(Get-TGFParityRegistered -Scope 'Alle Konten')
 $same=@($all|Where-Object {$_.Name -ceq $Entry.id -and -not $_.IsResourcePackage})
 if(!$same.Count){
  if($Record.Version -eq 2){
   $local=Get-TGFInboxBundle $Entry
   if($local -and $local.Identities -ceq $Record.Identities -and $local.Package -ceq $Record.Package){
    return @{Available=$true;InboxHash=$local.Digest;Reason='Signiertes Windows-Paket entspricht genau dem gesicherten Bundle und Hauptpaket.'}
   }
  }
  return @{Available=$false;Reason='Die ursprüngliche Paketversion ist im Inventar aller Konten nicht nachweisbar.'}
 }
 if($Record.Version -eq 2){
  $matchesInventory=($Record.Identities -ceq (Get-TGFParityAppxIdentities $Entry $same))
 }else{
  # Old receipts only recorded the removal target. Preserve their strict version check.
  $expectedVersion=($Record.Package -split '_')[1]
  $matchesInventory= -not @($same|Where-Object {[string]$_.Version -cne $expectedVersion}).Count
 }
 # Windows can keep a second signed bundle staged for another user. Only a
 # matching original provisioned bundle and its exact main package qualify.
 if(!$matchesInventory -and $Record.Version -eq 2){
  $identities=@($Record.Identities -split '\|')
  $candidates=@($same|Where-Object {$_.PackageFullName -cin $identities})
  $bundle=@($candidates|Where-Object {$_.IsBundle -and $_.PackageFullName -ceq $Record.Package})
  $main=@($candidates|Where-Object {!$_.IsBundle})
  if($identities.Count -eq 2 -and $bundle.Count -eq 1 -and $main.Count -eq 1 -and
     $Record.Identities -ceq (Get-TGFParityAppxIdentities $Entry $candidates) -and
     @($same|Where-Object {$_.IsBundle -and $_.PackageFullName -cne $Record.Package}).Count -and
     !@($same|Where-Object {$_.SignatureKind -cne 'Store' -or [string]$_.Status -ine 'Ok' -or $_.IsDevelopmentMode -ne $false}).Count){
   $source=@(Get-TGFParityProvisioned|Where-Object DisplayName -ceq $Entry.id)
   if($source.Count -eq 1 -and $source[0].PackageName -ceq $Record.Package -and
      (Test-TGFParityProvisionPayload $main[0]) -and (Test-TGFParityProvisionPayload $bundle[0])){
    $verified=@(Test-TGFParityRegistered -Entry $Entry -All $all|Where-Object PackageFullName -ceq $Record.Package)
    if($verified.Count -eq 1){
     return @{Available=$true;Reason='Ursprüngliches Bundle und Hauptpaket sind signiert, vollständig vorhanden und durch die Windows-Bereitstellung bestätigt.'}
    }
   }
  }
 }
 if(!$matchesInventory){return @{Available=$false;Reason='Eine andere Paketversion ist vorhanden; automatische Rücknahme gesperrt.'}}
 $validated=@(Test-TGFParityRegistered -Entry $Entry -All $all)
 if($validated.Count -ne 1 -or $validated[0].PackageFullName -cne $Record.Package){return @{Available=$false;Reason='Paketversion oder Herausgeber weicht vom Beleg ab.'}}
 return @{Available=$true;Reason='Exakte ursprüngliche Paketidentität ist im Inventar aller Konten nachgewiesen.'}
}
# Provision receipts are distinct from per-user undo. No imported paths or commands are used.
function Get-TGFParityProvisionPath {
 param($Entry)
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5\appx-parity-undo'
 if(Test-Path -LiteralPath $dir){$d=Get-Item -LiteralPath $dir -Force -ErrorAction Stop;if(!$d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Rücknahmeordner.'}}
 Join-Path $dir ($Entry.key+'.provision.json')
}
function Read-TGFParityProvisionReceipt {
 param($Entry)
 $path=Get-TGFParityProvisionPath $Entry
 if(!(Test-Path -LiteralPath $path)){return $null}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 8192 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Bereitstellungsbeleg.'}
 $v=[IO.File]::ReadAllText($path,[Text.UTF8Encoding]::new($false,$true))|ConvertFrom-Json -ErrorAction Stop
 $pattern='\A'+[regex]::Escape($Entry.id)+'_\d+\.\d+\.\d+\.\d+_(?:neutral|x64|x86|arm|arm64)_~?_'+[regex]::Escape($Entry.publisher)+'\z'
 $registered=if($v.Format -ceq 'tgf-appx-provision-v1'){$v.Package}else{$v.Registered}
 if($v.Format -cnotin @('tgf-appx-provision-v1','tgf-appx-provision-v2') -or $v.Key -cne $Entry.key -or $v.Sid -cne (Get-TGFParityAppxOwner) -or $v.Family -cne ($Entry.id+'_'+$Entry.publisher) -or $v.Package -cnotmatch $pattern -or $registered -cnotmatch $pattern -or ($v.Package -split '_')[1] -cne ($registered -split '_')[1] -or $v.Identities -isnot [string] -or $registered -cnotin ($v.Identities -split '\|') -or @($v.Identities -split '\|'|Where-Object {$_ -cnotmatch $pattern}).Count -or $v.State -cnotin @('pending','removed','restoring')){throw 'Bereitstellungsbeleg passt nicht zu Konto oder Paket.'}
 if($v.Format -ceq 'tgf-appx-provision-v1'){$v|Add-Member -NotePropertyName Registered -NotePropertyValue $registered -Force}
 return $v
}
function Write-TGFParityProvisionReceipt {
 param($Entry,$Record,[switch]$Update)
 $path=Get-TGFParityProvisionPath $Entry
 if(!$Update){[void][IO.Directory]::CreateDirectory((Split-Path -Parent $path));$null=Get-TGFParityProvisionPath $Entry;$mode=[IO.FileMode]::CreateNew}
 else{
  $current=Read-TGFParityProvisionReceipt $Entry
  if(!$current -or $current.Format -cne $Record.Format -or $current.Key -cne $Record.Key -or $current.Sid -cne $Record.Sid -or $current.Family -cne $Record.Family -or $current.Package -cne $Record.Package -or $current.Registered -cne $Record.Registered -or $current.Identities -cne $Record.Identities -or !(($current.State -ceq 'pending' -and $Record.State -ceq 'removed') -or ($current.State -ceq 'removed' -and $Record.State -ceq 'restoring') -or ($current.State -ceq 'restoring' -and $Record.State -ceq 'removed'))){throw 'Bereitstellungsbeleg geändert.'}
  $mode=[IO.FileMode]::Truncate
 }
 $b=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress));$f=[IO.File]::Open($path,$mode,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$f.Write($b,0,$b.Length);$f.Flush($true)}finally{$f.Dispose()}
}
function Remove-TGFParityProvisionReceipt {param($Entry) Remove-Item -LiteralPath (Get-TGFParityProvisionPath $Entry) -ErrorAction Stop}
function Test-TGFParityProvisionPayload {
 param($Package)
 $root=[Environment]::GetFolderPath('ProgramFiles');$path=[string]$Package.InstallLocation
 if(!$root -or !$path -or ![IO.Path]::IsPathRooted($path)){return $false}
 $allowed=[IO.Path]::GetFullPath((Join-Path $root 'WindowsApps')).TrimEnd('\')+'\'
 $full=[IO.Path]::GetFullPath($path).TrimEnd('\')
 if(!$full.StartsWith($allowed,[StringComparison]::OrdinalIgnoreCase) -or $full.Substring($allowed.Length).Contains('\') -or [IO.Path]::GetPathRoot($full) -ine [IO.Path]::GetPathRoot([Environment]::SystemDirectory)){return $false}
 foreach($part in @($allowed.TrimEnd('\'),$full)){$file=Get-Item -LiteralPath $part -Force -ErrorAction Stop;if(!$file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){return $false}}
 return $true
}
function Get-TGFParityProvisionUndoCheck {
 param($Entry,$Record)
 if(!$Record -or $Record.State -cnotin @('pending','removed','restoring')){return @{Available=$false;Reason='Kein bestätigter eigener Bereitstellungsbeleg vorhanden.'}}
 $provisioned=@(Get-TGFParityProvisioned|Where-Object {$_.DisplayName -ceq $Entry.id})
 if($provisioned.Count){
  if($Record.State -cin @('pending','restoring') -and $provisioned.Count -eq 1 -and $provisioned[0].PackageName -ceq $Record.Package){
   $registered=@(Get-TGFParityRegistered -Scope 'Alle Konten');$valid=@(Test-TGFParityRegistered -Entry $Entry -All $registered)
   if($valid.Count -eq 1 -and $valid[0].PackageFullName -ceq $(if($Record.Registered){$Record.Registered}else{$Record.Package}) -and (Get-TGFParityAppxIdentities $Entry $registered) -ceq $Record.Identities -and (Test-TGFParityProvisionPayload $valid[0])){return @{Available=$true;AlreadyRestored=$true;Reason=$(if($Record.State -ceq 'pending'){'Entfernung nicht bestätigt. Ursprüngliche Bereitstellung ist unverändert vorhanden; nur den eigenen offenen Beleg abschließen. Nur fortfahren, wenn der frühere Windows-Vorgang beendet ist.'}else{'Ursprüngliche Bereitstellung bereits bestätigt; nur eigenen Beleg abschließen. Opt-outs und App-Daten sind nicht gesichert.'})}}
  }
  return @{Available=$false;Reason='Paket bereits bereitgestellt; keine erneute oder bereinigende Bereitstellung.'}
 }
 if($Record.State -cin @('pending','restoring')){return @{Available=$false;Reason='Früherer Windows-Vorgang noch unklar. Nicht erneut starten; Zustand manuell prüfen.'}}
 $all=@(Get-TGFParityRegistered -Scope 'Alle Konten')
 $target=@(Test-TGFParityRegistered -Entry $Entry -All $all)
 if($target.Count -ne 1 -or $target[0].PackageFullName -cne $(if($Record.Registered){$Record.Registered}else{$Record.Package}) -or (Get-TGFParityAppxIdentities $Entry $all) -cne $Record.Identities){return @{Available=$false;Reason='Ursprüngliche Paketidentität oder Version nicht eindeutig nachweisbar.'}}
 if(!(Test-TGFParityProvisionPayload $target[0])){return @{Available=$false;Reason='Paket auf dem Systemlaufwerk nicht eindeutig bestätigt.'}}
 return @{Available=$true;Reason='Originalpaket nachgewiesen. Wiederbereitstellung kann vorhandene Benutzer und frühere Deinstallationen beeinflussen; App-Daten und Opt-outs sind nicht gesichert.'}
}
function Invoke-TGFParityProvisionNative {
 param([string]$Family)
 Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
 $manager=[Windows.Management.Deployment.PackageManager,Windows.Management.Deployment,ContentType=WindowsRuntime]::new()
 $resultType=[Windows.Management.Deployment.DeploymentResult,Windows.Management.Deployment,ContentType=WindowsRuntime]
 $progress=[Windows.Management.Deployment.DeploymentProgress,Windows.Management.Deployment,ContentType=WindowsRuntime]
 $methods=@([System.WindowsRuntimeSystemExtensions].GetMethods()|Where-Object {$_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetGenericArguments().Length -eq 2 -and $_.GetParameters().Length -eq 1 -and $_.GetParameters()[0].ParameterType.Name -like 'IAsyncOperationWithProgress*'})
 if($methods.Count -ne 1){throw 'Windows-Async-Schnittstelle nicht eindeutig.'}
 $async=$methods[0].MakeGenericMethod($resultType,$progress);$job=$manager.ProvisionPackageForAllUsersAsync($Family);$task=$async.Invoke($null,@($job))
 if(!$task.Wait(90000)){throw 'Zeitlimit. Windows-Vorgang kann noch laufen; nicht erneut ausführen. Status und Beleg prüfen.'}
 $result=$task.Result
 if($result.ExtendedErrorCode -and $result.ExtendedErrorCode.HResult -ne 0){throw ('Windows meldet Bereitstellungsfehler: '+$result.ErrorText)}
}
function Invoke-TGFParityAppx {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Key,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Option='',[switch]$Confirmed,[string]$PreviewToken='',[string]$ImplicitApproval='')
 $changed=$false;$receipt=$null;$removed=0
 try{
  if($Option -eq ''){$Option='Aktuelles Konto'}
  $provRecord=$null
  if($Option -cnotin @('Aktuelles Konto','Alle Konten','Bereitstellung')){throw 'Bitte einen unterstützten Bereich wählen.'}
  $defs=@(Get-TGFParityAppxDefinitions|Where-Object {$_.key -ceq $Key})
  if($defs.Count -ne 1){throw 'Unbekannte Paketaktion.'};$entry=$defs[0]
  if($Action -eq 'Undo' -and $Option -ceq 'Alle Konten'){
   $restore=if($entry.store -cmatch '\A[A-Z0-9]{12,16}\z'){" Microsoft Store: https://apps.microsoft.com/detail/$($entry.store)."}else{''}
   throw ('Keine automatische Rücknahme für alle Konten. App-Daten werden nicht wiederhergestellt.'+$restore)
  }
  if($Action -eq 'Undo' -and !$Confirmed){throw 'Bestätigung erforderlich.'}
  if($Action -eq 'Apply' -and -not $Confirmed){throw 'Bestätigung erforderlich.'}
  if($Action -in 'Apply','Undo'){Assert-TGFWriteAccess}
  $mutex=[Threading.Mutex]::new($false,'Local\TGF5-AppxManager');$held=$false
  try{
   try{$held=$mutex.WaitOne([TimeSpan]::FromSeconds(5))}catch [Threading.AbandonedMutexException]{$held=$true}
   if(!$held){throw 'Eine andere App-Verwaltung läuft.'}
   $undo=if($Option -ceq 'Aktuelles Konto'){Read-TGFParityAppxUndo $entry}elseif($Option -ceq 'Bereitstellung'){Read-TGFParityProvisionReceipt $entry}else{$null}
   $undoCheck=if($undo -and $Option -ceq 'Bereitstellung'){Get-TGFParityProvisionUndoCheck -Entry $entry -Record $undo}elseif($undo){Get-TGFParityAppxUndoCheck -Entry $entry -Record $undo}else{@{Available=$false;Reason='Kein bestätigter eigener Entfernungsbeleg vorhanden.'}}
   $undoToken=if($undo){$undo.Sid+'|'+$undo.Package+'|'+$undo.Registered+'|'+$undo.Identities+'|'+$undo.State+'|'+$undoCheck.Available+'|'+[bool]$undoCheck.AlreadyRegistered+'|'+[bool]$undoCheck.AlreadyRestored+'|'+$Option}else{''}
   if($undoCheck.InboxHash){$undoToken+='|'+$undoCheck.InboxHash}
   if($Action -eq 'Undo'){
    if(!$undoCheck.Available){throw $undoCheck.Reason}
    if(!$PreviewToken -or $PreviewToken -cne $undoToken){throw 'Rücknahmevorschau ist nicht mehr aktuell.'}
    if($Option -ceq 'Bereitstellung'){
     if(!$ImplicitApproval -or $ImplicitApproval -cne ('Bereitstellung|'+$undoToken)){throw 'Wiederbereitstellung und Auswirkungen auf bestehende Benutzer gesondert bestätigen.'}
     if($undoCheck.AlreadyRestored){
      $fresh=Read-TGFParityProvisionReceipt $entry
      if(!$fresh -or $fresh.Format -cne $undo.Format -or $fresh.State -cne $undo.State -or $fresh.Package -cne $undo.Package -or $fresh.Registered -cne $undo.Registered -or $fresh.Identities -cne $undo.Identities){throw 'Der eigene Beleg wurde verändert. Keine Änderung.'}
      $check=Get-TGFParityProvisionUndoCheck -Entry $entry -Record $fresh
      if(!$check.Available -or !$check.AlreadyRestored){throw 'Ursprüngliche Bereitstellung ist nicht mehr eindeutig bestätigt. Keine Änderung.'}
      Remove-TGFParityProvisionReceipt $entry
      return [pscustomobject]@{Success=$true;Changed=$true;Message='Ursprüngliche Bereitstellung unverändert vorhanden; nur eigener Beleg abgeschlossen. App-Daten und Opt-outs wurden nicht verändert.'}
     }
     # Recheck immediately before the call. A concurrent external actor remains possible.
     $check=Get-TGFParityProvisionUndoCheck -Entry $entry -Record $undo
     if(!$check.Available){throw $check.Reason}
     $record=[ordered]@{Format=$undo.Format;Key=$undo.Key;Sid=$undo.Sid;Family=$undo.Family;Package=$undo.Package;Registered=$undo.Registered;Identities=$undo.Identities;State='restoring'}
     Write-TGFParityProvisionReceipt -Entry $entry -Record $record -Update
     try{
      $fresh=Get-TGFParityProvisionUndoCheck -Entry $entry -Record $undo
      if(!$fresh.Available -or $fresh.AlreadyRestored){throw 'Bereitstellung oder Paketstatus hat sich geändert.'}
     }catch{
      $failure=$_.Exception.Message
      $record.State='removed'
      try{Write-TGFParityProvisionReceipt -Entry $entry -Record $record -Update}
      catch{throw ('Kein Windows-Aufruf. Beleg konnte nicht sicher zurückgesetzt werden: '+$_.Exception.Message+' Ursprünglicher Fehler: '+$failure)}
      throw ('Kein Windows-Aufruf. Eigener Beleg zurückgesetzt. '+$failure)
     }
     $changed=$true
     Invoke-TGFParityProvisionNative -Family ($entry.id+'_'+$entry.publisher)
     $after=@(Get-TGFParityProvisioned|Where-Object {$_.DisplayName -ceq $entry.id})
     if($after.Count -ne 1 -or $after[0].PackageName -cne $undo.Package){throw 'Ursprüngliche Bereitstellung nicht eindeutig bestätigt; vor Wiederholung Zustand und Beleg prüfen.'}
     Remove-TGFParityProvisionReceipt $entry
     return [pscustomobject]@{Success=$true;Changed=$true;Message='Paket wieder bereitgestellt und Identität gelesen. App-Daten und frühere Opt-outs wurden nicht gesichert; Benutzerkonten können betroffen sein.'}
    }
    if($undoCheck.AlreadyRegistered){
     $fresh=Read-TGFParityAppxUndo $entry
     if(!$fresh -or $fresh.Version -ne $undo.Version -or $fresh.State -cne $undo.State -or $fresh.Package -cne $undo.Package -or $fresh.Identities -cne $undo.Identities){throw 'Der eigene Beleg wurde verändert. Keine Änderung.'}
     $check=Get-TGFParityAppxUndoCheck -Entry $entry -Record $fresh
     if(!$check.Available -or !$check.AlreadyRegistered){throw 'Ursprüngliches Paket ist nicht mehr eindeutig bestätigt. Keine Änderung.'}
     Remove-TGFParityAppxUndo $entry
     return [pscustomobject]@{Success=$true;Changed=$true;Message='Ursprüngliches Paket unverändert registriert; nur eigener Beleg abgeschlossen. App-Daten und Bereitstellung wurden nicht verändert.'}
    }
    $changed=$true
    if($undoCheck.InboxHash){Install-TGFInboxBundle $entry $undoCheck.InboxHash}
    else{$null=Add-AppxPackage -RegisterByFamilyName -MainPackage $undo.Package -ErrorAction Stop}
    $after=@(Get-TGFParityRegistered -Scope 'Aktuelles Konto')
    if(@($after|Where-Object {$_.PackageFullName -ceq $undo.Package}).Count -ne 1 -or ($undo.Version -eq 2 -and $undo.Identities -cne (Get-TGFParityAppxIdentities $entry $after))){throw 'Registrierung der ursprünglichen Version nicht bestätigt; Zustand vor Wiederholung prüfen.'}
    Remove-TGFParityAppxUndo $entry
    return [pscustomobject]@{Success=$true;Changed=$true;Message='Ursprüngliches Paket für das aktuelle Konto registriert und Identität bestätigt. App-Daten und Bereitstellung wurden nicht wiederhergestellt.'}
   }
   $plan=Get-TGFParityAppxPlan -Entry $entry -Scope $Option
   $risk=if($Option -eq 'Bereitstellung'){' Entfernt die Bereitstellung für zukünftige Konten. Bereits registrierte Pakete und App-Daten werden separat behandelt. Für andere bereitgestellte Pakete sind Abhängigkeiten nicht vollständig prüfbar.'}elseif($Option -eq 'Alle Konten'){' Betrifft alle Benutzerkonten. App-Daten können verloren gehen.'}else{' Betrifft das aktuelle Konto. App-Daten können verloren gehen.'}
   if($Action -eq 'Preview'){
    $names=if($plan.Targets.Count){$plan.Targets -join ', '}else{'Keine passenden Pakete gefunden'}
    $canApply=($plan.Targets.Count -gt 0 -and !$undo)
    if($canApply -and $Option -ceq 'Bereitstellung'){
     $snapshot=@(Get-TGFParityRegistered -Scope 'Alle Konten');$evidence=@(Test-TGFParityRegistered -Entry $entry -All $snapshot)
     if($plan.Targets.Count -ne 1 -or $evidence.Count -ne 1 -or ([string]$evidence[0].Version -cne (($plan.Targets[0] -split '_')[1])) -or (Get-TGFParityAppxIdentities $entry $snapshot) -cne $plan.Identities -or !(Test-TGFParityProvisionPayload $evidence[0])){$canApply=$false;$risk+=' Originalpaket auf dem Systemlaufwerk nicht eindeutig bestätigt; Entfernung gesperrt.'}
    }
    $storeReady=($Option -ceq 'Aktuelles Konto' -and !$plan.Targets.Count -and $entry.store -cmatch '\A[A-Z0-9]{12,16}\z' -and (!$undo -or ($undo.State -ceq 'removed' -and !$undoCheck.Available)))
    $inbox=if($Option -ceq 'Aktuelles Konto' -and ($canApply -or $storeReady)){Get-TGFInboxBundle $entry}else{$null}
    $localUncertain=$false
    if($canApply -and $Option -ceq 'Aktuelles Konto'){
     # Removing a last registration can also release its payload. A removal receipt alone cannot restore it.
     $staged=@(Get-TGFParityProvisioned|Where-Object {$_.DisplayName -ceq $entry.id -and $_.PackageName -cin $plan.Targets})
     $localUncertain=$staged.Count -ne 1 -and !($inbox -and $inbox.Identities -ceq $plan.Identities)
     if($localUncertain){$risk+=' Lokale Rücknahme nicht gesichert. Windows kann beim Entfernen auch die Paketdateien löschen.'}
    }
    $implicit=if($Option -ceq 'Bereitstellung' -and $undoCheck.Available){'Bereitstellung|'+$undoToken}else{''}
    $implicitNames=if($implicit){'Wiederbereitstellung kann bestehende Benutzer betreffen; frühere Opt-outs und App-Daten sind nicht gesichert.'}else{''}
    return [pscustomobject]@{Success=$true;Message=("Vorschau $($entry.name) · $Option · $($plan.Targets.Count) Paket(e). $names.$risk Inventar ist keine Sicherung der App-Daten. Zusätzliche Schritte aus dem Quellprofil werden ausgelassen. Rücknahme: $($undoCheck.Reason) App-Daten sind nicht gesichert.");Changed=$false;CanApply=$canApply;HasBackup=[bool]$undoCheck.Available;PreviewToken=$undoToken;ImplicitToken=$implicit;ImplicitNames=$implicitNames;StoreReady=$storeReady;LocalUncertain=$localUncertain;InboxHash=$inbox.Digest;InboxVersion=$inbox.Version}
   }
   if(!$plan.Targets.Count){return [pscustomobject]@{Success=$true;Message="Keine passende Paketinstallation für $Option vorhanden. Nichts geändert.";Changed=$false}}
   if($undo){throw 'Ein bestehender Rücknahmebeleg muss zuerst geklärt werden.'}
   if($Option -ceq 'Aktuelles Konto' -and $plan.Targets.Count -ne 1){throw 'Rücknahme erfordert genau eine eindeutige Paketidentität.'}
   if($Option -ceq 'Bereitstellung' -and $plan.Targets.Count -ne 1){throw 'Wiederbereitstellung erfordert genau eine ursprüngliche Paketidentität.'}
   if($Option -ceq 'Bereitstellung'){
    $before=@(Get-TGFParityRegistered -Scope 'Alle Konten')
    $evidence=@(Test-TGFParityRegistered -Entry $entry -All $before)
    if($evidence.Count -ne 1 -or ([string]$evidence[0].Version -cne (($plan.Targets[0] -split '_')[1])) -or (Get-TGFParityAppxIdentities $entry $before) -cne $plan.Identities -or !(Test-TGFParityProvisionPayload $evidence[0])){throw 'Exakte signierte Bereitstellung auf dem Systemlaufwerk nicht nachgewiesen. Keine Änderung.'}
   }
   $receipt=Save-TGFParityAppxReceipt $plan
   $undoRecord=$null
   if($Option -ceq 'Bereitstellung'){
    $provRecord=[ordered]@{Format='tgf-appx-provision-v2';Key=$entry.key;Sid=(Get-TGFParityAppxOwner);Family=($entry.id+'_'+$entry.publisher);Package=$plan.Targets[0];Registered=$evidence[0].PackageFullName;Identities=$plan.Identities;State='pending'}
    Write-TGFParityProvisionReceipt -Entry $entry -Record $provRecord
   }
   if($Option -ceq 'Aktuelles Konto'){
    $undoRecord=[ordered]@{Version=2;Identities=$plan.Identities;Key=$entry.key;Sid=(Get-TGFParityAppxOwner);Family=($entry.id+'_'+$entry.publisher);Package=$plan.Targets[0];State='pending'}
    Write-TGFParityAppxUndo -Entry $entry -Record $undoRecord
   }
   $again=Get-TGFParityAppxPlan -Entry $entry -Scope $Option
   if(($again.Targets -join '|') -cne ($plan.Targets -join '|') -or $again.Identities -cne $plan.Identities){throw 'Paketinventar hat sich verändert. Kein Paket entfernt.'}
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
   if($undoRecord){$undoRecord.State='removed';Write-TGFParityAppxUndo -Entry $entry -Record $undoRecord -Commit}
   if($provRecord){$provRecord.State='removed';Write-TGFParityProvisionReceipt -Entry $entry -Record $provRecord -Update}
   return [pscustomobject]@{Success=$true;Message="$removed Paket(e) für $Option entfernt und nicht mehr im entsprechenden Inventar gefunden. Nur Inventar gesichert: $receipt. App-Daten sind nicht gesichert.";Changed=$changed}
  }finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
 }catch{
  $suffix=if($receipt){" Inventarsicherung: $receipt. Bestätigt bearbeitete Pakete: $removed. Nach einem Änderungsversuch kann der Zustand teilweise verändert sein."}else{''}
  return [pscustomobject]@{Success=$false;Message=$_.Exception.Message+$suffix;Changed=$changed}
 }
}
