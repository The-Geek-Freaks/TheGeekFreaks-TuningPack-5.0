#Requires -Version 5.1
# Read-only catalog checks, no actual registry writes.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
$catalog=@(Get-TGFTweakCatalog)
$new=@($catalog | Where-Object Id -in @('TGF-NEW-ICONH','TGF-NEW-ICONV'))
if($new.Count -ne 2){throw 'Desktop spacing entries missing'}
foreach($item in $new){
    $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
    if($plan.Count -ne 1 -or $plan[0].Kind -ne 'String' -or $plan[0].Value -ne '-1500' -or $item.Scope -notcontains 'W11'){throw "Invalid entry $($item.Id)"}
    $name=$plan[0].Name
    $owners=@($catalog | Where-Object { @(Get-TGFRegistryPlan $_.ApplyCommand | Where-Object { $_.Name -ieq $name -and $_.Path -ieq $plan[0].Path }).Count })
    if($owners.Count -ne 1 -or $item.UndoCommand -notmatch [regex]::Escape($item.Id)){throw "Duplicate or unprotected target $name"}
}
'PASS two isolated desktop spacing plans, unique targets, restore and Windows 11 gates'

$more=@($catalog|Where-Object Id -like 'TGF-NEW-*')
if($more.Count -ne 9){throw 'New registry choices missing'}
$names=@{}
foreach($item in $catalog){foreach($p in @(Get-TGFRegistryPlan $item.ApplyCommand)){
  $key="$($p.Path)\$($p.Name)";$names[$key]=1+[int]$names[$key]
}}
foreach($item in $more){
    $p=@(Get-TGFRegistryPlan $item.ApplyCommand)
    if($p.Count -ne 1 -or $names["$($p[0].Path)\$($p[0].Name)"] -ne 1 -or $item.SourceUrl -notlike 'https://*'){throw "Duplicates or missing source $($item.Id)"}
}
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$false;Build=26200;Revision=7000;EditionID='Core'}
$batt=$catalog|Where-Object Id -eq 'TGF-NEW-BATTERY'
if($batt.IsApplicable()){throw 'Battery percentage patch gate missing'}
$script:CachedOSInfo.Revision=7019
if(-not $batt.IsApplicable()){throw 'Supported battery build excluded'}
$do=@($more|Where-Object Id -like 'TGF-NEW-DO-*')
if($do.Count -ne 5 -or @($do|Where-Object {$_.IsApplicable()}).Count -ne 0){throw 'Home edition should not be offered DO policies'}
$script:CachedOSInfo.EditionID='Professional'
if(@($do|Where-Object {$_.IsApplicable()}).Count -ne 5){throw 'Valid DO policies excluded'}
$end=@($catalog|Where-Object ApplyCommand -match 'TaskbarEndTask')
if($end.Count -ne 3 -or @($end|Where-Object {@(Get-TGFRegistryPlan $_.ApplyCommand).Count -ne 1}).Count){throw 'Taskbar identities changed'}
if(@($end.Quality.CanonicalId|Sort-Object -Unique).Count -ne 1){throw 'Taskbar aliases do not match'}
'PASS unique new targets, OS/edition gates and three legacy IDs for one taskbar choice'
