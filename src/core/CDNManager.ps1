#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - CDN Manager
.DESCRIPTION
    Manages FTP uploads/downloads to cdn.thegeekfreaks.de for plugins, updates, and news.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:CDNRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot
$script:ConfigPath = Join-Path $script:ModuleRoot "config\cdn.json"
$script:CacheDir = Join-Path $env:LOCALAPPDATA "TGF5\cache"

# Ensure cache directory exists
if (-not (Test-Path $script:CacheDir)) {
    New-Item -Path $script:CacheDir -ItemType Directory -Force | Out-Null
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🔮 VOODOO: Circuit Breaker Pattern for Resilient Network Calls
# ═══════════════════════════════════════════════════════════════════════════════

$script:CircuitBreaker = @{
    State = "Closed"  # Closed = normal, Open = failing, HalfOpen = testing
    FailureCount = 0
    FailureThreshold = 5
    LastFailure = $null
    OpenDuration = [TimeSpan]::FromSeconds(30)  # Reduced from 2 minutes
    SuccessThreshold = 2
    HalfOpenSuccesses = 0
}

function Reset-TGFCircuitBreaker {
    <#
    .SYNOPSIS
        Resets the circuit breaker to closed state.
    #>
    $script:CircuitBreaker.State = "Closed"
    $script:CircuitBreaker.FailureCount = 0
    $script:CircuitBreaker.LastFailure = $null
    $script:CircuitBreaker.HalfOpenSuccesses = 0
}

function Test-TGFCircuitBreaker {
    <#
    .SYNOPSIS
        Checks if circuit breaker allows requests.
    .DESCRIPTION
        Implements Circuit Breaker pattern to prevent cascading failures.
        - CLOSED: Normal operation, requests allowed
        - OPEN: Too many failures, requests blocked for cooldown period
        - HALF-OPEN: Testing if service recovered, limited requests allowed
    #>
    $cb = $script:CircuitBreaker
    
    switch ($cb.State) {
        "Closed" { return $true }
        "Open" {
            # Check if cooldown period expired
            if ($cb.LastFailure -and ((Get-Date) - $cb.LastFailure) -gt $cb.OpenDuration) {
                $cb.State = "HalfOpen"
                $cb.HalfOpenSuccesses = 0
                Write-Verbose "[CircuitBreaker] Transitioning to HalfOpen"
                return $true
            }
            Write-Verbose "[CircuitBreaker] OPEN - blocking request"
            return $false
        }
        "HalfOpen" { return $true }
    }
    return $true
}

function Update-TGFCircuitBreaker {
    <#
    .SYNOPSIS
        Updates circuit breaker state based on request result.
    #>
    param([bool]$Success)
    
    $cb = $script:CircuitBreaker
    
    if ($Success) {
        switch ($cb.State) {
            "HalfOpen" {
                $cb.HalfOpenSuccesses++
                if ($cb.HalfOpenSuccesses -ge $cb.SuccessThreshold) {
                    $cb.State = "Closed"
                    $cb.FailureCount = 0
                    Write-Verbose "[CircuitBreaker] Recovered - now CLOSED"
                }
            }
            "Closed" {
                $cb.FailureCount = [Math]::Max(0, $cb.FailureCount - 1)
            }
        }
    } else {
        $cb.FailureCount++
        $cb.LastFailure = Get-Date
        
        if ($cb.State -eq "HalfOpen" -or $cb.FailureCount -ge $cb.FailureThreshold) {
            $cb.State = "Open"
            Write-Warning "[CircuitBreaker] OPEN - $($cb.FailureCount) failures, blocking for $($cb.OpenDuration.TotalSeconds)s"
        }
    }
}

function Get-TGFCircuitBreakerStatus {
    <#
    .SYNOPSIS
        Returns current circuit breaker status for diagnostics.
    #>
    return @{
        State = $script:CircuitBreaker.State
        FailureCount = $script:CircuitBreaker.FailureCount
        LastFailure = $script:CircuitBreaker.LastFailure
        IsAllowingRequests = (Test-TGFCircuitBreaker)
    }
}

# ============================================================================
# ROBUST HTTP REQUEST WITH RETRY, BACKOFF, TIMEOUT
# ============================================================================

function Invoke-TGFWebRequest {
    <#
    .SYNOPSIS
        Robust web request with retry, exponential backoff, and timeout.
    .PARAMETER Uri
        The URI to request.
    .PARAMETER MaxRetries
        Maximum number of retry attempts (default: 3).
    .PARAMETER TimeoutSec
        Request timeout in seconds (default: 15).
    .PARAMETER CacheKey
        Optional cache key. If provided, caches response and uses cache on failure.
    .PARAMETER CacheTTLSec
        Cache time-to-live in seconds (default: 300 = 5 minutes).
    .PARAMETER AsJson
        Parse response as JSON (default: true).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Uri,
        
        [int]$MaxRetries = 3,
        [int]$TimeoutSec = 15,
        [string]$CacheKey = "",
        [int]$CacheTTLSec = 300,
        [bool]$AsJson = $true
    )
    
    $cachePath = if ($CacheKey) { Join-Path $script:CacheDir "$CacheKey.json" } else { $null }
    $lastError = $null
    
    # Circuit Breaker check - fail fast if service is down
    if (-not (Test-TGFCircuitBreaker)) {
        Write-Warning "Circuit breaker OPEN - using cache fallback"
        if ($cachePath -and (Test-Path $cachePath)) {
            $cachedContent = Get-Content -Path $cachePath -Raw -Encoding UTF8
            return if ($AsJson) { $cachedContent | ConvertFrom-Json } else { $cachedContent }
        }
        throw "Service unavailable (circuit breaker open) and no cache available"
    }
    
    for ($attempt = 1; $attempt -le $MaxRetries; $attempt++) {
        try {
            $response = Invoke-WebRequest -Uri $Uri -UseBasicParsing -TimeoutSec $TimeoutSec -ErrorAction Stop
            Update-TGFCircuitBreaker -Success $true  # Track success
            
            # Handle BOM and encoding
            $content = $response.Content
            if ($content -is [byte[]]) {
                $content = [System.Text.Encoding]::UTF8.GetString($content)
            }
            # Remove UTF-8 BOM if present
            if ($content.StartsWith([char]0xFEFF)) {
                $content = $content.Substring(1)
            }
            
            # Cache successful response
            if ($cachePath) {
                $content | Set-Content -Path $cachePath -Encoding UTF8 -Force
            }
            
            # Parse JSON if requested
            if ($AsJson) {
                return $content | ConvertFrom-Json
            }
            return $content
        }
        catch {
            $lastError = $_
            Update-TGFCircuitBreaker -Success $false  # Track failure
            
            # Don't retry on 4xx errors (client errors)
            if ($_.Exception.Response.StatusCode.value__ -ge 400 -and 
                $_.Exception.Response.StatusCode.value__ -lt 500) {
                break
            }
            
            # Exponential backoff: 1s, 2s, 4s...
            if ($attempt -lt $MaxRetries) {
                $backoffMs = [Math]::Pow(2, $attempt - 1) * 1000
                Start-Sleep -Milliseconds $backoffMs
            }
        }
    }
    
    # All retries failed - try cache fallback
    if ($cachePath -and (Test-Path $cachePath)) {
        Write-Warning "CDN request failed after $MaxRetries attempts. Using cached data."
        $cachedContent = Get-Content -Path $cachePath -Raw -Encoding UTF8
        if ($AsJson) {
            return $cachedContent | ConvertFrom-Json
        }
        return $cachedContent
    }
    
    # No cache available - throw
    throw "CDN request failed after $MaxRetries attempts: $($lastError.Exception.Message)"
}

# ============================================================================
# SCHEMA VALIDATION HELPERS
# ============================================================================

function Test-TGFSchema {
    <#
    .SYNOPSIS
        Validates an object against a schema definition.
    .PARAMETER Object
        The object to validate.
    .PARAMETER Schema
        Hashtable defining required properties and their types.
    .EXAMPLE
        Test-TGFSchema -Object $data -Schema @{ name = 'string'; version = 'string'; plugins = 'array' }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Object,
        
        [Parameter(Mandatory)]
        [hashtable]$Schema
    )
    
    $errors = @()
    
    foreach ($prop in $Schema.Keys) {
        $expectedType = $Schema[$prop]
        $value = $Object.$prop
        
        # Check if property exists
        if ($null -eq $value) {
            if ($expectedType -notmatch '\?$') {  # Not optional (no ? suffix)
                $errors += "Missing required property: $prop"
            }
            continue
        }
        
        # Remove optional marker for type checking
        $expectedType = $expectedType -replace '\?$', ''
        
        # Type validation
        $valid = switch ($expectedType) {
            'string'  { $value -is [string] }
            'int'     { $value -is [int] -or $value -is [long] }
            'number'  { $value -is [int] -or $value -is [long] -or $value -is [double] }
            'bool'    { $value -is [bool] }
            'array'   { $value -is [array] -or $value -is [System.Collections.IEnumerable] }
            'object'  { $value -is [PSCustomObject] -or $value -is [hashtable] }
            default   { $true }  # Unknown type = skip validation
        }
        
        if (-not $valid) {
            $errors += "Property '$prop' expected type '$expectedType', got '$($value.GetType().Name)'"
        }
    }
    
    return @{
        Valid = ($errors.Count -eq 0)
        Errors = $errors
    }
}

function Assert-TGFSchema {
    <#
    .SYNOPSIS
        Validates object against schema and throws on failure.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Object,
        [Parameter(Mandatory)][hashtable]$Schema,
        [string]$Context = "Data"
    )
    
    $result = Test-TGFSchema -Object $Object -Schema $Schema
    if (-not $result.Valid) {
        throw "$Context schema validation failed: $($result.Errors -join '; ')"
    }
}

# Load CDN config
function Get-TGFCDNConfig {
    if (Test-Path $script:ConfigPath) {
        return Get-Content $script:ConfigPath -Raw | ConvertFrom-Json
    }
    throw "CDN config not found at: $script:ConfigPath"
}

# Get FTP credentials (from env vars or credential store)
function Get-TGFCDNCredentials {
    param(
        [switch]$Prompt
    )
    
    $config = Get-TGFCDNConfig
    
    # Try environment variables first
    $user = $env:TGF_CDN_USER
    $pass = $env:TGF_CDN_PASS
    
    if ($user -and $pass) {
        return @{
            Username = $user
            Password = $pass
        }
    }
    
    # Try Windows Credential Manager (CredentialManager module or native cmdkey)
    try {
        # Try CredentialManager module if available
        if (Get-Command Get-StoredCredential -ErrorAction SilentlyContinue) {
            $cred = Get-StoredCredential -Target "TGF5_CDN" -ErrorAction SilentlyContinue
            if ($cred) {
                return @{
                    Username = $cred.UserName
                    Password = $cred.GetNetworkCredential().Password
                }
            }
        }
        # Note: Native credential reading via P/Invoke not implemented
        # Users should set TGF_CDN_USER and TGF_CDN_PASS environment variables
    } catch {
        Write-Warning "Credential Manager access failed: $_"
    }
    
    # Prompt if requested
    if ($Prompt) {
        $credential = Get-Credential -Message "Enter CDN credentials for $($config.cdn.host)"
        if ($credential) {
            return @{
                Username = $credential.UserName
                Password = $credential.GetNetworkCredential().Password
            }
        }
    }
    
    return $null
}

# Store credentials securely
function Set-TGFCDNCredentials {
    param(
        [Parameter(Mandatory)]
        [string]$Username,
        
        [Parameter(Mandatory)]
        [SecureString]$Password
    )
    
    # Store in environment for current session
    $env:TGF_CDN_USER = $Username
    $env:TGF_CDN_PASS = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Password)
    )
    
    Write-Host "Credentials stored for current session." -ForegroundColor Green
    Write-Host "To persist, set TGF_CDN_USER and TGF_CDN_PASS as system environment variables." -ForegroundColor Yellow
}

# Test FTP connection
function Test-TGFCDNConnection {
    [CmdletBinding()]
    param()
    
    $config = Get-TGFCDNConfig
    $creds = Get-TGFCDNCredentials -Prompt
    
    if (-not $creds) {
        return @{
            Success = $false
            Error = "No credentials available"
        }
    }
    
    try {
        $ftpUri = "ftp://$($config.cdn.host)$($config.cdn.basePath)/"
        $request = [System.Net.FtpWebRequest]::Create($ftpUri)
        $request.Method = [System.Net.WebRequestMethods+Ftp]::ListDirectory
        $request.Credentials = New-Object System.Net.NetworkCredential($creds.Username, $creds.Password)
        $request.Timeout = 10000
        
        $response = $request.GetResponse()
        $response.Close()
        
        Write-Host "[+] CDN connection successful!" -ForegroundColor Green
        return @{
            Success = $true
            Host = $config.cdn.host
            Path = $config.cdn.basePath
        }
    }
    catch {
        Write-Host "[-] CDN connection failed: $($_.Exception.Message)" -ForegroundColor Red
        return @{
            Success = $false
            Error = $_.Exception.Message
        }
    }
}

# Upload file to CDN
function Send-TGFCDNFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$LocalPath,
        
        [Parameter(Mandatory)]
        [string]$RemotePath
    )
    
    $config = Get-TGFCDNConfig
    $creds = Get-TGFCDNCredentials
    
    if (-not $creds) {
        throw "No CDN credentials available. Run Set-TGFCDNCredentials first."
    }
    
    if (-not (Test-Path $LocalPath)) {
        throw "Local file not found: $LocalPath"
    }
    
    try {
        $ftpUri = "ftp://$($config.cdn.host)$($config.cdn.basePath)$RemotePath"
        $request = [System.Net.FtpWebRequest]::Create($ftpUri)
        $request.Method = [System.Net.WebRequestMethods+Ftp]::UploadFile
        $request.Credentials = New-Object System.Net.NetworkCredential($creds.Username, $creds.Password)
        $request.UseBinary = $true
        $request.UsePassive = $true
        
        $fileContent = [System.IO.File]::ReadAllBytes($LocalPath)
        $request.ContentLength = $fileContent.Length
        
        $requestStream = $request.GetRequestStream()
        $requestStream.Write($fileContent, 0, $fileContent.Length)
        $requestStream.Close()
        
        $response = $request.GetResponse()
        $status = $response.StatusDescription
        $response.Close()
        
        Write-Host "[+] Uploaded: $RemotePath" -ForegroundColor Green
        return @{
            Success = $true
            RemotePath = $RemotePath
            Status = $status
        }
    }
    catch {
        Write-Host "[-] Upload failed: $($_.Exception.Message)" -ForegroundColor Red
        return @{
            Success = $false
            Error = $_.Exception.Message
        }
    }
}

# Download file from CDN (public HTTPS)
function Get-TGFCDNFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RemotePath,
        
        [Parameter(Mandatory)]
        [string]$LocalPath
    )
    
    $config = Get-TGFCDNConfig
    
    try {
        $url = "$($config.cdn.publicUrl)$RemotePath"
        Invoke-WebRequest -Uri $url -OutFile $LocalPath -UseBasicParsing
        
        Write-Host "[+] Downloaded: $RemotePath" -ForegroundColor Green
        return @{
            Success = $true
            LocalPath = $LocalPath
        }
    }
    catch {
        Write-Host "[-] Download failed: $($_.Exception.Message)" -ForegroundColor Red
        return @{
            Success = $false
            Error = $_.Exception.Message
        }
    }
}

# Schema definitions for CDN data
$script:Schemas = @{
    PluginManifest = @{
        version = 'string'
        plugins = 'array'
    }
    Plugin = @{
        id = 'string'
        name = 'string'
        version = 'string'
        author = 'string?'
        description = 'string?'
    }
    NewsItem = @{
        id = 'string'
        title = 'string'
        date = 'string'
        content = 'string?'
    }
    UpdateManifest = @{
        latestVersion = 'string'
        downloadUrl = 'string?'
        releaseNotes = 'string?'
    }
    LeaderboardEntry = @{
        user = 'string'
        score = 'number'
        hardware = 'string?'
        date = 'string?'
    }
}

# Get plugin manifest from CDN
function Get-TGFPluginManifest {
    [CmdletBinding()]
    param(
        [switch]$Force
    )
    
    $config = Get-TGFCDNConfig
    $cacheTimeout = if ($config.pluginManifest.cacheTimeout) { $config.pluginManifest.cacheTimeout } else { 300 }
    
    # Use cache unless forced
    if (-not $Force) {
        $cachePath = Join-Path $script:CacheDir "plugins.json"
        if (Test-Path $cachePath) {
            $cacheAge = (Get-Date) - (Get-Item $cachePath).LastWriteTime
            if ($cacheAge.TotalSeconds -lt $cacheTimeout) {
                try {
                    $cached = Get-Content $cachePath -Raw -Encoding UTF8 | ConvertFrom-Json
                    return $cached
                } catch {
                    Write-Warning "Cache corrupted, fetching fresh data."
                }
            }
        }
    }
    
    # Fetch with retry/backoff
    try {
        $manifest = Invoke-TGFWebRequest -Uri $config.pluginManifest.url `
            -CacheKey "plugins" -CacheTTLSec $cacheTimeout -MaxRetries 3 -TimeoutSec 15
        
        # Validate schema
        $validation = Test-TGFSchema -Object $manifest -Schema $script:Schemas.PluginManifest
        if (-not $validation.Valid) {
            Write-Warning "Plugin manifest schema invalid: $($validation.Errors -join '; ')"
        }
        
        return $manifest
    }
    catch {
        Write-Warning "Failed to fetch plugin manifest: $_"
        return $null
    }
}

# Get news from CDN
function Get-TGFNews {
    [CmdletBinding()]
    param(
        [switch]$Force
    )
    
    $config = Get-TGFCDNConfig
    $cacheTimeout = if ($config.newsManifest.cacheTimeout) { $config.newsManifest.cacheTimeout } else { 300 }
    
    # Use cache unless forced
    if (-not $Force) {
        $cachePath = Join-Path $script:CacheDir "news.json"
        if (Test-Path $cachePath) {
            $cacheAge = (Get-Date) - (Get-Item $cachePath).LastWriteTime
            if ($cacheAge.TotalSeconds -lt $cacheTimeout) {
                try {
                    $cached = Get-Content $cachePath -Raw -Encoding UTF8 | ConvertFrom-Json
                    return $cached
                } catch {
                    Write-Warning "News cache corrupted, fetching fresh data."
                }
            }
        }
    }
    
    # Fetch with retry/backoff
    try {
        $news = Invoke-TGFWebRequest -Uri $config.newsManifest.url `
            -CacheKey "news" -CacheTTLSec $cacheTimeout -MaxRetries 3 -TimeoutSec 15
        
        # Validate array of news items
        if ($news -is [array]) {
            foreach ($item in $news) {
                $validation = Test-TGFSchema -Object $item -Schema $script:Schemas.NewsItem
                if (-not $validation.Valid) {
                    Write-Warning "News item schema invalid: $($validation.Errors -join '; ')"
                }
            }
        }
        
        return $news
    }
    catch {
        Write-Warning "Failed to fetch news: $_"
        return $null
    }
}

# Check for updates
function Test-TGFUpdate {
    [CmdletBinding()]
    param(
        [switch]$Force
    )
    
    $config = Get-TGFCDNConfig
    $currentVersion = "5.0.0"
    
    try {
        $updateInfo = Invoke-TGFWebRequest -Uri $config.updateManifest.url `
            -CacheKey "update-manifest" -CacheTTLSec 600 -MaxRetries 3 -TimeoutSec 10
        
        # Validate schema
        $validation = Test-TGFSchema -Object $updateInfo -Schema $script:Schemas.UpdateManifest
        if (-not $validation.Valid) {
            Write-Warning "Update manifest schema invalid: $($validation.Errors -join '; ')"
            return @{
                UpdateAvailable = $false
                Error = "Invalid update manifest"
            }
        }
        
        # Safe version comparison
        try {
            $latest = [version]$updateInfo.latestVersion
            $current = [version]$currentVersion
            
            if ($latest -gt $current) {
                return @{
                    UpdateAvailable = $true
                    CurrentVersion = $currentVersion
                    LatestVersion = $updateInfo.latestVersion
                    DownloadUrl = $updateInfo.downloadUrl
                    ReleaseNotes = $updateInfo.releaseNotes
                }
            }
        }
        catch {
            Write-Warning "Invalid version format in update manifest."
        }
        
        return @{
            UpdateAvailable = $false
            CurrentVersion = $currentVersion
        }
    }
    catch {
        return @{
            UpdateAvailable = $false
            Error = $_.Exception.Message
        }
    }
}

# Initialize CDN folder structure (admin only)
function Initialize-TGFCDNStructure {
    [CmdletBinding()]
    param()
    
    $config = Get-TGFCDNConfig
    $creds = Get-TGFCDNCredentials -Prompt
    
    if (-not $creds) {
        throw "Credentials required for CDN initialization"
    }
    
    $folders = @(
        "/plugins",
        "/updates",
        "/manifests",
        "/news",
        "/profiles"
    )
    
    foreach ($folder in $folders) {
        try {
            $ftpUri = "ftp://$($config.cdn.host)$($config.cdn.basePath)$folder"
            $request = [System.Net.FtpWebRequest]::Create($ftpUri)
            $request.Method = [System.Net.WebRequestMethods+Ftp]::MakeDirectory
            $request.Credentials = New-Object System.Net.NetworkCredential($creds.Username, $creds.Password)
            
            $response = $request.GetResponse()
            $response.Close()
            Write-Host "[+] Created: $folder" -ForegroundColor Green
        }
        catch {
            if ($_.Exception.Message -match "already exists") {
                Write-Host "[=] Exists: $folder" -ForegroundColor Yellow
            } else {
                Write-Host "[-] Failed: $folder - $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    }
}

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Get-TGFCDNConfig',
        'Get-TGFCDNCredentials',
        'Set-TGFCDNCredentials',
        'Test-TGFCDNConnection',
        'Send-TGFCDNFile',
        'Get-TGFCDNFile',
        'Get-TGFPluginManifest',
        'Get-TGFNews',
        'Test-TGFUpdate',
        'Initialize-TGFCDNStructure',
        'Invoke-TGFWebRequest',
        'Test-TGFSchema',
        'Assert-TGFSchema',
        'Reset-TGFCircuitBreaker',
        'Get-TGFCircuitBreakerStatus'
    )
}
