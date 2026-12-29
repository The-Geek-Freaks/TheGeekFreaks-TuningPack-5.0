# Isolated mocks only. No launcher files, registry, profiles or games touched.
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/core/GameCenter.ps1')
function Test-Path { param($LiteralPath) return $true }
function Get-ChildItem { param($LiteralPath,$Filter,[switch]$File,$ErrorAction) if($Filter -eq 'appmanifest_*.acf'){[pscustomobject]@{FullName='manifest'; Name='manifest'}} elseif($Filter -eq '*.item'){[pscustomobject]@{FullName='item'; Name='item'}} }
function Get-Content { param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) if($LiteralPath -eq 'manifest'){'"appid" "42" "name" "Steam Game" "installdir" "Example"'} elseif($LiteralPath -eq 'item'){'{"DisplayName":"Epic Game","AppName":"abc","InstallLocation":"C:\\Games\\Epic","LaunchExecutable":"Game.exe"}'} }
$games=@(Get-TGFGameInventory -SteamLibraries @('C:\FakeSteam') -EpicManifestDirectory 'C:\FakeEpic')
if($games.Count -ne 2 -or @($games | Where-Object Source -eq 'Steam').Count -ne 1 -or @($games | Where-Object Source -eq 'Epic').Count -ne 1){throw 'Game inventory mock failed'}
$a=Get-TGFGameFpsAdvice -RefreshHz 144 -SustainedFps 90
if($a.SuggestedCap -ne 90){throw 'FPS advice failed'}
# Recovery runs against a fake process object, never a Windows process.
$script:fakeGame=[pscustomobject]@{StartTime=[datetime]::SpecifyKind([datetime]'2026-01-01', [DateTimeKind]::Utc);MainModule=[pscustomobject]@{FileName='C:\Fake\game.exe'};PriorityClass=[Diagnostics.ProcessPriorityClass]::AboveNormal}
$script:fakeGame | Add-Member ScriptMethod Refresh { }
$script:fakeGame | Add-Member ScriptMethod Dispose { }
$script:mockRecord=@{Pid=25; GuardianId=26; GuardianStartTicks=0; StartTicks=$script:fakeGame.StartTime.Ticks; Path='C:\Fake\game.exe'; Priority='Normal'} | ConvertTo-Json -Compress
$script:removed=$false
function Get-Content { param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) return $script:mockRecord }
function Get-Process { param($Id,$ErrorAction) if($Id -eq 25){return $script:fakeGame} }
function Remove-Item { param($LiteralPath,$ErrorAction) $script:removed=$true }
Restore-TGFGameBoost -RecoveryFile 'C:\Fake\priority-25.json'
if(-not $script:removed -or $script:fakeGame.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::Normal){throw 'Mock recovery failed'}
function Get-ChildItem { param($LiteralPath,$ErrorAction) if($LiteralPath -like '*Ubisoft*'){[pscustomobject]@{PSPath='fake-ubisoft';PSChildName='123'}} elseif($LiteralPath -like '*Uninstall*'){[pscustomobject]@{PSPath='fake-ea';PSChildName='ea-123'}} }
function Get-ItemProperty { param($LiteralPath,$ErrorAction) switch -Wildcard ($LiteralPath) { 'fake-ubisoft' { @{InstallDir='C:\Fake\Ubisoft'} } 'fake-ea' { @{DisplayName='EA Test';InstallLocation='C:\Fake\EA';Publisher='Electronic Arts'} } '*UPlay Install*' { @{DisplayName='Ubisoft Test'} } } }
function Get-Command { param($Name,$ErrorAction) if($Name -eq 'Get-AppxPackage'){return $true} }
function Get-AppxPackage { param($ErrorAction) [pscustomobject]@{Name='Xbox Test';InstallLocation='C:\Fake\Xbox';PackageFamilyName='xbox-test'} }
$additional=@(Get-TGFAdditionalGameInventory)
foreach($source in 'EA','Ubisoft','Xbox / Microsoft Store'){if(@($additional | Where-Object Source -eq $source).Count -ne 1){throw "Missing mocked $source entry"}}
if((New-TGFGameGpuValue -Current 'SwapEffectUpgradeEnable=1;GpuPreference=1;Other=3;' -Preference HighPerformance) -ne 'SwapEffectUpgradeEnable=1;GpuPreference=2;Other=3;'){throw 'GPU fields not preserved'}
if((New-TGFGameGpuValue -Current 'Other=3;' -Preference PowerSaving) -ne 'Other=3;GpuPreference=1;'){throw 'GPU append failed'}
$threw=$false; try {[void](New-TGFGameGpuValue -Current 'GpuPreference=1;GpuPreference=2;' -Preference PowerSaving)} catch {$threw=$true}; if(-not $threw){throw 'Duplicate GPU preferences accepted'}
# Restoration must preserve an independent change to the priority.
$script:fakeGame.PriorityClass=[Diagnostics.ProcessPriorityClass]::BelowNormal; $script:removed=$false
Restore-TGFGameBoost -RecoveryFile 'C:\Fake\priority-25.json'
if(-not $script:removed -or $script:fakeGame.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::BelowNormal){throw 'External priority change was overwritten'}
$current=@([pscustomobject]@{Id=1;Key='1:111'},[pscustomobject]@{Id=2;Key='2:222'})
$new=@(Get-TGFNewGameProcesses -Current $current -Existing @('1:111'))
if($new.Count -ne 1 -or $new[0].Id -ne 2){throw 'New process filtering failed'}
$guardian=Microsoft.PowerShell.Management\Get-Content (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/core/GameGuardian.ps1') -Raw
if($guardian -notmatch 'Restore-TGFGameProcessSettings' -or $guardian -notmatch 'WaitOne'){throw 'Guardian restoration/cancellation guard missing'}
# Session and exact executable checks use only fake process objects.
function Get-Process { param($Id,$Name,$ErrorAction)
    if($Id -eq $PID){return [pscustomobject]@{SessionId=4}}
    foreach($data in @(@{Id=1;SessionId=4;Path='C:\Games\game.exe'},@{Id=2;SessionId=5;Path='C:\Games\game.exe'},@{Id=3;SessionId=4;Path='D:\Other\game.exe'})) {
        $fake=[pscustomobject]@{Id=$data.Id;SessionId=$data.SessionId;MainModule=[pscustomobject]@{FileName=$data.Path};StartTime=[datetime]::SpecifyKind([datetime]'2026-01-01',[DateTimeKind]::Utc)}
        $fake | Add-Member ScriptMethod Dispose { }; $fake
    }
}
$found=@(Get-TGFGameSessionProcesses -ExePath 'C:\Games\game.exe')
if($found.Count -ne 1 -or $found[0].Id -ne 1){throw 'Exact executable or session filter failed'}
$budget=Get-TGFFrameBudget -RefreshHz 144 -SustainedFps 100 -TargetFps 120
if([math]::Abs($budget.FrameMs-8.3333333333) -gt .001 -or $budget.Divisors[1].Fps -ne 72 -or $budget.Warnings.Count -lt 2){throw 'Frame budget calculations failed'}
$vrr=Get-TGFFrameBudget -RefreshHz 144 -SustainedFps 200 -TargetFps 140 -VrrConfirmed
if($vrr.VrrCap -ne 139 -or -not $vrr.VrrConfirmed){throw 'VRR ceiling failed'}
$vrr=Get-TGFFrameBudget -RefreshHz 144 -SustainedFps 100 -TargetFps 90 -VrrConfirmed -ReservePercent 5
if($vrr.VrrCap -ne 100){throw 'Sustained FPS cap failed'}
$vrr=Get-TGFFrameBudget -RefreshHz 144 -SustainedFps 200 -TargetFps 140
if($null -ne $vrr.VrrCap){throw 'Unconfirmed VRR must not propose a limit'}
foreach($value in 0,26,[double]::NaN){$bad=$false;try{$null=Get-TGFFrameBudget -RefreshHz 144 -SustainedFps 100 -TargetFps 90 -VrrConfirmed -ReservePercent $value}catch{$bad=$true};if(-not $bad){throw 'Invalid reserve accepted'}}
$fraction=Get-TGFFrameBudget -RefreshHz 59.94 -SustainedFps 60 -TargetFps 30
if($fraction.Divisors[1].Fps -ne 29.97){throw 'Fractional monitor rate lost'}
$invalid=$false;try{[void](Get-TGFFrameBudget -RefreshHz 144 -SustainedFps 120 -TargetFps 0)}catch{$invalid=$true};if(-not $invalid){throw 'Zero FPS accepted'}
$choices=@(Get-TGFGameDisplayChoices -Snapshots @([pscustomobject]@{SourceName='DISPLAY1';Current='1920 × 1080 · 144 Hz · 32 Bit'},[pscustomobject]@{SourceName='DISPLAY2';Current=$null}))
if($choices.Count -ne 1 -or $choices[0].Hz -ne 144){throw 'Display mode conversion failed'}
# Simulated dual-threaded cores. Respect pre-existing restrictions.
$sets=@([pscustomobject]@{Group=0;Core=0;Logical=0},[pscustomobject]@{Group=0;Core=0;Logical=1},[pscustomobject]@{Group=0;Core=1;Logical=2},[pscustomobject]@{Group=0;Core=1;Logical=3})
if((Get-TGFPhysicalCoreMask -CpuSets $sets -AllowedMask 15) -ne 5 -or (Get-TGFPhysicalCoreMask -CpuSets $sets -AllowedMask 14) -ne 6){throw 'Physical core selection did not respect existing affinity'}
$threw=$false;try{[void](Get-TGFPhysicalCoreMask -CpuSets @($sets + [pscustomobject]@{Group=1;Core=0;Logical=0}) -AllowedMask 15)}catch{$threw=$true};if(-not $threw){throw 'Multiple groups accepted'}
$fake=[pscustomobject]@{PriorityClass=[Diagnostics.ProcessPriorityClass]::Normal;ProcessorAffinity=[IntPtr]5};$fake | Add-Member ScriptMethod Refresh { }
$rec=[pscustomobject]@{PriorityBoost=$false;PhysicalCores=$true;OriginalAffinity='15';TargetAffinity='5'}
Restore-TGFGameProcessSettings -Process $fake -Record $rec
if($fake.ProcessorAffinity.ToInt64() -ne 15){throw 'Affinity restore failed'}
$fake.ProcessorAffinity=[IntPtr]2;Restore-TGFGameProcessSettings -Process $fake -Record $rec
if($fake.ProcessorAffinity.ToInt64() -ne 2){throw 'External affinity change overwritten'}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) '[{"Name":"One"},{"Name":"Two"}]'}
$profiles=@(Get-TGFGameProfileStore -Path 'C:\Fake\profiles.json')
if($profiles.Count -ne 2 -or $profiles[0].Name -ne 'One' -or $profiles[1].Name -ne 'Two'){throw 'Windows PowerShell profile-array loading failed'}
foreach($level in @([Diagnostics.ProcessPriorityClass]::AboveNormal,[Diagnostics.ProcessPriorityClass]::High,[Diagnostics.ProcessPriorityClass]::RealTime)){if(Test-TGFGamePriorityIncrease -Current $level){throw "Already elevated priority $level would be reduced"}}
foreach($level in @([Diagnostics.ProcessPriorityClass]::Idle,[Diagnostics.ProcessPriorityClass]::BelowNormal,[Diagnostics.ProcessPriorityClass]::Normal)){if(-not (Test-TGFGamePriorityIncrease -Current $level)){throw "Eligible priority $level rejected"}}
$fake.PriorityClass=[Diagnostics.ProcessPriorityClass]::High;$fake.ProcessorAffinity=[IntPtr]5
$rec=[pscustomobject]@{PriorityBoost=$false;PhysicalCores=$true;OriginalAffinity='15';TargetAffinity='5';Priority='High'}
Restore-TGFGameProcessSettings -Process $fake -Record $rec
if($fake.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::High -or $fake.ProcessorAffinity.ToInt64() -ne 15){throw 'High priority plus affinity restoration failed'}
# Conservative TGF threshold, independent of process priority.
$blocked=Test-TGFGameCoreThreshold -Mask ([uint64]0x3f); $accepted=Test-TGFGameCoreThreshold -Mask ([uint64]0xff)
if($blocked.Allowed -or $blocked.Cores -ne 6 -or -not $accepted.Allowed -or $accepted.Cores -ne 8){throw 'Eight-core threshold failed'}
$health=@{UnresponsiveSince=$null}
if(Update-TGFGameWindowHealth -State $health -WindowPresent $false -Responding $false -ElapsedSeconds 0){throw 'No-window phase triggered protection'}
if(Update-TGFGameWindowHealth -State $health -WindowPresent $true -Responding $false -ElapsedSeconds 1){throw 'Immediate unresponsive event'}
if(Update-TGFGameWindowHealth -State $health -WindowPresent $true -Responding $false -ElapsedSeconds 13){throw 'Triggered before more than 12 seconds'}
if(-not (Update-TGFGameWindowHealth -State $health -WindowPresent $true -Responding $false -ElapsedSeconds 13.1)){throw 'Unresponsive protection failed'}
[void](Update-TGFGameWindowHealth -State $health -WindowPresent $true -Responding $true -ElapsedSeconds 14)
if($null -ne $health.UnresponsiveSince){throw 'Responsive frame did not reset timer'}
[void](Update-TGFGameWindowHealth -State $health -WindowPresent $true -Responding $false -ElapsedSeconds 15)
[void](Update-TGFGameWindowHealth -State $health -WindowPresent $false -Responding $false -ElapsedSeconds 30)
if($null -ne $health.UnresponsiveSince){throw 'Absent window should reset timer'}
'Game center mock tests passed'
