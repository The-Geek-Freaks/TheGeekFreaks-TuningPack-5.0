#Requires -Version 5.1
<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Requirements Checker
.DESCRIPTION
    Checks and installs required components for TGF5 to run properly.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:RequirementsRoot = $PSScriptRoot

# Requirements Configuration
$script:TGF5Requirements = @{
    PowerShell = @{
        MinVersion = "5.1"
        Recommended = "7.0"
        Critical = $true
    }
    DotNetFramework = @{
        MinVersion = "4.7.2"
        MinRelease = 461808
        Critical = $true
    }
    Windows = @{
        MinBuild = 17763  # Windows 10 1809
        SupportedOS = @("Windows 10", "Windows 11")
        Critical = $true
    }
    Assemblies = @(
        "PresentationFramework",
        "PresentationCore", 
        "WindowsBase",
        "System.Xaml"
    )
}

function Test-TGF5Requirements {
    <#
    .SYNOPSIS
        Comprehensive requirements check for TGF5
    .DESCRIPTION
        Checks PowerShell, .NET, Windows version, assemblies and more
    .PARAMETER AutoFix
        Attempt to automatically fix missing requirements
    .PARAMETER Silent
        Don't output to console
    #>
    param(
        [switch]$AutoFix,
        [switch]$Silent
    )
    
    $results = @{
        Success = $true
        Checks = @()
        Warnings = @()
        Errors = @()
        CanRun = $true
    }
    
    # ═══════════════════════════════════════════════════════════════
    # 1. POWERSHELL VERSION
    # ═══════════════════════════════════════════════════════════════
    $psVersion = $PSVersionTable.PSVersion
    $psCheck = @{
        Name = "PowerShell"
        Required = $script:TGF5Requirements.PowerShell.MinVersion
        Current = "$($psVersion.Major).$($psVersion.Minor)"
        Status = "OK"
        Critical = $true
    }
    
    if ($psVersion.Major -lt 5 -or ($psVersion.Major -eq 5 -and $psVersion.Minor -lt 1)) {
        $psCheck.Status = "FAIL"
        $results.Errors += "PowerShell 5.1 oder höher erforderlich (aktuell: $($psCheck.Current))"
        $results.CanRun = $false
    } elseif ($psVersion.Major -lt 7) {
        $psCheck.Status = "WARN"
        $results.Warnings += "PowerShell 7+ empfohlen für beste Performance"
    }
    $results.Checks += $psCheck
    
    # ═══════════════════════════════════════════════════════════════
    # 2. .NET FRAMEWORK VERSION
    # ═══════════════════════════════════════════════════════════════
    $dotNetCheck = @{
        Name = ".NET Framework"
        Required = $script:TGF5Requirements.DotNetFramework.MinVersion
        Current = "Unknown"
        Status = "OK"
        Critical = $true
    }
    
    try {
        $netKey = "HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full"
        if (Test-Path $netKey) {
            $release = (Get-ItemProperty $netKey -Name Release -ErrorAction SilentlyContinue).Release
            
            $versionMap = @{
                528040 = "4.8"; 528049 = "4.8"
                461808 = "4.7.2"; 461814 = "4.7.2"
                461308 = "4.7.1"; 461310 = "4.7.1"
                460798 = "4.7"; 460805 = "4.7"
                394802 = "4.6.2"; 394806 = "4.6.2"
                394254 = "4.6.1"; 394271 = "4.6.1"
                393295 = "4.6"; 393297 = "4.6"
            }
            
            $dotNetCheck.Current = if ($versionMap[$release]) { $versionMap[$release] } else { "4.x (Release: $release)" }
            
            if ($release -lt $script:TGF5Requirements.DotNetFramework.MinRelease) {
                $dotNetCheck.Status = "FAIL"
                $results.Errors += ".NET Framework 4.7.2 oder höher erforderlich"
                $results.CanRun = $false
            }
        } else {
            $dotNetCheck.Status = "FAIL"
            $dotNetCheck.Current = "Nicht installiert"
            $results.Errors += ".NET Framework 4.7.2 nicht gefunden"
            $results.CanRun = $false
        }
    } catch {
        $dotNetCheck.Status = "WARN"
        $dotNetCheck.Current = "Konnte nicht ermittelt werden"
        $results.Warnings += ".NET Version konnte nicht geprüft werden"
    }
    $results.Checks += $dotNetCheck
    
    # ═══════════════════════════════════════════════════════════════
    # 3. WINDOWS VERSION
    # ═══════════════════════════════════════════════════════════════
    $osInfo = Get-CimInstance Win32_OperatingSystem
    $osBuild = [int]$osInfo.BuildNumber
    
    $winCheck = @{
        Name = "Windows"
        Required = "Windows 10 1809+"
        Current = "$($osInfo.Caption) (Build $osBuild)"
        Status = "OK"
        Critical = $true
    }
    
    if ($osBuild -lt $script:TGF5Requirements.Windows.MinBuild) {
        $winCheck.Status = "FAIL"
        $results.Errors += "Windows 10 Version 1809 oder höher erforderlich"
        $results.CanRun = $false
    }
    $results.Checks += $winCheck
    
    # ═══════════════════════════════════════════════════════════════
    # 4. ADMINISTRATOR RIGHTS
    # ═══════════════════════════════════════════════════════════════
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    
    $adminCheck = @{
        Name = "Administrator"
        Required = "Ja"
        Current = if ($isAdmin) { "Ja" } else { "Nein" }
        Status = if ($isAdmin) { "OK" } else { "FAIL" }
        Critical = $true
    }
    
    if (-not $isAdmin) {
        $results.Errors += "Administrator-Rechte erforderlich"
        $results.CanRun = $false
    }
    $results.Checks += $adminCheck
    
    # ═══════════════════════════════════════════════════════════════
    # 5. WPF ASSEMBLIES
    # ═══════════════════════════════════════════════════════════════
    $assemblyCheck = @{
        Name = "WPF Assemblies"
        Required = "PresentationFramework, etc."
        Current = "Prüfe..."
        Status = "OK"
        Critical = $true
    }
    
    $missingAssemblies = @()
    foreach ($assembly in $script:TGF5Requirements.Assemblies) {
        try {
            Add-Type -AssemblyName $assembly -ErrorAction Stop
        } catch {
            $missingAssemblies += $assembly
        }
    }
    
    if ($missingAssemblies.Count -gt 0) {
        $assemblyCheck.Status = "FAIL"
        $assemblyCheck.Current = "Fehlt: $($missingAssemblies -join ', ')"
        $results.Errors += "WPF Assemblies fehlen: $($missingAssemblies -join ', ')"
        $results.CanRun = $false
    } else {
        $assemblyCheck.Current = "Alle vorhanden"
    }
    $results.Checks += $assemblyCheck
    
    # ═══════════════════════════════════════════════════════════════
    # 6. OPTIONAL: WINGET
    # ═══════════════════════════════════════════════════════════════
    $wingetCheck = @{
        Name = "WinGet"
        Required = "Optional"
        Current = "Nicht installiert"
        Status = "WARN"
        Critical = $false
    }
    
    try {
        $wingetVersion = winget --version 2>$null
        if ($wingetVersion) {
            $wingetCheck.Current = $wingetVersion
            $wingetCheck.Status = "OK"
        }
    } catch { }
    
    if ($wingetCheck.Status -ne "OK") {
        $results.Warnings += "WinGet nicht installiert - App-Installation eingeschränkt"
    }
    $results.Checks += $wingetCheck
    
    # ═══════════════════════════════════════════════════════════════
    # 7. EXECUTION POLICY
    # ═══════════════════════════════════════════════════════════════
    $execPolicy = (Get-ExecutionPolicy).ToString()
    $policyCheck = @{
        Name = "Execution Policy"
        Required = "RemoteSigned/Bypass"
        Current = $execPolicy
        Status = "OK"
        Critical = $false
    }
    
    if ($execPolicy -eq "Restricted") {
        $policyCheck.Status = "WARN"
        $results.Warnings += "Execution Policy ist 'Restricted' - Skripts könnten blockiert werden"
    }
    $results.Checks += $policyCheck
    
    # ═══════════════════════════════════════════════════════════════
    # 8. DISK SPACE
    # ═══════════════════════════════════════════════════════════════
    $systemDrive = $env:SystemDrive
    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$systemDrive'"
    $freeGB = [math]::Round($disk.FreeSpace / 1GB, 1)
    
    $diskCheck = @{
        Name = "Freier Speicher ($systemDrive)"
        Required = "> 500 MB"
        Current = "$freeGB GB"
        Status = "OK"
        Critical = $false
    }
    
    if ($freeGB -lt 0.5) {
        $diskCheck.Status = "WARN"
        $results.Warnings += "Wenig freier Speicherplatz auf $systemDrive ($freeGB GB)"
    }
    $results.Checks += $diskCheck
    
    # Set overall success
    $results.Success = ($results.Errors.Count -eq 0)
    
    # Output if not silent
    if (-not $Silent) {
        Show-RequirementsReport -Results $results
    }
    
    # Auto-fix if requested
    if ($AutoFix -and -not $results.Success) {
        $results = Invoke-RequirementsAutoFix -Results $results
    }
    
    return $results
}

function Show-RequirementsReport {
    param([hashtable]$Results)
    
    Write-Host ""
    Write-Host "╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║              TGF5 REQUIREMENTS CHECK                         ║" -ForegroundColor Cyan
    Write-Host "╠══════════════════════════════════════════════════════════════╣" -ForegroundColor Cyan
    
    foreach ($check in $Results.Checks) {
        $statusIcon = switch ($check.Status) {
            "OK"   { "✓"; $color = "Green" }
            "WARN" { "⚠"; $color = "Yellow" }
            "FAIL" { "✗"; $color = "Red" }
            default { "?"; $color = "Gray" }
        }
        
        $line = "║  [$statusIcon] $($check.Name.PadRight(20)) $($check.Current.PadRight(25))"
        if ($line.Length -gt 64) { $line = $line.Substring(0, 61) + "..." }
        $line = $line.PadRight(63) + "║"
        
        Write-Host $line -ForegroundColor $color
    }
    
    Write-Host "╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    
    if ($Results.Warnings.Count -gt 0) {
        Write-Host ""
        Write-Host "⚠ Warnungen:" -ForegroundColor Yellow
        foreach ($warn in $Results.Warnings) {
            Write-Host "  • $warn" -ForegroundColor Yellow
        }
    }
    
    if ($Results.Errors.Count -gt 0) {
        Write-Host ""
        Write-Host "✗ Fehler (müssen behoben werden):" -ForegroundColor Red
        foreach ($err in $Results.Errors) {
            Write-Host "  • $err" -ForegroundColor Red
        }
    }
    
    Write-Host ""
    if ($Results.CanRun) {
        Write-Host "✓ System erfüllt alle Anforderungen!" -ForegroundColor Green
    } else {
        Write-Host "✗ System erfüllt NICHT alle Anforderungen!" -ForegroundColor Red
    }
    Write-Host ""
}

function Invoke-RequirementsAutoFix {
    <#
    .SYNOPSIS
        Attempts to automatically fix missing requirements
    #>
    param([hashtable]$Results)
    
    Write-Host ""
    Write-Host "Versuche automatische Reparatur..." -ForegroundColor Cyan
    
    $fixed = @()
    
    # Fix .NET Framework
    if ($Results.Errors -match "\.NET Framework") {
        Write-Host "[*] Installiere .NET Framework 4.8..." -ForegroundColor Yellow
        try {
            # Download and install .NET 4.8
            $dotNetUrl = "https://go.microsoft.com/fwlink/?linkid=2088631"
            $installer = Join-Path $env:TEMP "ndp48-web.exe"
            
            Write-Host "    Downloading..." -ForegroundColor Gray
            Invoke-WebRequest -Uri $dotNetUrl -OutFile $installer -UseBasicParsing
            
            Write-Host "    Installing (this may take a while)..." -ForegroundColor Gray
            Start-Process -FilePath $installer -ArgumentList "/q /norestart" -Wait
            
            Remove-Item $installer -Force -ErrorAction SilentlyContinue
            $fixed += ".NET Framework 4.8"
            Write-Host "[+] .NET Framework 4.8 installiert - Neustart erforderlich!" -ForegroundColor Green
        } catch {
            Write-Host "[!] .NET Installation fehlgeschlagen: $_" -ForegroundColor Red
        }
    }
    
    # Fix WinGet
    if ($Results.Warnings -match "WinGet") {
        Write-Host "[*] Installiere WinGet..." -ForegroundColor Yellow
        try {
            # Install via Add-AppxPackage
            $progressPreference = 'SilentlyContinue'
            $wingetUrl = "https://aka.ms/getwinget"
            $wingetInstaller = Join-Path $env:TEMP "Microsoft.DesktopAppInstaller.msixbundle"
            
            Invoke-WebRequest -Uri $wingetUrl -OutFile $wingetInstaller -UseBasicParsing
            Add-AppxPackage -Path $wingetInstaller
            
            Remove-Item $wingetInstaller -Force -ErrorAction SilentlyContinue
            $fixed += "WinGet"
            Write-Host "[+] WinGet installiert!" -ForegroundColor Green
        } catch {
            Write-Host "[!] WinGet Installation fehlgeschlagen: $_" -ForegroundColor Red
            Write-Host "    Bitte manuell über Microsoft Store installieren." -ForegroundColor Yellow
        }
    }
    
    if ($fixed.Count -gt 0) {
        Write-Host ""
        Write-Host "Repariert: $($fixed -join ', ')" -ForegroundColor Green
        Write-Host "Bitte das Programm neu starten!" -ForegroundColor Yellow
    } else {
        Write-Host "Keine automatische Reparatur möglich." -ForegroundColor Yellow
        Write-Host "Bitte die fehlenden Komponenten manuell installieren." -ForegroundColor Yellow
    }
    
    return $Results
}

function Get-TGF5RequirementsSummary {
    <#
    .SYNOPSIS
        Returns a summary of all TGF5 requirements
    #>
    return @"
╔══════════════════════════════════════════════════════════════╗
║           TGF TUNING PACK 5.0 - SYSTEM REQUIREMENTS          ║
╠══════════════════════════════════════════════════════════════╣
║                                                              ║
║  MINIMUM:                                                    ║
║  • Windows 10 Version 1809 (Build 17763) oder höher          ║
║  • PowerShell 5.1                                            ║
║  • .NET Framework 4.7.2                                      ║
║  • Administrator-Rechte                                      ║
║  • 500 MB freier Speicherplatz                               ║
║                                                              ║
║  EMPFOHLEN:                                                  ║
║  • Windows 11 22H2 oder höher                                ║
║  • PowerShell 7.x                                            ║
║  • .NET Framework 4.8                                        ║
║  • WinGet (für App-Installation)                             ║
║  • Chocolatey (für erweiterte Tools)                         ║
║  • Internetverbindung (für Updates & News)                   ║
║                                                              ║
╚══════════════════════════════════════════════════════════════╝
"@
}

# Export functions
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Test-TGF5Requirements',
        'Show-RequirementsReport',
        'Invoke-RequirementsAutoFix',
        'Get-TGF5RequirementsSummary'
    )
}
