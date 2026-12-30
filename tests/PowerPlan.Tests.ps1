#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src\core\PowerPlan.ps1')
$invalid=$false
try{Read-TGFPowerSchemeLines 'not-a-guid'}catch [System.Management.Automation.ParameterBindingException]{$invalid=$true}
if(!$invalid){throw 'Invalid scheme accepted by query'}
function Get-TGFTweakCatalog { @([pscustomobject]@{Id='TGF-POWER-OWNER';ApplyCommand='Set-TGFUltimatePlan';UndoCommand='Undo-TGFUltimatePlan'},[pscustomobject]@{Id='TGF-OTHER';ApplyCommand='Set-TGFUltimatePlan';UndoCommand='Undo-TGFUltimatePlan'},[pscustomobject]@{Id='TGF-IMPOSTOR';ApplyCommand='Other';UndoCommand='Undo-TGFUltimatePlan'}) }
$script:previous = '11111111-1111-1111-1111-111111111111'
$script:created = '22222222-2222-2222-2222-222222222222'
$script:active = $script:previous
$script:state = $null
$script:duplicates = 0
$script:settings=@{};$script:switches=0
function Get-TGFUltimateState { return $script:state }
function Get-TGFUltimateStatePath { return 'C:\mock\ultimate-plan.json' }
function Test-Path { param($LiteralPath) return $true }
function Set-Content { param($LiteralPath, $Encoding, [Parameter(ValueFromPipeline)]$Value) process { $script:state = $Value | ConvertFrom-Json } }
function Invoke-TGFPowerCfg {
    param([string[]]$Arguments)
    switch ($Arguments[0]) {
        '/getactivescheme' { return "Energieschema-GUID: $script:active (Plan)" }
        '/duplicatescheme' { $script:duplicates++; return "Energieschema-GUID: $script:created (Plan)" }
        '/qh' { return @("Power Scheme GUID: $($Arguments[1]) (Plan)","Current AC Power Setting Index: $($script:settings[[string]$Arguments[1]])") }
        '/setactive' { $script:switches++;$script:active = $Arguments[1]; return }
        default { throw 'Unexpected command' }
    }
}
Set-TGFUltimatePlan
if (-not (Test-TGFUltimatePlan) -or $script:state.PreviousGuid -ne $script:previous -or $script:state.CreatedHash -cnotmatch '^[A-F0-9]{64}$' -or $script:state.PreviousHash -cnotmatch '^[A-F0-9]{64}$') { throw 'Activation, previous state or created plan fingerprint failed' }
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

# A foreign active plan, edited source plan or edited created plan must never be switched away from.
$script:active=$script:previous;Set-TGFUltimatePlan
$third='44444444-4444-4444-4444-444444444444';$script:active=$third;$before=$script:switches
try{Undo-TGFUltimatePlan;throw 'Foreign active plan overwritten'}catch{if($_.Exception.Message -eq 'Foreign active plan overwritten'){throw}}
if($script:active -cne $third -or $script:switches -ne $before){throw 'Foreign plan changed'}
$script:active=$script:created;$script:settings[$script:created]='changed-created';$before=$script:switches
try{Undo-TGFUltimatePlan;throw 'Edited TGF plan accepted'}catch{if($_.Exception.Message -eq 'Edited TGF plan accepted'){throw}}
if($script:active -cne $script:created -or $script:switches -ne $before){throw 'Edited created plan changed'}
$script:settings.Remove($script:created);$script:settings[$script:previous]='changed-original'
try{Undo-TGFUltimatePlan;throw 'Edited original plan accepted'}catch{if($_.Exception.Message -eq 'Edited original plan accepted'){throw}}
if($script:active -cne $script:created -or $script:switches -ne $before){throw 'Edited original plan activated'}
$script:settings.Remove($script:previous);$savedHash=$script:state.PreviousHash;$script:state.PreviousHash=''
try{Undo-TGFUltimatePlan;throw 'Legacy unverified previous plan accepted'}catch{if($_.Exception.Message -eq 'Legacy unverified previous plan accepted'){throw}}
$script:state.PreviousHash=$savedHash;Undo-TGFUltimatePlan
$before=$script:switches;Undo-TGFUltimatePlan
if($script:switches -ne $before -or $script:active -cne $script:previous){throw 'Already-restored plan switched again'}
'PASS foreign active plan, edited plans, missing legacy proof and already-restored no-op'

# Recovery ownership is created only with a new owned record, never inferred for legacy records.
$script:state=$null;$script:active=$script:previous
Set-TGFUltimatePlan -OwnerId 'TGF-POWER-OWNER'
if($script:state.OwnerId -cne 'TGF-POWER-OWNER' -or $script:state.RecoveryPending -ne $true -or (Get-TGFUltimateRecoveryId) -cne 'TGF-POWER-OWNER'){throw 'Owned pending recovery was not recorded'}
$script:active='44444444-4444-4444-4444-444444444444'
$denied=$false
try{Set-TGFUltimatePlan -OwnerId 'TGF-POWER-OWNER'}catch{$denied=$true}
if(!$denied -or $script:state.PreviousGuid -cne $script:previous -or $script:active -cne '44444444-4444-4444-4444-444444444444'){throw 'Pending apply overwrote a third plan or the original receipt'}
$script:active=$script:created
try{Undo-TGFUltimatePlan -OwnerId 'TGF-OTHER';throw 'Foreign owner accepted'}catch{if($_.Exception.Message -eq 'Foreign owner accepted'){throw}}
if($script:active -cne $script:created -or !$script:state.RecoveryPending){throw 'Foreign owner changed state'}
Undo-TGFUltimatePlan -OwnerId 'TGF-POWER-OWNER'
if($script:state.RecoveryPending -ne $false -or (Get-TGFUltimateRecoveryId)){throw 'Confirmed recovery remains active'}
$script:settings[$script:created]='changed-by-user'
try{Set-TGFUltimatePlan -OwnerId 'TGF-OTHER';throw 'Edited plan ownership transferred'}catch{if($_.Exception.Message -eq 'Edited plan ownership transferred'){throw}}
if($script:state.OwnerId -cne 'TGF-POWER-OWNER' -or $script:active -cne $script:previous){throw 'Edited plan changed during transfer'}
$script:settings.Remove($script:created);$script:state.RecoveryPending=$true
try{Set-TGFUltimatePlan -OwnerId 'TGF-OTHER';throw 'Pending ownership transferred'}catch{if($_.Exception.Message -eq 'Pending ownership transferred'){throw}}
$script:state.RecoveryPending=$false
$script:active='44444444-4444-4444-4444-444444444444'
try{Set-TGFUltimatePlan -OwnerId 'TGF-OTHER';throw 'Third-plan ownership transferred'}catch{if($_.Exception.Message -eq 'Third-plan ownership transferred'){throw}}
$script:active=$script:previous
Set-TGFUltimatePlan -OwnerId 'TGF-OTHER'
if($script:state.OwnerId -cne 'TGF-OTHER' -or !$script:state.RecoveryPending -or $script:active -cne $script:created){throw 'Closed verified owner could not transfer'}
Undo-TGFUltimatePlan -OwnerId 'TGF-OTHER'
if($script:state.RecoveryPending -or $script:active -cne $script:previous){throw 'Transferred owner undo failed'}
try{Set-TGFUltimatePlan -OwnerId 'TGF-IMPOSTOR';throw 'Non-ultimate ID accepted'}catch{if($_.Exception.Message -eq 'Non-ultimate ID accepted'){throw}}
$script:state.PSObject.Properties.Remove('OwnerId');$script:state.PSObject.Properties.Remove('RecoveryPending')
Set-TGFUltimatePlan -OwnerId 'TGF-OTHER'
if($script:state.OwnerId -or $null -ne $script:state.PSObject.Properties['RecoveryPending'] -or (Get-TGFUltimateRecoveryId)){throw 'Legacy or external record was assigned an owner'}

$script:state=[pscustomobject]@{OwnerId='TGF-POWER-OWNER';RecoveryPending='true';PreviousGuid=$script:previous;CreatedGuid=$script:created}
try{$null=Get-TGFUltimateRecoveryId;throw 'Invalid recovery flag accepted'}catch{if($_.Exception.Message -eq 'Invalid recovery flag accepted'){throw}}
$script:state.RecoveryPending=$true;$script:state.OwnerId='TGF-IMPOSTOR'
try{$null=Get-TGFUltimateRecoveryId;throw 'Invalid recovery owner accepted'}catch{if($_.Exception.Message -eq 'Invalid recovery owner accepted'){throw}}
'PASS ownership guard, pending recovery detection and unowned legacy preservation'

# A persistence failure after duplication must identify the plan and never claim cleanup.
$script:state=$null;$script:active=$script:previous;$savedDuplicates=$script:duplicates
function Set-Content {param($LiteralPath,$Encoding,[Parameter(ValueFromPipeline)]$Value) process{throw 'simulated disk failure'}}
try{Set-TGFUltimatePlan;throw 'State write failure ignored'}catch{if($_.Exception.Message -notmatch [regex]::Escape($script:created) -or $_.Exception.Message -notmatch 'nicht vollständig gespeichert'){throw}}
if($script:duplicates -ne ($savedDuplicates+1) -or $script:active -cne $script:previous){throw 'Partial duplicate was misreported'}
'PASS created scheme identity reported on partial state-write failure'

# Local translation lookup test; no operating-system operation.
Add-Type -TypeDefinition "using System.Collections.Generic; public static class TgfLanguage { public static bool English=false; public static Dictionary<string,string> Map=new Dictionary<string,string>(); public static string Text(string s) { string v; return English && Map.TryGetValue(s,out v) ? v : s; } }"
$dict=Get-Content (Join-Path $PSScriptRoot '..\src\i18n\rollback-runtime.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
foreach($property in $dict.PSObject.Properties){[TgfLanguage]::Map[$property.Name]=[string]$property.Value}
$de='Ein anderer Energieplan ist aktiv. Keine Änderung; Sicherung bleibt erhalten.'
if((Get-TGFPowerRollbackText $de) -cne $de){throw 'German fallback changed'}
[TgfLanguage]::English=$true
if((Get-TGFPowerRollbackText $de) -cne 'A different power plan is active. Nothing changed; the backup is retained.'){throw 'English conflict message missing'}
'PASS German and English power-plan conflict messages'
