#Requires -Version 5.1
# No network, no GUI: fixed wire packets, mocked HTTP and mocked provider loop.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\DnsBenchmark.ps1')
Add-Type -Path (Join-Path $root 'core\DnsProbe.cs')
function Assert-True($ok,$message){if(-not $ok){throw $message}}
$endpoints=@(Get-TGFDohEndpoints)
Assert-True ($endpoints.Count -eq 17 -and @($endpoints.Id|Sort-Object -Unique).Count -eq 17 -and @($endpoints.Uri|Sort-Object -Unique).Count -eq 17 -and @($endpoints|Where-Object {$_.Uri -notmatch '^https://(?:[^/?]+/dns-query|freedns\.controld\.com/p0)$'}).Count -eq 0) 'Invalid fixed DoH endpoints'
$settings=New-TGFDohRequest $endpoints[0].Uri
try{Assert-True (!$settings.KeepAlive -and !$settings.AllowAutoRedirect) 'DoH must compare fresh connections without redirects'}finally{$settings.Abort()}
$packet=New-TGFDohPacket -Domain 'example.com'
$reply=[byte[]]::new($packet.Length+16);[Array]::Copy($packet,$reply,$packet.Length)
$reply[2]=0x81;$reply[3]=0x80;$reply[7]=1
$tail=[byte[]]@(0xc0,0x0c,0,1,0,1,0,0,0,30,0,4,93,184,216,34)
[Array]::Copy($tail,0,$reply,$packet.Length,$tail.Length)
Assert-True ([TGF.DnsProbe]::Check($reply,0,'example.com',1) -eq 'OK') 'Positive DNS wire answer was rejected'
$script:fakeResponse=[pscustomobject]@{StatusCode=200;ContentType='application/dns-message';ContentLength=$reply.Length}
$script:fakeResponse|Add-Member -MemberType ScriptMethod -Name GetResponseStream -Value {return [IO.MemoryStream]::new($script:reply)}
$script:fakeResponse|Add-Member -MemberType ScriptMethod -Name Dispose -Value {}
$script:ready=[pscustomobject]@{IsCompleted=$true}
$script:fakeRequest=[pscustomobject]@{}
$script:fakeRequest|Add-Member -MemberType ScriptMethod -Name BeginGetResponse -Value {param($a,$b) return $script:ready}
$script:fakeRequest|Add-Member -MemberType ScriptMethod -Name EndGetResponse -Value {param($a) return $script:fakeResponse}
$script:fakeRequest|Add-Member -MemberType ScriptMethod -Name Abort -Value {$script:aborts++}
$script:aborts=0
function New-TGFDohRequest {param($Uri) $script:lastUri=$Uri;return $script:fakeRequest}
$r=Invoke-TGFDohQuery -Endpoint $endpoints[0] -Domain 'example.com'
Assert-True ($r.Status -eq 'OK' -and $script:aborts -eq 1 -and $script:lastUri -match '^https://cloudflare-dns\.com/dns-query\?dns=[A-Za-z0-9_-]+$') ('Mock DoH request failed: '+$r.Status)
$script:reply[1]=1
$r=Invoke-TGFDohQuery -Endpoint $endpoints[0] -Domain 'example.com'
Assert-True ($r.Status -eq 'Invalid') 'Mismatched DNS message ID accepted'
$script:reply[1]=0
$script:fakeResponse.ContentType='text/html'
$r=Invoke-TGFDohQuery -Endpoint $endpoints[0] -Domain 'example.com'
Assert-True ($r.Status -match 'Inhaltstyp') 'Wrong MIME type accepted'
$script:fakeResponse.ContentType='application/dns-message';$script:fakeResponse.StatusCode=302
$r=Invoke-TGFDohQuery -Endpoint $endpoints[0] -Domain 'example.com'
Assert-True ($r.Status -match 'HTTP 302') 'Redirect accepted'
$script:fakeResponse.StatusCode=200;$script:fakeResponse.ContentLength=4097
$r=Invoke-TGFDohQuery -Endpoint $endpoints[0] -Domain 'example.com'
Assert-True ($r.Status -match '4096') 'Oversized reply accepted'
$originalReply=$script:reply.Clone();$script:fakeResponse.ContentLength=-1;$script:reply=[byte[]]::new(5000)
$r=Invoke-TGFDohQuery -Endpoint $endpoints[0] -Domain 'example.com'
Assert-True ($r.Status -match '4096') 'Oversized streamed response accepted'
$script:reply=$originalReply
& {
 $dnsSb=@($endpoints|Where-Object Id -ceq DNSSB)[0]
 function Test-TGFDnsSbNativeRequired { $true }
 function Initialize-TGFDnsSbNative {}
 function Start-TGFDnsSbNativeTask {
  param($Domain,$TimeoutMs)
  if($Domain -ne 'example.com' -or $TimeoutMs -ne 4000){throw 'bad dispatch'}
  [pscustomobject]@{IsCompleted=$true;IsFaulted=$false;IsCanceled=$false;Result=$script:reply}
 }
 $good=Invoke-TGFDohQuery -Endpoint $dnsSb -Domain 'example.com'
 Assert-True ($good.Status -eq 'OK' -and $null -ne $good.Ms) 'Windows 10 DNS.SB response rejected'
 $script:reply[1]=7
 try{
  $bad=Invoke-TGFDohQuery -Endpoint $dnsSb -Domain 'example.com'
  Assert-True ($bad.Status -eq 'Invalid' -and $null -eq $bad.Ms) 'DNS.SB accepted a different question ID'
 }finally{$script:reply[1]=0}
 $cancelled=$false
 try{Invoke-TGFDohQuery -Endpoint $dnsSb -Domain 'example.com' -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true}
 Assert-True $cancelled 'Windows 10 DNS.SB ignored cancellation'
 $wrong=$false
 try{Invoke-TGFDohQuery -Endpoint ([pscustomobject]@{Id='DNSSB';Uri='https://invalid.example/dns-query'}) -Domain 'example.com'}catch{$wrong=$true}
 Assert-True $wrong 'DNS.SB accepted another provider'
 $code=Get-Content (Join-Path $root '..\native\src\dns_sb.rs') -Raw
 foreach($domain in Get-TGFDnsDomains){
  $wire=[Convert]::ToBase64String((New-TGFDohPacket $domain)).TrimEnd('=').Replace('+','-').Replace('/','_')
  Assert-True ($code.Contains('"'+$wire+'"')) "Native DNS.SB request differs for $domain"
 }
}
$pending=[pscustomobject]@{IsCompleted=$false;AsyncWaitHandle=[Threading.ManualResetEvent]::new($false)}
try {
 $cancelled=$false;try{Wait-TGFDohAsync -Async $pending -Watch ([Diagnostics.Stopwatch]::StartNew()) -TimeoutMs 1000 -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true}
 Assert-True $cancelled 'Pending asynchronous request ignored cancellation'
 $timedOut=$false;try{Wait-TGFDohAsync -Async $pending -Watch ([Diagnostics.Stopwatch]::StartNew()) -TimeoutMs 0 -Sync @{}}catch [TimeoutException]{$timedOut=$true}
 Assert-True $timedOut 'Pending asynchronous request ignored deadline'
} finally {$pending.AsyncWaitHandle.Dispose()}
$blocked=$false;try{Invoke-TGFDohQuery -Endpoint ([pscustomobject]@{Id='Cloudflare';Uri='https://invalid.example/dns-query'}) -Domain 'example.com'}catch{$blocked=$true}
Assert-True $blocked 'Unknown HTTPS target accepted'
$cancelled=$false;try{Invoke-TGFDohQuery -Endpoint $endpoints[0] -Domain 'example.com' -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true}
Assert-True $cancelled 'Cancellation not propagated'
$tls=[Net.WebException]::new('mock',[Net.WebExceptionStatus]::SecureChannelFailure)
$wrapped=[InvalidOperationException]::new('outer',$tls)
Assert-True ((Get-TGFDohWebError $wrapped) -match 'SecureChannelFailure') 'Wrapped SecureChannelFailure not explained'
$cert=[Net.WebException]::new('mock',[Net.WebExceptionStatus]::TrustFailure)
Assert-True ((Get-TGFDohWebError $cert) -match 'TrustFailure.*Zertifikatsprüfung') 'Certificate trust failure not explained'
Add-Type -Path (Join-Path $root 'core\DnsHttpsNative.cs') -ErrorAction Stop
$blocked=$false;try{[TGF.DohWinHttp]::Start('invalid')}catch{$blocked=$true}
Assert-True $blocked 'Native Quad9 helper accepted an unchecked packet'
$goodWire=[Convert]::ToBase64String($packet).TrimEnd('=').Replace('+','-').Replace('/','_')
$blocked=$false;try{[TGF.DohWinHttp]::Start($goodWire+'?extra=1')}catch{$blocked=$true}
Assert-True $blocked 'Native Quad9 helper accepted URL injection'
$script:quadTask=[pscustomobject]@{IsCompleted=$true;IsFaulted=$false;IsCanceled=$false;Result=[pscustomobject]@{Http2=$true;Payload=[Convert]::ToBase64String($reply);Milliseconds=12.5}}
function Start-TGFQuad9NativeTask {param($Encoded) $script:quadEncoded=$Encoded;return $script:quadTask}
function New-TGFDohStopwatch {return [pscustomobject]@{ElapsedMilliseconds=$script:quadElapsed}}
$script:quadElapsed=12
$quad=$endpoints|Where-Object Id -eq 'Quad9'
$r=Invoke-TGFDohQuery -Endpoint $quad -Domain 'example.com'
Assert-True ($r.Status -eq 'OK' -and $r.Ms -eq 12.5 -and $script:quadEncoded -match '^[A-Za-z0-9_-]+$') ('HTTP/2 Quad9 mocked result failed: '+$r.Status)
$script:quadTask.Result.Http2=$false
$r=Invoke-TGFDohQuery -Endpoint $quad -Domain 'example.com'
Assert-True ($r.Status -match 'HTTP/2') 'Non-HTTP/2 Quad9 response accepted'
$script:quadTask.IsCompleted=$false;$script:quadElapsed=4001
$r=Invoke-TGFDohQuery -Endpoint $quad -Domain 'example.com'
Assert-True ($r.Status -match '^Timeout' -and $r.Status -match 'Hintergrund') 'Quad9 deadline did not return promptly with cleanup disclosure'
$script:quadTask.IsCompleted=$true;$script:quadTask.Result.Http2=$true
$r=Invoke-TGFDohQuery -Endpoint $quad -Domain 'example.com'
Assert-True ($r.Status -match '^Timeout') 'Completed Quad9 result past deadline was accepted'
$cancelled=$false;try{Invoke-TGFDohQuery -Endpoint $quad -Domain 'example.com' -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true}
Assert-True $cancelled 'Quad9 cancellation was not propagated'
$native=Get-Content (Join-Path $root 'core\DnsHttpsNative.cs') -Raw -Encoding UTF8
Assert-True ($native -match 'EnableHttpProtocol=133' -and $native -match 'HttpProtocolUsed=134' -and $native -match 'DisableCookiesRedirectsAuthentication=7' -and $native -match 'AutoLogonHigh=2' -and $native -match 'SemaphoreSlim' -and $native -notmatch 'Process\.Start|SECURITY_FLAG_IGNORE|DisableCertificate') 'Native HTTP/2 or security invariants missing'
function Invoke-TGFDohQuery {param($Endpoint,$Domain,$TimeoutMs,$Sync) [pscustomobject]@{Domain=$Domain;Status=if($Endpoint.Id -eq 'Quad9' -and $Domain -eq 'example.net'){'Timeout'}else{'OK'};Ms=if($Endpoint.Id -eq 'Cloudflare'){8.0}else{15.0}}}
$sync=@{};$result=Start-TGFDohBenchmark -Sync $sync
Assert-True ($result.Schema -eq 'tgf-doh-v1' -and $result.Requests -eq 85 -and $result.Answered -eq 84 -and $sync.Done -eq 85) 'DoH loop or progress failed'
Assert-True (($result.Results|Where-Object Server -eq 'Quad9').Eligible -eq $false) 'Incomplete DoH provider was considered eligible'
Assert-True ($result.Summary -match 'Cloudflare' -and $result.Note -match 'nicht mit UDP-Ranking vergleichbar') 'DoH result not separated'
$cancelled=$false;try{Start-TGFDohBenchmark -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true}
Assert-True $cancelled 'DoH loop did not cancel'
$pick=Start-TGFDohBenchmark -Sync @{} -EndpointIds @('FFMUC','DnsForge')
Assert-True ($pick.Requests -eq 10 -and $pick.Results.Count -eq 2) 'Selected providers ignored'
foreach($bad in @(@('DnsForge','DnsForge'),@('FFMUC','unexpected'))){
 $denied=$false;try{$null=Start-TGFDohBenchmark -Sync @{} -EndpointIds $bad}catch{$denied=$true}
 Assert-True $denied 'Unexpected DoH selection accepted'
}
$source=Get-Content (Join-Path $root 'core\DnsHttps.ps1') -Raw -Encoding UTF8
Assert-True ($source -match '\$request\.AllowAutoRedirect=\$false' -and $source -notmatch 'ServerCertificateValidationCallback|CertificatePolicy|Set-DnsClientServerAddress|Save-TGFDnsRankingCandidate') 'TLS, redirect or ranking boundary missing'
$gui=Get-Content (Join-Path $root 'gui\DnsBenchmarkView.ps1') -Raw -Encoding UTF8
$parseErrors=$null;$tokens=$null;[void][Management.Automation.Language.Parser]::ParseInput($gui,[ref]$tokens,[ref]$parseErrors)
Assert-True ($parseErrors.Count -eq 0) 'DNS GUI script does not parse'
$markup=[regex]::Match($gui,"(?s)\`$markup=@'\s*(.*?)\s*'@")
Assert-True $markup.Success 'DNS WPF markup not found'
[xml]$xml=$markup.Groups[1].Value
Assert-True ($xml.OuterXml -match 'x:Name="DoH"' -and $xml.OuterXml -match 'x:Name="DoT"' -and $gui.Contains("$"+"state.Mode -in 'DoH','DoT'") -and $gui.Contains('Start-TGFDohBenchmark -Sync $sync -EndpointIds $ids') -and $gui.Contains('Start-TGFDotBenchmark -Sync $sync -EndpointIds $ids')) 'Encrypted DNS picker or separate dispatch missing'

'PASS isolated DoH packet, HTTPS validation, cancellation, provider loop and ranking boundary'