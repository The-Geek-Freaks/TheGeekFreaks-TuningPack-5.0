#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Update Manager & News System
.DESCRIPTION
    Reads release metadata, verifies manual downloads and loads news.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:UpdateRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Update Configuration
$script:UpdateConfig = @{
    CDNBaseUrl = "https://tp5.tgfsense.work"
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
 param([string]$CurrentVersion=$script:UpdateConfig.CurrentVersion)
 try {
  $repo='The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0'
  $release=Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/tags/v5.0" -Headers @{'User-Agent'='TGF5-Update';Accept='application/vnd.github+json'} -TimeoutSec 15 -UseBasicParsing -MaximumRedirection 0 -ErrorAction Stop
  if($release.draft -or $release.prerelease -or $release.tag_name -cne 'v5.0'){throw 'Invalid GitHub release.'}
  $asset=@($release.assets|Where-Object {$_.name -ceq 'TGF-Tuning-Pack-5.0.zip'})
  if($asset.Count -ne 1 -or $asset[0].digest -cnotmatch '^sha256:([a-f0-9]{64})$'){throw 'Release SHA-256 is missing or ambiguous.'}
  $digest=$Matches[1];$url="https://github.com/$repo/releases/download/v5.0/TGF-Tuning-Pack-5.0.zip"
  if($asset[0].browser_download_url -cne $url){throw 'Unexpected release asset URL.'}
  $pattern='\[Windows source [a-fA-F0-9]{7,40}\]\(https://github\.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5\.0/commit/([a-fA-F0-9]{40})\)'
  $matchesFound=[regex]::Matches([string]$release.body,$pattern)
  if($matchesFound.Count -ne 1){throw 'Windows source commit is missing or ambiguous.'}
  $remote=$matchesFound[0].Groups[1].Value.ToLowerInvariant();$local=''
  $marker=Join-Path $script:ModuleRoot 'build-source.txt'
  if(Test-Path -LiteralPath $marker -PathType Leaf){$local=([IO.File]::ReadAllText($marker)).Trim().ToLowerInvariant();if($local -cnotmatch '^[a-f0-9]{40}$'){$local=''}}
  $status=if(!$local){'unknown'}elseif($local -ceq $remote){'same'}else{'different'}
  return @{Success=$true;Status=$status;UpdateAvailable=$false;CurrentVersion=$CurrentVersion;LatestVersion='5.0';LocalSource=$local;ReleaseSource=$remote;DownloadUrl=$url;Checksum=$digest;ReleaseDate=$release.published_at;FileSize=$asset[0].size}
 }catch{return @{Success=$false;UpdateAvailable=$false;Error=$_.Exception.Message}}
}
function Start-TGFUpdate {
 param([Parameter(Mandatory)][hashtable]$UpdateInfo,[switch]$Force,[switch]$DryRun)
 return @{Success=$false;Error='Automatic installation is disabled. Use Save-TGFReleaseDownload to download a verified archive.'}
}
function Invoke-TGFUpdateAndRestart {
 param([Parameter(Mandatory)][string]$UpdateScript)
 return @{Success=$false;Error='Automatic update execution is disabled.'}
}
function Save-TGFReleaseDownload {
 param([Parameter(Mandatory)][hashtable]$UpdateInfo,[Parameter(Mandatory)][string]$Directory)
 try {
  $expected='https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0.zip'
  if(!$UpdateInfo.Success -or $UpdateInfo.DownloadUrl -cne $expected -or $UpdateInfo.Checksum -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid release metadata.'}
  $base=(Resolve-Path -LiteralPath $Directory -ErrorAction Stop).Path
  $dir=Join-Path $base ('TGF5-download-'+[guid]::NewGuid().ToString('N'))
  [void][IO.Directory]::CreateDirectory($dir)
  $file=Join-Path $dir 'TGF-Tuning-Pack-5.0.zip'
  $part=Join-Path $dir 'download.part'
  try {
   Invoke-WebRequest -Uri $expected -OutFile $part -UseBasicParsing -TimeoutSec 300 -ErrorAction Stop
   if((Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash -ine $UpdateInfo.Checksum){throw 'SHA-256 mismatch; download discarded.'}
   [IO.File]::Move($part,$file)
   return @{Success=$true;Path=$file;Checksum=$UpdateInfo.Checksum}
  }finally{if([IO.File]::Exists($part)){[IO.File]::Delete($part)}}
 }catch{return @{Success=$false;Error=$_.Exception.Message}}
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
        'Save-TGFReleaseDownload',
        'Start-TGFUpdate',
        'Invoke-TGFUpdateAndRestart',
        'Get-TGFUpdateHistory',
        'Restore-TGFVersion'
    )
}
