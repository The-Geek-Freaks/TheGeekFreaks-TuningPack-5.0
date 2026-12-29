#Requires -Version 5.1
# Only the fixed statistics namespace is eligible. Import data never controls a domain or address.
function Get-TGFHostsDigest {
 param([byte[]]$Bytes)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{return [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-','')}finally{$sha.Dispose()}
}
function Get-TGFAnalyticsDomains {
 $path=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\adobe-analytics.json'
 $f=Get-Item -LiteralPath $path -ErrorAction Stop
 if($f.Length -gt 100KB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige lokale Domainliste.'}
 $data=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 $domains=[string[]]$data.Hosts
 if($data.Format -cne 'tgf-analytics-domains-v1' -or $domains.Count -ne 595 -or @($domains|Where-Object {$_ -cnotmatch '\A(?:[a-z0-9-]+\.)*adobestats\.io\z'}).Count){throw 'Domainliste enthält fremde oder fehlende Einträge.'}
 $hash=Get-TGFHostsDigest ([Text.Encoding]::ASCII.GetBytes(($domains -join [char]10)))
 if($hash -cne 'A3304B3A2487E416D90420A59699DD1D67E7E6E1FD2E2558252E61F74E620541'){throw 'Die geprüfte Domainliste wurde geändert.'}
 return $domains
}
function Get-TGFAnalyticsPlan {
 param([AllowEmptyCollection()][byte[]]$Bytes,[string[]]$Domains)
 if($Bytes.Length -gt 8MB -or [array]::IndexOf($Bytes,[byte]0) -ge 0){throw 'Größe oder Codierung der hosts-Datei wird nicht unterstützt.'}
 $text=[Text.Encoding]::ASCII.GetString($Bytes)
 $mark='# TGF5 ADOBE ANALYTICS '
 $lf=[Environment]::NewLine
 $first=$text.IndexOf($mark,[StringComparison]::Ordinal)
 $prefixLength=$Bytes.Length
 if($first -ge 0){
  $prefixLength=$first-$lf.Length
  if($prefixLength -lt 0 -or $text.IndexOf($mark,$first+1,[StringComparison]::Ordinal) -ge 0){throw 'Die TGF-Markierung ist nicht eindeutig.'}
 }
 $prefix=[byte[]]::new($prefixLength)
 [array]::Copy($Bytes,$prefix,$prefixLength)
 $existing=@{}
 foreach($line in ($text.Substring(0,$prefixLength) -split '\r?\n')){
  $tokens=@(($line.Split('#')[0].Trim()) -split '\s+')
  foreach($word in ($tokens|Select-Object -Skip 1)){$existing[$word.TrimEnd('.')]=$true}
 }
 $entries=@(foreach($hostName in $Domains){if(!$existing.ContainsKey($hostName)){"0.0.0.0 $hostName"}})
 $trailer=$lf+$mark+(Get-TGFHostsDigest $prefix)+$lf+($entries -join $lf)+$lf+'# END TGF5 ADOBE ANALYTICS'+$lf
 $bytesToAppend=[Text.Encoding]::ASCII.GetBytes($trailer)
 if($first -ge 0 -and $text.Substring($prefixLength) -cne $trailer){throw 'Die hosts-Datei hat sich seit der Übernahme geändert. Fremde Einträge bleiben erhalten.'}
 if($first -lt 0 -and $Bytes.Length+$bytesToAppend.Length -gt 8MB){throw 'Nicht genügend Platz im zugelassenen Dateiumfang.'}
 return [pscustomobject]@{Active=($first -ge 0);Count=$entries.Count;Before=$prefix;Append=$bytesToAppend;Digest=(Get-TGFHostsDigest $Bytes)}
}
function Read-TGFHostsBytes {
 param($Stream)
 if($Stream.Length -gt 8MB){throw 'Die hosts-Datei ist größer als 8 MiB.'}
 $Stream.Position=0
 $buf=[byte[]]::new([int]$Stream.Length)
 $pos=0
 while($pos -lt $buf.Length){
  $n=$Stream.Read($buf,$pos,($buf.Length-$pos))
  if(!$n){throw 'Die hosts-Datei ist nicht vollständig lesbar.'}
  $pos+=$n
 }
 return ,$buf
}
function Invoke-TGFAnalyticsFilter {
 [CmdletBinding()]param([ValidateSet('Preview','Apply','Undo')][string]$Action,[switch]$Confirmed,[string]$PreviewToken)
 if($Action -ne 'Preview'){
  if(!$Confirmed -or !$PreviewToken){throw 'Geprüfte Vorschau und Bestätigung fehlen.'}
  Assert-TGFWriteAccess
 }
 $list=@(Get-TGFAnalyticsDomains)
 $path=Join-Path ([Environment]::SystemDirectory) 'drivers\etc\hosts'
 $part=$path
 while($part){
  if([IO.File]::GetAttributes($part) -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfte hosts-Dateipfade sind nicht zulässig.'}
  $part=[IO.Path]::GetDirectoryName($part)
 }
 $access=if($Action -eq 'Preview'){[IO.FileAccess]::Read}else{[IO.FileAccess]::ReadWrite}
 $stream=[IO.File]::Open($path,[IO.FileMode]::Open,$access,[IO.FileShare]::Read)
 try{
  $bytes=Read-TGFHostsBytes $stream
  $plan=Get-TGFAnalyticsPlan $bytes $list
  if($Action -eq 'Preview'){
   return [pscustomobject]@{Success=$true;Changed=$false;Message="Lokale hosts-Datei · $($plan.Count) Statistikadressen von 595. Bereits eingetragene Namen bleiben erhalten. Filter aktiv: $($plan.Active). Die Sperre gilt für alle Konten. Programme mit eigener DNS-Auflösung können sie umgehen.";PreviewToken=$plan.Digest;HasBackup=$plan.Active;CanApply=(!$plan.Active -and $plan.Count -gt 0)}
  }
  if($plan.Digest -cne $PreviewToken){throw 'Die hosts-Datei wurde nach der Vorschau geändert.'}
  if(($Action -eq 'Undo') -ne $plan.Active){throw 'Keine passende Änderung für diesen Schritt vorhanden.'}
  if($Action -eq 'Apply' -and !$plan.Count){throw 'Keine freien Zielnamen.'}
  $target=if($Action -eq 'Apply'){[byte[]]($plan.Before+$plan.Append)}else{$plan.Before}
  if($null -eq $target){$target=[byte[]]::new(0)}
  try{
   if($Action -eq 'Apply'){
    $stream.Position=$stream.Length
    $stream.Write($plan.Append,0,$plan.Append.Length)
   }else{$stream.SetLength($plan.Before.Length)}
   $stream.Flush($true)
   if((Get-TGFHostsDigest (Read-TGFHostsBytes $stream)) -cne (Get-TGFHostsDigest $target)){throw 'Rücklesen der hosts-Datei fehlgeschlagen.'}
  }catch{
   $stream.Position=0;$stream.Write($bytes,0,$bytes.Length);$stream.SetLength($bytes.Length);$stream.Flush($true)
   throw
  }
 }finally{$stream.Dispose()}
 $note=if($Action -eq 'Undo'){'Ursprüngliche hosts-Datei bytegenau bestätigt.'}else{'Statistikfilter gesetzt und zurückgelesen.'}
 try{Clear-DnsClientCache -ErrorAction Stop}catch{$note+=' Der DNS-Cache konnte nicht geleert werden.'}
 [pscustomobject]@{Success=$true;Changed=$true;Message=$note}
}
