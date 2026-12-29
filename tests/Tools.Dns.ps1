#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\AppInstaller.ps1')
$script:dnsWrites = 0
function Resolve-DnsName {
    param($Name,$Server,$Type,[switch]$DnsOnly,[switch]$NoHostsFile,[switch]$QuickTimeout,$ErrorAction)
    if ($Server -eq '1.1.1.1' -and $Name -ne 'example.net') { return @{ IPAddress = '192.0.2.1' } }
    if ($Server -eq '9.9.9.9') { return @{ IPAddress = '192.0.2.1' } }
    throw 'Simulated timeout'
}
function Get-TGFRequiredPhysicalAdapter { @{ Name = 'Mock'; ifIndex = 12 } }
function Get-NetRoute { $null }
function Set-DnsClientServerAddress {
    param($InterfaceIndex,$ServerAddresses,$ErrorAction)
    if ($InterfaceIndex -ne 12) { throw 'Wrong adapter' }
    $script:dnsWrites++
    $script:servers = $ServerAddresses
}
function Get-DnsClientServerAddress { @{ ServerAddresses = $script:servers } }
function Clear-DnsClientCache {}
$best = @(Measure-TGFDNSProviders)
if ($best.Count -ne 1 -or $best[0].Key -ne 'Quad9' -or $script:dnsWrites) { throw 'Unreliable or failed DNS service ranked' }
$blocked = $false
try { $null = Set-TGFDNSProvider -ProviderKey Quad9 -InterfaceIndex 9 } catch { $blocked = $true }
if (-not $blocked -or $script:dnsWrites) { throw 'Changed route did not block write' }
$result = Set-TGFDNSProvider -ProviderKey Quad9 -InterfaceIndex 12
if (-not $result.Success -or $script:dnsWrites -ne 1 -or ($script:servers -join ',') -ne '9.9.9.9,149.112.112.112') { throw 'Wrong DNS pair or interface' }
'PASS: DNS timeouts, three answers, changed route, matching primary/secondary and readback'
