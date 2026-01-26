#Requires -Version 5.1

<#
.SYNOPSIS
    Upload TGF5 content to CDN
.DESCRIPTION
    Uploads plugin manifests, news, and updates to cdn.thegeekfreaks.de
.NOTES
    Author: TheGeekFreaks Team
    CDN: cdn.thegeekfreaks.de
    Path: /Download/Tweaks/TuningPack5
#>

param(
    [string]$Username = "alex",
    [string]$Password,
    [switch]$InitFolders,
    [switch]$UploadAll
)

$FtpHost = "cdn.thegeekfreaks.de"
$BasePath = "/Download/Tweaks/TuningPack5"
$LocalContentPath = Join-Path $PSScriptRoot "..\cdn_content"

# Get password if not provided
if (-not $Password) {
    $securePass = Read-Host "Enter FTP password for $Username@$FtpHost" -AsSecureString
    $Password = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePass)
    )
}

function New-FTPDirectory {
    param([string]$Path)
    
    try {
        $ftpUri = "ftp://$FtpHost$BasePath$Path"
        $request = [System.Net.FtpWebRequest]::Create($ftpUri)
        $request.Method = [System.Net.WebRequestMethods+Ftp]::MakeDirectory
        $request.Credentials = New-Object System.Net.NetworkCredential($Username, $Password)
        $response = $request.GetResponse()
        $response.Close()
        Write-Host "[OK] Created: $Path" -ForegroundColor Green
    }
    catch {
        if ($_.Exception.Message -match "exists") {
            Write-Host "[--] Exists: $Path" -ForegroundColor Yellow
        } else {
            Write-Host "[!!] Failed: $Path - $($_.Exception.Message)" -ForegroundColor Red
        }
    }
}

function Send-FTPFile {
    param(
        [string]$LocalFile,
        [string]$RemotePath
    )
    
    if (-not (Test-Path $LocalFile)) {
        Write-Host "[!!] Not found: $LocalFile" -ForegroundColor Red
        return
    }
    
    try {
        $ftpUri = "ftp://$FtpHost$BasePath$RemotePath"
        $request = [System.Net.FtpWebRequest]::Create($ftpUri)
        $request.Method = [System.Net.WebRequestMethods+Ftp]::UploadFile
        $request.Credentials = New-Object System.Net.NetworkCredential($Username, $Password)
        $request.UseBinary = $true
        $request.UsePassive = $true
        
        $content = [System.IO.File]::ReadAllBytes($LocalFile)
        $request.ContentLength = $content.Length
        
        $stream = $request.GetRequestStream()
        $stream.Write($content, 0, $content.Length)
        $stream.Close()
        
        $response = $request.GetResponse()
        $response.Close()
        
        Write-Host "[OK] Uploaded: $RemotePath" -ForegroundColor Green
    }
    catch {
        Write-Host "[!!] Failed: $RemotePath - $($_.Exception.Message)" -ForegroundColor Red
    }
}

# Test connection first
Write-Host "`n=== Testing FTP Connection ===" -ForegroundColor Cyan
try {
    $ftpUri = "ftp://$FtpHost$BasePath/"
    $request = [System.Net.FtpWebRequest]::Create($ftpUri)
    $request.Method = [System.Net.WebRequestMethods+Ftp]::ListDirectory
    $request.Credentials = New-Object System.Net.NetworkCredential($Username, $Password)
    $request.Timeout = 10000
    $response = $request.GetResponse()
    $response.Close()
    Write-Host "[OK] Connection successful to $FtpHost" -ForegroundColor Green
}
catch {
    Write-Host "[!!] Connection failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Trying with alternative password..." -ForegroundColor Yellow
    
    # Try alternative password
    $Password = $Password + "!"
    try {
        $request = [System.Net.FtpWebRequest]::Create($ftpUri)
        $request.Method = [System.Net.WebRequestMethods+Ftp]::ListDirectory
        $request.Credentials = New-Object System.Net.NetworkCredential($Username, $Password)
        $request.Timeout = 10000
        $response = $request.GetResponse()
        $response.Close()
        Write-Host "[OK] Connection successful with alternative password" -ForegroundColor Green
    }
    catch {
        Write-Host "[!!] Both passwords failed. Exiting." -ForegroundColor Red
        exit 1
    }
}

# Initialize folder structure
if ($InitFolders) {
    Write-Host "`n=== Creating CDN Folder Structure ===" -ForegroundColor Cyan
    $folders = @("/plugins", "/updates", "/manifests", "/news", "/profiles", "/releases")
    foreach ($folder in $folders) {
        New-FTPDirectory -Path $folder
    }
}

# Upload content
if ($UploadAll) {
    Write-Host "`n=== Uploading CDN Content ===" -ForegroundColor Cyan
    
    # Manifests
    $manifestPath = Join-Path $LocalContentPath "manifests\plugins.json"
    if (Test-Path $manifestPath) {
        Send-FTPFile -LocalFile $manifestPath -RemotePath "/manifests/plugins.json"
    }
    
    # News
    $newsPath = Join-Path $LocalContentPath "news\latest.json"
    if (Test-Path $newsPath) {
        Send-FTPFile -LocalFile $newsPath -RemotePath "/news/latest.json"
    }
    
    # Updates
    $updatePath = Join-Path $LocalContentPath "updates\version.json"
    if (Test-Path $updatePath) {
        Send-FTPFile -LocalFile $updatePath -RemotePath "/updates/version.json"
    }
}

Write-Host "`n=== Done ===" -ForegroundColor Cyan
Write-Host "CDN URL: https://cdn.thegeekfreaks.de$BasePath" -ForegroundColor Gray
