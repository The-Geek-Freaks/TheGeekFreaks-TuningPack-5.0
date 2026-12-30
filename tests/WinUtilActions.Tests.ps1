#Requires -Version 5.1
# No writes outside isolated guests. Use the real catalog and stub the operation boundary.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'core\WinUtilActions.ps1')
. (Join-Path $root 'core\MigrationPlan.ps1')
$entries=@(Get-TGFParityCatalog)
$dest=Get-TGFMigrationDestinations
$mapping=Get-Content (Join-Path $root 'config\winutil-import.json') -Raw -Encoding UTF8|ConvertFrom-Json
$expected=@($mapping.entries|Where-Object status -ne 'Vollständig')
if($entries.Count -ne 120 -or $dest.Count -ne 120 -or @($entries.Key|Sort-Object -Unique).Count -ne 120 -or (Compare-Object $entries.Key $expected.key -CaseSensitive)){throw 'Missing or duplicate keys'}
foreach($entry in $entries){
 if($dest[$entry.Key].Id -cne $entry.Key -or !$entry.Title -or !$entry.Description){throw "Missing mapping $($entry.Key)"}
 if($entry.Options.Count -and @($entry.Options|Where-Object {$_ -isnot [string] -or !$_}).Count){throw "Invalid option $($entry.Key)"}
}
$translations=Get-Content -LiteralPath (Join-Path $root 'i18n\undo-scope.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
foreach($entry in $entries){
 $options=if($entry.Options.Count){@($entry.Options)}else{@('')}
 foreach($option in $options){
  $recovery=Get-TGFWinUtilRecoveryInfo $entry $option
  if(!$recovery.Kind -or !$recovery.Text -or !$translations.($recovery.Text)){throw "Missing recovery classification or English text: $($entry.Key) / $option"}
  if(!(Test-TGFWinUtilUndo $entry $option) -and $recovery.Text -match 'Kein automatischer TGF-Rückweg'){throw "Unclassified no-undo option: $($entry.Key) / $option"}
 }
}
foreach($sample in @(@('WPFPanelComputer','','Open'),@('WPFFixesWinget','Diagnose','ReadOnly'),@('WPFTweaksDeleteTempFiles','Windows-Temp endgültig leeren','Irreversible'),@('WPFFixesNetwork','TCP/IP zurücksetzen','Manual'),@('WPFOOSUbutton','download','External'),@('WPFWinUtilSSHServer','Installieren','Manual'))){
 $entry=$entries|Where-Object Key -ceq $sample[0]
 if((Get-TGFWinUtilRecoveryInfo $entry $sample[1]).Kind -cne $sample[2]){throw "Wrong recovery category: $($sample[0])"}
}
foreach($case in @(
 @('WPFFeatureInstall',0,$true),@('WPFFeatureInstall',12,$true),
 @('WPFTweaksDeleteTempFiles',0,$true),@('WPFTweaksDeleteTempFiles',3,$false),
 @('WPFRemoveUltPerf',0,$false),@('WPFRemoveUltPerf',1,$true),
 @('WPFFixesUpdate',7,$true),@('WPFFixesUpdate',6,$false),
 @('WPFTweaksWindowsAI',1,$false),@('WPFTweaksWindowsAI',4,$true),
 @('WPFTweaksWindowsAI',8,$true),@('WPFTweaksWindowsAI',9,$true),@('WPFTweaksWindowsAI',10,$true),
 @('WPFFixesUpdate',12,$false),@('WPFFixesUpdate',13,$false),@('WPFFixesUpdate',14,$false),
 @('WPFFeaturenfs',1,$true),@('WPFFeaturenfs',3,$false),@('WPFFeaturenfs',4,$false),
 @('WPFTweaksRemoveOneDrive',0,$false),@('WPFTweaksRemoveOneDrive',1,$true),@('WPFTweaksRemoveOneDrive',2,$false),@('WPFTweaksRemoveOneDrive',3,$true),
 @('WPFTweaksWidget',1,$false),@('WPFTweaksWidget',2,$true),@('WPFTweaksWindowsAI',0,$true),@('WPFTweaksWindowsAI',11,$true),@('WPFTweaksWindowsAI',12,$true),
 @('WPFTweaksDisableStoreSearch',1,$true),@('WPFTweaksRazerBlock',2,$true),@('WPFTweaksLogiBlock',2,$true),
 @('WPFWinUtilInstallPSProfile',3,$true),@('WPFWinUtilUninstallPSProfile',3,$false)
)){
 $e=$entries|Where-Object Key -ceq $case[0]
 if((Test-TGFWinUtilUndo $e $e.Options[$case[1]]) -ne $case[2]){throw "Incorrect Undo availability $($case[0])"}
}
foreach($case in @(
 @('copilot','WPFAppxMicrosoft_Copilot','Aktuelles Konto'),
 @('copilot-provisioned','WPFAppxMicrosoft_Copilot','Bereitstellung'),
 @('office-provisioned','WPFAppxMicrosoft_MicrosoftOfficeHub','Bereitstellung')
)){
 $binding=Get-TGFWinUtilAppBinding Software WPFTweaksWindowsAI $case[0]
 if($binding.Key -cne $case[1] -or $binding.Scope -cne $case[2] -or @($entries|Where-Object {$_.Key -ceq $binding.Key -and $binding.Scope -cin $_.Options}).Count -ne 1){throw 'Invalid AI package mapping'}
}
foreach($invalid in 'coreai','copilot-allusers','office-allusers','notepad','other'){
 if(Get-TGFWinUtilAppBinding Software WPFTweaksWindowsAI $invalid){throw 'Wrong AI choice remapped'}
}
$script:called=0;$script:observed='A';$script:token=''
function Assert-TGFWriteAccess {}
function Invoke-TGFParityHandler {
 param($Group,$Key,$Action,$Option,$Token)
 if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Message=$script:observed;PreviewToken='exact-list';Changed=$false}}
 $script:called++;$script:token=$Token
 [pscustomobject]@{Success=$true;Message='Simulated';Changed=$true}
}
$key='WPFToggleShowExt'
$appEntry=[pscustomobject]@{Group='Appx';Key='WPFAppxTest';CanUndo=$true}
if(!(Test-TGFWinUtilUndo $appEntry 'Aktuelles Konto') -or (Test-TGFWinUtilUndo $appEntry 'Alle Konten') -or !(Test-TGFWinUtilUndo $appEntry 'Bereitstellung') -or (Test-TGFWinUtilUndo $appEntry 'Fremder Bereich')){throw 'Wrong Appx undo scope'}
$preview=Invoke-TGFWinUtilAction $key -Option Ein
if(!$preview.CanApply -or $preview.Changed -or $preview.Stamp -cnotmatch '^[A-F0-9]{64}$' -or $preview.RecoveryKind -cne 'Undo' -or !$preview.RecoveryText){throw 'Invalid preview or missing recovery guidance'}
foreach($bad in @(
 @{Key=$key;Action='Apply';Option='Ein';Stamp=$preview.Stamp},
 @{Key=$key;Action='Apply';Option='Aus';Stamp=$preview.Stamp;Confirmed=$true},
 @{Key=$key;Action='Apply';Option='Ein';Stamp='0'*64;Confirmed=$true},
 @{Key='WPFToggleDarkMode';Action='Apply';Option='Ein';Stamp=$preview.Stamp;Confirmed=$true},
 @{Key='WPFAppxUnknown';Action='Preview'},
 @{Key='WPFToggleShowExt';Option='Ein';RebuildAdapters=$true;Action='Preview'},
 @{Key='WPFFixesNetwork';Option='DNS-Cache leeren';RebuildAdapters=$true;Action='Preview'},
 @{Key='WPFFixesNetwork';Option='Winsock zurücksetzen';RebuildAdapters=$true;Action='Preview'},
 @{Key='WPFToggleShowExt;return';Action='Preview'},
 @{Key='WPFchangedns';Option='bad';Action='Preview'},
 @{Key='WPFTweaksDeleteTempFiles';Action='RestartExplorer';Confirmed=$true;Stamp=$preview.Stamp}
)){
 if((Invoke-TGFWinUtilAction @bad).Success -or $script:called){throw 'Invalid input accepted'}
}
$script:observed='B'
if((Invoke-TGFWinUtilAction $key -Action Apply -Option Ein -Stamp $preview.Stamp -Confirmed).Success -or $script:called){throw 'Stale preview accepted'}
$k='WPFTweaksDeleteTempFiles'
$p=Invoke-TGFWinUtilAction $k
$a=Invoke-TGFWinUtilAction $k -Action Apply -Stamp $p.Stamp -Confirmed
if(!$a.Success -or $script:called -ne 1 -or $script:token -cne 'exact-list' -or $a.RecoveryKind -cne 'Undo'){throw 'File approval token or recovery guidance lost'}
. (Join-Path $root 'gui\WinUtilActionsView.ps1')
if(!(Show-TGFWinUtilActions -ActionKey 'WPFToggleShowExt' -SelfTest).Success){throw 'WPF'}
'PASS 120 keys, exact migration targets, choice/operation mismatch, stale preview, consent, file token and WPF'
