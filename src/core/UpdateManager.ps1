#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Update Manager & News System
.DESCRIPTION
    Handles automatic updates from CDN and news loading from Markdown files.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:UpdateRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Update Configuration
$script:UpdateConfig = @{
    CDNBaseUrl = "https://tp5.tgfsense.work"
    UpdateCheckUrl = "https://tp5.tgfsense.work/updates/check"
    UpdateZipUrl = "https://tp5.tgfsense.work/downloads/TGF5_latest.zip"
    NewsApiUrl = "https://tp5.tgfsense.work/news"
    LocalCachePath = Join-Path $env:LOCALAPPDATA "TGF5\cache"
    LocalUpdatePath = Join-Path $env:LOCALAPPDATA "TGF5\updates"
    CurrentVersion = "5.0.0"
}

#region News System

function Get-TGFNews {
    <#
    .SYNOPSIS
        Fetch news from CDN (Markdown or JSON fallback)
    .DESCRIPTION
        Loads news.md from CDN and parses it into structured news items.
        Falls back to JSON if Markdown is unavailable.
    #>
    param(
        [switch]$ForceRefresh,
        [int]$MaxItems = 10
    )
    
    # Ensure cache directory exists
    $cachePath = $script:UpdateConfig.LocalCachePath
    if (-not (Test-Path $cachePath)) {
        New-Item -Path $cachePath -ItemType Directory -Force | Out-Null
    }
    
    $cacheFile = Join-Path $cachePath "news_cache.json"
    $cacheMaxAge = 1800  # 30 minutes
    
    # Check cache first (unless force refresh)
    if (-not $ForceRefresh -and (Test-Path $cacheFile)) {
        $cacheInfo = Get-Item $cacheFile
        $cacheAge = (Get-Date) - $cacheInfo.LastWriteTime
        if ($cacheAge.TotalSeconds -lt $cacheMaxAge) {
            try {
                $cached = Get-Content $cacheFile -Raw -Encoding UTF8 | ConvertFrom-Json
                return @{
                    Success = $true
                    Items = $cached.items
                    Source = "cache"
                    LastUpdated = $cached.lastUpdated
                }
            } catch { }
        }
    }
    
    # Try API endpoint first
    try {
        $apiResponse = Invoke-WebRequest -Uri $script:UpdateConfig.NewsApiUrl -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
        # Handle both PS5.1 (byte array) and PS7 (string) response formats
        $apiContent = if ($apiResponse.Content -is [byte[]]) {
            [System.Text.Encoding]::UTF8.GetString($apiResponse.Content)
        } else {
            $apiResponse.Content
        }
        $news = $apiContent | ConvertFrom-Json
        
        if ($news.success -and $news.items) {
            Write-Host "[+] Loaded news from API" -ForegroundColor Green
            # Cache the result
            $cacheData = @{
                items = $news.items
                lastUpdated = (Get-Date).ToString("o")
                source = "api"
            }
            $cacheData | ConvertTo-Json -Depth 10 | Set-Content $cacheFile -Encoding UTF8
            
            return @{
                Success = $true
                Items = $news.items
                Source = "api"
                LastUpdated = $news.lastUpdated
            }
        }
    }
    catch {
        Write-Host "[*] API news unavailable, trying local fallback..." -ForegroundColor Yellow
    }
    
    # Fallback to local JSON
    $localNewsPath = Join-Path $script:ModuleRoot "data\news\news.json"
    if (Test-Path $localNewsPath) {
        try {
            $localNews = Get-Content $localNewsPath -Raw -Encoding UTF8 | ConvertFrom-Json
            Write-Host "[+] Loaded news from local file" -ForegroundColor Green
            
            # Cache the result
            $cacheData = @{
                items = $localNews
                lastUpdated = (Get-Date).ToString("o")
                source = "local"
            }
            $cacheData | ConvertTo-Json -Depth 10 | Set-Content $cacheFile -Encoding UTF8
            
            return @{
                Success = $true
                Items = $localNews
                Source = "local"
                LastUpdated = (Get-Date).ToString("o")
            }
        } catch {
            Write-Host "[!] Local news file error: $_" -ForegroundColor Red
        }
    }
    
    # Return cached data if available (even if stale)
    if (Test-Path $cacheFile) {
        try {
            $cached = Get-Content $cacheFile -Raw -Encoding UTF8 | ConvertFrom-Json
            return @{
                Success = $true
                Items = $cached.items
                Source = "stale_cache"
                LastUpdated = $cached.lastUpdated
            }
        } catch { }
    }
    
    return @{ Success = $false; Items = @(); Error = "No news available" }
}

function ConvertFrom-TGFNewsMarkdown {
    <#
    .SYNOPSIS
        Parse Markdown news file into structured items
    .DESCRIPTION
        Expected format:
        ---
        ## [CATEGORY] Title
        *Date: 2026-01-27*
        
        Content here...
        
        ---
    #>
    param(
        [Parameter(Mandatory)]
        [string]$MarkdownContent,
        
        [int]$MaxItems = 10
    )
    
    $newsItems = @()
    
    # Split by news item separator (---)
    $sections = $MarkdownContent -split '(?m)^---\s*$' | Where-Object { $_.Trim() -ne "" }
    
    foreach ($section in $sections | Select-Object -First $MaxItems) {
        $lines = $section.Trim() -split "`n" | Where-Object { $_.Trim() -ne "" }
        
        if ($lines.Count -lt 2) { continue }
        
        $item = @{
            title = ""
            category = "info"
            date = (Get-Date).ToString("yyyy-MM-dd")
            content = ""
        }
        
        foreach ($line in $lines) {
            $line = $line.Trim()
            
            # Parse header: ## [CATEGORY] Title
            if ($line -match '^##\s*\[([^\]]+)\]\s*(.+)$') {
                $item.category = $matches[1].ToLower()
                $item.title = $matches[2].Trim()
            }
            # Parse date: *Date: 2026-01-27*
            elseif ($line -match '^\*Date:\s*([^*]+)\*$') {
                $item.date = $matches[1].Trim()
            }
            # Parse simple header: ## Title
            elseif ($line -match '^##\s+(.+)$' -and -not $item.title) {
                $item.title = $matches[1].Trim()
            }
            # Content lines
            elseif ($item.title -and -not $line.StartsWith("#")) {
                if ($item.content) { $item.content += "`n" }
                $item.content += $line
            }
        }
        
        if ($item.title) {
            $newsItems += [PSCustomObject]$item
        }
    }
    
    return $newsItems
}

#endregion

#region Auto-Updater

function Get-TGFUpdateInfo {
    <#
    .SYNOPSIS
        Check for available updates from CDN
    .DESCRIPTION
        Fetches version.json from CDN and compares with current version.
    #>
    param(
        [string]$CurrentVersion = $script:UpdateConfig.CurrentVersion
    )
    
    Write-Host "[*] Checking for updates..." -ForegroundColor Cyan
    
    try {
        $manifest = Invoke-RestMethod -Uri "$($script:UpdateConfig.UpdateCheckUrl)?version=$CurrentVersion" -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
        if (-not $manifest.success -or -not $manifest.latestVersion) { throw 'Invalid update response' }
        $latestVersion = [version]$manifest.latestVersion
        $currentVer = [version]$CurrentVersion
        
        $updateAvailable = $latestVersion -gt $currentVer
        
        return @{
            Success = $true
            UpdateAvailable = $updateAvailable
            CurrentVersion = $CurrentVersion
            LatestVersion = $manifest.latestVersion
            ReleaseDate = $manifest.releaseDate
            ChangeLog = $manifest.changelog
            DownloadUrl = if ($manifest.downloadUrl) { $manifest.downloadUrl } else { $script:UpdateConfig.UpdateZipUrl }
            FileSize = $manifest.fileSize
            Checksum = $manifest.checksum
            MinVersion = $manifest.minVersion
            Critical = $manifest.critical -eq $true
        }
    }
    catch {
        Write-Warning "Update check failed: $_"
        return @{
            Success = $false
            UpdateAvailable = $false
            Error = $_.Exception.Message
        }
    }
}

function Start-TGFUpdate {
    <#
    .SYNOPSIS
        Download and install update from CDN
    .DESCRIPTION
        Downloads ZIP from CDN, verifies checksum, extracts to temp, and replaces files.
    #>
    param(
        [Parameter(Mandatory)]
        [hashtable]$UpdateInfo,
        
        [switch]$Force,
        [switch]$DryRun
    )
    
    if (-not $UpdateInfo.UpdateAvailable -and -not $Force) {
        return @{ Success = $false; Error = "No update available" }
    }
    
    $updatePath = $script:UpdateConfig.LocalUpdatePath
    $zipPath = Join-Path $updatePath "TGF5_update_$($UpdateInfo.LatestVersion).zip"
    $extractPath = Join-Path $updatePath "TGF5_$($UpdateInfo.LatestVersion)"
    
    Write-Host "[*] Downloading update v$($UpdateInfo.LatestVersion)..." -ForegroundColor Cyan
    
    if ($DryRun) {
        Write-Host "[DRY-RUN] Would download: $($UpdateInfo.DownloadUrl)" -ForegroundColor Yellow
        Write-Host "[DRY-RUN] Would extract to: $extractPath" -ForegroundColor Yellow
        return @{ Success = $true; DryRun = $true }
    }
    
    if ($UpdateInfo.Checksum -notmatch '^[a-f0-9]{64}$' -or
        $UpdateInfo.DownloadUrl -notmatch '^https://tp5\.tgfsense\.work/' -or
        $UpdateInfo.LatestVersion -notmatch '^\d+(\.\d+){1,3}$') {
        return @{ Success = $false; Error = 'Missing checksum or invalid update source.' }
    }
    try {
        $null = New-Item -Path $updatePath -ItemType Directory -Force -ErrorAction Stop
        # Download ZIP
        $webClient = New-Object System.Net.WebClient
        $webClient.DownloadFile($UpdateInfo.DownloadUrl, $zipPath)
        
        Write-Host "[+] Download complete: $zipPath" -ForegroundColor Green
        
        # Verify checksum if provided
        if ($UpdateInfo.Checksum) {
            $fileHash = Get-FileHash -Path $zipPath -Algorithm SHA256
            if ($fileHash.Hash -ne $UpdateInfo.Checksum) {
                Remove-Item $zipPath -Force -ErrorAction SilentlyContinue
                return @{ Success = $false; Error = "Checksum mismatch - download corrupted" }
            }
            Write-Host "[+] Checksum verified" -ForegroundColor Green
        }
        
        # Extract
        if (Test-Path $extractPath) {
            Remove-Item $extractPath -Recurse -Force
        }
        
        Write-Host "[*] Extracting update..." -ForegroundColor Cyan
        Expand-Archive -Path $zipPath -DestinationPath $extractPath -Force
        
        # Create update script that runs after current instance closes
        $updateScript = Join-Path $updatePath "apply_update.ps1"
        $appRoot = Split-Path -Parent $script:ModuleRoot
        
        $scriptContent = @"
# TGF5 Update Installer
# Auto-generated - Do not modify

Start-Sleep -Seconds 2

`$sourcePath = "$extractPath"
`$targetPath = "$appRoot"

# Backup current version
`$backupPath = Join-Path `$env:LOCALAPPDATA "TGF5\backups\v$($script:UpdateConfig.CurrentVersion)_`$(Get-Date -Format 'yyyyMMdd_HHmmss')"
if (-not (Test-Path (Split-Path `$backupPath))) {
    New-Item -Path (Split-Path `$backupPath) -ItemType Directory -Force | Out-Null
}

Write-Host "[*] Creating backup..." -ForegroundColor Cyan
Copy-Item -Path `$targetPath -Destination `$backupPath -Recurse -Force -ErrorAction SilentlyContinue

# Copy new files
Write-Host "[*] Installing update..." -ForegroundColor Cyan
Copy-Item -Path "`$sourcePath\*" -Destination `$targetPath -Recurse -Force

# Cleanup
Remove-Item "$zipPath" -Force -ErrorAction SilentlyContinue
Remove-Item "$extractPath" -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "[+] Update complete! Restarting TGF5..." -ForegroundColor Green
Start-Sleep -Seconds 1

# Restart TGF5
`$exePath = Join-Path `$targetPath "TGF5.exe"
if (Test-Path `$exePath) {
    Start-Process `$exePath
} else {
    Start-Process powershell -ArgumentList "-ExecutionPolicy Bypass -File `"`$targetPath\src\launcher.ps1`""
}
"@
        
        $scriptContent | Set-Content $updateScript -Encoding UTF8
        
        return @{
            Success = $true
            Version = $UpdateInfo.LatestVersion
            ExtractPath = $extractPath
            UpdateScript = $updateScript
            Message = "Update downloaded and ready. Restart required to apply."
        }
    }
    catch {
        Write-Error "Update failed: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Invoke-TGFUpdateAndRestart {
    <#
    .SYNOPSIS
        Apply update and restart application
    .DESCRIPTION
        Launches the update script and exits current instance.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$UpdateScript
    )
    
    if (-not (Test-Path $UpdateScript)) {
        return @{ Success = $false; Error = "Update script not found" }
    }
    
    Write-Host "[*] Applying update and restarting..." -ForegroundColor Cyan
    
    # Start update script in new process
    Start-Process powershell -ArgumentList "-ExecutionPolicy Bypass -WindowStyle Normal -File `"$UpdateScript`"" -Verb RunAs
    
    # Exit current instance (caller should handle this)
    return @{ Success = $true; Message = "Update started - please close TGF5" }
}

function Get-TGFUpdateHistory {
    <#
    .SYNOPSIS
        Get list of available backups/versions
    #>
    $backupPath = Join-Path $env:LOCALAPPDATA "TGF5\backups"
    
    if (-not (Test-Path $backupPath)) {
        return @()
    }
    
    $backups = Get-ChildItem -Path $backupPath -Directory | ForEach-Object {
        @{
            Name = $_.Name
            Path = $_.FullName
            Date = $_.CreationTime
            Size = (Get-ChildItem $_.FullName -Recurse | Measure-Object -Property Length -Sum).Sum
        }
    } | Sort-Object Date -Descending
    
    return $backups
}

function Restore-TGFVersion {
    <#
    .SYNOPSIS
        Restore a previous version from backup
    #>
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath
    )
    
    if (-not (Test-Path $BackupPath)) {
        return @{ Success = $false; Error = "Backup not found" }
    }
    
    $appRoot = Split-Path -Parent $script:ModuleRoot
    
    Write-Host "[*] Restoring from backup..." -ForegroundColor Cyan
    
    try {
        Copy-Item -Path "$BackupPath\*" -Destination $appRoot -Recurse -Force
        return @{ Success = $true; Message = "Restore complete. Please restart TGF5." }
    }
    catch {
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

#endregion

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Get-TGFNews',
        'ConvertFrom-TGFNewsMarkdown',
        'Get-TGFUpdateInfo',
        'Start-TGFUpdate',
        'Invoke-TGFUpdateAndRestart',
        'Get-TGFUpdateHistory',
        'Restore-TGFVersion'
    )
}
