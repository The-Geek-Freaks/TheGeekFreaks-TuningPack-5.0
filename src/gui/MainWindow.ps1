#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - WPF GUI
.DESCRIPTION
    Modern WPF-based graphical user interface for TGF Tuning Pack 5.0
.NOTES
    Author: TheGeekFreaks Team - Alex
    Version: 5.0.0
#>

param(
    [string]$Language = "de",
    [switch]$BeginnerMode,
    [switch]$SkipModeSelection
)

function ConvertTo-TGFClassicDialogText {
    param([string]$Text)
    if ('TgfLanguage' -as [type]) { return [TgfLanguage]::Text($Text) }
    $lang=if($script:CurrentLang){$script:CurrentLang}else{$script:Language}
    if($lang -eq 'en'){
        if(-not $script:TGFClassicDialogTranslations){
            $script:TGFClassicDialogTranslations=@{}
            $folder=Join-Path (Split-Path -Parent $PSScriptRoot) 'i18n'
            foreach($file in @(Get-ChildItem -LiteralPath $folder -Filter '*.en.json' -File -ErrorAction SilentlyContinue|Sort-Object Name)){
                try{if($file.Length -gt 2MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue};$data=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop;foreach($p in $data.PSObject.Properties){if($p.Value -is [string]){$script:TGFClassicDialogTranslations[$p.Name]=$p.Value}}}catch{}
            }
        }
        if($script:TGFClassicDialogTranslations.ContainsKey($Text)){return $script:TGFClassicDialogTranslations[$Text]}
    }
    return $Text
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$script:GUIRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Import core modules
. (Join-Path $script:ModuleRoot "core\SecretManager.ps1")
if (-not (Get-Command Get-TGFTweakCatalog -ErrorAction SilentlyContinue)) {
    . (Join-Path $script:ModuleRoot "core\TweakEngine.ps1")
}
. (Join-Path $script:ModuleRoot "core\SystemProbe.ps1")
if (-not (Get-Command Import-TGFProfile -ErrorAction SilentlyContinue)) { . (Join-Path $script:ModuleRoot "core\ProfileManager.ps1") }
. (Join-Path $script:ModuleRoot "core\SetupWizard.ps1")
. (Join-Path $script:ModuleRoot "core\CDNManager.ps1")
. (Join-Path $script:ModuleRoot "core\AdvancedTools.ps1")
. (Join-Path $script:ModuleRoot "core\AffinityAutoApply.ps1")
. (Join-Path $script:ModuleRoot "core\APIClient.ps1")
. (Join-Path $script:ModuleRoot "plugins\PluginManager.ps1")

# Reset CDN circuit breaker on GUI start (clear any previous failures)
try { Reset-TGFCircuitBreaker } catch { }

# Import GUI helpers (modular split for maintainability)
. (Join-Path $script:GUIRoot "MainWindow.Helpers.ps1")

# Import Performance optimizations (Ultra Instinct/Kung Fu)
. (Join-Path $script:GUIRoot "MainWindow.Performance.ps1")

# Cached BrushConverter for performance (avoid 50+ new instances)
$script:BrushConverter = [System.Windows.Media.BrushConverter]::new()

# Settings path
$script:SettingsPath = Join-Path $env:LOCALAPPDATA "TGF5\settings.json"
$script:LegacySettingsPath = Join-Path $script:ModuleRoot "config\settings.json"

# Default settings
$script:DefaultSettings = @{
    language = "de"
    theme = "dark"
    mode = "pro"
    createRestorePoints = $true
    showExperimental = $false
    autoCheckUpdates = $true
    lastProfile = $null
    windowWidth = 1270
    windowHeight = 830
}

# Load settings from file
function Get-TGFSettings {
    $source = if (Test-Path -LiteralPath $script:SettingsPath) { $script:SettingsPath } else { $script:LegacySettingsPath }
    if (Test-Path -LiteralPath $source) {
        try {
            $loaded = Get-Content -LiteralPath $source -Raw -Encoding UTF8 | ConvertFrom-Json
            $settings = @{}
            foreach ($key in $script:DefaultSettings.Keys) {
                $settings[$key] = if ($null -ne $loaded.$key) { $loaded.$key } else { $script:DefaultSettings[$key] }
            }
            return $settings
        } catch {
            return $script:DefaultSettings.Clone()
        }
    }
    return $script:DefaultSettings.Clone()
}

# Save settings to file
function Save-TGFSettings {
    param([hashtable]$Settings)
    
    $configDir = Split-Path $script:SettingsPath -Parent
    if (-not (Test-Path $configDir)) {
        New-Item -ItemType Directory -Path $configDir -Force | Out-Null
    }
    
    $Settings | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $script:SettingsPath -Encoding UTF8 -ErrorAction Stop
}

# Load current settings
$script:Settings = Get-TGFSettings

# Load language
function Get-Strings {
    param([string]$Lang = "en")
    $langFile = Join-Path $script:ModuleRoot "i18n\$Lang.json"
    if (-not (Test-Path $langFile)) { $langFile = Join-Path $script:ModuleRoot "i18n\en.json" }
    return Get-Content -LiteralPath $langFile -Raw -Encoding UTF8 | ConvertFrom-Json
}

$script:Strings = Get-Strings -Lang $Language
$script:CurrentLanguage = $Language
$script:IsBeginnerMode = $BeginnerMode

# Theme colors based on saved settings
$isDarkTheme = ($script:Settings.theme -eq "dark")

# Color definitions
$script:theme = if ($isDarkTheme) {
    @{
        PrimaryBg = "#131218"; SecondaryBg = "#201F29"; CardBg = "#262530"
        TextPrimary = "#FAF9FF"; TextSecondary = "#CDCBD8"; TextMuted = "#CDCBD8"
        BorderColor = "#3B3848"; HeaderBg = "#131218"; AccentColor = "#6836F8"
    }
} else {
    @{
        PrimaryBg = "#f5f5f5"; SecondaryBg = "#ffffff"; CardBg = "#e5e5e5"
        TextPrimary = "#1a1a1a"; TextSecondary = "#4b5563"; TextMuted = "#6b7280"
        BorderColor = "#d1d5db"; HeaderBg = "#e5e5e5"; AccentColor = "#7c3aed"
    }
}

# XAML Definition for Modern 2026 UI - Dynamic Theme

# Load XAML definition (extracted for maintainability)
. (Join-Path $script:GUIRoot "MainWindow.XAML.ps1")

function Set-TGFClassicDialogStyle {
    param([Windows.Window]$Window)
    if([Windows.SystemParameters]::HighContrast){return}
    $Window.UseLayoutRounding=$true
    $Window.FontFamily='Segoe UI'
    $Window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $Window.MaxWidth=[Windows.SystemParameters]::WorkArea.Width
    if($Window.Background.Color.R -gt 65){return}
    if(!$script:TGFDialogPalette){
        $path=Join-Path $script:GUIRoot 'ToolTheme.xaml'
        $script:TGFDialogPalette=[Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText($path))
    }
    foreach($key in 'Action','Picker','Field','Scroll','Toggle','Choice','Tip'){
        $shared=$script:TGFDialogPalette[$key]
        if(!$Window.Resources.Contains($shared.TargetType)){
            $Window.Resources[$shared.TargetType]=$shared
        }
    }
}

function Show-ModeSelectionDialog {
    param([string]$Lang = "de")
    
    $script:StartupLang = $Lang
    
    $strings = if ($Lang -eq "de") {
        @{
            Title = "TheGeekFreaks Tuning Pack 5.0"
            Welcome = "Willkommen!"
            Question = "Wie möchtest du starten?"
            BeginnerTitle = "Einsteiger-Modus"
            BeginnerDesc = "Geführter Wizard mit sicheren Tweaks - Ideal für Anfänger"
            ProTitle = "Profi-Modus"
            ProDesc = "Voller Zugriff auf alle Tweaks - Für erfahrene Benutzer"
            CliTitle = "CLI-Modus"
            CliDesc = "Terminal-basiert ohne GUI - Für Automatisierung"
            LangLabel = "Sprache:"
            Disclaimer = "⚠️ WICHTIG: Erstelle vor Änderungen einen Wiederherstellungspunkt! Nutzung auf eigene Gefahr."
        }
    } else {
        @{
            Title = "TheGeekFreaks Tuning Pack 5.0"
            Welcome = "Welcome!"
            Question = "How would you like to start?"
            BeginnerTitle = "Beginner Mode"
            BeginnerDesc = "Guided wizard with safe tweaks - Ideal for beginners"
            ProTitle = "Pro Mode"
            ProDesc = "Full access to all tweaks - For experienced users"
            CliTitle = "CLI Mode"
            CliDesc = "Terminal-based without GUI - For automation"
            LangLabel = "Language:"
            Disclaimer = "⚠️ IMPORTANT: Create a restore point before making changes! Use at your own risk."
        }
    }
    
    $bannerPath = Join-Path (Split-Path $script:ModuleRoot -Parent) "docs\banner.png"
    
    $dialogXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$($strings.Title)" Height="700" Width="550"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        Background="$($script:theme.PrimaryBg)">
    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
        </Grid.RowDefinitions>
        
        <!-- Banner -->
        <Border Grid.Row="0" Background="$($script:theme.SecondaryBg)" Padding="0">
            <Image x:Name="BannerImage" Stretch="UniformToFill"/>
        </Border>
        
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
        <Grid Margin="28,20">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <!-- Language Selector at top -->
            <StackPanel Grid.Row="0" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,15">
                <TextBlock Text="$($strings.LangLabel)" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,10,0"/>
                <ComboBox x:Name="StartupLangSelector" Width="120">
                    <ComboBoxItem Content="Deutsch" Tag="de"/>
                    <ComboBoxItem Content="English" Tag="en"/>
                </ComboBox>
            </StackPanel>
            
            <TextBlock Grid.Row="1" Text="⚡ $($strings.Welcome)" FontSize="28" FontWeight="Bold" 
                       Foreground="$($script:theme.TextPrimary)" HorizontalAlignment="Center" Margin="0,4,0,7"/>
            <TextBlock Grid.Row="2" Text="$($strings.Question)" FontSize="16" 
                       Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,0,0,17"/>
            
            <StackPanel Grid.Row="3" VerticalAlignment="Center">
                <Button x:Name="BtnBeginner" Margin="0,0,0,10" Padding="15,12" Background="$($script:theme.SecondaryBg)" BorderThickness="1" BorderBrush="$($script:theme.BorderColor)" Cursor="Hand">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="🛡️" FontSize="28" Foreground="#22c55e" VerticalAlignment="Center" Margin="0,0,15,0"/>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="$($strings.BeginnerTitle)" FontSize="16" FontWeight="Bold" Foreground="#22c55e"/>
                            <TextBlock Text="$($strings.BeginnerDesc)" FontSize="12" TextWrapping="Wrap" MaxWidth="350" Foreground="$($script:theme.TextSecondary)" Margin="0,3,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Button>
                <Button x:Name="BtnPro" Margin="0,0,0,10" Padding="15,12" Background="$($script:theme.SecondaryBg)" BorderThickness="1" BorderBrush="$($script:theme.BorderColor)" Cursor="Hand">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="⚡" FontSize="28" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})" VerticalAlignment="Center" Margin="0,0,15,0"/>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="$($strings.ProTitle)" FontSize="16" FontWeight="Bold" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})"/>
                            <TextBlock Text="$($strings.ProDesc)" FontSize="12" TextWrapping="Wrap" MaxWidth="350" Foreground="$($script:theme.TextSecondary)" Margin="0,3,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Button>
                <Button x:Name="BtnCli" Padding="15,12" Background="$($script:theme.SecondaryBg)" BorderThickness="1" BorderBrush="$($script:theme.BorderColor)" Cursor="Hand">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="💻" FontSize="28" Foreground="#6366f1" VerticalAlignment="Center" Margin="0,0,15,0"/>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="$($strings.CliTitle)" FontSize="16" FontWeight="Bold" Foreground="#6366f1"/>
                            <TextBlock Text="$($strings.CliDesc)" FontSize="12" TextWrapping="Wrap" MaxWidth="350" Foreground="$($script:theme.TextSecondary)" Margin="0,3,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Button>
                
                <!-- Disclaimer Warning -->
                <Border Background="#1a1a2e" BorderBrush="#f59e0b" BorderThickness="1" CornerRadius="6" Padding="12" Margin="0,20,0,0">
                    <TextBlock Text="$($strings.Disclaimer)" Foreground="#f59e0b" FontSize="11" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
            </StackPanel>
        </Grid>
        </ScrollViewer>
    </Grid>
</Window>
"@
    
    $reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($dialogXaml))
    $dialog = [Windows.Markup.XamlReader]::Load($reader)
    
    # Load banner image
    if (Test-Path $bannerPath) {
        $bannerBitmap = New-Object System.Windows.Media.Imaging.BitmapImage
        $bannerBitmap.BeginInit()
        $bannerBitmap.UriSource = [Uri]::new($bannerPath)
        $bannerBitmap.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bannerBitmap.EndInit()
        $dialog.FindName('BannerImage').Source = $bannerBitmap
    }
    
    # Set language selector to current language
    $langSelector = $dialog.FindName('StartupLangSelector')
    $langSelector.SelectedIndex = if ($Lang -eq "de") { 0 } else { 1 }
    $langSelector.Add_SelectionChanged({
        $script:StartupLang = $langSelector.SelectedItem.Tag
    })
    
    $script:SelectedMode = $null
    
    $dialog.FindName('BtnBeginner').Add_Click({ $script:SelectedMode = "Beginner"; $dialog.Close() })
    $dialog.FindName('BtnPro').Add_Click({ $script:SelectedMode = "Pro"; $dialog.Close() })
    $dialog.FindName('BtnCli').Add_Click({ $script:SelectedMode = "CLI"; $dialog.Close() })
    
    Set-TGFClassicDialogStyle $dialog
    $dialog.ShowDialog() | Out-Null
    
    return $script:SelectedMode
}

function Show-PluginRatingDialog {
    param(
        [Parameter(Mandatory)]
        [string]$PluginId,
        [hashtable]$Controls
    )
    
    $script:SelectedRating = 0
    
    $ratingXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Plugin bewerten" Height="280" Width="400"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        Background="#1a1a2e">
    <Grid Margin="20">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        
        <TextBlock Grid.Row="0" Text=" Plugin bewerten" Foreground="White" FontSize="18" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,15"/>
        
        <TextBlock Grid.Row="1" Text="Wie bewertest du dieses Plugin?" Foreground="#9ca3af" FontSize="12" HorizontalAlignment="Center" Margin="0,0,0,10"/>
        
        <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,10,0,15">
            <Button x:Name="Star1" Content="" FontSize="32" Background="Transparent" Foreground="#6b7280" BorderThickness="0" Padding="5" Cursor="Hand"/>
            <Button x:Name="Star2" Content="" FontSize="32" Background="Transparent" Foreground="#6b7280" BorderThickness="0" Padding="5" Cursor="Hand"/>
            <Button x:Name="Star3" Content="" FontSize="32" Background="Transparent" Foreground="#6b7280" BorderThickness="0" Padding="5" Cursor="Hand"/>
            <Button x:Name="Star4" Content="" FontSize="32" Background="Transparent" Foreground="#6b7280" BorderThickness="0" Padding="5" Cursor="Hand"/>
            <Button x:Name="Star5" Content="" FontSize="32" Background="Transparent" Foreground="#6b7280" BorderThickness="0" Padding="5" Cursor="Hand"/>
        </StackPanel>
        
        <TextBlock Grid.Row="3" x:Name="RatingLabel" Text="" Foreground="#fbbf24" FontSize="14" HorizontalAlignment="Center" VerticalAlignment="Top"/>
        
        <StackPanel Grid.Row="4" Orientation="Horizontal" HorizontalAlignment="Center">
            <Button x:Name="BtnCancel" Content="Abbrechen" Padding="20,8" Background="#374151" Foreground="White" BorderThickness="0" Margin="0,0,10,0"/>
            <Button x:Name="BtnSubmit" Content="Bewertung senden" Padding="20,8" Background="#9333ea" Foreground="White" BorderThickness="0" IsEnabled="False"/>
        </StackPanel>
    </Grid>
</Window>
"@
    
    $reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($ratingXaml))
    $ratingWindow = [Windows.Markup.XamlReader]::Load($reader)
    
    $stars = @(
        $ratingWindow.FindName('Star1'),
        $ratingWindow.FindName('Star2'),
        $ratingWindow.FindName('Star3'),
        $ratingWindow.FindName('Star4'),
        $ratingWindow.FindName('Star5')
    )
    $ratingLabel = $ratingWindow.FindName('RatingLabel')
    $btnSubmit = $ratingWindow.FindName('BtnSubmit')
    $btnCancel = $ratingWindow.FindName('BtnCancel')
    
    $ratingLabels = @("", "Schlecht", "Geht so", "Gut", "Sehr gut", "Ausgezeichnet!")
    $brushYellow = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#fbbf24")
    $brushGray = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#6b7280")
    
    # Star click handlers
    for ($i = 0; $i -lt 5; $i++) {
        $starIndex = $i + 1
        $stars[$i].Tag = $starIndex
        $stars[$i].Add_Click({
            param($s, $e)
            $clickedRating = $s.Tag
            $script:SelectedRating = $clickedRating
            
            # Update star display
            for ($j = 0; $j -lt 5; $j++) {
                if ($j -lt $clickedRating) {
                    $stars[$j].Content = ""
                    $stars[$j].Foreground = $brushYellow
                } else {
                    $stars[$j].Content = ""
                    $stars[$j].Foreground = $brushGray
                }
            }
            
            $ratingLabel.Text = $ratingLabels[$clickedRating]
            $btnSubmit.IsEnabled = $true
        }.GetNewClosure())
    }
    
    $btnCancel.Add_Click({ $ratingWindow.Close() })
    
    $btnSubmit.Add_Click({
        if ($script:SelectedRating -gt 0) {
            $ratingWindow.Close()
            
            # Submit rating via API
            try {
                $result = Submit-TGFPluginRatingAPI -PluginId $PluginId -Rating $script:SelectedRating
                if ($result.Success) {
                    $Controls['StatusText'].Text = " Bewertung gesendet! Neuer Durchschnitt: $($result.NewAverage)"
                    [System.Windows.MessageBox]::Show(
                        "Danke für deine Bewertung!`n`nNeuer Durchschnitt: $($result.NewAverage) Sterne`nGesamt: $($result.TotalRatings) Bewertungen",
                        (ConvertTo-TGFClassicDialogText "Bewertung gesendet"),
                        "OK",
                        "Information"
                    )
                } else {
                    $Controls['StatusText'].Text = " Bewertung fehlgeschlagen: $($result.Error)"
                }
            } catch {
                $Controls['StatusText'].Text = " Fehler: $_"
            }
        }
    }.GetNewClosure())
    
    Set-TGFClassicDialogStyle $ratingWindow
    $ratingWindow.ShowDialog() | Out-Null
}

function Show-SetupWizardGUI {
    param([string]$Lang = "de")
    
    $bannerPath = Join-Path (Split-Path $script:ModuleRoot -Parent) "docs\banner.png"
    
    # ═══════════════════════════════════════════════════════════════════════════
    # 🥋 MODE SELECTION DIALOG: Auto-Tuner vs Questions
    # ═══════════════════════════════════════════════════════════════════════════
    $modeTitle = if ($Lang -eq "de") { "Setup Wizard - Modus wählen" } else { "Setup Wizard - Select Mode" }
    $modeQuestion = if ($Lang -eq "de") { "Wie möchtest du dein System optimieren?" } else { "How would you like to optimize your system?" }
    $autoLabel = if ($Lang -eq "de") { "🥋 Auto-Tuner (Empfohlen)" } else { "🥋 Auto-Tuner (Recommended)" }
    $autoDesc = if ($Lang -eq 'de') { 'Sanfter Boost und ggf. Spielmodus mit Registry-Sicherung' } else { 'Gentle Boost and optional Game Mode with registry backup' }
    $questionsLabel = if ($Lang -eq 'de') { 'Fragen-Wizard' } else { 'Question Wizard' }
    $questionsDesc = if ($Lang -eq 'de') { 'Sechs Fragen für eine persönliche Profilempfehlung' } else { 'Six questions to recommend a profile' }
    $selectBtnText = if ($Lang -eq "de") { "Auswählen" } else { "Select" }
    
    $modeXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="$modeTitle" Height="480" Width="600"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        Background="$($script:theme.PrimaryBg)">
    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
        </Grid.RowDefinitions>
        
        <!-- Header -->
        <Border Grid.Row="0" Padding="30,25">
            <Border.Background>
                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                    <GradientStop Color="#7c3aed" Offset="0"/>
                    <GradientStop Color="#2959C4" Offset="1"/>
                </LinearGradientBrush>
            </Border.Background>
            <StackPanel>
                <TextBlock Text="🥋 TGF TUNING PACK 5.0" Foreground="White" FontSize="24" FontWeight="Bold"/>
                <TextBlock Text="$modeQuestion" Foreground="#e0e0e0" FontSize="14" Margin="0,8,0,0"/>
            </StackPanel>
        </Border>
        
        <!-- Options -->
        <StackPanel Grid.Row="1" Margin="30,20">
            <!-- Auto-Tuner Option -->
            <RadioButton x:Name="OptAuto" GroupName="Mode" IsChecked="True" Margin="0,0,0,15">
                <RadioButton.Template>
                    <ControlTemplate TargetType="RadioButton">
                        <Border x:Name="border" Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" BorderThickness="2" BorderBrush="Transparent" Cursor="Hand">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Width="24" Height="24" CornerRadius="12" BorderThickness="2" BorderBrush="#9333ea" Margin="0,0,15,0" VerticalAlignment="Top">
                                    <Ellipse x:Name="check" Width="12" Height="12" Fill="#9333ea" Visibility="Collapsed"/>
                                </Border>
                                <StackPanel Grid.Column="1">
                                    <TextBlock Text="$autoLabel" Foreground="#4ade80" FontSize="18" FontWeight="Bold"/>
                                    <TextBlock Text="$autoDesc" Foreground="#9ca3af" FontSize="12" TextWrapping="Wrap" Margin="0,8,0,0"/>
                                </StackPanel>
                            </Grid>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="#9333ea"/>
                                <Setter TargetName="check" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="#374151"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </RadioButton.Template>
            </RadioButton>
            
            <!-- Questions Option -->
            <RadioButton x:Name="OptQuestions" GroupName="Mode" Margin="0,0,0,20">
                <RadioButton.Template>
                    <ControlTemplate TargetType="RadioButton">
                        <Border x:Name="border" Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" BorderThickness="2" BorderBrush="Transparent" Cursor="Hand">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Width="24" Height="24" CornerRadius="12" BorderThickness="2" BorderBrush="#3b82f6" Margin="0,0,15,0" VerticalAlignment="Top">
                                    <Ellipse x:Name="check" Width="12" Height="12" Fill="#3b82f6" Visibility="Collapsed"/>
                                </Border>
                                <StackPanel Grid.Column="1">
                                    <TextBlock Text="$questionsLabel" Foreground="#60a5fa" FontSize="18" FontWeight="Bold"/>
                                    <TextBlock Text="$questionsDesc" Foreground="#9ca3af" FontSize="12" TextWrapping="Wrap" Margin="0,8,0,0"/>
                                </StackPanel>
                            </Grid>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="border" Property="BorderBrush" Value="#3b82f6"/>
                                <Setter TargetName="check" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background" Value="#374151"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </RadioButton.Template>
            </RadioButton>
            
            <!-- Select Button -->
            <Button x:Name="BtnSelect" Content="$selectBtnText ➡" HorizontalAlignment="Right" Padding="30,12" Background="#9333ea" Foreground="White" FontSize="14" FontWeight="Bold" BorderThickness="0" Cursor="Hand"/>
        </StackPanel>
    </Grid>
</Window>
"@
    
    $modeReader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($modeXaml))
    $modeWindow = [Windows.Markup.XamlReader]::Load($modeReader)
    
    $script:SelectedMode = $null
    
    $modeWindow.FindName('BtnSelect').Add_Click({
        if ($modeWindow.FindName('OptAuto').IsChecked) {
            $script:SelectedMode = "auto"
        } else {
            $script:SelectedMode = "questions"
        }
        $modeWindow.Close()
    })
    
    Set-TGFClassicDialogStyle $modeWindow
    $modeWindow.ShowDialog() | Out-Null
    if (-not $script:SelectedMode) { return $null }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # AUTO-TUNER MODE: Run Smart Optimization
    # ═══════════════════════════════════════════════════════════════════════════
    if ($script:SelectedMode -eq "auto") {
        # Load SystemProbe
        $probePath = Join-Path $script:ModuleRoot "core\SystemProbe.ps1"
        if (Test-Path $probePath) {
            . $probePath
        }
        
        $smartPreview=Invoke-TGFSmartOptimization -DryRun
        if(-not $smartPreview.Success -or -not $smartPreview.Plan.Count){[System.Windows.MessageBox]::Show(($smartPreview.Errors -join "`n"),'Smart Optimization','OK','Warning')|Out-Null;return}
        $approvedSmartIds=@($smartPreview.Plan)
        # Show progress dialog
        $progressTitle = if ($Lang -eq "de") { "🥋 Smart Optimization läuft..." } else { "🥋 Smart Optimization running..." }
        $result = [System.Windows.MessageBox]::Show(
            $(if ($Lang -eq "de") {
                "Der Auto-Tuner wird jetzt dein System scannen und optimieren.`n`n" +
                "• CPU, GPU, RAM und Speicher analysieren`n" +
                "• Netzwerkadapter erkennen`n" +
                "• Installierte Software erkennen`n" +
                "• Sanfter Boost und ggf. Spielmodus anwenden`n" +
                "• Einzelsicherungen für unterstützte Änderungen`n`n" +
                "Vorschau: $($approvedSmartIds -join ', ')`n$($smartPreview.Profile.Reasons -join "`n")`n`n" +
                "Dies kann 3-5 Minuten dauern. Fortfahren?"
            } else {
                "The Auto-Tuner will now scan and optimize your system.`n`n" +
                "• Analyze CPU, GPU, RAM and storage`n" +
                "• Detect network adapters`n" +
                "• Detect installed software`n" +
                "• Apply Gentle Boost and Game Mode if games are detected`n" +
                "• Individual backups for supported changes`n`n" +
                "Preview: $($approvedSmartIds -join ', ')`n$($smartPreview.Profile.Reasons -join "`n")`n`n" +
                "This may take 3-5 minutes. Continue?"
            }),
            $progressTitle,
            "YesNo",
            "Question"
        )
        
        if ($result -eq "Yes") {
            # Run optimization
            $optResult = Invoke-TGFSmartOptimization -ApprovedIds $approvedSmartIds
            
            if ($optResult.Success) {
                [System.Windows.MessageBox]::Show(
                    $(if ($Lang -eq "de") {
                        "✅ Optimierung abgeschlossen!`n`n" +
                        "Angewendete Tweaks: $($optResult.AppliedTweaks.Count)`n" +
                        "Übersprungen: $($optResult.SkippedTweaks.Count)`n`n" +
                        "Erkannte Konfiguration:`n• $($optResult.Profile.Reasons -join "`n• ")`n`n" +
                        "Einzelsicherungen und Rücknahme im TGF-Journal prüfen."
                    } else {
                        "✅ Optimization complete!`n`n" +
                        "Applied Tweaks: $($optResult.AppliedTweaks.Count)`n" +
                        "Skipped: $($optResult.SkippedTweaks.Count)`n`n" +
                        "Detected Configuration:`n• $($optResult.Profile.Reasons -join "`n• ")`n`n" +
                        "Review individual backups and undo in the TGF journal."
                    }),
                    "Smart Optimization",
                    "OK",
                    "Information"
                )
            } else {
                [System.Windows.MessageBox]::Show(
                    $(if ($Lang -eq "de") { "❌ Fehler: $($optResult.Errors -join ', ')" } else { "❌ Errors: $($optResult.Errors -join ', ')" }),
                    "Error",
                    "OK",
                    "Error"
                )
            }
            return $optResult
        }
        return @{ Success = $false; Cancelled = $true }
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # QUESTIONS MODE: Original Wizard Flow
    # ═══════════════════════════════════════════════════════════════════════════
    $questions = Get-WizardQuestionsForGUI -Language $Lang
    $answers = @{}
    $allTags = @()
    
    foreach ($q in $questions) {
        $optionsXaml = ""
        $i = 0
        foreach ($opt in $q.Options) {
            $optionsXaml += "<RadioButton x:Name=`"Opt$i`" Content=`"$([Security.SecurityElement]::Escape($opt.Label))`" GroupName=`"Q$($q.Id)`" Foreground=`"#e5e7eb`" FontSize=`"14`" Margin=`"0,8,0,0`"/>`n"
            $i++
        }
        
        $wizardXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Setup Wizard - Frage $($q.Step)/$($questions.Count)" Height="525" Width="550"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        Background="$($script:theme.PrimaryBg)">
    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        
        <!-- Banner -->
        <Border Grid.Row="0" Background="$($script:theme.SecondaryBg)" Padding="15">
            <StackPanel>
                <Image x:Name="BannerImage" Height="50" Stretch="Uniform"/>
                <ProgressBar x:Name="Progress" Height="4" Margin="0,10,0,0" Background="#374151" Foreground="#9333ea" Value="$([math]::Round($q.Step / $questions.Count * 100))" Maximum="100"/>
            </StackPanel>
        </Border>
        
        <!-- Question -->
        <Border Grid.Row="1" Margin="30">
            <StackPanel>
                <TextBlock Text="Frage $($q.Step) von $($questions.Count)" Foreground="$($script:theme.TextSecondary)" FontSize="12" Margin="0,0,0,10"/>
                <TextBlock Text="$([Security.SecurityElement]::Escape($q.Question))" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" TextWrapping="Wrap" Margin="0,0,0,20"/>
                <ScrollViewer VerticalScrollBarVisibility="Auto" MaxHeight="178"><StackPanel x:Name="OptionsPanel">
                    $optionsXaml
                </StackPanel></ScrollViewer>
            </StackPanel>
        </Border>
        
        <!-- Navigation -->
        <Border Grid.Row="2" Background="$($script:theme.SecondaryBg)" Padding="20,15">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock Grid.Column="0" Text="Wähle eine Option aus" Foreground="#6b7280" VerticalAlignment="Center"/>
                <Button x:Name="BtnNext" Grid.Column="1" Content="Weiter ➡" Padding="20,10" Background="#9333ea" Foreground="$($script:theme.TextPrimary)" BorderThickness="0"/>
            </Grid>
        </Border>
    </Grid>
</Window>
"@
        
        $reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($wizardXaml))
        $wizardWindow = [Windows.Markup.XamlReader]::Load($reader)
        
        # Load banner
        if (Test-Path $bannerPath) {
            $bannerBitmap = New-Object System.Windows.Media.Imaging.BitmapImage
            $bannerBitmap.BeginInit()
            $bannerBitmap.UriSource = [Uri]::new($bannerPath)
            $bannerBitmap.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
            $bannerBitmap.EndInit()
            $wizardWindow.FindName('BannerImage').Source = $bannerBitmap
        }
        
        $script:WizardCancelled = $false
        $script:SelectedOptionIndex = -1
        
        # Store radio buttons for later check
        $radioButtons = @()
        $optionCount = if ($q.Options) { $q.Options.Count } else { 0 }
        for ($j = 0; $j -lt $optionCount; $j++) {
            $rb = $wizardWindow.FindName("Opt$j")
            if ($rb) {
                $radioButtons += $rb
            }
        }
        
        $wizardWindow.FindName('BtnNext').Add_Click({
            # Find which radio button is checked
            for ($k = 0; $k -lt $radioButtons.Count; $k++) {
                if ($radioButtons[$k].IsChecked) {
                    $script:SelectedOptionIndex = $k
                    break
                }
            }
            if ($script:SelectedOptionIndex -ge 0) {
                $wizardWindow.Close()
            }
        })
        
        $wizardWindow.Add_Closed({
            # Check again on close in case
            for ($k = 0; $k -lt $radioButtons.Count; $k++) {
                if ($radioButtons[$k].IsChecked) {
                    $script:SelectedOptionIndex = $k
                    break
                }
            }
            if ($script:SelectedOptionIndex -lt 0) {
                $script:WizardCancelled = $true
            }
        })
        
        Set-TGFClassicDialogStyle $wizardWindow
        $wizardWindow.ShowDialog() | Out-Null
        
        if ($script:WizardCancelled) {
            return $null
        }
        
        # Store answer
        $selectedOpt = $q.Options[$script:SelectedOptionIndex]
        $answers[$q.Id] = $selectedOpt.Id
        $allTags += $selectedOpt.Tags
    }
    
    # Get recommended profile
    if ($BeginnerMode) { $answers[2] = "beginner" }
    $recommendedProfile = Get-RecommendedProfile -Answers $answers -Tags $allTags
    
    $profileSummary = [Security.SecurityElement]::Escape($(if ($Lang -eq 'de') { $recommendedProfile.DescriptionDE } else { $recommendedProfile.Description }))
    # Show result
    $resultXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Setup Wizard - Fertig!" Height="400" Width="550"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        Background="$($script:theme.PrimaryBg)">
    <Grid Margin="30">
        <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center">
            <TextBlock Text="✅ Wizard abgeschlossen!" FontSize="28" FontWeight="Bold" Foreground="#22c55e" HorizontalAlignment="Center" Margin="0,0,0,20"/>
            <TextBlock Text="Empfohlenes Profil:" Foreground="$($script:theme.TextSecondary)" FontSize="14" HorizontalAlignment="Center"/>
            <TextBlock Text="$($recommendedProfile.Name)" FontSize="24" FontWeight="Bold" Foreground="#9333ea" HorizontalAlignment="Center" Margin="0,5,0,15"/>
            <TextBlock Text="$profileSummary" TextWrapping="Wrap" MaxWidth="440" Foreground="$($script:theme.TextPrimary)" Margin="0,0,0,10"/>
            <TextBlock Text="$($recommendedProfile.TweakCount) Tweaks im Profil" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,0,0,30"/>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                <Button x:Name="BtnApply" Content="✓ Profil anwenden" Padding="20,12" Background="#22c55e" Foreground="$($script:theme.TextPrimary)" BorderThickness="0" Margin="0,0,10,0"/>
                <Button x:Name="BtnSkip" Content="Überspringen" Padding="20,12" Background="#374151" Foreground="$($script:theme.TextPrimary)" BorderThickness="0"/>
            </StackPanel>
        </StackPanel>
    </Grid>
</Window>
"@
    
    $reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($resultXaml))
    $resultWindow = [Windows.Markup.XamlReader]::Load($reader)
    
    $script:ApplyProfile = $false
    
    $resultWindow.FindName('BtnApply').Add_Click({
        $script:ApplyProfile = $true
        $resultWindow.Close()
    })
    
    $resultWindow.FindName('BtnSkip').Add_Click({
        $resultWindow.Close()
    })
    
    Set-TGFClassicDialogStyle $resultWindow
    $resultWindow.ShowDialog() | Out-Null
    
    if ($script:ApplyProfile) {
        # Apply the recommended profile with compatibility filtering
        try {
            # Pass compatibility result to filter out incompatible tweaks
            $profileResult = Invoke-TGFProfile -ProfileName $recommendedProfile.ProfileId -CreateRestorePoint:($allTags -contains 'restore_point') -CompatibilityResult $script:CompatibilityResult -ErrorAction Stop
            if (-not $profileResult -or $profileResult.FailCount -gt 0) {
                $script:ApplyProfile = $false
                throw "Profil konnte nicht vollstaendig angewendet werden. Erfolgreich: $($profileResult.SuccessCount), fehlgeschlagen: $($profileResult.FailCount)."
            }
            
            # Show summary of skipped tweaks if any
            if ($profileResult.SkippedCount -gt 0) {
                $skippedMsg = "⚠️ $($profileResult.SkippedCount) Tweaks wurden übersprungen`n"
                $skippedMsg += "(inkompatibel mit deiner Software)`n`n"
                foreach ($skipped in $profileResult.SkippedTweaks) {
                    $skippedMsg += "• $($skipped.Name)`n"
                }
                [System.Windows.MessageBox]::Show($skippedMsg, (ConvertTo-TGFClassicDialogText "Übersprungene Tweaks"), "OK", "Information")
            }
        } catch {
            $script:ApplyProfile = $false
            [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler beim Anwenden: {0}") -f $_), (ConvertTo-TGFClassicDialogText "Profil"), "OK", "Error") | Out-Null
        }
    }
    
    return @{
        Profile = $recommendedProfile
        Answers = $answers
        Tags = $allTags
        Applied = $script:ApplyProfile
    }
}

function Start-TGFGui {
    param(
        [string]$Language = "de",
        [switch]$BeginnerMode,
        [switch]$SkipModeSelection
    )
    
    # Show mode selection dialog if not skipped
    if (-not $SkipModeSelection -and -not $BeginnerMode) {
        $selectedMode = Show-ModeSelectionDialog -Lang $Language
        if ($null -eq $selectedMode) { return }
        
        # Use language selected in startup dialog
        if ($script:StartupLang) { $Language = $script:StartupLang }
        
        # Handle CLI mode selection
        if ($selectedMode -eq "CLI") {
            $cliPath = Join-Path $script:ModuleRoot "launcher.ps1"
            Start-Process powershell -ArgumentList "-NoExit -NoProfile -File `"$cliPath`" -Mode CLI -Language $Language"
            return
        }
        
        $BeginnerMode = ($selectedMode -eq "Beginner")
    }
    
    # If Beginner mode, run compatibility check first, then Setup Wizard
    $wizardResult = $null
    if ($BeginnerMode) {
        # Run mandatory compatibility check for beginners
        try {
            # TweakEngine already loaded at startup (line 27)
            $script:CompatibilityResult = Get-TGFSystemCompatibility
            if (-not $script:CompatibilityResult.Success) { throw "Kompatibilitätsprüfung fehlgeschlagen." }
            $script:CompatibilityChecked = $true
            
            if ($script:CompatibilityResult -and $script:CompatibilityResult.UnsafeTweaks -and $script:CompatibilityResult.UnsafeTweaks.Count -gt 0) {
                $msg = "⚠️ WICHTIGER KOMPATIBILITÄTS-CHECK ⚠️`n`n"
                $msg += "Folgende Software wurde auf deinem System erkannt:`n"
                
                if ($script:CompatibilityResult.Warnings) {
                    foreach ($w in ($script:CompatibilityResult.Warnings | Select-Object -Unique)) {
                        $msg += "`n$w"
                    }
                }
                
                $msg += "`n`n🔴 Einige Tweaks werden automatisch übersprungen,`n"
                $msg += "da sie deine installierte Software beschädigen könnten.`n`n"
                $msg += "Der Wizard wird nur sichere Tweaks vorschlagen."
                
                [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicDialogText "Kompatibilitäts-Check"), "OK", "Warning")
            } else {
                [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "✅ Kompatibilitäts-Check abgeschlossen!`n`nKeine Inkompatibilitäten erkannt.`nDie Prüfung deckt nur bekannte Konflikte ab."), (ConvertTo-TGFClassicDialogText "Kompatibilitäts-Check"), "OK", "Information")
            }
        } catch {
            [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Kompatibilitätsprüfung fehlgeschlagen. Keine Änderungen durchgeführt. {0}") -f $_)) | Out-Null
            return
        }
        
        $wizardResult = Show-SetupWizardGUI -Lang $Language
        if ($null -eq $wizardResult) { return }  # User cancelled wizard
    }
    
    # Parse XAML
    try {
        $reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($XAML))
        $Window = [Windows.Markup.XamlReader]::Load($reader)
        if ($null -eq $Window) {
            Write-Error "XAML parsing returned NULL window"
            return
        }
        # Fit the first frame to the usable desktop in device-independent units.
        # Avoid MaxHeight/MaxWidth caps so the user can move to a larger monitor.
        $workArea=[Windows.SystemParameters]::WorkArea
        $Window.MinWidth=[Math]::Min($Window.MinWidth,$workArea.Width)
        $Window.MinHeight=[Math]::Min($Window.MinHeight,$workArea.Height)
        $Window.Width=[Math]::Min($Window.Width,$workArea.Width)
        $Window.Height=[Math]::Min($Window.Height,$workArea.Height)
        $Window.WindowStartupLocation='Manual'
        $Window.Left=$workArea.Left+($workArea.Width-$Window.Width)/2
        $Window.Top=$workArea.Top+($workArea.Height-$Window.Height)/2
    } catch {
        Write-Error "XAML PARSING ERROR: $($_.Exception.Message)"
        Write-Error "Inner Exception: $($_.Exception.InnerException.Message)"
        return
    }
    
    # Get controls
    $controls = @{}
    $controlNames = @(
        'BtnExportSettingsFile', 'BtnImportSettingsFile',
        'ModeLabel', 'LanguageSelector', 'HelpBtn', 'SettingsBtn', 'ThemeToggle', 'LogoImage',
        'SysOS', 'SysCPU', 'SysGPU', 'SysRAM',
        'BtnSmartOptimize', 'SmartOptTitle', 'SmartOptDesc', 'SmartOptTag1', 'SmartOptTag2', 'SmartOptTag3',
        'BtnQuickGaming', 'BtnQuickPrivacy', 'BtnQuickDebloat', 'BtnCreateBackup', 'BtnRestorePoint', 'BtnStartWizard', 'BtnCheckAppUpdate',
        'RecentChangesList', 'TweakSearch', 'CategoryList', 'TweakList',
        'BtnSelectAll', 'BtnDeselectAll', 'BtnDryRun', 'BtnApplySelected', 'BtnRollbackAll',
        'BtnProfileSanft2', 'BtnProfileGaming2', 'BtnProfilePrivacy2', 'BtnProfileAudio2',
        'BtnProfileHardPrivacy', 'BtnProfileLatency2', 'BtnProfileDebloat2', 'BtnProfileWorkstation2', 'BtnProfileUltimate2',
        'BtnRefreshPlugins', 'BtnBrowseStore', 'BtnCheckUpdates', 'BtnCreatePlugin', 'BtnSubmitPlugin',
        'PluginCategoryFilter', 'PluginSortOrder', 'PluginSearchBox', 'BtnPluginSearch',
        'InstalledPluginsList', 'AvailablePluginsList',
        'ActiveProfileText', 'BtnExportCurrentProfile', 'BtnImportProfile', 'BtnCreateNewProfile',
        'BtnRefreshCustomProfiles', 'CustomProfilesList', 'LeaderboardProfilesList',
        'BtnRefreshNews', 'BtnOpenDiscord', 'NewsContainer',
        'BtnWebsite', 'BtnGitHub', 'BtnDiscord', 'BtnBugReport', 'BtnDonate',
        'TweakCountTotal', 'CatalogCount', 'TweakCountActive',
        'TweakCounter', 'AppliedCounter',
        'StatusText', 'AdminStatus', 'VersionText', 'CopyrightText',
        'BtnFooterBugReport', 'BtnFooterDonate',
        'BtnBenchmarkBefore', 'BtnBenchmarkAfter', 'BtnBenchmarkCompare', 'BtnBenchmarkCancel', 'BtnSeries', 'BtnFrames', 'BtnSystemScan',
        'BenchCPU', 'BenchGPU', 'BenchDisk', 'BenchRAM', 'BenchLatency', 'BenchTotal',
        'BtnHubSystem', 'BtnHubDns', 'BtnHubProfile',

        'BenchmarkProgressPanel', 'DashBenchStatus', 'BenchmarkProgress', 'DashBenchCurrent',
        'DashLastScore', 'DashScoreType',
        'BenchRunningIndicator', 'BenchRunningIcon', 'BenchRunningText',
        'BtnToolLatencyMon', 'BtnToolTCPOptimizer', 'BtnToolMSIUtil', 'BtnToolDeviceCleanup',
        'BtnToolGPUZ', 'BtnToolCPUZ', 'BtnToolHWInfo', 'BtnToolNVClean',
        'BtnTGFCompatScan', 'BtnTGFNetOptimize', 'BtnTGFNetDryRun',
        'BtnTGFMsiAll', 'BtnTGFMsiGpu', 'BtnTGFMsiUsb',
        'BtnDNSBenchmark', 'BtnDNSApply', 'BtnNetworkBenchmark',
        'BtnDNSBenchmark2', 'BtnDNSApply2', 'DNSBenchRunningIndicator', 'DNSBenchRunningText', 'DNSBestResult',
        'NetBenchRunningIndicator', 'NetBenchRunningText', 'NetPingCDN', 'NetPingCF', 'NetPingGoogle',

        'BtnOpenLogFolder', 'BtnExportDebugInfo', 'BtnClearLogs', 'ChkVerboseLogging', 'DebugLogOutput',
        'BtnCheckTweakHealth', 'BtnReapplyTweaks', 'TweakHealthStatus',
        'BtnSFCRepair', 'BtnResetWU', 'BtnDiskCleanup', 'BtnExportProfile', 'BtnImportProfile',
        'MainTabControl', 'TabBenchmark',
        # App Installer Tab
        'TabApps', 'WinGetStatus', 'ChocoStatus', 'AppList', 'AppCategoryTitle',
        'BtnAppCatGaming', 'BtnAppCatBrowsers', 'BtnAppCatMultimedia', 'BtnAppCatUtilities', 'BtnAppCatDev', 'BtnAppCatComm',
        'BtnInstallWinGet', 'BtnInstallChoco', 'BtnInstallSelectedApps',
        # DNS Tab
        'TabDNS', 'CurrentDNSInfo', 'CurrentDNSText', 'DNSProviderList', 'BtnResetDNS', 'BtnTestDNS', 'ChkEnableDoH',
        # Runtimes Tab
        'TabRuntimes', 'RuntimeList', 'BtnInstallVCx64', 'BtnInstallVCx86', 'BtnInstallDotNet8', 'BtnInstallDotNet6',
        'BtnInstallDirectX', 'BtnInstallXNA', 'BtnInstallAllRuntimes',
        # Scheduled Tasks Tab
        'TabTasks', 'TaskList', 'BtnTaskFilterAll', 'BtnTaskFilterTelemetry', 'BtnTaskFilterMaint', 'BtnTaskFilterMS',
        'BtnDisableSelectedTasks', 'BtnDisableAllTelemetry', 'BtnRefreshTasks',
        # Firewall Tab
        'TabFirewall', 'FirewallList', 'BtnFWFilterAll', 'BtnFWFilterGaming', 'BtnFWFilterTelemetry', 'BtnFWFilterBlocked',
        'BtnAddTelemetryBlocks', 'BtnAddCustomRule', 'BtnToggleRule', 'BtnDeleteRule',
        # Power Plans Tab
        'TabPower', 'PowerPlanList', 'BtnCreateUltraPower', 'BtnCreateLowLatencyPower', 'BtnCreateBalancedPower', 'BtnCreateStreamingPower',
        # NIC Tuner Tab
        'TabNIC', 'NICStatusList', 'NICPropertyList', 'BtnNICAutoTune', 'BtnNICAnalyze', 'BtnNICTuneNormal', 'BtnNICTuneAggressive', 'BtnNICHardcore', 'BtnNICBonding', 'ChkNICDryRun', 'BtnNICReport', 'BtnNICLatencyTest', 'BtnNICBackup', 'BtnNICRestore',
        # Hardcore Tab
        'TabHardcore', 'BtnScanTopology', 'TopologyCPUName', 'TopologyVendor', 'TopologyCores', 'TopologyThreads', 'TopologyCCDs', 'TopologyHybrid',
        'AffinityStrategy', 'AffinityUSB', 'AffinityGPU', 'AffinityNVMe', 'AffinityNetwork', 'BtnApplyAffinity',
        'BtnDPCLatencyCheck', 'DPCLatencyRating', 'DPCLatencyAvg', 'DPCLatencyMax', 'DPCInterrupts',
        'BtnScanMSIX', 'BtnEnableAllMSI',
        'BtnGenerateHardcoreReport', 'HardcoreReportText', 'BtnExportHardcoreReport', 'BtnApplyAllHardcore',
        # Tools Sub-Tabs
        'ToolsSubTabs'
    )
    
    foreach ($name in $controlNames) {
        $controls[$name] = $Window.FindName($name)
    }
    
    # Initialize system info
    $sysInfo = Get-TGFSystemInfo
    $controls['SysOS'].Text = $sysInfo.OSName
    $controls['SysCPU'].Text = $sysInfo.CPU
    $controls['SysGPU'].Text = $sysInfo.GPU
    foreach($part in 'SysOS','SysCPU','SysGPU'){$controls[$part].ToolTip=$controls[$part].Text}
    $controls['SysRAM'].Text = "$($sysInfo.RAM) GB"
    $controls['AdminStatus'].Text = if ($sysInfo.IsAdmin) { "✓" } else { "✗" }
    $controls['AdminStatus'].Foreground = if ($sysInfo.IsAdmin) { "#4ade80" } else { "#ef4444" }
    
    # Load TGF Logo
    $logoPath = Join-Path $script:ModuleRoot "Bilder\logo2tran2es.jpg"
    if (Test-Path $logoPath) {
        $bitmap = New-Object System.Windows.Media.Imaging.BitmapImage
        $bitmap.BeginInit()
        $bitmap.UriSource = [Uri]::new($logoPath)
        $bitmap.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bitmap.EndInit()
        $controls['LogoImage'].ImageSource = $bitmap
    }
    
    # Apply saved settings
    $script:IsDarkMode = ($script:Settings.theme -eq "dark")
    $script:CurrentLang = $Language
    if ('TgfLanguage' -as [type]) { [TgfLanguage]::Override($Language) }
    $script:Settings.language = $Language
    
    if ($BeginnerMode) {
        foreach ($name in 'BtnProfileHardPrivacy','BtnProfileLatency2','BtnProfileDebloat2','BtnProfileWorkstation2','BtnProfileUltimate2','BtnQuickDebloat','TabHardcore') {
            if ($controls[$name]) { $controls[$name].IsEnabled = $false; $controls[$name].ToolTip = 'Im Profi-Modus verfügbar' }
        }
    }

    # Apply saved theme
    if (-not $script:IsDarkMode) {
        $Window.Background = $script:BrushConverter.ConvertFromString("#f5f5f5")
        $controls['ThemeToggle'].Content = "☀️"
    } else {
        $controls['ThemeToggle'].Content = "🌙"
    }
    
    # Apply language to selector based on actual Language parameter
    $controls['LanguageSelector'].SelectedIndex = if ($Language -eq "de") { 0 } else { 1 }
    
    # Set mode label and apply localization
    if ($Language -eq "de") {
        # German UI translations
        $controls['ModeLabel'].Text = if ($BeginnerMode) { "EINSTEIGER MODUS" } else { "PROFI MODUS" }
        
        # Update Tab Headers
        $Window.FindName('TabDashboard').Header = "📊 Übersicht"
        $Window.FindName('TabTweaks').Header = "🔧 Tweaks"
        $Window.FindName('TabProfileManager').Header = "💼 Profil Manager"
        $Window.FindName('TabPlugins').Header = "🔌 Plugins"
        $Window.FindName('TabNews').Header = "📰 Neuigkeiten"
        $Window.FindName('TabAbout').Header = "ℹ️ Über"
        
        # Update Quick Actions
        $controls['BtnQuickGaming'].Content = "🎮 Gaming Boost"
        $controls['BtnQuickPrivacy'].Content = "🔒 Datenschutz Fix"
        $controls['BtnQuickDebloat'].Content = "🧹 Schnell-Debloat"
        $controls['BtnCreateBackup'].Content = "💾 Backup erstellen"
        $controls['BtnRestorePoint'].Content = "📍 Wiederherstellungspunkt"
        $controls['BtnStartWizard'].Content = "🧙 Easy Wizard"
        
        # Profile buttons are now in Profile Manager sub-tab with correct labels in XAML
        
        # Update Tweaks Tab buttons
        $controls['BtnSelectAll'].Content = "Alle auswählen"
        $controls['BtnDeselectAll'].Content = "Alle abwählen"
        $controls['BtnDryRun'].Content = "🔍 Testlauf"
        $controls['BtnApplySelected'].Content = "✓ Ausgewählte anwenden"
        
        # Update Plugins Tab buttons
        $controls['BtnRefreshPlugins'].Content = "🔄 Aktualisieren"
    $controls['BtnBrowseStore'].Content = "🛒 Lokaler Plugin-Katalog"
        $controls['BtnCheckUpdates'].Content = "📥 Updates prüfen"
        $controls['BtnCreatePlugin'].Content = "➕ Plugin erstellen"
        
        # Update News Tab buttons
        $controls['BtnRefreshNews'].Content = "🔄 Aktualisieren"
        $controls['BtnOpenDiscord'].Content = "💬 Discord öffnen"
        
        # Update About Tab buttons
        $controls['BtnWebsite'].Content = "🌐 Webseite"
        $controls['BtnBugReport'].Content = "🐛 Bug melden"
        $controls['BtnDonate'].Content = "☕ Unterstützen"
        
        # Update Footer
        $controls['StatusText'].Text = "Bereit"
        $controls['AppliedCounter'].Text = "✓ 0 Angewendet"
        
        # Set language selector to German
        $langSelector = $controls['LanguageSelector']
        if ($langSelector) { $langSelector.SelectedIndex = 0 }
        
        # TweakCounter text will be updated later by Update-TweakCounters
        # Just mark for German translation
        $script:UseGermanCounter = $true
        
    } else {
        $controls['ModeLabel'].Text = if ($BeginnerMode) { "BEGINNER MODE" } else { "PRO MODE" }
    }
    
    if ($BeginnerMode) {
        $controls['ModeLabel'].Foreground = [System.Windows.Media.Brushes]::Orange
    }
    
    # Category icon mapping
    $categoryIcons = @{
        "fps" = "🎮"; "gaming" = "🎮"; "latency" = "⚡"; "network" = "🌐"; "nic" = "🌐"
        "privacy" = "🔒"; "security" = "🛡️"; "power" = "🔋"; "debloat" = "🧹"; "appx" = "📦"
        "audio" = "🔊"; "gpu" = "🖥️"; "nvidia" = "💚"; "amd" = "❤️"; "intel" = "💙"
        "memory" = "🧠"; "disk" = "💾"; "usb" = "🔌"; "mouse" = "🖱️"; "kernel" = "⚙️"
        "explorer" = "📁"; "visual" = "🎨"; "startup" = "🚀"; "services" = "⚡"; "tasks" = "📋"
        "update" = "📥"; "defender" = "🛡️"; "firewall" = "🔥"; "telemetry" = "📡"
        "bios" = "💻"; "bcd" = "⚙️"; "registry" = "📝"; "driver" = "🔧"; "cpu" = "💻"
        "context" = "📋"; "taskbar" = "📊"; "notifications" = "🔔"; "cleanup" = "🗑️"
        "browser" = "🌍"; "hosts" = "🚫"; "mitigations" = "⚠️"; "win11" = "🪟"
    }
    
    # Load categories dynamically from catalog
    function Get-TGFCategories {
        try {
            $catalog = Get-TGFTweakCatalog -BeginnerSafeOnly:$BeginnerMode
            if (-not $catalog) { 
                Write-Warning "No catalog loaded"
                return 
            }
            $categories = $catalog | Group-Object Category | Sort-Object Count -Descending
            
            if ($controls['CategoryList']) {
                $controls['CategoryList'].Items.Clear()
            } else {
                return
            }
            
            foreach ($cat in $categories) {
                $catName = $cat.Name
                $count = $cat.Count
                
                # Find icon based on category name keywords
                $icon = "📄"
                foreach ($key in $categoryIcons.Keys) {
                    if ($catName -like "*$key*") {
                        $icon = $categoryIcons[$key]
                        break
                    }
                }
                
                # Format name nicely
                $displayName = ($catName -replace "_", " " -replace "extended", "" -replace "complete", "" -replace "tweaks", "").Trim()
                $displayName = (Get-Culture).TextInfo.ToTitleCase($displayName.ToLower())
                
                $item = New-Object System.Windows.Controls.ListBoxItem
                $item.Content = "$icon $displayName ($count)"
                $item.Tag = $catName
                # Dynamic foreground based on theme
                $fgColor = if ($script:IsDarkMode) { "#FAF9FF" } else { "#1a1a1a" }
                $item.Foreground = $script:BrushConverter.ConvertFromString($fgColor)
                $item.Padding = New-Object System.Windows.Thickness(5, 8, 5, 8)
                
                $controls['CategoryList'].Items.Add($item) | Out-Null
            }
            
            # Select first category
            if ($controls['CategoryList'].Items.Count -gt 0) {
                $controls['CategoryList'].SelectedIndex = 0
            }
        } catch {
            Write-Warning "Get-TGFCategories error: $_"
        }
    }
    
    # Load tweaks into list
    function Update-TweakList {
        param([string]$Category = "fps")
        
        try {
            if (-not $controls['TweakList']) { return }
            $controls['TweakList'].Items.Clear()
            $catalog = Get-TGFTweakCatalog -BeginnerSafeOnly:$BeginnerMode
            if (-not $catalog) { return }
            $tweaks = $catalog | Where-Object { $_.Category -eq $Category }
        
        foreach ($tweak in $tweaks) {
            # Check compatibility with full error handling
            $isIncompatible = $false
            $incompatibilityReasons = @()
            try {
                if ($script:CompatibilityResult -and $script:CompatibilityResult.UnsafeTweaks) {
                    $unsafeTweaks = @($script:CompatibilityResult.UnsafeTweaks)
                    if ($unsafeTweaks.Count -gt 0 -and $tweak.Id) {
                        $compatCheck = Test-TGFTweakCompatibility -TweakId $tweak.Id -CompatibilityResult $script:CompatibilityResult
                        if ($compatCheck -and $compatCheck.ContainsKey('Safe')) {
                            $isIncompatible = -not $compatCheck.Safe
                            if ($compatCheck.ContainsKey('Reasons') -and $compatCheck.Reasons) {
                                $incompatibilityReasons = @($compatCheck.Reasons)
                            }
                        }
                    }
                }
            } catch { 
                # Silently ignore compatibility check errors
            }
            
            $riskColor = switch ($(if ($tweak.Risk) { $tweak.Risk.ToString() } else { "Safe" })) {
                "Safe" { "#4ade80" }
                "Fast" { "#facc15" }
                "Experimental" { "#ef4444" }
                default { "#ffffff" }
            }
            
            # Override color if incompatible
            if ($isIncompatible) {
                $riskColor = "#dc2626"
            }
            
            # Create toggle switch style item
            $itemBorder = New-Object System.Windows.Controls.Border
            # Red background for incompatible tweaks
            if ($isIncompatible) {
                $itemBorder.Background = $script:BrushConverter.ConvertFromString("#4a1515")
                $itemBorder.BorderBrush = $script:BrushConverter.ConvertFromString("#dc2626")
                $itemBorder.BorderThickness = New-Object System.Windows.Thickness(2)
            } else {
                $itemBorder.Background = $script:BrushConverter.ConvertFromString("#2a2a2a")
            }
            $itemBorder.CornerRadius = New-Object System.Windows.CornerRadius(6)
            $itemBorder.Padding = New-Object System.Windows.Thickness(10,8,10,8)
            $itemBorder.Margin = New-Object System.Windows.Thickness(0,0,0,4)
            
            $itemGrid = New-Object System.Windows.Controls.Grid
            $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = "Auto"
            $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = "*"
            $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = "Auto"
            $itemGrid.ColumnDefinitions.Add($col1) | Out-Null
            $itemGrid.ColumnDefinitions.Add($col2) | Out-Null
            $itemGrid.ColumnDefinitions.Add($col3) | Out-Null
            
            # Check if tweak is currently active (probe) - skip slow commands (bcdedit, wmic, etc.)
            $isActive = $false
            $skipProbe = $false
            if ($tweak.ProbeCommand) {
                # Skip slow probes that freeze the UI
                $slowPatterns = @('bcdedit', 'wmic', 'Get-WmiObject', 'Get-CimInstance', 'netsh', 'dism', 'sfc')
                foreach ($pattern in $slowPatterns) {
                    if ($tweak.ProbeCommand -match $pattern) {
                        $skipProbe = $true
                        break
                    }
                }
            }
            if (-not $skipProbe -and $tweak.ProbeCommand -and $tweak.ProbeCommand -ne '$true' -and $tweak.ProbeCommand -ne '$false') {
                try {
                    $state = Invoke-TGFProbe -Tweak $tweak -WarningAction SilentlyContinue
                    $isActive = $state.Success -and $state.State.Value -is [bool] -and $state.State.Value
                } catch { $isActive = $false }
            }
            
            # Status + Risk indicator panel
            $statusPanel = New-Object System.Windows.Controls.StackPanel
            $statusPanel.Orientation = "Horizontal"
            $statusPanel.Margin = New-Object System.Windows.Thickness(0,0,10,0)
            
            # Active status icon
            $statusIcon = New-Object System.Windows.Controls.TextBlock
            $statusIcon.Text = if ($isActive) { "●" } else { "○" }
            $statusIcon.Foreground = if ($isActive) { $script:BrushConverter.ConvertFromString("#22c55e") } else { $script:BrushConverter.ConvertFromString("#6b7280") }
            $statusIcon.FontSize = 10
            $statusIcon.VerticalAlignment = "Center"
            $statusIcon.Margin = New-Object System.Windows.Thickness(0,0,6,0)
            $statusIcon.ToolTip = if ($isActive) { "Aktiv" } else { "Inaktiv oder nicht überprüfbar" }
            $statusPanel.Children.Add($statusIcon) | Out-Null
            
            # Risk indicator bar
            $riskBadge = New-Object System.Windows.Controls.Border
            $riskBadge.Background = $script:BrushConverter.ConvertFromString($riskColor)
            $riskBadge.CornerRadius = New-Object System.Windows.CornerRadius(3)
            $riskBadge.Width = 6
            $riskBadge.Height = 20
            $statusPanel.Children.Add($riskBadge) | Out-Null
            
            [System.Windows.Controls.Grid]::SetColumn($statusPanel, 0)
            $itemGrid.Children.Add($statusPanel) | Out-Null
            
            # Tweak name (with warning prefix if incompatible)
            $tweakName = if ($script:CurrentLang -eq "de" -and $tweak.NameDE) { $tweak.NameDE } else { $tweak.Name }
            if ($isIncompatible) {
                $tweakName = "⛔ $tweakName"
            }
            $nameText = New-Object System.Windows.Controls.TextBlock
            $nameText.Text = $tweakName
            if ($isIncompatible) {
                $nameText.Foreground = $script:BrushConverter.ConvertFromString("#fca5a5")
            } else {
                $nameText.Foreground = [System.Windows.Media.Brushes]::White
            }
            $nameText.VerticalAlignment = "Center"
            $nameText.TextTrimming = "CharacterEllipsis"
            [System.Windows.Controls.Grid]::SetColumn($nameText, 1)
            $itemGrid.Children.Add($nameText) | Out-Null
            
            # Toggle switch (CheckBox styled as toggle)
            $item = New-Object System.Windows.Controls.CheckBox
            $item.Tag = $tweak.Id
            [Windows.Automation.AutomationProperties]::SetName($item, $tweakName)
            $item.VerticalAlignment = "Center"
            $item.Margin = New-Object System.Windows.Thickness(10,0,0,0)
            $item.Style = $Window.FindResource("ToggleSwitch")
            
            # Checkboxes select operations. Applying is an explicit action below.
            $item.IsChecked = $false
            $servicePlan = Get-TGFServicePlan $tweak.ApplyCommand
            $unsupported = $tweak.ApplyCommand -match '^\s*Stop-Service\b' -and -not $servicePlan
            $manual = $tweak.ApplyCommand -match '^\s*Write-Host\b'
            $item.IsEnabled = -not ($manual -or $isIncompatible -or $unsupported -or $tweak.Quality.Blocked) -and $tweak.IsApplicable()
            if ($manual) { $nameText.Text = "[Info] " + $nameText.Text }
            if ($tweak.Quality.Blocked) { $nameText.Text = "[Gesperrt] " + $nameText.Text }
            if ($tweak.Quality.Label) { $itemBorder.ToolTip = $tweak.Quality.Reason }
            if ($unsupported) { $nameText.Text = "[Dienst nicht unterstützt] " + $nameText.Text }
            $itemBorder.Tag = "$($tweak.Id) $($tweak.Name) $($tweak.NameDE) $($tweak.Description) $($tweak.DescriptionDE) $($tweak.Tags -join ' ')".ToLowerInvariant()

            [System.Windows.Controls.Grid]::SetColumn($item, 2)
            $itemGrid.Children.Add($item) | Out-Null
            
            $itemBorder.Child = $itemGrid
            
            # Create rich tooltip with both languages
            $tooltipPanel = New-Object System.Windows.Controls.StackPanel
            $tooltipPanel.MaxWidth = 400
            
            # Title
            $titleBlock = New-Object System.Windows.Controls.TextBlock
            $titleBlock.Text = "$($tweak.Id)  $($tweak.Name)"
            $titleBlock.FontWeight = "Bold"
            $titleBlock.FontSize = 14
            $titleBlock.Foreground = [System.Windows.Media.Brushes]::White
            $tooltipPanel.Children.Add($titleBlock) | Out-Null
            
            # German name if different
            if ($tweak.NameDE -and $tweak.NameDE -ne $tweak.Name) {
                $nameDeBlock = New-Object System.Windows.Controls.TextBlock
                $nameDeBlock.Text = "🇩🇪 $($tweak.NameDE)"
                $nameDeBlock.FontStyle = "Italic"
                $nameDeBlock.Foreground = [System.Windows.Media.Brushes]::LightGray
                $nameDeBlock.Margin = "0,2,0,5"
                $tooltipPanel.Children.Add($nameDeBlock) | Out-Null
            }
            
            # Separator
            $sep = New-Object System.Windows.Controls.Separator
            $sep.Margin = "0,5,0,5"
            $tooltipPanel.Children.Add($sep) | Out-Null
            
            # English description
            if ($tweak.Description) {
                $descEnBlock = New-Object System.Windows.Controls.TextBlock
                $descEnBlock.Text = "🇬🇧 $($tweak.Description)"
                $descEnBlock.TextWrapping = "Wrap"
                $descEnBlock.Foreground = [System.Windows.Media.Brushes]::White
                $tooltipPanel.Children.Add($descEnBlock) | Out-Null
            }
            
            # German description
            if ($tweak.DescriptionDE) {
                $descDeBlock = New-Object System.Windows.Controls.TextBlock
                $descDeBlock.Text = "🇩🇪 $($tweak.DescriptionDE)"
                $descDeBlock.TextWrapping = "Wrap"
                $descDeBlock.Foreground = [System.Windows.Media.Brushes]::LightGray
                $descDeBlock.Margin = "0,5,0,0"
                $tooltipPanel.Children.Add($descDeBlock) | Out-Null
            }
            
            # INCOMPATIBILITY WARNING (if applicable)
            $reasonCount = if ($incompatibilityReasons) { @($incompatibilityReasons).Count } else { 0 }
            if ($isIncompatible -and $reasonCount -gt 0) {
                $warnSep = New-Object System.Windows.Controls.Separator
                $warnSep.Margin = "0,8,0,8"
                $tooltipPanel.Children.Add($warnSep) | Out-Null
                
                $warnBlock = New-Object System.Windows.Controls.TextBlock
                $warnBlock.Text = "🚫 INKOMPATIBEL - NICHT ANWENDEN!"
                $warnBlock.FontWeight = "Bold"
                $warnBlock.FontSize = 13
                $warnBlock.Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                $tooltipPanel.Children.Add($warnBlock) | Out-Null
                
                foreach ($reason in $incompatibilityReasons) {
                    $reasonBlock = New-Object System.Windows.Controls.TextBlock
                    $reasonBlock.Text = $reason
                    $reasonBlock.TextWrapping = "Wrap"
                    $reasonBlock.Foreground = $script:BrushConverter.ConvertFromString("#fca5a5")
                    $reasonBlock.Margin = "0,3,0,0"
                    $tooltipPanel.Children.Add($reasonBlock) | Out-Null
                }
            }
            
            # Risk and Tags info
            $infoBlock = New-Object System.Windows.Controls.TextBlock
            $riskText = switch ($(if ($tweak.Risk) { $tweak.Risk.ToString() } else { "Safe" })) { "Safe" { "Niedrig" } "Fast" { "Erhöht" } "Experimental" { "Experimentell" } default { "Unbekannt" } }
            $tagsText = if ($tweak.Tags) { ($tweak.Tags -join ", ") } else { "-" }
            $undoMode = if ($manual) { 'Anleitung' } elseif ($servicePlan -or (Get-TGFRegistryPlan $tweak.ApplyCommand) -or $tweak.ApplyCommand -in 'Set-TGFMouseFix','Set-TGFUltimatePlan') { 'Sicherung' } elseif ($tweak.UndoCommand -match '^Write-Host') { 'Manuell' } else { 'Katalogbefehl' }
            $infoBlock.Text = "`n⚠️ Risiko: $riskText | Rücknahme: $undoMode`n🏷️ Tags: $tagsText"
            if ($tweak.Quality.Reason) { $infoBlock.Text += [Environment]::NewLine + $tweak.Quality.Reason }
            if ($manual) { $infoBlock.Text += [Environment]::NewLine + ($tweak.ApplyCommand -replace '^Write-Host\s+', '') }
            $infoBlock.TextWrapping = 'Wrap'
            $infoBlock.Foreground = [System.Windows.Media.Brushes]::LightGray
            $infoBlock.FontSize = 11
            $tooltipPanel.Children.Add($infoBlock) | Out-Null
            
            # Create tooltip with dark background
            $tooltip = New-Object System.Windows.Controls.ToolTip
            $tooltip.Content = $tooltipPanel
            # Red border for incompatible tweaks
            if ($isIncompatible) {
                $tooltip.Background = $script:BrushConverter.ConvertFromString("#2a1515")
                $tooltip.BorderBrush = $script:BrushConverter.ConvertFromString("#dc2626")
                $tooltip.BorderThickness = New-Object System.Windows.Thickness(2)
            } else {
                $tooltip.Background = $script:BrushConverter.ConvertFromString("#201F29")
                $tooltip.BorderBrush = $script:BrushConverter.ConvertFromString("#BDA8FF")
            }
            $tooltip.Padding = New-Object System.Windows.Thickness(12)
            
            $itemBorder.ToolTip = $tooltip
            
            # Hide experimental tweaks unless showExperimental is enabled
            if ($tweak.Risk -and $tweak.Risk.ToString() -eq "Experimental") {
                if (-not $script:Settings.showExperimental) {
                    continue
                }
            }
            
            $controls['TweakList'].Items.Add($itemBorder) | Out-Null
        }
        } catch {
            Write-Warning "Update-TweakList error: $_"
        }
    }
    
    # Helper function to get CheckBox from list item
    function Get-TweakCheckBox {
        param($item)
        if ($item -is [System.Windows.Controls.Border]) {
            $grid = $item.Child
            if ($grid -is [System.Windows.Controls.Grid]) {
                foreach ($child in $grid.Children) {
                    if ($child -is [System.Windows.Controls.CheckBox]) {
                        return $child
                    }
                }
            }
        } elseif ($item -is [System.Windows.Controls.CheckBox]) {
            return $item
        }
        return $null
    }
    
    # Reusable helper function for rendering leaderboard entries (deduplicates ~100 lines)
    function New-LeaderboardEntry {
        param(
            [int]$Rank,
            [string]$Nickname,
            [string]$Score,
            [string]$AccentColor = "#a855f7"
        )
        
        $item = New-Object System.Windows.Controls.Border
        $item.Background = $script:BrushConverter.ConvertFromString($(if ($Rank -le 3) { "#1a1a2e" } else { "#1e1e1e" }))
        $item.CornerRadius = New-Object System.Windows.CornerRadius(6)
        $item.Padding = New-Object System.Windows.Thickness(10,8,10,8)
        $item.Margin = New-Object System.Windows.Thickness(0,3,0,0)
        
        $grid = New-Object System.Windows.Controls.Grid
        $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = "40"
        $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = "*"
        $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = "Auto"
        $grid.ColumnDefinitions.Add($col1)
        $grid.ColumnDefinitions.Add($col2)
        $grid.ColumnDefinitions.Add($col3)
        
        # Rank with medal icons
        $rankIcon = switch ($Rank) { 1 { "🥇" } 2 { "🥈" } 3 { "🥉" } default { "#$Rank" } }
        $rankText = New-Object System.Windows.Controls.TextBlock
        $rankText.Text = $rankIcon
        $rankText.Foreground = [System.Windows.Media.Brushes]::White
        $rankText.FontWeight = "Bold"
        $rankText.VerticalAlignment = "Center"
        [System.Windows.Controls.Grid]::SetColumn($rankText, 0)
        
        # Nickname
        $nameText = New-Object System.Windows.Controls.TextBlock
        $nameText.Text = if ($Nickname) { $Nickname } else { "Anonym" }
        $nameText.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
        $nameText.VerticalAlignment = "Center"
        $nameText.TextTrimming = "CharacterEllipsis"
        [System.Windows.Controls.Grid]::SetColumn($nameText, 1)
        
        # Score
        $scoreText = New-Object System.Windows.Controls.TextBlock
        $scoreText.Text = $Score
        $scoreText.Foreground = $script:BrushConverter.ConvertFromString($AccentColor)
        $scoreText.FontWeight = "Bold"
        $scoreText.FontSize = 14
        $scoreText.VerticalAlignment = "Center"
        [System.Windows.Controls.Grid]::SetColumn($scoreText, 2)
        
        $grid.Children.Add($rankText)
        $grid.Children.Add($nameText)
        $grid.Children.Add($scoreText)
        $item.Child = $grid
        
        return $item
    }
    
    # Helper for leaderboard error display
    function New-LeaderboardError {
        param([string]$Message, [string]$ErrorMsg = "")
        
        $errorText = New-Object System.Windows.Controls.TextBlock
        $fullMsg = if ($ErrorMsg) { "$Message`n`nFehler: $ErrorMsg" } else { $Message }
        $errorText.Text = $fullMsg
        $errorText.Foreground = $script:BrushConverter.ConvertFromString("#6b7280")
        $errorText.HorizontalAlignment = "Center"
        $errorText.TextAlignment = "Center"
        $errorText.TextWrapping = "Wrap"
        $errorText.Margin = New-Object System.Windows.Thickness(0,20,0,0)
        return $errorText
    }
    
    # Category selection
    $controls['CategoryList'].Add_SelectionChanged({
        try {
            $selected = $controls['CategoryList'].SelectedItem
            if ($selected) {
                $category = $selected.Tag
                if ($category) {
                    Update-TweakList -Category $category
                    Update-TGFVisibleSelection
                }
            }
        } catch {
            Write-Warning "CategoryList SelectionChanged error: $_"
        }
    })
    
    function Update-TGFVisibleSelection {
        $searchText = $controls['TweakSearch'].Text.Trim().ToLowerInvariant()
        foreach ($item in $controls['TweakList'].Items) {
            $visible = (-not $searchText -or ([string]$item.Tag).Contains($searchText))
            $item.Visibility = if ($visible) { 'Visible' } else { 'Collapsed' }
            if (-not $visible) {
                $cb = Get-TweakCheckBox $item
                if ($cb) { $cb.IsChecked = $false }
            }
        }
    }
    $controls['TweakSearch'].Add_TextChanged({ Update-TGFVisibleSelection })

    # Helper function to run profile async
    function Invoke-ProfileAsync {
        param([string]$ProfileName, [string]$StatusControl, [object]$Window)
        
        $controls['StatusText'].Text = "Wende $ProfileName Profil an..."
        $Window.Dispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
        
        try {
            $result = Invoke-TGFProfile -ProfileName $ProfileName -CreateRestorePoint
            if ($result -and $result.FailCount -eq 0) {
                $controls['StatusText'].Text = "$ProfileName Profil angewendet! ($($result.SuccessCount) Tweaks)"
            } else {
                $controls['StatusText'].Text = "$ProfileName - $($result.SuccessCount) OK, $($result.FailCount) Fehler"
            }
        } catch {
            $controls['StatusText'].Text = ((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_)
        }
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # 🥋 SMART OPTIMIZATION - System-Specific Auto-Tuning
    # ═══════════════════════════════════════════════════════════════════════════════
    if ($controls['BtnSmartOptimize']) {
        $controls['BtnSmartOptimize'].Add_Click({
            $probePath = Join-Path $script:ModuleRoot 'core\SystemProbe.ps1'
            if(-not (Test-Path -LiteralPath $probePath)){return}
            . $probePath
            $smartPreview=Invoke-TGFSmartOptimization -DryRun
            if(-not $smartPreview.Success -or -not $smartPreview.Plan.Count){[System.Windows.MessageBox]::Show(($smartPreview.Errors -join "`n"),'Smart Optimization','OK','Warning')|Out-Null;return}
            $approvedSmartIds=@($smartPreview.Plan)
            foreach ($suggestion in @($smartPreview.Profile.NetworkAdvice)) {
                if (!$suggestion.InterfaceGuid) {continue}
                $ask=if($script:CurrentLang -eq 'en'){"$($suggestion.Name) · $($suggestion.ReasonEN) Open the adapter preview now?"}else{"$($suggestion.Name) · $($suggestion.ReasonDE) Jetzt die Adaptervorschau öffnen?"}
                if([Windows.MessageBox]::Show($Window,$ask,'Smart · Network','YesNo','Question','No') -eq 'Yes'){
                    try {
                        . (Join-Path $script:GUIRoot 'NetworkLab.ps1')
                        $null=Show-TGFNetworkLab -Owner $Window -SuggestedAdapter $suggestion
                    } catch { $controls['StatusText'].Text=$_.Exception.Message }
                    return
                }
            }
            # Show confirmation dialog with warning
            $lang = if ($controls['LanguageSelector'].SelectedIndex -eq 0) { "DE" } else { "EN" }
            
            $de=$lang -eq 'DE'
            $title=if($de){'Smart-Optimierung prüfen'}else{'Review Smart suggestions'}
            $reasons=if($de){$smartPreview.Profile.ReasonsDE}else{$smartPreview.Profile.Reasons}
            $lines=foreach($id in $approvedSmartIds){
                $name=if($de){$smartPreview.Labels[$id].DE}else{$smartPreview.Labels[$id].EN}
                "• $name ($id)"
            }
            $question=if($de){'Diese Änderungen anwenden? Einzelsicherungen ersetzen kein vollständiges Backup.'}else{'Apply these changes? Individual backups do not cover the whole system.'}
            $message=(@($reasons)+@('')+@($lines)+@('',$question)) -join [Environment]::NewLine
            $result = [System.Windows.MessageBox]::Show($Window, $message, $title, "YesNo", "Question", "No")
            
            if ($result -eq "Yes") {
                # Disable button during operation
                $controls['BtnSmartOptimize'].IsEnabled = $false
                $controls['StatusText'].Text = if ($lang -eq "DE") { "Smart Optimization läuft..." } else { "Smart Optimization running..." }
                
                # Load SystemProbe if not loaded
                $probePath = Join-Path $script:ModuleRoot "core\SystemProbe.ps1"
                if (Test-Path $probePath) {
                    . $probePath
                }
                
                # Start in Runspace for responsive UI
                $syncHash = [hashtable]::Synchronized(@{
                    Phase = "Starting"
                    Percent = 0
                    Detail = ""
                    Result = $null
                    Done = $false
                })
                
                $runspace = [RunspaceFactory]::CreateRunspace()
                $runspace.ApartmentState = "STA"
                $runspace.ThreadOptions = "ReuseThread"
                $runspace.Open()
$runspace.SessionStateProxy.SetVariable("syncHash", $syncHash)
                $runspace.SessionStateProxy.SetVariable("probePath", $probePath)
                $runspace.SessionStateProxy.SetVariable("approvedSmartIds", $approvedSmartIds)
                $runspace.SessionStateProxy.SetVariable("moduleRoot", $script:ModuleRoot)
                
                $script:SmartOptRunspace = $runspace
                $script:SmartOptSyncHash = $syncHash
                
                $ps = [PowerShell]::Create()
                $ps.Runspace = $runspace
                [void]$ps.AddScript({
                    try {
                        # Load TweakEngine first (contains Get-TGFSystemInfo)
                        $tweakEnginePath = Join-Path $moduleRoot "core\TweakEngine.ps1"
                        . $tweakEnginePath
                        
                        # Then load SystemProbe
                        . $probePath
                        
                        $progressCallback = {
                            param($Phase, $Percent, $Detail)
                            $syncHash.Phase = $Phase
                            $syncHash.Percent = $Percent
                            $syncHash.Detail = $Detail
                        }
                        $result = Invoke-TGFSmartOptimization -ApprovedIds $approvedSmartIds -ProgressCallback $progressCallback
                        $syncHash.Result = $result
                    } catch {
                        $syncHash.Result = @{ Success = $false; Errors = @($_.Exception.Message) }
                    }
                    $syncHash.Done = $true
                })
                
                $script:SmartOptPS = $ps
                $script:SmartOptHandle = $ps.BeginInvoke()
                
                # Progress timer
                $script:SmartOptTimer = New-Object System.Windows.Threading.DispatcherTimer
                $script:SmartOptTimer.Interval = [TimeSpan]::FromMilliseconds(200)
                $script:SmartOptTimer.Add_Tick({
                    $sync = $script:SmartOptSyncHash
                    $langNow = if ($controls['LanguageSelector'].SelectedIndex -eq 0) { "DE" } else { "EN" }
                    
                    # Update status
                    $statusText = if ($langNow -eq "DE") {
                        "[$($sync.Percent)%] $($sync.Phase): $($sync.Detail)"
                    } else {
                        "[$($sync.Percent)%] $($sync.Phase): $($sync.Detail)"
                    }
                    $controls['StatusText'].Text = $statusText
                    
                    if ($sync.Done) {
                        $script:SmartOptTimer.Stop()
                        
                        # Cleanup
                        $script:SmartOptPS.EndInvoke($script:SmartOptHandle)
                        $script:SmartOptPS.Dispose()
                        $script:SmartOptRunspace.Close()
                        
                        $result = $sync.Result
                        
                        if ($result.Success) {
                            $successMsg = if ($langNow -eq "DE") {
                                "✅ Smart Optimization abgeschlossen!`n`n" +
                                "Angewendete Tweaks: $($result.AppliedTweaks.Count)`n" +
                                "Übersprungene Tweaks: $($result.SkippedTweaks.Count)`n`n" +
                                "Erkanntes Profil:`n" +
                                "• $($result.Profile.ReasonsDE -join "`n• ")`n`n" +
                                "Einzelsicherungen und Rücknahme im TGF-Journal prüfen."
                            } else {
                                "✅ Smart Optimization completed!`n`n" +
                                "Applied Tweaks: $($result.AppliedTweaks.Count)`n" +
                                "Skipped Tweaks: $($result.SkippedTweaks.Count)`n`n" +
                                "Detected Profile:`n" +
                                "• $($result.Profile.Reasons -join "`n• ")`n`n" +
                                "Review individual backups and undo in the TGF journal."
                            }
                            if(!$result.DryRun -and $result.AppliedTweaks.Count){
                                try {
                                    . (Join-Path $script:ModuleRoot 'core\SocialFeatures.ps1')
                                    Add-TGFVerifiedAchievementEvent -Kind Smart -EvidenceId 'smart-approved' -Confirmed
                                } catch { Write-Warning "Smart progress could not be saved. $_" }
                            }
                            [System.Windows.MessageBox]::Show($successMsg, "Smart Optimization", "OK", "Information")
                            $controls['StatusText'].Text = if ($langNow -eq "DE") { "Smart Optimization erfolgreich!" } else { "Smart Optimization successful!" }
                        } else {
                            $errorMsg = if ($langNow -eq "DE") {
                                "❌ Fehler bei Smart Optimization:`n`n$($result.Errors -join "`n")"
                            } else {
                                "❌ Smart Optimization errors:`n`n$($result.Errors -join "`n")"
                            }
                            [System.Windows.MessageBox]::Show($errorMsg, "Error", "OK", "Error")
                            $controls['StatusText'].Text = if ($langNow -eq "DE") { "Smart Optimization fehlgeschlagen" } else { "Smart Optimization failed" }
                        }
                        
                        $controls['BtnSmartOptimize'].IsEnabled = $true
                    }
                })
                $script:SmartOptTimer.Start()
            }
        })
    }
    
    # Quick actions and profile cards share the same preview and confirmation.
    $controls['BtnQuickGaming'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName 'GamingLight' -DisplayName 'Gaming Light' })
    $controls['BtnQuickPrivacy'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName 'PrivacyLight' -DisplayName 'Privacy Light' })
    $controls['BtnQuickDebloat'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName 'DebloatPro' -DisplayName 'Debloat Pro' })

    $controls['BtnCreateBackup'].Add_Click({
        $controls['StatusText'].Text = "Erstelle Backup..."
        try {
            $result = Export-TGFRegistryBackup
            if (-not $result.Success) { throw "Unvollständige Sicherung unter $($result.BackupPath)" }
            $controls['StatusText'].Text = "Backup erstellt: $($result.BackupPath)"
        } catch {
            $controls['StatusText'].Text = "Backup Fehler: $_"
        }
    })
    
    $controls['BtnRestorePoint'].Add_Click({
        $controls['StatusText'].Text = "Erstelle Wiederherstellungspunkt..."
        try {
            $result = New-TGFRestorePoint -Description "TGF5 Manueller Wiederherstellungspunkt"
            if ($result.Success) {
                $controls['StatusText'].Text = "Wiederherstellungspunkt erstellt!"
            } else {
                $controls['StatusText'].Text = "Fehler: $($result.Error)"
            }
        } catch {
            $controls['StatusText'].Text = ((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_)
        }
    })
    
    # Easy Wizard button - start wizard from Pro mode
    $controls['BtnStartWizard'].Add_Click({
        $controls['StatusText'].Text = "[W] Starte Easy Wizard..."
        $Window.Dispatcher.BeginInvoke([Action]{
            try {
                # Run compatibility check first
                $controls['StatusText'].Text = "🔍 Führe Kompatibilitäts-Check durch..."
                # TweakEngine already loaded at startup
                $script:CompatibilityResult = Get-TGFSystemCompatibility
                $script:CompatibilityChecked = $true
                
                if ($script:CompatibilityResult -and $script:CompatibilityResult.UnsafeTweaks -and $script:CompatibilityResult.UnsafeTweaks.Count -gt 0) {
                    $msg = "⚠️ KOMPATIBILITÄTS-CHECK ⚠️`n`n"
                    $msg += "Folgende Software wurde erkannt:`n"
                    foreach ($w in ($script:CompatibilityResult.Warnings | Select-Object -Unique | Select-Object -First 10)) {
                        $msg += "`n$w"
                    }
                    if ($script:CompatibilityResult.Warnings -and $script:CompatibilityResult.Warnings.Count -gt 10) {
                        $msg += "`n... und $($script:CompatibilityResult.Warnings.Count - 10) weitere"
                    }
                    $msg += "`n`n🔴 Inkompatible Tweaks werden automatisch übersprungen."
                    [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicDialogText "Kompatibilitäts-Check"), "OK", "Warning")
                }
                
                # Start the wizard
                $wizardResult = Show-SetupWizardGUI -Lang $script:CurrentLang
                
                if ($wizardResult -and $wizardResult.Applied) {
                    $controls['StatusText'].Text = "✅ Wizard abgeschlossen - $($wizardResult.Profile.Name) angewendet!"
                    Update-TweakCounters
                } elseif ($wizardResult) {
                    $controls['StatusText'].Text = "Wizard abgeschlossen - Profil nicht angewendet"
                } else {
                    $controls['StatusText'].Text = "Wizard abgebrochen"
                }
            } catch {
                $controls['StatusText'].Text = ((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_)
                Write-Warning "Wizard error: $_"
            }
        })
    })
    
    # App Update Check button
    $updateState=@{Worker=$null;Handle=$null;Mode='';Info=$null;Canceled=$false}
    $updateTimer=[Windows.Threading.DispatcherTimer]::new();$updateTimer.Interval=[TimeSpan]::FromMilliseconds(150)
    $updateCore=Join-Path $script:ModuleRoot 'core\UpdateManager.ps1'
    $updateStart={param($mode,$info,$directory)
        $updateState.Mode=$mode;$updateState.Canceled=$false
        $updateState.Worker=[PowerShell]::Create()
        $null=$updateState.Worker.AddScript({
            param($core,$mode,$info,$directory)
            . $core
            if ($mode -eq 'check') {return Get-TGFUpdateInfo}
            return Start-TGFUpdate -UpdateInfo $info -Directory $directory -Confirmed
        }).AddArgument($updateCore).AddArgument($mode).AddArgument($info).AddArgument($directory)
        $updateState.Handle=$updateState.Worker.BeginInvoke();$updateTimer.Start()
        $controls['StatusText'].Text=if($script:CurrentLang -eq 'en'){'Working… Click update again to cancel.'}else{'Vorgang läuft … Zum Abbrechen Update erneut anklicken.'}
    }
    $updateTimer.Add_Tick({
        if(!$updateState.Worker -or !$updateState.Handle.IsCompleted){return}
        $updateTimer.Stop();$mode=$updateState.Mode;$canceled=$updateState.Canceled
        try {
            $out=@($updateState.Worker.EndInvoke($updateState.Handle));if($updateState.Worker.HadErrors){throw $updateState.Worker.Streams.Error[0]};$r=$out[-1]
            if($canceled){$controls['StatusText'].Text=if($script:CurrentLang -eq 'en'){'Canceled.'}else{'Abgebrochen.'};return}
            if(!$r -or !$r.Success){throw $r.Error}
            if($mode -eq 'download'){
                $en=$script:CurrentLang -eq 'en'
                $controls['StatusText'].Text=if($en){'Verified new copy in '+$r.Path}else{'Neue Kopie geprüft in '+$r.Path}
                $prompt=if($en){"The verified copy is ready. This window and your original copy remain unchanged. Open the new folder?"}else{"Die geprüfte Kopie ist bereit. Dieses Fenster und der bisherige Ordner bleiben erhalten. Neuen Ordner öffnen?"}
                if([Windows.MessageBox]::Show($Window,($prompt+[Environment]::NewLine+$r.Executable),'TGF 5.0','YesNo','Question','No') -eq 'Yes'){
                    Start-Process -FilePath "$env:WINDIR\explorer.exe" -ArgumentList ('"'+$r.Path+'"') -WindowStyle Normal
                }
                return
            }
            $en=$script:CurrentLang -eq 'en'
            $state=switch($r.Status){'same' {if($en){'The Windows source matches this release.'}else{'Der Windows-Quellstand entspricht diesem Release.'}} 'different' {if($en){'The Windows source differs; the newer build is unknown.'}else{'Der Windows-Quellstand ist unterschiedlich; welcher Build neuer ist, ist unbekannt.'}} default {if($en){'Local build identity is unavailable.'}else{'Die lokale Build-Kennung fehlt.'}}}
            $question=$state+"`n`n"+$(if($en){'Download, verify and unpack this ZIP in a new folder? Nothing will run automatically.'}else{'Release-ZIP herunterladen, prüfen und in einem neuen Ordner entpacken? Es wird nichts automatisch gestartet.'})
            if([Windows.MessageBox]::Show($Window,$question,'TGF 5.0','YesNo','Question','No') -eq 'Yes'){
                Add-Type -AssemblyName System.Windows.Forms
                $dialog=[Windows.Forms.FolderBrowserDialog]::new()
                try {
                    $dialog.Description=if($en){'Choose a parent folder for a new copy of 5.0'}else{'Zielordner für eine neue Kopie von 5.0 wählen'}
                    if($dialog.ShowDialog() -eq 'OK'){$updateState.Info=$r;$updateState.NextDirectory=$dialog.SelectedPath}else{$controls['StatusText'].Text=if($en){'Canceled.'}else{'Abgebrochen.'}}
                } finally { $dialog.Dispose() }
            }else{$controls['StatusText'].Text=$state}
        }catch{$controls['StatusText'].Text=if($canceled){if($script:CurrentLang -eq 'en'){'Canceled.'}else{'Abgebrochen.'}}elseif($script:CurrentLang -eq 'en'){'Update failed: '+$_.Exception.Message}else{'Update fehlgeschlagen: '+$_.Exception.Message}}
        finally{$updateState.Worker.Dispose();$updateState.Worker=$null;$updateState.Handle=$null}
        if($updateState.NextDirectory){$directory=$updateState.NextDirectory;$updateState.NextDirectory=$null;& $updateStart 'download' $updateState.Info $directory}
    })
    $Window.Add_Closed({
        $updateTimer.Stop()
        if ($updateState.Worker) {
            $updateState.Canceled=$true
            try { $null=$updateState.Worker.BeginStop($null,$null) } catch { Write-Verbose $_ }
            $updateState.Worker.Dispose()
            $updateState.Worker=$null
        }
    })
    $controls['BtnCheckAppUpdate'].Add_Click({
        if($updateState.Worker){$updateState.Canceled=$true;try{$null=$updateState.Worker.BeginStop($null,$null)}catch{};return}
        try{& $updateStart 'check' $null ''}catch{$controls['StatusText'].Text=$_.Exception.Message}
    })

    # Helper function to apply profile with skipped tweaks notification
    function Invoke-ProfileWithSkippedInfo {
        param([string]$ProfileName, [string]$DisplayName)
        
        $controls['StatusText'].Text = "Wende $DisplayName an..."
        try {
            $definition = Get-TGFProfileDefinition $ProfileName
            $languageTag = if ($script:CurrentLang -eq 'en') { 'en' } else { 'de' }
            $description = if ($languageTag -eq 'de') { $definition.descriptionDE } else { $definition.description }
            $rows = @(Get-TGFPreview -ProfileName $ProfileName -Language $languageTag)
            $summary = ($rows | Group-Object Status | ForEach-Object { "$($_.Name) ($($_.Count))" }) -join ', '
            $lines = ($rows | Select-Object -First 12 | ForEach-Object { "• $($_.Name)" }) -join [Environment]::NewLine
            if ($rows.Count -gt 12) { $lines += [Environment]::NewLine + "… + $($rows.Count - 12)" }
            $question = if ($languageTag -eq 'de') { 'Profil anwenden?' } else { 'Apply profile?' }
            $message = @($description, '', $summary, $lines, '', $question) -join [Environment]::NewLine
            if ([System.Windows.MessageBox]::Show($message, $DisplayName, 'YesNo', 'Question', 'No') -ne 'Yes') {
                $controls['StatusText'].Text = 'Abgebrochen'
                return
            }
            # Use compatibility result if available
            $result = Invoke-TGFProfile -ProfileName $ProfileName -CreateRestorePoint:([bool]$script:Settings.createRestorePoints)
            
            if (-not $result) { throw "Profil lieferte kein Ergebnis" }
            $statusMsg = "$DisplayName : $($result.SuccessCount) erfolgreich, $($result.FailCount) fehlgeschlagen"
            if ($result.SkippedCount -gt 0) {
                $statusMsg += " - $($result.SkippedCount) übersprungen"
            }
            $controls['StatusText'].Text = $statusMsg
            Update-TweakCounters
            
            # Show skipped tweaks dialog if any were skipped
            if ($result.SkippedCount -gt 0) {
                $lang = $script:CurrentLang
                $title = if ($lang -eq "de") { "Übersprungene Tweaks" } else { "Skipped Tweaks" }
                $header = if ($lang -eq "de") {
                    "⚠️ $($result.SkippedCount) Tweaks wurden übersprungen`n(inkompatibel mit installierter Software)`n`n"
                } else {
                    "⚠️ $($result.SkippedCount) tweaks were skipped`n(incompatible with installed software)`n`n"
                }
                
                $skippedList = ""
                foreach ($skipped in $result.SkippedTweaks) {
                    $skippedList += "• $($skipped.Name)`n"
                    if ($skipped.Reasons) {
                        foreach ($reason in $skipped.Reasons) {
                            $skippedList += "   ↳ $reason`n"
                        }
                    }
                }
                
                $footer = if ($lang -eq "de") {
                    "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n💡 Diese Tweaks können manuell im Tweaks-Tab aktiviert werden, wenn du die Risiken verstehst."
                } else {
                    "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n💡 These tweaks can be manually enabled in the Tweaks tab if you understand the risks."
                }
                
                [System.Windows.MessageBox]::Show("$header$skippedList$footer", $title, "OK", "Warning")
            }
        } catch {
            $controls['StatusText'].Text = ((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_)
        }
    }
    
    # Profile buttons with status feedback and skipped tweaks notification (in Profile Manager sub-tab)
    if ($controls['BtnProfileSanft2']) { $controls['BtnProfileSanft2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "SanfterBoost" -DisplayName "Sanfter Boost" }) }
    if ($controls['BtnProfileGaming2']) { $controls['BtnProfileGaming2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "GamingLight" -DisplayName "Gaming Light" }) }
    if ($controls['BtnProfilePrivacy2']) { $controls['BtnProfilePrivacy2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "PrivacyLight" -DisplayName "Privacy Light" }) }
    if ($controls['BtnProfileHardPrivacy']) { $controls['BtnProfileHardPrivacy'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName 'PrivacyHardcore' -DisplayName 'Privacy Hardcore' }) }
    foreach ($name in 'Studio','Streaming','FileStudio','Precision') {
        $control = $Window.FindName("BtnProfile$name")
        $control.Tag = $name
        $control.Add_Click({
            $definition = Get-TGFProfileDefinition $this.Tag
            Invoke-ProfileWithSkippedInfo -ProfileName $definition.id -DisplayName $definition.nameDE
        })
    }
    if ($controls['BtnProfileAudio2']) { $controls['BtnProfileAudio2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "AudioProduction" -DisplayName "Audio Production" }) }
    if ($controls['BtnProfileLatency2']) { $controls['BtnProfileLatency2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "LowLatencyPro" -DisplayName "Low-Latency Pro" }) }
    if ($controls['BtnProfileDebloat2']) { $controls['BtnProfileDebloat2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "DebloatPro" -DisplayName "Debloat Pro" }) }
    if ($controls['BtnProfileWorkstation2']) { $controls['BtnProfileWorkstation2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "Workstation" -DisplayName "Workstation" }) }
    if ($controls['BtnProfileUltimate2']) { $controls['BtnProfileUltimate2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "Ultimate" -DisplayName "ULTIMATE" }) }
    
    # Rollback Button - Undo all applied tweaks from journal
    $controls['BtnRollbackAll'].Add_Click({
        $controls['StatusText'].Text = "Lade Rollback-Journal..."
        $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal-v51.jsonl"
        
        if (-not (Test-Path $journalPath)) {
            [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "Kein Journal gefunden. Es wurden noch keine Tweaks angewendet."), "Rollback", "OK", "Information")
            $controls['StatusText'].Text = "Kein Journal vorhanden"
            return
        }
        
        $result = [System.Windows.MessageBox]::Show(
            (ConvertTo-TGFClassicDialogText "Möchtest du alle angewendeten Tweaks rückgängig machen?`n`nGesicherte Registry-Werte werden wiederhergestellt. Andere Tweaks nutzen die Rücknahme aus dem Katalog, soweit vorhanden."),
            (ConvertTo-TGFClassicDialogText "Rollback bestätigen"),
            "YesNo",
            "Warning",
            "No"
        )
        
        if ($result -eq "Yes") {
            $controls['StatusText'].Text = "Führe Rollback aus..."
            try {
                $undoCount = 0
                $failCount = 0
                $cleanupWarnings = @()
                $catalog = Get-TGFTweakCatalog
                $ids = @(Get-TGFAppliedTweaks)
                [array]::Reverse($ids)
                foreach ($id in $ids) {
                    $tweak = $catalog | Where-Object { $_.Id -eq $id } | Select-Object -First 1
                    try {
                        if (-not $tweak) { throw "Tweak nicht gefunden: $id" }
                        $undoResult = Invoke-TGFUndo -Tweak $tweak
                        if (-not $undoResult.Success) { throw $undoResult.Error }
                        $line = Get-TGFRollbackCleanupLine -Id $id -Result $undoResult
                        if($line){$cleanupWarnings += $line}
                        $undoCount++
                    } catch {
                        $failCount++
                        Write-Warning "Fehler beim Undo von $id : $_"
                    }
                }
                Update-TweakCounters
                $controls['StatusText'].Text = (ConvertTo-TGFClassicDialogText '{0} Tweaks zurückgesetzt, {1} fehlgeschlagen') -f $undoCount,$failCount
                $icon = if ($failCount -or $cleanupWarnings.Count) { "Warning" } else { "Information" }
                $summary = (ConvertTo-TGFClassicDialogText "{0} Tweaks zurückgesetzt, {1} fehlgeschlagen. Details stehen im Log.") -f $undoCount,$failCount
                if($cleanupWarnings.Count){$summary += [Environment]::NewLine+[Environment]::NewLine+($cleanupWarnings -join [Environment]::NewLine)}
                [System.Windows.MessageBox]::Show($summary, (ConvertTo-TGFClassicDialogText "Rollback abgeschlossen"), "OK", $icon)
            } catch {
                $controls['StatusText'].Text = "Rollback Fehler: $_"
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler beim Rollback: {0}") -f $_), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
            }
        } else {
            $controls['StatusText'].Text = "Rollback abgebrochen"
        }
    })
    
    # Tweak List Buttons - Select All
    $controls['BtnSelectAll'].Add_Click({
        foreach ($item in $controls['TweakList'].Items) {
            $cb = Get-TweakCheckBox -item $item
            if ($cb -and $cb.IsEnabled -and $item.Visibility -eq "Visible") { $cb.IsChecked = $true }
        }
        $controls['StatusText'].Text = "Alle Tweaks ausgewählt"
    })
    
    # Tweak List Buttons - Deselect All
    $controls['BtnDeselectAll'].Add_Click({
        foreach ($item in $controls['TweakList'].Items) {
            $cb = Get-TweakCheckBox -item $item
            if ($cb) { $cb.IsChecked = $false }
        }
        $controls['StatusText'].Text = "Alle Tweaks abgewählt"
    })
    
    # Tweak List Buttons - Dry Run
    $controls['BtnDryRun'].Add_Click({
        $selectedTweaks = @()
        foreach ($item in $controls['TweakList'].Items) {
            $cb = Get-TweakCheckBox -item $item
            if ($cb -and $cb.IsChecked -and $cb.IsEnabled -and $item.Visibility -eq "Visible") {
                $selectedTweaks += $cb.Tag
            }
        }
        
        if (-not $selectedTweaks -or $selectedTweaks.Count -eq 0) {
            [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "Keine Tweaks ausgewählt!"), (ConvertTo-TGFClassicDialogText "Testlauf"), "OK", "Information")
            return
        }
        
        $controls['StatusText'].Text = "Testlauf für $($selectedTweaks.Count) Tweaks..."
        $catalog = Get-TGFTweakCatalog
        $dryRunResults = @()
        
        foreach ($tweakId in $selectedTweaks) {
            $tweak = $catalog | Where-Object { $_.Id -eq $tweakId } | Select-Object -First 1
            if ($tweak) {
                $name = if ($script:CurrentLang -eq "de" -and $tweak.NameDE) { $tweak.NameDE } else { $tweak.Name }
                $dryRunResults += "[$($tweak.Risk)] $name"
            }
        }
        
        $resultText = $dryRunResults -join "`n"
        [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Folgende Tweaks würden angewendet werden:`n`n{0}") -f $resultText), ((ConvertTo-TGFClassicDialogText "Testlauf - {0} Tweaks") -f $($selectedTweaks.Count)), "OK", "Information")
        $controls['StatusText'].Text = "Testlauf abgeschlossen"
    })
    
    # Tweak List Buttons - Apply Selected
    $controls['BtnApplySelected'].Add_Click({
        $selectedTweaks = @()
        foreach ($item in $controls['TweakList'].Items) {
            $cb = Get-TweakCheckBox -item $item
            if ($cb -and $cb.IsChecked -and $cb.IsEnabled -and $item.Visibility -eq "Visible") {
                $selectedTweaks += $cb.Tag
            }
        }
        
        if (-not $selectedTweaks -or $selectedTweaks.Count -eq 0) {
            [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "Keine Tweaks ausgewählt!"), (ConvertTo-TGFClassicDialogText "Anwenden"), "OK", "Information")
            return
        }
        
        if (-not $script:CompatibilityChecked -or -not $script:CompatibilityResult.Success) {
            $controls['StatusText'].Text = 'Zuerst die Kompatibilität prüfen.'
            return
        }
        $result = [System.Windows.MessageBox]::Show(
            ((ConvertTo-TGFClassicDialogText "Möchtest du {0} Tweaks anwenden?`n`nEs wird empfohlen, vorher einen Wiederherstellungspunkt zu erstellen.") -f $selectedTweaks.Count),
            (ConvertTo-TGFClassicDialogText "Tweaks anwenden"),
            "YesNo",
            "Question"
        )
        
        if ($result -eq "Yes") {
            $controls['StatusText'].Text = "Wende $($selectedTweaks.Count) Tweaks an..."
            $catalog = Get-TGFTweakCatalog
            try { Assert-TGFBatchTargets -Catalog $catalog -Ids $selectedTweaks }
            catch { $controls['StatusText'].Text = $_.Exception.Message; return }
            $successCount = 0
            $failCount = 0

            $TGFChangeSession = [guid]::NewGuid().ToString('N')
            foreach ($tweakId in $selectedTweaks) {
                $tweak = $catalog | Where-Object { $_.Id -eq $tweakId } | Select-Object -First 1
                try {
                    if (-not $tweak) { throw "Tweak nicht gefunden: $tweakId" }
                    $applyResult = Invoke-TGFApply -Tweak $tweak
                    if (-not $applyResult.Success) { throw $applyResult.Error }
                    $successCount++
                } catch {
                    $failCount++
                    Write-TGFLog -Level "Error" -Message "Failed: $tweakId - $_" -Component "GUI"
                }
            }
            
            $controls['StatusText'].Text = (ConvertTo-TGFClassicDialogText '{0} Tweaks angewendet, {1} fehlgeschlagen') -f $successCount,$failCount
            Update-TweakCounters
            $controls['AppliedCounter'].Text = "✓ $(@(Get-TGFAppliedTweaks).Count) Angewendet"
            if ($controls['CategoryList'].SelectedItem) {
                Update-TweakList -Category $controls['CategoryList'].SelectedItem.Tag
                Update-TGFVisibleSelection
            }
            
            if ($failCount -gt 0) {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "{0} Tweaks erfolgreich, {1} fehlgeschlagen.`n`nDetails im Log.") -f $successCount,$failCount), (ConvertTo-TGFClassicDialogText "Ergebnis"), "OK", "Warning")
            } else {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "{0} Tweaks erfolgreich angewendet!") -f $successCount), (ConvertTo-TGFClassicDialogText "Ergebnis"), "OK", "Information")
            }
        }
    })
    
    # About links
    $controls['BtnWebsite'].Add_Click({ Start-Process "https://thegeekfreaks.de" })
    $controls['BtnGitHub'].Add_Click({ Start-Process "https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0" })
    $controls['BtnDiscord'].Add_Click({ Start-Process "https://discord.gg/thegeekfreaks" })
    $controls['BtnBugReport'].Add_Click({ Start-Process "https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new" })
    $controls['BtnDonate'].Add_Click({ Start-Process "https://paypal.me/thegeekfreaks" })
    
    # Footer quick buttons
    if ($controls['BtnFooterBugReport']) {
        $controls['BtnFooterBugReport'].Add_Click({ Start-Process "https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/issues/new" })
    }
    if ($controls['BtnFooterDonate']) {
        $controls['BtnFooterDonate'].Add_Click({ Start-Process "https://paypal.me/thegeekfreaks" })
    }
    
    # News Tab buttons
    $controls['BtnOpenDiscord'].Add_Click({ Start-Process "https://discord.com/channels/397127284114325504/662755762862424084" })
    $controls['BtnRefreshNews'].Add_Click({
        $controls['StatusText'].Text = "Lade neueste News..."
        $controls['BtnRefreshNews'].IsEnabled = $false
        
        # Direct API call via Dispatcher (no background job issues)
        $Window.Dispatcher.BeginInvoke([Action]{
            try {
                $url = "https://tp5.tgfsense.work/news"
                $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
                $newsResponse = $response.Content | ConvertFrom-Json
                $newsItems = if ($newsResponse.items) { $newsResponse.items } else { $newsResponse }
                
                if ($newsItems -and $controls['NewsContainer']) {
                    $controls['NewsContainer'].Children.Clear()
                    $isDE = $script:CurrentLang -eq "de"
                    
                    foreach ($item in ($newsItems | Select-Object -First 10)) {
                        $card = New-Object System.Windows.Controls.Border
                        $card.Background = $script:BrushConverter.ConvertFromString("#1e1e1e")
                        $card.CornerRadius = New-Object System.Windows.CornerRadius(8)
                        $card.Padding = New-Object System.Windows.Thickness(15)
                        $card.Margin = New-Object System.Windows.Thickness(0,0,0,10)
                        
                        $badgeColor = switch ($item.type) {
                            "RELEASE" { if ($script:IsDarkMode) { "#FF893E" } else { "#A44300" } }
                            "UPDATE" { "#3b82f6" }
                            "FEATURE" { "#22c55e" }
                            "INFO" { "#8b5cf6" }
                            "WARNING" { "#f59e0b" }
                            default { "#9333ea" }
                        }
                        $card.BorderBrush = $script:BrushConverter.ConvertFromString($badgeColor)
                        $card.BorderThickness = New-Object System.Windows.Thickness(0,0,0,3)
                        
                        $stack = New-Object System.Windows.Controls.StackPanel
                        
                        $titleText = if ($isDE -and $item.titleDE) { $item.titleDE } elseif ($item.title) { $item.title } else { "News" }
                        $iconText = if ($item.icon) { "$($item.icon) " } else { "" }
                        $title = New-Object System.Windows.Controls.TextBlock
                        $title.Text = "$iconText$titleText"
                        $title.Foreground = $script:BrushConverter.ConvertFromString($badgeColor)
                        $title.FontWeight = "Bold"
                        $title.FontSize = 16
                        $stack.Children.Add($title)
                        
                        $date = New-Object System.Windows.Controls.TextBlock
                        $date.Text = $item.date
                        $date.Foreground = $script:BrushConverter.ConvertFromString("#6b7280")
                        $date.FontSize = 11
                        $date.Margin = New-Object System.Windows.Thickness(0,5,0,0)
                        $stack.Children.Add($date)
                        
                        $contentText = if ($isDE -and $item.content) { $item.content } elseif ($item.contentEN) { $item.contentEN } else { $item.content }
                        $desc = New-Object System.Windows.Controls.TextBlock
                        $desc.Text = $contentText
                        $desc.Foreground = $script:BrushConverter.ConvertFromString("#d1d5db")
                        $desc.TextWrapping = "Wrap"
                        $desc.Margin = New-Object System.Windows.Thickness(0,8,0,0)
                        $stack.Children.Add($desc)
                        
                        $card.Child = $stack
                        $controls['NewsContainer'].Children.Add($card)
                    }
                    $controls['StatusText'].Text = "$($newsItems.Count) News geladen (API)"
                }
            } catch {
                $controls['StatusText'].Text = "News: Offline - $_"
            }
            $controls['BtnRefreshNews'].IsEnabled = $true
        })
    })
    
    # Language Selector - Real-time switching
    $controls['LanguageSelector'].Add_SelectionChanged({
        $selected = $controls['LanguageSelector'].SelectedItem
        if ($selected) {
            $newLang = $selected.Tag
            $script:Settings.language=$newLang
            if ($newLang -ne $script:CurrentLang) {
                $script:CurrentLang = $newLang
                $Window.FindName('BtnPluginArchive').Content=if($newLang -eq 'en'){'Import ZIP'}else{'ZIP importieren'}
                $controls['PluginCategoryFilter'].Items[0].Content=if($newLang -eq 'en'){'All categories'}else{'Alle Kategorien'}
                $controls['PluginSortOrder'].Items[1].Content=if($newLang -eq 'en'){'Category'}else{'Kategorie'}
                $Window.FindName('BtnDashboardAwards').Content=if($newLang -eq 'en'){'Achievements'}else{'Auszeichnungen'}
                $Window.FindName('BtnDashboardShare').Content=if($newLang -eq 'en'){'Copy comparison'}else{'Vergleich kopieren'}
                $Window.FindName('CompareHeading').Text=if($newLang -eq 'en'){'Performance comparison'}else{'Leistungsvergleich'}
                $Window.FindName('CompareBeforeLabel').Text=if($newLang -eq 'en'){'Before'}else{'Vorher'}
                $Window.FindName('CompareAfterLabel').Text=if($newLang -eq 'en'){'After'}else{'Nachher'}
                if ('TgfLanguage' -as [type]) { [TgfLanguage]::Override([string]$newLang) }
                
                if ($newLang -eq "de") {
                    # German UI
                    $controls['StatusText'].Text = "Sprache: Deutsch"
                    $Window.FindName('TabDashboard').Header = "📊 Übersicht"
                    $Window.FindName('TabTweaks').Header = "🔧 Tweaks"
                    $Window.FindName('TabProfileManager').Header = "💼 Profil Manager"
                    $Window.FindName('TabPlugins').Header = "🔌 Plugins"
                    $Window.FindName('TabNews').Header = "📰 Neuigkeiten"
                    $Window.FindName('TabTools').Header = "🛠️ Tools"
                    $Window.FindName('TabBenchmark').Header = "📊 Benchmarks"
                    $Window.FindName('TabHardcore').Header = "☢️ Hardcore"
                    $Window.FindName('TabAbout').Header = "ℹ️ Über"
                    # Profile Manager Tab DE
                    if ($controls['BtnExportCurrentProfile']) { $controls['BtnExportCurrentProfile'].Content = "📤 Aktuelles exportieren" }
                    if ($controls['BtnImportProfile']) { $controls['BtnImportProfile'].Content = "📥 Profil importieren" }
                    if ($controls['BtnCreateNewProfile']) { $controls['BtnCreateNewProfile'].Content = "Als Profil speichern" }
                    if ($controls['BtnRollbackAll']) { $controls['BtnRollbackAll'].Content = "↩️ Alle Tweaks zurücknehmen" }
                    # Hardcore Tab DE
                    if ($controls['BtnScanTopology']) { $controls['BtnScanTopology'].Content = "🔍 CPU-Topologie scannen" }
                    if ($controls['BtnApplyAffinity']) { $controls['BtnApplyAffinity'].Content = "Interrupt-Zuordnung einzeln prüfen" }
                    if ($controls['BtnDPCLatencyCheck']) { $controls['BtnDPCLatencyCheck'].Content = "🔬 Sleep-Jitter messen" }
                    if ($controls['BtnScanMSIX']) { $controls['BtnScanMSIX'].Content = "🔍 Geräte scannen" }
                    if ($controls['BtnEnableAllMSI']) { $controls['BtnEnableAllMSI'].Content = "MSI für ein Gerät prüfen" }
                    if ($controls['BtnGenerateHardcoreReport']) { $controls['BtnGenerateHardcoreReport'].Content = "📊 Vollständigen Report erstellen" }
                    if ($controls['BtnExportHardcoreReport']) { $controls['BtnExportHardcoreReport'].Content = "💾 Report exportieren" }
                    if ($controls['BtnApplyAllHardcore']) { $controls['BtnApplyAllHardcore'].Content = "Experimentelle Tweaks prüfen" }
                    $controls['BtnQuickGaming'].Content = "🎮 Gaming Boost"
                    $controls['BtnQuickPrivacy'].Content = "🔒 Datenschutz Fix"
                    $controls['BtnQuickDebloat'].Content = "🧹 Schnell-Debloat"
                    $controls['BtnCreateBackup'].Content = "💾 Backup erstellen"
                    $controls['BtnRestorePoint'].Content = "📍 Wiederherstellungspunkt"
                    $controls['BtnStartWizard'].Content = "🧙 Easy Wizard"
                    $controls['BtnSelectAll'].Content = "Alle auswählen"
                    $controls['BtnDeselectAll'].Content = "Alle abwählen"
                    $controls['BtnDryRun'].Content = "🔍 Testlauf"
                    $controls['BtnApplySelected'].Content = "✓ Ausgewählte anwenden"
                    $controls['BtnRefreshPlugins'].Content = "🔄 Aktualisieren"
        $controls['BtnBrowseStore'].Content = "🛒 Lokaler Plugin-Katalog"
                    $controls['BtnCheckUpdates'].Content = "📥 Updates prüfen"
                    $controls['BtnCreatePlugin'].Content = "➕ Plugin erstellen"
                    $controls['BtnRefreshNews'].Content = "🔄 Aktualisieren"
                    $controls['BtnOpenDiscord'].Content = "💬 Discord öffnen"
                    # Smart Optimization DE
                    if ($controls['SmartOptTitle']) { $controls['SmartOptTitle'].Text = "🥋 System-Spezifische Optimierung" }
                    if ($controls['SmartOptDesc']) { $controls['SmartOptDesc'].Text = "Prüft die installierte Software. Wendet Sanfter Boost an und aktiviert bei erkannten Spielen den Spielmodus." }
                    if ($controls['SmartOptTag1']) { $controls['SmartOptTag1'].Text = "Systemcheck" }
                    if ($controls['SmartOptTag2']) { $controls['SmartOptTag2'].Text = "Kompatibilitätsprüfung" }
                    if ($controls['SmartOptTag3']) { $controls['SmartOptTag3'].Text = "Registry-Sicherung" }
                } else {
                    # English UI
                    $controls['StatusText'].Text = "Language: English"
                    $Window.FindName('TabDashboard').Header = "📊 Dashboard"
                    $Window.FindName('TabTweaks').Header = "🔧 Tweaks"
                    $Window.FindName('TabProfileManager').Header = "💼 Profile Manager"
                    $Window.FindName('TabPlugins').Header = "🔌 Plugins"
                    $Window.FindName('TabNews').Header = "📰 News"
                    $Window.FindName('TabTools').Header = "🛠️ Tools"
                    $Window.FindName('TabBenchmark').Header = "📊 Benchmarks"
                    $Window.FindName('TabHardcore').Header = "☢️ Hardcore"
                    $Window.FindName('TabAbout').Header = "ℹ️ About"
                    # Profile Manager Tab EN
                    if ($controls['BtnExportCurrentProfile']) { $controls['BtnExportCurrentProfile'].Content = "📤 Export current" }
                    if ($controls['BtnImportProfile']) { $controls['BtnImportProfile'].Content = "📥 Import profile" }
                    if ($controls['BtnCreateNewProfile']) { $controls['BtnCreateNewProfile'].Content = "Save selection as profile" }
                    if ($controls['BtnRollbackAll']) { $controls['BtnRollbackAll'].Content = "↩️ Undo all tweaks" }
                    # Hardcore Tab EN
                    if ($controls['BtnScanTopology']) { $controls['BtnScanTopology'].Content = "🔍 Scan CPU Topology" }
                    if ($controls['BtnApplyAffinity']) { $controls['BtnApplyAffinity'].Content = "Review interrupt assignment" }
                    if ($controls['BtnDPCLatencyCheck']) { $controls['BtnDPCLatencyCheck'].Content = "🔬 Measure sleep jitter" }
                    if ($controls['BtnScanMSIX']) { $controls['BtnScanMSIX'].Content = "🔍 Scan Devices" }
                    if ($controls['BtnEnableAllMSI']) { $controls['BtnEnableAllMSI'].Content = "Review MSI for one device" }
                    if ($controls['BtnGenerateHardcoreReport']) { $controls['BtnGenerateHardcoreReport'].Content = "📊 Generate Full Report" }
                    if ($controls['BtnExportHardcoreReport']) { $controls['BtnExportHardcoreReport'].Content = "💾 Export Report" }
                    if ($controls['BtnApplyAllHardcore']) { $controls['BtnApplyAllHardcore'].Content = "Review experimental tweaks" }
                    $controls['BtnQuickGaming'].Content = "🎮 Gaming Boost"
                    $controls['BtnQuickPrivacy'].Content = "🔒 Privacy Fix"
                    $controls['BtnQuickDebloat'].Content = "🧹 Quick Debloat"
                    $controls['BtnCreateBackup'].Content = "💾 Create Backup"
                    $controls['BtnRestorePoint'].Content = "📍 Restore Point"
                    $controls['BtnStartWizard'].Content = "🧙 Easy Wizard"
                    $controls['BtnSelectAll'].Content = "Select All"
                    $controls['BtnDeselectAll'].Content = "Deselect All"
                    $controls['BtnDryRun'].Content = "🔍 Dry Run"
                    $controls['BtnApplySelected'].Content = "✓ Apply Selected"
                    $controls['BtnRefreshPlugins'].Content = "🔄 Refresh"
        $controls['BtnBrowseStore'].Content = "🛒 Local plugin catalog"
                    $controls['BtnCheckUpdates'].Content = "📥 Check Updates"
                    $controls['BtnCreatePlugin'].Content = "➕ Create Plugin"
                    $controls['BtnRefreshNews'].Content = "🔄 Refresh"
                    $controls['BtnOpenDiscord'].Content = "💬 Open Discord"
                    # Smart Optimization EN
                    if ($controls['SmartOptTitle']) { $controls['SmartOptTitle'].Text = "🥋 System-Specific Optimization" }
                    if ($controls['SmartOptDesc']) { $controls['SmartOptDesc'].Text = "Checks software compatibility and applies Gentle Boost with Game Mode when games are detected." }
                    if ($controls['SmartOptTag1']) { $controls['SmartOptTag1'].Text = "System check" }
                    if ($controls['SmartOptTag2']) { $controls['SmartOptTag2'].Text = "Compatibility check" }
                    if ($controls['SmartOptTag3']) { $controls['SmartOptTag3'].Text = "Registry backup" }
                }
                
                # Reload categories and tweaks with new language
                Get-TGFCategories
            }
        }
    })
    
    # Populate every language-dependent caption on first open, too.
    if($Language -eq 'en'){
        $script:CurrentLang='de'
        $controls['LanguageSelector'].RaiseEvent([System.Windows.Controls.SelectionChangedEventArgs]::new(
            [System.Windows.Controls.Primitives.Selector]::SelectionChangedEvent, [object[]]@(), [object[]]@($controls['LanguageSelector'].SelectedItem)))
    }

    # Cancel between phases so the active benchmark can clean up its workers and files.
    $controls['BtnBenchmarkCancel'].Add_Click({
        if ($script:BenchSyncHash -and -not $script:BenchSyncHash.Done) {
            $script:BenchSyncHash.CancelRequested = $true
            $controls['BtnBenchmarkCancel'].IsEnabled = $false
            $controls['StatusText'].Text = 'Abbruch nach dem laufenden Test…'
        }
    })

    function Update-TGFDashboardComparison {
        param($Comparison)
        $card=$Window.FindName('ComparisonWidget')
        $copy=$Window.FindName('BtnDashboardShare')
        $card.Visibility='Collapsed'
        $copy.IsEnabled=$false
        try {
            if (!$PSBoundParameters.ContainsKey('Comparison')) {
                if (-not (Get-Command Compare-TGFBenchmarks -ErrorAction SilentlyContinue)) { . (Join-Path $script:ModuleRoot 'core\BenchmarkEngine.ps1') }
                $comparison=Compare-TGFBenchmarks
            }
            if(-not $comparison.Success){throw 'No comparable benchmark pair.'}
            $Window.FindName('CompareBeforeScore').Text=[string]$comparison.Before.TotalScore
            $Window.FindName('CompareAfterScore').Text=[string]$comparison.After.TotalScore
            $Window.FindName('CompareImprovement').Text=('{0:+0.00;-0.00;0.00}%' -f $comparison.PercentChange.Total)
            $card.Visibility='Visible'
            $copy.IsEnabled=$true
            return $comparison
        }catch{
            $Window.FindName('CompareBeforeScore').Text='---';$Window.FindName('CompareAfterScore').Text='---';$Window.FindName('CompareImprovement').Text='---'
            return $null
        }
    }
    function Show-TGFBenchmarkResult {
        param($Result)
        if ($Result.SchemaVersion -ne 5) { return }
        $script:LastBenchmarkResult = $Result
        foreach ($part in 'CPU','GPU','Disk','RAM','Latency') {
            $value = $Result.Scores.$part
            $controls["Bench$part"].Text = if ($null -eq $value) { '–' } else { [string]$value }
            $controls["Bench$part"].ToolTip = if ($null -eq $value) { $Result.Details.$part.Error } else { $Result.Details.$part.Method }
        }
        $controls['DashScoreType'].Text = if ($Result.Type -eq 'Before') { 'Vorher' } else { 'Nachher' }
        $summary = if ($Result.Incomplete) { "Teilwert $($Result.TotalScore) · fehlt: $($Result.MissingComponents -join ', ')" } else { "Gesamtwert $($Result.TotalScore)" }
        $score = if ($Result.Incomplete) { '–' } else { [string]$Result.TotalScore }
        $controls['BenchTotal'].Text = $score
        $controls['DashLastScore'].Text = $score
        $controls['BenchRunningIcon'].Text = if ($Result.Incomplete) { '!' } else { '✓' }
        $color = if ($Result.Incomplete) { '#facc15' } else { '#4ade80' }
        $controls['DashBenchStatus'].Foreground = $script:BrushConverter.ConvertFromString($color)
        $controls['BenchRunningText'].Foreground = $controls['DashBenchStatus'].Foreground
        $controls['BenchRunningText'].Text = $summary
        $controls['DashBenchStatus'].Text = if ($Result.Incomplete) { 'Unvollständig' } else { 'Fertig' }
        $controls['DashBenchCurrent'].Text = $summary
        $controls['StatusText'].Text = $summary
        $controls['BenchmarkProgress'].Value = 100
        $null=Update-TGFDashboardComparison
    }

    function Start-TGFGuiBenchmark {
        param([string]$Kind)
        if ($script:BenchPowerShell) { return }
        $controls['BenchRunningIndicator'].Visibility = 'Visible'
        $controls['BenchRunningIcon'].Text = '⏳'
        $controls['BenchRunningText'].Text = 'Benchmark startet…'
        $controls['BenchmarkProgress'].Value = 0
        $controls['DashBenchStatus'].Text = 'Läuft'
        $controls['BtnSeries'].IsEnabled = $false
        $controls['BtnBenchmarkBefore'].IsEnabled = $false
        $controls['BtnBenchmarkAfter'].IsEnabled = $false
        $controls['BtnBenchmarkCancel'].IsEnabled = $true
        $controls['BtnBenchmarkCancel'].Visibility = 'Visible'
        $script:BenchSyncHash = [hashtable]::Synchronized(@{ Phase = 'CPU'; Percent = 0; Done = $false; CancelRequested = $false })
        $script:BenchPowerShell = [PowerShell]::Create()
        $null = $script:BenchPowerShell.AddScript({
            param($enginePath, $kind, $sync)
            $ErrorActionPreference = 'Stop'
            . $enginePath
            $progress = {
                param($Phase, $Percent)
                $sync.Phase = $Phase
                $sync.Percent = $Percent
            }
            $sync.Result = Start-TGFBenchmark -Type $kind -ProgressCallback $progress -CancelState $sync
        }).AddArgument((Join-Path $script:ModuleRoot 'core\BenchmarkEngine.ps1')).AddArgument($Kind).AddArgument($script:BenchSyncHash)
        $script:BenchHandle = $script:BenchPowerShell.BeginInvoke()
        $script:BenchTimer = New-Object Windows.Threading.DispatcherTimer
        $script:BenchTimer.Interval = [TimeSpan]::FromMilliseconds(150)
        $script:BenchTimer.Add_Tick({
            $sync = $script:BenchSyncHash
            $controls['BenchmarkProgress'].Value = $sync.Percent
            $controls['DashBenchCurrent'].Text = $sync.Phase
            $controls['BenchRunningText'].Text = $sync.Phase
            if (-not $script:BenchHandle.IsCompleted) { return }
            $script:BenchTimer.Stop()
            try {
                $null = $script:BenchPowerShell.EndInvoke($script:BenchHandle)
                if (-not $sync.Result) { throw 'Keine Messdaten erhalten.' }
                Show-TGFBenchmarkResult $sync.Result
            } catch {
                $msg = if ($sync.CancelRequested) { 'Benchmark abgebrochen.' } else { "Benchmark-Fehler: $_" }
                $controls['StatusText'].Text = $msg
                $controls['BenchRunningText'].Text = $msg
                $controls['BenchRunningIcon'].Text = '!'
                $controls['DashBenchStatus'].Text = 'Gestoppt'
            } finally {
                $sync.Done = $true
                $script:BenchPowerShell.Dispose()
                $script:BenchPowerShell = $null
                $controls['BtnBenchmarkCancel'].Visibility = 'Collapsed'
                $controls['BtnSeries'].IsEnabled = $true
                $controls['BtnBenchmarkBefore'].IsEnabled = $true
                $controls['BtnBenchmarkAfter'].IsEnabled = $true
            }
        })
        $script:BenchTimer.Start()
    }
    $controls['BtnSeries'].Add_Click({
        try { . (Join-Path $script:GUIRoot 'BenchmarkView.ps1'); Show-TGFBenchmarkView -Owner $Window; Get-TGFLastBenchmarkResult }
        catch { $controls['StatusText'].Text = "Benchmark: $_" }
    })
    $controls['BtnFrames'].Add_Click({
        try { . (Join-Path $script:GUIRoot 'FrameView.ps1'); Show-TGFFrameView -Owner $Window }
        catch { $controls['StatusText'].Text = "Spielanalyse: $_" }
    })
    $controls['BtnSystemScan'].Add_Click({
        try { . (Join-Path $script:GUIRoot 'DiagnosticsView.ps1'); Show-TGFDiagnosticsView -Owner $Window }
        catch { $controls['StatusText'].Text = "Diagnose: $_" }
    })
    $controls['BtnBenchmarkBefore'].Add_Click({ Start-TGFGuiBenchmark 'Before' })
    $controls['BtnBenchmarkAfter'].Add_Click({ Start-TGFGuiBenchmark 'After' })

    $controls['BtnBenchmarkCompare'].Add_Click({
        try {
            if (-not (Get-Command Compare-TGFBenchmarks -EA SilentlyContinue)) {
                . "$script:ModuleRoot\core\BenchmarkEngine.ps1"
            }
            $comparison = Compare-TGFBenchmarks
            $null=Update-TGFDashboardComparison -Comparison $comparison
            if (-not $comparison.Success) {
                [System.Windows.MessageBox]::Show($comparison.Message, (ConvertTo-TGFClassicDialogText "Vergleich"), "OK", "Warning")
                return
            }
            
            $msg = "=== BENCHMARK VERGLEICH ===`n`n"
            $msg += "CPU:     $($comparison.Before.Scores.CPU) → $($comparison.After.Scores.CPU) ($($comparison.PercentChange.CPU)%)`n"
            $msg += "GPU:     $($comparison.Before.Scores.GPU) → $($comparison.After.Scores.GPU) ($($comparison.PercentChange.GPU)%)`n"
            $msg += "Disk:    $($comparison.Before.Scores.Disk) → $($comparison.After.Scores.Disk) ($($comparison.PercentChange.Disk)%)`n"
            $msg += "RAM:     $($comparison.Before.Scores.RAM) → $($comparison.After.Scores.RAM) ($($comparison.PercentChange.RAM)%)`n"
            $msg += "Latency: $($comparison.Before.Scores.Latency) → $($comparison.After.Scores.Latency) ($($comparison.PercentChange.Latency)%)`n`n"
            $msg += "TOTAL:   $($comparison.Before.TotalScore) → $($comparison.After.TotalScore)`n"
            $msg += "Differenz: $($comparison.Improvements.Total) Punkte ($($comparison.PercentChange.Total)%)"
            
            if ($comparison.Warnings) { $msg += [Environment]::NewLine + ($comparison.Warnings -join ' ') }
            [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicDialogText "Benchmark Vergleich"), "OK", "Information")
            $controls['StatusText'].Text = "Differenz: $($comparison.PercentChange.Total)%"
        } catch {
            [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicDialogText "Vergleich Fehler"), "OK", "Error")
        }
    })
    
    # The Hub opens only on an explicit click; Classic never uploads or loads leaderboards.
    $hubLauncher = Join-Path (Split-Path -Parent $script:ModuleRoot) 'TGF5.exe'
    foreach ($pair in @(@('BtnHubSystem','system'), @('BtnHubDns','dns'), @('BtnHubProfile','profile'))) {
        $button = $controls[$pair[0]]
        $button.Tag = $pair[1]
        $button.Add_Click({
            $hub = [string]$this.Tag
            if ($hub -notin @('system','dns','profile')) { return }
            try {
                if (-not (Test-Path -LiteralPath $hubLauncher -PathType Leaf)) { throw 'TGF5.exe nicht gefunden.' }
                Start-Process -FilePath $hubLauncher -ArgumentList @('-Hub', $hub) -WindowStyle Hidden -ErrorAction Stop
            } catch {
                $controls['StatusText'].Text = "Hub konnte nicht geöffnet werden: $($_.Exception.Message)"
            }
        }.GetNewClosure())
    }
    # Apply Theme Function
    function Set-TGFTheme {
        param([bool]$IsDark)
        
        $converter = [System.Windows.Media.BrushConverter]::new()
        
        $bgMain = $converter.ConvertFromString($(if ($IsDark) { "#131218" } else { "#f0f0f0" }))
        $bgCard = $converter.ConvertFromString($(if ($IsDark) { "#201F29" } else { "#ffffff" }))
        $fgMain = $converter.ConvertFromString($(if ($IsDark) { "#FAF9FF" } else { "#1a1a1a" }))
        $fgMuted = $converter.ConvertFromString($(if ($IsDark) { "#CDCBD8" } else { "#4b5563" }))
        
        # Main window background
        $Window.Background = $bgMain

        # Update all borders/cards recursively
        function Update-Children {
            param($element)
            if ($element -is [System.Windows.Controls.Border]) {
                if ($element.Background) {
                    $currentBg = $element.Background.ToString()
                    if ($currentBg -match "#1a1a1a|#242424|#0d0d0d") {
                        $element.Background = $bgCard
                    }
                }
            }
            if ($element -is [System.Windows.Controls.TextBlock]) {
                $currentFg = $element.Foreground.ToString()
                if ($currentFg -match "#e5e7eb|White|#ffffff") {
                    $element.Foreground = $fgMain
                } elseif ($currentFg -match "#9ca3af|#6b7280") {
                    $element.Foreground = $fgMuted
                }
            }
            if ($element.Children) {
                foreach ($child in $element.Children) {
                    Update-Children $child
                }
            }
            if ($element.Child) {
                Update-Children $element.Child
            }
            if ($element.Content -and $element.Content -isnot [string]) {
                Update-Children $element.Content
            }
        }
        
        # Note: Full theme switching requires app restart for complete effect
        # Save to settings
        $script:Settings.theme = if ($IsDark) { "dark" } else { "light" }
        Save-TGFSettings -Settings $script:Settings
    }
    
    # Theme Toggle Button
    $controls['ThemeToggle'].Add_Click({
        $script:IsDarkMode = -not $script:IsDarkMode
        
        # Save theme preference
        $script:Settings.theme = if ($script:IsDarkMode) { "dark" } else { "light" }
        Save-TGFSettings -Settings $script:Settings
        
        if ($script:IsDarkMode) {
            $controls['ThemeToggle'].Content = "🌙"
            $controls['StatusText'].Text = "Dark Mode - Neustart für vollständige Änderung"
        } else {
            $controls['ThemeToggle'].Content = "☀️"
            $controls['StatusText'].Text = "Light Mode - Neustart für vollständige Änderung"
        }
        
        # Show restart prompt
        $restartMsg = if ($script:CurrentLang -eq "de") {
            "Theme wurde gespeichert. Programm neu starten für vollständige Änderung?"
        } else {
            "Theme saved. Restart program for full change?"
        }
        $result = [System.Windows.MessageBox]::Show($restartMsg, "Theme", "YesNo", "Question")
        if ($result -eq "Yes") {
            $Window.Close()
        }
    })
    
    # Help Button - Show comprehensive help dialog
    if ($controls['HelpBtn']) {
        $controls['HelpBtn'].Add_Click({
            $isDE = $script:Settings.language -eq "de"
            
            $helpTitle = if ($isDE) { "❓ TGF Tuning Pack 5.0 - Hilfe" } else { "❓ TGF Tuning Pack 5.0 - Help" }
            $helpContent = if ($isDE) {
@"
═══════════════════════════════════════════════════════════════
  TGF TUNING PACK 5.0 - FUNKTIONSÜBERSICHT
═══════════════════════════════════════════════════════════════

📊 DASHBOARD
  • Systemübersicht mit CPU, GPU, RAM
  • Quick Actions für schnelle Optimierungen
  • Letzte Änderungen und Status

🔧 TWEAKS
  • Über 400 Optimierungen in Kategorien
  • Suchfunktion zum Finden von Tweaks
  • Dry-Run zum Testen ohne Änderungen
  • Risiko-Anzeige (Grün/Gelb/Rot)

📁 PROFILE
  • Vordefinierte Tweak-Sets
  • Gaming, Privacy, Debloat, Workstation
  • ULTIMATE für maximale Performance (Vorsicht!)

🔌 PLUGINS
  • Community-erstellte Erweiterungen
  • Plugin Store für neue Features
  • Eigene Plugins erstellen

🛠️ TOOLS
  • Apps: Software per WinGet/Chocolatey
  • DNS: DNS-Server ändern und testen
  • Tasks: Windows-Aufgaben verwalten
  • Firewall: Regeln erstellen/bearbeiten
  • Power Plans: Energiesparpläne
  • NIC Tuner: Netzwerkkarten optimieren

📊 BENCHMARKS
  • Vorher/Nachher Vergleich
  • CPU-Benchmark
  • Netzwerk-Benchmark
  • Leaderboard mit anderen Usern

☢️ HARDCORE
  • CPU-Topologie Scanner (CCDs, P/E-Cores)
  • Interrupt Affinity Empfehlungen
  • Sleep scheduling jitter check
  • PCI-Interrupts prüfen und einzelne MSI-Vorgaben verwalten
  • ⚠️ NUR FÜR EXPERTEN!

⚙️ EINSTELLUNGEN
  • Sprache (Deutsch/English)
  • Theme (Dark/Light)
  • Auto-Updates
  • Debug-Modus

═══════════════════════════════════════════════════════════════
  TIPPS
═══════════════════════════════════════════════════════════════

✅ IMMER vor Tweaks: Backup/Wiederherstellungspunkt!
✅ Bei Problemen: Windows im abgesicherten Modus starten
✅ Dry-Run nutzen um Änderungen zu testen
✅ Grüne Tweaks sind sicher, Rote = Risiko

📞 SUPPORT: Discord: discord.gg/thegeekfreaks
🌐 WEBSITE: thegeekfreaks.de
"@
            } else {
@"
═══════════════════════════════════════════════════════════════
  TGF TUNING PACK 5.0 - FUNCTION OVERVIEW
═══════════════════════════════════════════════════════════════

📊 DASHBOARD
  • System overview with CPU, GPU, RAM
  • Quick Actions for fast optimizations
  • Recent changes and status

🔧 TWEAKS
  • Over 400 optimizations in categories
  • Search function to find tweaks
  • Dry-Run to test without changes
  • Risk indicator (Green/Yellow/Red)

📁 PROFILES
  • Predefined tweak sets
  • Gaming, Privacy, Debloat, Workstation
  • ULTIMATE for maximum performance (Caution!)

🔌 PLUGINS
  • Community-created extensions
  • Plugin Store for new features
  • Create your own plugins

🛠️ TOOLS
  • Apps: Software via WinGet/Chocolatey
  • DNS: Change and test DNS servers
  • Tasks: Manage Windows tasks
  • Firewall: Create/edit rules
  • Power Plans: Energy plans
  • NIC Tuner: Optimize network cards

📊 BENCHMARKS
  • Before/After comparison
  • CPU Benchmark
  • Network Benchmark
  • Leaderboard with other users

☢️ HARDCORE
  • CPU Topology Scanner (CCDs, P/E-Cores)
  • Interrupt Affinity Recommendations
  • Sleep scheduling jitter check
  • PCI interrupt capabilities and per-device MSI settings
  • ⚠️ EXPERTS ONLY!

⚙️ SETTINGS
  • Language (Deutsch/English)
  • Theme (Dark/Light)
  • Auto-Updates
  • Debug Mode

═══════════════════════════════════════════════════════════════
  TIPS
═══════════════════════════════════════════════════════════════

✅ ALWAYS before tweaks: Backup/Restore Point!
✅ If problems: Start Windows in Safe Mode
✅ Use Dry-Run to test changes
✅ Green tweaks are safe, Red = Risk

📞 SUPPORT: Discord: discord.gg/thegeekfreaks
🌐 WEBSITE: thegeekfreaks.de
"@
            }
            
            [System.Windows.MessageBox]::Show($helpContent, $helpTitle, "OK", "Information")
        })
    }
    
    # Settings Button - Full Dialog
    $controls['SettingsBtn'].Add_Click({
        $settingsXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="TGF5 Einstellungen" Height="500" Width="450"
        WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
        Background="$($script:theme.SecondaryBg)">
    <Grid Margin="20">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        
        <TextBlock Grid.Row="0" Text="⚙️ Einstellungen" FontSize="24" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)" Margin="0,0,0,20"/>
        
        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
            <StackPanel>
                <!-- Language -->
                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                    <StackPanel>
                        <TextBlock Text="🌐 Sprache" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,0,0,10"/>
                        <ComboBox x:Name="SettingsLang" Width="200" HorizontalAlignment="Left">
                            <ComboBoxItem Content="Deutsch" Tag="de"/>
                            <ComboBoxItem Content="English" Tag="en"/>
                        </ComboBox>
                    </StackPanel>
                </Border>
                
                <!-- Theme -->
                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                    <StackPanel>
                        <TextBlock Text="🎨 Theme" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,0,0,10"/>
                        <ComboBox x:Name="SettingsTheme" Width="200" HorizontalAlignment="Left">
                            <ComboBoxItem Content="🌙 Dark Mode" Tag="dark"/>
                            <ComboBoxItem Content="☀️ Light Mode" Tag="light"/>
                        </ComboBox>
                    </StackPanel>
                </Border>
                
                <!-- Restore Points -->
                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                    <StackPanel>
                        <TextBlock Text="[S] Sicherheit" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,0,0,10"/>
                        <CheckBox x:Name="SettingsRestorePoints" Content="Wiederherstellungspunkte automatisch erstellen" Foreground="$($script:theme.TextPrimary)" IsChecked="True"/>
                    </StackPanel>
                </Border>
                
                <!-- Experimental -->
                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                    <StackPanel>
                        <TextBlock Text="⚠️ Erweitert" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,0,0,10"/>
                        <CheckBox x:Name="SettingsExperimental" Content="Experimentelle Tweaks anzeigen" Foreground="$($script:theme.TextPrimary)"/>
                        <CheckBox x:Name="SettingsAutoUpdate" Content="Automatisch auf Updates prüfen" Foreground="$($script:theme.TextPrimary)" Margin="0,5,0,0" IsChecked="True"/>
                        <CheckBox x:Name="SettingsDebugMode" Content="🐛 Debug-Modus (Erweiterte Logs)" Foreground="$($script:theme.TextPrimary)" Margin="0,5,0,0"/>
                    </StackPanel>
                </Border>
                
                <!-- Mode -->
                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                    <StackPanel>
                        <TextBlock Text="👤 Modus" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,0,0,10"/>
                        <ComboBox x:Name="SettingsMode" Width="200" HorizontalAlignment="Left">
                            <ComboBoxItem Content="🌱 Einsteiger" Tag="beginner"/>
                            <ComboBoxItem Content="🔥 Profi" Tag="pro"/>
                        </ComboBox>
                    </StackPanel>
                </Border>
            </StackPanel>
        </ScrollViewer>
        
        <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,20,0,0">
            <Button x:Name="BtnSettingsCancel" Content="Abbrechen" Padding="20,10" Background="#374151" Foreground="$($script:theme.TextPrimary)" BorderThickness="0" Margin="0,0,10,0"/>
            <Button x:Name="BtnSettingsSave" Content="Speichern" Padding="20,10" Background="#9333ea" Foreground="$($script:theme.TextPrimary)" BorderThickness="0"/>
        </StackPanel>
    </Grid>
</Window>
"@
        
        $reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($settingsXaml))
        $settingsWindow = [Windows.Markup.XamlReader]::Load($reader)
        
        # Load current settings into dialog
        $langCombo = $settingsWindow.FindName('SettingsLang')
        $themeCombo = $settingsWindow.FindName('SettingsTheme')
        $modeCombo = $settingsWindow.FindName('SettingsMode')
        $restoreCheck = $settingsWindow.FindName('SettingsRestorePoints')
        $expCheck = $settingsWindow.FindName('SettingsExperimental')
        $autoUpdateCheck = $settingsWindow.FindName('SettingsAutoUpdate')
        $debugCheck = $settingsWindow.FindName('SettingsDebugMode')
        
        # Set current values
        $langCombo.SelectedIndex = if ($script:Settings.language -eq "de") { 0 } else { 1 }
        $themeCombo.SelectedIndex = if ($script:Settings.theme -eq "dark") { 0 } else { 1 }
        $modeCombo.SelectedIndex = if ($script:Settings.mode -eq "beginner") { 0 } else { 1 }
        $restoreCheck.IsChecked = $script:Settings.createRestorePoints
        $expCheck.IsChecked = $script:Settings.showExperimental
        $autoUpdateCheck.IsChecked = $script:Settings.autoCheckUpdates
        $debugCheck.IsChecked = $script:Settings.debugMode
        
        $settingsWindow.FindName('BtnSettingsCancel').Add_Click({ $settingsWindow.Close() })
        
        $settingsWindow.FindName('BtnSettingsSave').Add_Click({
            # Save all settings
            $script:Settings.language = $langCombo.SelectedItem.Tag
            $script:Settings.theme = $themeCombo.SelectedItem.Tag
            $script:Settings.mode = $modeCombo.SelectedItem.Tag
            $script:Settings.createRestorePoints = $restoreCheck.IsChecked
            $script:Settings.showExperimental = $expCheck.IsChecked
            $script:Settings.autoCheckUpdates = $autoUpdateCheck.IsChecked
            $script:Settings.debugMode = $debugCheck.IsChecked
            $script:DebugMode = $debugCheck.IsChecked
            
            Save-TGFSettings -Settings $script:Settings
            
            # Show debug info if enabled
            if ($script:DebugMode) {
                Write-Host "[DEBUG] Debug mode enabled" -ForegroundColor Cyan
            }
            
            # Apply theme immediately
            $script:IsDarkMode = ($script:Settings.theme -eq "dark")
            Set-TGFTheme -IsDark $script:IsDarkMode
            $controls['ThemeToggle'].Content = if ($script:IsDarkMode) { "🌙" } else { "☀️" }
            
            # Apply language
            $controls['LanguageSelector'].SelectedIndex = if ($script:Settings.language -eq "de") { 0 } else { 1 }
            
            $controls['StatusText'].Text = if($script:CurrentLang -eq 'en'){'Settings saved.'}else{'Einstellungen gespeichert!'}
            $settingsWindow.Close()
        })
        
        Set-TGFClassicDialogStyle $settingsWindow
        $settingsWindow.ShowDialog() | Out-Null
    })
    
    # Plugin Tab buttons
    function Update-TGFInstalledPlugins {
        $controls['StatusText'].Text = "Lade Plugins..."
        try {
            $installed = @(Get-InstalledPlugins)
            $list = $controls['InstalledPluginsList']
            $list.Items.Clear()
            if (-not $installed.Count) { $null = $list.Items.Add('Keine Plugins installiert') }
            foreach ($plugin in $installed) {
                if ($plugin.Id -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') { continue }
                $stack = New-Object Windows.Controls.StackPanel
                $stack.Margin = '6,8'
                $title = New-Object Windows.Controls.TextBlock
                $title.Text = "$($plugin.Name) · $($plugin.Version) · $($plugin.Author)"
                $title.Foreground = [Windows.Media.Brushes]::White
                $title.FontWeight = 'Bold'
                $null = $stack.Children.Add($title)
                $commands = New-Object Windows.Controls.WrapPanel
                $instance = (Get-LoadedPlugins)[$plugin.Id]
                $buttons = @()
                if ($instance) {
                    if ($instance.BundledData) {
                        $en=$script:CurrentLang -eq 'en'
                        $toolTitle=switch -CaseSensitive ($plugin.Id) {
                            'tgf-mouse-optimizer' {if($en){'Pointer & profiles'}else{'Maus & Profile'}}
                            'tgf-network-pro' {if($en){'Per-app QoS'}else{'QoS je Anwendung'}}
                            'tgf-rgb-sync' {if($en){'Start lighting session'}else{'Lichtsitzung öffnen'}}
                        }
                        if ($toolTitle) { $buttons += @{ Caption=$toolTitle; Kind='Configure' } }
                    }
                    foreach ($action in $instance.Actions) {
                        $buttons += @{ Caption = $action.Name; Kind = 'Run'; Action = $action.Id }
                    }
                    $buttons += @{ Caption = 'Deaktivieren'; Kind = 'Disable' }
                } else {
                    $buttons += @{ Caption = 'Prüfen und laden'; Kind = 'Load' }
                }
                $buttons += @{ Caption = 'Deinstallieren'; Kind = 'Remove' }
                foreach ($descriptor in $buttons) {
                    $button = New-Object Windows.Controls.Button
                    $button.Content = $descriptor.Caption
                    $button.Margin = '0,6,6,0'
                    $button.Tag = @{ Id = $plugin.Id; Kind = $descriptor.Kind; Action = $descriptor.Action }
                    $button.Add_Click({
                        $info = $this.Tag
                        try {
                            if ($info.Kind -eq 'Configure') {
                                $instance=(Get-LoadedPlugins)[$info.Id]
                                if (!$instance.BundledData -or !(Test-TGFBundledPlugin -PluginPath $instance.Path).Valid) {
                                    throw 'Plugin verification failed.'
                                }
                                $manifest=Get-Content -LiteralPath (Join-Path $instance.Path 'plugin.json') -Raw -Encoding UTF8|ConvertFrom-Json
                                if(!$manifest.enabled -or $manifest.id -cne $info.Id){throw 'Disabled or changed plugin.'}
                                $languageCode=if($script:CurrentLang -eq 'en'){'en'}else{'de'}
                                switch -CaseSensitive ($info.Id) {
                                    'tgf-mouse-optimizer' {
                                        . (Join-Path $script:GUIRoot 'MouseOptimizer.ps1')
                                        Show-TGFMouseOptimizer -Owner $Window -Language $languageCode
                                    }
                                    'tgf-network-pro' {
                                        . (Join-Path $script:GUIRoot 'NetworkProPlugin.ps1')
                                        Show-TGFNetworkProPlugin -Owner $Window -Language $languageCode
                                    }
                                    'tgf-rgb-sync' {
                                        $rgb=Join-Path $script:GUIRoot 'RgbSession.ps1'
                                        Start-Process -FilePath "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList @('-NoProfile','-STA','-ExecutionPolicy','RemoteSigned','-File',('"'+$rgb+'"'),'-Language',$languageCode) -WindowStyle Hidden
                                    }
                                }
                                return
                            }
                            if ($info.Kind -eq 'Run') {
                                if ([Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Aktion '{0}' des Plugins '{1}' ausführen?") -f $info.Action,$info.Id),'Plugin','YesNo','Question','No') -ne 'Yes') { return }
                                $result = Invoke-TGFPluginAction -PluginId $info.Id -Action $info.Action
                                if (-not $result.Success) { throw $result.Error }
                                [Windows.MessageBox]::Show($Window,[string]$result.Message,$info.Id,'OK','Information') | Out-Null
                                $controls['StatusText'].Text = $(if($script:CurrentLang -eq 'en'){'Plugin action complete.'}else{'Plugin-Aktion abgeschlossen.'})
                                return
                            }
                            if ($info.Kind -eq 'Remove') {
                                if ([Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Plugin '{0}' deinstallieren?") -f $info.Id),'Plugin','YesNo','Question','No') -ne 'Yes') { return }
                                $removed=Uninstall-TGFPlugin -PluginId $info.Id
                                if (-not $removed.Success) { throw "$($removed.Reason) $($removed.Message)" }
                                $script:LoadedPlugins.Remove($info.Id)
                                Update-TGFInstalledPlugins
                                return
                            }
                            if ($info.Kind -eq 'Disable') {
                                $changed = Set-TGFPluginState -PluginId $info.Id -Enabled $false
                                if (-not $changed.Success) { throw $changed.Message }
                            } else {
                                $folder = Join-Path $script:PluginConfig.InstalledPath $info.Id
                                $check = Test-TGFBundledPlugin -PluginPath $folder
                                if($check.Valid){$message=(ConvertTo-TGFClassicDialogText "Mitgelieferte Daten geprüft; kein Plugin-Code. '{0}' aktivieren?") -f $info.Id;$title=ConvertTo-TGFClassicDialogText 'Lokales Datenplugin'}
                                else {
                                    if (@(Get-TGFBundledPluginCatalog | Where-Object { $_.id -ceq $info.Id }).Count) { throw 'Das mitgelieferte Datenplugin wurde verändert.' }
                                    $check = Test-PluginSignature $folder
                                    if (-not $check.Valid) { throw "Signatur nicht bestätigt. $($check.Reason) $($check.Status)" }
                                    $message = (ConvertTo-TGFClassicDialogText "Plugin '{0}' aktivieren und mit Administratorrechten laden? Nur fortfahren, wenn du dem Herausgeber vertraust.") -f $info.Id;$title=ConvertTo-TGFClassicDialogText 'Signatur geprüft'
                                }
                                if ([Windows.MessageBox]::Show($message,$title,'YesNo','Warning','No') -ne 'Yes') { return }
                                $changed = Set-TGFPluginState -PluginId $info.Id -Enabled $true
                                if (-not $changed.Success) { throw $changed.Message }
                                $loaded = Import-TGFPlugin -PluginId $info.Id -ConfirmExecution
                                if (-not $loaded.Success) {
                                    $null = Set-TGFPluginState -PluginId $info.Id -Enabled $false
                                    throw $loaded.Error
                                }
                            }
                            Update-TGFInstalledPlugins
                        } catch { $controls['StatusText'].Text = "Plugin-Fehler: $_" }
                    })
                    $null = $commands.Children.Add($button)
                }
                $null = $stack.Children.Add($commands)
                $null = $list.Items.Add($stack)
            }
            $controls['StatusText'].Text = (ConvertTo-TGFClassicDialogText '{0} Plugin(s) gefunden') -f $installed.Count
        } catch { $controls['StatusText'].Text = "Plugin-Fehler: $_" }
    }
    $controls['BtnRefreshPlugins'].Add_Click({ Update-TGFInstalledPlugins })
    $Window.FindName('BtnPluginArchive').Add_Click({
        $en=$script:CurrentLang -eq 'en'
        $dialog=[Microsoft.Win32.OpenFileDialog]::new()
        $dialog.Filter='TGF plugin (*.zip)|*.zip'
        if(!$dialog.ShowDialog($Window)){return}
        try {
            . (Join-Path $script:ModuleRoot 'plugins\CommunityImport.ps1')
            Initialize-PluginEnvironment
            $preview=Import-TGFCommunityArchive -Path $dialog.FileName -Preview
            if(!$preview.Success){throw $preview.Message}
            $question=if($en){'Only main.ps1 has a verified signature. The ZIP and manifest are unsigned. Install disabled without running the script?'}else{'Nur die Signatur von main.ps1 wurde geprüft. ZIP und Manifest sind unsigniert. Deaktiviert installieren, ohne das Skript auszuführen?'}
            $info=@($preview.Id,$preview.Publisher,'SHA-256 '+$preview.Stamp,'',$question) -join [Environment]::NewLine
            if([Windows.MessageBox]::Show($Window,$info,'TGF · Community','YesNo','Question','No') -ne 'Yes'){return}
            $added=Import-TGFCommunityArchive -Path $dialog.FileName -Stamp $preview.Stamp -Confirmed
            if(!$added.Success){throw $added.Message}
            Update-TGFInstalledPlugins
            $controls['StatusText'].Text=if($en){'Installed and disabled. No script was run.'}else{$added.Message}
        } catch { $controls['StatusText'].Text=$_.Exception.Message }
    })
    $Window.FindName('BtnPluginCommunity').Add_Click({
        $en=$script:CurrentLang -eq 'en'
        try {
            $response=Get-TGFPluginStoreAPI -Limit 100 -SortBy newest
            if(!$response.Success){throw $response.Error}
            $rows=@(foreach($item in @($response.Plugins | Select-Object -First 100)){
                if($item.id -cnotmatch '\A[a-z0-9][a-z0-9-]{1,39}\z' -or $item.id -match '^tgf-'){continue}
                if($item.name -isnot [string] -or $item.name.Length -gt 140 -or $item.name -match '[\x00-\x1f]'){continue}
                "$($item.name) · $($item.id)"
            })
            if(!$rows.Count){
                $controls['StatusText'].Text=if($en){'No community submissions available. The built-in catalog remains available.'}else{'Keine Community-Einträge verfügbar. Der lokale Katalog bleibt nutzbar.'}
                return
            }
            $tip=if($en){'Community entries are unverified. Import local packages separately using Import ZIP.'}else{'Community-Einträge sind ungeprüft. Lokale Pakete über „ZIP importieren“ separat prüfen.'}
            $list=[Windows.Controls.ListBox]::new()
            $list.ItemsSource=$rows
            $view=[Windows.Window]::new()
            $view.Owner=$Window;$view.Title='TGF · Community';$view.Width=660;$view.Height=450;$view.WindowStartupLocation='CenterOwner'
            $panel=[Windows.Controls.DockPanel]::new();$panel.Margin='18'
            $hint=[Windows.Controls.TextBlock]::new();$hint.Text=$tip;$hint.TextWrapping='Wrap';$hint.Margin='0,0,0,10'
            [Windows.Controls.DockPanel]::SetDock($hint,'Top')
            $null=$panel.Children.Add($hint);$null=$panel.Children.Add($list);$view.Content=$panel
            $null=$view.ShowDialog()
        } catch { $controls['StatusText'].Text=if($en){"Community unavailable. $_"}else{"Community nicht erreichbar. $_"} }
    })

    $pluginStore=@{Snapshot=$null}
    $controls['BtnBrowseStore'].Add_Click({
        $onlineChoice = [Windows.MessageBox]::Show($(if($script:CurrentLang -eq 'en'){'Check the official GitHub data catalog? No plugin code is downloaded or run. Choose No for offline.'}else{'Offiziellen GitHub-Datenkatalog prüfen? Es wird kein Plugin-Code geladen oder ausgeführt. Nein öffnet den Offline-Katalog.'}),$(if($script:CurrentLang -eq 'en'){'Plugin catalog'}else{'Plugin-Katalog'}),'YesNoCancel','Question','No')
        if($onlineChoice -eq 'Cancel'){return}
        $controls['StatusText'].Text = $(if($script:CurrentLang -eq 'en'){'Loading plugin catalog...'}else{'Plugin-Katalog wird geladen...'})
        try {
            $pluginStore.Snapshot=Get-AvailablePlugins -Online:($onlineChoice -eq 'Yes')
            Update-TGFPluginStoreView
        } catch { $controls['StatusText'].Text=$_.Exception.Message }
    })

    function Update-TGFPluginStoreView {
            try {
                if (!$pluginStore.Snapshot) { $pluginStore.Snapshot=Get-AvailablePlugins }
                $response=$pluginStore.Snapshot
                $plugins=@(Select-TGFPluginCatalog -Plugins $response.plugins -Search $controls['PluginSearchBox'].Text -Category $controls['PluginCategoryFilter'].SelectedItem.Tag -SortBy $controls['PluginSortOrder'].SelectedItem.Tag -English:($script:CurrentLang -eq 'en'))
                
                $controls['AvailablePluginsList'].Items.Clear()
                
                if (-not $plugins -or $plugins.Count -eq 0) {
                    $emptyItem = New-Object System.Windows.Controls.ListBoxItem
                    $emptyItem.Content = if ($script:CurrentLang -eq 'en') { 'No matching plugins.' } else { 'Keine passenden Plugins.' }
                    $emptyItem.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                    $controls['AvailablePluginsList'].Items.Add($emptyItem)
                } else {
                    foreach ($plugin in $plugins) {
                        $pluginCard = New-Object System.Windows.Controls.Border
                        $pluginCard.Background = $script:BrushConverter.ConvertFromString("#1e1e1e")
                        $pluginCard.CornerRadius = New-Object System.Windows.CornerRadius(8)
                        $pluginCard.Padding = New-Object System.Windows.Thickness(12)
                        $pluginCard.Margin = New-Object System.Windows.Thickness(0,0,0,8)
                        $pluginCard.Tag = $plugin.id
                        
                        $stack = New-Object System.Windows.Controls.StackPanel
                        
                        # Status badge
                        $statusBadge = New-Object System.Windows.Controls.Border
                        $statusColor = switch ($plugin.status) {
                            "coming_soon" { "#f59e0b" }
                            "available" { "#22c55e" }
                            "beta" { "#3b82f6" }
                            default { "#6b7280" }
                        }
                        $statusBadge.Background = $script:BrushConverter.ConvertFromString($statusColor)
                        $statusBadge.CornerRadius = New-Object System.Windows.CornerRadius(4)
                        $statusBadge.Padding = New-Object System.Windows.Thickness(6,2,6,2)
                        $statusBadge.HorizontalAlignment = "Left"
                        $statusBadge.Margin = New-Object System.Windows.Thickness(0,0,0,8)
                        $statusText = New-Object System.Windows.Controls.TextBlock
                        $statusLabel = switch ($plugin.status) { "coming_soon" { "COMING SOON" } "available" { "VERFÜGBAR" } "beta" { "BETA" } default { "INFO" } }
                        $statusText.Text = if($script:CurrentLang -eq 'en'){$plugin.status.ToUpperInvariant()}else{$statusLabel}
                        $statusText.FontSize = 9
                        $statusText.FontWeight = "Bold"
                        $statusText.Foreground = [System.Windows.Media.Brushes]::White
                        $statusBadge.Child = $statusText
                        $stack.Children.Add($statusBadge)
                        
                        # Name
                        $nameText = New-Object System.Windows.Controls.TextBlock
                        $pluginName = if ($script:CurrentLang -eq "de" -and $plugin.nameDE) { $plugin.nameDE } else { $plugin.name }
                        $nameText.Text = $pluginName
                        $nameText.FontWeight = "Bold"
                        $nameText.FontSize = 14
                        $nameText.Foreground = [System.Windows.Media.Brushes]::White
                        $stack.Children.Add($nameText)
                        
                        # Author & Version
                        $metaText = New-Object System.Windows.Controls.TextBlock
                        $metaText.Text = "$($plugin.author) • v$($plugin.version)"
                        $metaText.FontSize = 11
                        $metaText.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                        $metaText.Margin = New-Object System.Windows.Thickness(0,2,0,6)
                        $stack.Children.Add($metaText)
                        
                        # Description
                        $descText = New-Object System.Windows.Controls.TextBlock
                        $pluginDesc = if ($script:CurrentLang -eq "de" -and $plugin.descriptionDE) { $plugin.descriptionDE } else { $plugin.description }
                        $descText.Text = $pluginDesc
                        $descText.TextWrapping = "Wrap"
                        $descText.FontSize = 12
                        $descText.Foreground = $script:BrushConverter.ConvertFromString("#e5e7eb")
                        $stack.Children.Add($descText)
                        
                        # Ratings only exist for community results, never invent a score for bundled tools.
                        if ($plugin.totalRatings -gt 0) {
                        $ratingPanel = New-Object System.Windows.Controls.StackPanel
                        $ratingPanel.Orientation = "Horizontal"
                        $ratingPanel.Margin = New-Object System.Windows.Thickness(0,8,0,0)
                        
                        # Star display
                        $avgRating = if ($plugin.rating) { [math]::Round($plugin.rating, 1) } else { 0 }
                        $totalRatings = if ($plugin.totalRatings) { $plugin.totalRatings } else { 0 }
                        
                        for ($i = 1; $i -le 5; $i++) {
                            $star = New-Object System.Windows.Controls.TextBlock
                            if ($i -le [math]::Floor($avgRating)) {
                                $star.Text = "★"
                                $star.Foreground = $script:BrushConverter.ConvertFromString("#fbbf24")
                            } elseif ($i -le [math]::Ceiling($avgRating) -and ($avgRating % 1) -ge 0.5) {
                                $star.Text = "★"
                                $star.Foreground = $script:BrushConverter.ConvertFromString("#fbbf24")
                            } else {
                                $star.Text = "☆"
                                $star.Foreground = $script:BrushConverter.ConvertFromString("#6b7280")
                            }
                            $star.FontSize = 14
                            $star.Margin = New-Object System.Windows.Thickness(0,0,2,0)
                            $ratingPanel.Children.Add($star)
                        }
                        
                        # Rating text
                        $ratingText = New-Object System.Windows.Controls.TextBlock
                        $ratingText.Text = " $avgRating ($totalRatings)"
                        $ratingText.FontSize = 11
                        $ratingText.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                        $ratingText.VerticalAlignment = "Center"
                        $ratingPanel.Children.Add($ratingText)
                        
                        # Rate button
                        $rateBtn = New-Object System.Windows.Controls.Button
                        $rateBtn.Content = "⭐ Bewerten"
                        $rateBtn.FontSize = 10
                        $rateBtn.Padding = New-Object System.Windows.Thickness(8,2,8,2)
                        $rateBtn.Margin = New-Object System.Windows.Thickness(10,0,0,0)
                        $rateBtn.Background = $script:BrushConverter.ConvertFromString("#374151")
                        $rateBtn.Foreground = [System.Windows.Media.Brushes]::White
                        $rateBtn.BorderThickness = New-Object System.Windows.Thickness(0)
                        $rateBtn.Cursor = [System.Windows.Input.Cursors]::Hand
                        $rateBtn.Tag = $plugin.id
                        $rateBtn.Add_Click({
                            param($sender, $e)
                            $pluginId = $sender.Tag
                            Show-PluginRatingDialog -PluginId $pluginId -Controls $controls
                        })
                        $ratingPanel.Children.Add($rateBtn)
                        
                        $stack.Children.Add($ratingPanel)
                        
                        }
                        # Tags
                        if ($plugin.tags -and $plugin.tags.Count -gt 0) {
                            $tagsPanel = New-Object System.Windows.Controls.WrapPanel
                            $tagsPanel.Margin = New-Object System.Windows.Thickness(0,8,0,0)
                            foreach ($tag in $plugin.tags) {
                                $tagBadge = New-Object System.Windows.Controls.Border
                                $tagBadge.Background = $script:BrushConverter.ConvertFromString("#374151")
                                $tagBadge.CornerRadius = New-Object System.Windows.CornerRadius(3)
                                $tagBadge.Padding = New-Object System.Windows.Thickness(6,2,6,2)
                                $tagBadge.Margin = New-Object System.Windows.Thickness(0,0,4,0)
                                $tagText = New-Object System.Windows.Controls.TextBlock
                                $tagText.Text = $tag
                                $tagText.FontSize = 10
                                $tagText.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                                $tagBadge.Child = $tagText
                                $tagsPanel.Children.Add($tagBadge)
                            }
                            $stack.Children.Add($tagsPanel)
                        }
                        
                        # Install Button
                        $installBtn = New-Object System.Windows.Controls.Button
                        $installBtn.Tag = $plugin.id
                        $installBtn.Margin = New-Object System.Windows.Thickness(0,10,0,0)
                        $installBtn.Padding = New-Object System.Windows.Thickness(15,8,15,8)
                        $installBtn.BorderThickness = New-Object System.Windows.Thickness(0)
                        $installBtn.Cursor = [System.Windows.Input.Cursors]::Hand
                        if ($plugin.status -eq "available" -or $plugin.status -eq "beta") {
                            $installBtn.Content = if($script:CurrentLang -eq 'en'){'Install'}else{'Installieren'}
                            $installBtn.Background = $script:BrushConverter.ConvertFromString("#22c55e")
                            $installBtn.Foreground = [System.Windows.Media.Brushes]::White
                            $installBtn.Add_Click({
                                param($btnSender, $ev)
                                $plugId = $btnSender.Tag
                                $controls['StatusText'].Text = "Installiere $plugId..."
                                try {
                                    if ([Windows.MessageBox]::Show(($(if($script:CurrentLang -eq 'en'){"Install reviewed local data plugin '{0}'?"}else{"Geprüftes Datenplugin '{0}' lokal installieren?"}) -f $plugId),$(if($script:CurrentLang -eq 'en'){'Install plugin'}else{'Plugin installieren'}),'YesNo','Question','No') -ne 'Yes') { return }
                                    $res = Install-TGFPlugin -PluginId $plugId
                                    if ($res.Success) {
                                        [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "Plugin installiert. Unter Installiert kannst du es laden."), "OK", "OK", "Information")
                                        Update-TGFInstalledPlugins
                                    } else { $controls['StatusText'].Text = "Fehler: $($res.Reason) $($res.Message)" }
                                } catch { $controls['StatusText'].Text = ((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_) }
                            })
                        } else {
                            $installBtn.Content = "🔒 Bald verfügbar"
                            $installBtn.Background = $script:BrushConverter.ConvertFromString("#4b5563")
                            $installBtn.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                            $installBtn.IsEnabled = $false
                        }
                        $stack.Children.Add($installBtn)
                        
                        $pluginCard.Child = $stack
                        $controls['AvailablePluginsList'].Items.Add($pluginCard)
                    }
                }
                $controls['StatusText'].Text = if($response.source -eq 'github-verified'){if($script:CurrentLang -eq 'en'){'Official GitHub catalog verified.'}else{'Offizieller GitHub-Katalog geprüft.'}}elseif($response.source -eq 'bundled-fallback'){if($script:CurrentLang -eq 'en'){'Online catalog unavailable or not verified; showing offline catalog.'}else{'Online-Katalog nicht bestätigt; Offline-Katalog wird angezeigt.'}}else{if($script:CurrentLang -eq 'en'){'Offline catalog.'}else{'Offline-Katalog.'}}
            } catch {
                $controls['StatusText'].Text = "Store nicht erreichbar: $_"
                Write-Warning "Store error: $_"
            }
    }

    $controls['BtnCheckUpdates'].Add_Click({
        $controls['StatusText'].Text = "Prüfe auf Updates..."
        try {
            $updates = Get-PluginUpdates
            if (-not $updates -or $updates.Count -eq 0) {
                $controls['StatusText'].Text = if($script:CurrentLang -eq 'en'){'No newer version in the bundled catalog.'}else{'Keine neuere Version im mitgelieferten Katalog.'}
            } else {
                $controls['StatusText'].Text = "$($updates.Count) Update(s) verfügbar"
            }
        } catch {
            $controls['StatusText'].Text = "Update-Prüfung fehlgeschlagen: $_"
        }
    })
    
    # Create Plugin button - show documentation
    $controls['BtnCreatePlugin'].Add_Click({
        $controls['StatusText'].Text = "Öffne Plugin-Dokumentation..."
        
        # Create documentation file if not exists
        $docPath = Join-Path $script:ModuleRoot "docs\PLUGIN_GUIDE.md"
        
        $docContent = @'
# [+] TGF TUNING PACK 5.0 - PLUGIN DEVELOPER GUIDE
## 🇬🇧 ENGLISH | 🇩🇪 DEUTSCH

---

# 🇬🇧 ENGLISH

## [F] PLUGIN STRUCTURE

Your plugin folder must contain these files:

```
MyAwesomePlugin/
├── plugin.json      ← REQUIRED: Plugin manifest (metadata)
├── main.ps1         ← REQUIRED: Main PowerShell script
├── README.md        ← OPTIONAL: Documentation for users
├── icon.png         ← OPTIONAL: 64x64 PNG icon
└── config.json      ← OPTIONAL: Default configuration
```

---

## 📄 PLUGIN.JSON - MANIFEST FILE

The manifest tells TGF5 everything about your plugin:

```json
{
  "id": "my-awesome-plugin",
  "name": "My Awesome Plugin",
  "nameDE": "Mein Tolles Plugin",
  "description": "Optimizes mouse input for competitive gaming with DPI detection",
  "descriptionDE": "Optimiert Maus-Eingabe für kompetitives Gaming mit DPI-Erkennung",
  "author": "YourName",
  "version": "1.0.0",
  "minTGFVersion": "5.0.0",
  "category": "gaming",
  "tags": ["mouse", "input", "latency", "gaming"],
  "riskLevel": "Safe",
  "homepage": "https://github.com/yourname/my-awesome-plugin",
  "dependencies": [],
  "permissions": ["registry", "services"]
}
```

### Field Reference:

| Field | Required | Description |
|-------|----------|-------------|
| `id` | ✅ | Unique identifier (lowercase, hyphens only) |
| `name` | ✅ | Display name in English |
| `nameDE` | ❌ | Display name in German |
| `description` | ✅ | What the plugin does (English) |
| `descriptionDE` | ❌ | Description in German |
| `author` | ✅ | Your name or team name |
| `version` | ✅ | Semantic version (X.Y.Z) |
| `minTGFVersion` | ✅ | Minimum TGF5 version required |
| `category` | ✅ | One of: `tweaks`, `tools`, `monitoring`, `gaming`, `privacy`, `network` |
| `tags` | ❌ | Array of searchable tags |
| `riskLevel` | ✅ | `Safe`, `Fast`, or `Experimental` |
| `permissions` | ❌ | Required permissions: `registry`, `services`, `files`, `network` |

---

## 📜 MAIN.PS1 - REQUIRED FUNCTIONS

Your main.ps1 MUST implement these 3 functions:

```powershell
#Requires -Version 5.1
<#
.SYNOPSIS
    TGF5 Plugin: My Awesome Plugin
.DESCRIPTION
    Detailed description of what your plugin does.
.NOTES
    Author: YourName
    Version: 1.0.0
#>

# Plugin configuration (loaded from config.json or defaults)
$script:PluginConfig = @{
    Enabled = $true
    Setting1 = "default"
}

function Initialize-Plugin {
    <#
    .SYNOPSIS
        Called once when the plugin is loaded by TGF5.
    .DESCRIPTION
        Use this to set up your plugin, check requirements, load config.
    #>
    
    Write-Host "[MyPlugin] Initializing..." -ForegroundColor Cyan
    
    # Load configuration if exists
    $configPath = Join-Path $PSScriptRoot "config.json"
    if (Test-Path $configPath) {
        $script:PluginConfig = Get-Content $configPath -Raw | ConvertFrom-Json
    }
    
    # Check requirements
    if (-not (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion")) {
        throw "This plugin requires Windows!"
    }
    
    Write-Host "[MyPlugin] Ready!" -ForegroundColor Green
    return @{ Success = $true }
}

function Invoke-PluginAction {
    <#
    .SYNOPSIS
        Main entry point - called when user runs your plugin.
    .PARAMETER Parameters
        Hashtable with action name and any user-provided options.
    #>
    param(
        [Parameter(Mandatory)]
        [hashtable]$Parameters
    )
    
    $action = $Parameters.Action
    $dryRun = $Parameters.DryRun -eq $true
    
    Write-Host "[MyPlugin] Running action: $action (DryRun: $dryRun)" -ForegroundColor Cyan
    
    switch ($action) {
        "optimize" {
            return Invoke-Optimization -DryRun:$dryRun
        }
        "reset" {
            return Invoke-Reset -DryRun:$dryRun
        }
        default {
            return @{ Success = $false; Error = "Unknown action: $action" }
        }
    }
}

function Get-PluginInfo {
    <#
    .SYNOPSIS
        Returns metadata about your plugin for the TGF5 UI.
    #>
    return @{
        Name = "My Awesome Plugin"
        Version = "1.0.0"
        Author = "YourName"
        Actions = @(
            @{ Id = "optimize"; Name = "Optimize Settings"; Description = "Apply optimizations" }
            @{ Id = "reset"; Name = "Reset to Defaults"; Description = "Undo all changes" }
        )
        Config = $script:PluginConfig
    }
}

# ============================================
# YOUR CUSTOM FUNCTIONS BELOW
# ============================================

function Invoke-Optimization {
    param([switch]$DryRun)
    
    $changes = @()
    
    # Example: Modify a registry value
    $regPath = "HKCU:\Control Panel\Mouse"
    $regName = "MouseSensitivity"
    $newValue = "10"
    
    if ($DryRun) {
        $changes += "WOULD SET: $regPath\$regName = $newValue"
    } else {
        try {
            Set-ItemProperty -Path $regPath -Name $regName -Value $newValue -ErrorAction Stop
            $changes += "SET: $regPath\$regName = $newValue"
        } catch {
            return @{ Success = $false; Error = $_.Exception.Message }
        }
    }
    
    return @{
        Success = $true
        Message = "Optimization complete!"
        Changes = $changes
        RequiresReboot = $false
    }
}

function Invoke-Reset {
    param([switch]$DryRun)
    
    # Reset logic here
    return @{
        Success = $true
        Message = "Reset complete!"
        Changes = @("Reset all settings to defaults")
        RequiresReboot = $false
    }
}

# Export the required functions
Export-ModuleMember -Function Initialize-Plugin, Invoke-PluginAction, Get-PluginInfo
```

---

## ⚠️ RISK LEVELS EXPLAINED

| Level | Color | Description |
|-------|-------|-------------|
| **Safe** | 🟢 Green | No system changes, only reads data or changes user settings |
| **Fast** | 🟡 Yellow | Modifies system settings that can be easily reversed |
| **Experimental** | 🔴 Red | Deep system changes, may cause issues, requires reboot |

---

## 🧪 TESTING YOUR PLUGIN

```powershell
# 1. Load the plugin manager
. "C:\TGF5\src\plugins\PluginManager.ps1"

# 2. Load your plugin
$plugin = Import-TGFPlugin -Path "C:\Path\To\MyAwesomePlugin"

# 3. Test initialization
Initialize-Plugin

# 4. Test dry run
Invoke-PluginAction -Parameters @{ Action = "optimize"; DryRun = $true }

# 5. Test actual run
Invoke-PluginAction -Parameters @{ Action = "optimize" }
```

---

## 🚀 SUBMITTING YOUR PLUGIN

1. **Test thoroughly** - Run on multiple systems
2. **Create GitHub repo** - Include README with screenshots
3. **Submit PR** to: `github.com/TheGeekFreaks/TGF5-Community-Plugins`
4. **Wait for review** - We check for security and quality

---
---

# 🇩🇪 DEUTSCH

## [F] PLUGIN-STRUKTUR

Dein Plugin-Ordner muss diese Dateien enthalten:

```
MeinTollesPlugin/
├── plugin.json      ← ERFORDERLICH: Plugin-Manifest (Metadaten)
├── main.ps1         ← ERFORDERLICH: Haupt-PowerShell-Skript
├── README.md        ← OPTIONAL: Dokumentation für Benutzer
├── icon.png         ← OPTIONAL: 64x64 PNG Icon
└── config.json      ← OPTIONAL: Standard-Konfiguration
```

---

## 📄 PLUGIN.JSON - MANIFEST-DATEI

Das Manifest sagt TGF5 alles über dein Plugin:

```json
{
  "id": "mein-tolles-plugin",
  "name": "My Awesome Plugin",
  "nameDE": "Mein Tolles Plugin",
  "description": "Optimizes mouse input for competitive gaming",
  "descriptionDE": "Optimiert Maus-Eingabe für kompetitives Gaming mit DPI-Erkennung",
  "author": "DeinName",
  "version": "1.0.0",
  "minTGFVersion": "5.0.0",
  "category": "gaming",
  "tags": ["maus", "eingabe", "latenz", "gaming"],
  "riskLevel": "Safe",
  "homepage": "https://github.com/deinname/mein-tolles-plugin",
  "permissions": ["registry"]
}
```

### Feld-Referenz:

| Feld | Erforderlich | Beschreibung |
|------|--------------|--------------|
| `id` | ✅ | Eindeutige ID (Kleinbuchstaben, nur Bindestriche) |
| `name` | ✅ | Anzeigename auf Englisch |
| `nameDE` | ❌ | Anzeigename auf Deutsch |
| `description` | ✅ | Was das Plugin macht (Englisch) |
| `descriptionDE` | ❌ | Beschreibung auf Deutsch |
| `author` | ✅ | Dein Name oder Team-Name |
| `version` | ✅ | Semantische Version (X.Y.Z) |
| `category` | ✅ | `tweaks`, `tools`, `monitoring`, `gaming`, `privacy`, `network` |
| `riskLevel` | ✅ | `Safe`, `Fast` oder `Experimental` |
| `permissions` | ❌ | Benötigte Rechte: `registry`, `services`, `files`, `network` |

---

## ⚠️ RISIKO-STUFEN ERKLÄRT

| Stufe | Farbe | Beschreibung |
|-------|-------|--------------|
| **Safe** | 🟢 Grün | Keine Systemänderungen, liest nur Daten |
| **Fast** | 🟡 Gelb | Ändert Systemeinstellungen, leicht rückgängig |
| **Experimental** | 🔴 Rot | Tiefe Systemänderungen, kann Probleme verursachen |

---

## 🚀 PLUGIN EINREICHEN

1. **Gründlich testen** - Auf mehreren Systemen
2. **GitHub Repo erstellen** - Mit README und Screenshots
3. **PR einreichen** unter: `github.com/TheGeekFreaks/TGF5-Community-Plugins`
4. **Auf Review warten** - Wir prüfen Sicherheit und Qualität

---

## [M] SUPPORT & COMMUNITY

- **Discord:** discord.gg/thegeekfreaks
- **Dokumentation:** thegeekfreaks.de/tgf5/plugins
- **GitHub:** github.com/TheGeekFreaks/TGF5-Community-Plugins
- **YouTube:** youtube.com/@TheGeekFreaks

---

*© 2026 TheGeekFreaks - TGF Tuning Pack 5.0*
'@
        
        # Save and open
        if (Test-Path -LiteralPath $docPath -PathType Leaf) {
            Start-Process $docPath
            $controls['StatusText'].Text = "Plugin-Dokumentation geöffnet"
        } else { $controls['StatusText'].Text = "Plugin-Dokumentation nicht gefunden: $docPath" }
    })
    
    # Submit Plugin button - upload ZIP to API
    $controls['BtnSubmitPlugin'].Add_Click({
        $controls['StatusText'].Text = "Plugin einreichen..."
        
        # Open file dialog for ZIP selection
        Add-Type -AssemblyName System.Windows.Forms
        $openDialog = New-Object System.Windows.Forms.OpenFileDialog
        $openDialog.Title = "Plugin ZIP-Datei auswählen"
        $openDialog.Filter = "ZIP-Dateien (*.zip)|*.zip"
        $openDialog.InitialDirectory = [Environment]::GetFolderPath("Desktop")
        
        if ($openDialog.ShowDialog() -eq "OK") {
            $zipPath = $openDialog.FileName
            $fileInfo = Get-Item $zipPath
            
            # Check file size (max 20MB)
            if ($fileInfo.Length -gt 20MB) {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Die Datei ist zu groß!`nMaximale Größe: 20 MB`nDeine Datei: {0} MB") -f $([math]::Round($fileInfo.Length / 1MB, 2))), (ConvertTo-TGFClassicDialogText "Datei zu groß"), "OK", "Warning")
                $controls['StatusText'].Text = "Upload abgebrochen - Datei zu groß"
                return
            }
            
            # Ask for plugin metadata
            $pluginId = [Microsoft.VisualBasic.Interaction]::InputBox("Plugin-ID eingeben (z.B. mein-plugin):", "Plugin einreichen", "")
            if (-not $pluginId) {
                $controls['StatusText'].Text = "Upload abgebrochen"
                return
            }
            
            $pluginName = [Microsoft.VisualBasic.Interaction]::InputBox("Plugin-Name eingeben:", "Plugin einreichen", "")
            if (-not $pluginName) {
                $controls['StatusText'].Text = "Upload abgebrochen"
                return
            }
            
            $pluginDesc = [Microsoft.VisualBasic.Interaction]::InputBox("Kurze Beschreibung:", "Plugin einreichen", "")
            
            # Submit metadata first
            try {
                $controls['StatusText'].Text = "Sende Metadaten..."
                $metaResult = Submit-TGFPluginAPI -Id $pluginId -Name $pluginName -Description $pluginDesc
                
                if (-not $metaResult.Success) {
                    [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler beim Senden der Metadaten:`n{0}") -f $($metaResult.Error)), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
                    $controls['StatusText'].Text = "Upload fehlgeschlagen"
                    return
                }
                
                # Upload ZIP file
                $controls['StatusText'].Text = "Lade ZIP hoch..."
                $uploadResult = Submit-TGFPluginZipAPI -PluginId $pluginId -ZipPath $zipPath
                
                if ($uploadResult.Success) {
                    [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Plugin erfolgreich eingereicht!`n`nDein Plugin wird von uns geprüft und`nbei Freigabe im Store veröffentlicht.`n`nSubmission-ID: {0}") -f $($uploadResult.SubmissionId)), (ConvertTo-TGFClassicDialogText "Erfolg"), "OK", "Information")
                    $controls['StatusText'].Text = "Plugin eingereicht - wartet auf Review"
                } else {
                    [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler beim Hochladen:`n{0}") -f $($uploadResult.Error)), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
                    $controls['StatusText'].Text = "Upload fehlgeschlagen"
                }
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $($_.Exception.Message)), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
                $controls['StatusText'].Text = "Upload fehlgeschlagen"
            }
        } else {
            $controls['StatusText'].Text = "Bereit"
        }
    })
    
    # Search and sorting use the cached list. Only an explicit refresh goes online.
    $categoryBox=$controls['PluginCategoryFilter']
    if (Get-Command Get-TGFBundledPluginCatalog -ErrorAction SilentlyContinue) {
        foreach($category in @(Get-TGFBundledPluginCatalog | ForEach-Object category | Sort-Object -Unique)){
            $option=[Windows.Controls.ComboBoxItem]::new()
            $option.Content=$category
            $option.Tag=$category
            [void]$categoryBox.Items.Add($option)
        }
    }
    $categoryBox.Add_SelectionChanged({Update-TGFPluginStoreView})
    $controls['PluginSortOrder'].Add_SelectionChanged({Update-TGFPluginStoreView})
    $controls['BtnPluginSearch'].Add_Click({Update-TGFPluginStoreView})
    $controls['PluginSearchBox'].Add_KeyDown({param($sender,$eventArgs)
        if ($eventArgs.Key -eq 'Return') {Update-TGFPluginStoreView;$eventArgs.Handled=$true}
    })
    $Window.FindName('MainTabControl').Add_SelectionChanged({param($source,$eventArgs)
        if($source -eq $eventArgs.OriginalSource -and $source.SelectedItem -eq $Window.FindName('TabPlugins') -and !$pluginStore.Snapshot){
            Update-TGFInstalledPlugins
            Update-TGFPluginStoreView
        }
    })

    # Tools Tab Button Handlers
    $controls['BtnToolLatencyMon'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\LatencyMon\LatMon.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath
            $controls['StatusText'].Text = "LatencyMon gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "LatencyMon nicht gefunden.`nJetzt herunterladen?"), (ConvertTo-TGFClassicDialogText "Tool fehlt"), "YesNo", "Question")
            if ($result -eq "Yes") {
                Start-Process "https://www.resplendence.com/latencymon"
            }
        }
    })
    
    $controls['BtnToolTCPOptimizer'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\TCPOptimizer\TCPOptimizer.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath
            $controls['StatusText'].Text = "TCP Optimizer gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "TCP Optimizer nicht gefunden.`nJetzt herunterladen?"), (ConvertTo-TGFClassicDialogText "Tool fehlt"), "YesNo", "Question")
            if ($result -eq "Yes") {
                Start-Process "https://www.speedguide.net/downloads.php"
            }
        }
    })
    
    $controls['BtnToolMSIUtil'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\MSIUtil\MSI_util_v3.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath -Verb RunAs
            $controls['StatusText'].Text = "MSI Utility gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "MSI Utility nicht gefunden.`nJetzt herunterladen?"), (ConvertTo-TGFClassicDialogText "Tool fehlt"), "YesNo", "Question")
            if ($result -eq "Yes") {
                Start-Process "https://forums.guru3d.com/threads/windows-line-based-vs-message-signaled-based-interrupts-msi-tool.378044/"
            }
        }
    })
    
    $controls['BtnToolDeviceCleanup'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\DeviceCleanup\DeviceCleanup.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath -Verb RunAs
            $controls['StatusText'].Text = "Device Cleanup gestartet"
        } else {
            # Use built-in device manager cleanup
            $controls['StatusText'].Text = "Öffne Geräte-Manager..."
            Start-Process "devmgmt.msc"
        }
    })
    
    $controls['BtnToolGPUZ'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\GPU-Z\GPU-Z.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath
            $controls['StatusText'].Text = "GPU-Z gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "GPU-Z nicht gefunden.`nJetzt herunterladen?"), (ConvertTo-TGFClassicDialogText "Tool fehlt"), "YesNo", "Question")
            if ($result -eq "Yes") {
                Start-Process "https://www.techpowerup.com/gpuz/"
            }
        }
    })
    
    $controls['BtnToolCPUZ'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\CPU-Z\cpuz.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath
            $controls['StatusText'].Text = "CPU-Z gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "CPU-Z nicht gefunden.`nJetzt herunterladen?"), (ConvertTo-TGFClassicDialogText "Tool fehlt"), "YesNo", "Question")
            if ($result -eq "Yes") {
                Start-Process "https://www.cpuid.com/softwares/cpu-z.html"
            }
        }
    })
    
    $controls['BtnToolHWInfo'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\HWiNFO\HWiNFO64.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath
            $controls['StatusText'].Text = "HWiNFO gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "HWiNFO nicht gefunden.`nJetzt herunterladen?"), (ConvertTo-TGFClassicDialogText "Tool fehlt"), "YesNo", "Question")
            if ($result -eq "Yes") {
                Start-Process "https://www.hwinfo.com/download/"
            }
        }
    })
    
    $controls['BtnToolNVClean'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\NVCleanstall\NVCleanstall.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath
            $controls['StatusText'].Text = "NVCleanstall gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "NVCleanstall nicht gefunden.`nJetzt herunterladen?"), (ConvertTo-TGFClassicDialogText "Tool fehlt"), "YesNo", "Question")
            if ($result -eq "Yes") {
                Start-Process "https://www.techpowerup.com/nvcleanstall/"
            }
        }
    })
    
    # TGF Kompatibilitäts-Scan
    $controls['BtnTGFCompatScan'].Add_Click({
        $controls['StatusText'].Text = "Scanne System auf Kompatibilität..."
        $Window.Dispatcher.BeginInvoke([Action]{
            try {
                # TweakEngine already loaded
                $result = Get-TGFSystemCompatibility
                
                $msg = "=== Kompatibilitäts-Scan Ergebnis ===`n`n"
                $progCount = if ($result.InstalledPrograms) { $result.InstalledPrograms.Count } else { 0 }
                $msg += "Programme: $progCount`n"
                $gamesText = if ($result.DetectedGames) { $result.DetectedGames -join ', ' } else { 'Keine' }
                $msg += "Erkannte Games: $gamesText`n`n"
                
                if ($result.DetectedAntiCheat -and $result.DetectedAntiCheat.Count -gt 0) {
                    $msg += "⚠️ ANTI-CHEAT ERKANNT:`n"
                    foreach ($ac in $result.DetectedAntiCheat) {
                        $msg += "  - $($ac.Name)`n"
                    }
                    $msg += "`n"
                }
                
                if ($result.Warnings -and $result.Warnings.Count -gt 0) {
                    $msg += "⚠️ WARNUNGEN:`n"
                    foreach ($w in $result.Warnings) {
                        $msg += "  $w`n"
                    }
                    $msg += "`n"
                }
                
                if ($result.Recommendations -and $result.Recommendations.Count -gt 0) {
                    $msg += "💡 EMPFEHLUNGEN:`n"
                    foreach ($r in $result.Recommendations) {
                        $msg += "  $r`n"
                    }
                }
                
                [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicDialogText "Kompatibilitäts-Scan"), "OK", "Information")
                $controls['StatusText'].Text = "Scan abgeschlossen"
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler beim Scan: {0}") -f $_), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
                $controls['StatusText'].Text = "Scan fehlgeschlagen"
            }
        })
    })
    
    # Reuse the adapter action so the home shortcut also respects preview mode.
    $controls['BtnTGFNetOptimize'].Add_Click({
        $target=$controls['BtnNICTuneNormal']
        if(-not $target){ $controls['StatusText'].Text='Netzwerkwerkzeug nicht verfügbar.';return }
        $target.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Button]::ClickEvent))
    })
    
    # NIC Settings Backup Button
    $controls['BtnTGFNetDryRun'].Add_Click({
        $controls['StatusText'].Text = "Erstelle NIC-Backup..."
        try {
            $backupResult = Backup-TGFNICSettings
            if ($backupResult.Success) {
                $msg = "✅ NIC-BACKUP ERSTELLT`n`n"
                $msg += "Pfad: $($backupResult.Path)`n"
                $msg += "Adapter: $($backupResult.AdapterCount)`n`n"
                $msg += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
                $msg += "Alle vorhandenen Backups:`n`n"
                
                $backups = Get-TGFNICBackups
                foreach ($b in $backups | Select-Object -First 5) {
                    $msg += "📁 $($b.FileName)`n   $($b.Created) | $($b.AdapterCount) Adapter`n"
                }
                
                [System.Windows.MessageBox]::Show($msg, "NIC Backup", "OK", "Information")
                $controls['StatusText'].Text = "Backup erstellt: $($backupResult.Path)"
            }
        } catch {
            [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler beim Backup: {0}") -f $_), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
        }
    })
    
    # All three shortcuts open the same per-device review. No registry writes here.
    foreach($choice in 'All','Gpu','Usb'){
        $shortcut=$controls['BtnTGFMsi'+$choice]
        if(!$shortcut){continue}
        $shortcut.Tag=$choice.ToUpperInvariant()
        $shortcut.Add_Click({
            $target=$controls['BtnEnableAllMSI']
            if(!$target){$controls['StatusText'].Text='Gerätedialog nicht verfügbar.';return}
            $previous=$target.Tag
            try{
                $target.Tag=[string]$this.Tag
                $target.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Button]::ClickEvent))
            }finally{$target.Tag=$previous}
        })
    }

    # DNS Optimizer Button - Redirect to Benchmarks Tab
    if ($controls['BtnDNSBenchmark']) {
        $controls['BtnDNSBenchmark'].Add_Click({
            # Switch to Benchmarks tab
            $benchTab = $controls['MainTabControl'].Items | Where-Object { $_.Header -match "Benchmark" }
            if ($benchTab) {
                $controls['MainTabControl'].SelectedItem = $benchTab
                $controls['StatusText'].Text = "Wechsle zu Benchmarks..."
                
                # Trigger DNS benchmark after short delay
                $redirectTimer = New-Object System.Windows.Threading.DispatcherTimer
                $redirectTimer.Interval = [TimeSpan]::FromMilliseconds(500)
                $redirectTimer.Add_Tick({
                    $redirectTimer.Stop()
                    if ($controls['BtnDNSBenchmark2'] -and $controls['BtnDNSBenchmark2'].IsEnabled) {
                        $controls['BtnDNSBenchmark2'].RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Button]::ClickEvent))
                    }
                }.GetNewClosure())
                $redirectTimer.Start()
            }
        })
    }
    
    # BtnDNSApply removed from UI - no handler needed
    
    # Network Benchmark Button - sequential with UI updates
    if ($controls['BtnNetworkBenchmark']) {
        $controls['BtnNetworkBenchmark'].Add_Click({
            # Disable button and show indicator
            $controls['BtnNetworkBenchmark'].IsEnabled = $false
            if ($controls['NetBenchRunningIndicator']) {
                $controls['NetBenchRunningIndicator'].Visibility = "Visible"
            }
            
            # Helper to update UI and process events
            $updateUI = {
                param($text, $status)
                if ($controls['NetBenchRunningText']) { $controls['NetBenchRunningText'].Text = $text }
                $controls['StatusText'].Text = $status
                [System.Windows.Forms.Application]::DoEvents()
            }
            
            # Load Windows Forms for DoEvents
            Add-Type -AssemblyName System.Windows.Forms
            
            $results = @{}
            
            # Test 1: TGF CDN
            & $updateUI "[1/3] Teste TGF CDN..." "📡 Ping tp5.tgfsense.work..."
            if ($controls['NetPingCDN']) { $controls['NetPingCDN'].Text = "⏳..." }
            [System.Windows.Forms.Application]::DoEvents()
            
            $p = Test-Connection -ComputerName "tp5.tgfsense.work" -Count 2 -ErrorAction SilentlyContinue
            $results.CDN = if ($p) { [math]::Round(($p | Measure-Object -Property ResponseTime -Average).Average, 1) } else { -1 }
            if ($controls['NetPingCDN']) { 
                $controls['NetPingCDN'].Text = if ($results.CDN -ge 0) { "$($results.CDN) ms" } else { "❌" }
            }
            [System.Windows.Forms.Application]::DoEvents()
            
            # Test 2: Cloudflare
            & $updateUI "[2/3] Teste Cloudflare..." "📡 Ping 1.1.1.1..."
            if ($controls['NetPingCF']) { $controls['NetPingCF'].Text = "⏳..." }
            [System.Windows.Forms.Application]::DoEvents()
            
            $p = Test-Connection -ComputerName "1.1.1.1" -Count 2 -ErrorAction SilentlyContinue
            $results.CF = if ($p) { [math]::Round(($p | Measure-Object -Property ResponseTime -Average).Average, 1) } else { -1 }
            if ($controls['NetPingCF']) { 
                $controls['NetPingCF'].Text = if ($results.CF -ge 0) { "$($results.CF) ms" } else { "❌" }
            }
            [System.Windows.Forms.Application]::DoEvents()
            
            # Test 3: Google
            & $updateUI "[3/3] Teste Google..." "📡 Ping google.com..."
            if ($controls['NetPingGoogle']) { $controls['NetPingGoogle'].Text = "⏳..." }
            [System.Windows.Forms.Application]::DoEvents()
            
            $p = Test-Connection -ComputerName "google.com" -Count 2 -ErrorAction SilentlyContinue
            $results.Google = if ($p) { [math]::Round(($p | Measure-Object -Property ResponseTime -Average).Average, 1) } else { -1 }
            if ($controls['NetPingGoogle']) { 
                $controls['NetPingGoogle'].Text = if ($results.Google -ge 0) { "$($results.Google) ms" } else { "❌" }
            }
            
            # Calculate average
            $validPings = @($results.CDN, $results.CF, $results.Google) | Where-Object { $_ -ge 0 }
            $avgPing = if ($validPings.Count -gt 0) { 
                [math]::Round(($validPings | Measure-Object -Average).Average, 1) 
            } else { 0 }
            
            # Done
            $controls['StatusText'].Text = "✅ Netzwerk Benchmark: Ø $avgPing ms"
            if ($controls['NetBenchRunningText']) { $controls['NetBenchRunningText'].Text = "Fertig!" }
            if ($controls['NetBenchRunningIndicator']) {
                $controls['NetBenchRunningIndicator'].Visibility = "Collapsed"
            }
            $controls['BtnNetworkBenchmark'].IsEnabled = $true
            
            # Store for upload
            $script:LastNetworkBenchmark = @{
                Timestamp = Get-Date
                AvgPing = $avgPing
                CDN = $results.CDN
                CF = $results.CF
                Google = $results.Google
            }
        })
    }
    
    # Debug & Logging Buttons
    if ($controls['BtnOpenLogFolder']) {
        $controls['BtnOpenLogFolder'].Add_Click({
            $logPath = Join-Path $env:LOCALAPPDATA "TGF5"
            if (-not (Test-Path $logPath)) { New-Item -ItemType Directory -Path $logPath -Force | Out-Null }
            Start-Process "explorer.exe" $logPath
            $controls['StatusText'].Text = "Log-Ordner geöffnet"
        })
    }
    
    if ($controls['BtnExportDebugInfo']) {
        $controls['BtnExportDebugInfo'].Add_Click({
            $controls['StatusText'].Text = "Exportiere Debug-Info..."
            try {
                $debugInfo = @{
                    Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
                    OS = (Get-CimInstance Win32_OperatingSystem).Caption
                    Build = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").CurrentBuild
                    RAM = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
                    CPU = (Get-CimInstance Win32_Processor).Name
                    GPU = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name
                    TGFVersion = "5.0.0"
                    PowerShell = $PSVersionTable.PSVersion.ToString()
                    Admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
                }
                
                $exportPath = Join-Path $env:TEMP "TGF5_Debug_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
                $debugInfo | ConvertTo-Json -Depth 5 | Set-Content $exportPath
                
                [System.Windows.Clipboard]::SetText(($debugInfo | ConvertTo-Json -Depth 5))
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Debug-Info in Zwischenablage kopiert und gespeichert unter:`n{0}") -f $exportPath), "Debug Export", "OK", "Information")
                $controls['StatusText'].Text = "Debug-Info exportiert"
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_), "Debug Export", "OK", "Error")
            }
        })
    }
    
    if ($controls['BtnClearLogs']) {
        $controls['BtnClearLogs'].Add_Click({
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "Alle TGF5 Logs löschen?"), (ConvertTo-TGFClassicDialogText "Logs löschen"), "YesNo", "Question")
            if ($result -eq "Yes") {
                $logPath = Join-Path $env:LOCALAPPDATA "TGF5"
                Get-ChildItem $logPath -Filter "*.log" -ErrorAction SilentlyContinue | Remove-Item -Force
                $controls['DebugLogOutput'].Text = "[Log] Logs gelöscht - $(Get-Date -Format 'HH:mm:ss')"
                $controls['StatusText'].Text = "Logs gelöscht"
            }
        })
    }
    
    # Tweak Health Check Buttons
    if ($controls['BtnCheckTweakHealth']) {
        $controls['BtnCheckTweakHealth'].Add_Click({
            $controls['StatusText'].Text = "🔍 Prüfe Tweak-Status..."
            $controls['TweakHealthStatus'].Text = "⏳ Prüfung läuft..."
            
            $Window.Dispatcher.BeginInvoke([Action]{
                try {
                    $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal-v51.jsonl"
                    if (-not (Test-Path $journalPath)) {
                        $controls['TweakHealthStatus'].Text = "⚠️ Keine Tweaks angewendet"
                        $controls['StatusText'].Text = "Keine Tweaks im Journal"
                        return
                    }
                    
                    $health = Test-TGFTweakIntegrity
                    if (-not $health.Success) { throw $health.Error }
                $controls['TweakHealthStatus'].Text = (ConvertTo-TGFClassicDialogText '{0} geprüft, {1} abweichend, {2} ungeprüft') -f $health.TotalChecked,$health.BrokenTweaks.Count,$health.UnknownCount
                    $controls['StatusText'].Text = $controls['TweakHealthStatus'].Text
                } catch {
                    $controls['TweakHealthStatus'].Text = "❌ Fehler"
                    $controls['StatusText'].Text = "Health Check fehlgeschlagen: $_"
                }
            })
        })
    }
    
    if ($controls['BtnReapplyTweaks']) {
        $controls['BtnReapplyTweaks'].Add_Click({
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicDialogText "Alle Tweaks aus dem Journal neu anwenden?`n`nDies wendet alle zuvor konfigurierten Tweaks erneut an."), (ConvertTo-TGFClassicDialogText "Tweaks neu anwenden"), "YesNo", "Question")
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "♻️ Wende Tweaks neu an..."
                try {
                    $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal-v51.jsonl"
                    if (Test-Path $journalPath) {
                        $ids = @(Get-TGFAppliedTweaks)
                        if (-not $ids.Count) { $controls['StatusText'].Text = 'Keine aktiven Tweaks'; return }
                        $outcome = Invoke-TGFProfileFromData -ProfileData @{ tweaks = $ids }
                        $controls['StatusText'].Text = (ConvertTo-TGFClassicDialogText '{0} angewendet, {1} Fehler, {2} übersprungen') -f $outcome.SuccessCount,$outcome.FailCount,$outcome.SkippedCount
                        Update-TweakCounters
                    }
                } catch {
                    [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
                }
            }
        })
    }
    
    # Both legacy shortcuts open the same explicit Windows repair dialog.
    foreach ($repairButton in @('BtnSFCRepair','BtnResetWU')) {
        if ($controls[$repairButton]) {
            $controls[$repairButton].Add_Click({
                try {
                    . (Join-Path $script:GUIRoot 'WindowsRepairView.ps1')
                    Show-TGFWindowsRepair -Owner $Window
                } catch { $controls['StatusText'].Text = "Reparaturansicht nicht verfügbar: $($_.Exception.Message)" }
            })
        }
    }

    if ($controls['BtnDiskCleanup']) {
        $controls['BtnDiskCleanup'].Add_Click({
            $controls['StatusText'].Text = "[C] Starte Bereinigung..."
            try {
                $tempPaths = @(
                    "$env:TEMP",
                    "$env:SystemRoot\Temp",
                    "$env:LOCALAPPDATA\Microsoft\Windows\INetCache"
                )
                $totalSize = 0
                foreach ($path in $tempPaths) {
                    if (Test-Path $path) {
                        $size = (Get-ChildItem $path -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
                        $totalSize += $size
                        Remove-Item "$path\*" -Recurse -Force -ErrorAction SilentlyContinue
                    }
                }
                $freedMB = [math]::Round($totalSize / 1MB, 1)
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Bereinigung abgeschlossen!`n`n{0} MB freigegeben") -f $freedMB), "Disk Cleanup", "OK", "Information")
                $controls['StatusText'].Text = "✅ $freedMB MB freigegeben"
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicDialogText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicDialogText "Fehler"), "OK", "Error")
            }
        })
    }
    
    $controls['BtnExportSettingsFile'].Add_Click({
        $dialog = New-Object Microsoft.Win32.SaveFileDialog
        $dialog.Filter = 'TGF Einstellungen (*.json)|*.json'
        $dialog.FileName = 'TGF5-Settings.json'
        if ($dialog.ShowDialog()) {
            try {
                $script:Settings | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop
                $controls['StatusText'].Text = 'Einstellungen exportiert'
            } catch { $controls['StatusText'].Text = "Export fehlgeschlagen: $_" }
        }
    })
    $controls['BtnImportSettingsFile'].Add_Click({
        $dialog = New-Object Microsoft.Win32.OpenFileDialog
        $dialog.Filter = 'TGF Einstellungen (*.json)|*.json'
        if ($dialog.ShowDialog()) {
            try {
                $data = Get-Content -LiteralPath $dialog.FileName -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
                $settings = $script:Settings.Clone()
                if ($data.language -notin 'de','en' -or $data.theme -notin 'dark','light') { throw 'Ungültige Einstellungen' }
                $settings.language = $data.language
                $settings.theme = $data.theme
                foreach ($flag in 'createRestorePoints','autoCheckUpdates','showExperimental') {
                    if ($data.$flag -is [bool]) { $settings[$flag] = $data.$flag }
                }
                Save-TGFSettings $settings
                $script:Settings = $settings
                $controls['StatusText'].Text = 'Einstellungen importiert. Änderungen gelten ab dem nächsten Start.'
            } catch { $controls['StatusText'].Text = "Import fehlgeschlagen: $_" }
        }
    })

    # Resolve names off the UI thread. Clear the previous winner before every run.
    $controls['BtnDNSBenchmark2'].Add_Click({
        $script:BestDNS = $null
        $controls['BtnDNSBenchmark2'].IsEnabled = $false
        $controls['BtnDNSApply2'].IsEnabled = $false
        $controls['DNSBenchRunningIndicator'].Visibility = 'Visible'
        $controls['DNSBestResult'].Text = 'Teste DNS-Auflösung…'
        $script:DNSWorker = [PowerShell]::Create()
        $null = $script:DNSWorker.AddScript({
            param($module)
            $ErrorActionPreference = 'Stop'
            . $module
            Measure-TGFDNSProviders | Sort-Object AvgMs
        }).AddArgument((Join-Path $script:ModuleRoot 'core\AppInstaller.ps1'))
        $script:DNSHandle = $script:DNSWorker.BeginInvoke()
        $script:DNSTimer = New-Object Windows.Threading.DispatcherTimer
        $script:DNSTimer.Interval = [TimeSpan]::FromMilliseconds(150)
        $script:DNSTimer.Add_Tick({
            if (-not $script:DNSHandle.IsCompleted) { return }
            $script:DNSTimer.Stop()
            try {
                $results = @($script:DNSWorker.EndInvoke($script:DNSHandle))
                if (-not $results.Count) { throw 'Kein Anbieter beantwortete alle drei Anfragen.' }
                $script:BestDNS = $results[0]
                $controls['DNSBestResult'].Text = "$($results[0].Name) · $($results[0].AvgMs) ms"
                $controls['BtnDNSApply2'].IsEnabled = $true
                $report = ($results | ForEach-Object { "$($_.Name)  $($_.AvgMs) ms" }) -join [Environment]::NewLine
                $report += [Environment]::NewLine + [Environment]::NewLine + 'Dies ist ein Kurztest der Hauptserver. Für Ausfälle, Ersatzserver und den Vergleich mit deiner Konfiguration in der Übersicht „DNS-Benchmark“ öffnen.'
                [Windows.MessageBox]::Show($report, (ConvertTo-TGFClassicDialogText 'DNS · Mittelwert aus drei Anfragen'), 'OK', 'Information') | Out-Null
            } catch {
                $controls['DNSBestResult'].Text = "DNS-Test fehlgeschlagen. $_"
            } finally {
                $script:DNSWorker.Dispose()
                $script:DNSWorker = $null
                $controls['DNSBenchRunningIndicator'].Visibility = 'Collapsed'
                $controls['BtnDNSBenchmark2'].IsEnabled = $true
            }
        })
        $script:DNSTimer.Start()
    })
    $controls['BtnDNSApply2'].IsEnabled = $false
    $controls['BtnDNSApply2'].Add_Click({
        if (-not $script:BestDNS) { return }
        try {
            $adapter = Get-TGFRequiredPhysicalAdapter
            $question = "DNS für $($adapter.Name) auf $($script:BestDNS.Name) setzen? $($script:BestDNS.IP) und $($script:BestDNS.Secondary)"
            if ([Windows.MessageBox]::Show($question,'DNS','YesNo','Question','No') -ne 'Yes') { return }
            $result = Set-TGFDNSProvider -ProviderKey $script:BestDNS.Key -InterfaceIndex $adapter.ifIndex
            if (-not $result.Success) { throw $result.Error }
            $controls['StatusText'].Text = "DNS gesetzt für $($result.Adapter)"
            $controls['CurrentDNSText'].Text = $result.Provider
        } catch { $controls['StatusText'].Text = "DNS-Fehler: $_" }
    })
    $Window.Add_Closed({
        if ($script:BenchTimer) { $script:BenchTimer.Stop() }
        if ($script:BenchPowerShell) {
            $script:BenchSyncHash.CancelRequested = $true
            try { $null = $script:BenchPowerShell.EndInvoke($script:BenchHandle) } catch { Write-Verbose $_ }
            $script:BenchPowerShell.Dispose()
            $script:BenchPowerShell = $null
        }
        if ($script:DNSTimer) { $script:DNSTimer.Stop() }
        if ($script:DNSWorker) { $script:DNSWorker.Stop(); $script:DNSWorker.Dispose(); $script:DNSWorker = $null }
        if ($script:FWTimer) { $script:FWTimer.Stop() }
        if ($script:FWJob -and (Get-Job -Id $script:FWJob.Id -ErrorAction SilentlyContinue)) {
            Remove-Job -Job $script:FWJob -Force -ErrorAction SilentlyContinue
        }
    })

    # Load last benchmark result from local storage
    function Get-TGFLastBenchmarkResult {
        $benchPath = Join-Path $env:LOCALAPPDATA 'TGF5\benchmarks'
        if (-not (Test-Path -LiteralPath $benchPath)) { return }
        $latest = Get-ChildItem -LiteralPath $benchPath -File -Filter 'benchmark_*.json' | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
        if (-not $latest) { return }
        try {
            $saved = Get-Content -LiteralPath $latest.FullName -Raw -Encoding UTF8 | ConvertFrom-TGFProfileJson
            Show-TGFBenchmarkResult $saved
        } catch { $controls['StatusText'].Text = "Benchmark nicht lesbar: $_" }
    }

    # Update tweak counters
    function Update-TweakCounters {
        $catalogPath = Join-Path $script:ModuleRoot "catalog"
        $catalogs = Get-ChildItem $catalogPath -Filter "*.json" -EA SilentlyContinue
        $totalTweaks = 0
        foreach ($cat in $catalogs) {
            $content = Get-Content -LiteralPath $cat.FullName -Encoding UTF8 -Raw | ConvertFrom-Json
            $totalTweaks += $content.tweaks.Count
        }
        $catalogCount = $catalogs.Count
        
        $appliedCount = @(Get-TGFAppliedTweaks).Count
        $list = $controls['RecentChangesList']
        $journal = Join-Path $env:LOCALAPPDATA 'TGF5\journal-v51.jsonl'
        if ($list -and (Test-Path -LiteralPath $journal)) {
            $list.Items.Clear()
            $recent = @(Get-Content -LiteralPath $journal -Tail 8 -Encoding UTF8)
            [array]::Reverse($recent)
            foreach ($line in $recent) {
                try { $entry = $line | ConvertFrom-Json -ErrorAction Stop } catch { continue }
                if (-not $entry.TweakId) { continue }
                $row = New-Object System.Windows.Controls.ListBoxItem
                $row.Foreground = if ($entry.Success) { '#4ade80' } else { '#f87171' }
                $row.Content = "$($entry.Action)  $($entry.TweakId)"
                $row.ToolTip = if ($entry.Success) { [string]$entry.Timestamp } else { $entry.ErrorMessage }
                $null = $list.Items.Add($row)
            }
        }

        $controls['TweakCountTotal'].Text = $totalTweaks.ToString()
        $controls['CatalogCount'].Text = $catalogCount.ToString()
        $controls['TweakCountActive'].Text = $appliedCount.ToString()
        $controls['AppliedCounter'].Text = "✓ $appliedCount Angewendet"
        $catalogLabel = if ($script:UseGermanCounter -or $script:CurrentLang -eq "de") { "Kataloge" } else { "Catalogs" }
        $controls['TweakCounter'].Text = "$totalTweaks Tweaks | $catalogCount $catalogLabel | $appliedCount Aktiv"
    }
    
    # Initialize counters
    Update-TweakCounters
    
    # Load last benchmark result
    Get-TGFLastBenchmarkResult
    
    # Compatibility check results (global)
    $script:CompatibilityResult = $null
    $script:CompatibilityChecked = $false
    $script:LeaderboardLoaded = $false
    $script:NetworkLeaderboardLoaded = $false
    $script:PluginsLoaded = $false
    $script:NewsLoaded = $false
    
    # Auto-load content when tabs are selected
    $controls['MainTabControl'].Add_SelectionChanged({
        param($sender, $eventArgs)
        try {
            if ($eventArgs.OriginalSource -ne $sender) { return }
            $selectedTab = $controls['MainTabControl'].SelectedItem
            if (-not $selectedTab) { return }
            
            $tabName = ""
            $tabHeader = ""
            try { $tabName = if ($selectedTab.Name) { $selectedTab.Name.ToString() } else { "" } } catch { }
            try { $tabHeader = if ($selectedTab.Header) { $selectedTab.Header.ToString() } else { "" } } catch { }
            
            # TWEAKS TAB - Run compatibility check synchronously with popup
            if (($tabName -eq "TabTweaks" -or $tabHeader -match "Tweaks") -and -not $script:CompatibilityChecked) {
                $controls['StatusText'].Text = "Prüfe Kompatibilität…"
                
                try {
                    $script:CompatibilityResult = Get-TGFSystemCompatibility
                    
                    if (-not $script:CompatibilityResult.Success) { throw 'Kompatibilitätsprüfung nicht möglich' }
                    $script:CompatibilityChecked = $true
                    if ($controls['CategoryList'].SelectedItem) {
                        Update-TweakList $controls['CategoryList'].SelectedItem.Tag
                        Update-TGFVisibleSelection
                    }
                    if ($script:CompatibilityResult) {
                        $unsafeTweaks = @($script:CompatibilityResult.UnsafeTweaks)
                        $warnings = @($script:CompatibilityResult.Warnings)
                        
                        if ($unsafeTweaks.Count -gt 0) {
                            $msg = "KOMPATIBILITAETS-CHECK`n`n"
                            $msg += "Folgende Software wurde erkannt:`n"
                            
                            foreach ($w in ($warnings | Select-Object -Unique -First 10)) {
                                $msg += "`n- $w"
                            }
                            
                            $msg += "`n`n$($unsafeTweaks.Count) Tweak-Muster werden ROT markiert!`n"
                            $msg += "Diese Tweaks koennten deine Software beschaedigen."
                            
                            [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicDialogText "Kompatibilitaets-Warnung"), "OK", "Warning")
                            $controls['StatusText'].Text = "$($unsafeTweaks.Count) inkompatible Tweaks"
                        } else {
                            $controls['StatusText'].Text = "Keine bekannten Konflikte gefunden"
                        }
                    } else {
                        $controls['StatusText'].Text = "Tweaks bereit"
                    }
                } catch {
                    $controls['StatusText'].Text = "Kompatibilitätsprüfung fehlgeschlagen"
                }
            }
            
            # PLUGINS TAB - Load plugins and store (always refresh)
            elseif ($tabName -eq "TabPlugins" -or $tabHeader -match "Plugins") {
                $controls['StatusText'].Text = "Lade Plugins und Store..."
                $Window.Dispatcher.BeginInvoke([Action]{
                    try {
                        Update-TGFInstalledPlugins
                        $controls['BtnBrowseStore'].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
                    } catch { $controls['StatusText'].Text = "Plugin-Fehler: $_" }
                })
            }

            # NEWS TAB - Load news (always refresh)
            elseif ($tabName -eq "TabNews" -or $tabHeader -match "News|Neuigkeiten") {
                $controls['StatusText'].Text = "Lade News..."
                $Window.Dispatcher.BeginInvoke([Action]{
                    try {
                        $url = "https://tp5.tgfsense.work/news"
                        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
                        $newsResponse = $response.Content | ConvertFrom-Json
                        $newsItems = if ($newsResponse.items) { $newsResponse.items } else { $newsResponse }
                        
                        if ($newsItems -and $controls['NewsContainer']) {
                            $controls['NewsContainer'].Children.Clear()
                            $isDE = $script:CurrentLang -eq "de"
                            
                            foreach ($item in ($newsItems | Select-Object -First 10)) {
                                $card = New-Object System.Windows.Controls.Border
                                $card.Background = $script:BrushConverter.ConvertFromString("#1e1e1e")
                                $card.CornerRadius = New-Object System.Windows.CornerRadius(8)
                                $card.Padding = New-Object System.Windows.Thickness(15)
                                $card.Margin = New-Object System.Windows.Thickness(0,0,0,10)
                                
                                # Color based on type
                                $badgeColor = switch ($item.type) {
                                    "RELEASE" { if ($script:IsDarkMode) { "#FF893E" } else { "#A44300" } }
                                    "UPDATE" { "#3b82f6" }
                                    "FEATURE" { "#22c55e" }
                                    "INFO" { "#8b5cf6" }
                                    "WARNING" { "#f59e0b" }
                                    default { "#9333ea" }
                                }
                                $card.BorderBrush = $script:BrushConverter.ConvertFromString($badgeColor)
                                $card.BorderThickness = New-Object System.Windows.Thickness(0,0,0,3)
                                
                                $stack = New-Object System.Windows.Controls.StackPanel
                                
                                # Icon + Title
                                $titleText = if ($isDE -and $item.titleDE) { $item.titleDE } elseif ($item.title) { $item.title } else { "News" }
                                $iconText = if ($item.icon) { "$($item.icon) " } else { "" }
                                $title = New-Object System.Windows.Controls.TextBlock
                                $title.Text = "$iconText$titleText"
                                $title.Foreground = $script:BrushConverter.ConvertFromString($badgeColor)
                                $title.FontWeight = "Bold"
                                $title.FontSize = 16
                                $stack.Children.Add($title)
                                
                                # Date
                                $date = New-Object System.Windows.Controls.TextBlock
                                $date.Text = $item.date
                                $date.Foreground = $script:BrushConverter.ConvertFromString("#6b7280")
                                $date.FontSize = 11
                                $date.Margin = New-Object System.Windows.Thickness(0,5,0,0)
                                $stack.Children.Add($date)
                                
                                # Content
                                $contentText = if ($isDE -and $item.content) { $item.content } elseif ($item.contentEN) { $item.contentEN } else { $item.content }
                                $desc = New-Object System.Windows.Controls.TextBlock
                                $desc.Text = $contentText
                                $desc.Foreground = $script:BrushConverter.ConvertFromString("#d1d5db")
                                $desc.TextWrapping = "Wrap"
                                $desc.Margin = New-Object System.Windows.Thickness(0,8,0,0)
                                $stack.Children.Add($desc)
                                
                                $card.Child = $stack
                                $controls['NewsContainer'].Children.Add($card)
                            }
                            $controls['StatusText'].Text = "$($newsItems.Count) News geladen"
                        }
                    } catch {
                        $controls['StatusText'].Text = "News: Offline - $_"
                    }
                })
            }
            
            # DEFAULT - Just show ready
            else {
                $controls['StatusText'].Text = "Bereit"
            }
        } catch {
            # Silently ignore errors
        }
    })
    
    # ToolsSubTabs SelectionChanged - Auto-load Tasks/Firewall
    if ($controls['ToolsSubTabs']) {
        $controls['ToolsSubTabs'].Add_SelectionChanged({
            param($sender, $e)
            try {
                $selectedTab = $sender.SelectedItem
                if (-not $selectedTab) { return }
                $tabHeader = if ($selectedTab.Header) { $selectedTab.Header.ToString() } else { "" }
                
                # Tasks Sub-Tab
                if ($tabHeader -match "Tasks" -and -not $script:TasksAutoLoaded) {
                    $script:TasksAutoLoaded = $true
                    & $script:PopulateTaskList $script:CurrentTaskFilter
                }

                # Apps Sub-Tab - Auto-load Gaming category
                if ($tabHeader -match "Apps" -and -not $script:AppsAutoLoaded) {
                    $script:AppsAutoLoaded = $true
                    Write-Host "[DEBUG] Auto-loading Apps..."
                    if ($script:PopulateAppList) {
                        & $script:PopulateAppList "Gaming"
                    }
                }
                
                # Firewall Sub-Tab - Simple async load
                if ($tabHeader -match "Firewall" -and -not $script:FirewallAutoLoaded) {
                    $script:FirewallAutoLoaded = $true
                    & $script:PopulateFirewallList $script:CurrentFWFilter
                }
            } catch { $controls['StatusText'].Text = "Fehler beim Laden: $_" }
        })
    }
    $script:TasksAutoLoaded = $false
    $script:FirewallAutoLoaded = $false
    $script:AppsAutoLoaded = $false
    
    # Initialize - Load categories
    try {
        Get-TGFCategories
    } catch {
        Write-Warning "Get-TGFCategories error: $_"
    }
    
    # Startup Check - Verify applied tweaks are still active
    $controls['StatusText'].Text = "Bereit"
    

    # ═══════════════════════════════════════════════════════════════════════════════
    # LOAD MODULAR TAB EVENT HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    # Import tab-specific event handlers (Tools, Hardcore, Profile)
    . (Join-Path $script:GUIRoot "MainWindow.TabHandlers.ps1")
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # INITIALIZE NEW TABS ON LOAD
    # ═══════════════════════════════════════════════════════════════════════════════
    
    $null = $Window.Dispatcher.InvokeAsync({
        try {
            # Check package manager status
            try {
                $pmStatus = Get-TGFPackageManagerStatus
                if ($pmStatus -and $controls['WinGetStatus'] -and $controls['WinGetStatus'].Child) {
                    $controls['WinGetStatus'].Child.Text = if ($pmStatus.WinGet) { "WinGet: OK" } else { "WinGet: Nicht installiert" }
                    $controls['WinGetStatus'].Child.Foreground = if ($pmStatus.WinGet) { $script:BrushConverter.ConvertFromString("#22c55e") } else { $script:BrushConverter.ConvertFromString("#ef4444") }
                }
                if ($pmStatus -and $controls['ChocoStatus'] -and $controls['ChocoStatus'].Child) {
                    $controls['ChocoStatus'].Child.Text = if ($pmStatus.Chocolatey) { "Chocolatey: OK" } else { "Chocolatey: Nicht installiert" }
                    $controls['ChocoStatus'].Child.Foreground = if ($pmStatus.Chocolatey) { $script:BrushConverter.ConvertFromString("#22c55e") } else { $script:BrushConverter.ConvertFromString("#ef4444") }
                }
            } catch { }
            
            # Load initial app category
            try { if ($script:PopulateAppList) { & $script:PopulateAppList "Gaming" } } catch { }
            
            # Load DNS providers
            try { if ($script:PopulateDNSProviders) { & $script:PopulateDNSProviders } } catch { }
            
            # Initialize Profile Manager
            try {
                if ($script:RefreshCustomProfiles) { & $script:RefreshCustomProfiles }
            } catch { }
            
            # Show current DNS
            try {
                $currentDNS = @(Get-TGFCurrentDNS)
                if ($controls['CurrentDNSText']) {
                    if ($currentDNS -and $currentDNS.Count -gt 0 -and $currentDNS[0] -and $currentDNS[0].DNSServers) {
                        $controls['CurrentDNSText'].Text = $currentDNS[0].DNSServers -join ", "
                    } else {
                        $controls['CurrentDNSText'].Text = "DHCP (Automatisch)"
                    }
                }
            } catch { }
        } catch {
            Write-Warning "Init callback error: $_"
        }
    }, [System.Windows.Threading.DispatcherPriority]::Background)
    
    $awardsButton=$Window.FindName('BtnDashboardAwards')
    if($awardsButton){$awardsButton.Add_Click({
        try{
            . (Join-Path $script:ModuleRoot 'core\SocialFeatures.ps1')
            . (Join-Path $script:GUIRoot 'AchievementView.ps1')
            if(!(Get-Command Test-TGFCompleteBenchmark -ErrorAction SilentlyContinue)){. (Join-Path $script:ModuleRoot 'core\BenchmarkEngine.ps1')}
            $journal=@()
            $journalFile=$script:Config.JournalPath
            if(Test-Path -LiteralPath $journalFile -PathType Leaf){
                $file=Get-Item -LiteralPath $journalFile -Force
                if($file.Length -gt 8MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid journal file.'}
                $journal=@(foreach($line in Get-Content -LiteralPath $journalFile -Encoding UTF8){
                    if($line.Trim()){ $line | ConvertFrom-Json -ErrorAction Stop }
                })
            }
            $results=@(foreach($file in Get-ChildItem -LiteralPath $script:BenchmarkConfig.ResultsPath -Filter 'benchmark_*.json' -File -ErrorAction SilentlyContinue){
                if($file.Length -gt 2MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
                try {Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop}
                catch {Write-Verbose "Invalid benchmark: $($file.Name)"}
            })
            $comparison=Update-TGFDashboardComparison
            Show-TGFAchievementView -Owner $Window -JournalEntries $journal -BenchmarkResults $results -Events @(Get-TGFVerifiedAchievementEvents) -Comparison $comparison -Language $script:CurrentLang
        } catch { $controls['StatusText'].Text=$_.Exception.Message }
    })}
    $shareButton=$Window.FindName('BtnDashboardShare')
    if($shareButton){$shareButton.Add_Click({
        try{
            if(-not (Get-Command Compare-TGFBenchmarks -ErrorAction SilentlyContinue)){. (Join-Path $script:ModuleRoot 'core\BenchmarkEngine.ps1')}
            $comparison=Compare-TGFBenchmarks
            if(-not $comparison.Success){throw $comparison.Message}
            $shareText="TGF 5.0 benchmark · $($comparison.Before.TotalScore) → $($comparison.After.TotalScore) · $($comparison.PercentChange.Total)%"
            Set-Clipboard -Value $shareText
            $controls['StatusText'].Text=if($script:CurrentLang -eq 'en'){'Comparison copied. No hardware details included.'}else{'Vergleich kopiert. Keine Hardwaredaten enthalten.'}
        }catch{$controls['StatusText'].Text=$_.Exception.Message}
    })}
    $null=Update-TGFDashboardComparison
    # The tour is informational and starts automatically only on the first normal GUI launch.
    $tourPath=Join-Path $script:GUIRoot 'OnboardingTour.ps1'
    $tourButton=$Window.FindName('BtnDashboardTour')
    if($tourButton -and (Test-Path -LiteralPath $tourPath -PathType Leaf)){
        . $tourPath
        $tourButton.Add_Click({. $tourPath; $null=Show-TGFOnboardingTour -Controls $controls -Language $script:CurrentLang -Owner $Window})
        $tourMarker=Join-Path $env:LOCALAPPDATA 'TGF5\onboarding-v1.done'
        if(Test-TGFOnboardingAutoStart -MarkerExists ([bool](Test-Path -LiteralPath $tourMarker)) -SkipModeSelection ([bool]$SkipModeSelection) -BeginnerMode ([bool]$BeginnerMode)){
                $Window.Add_ContentRendered({
                    if(Test-Path -LiteralPath $tourMarker){return}
                    try{. $tourPath; $null=Show-TGFOnboardingTour -Controls $controls -Language $script:CurrentLang -Owner $Window
                        $null=New-Item -ItemType Directory -Path (Split-Path -Parent $tourMarker) -Force
                        $stream=[IO.File]::Open($tourMarker,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$stream.Dispose()
                    }catch{Write-Warning "Tour: $($_.Exception.Message)"}
                })
        }
    }
    # Show window
    $Window.ShowDialog() | Out-Null
}

# Export (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function Start-TGFGui
}
