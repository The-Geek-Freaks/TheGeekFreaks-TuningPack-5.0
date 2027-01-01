#Requires -Version 5.1
# No host registry, startup or service state is touched by these tests.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'core\ReviewLab.ps1')
$rows=@(Get-TGFReviewEntries)
$blocked=@(Get-TGFTweakCatalog|Where-Object {$_.Quality.Blocked})
if($rows.Count -ne 65 -or (Compare-Object @($rows.Id) @($blocked.Id))){throw 'Review must account for every blocked command'}
if(@($rows|Where-Object CanUndo).Count -ne 58){throw 'Unexpected number of alternative actions'}
foreach($entry in $rows){
 if(!$entry.Description -or !$entry.Reason -or !$entry.Group -or !$entry.Title -or $entry.Options.Count -ne @($entry.Options|Sort-Object -Unique).Count){throw "Missing review data $($entry.Id)"}
 $r=Invoke-TGFReviewAction $entry.Id -Action Apply
 if($r.Success -or $r.Changed){throw 'Unconfirmed operation'}
 if((Invoke-TGFReviewAction $entry.Id -Option 'foreign').Success){throw 'Unknown option accepted'}
}
if((Invoke-TGFReviewAction 'TGF-DOES-NOT-EXIST').Success){throw 'Unknown id accepted'}
& {
 function Test-TGFReviewEnvironment {}
 function Invoke-TGFSerialized {param($Operation) & $Operation}
 function Assert-TGFWriteAccess {}
 function Get-ChildItem {param($LiteralPath,$Filter,[switch]$File,$ErrorAction) @()}
 function New-Item {param($ItemType,$Path,[switch]$Force,$ErrorAction)}
 function Test-Path {param($LiteralPath,$PathType) if($PathType -eq 'Container'){return $true};return $script:mockSaved}
 function Read-TGFRegistryValue {param($target) @{Exists=$true;Kind='DWord';Value=$script:mockValue}}
 function Invoke-TGFRegistryChangeCore {
  param($Id,$Plan,[switch]$Undo)
  if($Id -cne 'TGF-REVIEW-RESERVE-10' -or $Plan.Count -ne 1 -or $Plan[0].Name -cne 'SystemResponsiveness' -or $Plan[0].Value -ne 10){throw 'Unexpected registry target'}
  $script:mockWrites++
  $script:mockValue=if($Undo){20}else{10}
  $script:mockSaved=!$Undo
 }
 $script:mockWrites=0;$script:mockValue=20;$script:mockSaved=$false
 $id='TGF-FPS-089'
 $view=Invoke-TGFReviewAction $id
 if(!$view.CanApply -or $view.HasBackup -or $script:mockWrites){throw "Preview: $($view.Message)"}
 $script:mockValue=30
 $stale=Invoke-TGFReviewAction $id -Action Apply -Stamp $view.Stamp -Confirmed
 if($stale.Success -or $script:mockWrites){throw 'Intervening edit accepted'}
 $script:mockValue=20
 foreach($other in @(@{Id='TGF-LAB-010'},@{Id=$id;Option='30 % Reserve'})){
  if((Invoke-TGFReviewAction @other -Action Apply -Stamp $view.Stamp -Confirmed).Success -or $script:mockWrites){throw 'Cross-target stamp accepted'}
 }
 $r=Invoke-TGFReviewAction $id -Action Apply -Stamp $view.Stamp -Confirmed
 $p=Invoke-TGFReviewAction $id
 if(!$r.Success -or !$p.HasBackup -or $p.CanApply -or $script:mockValue -ne 10){throw "Apply: $($r.Message)"}
 $u=Invoke-TGFReviewAction $id -Action Undo -Stamp $p.Stamp -Confirmed
 if(!$u.Success -or $script:mockWrites -ne 2 -or $script:mockSaved -or $script:mockValue -ne 20){throw 'Rollback failed'}
}
& {
 $script:mockStart='Disabled';$script:serviceWrites=0;$script:cleared=$false
 function Read-TGFServiceRecord {param($Plan) [pscustomobject]@{State='Stopped';StartMode=$script:mockStart;Name=$Plan.Name}}
 function Read-TGFServiceSnapshot {param($file) [pscustomobject]@{Id='TGF-REVIEW-WdiServiceHost';Name='WdiServiceHost';AppliedType='Disabled';StartMode='Manual';Running=$false}}
 function Set-Service {param($Name,$StartupType,$ErrorAction) $script:serviceWrites++;$script:mockStart=$StartupType}
 function Test-TGFReviewEnvironment {}
 function Clear-TGFServiceSnapshot {param($file) $script:cleared=$true}
 function Invoke-TGFSerialized {param($Operation) & $Operation}
 function Assert-TGFWriteAccess {}
 $id='TGF-FPSE-034'
 $p=Invoke-TGFReviewAction $id
 if(!$p.HasBackup){throw 'Service fixture missing'}
 $script:mockStart='Auto'
 $fresh=Invoke-TGFReviewAction $id
 $bad=Invoke-TGFReviewAction $id -Action Undo -Stamp $p.Stamp -Confirmed
 if($fresh.Success -or $bad.Success -or $script:serviceWrites -or $script:cleared -or $script:mockStart -ne 'Auto'){throw 'External automatic startup overwritten'}
 $script:mockStart='Manual'
 $done=Invoke-TGFReviewAction $id -Action Undo -Stamp (Invoke-TGFReviewAction $id).Stamp -Confirmed
 if(!$done.Success -or $done.Changed -or !$script:cleared -or $script:serviceWrites){throw 'Redundant service write'}
}
& {
 function Test-TGFReviewEnvironment {}
 function Invoke-TGFSerialized {param($Operation) & $Operation}
 function Get-ChildItem {param($LiteralPath,$Filter,[switch]$File,$ErrorAction) @()}
 function Test-Path {param($LiteralPath,$PathType) $false}
 function Read-TGFRegistryValue {param($Target) if($Target.Name -eq 'Scheduling Category'){return @{Exists=$true;Value=$script:category;Kind='String'}};return @{Exists=$true;Value=2;Kind='DWord'}}
 $script:category='High'
 if((Invoke-TGFReviewAction TGF-FPS-092).CanApply){throw 'High priority category accepted'}
 $script:category='Medium'
 $p=Invoke-TGFReviewAction TGF-FPS-092 -Option 'Aufgabenpriorität 5'
 if(!$p.CanApply -or $p.Message -notmatch 'Priority'){throw 'Supported task priority missing'}
 if((Invoke-TGFReviewAction TGF-FPS-092 -Path 'C:\fixture.exe').Success){throw 'Unrelated path allowed'}
}
# Invoke the actual dispatcher to catch a detached PowerShell closure that lost the module helpers.
& {
 function Read-TGFRegistryValue {param($Target) @{Exists=$false}}
 function Get-ItemProperty {param($LiteralPath,$Name,$ErrorAction) [pscustomobject]@{CurrentBuildNumber='26100'}}
 function Test-Path {param($LiteralPath,$PathType) $false}
 $r=Invoke-TGFReviewAction TGF-DX-003
 if(!$r.Success -or !$r.CanApply -or !$r.Stamp){throw "Graphics preview: $($r.Message)"}
}
. (Join-Path $root 'gui\ReviewLabView.ps1')
$ui=Show-TGFReviewLab -InitialId TGF-FPS-089 -SelfTest
if(!$ui.Success -or $ui.Entries -ne 65){throw 'Review UI'}
'PASS 65 blocked IDs, 58 targeted alternatives, isolated preview/consent/undo and UI'

# Read-only diagnosis: adapter inventory must not be presented as BAR or WARP proof.
function Get-CimInstance { param($ClassName,$Namespace,$ErrorAction) if($ClassName -eq 'Win32_VideoController') { [pscustomobject]@{Name='Fixture GPU';DriverVersion='1.2';Status='OK'} } else { @() } }
$bar=Get-TGFReviewDiagnosis ([pscustomobject]@{Id='TGF-BIOS-005';Group='Hardware'})
if($bar -notmatch 'Fixture GPU' -or $bar -notmatch 'Status wird hier nicht erkannt'){throw 'BAR diagnosis claims or loses evidence'}
$warp=Get-TGFReviewDiagnosis ([pscustomobject]@{Id='TGF-DX-002';Group='Grafik'})
if($warp -notmatch 'kein GPU-Leistungswert'){throw 'WARP diagnosis lacks software test limitation'}
$thermal=Get-TGFReviewDiagnosis ([pscustomobject]@{Id='TGF-BIOS-013';Group='Hardware'})
if($thermal -notmatch 'Keine lesbare ACPI' -or $thermal -notmatch 'Hardwareherstellers'){throw 'Empty ACPI diagnosis lacks next step'}
'PASS isolated diagnosis and limitations'
