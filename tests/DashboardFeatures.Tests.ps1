#Requires -Version 5.1
# Offline fixtures; no Windows settings, games, benchmark runs or clipboard writes.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\SocialFeatures.ps1')
. (Join-Path $root 'gui\AchievementView.ps1')
. (Join-Path $root 'gui\OnboardingTour.ps1')
foreach($language in 'de','en'){
 if(!(Show-TGFOnboardingTour -Language $language -SelfTest).Success){throw "Tour navigation failed $language"}
}
$main=[Windows.Controls.TabControl]::new();$sub=[Windows.Controls.TabControl]::new();$tabs=@{}
foreach($name in 'TabDashboard','TabTweaks','TabTools','TabBenchmark'){$tabs[$name]=[Windows.Controls.TabItem]::new();$tabs[$name].Header=$name;[void]$main.Items.Add($tabs[$name])}
foreach($name in 'TabApps','TabNIC'){$tabs[$name]=[Windows.Controls.TabItem]::new();$tabs[$name].Header=$name;[void]$sub.Items.Add($tabs[$name])}
$tabs.TabTools.Content=$sub;$tabs.MainTabControl=$main;$tabs.ToolsSubTabs=$sub;$main.SelectedItem=$tabs.TabTools;$sub.SelectedItem=$tabs.TabNIC
$check=Show-TGFOnboardingTour -Controls $tabs -Language en -SelfTest
if(!$check.Success -or $main.SelectedItem -ne $tabs.TabTools -or $sub.SelectedItem -ne $tabs.TabNIC){throw 'Tour did not restore selected tabs'}
foreach($name in 'TabDashboard','TabTweaks','TabTools','TabBenchmark','TabApps','TabNIC'){if($tabs[$name].Header -cne $name){throw "Tour did not restore header $name"}}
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
$events=@([pscustomobject]@{Version=1;Kind='Network';EvidenceId='net1';Confirmed=$true},[pscustomobject]@{Version=1;Kind='Smart';EvidenceId='no';Confirmed=$false},[pscustomobject]@{Version=1;Kind='Profile';EvidenceId='one';Confirmed=$true},[pscustomobject]@{Version=1;Kind='Profile';EvidenceId='one';Confirmed=$true})
$progress=@(Get-TGFAchievementProgress -JournalEntries $journal -Events $events)
if($progress.Count -ne 6 -or !($progress|Where-Object Id -eq 'nic_optimizer').Unlocked -or ($progress|Where-Object Id -eq 'smart_optimizer').Unlocked -or ($progress|Where-Object Id -eq 'profile_master').Progress -ne 1){throw 'Invalid achievement progress'}
$blocked=$false;try{Add-TGFVerifiedAchievementEvent -Kind Smart -EvidenceId 'fixture'}catch{$blocked=$true};if(!$blocked){throw 'Unconfirmed event accepted'}
if(!(Show-TGFAchievementView -SelfTest).Success){throw 'Achievement view failed'}
function Test-TGFCompleteBenchmark {param($Result) return [bool]$Result.Valid}
$runs=@(1..10|ForEach-Object {[pscustomobject]@{Id=('00000000-0000-0000-0000-'+('{0:d12}' -f $_));SchemaVersion=5;Incomplete=$false;Valid=$true}})
$benchmarkProgress=@(Get-TGFAchievementProgress -BenchmarkResults ($runs+$runs))|Where-Object Id -eq 'benchmark_master'
if(!$benchmarkProgress.Unlocked -or $benchmarkProgress.Progress -ne 10 -or $benchmarkProgress.Points -ne 50){throw 'Benchmark progress or deduplication incorrect'}
$cfg=@{};foreach($key in 'MachineKey','VolumeKey','CPU','GPU','RAM','OSBuild','Architecture','LogicalProcessors','CpuWorkers','TestVolume','Runs','Warmup','SkipGPU','Method','Scoring'){$cfg[$key]='fixture'}
$pair=@{Success=$true;Before=@{Valid=$true;TotalScore=100;ComparisonConfig=$cfg};After=@{Valid=$true;TotalScore=105;ComparisonConfig=$cfg};PercentChange=@{Total=5}}
$bitmap=New-TGFComparisonShareCard $pair -Language en
if($bitmap.PixelWidth -ne 960 -or $bitmap.PixelHeight -ne 540){throw 'Wrong share card dimensions'}
$pair.PercentChange.Total=99;$rejected=$false;try{$null=New-TGFComparisonShareCard $pair}catch{$rejected=$true};if(!$rejected){throw 'False comparison accepted'}
$pair.PercentChange.Total=5;$pair.After.ComparisonConfig=$cfg.Clone();$pair.After.ComparisonConfig.CPU='other';$rejected=$false;try{$null=New-TGFComparisonShareCard $pair}catch{$rejected=$true};if(!$rejected){throw 'Mismatched comparison accepted'}
foreach($file in 'gui\OnboardingTour.ps1','gui\MainWindow.ps1','gui\MainWindow.XAML.ps1','core\SocialFeatures.ps1'){
 $t=$null;$e=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root $file),[ref]$t,[ref]$e);if($e.Count){throw "Parser error $file"}
}
$source=[IO.File]::ReadAllText((Join-Path $root 'gui\MainWindow.ps1'))
foreach($name in 'BtnDashboardTour','BtnDashboardAwards','BtnDashboardShare','Update-TGFDashboardComparison','Set-Clipboard') {if(-not $source.Contains($name)){throw "Missing dashboard path: $name"}}
'PASS six DE/EN steps, confirmed-only achievement fixtures, failed comparison rejection and dashboard wiring parser'
