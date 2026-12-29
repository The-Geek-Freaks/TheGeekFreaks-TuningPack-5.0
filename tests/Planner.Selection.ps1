#Requires -Version 5.1
# Run the actual WPF confirmation with isolated inputs, closing the dialog without accepting.
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'core\Planner.ps1')
$all = @(Get-TGFTweakCatalog)
$items = @($all | Where-Object { $_.Id -in @('TGF-FPS-001','TGF-FPS-007','TGF-INP-001','TGF-PS-005') })
$script:CachedOSInfo = @{ IsW10=$false; IsW11=$true; IsLTSC=$false; Build=26100 }
function Get-TGFSystemCompatibility { @{Success=$true; UnsafeTweaks=@('TGF-PS-*')} }
function Get-CimInstance { @() }
function Get-TGFAppliedTweaks { @() }
function Get-TGFTweakCatalog { $items }
function Read-TGFRegistryValue { @{Exists=$false} }
function Invoke-TGFApply { throw 'Unexpected write' }
function Invoke-TGFUndo { throw 'Unexpected undo' }
$rows = @(Get-TGFPlanRows $items (Get-TGFSystemCompatibility) @())
if ($rows.Count -ne 4 -or @($rows | Where-Object CanApply).Count -ne 3) { throw 'Incomplete planning rows' }
foreach ($request in @('TGF-FPS-001,TGF-FPS-001','TGF-PS-005','TGF-FPS-007,TGF-INP-001','NOT-AN-ID')) {
    $rejected = $false
    try { $null = Resolve-TGFSelection -Ids ($request -split ',') -Rows $rows } catch { $rejected = $true }
    if (-not $rejected) { throw "Invalid selection accepted: $request" }
}
function Get-TGFRecoveryIds { @('TGF-INP-001') }
$blocked = $false
try { Assert-TGFBatchTargets $items @('TGF-FPS-001','TGF-FPS-007') } catch { $blocked = $_.Exception.Message -like '*Zielkonflikt*' }
if (-not $blocked) { throw 'Another ID already owns the target' }
$existingRows = @(Get-TGFPlanRows $items (Get-TGFSystemCompatibility) @('TGF-INP-001'))
if (($existingRows | Where-Object Id -eq 'TGF-FPS-007').CanApply) { throw 'Planner incorrectly offers overlapping change' }
$rejected = $false
try { $null = Resolve-TGFSelection -Ids 'TGF-FPS-001' -Rows $rows -Undo } catch { $rejected = $true }
if (-not $rejected) { throw 'Missing snapshot accepted' }
$source = (Get-Command Confirm-TGFPlan).Definition
if (-not $source.Contains('return [bool]$review.ShowDialog()')) { throw 'Unexpected dialog contract' }
# Replace the confirmation boundary in memory. All write operations remain unreachable.
$onLoad = {
    $review.Opacity = 0
    $review.ShowInTaskbar = $false
    $review.ShowActivated = $false
    $review.Add_ContentRendered({
        $script:displayed = $text.Text.Contains('TGF-FPS-001') -and $text.Text.Contains('AutoGameModeEnabled')
        $review.DialogResult = $false
    })
}
$source = $source.Replace('return [bool]$review.ShowDialog()', $onLoad.ToString() + [Environment]::NewLine + 'return [bool]$review.ShowDialog()')
$sample = @(Resolve-TGFSelection -Ids 'TGF-FPS-001' -Rows $rows)
$accepted = & ([scriptblock]::Create($source)) -Action 'Test' -Plan $sample
if ($accepted -or -not $script:displayed) { throw 'Confirmation or cancel failed' }
'PASS: exact ID, duplicate, overlap, conflict, unavailable rollback and WPF cancellation'
