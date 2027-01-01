#Requires -Version 5.1
# ID-only online exchange. Transport and token storage are separate for offline tests.
function Get-TGFOnlineBaseUri { 'https://thegeekfreaks.de/wp-json/tgf5/v1' }
function Get-TGFOnlineFailure {
 param([Exception]$Exception)
 $failure=$Exception
 while($failure -and $failure -isnot [Net.WebException]){$failure=$failure.InnerException}
 if(!$failure){return 'Ungültige Antwort vom Community-Dienst.'}
 if($failure.Status -in 'SecureChannelFailure','TrustFailure'){return 'Windows konnte die sichere Verbindung zur Community nicht bestätigen. Prüfe Datum, Uhrzeit und Zertifikat.'}
 if($failure.Response){
  try{
   $code=[int]$failure.Response.StatusCode
   if($code -eq 429){return 'Zu viele Anfragen. Bitte versuche es später erneut.'}
   if($code -in 400,413,415,422){return 'Die Community hat die Anfrage abgelehnt. Bitte prüfe die Eingaben.'}
   return 'Der Community-Dienst ist derzeit nicht verfügbar. Bitte versuche es später erneut.'
  }finally{$failure.Response.Dispose()}
 }
 return 'Die Toplisten sind gerade nicht erreichbar. Prüfe deine Verbindung oder versuche es später erneut. Lokale Profile kannst du weiterhin prüfen.'
}
function Invoke-TGFOnlineTransport {
 param([ValidateSet('GET','POST')][string]$Method,[string]$Path,$Body)
 $base=Get-TGFOnlineBaseUri
 $uri=[uri]($base.TrimEnd('/')+$Path)
 if($uri.Scheme -cne 'https' -or $uri.UserInfo -or $uri.Fragment){throw 'Ungültiges Online-Ziel.'}
 $request=[Net.HttpWebRequest]::Create($uri);$request.Method=$Method;$request.AllowAutoRedirect=$false
 $request.Timeout=15000;$request.ReadWriteTimeout=15000;$request.Accept='application/json'
 $request.UserAgent='TGF-Tuning-Pack/5.0.1'
 $request.CachePolicy=[Net.Cache.RequestCachePolicy]::new([Net.Cache.RequestCacheLevel]::NoCacheNoStore)
 $response=$null
 if($Method -eq 'POST'){
  $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Body -Depth 8 -Compress))
  if($bytes.Length -gt 16384){throw 'Anfrage zu groß.'}
  $request.ContentType='application/json; charset=utf-8';$request.ContentLength=$bytes.Length
 }
 try{
  # Never replay a publication or removal after an ambiguous response.
  if($Method -eq 'POST'){
   $s=$request.GetRequestStream();try{$s.Write($bytes,0,$bytes.Length)}finally{$s.Dispose()}
  }
  $response=$request.GetResponse()
  if(([int]$response.StatusCode -ne 200 -and !($Path -ceq '/share' -and [int]$response.StatusCode -eq 201)) -or $response.ContentLength -gt 2097152 -or $response.ContentType -notmatch '^application/json(?:\s*;|$)'){throw 'Ungültige oder zu große Serverantwort.'}
  $stream=$response.GetResponseStream();$memory=[IO.MemoryStream]::new()
  try{
   $buffer=New-Object byte[] 8192
   while(($n=$stream.Read($buffer,0,$buffer.Length)) -gt 0){
    if($memory.Length+$n -gt 2097152){throw 'Serverantwort zu groß.'}
    $memory.Write($buffer,0,$n)
   }
   $json=[Text.UTF8Encoding]::new($false,$true).GetString($memory.ToArray())
   if(!$json.TrimStart().StartsWith('{')){throw 'Ungültige Antwort vom Community-Dienst.'}
   return ($json|ConvertFrom-Json -ErrorAction Stop)
  }finally{$stream.Dispose();$memory.Dispose()}
 }catch{
  if($_.Exception.Message -in 'Ungültige oder zu große Serverantwort.','Serverantwort zu groß.'){throw}
  throw (Get-TGFOnlineFailure $_.Exception)
 }finally{
  if($response){$response.Dispose()}
  if($Method -eq 'POST'){[Array]::Clear($bytes,0,$bytes.Length)}
 }
}
function Assert-TGFOnlineText {
 param($Value,[int]$Max,[int]$Min=0,[string]$Field='Text')
 if($Value -isnot [string] -or $Value.Length -lt $Min -or $Value.Length -gt $Max -or ($Value -and $Value -cnotmatch '^[\p{L}\p{M}\p{N} _-]+$') -or ($Value -and $Value.Trim() -cne $Value)){throw "Ungültiges Feld: $Field"}
}
function Assert-TGFOnlineNumber {
 param($Value,[decimal]$Min,[decimal]$Max,[switch]$Integer)
 if($Value -isnot [ValueType] -or $Value -is [bool] -or $Value -is [char]){throw 'Ungültige Zahl.'}
 try{$v=[decimal]$Value}catch{throw 'Ungültige Zahl.'}
 if($v -lt $Min -or $v -gt $Max -or ($Integer -and [decimal]::Truncate($v) -ne $v)){throw 'Zahl außerhalb des Bereichs.'}
}
function Assert-TGFOnlineFields {
 param($Object,[string[]]$Names)
 if($null -eq $Object -or $Object -is [array] -or $Object -is [string]){throw 'Ungültiges Datenobjekt.'}
 $actual=if($Object -is [Collections.IDictionary]){@($Object.Keys)}else{@($Object.PSObject.Properties.Name)}
 if($actual.Count -ne $Names.Count){throw 'Unerwartete Datenfelder.'}
 foreach($name in $Names){if(@($actual|Where-Object {$_ -ceq $name}).Count -ne 1){throw 'Unerwartete Datenfelder.'}}
}
function Get-TGFOnlineCatalogIndex {
 $allowed=@{};foreach($t in @(Get-TGFTweakCatalog)){if($null -eq $t.Quality -or $t.Quality.Blocked -isnot [bool]){throw 'Katalogqualität nicht verfügbar.'};if(-not $t.Quality.Blocked){$allowed[$t.Id]=$t.Id}};return $allowed
}
function New-TGFOnlinePayload {
 param([ValidateSet('system','cpu','dns','profile')][string]$Kind,[string]$Alias,$Score,[string]$ProfileName='', [string[]]$TweakIds=@(),[switch]$ShareProfile,[string]$CpuClass='',[string]$GpuClass='',[string]$WindowsBuild,[int]$Runs=1,[string]$Provider='', [hashtable]$CatalogIndex,[switch]$AllowUnavailableIds)
 Assert-TGFOnlineText $Alias 24 2 'Alias';if($Alias -notmatch '[\p{L}\p{N}]'){throw 'Der Alias muss mindestens einen Buchstaben oder eine Ziffer enthalten.'};Assert-TGFOnlineText $CpuClass 40 0 'CPU';Assert-TGFOnlineText $GpuClass 40 0 'GPU';Assert-TGFOnlineText $Provider 40 0 'Anbieter'
 if($WindowsBuild -cnotmatch '^\d{4,6}$'){throw 'Ungültiger Windows-Build.'}
 Assert-TGFOnlineNumber $Runs 1 1000 -Integer
 $max= switch($Kind){system{5000} cpu{1000} dns{60000} profile{0} default{throw 'Ungültige Rangliste.'}}
 Assert-TGFOnlineNumber $Score 0 $max
 if($Kind -eq 'profile' -and -not $ShareProfile){throw 'Profile müssen ausdrücklich freigegeben werden.'}
 $ids=@()
 if($ShareProfile){
  if($ProfileName -cnotmatch '\A[\p{L}\p{M}\p{N} _-]{1,60}\z' -or $ProfileName.Trim() -cne $ProfileName){throw 'Profilname nur mit Buchstaben, Ziffern, Leerzeichen, Bindestrich oder Unterstrich.'}
  if($TweakIds.Count -lt 1 -or $TweakIds.Count -gt 300){throw 'Profil muss 1 bis 300 IDs enthalten.'}
  $allowed=if($null -ne $CatalogIndex){$CatalogIndex}else{Get-TGFOnlineCatalogIndex}
  $seen=@{};foreach($id in $TweakIds){if($id -cnotmatch '^TGF-[A-Za-z0-9-]{1,120}$' -or $seen.ContainsKey($id) -or (-not $AllowUnavailableIds -and (-not $allowed.ContainsKey($id) -or $allowed[$id] -cne $id))){throw 'Unbekannte, gesperrte oder doppelte Tweak-ID.'};$seen[$id]=$true;$ids+=$id}
  $ids=@($ids|Sort-Object)
 }elseif($ProfileName -or $TweakIds.Count){throw 'Ohne Freigabe dürfen keine Profildaten übertragen werden.'}
 return [pscustomobject][ordered]@{kind=$Kind;alias=$Alias;score=$Score;profileName=$ProfileName;profileShared=[bool]$ShareProfile;tweakIds=@($ids);cpuClass=$CpuClass;gpuClass=$GpuClass;windowsBuild=$WindowsBuild;runs=$Runs;provider=$Provider}
}
function Assert-TGFOnlinePayload {
 param($Payload,[hashtable]$CatalogIndex,[switch]$AllowUnavailableIds)
 Assert-TGFOnlineFields $Payload @('kind','alias','score','profileName','profileShared','tweakIds','cpuClass','gpuClass','windowsBuild','runs','provider')
 foreach($key in @('kind','alias','profileName','cpuClass','gpuClass','windowsBuild','provider')){if($Payload.$key -isnot [string]){throw 'Ungültiger Texttyp.'}}
 if($Payload.profileShared -isnot [bool] -or $Payload.tweakIds -isnot [array]){throw 'Ungültiger Profilstatus.'}
 foreach($id in $Payload.tweakIds){if($id -isnot [string]){throw 'Ungültiger ID-Typ.'}}
 Assert-TGFOnlineNumber $Payload.runs 1 1000 -Integer
 $null=New-TGFOnlinePayload -Kind $Payload.kind -Alias $Payload.alias -Score $Payload.score -ProfileName $Payload.profileName -ShareProfile:$Payload.profileShared -TweakIds $Payload.tweakIds -CpuClass $Payload.cpuClass -GpuClass $Payload.gpuClass -WindowsBuild $Payload.windowsBuild -Runs $Payload.runs -Provider $Payload.provider -CatalogIndex $CatalogIndex -AllowUnavailableIds:$AllowUnavailableIds
}
function Test-TGFOnlineId {param([string]$Id) return $Id -cmatch '^[0-9a-f]{32}$'}
function Get-TGFOnlineBoard {
 param([ValidateSet('system','cpu','dns','profile')][string]$Kind,[ValidateSet('week','month','all')][string]$Period='week',[ValidateRange(1,100)][int]$Limit=25,[ref]$Skipped)
 if($Skipped){$Skipped.Value=0}
 $data=Invoke-TGFOnlineTransport GET "/boards/$Kind`?period=$Period&limit=$Limit" $null
 Assert-TGFOnlineFields $data @('ok','rows');if($data.ok -isnot [bool] -or -not $data.ok -or $data.rows -isnot [array] -or $data.rows.Count -gt $Limit){throw 'Ungültige Ranglistenantwort.'}
 if(!$data.rows.Count){return}
 $catalog=Get-TGFOnlineCatalogIndex
 $rows=@();foreach($row in $data.rows){
  try{
  Assert-TGFOnlineFields $row @('id','kind','alias','date','rank','score','profileName','profileShared','tweakIds','cpuClass','gpuClass','windowsBuild','runs','provider')
  if(-not (Test-TGFOnlineId $row.id) -or $row.kind -cne $Kind -or $row.date -isnot [string] -or $row.date -cnotmatch '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{1,7})?Z$'){throw 'Ungültige Ranglistenzeile.'}
  $date=[DateTimeOffset]::MinValue;if(-not [DateTimeOffset]::TryParse($row.date,[ref]$date)){throw 'Ungültiges Datum.'}
  Assert-TGFOnlineNumber $row.rank 1 2147483647 -Integer
  $payload=[ordered]@{};foreach($key in @('kind','alias','score','profileName','profileShared','tweakIds','cpuClass','gpuClass','windowsBuild','runs','provider')){$payload[$key]=$row.$key}
  Assert-TGFOnlinePayload $payload -CatalogIndex $catalog -AllowUnavailableIds
  $unavailable=$false;foreach($id in $row.tweakIds){if(-not $catalog.ContainsKey($id) -or $catalog[$id] -cne $id){$unavailable=$true;break}}
  $row | Add-Member -NotePropertyName ProfileUnavailable -NotePropertyValue $unavailable
  $rows+=$row
  }catch{
   # The UI can retain the original server ranks when an older client cannot
   # parse an individual row. Strict callers still reject the complete result.
   if(!$Skipped){throw}
   $Skipped.Value++
  }
 }
 if($data.rows.Count -and !$rows.Count){throw 'Die Antwort enthält keine verwendbaren Ranglisteneinträge.'}
 return $rows
}
function Get-TGFOnlineTokenPath {param([string]$Id) if(-not (Test-TGFOnlineId $Id)){throw 'Ungültige ID.'};Join-Path (Join-Path $env:LOCALAPPDATA 'TGF5\online') "$Id.dat"}
function Save-TGFOnlineToken {
 param([string]$Id,[string]$Token,$Payload)
 Add-Type -AssemblyName System.Security
 $path=Get-TGFOnlineTokenPath $Id;$dir=Split-Path -Parent $path;[void][IO.Directory]::CreateDirectory($dir)
 $plain=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject @{id=$Id;token=$Token;kind=$Payload.kind;alias=$Payload.alias} -Compress))
 $cipher=[Security.Cryptography.ProtectedData]::Protect($plain,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
 $stream=New-Object IO.FileStream($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$stream.Write($cipher,0,$cipher.Length);$stream.Flush($true)}finally{$stream.Dispose();[Array]::Clear($plain,0,$plain.Length)}
}
function Read-TGFOnlineToken {
 param([string]$Id)
 Add-Type -AssemblyName System.Security
 $path=Get-TGFOnlineTokenPath $Id;$file=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($file.Length -gt 8192 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige lokale Eintragsdatei.'}
 $plain=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($path),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
 try{$entry=[Text.Encoding]::UTF8.GetString($plain)|ConvertFrom-Json -ErrorAction Stop}finally{[Array]::Clear($plain,0,$plain.Length)}
 Assert-TGFOnlineFields $entry @('id','token','kind','alias');if($entry.id -cne $Id -or $entry.token -cnotmatch '^[0-9a-f]{64}$' -or $entry.kind -cnotin 'system','cpu','dns','profile'){throw 'Ungültige lokale Eintragsdatei.'};Assert-TGFOnlineText $entry.alias 24 2 'Alias';return $entry
}
function Get-TGFOnlineSha256Hex {
 param([string]$Text)
 $sha=[Security.Cryptography.SHA256]::Create();try{$hash=$sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($Text));return ([BitConverter]::ToString($hash).Replace('-','').ToLowerInvariant())}finally{$sha.Dispose()}
}
function New-TGFOnlineSecret {
 $bytes=New-Object byte[] 32;$rng=[Security.Cryptography.RandomNumberGenerator]::Create()
 try{$rng.GetBytes($bytes);return ([BitConverter]::ToString($bytes).Replace('-','').ToLowerInvariant())}finally{$rng.Dispose();[Array]::Clear($bytes,0,$bytes.Length)}
}
function Send-TGFOnlineEntry {
 param($Payload,[switch]$Confirmed)
 if(-not $Confirmed){throw 'Ausdrückliche Freigabe erforderlich.'};Assert-TGFOnlinePayload $Payload
 $token=New-TGFOnlineSecret;$hash=Get-TGFOnlineSha256Hex $token;$id=(Get-TGFOnlineSha256Hex ('tgf5-id:'+$hash)).Substring(0,32)
 Save-TGFOnlineToken $id $token $Payload
 $body=[ordered]@{};foreach($key in @('kind','alias','score','profileName','profileShared','tweakIds','cpuClass','gpuClass','windowsBuild','runs','provider')){$body[$key]=$Payload.$key};$body.deleteHash=$hash
 try{
  $response=Invoke-TGFOnlineTransport POST '/share' $body
  Assert-TGFOnlineFields $response @('ok','id')
  if($response.ok -isnot [bool] -or !$response.ok -or $response.id -cne $id){throw 'Ungültige Antwort vom Community-Dienst.'}
 }catch{throw 'Übertragung nicht bestätigt. Das Löschrecht bleibt unter „Meine Einträge“ erhalten. Prüfe die Liste, bevor du erneut sendest.'}
 [pscustomobject]@{Success=$true;Id=$id;Message='Eintrag veröffentlicht. Das Löschrecht wurde vorher lokal geschützt gespeichert.'}
}
function Get-TGFOnlineOwnEntries {
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5\online';if(-not (Test-Path -LiteralPath $dir)){return @()}
 foreach($file in @(Get-ChildItem -LiteralPath $dir -Filter '*.dat' -File -ErrorAction Stop)){
  if($file.BaseName -cnotmatch '\A[0-9a-f]{32}\z'){continue}
  try{$e=Read-TGFOnlineToken $file.BaseName;[pscustomobject]@{id=$e.id;kind=$e.kind;alias=$e.alias;Unreadable=$false}}
  catch{[pscustomobject]@{id=$file.BaseName;kind='';alias='';Unreadable=$true}}
 }
}
function Remove-TGFOnlineEntry {
 param([string]$Id,[switch]$Confirmed)
 if(-not $Confirmed){throw 'Ausdrückliche Bestätigung erforderlich.'};$entry=Read-TGFOnlineToken $Id
 try{$response=Invoke-TGFOnlineTransport POST '/remove' @{id=$Id;deleteToken=$entry.token}}catch{throw 'Löschung fehlgeschlagen oder unklar; vor Wiederholung Status prüfen.'}
 Assert-TGFOnlineFields $response @('ok');if($response.ok -isnot [bool] -or -not $response.ok){throw 'Löschung nicht bestätigt; lokales Löschrecht bleibt erhalten.'}
 Remove-Item -LiteralPath (Get-TGFOnlineTokenPath $Id) -ErrorAction Stop
 [pscustomobject]@{Success=$true;Id=$Id;Message='Eintrag gelöscht und lokales Löschrecht entfernt.'}
}
function ConvertTo-TGFOnlineProfile {
 param($Row)
 if($Row.ProfileUnavailable -eq $true){throw 'Profil enthält lokal unbekannte oder gesperrte Tweak-IDs und kann nicht importiert werden.'}
 if($Row.profileShared -isnot [bool] -or -not $Row.profileShared){throw 'Kein freigegebenes Profil.'}
 $payload=[ordered]@{};foreach($key in @('kind','alias','score','profileName','profileShared','tweakIds','cpuClass','gpuClass','windowsBuild','runs','provider')){$payload[$key]=$Row.$key};Assert-TGFOnlinePayload $payload
 [pscustomobject]@{formatVersion=2;name=$Row.profileName;tweaks=@($Row.tweakIds)}
}
