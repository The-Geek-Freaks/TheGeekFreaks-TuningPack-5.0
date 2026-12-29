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
 @('WPFTweaksWidget',1,$false),@('WPFTweaksWidget',2,$true),@('WPFTweaksWindowsAI',11,$false),@('WPFTweaksWindowsAI',12,$false),
 @('WPFTweaksDisableStoreSearch',1,$true),@('WPFTweaksRazerBlock',2,$true),@('WPFTweaksLogiBlock',2,$true),
 @('WPFWinUtilInstallPSProfile',3,$true),@('WPFWinUtilUninstallPSProfile',3,$false)
)){
 $e=$entries|Where-Object Key -ceq $case[0]
 if((Test-TGFWinUtilUndo $e $e.Options[$case[1]]) -ne $case[2]){throw "Incorrect Undo availability $($case[0])"}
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
if(!(Test-TGFWinUtilUndo $appEntry 'Aktuelles Konto') -or (Test-TGFWinUtilUndo $appEntry 'Alle Konten') -or (Test-TGFWinUtilUndo $appEntry 'Bereitstellung')){throw 'Wrong Appx undo scope'}
$preview=Invoke-TGFWinUtilAction $key -Option Ein
if(!$preview.CanApply -or $preview.Changed -or $preview.Stamp -cnotmatch '^[A-F0-9]{64}$'){throw 'Invalid preview'}
foreach($bad in @(
 @{Key=$key;Action='Apply';Option='Ein';Stamp=$preview.Stamp},
 @{Key=$key;Action='Apply';Option='Aus';Stamp=$preview.Stamp;Confirmed=$true},
 @{Key=$key;Action='Apply';Option='Ein';Stamp='0'*64;Confirmed=$true},
 @{Key='WPFToggleDarkMode';Action='Apply';Option='Ein';Stamp=$preview.Stamp;Confirmed=$true},
 @{Key='WPFAppxUnknown';Action='Preview'},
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
if(!$a.Success -or $script:called -ne 1 -or $script:token -cne 'exact-list'){throw 'File approval token lost'}
. (Join-Path $root 'gui\WinUtilActionsView.ps1')
if(!(Show-TGFWinUtilActions -ActionKey 'WPFToggleShowExt' -SelfTest).Success){throw 'WPF'}
'PASS 120 keys, exact migration targets, choice/operation mismatch, stale preview, consent, file token and WPF'
