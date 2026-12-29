#Requires -Version 5.1
# Mock DISM functions and backup. No Windows feature reads or writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\WindowsFeatures.ps1')
if(@(Get-TGFFeatureChoices).Count -ne 16){throw 'Missing allowlisted features'}
$script:states=@{NetFx3='Disabled';MediaPlayback='Disabled';WindowsMediaPlayer='Disabled';'Printing-PrintToPDFServices-Features'='Disabled'}
$script:writes=[Collections.Generic.List[string]]::new();$script:backup=$null
function Read-TGFFeatureState {param($Id) if(-not $script:states.ContainsKey($Id)){throw 'Unavailable'}; $script:states[$Id]}
function Test-Path {param($LiteralPath) return [bool]$script:backup}
function Write-TGFFeatureSnapshot {param($Record) $script:backup=$Record|ConvertTo-Json -Depth 6 -Compress}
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
. (Join-Path $PSScriptRoot '..\src\gui\WindowsFeaturesView.ps1')
if(-not (Show-TGFWindowsFeatures -SelfTest).Success){throw 'WPF self-test failed'}
'PASS choices, confirmation, mock activation/undo, dependencies, payload, pending and WPF'
