#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Plugin Manager
.DESCRIPTION
    Manages community plugins with GitHub integration, verification, and safe loading.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:PluginRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Import CDNManager for robust web requests
. (Join-Path $script:ModuleRoot "core\CDNManager.ps1")

# Configuration
$script:PluginConfig = @{
    InstalledPath = Join-Path $env:LOCALAPPDATA "TGF5\plugins\installed"
    CachePath = Join-Path $env:LOCALAPPDATA "TGF5\plugins\cache"
    ManifestFile = "plugin.json"
    # CDN Configuration
    CDNBaseUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5"
    PluginIndexUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5/plugins/index.json"
    PluginsUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5/plugins"
    UpdatesUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5/updates"
    NewsUrl = "https://cdn.thegeekfreaks.de/Download/Tweaks/TuningPack5/news"
    # Fallback to GitHub
    GitHubRepo = "TheGeekFreaks/TGF5-Community-Plugins"
    GitHubBranch = "main"
    GitHubIndexUrl = "https://raw.githubusercontent.com/TheGeekFreaks/TGF5-Community-Plugins/main/index.json"
}

# Plugin manifest class
class TGFPlugin {
    [string]$Id
    [string]$Name
    [string]$NameDE
    [string]$Description
    [string]$DescriptionDE
    [string]$Author
    [string]$Version
    [string]$MinTGFVersion
    [string]$Category
    [string[]]$Tags
    [string]$RiskLevel  # Safe, Fast, Experimental
    [bool]$Verified
    [bool]$Official
    [int]$Downloads
    [double]$Rating
    [string]$Homepage
    [string]$Repository
    [string[]]$Dependencies
    [hashtable[]]$Tweaks
    [bool]$Enabled
    [datetime]$InstalledDate
}

# Initialize plugin directories
function Initialize-PluginEnvironment {
    $paths = @(
        $script:PluginConfig.InstalledPath,
        $script:PluginConfig.CachePath
    )
    foreach ($path in $paths) {
        if (-not (Test-Path $path)) {
            New-Item -Path $path -ItemType Directory -Force | Out-Null
        }
    }
}

# Get list of installed plugins
function Get-InstalledPlugins {
    $plugins = @()
    $installedPath = $script:PluginConfig.InstalledPath
    
    if (Test-Path $installedPath) {
        $pluginDirs = Get-ChildItem -Path $installedPath -Directory
        
        foreach ($dir in $pluginDirs) {
            $manifestPath = Join-Path $dir.FullName $script:PluginConfig.ManifestFile
            
            if (Test-Path $manifestPath) {
                try {
                    $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
                    
                    $plugin = [TGFPlugin]@{
                        Id = $manifest.id
                        Name = $manifest.name
                        NameDE = $manifest.nameDE
                        Description = $manifest.description
                        DescriptionDE = $manifest.descriptionDE
                        Author = $manifest.author
                        Version = $manifest.version
                        Category = $manifest.category
                        Tags = $manifest.tags
                        RiskLevel = $manifest.riskLevel
                        Verified = $manifest.verified
                        Official = $manifest.official
                        Enabled = $manifest.enabled
                        InstalledDate = if ($manifest.installedDate) { [datetime]$manifest.installedDate } else { (Get-Date) }
                        Tweaks = $manifest.tweaks
                    }
                    
                    $plugins += $plugin
                }
                catch {
                    Write-Warning "Failed to load plugin manifest: $($dir.Name) - $($_.Exception.Message)"
                }
            }
        }
    }
    
    return $plugins
}

# Fetch available plugins from CDN/GitHub with retry and caching
function Get-AvailablePlugins {
    param(
        [switch]$ForceRefresh
    )
    
    Write-Host "[*] Fetching plugin index..." -ForegroundColor Cyan
    
    # Try CDN first with robust request (retry, backoff, caching)
    try {
        $response = Invoke-TGFWebRequest -Uri $script:PluginConfig.PluginIndexUrl `
            -CacheKey "plugin-index" -CacheTTLSec 3600 -MaxRetries 2 -TimeoutSec 10
        
        if ($response) {
            return $response
        }
    }
    catch {
        Write-Host "[*] CDN unavailable, trying GitHub fallback..." -ForegroundColor Yellow
    }
    
    # Fallback to GitHub
    try {
        $response = Invoke-TGFWebRequest -Uri $script:PluginConfig.GitHubIndexUrl `
            -CacheKey "plugin-index-gh" -CacheTTLSec 3600 -MaxRetries 2 -TimeoutSec 10
        
        if ($response) {
            return $response
        }
    }
    catch {
        Write-Host "[*] GitHub unavailable, using local index..." -ForegroundColor Yellow
    }
    
    # Fallback to local
    $localIndexPath = Join-Path $script:ModuleRoot "data\plugins\index.json"
    if (Test-Path $localIndexPath) {
        try {
            return Get-Content $localIndexPath -Raw -Encoding UTF8 | ConvertFrom-Json
        }
        catch {
            Write-Warning "Local plugin index corrupted"
        }
    }
    
    return @{ plugins = @() }
}

# Install a plugin from GitHub
function Install-TGFPlugin {
    param(
        [Parameter(Mandatory)]
        [string]$PluginId,
        
        [switch]$Force
    )
    
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    
    # Check if already installed
    if ((Test-Path $installedPath) -and -not $Force) {
        Write-Warning "Plugin '$PluginId' is already installed. Use -Force to reinstall."
        return @{ Success = $false; Reason = "AlreadyInstalled" }
    }
    
    try {
        # Get plugin info from index
        $index = Get-AvailablePlugins
        $pluginInfo = $index.plugins | Where-Object { $_.id -eq $PluginId }
        
        if (-not $pluginInfo) {
            return @{ Success = $false; Reason = "NotFound"; Message = "Plugin not found in index" }
        }
        
        Write-Host "[*] Installing plugin: $($pluginInfo.name) v$($pluginInfo.version)..." -ForegroundColor Cyan
        
        # Download plugin
        $downloadUrl = $pluginInfo.downloadUrl
        $tempZip = Join-Path $script:PluginConfig.CachePath "$PluginId.zip"
        
        Invoke-WebRequest -Uri $downloadUrl -OutFile $tempZip -TimeoutSec 60
        
        # Extract
        if (Test-Path $installedPath) {
            Remove-Item $installedPath -Recurse -Force
        }
        
        Expand-Archive -Path $tempZip -DestinationPath $installedPath -Force
        
        # Update manifest with install info
        $manifestPath = Join-Path $installedPath "plugin.json"
        if (Test-Path $manifestPath) {
            $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
            $manifest | Add-Member -NotePropertyName "installedDate" -NotePropertyValue (Get-Date).ToString("o") -Force
            $manifest | Add-Member -NotePropertyName "enabled" -NotePropertyValue $true -Force
            $manifest | ConvertTo-Json -Depth 10 | Set-Content $manifestPath -Encoding UTF8
        }
        
        # Cleanup
        Remove-Item $tempZip -Force -ErrorAction SilentlyContinue
        
        Write-Host "[+] Plugin installed successfully!" -ForegroundColor Green
        
        return @{
            Success = $true
            PluginId = $PluginId
            Version = $pluginInfo.version
            Path = $installedPath
        }
    }
    catch {
        Write-Error "Failed to install plugin: $($_.Exception.Message)"
        return @{ Success = $false; Reason = "InstallFailed"; Message = $_.Exception.Message }
    }
}

# Uninstall a plugin
function Uninstall-TGFPlugin {
    param(
        [Parameter(Mandatory)]
        [string]$PluginId
    )
    
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    
    if (-not (Test-Path $installedPath)) {
        Write-Warning "Plugin '$PluginId' is not installed."
        return @{ Success = $false; Reason = "NotInstalled" }
    }
    
    try {
        Remove-Item $installedPath -Recurse -Force
        Write-Host "[+] Plugin '$PluginId' uninstalled successfully." -ForegroundColor Green
        return @{ Success = $true; PluginId = $PluginId }
    }
    catch {
        Write-Error "Failed to uninstall plugin: $($_.Exception.Message)"
        return @{ Success = $false; Reason = "UninstallFailed"; Message = $_.Exception.Message }
    }
}

# Enable/Disable a plugin
function Set-TGFPluginState {
    param(
        [Parameter(Mandatory)]
        [string]$PluginId,
        
        [Parameter(Mandatory)]
        [bool]$Enabled
    )
    
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    $manifestPath = Join-Path $installedPath "plugin.json"
    
    if (-not (Test-Path $manifestPath)) {
        return @{ Success = $false; Reason = "NotInstalled" }
    }
    
    try {
        $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
        $manifest.enabled = $Enabled
        $manifest | ConvertTo-Json -Depth 10 | Set-Content $manifestPath -Encoding UTF8
        
        $state = if ($Enabled) { "enabled" } else { "disabled" }
        Write-Host "[+] Plugin '$PluginId' $state." -ForegroundColor Green
        
        return @{ Success = $true; PluginId = $PluginId; Enabled = $Enabled }
    }
    catch {
        return @{ Success = $false; Reason = "UpdateFailed"; Message = $_.Exception.Message }
    }
}

# Get tweaks from a plugin
function Get-PluginTweaks {
    param(
        [Parameter(Mandatory)]
        [string]$PluginId
    )
    
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    $manifestPath = Join-Path $installedPath "plugin.json"
    
    if (-not (Test-Path $manifestPath)) {
        return @()
    }
    
    try {
        $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
        
        if ($manifest.enabled -eq $false) {
            return @()
        }
        
        return $manifest.tweaks
    }
    catch {
        return @()
    }
}

# Check for plugin updates
function Get-PluginUpdates {
    $installed = Get-InstalledPlugins
    $available = Get-AvailablePlugins -ForceRefresh
    
    $updates = @()
    
    foreach ($plugin in $installed) {
        $latest = $available.plugins | Where-Object { $_.id -eq $plugin.Id }
        
        if ($latest -and ([version]$latest.version -gt [version]$plugin.Version)) {
            $updates += @{
                PluginId = $plugin.Id
                CurrentVersion = $plugin.Version
                LatestVersion = $latest.version
                ChangeLog = $latest.changelog
            }
        }
    }
    
    return $updates
}

# Verify plugin signature (placeholder for future implementation)
function Test-PluginSignature {
    param(
        [Parameter(Mandatory)]
        [string]$PluginPath
    )
    
    # TODO: Implement plugin signature verification
    # For now, just check if manifest exists and is valid JSON
    
    $manifestPath = Join-Path $PluginPath "plugin.json"
    
    if (-not (Test-Path $manifestPath)) {
        return @{ Valid = $false; Reason = "NoManifest" }
    }
    
    try {
        $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
        
        # Basic validation
        if (-not $manifest.id -or -not $manifest.name -or -not $manifest.version) {
            return @{ Valid = $false; Reason = "InvalidManifest" }
        }
        
        return @{ Valid = $true; Verified = $manifest.verified; Official = $manifest.official }
    }
    catch {
        return @{ Valid = $false; Reason = "ParseError"; Message = $_.Exception.Message }
    }
}

# Create a new plugin template
function New-TGFPluginTemplate {
    param(
        [Parameter(Mandatory)]
        [string]$PluginId,
        
        [Parameter(Mandatory)]
        [string]$PluginName,
        
        [string]$Author = "Community",
        
        [string]$OutputPath = (Get-Location).Path
    )
    
    $pluginDir = Join-Path $OutputPath $PluginId
    
    if (Test-Path $pluginDir) {
        Write-Warning "Plugin directory already exists: $pluginDir"
        return
    }
    
    New-Item -Path $pluginDir -ItemType Directory -Force | Out-Null
    
    $manifest = @{
        id = $PluginId
        name = $PluginName
        nameDE = $PluginName
        description = "A community plugin for TGF Tuning Pack 5.0"
        descriptionDE = "Ein Community-Plugin für TGF Tuning Pack 5.0"
        author = $Author
        version = "1.0.0"
        minTGFVersion = "5.0.0"
        category = "general"
        tags = @("community")
        riskLevel = "Safe"
        verified = $false
        official = $false
        homepage = ""
        repository = ""
        dependencies = @()
        tweaks = @(
            @{
                id = "$PluginId-001"
                name = "Example Tweak"
                nameDE = "Beispiel-Tweak"
                description = "This is an example tweak"
                descriptionDE = "Dies ist ein Beispiel-Tweak"
                risk = "Safe"
                recommendation = "Verify"
                tags = @("example")
                scope = @("W10", "W11", "LTSC")
                requiresReboot = $false
                applyCommand = "Write-Host 'Applied!'"
                undoCommand = "Write-Host 'Undone!'"
                probeCommand = "$true"
                confidence = "Medium"
                beginnerSafe = $true
            }
        )
    }
    
    $manifestPath = Join-Path $pluginDir "plugin.json"
    $manifest | ConvertTo-Json -Depth 10 | Set-Content $manifestPath -Encoding UTF8
    
    # Create README
    $readme = @"
# $PluginName

A community plugin for TGF Tuning Pack 5.0.

## Installation

1. Download this plugin
2. Place in your TGF5 plugins folder
3. Restart TGF5

## Tweaks Included

- Example Tweak: Description here

## Author

$Author

## License

MIT
"@
    
    $readmePath = Join-Path $pluginDir "README.md"
    $readme | Set-Content $readmePath -Encoding UTF8
    
    Write-Host "[+] Plugin template created at: $pluginDir" -ForegroundColor Green
    
    return $pluginDir
}

# Initialize on load
Initialize-PluginEnvironment

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Get-InstalledPlugins',
        'Get-AvailablePlugins',
        'Install-TGFPlugin',
        'Uninstall-TGFPlugin',
        'Set-TGFPluginState',
        'Get-PluginTweaks',
        'Get-PluginUpdates',
        'Test-PluginSignature',
        'New-TGFPluginTemplate'
    )
}
