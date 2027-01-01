#Requires -Version 5.1
function Get-TGFDotEndpoints {
 @(
  [pscustomobject]@{Id='dnsforge-normal';Name='dnsforge Normal';HostName='dnsforge.de';IP='176.9.93.198';Purpose='Filter';Source='https://dnsforge.de/'},
  [pscustomobject]@{Id='dnsforge-clean';Name='dnsforge Clean';HostName='clean.dnsforge.de';IP='49.12.223.2';Purpose='Familie';Source='https://dnsforge.de/'},
  [pscustomobject]@{Id='dnsforge-hard';Name='dnsforge Hard';HostName='hard.dnsforge.de';IP='49.12.222.213';Purpose='Filter';Source='https://dnsforge.de/'},
  [pscustomobject]@{Id='dnsforge-blank';Name='dnsforge Blank';HostName='blank.dnsforge.de';IP='138.199.149.249';Purpose='Ungefiltert';Source='https://dnsforge.de/'},
  [pscustomobject]@{Id='dismail';Name='Dismail';HostName='fdns1.dismail.de';IP='116.203.32.217';Purpose='Filter';Source='https://dismail.de/info.html'},
  [pscustomobject]@{Id='ffmuc';Name='Freifunk München';HostName='dot.ffmuc.net';IP='5.1.66.255';Purpose='Allgemein';Source='https://dns-setup.ffmuc.net/'},
  [pscustomobject]@{Id='digitalcourage';Name='Digitalcourage';HostName='dns3.digitalcourage.de';IP='5.9.164.112';Purpose='Allgemein';Source='https://digitalcourage.de/support/zensurfreier-dns-server'},
  [pscustomobject]@{Id='libredns';Name='LibreDNS';HostName='dot.libredns.gr';IP='116.202.176.26';Purpose='Allgemein';Source='https://libredns.gr/'},
  [pscustomobject]@{Id='digitalgesellschaft';Name='Digitale Gesellschaft';HostName='dns.digitale-gesellschaft.ch';IP='185.95.218.42';Purpose='Allgemein';Source='https://www.digitale-gesellschaft.ch/dns/'},
  [pscustomobject]@{Id='uncensoreddns';Name='UncensoredDNS';HostName='anycast.uncensoreddns.org';IP='91.239.100.100';Purpose='Allgemein';Source='https://blog.uncensoreddns.org/dns-servers/'},
  [pscustomobject]@{Id='google';Name='Google';HostName='dns.google';IP='8.8.8.8';Purpose='Allgemein';Source='https://developers.google.com/speed/public-dns/docs/secure-transports'},
  [pscustomobject]@{Id='cloudflare';Name='Cloudflare';HostName='one.one.one.one';IP='1.1.1.1';Purpose='Allgemein';Source='https://developers.cloudflare.com/1.1.1.1/encryption/dns-over-tls/'},
  [pscustomobject]@{Id='quad9';Name='Quad9';HostName='dns.quad9.net';IP='9.9.9.9';Purpose='Sicherheit';Source='https://docs.quad9.net/services/'}
 )
}
function Invoke-TGFDotQuery {
 param($Endpoint,[string]$Domain,[hashtable]$Sync=@{})
 $known=@(Get-TGFDotEndpoints|Where-Object {$_.Id -ceq $Endpoint.Id -and $_.HostName -ceq $Endpoint.HostName -and $_.IP -ceq $Endpoint.IP})
 if($known.Count -ne 1){throw 'DoT endpoint not permitted.'}
 if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoT canceled.')}
 [double]$ms=0;$status=[TGF.DnsTlsClient]::Query($known[0].HostName,$known[0].IP,$Domain,4000,[ref]$ms)
 [pscustomobject]@{Domain=$Domain;Status=$status;Ms=if($status -ceq 'OK'){[math]::Round($ms,3)}else{$null}}
}
function Start-TGFDotBenchmark {
 [CmdletBinding()]param([hashtable]$Sync=@{},[string[]]$EndpointIds=@())
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-NetworkLab-Active');$held=$false
 try{
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true};if(!$held){throw 'Another network measurement is running.'}
  $all=@(Get-TGFDotEndpoints);$seen=@{};foreach($id in $EndpointIds){if($seen.ContainsKey($id) -or @($all|Where-Object Id -ceq $id).Count -ne 1){throw 'Unknown or duplicate DoT endpoint.'};$seen[$id]=$true}
  $endpoints=@(if($EndpointIds.Count){$all|Where-Object {$seen.ContainsKey($_.Id)}}else{$all})
  if(-not ('TGF.DnsProbe' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'DnsProbe.cs') -ErrorAction Stop}
  if(-not ('TGF.DnsTlsClient' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'DnsTlsClient.cs') -ErrorAction Stop}
  if(!(Get-Command Get-TGFDnsDomains -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'DnsBenchmark.ps1')}
  $domains=@(Get-TGFDnsDomains);$samples=@{};foreach($e in $endpoints){$samples[$e.Id]=[Collections.Generic.List[object]]::new()}
  $Sync.Total=$domains.Count*$endpoints.Count;$Sync.Done=0
  for($round=0;$round -lt $domains.Count;$round++){for($step=0;$step -lt $endpoints.Count;$step++){
   if($Sync.CancelRequested){throw [OperationCanceledException]::new('DoT canceled.')}
   $e=$endpoints[($round+$step)%$endpoints.Count];$Sync.Current=$e.Name;$sample=Invoke-TGFDotQuery -Endpoint $e -Domain $domains[$round] -Sync $Sync;$samples[$e.Id].Add($sample);$Sync.Done++
  }}
  $rows=@(foreach($e in $endpoints){$items=@($samples[$e.Id].ToArray());$ok=@($items|Where-Object Status -eq 'OK');[pscustomobject]@{Server=$e.Name;Role='DoT';Purpose=$e.Purpose;Source=$e.Source;Reference=0;Received=$ok.Count;Requested=$domains.Count;Eligible=($ok.Count -eq $domains.Count);MedianMs=(Get-TGFDnsMedian $ok);Samples=$items;Timeouts=@($items|Where-Object Status -like 'Timeout*').Count}})
  $suspicious=@($rows|Where-Object {@($_.Samples|Where-Object Status -eq 'PrivateAddress').Count -gt 0}).Count -gt 0
  [pscustomobject]@{Schema='tgf-dot-v1';Summary=if($suspicious){'Private Antwort auf öffentlichen Testnamen; keine Rangfolge. Split-DNS oder Filter sind mögliche Ursachen.'}else{'DoT: Nur vollständige Antworten sind vergleichbar; fünf öffentliche Namen.'};Results=$rows;Domains=$domains;Requests=$Sync.Total;Answered=(@($rows|Measure-Object -Property Received -Sum)[0].Sum);Note='Direkte Verbindung per TLS 853 mit Windows-Zertifikats- und Hostnamenprüfung. Neue Verbindung je Abfrage, einschließlich Handshake; nicht mit UDP oder DoH direkt vergleichbar. Filterwirkung und Datenschutz werden nicht geprüft.'}
 }finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
