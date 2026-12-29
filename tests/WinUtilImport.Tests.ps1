$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $PSScriptRoot '..\src\core\SetupPlan.ps1')
. (Join-Path $PSScriptRoot '..\src\core\WinUtilImport.ps1')
$catalog=@(Get-TGFTweakCatalog)
$map=Get-Content (Join-Path $PSScriptRoot '..\src\config\winutil-import.json') -Raw -Encoding UTF8|ConvertFrom-Json
$exact=@($map.entries|Where-Object {$_.status -ceq 'Vollständig'})
if(@($exact|Where-Object kind -eq 'tweak').Count -ne 11 -or @($exact|Where-Object kind -eq 'feature').Count -ne 5){throw 'Mapping changed unexpectedly'}
foreach($entry in $exact){
 $raw=ConvertTo-Json -InputObject @([string]$entry.key) -Compress
 $actual=ConvertFrom-TGFWinUtilPlan -Json $raw -Catalog $catalog
 if($actual.Rows.Count -ne 1 -or $actual.Rows[0].Status -cne 'Vollständig'){throw "Stale mapping $($entry.key)"}
 if($entry.kind -eq 'tweak' -and ($actual.Plan.tweaks.Count -ne 1 -or $actual.Plan.tweaks[0] -ne $entry.id)){throw 'Tweak mismatch'}
 if($entry.kind -eq 'feature' -and $actual.Plan.features.Count -ne $entry.ids.Count){throw 'Feature mismatch'}
 $text=ConvertTo-Json -InputObject $actual.Plan -Depth 9 -Compress
 $null=ConvertFrom-TGFSetupDocument -Text $text
}
$inputJson='["WPFInstall7zip","WPFTweaksHiber","WPFTweaksUnknown","WPFFeatureshyperv"]'
$result=ConvertFrom-TGFWinUtilPlan -Json $inputJson -Catalog $catalog
if($result.Plan.packages -notcontains '7zip.7zip' -or $result.Plan.features -notcontains 'Microsoft-Hyper-V-All' -or @($result.Rows|Where-Object Status -ne 'Vollständig').Count -ne 2){throw 'Partial and unknown handling failed'}
if($result.Plan.tweaks.Count){throw 'Partial action was imported'}
$bad=$false;try{$null=ConvertFrom-TGFWinUtilPlan -Json '{"WPFTweaks":["WPFTweaksHiber"],"command":"evil"}' -Catalog $catalog}catch{$bad=$true};if(!$bad){throw 'Unexpected object fields accepted'}
$bad=$false;try{$null=ConvertFrom-TGFWinUtilPlan -Json '["WPFTweaksHiber; Remove-Item"]' -Catalog $catalog}catch{$bad=$true};if(!$bad){throw 'Command-like key accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\MigrationPlanView.ps1')
if(-not (Show-TGFMigrationPlan -SelfTest).Success){throw 'GUI failed'}
'PASS verified mapping, TGF plan schema, unsupported keys and WPF'
$partialEntries=@($map.entries|Where-Object {$_.partialCandidates.Count -gt 0})
if($partialEntries.Count -lt 8){throw 'Expected verified partial entries'}
$count=0
foreach($entry in $partialEntries){
 $raw=ConvertTo-Json -InputObject @([string]$entry.key) -Compress
 $noConsent=ConvertFrom-TGFWinUtilPlan -Json $raw -Catalog $catalog
 if($noConsent.Plan.tweaks.Count -or $noConsent.PartialOptions.Count -ne $entry.partialCandidates.Count){throw "Partial selection without consent or missing options $($entry.key)"}
 foreach($part in $entry.partialCandidates){
  $token=$entry.key+'|'+$part.id
  $selected=ConvertFrom-TGFWinUtilPlan -Json $raw -Catalog $catalog -PartialChoices @($token)
  if($selected.Plan.tweaks.Count -ne 1 -or $selected.Plan.tweaks[0] -ne $part.id -or $selected.Rows[0].Status -cne 'Teilübernahme'){throw "Partial mismatch $token"}
  $null=ConvertFrom-TGFSetupDocument -Text (ConvertTo-Json -InputObject $selected.Plan -Depth 8 -Compress)
  $count++
 }
}
$bad=$false;try{$null=ConvertFrom-TGFWinUtilPlan -Json '["WPFToggleDarkMode"]' -Catalog $catalog -PartialChoices @('WPFToggleDarkMode|TGF-FPS-001')}catch{$bad=$true};if(!$bad){throw 'Unrelated partial was accepted'}
$nav=ConvertFrom-TGFWinUtilPlan -Json '["WPFPanelFirewall","WPFPanelSound","WPFPanelComputer"]' -Catalog $catalog
if(@($nav.Rows|Where-Object Reason -match 'In TGF:').Count -ne 3 -or $nav.Plan.tweaks.Count){throw 'Guidance missing or panel applied'}
"PASS $($partialEntries.Count) partial source entries and $count explicit isolated candidates; no-consent and navigation"

# WinUtil 26.12.13 documents four presets, exported lists remain unexecuted.
$counts=@{Standard=12;Minimal=4;Advanced=17;AppxDefault=18}
foreach($name in $counts.Keys){
 $preset=@(Get-TGFWinUtilPreset -Name $name)
 if($preset.Count -ne $counts[$name]){throw "Preset members changed $name"}
 $result=ConvertFrom-TGFWinUtilPlan -Json (ConvertTo-Json -InputObject $preset -Compress) -Catalog $catalog
 if($result.Rows.Count -ne $preset.Count -or $result.Plan.removeApps.Count){throw "Preset silently discarded members or removed apps $name"}
}
$legacy='{"Install":[{"winget":"Git.Git","choco":"git"},{"winget":"Unknown.Retired","choco":"old"}],"WPFTweaks":["WPFTweaksConsumerFeatures"],"WPFInstall":["WPFInstallGit","WPFInstallRetired"]}'
$result=ConvertFrom-TGFWinUtilPlan -Json $legacy -Catalog $catalog
if($result.Plan.packages -notcontains 'Git.Git' -or @($result.Rows|Where-Object Id -eq 'WPFInstallRetired'|Where-Object Status -eq 'Ungeprüft').Count -ne 1 -or @($result.Rows|Where-Object Id -eq 'Legacy-App: Unknown.Retired'|Where-Object Status -eq 'Ungeprüft').Count -ne 1){throw 'Legacy import lost known or unknown packages'}
if(@($result.Plan.packages|Where-Object {$_ -eq 'Git.Git'}).Count -ne 1){throw 'Legacy duplicate package exported twice'}
$legacyBad=$false;try{$null=ConvertFrom-TGFWinUtilPlan -Json '{"Install":[{"winget":"Git.Git","command":"evil"}]}' -Catalog $catalog}catch{$legacyBad=$true};if(!$legacyBad){throw 'Legacy command accepted'}
$toggle=ConvertFrom-TGFWinUtilPlan -Json '["WPFToggleDarkMode"]' -Catalog $catalog
if($toggle.Plan.tweaks.Count -or @($toggle.PartialOptions|Where-Object Token -eq 'WPFToggleDarkMode|TGF-VIS-016').Count -ne 1){throw 'Toggle direction not reviewed'}
$yes=ConvertFrom-TGFWinUtilPlan -Json '["WPFToggleDarkMode"]' -Catalog $catalog -PartialChoices @('WPFToggleDarkMode|TGF-VIS-016')
if($yes.Plan.tweaks -notcontains 'TGF-VIS-016'){throw 'Confirmed dark mode missing'}
$no=ConvertFrom-TGFWinUtilPlan -Json '["WPFAppxMicrosoft_WindowsFeedbackHub"]' -Catalog $catalog
if($no.Plan.removeApps.Count -or $no.PartialOptions.Count -ne 1){throw 'App removal applied without consent'}
$chosen=$no.PartialOptions[0].Token
$yes=ConvertFrom-TGFWinUtilPlan -Json '["WPFAppxMicrosoft_WindowsFeedbackHub"]' -Catalog $catalog -PartialChoices @($chosen)
if($yes.Plan.removeApps.Count -ne 1 -or $yes.Plan.removeApps[0] -ne 'Microsoft.WindowsFeedbackHub'){throw 'Explicit AppX selection missing'}
$null=ConvertFrom-TGFSetupDocument -Text (ConvertTo-Json -InputObject $yes.Plan -Depth 8 -Compress)
# WinUtil legacy PS 5.1 Out-File writes UTF-16LE BOM. Reader detects BOM before parsing.
$legacyBytes=[Text.Encoding]::Unicode.GetPreamble()+[Text.Encoding]::Unicode.GetBytes($legacy)
$stream=[IO.MemoryStream]::new($legacyBytes);$reader=[IO.StreamReader]::new($stream,[Text.UTF8Encoding]::new($false,$true),$true)
try{$decoded=$reader.ReadToEnd()}finally{$reader.Dispose()}
if($decoded -cne $legacy){throw 'UTF-16LE BOM detection failed'}
'PASS official presets, legacy Install, safe toggle direction, opt-in AppX and UTF-16LE'

# New mappings remain opt-in, current-account removal only.
foreach($case in @(
 @('WPFAppxClipchamp_Clipchamp','Clipchamp.Clipchamp'),
 @('WPFAppxMSTeams','MSTeams'),
 @('WPFAppxMicrosoftCorporationII_QuickAssist','MicrosoftCorporationII.QuickAssist'),
 @('WPFAppxMicrosoft_Copilot','Microsoft.Copilot'),
 @('WPFAppxMicrosoft_XboxSpeechToTextOverlay','Microsoft.XboxSpeechToTextOverlay')
)){
 $key=$case[0];$id=$case[1];$raw=ConvertTo-Json -InputObject @($key) -Compress
 $empty=ConvertFrom-TGFWinUtilPlan -Json $raw -Catalog $catalog
 if($empty.Plan.removeApps.Count -or $empty.PartialOptions.Count -ne 1){throw "Missing opt-in $key"}
 $confirm=ConvertFrom-TGFWinUtilPlan -Json $raw -Catalog $catalog -PartialChoices @($empty.PartialOptions[0].Token)
 if($confirm.Plan.removeApps.Count -ne 1 -or $confirm.Plan.removeApps[0] -cne $id){throw "Wrong optional app $key"}
 $null=ConvertFrom-TGFSetupDocument -Text (ConvertTo-Json -InputObject $confirm.Plan -Depth 8 -Compress)
}
foreach($key in 'WPFAppxMicrosoft_BingSearch','WPFAppxMicrosoft_StartExperiencesApp','WPFAppxMicrosoft_XboxIdentityProvider','WPFAppxMicrosoft_Xbox_TCUI','WPFAppxMicrosoft_WindowsCrossDevice'){
 $r=ConvertFrom-TGFWinUtilPlan -Json (ConvertTo-Json -InputObject @($key) -Compress) -Catalog $catalog
 if($r.Plan.removeApps.Count -or $r.PartialOptions.Count -or $r.Rows[0].Reason -notmatch 'keine automatische Entfernung'){throw "Sensitive app was mapped $key"}
}
'PASS five opt-in mappings and five sensitive package guidance cases'
