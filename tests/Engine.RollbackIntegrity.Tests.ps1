#Requires -Version 5.1
# Isolated mocks only; does not read or modify the host registry or journal.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
$script:mockJournal=@();$script:cleanupFail=$true
function Assert-TGFWriteAccess {}
function Get-TGFRegistryPlan {param($Command) return @{Path='HKCU:\Software\Mock';Name='A';Exists=$true;Kind='DWord';Value=1}}
function Get-TGFServicePlan {param($Command) return $null}
function Get-TGFPowerTargetPlan {param($Command) return $null}
function Get-TGFTaskTargetPlan {param($Command) return $null}
function Invoke-TGFProbe {param($Tweak) return @{Success=$true;State=@{Value=$false}}}
function Get-TGFCachedOSInfo {return @{Build='26100'}}
function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo,[switch]$KeepSnapshot) if(!$Undo -or !$KeepSnapshot){throw 'Wrong operation'}}
function Write-TGFJournal {param($Entry) $script:mockJournal+=@([pscustomobject]@{Action=$Entry.Action;Success=$Entry.Success})}
function Remove-Item {param($LiteralPath,$ErrorAction) if($script:cleanupFail){throw 'simulated cleanup denial'}}
$t=[TGFTweak]::new();$t.Id='TGF-MOCK';$t.ApplyCommand='mock';$t.ProbeCommand='mock'
$result=Invoke-TGFUndoCore -Tweak $t
if(!$result.Success -or !$result.CleanupPending -or !$result.Warning -or !(Get-TGFRollbackCleanupLine -Id $t.Id -Result $result) -or $script:mockJournal.Count -ne 1 -or !$script:mockJournal[0].Success){throw 'Confirmed undo and pending cleanup were conflated'}
$script:cleanupFail=$false;$script:mockJournal=@();$result=Invoke-TGFUndoCore -Tweak $t
if(!$result.Success -or $result.CleanupPending -or (Get-TGFRollbackCleanupLine -Id $t.Id -Result $result) -or $script:mockJournal.Count -ne 1){throw 'Clean undo did not report success'}
$script:lines=@('{"TweakId":"A","Success":true,"Action":"Apply"}','{')
function Test-Path {param($LiteralPath) return $true}
function Get-Content {param($LiteralPath,$Encoding,$ErrorAction) return $script:lines}
try{$null=Get-TGFAppliedTweaks;throw 'Corrupt journal accepted'}catch{if($_.Exception.Message -eq 'Corrupt journal accepted'){throw}}
$script:lines=@('{"TweakId":"A","Success":"false","Action":"Apply"}')
try{$null=Get-TGFAppliedTweaks;throw 'String boolean accepted'}catch{if($_.Exception.Message -eq 'String boolean accepted'){throw}}
$script:lines=@('{"TweakId":"A","Success":true,"Action":"Apply"}','{"TweakId":"A","Success":true,"Action":"Undo"}')
if(@(Get-TGFAppliedTweaks).Count){throw 'Valid journal state wrong'}
'PASS confirmed undo cleanup reporting, corrupt journal and boolean validation'

# A pending owned power-plan state is part of recovery even if its journal apply failed.
function Get-TGFUltimateRecoveryId {return 'TGF-POWER-OWNER'}
function Test-Path {param($LiteralPath,$PathType) return $false}
if(@(Get-TGFRecoveryIds) -cnotcontains 'TGF-POWER-OWNER'){throw 'Pending power-plan recovery was hidden'}
function Get-TGFUltimateRecoveryId {return $null}
if(@(Get-TGFRecoveryIds).Count){throw 'Unowned or closed plan appeared in recovery'}
'PASS power-plan recovery owner is included independently of the journal'
