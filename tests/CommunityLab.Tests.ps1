$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/core/CommunityLab.ps1')
$cfg=@{CPU='AMD Ryzen';GPU='NVIDIA GeForce';RAM='32 GB';OSBuild='26100';CpuWorkers=8;Runs=3;Warmup=$true;Method='tgf-benchmark-v5-aligned7-sleep300';MachineKey='secret';TestVolume='C:\Users\private'}
$b=@{SchemaVersion=5;Incomplete=$false;ComparisonConfig=$cfg;Scores=@{CPU=100;GPU=200;Disk=300;RAM=400;Latency=500};AppliedTweaks=@('TGF-OK-001','TGF-UNKNOWN-002');Timestamp='private'}
$report=ConvertTo-TGFCommunityReport -Benchmark $b -IncludeTweaks -KnownTweakIds @('TGF-OK-001')
$json=$report | ConvertTo-Json -Depth 8
if($json -match 'secret|private|UNKNOWN' -or $json -notmatch 'TGF-OK-001'){throw 'Sanitization failed'}
$r=$json | ConvertFrom-Json; [void](Test-TGFCommunityReport $r)
$r2=$json | ConvertFrom-Json; $r2.scores.CPU=300; $r2.cpuClass='Intel'; $json2=$r2 | ConvertTo-Json -Depth 8
$result=Import-TGFCommunityReports -JsonTexts @($json,$json,$json2,'{"format":"bad"}')
if($result.Accepted -ne 2 -or $result.Duplicates -ne 1 -or $result.Rejected -ne 1 -or $result.Cohorts.Count -ne 2){throw 'Cohorts or deduplication failed'}
$r3=$json | ConvertFrom-Json; $r3.scores.CPU=300; $result=Import-TGFCommunityReports -JsonTexts @($json,($r3 | ConvertTo-Json -Depth 8)); if($result.Cohorts[0].Medians.CPU -ne 200){throw 'Median failed'}
foreach($key in 'VolumeKey','Architecture','LogicalProcessors','TestVolume','SkipGPU','Scoring'){$cfg[$key]='same'}
$b.Type='Before'; $after=$b.Clone(); $after.Type='After'; $after.Scores=@{CPU=120;GPU=200;Disk=300;RAM=400;Latency=500}
$pair=@(New-TGFCommunityPair -Before $b -After $after)
$imports=Import-TGFCommunityReports -JsonTexts @(($pair[0] | ConvertTo-Json -Depth 8),($pair[1] | ConvertTo-Json -Depth 8))
$effects=@(Get-TGFCommunityPairEffects -Records $imports.Records)
if($effects.Count -ne 1 -or $effects[0].Delta.CPU -ne 20){throw 'Paired comparison failed'}
$after.ComparisonConfig=$cfg.Clone(); $after.ComparisonConfig.MachineKey='different'; $failed=$false; try {[void](New-TGFCommunityPair -Before $b -After $after)}catch{$failed=$true};if(-not $failed){throw 'Mismatched pair accepted'}
if((Get-TGFCommunityClass -Kind CPU -Name 'AMD Ryzen 7 7800X3D') -ne 'AMD Ryzen 7 7000'){throw 'Ryzen family mapping failed'}
if((Get-TGFCommunityClass -Kind GPU -Name 'NVIDIA GeForce RTX 4090') -ne 'NVIDIA RTX 4000'){throw 'RTX family mapping failed'}
$cfg.MachineKey='same'; $b.ComparisonConfig=$cfg; $b.AppliedTweaks=@(); $after.ComparisonConfig=$cfg; $after.AppliedTweaks=@('TGF-OK-001')
$pair=@(New-TGFCommunityPair -Before $b -After $after -IncludeTweaks -KnownTweakIds @('TGF-OK-001')); $imp=Import-TGFCommunityReports -JsonTexts @(($pair[0] | ConvertTo-Json -Depth 8),($pair[1] | ConvertTo-Json -Depth 8)); $te=@(Get-TGFCommunityTweakEffects -Records $imp.Records -KnownTweakIds @('TGF-OK-001'))
if($te.Count -ne 1 -or $te[0].Key -notmatch '^TGF-OK-001\|' -or $te[0].MedianDelta.CPU -ne 20){throw 'Tweak association failed'}
'Community mock tests passed'

# Stable library merge and strict one-change aggregation stay in memory.
$before=$pair[0] | ConvertTo-Json -Depth 8
$afterJson=$pair[1] | ConvertTo-Json -Depth 8
$library=Merge-TGFCommunityLibrary -Existing @() -JsonTexts @($before,$afterJson,$before)
if($library.Records.Count -ne 2 -or $library.Duplicates -ne 1 -or $library.Added -ne 2){throw 'Library dedup failed'}
$library2=Merge-TGFCommunityLibrary -Existing $library.Records -JsonTexts @($before,$afterJson)
if($library2.Added -ne 0 -or $library2.Duplicates -ne 2){throw 'Duplicate import was not idempotent'}
$strict=@(Get-TGFCommunitySingleEffects -Records $library.Records -KnownTweakIds @('TGF-OK-001'))
if($strict.Count -ne 1 -or $strict[0].Count -ne 1 -or $strict[0].Stats.CPU.Median -ne 20 -or $strict[0].Stats.CPU.Min -ne 20 -or $strict[0].SeriesIds.Count -ne 1){throw 'Single effect failed'}
$bad=$afterJson|ConvertFrom-Json;$bad.tweakIds=@('TGF-OK-001','TGF-OTHER-002')
$multi=Import-TGFCommunityReports -JsonTexts @($before,($bad|ConvertTo-Json -Depth 8))
if(@(Get-TGFCommunitySingleEffects -Records $multi.Records -KnownTweakIds @('TGF-OK-001','TGF-OTHER-002')).Count){throw 'Multiple changes accepted'}
$bad=$afterJson|ConvertFrom-Json;$bad.scores.CPU=999
$failed=$false;try{$null=Merge-TGFCommunityLibrary -Existing $library.Records -JsonTexts @(($bad|ConvertTo-Json -Depth 8))}catch{$failed=$true}
if(-not $failed){throw 'Conflicting phase accepted'}
'PASS library dedup, idempotency, single-change aggregation, conflict rejection'
$otherBefore=$before|ConvertFrom-Json
$otherAfter=$afterJson|ConvertFrom-Json
$otherBefore.seriesId='aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';$otherAfter.seriesId=$otherBefore.seriesId
$otherAfter.scores.CPU=90
$more=Import-TGFCommunityReports -JsonTexts @($before,$afterJson,($otherBefore|ConvertTo-Json -Depth 8),($otherAfter|ConvertTo-Json -Depth 8))
$stats=@(Get-TGFCommunitySingleEffects -Records $more.Records -KnownTweakIds @('TGF-OK-001'))
if($stats.Count -ne 1 -or $stats[0].Count -ne 2 -or $stats[0].Stats.CPU.Median -ne 5 -or $stats[0].Stats.CPU.Min -ne -10 -or $stats[0].Stats.CPU.Max -ne 20){throw 'Negative outcomes and spread lost'}
$otherAfter.windowsBuild='26200'
$incompatible=Import-TGFCommunityReports -JsonTexts @(($otherBefore|ConvertTo-Json -Depth 8),($otherAfter|ConvertTo-Json -Depth 8))
if(@(Get-TGFCommunitySingleEffects -Records $incompatible.Records -KnownTweakIds @('TGF-OK-001')).Count){throw 'Different Windows builds paired'}
'PASS negative delta, median spread and build incompatibility'
