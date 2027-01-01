#Requires -Version 5.1
# Run only in isolated, disposable test installations. This tests the
# registry transaction, never a free-form command or a catalog-provided probe.
param([switch]$ConfirmDisposable,[string]$Report='setup-targets.csv')
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
if(Test-Path -LiteralPath $Report){throw 'Choose a new report.'}
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1')
. (Join-Path $PSScriptRoot '..\src\core\SetupPlan.ps1')
Assert-TGFWriteAccess
if(@(Get-TGFRecoveryIds).Count){throw 'Check unresolved prior work.'}
$all=@(Get-TGFTweakCatalog|Where-Object {Test-TGFSetupTweak $_})
$results=[Collections.Generic.List[object]]::new()
foreach($item in $all){
 $id=$item.Id
 $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
 if(!$plan.Count -or $item.Quality.Blocked){throw 'Unexpected plan.'}
 $state='error';$reason='';$touched=$false;$backup=Join-Path $script:Config.BackupPath ($id+'.clixml')
 try{
  if(!$item.IsApplicable()){$state='edition';continue}
  if(@($plan|Where-Object {
     !$_.Exists -or $_.Path -inotmatch '^HK(CU|LM):\\' -or
     $_.Path -match '\\(Enum|SecurityProviders|Services|LSA|Winlogon|Image File Execution Options|Terminal Server|RunOnce|Defender|Run|ZoneMap|FirewallPolicy|Security|CodeIntegrity|Windows Defender|BCD00000000|TaskCache|SecureBoot|DeviceGuard|Drivers32|WinRM|CLSID|Control\\Class)(\\|$)' -or
     $_.Name -match 'UAC|TamperProtection|DisableSecurity|Firewall|WDigest|SecureBoot|Allow.*Unsecure|Signature|Disable.*Protect|Disable.*Antivirus|SmartScreen|AlwaysInstallElevated|ExecutionPolicy|AllowInsecure|Spectre|Mitigation|Disable.*Logging|AutoAdminLogon'
   }).Count){$state='out-of-scope';continue}
  $before=@(foreach($row in $plan){Read-TGFRegistryValue $row})
  if($before.Count -ne $plan.Count){throw 'Readback missing.'}
  if(Test-TGFRegistryPlan $plan){$state='already';continue}
  if($item.PolicyTemplate -and @($before|Where-Object Exists).Count){$state='policy';continue}
  $touched=$true
  Invoke-TGFRegistryChange -Id $id -Plan $plan
  if(!(Test-TGFRegistryPlan $plan)){throw 'Applied target not verified.'}
  if(!(Test-Path -LiteralPath $backup)){throw 'Missing original.'}
  Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo
  if(!(Test-TGFRegistryPlan $before) -or (Test-Path -LiteralPath $backup)){throw 'Restore not verified.'}
  $state='restored'
 }catch{
  $reason=$_.Exception.Message
  if($touched -and (Test-Path -LiteralPath $backup)){
   try{Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo}catch{$reason+=' / '+$_.Exception.Message}
  }
 }finally{
  $results.Add([pscustomobject]@{ID=$id;Status=$state;Targets=$plan.Count;Reason=$reason})
 }
 if($touched -and ((Test-Path -LiteralPath $backup) -or !(Test-TGFRegistryPlan $before))){break}
}
$results|Export-Csv -LiteralPath $Report -NoTypeInformation -Encoding UTF8
"Setup targets: $($results.Count) · "+(($results|Group-Object Status|ForEach-Object {$_.Name+' '+$_.Count}) -join ', ')
if($all.Count -ne 653 -or $results.Count -ne $all.Count -or @($results|Where-Object Status -eq 'error').Count -or @(Get-TGFRecoveryIds).Count){throw 'Review the affected target and journal.'}
'PASS typed setup actions with no outstanding backup'
