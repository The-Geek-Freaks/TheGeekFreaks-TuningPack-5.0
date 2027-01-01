#Requires -Version 5.1
# The script signature authenticates main.ps1; the ZIP and metadata are bound to the preview hash, not signed.
function Test-TGFCommunityManifestKeys {
 param([string]$Json)
 $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 $depth=0;$quoted=$false;$escaped=$false;$start=0
 for($i=0;$i -lt $Json.Length;$i++){
  $c=$Json[$i]
  if($quoted){
   if($escaped){$escaped=$false;continue}
   if($c -eq '\'){$escaped=$true;continue}
   if($c -eq '"'){
    $quoted=$false;$end=$i+1
    while($end -lt $Json.Length -and [char]::IsWhiteSpace($Json[$end])){$end++}
    if($depth -eq 1 -and $end -lt $Json.Length -and $Json[$end] -eq ':'){
     $literal=$Json.Substring($start,$i-$start+1)
     $name=('{"k":'+$literal+'}'|ConvertFrom-Json -ErrorAction Stop).k
     if(!$seen.Add([string]$name)){throw 'Doppeltes Manifestfeld.'}
    }
   };continue
  }
  if($c -eq '"'){$quoted=$true;$start=$i;continue}
  if($c -eq '{' -or $c -eq '['){$depth++}elseif($c -eq '}' -or $c -eq ']'){$depth--}
  if($depth -lt 0){throw 'Ungültiges Manifest.'}
 }
 if($quoted -or $depth -ne 0){throw 'Ungültiges Manifest.'}
}
function Import-TGFCommunityArchive {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Path,[switch]$Preview,[switch]$Confirmed,[string]$Stamp='')
 $stage=$null
 try{
  if($Preview -eq $Confirmed){throw 'Vorschau oder bestätigte Installation wählen.'}
  if(!$script:PluginConfig.InstalledPath){throw 'Plugin-Verzeichnis nicht konfiguriert.'}
  $file=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
  if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 2097152 -or $file.Extension -ine '.zip'){throw 'Ungültiges Plugin-ZIP.'}
  $parent=$file.Directory;while($parent){if($parent.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter ZIP-Pfad.'};$parent=$parent.Parent}
  $bytes=[IO.File]::ReadAllBytes($file.FullName);if($bytes.Length -gt 2097152){throw 'ZIP zu groß.'}
  $sha=[Security.Cryptography.SHA256]::Create();try{$hash=[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')}finally{$sha.Dispose()}
  if($Confirmed -and (!$Stamp -or $Stamp -cne $hash)){throw 'Vorschau veraltet.'}
  Add-Type -AssemblyName System.IO.Compression
  $stream=[IO.MemoryStream]::new($bytes,$false);$archive=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Read,$false)
  try{
   if($archive.Entries.Count -ne 2){throw 'ZIP muss genau plugin.json und main.ps1 enthalten.'}
   $entries=@{};foreach($e in $archive.Entries){
    if($e.FullName -cnotin @('plugin.json','main.ps1') -or $entries.ContainsKey($e.FullName) -or $e.Length -gt 1048576 -or (($e.ExternalAttributes -shr 16) -band 0xF000) -eq 0xA000 -or ($e.ExternalAttributes -band 0x400)){throw 'Ungültiger ZIP-Inhalt.'}
    $entries[$e.FullName]=$e
   }
   if(!$entries.ContainsKey('plugin.json') -or !$entries.ContainsKey('main.ps1') -or $entries['plugin.json'].Length -gt 16384){throw 'Plugin-Dateien fehlen.'}
   $reader=[IO.StreamReader]::new($entries['plugin.json'].Open(),[Text.UTF8Encoding]::new($false,$true));try{$json=$reader.ReadToEnd()}finally{$reader.Dispose()}
   Test-TGFCommunityManifestKeys $json
   $m=$json|ConvertFrom-Json -ErrorAction Stop
   $keys=@('id','name','nameDE','description','descriptionDE','author','version','category','tags','riskLevel')
   if(!$m -or $m -is [array] -or @($m.PSObject.Properties).Count -ne $keys.Count -or @($keys|Where-Object {$_ -cnotin $m.PSObject.Properties.Name}).Count){throw 'Ungültige Manifestfelder.'}
   if($m.id -isnot [string] -or $m.id -cnotmatch '\A[a-z0-9][a-z0-9-]{1,39}\z' -or $m.id -match '^(tgf-|(?:con|prn|aux|nul|com[1-9]|lpt[1-9])$)'){throw 'Ungültige oder reservierte Kennung.'}
   foreach($key in 'name','nameDE','description','descriptionDE','author','category'){if($m.$key -isnot [string] -or [string]::IsNullOrWhiteSpace($m.$key) -or $m.$key.Length -gt 400 -or $m.$key -match '[\x00-\x1f]'){throw 'Ungültiger Manifesttext.'}}
   if($m.version -isnot [string] -or $m.version -cnotmatch '\A\d{1,4}\.\d{1,4}\.\d{1,4}\z' -or $m.riskLevel -cnotin 'Safe','Fast','Experimental' -or $m.tags -isnot [array] -or $m.tags.Count -gt 12){throw 'Ungültige Manifestdaten.'}
   foreach($tag in $m.tags){if($tag -isnot [string] -or $tag -cnotmatch '\A[a-zA-Z0-9-]{1,30}\z'){throw 'Ungültiges Tag.'}}
   $installed=[IO.Path]::GetFullPath($script:PluginConfig.InstalledPath);$dir=Get-Item -LiteralPath $installed -Force -ErrorAction Stop
   while($dir){if($dir.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Plugin-Pfad.'};$dir=$dir.Parent}
   $dest=Join-Path $installed $m.id;if(Test-Path -LiteralPath $dest){throw 'Plugin-Kennung bereits vorhanden.'}
   $stage=Join-Path $installed ('.community-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($stage)
   $main=Join-Path $stage 'main.ps1';$input=$entries['main.ps1'].Open();$output=[IO.File]::Open($main,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$input.CopyTo($output)}finally{$output.Dispose();$input.Dispose()}
   $sig=Get-AuthenticodeSignature -LiteralPath $main -ErrorAction Stop
   if($sig.Status -ne 'Valid' -or !$sig.SignerCertificate){throw 'main.ps1 besitzt keine gültige vertrauenswürdige Authenticode-Signatur.'}
   $publisher=[string]$sig.SignerCertificate.Subject
   if($Preview){return [pscustomobject]@{Success=$true;Changed=$false;Stamp=$hash;Id=$m.id;Publisher=$publisher;Message='Signiertes Skript geprüft. ZIP und Manifest sind nicht separat signiert.'}}
   $manifest=[ordered]@{};foreach($key in $keys){$manifest[$key]=$m.$key};$manifest.enabled=$false;$manifest.verified=$false;$manifest.official=$false;$manifest.installedDate=[datetime]::UtcNow.ToString('o')
   [IO.File]::WriteAllText((Join-Path $stage 'plugin.json'),($manifest|ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
   if((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash -cne $hash){throw 'ZIP zwischenzeitlich geändert.'}
   $again=Get-AuthenticodeSignature -LiteralPath $main -ErrorAction Stop
   if($again.Status -ne 'Valid' -or $again.SignerCertificate.Thumbprint -cne $sig.SignerCertificate.Thumbprint){throw 'Signatur hat sich geändert.'}
   [IO.Directory]::Move($stage,$dest);$stage=$null
   return [pscustomobject]@{Success=$true;Changed=$true;Stamp=$hash;Id=$m.id;Publisher=$publisher;Message='Plugin deaktiviert installiert. Skript nicht ausgeführt.'}
  }finally{$archive.Dispose();$stream.Dispose()}
 }catch{return [pscustomobject]@{Success=$false;Changed=$false;Stamp='';Id='';Publisher='';Message=$_.Exception.Message}}
 finally{if($stage -and (Test-Path -LiteralPath $stage)){Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction Stop}}
}
