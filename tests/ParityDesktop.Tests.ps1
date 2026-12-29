#Requires -Version 5.1
# In-memory mocks. No registry, processes or disk mutations.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ParityDesktop.ps1')
$all=@(Get-TGFParityDesktop)
if($all.Count -ne 34 -or @($all.Key|Sort-Object -Unique).Count -ne 34){throw 'Catalogue'}
foreach($item in $all){
 if(!$item.Title -or !$item.Description -or $item.Risk -ne 'Hoch'){throw 'Metadata'}
 if($item.CanUndo -and $item.Key -notin 'WPFTweaksDisableStoreSearch','WPFTweaksLogiBlock'){$opt=if($item.Key -eq 'WPFMultiplaneOverlay'){'Enabled'}else{''};$p=@(Get-TGFParityDesktopPlan $item.Key $opt);if(!$p.Count -or @($p|Where-Object {$_.Path -notmatch '^HK(CU|LM):\\' -and $_.Path -ne 'HKU:\.Default\Control Panel\Keyboard'}).Count){throw 'Invalid target'}}
}
$display=@(Get-TGFParityDesktopPlan 'WPFTweaksDisplay')
if($display.Count -ne 11 -or $display[-1].Kind -ne 'Binary' -or ($display[-1].Value -join ',') -ne '144,18,3,128,16,0,0,0'){throw 'Visual effect mask missing'}
$enabled=@(Get-TGFParityDesktopPlan 'WPFMultiplaneOverlay' 'Enabled');$compatible=@(Get-TGFParityDesktopPlan 'WPFMultiplaneOverlay' 'Disabled (Compatibility)');$disabled=@(Get-TGFParityDesktopPlan 'WPFMultiplaneOverlay' 'Fully Disabled')
if($enabled[0].Exists -or $enabled[1].Exists -or !$compatible[0].Exists -or $compatible[1].Exists -or !$disabled[0].Exists -or !$disabled[1].Exists){throw 'Overlay option mismatch'}
if(@(Get-TGFParityDesktopPlan 'WPFToggleNumLock'|Where-Object Path -like 'HKU:*').Count -ne 1){throw 'Default keyboard target missing'}
foreach($item in Get-TGFParityDesktopData){if($item.toggle){$a=@(Get-TGFParityDesktopPlan $item.key 'Ein');$b=@(Get-TGFParityDesktopPlan $item.key 'Aus');if(!$a.Count -or $a.Count -ne $b.Count){throw "Toggle variants $($item.key)"}}}
$script:Config=@{BackupPath='C:\fixture'};$script:backup=$false;$script:changed=$false;$script:writes=0
function Read-TGFRegistryValue {param($p) @{Exists=$false}}
function Test-TGFRegistryPlan {param($plan) $script:changed}
function Test-Path {param($LiteralPath,$PathType) $script:backup}
function Assert-TGFWriteAccess {}
function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo) $script:writes++;if($Undo){$script:backup=$false;$script:changed=$false}else{$script:backup=$true;$script:changed=$true}}
$id='WPFToggleTaskView'
$r=Invoke-TGFParityDesktop -Key $id -Action Preview
if(!$r.Success -or $r.Changed -or $script:writes -or $r.Message -notmatch 'ShowTaskViewButton'){throw 'Preview'}
$r=Invoke-TGFParityDesktop -Key $id -Action Apply
if($r.Success -or $script:writes){throw 'Confirmation'}
$r=Invoke-TGFParityDesktop -Key $id -Action Apply -Option 'bad' -Confirmed
if($r.Success -or $script:writes){throw 'Option'}
$r=Invoke-TGFParityDesktop -Key 'WPFToggleTaskView;whoami' -Action Apply -Confirmed
if($r.Success -or $script:writes){throw 'Unknown key'}
$r=Invoke-TGFParityDesktop -Key $id -Action Apply -Confirmed
if(!$r.Success -or !$r.Changed -or !$script:backup){throw 'Apply'}
$review=Invoke-TGFParityDesktop -Key $id -Action Preview
if(!$review.HasBackup -or $review.CanApply){throw 'A second application must not replace the first snapshot'}
$r=Invoke-TGFParityDesktop -Key $id -Action Undo -Confirmed
if(!$r.Success -or !$r.Changed -or $script:backup){throw 'Undo'}
$script:changed=$true;$r=Invoke-TGFParityDesktop -Key $id -Action Apply -Confirmed
if(!$r.Success -or $r.Changed -or $script:backup){throw 'Already set'}
$r=Invoke-TGFParityDesktop -Key 'WPFTweaksDisableStoreSearch' -Action Apply -Confirmed
if($r.Success){throw 'Store action ran with no LocalState folder'}
function Get-Process {param($Name,$ErrorAction) [pscustomobject]@{Id=700;SessionId=[Diagnostics.Process]::GetCurrentProcess().SessionId}}
function Stop-Process {param($Id,$ErrorAction) $script:stopped=$Id}
function Start-Process {param($FilePath,$ErrorAction) $script:started=$FilePath}
$script:stopped=0;$script:started=''
$r=Invoke-TGFParityDesktop -Key 'WPFToggleShowExt' -Action RestartExplorer
if($r.Success -or $script:stopped){throw 'Explorer confirmation'}
$r=Invoke-TGFParityDesktop -Key 'WPFToggleShowExt' -Action RestartExplorer -Confirmed
if(!$r.Success -or $script:stopped -ne 700 -or $script:started -ne (Join-Path $env:SystemRoot 'explorer.exe')){throw 'Explorer scoped restart'}
'PASS fixed desktop catalogue, preview, confirmation, unsupported input and simulated apply/undo'
