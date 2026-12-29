#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
$catalog=@(Get-TGFTweakCatalog)
$new=@($catalog | Where-Object Id -like 'TGF-PLAY-*')
if($new.Count -ne 8){throw 'Expected one capture option and seven guides'}
$targets=@{}
foreach($t in $catalog){
    foreach($target in @(Get-TGFRegistryPlan $t.ApplyCommand)){
        $key=($target.Path+'\'+$target.Name).ToLowerInvariant()
        if(-not $targets.ContainsKey($key)){$targets[$key]=[Collections.Generic.List[string]]::new()}
        $targets[$key].Add($t.Id)
    }
}
foreach($t in $new){
    if(-not $t.DescriptionDE -or $t.MinBuild -lt 22000 -or $t.Scope -notcontains 'W11'){throw "Missing Windows 11 metadata $($t.Id)"}
    if($t.ApplyCommand -match '^Write-Host'){
        if($t.UndoCommand -notmatch '^Write-Host'){throw "Guidance cannot be automatically undone $($t.Id)"}
        if((Invoke-TGFApply $t -DryRun).Success){throw "Guidance reported as automatically executable $($t.Id)"}
    }else{
        $target=@(Get-TGFRegistryPlan $t.ApplyCommand)
        if($target.Count -ne 1 -or $target[0].Kind -ne 'DWord' -or $target[0].Value -ne 0){throw "Invalid capture plan $($t.Id)"}
        $key=($target[0].Path+'\'+$target[0].Name).ToLowerInvariant()
        if($targets[$key].Count -ne 1 -or $t.UndoCommand -notmatch [regex]::Escape($t.Id)){throw "Duplicate or non-reversible capture target $($t.Id)"}
    }
}
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$false;Build=22631;EditionID='Core'}
if(@($new|Where-Object {-not $_.IsApplicable()}).Count){throw 'Windows 11 Home excluded'}
$script:CachedOSInfo.EditionID='Professional'
if(@($new|Where-Object {-not $_.IsApplicable()}).Count){throw 'Windows 11 Pro excluded'}
$script:CachedOSInfo=@{IsW10=$true;IsW11=$false;IsLTSC=$false;Build=19045;EditionID='Professional'}
if(@($new|Where-Object {$_.IsApplicable()}).Count){throw 'Windows 10 accepted'}
'PASS one reversible Game Bar preference and seven manual guides, unique targets, Windows 11 gates'
