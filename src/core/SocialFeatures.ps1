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
