# TGF Tuning Pack 5.0 - Main Launcher
# Shows mode selection: Beginner, Pro, CLI

$ErrorActionPreference = "SilentlyContinue"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Definition

# If running from EXE, find the src folder
if (-not (Test-Path "$scriptRoot\src\launcher.ps1")) {
    $scriptRoot = Split-Path -Parent $scriptRoot
}

$launcherPath = Join-Path $scriptRoot "src\launcher.ps1"

if (Test-Path $launcherPath) {
    # Change to script directory and run launcher directly
    Set-Location $scriptRoot
    & $launcherPath
} else {
    Write-Host ""
    Write-Host "  ERROR: TGF5 Launcher nicht gefunden!" -ForegroundColor Red
    Write-Host "  Erwartet: $launcherPath" -ForegroundColor Yellow
    Write-Host "  Script Root: $scriptRoot" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  Bitte stelle sicher, dass die EXE im TuningPack5-Ordner liegt." -ForegroundColor Gray
    Write-Host ""
    Read-Host "  Druecke Enter zum Beenden"
}
