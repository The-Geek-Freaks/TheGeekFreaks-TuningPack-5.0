#Requires -Version 5.1
# A preview never evaluates catalog scripts, opens a dialog or creates a restore point.
function Get-TGFPreview {
    param([string]$ProfileName, [string]$Language = 'de', [switch]$CheckCatalog)
    $all = @(Get-TGFTweakCatalog)
    $index = @{}
    foreach ($tweak in $all) { $index[$tweak.Id] = $tweak }
    $profiles = @(Get-ChildItem -LiteralPath (Join-Path $script:ModuleRoot 'profiles') -Filter '*.json' -File | Sort-Object Name)
    if (-not $all.Count -or -not $profiles.Count) { throw 'Empty catalog or profiles folder.' }
    if ($CheckCatalog) {
        $manual = 0
        $typed = 0
        $power = 0
        $tasks = 0
        $memory = 0
        $services = 0
        $unsupportedServices = 0
        foreach ($tweak in $all) {
            if ($tweak.ApplyCommand -match '^\s*Write-Host\b') { $manual++ }
            if (Get-TGFRegistryPlan $tweak.ApplyCommand) { $typed++ }
            if (Get-TGFPowerTargetPlan $tweak.ApplyCommand) { $power++ }
            if (Get-TGFTaskTargetPlan $tweak.ApplyCommand) { $tasks++ }
            if (Get-TGFMemoryTargetPlan $tweak.Id $tweak.ApplyCommand) { $memory++ }
            if (Get-TGFServicePlan $tweak.ApplyCommand) { $services++ }
            elseif ($tweak.ApplyCommand -match '^\s*Stop-Service\b') { $unsupportedServices++ }
            foreach ($key in 'ApplyCommand','UndoCommand','ProbeCommand') {
                $syntax = $null
                $null = [Management.Automation.Language.Parser]::ParseInput($tweak.$key, [ref]$null, [ref]$syntax)
                if ($syntax -or [string]::IsNullOrWhiteSpace($tweak.$key)) { throw "$($tweak.Id) - $key is invalid" }
            }
        }
        foreach ($profile in $profiles) {
            $definition = Get-TGFProfileDefinition $profile.BaseName
            $seen = @{}
            foreach ($id in $definition.tweaks) {
                $item = $index[$id]
                if (-not $item -or $seen.ContainsKey($id) -or $item.ApplyCommand -match '^\s*Write-Host\b') {
                    throw "$($profile.Name) - missing, repeated or manual ID $id"
                }
                $seen[$id] = $true
                if ($definition.targetAudience -eq 'beginner' -and (-not $item.BeginnerSafe -or $item.Risk -ne 'Safe' -or
                    $item.Recommendation -ne 'Recommended' -or -not (Get-TGFRegistryPlan $item.ApplyCommand))) {
                    throw "$($profile.Name) - unsuitable beginner action $id"
                }
            }
        }
        return [pscustomobject]@{
            Blocked = @($all | Where-Object { $_.Quality.Blocked }).Count
            Aliases = @($all | Where-Object { $_.Quality.CanonicalId -ne $_.Id }).Count
            CatalogEntries = $all.Count; UniqueIds = $index.Count; Manual = $manual
            RegistrySnapshots = $typed; ServiceSnapshots = $services; PowerSnapshots = $power; TaskSnapshots = $tasks; MemorySnapshots = $memory; UnsupportedServices = $unsupportedServices; Profiles = $profiles.Count; CommandsParsed = 3 * $all.Count
        }
    }
    if (-not $ProfileName) {
        foreach ($profile in $profiles) {
            $data = Get-TGFProfileDefinition $profile.BaseName
            [pscustomobject]@{
                Profile = $data.id; Count = $data.tweaks.Count; Risk = $data.riskLevel
                Description = if ($Language -eq 'de') { $data.descriptionDE } else { $data.description }
            }
        }
        return
    }
    $data = Get-TGFProfileDefinition $ProfileName
    $compat = Get-TGFSystemCompatibility
    if (-not $compat.Success) { throw "Compatibility scan failed: $($compat.Error)" }
    foreach ($id in $data.tweaks) {
        $item = $index[$id]
        if (-not $item) { throw "Unknown tweak: $id" }
        $plan = @(Get-TGFRegistryPlan $item.ApplyCommand)
        $check = Test-TGFTweakCompatibility -TweakId $id -CompatibilityResult $compat
        $status = if ($item.Quality.Blocked) { 'Blocked' }
            elseif (-not $item.IsApplicable()) { 'OS' }
            elseif (-not $check.Safe) { 'Conflict' }
            elseif ($item.ApplyCommand -match '^\s*Write-Host\b') { 'Manual' }
            elseif ($plan.Count -and (Test-TGFRegistryPlan $plan)) { 'Already set' }
            else { 'Planned' }
        [pscustomobject]@{
            Id = $item.Id; Quality = $item.Quality.Label; Status = $status; Risk = $item.Risk.ToString()
            Name = if ($Language -eq 'de' -and $item.NameDE) { $item.NameDE } else { $item.Name }
            Undo = if ($plan.Count -or (Get-TGFServicePlan $item.ApplyCommand) -or (Get-TGFMemoryTargetPlan $item.Id $item.ApplyCommand) -or (Get-TGFPowerTargetPlan $item.ApplyCommand) -or (Get-TGFTaskTargetPlan $item.ApplyCommand) -or $item.ApplyCommand -in 'Set-TGFMouseFix','Set-TGFUltimatePlan') { 'Snapshot' }
                   elseif ($item.UndoCommand -match '^Write-Host') { 'Manual' } else { 'Catalog' }
            Reboot = $item.RequiresReboot; Reasons = if ($item.Quality.Blocked) { @($item.Quality.Reason) } else { @($check.Reasons) }
            Source = $item.Quality.SourceUrl; Command = if ($item.Quality.Blocked) { $null } else { $item.ApplyCommand }
        }
    }
}
