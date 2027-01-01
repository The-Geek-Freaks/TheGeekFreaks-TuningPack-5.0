$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\DnsTls.ps1')
$eps=@(Get-TGFDotEndpoints)
if($eps.Count -lt 10 -or @($eps|Group-Object Id|Where-Object Count -ne 1).Count){throw 'Endpoint list invalid'}
foreach($e in $eps){if($e.IP -notmatch '^\d+\.\d+\.\d+\.\d+$' -or $e.Source -notmatch '^https://'){throw 'Invalid endpoint'}}
function Get-TGFDnsDomains { @('example.com','example.net','example.org','cloudflare.com','wikipedia.org') }
function Get-TGFDnsMedian {param($rows) if($rows.Count){return ($rows|Measure-Object -Property Ms -Average).Average};return $null}
function Invoke-TGFDotQuery {param($Endpoint,$Domain,$Sync) [pscustomobject]@{Domain=$Domain;Status=if($Endpoint.Id -eq 'quad9'){'Timeout'}else{'OK'};Ms=if($Endpoint.Id -eq 'quad9'){$null}else{10}}}
$sync=@{};$r=Start-TGFDotBenchmark -EndpointIds @('quad9','cloudflare') -Sync $sync
if($r.Schema -ne 'tgf-dot-v1' -or $r.Results.Count -ne 2 -or $sync.Done -ne 10 -or @($r.Results|Where-Object Eligible).Count -ne 1){throw 'Mock benchmark failed'}
foreach($ids in @(@('quad9','quad9'),@('invalid'))){$rejected=$false;try{Start-TGFDotBenchmark -EndpointIds $ids|Out-Null}catch{$rejected=$true};if(!$rejected){throw 'Invalid selection accepted'}}
$sync=@{CancelRequested=$true};$rejected=$false;try{Start-TGFDotBenchmark -EndpointIds @('quad9') -Sync $sync|Out-Null}catch{$rejected=$true};if(!$rejected){throw 'Cancellation failed'}
if([TGF.DnsTlsClient]::Query('invalid','127.0.0.1','example.com',10,[ref]([double]0)) -ne 'Not permitted'){throw 'Forbidden target accepted'}
'PASS fixed endpoints, mock selection, errors and cancellation'
