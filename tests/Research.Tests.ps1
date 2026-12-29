#Requires -Version 5.1
# Offline only. Exercise the new catalog branch and the command-level exclusions.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
$catalog=@(Get-TGFTweakCatalog)
$policies=@($catalog|Where-Object Id -like 'TGF-RES-*')
$active=@($policies | Where-Object ApplyCommand -notmatch '^Write-Host')
if($policies.Count -ne 15 -or $active.Count -ne 13){throw 'Research catalog incomplete'}
$targets=@{}
foreach($item in $catalog){
    foreach($part in @(Get-TGFRegistryPlan $item.ApplyCommand)){
        $name="$($part.Path)\$($part.Name)"
        $targets[$name]=1+[int]$targets[$name]
    }
}
foreach($entry in $active){
    $plan=@(Get-TGFRegistryPlan $entry.ApplyCommand)
    if($plan.Count -ne 1 -or $plan[0].Path -notlike 'HKCU:\*' -or $plan[0].Kind -ne 'DWord'){throw "Wrong scope for $($entry.Id)"}
    $name="$($plan[0].Path)\$($plan[0].Name)"
    if($targets[$name] -ne 1){throw "Duplicate registry target $name"}
    if($entry.Quality.SourceUrl -notlike 'https://learn.microsoft.com/*' -or $entry.Quality.CategoryCode -ne 'documented'){throw "Missing source $name"}
    $expected=if($entry.Id -eq 'TGF-RES-START-FREQUENT'){2}else{1}
    if($plan[0].Value -ne $expected){throw "Unexpected code $name"}
}
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$false;Build=26200;EditionID='Core'}
if(@($active|Where-Object {$_.IsApplicable()}).Count -ne 0){throw 'Home policy filter failed'}
$script:CachedOSInfo.EditionID='Professional'
if(@($active|Where-Object {$_.IsApplicable()}).Count -ne 12){throw 'Pro policy count incorrect'}
$script:CachedOSInfo.EditionID='Enterprise'
if(@($active|Where-Object {$_.IsApplicable()}).Count -ne 13){throw 'Enterprise policy count incorrect'}
$script:CachedOSInfo.Build=22000
if(($active|Where-Object Id -eq 'TGF-RES-START-WEB').IsApplicable()){throw 'Early Start build allowed'}
$blocked=@($catalog|Where-Object { $_.ApplyCommand -match 'UserPreferencesMask|SFIO Priority|GPU Priority|SystemResponsiveness\W+-Value\s+0\b|bcdedit.*(useplatformtick|useplatformclock|disabledynamictick|tscsyncpolicy)' })
if ($blocked.Count -lt 30) {throw 'Expected scheduler and BCD aliases'}
foreach($entry in $blocked) {
    if(-not $entry.Quality.Blocked -or -not $entry.Quality.SourceUrl -or (Invoke-TGFApply -Tweak $entry -Force -DryRun).Reason -ne 'Blocked'){throw "Ungated $($entry.Id)"}
}
"PASS $($active.Count) unique policies, edition and build limits, $($blocked.Count) historical IDs gated, source presence"
