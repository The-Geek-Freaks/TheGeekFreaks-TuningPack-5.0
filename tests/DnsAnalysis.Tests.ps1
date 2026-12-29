#Requires -Version 5.1
# No network traffic. Check decoding, ordering, incomplete results, cancellation and WPF.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\DnsBenchmark.ps1')
$actualResolverContext=${function:Get-TGFResolverContext}
Add-Type -Path (Join-Path $root 'core\DnsProbe.cs')
function Test-Reply {
    param([string]$Hex,[string]$Expected,[int]$Kind=1)
    [byte[]]$bytes=@($Hex -split ' ' | ForEach-Object { [Convert]::ToByte($_,16) })
    $actual=[TGF.DnsProbe]::Check($bytes,4660,'example.com',$Kind)
    if ($actual -ne $Expected) {throw "Expected $Expected, received $actual"}
}
$head='12 34 81 80 00 01 00 01 00 00 00 00 07 65 78 61 6D 70 6C 65 03 63 6F 6D 00 00'
$ipv4="$head 01 00 01 C0 0C 00 01 00 01 00 00 00 3C 00 04 C0 00 02 01"
Test-Reply $ipv4 'OK'
Test-Reply "$head 1C 00 01 C0 0C 00 1C 00 01 00 00 00 3C 00 10 20 01 0D B8 00 00 00 00 00 00 00 00 00 00 00 01" 'OK' 28
Test-Reply ($ipv4.Replace('12 34','12 35')) 'Invalid'
Test-Reply ($ipv4.Replace('81 80','83 80')) 'Truncated'
Test-Reply ($ipv4.Replace('81 80','81 83')) 'NXDOMAIN'
Test-Reply ($ipv4.Replace('65 78','65 79')) 'Mismatch'
Test-Reply ($ipv4.Substring(0,$ipv4.Length-3)) 'Invalid'
Test-Reply ($head.Replace('01 00 01 00','01 00 00 00')+' 1C 00 01') 'NoData' 28
$script:contextChecks=0
$script:simulateChange=$false
$script:samples=[Collections.Generic.List[object]]::new()
function Get-TGFResolverContext {
    $script:contextChecks++
    $index=if($script:simulateChange -and $script:contextChecks -gt 1){9}else{7}
    @{Index=$index; Servers=@('192.0.2.1','192.0.2.2')}
}
$catalog=Get-TGFDnsCatalog
function Get-TGFDNSProviders { @{Demo=@{Name='Demo';IPv4Primary='192.0.2.2';IPv4Secondary='192.0.2.3'}} }
function Resolve-DnsName {param($Name,$Type,[switch]$DnsOnly,[switch]$NoHostsFile,[switch]$QuickTimeout,$ErrorAction) [pscustomobject]@{Type=$Type;IPAddress='192.0.2.8'}}
function Invoke-TGFResolverQuery {
    param($Server,$Domain,$Kind,$TimeoutMs)
    $script:samples.Add($Server)
    $status=if ($Server -eq '192.0.2.3') {'NoData'} elseif($Server -eq '192.0.2.2' -and $Domain -eq 'example.net') {'TimedOut'} else {'OK'}
    [pscustomobject]@{ Domain=$Domain; Status=$status; Ms=if($status -eq 'OK'){if($Server -eq '192.0.2.2'){1.0}else{10.0}} }
}
$sync=@{}
$r=Start-TGFDnsBenchmark -Count 5 -Sync $sync
if (-not $r.Success -or $r.Answered -ne 9 -or $r.Empty -ne 5 -or $r.Timeouts -ne 1 -or $r.Requests -ne 15 -or $r.WindowsResolved -ne 5 -or $r.CompleteServers -ne 1) {throw 'Incomplete or duplicate servers counted incorrectly'}
if ($r.Results[0].Reference -ne 1 -or $r.Results[0].RepeatMs -ne $null -or $r.Results[1].Eligible -or $r.Results[2].MedianMs -ne $null -or $r.Results[2].Timeouts) {throw 'Incorrect ranking or failed replies counted as latency'}
if ($sync.Done -ne $sync.Total -or $script:samples[0] -eq $script:samples[3] -or ($r|ConvertTo-Json -Depth 9) -match '192\.0\.2\.') {throw 'Progress, rotation or export failure'}
$r.Results[0].MedianMs=777
$json=$r|ConvertTo-Json -Depth 10
$before=$script:samples.Count
$replay=Import-TGFDnsBenchmark $json
if($replay.Results[0].MedianMs -ne 10 -or $replay.Answered -ne 9 -or $before -ne $script:samples.Count){throw 'Offline replay trusted derived fields or started traffic'}
$rejected=$false
try { $null=Import-TGFDnsBenchmark ($json.Replace('example.com','other.example')) } catch {$rejected=$true}
if (-not $rejected) {throw 'Unknown test name accepted'}
$script:simulateChange=$true;$script:contextChecks=0
$changed=Start-TGFDnsBenchmark -Count 5
if ($changed.Success -or -not $changed.ContextChanged -or $changed.Summary -notmatch 'gewechselt') {throw 'Context change ignored'}
$cancelled=$false
try {Start-TGFDnsBenchmark -Count 5 -Sync @{CancelRequested=$true}} catch [OperationCanceledException] {$cancelled=$true}
if (-not $cancelled) {throw 'Cancel failed'}
$values=@(1..20|ForEach-Object {[pscustomobject]@{Status='OK';Ms=[double]$_}})
$stats=Get-TGFDnsStatistics @{Name='Test';Role='Test';Reference=0} $values 20
if ($stats.MedianMs -ne 10.5 -or $stats.P95Ms -ne 19 -or $stats.FirstPassMs -ne 3 -or $stats.RepeatMs -ne 13) {throw 'Incorrect percentiles'}

Test-Reply ($ipv4.Replace('C0 00 02 01','0A 01 02 03')) 'PrivateAddress'
Test-Reply ($ipv4.Replace('C0 00 02 01','7F 00 00 01')) 'PrivateAddress'
Test-Reply "$head 1C 00 01 C0 0C 00 1C 00 01 00 00 00 3C 00 10 FD 00 00 00 00 00 00 00 00 00 00 00 00 00 00 01" 'PrivateAddress' 28
if($catalog.Dns4EuOpen.IPv4Secondary -ne '86.54.11.200' -or $catalog.Dns4EuFamily.IPv6Primary -ne '2a13:1001::86:54:11:12' -or $catalog.ControlDOisdBasic.IPv6Secondary -ne '2606:1a40:1::33'){throw 'EU and filter endpoints mismatch'}
$unique=@{}
foreach($resolver in $catalog.Values){
 if($resolver.Source -notlike 'https://*'){throw 'Missing provider source'}
 foreach($address in @($resolver.IPv4Primary,$resolver.IPv4Secondary,$resolver.IPv6Primary,$resolver.IPv6Secondary)){
  if(!$address){continue}
  $canonical=[IPAddress]::Parse($address).ToString()
  if($unique.ContainsKey($canonical)){throw "Duplicate address: $canonical"}
  $unique[$canonical]=$true
 }
}
if($unique.Count -lt 122){throw 'Missing DNS endpoints'}
if($catalog.Count -lt 31 -or $catalog.ControlD.IPv4Primary -ne '76.76.2.0' -or $catalog.Quad9Unfiltered.IPv6Primary -ne '2620:fe::10'){throw 'Verified public DNS catalog incomplete'}
$script:simulateChange=$false;$script:contextChecks=0;$script:samples.Clear()
$extra=Start-TGFDnsBenchmark -Count 5 -Profile Ungefiltert -ProviderIds @('ControlD','Quad9Unfiltered')
if($extra.Results.Count -ne 6 -or $extra.Profile -ne 'Ungefiltert' -or $extra.Recommendation -notmatch 'Kein klarer Zeitvorteil' -or $extra.Recommendation -notmatch 'unter 1 ms'){throw ('Profile/paired recommendation failed: '+$extra.Recommendation)}
if($extra.Results[0].Source -match '^http' -and ($extra|ConvertTo-Json -Depth 10) -match '76\.76\.2\.0'){throw 'DNS report exposed resolver address'}
$roundtrip=Import-TGFDnsBenchmark ($extra|ConvertTo-Json -Depth 10)
if($roundtrip.Profile -ne 'Ungefiltert' -or $roundtrip.Results.Count -ne 6 -or $roundtrip.Recommendation -notmatch 'Kein klarer Zeitvorteil'){throw 'Extended provider report did not round-trip'}
$all=& {
 function Get-TGFDnsCatalog {return $catalog}
 Start-TGFDnsBenchmark -Count 5 -Profile Alle
}
if($all.Results.Count -lt 62){throw 'Expert profile did not include the expanded catalog'}
$allReplay=& {
 function Get-TGFDnsCatalog {return $catalog}
 Import-TGFDnsBenchmark ($all|ConvertTo-Json -Depth 10)
}
if($allReplay.Results.Count -ne $all.Results.Count -or $allReplay.Profile -ne 'Alle'){throw 'Expanded report import failed'}
$stableSamples=@(1,2,2,2,3|ForEach-Object {[pscustomobject]@{Domain='example.com';Status='OK';Ms=[double]$_}})
$spikySamples=@(0.5,0.5,0.5,0.5,40|ForEach-Object {[pscustomobject]@{Domain='example.com';Status='OK';Ms=[double]$_}})
$comparison=@(
 (Get-TGFDnsStatistics @{Name='Stable';Role='Hauptserver';Reference=0;ProviderKey='stable';Purpose='Ungefiltert';Source='test'} $stableSamples 5),
 (Get-TGFDnsStatistics @{Name='Stable';Role='Ersatzserver';Reference=0;ProviderKey='stable';Purpose='Ungefiltert';Source='test'} $stableSamples 5),
 (Get-TGFDnsStatistics @{Name='Spiky';Role='Hauptserver';Reference=0;ProviderKey='spiky';Purpose='Ungefiltert';Source='test'} $spikySamples 5),
 (Get-TGFDnsStatistics @{Name='Spiky';Role='Ersatzserver';Reference=0;ProviderKey='spiky';Purpose='Ungefiltert';Source='test'} $spikySamples 5)
)
if((Get-TGFDnsRecommendation -Rows $comparison -Profile Ungefiltert) -notmatch 'Stable'){throw 'Recommendation ignored unstable p95'}
$failed=$false;try{Start-TGFDnsBenchmark -Count 5 -ProviderIds @('UnknownProvider')}catch{$failed=$true}
if(-not $failed){throw 'Unknown provider was not rejected'}
function Get-TGFResolverContext {param($Transport) @{Index=7;Servers=if($Transport -eq 'IPv6'){@('2001:db8::1','2001:db8::2')}else{@('192.0.2.1','192.0.2.2')}}}
$script:samples.Clear()
$v6=Start-TGFDnsBenchmark -Count 5 -Profile Ungefiltert -ProviderIds @('ControlD') -Transport IPv6 -Record AAAA
if($v6.Protocol -ne 'UDP/53 IPv6' -or $v6.Record -ne 'AAAA' -or @($script:samples|Where-Object {$_ -notmatch ':'}).Count){throw 'IPv6 transport did not select IPv6 resolver addresses'}
$v6replay=Import-TGFDnsBenchmark ($v6|ConvertTo-Json -Depth 10)
if($v6replay.Transport -ne 'IPv6' -or $v6replay.Record -ne 'AAAA'){throw 'IPv6 report round-trip failed'}
$sample=@(1..5|ForEach-Object {[pscustomobject]@{Domain='example.com';Status='OK';Ms=1.0}})
$ambiguous=@(foreach($i in 1..6){Get-TGFDnsStatistics @{Name=('x'+$i);Role='Hauptserver';Reference=0;ProviderKey=('x'+$i);Purpose='Ungefiltert';Source=''} $sample 5})
if((Get-TGFDnsRecommendation -Rows $ambiguous -Profile Standard) -notmatch 'DNS-Umleitung'){throw 'Possible interception did not suppress recommendation'}
$private=@(Get-TGFDnsStatistics @{Name='Test';Role='Hauptserver';Reference=0;ProviderKey='ControlD';Purpose='Ungefiltert';Source=''} @([pscustomobject]@{Domain='example.com';Status='PrivateAddress';Ms=$null}) 1)
if((Get-TGFDnsRecommendation -Rows $private -Profile Standard) -notmatch 'private Adresse' -or (Get-TGFDnsInterpretation -Rows $private) -notmatch 'DNS-Umleitung'){throw 'Private public-name answer did not suppress both recommendation and Fastest summary'}
$gui=Get-Content (Join-Path $root 'gui\DnsBenchmarkView.ps1') -Raw -Encoding UTF8
$match=[regex]::Match($gui,"(?s)\`$markup=@'\s*(.*?)\s*'@")
if(-not $match.Success){throw 'WPF markup not found'}
[xml]$xml=$match.Groups[1].Value
foreach($name in 'Profile','Providers','Transport','Record','Start','Rows'){if($xml.OuterXml -notmatch ('x:Name="'+$name+'"')){throw "Missing WPF control $name"}}
function Get-NetRoute {param($AddressFamily,$DestinationPrefix,$ErrorAction) @([pscustomobject]@{ifIndex=5;RouteMetric=30},[pscustomobject]@{ifIndex=7;RouteMetric=10})}
function Get-NetIPInterface {param($InterfaceIndex,$AddressFamily,$ErrorAction) [pscustomobject]@{ConnectionState='Connected';InterfaceMetric=if($InterfaceIndex -eq 5){1}else{5}}}
function Get-DnsClientServerAddress {param($InterfaceIndex,$AddressFamily,$ErrorAction) [pscustomobject]@{ServerAddresses=@('2001:db8::1','2001:db8::2')}}
$routeContext=& $actualResolverContext -Transport IPv6
if($routeContext.Index -ne 7 -or $routeContext.Servers.Count -ne 2){throw 'IPv6 route/adapter DNS context wrong'}
$oldLocal=$env:LOCALAPPDATA
$owned=Join-Path ([IO.Path]::GetTempPath()) ('tgf-dns-ranking-test-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($owned);$env:LOCALAPPDATA=$owned
try {
 function Get-TGFResolverContext {param($Transport) @{Index=7;Servers=@('192.0.2.1','192.0.2.2')}}
 function Invoke-TGFResolverQuery {param($Server,$Domain,$Kind,$TimeoutMs) [pscustomobject]@{Domain=$Domain;Status='OK';Ms=if($Server -in '76.76.2.0','76.76.10.0'){4.0}elseif($Server -in '9.9.9.10','149.112.112.10'){12.0}else{18.0}}}
 $measurement=Start-TGFDnsBenchmark -Count 10 -Profile Ungefiltert -ProviderIds @('ControlD','Quad9Unfiltered')
 $save=Save-TGFDnsRankingCandidate -Result $measurement
 $candidatePath=Join-Path $owned 'TGF5\benchmarks\dns_latest.json'
 if(-not $save.Success -or -not $save.Saved -or -not (Test-Path -LiteralPath $candidatePath)){throw 'Unique DNS candidate was not saved'}
 $file=Get-Content -LiteralPath $candidatePath -Raw -Encoding UTF8|ConvertFrom-Json
 if($file.kind -cne 'dns' -or $file.provider -cne 'ControlD' -or $file.score -ne 4 -or $file.runs -ne 10 -or @($file.PSObject.Properties).Count -ne 5 -or $file.created -notmatch 'Z$'){throw 'Invalid DNS candidate schema or score'}
 $save=Save-TGFDnsRankingCandidate -Result $measurement
 if(-not $save.Success -or -not $save.Saved){throw 'Atomic replacement of existing owned candidate failed'}
 $quick=Start-TGFDnsBenchmark -Count 5 -Profile Ungefiltert -ProviderIds @('ControlD','Quad9Unfiltered')
 $clear=Save-TGFDnsRankingCandidate -Result $quick
 if(-not $clear.Success -or $clear.Saved -or (Test-Path -LiteralPath $candidatePath)){throw 'Insufficient samples did not clear previous candidate'}
 $save=Save-TGFDnsRankingCandidate -Result $measurement
 $measurement.Results[0].Samples[0].Status='PrivateAddress'
 $clear=Save-TGFDnsRankingCandidate -Result $measurement
 if(-not $clear.Success -or $clear.Saved -or (Test-Path -LiteralPath $candidatePath)){throw 'Suspicious DNS response did not clear previous candidate'}
 $save=Save-TGFDnsRankingCandidate -Result $null
 if(-not $save.Success -or $save.Saved){throw 'Clearing absent candidate should be safe'}
 $fresh=Start-TGFDnsBenchmark -Count 10 -Profile Ungefiltert -ProviderIds @('ControlD','Quad9Unfiltered')
 $save=Save-TGFDnsRankingCandidate -Result $fresh
 $v6candidate=$fresh|ConvertTo-Json -Depth 10|ConvertFrom-Json
 $v6candidate.Protocol='UDP/53 IPv6';$v6candidate.Transport='IPv6'
 $clear=Save-TGFDnsRankingCandidate -Result $v6candidate
 if(-not $clear.Success -or $clear.Saved -or (Test-Path -LiteralPath $candidatePath)){throw 'IPv6 report became an incomparable ranking candidate'}
 $save=Save-TGFDnsRankingCandidate -Result $fresh
 $invalid=$false;try{Save-TGFDnsRankingCandidate -Result ([pscustomobject]@{Schema='invalid'})}catch{$invalid=$true}
 if(-not $invalid -or (Test-Path -LiteralPath $candidatePath)){throw 'Invalid measurement left an older ranking candidate'}
 $save=Save-TGFDnsRankingCandidate -Result $fresh
 function Invoke-TGFResolverQuery {param($Server,$Domain,$Kind,$TimeoutMs) [pscustomobject]@{Domain=$Domain;Status='OK';Ms=10.0}}
 $tie=Start-TGFDnsBenchmark -Count 10 -Profile Ungefiltert -ProviderIds @('ControlD','Quad9Unfiltered')
 $clear=Save-TGFDnsRankingCandidate -Result $tie
 if(-not $clear.Success -or $clear.Saved -or (Test-Path -LiteralPath $candidatePath)){throw 'Tied measurement left an older candidate'}
 [IO.File]::WriteAllText($candidatePath,'{"unknown":"preserve"}')
 $blocked=$false;try{Save-TGFDnsRankingCandidate -Result $null}catch{$blocked=$true}
 if(-not $blocked -or [IO.File]::ReadAllText($candidatePath) -cne '{"unknown":"preserve"}'){throw 'Foreign candidate data was removed or accepted'}
} finally {
 $env:LOCALAPPDATA=$oldLocal
 $path=[IO.Path]::GetFullPath($owned)
 if($path.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()),[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $path -Leaf) -match '^tgf-dns-ranking-test-[0-9a-f]{32}$'){Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop}
}
'PASS isolated DNS benchmark tests'
