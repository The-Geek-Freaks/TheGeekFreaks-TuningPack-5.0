#Requires -Version 5.1
# Offline fixtures; no Windows settings, games, benchmark runs or clipboard writes.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\SocialFeatures.ps1')
. (Join-Path $root 'gui\OnboardingTour.ps1')
foreach($language in 'de','en'){
 if(!(Show-TGFOnboardingTour -Language $language -SelfTest).Success){throw "Tour navigation failed $language"}
}
foreach($lang in 'de','en') {if(@(Get-TGFOnboardingSteps -Language $lang).Count -ne 6){throw 'Tour step count'}}
if(!(Test-TGFOnboardingAutoStart -MarkerExists $false -SkipModeSelection $false -BeginnerMode $false)){throw 'First start not offered'}
foreach($args in @(@($true,$false,$false),@($false,$true,$false),@($false,$false,$true))){if(Test-TGFOnboardingAutoStart -MarkerExists $args[0] -SkipModeSelection $args[1] -BeginnerMode $args[2]){throw 'Tour unexpectedly starts'}}
$journal=@([pscustomobject]@{Action='Apply';Success=$true;TweakId='TGF-TEST-1'},[pscustomobject]@{Action='Undo';Success=$false;TweakId='TGF-TEST-1'})
$awards=@(Get-TGFVerifiedAchievements -JournalEntries $journal)
if($awards.Count -ne 1 -or $awards[0].Id -cne 'first_apply'){throw 'Unconfirmed undo counted'}
$journal+= [pscustomobject]@{Action='Undo';Success=$true;TweakId='TGF-TEST-1'}
$comparison=@{Success=$true;Before=@{SchemaVersion=5};After=@{SchemaVersion=5}}
$awards=@(Get-TGFVerifiedAchievements -JournalEntries $journal -Comparison $comparison -Language en)
if(($awards.Id -join ',') -cne 'first_apply,first_undo,benchmark_pair'){throw 'Verified achievements missing'}
$comparison.Success=$false
if(@(Get-TGFVerifiedAchievements -Comparison $comparison).Count){throw 'Failed comparison counted'}
foreach($file in 'gui\OnboardingTour.ps1','gui\MainWindow.ps1','gui\MainWindow.XAML.ps1','core\SocialFeatures.ps1'){
 $t=$null;$e=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root $file),[ref]$t,[ref]$e);if($e.Count){throw "Parser error $file"}
}
$source=[IO.File]::ReadAllText((Join-Path $root 'gui\MainWindow.ps1'))
foreach($name in 'BtnDashboardTour','BtnDashboardAwards','BtnDashboardShare','Update-TGFDashboardComparison','Set-Clipboard') {if(-not $source.Contains($name)){throw "Missing dashboard path: $name"}}
'PASS six DE/EN steps, confirmed-only achievement fixtures, failed comparison rejection and dashboard wiring parser'
