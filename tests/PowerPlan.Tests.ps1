#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\PowerPlan.ps1')
$invalid=$false
try{Read-TGFPowerSchemeLines 'not-a-guid'}catch [System.Management.Automation.ParameterBindingException]{$invalid=$true}
if(!$invalid){throw 'Invalid scheme accepted by query'}
$script:previous = '11111111-1111-1111-1111-111111111111'
$script:created = '22222222-2222-2222-2222-222222222222'
$script:active = $script:previous
$script:state = $null
$script:duplicates = 0
function Get-TGFUltimateState { return $script:state }
function Get-TGFUltimateStatePath { return 'C:\mock\ultimate-plan.json' }
function Test-Path { param($LiteralPath) return $true }
function Set-Content { param($LiteralPath, $Encoding, [Parameter(ValueFromPipeline)]$Value) process { $script:state = $Value | ConvertFrom-Json } }
function Invoke-TGFPowerCfg {
    param([string[]]$Arguments)
    switch ($Arguments[0]) {
        '/getactivescheme' { return "Energieschema-GUID: $script:active (Plan)" }
        '/duplicatescheme' { $script:duplicates++; return "Energieschema-GUID: $script:created (Plan)" }
        '/qh' { return @("Power Scheme GUID: $($Arguments[1]) (Plan)",'Current AC Power Setting Index: 0x00000001') }
        '/setactive' { $script:active = $Arguments[1]; return }
        default { throw 'Unexpected command' }
    }
}
Set-TGFUltimatePlan
if (-not (Test-TGFUltimatePlan) -or $script:state.PreviousGuid -ne $script:previous -or $script:state.CreatedHash -cnotmatch '^[A-F0-9]{64}$') { throw 'Activation, previous state or created plan fingerprint failed' }
Set-TGFUltimatePlan
if ($script:duplicates -ne 1) { throw 'Repeated application duplicated the scheme' }
Undo-TGFUltimatePlan
if ($script:active -ne $script:previous -or (Test-TGFUltimatePlan)) { throw 'Undo did not restore the previous scheme' }
$script:active = '33333333-3333-3333-3333-333333333333'
Set-TGFUltimatePlan
if ($script:duplicates -ne 1 -or -not (Test-TGFUltimatePlan)) { throw 'Reactivation failed' }
Undo-TGFUltimatePlan
if ($script:active -ne '33333333-3333-3333-3333-333333333333') { throw 'Reactivation reverted to stale plan' }
Write-Output 'PASS: German output, activation, repeat, undo and reactivation'
