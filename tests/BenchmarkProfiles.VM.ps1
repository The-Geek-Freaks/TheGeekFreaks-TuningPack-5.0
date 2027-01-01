#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
$src=Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1')
. (Join-Path $src 'core\BenchmarkEngine.ps1')
. (Join-Path $src 'gui\BenchmarkView.ps1')
Assert-TGFWriteAccess
if(@(Get-TGFAppliedTweaks).Count -or @(Get-TGFRecoveryIds).Count){throw 'Guest still has pending tweaks'}
$preset=Get-TGFProfileDefinition EasyArchive
$items=@(Get-TGFTweakCatalog|Where-Object {$_.Id -in $preset.tweaks})
if($items.Count -ne 4){throw 'Unexpected preset'}
$backup=@(foreach($item in $items){
    $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
    if(-not $item.BeginnerSafe -or $plan.Count -ne 1 -or $plan[0].Path -notlike 'HKCU:\*'){throw 'Test requires reversible user values'}
    @{Plan=$plan[0];Before=(Read-TGFRegistryValue $plan[0])}
})
$baseline=Start-TGFBenchmark -Type Before -SkipGPU -Runs 3 -CpuWorkers 2 -CaptureProfile
if(!$baseline.MeasuredProfile.Known -or $baseline.MeasuredProfile.Ids.Count -or !(Test-TGFLocalComponentRun $baseline)){throw "No valid baseline $($baseline.MissingComponents)"}
try{
    $result=Invoke-TGFProfile -ProfileName EasyArchive
    if(!$result.Success){throw 'Could not apply profile'}
    $after=Start-TGFBenchmark -Type After -SkipGPU -Runs 3 -CpuWorkers 2 -CaptureProfile
    $comparison=Compare-TGFBenchmarks -LocalComponents
    if(!$comparison.Success -or !$comparison.Partial -or $null -ne $comparison.PercentChange.Total -or $null -ne $comparison.Improvements.GPU){
        throw "Local comparison failed $($comparison.Message) $($after.MissingComponents)"
    }
    $added=@($comparison.ProfileChanges.Added)
    if(!$after.MeasuredProfile.Known -or $after.MeasuredProfile.Profiles -notcontains 'EasyArchive' -or $added.Count -ne 4 -or @($added|Where-Object {$_ -notin $preset.tweaks}).Count){
        throw "Profile verification failed $($after.MeasuredProfile.Known) $added"
    }
    if((Compare-TGFBenchmarks).Success -or (Test-TGFCompleteBenchmark $after) -or (Get-TGFBenchmarkHubTarget $after) -eq 'system'){throw 'Unexpected total'}
    $public=ConvertTo-TGFPublicBenchmark $after|ConvertTo-Json -Depth 10
    if($public -match 'EasyArchive|TGF-DEB-011|MeasuredProfile|AppliedTweaks'){throw 'Profile leaked in export'}
    "POINTS CPU=$($baseline.Scores.CPU)/$($after.Scores.CPU) RAM=$($baseline.Scores.RAM)/$($after.Scores.RAM) Disk=$($baseline.Scores.Disk)/$($after.Scores.Disk) Latency=$($baseline.Scores.Latency)/$($after.Scores.Latency)"
}finally{
    $pending=@(Get-TGFAppliedTweaks)+@(Get-TGFRecoveryIds)
    foreach($item in $items){
        if($pending -contains $item.Id){
            $restored=Invoke-TGFUndo $item
            if(!$restored.Success -or $restored.CleanupPending){throw "Undo failed $($item.Id)"}
        }
    }
    foreach($pair in $backup){if(!(Test-TGFRegistryEqual (Read-TGFRegistryValue $pair.Plan) $pair.Before)){throw 'Original state changed'}}
}
'PASS 3+3 samples, four components, four profile values, restored, no GPU total and no public profile data'
