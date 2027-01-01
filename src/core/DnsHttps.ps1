#Requires -Version 5.1
# RFC 8484 wire-format DoH GET. This module never changes DNS settings or publishes results.
function Get-TGFDohEndpoints {
 @(
  [pscustomobject]@{Id='Cloudflare';Name='Cloudflare';Uri='https://cloudflare-dns.com/dns-query';Purpose='Ungefiltert';Source='https://developers.cloudflare.com/1.1.1.1/encryption/dns-over-https/make-api-requests/'}
  [pscustomobject]@{Id='Google';Name='Google';Uri='https://dns.google/dns-query';Purpose='Ungefiltert';Source='https://developers.google.com/speed/public-dns/docs/doh/'}
  [pscustomobject]@{Id='Quad9';Name='Quad9';Uri='https://dns.quad9.net/dns-query';Purpose='Malwarefilter';Source='https://docs.quad9.net/services/'}
  [pscustomobject]@{Id='DNSSB';Name='DNS.SB';Uri='https://doh.dns.sb/dns-query';Purpose='Ungefiltert';Source='https://dns.sb/doh/'}
  [pscustomobject]@{Id='AdGuard';Name='AdGuard DNS';Uri='https://dns.adguard-dns.com/dns-query';Purpose='Werbefilter';Source='https://adguard-dns.io/en/public-dns.html'}
  [pscustomobject]@{Id='ControlD';Name='Control D';Uri='https://freedns.controld.com/p0';Purpose='Ungefiltert';Source='https://docs.controld.com/docs/free-dns'}
  [pscustomobject]@{Id='DnsForge';Name='dnsforge · Normal';Uri='https://dnsforge.de/dns-query';Purpose='Werbung';Source='https://dnsforge.de/'}
  [pscustomobject]@{Id='DnsForgeClean';Name='dnsforge · Clean';Uri='https://clean.dnsforge.de/dns-query';Purpose='Familie';Source='https://dnsforge.de/'}
  [pscustomobject]@{Id='DnsForgeHard';Name='dnsforge · Hard';Uri='https://hard.dnsforge.de/dns-query';Purpose='Werbung';Source='https://dnsforge.de/'}
  [pscustomobject]@{Id='DnsForgeBlank';Name='dnsforge · Blank';Uri='https://blank.dnsforge.de/dns-query';Purpose='Ungefiltert';Source='https://dnsforge.de/'}
  [pscustomobject]@{Id='FFMUC';Name='Freifunk München';Uri='https://doh.ffmuc.net/dns-query';Purpose='Ungefiltert';Source='https://www.ffmuc.net/dns-privacy/'}
  [pscustomobject]@{Id='DismailOne';Name='Dismail · 1';Uri='https://fdns1.dismail.de/dns-query';Purpose='Werbung';Source='https://dismail.de/info.html'}
  [pscustomobject]@{Id='DismailTwo';Name='Dismail · 2';Uri='https://fdns2.dismail.de/dns-query';Purpose='Werbung';Source='https://dismail.de/info.html'}
  [pscustomobject]@{Id='DigitaleGesellschaft';Name='Digitale Gesellschaft';Uri='https://dns.digitale-gesellschaft.ch/dns-query';Purpose='Ungefiltert';Source='https://www.digitale-gesellschaft.ch/dns/'}
  [pscustomobject]@{Id='LibreDNS';Name='LibreDNS';Uri='https://doh.libredns.gr/dns-query';Purpose='Ungefiltert';Source='https://libredns.gr/'}
  [pscustomobject]@{Id='UncensoredAny';Name='UncensoredDNS · Anycast';Uri='https://anycast.uncensoreddns.org/dns-query';Purpose='Ungefiltert';Source='https://blog.uncensoreddns.org/dns-servers/'}
  [pscustomobject]@{Id='UncensoredUni';Name='UncensoredDNS · Unicast';Uri='https://unicast.uncensoreddns.org/dns-query';Purpose='Ungefiltert';Source='https://blog.uncensoreddns.org/dns-servers/'}
 )
}
function New-TGFDohPacket {
 param([Parameter(Mandatory)][string]$Domain)
 if($Domain -cnotin @(Get-TGFDnsDomains)){throw 'Unbekannter DoH-Testname.'}
 $bytes=[Collections.Generic.List[byte]]::new()
 $bytes.AddRange([byte[]]@(0,0,1,0,0,1,0,0,0,0,0,0))
 foreach($label in $Domain.Split('.')){$part=[Text.Encoding]::ASCII.GetBytes($label);$bytes.Add([byte]$part.Length);$bytes.AddRange($part)}
 $bytes.AddRange([byte[]]@(0,0,1,0,1))
 return ,$bytes.ToArray()
}
function New-TGFDohRequest {
 param([string]$Uri)
 $request=[Net.WebRequest]::Create($Uri)
 if($request -isnot [Net.HttpWebRequest]){throw 'Ungültiges DoH-Ziel.'}
 $request.Method='GET';$request.Accept='application/dns-message';$request.AllowAutoRedirect=$false
 # Match the fresh connection used by the native HTTP/2 probe. TLS session reuse remains OS-managed.
 $request.KeepAlive=$false
 $request.ReadWriteTimeout=4000;$request.Timeout=4000
 $request.CachePolicy=[Net.Cache.RequestCachePolicy]::new([Net.Cache.RequestCacheLevel]::NoCacheNoStore)
 return $request
}
function Wait-TGFDohAsync {
 param($Async,[Diagnostics.Stopwatch]$Watch,[int]$TimeoutMs,[hashtable]$Sync)
 while(-not $Async.IsCompleted){
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
  $remaining=$TimeoutMs-$Watch.ElapsedMilliseconds
  if($remaining -le 0){throw [TimeoutException]::new('DoH-Zeitlimit überschritten.')}
  [void]$Async.AsyncWaitHandle.WaitOne([int][Math]::Min(150,$remaining))
 }
 if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
 if($Watch.ElapsedMilliseconds -ge $TimeoutMs){throw [TimeoutException]::new('DoH-Zeitlimit überschritten.')}
}
function New-TGFDohStopwatch {return [Diagnostics.Stopwatch]::StartNew()}
function Start-TGFQuad9NativeTask {
 param([string]$Encoded,[string]$Provider='Quad9')
 if(-not ('TGF.DohWinHttp' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'DnsHttpsNative.cs') -ErrorAction Stop}
 return [TGF.DohWinHttp]::Start($Encoded,$Provider)
}
function Invoke-TGFDohQuad9 {
 param([string]$Domain,[ValidateRange(500,10000)][int]$TimeoutMs=4000,[hashtable]$Sync=@{},[string]$Provider='Quad9')
 if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
 if($Sync.Quad9NativeInitError){return [pscustomobject]@{Domain=$Domain;Status=('WinHTTP nicht verfügbar: '+$Sync.Quad9NativeInitError);Ms=$null}}
 $packet=New-TGFDohPacket -Domain $Domain
 $encoded=[Convert]::ToBase64String($packet).TrimEnd('=').Replace('+','-').Replace('/','_')
 $watch=New-TGFDohStopwatch
 try{
  $task=Start-TGFQuad9NativeTask -Encoded $encoded -Provider $Provider
  while(-not $task.IsCompleted){
   if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen. Eine laufende WinHTTP-Anfrage kann mit Zeitlimit im Hintergrund auslaufen.')}
   if($watch.ElapsedMilliseconds -ge $TimeoutMs){return [pscustomobject]@{Domain=$Domain;Status='Timeout; WinHTTP räumt im Hintergrund auf';Ms=$null}}
   Start-Sleep -Milliseconds 50
  }
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
  if($watch.ElapsedMilliseconds -ge $TimeoutMs){return [pscustomobject]@{Domain=$Domain;Status='Timeout; WinHTTP räumt im Hintergrund auf';Ms=$null}}
  if($task.IsFaulted){throw $task.Exception.GetBaseException()}
  if($task.IsCanceled){throw 'WinHTTP-Auftrag wurde abgebrochen.'}
  $result=$task.Result
  if(-not $result.Http2 -or [string]::IsNullOrWhiteSpace([string]$result.Payload)){throw 'HTTP/2 oder Antwortdaten nicht bestätigt.'}
  if([double]::IsNaN([double]$result.Milliseconds) -or [double]::IsInfinity([double]$result.Milliseconds) -or [double]$result.Milliseconds -le 0 -or [double]$result.Milliseconds -gt $TimeoutMs){throw 'WinHTTP-Laufzeit ungültig oder Zeitlimit überschritten.'}
  $bytes=[Convert]::FromBase64String([string]$result.Payload)
  if($bytes.Length -gt 4096){throw 'DoH-Antwort überschreitet 4096 Bytes.'}
  $status=[TGF.DnsProbe]::Check($bytes,0,$Domain,1)
  return [pscustomobject]@{Domain=$Domain;Status=$status;Ms=if($status -eq 'OK'){[math]::Round([double]$result.Milliseconds,3)}else{$null}}
 }catch [OperationCanceledException]{throw}
 catch{return [pscustomobject]@{Domain=$Domain;Status=('WinHTTP-Fehler: '+$_.Exception.Message);Ms=$null}}
}
function Get-TGFDohWebError {
 param($Exception)
 $e=$Exception
 while($e){
  if($e -is [Net.WebException]){
   if($e.Status -eq [Net.WebExceptionStatus]::SecureChannelFailure){return 'TLS-Fehler: SecureChannelFailure; TLS-Aushandlung fehlgeschlagen. Ursache prüfen.'}
   if($e.Status -eq [Net.WebExceptionStatus]::TrustFailure){return 'TLS-Fehler: TrustFailure; Zertifikatsprüfung fehlgeschlagen. Ursache prüfen.'}
   $response=$e.Response
   try{if($response -and $null -ne $response.StatusCode){return ('HTTP '+[int]$response.StatusCode)}}finally{if($response){$response.Dispose()}}
   return ('HTTPS '+$e.Status)
  }
  $e=$e.InnerException
 }
 return ('Fehler: '+$Exception.Message)
}
function Test-TGFDnsSbNativeRequired {
 return [Environment]::OSVersion.Version.Build -lt 22000
}
function Initialize-TGFDnsSbNative {
 if(!('TGF.NativeEngine' -as [type])){
  Add-Type -Path @((Join-Path $PSScriptRoot 'NativeStamp.cs'),(Join-Path $PSScriptRoot 'NativeBridge.cs'),(Join-Path $PSScriptRoot 'FrameReader.cs')) -ErrorAction Stop
 }
 [TGF.NativeEngine]::Initialize($PSScriptRoot)
}
function Start-TGFDnsSbNativeTask {
 param([string]$Domain,[int]$TimeoutMs)
 return [TGF.NativeEngine]::QueryDnsSb($Domain,$TimeoutMs)
}
function Invoke-TGFDnsSbNative {
 param([string]$Domain,[int]$TimeoutMs,[hashtable]$Sync)
 if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
 try{
  Initialize-TGFDnsSbNative
  $watch=[Diagnostics.Stopwatch]::StartNew()
  $task=Start-TGFDnsSbNativeTask $Domain $TimeoutMs
  Wait-TGFDohAsync -Async $task -Watch $watch -TimeoutMs $TimeoutMs -Sync $Sync
  if($task.IsFaulted){throw $task.Exception.GetBaseException()}
  if($task.IsCanceled){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
  $bytes=$task.Result
  $watch.Stop()
  if($bytes -isnot [byte[]] -or $bytes.Length -lt 12 -or $bytes.Length -gt 4096){throw 'Ungültige DNS.SB-Antwortgröße.'}
  $status=[TGF.DnsProbe]::Check($bytes,0,$Domain,1)
  return [pscustomobject]@{Domain=$Domain;Status=$status;Ms=if($status -eq 'OK'){[math]::Round($watch.Elapsed.TotalMilliseconds,3)}else{$null}}
 }catch [OperationCanceledException]{throw}
 catch [TimeoutException]{return [pscustomobject]@{Domain=$Domain;Status='Timeout';Ms=$null}}
 catch{
  $err=$_.Exception.GetBaseException()
  $status=switch($err.NativeErrorCode){
   12002 {'Timeout'}
   12030 {'DNS.SB · HTTPS connection or certificate validation failed'}
   12152 {'DNS.SB · Invalid HTTP response or content type'}
   default {'DNS.SB · '+$err.Message}
  }
  return [pscustomobject]@{Domain=$Domain;Status=$status;Ms=$null}
 }
}
function Invoke-TGFDohQuery {
 param([Parameter(Mandatory)]$Endpoint,[Parameter(Mandatory)][string]$Domain,[ValidateRange(500,10000)][int]$TimeoutMs=4000,[hashtable]$Sync=@{})
 $known=@(Get-TGFDohEndpoints|Where-Object {$_.Id -ceq $Endpoint.Id -and $_.Uri -ceq $Endpoint.Uri})
 if($known.Count -ne 1){throw 'DoH-Ziel nicht auf der festen Anbieterliste.'}
 if($known[0].Id -ceq 'DNSSB' -and (Test-TGFDnsSbNativeRequired)){return Invoke-TGFDnsSbNative -Domain $Domain -TimeoutMs $TimeoutMs -Sync $Sync}
 if($known[0].Id -cin 'Quad9','DigitaleGesellschaft','DismailOne','DismailTwo','UncensoredAny','UncensoredUni'){return Invoke-TGFDohQuad9 -Domain $Domain -TimeoutMs $TimeoutMs -Sync $Sync -Provider $known[0].Id}
 $packet=New-TGFDohPacket -Domain $Domain
 $encoded=[Convert]::ToBase64String($packet).TrimEnd('=').Replace('+','-').Replace('/','_')
 $request=$null;$response=$null;$stream=$null;$buffer=[byte[]]::new(1024);$memory=[IO.MemoryStream]::new();$watch=[Diagnostics.Stopwatch]::StartNew()
 try{
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
  $request=New-TGFDohRequest -Uri ($known[0].Uri+'?dns='+$encoded)
  $async=$request.BeginGetResponse($null,$null)
  Wait-TGFDohAsync -Async $async -Watch $watch -TimeoutMs $TimeoutMs -Sync $Sync
  $response=$request.EndGetResponse($async)
  if([int]$response.StatusCode -ne 200){throw ('HTTP '+[int]$response.StatusCode)}
  if(([string]$response.ContentType -split ';',2)[0].Trim() -ine 'application/dns-message'){throw 'Unerwarteter DoH-Inhaltstyp.'}
  if($response.ContentLength -gt 4096){throw 'DoH-Antwort überschreitet 4096 Bytes.'}
  $stream=$response.GetResponseStream()
  do {
   $read=$stream.BeginRead($buffer,0,$buffer.Length,$null,$null)
   Wait-TGFDohAsync -Async $read -Watch $watch -TimeoutMs $TimeoutMs -Sync $Sync
   $n=$stream.EndRead($read)
   if(($memory.Length+$n) -gt 4096){throw 'DoH-Antwort überschreitet 4096 Bytes.'}
   if($n){$memory.Write($buffer,0,$n)}
  }while($n -gt 0)
  $watch.Stop();$status=[TGF.DnsProbe]::Check($memory.ToArray(),0,$Domain,1)
  return [pscustomobject]@{Domain=$Domain;Status=$status;Ms=if($status -eq 'OK'){[math]::Round($watch.Elapsed.TotalMilliseconds,3)}else{$null}}
 }catch [OperationCanceledException]{throw}
 catch [TimeoutException]{return [pscustomobject]@{Domain=$Domain;Status='Timeout';Ms=$null}}
 catch{return [pscustomobject]@{Domain=$Domain;Status=(Get-TGFDohWebError $_.Exception);Ms=$null}}
 finally{if($request){$request.Abort()};if($stream){$stream.Dispose()};if($response){$response.Dispose()};$memory.Dispose()}
}
function Start-TGFDohBenchmark {
 [CmdletBinding()]param([hashtable]$Sync=@{},[string[]]$EndpointIds=@())
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-NetworkLab-Active');$held=$false
 try{
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true}
  if(-not $held){throw 'Eine andere Netzwerkmessung läuft.'}
  if(-not ('TGF.DnsProbe' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'DnsProbe.cs') -ErrorAction Stop}
  $Sync.Quad9NativeInitError=$null
  if(-not ('TGF.DohWinHttp' -as [type])){try{Add-Type -Path (Join-Path $PSScriptRoot 'DnsHttpsNative.cs') -ErrorAction Stop}catch{$Sync.Quad9NativeInitError=$_.Exception.Message}}
  $domains=@(Get-TGFDnsDomains);$endpoints=@(Get-TGFDohEndpoints);$samples=@{}
  if($EndpointIds.Count){
   $endpoints=@($endpoints|Where-Object {$_.Id -cin $EndpointIds})
   if(!$endpoints.Count -or $endpoints.Count -ne $EndpointIds.Count){throw 'Ungültige oder doppelte DoH-Auswahl.'}
  }
  foreach($e in $endpoints){$samples[$e.Id]=[Collections.Generic.List[object]]::new()}
  $Sync.Total=$domains.Count*$endpoints.Count;$Sync.Done=0
  for($round=0;$round -lt $domains.Count;$round++){
   for($step=0;$step -lt $endpoints.Count;$step++){
    if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoH-Messung abgebrochen.')}
    $endpoint=$endpoints[($round+$step)%$endpoints.Count];$Sync.Current=$endpoint.Name
    $sample=Invoke-TGFDohQuery -Endpoint $endpoint -Domain $domains[$round] -Sync $Sync
    $samples[$endpoint.Id].Add($sample);$Sync.Done++
   }
  }
  $rows=@(foreach($e in $endpoints){
   $items=@($samples[$e.Id].ToArray());$ok=@($items|Where-Object Status -eq 'OK')
   [pscustomobject]@{Server=$e.Name;Role='DoH';Purpose=$e.Purpose;Source=$e.Source;Reference=0;Received=$ok.Count;Requested=$domains.Count;Eligible=($ok.Count -eq $domains.Count);MedianMs=(Get-TGFDnsMedian $ok);Samples=$items;Timeouts=@($items|Where-Object Status -like 'Timeout*').Count}
  })
  $rows=@($rows|Sort-Object @{Expression='Received';Descending=$true},MedianMs,Server)
  $complete=@($rows|Where-Object Eligible|Sort-Object MedianMs)
  $suspicious=@($rows|Where-Object {@($_.Samples|Where-Object Status -eq 'PrivateAddress').Count -gt 0}).Count -gt 0
  $summary=if($suspicious){'DoH: Private Antwort auf öffentlichen Testnamen; keine Rangfolge. Split-DNS oder Filter sind mögliche Ursachen.'}elseif(-not $complete.Count){'DoH: Kein Anbieter beantwortete alle fünf Kontrollnamen positiv.'}elseif($complete.Count -gt 1 -and ($complete[1].MedianMs-$complete[0].MedianMs) -lt 1){'DoH: Kein klarer Zeitvorteil unter 1 ms; Filterzweck und Anbieterangaben beachten.'}else{'DoH-Vergleich: '+$complete[0].Server+' · Median '+$complete[0].MedianMs+' ms; nur fünf öffentliche Namen.'}
  return [pscustomobject]@{Schema='tgf-doh-v1';Summary=$summary;Results=$rows;Domains=$domains;Requests=$Sync.Total;Answered=(@($rows|Measure-Object -Property Received -Sum)[0].Sum);Note='HTTPS mit Windows-Zertifikatsprüfung. DNS.SB nutzt unter Windows 10 Rustls für TLS 1.3 und erfordert eine direkte Verbindung. Quad9 nutzt WinHTTP HTTP/2 ohne automatische Anmeldung. Ein abgelaufener WinHTTP-Auftrag kann kurz intern auslaufen. Der Systemresolver kann die DoH-Hostnamen auflösen. Je Abfrage eine neue Verbindung. TLS-Sitzungen kann Windows wiederverwenden. Zeiten nicht mit UDP-Ranking vergleichbar. Filterwirkung und Datenschutz werden nicht geprüft.'}
 }finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}