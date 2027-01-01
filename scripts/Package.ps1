#Requires -Version 5.1
param(
    [Parameter(Mandatory)][string]$Destination,
    [string]$SigningThumbprint = '',
    [string]$SignToolPath = '',
    [switch]$AllowUntrustedTestSignature
)
$ErrorActionPreference = 'Stop'
function Assert-NoReparsePath([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    while ($item) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Links are not allowed: $($item.FullName)" }
        $item = if ($item.PSIsContainer) { $item.Parent } else { $item.Directory }
    }
}
$signing = -not [string]::IsNullOrWhiteSpace($SigningThumbprint)
if (!$signing -and ($SignToolPath -or $AllowUntrustedTestSignature)) { throw 'SigningThumbprint is required for signing options.' }
if ($signing) {
    if ($SigningThumbprint -cnotmatch '\A[0-9A-Fa-f]{40}\z') { throw 'SigningThumbprint must be a SHA-1 certificate thumbprint (40 hexadecimal characters).' }
    $SigningThumbprint = $SigningThumbprint.ToUpperInvariant()
    if ($SignToolPath -notmatch '\A[A-Za-z]:\\' -or [IO.Path]::GetFileName($SignToolPath) -ine 'signtool.exe' -or !(Test-Path -LiteralPath $SignToolPath -PathType Leaf)) { throw 'SignToolPath must be an absolute path to signtool.exe.' }
    Assert-NoReparsePath $SignToolPath
    $toolSignature = Get-AuthenticodeSignature -LiteralPath $SignToolPath
    if ($toolSignature.Status -ne 'Valid' -or $toolSignature.SignerCertificate.Subject -notmatch '(?i)(^|,\s*)O=Microsoft Corporation(,|$)') { throw 'SignToolPath must identify a valid Microsoft-signed signtool.exe.' }
}
function Invoke-ReleaseSigning([string]$Path) {
    & $SignToolPath sign /sha1 $SigningThumbprint /fd SHA256 /tr 'http://timestamp.digicert.com' /td SHA256 $Path
    if ($LASTEXITCODE -ne 0) { throw "Signing or timestamping failed: $Path" }
    $signature = Get-AuthenticodeSignature -LiteralPath $Path
    if (!$signature.SignerCertificate -or $signature.SignerCertificate.Thumbprint -ine $SigningThumbprint -or !$signature.TimeStamperCertificate) { throw "Signer or timestamp verification failed: $Path" }
    # Windows PowerShell 5.1 reports CERT_E_UNTRUSTEDROOT (0x800B0109) as UnknownError.
    # Compare against Windows' own localized error, never accept other unknown errors.
    $untrustedRoot = $signature.Status -in 'NotTrusted','UnknownError' -and
        $signature.StatusMessage -ceq [ComponentModel.Win32Exception]::new(-2146762487).Message
    if ($signature.Status -ne 'Valid' -and !($AllowUntrustedTestSignature -and $untrustedRoot -and $signature.SignerCertificate.Subject -ceq $signature.SignerCertificate.Issuer)) { throw "Invalid signature ($($signature.Status)): $Path" }
    if (!$AllowUntrustedTestSignature) {
        & $SignToolPath verify /pa /tw $Path
        if ($LASTEXITCODE -ne 0) { throw "Signature or timestamp verification failed: $Path" }
    }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Split-Path -Parent $PSScriptRoot
$Destination = (Resolve-Path -LiteralPath $Destination -ErrorAction Stop).Path
$name = 'TGF-Tuning-Pack-5.0.2'
$zip = Join-Path $Destination "$name.zip"
$portable = Join-Path $Destination "$name.exe"
if ((Test-Path -LiteralPath $portable) -or (Test-Path -LiteralPath $zip)) { throw 'Choose an empty release directory.' }
if ($signing) {
    Assert-NoReparsePath $Destination
    $signedRoot = Join-Path $Destination $name
    if (Test-Path -LiteralPath $signedRoot) { throw 'Signing destination already exists.' }
    [void][IO.Directory]::CreateDirectory($signedRoot)
}
$files = @(foreach ($path in 'TGF5.exe','Einfach starten.cmd','TGF5_Launcher.ps1','README.md','README.en.md','CHANGELOG.md','LICENSE','NOTICE','CONTRIBUTING.md','desktop/README.md','desktop/vm/README.md','desktop/vm/versions-5.0.csv','desktop/vm/versions-5.0.2.csv','docs/Windows-Aktionen-5.0.2.csv','docs/desktop-5.png','docs/desktop-5-en.png','docs/README.md','docs/tgf5-social.jpg','docs/banner.png','docs/Handbuch.md','docs/SignPath.md','docs/tgf5-hardware.gif','docs/tgf5-hardware.png','docs/dashboard-502.png','docs/dashboard-502-en.png','docs/experiment-502.png','docs/experiment-502-en.png','docs/Tuner-Vergleich.md','docs/dashboard-5.png','docs/dashboard-5-en.png','docs/guide-5-en.png','docs/toplisten-5.png','docs/adapter-5.png','docs/dns-5.png','docs/Kennungen-5.0.3.csv','docs/Messverfahren.md','docs/Plan-5.0.md','docs/Quellencheck.md','docs/WinUtil-LICENSE.txt','docs/Native-LICENSES.txt','docs/WinUtil-Vergleich.md',
    'scripts/TGF5Launcher.cs','scripts/AppShell.cs','scripts/AppUpdate.cs','scripts/BuildUpdater.ps1','src/core/TGF5.Update.exe','desktop/go.mod','desktop/cmd/tgfupdate/main_windows.go','desktop/update/release.pub','scripts/UiLanguage.cs','scripts/ShellMonitor.cs','scripts/ToolHost.cs','scripts/BenchmarkVersion.rc','scripts/RenderBench.cpp','scripts/BuildRender.ps1','scripts/Build.ps1','scripts/Portable.cs','scripts/Package.ps1','scripts/GpuBench.cpp','scripts/BuildGpu.ps1',
    'scripts/BuildNative.ps1','native/Cargo.toml','native/Cargo.lock','native/src/lib.rs','native/src/dns_sb.rs','native/src/registry.rs','native/src/metrics.rs','native/src/statistics.rs','src/core/TGF5.Native.dll',
    'src/core/TGF5.GpuBench.exe','src/core/TGF5.RenderBench.exe','src/modules.json','src/config/ctt-profile-LICENSE.txt','src/plugins/PluginManager.ps1','src/launcher.ps1','src/DISCLAIMER.md','src/README.md',
    'src/Bilder/logo2tran2es.jpg','src/Bilder/tgf-logo.png','src/Bilder/tgf-dreiecke.jpg','src/Bilder/Slogan_White_Trans_1920x360.png','src/docs/PLUGIN_GUIDE.md',
    'src/data/news/news.json','src/data/news/latest.json','src/data/plugins/index.json','src/plugins/catalog-v1.json','src/plugins/CommunityImport.ps1',
    'docs/alpha-profiles.png','docs/alpha-profiles-en.png') { Get-Item -LiteralPath (Join-Path $root $path) })
$files+=@(Get-ChildItem -LiteralPath (Join-Path $root 'desktop/update') -File -Filter '*.go')
foreach ($subdir in 'src/core','src/catalog','src/config','src/gui','src/profiles','src/i18n','icons','tests') {
    $files += @(Get-ChildItem -LiteralPath (Join-Path $root $subdir) -File | Where-Object {
        $_.Extension -in '.ps1','.json','.ico','.xaml','.cs' -and $_.Name -notlike '*.VM.ps1' -and $_.Name -notin 'MainWindow.Profile.ps1','MainWindow.Hardcore.ps1','MainWindow.Handlers.ps1','MainWindow.Tools.ps1'
    })
}
$native=Join-Path $root 'src\core\TGF5.Native.dll'
$stamp=Get-Content -LiteralPath (Join-Path $root 'src\core\NativeStamp.cs') -Raw
$launcher=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes((Join-Path $root 'TGF5.exe')))
$embeddedHash=$launcher.GetType('TGF.NativeEngine').GetProperty('Fingerprint').GetValue($null,$null)
if((Get-FileHash $native).Hash -cne $embeddedHash -or !$stamp.Contains($embeddedHash)){throw 'Buildnummer oder Prüfsumme des Rust-Kerns stimmt nicht überein. scripts\Build.ps1 ausführen.'}
if ($signing) {
    foreach ($relative in 'TGF5.exe','src/core/TGF5.GpuBench.exe','src/core/TGF5.RenderBench.exe') {
        $source = Join-Path $root $relative
        Assert-NoReparsePath $source
        $copy = Join-Path $signedRoot $relative
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $copy))
        Copy-Item -LiteralPath $source -Destination $copy -ErrorAction Stop
        Invoke-ReleaseSigning $copy
    }
    if ((Get-FileHash -LiteralPath $native).Hash -cne $embeddedHash) { throw 'Rust core hash changed during signing.' }
}
$archive = [IO.Compression.ZipFile]::Open($zip,'Create')
try {
    if ($env:GITHUB_SHA -cmatch '^[a-fA-F0-9]{40}$') {
        $entry=$archive.CreateEntry("$name/src/build-source.txt")
        $writer=[IO.StreamWriter]::new($entry.Open(),[Text.UTF8Encoding]::new($false))
        try { $writer.Write($env:GITHUB_SHA.ToLowerInvariant()) } finally { $writer.Dispose() }
    }
    foreach ($file in ($files | Sort-Object FullName)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Link in release: $($file.Name)" }
        $relative = $file.FullName.Substring($root.Length+1).Replace('\','/')
        $entrySource = if ($signing -and $relative -in @('TGF5.exe','src/core/TGF5.GpuBench.exe','src/core/TGF5.RenderBench.exe')) { Join-Path $signedRoot $relative } else { $file.FullName }
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$entrySource,"$name/$relative",[IO.Compression.CompressionLevel]::Optimal)
    }
} finally { $archive.Dispose() }
if ($signing) {
    $checkArchive = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $entry = $checkArchive.GetEntry("$name/src/core/TGF5.Native.dll")
        if (!$entry) { throw 'Rust core is missing from the archive.' }
        $stream = $entry.Open()
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $zipHash = [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
        finally { $sha.Dispose(); $stream.Dispose() }
        if ($zipHash -cne $embeddedHash) { throw 'Rust core hash in the archive does not match the launcher.' }
    } finally { $checkArchive.Dispose() }
}
$icon = Get-ChildItem -LiteralPath (Join-Path $root 'icons') -Filter '*.ico' -File | Select-Object -First 1
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:winexe /platform:anycpu /optimize+ /r:System.IO.Compression.dll /r:System.Windows.Forms.dll "/out:$portable" "/win32icon:$($icon.FullName)" "/resource:$zip,TGF5.zip" (Join-Path $PSScriptRoot 'Portable.cs')
if ($LASTEXITCODE -ne 0) { throw 'Portable build failed.' }
if ($signing) { Invoke-ReleaseSigning $portable }
[pscustomobject]@{ Entries = $files.Count; Archive = $zip; Portable = $portable }
