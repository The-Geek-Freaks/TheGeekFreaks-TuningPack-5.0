#Requires -Version 5.1
# Parse every new action through the production engine. Never mutate the host.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
$all=@(Get-TGFTweakCatalog)
$policies=@($all|Where-Object Id -match '^TGF-50-(APP|PREF)-')
if($policies.Count -ne 47 -or @($policies|Where-Object PolicyTemplate -eq 'AppPrivacy.admx').Count -ne 25){throw 'Missing Windows policy choices'}
$targets=@{}
foreach($item in $all){
    foreach($part in @(Get-TGFRegistryPlan $item.ApplyCommand)){
        $name=$part.Path+'\'+$part.Name
        if(-not $targets.ContainsKey($name)){$targets[$name]=@()}
        $targets[$name]+=$item.Id
    }
}
foreach($item in $policies){
    if(-not $item.PolicyTemplate -or $item.SourceUrl -notlike 'https://learn.microsoft.com/*' -or
       $item.BeginnerSafe -or $item.Quality.Blocked -or !$item.Why -or !$item.WhyDE -or $item.UndoCommand -notlike "*$($item.Id)*"){
        throw "Missing policy metadata $($item.Id)"
    }
    $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
    if(-not $plan.Count){throw "Missing plan $($item.Id)"}
    foreach($part in $plan){
        $name=$part.Path+'\'+$part.Name
        if($targets[$name].Count -ne 1){throw "Aliased target $name $($targets[$name])"}
        if($part.Path -notlike 'HKLM:\Software\*\*' -or !$part.Exists -or $part.Kind -ne 'DWord' -or $part.Value -notin 0,1,2){throw "Unexpected target $name"}
        if($item.PolicyTemplate -eq 'AppPrivacy.admx' -and ($part.Name -notlike 'LetApps*' -or $part.Value -ne 2)){throw "Not a deny default $name"}
        if($item.PolicyTemplate -eq 'StorageSense.admx' -and $part.Value -ne 0){throw 'Storage policies may not schedule deletions'}
    }
}
foreach($build in 19045,26100){
    $script:CachedOSInfo=@{IsW10=($build -lt 22000);IsW11=($build -ge 22000);IsLTSC=$false;Build=$build;Revision=3803;EditionID='Core'}
    if(@($policies|Where-Object {$_.IsApplicable()}).Count){throw "Home accepted $build"}
    $script:CachedOSInfo.EditionID='Professional'
    $expected=if($build -lt 22000){41}else{46}
    $eligible=@($policies|Where-Object {$_.IsApplicable()})
    if($eligible.Count -ne $expected){throw "Incorrect applicability for $build ($($eligible.Count) / $expected)"}
    foreach($item in $eligible){if(-not (Invoke-TGFApply $item -DryRun).Success){throw "Plan failed $($item.Id)"}}
}
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$true;Build=26100;EditionID='EnterpriseSEval';OperatingSystemSKU=129}
if(@($policies|Where-Object {$_.IsApplicable()}).Count -ne 46){throw 'LTSC policy set missing'}
$script:CachedOSInfo.OperatingSystemSKU=48
if(@($policies|Where-Object {$_.IsApplicable()}).Count){throw 'Inconsistent evaluation identity accepted'}
'PASS 47 policies, unique native registry targets, documented actions, Home, Windows 10, 11 and LTSC edition checks'
