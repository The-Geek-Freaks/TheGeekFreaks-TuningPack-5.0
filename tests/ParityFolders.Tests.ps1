#Requires -Version 5.1
# Entirely in-memory fake registry. No user/host registry or filesystem writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ParityFolders.ps1')
$script:tree=@{};$script:marker=$null;$script:failRename=$null;$script:failCreate=$false;$script:failStage=$null
$script:ops=[Collections.Generic.List[string]]::new()
function Get-TGFParityFoldersUserSid {'S-1-5-21-TEST'}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Test-TGFParityFoldersChild {param($Name) return $script:tree.ContainsKey($Name)}
function Rename-TGFParityFoldersChild {param($From,$To)
 if($script:failRename -eq $From){$script:failRename=$null;throw 'Simulated rename failure'}
 if(-not $script:tree.ContainsKey($From) -or $script:tree.ContainsKey($To)){throw 'Mock rename conflict'}
 $script:ops.Add("$From => $To")
 $script:tree[$To]=$script:tree[$From]
 $script:tree.Remove($From)
}
function New-TGFParityFoldersGeneric {
 if($script:failCreate){$script:failCreate=$false;throw 'Simulated generic write failure'}
 if($script:tree.ContainsKey('Bags')){throw 'Mock create conflict'}
 $script:tree.Bags='GENERIC'
}
function Get-TGFParityFoldersMarker {
 if($null -eq $script:marker){return @{Exists=$false;State=@{Exists=$false};Data=$null}}
 $d=$script:marker|ConvertFrom-Json
 return @{Exists=$true;State=@{Exists=$true;Value=$script:marker};Data=$d}
}
function Set-TGFParityFoldersMarker {param($Before,$Data,[switch]$Remove)
 if([bool]$Before.Exists -ne ($null -ne $script:marker) -or ($Before.Exists -and $Before.State.Value -cne $script:marker)){throw 'Mock marker conflict'}
 if($script:failStage -and -not $Remove -and $Data.BagsState -eq $script:failStage){$script:failStage=$null;throw 'Simulated marker update failure'}
 if($Remove){$script:marker=$null}else{$script:marker=$Data|ConvertTo-Json -Compress}
 return Get-TGFParityFoldersMarker
}
$script:tree=@{Bags='ORIGINAL-A';BagMRU='ORIGINAL-MRU'}
$p=@(Invoke-TGFParityFolders Preview)
if($p.Count -ne 1 -or -not $p[0].Success -or $p[0].Changed -or $script:marker -or $script:ops.Count){throw 'Preview must be read only'}
$no=@(Invoke-TGFParityFolders Apply)
if($no.Count -ne 1 -or $no[0].Success -or $script:ops.Count){throw 'Missing consent accepted'}
$a=@(Invoke-TGFParityFolders Apply -Confirmed)
if($a.Count -ne 1 -or -not $a[0].Success -or $script:tree.Bags -ne 'GENERIC' -or -not $script:marker){throw "Apply failed: $($a[0].Message)"}
$state=$script:marker|ConvertFrom-Json
$oldBags="TGF5-FolderViews-Original-Bags-$($state.Token)"
$oldMru="TGF5-FolderViews-Original-BagMRU-$($state.Token)"
if($script:tree[$oldBags] -ne 'ORIGINAL-A' -or $script:tree[$oldMru] -ne 'ORIGINAL-MRU'){throw 'Original branches lost'}
$duplicate=@(Invoke-TGFParityFolders Apply -Confirmed)
if($duplicate.Count -ne 1 -or $duplicate[0].Success){throw 'Repeated apply must not overwrite backups'}
$script:tree.Bags='NEW-USER-BAGS';$script:tree.BagMRU='NEW-USER-MRU'
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
$currentBags="TGF5-FolderViews-Current-Bags-$($state.Token)"
$currentMru="TGF5-FolderViews-Current-BagMRU-$($state.Token)"
if($u.Count -ne 1 -or -not $u[0].Success -or $script:marker -or
   $script:tree.Bags -ne 'ORIGINAL-A' -or $script:tree.BagMRU -ne 'ORIGINAL-MRU' -or
   $script:tree[$currentBags] -ne 'NEW-USER-BAGS' -or $script:tree[$currentMru] -ne 'NEW-USER-MRU'){throw "Undo lost prior or new views: $($u[0].Message)"}
$again=@(Invoke-TGFParityFolders Apply -Confirmed)
if($again.Count -ne 1 -or -not $again[0].Success){throw 'Second independent application failed'}
$againUndo=@(Invoke-TGFParityFolders Undo -Confirmed)
if($againUndo.Count -ne 1 -or -not $againUndo[0].Success -or -not $script:tree.ContainsKey($currentBags)){throw 'Repeated operation lost earlier retained views'}
$script:tree=@{};$script:marker=$null
$a=@(Invoke-TGFParityFolders Apply -Confirmed);$state=$script:marker|ConvertFrom-Json
if($a.Count -ne 1 -or -not $a[0].Success -or $state.HadBags -or $state.HadBagMRU){throw 'Empty baseline failed'}
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
if($u.Count -ne 1 -or -not $u[0].Success -or $script:tree.ContainsKey('Bags') -or $script:tree.ContainsKey('BagMRU')){throw 'Empty baseline undo failed'}
$script:tree=@{Bags='ORIG-A';BagMRU='ORIG-MRU'};$script:marker=$null;$script:failRename='BagMRU'
$a=@(Invoke-TGFParityFolders Apply -Confirmed)
if($a.Count -ne 1 -or $a[0].Success -or -not $a[0].Changed -or -not $script:marker){throw 'Partial apply must retain state'}
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
if($u.Count -ne 1 -or -not $u[0].Success -or $script:tree.Bags -ne 'ORIG-A' -or $script:tree.BagMRU -ne 'ORIG-MRU' -or $script:marker){throw "Partial-apply recovery failed: $($u[0].Message)"}
$script:tree=@{Bags='OLD';BagMRU='MRU'};$script:marker=$null
$a=@(Invoke-TGFParityFolders Apply -Confirmed);$d=$script:marker|ConvertFrom-Json
$backup="TGF5-FolderViews-Original-Bags-$($d.Token)";$current="TGF5-FolderViews-Current-Bags-$($d.Token)"
$script:tree[$current]='FOREIGN'
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
if($u.Count -ne 1 -or $u[0].Success -or -not $script:marker -or $script:tree[$current] -ne 'FOREIGN' -or $script:tree[$backup] -ne 'OLD'){throw 'Collision must retain both trees'}
$script:tree.Remove($current)
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
if($u.Count -ne 1 -or -not $u[0].Success -or $script:tree.Bags -ne 'OLD'){throw 'Conflict retry failed'}
if(Test-TGFParityFoldersChildName '..\Other'){throw 'Invalid name accepted'}
if(-not (Test-TGFParityFoldersChildName ('TGF5-FolderViews-Current-Bags-'+'a'*32))){throw 'Valid retained name rejected'}
'PASS in-memory tree retention, empty originals, collision guards, interrupted apply, retry and no unrelated branches'

$script:tree=@{Bags='ORIGINAL-A';BagMRU='ORIGINAL-MRU'};$script:marker=$null;$script:failStage='Moved'
$a=@(Invoke-TGFParityFolders Apply -Confirmed)
if($a.Count -ne 1 -or $a[0].Success -or -not $script:marker -or ($script:marker|ConvertFrom-Json).BagsState -ne 'Pending'){throw 'Apply marker interruption not simulated'}
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
if($u.Count -ne 1 -or -not $u[0].Success -or $script:tree.Bags -ne 'ORIGINAL-A' -or $script:tree.BagMRU -ne 'ORIGINAL-MRU'){throw 'Unrecorded rename recovery failed'}
$script:tree=@{Bags='ORIGINAL-A';BagMRU='ORIGINAL-MRU'};$script:marker=$null
$a=@(Invoke-TGFParityFolders Apply -Confirmed)
if($a.Count -ne 1 -or -not $a[0].Success){throw 'Ambiguity setup failed'}
$d=$script:marker|ConvertFrom-Json;$retained="TGF5-FolderViews-Current-Bags-$($d.Token)"
$script:failStage='Restored'
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
if($u.Count -ne 1 -or $u[0].Success -or -not $script:marker -or $script:tree.Bags -ne 'ORIGINAL-A' -or -not $script:tree.ContainsKey($retained)){throw 'Marker interruption did not preserve both views'}
$u=@(Invoke-TGFParityFolders Undo -Confirmed)
if($u.Count -ne 1 -or $u[0].Success -or $u[0].Message -notmatch 'mehrdeutig' -or $script:tree.Bags -ne 'ORIGINAL-A' -or -not $script:tree.ContainsKey($retained)){throw 'Ambiguous recovery must remain fail-closed'}
'PASS marker interruption and conservative ambiguous recovery'
