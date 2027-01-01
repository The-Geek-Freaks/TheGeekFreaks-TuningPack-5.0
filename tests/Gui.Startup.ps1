# Offline smoke test of actual WPF XAML and Start-TGFGui, with side effects isolated.
# Run with Windows PowerShell 5.1 -STA. No window is displayed and no dispatcher is pumped.
$ErrorActionPreference = 'Stop'
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') { throw 'Run this test using powershell.exe -STA -File tests/Gui.Startup.ps1' }
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$root = Split-Path -Parent $PSScriptRoot
$script:GUIRoot = Join-Path $root 'src/gui'
$script:ModuleRoot = Join-Path $root 'src'
$script:Settings = @{ theme = 'dark'; autoCheckUpdates = $false }
$script:BrushConverter = [System.Windows.Media.BrushConverter]::new()
$script:theme = @{ PrimaryBg='#0d0d0d'; SecondaryBg='#1a1a1a'; CardBg='#242424'; TextPrimary='#ffffff'; TextSecondary='#9ca3af'; TextMuted='#6b7280'; BorderColor='#374151'; HeaderBg='#0d0d0d'; AccentColor='#9333ea' }
. (Join-Path $script:GUIRoot 'MainWindow.XAML.ps1')
# Use the actual catalog and local filters without accessing the installed plugin folder.
$pluginAst=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'src\plugins\PluginManager.ps1'),[ref]$null,[ref]$null)
foreach($functionName in 'Get-TGFBundledPluginCatalog','Get-AvailablePlugins','Select-TGFPluginCatalog'){
    $item=$pluginAst.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $functionName},$true)
    . ([scriptblock]::Create($item.Extent.Text))
}
function Get-InstalledPlugins { @() }
function Get-TGFPluginCatalogBytes { throw 'Unexpected refresh' }
function Get-TGFSystemInfo { @{ OSName='Test'; CPU='Test'; GPU='Test'; RAM=16; IsAdmin=$false } }
function Get-TGFAppliedTweaks { @() }
function Get-TGFRegistryPlan { @() }
function Get-TGFServicePlan { $null }
function Get-TGFTweakCatalog {
    param([switch]$BeginnerSafeOnly)
    foreach ($id in 'one','two','manual') {
        $fake = [pscustomobject]@{
            Id = $id; Category = 'sample'; Risk = 'Safe'; Name = $id; NameDE = $id; Description = 'sample'; DescriptionDE = 'sample'
            ApplyCommand = if ($id -eq 'manual') { "Write-Host 'Manual'" } else { 'not executed' }
            ProbeCommand = '$true'; Tags = @('demo')
        }
        $fake | Add-Member ScriptMethod IsApplicable { $true }
        $fake
    }
}
function Test-Path { param($Path, $LiteralPath) $false }
function Start-Job { throw 'No background jobs allowed' }
function Invoke-WebRequest { throw 'Network access forbidden in GUI smoke test' }
function Invoke-RestMethod { throw 'Network access forbidden in GUI smoke test' }
function Start-Process { throw 'Process launch forbidden in GUI smoke test' }
function Set-Content { throw 'Writes forbidden in GUI smoke test' }
function Add-Content { throw 'Writes forbidden in GUI smoke test' }
function New-Item { throw 'Writes forbidden in GUI smoke test' }
$script:writes = 0
function Invoke-TGFApply { $script:writes++; throw 'Tweaks forbidden in GUI smoke test' }
function Invoke-TGFUndo { $script:writes++; throw 'Undo forbidden in GUI smoke test' }
$tokens=$null; $errors=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile((Join-Path $script:GUIRoot 'MainWindow.ps1'),[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw $errors[0] }
$fn=$ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Start-TGFGui'},$true)
$source=$fn.Extent.Text
$import='. (Join-Path $script:GUIRoot "MainWindow.TabHandlers.ps1")'
if (-not $source.Contains($import)) { throw 'Tab import seam changed, refusing to run' }

$show='$Window.ShowDialog() | Out-Null'
if (-not $source.Contains($show)) { throw 'ShowDialog seam changed, refusing to run' }
$assertions = {
    if (-not $Window.FindName("MainTabControl") -or $controls['TweakList'].Items.Count -ne 3) { throw 'Missing main window or sample tweaks' }
    if (-not $script:PopulateTaskList -or -not $script:PopulateFirewallList) { throw 'Missing tool handlers' }
    if ($Language -ne $controls['LanguageSelector'].SelectedItem.Tag) { throw 'Wrong language selected' }
    $card=$Window.FindName('ComparisonWidget')
    $copy=$Window.FindName('BtnDashboardShare')
    if ($card.Parent.RowDefinitions.Count -lt 5) { throw 'Status would overlap the comparison' }
    $null=Update-TGFDashboardComparison -Comparison @{Success=$true;Before=@{TotalScore=500};After=@{TotalScore=550};PercentChange=@{Total=10}}
    if ($card.Visibility -ne 'Visible' -or !$copy.IsEnabled -or $Window.FindName('CompareAfterScore').Text -cne '550') { throw 'Comparison not visible' }
    if ($Language -eq 'en' -and $Window.FindName('CompareAfterLabel').Text -cne 'After') { throw 'Comparison label not translated' }
    $null=Update-TGFDashboardComparison -Comparison @{Success=$false}
    if ($card.Visibility -ne 'Collapsed' -or $copy.IsEnabled) { throw 'Stale comparison offered' }
    $pluginTab=$Window.FindName('TabPlugins')
    $pluginTab.IsSelected=$true
    if($controls['AvailablePluginsList'].Items.Count -ne 12){throw "Plugin tab failed. $($controls['StatusText'].Text)"}
    $controls['PluginSearchBox'].Text='QoS'
    $controls['BtnPluginSearch'].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if($controls['AvailablePluginsList'].Items.Count -ne 1 -or $controls['AvailablePluginsList'].Items[0].Tag -cne 'tgf-network-pro'){throw 'QoS plugin filter not wired'}
    $Window.FindName('TabDashboard').IsSelected=$true
    $outer=$Window
    & {
        $window=[Windows.Window]::new()
        try {
            $outer.FindName('TabBenchmark').IsSelected=$true
            if($outer.FindName('LocationPath').Text -notmatch 'Bench'){throw 'Navigation lost owner in a modal dialog'}
        } finally { $window.Close() }
    }
    $outer.FindName('BtnCrumbHome').RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    if(!$outer.FindName('TabDashboard').IsSelected){throw 'Dashboard navigation failed'}
    $controls['TweakSearch'].Text = 'one'
    $controls['BtnSelectAll'].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
    $choices = @($controls['TweakList'].Items | ForEach-Object { Get-TweakCheckBox $_ })
    if ($choices.Count -ne 3 -or -not $choices[0].IsChecked -or $choices[1].IsChecked -or $choices[2].IsEnabled) { throw 'Filtering/selection failed' }
    $controls['TweakSearch'].Text = '[*'
    if ($choices[0].IsChecked) { throw 'Filtered-out selection still checked' }
    if ($script:writes) { throw 'Selection executed a tweak' }
    $bench = @{ Type='After'; SchemaVersion=5; Scores=@{ CPU=1; GPU=$null; RAM=10; Disk=7; Latency=3 }; Incomplete=$true; MissingComponents=@('GPU'); TotalScore=21 }
    Show-TGFBenchmarkResult $bench
    if ($controls['BtnUploadScore'].IsEnabled -or $controls['BenchGPU'].Text -ne '–' -or $controls['BenchTotal'].Text -ne '–') { throw 'Partial score displayed as complete' }
    $script:smokeReached = $true
}
$source=$source.Replace($show, $assertions.ToString())
Invoke-Expression $source
Start-TGFGui -SkipModeSelection -Language de
Start-TGFGui -SkipModeSelection -Language en
if (-not $script:smokeReached) { throw 'Main window did not finish initialization' }
'PASS: WPF startup, tabs, DE/EN, filtering and selection with no writes. No dispatcher pump.'
