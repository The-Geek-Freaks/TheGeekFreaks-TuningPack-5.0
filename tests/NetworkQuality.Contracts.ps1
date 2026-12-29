#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\NetworkQuality.ps1')
foreach ($bad in @('https://example.com','host:443','two hosts','example.com/path','-bad')) {
    if (Test-TGFNetworkTarget -Target $bad -ErrorAction SilentlyContinue) { throw "Invalid target accepted: $bad" }
}
foreach ($good in @('example.com','127.0.0.1','::1')) {
    if (-not (Test-TGFNetworkTarget -Target $good)) { throw "Valid target rejected: $good" }
}
function Start-Sleep { param($Milliseconds) }
$script:index = 0
function Invoke-TGFNetworkPingSample {
    param($Target,$TimeoutMs,$CancelState)
    $values = @(10,20,$null,40,50)
    $value = $values[$script:index++]
    if ($null -eq $value) { return @{Success=$false;Status='TimedOut';LatencyMs=$null} }
    return @{Success=$true;Status='Success';LatencyMs=$value}
}
$result = Get-TGFNetworkQuality -Target 'example.com' -Count 5
if (-not $result.Success -or $result.Status -ne 'Partial' -or $result.LossPercent -ne 20 -or $result.MedianMs -ne 30 -or $result.P95Ms -ne 50 -or $result.JitterMs -ne 10 -or $result.JitterPairs -ne 2) { throw "Incorrect partial result: $($result | ConvertTo-Json -Compress)" }
function Invoke-TGFNetworkPingSample { param($Target,$TimeoutMs,$CancelState) @{Success=$false;Status='TimedOut';LatencyMs=$null} }
$none = Get-TGFNetworkQuality -Target 'example.com' -Count 5
if ($none.Success -or $none.Status -ne 'Unavailable' -or $null -ne $none.MedianMs -or $null -ne $none.JitterMs -or $none.LossPercent -ne 100) { throw 'Unavailable result incorrect' }
try { Get-TGFNetworkQuality -Target 'example.com' -Count 5 -CancelState @{CancelRequested=$true}; throw 'Cancellation ignored' } catch { if ($_.Exception.Message -eq 'Cancellation ignored') { throw } }
try { Get-TGFNetworkQuality -Target 'example.com' -Count 41; throw 'Count limit ignored' } catch { if ($_.Exception.Message -eq 'Count limit ignored') { throw } }
Remove-Item Function:\Start-Sleep
# Restore the production helper only, then perform one loopback smoke test.
. (Join-Path $PSScriptRoot '..\src\core\NetworkQuality.ps1')
$local = Get-TGFNetworkQuality -Target '127.0.0.1' -Count 5
if (-not $local.Success -or $local.Received -ne 5 -or $local.LossPercent -ne 0) { throw "Loopback failed: $($local | ConvertTo-Json -Compress)" }
"PASS mocks and loopback: received=$($local.Received), loss=$($local.LossPercent)%, median=$($local.MedianMs)ms, p95=$($local.P95Ms)ms"

function Get-NetRoute { param($AddressFamily,$DestinationPrefix,$ErrorAction) [pscustomobject]@{InterfaceIndex=8;InterfaceAlias='VPN';NextHop='192.0.2.1';RouteMetric=10;InterfaceMetric=5} }
function Get-NetIPInterface { param($InterfaceIndex,$AddressFamily,$ErrorAction) [pscustomobject]@{NlMtu=1400} }
function Get-NetAdapter { param($InterfaceIndex,$ErrorAction) [pscustomobject]@{InterfaceDescription='WireGuard Virtual Adapter'} }
$route = Get-TGFRouteSummary
if (-not $route.Success -or $route.Routes.Count -ne 1 -or $route.Routes[0].MTU -ne 1400 -or -not $route.Routes[0].VirtualOrVPN) { throw 'Route summary mock failed' }
'PASS mocked IPv4 route metadata'
