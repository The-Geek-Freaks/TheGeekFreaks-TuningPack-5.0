#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - App Installer Module
.DESCRIPTION
    WinGet and Chocolatey integration for software installation.
    Provides curated app lists for gaming, productivity, and development.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

# ═══════════════════════════════════════════════════════════════════════════════
# APP CATALOG - Curated Software Lists
# ═══════════════════════════════════════════════════════════════════════════════

$script:AppCatalog = @{
    Gaming = @(
        @{ Name = "Steam"; WinGet = "Valve.Steam"; Choco = "steam"; Icon = "[Game]" }
        @{ Name = "Discord"; WinGet = "Discord.Discord"; Choco = "discord"; Icon = "[Chat]" }
        @{ Name = "Epic Games Launcher"; WinGet = "EpicGames.EpicGamesLauncher"; Choco = "epicgameslauncher"; Icon = "[Game]" }
        @{ Name = "GOG Galaxy"; WinGet = "GOG.Galaxy"; Choco = "goggalaxy"; Icon = "[Game]" }
        @{ Name = "Battle.net"; WinGet = "Blizzard.BattleNet"; Choco = "battle.net"; Icon = "[Game]" }
        @{ Name = "EA App"; WinGet = "ElectronicArts.EADesktop"; Choco = "ea-app"; Icon = "[Game]" }
        @{ Name = "Ubisoft Connect"; WinGet = "Ubisoft.Connect"; Choco = "ubisoft-connect"; Icon = "[Game]" }
        @{ Name = "MSI Afterburner"; WinGet = "Guru3D.Afterburner"; Choco = "msiafterburner"; Icon = "[Tool]" }
        @{ Name = "RTSS"; WinGet = "Guru3D.RTSS"; Choco = "rtss"; Icon = "[Tool]" }
        @{ Name = "HWiNFO"; WinGet = "REALiX.HWiNFO"; Choco = "hwinfo"; Icon = "[Info]" }
        @{ Name = "GPU-Z"; WinGet = "TechPowerUp.GPU-Z"; Choco = "gpu-z"; Icon = "[Info]" }
        @{ Name = "CPU-Z"; WinGet = "CPUID.CPU-Z"; Choco = "cpu-z"; Icon = "[Info]" }
    )
    
    Browsers = @(
        @{ Name = "Firefox"; WinGet = "Mozilla.Firefox"; Choco = "firefox"; Icon = "[Web]" }
        @{ Name = "Brave"; WinGet = "Brave.Brave"; Choco = "brave"; Icon = "[Web]" }
        @{ Name = "Chrome"; WinGet = "Google.Chrome"; Choco = "googlechrome"; Icon = "[Web]" }
        @{ Name = "Vivaldi"; WinGet = "Vivaldi.Vivaldi"; Choco = "vivaldi"; Icon = "[Web]" }
        @{ Name = "LibreWolf"; WinGet = "LibreWolf.LibreWolf"; Choco = "librewolf"; Icon = "[Web]" }
        @{ Name = "Ungoogled Chromium"; WinGet = "eloston.ungoogled-chromium"; Choco = "ungoogled-chromium"; Icon = "[Web]" }
    )
    
    Multimedia = @(
        @{ Name = "VLC"; WinGet = "VideoLAN.VLC"; Choco = "vlc"; Icon = "[Media]" }
        @{ Name = "Spotify"; WinGet = "Spotify.Spotify"; Choco = "spotify"; Icon = "[Music]" }
        @{ Name = "OBS Studio"; WinGet = "OBSProject.OBSStudio"; Choco = "obs-studio"; Icon = "[Stream]" }
        @{ Name = "Handbrake"; WinGet = "HandBrake.HandBrake"; Choco = "handbrake"; Icon = "[Video]" }
        @{ Name = "Audacity"; WinGet = "Audacity.Audacity"; Choco = "audacity"; Icon = "[Audio]" }
        @{ Name = "GIMP"; WinGet = "GIMP.GIMP"; Choco = "gimp"; Icon = "[Image]" }
        @{ Name = "ImageGlass"; WinGet = "DuongDieuPhap.ImageGlass"; Choco = "imageglass"; Icon = "[Image]" }
        @{ Name = "ShareX"; WinGet = "ShareX.ShareX"; Choco = "sharex"; Icon = "[Screen]" }
    )
    
    Utilities = @(
        @{ Name = "7-Zip"; WinGet = "7zip.7zip"; Choco = "7zip"; Icon = "[Zip]" }
        @{ Name = "Everything"; WinGet = "voidtools.Everything"; Choco = "everything"; Icon = "[Search]" }
        @{ Name = "Notepad++"; WinGet = "Notepad++.Notepad++"; Choco = "notepadplusplus"; Icon = "[Edit]" }
        @{ Name = "PowerToys"; WinGet = "Microsoft.PowerToys"; Choco = "powertoys"; Icon = "[Tool]" }
        @{ Name = "WinRAR"; WinGet = "RARLab.WinRAR"; Choco = "winrar"; Icon = "[Zip]" }
        @{ Name = "Bitwarden"; WinGet = "Bitwarden.Bitwarden"; Choco = "bitwarden"; Icon = "[Pass]" }
        @{ Name = "KeePassXC"; WinGet = "KeePassXCTeam.KeePassXC"; Choco = "keepassxc"; Icon = "[Pass]" }
        @{ Name = "TreeSize Free"; WinGet = "JAMSoftware.TreeSize.Free"; Choco = "treesizefree"; Icon = "[Disk]" }
        @{ Name = "Bulk Crap Uninstaller"; WinGet = "Klocman.BulkCrapUninstaller"; Choco = "bulk-crap-uninstaller"; Icon = "[Clean]" }
        @{ Name = "Autoruns"; WinGet = "Microsoft.Sysinternals.Autoruns"; Choco = "autoruns"; Icon = "[Boot]" }
    )
    
    Development = @(
        @{ Name = "VS Code"; WinGet = "Microsoft.VisualStudioCode"; Choco = "vscode"; Icon = "[Dev]" }
        @{ Name = "Git"; WinGet = "Git.Git"; Choco = "git"; Icon = "[Git]" }
        @{ Name = "GitHub Desktop"; WinGet = "GitHub.GitHubDesktop"; Choco = "github-desktop"; Icon = "[Git]" }
        @{ Name = "Windows Terminal"; WinGet = "Microsoft.WindowsTerminal"; Choco = "microsoft-windows-terminal"; Icon = "[Term]" }
        @{ Name = "Python"; WinGet = "Python.Python.3.12"; Choco = "python"; Icon = "[Dev]" }
        @{ Name = "Node.js LTS"; WinGet = "OpenJS.NodeJS.LTS"; Choco = "nodejs-lts"; Icon = "[Dev]" }
        @{ Name = "Docker Desktop"; WinGet = "Docker.DockerDesktop"; Choco = "docker-desktop"; Icon = "[Dev]" }
        @{ Name = "Postman"; WinGet = "Postman.Postman"; Choco = "postman"; Icon = "[API]" }
    )
    
    Communication = @(
        @{ Name = "Telegram"; WinGet = "Telegram.TelegramDesktop"; Choco = "telegram"; Icon = "[Chat]" }
        @{ Name = "Signal"; WinGet = "OpenWhisperSystems.Signal"; Choco = "signal"; Icon = "[Chat]" }
        @{ Name = "Zoom"; WinGet = "Zoom.Zoom"; Choco = "zoom"; Icon = "[Meet]" }
        @{ Name = "Microsoft Teams"; WinGet = "Microsoft.Teams"; Choco = "microsoft-teams"; Icon = "[Meet]" }
        @{ Name = "Slack"; WinGet = "SlackTechnologies.Slack"; Choco = "slack"; Icon = "[Work]" }
        @{ Name = "TeamSpeak"; WinGet = "TeamSpeakSystems.TeamSpeakClient"; Choco = "teamspeak"; Icon = "[Voice]" }
    )
}

# ═══════════════════════════════════════════════════════════════════════════════
# PACKAGE MANAGER DETECTION
# ═══════════════════════════════════════════════════════════════════════════════

function Test-TGFWinGet {
    try {
        $null = Get-Command winget -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Test-TGFChocolatey {
    try {
        $null = Get-Command choco -ErrorAction Stop
        return $true
    } catch {
        return $false
    }
}

function Get-TGFPackageManagerStatus {
    return @{
        WinGet = Test-TGFWinGet
        Chocolatey = Test-TGFChocolatey
        Preferred = if (Test-TGFWinGet) { "WinGet" } elseif (Test-TGFChocolatey) { "Chocolatey" } else { $null }
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# INSTALLATION FUNCTIONS
# ═══════════════════════════════════════════════════════════════════════════════

function Install-TGFWinGet {
    <#
    .SYNOPSIS
        Installs WinGet if not present (requires App Installer from Store)
    #>
    try {
        $progressPreference = 'SilentlyContinue'
        
        # Check if already installed
        if (Test-TGFWinGet) {
            Write-Host "WinGet is already installed" -ForegroundColor Green
            return $true
        }
        
        # Try to install via Add-AppxPackage
        Write-Host "Installing WinGet..." -ForegroundColor Cyan
        
        # Download latest release
        $latestUrl = "https://aka.ms/getwinget"
        $tempPath = Join-Path $env:TEMP "Microsoft.DesktopAppInstaller.msixbundle"
        
        Invoke-WebRequest -Uri $latestUrl -OutFile $tempPath -UseBasicParsing
        Add-AppxPackage -Path $tempPath -ErrorAction Stop
        
        Remove-Item $tempPath -Force -ErrorAction SilentlyContinue
        
        return Test-TGFWinGet
    } catch {
        Write-Warning "Failed to install WinGet: $_"
        return $false
    }
}

function Install-TGFChocolatey {
    <#
    .SYNOPSIS
        Installs Chocolatey package manager
    #>
    try {
        if (Test-TGFChocolatey) {
            Write-Host "Chocolatey is already installed" -ForegroundColor Green
            return $true
        }
        
        Write-Host "Installing Chocolatey..." -ForegroundColor Cyan
        
        Set-ExecutionPolicy Bypass -Scope Process -Force
        [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
        $installScript = (New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1')
        $scriptBlock = [ScriptBlock]::Create($installScript)
        & $scriptBlock
        
        # Refresh PATH
        $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
        
        return Test-TGFChocolatey
    } catch {
        Write-Warning "Failed to install Chocolatey: $_"
        return $false
    }
}

function Install-TGFApp {
    <#
    .SYNOPSIS
        Installs an application using WinGet or Chocolatey
    .PARAMETER App
        App object from catalog with WinGet and Choco IDs
    .PARAMETER PreferredManager
        Preferred package manager (WinGet or Chocolatey)
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$App,
        
        [ValidateSet("WinGet", "Chocolatey")]
        [string]$PreferredManager = "WinGet"
    )
    
    $result = @{
        App = $App.Name
        Success = $false
        Manager = $null
        Message = ""
    }
    
    try {
        if ($PreferredManager -eq "WinGet" -and (Test-TGFWinGet) -and $App.WinGet) {
            Write-Host "Installing $($App.Name) via WinGet..." -ForegroundColor Cyan
            $process = Start-Process -FilePath "winget" -ArgumentList "install", "--id", $App.WinGet, "--accept-source-agreements", "--accept-package-agreements", "-h" -Wait -PassThru -NoNewWindow
            $result.Success = ($process.ExitCode -eq 0)
            $result.Manager = "WinGet"
        }
        elseif ((Test-TGFChocolatey) -and $App.Choco) {
            Write-Host "Installing $($App.Name) via Chocolatey..." -ForegroundColor Cyan
            $process = Start-Process -FilePath "choco" -ArgumentList "install", $App.Choco, "-y", "--no-progress" -Wait -PassThru -NoNewWindow
            $result.Success = ($process.ExitCode -eq 0)
            $result.Manager = "Chocolatey"
        }
        elseif ((Test-TGFWinGet) -and $App.WinGet) {
            Write-Host "Installing $($App.Name) via WinGet (fallback)..." -ForegroundColor Cyan
            $process = Start-Process -FilePath "winget" -ArgumentList "install", "--id", $App.WinGet, "--accept-source-agreements", "--accept-package-agreements", "-h" -Wait -PassThru -NoNewWindow
            $result.Success = ($process.ExitCode -eq 0)
            $result.Manager = "WinGet"
        }
        else {
            $result.Message = "No package manager available"
        }
        
        $result.Message = if ($result.Success) { "Installed successfully" } elseif ($result.Manager) { "Installation failed with exit code $($process.ExitCode)" } else { "No package manager available" }
    }
    catch {
        $result.Message = "Error: $_"
    }
    
    return $result
}

function Install-TGFAppBatch {
    <#
    .SYNOPSIS
        Installs multiple applications
    .PARAMETER Apps
        Array of app objects from catalog
    .PARAMETER PreferredManager
        Preferred package manager
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [array]$Apps,
        
        [ValidateSet("WinGet", "Chocolatey")]
        [string]$PreferredManager = "WinGet"
    )
    
    $results = @()
    $total = $Apps.Count
    $current = 0
    
    foreach ($app in $Apps) {
        $current++
        Write-Progress -Activity "Installing Apps" -Status "$current of $total : $($app.Name)" -PercentComplete (($current / $total) * 100)
        
        $result = Install-TGFApp -App $app -PreferredManager $PreferredManager
        $results += $result
    }
    
    Write-Progress -Activity "Installing Apps" -Completed
    
    return $results
}

function Get-TGFAppCatalog {
    return $script:AppCatalog
}

function Get-TGFInstalledApps {
    <#
    .SYNOPSIS
        Gets list of installed applications via WinGet
    #>
    if (-not (Test-TGFWinGet)) {
        return @()
    }
    
    try {
        $installed = winget list --accept-source-agreements 2>$null | Select-Object -Skip 2
        return $installed
    } catch {
        return @()
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# DNS-OVER-HTTPS CONFIGURATION
# ═══════════════════════════════════════════════════════════════════════════════

$script:DNSProviders = @{
    "Cloudflare" = @{
        Name = "Cloudflare"
        Description = "Fast, Privacy-focused"
        IPv4Primary = "1.1.1.1"
        IPv4Secondary = "1.0.0.1"
        IPv6Primary = "2606:4700:4700::1111"
        IPv6Secondary = "2606:4700:4700::1001"
        DoHTemplate = "https://cloudflare-dns.com/dns-query"
        Icon = "[CF]"
    }
    "CloudflareMalware" = @{
        Name = "Cloudflare (Malware Block)"
        Description = "Blocks malware domains"
        IPv4Primary = "1.1.1.2"
        IPv4Secondary = "1.0.0.2"
        IPv6Primary = "2606:4700:4700::1112"
        IPv6Secondary = "2606:4700:4700::1002"
        DoHTemplate = "https://security.cloudflare-dns.com/dns-query"
        Icon = "[CF+]"
    }
    "CloudflareFamily" = @{
        Name = "Cloudflare (Family)"
        Description = "Blocks malware plus adult content"
        IPv4Primary = "1.1.1.3"
        IPv4Secondary = "1.0.0.3"
        IPv6Primary = "2606:4700:4700::1113"
        IPv6Secondary = "2606:4700:4700::1003"
        DoHTemplate = "https://family.cloudflare-dns.com/dns-query"
        Icon = "[CFam]"
    }
    "Google" = @{
        Name = "Google DNS"
        Description = "Reliable, Fast"
        IPv4Primary = "8.8.8.8"
        IPv4Secondary = "8.8.4.4"
        IPv6Primary = "2001:4860:4860::8888"
        IPv6Secondary = "2001:4860:4860::8844"
        DoHTemplate = "https://dns.google/dns-query"
        Icon = "[G]"
    }
    "Quad9" = @{
        Name = "Quad9"
        Description = "Security-focused, blocks threats"
        IPv4Primary = "9.9.9.9"
        IPv4Secondary = "149.112.112.112"
        IPv6Primary = "2620:fe::fe"
        IPv6Secondary = "2620:fe::9"
        DoHTemplate = "https://dns.quad9.net/dns-query"
        Icon = "[Q9]"
    }
    "AdGuard" = @{
        Name = "AdGuard DNS"
        Description = "Blocks ads and trackers"
        IPv4Primary = "94.140.14.14"
        IPv4Secondary = "94.140.15.15"
        IPv6Primary = "2a10:50c0::ad1:ff"
        IPv6Secondary = "2a10:50c0::ad2:ff"
        DoHTemplate = "https://dns.adguard-dns.com/dns-query"
        Icon = "[AG]"
    }
    "AdGuardFamily" = @{
        Name = "AdGuard Family"
        Description = "Blocks ads plus adult content"
        IPv4Primary = "94.140.14.15"
        IPv4Secondary = "94.140.15.16"
        IPv6Primary = "2a10:50c0::bad1:ff"
        IPv6Secondary = "2a10:50c0::bad2:ff"
        DoHTemplate = "https://family.adguard-dns.com/dns-query"
        Icon = "[AGFam]"
    }
    "OpenDNS" = @{
        Name = "OpenDNS"
        Description = "Cisco DNS with filtering"
        IPv4Primary = "208.67.222.222"
        IPv4Secondary = "208.67.220.220"
        IPv6Primary = "2620:119:35::35"
        IPv6Secondary = "2620:119:53::53"
        DoHTemplate = "https://doh.opendns.com/dns-query"
        Icon = "[Open]"
    }
    "NextDNS" = @{
        Name = "NextDNS"
        Description = "Customizable DNS filtering"
        IPv4Primary = "45.90.28.0"
        IPv4Secondary = "45.90.30.0"
        IPv6Primary = "2a07:a8c0::"
        IPv6Secondary = "2a07:a8c1::"
        DoHTemplate = "https://dns.nextdns.io"
        Icon = "[Next]"
    }
}

function Get-TGFDNSProviders {
    return $script:DNSProviders
}

function Measure-TGFDNSProviders {
    # Query the configured resolver, not its ICMP echo endpoint. Require three usable answers.
    foreach ($key in ($script:DNSProviders.Keys | Sort-Object)) {
        $provider = $script:DNSProviders[$key]
        $times = @()
        foreach ($domain in 'example.com','example.net','example.org') {
            try {
                $watch = [Diagnostics.Stopwatch]::StartNew()
                $answer = Resolve-DnsName -Name $domain -Server $provider.IPv4Primary -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop
                $watch.Stop()
                if ($answer.IPAddress) { $times += $watch.Elapsed.TotalMilliseconds }
            } catch { Write-Verbose $_ }
        }
        if ($times.Count -eq 3) {
            [pscustomobject]@{
                Key = $key; Name = $provider.Name; IP = $provider.IPv4Primary; Secondary = $provider.IPv4Secondary
                AvgMs = [math]::Round(($times | Measure-Object -Average).Average, 1)
            }
        }
    }
}

function Set-TGFDNSProvider {
    <#
    .SYNOPSIS
        Sets DNS on the selected physical adapter with an IPv4 default route
    .PARAMETER ProviderKey
        Key from DNS providers hashtable
    .PARAMETER EnableDoH
        Enable DNS-over-HTTPS (Windows 11 only)
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ProviderKey,
        
        [switch]$EnableDoH,
        [int]$InterfaceIndex
    )
    
    if (-not $script:DNSProviders.ContainsKey($ProviderKey)) {
        throw "Unknown DNS provider: $ProviderKey"
    }
    
    $provider = $script:DNSProviders[$ProviderKey]
    $results = @()
    
    # Get active network adapters
    $adapters = Get-TGFRequiredPhysicalAdapter
    if ($InterfaceIndex -and $adapters.ifIndex -ne $InterfaceIndex) { throw 'Network route changed. Select the adapter again.' }
    
    foreach ($adapter in $adapters) {
        try {
            $addresses = @($provider.IPv4Primary, $provider.IPv4Secondary)
            if ($provider.IPv6Primary -and (Get-NetRoute -InterfaceIndex $adapter.ifIndex -DestinationPrefix '::/0' -ErrorAction SilentlyContinue)) {
                $addresses += @($provider.IPv6Primary, $provider.IPv6Secondary)
            }
            Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $addresses -ErrorAction Stop
            $actual = @((Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction Stop).ServerAddresses)
            if (($actual -join ',') -ne (@($provider.IPv4Primary, $provider.IPv4Secondary) -join ',')) { throw 'DNS readback differs' }

            # Enable DoH on Windows 11
            if ($EnableDoH -and [Environment]::OSVersion.Version.Build -ge 22000) {
                # Register DoH template
                try {
                    Add-DnsClientDohServerAddress -ServerAddress $provider.IPv4Primary -DohTemplate $provider.DoHTemplate -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction SilentlyContinue
                    Add-DnsClientDohServerAddress -ServerAddress $provider.IPv4Secondary -DohTemplate $provider.DoHTemplate -AllowFallbackToUdp $true -AutoUpgrade $true -ErrorAction SilentlyContinue
                } catch {
                    Write-Verbose "DoH registration skipped: $_"
                }
            }
            
            $results += @{
                Adapter = $adapter.Name
                Success = $true
                Provider = $provider.Name
            }
        }
        catch {
            $results += @{
                Adapter = $adapter.Name
                Success = $false
                Error = $_.Exception.Message
            }
        }
    }
    
    # Flush DNS cache
    if ($results.Success -contains $true) { Clear-DnsClientCache }
    
    return $results
}

function Reset-TGFDNSToDefault {
    <#
    .SYNOPSIS
        Resets DNS to DHCP (automatic)
    #>
    $adapter = Get-TGFRequiredPhysicalAdapter
    Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ResetServerAddresses -ErrorAction Stop
    Clear-DnsClientCache
}

function Get-TGFCurrentDNS {
    <#
    .SYNOPSIS
        Gets current DNS configuration
    #>
    $adapters = Get-TGFPrimaryPhysicalAdapter
    $results = @()
    
    foreach ($adapter in $adapters) {
        $dns = Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        $results += @{
            Adapter = $adapter.Name
            DNSServers = $dns.ServerAddresses
        }
    }
    
    return $results
}

# ═══════════════════════════════════════════════════════════════════════════════
# RUNTIME INSTALLER
# ═══════════════════════════════════════════════════════════════════════════════

$script:Runtimes = @{
    "VCRedist2015-2022_x64" = @{
        Name = "Visual C++ 2015-2022 (x64)"
        Description = "Required by most games and applications"
        WinGet = "Microsoft.VCRedist.2015+.x64"
        DirectUrl = "https://aka.ms/vs/17/release/vc_redist.x64.exe"
        Args = "/install /quiet /norestart"
        Icon = "[VC++]"
    }
    "VCRedist2015-2022_x86" = @{
        Name = "Visual C++ 2015-2022 (x86)"
        Description = "32-bit version for older apps"
        WinGet = "Microsoft.VCRedist.2015+.x86"
        DirectUrl = "https://aka.ms/vs/17/release/vc_redist.x86.exe"
        Args = "/install /quiet /norestart"
        Icon = "[VC++]"
    }
    "DotNet8Desktop" = @{
        Name = ".NET Desktop Runtime 8"
        Description = "For .NET 8 desktop applications"
        WinGet = "Microsoft.DotNet.DesktopRuntime.8"
        DirectUrl = "https://download.visualstudio.microsoft.com/download/pr/dotnet-8-desktop-runtime-x64.exe"
        Args = "/install /quiet /norestart"
        Icon = "[.NET]"
    }
    "DotNet6Desktop" = @{
        Name = ".NET Desktop Runtime 6"
        Description = "For .NET 6 desktop applications (LTS)"
        WinGet = "Microsoft.DotNet.DesktopRuntime.6"
        DirectUrl = "https://download.visualstudio.microsoft.com/download/pr/dotnet-6-desktop-runtime-x64.exe"
        Args = "/install /quiet /norestart"
        Icon = "[.NET]"
    }
    "DirectX" = @{
        Name = "DirectX End-User Runtime"
        Description = "Legacy DirectX components for older games"
        WinGet = $null
        DirectUrl = "https://download.microsoft.com/download/1/7/1/1718CCC4-6315-4D8E-9543-8E28A4E18C4C/dxwebsetup.exe"
        Args = "/Q"
        Icon = "[DX]"
    }
    "XNAFramework" = @{
        Name = "XNA Framework 4.0"
        Description = "For XNA/MonoGame games"
        WinGet = $null
        DirectUrl = "https://download.microsoft.com/download/A/C/2/AC2C903B-E6E8-42C2-9FD7-BEBAC362A930/xnafx40_redist.msi"
        Args = "/quiet /norestart"
        Icon = "[XNA]"
    }
}

function Get-TGFRuntimes {
    return $script:Runtimes
}

function Install-TGFRuntime {
    <#
    .SYNOPSIS
        Installs a runtime component
    .PARAMETER RuntimeKey
        Key from runtimes hashtable
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RuntimeKey
    )
    
    if (-not $script:Runtimes.ContainsKey($RuntimeKey)) {
        throw "Unknown runtime: $RuntimeKey"
    }
    
    $runtime = $script:Runtimes[$RuntimeKey]
    $result = @{
        Runtime = $runtime.Name
        Success = $false
        Method = $null
        Message = ""
    }
    
    try {
        # Try WinGet first
        if ($runtime.WinGet -and (Test-TGFWinGet)) {
            Write-Host "Installing $($runtime.Name) via WinGet..." -ForegroundColor Cyan
            $process = Start-Process -FilePath "winget" -ArgumentList "install", "--id", $runtime.WinGet, "--accept-source-agreements", "--accept-package-agreements", "-h" -Wait -PassThru -NoNewWindow
            $result.Success = ($process.ExitCode -eq 0)
            $result.Method = "WinGet"
        }
        # Fallback to direct download
        elseif ($runtime.DirectUrl) {
            Write-Host "Installing $($runtime.Name) via direct download..." -ForegroundColor Cyan
            $tempPath = Join-Path $env:TEMP "tgf_runtime_$(Get-Random).exe"
            
            Invoke-WebRequest -Uri $runtime.DirectUrl -OutFile $tempPath -UseBasicParsing
            $process = Start-Process -FilePath $tempPath -ArgumentList $runtime.Args -Wait -PassThru
            $result.Success = ($process.ExitCode -eq 0 -or $process.ExitCode -eq 3010)
            $result.Method = "DirectDownload"
            
            Remove-Item $tempPath -Force -ErrorAction SilentlyContinue
        }
        
        $result.Message = if ($result.Success) { "Installed successfully" } else { "Installation may have failed" }
    }
    catch {
        $result.Message = "Error: $_"
    }
    
    return $result
}

function Install-TGFAllRuntimes {
    <#
    .SYNOPSIS
        Installs all common runtimes
    #>
    $essential = @("VCRedist2015-2022_x64", "VCRedist2015-2022_x86", "DotNet8Desktop", "DirectX")
    $results = @()
    
    foreach ($key in $essential) {
        $result = Install-TGFRuntime -RuntimeKey $key
        $results += $result
    }
    
    return $results
}

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Test-TGFWinGet',
        'Test-TGFChocolatey',
        'Get-TGFPackageManagerStatus',
        'Install-TGFWinGet',
        'Install-TGFChocolatey',
        'Install-TGFApp',
        'Install-TGFAppBatch',
        'Get-TGFAppCatalog',
        'Get-TGFInstalledApps',
        'Get-TGFDNSProviders',
        'Set-TGFDNSProvider',
        'Reset-TGFDNSToDefault',
        'Get-TGFCurrentDNS',
        'Get-TGFRuntimes',
        'Install-TGFRuntime',
        'Install-TGFAllRuntimes'
    )
}
