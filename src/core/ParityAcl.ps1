#Requires -Version 5.1
# Fixed paths only. The handle remains open until the DACL has been read back.
function Initialize-TGFParityAcl {
 if(!('TGF.ParityAclHandle' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'ParityAcl.cs') -ErrorAction Stop}
}
function Get-TGFParityAclTargets {
 param([string]$Key,[switch]$AllowMissing)
 $dir=switch($Key){
  'WPFTweaksDisableStoreSearch' {Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsStore_8wekyb3d8bbwe\LocalState'}
  'WPFTweaksRazerBlock' {Join-Path $env:SystemRoot 'Installer\Razer'}
  'WPFTweaksLogiBlock' {Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'LogiDownloadAssistant'}
  default {throw 'Unbekanntes ACL-Ziel.'}
 }
 if(!(Test-Path -LiteralPath $dir -PathType Container)){
  if($AllowMissing -and $Key -in 'WPFTweaksRazerBlock','WPFTweaksLogiBlock' -and !(Test-Path -LiteralPath $dir)){return $dir}
  throw 'Der Zielordner ist nicht vorhanden. Keine Änderung.'
 }
 $paths=@($dir)
 if($Key -eq 'WPFTweaksDisableStoreSearch'){
  $files=@(Get-ChildItem -LiteralPath $dir -File -Force -ErrorAction Stop|Where-Object {$_.Name -like 'store*.db'})
  if($files.Count -gt 100){throw 'Zu viele Store-Kataloge.'}
  $paths+=@($files|ForEach-Object FullName)
 }
 $paths
}
function Get-TGFParityAclSnapshotPath {
 param([string]$Key)
 if($Key -cnotin @('WPFTweaksDisableStoreSearch','WPFTweaksRazerBlock','WPFTweaksLogiBlock')){throw 'Unbekanntes ACL-Ziel.'}
 Join-Path (Join-Path $env:LOCALAPPDATA 'TGF5\parity-acl') ($Key+'.json')
}
function Open-TGFParityAclHandle {param([string]$Path,[switch]$AllowDelete) [TGF.ParityAclHandle]::new($Path,[bool]$AllowDelete)}
function New-TGFParityAclEmptyDirectory {param([string]$Path) [TGF.ParityAclHandle]::CreateEmpty($Path)}
function Get-TGFParityVendorNames {
 param([string]$Key)
 switch($Key){'WPFTweaksRazerBlock'{@('RazerInstaller.exe','RazerSynapseInstaller.exe')} 'WPFTweaksLogiBlock'{@('logi_download_assistant.exe','LogiDownloadAssistant.exe')} default{throw 'Herstellerfunktion nicht unterstützt.'}}
}
function Get-TGFParityVendorFiles {
 param([string]$Key,[string]$Directory)
 foreach($name in @(Get-TGFParityVendorNames $Key)){
  $path=Join-Path $Directory $name
  if(!(Test-Path -LiteralPath $path -PathType Leaf)){continue}
  $h=[TGF.ParityAclHandle]::ForSignature($path)
  try{
   if($h.IsDirectory){throw 'Herstellerdatei ist kein reguläres Dokument.'}
   $sig=Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
   $vendor=if($Key -eq 'WPFTweaksRazerBlock'){'(?i)\bRazer\b'}else{'(?i)\bLogitech\b'}
   if($sig.Status -ne 'Valid' -or !$sig.SignerCertificate -or $sig.SignerCertificate.Subject -notmatch $vendor){throw 'Herstellerdatei besitzt keine gültige passende Signatur.'}
   [pscustomobject]@{Original=$path;Held=$path+'.tgf-5-'+[guid]::NewGuid().ToString('N');Identity=$h.Identity;Sha256=$h.Hash()}
  }finally{$h.Dispose()}
 }
}
function Move-TGFParityVendorFiles {
 param([string]$Key,[array]$Files,[bool]$Undo)
 $dir=@(Get-TGFParityAclTargets $Key)[0]
 foreach($entry in $Files){
  $original=[string]$entry.Original;$held=[string]$entry.Held
  if([IO.Path]::GetDirectoryName($original) -ine $dir -or [IO.Path]::GetDirectoryName($held) -ine $dir -or
    [IO.Path]::GetFileName($original) -notin @(Get-TGFParityVendorNames $Key) -or
    $held -cnotmatch ('^'+[regex]::Escape($original)+'\.tgf-5-[a-f0-9]{32}$') -or $entry.Identity -cnotmatch '^[A-F0-9]{40}$' -or $entry.Sha256 -cnotmatch '^[A-F0-9]{64}$'){throw 'Ungültiges Herstellerdatei-Protokoll.'}
  $source=if($Undo){$held}else{$original};$destination=if($Undo){$original}else{$held}
  if(!(Test-Path -LiteralPath $source -PathType Leaf)){
   if($Undo -and (Test-Path -LiteralPath $destination -PathType Leaf)){
    $existing=Open-TGFParityAclHandle $destination -AllowDelete
    try{if($existing.Identity -cne $entry.Identity -or $existing.Hash() -cne $entry.Sha256){throw 'Datei am ursprünglichen Ort wurde ersetzt oder geändert.'}}finally{$existing.Dispose()}
    continue
   }
   throw 'Gesicherte Herstellerdatei fehlt.'
  }
  if(Test-Path -LiteralPath $destination){throw 'Zieldatei existiert bereits. Sicherung bleibt erhalten.'}
  $h=Open-TGFParityAclHandle $source -AllowDelete
  try{if($h.IsDirectory -or $h.Identity -cne $entry.Identity -or $h.Hash() -cne $entry.Sha256){throw 'Herstellerdatei wurde ersetzt oder geändert.'};$h.RenameSibling($destination)}finally{$h.Dispose()}
  $check=Open-TGFParityAclHandle $destination -AllowDelete
  try{if($check.Identity -cne $entry.Identity){throw 'Gesicherte Datei nicht bestätigt.'}}finally{$check.Dispose()}
 }
}
function Move-TGFParityVendorFolder {
 param([string]$Key,$Record,[bool]$Undo)
 if($Key -cnotin @('WPFTweaksRazerBlock','WPFTweaksLogiBlock')){throw 'Herstellerordner nicht unterstützt.'}
 $expected=@(Get-TGFParityAclTargets $Key -AllowMissing)[0]
 $original=[string]$Record.Original;$held=[string]$Record.Held
 if($original -cne $expected -or $held -cnotmatch ('^'+[regex]::Escape($original)+'\.tgf-folder-[a-f0-9]{32}$') -or
    [IO.Path]::GetDirectoryName($held) -ine [IO.Path]::GetDirectoryName($original) -or $Record.Identity -cnotmatch '^[A-F0-9]{40}$'){throw 'Ungültiges Ordnerprotokoll.'}
 $source=if($Undo){$held}else{$original};$destination=if($Undo){$original}else{$held}
 if(!(Test-Path -LiteralPath $source -PathType Container)){
  if($Undo -and (Test-Path -LiteralPath $destination -PathType Container)){
   $h=Open-TGFParityAclHandle $destination -AllowDelete
   try{if(!$h.IsDirectory -or $h.Identity -cne $Record.Identity){throw 'Der ursprüngliche Ordner wurde ersetzt.'}}finally{$h.Dispose()}
   return
  }
  throw 'Gesicherter Herstellerordner fehlt.'
 }
 if(Test-Path -LiteralPath $destination){throw 'Zielordner ist belegt. Sicherung bleibt erhalten.'}
 $h=Open-TGFParityAclHandle $source -AllowDelete
 try{if(!$h.IsDirectory -or $h.Identity -cne $Record.Identity){throw 'Herstellerordner wurde ersetzt.'};$h.RenameDirectorySibling($destination)}finally{$h.Dispose()}
 $check=Open-TGFParityAclHandle $destination -AllowDelete
 try{if(!$check.IsDirectory -or $check.Identity -cne $Record.Identity){throw 'Gesicherter Ordner nicht bestätigt.'}}finally{$check.Dispose()}
}
function Save-TGFParityAclRecord {
 param([string]$File,$Record,[switch]$Replace)
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Depth 5 -Compress))
 $path=if($Replace){$File+'.'+[guid]::NewGuid().ToString('N')+'.tmp'}else{$File}
 $previous=if($Replace){$File+'.'+[guid]::NewGuid().ToString('N')+'.previous'}else{$null}
 try{
  $s=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
  if($Replace){[IO.File]::Replace($path,$File,$previous)}
 }finally{if($Replace -and [IO.File]::Exists($path)){[IO.File]::Delete($path)};if($Replace -and [IO.File]::Exists($previous)){[IO.File]::Delete($previous)}}
}
function ConvertTo-TGFParityAclComparable {param([string]$Sddl) $Sddl -creplace '^D:(P?)AI','D:$1'}
function Get-TGFParityAclPreview {
 param([string]$Key,[switch]$LockCatalogReads)
 Initialize-TGFParityAcl
 $paths=@(Get-TGFParityAclTargets $Key)
 foreach($path in $paths){$h=Open-TGFParityAclHandle $path;try{$lock=($Key -eq 'WPFTweaksDisableStoreSearch' -and !$h.IsDirectory -and $LockCatalogReads);$old=$h.Read();$new=$h.WithDeny($old,[bool]$lock);[pscustomobject]@{Path=$path;Identity=$h.Identity;Original=$old;Applied=$new;ReadLocked=[bool]$lock}}finally{$h.Dispose()}}
}
function Invoke-TGFParityAcl {
 param([string]$Key,[ValidateSet('Preview','Apply','Undo')][string]$Action,[switch]$Confirmed,[switch]$PreserveVendorFiles,[switch]$LockCatalogReads,[switch]$PreserveVendorFolder)
 if($PreserveVendorFiles -and $Key -notin 'WPFTweaksRazerBlock','WPFTweaksLogiBlock'){throw 'Dateisicherung nur für Herstellerordner.'}
 if($LockCatalogReads -and $Key -cne 'WPFTweaksDisableStoreSearch'){throw 'Lesesperre nur für Store-Kataloge.'}
 if($PreserveVendorFolder -and ($Key -notin 'WPFTweaksRazerBlock','WPFTweaksLogiBlock' -or $PreserveVendorFiles)){throw 'Ungültige Ordnersicherung.'}
 if($Action -eq 'Preview'){
  $paths=@(Get-TGFParityAclTargets $Key -AllowMissing)
  if(!(Test-Path -LiteralPath $paths[0] -PathType Container)){return [pscustomobject]@{Success=$true;Changed=$false;Message='Zielordner fehlt. Bei Anwendung wird ein leerer Ordner angelegt und gesichert. Vorschau ändert nichts.'}}
  $p=@(Get-TGFParityAclPreview $Key -LockCatalogReads:$LockCatalogReads);$hint=if($PreserveVendorFolder){' Der gesamte Herstellerordner wird als Nachbarordner gesichert und ein leerer Zielordner angelegt. Dateien werden nicht einzeln geprüft.'}elseif($PreserveVendorFiles){$files=@(Get-TGFParityVendorFiles -Key $Key -Directory $paths[0]);" $($files.Count) gültig signierte bekannte Installer werden im selben Ordner umbenannt."}else{''};$restriction=if($LockCatalogReads){'Vorhandene Store-Kataloge werden für Lesen und Schreiben gesperrt. Der Store-Ordner selbst bleibt lesbar.'}else{'Nur Daten-Schreibrechte werden beschränkt.'};return [pscustomobject]@{Success=$true;Changed=$false;Message=("$($p.Count) vorhandene Ziele. $restriction Keine Dateien werden gelöscht."+$hint)}}
 if(!$Confirmed){throw 'Bestätigung erforderlich.'}
 Assert-TGFWriteAccess
 Invoke-TGFSerialized {
  Initialize-TGFParityAcl
  $file=Get-TGFParityAclSnapshotPath $Key
  if($Action -eq 'Apply'){
   if(Test-Path -LiteralPath $file){throw 'Sicherung vorhanden. Zuerst zurücknehmen.'}
   $parent=Split-Path -Parent $file
   if(!(Test-Path -LiteralPath $parent)){[void][IO.Directory]::CreateDirectory($parent)}
   if((Get-Item -LiteralPath $parent -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Sicherungsordner.'}
   $paths=@(Get-TGFParityAclTargets $Key -AllowMissing);$created=$false;$folderMove=$null
   if($PreserveVendorFolder -and (Test-Path -LiteralPath $paths[0] -PathType Container)){
    $h=Open-TGFParityAclHandle $paths[0] -AllowDelete
    try{if(!$h.IsDirectory){throw 'Herstellerziel ist kein Ordner.'};$folderMove=[pscustomobject]@{Original=$paths[0];Held=($paths[0]+'.tgf-folder-'+[guid]::NewGuid().ToString('N'));Identity=$h.Identity}}finally{$h.Dispose()}
    Save-TGFParityAclRecord $file @{Format='tgf-acl-v1';Key=$Key;Pending=$true;FolderMove=$folderMove;Items=@()}
    Move-TGFParityVendorFolder -Key $Key -Record $folderMove -Undo:$false
   }
   if(!(Test-Path -LiteralPath $paths[0] -PathType Container)){
    if($Key -notin 'WPFTweaksRazerBlock','WPFTweaksLogiBlock'){throw 'Store-Ordner wird nicht angelegt.'}
    if(!$folderMove){Save-TGFParityAclRecord $file @{Format='tgf-acl-v1';Key=$Key;Pending=$true;Items=@()}}
    try{New-TGFParityAclEmptyDirectory $paths[0]}
    catch{
     if(!(Test-Path -LiteralPath $paths[0] -ErrorAction Stop)){
      if($folderMove){Move-TGFParityVendorFolder -Key $Key -Record $folderMove -Undo:$true}
      Remove-Item -LiteralPath $file -ErrorAction Stop
     }
     throw
    }
    $created=$true
   }
   $items=@(Get-TGFParityAclPreview $Key -LockCatalogReads:$LockCatalogReads)
   $held=@(if($PreserveVendorFiles){Get-TGFParityVendorFiles -Key $Key -Directory $paths[0]})
   if(!$created -and !$held.Count -and !@($items|Where-Object {(ConvertTo-TGFParityAclComparable $_.Original) -cne (ConvertTo-TGFParityAclComparable $_.Applied)}).Count){return [pscustomobject]@{Success=$true;Changed=$false;Message='Schreibsperre war bereits vorhanden. Nichts geändert.'}}
   $record=@{Format='tgf-acl-v1';Key=$Key;Created=$created;Items=$items;HeldFiles=$held;FolderMove=$folderMove}
   Save-TGFParityAclRecord $file $record -Replace:$created
   if($held.Count){Move-TGFParityVendorFiles -Key $Key -Files $held -Undo:$false}
  }else{
   $f=Get-Item -LiteralPath $file -Force -ErrorAction Stop
   if($f.PSIsContainer -or $f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Sicherung ist ungültig.'}
   $saved=Get-Content -LiteralPath $file -Encoding UTF8 -Raw|ConvertFrom-Json -ErrorAction Stop
   if($saved.Pending){
    if($saved.FolderMove){
     if($saved.Key -cne $Key -or $saved.Format -cne 'tgf-acl-v1' -or $saved.Items.Count){throw 'Ungültige Ordnervormerkung.'}
     Move-TGFParityVendorFolder -Key $Key -Record $saved.FolderMove -Undo:$true
     Remove-Item -LiteralPath $file -ErrorAction Stop
     return [pscustomobject]@{Success=$true;Changed=$false;Message='Abgebrochene Ordnersicherung wiederhergestellt.'}
    }
    $targets=@(Get-TGFParityAclTargets $Key -AllowMissing)
    if($saved.Key -ceq $Key -and $saved.Format -ceq 'tgf-acl-v1' -and !$saved.Items.Count -and $Key -in 'WPFTweaksRazerBlock','WPFTweaksLogiBlock' -and !(Test-Path -LiteralPath $targets[0] -ErrorAction Stop)){
     Remove-Item -LiteralPath $file -ErrorAction Stop
     return [pscustomobject]@{Success=$true;Changed=$false;Message='Abgebrochene Anlage ohne Zielordner. Die leere Vormerkung wurde aufgehoben.'}
    }
    throw 'Anlage wurde vor der Identitätssicherung unterbrochen. Den Ordner manuell prüfen. Sicherung bleibt erhalten.'
   }
   if($saved.Format -cne 'tgf-acl-v1' -or $saved.Key -cne $Key -or @($saved.Items).Count -lt 1 -or @($saved.Items).Count -gt 101 -or ($null -ne $saved.Created -and $saved.Created -isnot [bool])){throw 'Sicherung ist ungültig.'}
   $items=@($saved.Items)
   if($saved.FolderMove -and !(Test-Path -LiteralPath $saved.FolderMove.Held)){
    Move-TGFParityVendorFolder -Key $Key -Record $saved.FolderMove -Undo:$true
    Remove-Item -LiteralPath $file -ErrorAction Stop
    return [pscustomobject]@{Success=$true;Changed=$false;Message='Herstellerordner war bereits wiederhergestellt. Sicherung abgeschlossen.'}
   }
   if($saved.FolderMove -and !(Test-Path -LiteralPath $saved.FolderMove.Original)){
    Move-TGFParityVendorFolder -Key $Key -Record $saved.FolderMove -Undo:$true
    Remove-Item -LiteralPath $file -ErrorAction Stop
    return [pscustomobject]@{Success=$true;Changed=$true;Message='Herstellerordner nach unterbrochener Rücknahme wiederhergestellt.'}
   }
  }
  $allowed=@(Get-TGFParityAclTargets $Key)
  foreach($item in $items){
   if($item.Path -cnotin $allowed -or $item.Identity -cnotmatch '^[A-F0-9]{40}$' -or !$item.Original -or !$item.Applied){throw 'Gesichertes ACL-Ziel ist nicht eindeutig.'}
   $h=Open-TGFParityAclHandle ([string]$item.Path)
   try{
    if($h.Identity -cne $item.Identity){throw 'Ziel wurde ersetzt. Sicherung bleibt erhalten.'}
    $readLocked=($null -ne $item.ReadLocked -and $item.ReadLocked -eq $true)
    if($null -ne $item.ReadLocked -and $item.ReadLocked -isnot [bool]){throw 'Ungültige Lesesperre in der Sicherung.'}
    if($readLocked -and ($Key -cne 'WPFTweaksDisableStoreSearch' -or $h.IsDirectory -or [IO.Path]::GetFileName($item.Path) -notlike 'store*.db')){throw 'Lesesperre betrifft kein zulässiges Store-Ziel.'}
    if((ConvertTo-TGFParityAclComparable ($h.WithDeny([string]$item.Original,[bool]$readLocked))) -cne (ConvertTo-TGFParityAclComparable ([string]$item.Applied))){throw 'ACL-Sicherung stimmt nicht mit der freigegebenen Schreibsperre überein.'}
    $current=$h.Read();$from=if($Action -eq 'Undo'){$item.Applied}else{$item.Original};$to=if($Action -eq 'Undo'){$item.Original}else{$item.Applied}
    if((ConvertTo-TGFParityAclComparable $current) -cne (ConvertTo-TGFParityAclComparable $to)){$h.Change($from,$to)}
   }finally{$h.Dispose()}
  }
  if($Action -eq 'Undo' -and $saved.HeldFiles -and @($saved.HeldFiles).Count){
   if($Key -notin 'WPFTweaksRazerBlock','WPFTweaksLogiBlock' -or @($saved.HeldFiles).Count -gt 2){throw 'Ungültige Herstellerdatei-Sicherung.'}
   Move-TGFParityVendorFiles -Key $Key -Files @($saved.HeldFiles) -Undo:$true
  }
  if($Action -eq 'Undo' -and $saved.Created){
   if($Key -notin 'WPFTweaksRazerBlock','WPFTweaksLogiBlock' -or $items.Count -ne 1){throw 'Ungültige Ordnersicherung.'}
   $h=Open-TGFParityAclHandle ([string]$items[0].Path) -AllowDelete
   try{if($h.Identity -cne $items[0].Identity -or !$h.IsDirectory -or (ConvertTo-TGFParityAclComparable $h.Read()) -cne (ConvertTo-TGFParityAclComparable $items[0].Original)){throw 'Ordner wurde ersetzt oder verändert. Sicherung bleibt erhalten.'};$h.DeleteEmpty()}finally{$h.Dispose()}
   if(Test-Path -LiteralPath $items[0].Path){throw 'Ordnerentfernung nicht bestätigt. Sicherung bleibt erhalten.'}
  }
  if($Action -eq 'Undo' -and $saved.FolderMove){Move-TGFParityVendorFolder -Key $Key -Record $saved.FolderMove -Undo:$true}
  if($Action -eq 'Undo'){Remove-Item -LiteralPath $file -ErrorAction Stop}
  [pscustomobject]@{Success=$true;Changed=$true;Message='Berechtigungen kontrolliert geändert und zurückgelesen. Sicherung für die Rücknahme beachten.'}
 }
}
