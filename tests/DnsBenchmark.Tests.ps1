#Requires -Version 5.1
# No network traffic. Check decoding, ordering, incomplete results, cancellation and WPF.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\DnsBenchmark.ps1')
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
. (Join-Path $root 'gui\DnsBenchmarkView.ps1')
if (-not (Show-TGFDnsBenchmark -SelfTest).Success){throw 'GUI failed'}
'PASS A, AAAA, DNS validation, duplicate servers, response vs timeout, comparison, route change, cancellation, offline WPF'
