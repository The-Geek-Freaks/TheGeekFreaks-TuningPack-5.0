# Read-only catalog checks. Never execute tweak commands.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $PSScriptRoot '..\src\core\CatalogQuality.ps1')
$catalog = @(Get-TGFTweakCatalog)
$q = Get-TGFCatalogQuality -Catalog $catalog
if ($q.Count -ne $catalog.Count) { throw 'Every tweak must have quality metadata.' }
foreach ($id in 'TGF-DX-003','TGF-DX-006','TGF-AMD-013','TGF-NV-016','TGF-INTL-005') {
    if (-not $q[$id].Blocked) { throw "Incorrectly allowed: $id" }
}
if ($q['TGF-USB-004-USB-DEVICES'].Reason -notmatch 'nicht die USB-Abfragerate') { throw 'Polling claim not corrected' }
foreach ($id in $q.Keys) {
    $entry = $q[$id]
    if (-not $entry.Label -or -not $entry.Reason -or -not $entry.CategoryCode -or -not $q.ContainsKey($entry.CanonicalId)) { throw "Incomplete quality for $id" }
    foreach ($sibling in $entry.Siblings) {
        if (-not $q.ContainsKey($sibling) -or $q[$sibling].CanonicalId -ne $entry.CanonicalId) { throw "Inconsistent duplicate group: $id" }
    }
}
'PASS: quality metadata, blocked inaccurate entries, aliases and USB description'
# Similar commands with a different supported OS must remain separate choices.
$first = [pscustomobject]@{ Id='TEST-A'; ApplyCommand='Set-Test'; UndoCommand='Undo-Test'; ProbeCommand='Probe-Test'; Risk='Safe'; Tags=@(); Scope=@('W10'); Editions=@(); MinBuild=0; MaxBuild=0; RequiresReboot=$false; Category='test' }
$second = [pscustomobject]@{ Id='TEST-B'; ApplyCommand='Set-Test'; UndoCommand='Undo-Test'; ProbeCommand='Probe-Test'; Risk='Safe'; Tags=@(); Scope=@('W11'); Editions=@(); MinBuild=0; MaxBuild=0; RequiresReboot=$false; Category='test' }
$sample = Get-TGFCatalogQuality -Catalog @($first,$second)
if ($sample['TEST-A'].Siblings.Count -or $sample['TEST-B'].Siblings.Count) { throw 'Different OS scopes must not become aliases' }
'PASS: different compatibility scopes stay independent'
