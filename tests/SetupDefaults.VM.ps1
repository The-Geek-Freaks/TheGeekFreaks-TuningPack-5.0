#Requires -Version 5.1
param([switch]$ConfirmDisposable,[string]$Report='seeded-setup.csv')
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
if(Test-Path -LiteralPath $Report){throw 'Use a new report.'}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
. (Join-Path $PSScriptRoot '..\src\core\SetupPlan.ps1')
Assert-TGFWriteAccess
if(@(Get-TGFRecoveryIds).Count){throw 'Previous operation not resolved.'}
$ids=@('TGF-52-COMPRESS','TGF-52-SCROLL','TGF-52-SNAP','TGF-52-TYPES','TGF-ACC-007','TGF-ACC-009','TGF-ACC-014','TGF-AUD-004-AUDIO-MULTIMEDIA','TGF-AUD-010-AUDIO-EXTENDED','TGF-BOOT-005','TGF-CDM-009','TGF-DEB-009','TGF-DESK-STATUS','TGF-EXE-014','TGF-EXE-016','TGF-FPS-095','TGF-FPS-104','TGF-GPU-010-GPU-EXTENDED','TGF-INP-002','TGF-INP-005','TGF-INP-013','TGF-INP-018','TGF-LATE-016','TGF-MOU-010','TGF-PM-038','TGF-PRI-002','TGF-PRI-004','TGF-RAM-015','TGF-RSP-007','TGF-SND-002','TGF-TBR-006','TGF-VIS-014')
# These particular defaults were already in place on at least one lab guest.
# Move only their values to an absent baseline, test a real apply and undo,
# then restore the VM's initial value from an independent fixture journal.
$run=Join-Path $env:LOCALAPPDATA ('TGF-DefaultTest-'+[guid]::NewGuid().ToString('N'))
$backup=$script:Config.BackupPath
$null=[IO.Directory]::CreateDirectory($run)
$results=[Collections.Generic.List[object]]::new()
foreach($item in Get-TGFTweakCatalog|Where-Object {$_.Id -cin $ids}){
 $id=$item.Id
 if(!$item.IsApplicable() -or !(Test-TGFSetupTweak $item) -or $item.PolicyTemplate){continue}
 $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
 if(!$plan.Count -or !(Test-TGFRegistryPlan $plan)){continue}
 $base=@(foreach($row in $plan){
  if(!$row.Exists -or $row.Kind -notin 'DWord','String' -or $row.Path -match '\\(Policies|Winlogon|Services|TaskCache|Run|Classes|SecurityProviders|LSA|Defender)(\\|$)'){throw ('Review test scope '+$id)}
  @{Path=$row.Path;Name=$row.Name;Kind='';Value=$null;Exists=$false}
 })
 $previous=@(foreach($row in $plan){Read-TGFRegistryValue $row})
 $state='error'
 try{
  try{$script:Config.BackupPath=$run;Invoke-TGFRegistryChange -Id $id -Plan $base}finally{$script:Config.BackupPath=$backup}
  if(!(Test-TGFRegistryPlan $base)){throw "Fixture $id not applied."}
  Invoke-TGFRegistryChange -Id $id -Plan $plan
  if(!(Test-TGFRegistryPlan $plan)){throw "Target $id not applied."}
  Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo
  if(!(Test-TGFRegistryPlan $base)){throw "Undo $id failed."}
  $state='seeded'
 }finally{
  if(Test-Path -LiteralPath (Join-Path $backup "$id.clixml")){Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo}
  try{$script:Config.BackupPath=$run;if(Test-Path -LiteralPath (Join-Path $run "$id.clixml")){Invoke-TGFRegistryChange -Id $id -Plan $base -Undo}}finally{$script:Config.BackupPath=$backup}
  if(!(Test-TGFRegistryPlan $previous)){throw "Guest original missing for $id."}
 }
 $results.Add([pscustomobject]@{Id=$id;Status=$state})
}
if(@(Get-TGFRecoveryIds).Count -or @(Get-ChildItem -LiteralPath $run -Force).Count){throw 'Unresolved test journal.'}
[IO.Directory]::Delete($run,$false)
$results|Export-Csv -LiteralPath $Report -NoTypeInformation -Encoding UTF8
"PASS original targets with seeded absence, apply, undo and exact guest recovery: $($results.Count)"
