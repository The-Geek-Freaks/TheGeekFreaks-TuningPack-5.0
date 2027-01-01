#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
Assert-TGFWriteAccess
$items=@(Get-TGFTweakCatalog|Where-Object Id -like 'TGF-502-*')
if($items.Count -ne 34){throw 'Wrong policy count.'}
$applied=0;$skip=0
foreach($item in $items){
 $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
 if($plan.Count -ne 1 -or $plan[0].Path -notin 'HKLM:\SOFTWARE\Policies\Microsoft\Edge','HKLM:\SOFTWARE\Policies\Google\Chrome'){throw 'Unexpected policy scope.'}
 $target=$plan[0]
 $old=Read-TGFRegistryValue $target
 if($old.Exists -or !($item.IsApplicable())){$skip++;continue}
 $backup=Join-Path $script:Config.BackupPath ($item.Id+'.clixml')
 if(Test-Path -LiteralPath $backup){throw ('Existing backup '+$item.Id)}
 Invoke-TGFRegistryChange -Id $item.Id -Plan $plan
 try{
  if(!(Test-TGFRegistryPlan $plan)){throw ('Policy write failed '+$item.Id)}
  $refused=$false
  try{Invoke-TGFRegistryChange -Id $item.Id -Plan $plan}catch{if($_.Exception.Message -like '*Existing browser policy*'){$refused=$true}else{throw}}
  if(!$refused){throw 'Existing policy accepted.'}
 }finally{Invoke-TGFRegistryChange -Id $item.Id -Plan $plan -Undo}
 if(!(Test-TGFRegistryEqual (Read-TGFRegistryValue $target) $old) -or (Test-Path $backup)){throw ('Undo failed '+$item.Id)}
 $applied++
}
if(!$applied){throw 'No writable target tested.'}
"PASS browser registry apply + existing-policy refusal + exact undo · $applied · already configured or unavailable $skip"
