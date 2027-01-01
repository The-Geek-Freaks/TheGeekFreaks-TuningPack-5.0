#Requires -Version 5.1
param([switch]$ConfirmDisposable,[string]$Report='',[switch]$IsolatedHive)
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\TweakEngine.ps1')
. (Join-Path $root 'src\core\ShellPreferences.ps1')
$defs=@(Get-TGFShellDefinitions)
if(@($defs|Where-Object {$_.Path -notlike 'HKCU:\*' -or $_.Id -cnotmatch '^[a-z0-9]+$'}).Count -or $defs.Count -ne @($defs.Id|Sort-Object -Unique).Count){throw 'Only unique, known current-user preferences.'}
if($IsolatedHive){
 # The test below uses only private registry paths. Supply an inert directory
 # to exercise the OneDrive enum even on LTSC with no cloud client.
 $env:OneDrive=$PSScriptRoot
 $private='HKCU:\Software\TGF5-Lab\Shell-'+[guid]::NewGuid().ToString('N')
 foreach($item in $defs){$item.Path=$private+'\'+$item.Id}
 # Only this private subtree exercises the values for unavailable Windows builds.
 function Get-TGFShellBuild { if($script:testedId -eq 'preview'){return @{Build=26340;Revision=9577}};return @{Build=28000;Revision=3086} }
 function Test-TGFShellPolicy {return ''}
}
$results=[Collections.Generic.List[object]]::new()
foreach($d in $defs){
 $script:testedId=$d.Id
 $descriptor=@{Path=$d.Path;Name=$d.ValueName}
 if(Test-Path (Get-TGFShellReceiptPath $d.Id)){throw ('Unresolved backup '+$d.Id)}
 $start=Read-TGFRegistryValue $descriptor
 if($IsolatedHive -and $start.Exists){throw 'Test subtree must be new.'}
 if($IsolatedHive -and $d.Existing){
  $seed=@{Path=$d.Path;Name=$d.ValueName;Kind='DWord';Value=[int]$d.Values[0];Exists=$true}
  Write-TGFRegistryValue $seed $start
 }
 foreach($v in $d.Values){
  $state='error';$reason=''
  try{
   $before=Read-TGFRegistryValue $descriptor
   if($IsolatedHive -and $d.Existing -and $v -eq $before.Value){
    $alt=@{Path=$d.Path;Name=$d.ValueName;Kind='DWord';Value=[int]@($d.Values|Where-Object {$_ -ne $v})[0];Exists=$true}
    Write-TGFRegistryValue $alt $before
    $before=Read-TGFRegistryValue $descriptor
   }
   if(!$IsolatedHive -and $d.Id -eq 'launch' -and $v -eq 4 -and !($env:OneDrive -and (Test-Path -LiteralPath $env:OneDrive -PathType Container))){$state='unavailable';$reason='No OneDrive folder.';continue}
   $p=Invoke-TGFShellPreference -Id $d.Id -Value $v -Language en
   if(!$p.Success){
    if(!$IsolatedHive -and $p.Message -match '^(Not available|Policy detected|Unknown value|No local OneDrive|Keep at least one)'){$state='unavailable';$reason=$p.Message;continue}
    throw $p.Message
   }
   if(!$p.CanApply){
    if(!$before.Exists -or $before.Value -ne $v -or $p.HasBackup){throw 'Unexpected no-op.'}
    $state='already';continue
   }
   $a=Invoke-TGFShellPreference -Id $d.Id -Value $v -Action Apply -Stamp $p.Stamp -Confirmed -Language en
   if(!$a.Success -or !$a.Changed){throw $a.Message}
   $actual=Read-TGFRegistryValue $descriptor
   if(!$actual.Exists -or $actual.Kind -ine 'DWord' -or $actual.Value -ne $v){throw 'Incorrect target.'}
   $undoPlan=Invoke-TGFShellPreference -Id $d.Id -Value $v -Language en
   if(!$undoPlan.Success -or !$undoPlan.CanUndo){throw $undoPlan.Message}
   $undo=Invoke-TGFShellPreference -Id $d.Id -Value $v -Action Undo -Stamp $undoPlan.Stamp -Confirmed -Language en
   if(!$undo.Success){throw $undo.Message}
   if(!(Test-TGFRegistryEqual (Read-TGFRegistryValue $descriptor) $before) -or (Test-Path (Get-TGFShellReceiptPath $d.Id))){throw 'Original state or receipt removal not verified.'}
   $state='restored'
  }catch{$reason=$_.Exception.Message}
  finally{$results.Add([pscustomobject]@{Id=$d.Id;Value=$v;Status=$state;Reason=$reason})}
  if($state -eq 'error' -and (Test-Path (Get-TGFShellReceiptPath $d.Id))){break}
 }
 if($IsolatedHive -and $d.Existing -and !(Test-Path (Get-TGFShellReceiptPath $d.Id))){Write-TGFRegistryValue $start (Read-TGFRegistryValue $descriptor)}
}
if($Report){$results|Export-Csv -LiteralPath $Report -NoTypeInformation -Encoding UTF8}
$bad=@($results|Where-Object Status -eq 'error')
"Shell settings isolated=$IsolatedHive · $($results.Count) · "+(($results|Group-Object Status|ForEach-Object {$_.Name+' '+$_.Count}) -join ', ')
if($bad.Count){throw "$($bad.Count) errors. $($bad[0].Id) $($bad[0].Reason)"}
if($IsolatedHive -and @($results|Where-Object Status -ne 'restored').Count){throw 'Incomplete isolated cycle.'}
'PASS shell selection and original state readback'
