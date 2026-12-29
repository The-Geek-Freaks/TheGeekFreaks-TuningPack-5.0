#Requires -Version 5.1
# Load each localized dialog into WPF without displaying it or accepting any changes.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$src = Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1') -ReadOnly
. (Join-Path $src 'core\SetupWizard.ps1')
$script:theme = @{
    PrimaryBg = '#0d0d0d'; SecondaryBg = '#1a1a1a'; CardBg = '#242424'
    TextPrimary = '#ffffff'; TextSecondary = '#9ca3af'; TextMuted = '#6b7280'
    BorderColor = '#374151'; HeaderBg = '#0d0d0d'; AccentColor = '#9333ea'
}
$errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile((Join-Path $src 'gui\MainWindow.ps1'),[ref]$null,[ref]$errors)
if ($errors) { throw $errors[0] }
$script:GUIRoot=Join-Path $src 'gui'
foreach ($name in 'Set-TGFClassicDialogStyle','Show-ModeSelectionDialog','Show-SetupWizardGUI') {
    $def = $ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name },$true)
    $source = $def.Extent.Text
    $source = $source.Replace('$dialog.ShowDialog() | Out-Null', 'if (-not $dialog.FindName("BtnBeginner")) { throw "Mode buttons missing" };if(![Windows.SystemParameters]::HighContrast -and !$dialog.Resources.Contains([Windows.Controls.Button])){throw "Shared dialog theme missing"}')
    $source = $source.Replace('$modeWindow.ShowDialog() | Out-Null', '$script:SelectedMode = "questions"')
    $source = $source.Replace('$wizardWindow.ShowDialog() | Out-Null', 'if ($radioButtons.Count -ne $q.Options.Count) { throw "Missing answers" }; $script:SelectedOptionIndex = if ($q.Id -eq 4) { 1 } else { 0 }; $script:shown++')
    $source = $source.Replace('$resultWindow.ShowDialog() | Out-Null', 'if (-not $resultWindow.FindName("BtnSkip")) { throw "Skip button missing" }')
    if ($source.Contains('.ShowDialog(')) { throw 'Unmocked dialog' }
    . ([scriptblock]::Create($source))
}
foreach ($language in 'de','en') {
    $script:shown = 0
    $null = Show-ModeSelectionDialog -Lang $language
    $result = Show-SetupWizardGUI -Lang $language
    if ($script:shown -ne 6 -or $result.Applied -or $result.Profile.ProfileId -ne 'GamingLight') { throw "Wrong wizard state: $script:shown questions, $($result.Profile.ProfileId), applied $($result.Applied)" }
}
'PASS: Mode picker, wizard choice, all six questions and result in German and English'
