#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\VisualPreferences.ps1')
$script:values=@{MenuAnimation=$true;MenuFade=$true;SelectionFade=$true;TooltipAnimation=$true;ComboAnimation=$true;ListSmooth=$false}
$script:backups=@{};$script:fail=$null
function Get-TGFVisualValue {param($Name) return $script:values[$Name]}
function Set-TGFVisualValue {param($Name,[bool]$Value) if($script:fail -eq $Name){throw 'simulated failure'};$script:values[$Name]=$Value}
function Read-TGFVisualBackup {param($Id) if($script:backups.ContainsKey($Id)){return $script:backups[$Id].Clone()};return $null}
function Save-TGFVisualBackup {param($Id,$Values) if($script:backups.ContainsKey($Id)){throw 'overwrite'};$script:backups[$Id]=$Values.Clone()}
function Remove-TGFVisualBackup {param($Id) $script:backups.Remove($Id)}
$id='TGF-VIS-002-VISUAL-EFFECTS';$preview=Invoke-TGFVisualPreference $id Preview
if(-not $preview.Success -or -not $preview.CanApply -or -not $preview.Stamp){throw 'Preview failed'}
$r=Invoke-TGFVisualPreference $id Apply -Confirmed -Stamp 'stale';if($r.Success -or $script:backups.Count){throw 'Stale stamp accepted'}
$r=Invoke-TGFVisualPreference $id Apply -Confirmed -Stamp $preview.Stamp;if(-not $r.Success -or -not $r.Changed -or $script:values.MenuFade -or $script:values.SelectionFade){throw 'Apply failed'}
$overlap=Invoke-TGFVisualPreference 'TGF-UIR-012' Preview;if($overlap.CanApply){throw 'Overlapping backup accepted'}
$undo=Invoke-TGFVisualPreference $id Preview;$r=Invoke-TGFVisualPreference $id Undo -Confirmed -Stamp $undo.Stamp
if(-not $r.Success -or -not $script:values.MenuFade -or -not $script:values.SelectionFade -or $script:backups.Count){throw 'Undo failed'}
$id='TGF-VIS-001-VISUAL-UI';$preview=Invoke-TGFVisualPreference $id Preview;$script:fail='SelectionFade'
$r=Invoke-TGFVisualPreference $id Apply -Confirmed -Stamp $preview.Stamp;if($r.Success -or -not $r.HasBackup -or -not $r.Changed){throw 'Partial failure lost backup'}
$script:fail=$null;$undo=Invoke-TGFVisualPreference $id Preview;$r=Invoke-TGFVisualPreference $id Undo -Confirmed -Stamp $undo.Stamp
if(-not $r.Success -or -not $script:values.MenuAnimation -or -not $script:values.MenuFade -or $script:values.ListSmooth -or $script:backups.Count){throw 'Partial restore failed'}
$preview=Invoke-TGFVisualPreference $id Preview;$r=Invoke-TGFVisualPreference $id Apply -Confirmed -Stamp $preview.Stamp
$script:values.ListSmooth=$true;$undo=Invoke-TGFVisualPreference $id Preview;$r=Invoke-TGFVisualPreference $id Undo -Confirmed -Stamp $undo.Stamp
if($r.Success -or -not $script:backups.ContainsKey($id) -or -not $script:values.ListSmooth){throw 'Foreign setting overwritten'}
'PASS visual SPI mock preview, stale, overlap, partial recovery and foreign change'
