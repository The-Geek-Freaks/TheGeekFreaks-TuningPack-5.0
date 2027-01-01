#Requires -Version 5.1
$ErrorActionPreference='Stop'
$src=Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $src 'core\SetupPlan.ps1')
. (Join-Path $src 'core\GuidedSetup.ps1')
$settings=Get-TGFGuideSettings
$profiles=@(Get-TGFGuideChoices)
$catalog=@(Get-TGFTweakCatalog)
if($profiles.Count -ne 16 -or @($settings.actions.PSObject.Properties).Count -ne 41){throw 'Guide catalogue size'}
foreach($p in $profiles){foreach($id in $p.tweaks){
 $t=@($catalog|Where-Object Id -CEQ $id)
 if($t.Count -ne 1 -or !(Test-TGFGuideAction $t[0] $settings.actions.$id)){throw "Invalid action $id"}
}}
foreach($prop in $settings.actions.PSObject.Properties){
 $t=@($catalog|Where-Object Id -CEQ $prop.Name)
 if($t.Count -ne 1 -or !(Test-TGFGuideAction $t[0] $prop.Value)){throw "Invalid guide rule $($prop.Name)"}
 $altered=[pscustomobject]@{title=$prop.Value.title;hint=$prop.Value.hint;commandHash=('0'*64)}
 if(Test-TGFGuideAction $t[0] $altered){throw 'Changed hash accepted'}
}
$sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$rows=@([pscustomobject]@{Id='A';Fingerprint='a';Ready=$true;Tweak=@{Id='A'};Title='A'},[pscustomobject]@{Id='B';Fingerprint='b';Ready=$true;Tweak=@{Id='B'};Title='B'},[pscustomobject]@{Id='C';Fingerprint='c';Ready=$true;Tweak=@{Id='C'};Title='C'})
$preview=[pscustomobject]@{Profile='EasyGaming';Sid=$sid;UndoSession='';Rows=$rows}
foreach($ids in @(@('A','A'),@('A','unknown'),@())){
 $bad=$false;try{$null=Get-TGFGuideSelection $preview $ids}catch{$bad=$true}
 if(!$bad){throw 'Invalid selection accepted'}
}
$hash=Get-TGFGuideDigest 'EasyGaming' $sid '' $rows
if($hash -eq (Get-TGFGuideDigest 'EasyGaming' ($sid+'0') '' $rows)){throw 'SID omitted from hash'}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Get-TGFGuidePreview {param($Profile,$UndoSession) $preview}
$script:fingerprints=@{A='a';B='b';C='c'};$script:owned=@();$script:called=@();$script:fail=''
function Get-TGFGuideFingerprint {param($Tweak,[switch]$Undo) $script:fingerprints[$Tweak.Id]}
function Get-TGFRecoveryIds {$script:owned}
function Invoke-TGFApply {param($Tweak) $script:called+="apply:$($Tweak.Id)";if($Tweak.Id -eq $script:fail){return @{Success=$false;Error='fixture'}};$script:owned+= $Tweak.Id;@{Success=$true}}
function Invoke-TGFUndo {param($Tweak) $script:called+="undo:$($Tweak.Id)";if($Tweak.Id -eq $script:failUndo){return @{Success=$false;Error="fixture undo error"}};$script:owned=@($script:owned|Where-Object {$_ -ne $Tweak.Id});@{Success=$true;CleanupPending=($Tweak.Id -eq $script:cleanupId)}}
foreach($case in @('unconfirmed','sid','hash')){
 $bad=$false;try{$null=Invoke-TGFGuideChange -Profile 'EasyGaming' -Ids @('A','B','C') -Sid $(if($case -eq 'sid'){$sid+'0'}else{$sid}) -Hash $(if($case -eq 'hash'){'0'*64}else{$hash}) -Confirmed:($case -ne 'unconfirmed')}catch{$bad=$true}
 if(!$bad -or $script:called.Count){throw "Guard failed $case"}
}
$script:fail='B';$script:owned=@('C')
$result=Invoke-TGFGuideChange -Profile EasyGaming -Ids @('A','B','C') -Sid $sid -Hash $hash -Confirmed
if($result.Success -or $script:called -contains 'undo:C' -or $script:called -notcontains 'undo:A'){throw "Rollback scope $($script:called -join ',')"}
$script:fail='';$script:called=@();$script:owned=@()
$result=Invoke-TGFGuideChange -Profile EasyGaming -Ids @('A','B','C') -Sid $sid -Hash $hash -Confirmed
if(!$result.Success -or $result.Count -ne 3){throw 'Apply failed'}
$script:called=@();$script:owned=@('A','B','C');$preview.UndoSession='Guide.EasyGaming.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
$undoHash=Get-TGFGuideDigest EasyGaming $sid $preview.UndoSession $rows
$result=Invoke-TGFGuideChange -Profile EasyGaming -Ids @('A','B','C') -Sid $sid -Hash $undoHash -UndoSession $preview.UndoSession -Confirmed
if(!$result.Success -or $result.Code -ne 0 -or $script:owned.Count -or @($script:called|Where-Object {$_ -like 'undo:*'}).Count -ne 3){throw 'Undo failed'}
$script:cleanupId='B';$script:owned=@('A','B','C');$warning=Invoke-TGFGuideChange -Profile EasyGaming -Ids @('A','B','C') -Sid $sid -Hash $undoHash -UndoSession $preview.UndoSession -Confirmed
if(!$warning.Success -or $warning.Code -ne 8 -or ($warning.CleanupPending -join ',') -cne 'B'){throw 'Confirmed undo with pending cleanup was not reported'}
$script:cleanupId='A';$script:failUndo='B';$script:owned=@('A','B','C')
$partial=Invoke-TGFGuideChange -Profile EasyGaming -Ids @('A','B','C') -Sid $sid -Hash $undoHash -UndoSession $preview.UndoSession -Confirmed
if($partial.Success -or $partial.Code -ne 6 -or $partial.Count -ne 1 -or $script:owned -notcontains 'B'){throw 'Partial undo was not reported honestly'}
$script:cleanupId='';$script:failUndo=''
$events=@(
 @{TweakId='A';Action='Apply';Success=$true;SessionId='Guide.EasyGaming.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'},
 @{TweakId='B';Action='Apply';Success=$true;SessionId='Guide.EasyGaming.aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'},
 @{TweakId='A';Action='Apply';Success=$true;SessionId='other'},
 @{TweakId='B';Action='Undo';Success=$true;SessionId='other'}
)|ForEach-Object {ConvertTo-Json -InputObject $_ -Compress}
if(@(ConvertFrom-TGFGuideHistory -Lines $events[0..1]).Count -ne 1){throw 'Missing history group'}
if(@(ConvertFrom-TGFGuideHistory -Lines $events).Count){throw 'Overwritten or reverted history still active'}
. (Join-Path $src 'gui\GuidedSetupView.ps1')
. (Join-Path $src 'core\GuidedQuestions.ps1')
$display=Get-TGFGuideCommitDisplay -Code 8 -UndoSession $true
if(!$display.Finished -or $display.Message -notmatch 'Sicherung konnte nicht entfernt'){throw 'Cleanup warning not displayed'}
if((Get-TGFGuideCommitDisplay -Code 6 -UndoSession $true).Message -notmatch 'Sicherungen sind noch offen'){throw 'Failure state falsely summarized'}
foreach($tool in 'Network','DNS'){
 $launch=Get-TGFGuideToolLaunch -Tool $tool -Launcher 'C:\Fake\TGF5.exe'
 if($launch.FilePath -ne 'C:\Fake\TGF5.exe' -or ($launch.ArgumentList -join ' ') -ne "-Tool $tool" -or $launch.WindowStyle -ne 'Hidden'){throw "Incorrect diagnostic tool launch $tool"}
}
$bad=$false;try{$null=Get-TGFGuideToolLaunch -Tool 'Benchmark' -Launcher 'C:\Fake\TGF5.exe'}catch{$bad=$true};if(!$bad){throw 'Unexpected load test available from guide'}
$bad=$false;try{$null=Get-TGFGuideToolLaunch -Tool 'DNS' -Launcher 'C:\Fake\other.exe'}catch{$bad=$true};if(!$bad){throw 'Unknown executable accepted'}
if(!(Show-TGFGuidedSetup -SelfTest).Success){throw 'Guided WPF selftest'}
"PASS $($profiles.Count) profiles, $(@($settings.actions.PSObject.Properties).Count) rules, action integrity, consent, account, digest, rollback, undo, history and WPF"
