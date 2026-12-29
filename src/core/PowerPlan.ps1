#Requires -Version 5.1
# The state file records the previous scheme and the scheme created by this feature.
function Get-TGFPowerGuidFromOutput {
    param($Output)
    $text = ($Output | Out-String)
    $match = [regex]::Match($text, '(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}')
    if (-not $match.Success) { throw 'powercfg did not return a power scheme GUID.' }
    return $match.Value.ToLowerInvariant()
}
function Invoke-TGFPowerCfg {
    param([string[]]$Arguments)
    $output = & powercfg.exe @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "powercfg $($Arguments[0]) failed with exit code $LASTEXITCODE" }
    return $output
}
function Get-TGFUltimateStatePath { Join-Path $env:LOCALAPPDATA 'TGF5\ultimate-plan.json' }
function Get-TGFUltimateState {
    $path = Get-TGFUltimateStatePath
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    return Get-Content -LiteralPath $path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
}
function Get-TGFActivePowerGuid { Get-TGFPowerGuidFromOutput (Invoke-TGFPowerCfg @('/getactivescheme')) }
function Test-TGFUltimatePlan {
    $state = Get-TGFUltimateState
    if (-not $state -or -not $state.CreatedGuid) { return $false }
    return (Get-TGFActivePowerGuid) -eq $state.CreatedGuid
}
function Set-TGFUltimatePlan {
    $path = Get-TGFUltimateStatePath
    $state = Get-TGFUltimateState
    if ($state) {
        if (-not $state.CreatedGuid -or -not $state.PreviousGuid) { throw 'Ultimate power plan state is incomplete.' }
        $active = Get-TGFActivePowerGuid
        if ($active -eq $state.CreatedGuid) { return }
        $state.PreviousGuid = $active
        $state | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop
        Invoke-TGFPowerCfg @('/setactive', [string]$state.CreatedGuid) | Out-Null
        if (-not (Test-TGFUltimatePlan)) { throw 'Ultimate power plan activation could not be verified.' }
        return
    }
    $previous = Get-TGFActivePowerGuid
    $guid = Get-TGFPowerGuidFromOutput (Invoke-TGFPowerCfg @('/duplicatescheme', 'e9a42b02-d5df-448d-aa00-03f14749eb61'))
    if ($guid -eq $previous) { throw 'powercfg returned the previously active GUID; activation stopped.' }
    $directory = Split-Path -Parent $path
    if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory -Force -ErrorAction Stop | Out-Null }
    @{ PreviousGuid = $previous; CreatedGuid = $guid } | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop
    Invoke-TGFPowerCfg @('/setactive', $guid) | Out-Null
    if (-not (Test-TGFUltimatePlan)) { throw 'Ultimate power plan activation could not be verified.' }
}
function Undo-TGFUltimatePlan {
    $state = Get-TGFUltimateState
    if (-not $state) { throw 'No saved previous power plan exists.' }
    if (-not $state.PreviousGuid -or -not $state.CreatedGuid) { throw 'Ultimate power plan state is incomplete.' }
    Invoke-TGFPowerCfg @('/setactive', [string]$state.PreviousGuid) | Out-Null
    if ((Get-TGFActivePowerGuid) -ne $state.PreviousGuid) { throw 'Previous power plan activation could not be verified.' }
    # Retain the created scheme and state, allowing repeated use without creating duplicates.
}