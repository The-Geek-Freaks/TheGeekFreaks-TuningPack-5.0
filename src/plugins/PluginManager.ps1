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
# Import APIClient for REST API access
. (Join-Path $script:ModuleRoot "core\APIClient.ps1")

# Configuration
$script:PluginConfig = @{
    InstalledPath = Join-Path $env:LOCALAPPDATA "TGF5\plugins\installed"
    CachePath = Join-Path $env:LOCALAPPDATA "TGF5\plugins\cache"
    ManifestFile = "plugin.json"
    # REST API & CDN (same server)
    APIBaseUrl = "https://tp5.tgfsense.work"
    CDNBaseUrl = "https://tp5.tgfsense.work"
    PluginsUrl = "https://tp5.tgfsense.work/plugins"
    PluginIndexUrl = "https://tp5.tgfsense.work/plugins/index.json"
    UpdatesUrl = "https://tp5.tgfsense.work/updates"
    NewsUrl = "https://tp5.tgfsense.work/news"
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
    [object[]]$Tweaks  # PSCustomObject from JSON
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
    
    # Ensure InstalledPath is set (fallback if config not loaded)
    $installedPath = if ($script:PluginConfig -and $script:PluginConfig.InstalledPath) {
        $script:PluginConfig.InstalledPath
    } else {
        Join-Path $env:LOCALAPPDATA "TGF5\plugins\installed"
    }
    
    if ($installedPath -and (Test-Path $installedPath)) {
        $pluginDirs = Get-ChildItem -Path $installedPath -Directory
        $manifestFile = if ($script:PluginConfig -and $script:PluginConfig.ManifestFile) { $script:PluginConfig.ManifestFile } else { "plugin.json" }
        
        foreach ($dir in $pluginDirs) {
            $manifestPath = Join-Path $dir.FullName $manifestFile
            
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

# Fetch available plugins from REST API with fallback to CDN
function Get-AvailablePlugins {
    param(
        [switch]$ForceRefresh,
        [string]$Category = "all",
        [string]$SortBy = "downloads",
        [string]$Search = ""
    )
    
    Write-Host "[*] Fetching plugin store..." -ForegroundColor Cyan
    
    # Try REST API first (primary source)
    try {
        $apiResult = Get-TGFPluginStoreAPI -Category $Category -SortBy $SortBy -Search $Search
        
        if ($apiResult.Success -and $null -ne $apiResult.Plugins) {
            $pluginCount = @($apiResult.Plugins).Count
            Write-Host "[+] Loaded $pluginCount plugins from API" -ForegroundColor Green
            return @{
                plugins = $apiResult.Plugins
                totalCount = $apiResult.TotalCount
                categories = $apiResult.Categories
                source = "api"
            }
        }
    }
    catch {
        Write-Host "[*] REST API unavailable, trying CDN..." -ForegroundColor Yellow
    }
    
    # Fallback to CDN static index
    try {
        $response = Invoke-TGFWebRequest -Uri $script:PluginConfig.PluginIndexUrl `
            -CacheKey "plugin-index-cdn" -CacheTTLSec 3600 -MaxRetries 2 -TimeoutSec 10
        
        if ($response) {
            Write-Host "[+] Loaded plugins from CDN" -ForegroundColor Green
            $response | Add-Member -NotePropertyName "source" -NotePropertyValue "cdn" -Force
            return $response
        }
    }
    catch {
        Write-Host "[*] CDN unavailable, using local index..." -ForegroundColor Yellow
    }
    
    # Fallback to local
    if ($script:ModuleRoot) {
        $localIndexPath = Join-Path $script:ModuleRoot "data\plugins\index.json"
    } else {
        $localIndexPath = Join-Path (Split-Path -Parent $PSScriptRoot) "data\plugins\index.json"
    }
    if (Test-Path $localIndexPath) {
        try {
            $local = Get-Content $localIndexPath -Raw -Encoding UTF8 | ConvertFrom-Json
            Write-Host "[+] Loaded plugins from local index" -ForegroundColor Green
            $local | Add-Member -NotePropertyName "source" -NotePropertyValue "local" -Force
            return $local
        }
        catch {
            Write-Warning "Local plugin index corrupted"
        }
    }
    
    return @{ plugins = @(); source = "none" }
}

# Install a plugin from CDN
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

#region Plugin Runtime - Mod-like execution

# Loaded plugin instances (runtime state)
$script:LoadedPlugins = @{}

function Import-TGFPlugin {
    <#
    .SYNOPSIS
        Load and initialize a plugin for execution
    .DESCRIPTION
        Loads main.ps1, calls Initialize-Plugin, and registers the plugin for runtime use
    #>
    param(
        [Parameter(Mandatory)]
        [string]$PluginId
    )
    
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    $manifestPath = Join-Path $installedPath "plugin.json"
    $mainScript = Join-Path $installedPath "main.ps1"
    
    if (-not (Test-Path $manifestPath)) {
        return @{ Success = $false; Error = "Plugin not installed: $PluginId" }
    }
    
    try {
        $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
        
        if ($manifest.enabled -eq $false) {
            return @{ Success = $false; Error = "Plugin is disabled" }
        }
        
        # Check if main.ps1 exists (for mod-like plugins)
        $hasMainScript = Test-Path $mainScript
        
        $pluginInstance = @{
            Id = $PluginId
            Manifest = $manifest
            Path = $installedPath
            HasMainScript = $hasMainScript
            Initialized = $false
            Actions = @()
            UIPanel = $null
        }
        
        # Load and initialize main.ps1 if exists
        if ($hasMainScript) {
            try {
                # Create isolated scope for plugin
                $pluginScope = [scriptblock]::Create((Get-Content $mainScript -Raw))
                
                # Store script block for later execution
                $pluginInstance.ScriptBlock = $pluginScope
                $pluginInstance.ScriptPath = $mainScript
                
                # Try to get plugin info (actions, etc.)
                Push-Location $installedPath
                . $mainScript
                
                if (Get-Command "Get-PluginInfo" -ErrorAction SilentlyContinue) {
                    $info = Get-PluginInfo
                    $pluginInstance.Actions = $info.Actions
                    $pluginInstance.Config = $info.Config
                }
                
                if (Get-Command "Initialize-Plugin" -ErrorAction SilentlyContinue) {
                    $initResult = Initialize-Plugin
                    $pluginInstance.Initialized = $initResult.Success -eq $true
                }
                
                Pop-Location
            } catch {
                Pop-Location
                Write-Warning "Plugin initialization failed: $_"
                $pluginInstance.InitError = $_.Exception.Message
            }
        }
        
        # Store in loaded plugins
        $script:LoadedPlugins[$PluginId] = $pluginInstance
        
        return @{
            Success = $true
            PluginId = $PluginId
            HasMainScript = $hasMainScript
            Actions = $pluginInstance.Actions
            Initialized = $pluginInstance.Initialized
        }
    } catch {
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Invoke-TGFPluginAction {
    <#
    .SYNOPSIS
        Execute a plugin action
    .DESCRIPTION
        Calls Invoke-PluginAction in the plugin's context with the specified action
    #>
    param(
        [Parameter(Mandatory)]
        [string]$PluginId,
        
        [Parameter(Mandatory)]
        [string]$Action,
        
        [hashtable]$Parameters = @{},
        
        [switch]$DryRun
    )
    
    # Check if plugin is loaded
    if (-not $script:LoadedPlugins.ContainsKey($PluginId)) {
        $loadResult = Import-TGFPlugin -PluginId $PluginId
        if (-not $loadResult.Success) {
            return $loadResult
        }
    }
    
    $plugin = $script:LoadedPlugins[$PluginId]
    
    if (-not $plugin.HasMainScript) {
        return @{ Success = $false; Error = "Plugin has no main.ps1 - tweaks only" }
    }
    
    try {
        Push-Location $plugin.Path
        . $plugin.ScriptPath
        
        $params = $Parameters.Clone()
        $params['Action'] = $Action
        $params['DryRun'] = $DryRun.IsPresent
        
        if (Get-Command "Invoke-PluginAction" -ErrorAction SilentlyContinue) {
            $result = Invoke-PluginAction -Parameters $params
            Pop-Location
            return $result
        } else {
            Pop-Location
            return @{ Success = $false; Error = "Plugin missing Invoke-PluginAction function" }
        }
    } catch {
        Pop-Location
        return @{ Success = $false; Error = $_.Exception.Message }
    }
}

function Get-TGFPluginUI {
    <#
    .SYNOPSIS
        Get custom UI panel from plugin (if available)
    .DESCRIPTION
        Calls Get-PluginUI in the plugin's context to get a WPF panel
    #>
    param(
        [Parameter(Mandatory)]
        [string]$PluginId
    )
    
    if (-not $script:LoadedPlugins.ContainsKey($PluginId)) {
        $loadResult = Import-TGFPlugin -PluginId $PluginId
        if (-not $loadResult.Success) { return $null }
    }
    
    $plugin = $script:LoadedPlugins[$PluginId]
    
    if (-not $plugin.HasMainScript) { return $null }
    
    try {
        Push-Location $plugin.Path
        . $plugin.ScriptPath
        
        if (Get-Command "Get-PluginUI" -ErrorAction SilentlyContinue) {
            $ui = Get-PluginUI
            Pop-Location
            return $ui
        }
        Pop-Location
        return $null
    } catch {
        Pop-Location
        return $null
    }
}

function Get-LoadedPlugins {
    return $script:LoadedPlugins
}

function Initialize-AllPlugins {
    <#
    .SYNOPSIS
        Load and initialize all enabled plugins
    #>
    $installed = Get-InstalledPlugins
    $results = @()
    
    foreach ($plugin in $installed) {
        if ($plugin.Enabled) {
            $result = Import-TGFPlugin -PluginId $plugin.Id
            $results += @{
                PluginId = $plugin.Id
                Success = $result.Success
                HasActions = ($result.Actions.Count -gt 0)
            }
        }
    }
    
    return $results
}

#endregion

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
        'New-TGFPluginTemplate',
        'Import-TGFPlugin',
        'Invoke-TGFPluginAction',
        'Get-TGFPluginUI',
        'Get-LoadedPlugins',
        'Initialize-AllPlugins'
    )
}
