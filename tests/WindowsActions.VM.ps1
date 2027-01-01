#Requires -Version 5.1
param([switch]$ConfirmDisposable,[string]$Report='',[switch]$ApplyPreferences,[string[]]$Only=@())
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1')
. (Join-Path $root 'core\WinUtilActions.ps1')
. (Join-Path $root 'core\ParityDesktop.ps1')
$checked=[Collections.Generic.List[object]]::new()
$uiKeys=@('WPFToggleDarkMode','WPFToggleShowExt','WPFToggleHiddenFiles','WPFToggleWindowSnapping','WPFToggleBingSearch','WPFToggleStartMenuRecommendations','WPFToggleTaskbarAlignment','WPFToggleTaskbarSearch','WPFToggleTaskView','WPFToggleMouseAcceleration','WPFToggleStickyKeys','WPFToggleNewOutlook','WPFToggleHideSettingsHome','WPFToggleLoginBlur','WPFToggleVerboseLogon','WPFToggleDetailedBSoD')
$entries=@(Get-TGFParityCatalog)
foreach($entry in $entries){
 $key=$entry.Key;if($Only.Count -and $key -cnotin $Only){continue}
 $options=@($entry.Options|Where-Object {$_})
 if(!$options.Count){$options=@('')}
 foreach($option in $options){
  $message='';$state='Error';$kind='';$attempt=$false
  try{
   $preview=Invoke-TGFWinUtilAction -Key $key -Option $option -Action Preview
   $kind=$preview.RecoveryKind
   $message=[string]$preview.Message
   if($preview.Changed -or $preview.Key -cne $key -or $preview.Option -cne $option -or $preview.Success -isnot [bool]){throw 'Wrong or state-changing preview.'}
   if(!$preview.Success -or !$preview.CanApply){$state='Unavailable';continue}
   if(!$preview.Stamp -or $preview.Stamp -cnotmatch '^[A-F0-9]{64}$'){throw 'No preview stamp.'}
   $state='Preview'
   if(!$ApplyPreferences -or $key -cnotin $uiKeys -or $preview.HasBackup){continue}
   if(!(Test-TGFWinUtilUndo $entry $option)){throw 'Missing undo path.'}
   $plan=@(Get-TGFParityDesktopPlan $key $option)
   if(!$plan.Count){throw 'Empty plan.'}
   $before=@(foreach($row in $plan){Read-TGFRegistryValue $row})
   $attempt=$true
   $applied=Invoke-TGFWinUtilAction -Key $key -Option $option -Action Apply -Stamp $preview.Stamp -Confirmed
   if(!$applied.Success -or !(Test-TGFRegistryPlan $plan)){throw ("Apply failed: "+$applied.Message)}
   $undoPlan=Invoke-TGFWinUtilAction -Key $key -Option $option -Action Preview
   if(!$undoPlan.Success -or !$undoPlan.Stamp){throw 'Preview after change failed.'}
   if($undoPlan.HasBackup){
    $undo=Invoke-TGFWinUtilAction -Key $key -Option $option -Action Undo -Stamp $undoPlan.Stamp -Confirmed
    if(!$undo.Success){throw ("Undo failed: "+$undo.Message)}
   }
   if(!(Test-TGFRegistryPlan $before)){throw 'Readback after undo did not match original.'}
   $changed=@(for($i=0;$i -lt $before.Count;$i++){if(!(Test-TGFRegistryEqual $before[$i] $plan[$i])){$i}})
   $state=if($changed.Count){'Restored'}else{'Already'}
  }catch{$state='Error';$message=$_.Exception.Message}
  finally{
   $checked.Add([pscustomobject]@{Key=$key;Option=$option;State=$state;Recovery=$kind;Message=($message -replace '[\r\n]+',' ').Substring(0,[Math]::Min(300,($message -replace '[\r\n]+',' ').Length))})
  }
  if($state -eq 'Error' -and $attempt){Write-Warning ('Action failed. Inspect prior state: '+$key);break}
 }
}
if($Report){$checked|Export-Csv -LiteralPath $Report -NoTypeInformation -Encoding UTF8}
$bad=@($checked|Where-Object State -eq 'Error')
"Windows actions · $($checked.Count) · "+(($checked|Group-Object State|ForEach-Object {$_.Name+' '+$_.Count}) -join ', ')
if($bad.Count){throw "$($bad.Count) errors. $($bad[0].Key) $($bad[0].Message)"}
if(!$Only.Count -and $checked.Count -ne 316){throw 'Check catalog size and exercise new variants.'}
