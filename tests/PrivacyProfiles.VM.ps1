#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$src=Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1')
. (Join-Path $src 'core\SetupPlan.ps1')
. (Join-Path $src 'core\PrivacyProfiles.ps1')
Assert-TGFWriteAccess
$map=Get-TGFPrivacyMap
$all=@(Get-TGFTweakCatalog)
$cfg=($map.Keys|Sort-Object|ForEach-Object {$_+"`t+"}) -join "`r`n"
$rows=@(Get-TGFPrivacyRows (ConvertFrom-TGFPrivacyProfile $cfg) $all)
$plan=ConvertTo-TGFPrivacyPlan $rows @($map.Keys)
$doc=ConvertFrom-TGFSetupDocument ($plan|ConvertTo-Json -Depth 7)
if($doc.tweaks.Count -ne $map.Count){throw 'Lost privacy setting'}
$checked=0;$skips=0
foreach($r in $rows){
 $item=@($all|Where-Object Id -CEQ $r.Tweak)[0]
 $targets=@(Get-TGFRegistryPlan $item.ApplyCommand)
 if($targets.Count -ne 1 -or $targets[0].Path -ine 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' -or $targets[0].Kind -ine 'DWord' -or $targets[0].Value -ne 2){throw 'Wrong AppPrivacy scope or direction.'}
 $prior=Get-TGFPrivacyComparison $r.Id $all
 if(!$item.IsApplicable() -or $prior.Machine.State -ne 'Missing'){$skips++;continue}
 $backup=Join-Path $script:Config.BackupPath ($item.Id+'.clixml')
 if(Test-Path $backup){throw 'Previous operation still open.'}
 try{
  Invoke-TGFRegistryChange -Id $item.Id -Plan $targets
  $observed=Get-TGFPrivacyComparison $r.Id $all
  if($observed.Machine.State -ne 'Present' -or $observed.Machine.Value -ne 2 -or $observed.User.State -ne $prior.User.State -or $observed.User.Value -ne $prior.User.Value){throw 'Unexpected device versus account state.'}
 }finally{if(Test-Path $backup){Invoke-TGFRegistryChange -Id $item.Id -Plan $targets -Undo}}
 $end=Get-TGFPrivacyComparison $r.Id $all
 if($end.Machine.State -ne 'Missing' -or (Test-Path $backup)){throw 'Policy not restored.'}
 $checked++
}
if(!$checked){throw 'No available policy.'}
"PASS CFG to setup, device readback and matching account state, verified undo · $checked · unavailable $skips"
