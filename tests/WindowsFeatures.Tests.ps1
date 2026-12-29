#Requires -Version 5.1
# Mock DISM functions and backup. No Windows feature reads or writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\WindowsFeatures.ps1')
function Invoke-TGFSerialized {param([scriptblock]$Operation) & $Operation}
if(@(Get-TGFFeatureChoices).Count -ne 16){throw 'Missing allowlisted features'}
$script:states=@{NetFx3='Disabled';MediaPlayback='Disabled';WindowsMediaPlayer='Disabled';'Printing-PrintToPDFServices-Features'='Disabled'}
$script:featureParents=@{}
function Get-TGFFeatureParents {param([string]$Id) return @($script:featureParents[$Id]|Where-Object {$_})}
function Get-TGFFeatureImpact {param([string[]]$Ids) return @($Ids)}
function Assert-TGFNoUnownedFeatureDependents {param([string[]]$OwnedIds) if($script:blockDependents){throw 'Mock foreign dependent'} }
$realApply=${function:Invoke-TGFFeatureSelection}
function Invoke-TGFFeatureSelection {
 param([string[]]$Ids,[switch]$Confirmed,[string]$OwnerKey='',[string]$OwnerOption='',[string]$Source='',[switch]$Continue,[switch]$UseWindowsUpdate,[string]$ExpectedImpact='')
 if(-not $ExpectedImpact){$ExpectedImpact=Get-TGFFeatureImpactToken -Rows @(Get-TGFFeatureImpactSnapshot -Ids $Ids)}
 & $script:realApply -Ids $Ids -Confirmed:$Confirmed -OwnerKey $OwnerKey -OwnerOption $OwnerOption -Source $Source -Continue:$Continue -UseWindowsUpdate:$UseWindowsUpdate -ExpectedImpact $ExpectedImpact -Serialized
}
$realUndo=${function:Undo-TGFFeatureSelection}
function Undo-TGFFeatureSelection {
 param([switch]$Confirmed,[string[]]$NfsSelection,[string[]]$OwnedSelection,[string]$OwnerKey='',[string]$OwnerOption='',[switch]$ApproveImplicit,[string]$ExpectedImplicit='',[string]$ExpectedImpact='',[switch]$PreviewOnly)
 $record=Read-TGFFeatureSnapshot
 $expected=if($record.Impact){Get-TGFFeatureImpactToken -Rows @(foreach($row in $record.Impact){[pscustomobject]@{Id=$row.Id;Original=(Read-TGFFeatureState $row.Id)}})}else{''}
 & $script:realUndo -Confirmed:$Confirmed -NfsSelection $NfsSelection -OwnedSelection $OwnedSelection -OwnerKey $OwnerKey -OwnerOption $OwnerOption -ApproveImplicit:$ApproveImplicit -ExpectedImplicit $ExpectedImplicit -ExpectedImpact $expected -PreviewOnly:$PreviewOnly -Serialized
}
$script:writes=[Collections.Generic.List[string]]::new();$script:backup=$null
$script:bulkReads=0
function Get-WindowsOptionalFeature {
 param([switch]$Online,$ErrorAction)
 if(!$Online){throw 'Online inventory expected'}
 $script:bulkReads++
 foreach($id in $script:states.Keys){[pscustomobject]@{FeatureName=$id;State=$script:states[$id]}}
}
$readSet=Get-TGFFeatureImpactStates @{Impact=@(@{Id='MediaPlayback'},@{Id='WindowsMediaPlayer'})}
if($script:bulkReads -ne 1 -or $readSet.Count -ne 2 -or $readSet.MediaPlayback -ne 'Disabled'){throw 'Impact did not use one local inventory'}
& {
 Add-Type 'public enum TGFTestFeatureState { Disabled = 0, Enabled = 1 }'
 function Get-WindowsOptionalFeature {
  param([switch]$Online,$ErrorAction)
  [pscustomobject]@{FeatureName='MediaPlayback';State=[TGFTestFeatureState]::Disabled}
  [pscustomobject]@{FeatureName='WindowsMediaPlayer';State=[TGFTestFeatureState]::Disabled}
 }
 $statesByFeature=Get-TGFFeatureImpactStates @{Impact=@(@{Id='MediaPlayback'},@{Id='WindowsMediaPlayer'})}
 if($statesByFeature.MediaPlayback -cne 'Disabled' -or $statesByFeature.WindowsMediaPlayer -cne 'Disabled'){throw 'Valid zero-valued DISM state rejected'}
}
$bad=$false;try{$null=Get-TGFFeatureImpactStates @{Impact=@(@{Id='MediaPlayback'},@{Id='Unknown'})}}catch{$bad=$true}
if(!$bad){throw 'Incomplete feature inventory accepted'}
function Read-TGFFeatureState {param($Id) if(-not $script:states.ContainsKey($Id)){throw 'Unavailable'}; $script:states[$Id]}
function Test-Path {param($LiteralPath) return [bool]$script:backup}
function Write-TGFFeatureSnapshot {param($Record) $script:backup=$Record|ConvertTo-Json -Depth 6 -Compress}
function Set-TGFFeatureSnapshotPhase {param($Phase,[string[]]$AddImplicit=@(),[string[]]$AddSelected=@()) $value=$script:backup|ConvertFrom-Json;$value.Phase=$Phase;$value.OwnedImplicit=@(@($value.OwnedImplicit)+@($AddImplicit)|Where-Object {$_}|Sort-Object -Unique);$value.OwnedSelected=@(@($value.OwnedSelected)+@($AddSelected)|Where-Object {$_}|Sort-Object -Unique);$script:backup=$value|ConvertTo-Json -Depth 10 -Compress}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:backup}
function Remove-Item {param($LiteralPath,$ErrorAction) $script:backup=$null}
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) if(-not $NoRestart){throw 'Restart not guarded'};$script:writes.Add($FeatureName);$script:states[$FeatureName]='Enabled';@{RestartNeeded=$false}}
function Disable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) if(-not $NoRestart){throw 'Restart not guarded'};$script:writes.Add("undo $FeatureName");$script:states[$FeatureName]='Disabled';@{RestartNeeded=$false}}
$rejected=$false;try{Invoke-TGFFeatureSelection -Ids NetFx3}catch{$rejected=$true}
if(-not $rejected -or $script:writes.Count){throw 'Confirmation gate failed'}
$r=Invoke-TGFFeatureSelection -Ids NetFx3 -Confirmed
if(-not $r.Success -or $script:states.NetFx3 -ne 'Enabled' -or -not $script:backup){throw 'Mock activation failed'}
$r=Undo-TGFFeatureSelection -Confirmed
if(-not $r.Success -or $script:states.NetFx3 -ne 'Disabled' -or $script:backup){throw 'Mock recovery failed'}
$preview=@(Get-TGFFeaturePreview -Ids WindowsMediaPlayer)
if($preview[0].Ready){throw 'Missing parent accepted'}
$preview=@(Get-TGFFeaturePreview -Ids MediaPlayback,WindowsMediaPlayer)
if(@($preview|Where-Object {-not $_.Ready}).Count){throw 'Explicit parent rejected'}
foreach($id in 'ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure','NFS-Administration'){$script:states[$id]='Disabled'}
if((Get-TGFFeaturePreview -Ids 'NFS-Administration')[0].Ready){throw 'NFS parent missing'}
if(@(Get-TGFFeaturePreview -Ids 'ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure','NFS-Administration'|Where-Object Ready).Count -ne 3){throw 'NFS group incomplete'}
$nfs=@('ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure','NFS-Administration')
$r=Invoke-TGFFeatureSelection -Ids $nfs -Confirmed
if(!$r.Success){throw 'NFS activation failed'}
$before=$script:writes.Count
foreach($bad in @(@{Ids=$nfs[0..1]},@{Ids=@('NetFx3')})){
 $rejected=$false
 try{Undo-TGFFeatureSelection -NfsSelection $bad.Ids -Confirmed}catch{$rejected=$true}
 if(!$rejected -or $before -ne $script:writes.Count -or !$script:backup){throw 'Incorrect NFS selection accepted'}
}
$r=Undo-TGFFeatureSelection -NfsSelection $nfs -Confirmed
if(!$r.Success -or $script:backup -or $script:writes[-1] -ne 'undo ServicesForNFS-ClientOnly'){throw 'NFS recovery failed'}
function Get-WindowsCapability {param([switch]$Online,$Name,$ErrorAction) if($Name -like 'OpenSSH.Server*'){throw 'mock missing'};@{Name=$Name;State='Installed'}}
$sshState=@(Get-TGFOpenSSHStatus)
if($sshState.Count -ne 2 -or $sshState[0].Status -ne 'Installiert' -or $sshState[1].Status -notlike 'Nicht verfügbar*'){throw 'SSH status not distinguished'}
Add-Type -TypeDefinition 'public enum MockCapabilityState {NotPresent=0, Installed=4}'
function Get-WindowsCapability {param([switch]$Online,$Name,$ErrorAction) @{Name=$Name;State=[MockCapabilityState]::NotPresent}}
if(@(Get-TGFOpenSSHStatus|Where-Object Status -eq 'Nicht installiert').Count -ne 2){throw 'NotPresent mapped to an error'}
$script:states.NetFx3='DisabledWithPayloadRemoved'
if((Get-TGFFeaturePreview -Ids NetFx3).Ready){throw 'Unrecoverable payload state accepted'}
$script:states.NetFx3='Disabled'
$script:states.HypervisorPlatform='Disabled'
$script:states['Microsoft-Hyper-V-Tools-All']='Disabled'
$script:states['Microsoft-Windows-Subsystem-Linux']='Enabled'
$script:states.VirtualMachinePlatform='Disabled'
function Get-AppxPackage {param($Name,$ErrorAction) [pscustomobject]@{Version=[version]'2.5.0.0'}}
$wsl=@(Get-TGFFeaturePreview -Ids 'Microsoft-Windows-Subsystem-Linux')
if(-not $wsl[0].Ready -or $wsl[0].Message -notmatch '2.5.0.0' -or $wsl[0].Message -notmatch 'WSL 1' -or $wsl[0].Message -notmatch 'Disabled'){throw 'WSL version or optional VM dependency not reported'}
function Get-AppxPackage {param($Name,$ErrorAction) throw 'Unavailable'}
if((Get-TGFWSLPackageVersion) -notmatch 'nicht verfügbar'){throw 'Package error misreported'}
$r=Invoke-TGFFeatureSelection -Ids HypervisorPlatform,'Microsoft-Hyper-V-Tools-All' -Confirmed
if(-not $r.Success -or $script:states.HypervisorPlatform -ne 'Enabled' -or $script:states['Microsoft-Hyper-V-Tools-All'] -ne 'Enabled'){throw 'New feature activation failed'}
$script:states.HypervisorPlatform='Disabled';$script:states['Microsoft-Hyper-V-Tools-All']='Disabled'
$r=Complete-TGFFeatureRecovery -Confirmed
if(-not $r.Success -or $script:backup){throw 'Recovery of new features failed'}
$r=Invoke-TGFFeatureSelection -Ids NetFx3 -Confirmed
$script:states.NetFx3='EnablePending';$before=$script:writes.Count;$rejected=$false
try{Undo-TGFFeatureSelection -Confirmed}catch{$rejected=$true}
if(-not $rejected -or $script:writes.Count -ne $before -or -not $script:backup){throw 'Pending change was overwritten'}
$script:states.NetFx3='Disabled';$r=Complete-TGFFeatureRecovery -Confirmed
if(-not $r.Success -or $script:backup){throw 'Confirmed recovery not completed'}
function Assert-TGFNoUnownedFeatureDependents {param([string[]]$OwnedIds) if($script:blockDependents){throw 'Mock foreign dependent'} }
$script:blockDependents=$false
$options=@('NetFx3','NetFx4-AdvSrvs','Microsoft-Hyper-V-All','HypervisorPlatform','Microsoft-Hyper-V-Tools-All','VirtualMachinePlatform','Microsoft-Windows-Subsystem-Linux','Containers-DisposableClientVM','MediaPlayback','WindowsMediaPlayer','LegacyComponents','DirectPlay','Printing-PrintToPDFServices-Features')
foreach($option in $options){
 foreach($id in $script:TGFFeatures.Keys){$script:states[$id]='Disabled'}
 $ids=switch($option){'WindowsMediaPlayer'{@('MediaPlayback',$option)} 'DirectPlay'{@('LegacyComponents',$option)} default{@($option)}}
 $r=Invoke-TGFFeatureSelection -Ids $ids -OwnerKey WPFFeatureInstall -OwnerOption $option -Confirmed
 if(!$r.Success -or !$script:backup){throw "Owned activation failed for $option"}
 $before=$script:writes.Count;$rejected=$false
 try{Undo-TGFFeatureSelection -Confirmed}catch{$rejected=$true}
 if(!$rejected -or $script:writes.Count -ne $before -or !$script:backup){throw "Unowned undo accepted for $option"}
 $rejected=$false
 try{Undo-TGFFeatureSelection -OwnedSelection $ids -OwnerKey WPFFeatureInstall -OwnerOption 'wrong' -Confirmed}catch{$rejected=$true}
 if(!$rejected -or $script:writes.Count -ne $before -or !$script:backup){throw "Foreign owner accepted for $option"}
 $script:blockDependents=$true;$rejected=$false
 try{Undo-TGFFeatureSelection -OwnedSelection $ids -OwnerKey WPFFeatureInstall -OwnerOption $option -Confirmed}catch{$rejected=$true}
 if(!$rejected -or $script:writes.Count -ne $before -or !$script:backup){throw "Foreign dependency accepted for $option"}
 $script:blockDependents=$false
 $r=Undo-TGFFeatureSelection -OwnedSelection $ids -OwnerKey WPFFeatureInstall -OwnerOption $option -Confirmed
 if(!$r.Success -or $script:backup -or @($ids|Where-Object {$script:states[$_] -ne 'Disabled'}).Count){throw "Owned recovery failed for $option"}
}
$script:featureParents=@{'Microsoft-Hyper-V-Tools-All'=@('Microsoft-Hyper-V-All');'Containers-DisposableClientVM'=@('VirtualMachinePlatform')}
foreach($id in $script:TGFFeatures.Keys){$script:states[$id]='Disabled'}
$ids=@(Resolve-TGFFeatureSelection -Ids 'Microsoft-Hyper-V-Tools-All')
if(($ids -join ',') -cne 'Microsoft-Hyper-V-All,Microsoft-Hyper-V-Tools-All'){throw 'Hyper-V parent not explicitly selected first'}
if((Get-TGFFeaturePreview -Ids 'Microsoft-Hyper-V-Tools-All')[0].Ready){throw 'Missing Hyper-V parent accepted'}
$r=Invoke-TGFFeatureSelection -Ids $ids -OwnerKey WPFFeatureInstall -OwnerOption 'Microsoft-Hyper-V-Tools-All' -Confirmed
if(!$r.Success -or $script:states['Microsoft-Hyper-V-All'] -ne 'Enabled' -or $script:states['Microsoft-Hyper-V-Tools-All'] -ne 'Enabled'){throw 'Hyper-V parent and tool activation failed'}
$r=Undo-TGFFeatureSelection -OwnedSelection $ids -OwnerKey WPFFeatureInstall -OwnerOption 'Microsoft-Hyper-V-Tools-All' -Confirmed
if(!$r.Success -or $script:backup -or $script:writes[-1] -ne 'undo Microsoft-Hyper-V-All'){throw 'Hyper-V parent recovery order failed'}
foreach($id in $script:TGFFeatures.Keys){$script:states[$id]='Disabled'}
$script:pendingWrites=@()
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:pendingWrites+=@($FeatureName);$script:states[$FeatureName]='EnablePending';return @{RestartNeeded=$true}}
$r=Invoke-TGFFeatureSelection -Ids $ids -OwnerKey WPFFeatureInstall -OwnerOption 'Microsoft-Hyper-V-Tools-All' -Confirmed
if($r.Success -or !$r.RestartNeeded -or !$script:backup -or ($script:pendingWrites -join ',') -cne 'Microsoft-Hyper-V-All' -or $r.Message -notmatch 'Neustart'){throw 'Pending parent did not stop child activation'}
$script:states['Microsoft-Hyper-V-All']='Enabled'
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:pendingWrites+=@($FeatureName);$script:states[$FeatureName]='Enabled';return @{RestartNeeded=$false}}
$resumeToken=Get-TGFFeatureImpactToken -Rows @(Get-TGFFeatureImpactSnapshot -Ids $ids)
$r=Invoke-TGFFeatureSelection -Ids $ids -OwnerKey WPFFeatureInstall -OwnerOption 'Microsoft-Hyper-V-Tools-All' -Continue -ExpectedImpact $resumeToken -Confirmed
if(-not $r.Success -or $script:states['Microsoft-Hyper-V-Tools-All'] -ne 'Enabled' -or -not $script:backup){throw 'Feature activation could not continue after simulated restart'}
$r=Undo-TGFFeatureSelection -OwnedSelection $ids -OwnerKey WPFFeatureInstall -OwnerOption 'Microsoft-Hyper-V-Tools-All' -Confirmed
if(-not $r.Success -or $script:backup){throw 'Continued feature activation could not be undone'}
$script:backup=$null
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) if(-not $NoRestart){throw 'Restart not guarded'};$script:writes.Add($FeatureName);$script:states[$FeatureName]='Enabled';@{RestartNeeded=$false}}
$ids=@(Resolve-TGFFeatureSelection -Ids 'Containers-DisposableClientVM')
if(($ids -join ',') -cne 'VirtualMachinePlatform,Containers-DisposableClientVM'){throw 'Sandbox parent not explicitly included'}
$script:featureParents['Containers-DisposableClientVM']=@('UnapprovedParent');$script:states.UnapprovedParent='Disabled';$rejected=$false
try{$null=Resolve-TGFFeatureSelection -Ids 'Containers-DisposableClientVM'}catch{$rejected=$_.Exception.Message -match 'UnapprovedParent'}
if(!$rejected){throw 'Disabled unapproved parent accepted'}
$script:featureParents=@{}
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) throw 'Mock failed before change'}
$script:states.NetFx3='Disabled';$r=Invoke-TGFFeatureSelection -Ids NetFx3 -OwnerKey WPFFeatureInstall -OwnerOption NetFx3 -Confirmed
if($r.Success -or $script:backup -or $r.Message -notmatch 'Keine Feature-Änderung festgestellt'){throw 'Verified unchanged journal not released'}
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:states[$FeatureName]='EnablePending';throw 'Mock partial change'}
$r=Invoke-TGFFeatureSelection -Ids NetFx3 -OwnerKey WPFFeatureInstall -OwnerOption NetFx3 -Confirmed
if($r.Success -or !$script:backup -or $r.Message -notmatch 'Sicherung bleibt erhalten'){throw 'Pending partial change lost its journal'}
$script:backup=$null
# Simulate a parent enabling a previously disabled child that was not directly selected.
$script:states.NetFx3='Disabled';$script:states.MediaPlayback='Disabled';$script:states.WindowsMediaPlayer='Disabled'
function Get-TGFFeatureImpact {param([string[]]$Ids) if('MediaPlayback' -in $Ids){return @('MediaPlayback','WindowsMediaPlayer')};return @($Ids)}
function Get-TGFFeatureParents {param([string]$Id) if($Id -eq 'WindowsMediaPlayer'){return @('MediaPlayback')};return @()}
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:writes.Add($FeatureName);$script:states[$FeatureName]='Enabled';if($FeatureName -eq 'MediaPlayback'){$script:states.WindowsMediaPlayer='Enabled'};return @{RestartNeeded=$false}}
$impact=@(Get-TGFFeatureImpactPreview -Ids MediaPlayback)
if($impact.Count -ne 1 -or $impact[0].Id -ne 'WindowsMediaPlayer' -or $impact[0].State -ne 'Disabled'){throw 'Implicit child not visible before apply'}
$token=Get-TGFFeatureImpactToken -Rows @(Get-TGFFeatureImpactSnapshot -Ids MediaPlayback)
$script:states.WindowsMediaPlayer='Enabled';$count=$script:writes.Count;$blocked=$false
try{Invoke-TGFFeatureSelection -Ids MediaPlayback -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -ExpectedImpact $token -Confirmed}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count -or $script:backup){throw 'Changed feature impact bypassed preview token'}
$script:states.WindowsMediaPlayer='Disabled'
$r=Invoke-TGFFeatureSelection -Ids MediaPlayback -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
if(-not $r.Success -or $script:states.WindowsMediaPlayer -ne 'Enabled'){throw 'Mock implicit child activation failed'}
$count=$script:writes.Count
$recoveryPreview=Get-TGFFeatureRecoveryPreview -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback
if(-not $recoveryPreview.NeedsImplicitApproval -or $recoveryPreview.UndoInfo -notmatch 'WindowsMediaPlayer' -or $script:writes.Count -ne $count){throw 'Read-only recovery preview did not expose implicit child'}
$confirm=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
if(-not $confirm.NeedsImplicitApproval -or $script:writes.Count -ne $count -or $confirm.Message -notmatch 'WindowsMediaPlayer'){throw 'Implicit children did not require explicit confirmation'}
$stale=Get-TGFFeatureImpactToken -Rows @(foreach($row in (Read-TGFFeatureSnapshot).Impact){[pscustomobject]@{Id=$row.Id;Original=(Read-TGFFeatureState $row.Id)}})
$script:states.WindowsMediaPlayer='Disabled';$blocked=$false
try{& $script:realUndo -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -ApproveImplicit -ExpectedImplicit $confirm.ImplicitToken -ExpectedImpact $stale -Confirmed -Serialized}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count){throw 'Stale undo impact token accepted'}
$script:states.WindowsMediaPlayer='Enabled'
$approval=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
$r=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -ApproveImplicit -ExpectedImplicit $approval.ImplicitToken -Confirmed
if(-not $r.Success -or $script:backup -or $script:states.WindowsMediaPlayer -ne 'Disabled' -or $script:states.MediaPlayback -ne 'Disabled'){throw 'Implicit child recovery failed'}
if($script:writes[-2] -ne 'undo WindowsMediaPlayer' -or $script:writes[-1] -ne 'undo MediaPlayback'){throw 'Implicit child was not removed before parent'}
# Even an explicitly selected item is not owned when it changes only after TGF's DISM call failed.
$script:states.NetFx3='Disabled'
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:states[$FeatureName]='Enabled';throw 'mock interrupted DISM'}
$r=Invoke-TGFFeatureSelection -Ids NetFx3 -OwnerKey WPFFeatureInstall -OwnerOption NetFx3 -Confirmed
if($r.Success -or -not $script:backup){throw 'Ambiguous DISM failure lost snapshot'}
$count=$script:writes.Count;$blocked=$false
try{Undo-TGFFeatureSelection -OwnedSelection @('NetFx3') -OwnerKey WPFFeatureInstall -OwnerOption NetFx3 -Confirmed}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count -or $script:states.NetFx3 -ne 'Enabled'){throw 'Unobserved explicit feature was undone'}
$script:states.NetFx3='Disabled';$r=Undo-TGFFeatureSelection -OwnedSelection @('NetFx3') -OwnerKey WPFFeatureInstall -OwnerOption NetFx3 -Confirmed
if(-not $r.Success -or $script:backup){throw 'Unchanged ambiguous snapshot could not be released'}
# Explicit parent and child may be enabled together by one DISM call; both are separately journaled.
$script:states.MediaPlayback='Disabled';$script:states.WindowsMediaPlayer='Disabled'
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:writes.Add($FeatureName);$script:states[$FeatureName]='Enabled';if($FeatureName -eq 'MediaPlayback'){$script:states.WindowsMediaPlayer='Enabled'};return @{RestartNeeded=$false}}
$r=Invoke-TGFFeatureSelection -Ids @('MediaPlayback','WindowsMediaPlayer') -OwnerKey WPFFeatureInstall -OwnerOption WindowsMediaPlayer -Confirmed
if(-not $r.Success -or @((Read-TGFFeatureSnapshot).OwnedSelected).Count -ne 2){throw 'Explicit auto-enabled child was not journaled'}
$r=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback','WindowsMediaPlayer') -OwnerKey WPFFeatureInstall -OwnerOption WindowsMediaPlayer -Confirmed
if(-not $r.Success -or $script:backup){throw 'Explicit auto-enabled child could not be undone'}
# A child activated later by another actor was not observed during TGF's DISM step.
$script:states.MediaPlayback='Disabled';$script:states.WindowsMediaPlayer='Disabled'
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:writes.Add($FeatureName);$script:states[$FeatureName]='Enabled';return @{RestartNeeded=$false}}
$r=Invoke-TGFFeatureSelection -Ids MediaPlayback -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
if(-not $r.Success){throw 'Foreign activation test setup failed'}
$script:states.WindowsMediaPlayer='Enabled';$count=$script:writes.Count;$blocked=$false
try{Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -ApproveImplicit -Confirmed}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count -or $script:states.WindowsMediaPlayer -ne 'Enabled' -or -not $script:backup){throw 'Later foreign child activation was incorrectly owned'}
$script:states.WindowsMediaPlayer='Disabled'
$r=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
if(-not $r.Success -or $script:backup){throw 'Recovery after foreign child removal failed'}
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:writes.Add($FeatureName);$script:states[$FeatureName]='Enabled';if($FeatureName -eq 'MediaPlayback'){$script:states.WindowsMediaPlayer='Enabled'};return @{RestartNeeded=$false}}
# A child that was already active is not owned and must not be disabled.
$script:states.MediaPlayback='Disabled';$script:states.WindowsMediaPlayer='Enabled'
$r=Invoke-TGFFeatureSelection -Ids MediaPlayback -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
if(-not $r.Success){throw 'Parent activation with pre-existing child failed'}
$script:blockDependents=$true;$count=$script:writes.Count;$blocked=$false
try{Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count -or $script:states.WindowsMediaPlayer -ne 'Enabled'){throw 'Previously active dependent was not protected'}
$script:blockDependents=$false;$script:backup=$null
# Pending implicit child must stop all undo writes until Windows completes reboot.
$script:states.MediaPlayback='Disabled';$script:states.WindowsMediaPlayer='Disabled'
$r=Invoke-TGFFeatureSelection -Ids MediaPlayback -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
$script:states.WindowsMediaPlayer='EnablePending';$count=$script:writes.Count;$blocked=$false
try{Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count -or -not $script:backup){throw 'Pending implicit child was modified'}
$record=$script:backup|ConvertFrom-Json
($record.Impact|Where-Object Id -eq 'WindowsMediaPlayer').Original='Enabled'
$script:backup=$record|ConvertTo-Json -Depth 10 -Compress
$script:states.WindowsMediaPlayer='Enabled';$count=$script:writes.Count;$blocked=$false
try{Invoke-TGFFeatureSelection -Ids @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Continue -Confirmed}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count){throw 'Applied feature journal was incorrectly resumable'}
($record.Impact|Where-Object Id -eq 'WindowsMediaPlayer').Original='Disabled'
$script:backup=$record|ConvertTo-Json -Depth 10 -Compress
$script:states.WindowsMediaPlayer='Enabled'
$approval=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
$r=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -ApproveImplicit -ExpectedImplicit $approval.ImplicitToken -Confirmed
if(-not $r.Success -or $script:backup){throw 'Recovery after simulated restart failed'}
# Simulate reboot required while undoing an implicit child; Apply continuation must remain blocked.
$script:states.MediaPlayback='Disabled';$script:states.WindowsMediaPlayer='Disabled'
$r=Invoke-TGFFeatureSelection -Ids MediaPlayback -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
function Disable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:writes.Add("undo $FeatureName");$script:states[$FeatureName]='DisablePending';return @{RestartNeeded=$true}}
$approval=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
$r=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -ApproveImplicit -ExpectedImplicit $approval.ImplicitToken -Confirmed
if(-not $r.RestartNeeded -or -not $script:backup -or $script:states.MediaPlayback -ne 'Enabled'){throw 'Pending child undo did not stop parent removal'}
$script:states.WindowsMediaPlayer='Disabled';$count=$script:writes.Count;$blocked=$false
try{Invoke-TGFFeatureSelection -Ids @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Continue -Confirmed}catch{$blocked=$true}
if(-not $blocked -or $script:writes.Count -ne $count){throw 'Activation was resumed after undo began'}
function Disable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:writes.Add("undo $FeatureName");$script:states[$FeatureName]='Disabled';return @{RestartNeeded=$false}}
$r=Undo-TGFFeatureSelection -OwnedSelection @('MediaPlayback') -OwnerKey WPFFeatureInstall -OwnerOption MediaPlayback -Confirmed
if(-not $r.Success -or $script:backup -or $script:states.MediaPlayback -ne 'Disabled'){throw 'Undo did not continue after reboot'}
$script:states.NetFx3='DisabledWithPayloadRemoved';$script:onlineArguments=$null
function Get-TGFFeatureImpact {param([string[]]$Ids) return @($Ids)}
function Get-TGFFeatureParents {param([string]$Id) return @()}
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,[switch]$LimitAccess,$Source,$ErrorAction) $script:onlineArguments=@{LimitAccess=[bool]$LimitAccess;Source=$Source};$script:states[$FeatureName]='Enabled';return @{RestartNeeded=$false}}
$preview=Get-TGFFeaturePreview -Ids NetFx3 -Source '[WindowsUpdate]'
if(-not $preview.Ready -or $preview.Message -notmatch 'Windows Update'){throw 'NetFx3 online-source preview missing'}
$r=Invoke-TGFFeatureSelection -Ids NetFx3 -OwnerKey WPFFeatureInstall -OwnerOption NetFx3 -UseWindowsUpdate -Confirmed
if(-not $r.Success -or $script:onlineArguments.LimitAccess -or $script:onlineArguments.Source){throw 'NetFx3 online-source activation failed'}
$r=Undo-TGFFeatureSelection -OwnedSelection @('NetFx3') -OwnerKey WPFFeatureInstall -OwnerOption NetFx3 -Confirmed
if(-not $r.Success -or $script:backup -or $script:states.NetFx3 -ne 'Disabled'){throw 'NetFx3 functional rollback failed'}
& {
 $parent='Microsoft-Hyper-V-All';$child='Microsoft-Hyper-V-Management-Clients'
 $script:states[$parent]='Enabled';$script:states[$child]='Enabled'
 $script:backup=@{Version=1;CreatedAt='mock';Selection=@($parent);OwnerKey='WPFFeatureInstall';OwnerOption=$parent;Phase='Applied';Items=@(@{Id=$parent;Original='Disabled'});OwnedSelected=@($parent);OwnedImplicit=@($child);Impact=@(@{Id=$parent;Original='Disabled'},@{Id=$child;Original='Disabled'})}|ConvertTo-Json -Depth 6
 function Get-TGFFeatureImpact {param($Ids) return @('Microsoft-Hyper-V-All','Microsoft-Hyper-V-Management-Clients')}
 function Disable-WindowsOptionalFeature {
  param([switch]$Online,[string[]]$FeatureName,[switch]$NoRestart,$ErrorAction)
  if(!$NoRestart -or $FeatureName.Count -ne 2 -or 'Microsoft-Hyper-V-All' -notin $FeatureName -or 'Microsoft-Hyper-V-Management-Clients' -notin $FeatureName){throw "Wrong batch $FeatureName"}
  foreach($id in $FeatureName){$script:states[$id]='Disabled'}
  @{RestartNeeded=$false}
 }
 $permit=Get-TGFFeatureRecoveryPreview -OwnedSelection @($parent) -OwnerKey WPFFeatureInstall -OwnerOption $parent
 if(!$permit.NeedsImplicitApproval){throw 'Missing secondary approval'}
 $restored=Undo-TGFFeatureSelection -OwnedSelection @($parent) -OwnerKey WPFFeatureInstall -OwnerOption $parent -Confirmed -ApproveImplicit -ExpectedImplicit $permit.ImplicitToken
 if(!$restored.Success -or $script:backup -or $script:states[$parent] -ne 'Disabled' -or $script:states[$child] -ne 'Disabled'){throw 'Failed Hyper-V batch rollback'}
}
. (Join-Path $PSScriptRoot '..\src\gui\WindowsFeaturesView.ps1')
if(-not (Show-TGFWindowsFeatures -SelfTest).Success){throw 'WPF self-test failed'}
'PASS choices, confirmation, mock activation/undo, dependencies, payload, pending and WPF'
