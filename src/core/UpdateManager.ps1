#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0.2 - Update Manager & News System
.DESCRIPTION
    Reads release metadata, verifies manual downloads and loads news.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.2
#>

$script:UpdateRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Update Configuration
$script:UpdateConfig = @{
    CDNBaseUrl = "https://tp5.tgfsense.work"
    NewsApiUrl = "https://tp5.tgfsense.work/news"
    LocalCachePath = Join-Path $env:LOCALAPPDATA "TGF5\cache"
    LocalUpdatePath = Join-Path $env:LOCALAPPDATA "TGF5\updates"
    CurrentVersion = "5.0.2"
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

function Get-TGFNativeOffer {
 $helper=Join-Path $script:UpdateRoot 'TGF5.Update.exe'
 $stamp=Get-Content -LiteralPath (Join-Path $script:UpdateRoot 'UpdateStamp.cs') -Raw -ErrorAction Stop
 if($stamp -cnotmatch 'Sha256 = "([A-F0-9]{64})"' -or (Get-FileHash -LiteralPath $helper -Algorithm SHA256 -ErrorAction Stop).Hash -cne $Matches[1]){throw 'Update helper verification failed.'}
 $psi=[Diagnostics.ProcessStartInfo]::new($helper,'check')
 $psi.RedirectStandardInput=$true;$psi.RedirectStandardOutput=$true;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
 $psi.StandardOutputEncoding=[Text.Encoding]::UTF8
 $proc=[Diagnostics.Process]::Start($psi)
 try{
  $read=$proc.StandardOutput.ReadToEndAsync()
  if(!$proc.WaitForExit(26000)){$proc.Kill();throw 'Update request timed out.'}
  $reply=$read.Result|ConvertFrom-Json -ErrorAction Stop
  if($proc.ExitCode -ne 0 -or $reply.code -cne 'ok' -or !$reply.offer){throw 'Update check failed.'}
  $reply.offer
 }finally{$proc.Dispose()}
}
function Get-TGFUpdateInfo {
 param([string]$CurrentVersion=$script:UpdateConfig.CurrentVersion)
 try {
  $o=Get-TGFNativeOffer
  if($o.current -cne $CurrentVersion -or $o.version -cnotmatch '^[0-9]{1,6}\.[0-9]{1,6}(?:\.[0-9]{1,6})?$'){throw 'Invalid version.'}
  $v=$o.version
  $newer=[version]$v -gt [version]$CurrentVersion
  if([bool]$o.available -ne $newer){throw 'Incorrect version ordering.'}
  $name="TGF-Tuning-Pack-$v.zip"
  $local='';$marker=Join-Path $script:ModuleRoot 'build-source.txt'
  if(Test-Path -LiteralPath $marker -PathType Leaf){$local=([IO.File]::ReadAllText($marker)).Trim().ToLowerInvariant();if($local -cnotmatch '^[a-f0-9]{40}$'){$local=''}}
  $url='';$digest=''
  if($newer -or $o.id){
   if($o.asset -cne $name -or $o.id -cnotmatch '^[0-9a-f]{64}$' -or $o.commit -cnotmatch '^[0-9a-f]{40}$' -or $o.digest -cnotmatch '^sha256:([a-f0-9]{64})$'){throw 'Update proof incomplete.'}
   $digest=$o.digest.Substring(7)
   $url="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v$v/$name"
  }
  $status=if($newer){'available'}elseif(!$local -or !$o.commit){'unknown'}elseif($local -ceq $o.commit){'same'}else{'different'}
  return @{Success=$true;Status=$status;UpdateAvailable=$newer;CurrentVersion=$CurrentVersion;LatestVersion=$v;LocalSource=$local;ReleaseSource=$o.commit;DownloadUrl=$url;Checksum=$digest;FileSize=$o.size;OfferId=$o.id;NotesDE=$o.de;NotesEN=$o.en}
 }catch{return @{Success=$false;UpdateAvailable=$false;Error=$_.Exception.Message}}
}
function Start-TGFUpdate {
 [CmdletBinding()]param([Parameter(Mandatory)][hashtable]$UpdateInfo,[string]$Directory,[switch]$Confirmed,[switch]$Force,[switch]$DryRun)
 if(!$UpdateInfo.Success -or $UpdateInfo.Checksum -cnotmatch '^[a-f0-9]{64}$'){return @{Success=$false;Error='Check release metadata first.'}}
 if($DryRun){return @{Success=$true;Changed=$false;Checksum=$UpdateInfo.Checksum;ReleaseSource=$UpdateInfo.ReleaseSource;Directory=$Directory}}
 if($Confirmed -and !$Directory){return Invoke-TGFUpdateAndRestart -Confirmed}
 if(!$Confirmed -or !$Directory){return @{Success=$false;Changed=$false;Error='Confirm a new folder for the verified copy. No automatic installation.'}}
 $download=Save-TGFReleaseDownload -UpdateInfo $UpdateInfo -Directory $Directory
 if(!$download.Success){return $download}
 $copy=Expand-TGFVerifiedRelease -Archive $download.Path -Directory (Split-Path -Parent $download.Path) -UpdateInfo $UpdateInfo
 $copy.Archive=$download.Path
 if(!$copy.Success){$copy.Error+=" ZIP: $($download.Path)"}
 return $copy
}
function Invoke-TGFUpdateAndRestart {
 # The launcher owns confirmation. A legacy UpdateScript argument is never run.
 param([string]$UpdateScript,[switch]$Confirmed)
 if(!$Confirmed -or $UpdateScript){return @{Success=$false;Changed=$false;Error='Use the built-in update dialog.'}}
 $exe=Join-Path (Split-Path -Parent $script:ModuleRoot) 'TGF5.exe'
 if(!(Test-Path -LiteralPath $exe -PathType Leaf)){return @{Success=$false;Changed=$false;Error='Launcher missing.'}}
 try{Start-Process -FilePath $exe -ArgumentList '-AppUpdate' -WorkingDirectory (Split-Path -Parent $exe) -ErrorAction Stop;return @{Success=$true;Changed=$false;Status='review'}}
 catch{return @{Success=$false;Changed=$false;Error=$_.Exception.Message}}
}
function Save-TGFReleaseDownload {
 param([Parameter(Mandatory)][hashtable]$UpdateInfo,[Parameter(Mandatory)][string]$Directory)
 try {
  $v=$UpdateInfo.LatestVersion
  if($v -cnotmatch '^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$'){throw 'Invalid release version.'}
  $expected="https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v$v/TGF-Tuning-Pack-$v.zip"
  if(!$UpdateInfo.Success -or $UpdateInfo.DownloadUrl -cne $expected -or $UpdateInfo.Checksum -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid release metadata.'}
  $base=(Resolve-Path -LiteralPath $Directory -ErrorAction Stop).Path
  $dir=Join-Path $base ('TGF5-download-'+[guid]::NewGuid().ToString('N'))
  [void][IO.Directory]::CreateDirectory($dir)
  $file=Join-Path $dir "TGF-Tuning-Pack-$v.zip"
  $part=Join-Path $dir 'download.part'
  try {
   Invoke-WebRequest -Uri $expected -OutFile $part -UseBasicParsing -TimeoutSec 300 -ErrorAction Stop
   if((Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash -ine $UpdateInfo.Checksum){throw 'SHA-256 mismatch; download discarded.'}
   [IO.File]::Move($part,$file)
   return @{Success=$true;Path=$file;Checksum=$UpdateInfo.Checksum}
  }finally{if([IO.File]::Exists($part)){[IO.File]::Delete($part)}}
 }catch{return @{Success=$false;Error=$_.Exception.Message}}
}

function Expand-TGFVerifiedRelease {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Archive,[Parameter(Mandatory)][string]$Directory,[Parameter(Mandatory)][hashtable]$UpdateInfo)
 $stage='';$zip=$null
 try {
  $fresh=Get-TGFUpdateInfo
  if(!$fresh.Success -or !$UpdateInfo.Success -or $fresh.Checksum -cne $UpdateInfo.Checksum -or $fresh.ReleaseSource -cne $UpdateInfo.ReleaseSource){throw 'Release metadata changed or could not be verified; check again.'}
  $input=Get-Item -LiteralPath $Archive -Force -ErrorAction Stop
  if($input.PSIsContainer -or ($input.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Archive is not a regular file.'}
  if((Get-FileHash -LiteralPath $input.FullName -Algorithm SHA256).Hash -ine $fresh.Checksum){throw 'Archive SHA-256 does not match the release.'}
  $base=(Resolve-Path -LiteralPath $Directory -ErrorAction Stop).Path
  $parent=Get-Item -LiteralPath $base -Force -ErrorAction Stop
  while($parent){if($parent.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked destination paths are not supported.'};$parent=$parent.Parent}
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip=[IO.Compression.ZipFile]::OpenRead($input.FullName)
  if($zip.Entries.Count -gt 30000){throw 'Archive contains too many entries.'}
  $v=$fresh.LatestVersion
  if($v -cnotmatch '^[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}$'){throw 'Invalid release version.'}
  $entries=@{};$size=[long]0;$prefix="TGF-Tuning-Pack-$v/"
  foreach($entry in $zip.Entries){
   $name=$entry.FullName
   if(!$name.StartsWith($prefix,[StringComparison]::Ordinal) -or $name.Contains('\') -or $name -match '[\x00-\x1f:]'){throw 'Invalid archive path.'}
   $rel=$name.Substring($prefix.Length);if(!$rel){continue}
   $parts=$rel.TrimEnd('/').Split('/')
   foreach($part in $parts){if(!$part -or $part -in '.','..' -or $part.EndsWith('.') -or $part.EndsWith(' ') -or $part -match '^(?i:con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|$)'){throw 'Unsafe archive component.'}}
   $unixType=($entry.ExternalAttributes -shr 16) -band 0xF000
   if($unixType -notin 0,0x8000,0x4000 -or ($entry.ExternalAttributes -band 0x400)){throw 'Archive link or unsupported file type.'}
   $key=$rel.TrimEnd('/').ToLowerInvariant();if($entries.ContainsKey($key)){throw 'Duplicate archive path.'};$entries[$key]=$entry
   $size+=$entry.Length;if($size -gt 2147483648 -or $entry.Length -gt 536870912){throw 'Archive exceeds extraction limits.'}
  }
  foreach($required in @('tgf5.exe','src/launcher.ps1','src/modules.json')){if(!$entries.ContainsKey($required) -or $entries[$required].Length -eq 0){throw "Required release file missing: $required"}}
  $stage=Join-Path $base ('.tgf5-stage-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($stage)
  foreach($entry in $zip.Entries){
   $rel=$entry.FullName.Substring($prefix.Length);if(!$rel){continue}
   $dest=Join-Path $stage ($rel.Replace('/','\'))
   if(!$dest.StartsWith($stage+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Archive path escaped staging.'}
   if($rel.EndsWith('/')){[void][IO.Directory]::CreateDirectory($dest);continue}
   [void][IO.Directory]::CreateDirectory((Split-Path -Parent $dest))
   $source=$entry.Open();$target=[IO.File]::Open($dest,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$source.CopyTo($target)}finally{$target.Dispose();$source.Dispose()}
  }
  $exe=Join-Path $stage 'TGF5.exe';$version=[Diagnostics.FileVersionInfo]::GetVersionInfo($exe)
  if("$($version.FileMajorPart).$($version.FileMinorPart).$($version.FileBuildPart)" -cne $v -or $version.FilePrivatePart -ne 0){throw "Expected TGF $v."}
  $marker=Join-Path $stage 'src\build-source.txt'
  if(Test-Path -LiteralPath $marker){$sha=([IO.File]::ReadAllText($marker)).Trim();if($sha -cnotmatch '^[a-f0-9]{40}$' -or $sha -cne $fresh.ReleaseSource){throw 'Build source does not match release metadata.'}}
  $zip.Dispose();$zip=$null
  $final=Join-Path $base ("TGF5-$v-"+[guid]::NewGuid().ToString('N'))
  [IO.Directory]::Move($stage,$final);$stage=''
  return @{Success=$true;Path=$final;Executable=(Join-Path $final 'TGF5.exe')}
 }catch{return @{Success=$false;Error=$_.Exception.Message}}
 finally{if($zip){$zip.Dispose()};if($stage -and [IO.Directory]::Exists($stage)){[IO.Directory]::Delete($stage,$true)}}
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
        'Expand-TGFVerifiedRelease',
        'Start-TGFUpdate',
        'Invoke-TGFUpdateAndRestart',
        'Get-TGFUpdateHistory',
        'Restore-TGFVersion'
    )
}
