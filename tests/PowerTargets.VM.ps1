#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
$items=@(Get-TGFTweakCatalog|Where-Object {$_.ApplyCommand -match '^powercfg -change '})
if($items.Count -ne 7){throw 'Check the timeout set.'}
$original=Get-TGFPowerExtraPlan
$copy=[guid]::NewGuid().ToString()
$exe=Join-Path $env:SystemRoot 'System32\powercfg.exe'
& $exe /duplicatescheme $original $copy |Out-Null
if($LASTEXITCODE){throw 'Could not duplicate active plan.'}
try{
 & $exe /setactive $copy
 if($LASTEXITCODE -or (Get-TGFPowerExtraPlan) -ine $copy){throw 'Duplicate not active.'}
 foreach($item in $items){
  $plan=Get-TGFPowerTargetPlan $item.ApplyCommand
  if(!$plan -or $item.Quality.Blocked){throw ('Missing route for '+$item.Id)}
  $state=Get-TGFPowerTargetState $plan
  if($state.Scheme -ine $copy){throw 'Active plan changed.'}
  foreach($row in $state.Targets){if($row.Wanted -ne 0){throw 'Expected zero inactivity target.'};$row.Wanted=900}
  Set-TGFPowerTargetValues -Scheme $copy -Targets $state.Targets -Field Wanted
  $before=Get-TGFPowerTargetState $plan
  if(@($before.Targets|Where-Object Value -ne 900).Count){throw 'Test value not accepted by Windows.'}
  $null=Invoke-TGFPowerTargetChange -Id $item.Id -Plan $plan
  $changed=Get-TGFPowerTargetState $plan
  if(@($changed.Targets|Where-Object Value -ne 0).Count){throw 'Target readback failed.'}
  $null=Invoke-TGFPowerTargetChange -Id $item.Id -Plan $plan -Undo
  $after=Get-TGFPowerTargetState $plan
  if(@($after.Targets|Where-Object Value -ne 900).Count -or (Test-Path -LiteralPath (Join-Path $script:TGFPowerTargetFolder ($item.Id+'.json')))){throw 'Restore failed.'}
  Write-Output ("PASS "+$item.Id+' '+($after.Targets.Mode -join '+'))
 }
}finally{
 if((Get-TGFPowerExtraPlan) -ieq $copy){& $exe /setactive $original}
 if((Get-TGFPowerExtraPlan) -ine $original){throw 'Original plan was not restored.'}
 & $exe /delete $copy
 if($LASTEXITCODE){throw 'Failed to remove disposable plan.'}
}
'PASS 7 legacy power timeouts, 10 AC/DC changes and exact undo on a disposable plan'
