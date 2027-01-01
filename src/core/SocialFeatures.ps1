#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Social Features
.DESCRIPTION
    Community integration, achievements, sharing
#>

$script:Achievements = @{
    "first_tweak" = @{
        Name = "First Steps"
        Description = "Applied your first tweak"
        Icon = "🎯"
        Points = 10
    }
    "benchmark_master" = @{
        Name = "Benchmark Master"
        Description = "Completed 10 benchmarks"
        Icon = "📊"
        Points = 50
    }
    "nic_optimizer" = @{
        Name = "Network Ninja"
        Description = "Optimized network adapter"
        Icon = "🌐"
        Points = 25
    }
    "hardcore_user" = @{
        Name = "Hardcore Tweaker"
        Description = "Applied Hardcore 10GbE tweaks"
        Icon = "🔥"
        Points = 100
    }
    "smart_optimizer" = @{
        Name = "Smart Optimizer"
        Description = "Used Smart Optimization"
        Icon = "🥋"
        Points = 30
    }
    "profile_master" = @{
        Name = "Profile Master"
        Description = "Applied 5 different profiles"
        Icon = "💼"
        Points = 40
    }
}

function Get-TGFVerifiedAchievements {
 param([object[]]$JournalEntries=@(),$Comparison,[ValidateSet('de','en')][string]$Language='de')
 $out=[Collections.Generic.List[object]]::new()
 $applied=@($JournalEntries|Where-Object {$_.Success -is [bool] -and $_.Success -and $_.Action -ceq 'Apply' -and $_.TweakId -cmatch '^TGF-[A-Za-z0-9-]+$'})
 $undone=@($JournalEntries|Where-Object {$_.Success -is [bool] -and $_.Success -and $_.Action -ceq 'Undo' -and $_.TweakId -cmatch '^TGF-[A-Za-z0-9-]+$'})
 if($applied.Count){$out.Add([pscustomobject]@{Id='first_apply';Name=if($Language -eq 'en'){'First confirmed change'}else{'Erste bestätigte Änderung'}})}
 if($undone.Count){$out.Add([pscustomobject]@{Id='first_undo';Name=if($Language -eq 'en'){'First confirmed undo'}else{'Erste bestätigte Rücknahme'}})}
 if($Comparison -and $Comparison.Success -eq $true -and $Comparison.Before.SchemaVersion -eq 5 -and $Comparison.After.SchemaVersion -eq 5){$out.Add([pscustomobject]@{Id='benchmark_pair';Name=if($Language -eq 'en'){'Comparable benchmark pair'}else{'Vergleichbares Benchmarkpaar'}})}
 return $out.ToArray()
}
function Add-TGFVerifiedAchievementEvent {
 [CmdletBinding()]param([ValidateSet('Profile','Network','Hardcore','Smart')][string]$Kind,[string]$EvidenceId,[switch]$Confirmed)
 if(!$Confirmed){throw 'Bestätigter erfolgreicher Vorgang erforderlich.'}
 if($EvidenceId -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_.-]{0,99}\z'){throw 'Ungültige Nachweiskennung.'}
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5';$path=Join-Path $dir 'achievement-events-v1.jsonl'
 if(Test-Path -LiteralPath $dir){$item=Get-Item -LiteralPath $dir -Force;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Speicherort.'}}
 else{$null=New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop}
 if(Test-Path -LiteralPath $path){$file=Get-Item -LiteralPath $path -Force;if($file.Attributes -band [IO.FileAttributes]::ReparsePoint -or $file.Length -gt 1MB){throw 'Ungültige Nachweisdatei.'}}
 $record=[ordered]@{Version=1;Kind=$Kind;EvidenceId=$EvidenceId;Confirmed=$true}
 Add-Content -LiteralPath $path -Value (ConvertTo-Json -InputObject $record -Compress) -Encoding UTF8 -ErrorAction Stop
}
function Get-TGFVerifiedAchievementEvents {
 $path=Join-Path $env:LOCALAPPDATA 'TGF5\achievement-events-v1.jsonl'
 if(!(Test-Path -LiteralPath $path)){return @()}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Nachweisdatei.'}
 foreach($line in @(Get-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop)){if($line){$line|ConvertFrom-Json -ErrorAction Stop}}
}
function Get-TGFAchievementProgress {
 param([object[]]$JournalEntries=@(),[object[]]$BenchmarkResults=@(),[object[]]$Events=@(),[ValidateSet('de','en')][string]$Language='de')
 $valid=@($Events|Where-Object {$_.Version -eq 1 -and $_.Confirmed -is [bool] -and $_.Confirmed -and $_.Kind -cin @('Profile','Network','Hardcore','Smart') -and $_.EvidenceId -cmatch '\A[A-Za-z0-9][A-Za-z0-9_.-]{0,99}\z'})
 $applies=@($JournalEntries|Where-Object {$_.Success -is [bool] -and $_.Success -and $_.Action -ceq 'Apply' -and $_.TweakId -cmatch '^TGF-[A-Za-z0-9-]+$'}).Count
 $runs=@($BenchmarkResults|Where-Object {$_ -and $_.Id -match '\A[0-9a-fA-F-]{36}\z' -and $_.SchemaVersion -eq 5 -and -not $_.Incomplete -and (Get-Command Test-TGFCompleteBenchmark -ErrorAction SilentlyContinue) -and (Test-TGFCompleteBenchmark $_)}|Select-Object -ExpandProperty Id -Unique).Count
 $profiles=@($valid|Where-Object Kind -ceq 'Profile'|Select-Object -ExpandProperty EvidenceId -Unique).Count
 $items=@(
  @('first_tweak',10,$applies,1,'Erste Schritte','First Steps'),@('benchmark_master',50,$runs,10,'Benchmark-Meister','Benchmark Master'),
  @('nic_optimizer',25,@($valid|Where-Object Kind -ceq 'Network').Count,1,'Netzwerk-Ninja','Network Ninja'),@('hardcore_user',100,@($valid|Where-Object Kind -ceq 'Hardcore').Count,1,'Hardcore-Tweaker','Hardcore Tweaker'),
  @('smart_optimizer',30,@($valid|Where-Object Kind -ceq 'Smart').Count,1,'Smart Optimizer','Smart Optimizer'),@('profile_master',40,$profiles,5,'Profil-Meister','Profile Master')
 )
 foreach($item in $items){[pscustomobject]@{Id=$item[0];Points=$item[1];Progress=[int]$item[2];Goal=[int]$item[3];Unlocked=([int]$item[2] -ge [int]$item[3]);Name=if($Language -eq 'en'){$item[5]}else{$item[4]}}}
}
function Get-TGFUserAchievements {
    <#
    .SYNOPSIS
        Get user's unlocked achievements
    #>
    $achievementsPath = Join-Path $env:LOCALAPPDATA "TGF5\achievements.json"
    
    if (Test-Path $achievementsPath) {
        try {
            return Get-Content $achievementsPath -Raw | ConvertFrom-Json
        } catch {
            return @{ Unlocked = @(); TotalPoints = 0 }
        }
    }
    
    return @{ Unlocked = @(); TotalPoints = 0 }
}

function Add-TGFAchievement {
    <#
    .SYNOPSIS
        Unlock an achievement
    #>
    param(
        [Parameter(Mandatory)]
        [string]$AchievementId
    )
    
    $achievementsPath = Join-Path $env:LOCALAPPDATA "TGF5\achievements.json"
    $userAchievements = Get-TGFUserAchievements
    
    if ($userAchievements.Unlocked -contains $AchievementId) {
        return $false  # Already unlocked
    }
    
    $achievement = $script:Achievements[$AchievementId]
    if (-not $achievement) { return $false }
    
    $userAchievements.Unlocked += $AchievementId
    $userAchievements.TotalPoints += $achievement.Points
    
    try {
        $userAchievements | ConvertTo-Json | Set-Content $achievementsPath -Encoding UTF8
        return $true  # Newly unlocked
    } catch {
        return $false
    }
}

function New-TGFShareableScore {
    <#
    .SYNOPSIS
        Generate shareable benchmark score image/text
    #>
    param(
        [Parameter(Mandatory)]
        [hashtable]$BenchmarkResult
    )
    
    $shareText = @"
🏆 TGF TUNING PACK 5.0 - BENCHMARK RESULT 🏆

System: $($BenchmarkResult.SystemInfo.CPU)
GPU: $($BenchmarkResult.SystemInfo.GPU)

📊 SCORES:
CPU:     $($BenchmarkResult.Scores.CPU)
GPU:     $($BenchmarkResult.Scores.GPU)
Disk:    $($BenchmarkResult.Scores.Disk)
RAM:     $($BenchmarkResult.Scores.RAM)
Latency: $($BenchmarkResult.Scores.Latency)

🎯 TOTAL: $($BenchmarkResult.TotalScore)

Tweaked with TGF Tuning Pack 5.0
https://thegeekfreaks.de
"@
    
    # Copy to clipboard
    Set-Clipboard -Value $shareText
    
    return @{
        Success = $true
        Text = $shareText
        Message = "Score in Zwischenablage kopiert! Bereit zum Teilen."
    }
}

function Get-TGFCommunityStats {
    <#
    .SYNOPSIS
        Get community statistics from API
    #>
    try {
        $apiUrl = "https://tp5.tgfsense.work/stats"
        $response = Invoke-RestMethod -Uri $apiUrl -Method Get -TimeoutSec 5 -EA Stop
        
        return @{
            TotalUsers = $response.totalUsers
            TotalTweaks = $response.totalTweaksApplied
            AvgScore = $response.avgBenchmarkScore
            TopScore = $response.topBenchmarkScore
        }
    } catch {
        return @{
            TotalUsers = "N/A"
            TotalTweaks = "N/A"
            AvgScore = "N/A"
            TopScore = "N/A"
        }
    }
}

# Export
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Get-TGFUserAchievements',
        'Add-TGFAchievement',
        'New-TGFShareableScore',
        'Get-TGFCommunityStats'
    )
}
