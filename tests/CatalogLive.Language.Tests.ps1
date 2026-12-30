#Requires -Version 5.1
# Offline language checks; no tweaks, profile actions, or user data changes.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
$old=[TgfLanguage]::Code
try {
 $map=Get-Content -LiteralPath (Join-Path $root 'src\i18n\catalog-live.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
 [TgfLanguage]::Override('en')
 foreach($p in $map.PSObject.Properties){if([TgfLanguage]::Text($p.Name) -cne $p.Value){throw "Missing English mapping: $($p.Name)"}}
 $extra=Get-Content -LiteralPath (Join-Path $root 'src\i18n\extra-ui.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
 foreach($p in $extra.PSObject.Properties){if([TgfLanguage]::Text($p.Name) -cne $p.Value){throw "Missing English dynamic template: $($p.Name)"}}
 $profileName='C:\Temp\{profile}'
 if(([TgfLanguage]::Text('Profil gespeichert · {0}') -f $profileName) -cne 'Profile saved · C:\Temp\{profile}'){throw 'Profile name modified during translation'}
 $template=[TgfLanguage]::Text('{0} angewendet, {1} Fehler, {2} übersprungen')
 $value='C:\Temp\{literal}'
 if(($template -f $value,2,3) -cne 'C:\Temp\{literal} applied, 2 errors, 3 skipped'){throw 'Dynamic value changed'}
 & {
  . (Join-Path $root 'src\core\Planner.ps1')
  function Assert-TGFWriteAccess {}
  function Get-TGFTweakCatalog { [pscustomobject]@{Id='TGF-MOCK'} }
  function Get-TGFAppliedTweaks { @() }
  function Get-TGFRecoveryIds { @() }
  function Get-TGFActiveTargets {param($Catalog,$ActiveIds) @{}}
  function Get-TGFSystemCompatibility { @{Success=$true} }
  function Get-TGFPlanRows {param($TargetOwners,$Catalog,$Compatibility,$ActiveIds,$Language) $script:capturedPlannerLanguage=$Language;[pscustomobject]@{Id='TGF-MOCK'}}
  function Resolve-TGFSelection {param($Ids,$Rows,[switch]$Undo) $Rows}
  function Confirm-TGFPlan {param($Action,$Plan,[switch]$Undo) $false}
  if((Invoke-TGFReviewedSelection -Ids @('TGF-MOCK')) -ne 4 -or $script:capturedPlannerLanguage -cne 'en'){throw 'Reviewed selection did not request English planning'}
 }
 & {
  . (Join-Path $root 'src\core\Planner.ps1')
  function Get-TGFServicePlan {param($Command) $null}
  function Get-TGFRegistryPlan {param($Command) @()}
  function Get-TGFTaskTargetPlan {param($Command) $null}
  function Get-TGFPowerTargetPlan {param($Command) $null}
  function Test-TGFTweakCompatibility {param($TweakId,$CompatibilityResult) @{Safe=$true;Reasons=@()}}
  $mock=[pscustomobject]@{Id='TGF-MOCK';Name='English name';NameDE='Deutscher Name';Description='English description';DescriptionDE='Deutsche Beschreibung';ApplyCommand='mock';Risk='Safe';Recommendation='Recommended';Category='test';Tags=@();RequiresReboot=$false;Quality=[pscustomobject]@{Blocked=$false;Label='';Reason='';CanonicalId='TGF-MOCK';Siblings=@()}}
  $mock|Add-Member ScriptMethod IsApplicable { $true }
  $en=@(Get-TGFPlanRows -Catalog @($mock) -Compatibility @{Success=$true} -ActiveIds @() -TargetOwners @{})
  $de=@(Get-TGFPlanRows -Catalog @($mock) -Compatibility @{Success=$true} -ActiveIds @() -TargetOwners @{} -Language de)
  if($en[0].Name -cne 'English name' -or $de[0].Name -cne 'Deutscher Name'){throw 'Planner language default or explicit override incorrect'}
 }
 [TgfLanguage]::Override('de')
 if([TgfLanguage]::Text('Ohne Sicherung') -cne 'Ohne Sicherung'){throw 'German text changed'}
 foreach($name in 'MainWindow.ps1','MainWindow.TabHandlers.ps1','StartCenter.ps1'){
  $tokens=$null;$errors=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root "src\gui\$name"),[ref]$tokens,[ref]$errors)
  if($errors.Count){throw "Parser error: $name"}
 }
 'PASS live catalog translations, German fallback, dynamic values, and GUI parsers'
}finally{[TgfLanguage]::Override($old)}
