#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
$all=@(Get-TGFTweakCatalog)
$new=@($all|Where-Object Id -like 'TGF-50-WINDOWS-*')
if($new.Count -ne 3){throw 'Windows choices missing'}
foreach($t in $new){
 $plan=@(Get-TGFRegistryPlan $t.ApplyCommand)
 if($plan.Count -ne 1 -or $plan[0].Kind -ne 'DWord' -or $plan[0].Value -ne 1 -or $plan[0].Path -notlike 'HKLM:\*'){throw "Invalid plan $($t.Id)"}
 if($t.MinBuild -lt 22000 -or $t.Editions -contains 'Core' -or $t.Editions -notcontains 'Professional' -or $t.UndoCommand -notmatch [regex]::Escape($t.Id) -or -not $t.PolicyTemplate -or -not $t.SourceUrl){throw "Metadata missing $($t.Id)"}
 foreach($other in $all|Where-Object Id -ne $t.Id){foreach($v in @(Get-TGFRegistryPlan $other.ApplyCommand)){if($v.Path -eq $plan[0].Path -and $v.Name -eq $plan[0].Name){throw "Duplicate target $($t.Id) $($other.Id)"}}}
}
$script:CachedOSInfo=@{IsW10=$false;IsW11=$true;IsLTSC=$false;Build=22631;EditionID='Core'}
if(@($new|Where-Object {$_.IsApplicable()}).Count){throw 'Home edition accepted'}
$script:CachedOSInfo.EditionID='Professional'
if(@($new|Where-Object {-not $_.IsApplicable()}).Count){throw 'Pro edition rejected'}
'PASS Windows 11 policy choices, unique targets, restore plans and edition gates'
