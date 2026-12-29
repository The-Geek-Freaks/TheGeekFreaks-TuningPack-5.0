#Requires -Version 5.1
# In-memory setup including a simulated Windows target. No winget, DISM, package or registry calls.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'core\SetupPlan.ps1')
$script:digest='B'*64
$script:doc='{"format":"tgf-setup-v1","name":"Fixture","packages":["7zip.7zip"],"tweaks":["TGF-NEW-SCROLL"],"features":["NetFx3"],"removeApps":["Microsoft.BingNews"],"updates":"WUFeature30"}'
$parsed=ConvertFrom-TGFSetupDocument $script:doc
if($parsed.packages.Count -ne 1 -or $parsed.updates -ne 'WUFeature30'){throw 'Schema failed'}
foreach($s in @($script:doc.Replace('Fixture',''),$script:doc.Replace('"Fixture"','"ok","extra":false'),$script:doc.Replace('"Fixture"','"x","name":"y"'),$script:doc.Replace('7zip.7zip',';run'),$script:doc.Replace('"NetFx3"','"NetFx3","NetFx3"'))){
    $failed=$false;try{$null=ConvertFrom-TGFSetupDocument $s}catch{$failed=$true}
    if(!$failed){throw 'Invalid document accepted'}
}
$script:calls=@()
$script:fail=$false
$script:catalog=@(Get-TGFTweakCatalog)
function Get-TGFTweakCatalog {$script:catalog}
function Get-TGFAdvisorRoles {@()}
function Read-TGFSetupDocument {param($Path) [pscustomobject]@{Hash=$script:digest;Text=$script:doc}}
function Assert-TGFWriteAccess {}
function Get-TGFRecoveryIds {@()}
function Get-TGFAppliedTweaks {@()}
function Get-TGFActiveTargets { @{} }
function Get-TGFSystemCompatibility {@{Success=$true}}
function Get-TGFPlanRows {param($Catalog) foreach($t in $Catalog){[pscustomobject]@{Id=$t.Id;Tweak=$t;CanApply=$true;Name=$t.Id;Status='ready';State='Ready'}}}
function Get-TGFUpdatePresetPreview {param($Id) @{Success=$true;Message='OK'}}
function Get-TGFFeaturePreview {param($Ids) foreach($id in $Ids){[pscustomobject]@{Id=$id;State='Disabled';Ready=$true;Message='OK'}}}
function Get-TGFAppxPreview {param($Ids) @{Success=$true;Details=@(@{Id=$Ids[0];Status='Installed';Packages=@('fixture')})}}
function Test-Path {param($LiteralPath) $false}
function Get-Command {param($Name,$CommandType,$ErrorAction) 'simulated'}
function Invoke-TGFApply {param($Tweak) $script:calls+='tweak';@{Success=$true}}
function Invoke-TGFUpdatePreset {param($Id) $script:calls+='update';@{Success=(!$script:fail);Message='fixture'}}
function Invoke-TGFFeatureSelection {param($Ids,[switch]$Confirmed) if(!$Confirmed){throw 'no confirmation'};$script:calls+='features';@{Success=$true;RestartNeeded=$true}}
function Invoke-TGFAppxSelection {param($Ids,[switch]$Confirmed) if(!$Confirmed){throw 'no confirmation'};$script:calls+='appx';@{Success=$true}}
function Start-TGFAppQueue {param($Ids,$Action,$Scope,$Sync,[switch]$Unattended) $script:calls+='app';$Sync.Results.Enqueue(@{Status='Erfolgreich'})}
$storePlan=ConvertFrom-TGFSetupDocument $script:doc.Replace('7zip.7zip','9NT1R1C2HH7J')
$storeRows=@((Get-TGFSetupReview $storePlan).Rows|Where-Object Kind -eq 'App')
if($storeRows.Count -ne 1 -or $storeRows[0].Message -notmatch 'Microsoft Store'){throw 'Missing Store provenance'}
$r=Invoke-TGFSetupPlan -Path dummy
if(!$r.Success -or $r.Rows.Count -ne 5 -or $script:calls.Count){throw "Unexpected preview $($r.Message)"}
$r=Invoke-TGFSetupPlan -Path dummy -ExpectedHash ('A'*64) -Apply
if($r.Success -or $script:calls.Count){throw 'Changed hash permitted'}
$r=Invoke-TGFSetupPlan -Path dummy -ExpectedHash $script:digest -Apply
if(!$r.Success -or !$r.RestartNeeded -or ($script:calls -join ',') -ne 'tweak,update,features,app,appx'){throw "Apply phases incorrect. $($r.Message) $($script:calls)"}
$script:calls=@();$script:fail=$true
$r=Invoke-TGFSetupPlan -Path dummy -ExpectedHash $script:digest -Apply
if($r.Success -or $script:calls.Count -ne 2 -or $r.Rows[-1].Status -ne 'Skipped'){throw 'Failed step should stop execution'}
$script:calls=@();$script:fail=$false
$r=Invoke-TGFSetupPlan -Path dummy -ExpectedHash $script:digest -Apply -Sync @{CancelRequested=$true}
if($r.Success -or $script:calls.Count){throw 'Cancelled job launched a step'}
$original=$script:doc
foreach($mut in @($original.Replace('TGF-NEW-SCROLL','TGF-BCD-008'),$original.Replace('7zip.7zip','NOT.A.REAL.APP'),$original.Replace('"TGF-NEW-SCROLL"','"TGF-CTX-009","TGF-W11-013-WIN11-SPECIFIC"'))){
 $script:doc=$mut
 $r=Invoke-TGFSetupPlan -Path dummy -ExpectedHash $script:digest -Apply
 if($r.Success -or $script:calls.Count){throw 'Unsafe or conflicting selection reached execution'}
}
'PASS all five phases, exact hash, malformed input, unknown package, blocked ID, alias conflict, stop and cancellation'
