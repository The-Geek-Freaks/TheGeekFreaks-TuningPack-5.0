#Requires -Version 5.1
# Isolated regression tests. No network settings are changed.
$ErrorActionPreference = 'Stop'
$path = Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\AdvancedTools.ps1'
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw 'AdvancedTools has parser errors' }
$fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-TGFPrimaryPhysicalAdapter' }, $true)
Invoke-Expression $fn.Extent.Text
function Get-NetAdapter { param([switch]$Physical, $ErrorAction) $script:mockAdapters }
function Get-NetRoute { param($DestinationPrefix, $ErrorAction) $script:mockRoutes }
$script:mockAdapters = @(
    [pscustomobject]@{Name='Ethernet';InterfaceDescription='Intel Ethernet';Status='Up';ifIndex=4},
    [pscustomobject]@{Name='Wi-Fi';InterfaceDescription='Wireless';Status='Up';ifIndex=7},
    [pscustomobject]@{Name='VPN';InterfaceDescription='WireGuard';Status='Up';ifIndex=2}
)
$script:mockRoutes = @([pscustomobject]@{InterfaceIndex=2;RouteMetric=1},[pscustomobject]@{InterfaceIndex=7;RouteMetric=5})
if ((Get-TGFPrimaryPhysicalAdapter).Name -ne 'Wi-Fi') { throw 'Must skip VPN route and select routed physical interface' }
$script:mockRoutes = @([pscustomobject]@{InterfaceIndex=2;RouteMetric=1})
if ($null -ne (Get-TGFPrimaryPhysicalAdapter)) { throw 'Must not guess when no physical default route exists' }
$script:mockAdapters = @()
if ($null -ne (Get-TGFPrimaryPhysicalAdapter)) { throw 'Must return null without a physical adapter' }
Write-Output 'PASS: physical route selection, VPN exclusion, missing route and missing adapters'
foreach($name in 'Get-TGFActiveNIC','Get-TGFNICTuningReport','Invoke-TGFAutoTune') {
    $def=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true)
    Invoke-Expression $def.Extent.Text
}
$script:NICVendorProfiles=@{}
$script:mockAdapters=@([pscustomobject]@{Name='Ethernet';InterfaceDescription='Intel';Status='Up';ifIndex=4;InterfaceIndex=4;LinkSpeed='1 Gbps'})
$script:mockRoutes=@([pscustomobject]@{InterfaceIndex=4;RouteMetric=1})
function Get-TGFNICVendor {param($Adapter) 'Fixture'}
function Get-NetAdapterAdvancedProperty {param($Name,$ErrorAction) $script:mockProperties}
function Get-NetIPAddress {param($InterfaceIndex,$AddressFamily,$ErrorAction) $null}
$script:mockProperties=@()
$empty=Get-TGFActiveNIC
if($empty.Score -ne 0 -or $empty.NeedsOptimization -or $empty.Issues.Count){throw 'Empty properties reported as a problem'}
$script:mockProperties=@([pscustomobject]@{RegistryKeyword='*FlowControl';RegistryValue=1},[pscustomobject]@{RegistryKeyword='*InterruptModeration';RegistryValue=1},[pscustomobject]@{RegistryKeyword='*EEE';RegistryValue=1},[pscustomobject]@{RegistryKeyword='*LsoV2IPv4';RegistryValue=1},[pscustomobject]@{RegistryKeyword='WakeOnMagicPacket';RegistryValue=1})
$active=Get-TGFActiveNIC
$report=@(Get-TGFNICTuningReport)
if($active.Score -ne 71 -or $active.NeedsOptimization -or $active.Issues.Count -or $report[0].ScorePercent -ne 71 -or $report[0].Issues.Count -or $report[0].Status -ne 'Treiberangaben erfasst'){throw 'Present features misclassified'}
function Backup-TGFNICSettings {param($AdapterName) @{Success=$false;Path=$null}}
$script:tuneCalls=0
function Invoke-TGFUltraNICTuning {param($AdapterName,[switch]$DryRun,[switch]$Aggressive) $script:tuneCalls++;@{Changes=@();Errors=@()}}
$r=Invoke-TGFAutoTune
if($r.Success -or $script:tuneCalls -or $r.Error -notmatch 'Sicherung'){throw 'Backup failure did not block tuning'}
$r=Invoke-TGFAutoTune -SkipBackup
if(-not $r.Success -or $script:tuneCalls -ne 1){throw 'Explicit SkipBackup not respected'}
'PASS neutral driver coverage and backup gating'

# No real NIC, files, registry, driver, process or network here.
$script:mockAdapters[0]|Add-Member -NotePropertyName InterfaceGuid -NotePropertyValue '{86252f01-64d1-4849-b24f-cd9f905ef9b0}'
$script:tuneCalls=0
$script:backupCalls=0
function Backup-TGFNICSettings {param($AdapterName) $script:backupCalls++;@{Success=$true;Path='memory'}}
function Get-TGFRequiredPhysicalAdapter { $script:mockAdapters[0] }
function Test-Path {param($LiteralPath,$PathType) $true}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:resultJson}
function Invoke-TGFUltraNICTuning {param($AdapterName,[switch]$DryRun,[switch]$Aggressive,$ExpectedGuid)
    if($ExpectedGuid -ne $script:mockAdapters[0].InterfaceGuid) {throw 'No identity check'}
    $script:tuneCalls++;@{Changes=@();Errors=@()}
}
$script:resultJson='{"SchemaVersion":2,"Adapters":[{"Name":"Ethernet","InterfaceGuid":"86252f01-64d1-4849-b24f-cd9f905ef9b1","Properties":[{"RegistryKeyword":"*RSS","RegistryValue":1}]}]}'
$r=Invoke-TGFAutoTune
if($r.Success -or $script:tuneCalls){throw 'Stale adapter backup accepted'}
$script:resultJson=$script:resultJson.Replace('905ef9b1','905ef9b0')
$r=Invoke-TGFAutoTune
if(-not $r.Success -or $script:tuneCalls -ne 1){throw "Valid backup refused. $($r.Error)"}
$r=Invoke-TGFAutoTune -DryRun
if(-not $r.Success -or $script:backupCalls -ne 2){throw 'Preview must skip backup'}
$r=Invoke-TGFAutoTune -ExpectedGuid '{86252f01-64d1-4849-b24f-cd9f905ef9b1}'
if($r.Success -or $script:tuneCalls -ne 2){throw 'Wrong target accepted'}
$def=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-TGFHardcoreNICTuning'}, $true)
if($def.Extent.Text -match 'netsh|SystemResponsiveness|DisableStealthMode|Enable-NetAdapterPacketDirect'){throw 'Global network change reintroduced'}
'PASS preview, correct and mismatched adapter snapshots, no global presets'
