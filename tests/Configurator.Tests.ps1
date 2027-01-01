#Requires -Version 5.1
# Native editor, local metadata and plan contracts. No system changes or application launches.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
. (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'src\core\SetupPlan.ps1')
. (Join-Path $root 'src\core\Configurator.ps1')
. (Join-Path $root 'src\gui\ConfiguratorView.ps1')
if(-not (Show-TGFConfigurator -SelfTest).Success){throw 'Native configurator markup failed'}
foreach($path in 'src/gui/ConfiguratorView.ps1','src/gui/SetupPlanView.ps1','scripts/ToolHost.cs','scripts/AppShell.cs'){
 $view=Get-Content (Join-Path $root $path) -Raw -Encoding UTF8
 if($view -match 'config-builder[.]html|Start-Process.*https?://|Open offline configurator in the browser'){throw "External editor or browser launch $path"}
}
$data=Get-TGFConfiguratorCatalog
$actual=@(Get-TGFTweakCatalog)
if($data.tweaks.Count -ne $actual.Count){throw 'Catalog count mismatch'}
$map=@{};foreach($t in $actual){$map[$t.Id]=$t}
foreach($entry in $data.tweaks){
 if(-not $map.ContainsKey($entry.id)){throw 'Unknown tweak'}
 $t=$map[$entry.id]
 if($entry.en.name -cne $t.Name -or !$entry.en.description -or !$entry.en.reason -or !$entry.en.undo -or (!$entry.selectable -and !$entry.en.omission)){throw "Missing English option $($entry.id)"}
 foreach($key in 'editions','scope','revisionBuilds'){
  if($entry.$key -isnot [array] -or $entry.$key -contains $null -or ($entry.$key -join ',') -cne ($t.$key -join ',')){throw "Inconsistent target filter $key $($entry.id)"}
 }
 if($entry.minWindows11Build -ne $t.MinWindows11Build){throw "Missing Windows 11 minimum $($entry.id)"}
 if($entry.targets -isnot [array]){throw 'Target list must remain an array, even for one value'}
 if($entry.selectable -ne [bool](Test-TGFSetupTweak -Tweak $t)){throw "Policy mismatch $($entry.id)"}
 if($entry.Contains('applyCommand') -or $entry.Contains('undoCommand')){throw 'Raw commands leaked'}
}
$apps=Get-TGFQueueCatalog
if($data.profiles.Count -ne 42 -or @($data.profiles|Where-Object guided).Count -ne 16){throw 'Missing editor presets'}
foreach($p in $data.profiles){
 $definition=Get-TGFProfileDefinition $p.id
 if(($p.tweaks -join ',') -cne ($definition.tweaks -join ',') -or $p.en.name -cne $definition.name -or !$p.en.description){throw "Wrong profile $($p.id)"}
}
foreach($p in $data.appPresets){if(!$p.en.name -or !$p.en.description){throw "Missing English app preset $($p.id)"}}
if($data.apps.Count -ne $apps.Count -or @($data.apps|Where-Object source -eq 'msstore').Count -ne 2){throw 'Package catalog mismatch'}
foreach($a in $data.apps){if(!$apps.ContainsKey($a.id) -or $a.source -cne $apps[$a.id].Source){throw "Wrong package source $($a.id)"}}
if(@($data.apps).Count -lt 50 -or @($data.features).Count -lt 1 -or @($data.appx).Count -lt 1 -or @($data.updates).Count -lt 1){throw 'Components missing'}
$de=New-TGFEditorIndex $data
$en=New-TGFEditorIndex $data -English
if($en.profiles['EasyArchive'].Title -cne 'Archives and media' -or $de.profiles['EasyArchive'].Title -cne 'Archiv und Medien'){throw 'Preset language mismatch'}
if($de.tweaks.Count -ne 1775 -or @($de.tweaks.Values|Where-Object {$_.Data.selectable}).Count -ne 653){throw 'Unexpected selectable catalog'}
$homeTarget=@{Build=19045;Edition='Core'}
$pro=@{Build=26100;Edition='Professional'}
if(-not (Test-TGFEditorTarget $de.tweaks['TGF-52-TYPES'].Data $homeTarget) -or
   (Test-TGFEditorTarget $de.tweaks['TGF-50-APP-CAMERA'].Data $homeTarget) -or
   -not (Test-TGFEditorTarget $de.tweaks['TGF-50-APP-CAMERA'].Data $pro)){throw 'Windows target selection failed'}
$pick=New-TGFEditorSelection
foreach($id in $de.profiles['EasyArchive'].Data.tweaks){$pick.tweaks[$id]=$true}
foreach($id in $de.appPresets['Base'].Data.packages){$pick.packages[$id]=$true}
$pick.updates['WUFeature30']=$true
$pick.features['NetFx3']=$true
$pick.removeApps['Microsoft.BingNews']=$true
$json=ConvertTo-TGFEditorJson 'Test' $de $pick $homeTarget
if($json -cne (ConvertTo-TGFEditorJson 'Test' $en $pick $homeTarget -English)){throw 'Plan differs between languages'}
$parsed=Read-TGFEditorSelection $json $en $homeTarget
if((ConvertTo-TGFEditorJson $parsed.Name $en $parsed.Selection $homeTarget) -cne $json){throw 'Plan lost a choice'}
function Assert-Rejected([scriptblock]$action){
 try{$null=& $action}catch{return}
 throw 'Invalid plan accepted'
}
$pick.tweaks['TGF-50-APP-CAMERA']=$true
Assert-Rejected {ConvertTo-TGFEditorJson 'Test' $en $pick $homeTarget}
$null=ConvertTo-TGFEditorJson 'Test' $en $pick $pro
$pick.tweaks['TGF-EXP-001-EXPLORER-SHELL']=$true
$pick.tweaks['TGF-EXP-008-REGISTRY-EXPLORER']=$true
Assert-Rejected {ConvertTo-TGFEditorJson 'Test' $de $pick $pro}
foreach($invalid in $json.Replace('TGF-52-TYPES','unknown'),$json.Replace('TGF-52-TYPES','TGF-52-COMPRESS'),$json.Replace('TGF-52-TYPES','TGF-PLAY-CURSOR-NOT-FOUND'),$json.Replace('TGF-52-TYPES','TGF-FPS-005'),$json.Replace('"format"','"command"')){
 Assert-Rejected {Read-TGFEditorSelection $invalid $de $homeTarget}
}
foreach($p in $data.profiles){
 $owners=@{}
 foreach($id in $p.tweaks){
  foreach($target in @(Get-TGFTweakTargets $map[$id])){
   if($owners.ContainsKey($target)){throw "Profile $($p.id) repeats a target in $id and $($owners[$target])"}
   $owners[$target]=$id
  }
 }
}
'PASS native editor, EN/DE transfer, all components, platform checks, target conflicts, command-free output and profile uniqueness'
