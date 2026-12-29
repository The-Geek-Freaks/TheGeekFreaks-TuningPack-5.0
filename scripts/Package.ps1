#Requires -Version 5.1
param([Parameter(Mandatory)][string]$Destination)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Split-Path -Parent $PSScriptRoot
$Destination = (Resolve-Path -LiteralPath $Destination -ErrorAction Stop).Path
$name = 'TGF-Tuning-Pack-5.0'
$zip = Join-Path $Destination "$name.zip"
$portable = Join-Path $Destination "$name.exe"
if ((Test-Path -LiteralPath $portable) -or (Test-Path -LiteralPath $zip)) { throw 'Choose an empty release directory.' }
$files = @(foreach ($path in 'TGF5.exe','Einfach starten.cmd','TGF5_Launcher.ps1','README.md','README.en.md','CHANGELOG.md','LICENSE','docs/banner.png','docs/Handbuch.md','docs/tgf5-hardware.gif','docs/tgf5-hardware.png','docs/dashboard-5.png','docs/dashboard-5-en.png','docs/guide-5-en.png','docs/toplisten-5.png','docs/adapter-5.png','docs/dns-5.png','docs/Kennungen-5.0.3.csv','docs/Messverfahren.md','docs/Plan-5.0.md','docs/Quellencheck.md','docs/WinUtil-LICENSE.txt','docs/Native-LICENSES.txt','docs/WinUtil-Vergleich.md',
    'config-builder.html','scripts/BuildConfigurator.ps1','scripts/Configurator.html','scripts/TGF5Launcher.cs','scripts/AppShell.cs','scripts/UiLanguage.cs','scripts/ShellMonitor.cs','scripts/RenderBench.cpp','scripts/BuildRender.ps1','scripts/Build.ps1','scripts/Portable.cs','scripts/Package.ps1','scripts/GpuBench.cpp','scripts/BuildGpu.ps1',
    'scripts/BuildNative.ps1','native/Cargo.toml','native/Cargo.lock','native/src/lib.rs','native/src/dns_sb.rs','native/src/registry.rs','native/src/metrics.rs','native/src/statistics.rs','src/core/TGF5.Native.dll',
    'src/core/TGF5.GpuBench.exe','src/core/TGF5.RenderBench.exe','src/modules.json','src/config/ctt-profile-LICENSE.txt','src/plugins/PluginManager.ps1','src/launcher.ps1','src/DISCLAIMER.md','src/README.md',
    'src/Bilder/logo2tran2es.jpg','src/Bilder/tgf-logo.png','src/Bilder/tgf-dreiecke.jpg','src/Bilder/Slogan_White_Trans_1920x360.png','src/docs/PLUGIN_GUIDE.md',
    'src/data/news/news.json','src/data/news/latest.json','src/data/plugins/index.json') { Get-Item -LiteralPath (Join-Path $root $path) })
foreach ($subdir in 'src/core','src/catalog','src/config','src/gui','src/profiles','src/i18n','icons','tests') {
    $files += @(Get-ChildItem -LiteralPath (Join-Path $root $subdir) -File | Where-Object {
        $_.Extension -in '.ps1','.json','.ico','.xaml','.cs' -and $_.Name -notin 'MainWindow.Profile.ps1','MainWindow.Hardcore.ps1','MainWindow.Handlers.ps1','MainWindow.Tools.ps1'
    })
}
$native=Join-Path $root 'src\core\TGF5.Native.dll'
$stamp=Get-Content -LiteralPath (Join-Path $root 'src\core\NativeStamp.cs') -Raw
$launcher=[Reflection.Assembly]::Load([IO.File]::ReadAllBytes((Join-Path $root 'TGF5.exe')))
$embeddedHash=$launcher.GetType('TGF.NativeEngine').GetProperty('Fingerprint').GetValue($null,$null)
if((Get-FileHash $native).Hash -cne $embeddedHash -or !$stamp.Contains($embeddedHash)){throw 'Buildnummer oder Prüfsumme des Rust-Kerns stimmt nicht überein. scripts\Build.ps1 ausführen.'}
$archive = [IO.Compression.ZipFile]::Open($zip,'Create')
try {
    foreach ($file in ($files | Sort-Object FullName)) {
        if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Link in release: $($file.Name)" }
        $relative = $file.FullName.Substring($root.Length+1).Replace('\','/')
        [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$file.FullName,"$name/$relative",[IO.Compression.CompressionLevel]::Optimal)
    }
} finally { $archive.Dispose() }
$icon = Get-ChildItem -LiteralPath (Join-Path $root 'icons') -Filter '*.ico' -File | Select-Object -First 1
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:winexe /platform:anycpu /optimize+ /r:System.IO.Compression.dll /r:System.Windows.Forms.dll "/out:$portable" "/win32icon:$($icon.FullName)" "/resource:$zip,TGF5.zip" (Join-Path $PSScriptRoot 'Portable.cs')
if ($LASTEXITCODE -ne 0) { throw 'Portable build failed.' }
[pscustomobject]@{ Entries = $files.Count; Archive = $zip; Portable = $portable }
