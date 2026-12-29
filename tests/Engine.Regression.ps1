#Requires -Version 5.1
# Exercise production code with in-memory stores. No administrator rights, registry or file mutations.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $PSScriptRoot '..\src\core\SetupWizard.ps1')
$script:CachedOSInfo = @{ IsW10 = $false; IsW11 = $true; IsLTSC = $false; Build = 26100 }
$all = @(Get-TGFTweakCatalog)
$ids = @{}
foreach ($item in $all) {
    if ($ids[$item.Id]) { throw "Duplicate $($item.Id)" }
    $ids[$item.Id] = $item
}
if ($ids['TGF-FPS-009']) { throw 'Ambiguous legacy ID was reused' }
$display = Get-RecommendedProfile -Answers @{ 1 = 'music'; 2 = 'beginner' } -Tags @('audio')
if ($display.ProfileId -ne 'AudioProduction' -or $display.TweakCount -ne 3) { throw 'Wizard selected the wrong audio profile' }
function Get-TGFTweakCatalog { $all }
function New-TGFRestorePoint { throw 'Dry run attempted to create a restore point' }
function Invoke-TGFProbe { throw 'Dry run attempted to evaluate a probe' }
$profiles = Get-ChildItem (Join-Path $PSScriptRoot '..\src\profiles') -Filter '*.json'
foreach ($file in $profiles) {
    $outcome = Invoke-TGFProfile $file.BaseName -DryRun -CreateRestorePoint -CompatibilityResult @{ Success = $true } 6>$null
    if (-not $outcome.Success -or $outcome.SuccessCount -ne (Get-TGFProfileDefinition $file.BaseName).tweaks.Count) {
        throw "Profile validation failed: $($file.BaseName)"
    }
}
$partial = Invoke-TGFProfile GamingLight -DryRun -CompatibilityResult @{ Success = $true; UnsafeTweaks = @('TGF-GAM-*') } 6>$null
if ($partial.Success -or $partial.SkippedCount -ne 1) { throw 'Conflict was ignored' }
$denied = $false
try { $null = Invoke-TGFApply $ids['TGF-FPS-001'] } catch { $denied = $_.Exception.Message -like '*outside preview*' }
if (-not $denied) { throw 'Preview allowed writes' }
$manual = $all | Where-Object { $_.ApplyCommand -match '^Write-Host' } | Select-Object -First 1
if ((Invoke-TGFApply $manual -DryRun).Success) { throw 'Manual step counted as applied' }
foreach ($bad in 'Get-Item -LiteralPath Env:\TGF_MISSING_TEST_VALUE','cmd.exe /c exit 7') {
    $caught = $false
    try { $null = Invoke-TGFSafeCommand $bad -WarningAction SilentlyContinue } catch { $caught = $true }
    if (-not $caught) { throw "Command error lost: $bad" }
}
$script:memory = @{}
$script:store = @{}
$script:fail = ''
function Read-TGFRegistryValue {
    param($Target)
    $k = "$($Target.Path)/$($Target.Name)"
    if ($script:memory.ContainsKey($k)) { return $script:memory[$k].Clone() }
    return @{ Path = $Target.Path; Name = $Target.Name; Exists = $false }
}
function Write-TGFRegistryValue {
    param($Target)
    if ($script:fail -and $Target.Name -eq $script:fail) { $script:fail = ''; throw 'Simulated failure' }
    $k = "$($Target.Path)/$($Target.Name)"
    if ($Target.Exists) { $script:memory[$k] = $Target.Clone() }
    else { $script:memory.Remove($k) }
}
function Get-ChildItem { param($LiteralPath,$Filter,[switch]$File,$ErrorAction) if ($Filter -ne '*.clixml') { throw 'Unexpected inventory' }; @() }
function Test-Path { param($LiteralPath) $script:store.ContainsKey($LiteralPath) }
function Export-Clixml {
    param($LiteralPath,$Depth,[switch]$NoClobber,[Parameter(ValueFromPipeline)]$InputObject)
    begin { $saved = @() }
    process { $saved += $InputObject }
    end { $script:store[$LiteralPath] = [Management.Automation.PSSerializer]::Serialize($saved,5) }
}
function Import-Clixml { param($LiteralPath) [Management.Automation.PSSerializer]::Deserialize($script:store[$LiteralPath]) }
function Remove-Item { param($LiteralPath) $script:store.Remove($LiteralPath) }
$script:scale = 125
function Get-TGFDisplayScale { $script:scale }
$mouse = Get-TGFMousePlan 125
$initial = $mouse[1].Clone()
$initial.Value = [byte[]]@(1,4,9,16)
Write-TGFRegistryValue $initial
Set-TGFMouseFix
Set-TGFMouseFix
if (-not (Test-TGFMouseFix)) { throw 'Mouse curves not applied' }
$script:scale = 110
$failed = $false
try { Set-TGFMouseFix } catch { $failed = $true }
if (-not $failed) { throw 'Unsupported scaling accepted' }
$foreign=$mouse[1].Clone()
$foreign.Value=[byte[]]@(12,13,14,15)
Write-TGFRegistryValue $foreign
$conflict=$false
try{Undo-TGFMouseFix}catch{$conflict=$_.Exception.Message -like 'Konflikt*'}
if(-not $conflict -or -not (Test-TGFRegistryPlan @($foreign))){throw 'Foreign mouse curve was overwritten'}
Write-TGFRegistryValue $mouse[1]
Undo-TGFMouseFix
if ($script:memory.Count -ne 1 -or -not (Test-TGFRegistryPlan @($initial))) { throw 'Original binary value not restored' }
$script:scale = 150
$script:fail = 'SmoothMouseYCurve'
$failed = $false
try { Set-TGFMouseFix } catch { $failed = $true }
if (-not $failed -or $script:memory.Count -ne 1 -or -not (Test-TGFRegistryPlan @($initial))) { throw 'Partial write not recovered' }
$script:store.Clear()
$script:memory.Clear()
$count = 0
foreach ($item in $all) {
    $plan = @(Get-TGFRegistryPlan $item.ApplyCommand)
    if (-not $plan.Count) { continue }
    Invoke-TGFRegistryChange $item.Id $plan
    Invoke-TGFRegistryChange $item.Id $plan -Undo
    if ($script:memory.Count -or $script:store.Count) { throw "Snapshot leak: $($item.Id)" }
    $count++
}
if ($count -lt 1) { throw 'No registry plans exercised' }
$script:store[$script:Config.JournalPath] = 'journal'
function Get-Content {
    '{"TweakId":"A","Success":true,"Action":"Apply"}'
    '{"TweakId":"B","Success":true,"Action":"Apply"}'
    '{"TweakId":"A","Success":true,"Action":"Undo"}'
    '{"TweakId":"B","Success":false,"Action":"Undo"}'
    '{"TweakId":"C","Success":false,"Action":"Apply"}'
}
if ((@(Get-TGFAppliedTweaks) -join ',') -ne 'B') { throw 'Incorrect active journal state' }
"PASS: $($profiles.Count) profiles, conflicts, read-only gate, manual steps, command failures, $count registry round trips, mouse recovery, journal"
