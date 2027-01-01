#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TGFHyperVSetup.ps1')
$script:mockOpen=$false;$script:mockOwn=$false;$script:called=0
function Get-TGFHyperVPlatform { @{Edition='Professional';Build='19045';Supported=$true;HardwareReady=$true;Adapters=@()} }
function Get-TGFFeaturePreview { param($Ids) [pscustomobject]@{State='Disabled';Ready=$true} }
function Get-TGFFeatureImpactSnapshot { param($Ids) @([pscustomobject]@{Id='Microsoft-Hyper-V-All';Original='Disabled'}) }
function Get-TGFFeatureImpactToken { param($Rows) 'preview-token' }
function Test-TGFHyperVMarker { $script:mockOwn }
function Save-TGFHyperVMarker { $script:mockOwn=$true }
function Remove-TGFHyperVMarker { $script:mockOwn=$false }
function Test-Path { param($LiteralPath,$PathType) $script:mockOpen }
function Invoke-TGFSerialized { param([scriptblock]$Body) & $Body }
function Invoke-TGFFeatureSelection { param($Ids,[switch]$Confirmed,$OwnerKey,$OwnerOption,$ExpectedImpact,[switch]$Serialized) $script:called++;$script:mockOpen=$true;@{Success=$true;RestartNeeded=$true} }
function Get-TGFFeatureRecoveryPreview { param($OwnedSelection,$OwnerKey,$OwnerOption) @{ImpactToken='undo-token';NeedsImplicitApproval=$false;ImplicitToken=''} }
function Undo-TGFFeatureSelection { param($OwnedSelection,$OwnerKey,$OwnerOption,[switch]$Confirmed,[switch]$ApproveImplicit,$ExpectedImplicit,$ExpectedImpact,[switch]$Serialized) $script:called++;$script:mockOpen=$false;@{Success=$true} }
$p=Get-TGFHyperVSetupPreview;if(-not $p.CanInstall){throw 'Expected install preview'}
try {Invoke-TGFHyperVSetup -Action Apply -Stamp 'stale' -Confirmed;throw 'stale preview accepted'} catch {if($_.Exception.Message -eq 'stale preview accepted'){throw}}
if($script:called){throw 'stale preview invoked operation'}
$r=Invoke-TGFHyperVSetup -Action Apply -Stamp $p.Stamp -Confirmed;if(-not $r.RestartNeeded -or -not $script:mockOwn){throw 'apply state missing'}
$p=Get-TGFHyperVSetupPreview;if(-not $p.HasBackup){throw 'recovery not available'}
$r=Invoke-TGFHyperVSetup -Action Undo -Stamp $p.Stamp -Confirmed;if(-not $r.Success -or $script:mockOwn -or $script:called -ne 2){throw 'undo failed'}
'PASS: mock preview, stale guard, apply, undo'
