#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
$catalog=@(Get-TGFTweakCatalog)
$new=@($catalog | Where-Object Id -like 'TGF-PLUS-*')
$new=@($new | Where-Object Id -in @('TGF-PLUS-CLASSIC','TGF-PLUS-RUNAS','TGF-PLUS-PROMOTION','TGF-PLUS-BALLOONS','TGF-PLUS-DATEFORMAT','TGF-PLUS-CALENDAR','TGF-PLUS-RUNICON','TGF-PLUS-LOCKBAR','TGF-PLUS-NOREDOCK','TGF-PLUS-NORESIZE','TGF-PLUS-TOOLBARS','TGF-PLUS-NOMULTI'))
if($new.Count -ne 12){throw 'Expected twelve additional policies'}
$targets=@{}
foreach($t in $catalog){
    foreach($target in @(Get-TGFRegistryPlan $t.ApplyCommand)){
        $key=($target.Path+'\'+$target.Name).ToLowerInvariant()
        if(-not $targets.ContainsKey($key)){$targets[$key]=[Collections.Generic.List[string]]::new()}
        $targets[$key].Add($t.Id)
    }
}
foreach($t in $new){
    $target=@(Get-TGFRegistryPlan $t.ApplyCommand)
    if($target.Count -ne 1 -or $target[0].Kind -ne 'DWord' -or $target[0].Value -ne 1){throw "Invalid plan $($t.Id)"}
    $key=($target[0].Path+'\'+$target[0].Name).ToLowerInvariant()
    if($targets[$key].Count -ne 1){throw "Duplicate target $($t.Id): $($targets[$key] -join ', ')"}
    if($t.Editions -notcontains 'Professional' -or $t.Editions -contains 'Core' -or $t.BeginnerSafe){throw "Policy gate missing $($t.Id)"}
    if($t.UndoCommand -notmatch [regex]::Escape($t.Id) -or -not $t.DescriptionDE -or $t.MinBuild -lt 19041){throw "Metadata missing $($t.Id)"}
}
$script:CachedOSInfo=@{IsW10=$true;IsW11=$false;IsLTSC=$false;Build=19045;EditionID='Professional'}
if(@($new|Where-Object {-not $_.IsApplicable() -and $_.MinBuild -le 19045}).Count){throw 'Windows 10 Pro gate wrong'}
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$false;Build=22631;EditionID='Professional'}
if(@($new|Where-Object {$_.MaxBuild -gt 0 -and $_.IsApplicable()}).Count){throw 'Legacy taskbar on Windows 11'}
$script:CachedOSInfo.EditionID='Core'
if(@($new|Where-Object {$_.IsApplicable()}).Count){throw 'Home edition accepted'}
$modern=@($catalog | Where-Object Id -in @('TGF-PLUS-DRIVEFIRST','TGF-PLUS-BUILDSTAMP'))
if($modern.Count -ne 2){throw 'Modern settings missing'}
foreach($t in $modern){
    $target=@(Get-TGFRegistryPlan $t.ApplyCommand)
    if($target.Count -ne 1 -or $target[0].Kind -ne 'DWord'){throw "Invalid modern plan $($t.Id)"}
    $key=($target[0].Path+'\'+$target[0].Name).ToLowerInvariant()
    if($targets[$key].Count -ne 1){throw "Duplicate modern target $($t.Id)"}
    if(-not $t.IsApplicable() -or $t.MinBuild -lt 22000 -or $t.UndoCommand -notmatch [regex]::Escape($t.Id)){throw "Modern settings gate wrong $($t.Id)"}
}
$script:CachedOSInfo.EditionID='Professional'
if(@($modern | Where-Object {-not $_.IsApplicable()}).Count){throw 'Windows 11 Pro excluded'}
$script:CachedOSInfo=@{IsW10=$true;IsW11=$false;IsLTSC=$false;Build=19045;EditionID='Professional'}
if(@($modern | Where-Object {$_.IsApplicable()}).Count){throw 'Modern option enabled on Windows 10'}
'PASS twelve policy definitions and two Windows 11 settings, unique targets, reversible plans and version gates'
