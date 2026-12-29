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
function Get-TGFBundledPluginCatalog {
 @(
  [pscustomobject]@{id='tgf-gaming-check';name='Gaming Checklist';nameDE='Gaming-Checkliste';description='Local checklist for consistent gaming measurements.';descriptionDE='Lokale Checkliste für vergleichbare Gaming-Messungen.';author='TheGeekFreaks';version='1.0.0';category='gaming';tags=@('gaming','benchmark');riskLevel='Safe';status='available';verified=$false;official=$true;rating=0},
  [pscustomobject]@{id='tgf-network-check';name='Network Checklist';nameDE='Netzwerk-Checkliste';description='Local checklist for DNS and latency measurements.';descriptionDE='Lokale Checkliste für DNS- und Latenzmessungen.';author='TheGeekFreaks';version='1.0.0';category='network';tags=@('network','dns');riskLevel='Safe';status='available';verified=$false;official=$true;rating=0},
  [pscustomobject]@{id='tgf-streaming-check';name='Streaming Checklist';nameDE='Streaming-Checkliste';description='Local checklist for recording and streaming.';descriptionDE='Lokale Checkliste für Aufnahme und Streaming.';author='TheGeekFreaks';version='1.0.0';category='streaming';tags=@('streaming','capture');riskLevel='Safe';status='available';verified=$false;official=$true;rating=0}
 )
}
function Test-TGFBundledPlugin {
 param([Parameter(Mandatory)][string]$PluginPath)
 try{
  $dir=Get-Item -LiteralPath $PluginPath -Force -ErrorAction Stop
  if(-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Plugin-Ordner.'}
  $files=@(Get-ChildItem -LiteralPath $PluginPath -Force -ErrorAction Stop)
  if($files.Count -ne 1 -or $files[0].Name -cne 'plugin.json' -or $files[0].PSIsContainer -or ($files[0].Attributes -band [IO.FileAttributes]::ReparsePoint) -or $files[0].Length -gt 16384){throw 'Nur die lokale Datenmanifestdatei ist zulässig.'}
  $m=Get-Content -LiteralPath $files[0].FullName -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
  $def=@(Get-TGFBundledPluginCatalog|Where-Object {$_.id -ceq $m.id})
  if($def.Count -ne 1 -or $dir.Name -cne $m.id){throw 'Unbekanntes Datenplugin.'}
  $keys=@('id','name','nameDE','description','descriptionDE','author','version','category','tags','riskLevel','status','verified','official','rating','enabled','installedDate')
  if(@($m.PSObject.Properties.Name).Count -ne $keys.Count){throw 'Unerwartete Manifestfelder.'}
  foreach($k in $keys){if(@($m.PSObject.Properties.Name|Where-Object {$_ -ceq $k}).Count -ne 1){throw 'Manifestfeld fehlt.'}}
  foreach($k in @('id','name','nameDE','description','descriptionDE','author','version','category','riskLevel','status')){if($m.$k -isnot [string] -or $m.$k -cne $def[0].$k){throw 'Manifestdaten stimmen nicht.'}}
  if($m.verified -isnot [bool] -or $m.verified -ne $false -or $m.official -isnot [bool] -or $m.official -ne $true -or $m.rating -ne 0 -or $m.enabled -isnot [bool] -or $m.tags -isnot [array] -or ($m.tags -join '|') -cne ($def[0].tags -join '|')){throw 'Manifestdaten stimmen nicht.'}
  $date=[datetimeoffset]::MinValue;if($m.installedDate -isnot [string] -or -not [datetimeoffset]::TryParse($m.installedDate,[ref]$date)){throw 'Installationsdatum ungültig.'}
  return @{Valid=$true;Type='BundledData';Message='Mitgelieferte Daten geprüft; kein Plugin-Code.'}
 }catch{return @{Valid=$false;Reason='InvalidBundledData';Message=$_.Exception.Message}}
}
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
                    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
                    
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
        [string]$Search = "",
        [switch]$Online
    )
    if(-not $Online){
        $plugins=@(Get-TGFBundledPluginCatalog | Where-Object {($Category -eq 'all' -or $_.category -eq $Category) -and (-not $Search -or $_.name -like "*$Search*" -or $_.nameDE -like "*$Search*" -or $_.descriptionDE -like "*$Search*")})
        return @{plugins=$plugins;totalCount=$plugins.Count;categories=@('gaming','network','streaming');source='bundled'}
    }
    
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
    param([Parameter(Mandatory)][string]$PluginId, [switch]$Force, [switch]$Online)
    if ($PluginId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { return @{ Success = $false; Reason = 'InvalidId' } }
    $destination = Join-Path $script:PluginConfig.InstalledPath $PluginId
    if (Test-Path -LiteralPath $destination) { return @{ Success = $false; Reason = 'AlreadyInstalled'; Message = 'Existing plugin was kept.' } }
    $builtIn=@(Get-TGFBundledPluginCatalog|Where-Object {$_.id -ceq $PluginId})
    if($builtIn.Count -eq 1){
        try{
            $null=New-Item -ItemType Directory -Path $destination -ErrorAction Stop
            $manifest=$builtIn[0]|Select-Object *
            $manifest|Add-Member -NotePropertyName enabled -NotePropertyValue $false
            $manifest|Add-Member -NotePropertyName installedDate -NotePropertyValue ([datetimeoffset]::UtcNow.ToString('o'))
            $manifest|ConvertTo-Json -Depth 5|Set-Content -LiteralPath (Join-Path $destination 'plugin.json') -Encoding UTF8 -ErrorAction Stop
            $check=Test-TGFBundledPlugin $destination;if(-not $check.Valid){throw $check.Message}
            return @{Success=$true;PluginId=$PluginId;Path=$destination;Message='Lokale Daten installiert; keine Netzverbindung und kein Plugin-Code.'}
        }catch{return @{Success=$false;Reason='InstallFailed';Message=$_.Exception.Message}}
    }
    if(-not $Online){return @{Success=$false;Reason='NotBundled';Message='Online-Installation nur nach ausdrücklicher Auswahl.'}}
    $zip = Join-Path $script:PluginConfig.CachePath ([guid]::NewGuid().ToString() + '.zip')
    $stage = Join-Path $script:PluginConfig.CachePath ([guid]::NewGuid().ToString())
    try {
        $index = Get-AvailablePlugins -Online
        $info = @($index.plugins | Where-Object { $_.id -eq $PluginId })
        if ($info.Count -ne 1) { throw 'Plugin not found or duplicated in index.' }
        $uri = $null
        if (-not [uri]::TryCreate([string]$info[0].downloadUrl, [UriKind]::Absolute, [ref]$uri) -or $uri.Scheme -ne 'https') { throw 'Plugin download URL is missing or is not HTTPS.' }
        Invoke-WebRequest -UseBasicParsing -Uri $uri.AbsoluteUri -OutFile $zip -TimeoutSec 60 -ErrorAction Stop
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [System.IO.Compression.ZipFile]::OpenRead($zip)
        try {
            foreach ($entry in $archive.Entries) {
                $name = $entry.FullName.Replace('\','/')
                if ($name.StartsWith('/') -or $name -match '(^|/)\.\.(/|$)' -or $name -match '(^|/)[^/]*:') { throw 'Unsafe path in plugin archive.' }
            }
        } finally { $archive.Dispose() }
        Expand-Archive -LiteralPath $zip -DestinationPath $stage -ErrorAction Stop
        $verification = Test-PluginSignature -PluginPath $stage
        if (-not $verification.Valid) { throw "Plugin verification failed: $($verification.Reason) $($verification.Status)" }
        $manifestPath = Join-Path $stage 'plugin.json'
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if ($manifest.id -ne $PluginId) { throw 'Plugin ID does not match the requested ID.' }
        $manifest | Add-Member -NotePropertyName enabled -NotePropertyValue $false -Force
        $manifest | Add-Member -NotePropertyName installedDate -NotePropertyValue (Get-Date).ToString('o') -Force
        $manifest | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $manifestPath -Encoding UTF8 -ErrorAction Stop
        Move-Item -LiteralPath $stage -Destination $destination -ErrorAction Stop
        return @{ Success = $true; PluginId = $PluginId; Path = $destination; Message = 'Installed disabled. Explicit execution consent is required.' }
    } catch { return @{ Success = $false; Reason = 'InstallFailed'; Message = $_.Exception.Message } }
    finally {
        if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
# Uninstall a plugin
function Uninstall-TGFPlugin {
    param(
        [Parameter(Mandatory)]
        [string]$PluginId
    )
    
    if ($PluginId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { throw 'Invalid plugin ID' }
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    
    if (-not (Test-Path $installedPath)) {
        Write-Warning "Plugin '$PluginId' is not installed."
        return @{ Success = $false; Reason = "NotInstalled" }
    }
    if(@(Get-TGFBundledPluginCatalog|Where-Object {$_.id -ceq $PluginId}).Count -eq 1){
        $check=Test-TGFBundledPlugin -PluginPath $installedPath
        if(-not $check.Valid){return @{Success=$false;Reason='InvalidBundledData';Message='Veränderte Daten bleiben erhalten.'}}
        try{
            Remove-Item -LiteralPath (Join-Path $installedPath 'plugin.json') -Force -ErrorAction Stop
            Remove-Item -LiteralPath $installedPath -ErrorAction Stop
            $script:LoadedPlugins.Remove($PluginId)
            return @{Success=$true;PluginId=$PluginId}
        }catch{return @{Success=$false;Reason='UninstallFailed';Message=$_.Exception.Message}}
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
    
    if ($PluginId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { throw 'Invalid plugin ID' }
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    $manifestPath = Join-Path $installedPath "plugin.json"
    
    if (-not (Test-Path $manifestPath)) {
        return @{ Success = $false; Reason = "NotInstalled" }
    }
    
    try {
        if(@(Get-TGFBundledPluginCatalog|Where-Object {$_.id -ceq $PluginId}).Count -eq 1 -and -not (Test-TGFBundledPlugin $installedPath).Valid){throw 'Veränderte Daten bleiben erhalten.'}
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $manifest | Add-Member -NotePropertyName enabled -NotePropertyValue $Enabled -Force
        $manifest | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $manifestPath -Encoding UTF8 -ErrorAction Stop
        if (-not $Enabled) { $script:LoadedPlugins.Remove($PluginId) }
        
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
    
    if ($PluginId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { throw 'Invalid plugin ID' }
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    $manifestPath = Join-Path $installedPath "plugin.json"
    
    if (-not (Test-Path $manifestPath)) {
        return @()
    }
    
    try {
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        
        if ($manifest.enabled -eq $false) {
            return @()
        }
        
        if (-not $script:LoadedPlugins.ContainsKey($PluginId)) { return @() }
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
    param([Parameter(Mandatory)][string]$PluginPath)
    try {
        $manifestPath = Join-Path $PluginPath 'plugin.json'
        if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { return @{ Valid = $false; Reason = 'NoManifest' } }
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if (-not $manifest.id -or -not $manifest.name -or -not $manifest.version) { return @{ Valid = $false; Reason = 'InvalidManifest' } }
        $scripts = @(Get-ChildItem -LiteralPath $PluginPath -File -Recurse -ErrorAction Stop | Where-Object { $_.Extension -in @('.ps1', '.psm1', '.psd1') })
        if (-not $scripts.Count) { return @{ Valid = $false; Reason = 'NoScript'; Message = 'No signed script found.' } }
        $unsigned = $null
        foreach ($scriptFile in $scripts) {
            $signature = Get-AuthenticodeSignature -LiteralPath $scriptFile.FullName -ErrorAction Stop
            if ($signature.Status -eq 'NotSigned') { $unsigned = $scriptFile.FullName; continue }
            if ($signature.Status -ne 'Valid') { return @{ Valid = $false; Reason = 'InvalidSignature'; Status = [string]$signature.Status; Path = $scriptFile.FullName } }
        }
        if ($unsigned) { return @{ Valid = $false; Reason = 'InvalidSignature'; Status = 'NotSigned'; Path = $unsigned } }
        return @{ Valid = $true; Verified = $true; Official = $false }
    } catch { return @{ Valid = $false; Reason = 'VerificationError'; Message = $_.Exception.Message } }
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
        [string]$PluginId,
        [switch]$AllowUnsignedLocal,
        [switch]$ConfirmExecution
    )
    
    if (-not $ConfirmExecution) { return @{ Success = $false; Error = "Explicit execution consent required" } }
    if ($PluginId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { return @{ Success = $false; Error = "Invalid plugin ID" } }
    if ($PluginId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { throw 'Invalid plugin ID' }
    $installedPath = Join-Path $script:PluginConfig.InstalledPath $PluginId
    $manifestPath = Join-Path $installedPath "plugin.json"
    $mainScript = Join-Path $installedPath "main.ps1"
    
    if (-not (Test-Path $manifestPath)) {
        return @{ Success = $false; Error = "Plugin not installed: $PluginId" }
    }
    
    try {
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        
        if ($manifest.enabled -eq $false) {
            return @{ Success = $false; Error = "Plugin is disabled" }
        }
        
        if ($PluginId -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$' -or $manifest.id -ne $PluginId) { return @{ Success = $false; Error = 'Invalid plugin ID' } }
        $bundled=Test-TGFBundledPlugin -PluginPath $installedPath
        if($bundled.Valid){
            $actions=@([pscustomobject]@{Id='show';Name='Checkliste anzeigen'})
            $script:LoadedPlugins[$PluginId]=@{Id=$PluginId;Path=$installedPath;BundledData=$true;Actions=$actions;HasMainScript=$false;Initialized=$true}
            return @{Success=$true;PluginId=$PluginId;HasMainScript=$false;Actions=$actions;Initialized=$true;Type='BundledData'}
        }
        if(@(Get-TGFBundledPluginCatalog|Where-Object {$_.id -ceq $PluginId}).Count -eq 1){return @{Success=$false;Error='Das mitgelieferte Datenplugin wurde verändert.'}}
        $verification = Test-PluginSignature -PluginPath $installedPath
        if (-not $verification.Valid) {
            return @{ Success = $false; Error = "Plugin verification failed: $($verification.Reason) $($verification.Status)" }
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
                $pluginInstance.ScriptHash = (Get-FileHash -LiteralPath $mainScript -Algorithm SHA256 -ErrorAction Stop).Hash
                
                # Try to get plugin info (actions, etc.)
                Push-Location $installedPath
                $null = . $mainScript
                
                if (Get-Command "Get-PluginInfo" -ErrorAction SilentlyContinue) {
                    $info = Get-PluginInfo
                    $pluginInstance.Actions = $info.Actions
                    $pluginInstance.Config = $info.Config
                }
                
                if (Get-Command "Initialize-Plugin" -ErrorAction SilentlyContinue) {
                    $initResult = Initialize-Plugin
                    $pluginInstance.Initialized = $initResult.Success -eq $true
                    if (-not $pluginInstance.Initialized) { throw "Plugin initialization failed" }
                }
                
                Pop-Location
            } catch {
                Pop-Location
                Write-Warning "Plugin initialization failed: $_"
                return @{ Success = $false; Error = "Plugin initialization failed: $($_.Exception.Message)" }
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
    if($plugin.BundledData){
        $check=Test-TGFBundledPlugin -PluginPath $plugin.Path
        if(-not $check.Valid){return @{Success=$false;Error='Das lokale Datenplugin wurde verändert. Erneut installieren.'}}
        $state=Get-Content -LiteralPath (Join-Path $plugin.Path 'plugin.json') -Raw -Encoding UTF8|ConvertFrom-Json
        if(-not $state.enabled -or $Action -cne 'show' -or $Parameters.Count){return @{Success=$false;Error='Unbekannte oder deaktivierte Aktion.'}}
        $message=switch -CaseSensitive ($PluginId){
          'tgf-gaming-check' {'Gleiche Szene und Einstellungen vergleichen; mehrere Durchläufe und Frametimes dokumentieren; Hintergrundlast und Temperaturen beachten.'}
          'tgf-network-check' {'DNS-Anbieter mehrfach getrennt testen; Leerlauf-Latenz und Paketverlust prüfen; DNS-Suche nicht mit Spiel-Ping verwechseln.'}
          'tgf-streaming-check' {'Encoder-Auslastung, ausgelassene Frames und Audio-Synchronität prüfen; nach Änderungen eine vergleichbare Aufnahme kontrollieren.'}
          default {return @{Success=$false;Error='Unbekanntes Datenplugin.'}}
        }
        return @{Success=$true;Message=$message;Type='BundledData'}
    }
    
    if (-not $plugin.HasMainScript) {
        return @{ Success = $false; Error = "Plugin has no main.ps1 - tweaks only" }
    }
    
    if ((Get-FileHash -LiteralPath $plugin.ScriptPath -Algorithm SHA256 -ErrorAction Stop).Hash -ne $plugin.ScriptHash) { return @{ Success = $false; Error = "Plugin script changed after consent. Reload and verify it." } }
    try {
        Push-Location $plugin.Path
        $null = . $plugin.ScriptPath
        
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
    
    if ((Get-FileHash -LiteralPath $plugin.ScriptPath -Algorithm SHA256 -ErrorAction Stop).Hash -ne $plugin.ScriptHash) { return @{ Success = $false; Error = "Plugin script changed after consent. Reload and verify it." } }
    try {
        Push-Location $plugin.Path
        $null = . $plugin.ScriptPath
        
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
        'Get-TGFBundledPluginCatalog',
        'Test-TGFBundledPlugin',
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
