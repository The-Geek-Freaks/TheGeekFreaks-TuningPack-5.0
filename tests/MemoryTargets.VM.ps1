#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
Assert-TGFWriteAccess
$items=@(Get-TGFTweakCatalog|Where-Object {$_.ApplyCommand -like '*MMAgent*'})
if($items.Count -ne 9){throw 'Unexpected memory target set'}
$initial=Get-TGFMemoryState
foreach($item in $items){
    $plan=Get-TGFMemoryTargetPlan $item.Id $item.ApplyCommand
    if(!$plan -or (Read-TGFMemoryTargetSnapshot $plan.Name)){throw 'Unknown target or pending receipt'}
    $name=$plan.Name
    $seeded=($initial.$name -eq $plan.Enabled)
    try{
        if($seeded){$null=Set-TGFMemoryTarget $name (!$plan.Enabled);Wait-TGFMemoryTarget $name (!$plan.Enabled)}
        $before=Get-TGFMemoryState
        if($before.$name -eq $plan.Enabled){throw "Cannot prepare $name"}
        $result=Invoke-TGFApply -Tweak $item
        if(!$result.Success){throw "Apply $($item.Id) $($result.Error)"}
        $current=Get-TGFMemoryState
        if($current.$name -ne $plan.Enabled -or (Read-TGFMemoryTargetSnapshot $name).Id -ne $item.Id){throw 'Readback or backup mismatch'}
        foreach($other in $script:TGFMemoryAliases.Keys){
            if($other -ne $name -and $before.$other -ne $current.$other){throw 'Another switch also changed'}
        }
        $undo=Invoke-TGFUndo -Tweak $item
        if(!$undo.Success -or (Get-TGFMemoryState).$name -ne $before.$name -or (Read-TGFMemoryTargetSnapshot $name)){throw "Undo $($item.Id) $($undo.Error)"}
    }finally{
        if((Read-TGFMemoryTargetSnapshot $name).Id -ceq $item.Id){$null=Invoke-TGFUndo -Tweak $item}
        if($seeded -and (Get-TGFMemoryState).$name -ne $initial.$name){$null=Set-TGFMemoryTarget $name $initial.$name;Wait-TGFMemoryTarget $name $initial.$name}
    }
    if((Get-TGFMemoryState).$name -ne $initial.$name){throw "Original state not restored for $name"}
    "MEMORY $($item.Id) $name seeded=$seeded restored"
}
'PASS 9 catalog changes, exact machine state and rollback'
