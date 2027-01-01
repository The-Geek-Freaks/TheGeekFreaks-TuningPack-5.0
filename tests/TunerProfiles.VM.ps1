#Requires -Version 5.1
# Exercise the stock profile entry point and the guided path on a disposable Windows install.
param([switch]$ConfirmDisposable,[switch]$Guide,[string[]]$Only=@())
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
$src=Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1')
. (Join-Path $src 'core\SetupPlan.ps1')
. (Join-Path $src 'core\GuidedSetup.ps1')
Assert-TGFWriteAccess
function Assert-NoLeftovers {
    $left=@(Get-TGFRecoveryIds)+@(Get-TGFAppliedTweaks)
    if($left.Count){throw "Unfinished changes: $($left -join ',')"}
}
Assert-NoLeftovers
$catalog=@(Get-TGFTweakCatalog)
$lookup=@{};foreach($entry in $catalog){$lookup[$entry.Id]=$entry}
$compatibility=Get-TGFSystemCompatibility
if(-not $compatibility.Success){throw 'Compatibility unavailable'}
$originalPlan=Get-TGFActivePowerGuid
$names=if($Guide){@(Get-TGFGuideChoices|ForEach-Object {$_.id})}else{@(Get-ChildItem (Join-Path $src 'profiles') -Filter '*.json' -File|Sort-Object Name|ForEach-Object BaseName)}
if($Only.Count){$names=@($names|Where-Object {$_ -in $Only});if($names.Count -ne $Only.Count){throw 'Unknown profile(s)'}}
elseif(($Guide -and $names.Count -ne 16) -or (-not $Guide -and $names.Count -ne 42)){throw 'Profile coverage changed'}
$count=0;$targets=0;$changed=0;$already=0;$failed=@()
function Confirm-ProfileRows($Rows){
    foreach($row in $Rows){
        $test=Invoke-TGFProbe $row
        if(-not $test.Success -or -not $test.State.Value){throw "Unconfirmed target $($row.Id)"}
    }
}
foreach($name in $names){
    Assert-NoLeftovers
    $definition=Get-TGFProfileDefinition $name
    $items=@($definition.tweaks|ForEach-Object {$lookup[$_]})
    $initial=@()
    foreach($item in $items){
        if(-not $item -or $item.Quality.Blocked){throw "Profile contains missing or blocked action $name"}
        $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
        if(-not $plan.Count -and $item.ApplyCommand -ne 'Set-TGFUltimatePlan'){throw "Unexpected action $($item.Id)"}
        foreach($part in $plan){
            $value=Read-TGFRegistryValue $part
            $initial+=@{Part=$part;Value=$value}
        }
    }
    $done=0
    try{
        if($Guide){
            $preview=Get-TGFGuidePreview $name
            $selection=@($preview.Rows|Where-Object Ready)
            $deferred=@($preview.Rows|Where-Object {-not $_.Ready})
            foreach($row in $deferred){
                if(-not (Invoke-TGFProbe $row.Tweak).State.Value){throw "Ineligible $($row.Id): $($row.Why)"}
            }
            $already+=$deferred.Count
            if($selection.Count){
                $digest=Get-TGFGuideDigest $name $preview.Sid '' $selection
                $result=Invoke-TGFGuideChange -Profile $name -Ids $selection.Id -Sid $preview.Sid -Hash $digest -Confirmed
                if(-not $result.Success -or $result.Count -ne $selection.Count){throw "Guided change failed $($result.Error)"}
                $done=$result.Count
                Confirm-ProfileRows $items
                $previous=Get-TGFGuidePreview $name $result.Session
                $undoRows=@(Get-TGFGuideSelection $previous $selection.Id)
                $undoHash=Get-TGFGuideDigest $name $previous.Sid $result.Session $undoRows
                $undo=Invoke-TGFGuideChange -Profile $name -Ids $undoRows.Id -Sid $previous.Sid -Hash $undoHash -UndoSession $result.Session -Confirmed
                if(-not $undo.Success -or $undo.Count -ne $done -or $undo.CleanupPending.Count){throw "Guided restore failed $($undo.Error)"}
            }
        }else{
            $result=Invoke-TGFProfile -ProfileName $name -CompatibilityResult $compatibility
            if(-not $result.Success -or $result.SuccessCount -ne $items.Count){
                $bad=@($result.Results|Where-Object {!$_.Success}|ForEach-Object {"$($_.TweakId) $($_.Error)"})
                throw "Skipped $($result.SkippedTweaks.TweakId -join ',') Failed $($bad -join ',')"
            }
            $done=$result.SuccessCount
            Confirm-ProfileRows $items
        }
        foreach($target in $initial){
            if(-not (Test-TGFRegistryEqual $target.Value $target.Part)){$changed++}
        }
    }catch{
        $failed+="$name - $($_.Exception.Message)"
        Write-Output "PROFILE-FAIL $name $($_.Exception.Message)"
    }finally{
        $pending=@(Get-TGFRecoveryIds)+@(Get-TGFAppliedTweaks)
        for($i=$items.Count-1;$i -ge 0;$i--){
            if($items[$i].Id -in $pending){
                $undo=Invoke-TGFUndo $items[$i]
                if(-not $undo.Success -or $undo.CleanupPending){throw "Undo failed $name $($items[$i].Id) $($undo.Error)"}
            }
        }
        Assert-NoLeftovers
        foreach($target in $initial){
            if(-not (Test-TGFRegistryEqual (Read-TGFRegistryValue $target.Part) $target.Value)){throw "Post-restore drift $name $($target.Part.Name)"}
        }
        if((Get-TGFActivePowerGuid) -ne $originalPlan){throw "Plan drift $name"}
    }
    if($failed.Count -gt 0 -and $failed[-1].StartsWith("$name - ")){continue}
    $targets+=$done;$count++
    "PROFILE-OK $name count=$done restored"
}
if($failed.Count){throw ($failed -join ' | ')}
if(-not $count -or -not $targets){throw 'No profiles executed'}
"PASS guided=$Guide profiles=$count applied=$targets changed-values=$changed previously-set=$already original plan and values restored"
