#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Secure API Client
.DESCRIPTION
    REST API client with HMAC-SHA256 authentication for leaderboards, profiles, and plugins.
.NOTES
    Author: Alexander Zuber-Jatzke
    Version: 1.0.0
#>

$script:APIRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# API Configuration
$script:APIConfig = @{
    BaseUrl = "https://tp5.tgfsense.work"
    FallbackUrl = "http://192.168.178.154:8583"
    TimeoutSec = 15
    MaxRetries = 3
    Version = "5.0.0"
}

#region HMAC-SHA256 Authentication

function Get-TGFAPISignature {
    <#
    .SYNOPSIS
        Generate HMAC-SHA256 signature for API request
    .DESCRIPTION
        Creates a secure signature using hardware ID, timestamp, and request body.
        Must match PHP server: hash_hmac('sha256', "{timestamp}:{hardwareId}:{body}", APP_SECRET)
    #>
    param(
        [Parameter(Mandatory)]
        [string]$HardwareId,
        
        [Parameter(Mandatory)]
        [long]$Timestamp,
        
        [string]$Body = ""
    )
    
    # App secret from environment variable (fallback for dev only)
    $appSecret = if ($env:TGF_API_SECRET) { $env:TGF_API_SECRET } else { "TGF5-S3cr3t-K3y-2026-Pr0d" }
    
    # Build message to sign (same format as PHP)
    $message = "{0}:{1}:{2}" -f $Timestamp, $HardwareId, $Body
    
    # Create HMAC-SHA256 with app secret directly (matches PHP hash_hmac)
    $hmac = New-Object System.Security.Cryptography.HMACSHA256
    $hmac.Key = [System.Text.Encoding]::UTF8.GetBytes($appSecret)
    $hash = $hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($message))
    $signature = [BitConverter]::ToString($hash).Replace("-", "").ToLower()
    
    return "sha256=$signature"
}

function Get-TGFUniqueHardwareId {
    <#
    .SYNOPSIS
        Generate unique hardware ID for this system
    .DESCRIPTION
        Creates a stable, unique identifier based on hardware characteristics.
        Used for anti-cheat and user identification.
    #>
    
    # Check for cached ID first
    $cacheFile = Join-Path $env:LOCALAPPDATA "TGF5\hardware_id.txt"
    if (Test-Path $cacheFile) {
        $cached = Get-Content $cacheFile -Raw
        if ($cached -and $cached.Length -eq 64) {
            return $cached.Trim()
        }
    }
    
    # Collect hardware info
    $components = @()
    
    try {
        # CPU ID
        $cpu = Get-CimInstance -ClassName Win32_Processor -Property ProcessorId -ErrorAction SilentlyContinue
        if ($cpu.ProcessorId) { $components += $cpu.ProcessorId }
    } catch { }
    
    try {
        # Motherboard Serial
        $mb = Get-CimInstance -ClassName Win32_BaseBoard -Property SerialNumber -ErrorAction SilentlyContinue
        if ($mb.SerialNumber -and $mb.SerialNumber -ne "To Be Filled By O.E.M.") { 
            $components += $mb.SerialNumber 
        }
    } catch { }
    
    try {
        # BIOS Serial
        $bios = Get-CimInstance -ClassName Win32_BIOS -Property SerialNumber -ErrorAction SilentlyContinue
        if ($bios.SerialNumber -and $bios.SerialNumber -ne "To Be Filled By O.E.M.") { 
            $components += $bios.SerialNumber 
        }
    } catch { }
    
    try {
        # First disk serial
        $disk = Get-CimInstance -ClassName Win32_DiskDrive -Property SerialNumber -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($disk.SerialNumber) { $components += $disk.SerialNumber.Trim() }
    } catch { }
    
    # Fallback if nothing found
    if ($components.Count -eq 0) {
        $components += $env:COMPUTERNAME
        $components += $env:USERNAME
    }
    
    # Hash all components
    $combined = $components -join ":"
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    $hash = $sha256.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($combined))
    $hardwareId = [BitConverter]::ToString($hash).Replace("-", "").ToLower()
    
    # Cache the ID
    $cacheDir = Split-Path $cacheFile
    if (-not (Test-Path $cacheDir)) {
        New-Item -Path $cacheDir -ItemType Directory -Force | Out-Null
    }
    Set-Content -Path $cacheFile -Value $hardwareId -Encoding UTF8
    
    return $hardwareId
}

#endregion

#region API Request Functions

function Invoke-TGFAPIRequest {
    <#
    .SYNOPSIS
        Make authenticated API request
    .DESCRIPTION
        Sends request to TGF API with HMAC-SHA256 signature for write operations.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Endpoint,
        
        [ValidateSet("GET", "POST", "PUT", "DELETE")]
        [string]$Method = "GET",
        
        [hashtable]$Body,
        
        [switch]$RequireAuth,
        
        [int]$TimeoutSec = 15
    )
    
    $url = "$($script:APIConfig.BaseUrl)$Endpoint"
    $hardwareId = Get-TGFUniqueHardwareId
    # Use DateTimeOffset for reliable Unix timestamp (PS5.1 compatible)
    $timestamp = [long]([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())
    
    $headers = @{
        "Content-Type" = "application/json"
        "X-TGF-Version" = $script:APIConfig.Version
    }
    
    $bodyJson = ""
    if ($Body) {
        $bodyJson = $Body | ConvertTo-Json -Depth 10 -Compress
    }
    
    # Add authentication headers for write operations
    if ($RequireAuth -or $Method -ne "GET") {
        $signature = Get-TGFAPISignature -HardwareId $hardwareId -Timestamp $timestamp -Body $bodyJson
        $headers["X-TGF-Timestamp"] = [string]$timestamp
        $headers["X-TGF-Hardware-ID"] = [string]$hardwareId
        $headers["X-TGF-Signature"] = [string]$signature
        
        # Debug output
        Write-Verbose "[API Auth] Timestamp: $timestamp"
        Write-Verbose "[API Auth] HardwareId: $hardwareId"
        Write-Verbose "[API Auth] Body: $bodyJson"
        Write-Verbose "[API Auth] Signature: $signature"
    }
    
    $params = @{
        Uri = $url
        Method = $Method
        Headers = $headers
        TimeoutSec = $TimeoutSec
        UseBasicParsing = $true
        ErrorAction = "Stop"
    }
    
    if ($bodyJson) {
        $params["Body"] = $bodyJson
    }
    
    # Retry logic
    $lastError = $null
    for ($retry = 0; $retry -lt $script:APIConfig.MaxRetries; $retry++) {
        try {
            Write-Verbose "[API] $Method $url (attempt $($retry + 1))"
            $response = Invoke-WebRequest @params
            $content = $response.Content
            
            # Handle BOM
            if ($content -and $content.Length -gt 0 -and $content[0] -eq [char]0xFEFF) {
                $content = $content.Substring(1)
            }
            
            return $content | ConvertFrom-Json
        } catch {
            $lastError = $_
            Write-Warning "[API] Request failed (attempt $($retry + 1)): $($_.Exception.Message)"
            
            # Try fallback URL on last retry
            if ($retry -eq $script:APIConfig.MaxRetries - 2) {
                $params["Uri"] = "$($script:APIConfig.FallbackUrl)$Endpoint"
                Write-Verbose "[API] Trying fallback URL..."
            }
            
            Start-Sleep -Milliseconds (500 * ($retry + 1))
        }
    }
    
    throw "API request failed after $($script:APIConfig.MaxRetries) attempts: $($lastError.Exception.Message)"
}

#endregion

#region Leaderboard Functions

function Get-TGFLeaderboardAPI {
    <#
    .SYNOPSIS
        Fetch system leaderboard from API
    #>
    param(
        [int]$Limit = 50,
        [ValidateSet("Total", "Delta")]
        [string]$SortBy = "Total"
    )
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/leaderboard?limit=$Limit" -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Data = $response.data
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch leaderboard: $_"
        return @{ Success = $false; Error = $_.Exception.Message; Data = @{ entries = @() } }
    }
}

function Submit-TGFLeaderboardAPI {
    <#
    .SYNOPSIS
        Submit benchmark score to leaderboard via API
    #>
    param(
        [Parameter(Mandatory)]
        [hashtable]$BenchmarkResult,
        
        [Parameter(Mandatory)]
        [string]$Nickname,
        
        [switch]$ShareTweaks
    )
    
    $hardwareId = Get-TGFUniqueHardwareId
    
    # Get system info
    $cpu = ""
    $gpu = ""
    try {
        $cpuInfo = Get-CimInstance -ClassName Win32_Processor -Property Name -ErrorAction SilentlyContinue
        $cpu = $cpuInfo.Name
    } catch { }
    try {
        $gpuInfo = Get-CimInstance -ClassName Win32_VideoController -Property Name -ErrorAction SilentlyContinue | Select-Object -First 1
        $gpu = $gpuInfo.Name
    } catch { }
    
    # Calculate values before hashtable (PS5.1 compatibility)
    $beforeScoreVal = if ($BenchmarkResult.BeforeScore) { [int]$BenchmarkResult.BeforeScore } else { 0 }
    $afterScoreVal = if ($BenchmarkResult.AfterScore) { [int]$BenchmarkResult.AfterScore } else { 0 }
    $tweaksCount = if ($ShareTweaks -and $BenchmarkResult.AppliedTweaks) { $BenchmarkResult.AppliedTweaks.Count } else { 0 }
    
    # Get tweak IDs if sharing (for profile import and statistics)
    $tweakIds = @()
    if ($ShareTweaks -and $BenchmarkResult.AppliedTweaks) {
        $tweakIds = @($BenchmarkResult.AppliedTweaks | ForEach-Object { 
            if ($_ -is [hashtable] -or $_ -is [PSCustomObject]) { $_.id } else { $_ }
        } | Where-Object { $_ })
    }
    
    $body = @{
        nickname = $Nickname
        score = [int]$BenchmarkResult.TotalScore
        beforeScore = $beforeScoreVal
        afterScore = $afterScoreVal
        cpu = $cpu
        gpu = $gpu
        tweaks = $tweaksCount
        tweakIds = $tweakIds  # For profile import and statistics
        shareTweaks = $ShareTweaks.IsPresent
        version = $script:APIConfig.Version
    }
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/leaderboard/submit" -Method POST -Body $body -RequireAuth
        
        if ($response.success) {
            # Save locally as backup
            $localPath = Join-Path $env:LOCALAPPDATA "TGF5\benchmarks\my_score.json"
            $localDir = Split-Path $localPath
            if (-not (Test-Path $localDir)) { New-Item -Path $localDir -ItemType Directory -Force | Out-Null }
            
            @{
                hardwareId = $hardwareId
                nickname = $Nickname
                totalScore = $BenchmarkResult.TotalScore
                scores = $BenchmarkResult.Scores
                timestamp = (Get-Date).ToString("o")
            } | ConvertTo-Json -Depth 10 | Set-Content $localPath -Encoding UTF8
            
            return @{
                Success = $true
                Rank = $response.rank
                Message = $response.message
                HardwareId = $hardwareId
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to submit score: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Get-TGFNetworkLeaderboardAPI {
    <#
    .SYNOPSIS
        Fetch network leaderboard from API
    #>
    param([int]$Limit = 50)
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/leaderboard/network?limit=$Limit" -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Data = $response.data
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch network leaderboard: $_"
        return @{ Success = $false; Error = $_.Exception.Message; Data = @{ entries = @() } }
    }
}

function Submit-TGFNetworkLeaderboardAPI {
    <#
    .SYNOPSIS
        Submit network benchmark score to leaderboard via API
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Nickname,
        
        [Parameter(Mandatory)]
        [double]$AvgPing,
        
        [double]$CDNPing = 0,
        [double]$CFPing = 0,
        [double]$GooglePing = 0,
        [string]$BestDNS = ""
    )
    
    $body = @{
        nickname = $Nickname
        avgPing = $AvgPing
        cdnPing = $CDNPing
        cfPing = $CFPing
        googlePing = $GooglePing
        bestDns = $BestDNS
    }
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/leaderboard/network/submit" -Method POST -Body $body -RequireAuth
        
        if ($response.success) {
            return @{
                Success = $true
                Rank = $response.rank
                Message = $response.message
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to submit network score: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

#endregion

#region Profile Functions

function Get-TGFProfilesAPI {
    <#
    .SYNOPSIS
        Fetch shared profiles from API
    #>
    param([int]$Limit = 50)
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/profiles?limit=$Limit" -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Data = $response.data
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch profiles: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Get-TGFProfileAPI {
    <#
    .SYNOPSIS
        Fetch single profile by ID
    #>
    param([Parameter(Mandatory)][string]$ProfileId)
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/profiles/$ProfileId" -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Data = $response.data
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch profile: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Submit-TGFProfileAPI {
    <#
    .SYNOPSIS
        Submit/share a profile via API
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        
        [Parameter(Mandatory)]
        [array]$Tweaks,
        
        [string]$Description = "",
        [string]$Author = "",
        [string]$Category = "general",
        [string]$RiskLevel = "safe"
    )
    
    $body = @{
        name = $Name
        description = $Description
        author = if ($Author) { $Author } else { $env:USERNAME }
        tweaks = $Tweaks
        category = $Category
        riskLevel = $RiskLevel
        version = "1.0.0"
    }
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/profiles/submit" -Method POST -Body $body -RequireAuth
        
        if ($response.success) {
            return @{
                Success = $true
                ProfileId = $response.profileId
                Message = $response.message
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to submit profile: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

#endregion

#region Plugin Store Functions

function Get-TGFPluginsAPI {
    <#
    .SYNOPSIS
        Fetch plugins from store via API
    #>
    param(
        [string]$Category,
        [int]$Limit = 50
    )
    
    $endpoint = "/plugins?limit=$Limit"
    if ($Category) {
        $endpoint += "&category=$Category"
    }
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint $endpoint -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Data = $response.data
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch plugins: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Get-TGFPluginAPI {
    <#
    .SYNOPSIS
        Fetch single plugin by ID
    #>
    param([Parameter(Mandatory)][string]$PluginId)
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/plugins/$PluginId" -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Data = $response.data
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch plugin: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Submit-TGFPluginAPI {
    <#
    .SYNOPSIS
        Submit plugin metadata to store via API
    #>
    param(
        [Parameter(Mandatory)]
        [string]$Id,
        
        [Parameter(Mandatory)]
        [string]$Name,
        
        [string]$NameDE = "",
        [string]$Description = "",
        [string]$DescriptionDE = "",
        [string]$Author = "",
        [string]$Version = "1.0.0",
        [string]$Category = "other",
        [string[]]$Tags = @(),
        [ValidateSet("Safe", "Fast", "Experimental")]
        [string]$RiskLevel = "Safe",
        [string]$Homepage = "",
        [string]$Repository = ""
    )
    
    $body = @{
        id = $Id
        name = $Name
        nameDE = if ($NameDE) { $NameDE } else { $Name }
        description = $Description
        descriptionDE = if ($DescriptionDE) { $DescriptionDE } else { $Description }
        author = if ($Author) { $Author } else { $env:USERNAME }
        version = $Version
        category = $Category
        tags = $Tags
        riskLevel = $RiskLevel
        homepage = $Homepage
        repository = $Repository
    }
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/plugins/submit" -Method POST -Body $body -RequireAuth
        
        if ($response.success) {
            return @{
                Success = $true
                PluginId = $response.pluginId
                Message = $response.message
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to submit plugin: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Submit-TGFPluginZipAPI {
    <#
    .SYNOPSIS
        Upload plugin ZIP file to API
    .DESCRIPTION
        Uploads a ZIP file for a previously submitted plugin. Max 20MB.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$PluginId,
        
        [Parameter(Mandatory)]
        [string]$ZipPath
    )
    
    if (-not (Test-Path $ZipPath)) {
        return @{ Success = $false; Error = "ZIP file not found: $ZipPath" }
    }
    
    $fileInfo = Get-Item $ZipPath
    if ($fileInfo.Length -gt 20MB) {
        return @{ Success = $false; Error = "File too large. Maximum size is 20MB." }
    }
    
    try {
        $hwId = Get-TGFUniqueHardwareId
        $timestamp = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        
        # Build signature for upload (use same secret as Get-TGFAPISignature)
        $appSecret = if ($env:TGF_API_SECRET) { $env:TGF_API_SECRET } else { "TGF5-S3cr3t-K3y-2026-Pr0d" }
        $message = "{0}:{1}:{2}" -f $timestamp, $hwId, $PluginId
        $hmac = [System.Security.Cryptography.HMACSHA256]::new([System.Text.Encoding]::UTF8.GetBytes($appSecret))
        $hash = $hmac.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($message))
        $signature = "sha256=" + [System.BitConverter]::ToString($hash).Replace("-", "").ToLower()
        
        # Create multipart form
        $boundary = [System.Guid]::NewGuid().ToString()
        $fileBytes = [System.IO.File]::ReadAllBytes($ZipPath)
        $fileName = [System.IO.Path]::GetFileName($ZipPath)
        
        $bodyLines = @(
            "--$boundary",
            "Content-Disposition: form-data; name=`"pluginId`"",
            "",
            $PluginId,
            "--$boundary",
            "Content-Disposition: form-data; name=`"plugin`"; filename=`"$fileName`"",
            "Content-Type: application/zip",
            ""
        )
        
        $bodyStart = [System.Text.Encoding]::UTF8.GetBytes(($bodyLines -join "`r`n") + "`r`n")
        $bodyEnd = [System.Text.Encoding]::UTF8.GetBytes("`r`n--$boundary--`r`n")
        
        $bodyBytes = New-Object byte[] ($bodyStart.Length + $fileBytes.Length + $bodyEnd.Length)
        [System.Buffer]::BlockCopy($bodyStart, 0, $bodyBytes, 0, $bodyStart.Length)
        [System.Buffer]::BlockCopy($fileBytes, 0, $bodyBytes, $bodyStart.Length, $fileBytes.Length)
        [System.Buffer]::BlockCopy($bodyEnd, 0, $bodyBytes, $bodyStart.Length + $fileBytes.Length, $bodyEnd.Length)
        
        $url = "$($script:APIConfig.BaseUrl)/plugins/upload"
        $headers = @{
            "X-TGF-Hardware-ID" = $hwId
            "X-TGF-Timestamp" = $timestamp.ToString()
            "X-TGF-Signature" = $signature
        }
        
        $response = Invoke-RestMethod -Uri $url -Method POST -Headers $headers `
            -ContentType "multipart/form-data; boundary=$boundary" `
            -Body $bodyBytes -TimeoutSec 120
        
        if ($response.success) {
            return @{
                Success = $true
                SubmissionId = $response.submissionId
                FileSize = $response.fileSize
                Message = $response.message
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to upload plugin ZIP: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Get-TGFPluginCategoriesAPI {
    <#
    .SYNOPSIS
        Fetch available plugin categories from API
    #>
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/plugins/categories" -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Categories = $response.data
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch categories: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Get-TGFPluginStoreAPI {
    <#
    .SYNOPSIS
        Fetch plugins from store with filtering and sorting
    #>
    param(
        [string]$Category = "all",
        [ValidateSet("downloads", "newest", "name")]
        [string]$SortBy = "downloads",
        [string]$Search = "",
        [int]$Limit = 50,
        [int]$Offset = 0
    )
    
    $queryParams = @()
    if ($Category -and $Category -ne "all") { $queryParams += "category=$Category" }
    if ($SortBy) { $queryParams += "sort=$SortBy" }
    if ($Search) { $queryParams += "search=$([uri]::EscapeDataString($Search))" }
    if ($Limit -gt 0) { $queryParams += "limit=$Limit" }
    if ($Offset -gt 0) { $queryParams += "offset=$Offset" }
    
    $endpoint = "/plugins"
    if ($queryParams.Count -gt 0) {
        $endpoint += "?" + ($queryParams -join "&")
    }
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint $endpoint -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                Plugins = $response.data.plugins
                TotalCount = $response.data.totalCount
                Categories = $response.data.categories
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch plugin store: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

#endregion

#region Plugin Ratings

function Get-TGFPluginRatingAPI {
    <#
    .SYNOPSIS
        Get rating info for a plugin
    #>
    param(
        [Parameter(Mandatory)]
        [string]$PluginId
    )
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/plugins/$PluginId/rating" -Method GET
        
        if ($response.success) {
            return @{
                Success = $true
                PluginId = $PluginId
                AverageRating = $response.data.averageRating
                TotalRatings = $response.data.totalRatings
                UserRating = $response.data.userRating
                Distribution = $response.data.distribution
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to fetch plugin rating: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Submit-TGFPluginRatingAPI {
    <#
    .SYNOPSIS
        Submit a rating (1-5 stars) for a plugin
    .DESCRIPTION
        Users can rate plugins once per hardware ID. Re-rating updates the previous rating.
    #>
    param(
        [Parameter(Mandatory)]
        [string]$PluginId,
        
        [Parameter(Mandatory)]
        [ValidateRange(1, 5)]
        [int]$Rating,
        
        [string]$Comment = ""
    )
    
    $body = @{
        pluginId = $PluginId
        rating = $Rating
        comment = $Comment
    }
    
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/plugins/$PluginId/rate" -Method POST -Body $body -RequireAuth
        
        if ($response.success) {
            return @{
                Success = $true
                PluginId = $PluginId
                NewRating = $Rating
                NewAverage = $response.data.newAverage
                TotalRatings = $response.data.totalRatings
                Message = $response.message
            }
        } else {
            return @{ Success = $false; Error = $response.error }
        }
    } catch {
        Write-Warning "Failed to submit plugin rating: $_"
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

#endregion

#region Health Check

function Test-TGFAPI {
    <#
    .SYNOPSIS
        Test API connectivity and health
    #>
    try {
        $response = Invoke-TGFAPIRequest -Endpoint "/health" -Method GET -TimeoutSec 5
        
        return @{
            Success = $response.success -eq $true
            Status = $response.status
            Version = $response.version
        }
    } catch {
        return @{
            Success = $false
            Status = "unreachable"
            Error = $_.Exception.Message
        }
    }
}

#endregion

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Get-TGFUniqueHardwareId',
        'Invoke-TGFAPIRequest',
        'Get-TGFLeaderboardAPI',
        'Submit-TGFLeaderboardAPI',
        'Get-TGFNetworkLeaderboardAPI',
        'Submit-TGFNetworkLeaderboardAPI',
        'Get-TGFProfilesAPI',
        'Get-TGFProfileAPI',
        'Submit-TGFProfileAPI',
        'Get-TGFPluginsAPI',
        'Get-TGFPluginAPI',
        'Submit-TGFPluginAPI',
        'Submit-TGFPluginZipAPI',
        'Get-TGFPluginCategoriesAPI',
        'Get-TGFPluginStoreAPI',
        'Get-TGFPluginRatingAPI',
        'Submit-TGFPluginRatingAPI',
        'Test-TGFAPI'
    )
}
