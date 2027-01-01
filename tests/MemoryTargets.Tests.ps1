#Requires -Version 5.1
# Mock the only two MMAgent endpoints. The production cmdlets are never called in this suite.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $PSScriptRoot '..\src\core\Planner.ps1')
$items=@(Get-TGFTweakCatalog|Where-Object {$_.ApplyCommand -like '*MMAgent*'})
if($items.Count -ne 9){throw 'Memory alias list changed'}
$script:TGFMemoryTargetFolder=Join-Path $env:TEMP ('TGF-MM-'+[guid]::NewGuid().ToString('N'))
function Assert-TGFWriteAccess {}
function Test-TGFTweakCompatibility {@{Safe=$true}}
function Start-Sleep {param([int]$Milliseconds)}
function Get-TGFMemoryState {
    if($script:delayed -gt 0){
        $script:delayed--
        if(!$script:delayed){$script:memoryStub.MemoryCompression=$false}
    }
    $script:memoryStub
}
function Set-TGFMemoryTarget($Name,$Enabled) {
    $script:writeCount++
    if(!$script:failReadback){$script:memoryStub.$Name=$Enabled}
}
function Expect-Failure([scriptblock]$Operation){
    try{& $Operation|Out-Null}catch{return}
    throw 'Unsafe or incorrect request succeeded'
}
$script:writeCount=0
$script:memoryStub=@{MemoryCompression=$true;PageCombining=$true;ApplicationPreLaunch=$false}
$script:failReadback=$false
try{
    $rows=@(Get-TGFPlanRows -Catalog $items -Compatibility @{Success=$true} -ActiveIds @() -TargetOwners @{} -Language en)
    if(@($rows|Where-Object Kind -eq 'MemoryTarget').Count -ne 9){throw 'Unexpected plan'}
    $first=@($rows|Where-Object Id -eq 'TGF-LATE-010')[0]
    if(!$first.CanApply -or $first.Detail -notlike '*On → Off*'){throw 'Memory plan cannot be reviewed'}
    foreach($item in $items){
        $plan=Get-TGFMemoryTargetPlan $item.Id $item.ApplyCommand
        if(!$plan -or $item.BeginnerSafe -or $item.Quality.Blocked){throw 'Unavailable memory target'}
        if(Get-TGFMemoryTargetPlan $item.Id ($item.ApplyCommand+'; whoami')){throw 'Chained command'}
        if(Get-TGFMemoryTargetPlan 'TGF-OTHER' $item.ApplyCommand){throw 'Foreign owner'}
        $original=$memoryStub.($plan.Name)
        $result=Invoke-TGFMemoryTargetChange $plan
        if(!$result.Changed -or $memoryStub.($plan.Name) -eq $original -or !(Invoke-TGFProbe $item).State.Value){throw 'Apply failed'}
        Expect-Failure {Invoke-TGFMemoryTargetChange $plan}
        $alias=@($script:TGFMemoryAliases[$plan.Name]|Where-Object {$_ -ne $item.Id})
        if($alias.Count){
            $other=Get-TGFMemoryTargetPlan $alias[0] $item.ApplyCommand
            Expect-Failure {Invoke-TGFMemoryTargetChange $other -Undo}
        }
        $r=Invoke-TGFMemoryTargetChange $plan -Undo
        if(!$r.Changed -or $memoryStub.($plan.Name) -ne $original -or (Read-TGFMemoryTargetSnapshot $plan.Name)){throw 'Undo failed'}
        Expect-Failure {Invoke-TGFMemoryTargetChange $plan -Undo}
    }
    if($writeCount -ne 18){throw 'Unexpected number of writes'}
    $script:delayed=5
    Wait-TGFMemoryTarget MemoryCompression $false
    if($script:delayed -ne 0 -or $memoryStub.MemoryCompression){throw 'Provider delay ignored'}
    $script:memoryStub.MemoryCompression=$true
    $script:failReadback=$true
    Expect-Failure {Invoke-TGFMemoryTargetChange $plan}
    if(!(Read-TGFMemoryTargetSnapshot $plan.Name)){throw 'Lost recovery data after failure'}
    if((Invoke-TGFMemoryTargetChange $plan -Undo).Changed){throw 'Wrote an already restored setting'}
}finally{
    if(Test-Path -LiteralPath $script:TGFMemoryTargetFolder){
        foreach($k in $script:TGFMemoryAliases.Keys){
            $file=Get-TGFMemoryTargetPath $k
            if(Test-Path -LiteralPath $file){Remove-Item -LiteralPath $file}
        }
        [IO.Directory]::Delete($script:TGFMemoryTargetFolder)
    }
}
'PASS 9 MMAgent catalog entries, alias conflict, snapshots and readback failure'
