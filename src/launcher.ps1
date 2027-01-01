#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0.2 - Main Launcher
.DESCRIPTION
    Launches the TGF Tuning Pack 5.0.2 application with GUI or CLI mode.
.PARAMETER Mode
    Launch mode: GUI (default) or CLI
.PARAMETER Language
    Interface language: en (English) or de (German)
.PARAMETER ApplyProfile
    Apply a profile directly without GUI
.PARAMETER Preview
    List built-in profiles or preview a profile without making changes
.EXAMPLE
    .\launcher.ps1
    .\launcher.ps1 -Preview -Profile "GamingLight"
    .\launcher.ps1 -Language de
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.2
#>

param(
    [ValidateSet("GUI", "CLI", "Beginner")]
    [string]$Mode = "GUI",
    
    [ValidateSet("en", "de")]
    [string]$Language = "de",
    
    [string]$ApplyProfile,
    [string]$Profile,
    [Alias('DryRun')][switch]$Preview,
    [switch]$CheckCatalog,
    [switch]$Json,
    [switch]$Inspect,
    [switch]$SelfTest,
    [string]$PlanPath,
    [switch]$ApplyPlan,
    [string]$ExpectedHash,
    [switch]$Diagnostics,
    [string]$NetworkTest,
    [switch]$DnsBenchmark,
    [ValidateSet('A','AAAA')][string]$Record='A',
    [ValidateRange(5,40)][int]$Count = 10,
    [ValidateSet('Before','After','Manual')][string]$Benchmark,
    [ValidateSet(1,3,5)][int]$Runs = 1,
    [ValidateRange(1,64)][int]$CpuWorkers = [Math]::Min(8,[Environment]::ProcessorCount),
    [switch]$Warmup,
    [switch]$Compare,
    [ValidatePattern('^[a-zA-Z0-9_-]+(,[a-zA-Z0-9_-]+)*$')][string]$Selection,
    [ValidatePattern('^[a-zA-Z0-9_-]+(,[a-zA-Z0-9_-]+)*$')][string]$UndoSelection,
    
    [switch]$SkipDisclaimer,
    
    [Alias('Guide')][switch]$BeginnerMode
)

# Follow the dashboard selection for direct CLI and Classic launches unless explicitly overridden.
if(!$PSBoundParameters.ContainsKey('Language')){
    $langPath=Join-Path $env:LOCALAPPDATA 'TGF5\language.txt'
    if(Test-Path -LiteralPath $langPath -PathType Leaf){
        try{
            $langFile=Get-Item -LiteralPath $langPath -Force -ErrorAction Stop
            if($langFile.Length -le 12 -and !($langFile.Attributes -band [IO.FileAttributes]::ReparsePoint) -and [IO.File]::ReadAllText($langFile.FullName).Trim() -ceq 'en'){$Language='en'}
        }catch [IO.IOException]{Write-Verbose 'Language preference unavailable.'}
        catch [UnauthorizedAccessException]{Write-Verbose 'Language preference unreadable.'}
    }
}
# Historical README entry point. Never combine this alias with an apply command.
if ($Mode -eq 'Beginner') {
    if (@($PSBoundParameters.Keys | Where-Object {$_ -notin 'Mode','Language','BeginnerMode','SkipDisclaimer'}).Count) {
        throw 'Der Einstieg für Anfänger kann nicht mit anderen Aktionen kombiniert werden.'
    }
    $Mode='GUI'
    $BeginnerMode=$true
}

# Script root
$script:TGFRoot = $PSScriptRoot
$script:Version = "5.0.2"

if($BeginnerMode -and $Mode -eq 'GUI' -and !@($PSBoundParameters.Keys | Where-Object {$_ -notin 'Mode','Language','BeginnerMode','SkipDisclaimer'}).Count){
    $app=Join-Path (Split-Path -Parent $TGFRoot) 'TGF5.exe'
    if(!(Test-Path -LiteralPath $app -PathType Leaf)){throw 'TGF5.exe fehlt. Bitte das vollständige Paket entpacken.'}
    $process=Start-Process -FilePath $app -ArgumentList '-Guide' -Wait -PassThru -ErrorAction Stop
    exit $process.ExitCode
}

if($PlanPath -or $ApplyPlan -or $ExpectedHash){
    try{
        $ErrorActionPreference='Stop'
        $other=@($PSBoundParameters.Keys|Where-Object {$_ -notin 'PlanPath','ApplyPlan','ExpectedHash','Json'})
        if(!$PlanPath -or $other.Count -or ($ExpectedHash -and !$ApplyPlan) -or ($ApplyPlan -and $ExpectedHash -notmatch '\A[A-Fa-f0-9]{64}\z')){throw 'Für eine Anwendung sind PlanPath, ApplyPlan und der vollständige ExpectedHash erforderlich.'}
        . (Join-Path $TGFRoot 'core\TweakEngine.ps1') -ReadOnly:(!$ApplyPlan) 6>$null 3>$null
        . (Join-Path $TGFRoot 'core\SetupPlan.ps1') 6>$null 3>$null
        $result=Invoke-TGFSetupPlan -Path $PlanPath -Apply:$ApplyPlan -ExpectedHash $ExpectedHash -Unattended 6>$null 3>$null
        $previousEncoding = [Console]::OutputEncoding
        try {
            [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
            $result|ConvertTo-Json -Depth 8
        } finally { [Console]::OutputEncoding = $previousEncoding }
        if(!$result.Success){exit 3}
        if($result.RestartNeeded){exit 3010}
        exit 0
    }catch{[Console]::Error.WriteLine($_.Exception.Message);exit 2}
}
if ($Diagnostics -or $DnsBenchmark -or $NetworkTest -or $Benchmark -or $Compare) {
    try {
        $ErrorActionPreference = 'Stop'
        $countOptions = @(@($Diagnostics,$DnsBenchmark,$NetworkTest,$Benchmark,$Compare) | Where-Object { $_ }).Count
        if ($countOptions -ne 1 -or $Selection -or $UndoSelection -or $ApplyProfile -or $Preview -or $CheckCatalog) { throw 'Bitte genau einen Test auswählen.' }
        $code = 0
        if ($Diagnostics) {
            . (Join-Path $TGFRoot 'core\Diagnostics.ps1')
            $result = @(Get-TGFDiagnostics)
        } elseif ($DnsBenchmark) {
            . (Join-Path $TGFRoot 'core\DnsBenchmark.ps1')
            $result=Start-TGFDnsBenchmark -Count $Count -Record $Record
            if (-not $result.Success) { $code=3 }
        } elseif ($NetworkTest) {
            . (Join-Path $TGFRoot 'core\NetworkQuality.ps1')
            $result = Get-TGFNetworkQuality -Target $NetworkTest -Count $Count
            if (-not $result.Success) { $code=3 }
        } else {
            . (Join-Path $TGFRoot 'core\BenchmarkEngine.ps1')
            . (Join-Path $TGFRoot 'gui\BenchmarkView.ps1')
            if ($Compare) {
                $difference = Compare-TGFBenchmarks
                if (-not $difference.Success) { throw $difference.Message }
                $result = [ordered]@{
                    Before=ConvertTo-TGFPublicBenchmark $difference.Before
                    After=ConvertTo-TGFPublicBenchmark $difference.After
                    PercentChange=$difference.PercentChange; Warnings=$difference.Warnings; Ranges=$difference.RangeInterpretation
                }
            } else {
                $measurement = Start-TGFBenchmark -Type $Benchmark -Runs $Runs -CpuWorkers $CpuWorkers -Warmup:$Warmup 6>$null 3>$null
                $result = ConvertTo-TGFPublicBenchmark $measurement
                if ($measurement.Incomplete) { $code=3 }
            }
        }
        if ($Json) {
            $previousEncoding = [Console]::OutputEncoding
            try {
                [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
                ConvertTo-Json -InputObject $result -Depth 12
            } finally { [Console]::OutputEncoding = $previousEncoding }
        } elseif ($Diagnostics) { $result | Format-Table Section,Title,Status,Value -AutoSize -Wrap | Out-Host }
        elseif ($DnsBenchmark) {
            $result.Results | Format-Table Server,Role,Reference,Received,Requested,MedianMs,P95Ms,Empty,Timeouts,Errors -AutoSize -Wrap | Out-Host
            $result.Summary | Out-Host
            if($Language -eq 'en'){"Windows check without timing · $($result.WindowsResolved) of $($result.Domains.Count) names resolved" | Out-Host}else{"Windows-Kontrolle ohne Zeitwertung · $($result.WindowsResolved) von $($result.Domains.Count) Namen aufgelöst" | Out-Host}
        }
        elseif ($Benchmark -or $Compare) { ConvertTo-Json -InputObject $result -Depth 12 }
        else { $result | Format-List Target,Received,Lost,LossPercent,MedianMs,P95Ms,JitterMs,Error | Out-Host }
        exit $code
    } catch { [Console]::Error.WriteLine($_.Exception.Message); exit 2 }
}
if ($SelfTest -or $Inspect -or -not $PSBoundParameters.Count) {
    try {
        $ErrorActionPreference = 'Stop'
        . (Join-Path $TGFRoot 'gui\StartCenter.ps1')
        Show-TGFStartCenter -SelfTest:$SelfTest
        if ($SelfTest) {
            . (Join-Path $TGFRoot 'gui\DiagnosticsView.ps1')
            . (Join-Path $TGFRoot 'gui\FrameView.ps1')
            . (Join-Path $TGFRoot 'gui\BenchmarkView.ps1')
            foreach ($view in 'Show-TGFDiagnosticsView','Show-TGFFrameView','Show-TGFBenchmarkView') {
                $test = & $view -SelfTest
                if (-not $test.Success) { throw "Fehler in $view" }
                "PASS: $view"
            }
        }
        exit 0
    } catch {
        if (-not $SelfTest) {
            Add-Type -AssemblyName PresentationFramework
            [Windows.MessageBox]::Show($_.Exception.Message, 'TGF 5.0.2', 'OK', 'Error') | Out-Null
        }
        [Console]::Error.WriteLine($_.Exception.Message)
        exit 1
    }
}
if ($Preview -or $CheckCatalog -or $Profile -or $Json) {
    try {
        $ErrorActionPreference = 'Stop'
        if ($ApplyProfile -and -not $Preview) { throw 'Use -Preview with -ApplyProfile for a dry run.' }
        if ($Profile -and $ApplyProfile) { throw 'Pass only one profile name.' }
        if ($ApplyProfile) { $Profile = $ApplyProfile }
        . (Join-Path $TGFRoot 'core\TweakEngine.ps1') -ReadOnly
        . (Join-Path $TGFRoot 'core\Preview.ps1')
        $rows = @(Get-TGFPreview -ProfileName $Profile -Language $Language -CheckCatalog:$CheckCatalog)
        if ($Json) {
            $previousEncoding = [Console]::OutputEncoding
            try {
                [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
                ConvertTo-Json -InputObject $rows -Depth 6
            } finally { [Console]::OutputEncoding = $previousEncoding }
        } elseif ($CheckCatalog) { $rows | Format-List | Out-Host }
        elseif ($Profile) { $rows | Format-Table Status,Risk,Name,Undo,Reboot -Wrap -AutoSize | Out-Host }
        else { $rows | Format-Table Profile,Count,Risk,Description -Wrap -AutoSize | Out-Host }
        exit 0
    } catch {
        [Console]::Error.WriteLine($_.Exception.Message)
        exit 2
    }
}
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    [Console]::Error.WriteLine('Bitte TGF5.exe -Mode GUI starten oder PowerShell als Administrator öffnen. -Preview funktioniert ohne Administratorrechte.')
    exit 1
}

if ($Selection -or $UndoSelection) {
    try {
        $ErrorActionPreference = 'Stop'
        if ($Selection -and $UndoSelection) { throw 'Nur eine Aktion pro Auswahl.' }
        . (Join-Path $TGFRoot 'core\TweakEngine.ps1')
        . (Join-Path $TGFRoot 'core\Planner.ps1')
        $ids = if ($UndoSelection) { $UndoSelection -split ',' } else { $Selection -split ',' }
        $code = Invoke-TGFReviewedSelection -Ids @($ids) -Undo:([bool]$UndoSelection)
        exit $code
    } catch {
        Add-Type -AssemblyName PresentationFramework
        [Windows.MessageBox]::Show($_.Exception.Message, 'TGF 5.0.2', 'OK', 'Error') | Out-Null
        exit 1
    }
}
# Import Requirements Check FIRST (before other modules that may fail)
try {
    . (Join-Path $TGFRoot "core\RequirementsCheck.ps1")
} catch {
    Write-Host "[!] RequirementsCheck.ps1 konnte nicht geladen werden: $_" -ForegroundColor Red
}

# Import core modules
. (Join-Path $TGFRoot "core\TweakEngine.ps1")
. (Join-Path $TGFRoot "core\Preview.ps1")
. (Join-Path $TGFRoot "core\SetupWizard.ps1")
. (Join-Path $TGFRoot "core\SystemProbe.ps1")
. (Join-Path $TGFRoot "core\AppInstaller.ps1")
. (Join-Path $TGFRoot "core\AdvancedTools.ps1")
. (Join-Path $TGFRoot "core\ProfileManager.ps1")
. (Join-Path $TGFRoot "core\UpdateManager.ps1")
. (Join-Path $TGFRoot "plugins\PluginManager.ps1")

# Load language file
function Get-TGFStrings {
    param([string]$Lang = "en")
    
    $langFile = Join-Path $TGFRoot "i18n\$Lang.json"
    
    if (-not (Test-Path $langFile)) {
        $langFile = Join-Path $TGFRoot "i18n\en.json"
    }
    
    return Get-Content -LiteralPath $langFile -Raw -Encoding UTF8 | ConvertFrom-Json
}

$script:Strings = Get-TGFStrings -Lang $Language

# ASCII Banner
function Show-Banner {
    $banner = @"

  ████████╗ ██████╗ ███████╗    ████████╗██╗   ██╗███╗   ██╗██╗███╗   ██╗ ██████╗ 
  ╚══██╔══╝██╔════╝ ██╔════╝    ╚══██╔══╝██║   ██║████╗  ██║██║████╗  ██║██╔════╝ 
     ██║   ██║  ███╗█████╗         ██║   ██║   ██║██╔██╗ ██║██║██╔██╗ ██║██║  ███╗
     ██║   ██║   ██║██╔══╝         ██║   ██║   ██║██║╚██╗██║██║██║╚██╗██║██║   ██║
     ██║   ╚██████╔╝██║            ██║   ╚██████╔╝██║ ╚████║██║██║ ╚████║╚██████╔╝
     ╚═╝    ╚═════╝ ╚═╝            ╚═╝    ╚═════╝ ╚═╝  ╚═══╝╚═╝╚═╝  ╚═══╝ ╚═════╝ 
                                                                                   
     ██████╗  █████╗  ██████╗██╗  ██╗    ███████╗    ██████╗                       
     ██╔══██╗██╔══██╗██╔════╝██║ ██╔╝    ██╔════╝   ██╔═████╗                      
     ██████╔╝███████║██║     █████╔╝     ███████╗   ██║██╔██║                      
     ██╔═══╝ ██╔══██║██║     ██╔═██╗     ╚════██║   ████╔╝██║                      
     ██║     ██║  ██║╚██████╗██║  ██╗    ███████║██╗╚██████╔╝                      
     ╚═╝     ╚═╝  ╚═╝ ╚═════╝╚═╝  ╚═╝    ╚══════╝╚═╝ ╚═════╝                       

"@
    
    Write-Host $banner -ForegroundColor Cyan
    Write-Host "     $($script:Strings.app.subtitle) - v$($script:Version)" -ForegroundColor White
    Write-Host "     ════════════════════════════════════════════════════════════" -ForegroundColor DarkGray
    Write-Host ""
}

# Show disclaimer
function Show-Disclaimer {
    $isDE = $Language -eq "de"
    
    $disclaimerTitle = if ($isDE) { "Haftungsausschluss" } else { "Disclaimer" }
    $disclaimerText = if ($isDE) {
        "Diese Software wird 'WIE SIE IST' ohne jegliche Garantie bereitgestellt."
    } else {
        "This software is provided 'AS IS' without any warranty."
    }
    
    $point1 = if ($isDE) { "Erstellen Sie immer ein Backup/Wiederherstellungspunkt vor Änderungen" } else { "Always create a backup/restore point before making changes" }
    $point2 = if ($isDE) { "Einige Tweaks können Systeminstabilität verursachen, wenn falsch verwendet" } else { "Some tweaks may cause system instability if misused" }
    $point3 = if ($isDE) { "Experimentelle Tweaks sind nur für fortgeschrittene Benutzer" } else { "Experimental tweaks are for advanced users only" }
    $point4 = if ($isDE) { "Die Autoren haften nicht für Schäden durch diese Software" } else { "The authors are not liable for any damage caused by this software" }
    $prompt = if ($isDE) { "Akzeptieren Sie diese Bedingungen? [J/N]: " } else { "Do you accept these terms? [Y/N]: " }
    $rejectMsg = if ($isDE) { "Sie müssen die Bedingungen akzeptieren, um diese Software zu nutzen." } else { "You must accept the terms to use this software." }
    
    $disclaimer = @"

╔══════════════════════════════════════════════════════════════════════════════╗
║                              $disclaimerTitle                              ║
╠══════════════════════════════════════════════════════════════════════════════╣
║                                                                              ║
║  $disclaimerText
║                                                                              ║
║  • $point1
║  • $point2
║  • $point3
║  • $point4
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝

"@
    
    Write-Host $disclaimer -ForegroundColor Yellow
    
    Write-Host "  $prompt" -ForegroundColor White -NoNewline
    $response = Read-Host
    
    $acceptPattern = if ($isDE) { "^[JjYy]" } else { "^[Yy]" }
    if ($response -notmatch $acceptPattern) {
        Write-Host "`n  $rejectMsg" -ForegroundColor Red
        exit 1
    }
    
    Write-Host ""
}

# System requirements check
function Test-SystemRequirements {
    Write-Host "[*] Checking system requirements..." -ForegroundColor Cyan
    
    $sysInfo = Get-TGFSystemInfo
    $issues = @()
    
    # Check admin
    if (-not $sysInfo.IsAdmin) {
        $issues += "Administrator privileges required"
    }
    
    # Check Windows version
    if (-not ($sysInfo.IsWindows10 -or $sysInfo.IsWindows11)) {
        $issues += "Windows 10 or 11 required (detected: $($sysInfo.OSName))"
    }
    
    # Check PowerShell version
    if ($PSVersionTable.PSVersion.Major -lt 5) {
        $issues += "PowerShell 5.1 or higher required"
    }
    
    # Check reboot pending
    if ($sysInfo.RebootPending) {
        Write-Host "[!] Warning: Reboot pending. Some tweaks may not apply correctly." -ForegroundColor Yellow
    }
    
    if ($issues.Count -gt 0) {
        Write-Host "[X] System requirements not met:" -ForegroundColor Red
        foreach ($issue in $issues) {
            Write-Host "    - $issue" -ForegroundColor Red
        }
        return $false
    }
    
    Write-Host "[+] System: $($sysInfo.OSName) (Build $($sysInfo.OSBuild))" -ForegroundColor Green
    Write-Host "[+] CPU: $($sysInfo.CPU)" -ForegroundColor Green
    Write-Host "[+] GPU: $($sysInfo.GPU)" -ForegroundColor Green
    Write-Host "[+] RAM: $($sysInfo.RAM) GB" -ForegroundColor Green
    Write-Host ""
    
    return $true
}

# CLI Mode menu
function Show-CLIMenu {
    while ($true) {
        Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
        Write-Host "║                    TGF TUNING PACK 5.0.2                      ║" -ForegroundColor Cyan
        Write-Host "║                      MAIN MENU                              ║" -ForegroundColor Cyan
        Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
        Write-Host "║  [1] 🧙 Setup Wizard (6 Questions + Auto-Optimization)    ║" -ForegroundColor Green
        Write-Host "║  [2] 📦 Apply Profile                                      ║" -ForegroundColor White
        Write-Host "║  [3] 🔧 Browse Tweaks                                      ║" -ForegroundColor White
        Write-Host "║  [4] 🔌 Manage Plugins                                     ║" -ForegroundColor White
        Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor DarkCyan
        Write-Host "║  [5] ⚡ Advanced Tools                                     ║" -ForegroundColor Yellow
        Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor DarkCyan
        Write-Host "║  [6] 📜 View Change Log                                    ║" -ForegroundColor White
        Write-Host "║  [7] 💻 System Info                                        ║" -ForegroundColor White
        Write-Host "║  [8] 💾 Create Backup                                      ║" -ForegroundColor White
        Write-Host "║  [9] ⚙️  Settings                                          ║" -ForegroundColor White
        Write-Host "║  [0] Exit                                                  ║" -ForegroundColor White
        Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
        
        Write-Host "`nSelect option: " -NoNewline
        $choice = Read-Host
        
        switch ($choice) {
            "1" { Start-TGFWizard -Language $Language }
            "2" { Show-ProfileMenu }
            "3" { Show-TweakBrowser }
            "4" { Show-PluginMenu }
            "5" { Show-AdvancedToolsMenu }
            "6" { Show-ChangeLog }
            "7" { Show-SystemInfo }
            "8" { Invoke-CreateBackup }
            "9" { Show-SettingsMenu }
            "0" { 
                Write-Host "`nGoodbye!" -ForegroundColor Cyan
                exit 0 
            }
            default { Write-Host "Invalid option" -ForegroundColor Red }
        }
    }
}

# Profile menu
function Show-ProfileMenu {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                     AVAILABLE PROFILES                      ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] Sanfter Boost    - Safe, minimal optimizations        ║" -ForegroundColor Green
    Write-Host "║  [2] Gaming Light     - Gaming focused, low risk           ║" -ForegroundColor Green
    Write-Host "║  [3] Privacy Light    - Privacy without breaking things    ║" -ForegroundColor Green
    Write-Host "║  [4] Low-Latency Pro  - Aggressive latency optimization    ║" -ForegroundColor Yellow
    Write-Host "║  [5] Debloat Pro      - Limit promoted apps                ║" -ForegroundColor Yellow
    Write-Host "║  [6] Privacy Hardcore - Maximum privacy                    ║" -ForegroundColor Yellow
    Write-Host "║  [7] Workstation      - Productivity optimized             ║" -ForegroundColor Yellow
    Write-Host "║  [8] ULTIMATE         - Desktop and power settings         ║" -ForegroundColor Red
    if($Language -eq 'en'){Write-Host "║  [10] Studio  [11] Streaming  [12] Files    [13] Precision ║" -ForegroundColor Cyan}else{Write-Host "║  [10] Studio  [11] Streaming  [12] Dateien  [13] Präzision  ║" -ForegroundColor Cyan}
    Write-Host "║  [9] Audio Production - Notification sounds and ducking    ║" -ForegroundColor Green
    if($Language -eq 'en'){Write-Host "║  [14] Gaming & voice chat   [15] Gaming & clips (Win 11)  ║" -ForegroundColor Cyan}else{Write-Host "║  [14] Gaming & Sprachchat    [15] Gaming & Clips (Win 11)  ║" -ForegroundColor Cyan}
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect profile: " -NoNewline
    $choice = Read-Host
    
    $profiles = @{
        "1" = "SanfterBoost"
        "2" = "GamingLight"
        "3" = "PrivacyLight"
        "4" = "LowLatencyPro"
        "5" = "DebloatPro"
        "6" = "PrivacyHardcore"
        "7" = "Workstation"
        "8" = "Ultimate"
        "9" = "AudioProduction"
        "10" = "Studio"
        "11" = "Streaming"
        "12" = "FileStudio"
        "13" = "Precision"
        "14" = "GameVoice"
        "15" = "GameClips"
    }
    
    if ($profiles.ContainsKey($choice)) {
        $profileName = $profiles[$choice]
        Get-TGFPreview -ProfileName $profileName -Language $Language | Format-Table Status,Risk,Name,Undo -Wrap | Out-Host
        if ((Read-Host "Apply this profile now? [J/Y/N]") -notmatch '^(j|y)$') { return }
        
        Write-Host "`n[?] Create restore point before applying? [Y/N]: " -NoNewline
        $createRP = Read-Host
        
        Invoke-TGFProfile -ProfileName $profileName -CreateRestorePoint:($createRP -match '^[jy]') | Out-Null

        Write-Host "`nPress Enter to continue..." -NoNewline
        Read-Host
    }
}

# Tweak browser
function Show-TweakBrowser {
    $catalog = Get-TGFTweakCatalog
    $categories = $catalog | Group-Object Category
    
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                      TWEAK BROWSER                          ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    
    $i = 1
    foreach ($cat in $categories) {
        $count = $cat.Count
        Write-Host "║  [$i] $($cat.Name.PadRight(20)) ($count tweaks)" -ForegroundColor White
        $i++
    }
    
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect category: " -NoNewline
    $choice = Read-Host
    
    if ($choice -eq "0") { return }
    
    $selectedCat = $categories[[int]$choice - 1]
    if ($selectedCat) {
        Show-CategoryTweaks -Category $selectedCat.Name -Tweaks $selectedCat.Group
    }
}

# Show tweaks in category
function Show-CategoryTweaks {
    param(
        [string]$Category,
        [array]$Tweaks
    )
    
    Write-Host "`n══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host "  Category: $Category" -ForegroundColor Cyan
    Write-Host "══════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    
    $i = 1
    foreach ($tweak in $Tweaks) {
        $riskColor = switch ($tweak.Risk) {
            "Safe" { "Green" }
            "Fast" { "Yellow" }
            "Experimental" { "Red" }
            default { "White" }
        }
        
        $riskBadge = "[$($tweak.Risk.ToString().Substring(0,1))]"
        
        Write-Host "  [$i] " -NoNewline
        Write-Host $riskBadge -ForegroundColor $riskColor -NoNewline
        Write-Host " $($tweak.Name)" -ForegroundColor White
        $i++
    }
    
    Write-Host "`n  [A] Apply all  [0] Back" -ForegroundColor Gray
    Write-Host "`nSelect tweak (or comma-separated list): " -NoNewline
    $choice = Read-Host
    
    if ($choice -eq "0") { return }
    
    # Parse selection
    $selected = @()
    if ($choice -match "^[Aa]$") {
        $selected = $Tweaks
    } else {
        $indices = $choice -split "," | ForEach-Object { $_.Trim() }
        foreach ($idx in $indices) {
            if ($idx -match "^\d{1,5}$" -and [int]$idx -gt 0 -and [int]$idx -le $Tweaks.Count) {
                $selected += $Tweaks[[int]$idx - 1]
            }
        }
    }
    
    if ($selected.Count -gt 0) {
        $selected | Format-Table Id,Name,Risk,RequiresReboot -Wrap | Out-Host
        if ((Read-Host "Apply selection? [J/Y/N]") -notmatch '^(j|y)$') { return }
        $TGFChangeSession = [guid]::NewGuid().ToString('N')
        foreach ($tweak in $selected) {
            Write-Host "`n[*] Applying: $($tweak.Name)..." -ForegroundColor Cyan
            $result = Invoke-TGFApply -Tweak $tweak
            
            if ($result.Success) {
                Write-Host "[+] Success!" -ForegroundColor Green
            } else {
                Write-Host "[-] Failed: $($result.Error)" -ForegroundColor Red
            }
        }
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# Plugin menu
function Show-PluginMenu {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                      PLUGIN MANAGER                         ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] View Installed Plugins                                ║" -ForegroundColor White
    Write-Host "║  [2] Browse Community Store                                ║" -ForegroundColor White
    Write-Host "║  [3] Check for Updates                                     ║" -ForegroundColor White
    Write-Host "║  [4] Create New Plugin                                     ║" -ForegroundColor White
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    switch ($choice) {
        "1" {
            $plugins = Get-InstalledPlugins
            if ($plugins.Count -eq 0) {
                Write-Host "`nNo plugins installed." -ForegroundColor Yellow
            } else {
                Write-Host "`nInstalled Plugins:" -ForegroundColor Cyan
                foreach ($p in $plugins) {
                    $status = if ($p.Enabled) { "[ON]" } else { "[OFF]" }
                    Write-Host "  $status $($p.Name) v$($p.Version) by $($p.Author)" -ForegroundColor White
                }
            }
        }
        "2" {
            Write-Host "`nFetching community plugins..." -ForegroundColor Cyan
            $available = Get-AvailablePlugins
            
            if ($available.plugins.Count -eq 0) {
                Write-Host "No plugins available or unable to connect." -ForegroundColor Yellow
            } else {
                Write-Host "`nAvailable Plugins:" -ForegroundColor Cyan
                foreach ($p in $available.plugins) {
                    $badge = if ($p.verified) { "[✓]" } else { "[ ]" }
                    Write-Host "  $badge $($p.name) v$($p.version) - $($p.description)" -ForegroundColor White
                }
            }
        }
        "3" {
            Write-Host "`nChecking for updates..." -ForegroundColor Cyan
            $updates = Get-PluginUpdates
            
            if ($updates.Count -eq 0) {
                Write-Host "All plugins are up to date!" -ForegroundColor Green
            } else {
                foreach ($u in $updates) {
                    Write-Host "  $($u.PluginId): $($u.CurrentVersion) -> $($u.LatestVersion)" -ForegroundColor Yellow
                }
            }
        }
        "4" {
            Write-Host "`nPlugin ID (lowercase, no spaces): " -NoNewline
            $id = Read-Host
            Write-Host "Plugin Name: " -NoNewline
            $name = Read-Host
            Write-Host "Author: " -NoNewline
            $author = Read-Host
            
            New-TGFPluginTemplate -PluginId $id -PluginName $name -Author $author
        }
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# View change log
function Show-ChangeLog {
    $entries = @(Get-TGFJournalEntries -Last 20)
    
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                       CHANGE LOG                            ║" -ForegroundColor Cyan
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    if (!$entries.Count) {
        Write-Host "`nNo changes recorded yet." -ForegroundColor Yellow
    } else {
        
        foreach ($entry in $entries) {
            $color = if ($entry.Success) { "Green" } else { "Red" }
            $status = if ($entry.Success) { "OK" } else { "FAIL" }
            Write-Host "  [$($entry.Timestamp)] $($entry.Type) · $($entry.Action) · $($entry.Id) · " -NoNewline
            Write-Host $status -ForegroundColor $color
        }
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# System info
function Show-SystemInfo {
    $info = Get-TGFSystemInfo
    
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                      SYSTEM INFO                            ║" -ForegroundColor Cyan
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "  OS:           $($info.OSName)" -ForegroundColor White
    Write-Host "  Version:      $($info.OSVersion)" -ForegroundColor White
    Write-Host "  Build:        $($info.OSBuild)" -ForegroundColor White
    Write-Host "  Architecture: $($info.Architecture)" -ForegroundColor White
    Write-Host "  CPU:          $($info.CPU)" -ForegroundColor White
    Write-Host "  GPU:          $($info.GPU)" -ForegroundColor White
    Write-Host "  RAM:          $($info.RAM) GB" -ForegroundColor White
    Write-Host "  Admin:        $($info.IsAdmin)" -ForegroundColor White
    Write-Host "  Reboot Pending: $($info.RebootPending)" -ForegroundColor White
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# Create backup
function Invoke-CreateBackup {
    Write-Host "`n[*] Creating backup..." -ForegroundColor Cyan
    
    $result = Export-TGFRegistryBackup
    
    if ($result.Success) {
        Write-Host "[+] Backup created at: $($result.BackupPath)" -ForegroundColor Green
    } else {
        Write-Warning "Incomplete backup: $($result.BackupPath)"
    }
    
    Write-Host "`n[*] Creating restore point..." -ForegroundColor Cyan
    $rp = New-TGFRestorePoint -Description "TGF5 Manual Backup"
    
    if ($rp.Success) {
        Write-Host "[+] Restore point created." -ForegroundColor Green
    } else {
        Write-Host "[-] Failed to create restore point: $($rp.Error)" -ForegroundColor Yellow
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# Settings menu
function Show-SettingsMenu {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                       SETTINGS                              ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] Language: $Language                                    ║" -ForegroundColor White
    Write-Host "║  [2] Beginner Mode: $BeginnerMode                           ║" -ForegroundColor White
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    switch ($choice) {
        "1" {
            Write-Host "Select language [en/de]: " -NoNewline
            $newLang = Read-Host
            if ($newLang -in @("en", "de")) {
                $script:Language = $newLang
                $script:Strings = Get-TGFStrings -Lang $newLang
                Write-Host "Language changed to $newLang" -ForegroundColor Green
            }
        }
        "2" {
            $script:BeginnerMode = -not $BeginnerMode
            Write-Host "Beginner Mode: $BeginnerMode" -ForegroundColor Green
        }
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# ADVANCED TOOLS MENU (CLI)
# ═══════════════════════════════════════════════════════════════════════════════

function Show-AdvancedToolsMenu {
    while ($true) {
        Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Yellow
        Write-Host "║                    ⚡ ADVANCED TOOLS                        ║" -ForegroundColor Yellow
        Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Yellow
        Write-Host "║  [1] 📋 Scheduled Task Manager                             ║" -ForegroundColor White
        Write-Host "║  [2] 🔥 Firewall Rules Manager                             ║" -ForegroundColor White
        Write-Host "║  [3] ⚡ Power Plan Creator                                 ║" -ForegroundColor White
        Write-Host "║  [4] 🌐 Ultra NIC Tuner                                    ║" -ForegroundColor White
        Write-Host "║  [5] 🔍 DNS Speed Test                                     ║" -ForegroundColor White
        Write-Host "║  [6] 📦 App Installer (WinGet/Choco)                       ║" -ForegroundColor White
        Write-Host "║  [7] 🔧 Runtime Installer                                  ║" -ForegroundColor White
        Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Red
        Write-Host "║  [8] ☢️  HARDCORE TOOLS (Experts Only!)                     ║" -ForegroundColor Red
        Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
        Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Yellow
        
        Write-Host "`nSelect option: " -NoNewline
        $choice = Read-Host
        
        switch ($choice) {
            "1" { Show-TaskManagerCLI }
            "2" { Show-FirewallCLI }
            "3" { Show-PowerPlanCLI }
            "4" { Show-NICTunerCLI }
            "5" { Invoke-WizardDNSTest -Language $Language; Write-Host "`nPress Enter..." -NoNewline; Read-Host }
            "6" { Show-AppInstallerCLI }
            "7" { Show-RuntimeInstallerCLI }
            "8" { Show-HardcoreToolsCLI }
            "0" { return }
            default { Write-Host "Invalid option" -ForegroundColor Red }
        }
    }
}

# Scheduled Task Manager CLI
function Show-TaskManagerCLI {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                 📋 SCHEDULED TASK MANAGER                   ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] Show Telemetry Tasks                                  ║" -ForegroundColor Red
    Write-Host "║  [2] Show Maintenance Tasks                                ║" -ForegroundColor Yellow
    Write-Host "║  [3] Show All Microsoft Tasks                              ║" -ForegroundColor White
    Write-Host "║  [4] 🛡️ Disable ALL Telemetry Tasks                        ║" -ForegroundColor Red
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    switch ($choice) {
        "1" {
            Write-Host "`n[*] Loading Telemetry tasks..." -ForegroundColor Cyan
            $tasks = Get-TGFScheduledTasks -Filter "Telemetry"
            foreach ($t in $tasks | Select-Object -First 30) {
                $state = if ($t.State -eq "Ready") { "[ON]" } else { "[OFF]" }
                $color = if ($t.State -eq "Ready") { "Red" } else { "Green" }
                Write-Host "  $state $($t.Name)" -ForegroundColor $color
            }
            Write-Host "`nFound $($tasks.Count) telemetry tasks" -ForegroundColor Yellow
        }
        "2" {
            Write-Host "`n[*] Loading Maintenance tasks..." -ForegroundColor Cyan
            $tasks = Get-TGFScheduledTasks -Filter "Maintenance"
            foreach ($t in $tasks | Select-Object -First 30) {
                $state = if ($t.State -eq "Ready") { "[ON]" } else { "[OFF]" }
                Write-Host "  $state $($t.Name)" -ForegroundColor White
            }
            Write-Host "`nFound $($tasks.Count) maintenance tasks" -ForegroundColor Yellow
        }
        "3" {
            Write-Host "`n[*] Loading Microsoft tasks..." -ForegroundColor Cyan
            $tasks = Get-TGFScheduledTasks -Filter "Microsoft"
            Write-Host "  Found $($tasks.Count) Microsoft tasks" -ForegroundColor White
        }
        "4" {
            Write-Host "`n[?] Disable all telemetry tasks? [Y/N]: " -NoNewline -ForegroundColor Yellow
            $confirm = Read-Host
            if ($confirm -match "^[Yy]") {
                Write-Host "[*] Disabling telemetry tasks..." -ForegroundColor Cyan
                $results = Disable-TGFAllTelemetryTasks
                $success = ($results | Where-Object { $_.Success }).Count
                Write-Host "[+] $success tasks disabled!" -ForegroundColor Green
            }
        }
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# Firewall CLI
function Show-FirewallCLI {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                 🔥 FIREWALL RULES MANAGER                   ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] Show TGF Rules                                        ║" -ForegroundColor White
    Write-Host "║  [2] Show Blocked Rules                                    ║" -ForegroundColor Red
    Write-Host "║  [3] 🛡️ Add Telemetry Blockers                             ║" -ForegroundColor Red
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    switch ($choice) {
        "1" {
            Write-Host "`n[*] Loading TGF firewall rules..." -ForegroundColor Cyan
            $rules = Get-TGFFirewallRules -Filter "TGF"
            foreach ($r in $rules) {
                $action = if ($r.Action -eq "Block") { "🚫" } else { "✅" }
                Write-Host "  $action $($r.DisplayName)" -ForegroundColor White
            }
            Write-Host "`nFound $($rules.Count) TGF rules" -ForegroundColor Yellow
        }
        "2" {
            Write-Host "`n[*] Loading blocked rules..." -ForegroundColor Cyan
            $rules = Get-TGFFirewallRules -Filter "Blocked"
            foreach ($r in $rules | Select-Object -First 20) {
                Write-Host "  🚫 $($r.DisplayName)" -ForegroundColor Red
            }
            Write-Host "`nFound $($rules.Count) blocked rules" -ForegroundColor Yellow
        }
        "3" {
            Write-Host "`n[?] Add telemetry blocker rules? [Y/N]: " -NoNewline -ForegroundColor Yellow
            $confirm = Read-Host
            if ($confirm -match "^[Yy]") {
                Write-Host "[*] Adding telemetry blockers..." -ForegroundColor Cyan
                $results = Add-TGFTelemetryBlockRules
                $success = ($results | Where-Object { $_.Success }).Count
                Write-Host "[+] $success blocker rules added!" -ForegroundColor Green
            }
        }
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# Power Plan CLI
function Show-PowerPlanCLI {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                 ⚡ POWER PLAN CREATOR                       ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] 🚀 Create Ultra Performance                           ║" -ForegroundColor Green
    Write-Host "║  [2] ⚡ Create Low Latency Gaming                          ║" -ForegroundColor Yellow
    Write-Host "║  [3] ⚖️  Create Balanced Gaming                             ║" -ForegroundColor White
    Write-Host "║  [4] 📺 Create Streaming                                   ║" -ForegroundColor White
    Write-Host "║  [5] 📋 List Current Power Plans                           ║" -ForegroundColor White
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    $planMap = @{
        "1" = "TGF-UltraPerformance"
        "2" = "TGF-LowLatency"
        "3" = "TGF-Balanced"
        "4" = "TGF-Streaming"
    }
    
    if ($planMap.ContainsKey($choice)) {
        $planName = $planMap[$choice]
        Write-Host "`n[*] Creating $planName..." -ForegroundColor Cyan
        $result = New-TGFPowerPlan -PresetName $planName
        if ($result.Success) {
            Write-Host "[+] Power plan created: $($result.Name)" -ForegroundColor Green
            Write-Host "[?] Activate now? [Y/N]: " -NoNewline
            $activate = Read-Host
            if ($activate -match "^[Yy]") {
                Set-TGFActivePowerPlan -GUID $result.GUID
                Write-Host "[+] Power plan activated!" -ForegroundColor Green
            }
        } else {
            Write-Host "[-] Failed: $($result.Message)" -ForegroundColor Red
        }
    } elseif ($choice -eq "5") {
        Write-Host "`n[*] Current power plans:" -ForegroundColor Cyan
        $plans = Get-TGFPowerPlans
        foreach ($p in $plans) {
            $active = if ($p.IsActive) { " [ACTIVE]" } else { "" }
            Write-Host "  • $($p.Name)$active" -ForegroundColor $(if ($p.IsActive) { "Green" } else { "White" })
        }
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# NIC Tuner CLI
function Show-NICTunerCLI {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                 🌐 ULTRA NIC TUNER                          ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] 🔍 Analyze NICs                                       ║" -ForegroundColor White
    Write-Host "║  [2] 🎯 Standard Tuning                                    ║" -ForegroundColor Green
    Write-Host "║  [3] ⚡ Ultra Instinct Tuning (Aggressive)                 ║" -ForegroundColor Yellow
    Write-Host "║  [4] 📄 Generate Report                                    ║" -ForegroundColor White
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    switch ($choice) {
        "1" {
            Write-Host "`n[*] Analyzing network adapters..." -ForegroundColor Cyan
            $report = Get-TGFNICTuningReport
            foreach ($nic in $report) {
                $color = "Gray"
                Write-Host "`n  $($nic.Adapter)" -ForegroundColor White
                Write-Host "    Vendor: $($nic.Vendor)" -ForegroundColor Gray
                Write-Host "    Speed: $($nic.Speed)" -ForegroundColor Gray
                Write-Host "    Treiberangaben erfasst: " -NoNewline -ForegroundColor Gray
                Write-Host "$($nic.Score) - $($nic.Status)" -ForegroundColor $color
                if ($nic.Issues.Count -gt 0) {
                    Write-Host "    Issues:" -ForegroundColor Yellow
                    foreach ($issue in $nic.Issues) {
                        Write-Host "      ⚠ $issue" -ForegroundColor Yellow
                    }
                }
            }
        }
        "2" {
            Write-Host "`n[*] Applying standard NIC tuning..." -ForegroundColor Cyan
            $outcome = Invoke-TGFAutoTune
            if(-not $outcome.Success){Write-Warning $outcome.Error}else{Write-Host "$($outcome.Changes.Count) changes. Backup $($outcome.BackupPath)"}
        }
        "3" {
            Write-Host "`n[?] Apply aggressive tuning including RSC and QoS changes outside the adapter backup? [Y/N]: " -NoNewline -ForegroundColor Yellow
            $confirm = Read-Host
            if ($confirm -match "^[Yy]") {
                Write-Host "[*] Applying Ultra Instinct NIC tuning..." -ForegroundColor Yellow
                $outcome = Invoke-TGFAutoTune -Aggressive
                if(-not $outcome.Success){Write-Warning $outcome.Error}else{Write-Host "$($outcome.Changes.Count) changes. Backup $($outcome.BackupPath)"}
            }
        }
        "4" {
            $report = Get-TGFNICTuningReport
            $reportPath = Join-Path $env:TEMP "TGF_NIC_Report_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
            $report | ConvertTo-Json -Depth 5 | Set-Content $reportPath
            Write-Host "[+] Report saved: $reportPath" -ForegroundColor Green
            Start-Process notepad.exe $reportPath
        }
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# App Installer CLI
function Show-AppInstallerCLI {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                 📦 APP INSTALLER                            ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] 🎮 Install Gaming Apps (Discord, Steam, etc.)         ║" -ForegroundColor White
    Write-Host "║  [2] 🌐 Install Browsers (Firefox, Chrome, Brave)          ║" -ForegroundColor White
    Write-Host "║  [3] 🛠️  Install Utilities (7-Zip, Notepad++, etc.)        ║" -ForegroundColor White
    Write-Host "║  [4] 📦 Install WinGet                                     ║" -ForegroundColor Yellow
    Write-Host "║  [5] 🍫 Install Chocolatey                                 ║" -ForegroundColor Yellow
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    $appCategories = @{
        "1" = @("Discord.Discord", "Valve.Steam", "EpicGames.EpicGamesLauncher")
        "2" = @("Mozilla.Firefox", "Google.Chrome", "Brave.Brave")
        "3" = @("7zip.7zip", "Notepad++.Notepad++", "VideoLAN.VLC")
    }
    
    if ($appCategories.ContainsKey($choice)) {
        $apps = $appCategories[$choice]
        foreach ($app in $apps) {
            Write-Host "[*] Installing $app..." -ForegroundColor Cyan
            try {
                $entry = @((Get-TGFAppCatalog).Values | ForEach-Object { $_ } | Where-Object { $_.WinGet -eq $app }) | Select-Object -First 1
                if (-not $entry) { throw "Unknown application: $app" }
                $result = Install-TGFApp -App $entry
                if ($result.Success) {
                    Write-Host "[+] $app installed!" -ForegroundColor Green
                } else {
                    Write-Host "[-] $app failed: $($result.Message)" -ForegroundColor Red
                }
            } catch {
                Write-Host "[-] $app error: $($_.Exception.Message)" -ForegroundColor Red
            }
        }
    } elseif ($choice -eq "4") {
        Write-Host "[*] Installing WinGet..." -ForegroundColor Cyan
        Install-TGFWinGet
    } elseif ($choice -eq "5") {
        Write-Host "[*] Installing Chocolatey..." -ForegroundColor Cyan
        Install-TGFChocolatey
    }
    
    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# Runtime Installer CLI
function Show-RuntimeInstallerCLI {
    Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║                 🔧 RUNTIME INSTALLER                        ║" -ForegroundColor Cyan
    Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    Write-Host "║  [1] Install Visual C++ Redistributables (All)             ║" -ForegroundColor White
    Write-Host "║  [2] Install .NET Desktop Runtimes (6 + 8)                 ║" -ForegroundColor White
    Write-Host "║  [3] Install DirectX End-User Runtime                      ║" -ForegroundColor White
    Write-Host "║  [4] Install XNA Framework                                 ║" -ForegroundColor White
    Write-Host "║  [5] 🚀 Install ALL Runtimes                               ║" -ForegroundColor Green
    Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
    Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    Write-Host "`nSelect option: " -NoNewline
    $choice = Read-Host
    
    $groups = @{
        '1' = @('VCRedist2015-2022_x64','VCRedist2015-2022_x86')
        '2' = @('DotNet6Desktop','DotNet8Desktop')
        '3' = @('DirectX')
        '4' = @('XNAFramework')
        '5' = @((Get-TGFRuntimes).Keys)
    }
    foreach ($key in $groups[$choice]) {
        $result = Install-TGFRuntime -RuntimeKey $key
        Write-Host "$key - $($result.Message)" -ForegroundColor $(if ($result.Success) { 'Green' } else { 'Red' })
    }

    Write-Host "`nPress Enter to continue..." -NoNewline
    Read-Host
}

# Main entry point
function Start-TGF {
    Clear-Host
    Show-Banner
    
    # Only show CLI disclaimer if NOT in GUI mode (GUI has its own disclaimer in startup dialog)
    if (-not $SkipDisclaimer -and ($Mode -eq "CLI" -or $ApplyProfile)) {
        Show-Disclaimer
    }
    
    # Comprehensive requirements check (first run or always)
    if (Get-Command Test-TGF5Requirements -ErrorAction SilentlyContinue) {
        $reqCheck = Test-TGF5Requirements -Silent
        if (-not $reqCheck.CanRun) {
            Show-RequirementsReport -Results $reqCheck
            Write-Host ""
            Write-Host "[?] Versuchen, fehlende Komponenten automatisch zu installieren? [Y/N]: " -NoNewline -ForegroundColor Yellow
            $autoFix = Read-Host
            if ($autoFix -match "^[Yy]") {
                Invoke-RequirementsAutoFix -Results $reqCheck
            }
            Write-Host "`nPress Enter to exit..." -NoNewline
            Read-Host
            exit 1
        }
    }
    
    # Basic system info output
    if (-not (Test-SystemRequirements)) {
        Write-Host "`nPress Enter to exit..." -NoNewline
        Read-Host
        exit 1
    }
    
    # Direct profile apply
    if ($ApplyProfile) {
        Write-Host "[*] Applying profile: $ApplyProfile" -ForegroundColor Cyan
        $outcome = Invoke-TGFProfile -ProfileName $ApplyProfile -CreateRestorePoint -ErrorAction Stop
        if (-not $outcome.Success) { exit 3 }
        exit 0
    }
    
    # Mode selection
    if ($Mode -eq "CLI") {
        Show-CLIMenu
    } else {
        # Launch WPF GUI
        $guiPath = Join-Path $TGFRoot "gui\MainWindow.ps1"
        if (Test-Path $guiPath) {
            . $guiPath -Language $Language -BeginnerMode:$BeginnerMode
            Start-TGFGui -Language $Language -BeginnerMode:$BeginnerMode
            if($script:TGFRequestAppUpdate){
                if($env:TGF5_CLASSIC_HANDOVER -eq '1'){exit 76}
                $path=Join-Path (Split-Path -Parent $TGFRoot) 'TGF5.exe'
                if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw 'TGF5.exe fehlt / TGF5.exe missing.'}
                (New-Object -ComObject Shell.Application).ShellExecute($path,'-AppUpdate',(Split-Path -Parent $path),'open',1)
            }
        } else {
            Write-Host "[!] GUI not found, falling back to CLI mode..." -ForegroundColor Yellow
            Show-CLIMenu
        }
    }
}

# ═══════════════════════════════════════════════════════════════════════════════
# HARDCORE TOOLS CLI
# ═══════════════════════════════════════════════════════════════════════════════

function Show-HardcoreToolsCLI {
    while ($true) {
        Write-Host "`n╔════════════════════════════════════════════════════════════╗" -ForegroundColor Red
        Write-Host "║           ☢️  HARDCORE TOOLS - EXPERTS ONLY!                 ║" -ForegroundColor Red
        Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Red
        Write-Host "║  [1] 🧠 CPU Topology Scanner                               ║" -ForegroundColor White
        Write-Host "║  [2] 🎯 Interrupt Affinity Calculator                      ║" -ForegroundColor White
        Write-Host "║  [3] ⚡ Sleep scheduling jitter                                  ║" -ForegroundColor White
        Write-Host "║  [4] 🔌 PCI Interrupt Policy                               ║" -ForegroundColor White
        Write-Host "║  [5] 📊 CPU Power State Monitor                            ║" -ForegroundColor White
        Write-Host "║  [6] 📝 Generate Full Hardcore Report                      ║" -ForegroundColor Yellow
        Write-Host "╠════════════════════════════════════════════════════════════╣" -ForegroundColor Red
        Write-Host "║  [7] ☢️  REVIEW EXPERIMENTAL TWEAKS                         ║" -ForegroundColor Red
        Write-Host "║  [0] Back                                                  ║" -ForegroundColor White
        Write-Host "╚════════════════════════════════════════════════════════════╝" -ForegroundColor Red
        
        Write-Host "`nSelect option: " -NoNewline
        $choice = Read-Host
        
        switch ($choice) {
            "1" {
                Write-Host "`n[*] Scanning CPU Topology..." -ForegroundColor Cyan
                $topology = Get-TGFCPUTopology
                Write-Host "`n  CPU: $($topology.Name)" -ForegroundColor White
                Write-Host "  Vendor: $($topology.Vendor)" -ForegroundColor White
                Write-Host "  Cores: $($topology.PhysicalCores) | Threads: $($topology.LogicalProcessors)" -ForegroundColor White
                foreach ($g in $topology.ProcessorGroups) {
                    Write-Host "  Group $($g.Index) | Logical CPU numbers $($g.Logical -join ', ')" -ForegroundColor White
                }
                Write-Host "  Efficiency classes $($topology.EfficiencyClasses -join ', ')" -ForegroundColor White
                Write-Host $topology.Note -ForegroundColor Gray
                if ($topology.Error) { Write-Host $topology.Error -ForegroundColor Yellow }
            }
            "2" {
                Write-Host "`n[*] Calculating Affinity Recommendations..." -ForegroundColor Cyan
                $recommendations = Get-TGFInterruptAffinityRecommendation
                Write-Host "`n  Strategy: $($recommendations.Strategy)" -ForegroundColor Green
                Write-Host "  $($recommendations.Description)" -ForegroundColor Gray
                Write-Host "`n  USB/Mouse: $($recommendations.USB_Mouse.Mask)" -ForegroundColor White
                Write-Host "    → $($recommendations.USB_Mouse.Reason)" -ForegroundColor Gray
                Write-Host "  GPU: $($recommendations.GPU.Mask)" -ForegroundColor White
                Write-Host "    → $($recommendations.GPU.Reason)" -ForegroundColor Gray
                Write-Host "  NVMe: $($recommendations.NVMe.Mask)" -ForegroundColor White
                Write-Host "    → $($recommendations.NVMe.Reason)" -ForegroundColor Gray
                Write-Host "  Network: $($recommendations.Network.Mask)" -ForegroundColor White
                Write-Host "    → $($recommendations.Network.Reason)" -ForegroundColor Gray
            }
            "3" {
                Write-Host "`n[*] Running Sleep scheduling jitter (10 samples)..." -ForegroundColor Cyan
                $result = Get-TGFDPCLatencyCheck -SampleCount 10 -IntervalMs 100
                $ratingColor = switch -Regex ($result.Rating) {
                    "Excellent" { "Green" }
                    "Good" { "Green" }
                    "Acceptable" { "Yellow" }
                    default { "Red" }
                }
                Write-Host "`n  Rating: $($result.Rating)" -ForegroundColor $ratingColor
                Write-Host "  Average: $($result.Average) µs" -ForegroundColor White
                Write-Host "  Maximum: $($result.Maximum) µs" -ForegroundColor White
                Write-Host "  Interrupts/s: $($result.InterruptsPerSec)" -ForegroundColor White
                if ($result.Issues.Count -gt 0) {
                    Write-Host "`n  Issues:" -ForegroundColor Yellow
                    foreach ($issue in $result.Issues) {
                        Write-Host "    ⚠️ $issue" -ForegroundColor Yellow
                    }
                }
            }
            "4" {
                Write-Host "`n[*] Scanning PCI devices for MSI-X..." -ForegroundColor Cyan
                $devices = Get-TGFMSIXStatus
                $critical = $devices | Where-Object { $_.Type -in @("GPU", "Storage", "Network", "USB") }
                Write-Host "`n  Found $($devices.Count) PCI devices" -ForegroundColor White
                Write-Host ""
                foreach ($type in @("GPU", "Storage", "Network", "USB")) {
                    $typeDevices = $devices | Where-Object { $_.Type -eq $type }
                    if ($typeDevices) {
                        Write-Host "  $type Devices:" -ForegroundColor Cyan
                        foreach ($dev in $typeDevices) {
                            $capability=if($dev.InterruptCapabilityKnown){"MSI=$($dev.MSISupported), MSI-X=$($dev.MSIXSupported)"}else{'Capabilities unknown'}
                            Write-Host "    $($dev.Name) · $capability · $($dev.MSIRequested)" -ForegroundColor White
                        }
                    }
                }
                Write-Host "  Windows reports hardware support and registry requests separately. The active interrupt type remains unknown." -ForegroundColor Yellow
            }
            "5" {
                Write-Host "`n[*] Getting CPU Power State..." -ForegroundColor Cyan
                $state = Get-TGFCPUPowerState
                Write-Host "`n  Power Plan: $($state.PowerPlan)" -ForegroundColor White
                Write-Host "  Average Frequency: $($state.AverageFrequency) MHz" -ForegroundColor White
                Write-Host "  Min/Max: $($state.MinFrequency) - $($state.MaxFrequency) MHz" -ForegroundColor White
                if ($state.Warning) {
                    Write-Host "`n  ⚠️ $($state.Warning)" -ForegroundColor Yellow
                }
            }
            "6" {
                Write-Host "`n[*] Generating Full Hardcore Report..." -ForegroundColor Cyan
                $report = Get-TGFHardcoreReport
                $reportPath = Join-Path $env:TEMP "TGF_Hardcore_Report_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
                $reportText = $report | ConvertTo-Json -Depth 5
                $reportText | Set-Content -Path $reportPath -Encoding UTF8
                Write-Host "[+] Report saved to: $reportPath" -ForegroundColor Green
                Start-Process notepad.exe $reportPath
            }
            "7" {
                Get-TGFTweakCatalog | Where-Object { $_.Category -match 'hardcore' } |
                    Format-Table Id,Name,Risk,RequiresReboot -Wrap | Out-Host
            }
            "0" { return }
            default { Write-Host "Invalid option" -ForegroundColor Red }
        }
        
        Write-Host "`nPress Enter to continue..." -NoNewline
        Read-Host
    }
}

# Global error handler - catches unhandled exceptions
try {
    Start-TGF
    exit 0
}
catch {
    $errorMsg = $_.Exception.Message
    $errorStack = $_.ScriptStackTrace

    # Log to file
    $logPath = Join-Path $env:LOCALAPPDATA "TGF5\logs"
    if (-not (Test-Path $logPath)) {
        New-Item -Path $logPath -ItemType Directory -Force | Out-Null
    }
    $crashLog = Join-Path $logPath "crash_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"
    @"
TGF Tuning Pack 5.0.2 - Crash Report
===================================
Time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
Error: $errorMsg

Stack Trace:
$errorStack

Full Exception:
$($_ | Out-String)
"@ | Set-Content $crashLog -Encoding UTF8

    # Show error to user
    Write-Host "`n" -NoNewline
    Write-Host "╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Red
    Write-Host "║                    FATAL ERROR                               ║" -ForegroundColor Red
    Write-Host "╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Red
    Write-Host ""
    Write-Host "  An unexpected error occurred:" -ForegroundColor Red
    Write-Host "  $errorMsg" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  Crash log saved to:" -ForegroundColor Gray
    Write-Host "  $crashLog" -ForegroundColor White
    Write-Host ""

    if ($Mode -eq "CLI" -or $ApplyProfile) { exit 1 }
    # Try to show MessageBox if GUI assemblies are loaded
    try {
        Add-Type -AssemblyName PresentationFramework -ErrorAction SilentlyContinue
        [System.Windows.MessageBox]::Show(
            "Ein unerwarteter Fehler ist aufgetreten:`n`n$errorMsg`n`nCrash-Log: $crashLog",
            "TGF Tuning Pack - Fehler",
            "OK",
            "Error"
        ) | Out-Null
    }
    catch {
        # GUI not available, console message already shown
    }

    Write-Host "  Press Enter to exit..." -NoNewline
    Read-Host
    exit 1
}
