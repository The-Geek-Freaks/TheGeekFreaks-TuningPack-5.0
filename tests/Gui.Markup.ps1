#Requires -Version 5.1
# Run with Windows PowerShell -STA. This constructs the main window in memory only.
$ErrorActionPreference = 'Stop'
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Run this test with powershell.exe -STA' }
Add-Type -AssemblyName PresentationFramework
$script:theme = @{
    PrimaryBg = '#0d0d0d'; SecondaryBg = '#1a1a1a'; CardBg = '#242424'
    TextPrimary = '#ffffff'; TextSecondary = '#9ca3af'; TextMuted = '#6b7280'
    BorderColor = '#374151'; HeaderBg = '#0d0d0d'; AccentColor = '#9333ea'
}
. (Join-Path $PSScriptRoot '..\src\gui\MainWindow.XAML.ps1')
$reader = New-Object System.Xml.XmlNodeReader ([xml]$XAML)
try { $window = [Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Close() }
foreach ($name in @('TweakList', 'TweakSearch', 'BtnSelectAll', 'BtnApplySelected', 'BtnRollbackAll', 'BtnDPCLatencyCheck')) {
    if (-not $window.FindName($name)) { throw "Missing control: $name" }
}
if ($window.FindName('BtnDPCLatencyCheck').ToolTip -notmatch 'Sleep') { throw 'Jitter measurement is mislabeled' }
Write-Output 'GUI markup loaded and required controls found'
