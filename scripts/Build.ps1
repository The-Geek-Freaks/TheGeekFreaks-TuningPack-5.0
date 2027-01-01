#Requires -Version 5.1
param([string]$Destination = (Split-Path -Parent $PSScriptRoot),[string]$Toolchain,[switch]$LauncherOnly)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if($LauncherOnly){
 $stamp=Get-Content -LiteralPath (Join-Path $root 'src\core\NativeStamp.cs') -Raw
 $hash=(Get-FileHash -LiteralPath (Join-Path $root 'src\core\TGF5.Native.dll')).Hash
 if(!$stamp.Contains($hash)){throw 'Build native engine first.'}
}else{& (Join-Path $PSScriptRoot 'BuildNative.ps1') -Toolchain $Toolchain}
& (Join-Path $PSScriptRoot 'BuildUpdater.ps1')
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$icon = Get-ChildItem -LiteralPath (Join-Path $root 'icons') -Filter '*.ico' | Select-Object -First 1
if (-not $icon -or -not (Test-Path -LiteralPath $compiler)) { throw 'Launcher icon or .NET compiler missing.' }
$exe = Join-Path $Destination 'TGF5.exe'
$framework = Split-Path -Parent $compiler
$wpf = Join-Path $framework 'WPF'
$automation = Get-ChildItem -LiteralPath (Join-Path $env:WINDIR 'Microsoft.NET\assembly\GAC_MSIL\System.Management.Automation') -Recurse -Filter System.Management.Automation.dll | Select-Object -First 1
if (-not $automation) { throw 'Windows PowerShell 5.1 assembly missing' }
& $compiler /nologo /target:exe /platform:x64 /optimize+ "/out:$exe" "/win32icon:$($icon.FullName)" "/lib:$wpf" /r:WindowsBase.dll /r:PresentationCore.dll /r:PresentationFramework.dll /r:System.Xaml.dll /r:System.Web.Extensions.dll /r:System.Management.dll "/r:$($automation.FullName)" (Join-Path $PSScriptRoot 'TGF5Launcher.cs') (Join-Path $PSScriptRoot 'AppShell.cs') (Join-Path $PSScriptRoot 'AppUpdate.cs') (Join-Path $root 'src\core\UpdateStamp.cs') (Join-Path $PSScriptRoot 'UiLanguage.cs') (Join-Path $PSScriptRoot 'ShellMonitor.cs') (Join-Path $PSScriptRoot 'ToolHost.cs') (Join-Path $root 'src\core\FrameReader.cs') (Join-Path $root 'src\core\NativeBridge.cs') (Join-Path $root 'src\core\NativeStamp.cs')
if ($LASTEXITCODE -ne 0) { throw 'Launcher build failed' }
Get-Item -LiteralPath $exe | Select-Object Name, Length, @{ Name = 'Version'; Expression = { $_.VersionInfo.FileVersion } }
