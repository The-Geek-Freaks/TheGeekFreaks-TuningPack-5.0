#Requires -Version 5.1
# Only mocks. No Windows policy, service, network or device changes.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\UpdatePolicies.ps1')
$script:fakeKnown=$true;$script:fakeSupported=$true;$script:fakeDomain=$false;$script:fakeCloud=$false;$script:fakeMdm=$false
$script:fakeValues=@{};$script:fakeBackup=$false;$script:calls=0
function Get-TGFUpdateDeviceStatus { [pscustomobject]@{Known=$script:fakeKnown;Supported=$script:fakeSupported;Build=26200;Edition='Professional';Domain=$script:fakeDomain;Cloud=$script:fakeCloud;Mdm=$script:fakeMdm} }
function Read-TGFRegistryValue {param($Target) if($script:fakeValues.ContainsKey($Target.Name)){return @{Path=$Target.Path;Name=$Target.Name;Exists=$true;Value=$script:fakeValues[$Target.Name];Kind='DWord'}};@{Path=$Target.Path;Name=$Target.Name;Exists=$false}}
function Test-Path {param($LiteralPath) $script:fakeBackup}
function Test-TGFUpdateAdmin {$true}
function New-Item {param($ItemType,[switch]$Force,$Path,$ErrorAction)}
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Invoke-TGFRegistryChangeCore {param($Id,$Plan,[switch]$Undo)
 $script:calls++
 if($script:failBeforeBackup){throw 'Cannot acquire snapshot'}
 if($Undo){foreach($target in $Plan){if($script:fakeValues[$target.Name] -ne $target.Value){throw 'Konflikt'}};$script:fakeValues.Clear();$script:fakeBackup=$false}
 else {foreach($target in $Plan){$script:fakeValues[$target.Name]=$target.Value};$script:fakeBackup=$true}
}
$script:hoursTarget=$null
function Save-TGFActiveHoursTarget {param($Start,$End) if($script:hoursTarget){throw 'Exists'};$script:hoursTarget=[pscustomobject]@{Version=1;Start=$Start;End=$End}}
function Get-TGFActiveHoursTarget {if(-not $script:hoursTarget){throw 'Missing'};return $script:hoursTarget}
function Remove-TGFActiveHoursTarget {$script:hoursTarget=$null}
$ids=@(Get-TGFUpdatePresetIds)
if(($ids -join ',') -ne 'WUFeature30,WUFeature90,WUFeature365'){throw 'Preset IDs incorrect'}
$p=Get-TGFUpdatePresetPreview -Id WUFeature30
if(-not $p.Success -or $p.Days -ne 30 -or $p.Plan.Count -ne 2){throw 'Preview failed'}
if($script:calls -or $script:fakeValues.Count){throw 'Preview mutated state'}
foreach($flag in 'fakeDomain','fakeCloud','fakeMdm'){
 Set-Variable -Name $flag -Value $true -Scope Script
 if((Get-TGFUpdatePresetPreview WUFeature30).Success){throw "Managed state accepted: $flag"}
 Set-Variable -Name $flag -Value $false -Scope Script
}
$script:fakeKnown=$false;if((Get-TGFUpdatePresetPreview WUFeature30).Success){throw 'Unknown state accepted'};$script:fakeKnown=$true
$script:fakeSupported=$false;if((Get-TGFUpdatePresetPreview WUFeature30).Success){throw 'Unsupported edition accepted'};$script:fakeSupported=$true
$script:fakeValues.TargetReleaseVersion=1
if((Get-TGFUpdatePresetPreview WUFeature30).Success){throw 'Existing competing feature policy accepted'}
$script:fakeValues.Clear()
$r=Invoke-TGFUpdatePreset WUFeature30
if(-not $r.Success -or $script:calls -ne 1 -or $script:fakeValues.DeferFeatureUpdatesPeriodInDays -ne 30){throw 'Apply mocked behavior failed'}
if((Invoke-TGFUpdatePreset WUFeature90).Success -or $script:calls -ne 1){throw 'Existing policy overwritten'}
$script:fakeValues.DeferFeatureUpdatesPeriodInDays=44
if((Undo-TGFUpdatePreset WUFeature30).Success -or -not $script:fakeBackup){throw 'Foreign change overwritten'}
$script:fakeValues.DeferFeatureUpdatesPeriodInDays=30
if(-not (Undo-TGFUpdatePreset WUFeature30).Success -or $script:fakeValues.Count){throw 'Restore failed'}
if((Get-TGFUpdatePresetPreview 'bad').Success -or (Invoke-TGFUpdatePreset 'bad').Success){throw 'Unknown preset accepted'}
$hours=Get-TGFActiveHoursPreview 16 1
if(-not $hours.Success -or $hours.Plan.Count -ne 3){throw 'Nutzungszeit über Mitternacht fehlgeschlagen'}
if((Get-TGFActiveHoursPreview 1 1).Success -or (Get-TGFActiveHoursPreview 1 20).Success){throw 'Ungültige Nutzungszeit akzeptiert'}
$script:failBeforeBackup=$true
if((Set-TGFActiveHours 16 1).Success -or $script:hoursTarget -or $script:fakeBackup){throw 'Orphan active-hours marker after failed snapshot'}
$script:failBeforeBackup=$false
$h=Set-TGFActiveHours 16 1
if(-not $h.Success -or $script:fakeValues.ActiveHoursStart -ne 16 -or $script:fakeValues.ActiveHoursEnd -ne 1){throw 'Nutzungszeit nicht angewendet'}
if((Get-TGFActiveHoursTarget).Start -ne 16 -or (Get-TGFActiveHoursTarget).End -ne 1){throw 'Ziel nach erneutem Lesen fehlt'}
$script:fakeValues.ActiveHoursEnd=2
if((Undo-TGFActiveHours).Success -or -not $script:hoursTarget){throw 'Fremde Nutzungszeit überschrieben'}
$script:fakeValues.ActiveHoursEnd=1
if(-not (Undo-TGFActiveHours).Success -or $script:hoursTarget){throw 'Nutzungszeit nicht zurückgenommen'}
$script:fakeValues.NoAutoRebootWithLoggedOnUsers=1
if((Get-TGFActiveHoursPreview 8 17).Success){throw 'Konkurrierende Richtlinie akzeptiert'}
$script:fakeValues.Clear()
if((Get-TGFUpdatePresetPreview WUFeature365).Days -ne 365){throw '365-Tage-Profil fehlt'}
$d=Get-TGFDriverUpdatePreview
if(-not $d.Success){throw 'Treiberregel-Vorschau fehlgeschlagen'}
if(-not (Set-TGFDriverUpdateExclusion).Success -or $script:fakeValues.ExcludeWUDriversInQualityUpdate -ne 1){throw 'Treiberregel fehlgeschlagen'}
$script:fakeValues.ExcludeWUDriversInQualityUpdate=3
if((Undo-TGFDriverUpdateExclusion).Success){throw 'Fremde Treiberregel überschrieben'}
$script:fakeValues.ExcludeWUDriversInQualityUpdate=1
if(-not (Undo-TGFDriverUpdateExclusion).Success){throw 'Treiberregel nicht zurückgenommen'}
. (Join-Path $root 'gui\UpdatePoliciesView.ps1')
if(-not (Show-TGFUpdatePolicies -SelfTest).Success){throw 'WPF failed'}
'PASS preview, management and conflict gates, simulated apply/undo, WPF'
