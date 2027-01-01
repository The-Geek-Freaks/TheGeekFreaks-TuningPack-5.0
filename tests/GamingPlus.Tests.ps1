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
    if(-not $t.DescriptionDE -or $t.Scope -notcontains 'W11'){throw "Missing Windows 11 metadata $($t.Id)"}
    if($t.Id -eq 'TGF-PLAY-CURSOR'){
        if($t.MinBuild -ne 17763 -or $t.Scope -notcontains 'W10'){throw 'Windows 10 capture preference missing'}
    }elseif($t.MinBuild -lt 22000){throw "Unexpected scope for Windows 11 guide $($t.Id)"}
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
$available=@($new|Where-Object {$_.IsApplicable()})
if($available.Count -ne 1 -or $available[0].Id -ne 'TGF-PLAY-CURSOR'){throw 'Only the verified cursor setting is available on Windows 10'}
'PASS reversible Windows 10/11 capture preference, seven Windows 11 guides and unique targets'
