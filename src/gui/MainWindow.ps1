#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - WPF GUI
.DESCRIPTION
    Modern WPF-based graphical user interface for TGF Tuning Pack 5.0
.NOTES
    Author: TheGeekFreaks Team - Alex
    Version: 5.0.3
#>

param(
    [string]$Language = "de",
    [switch]$BeginnerMode,
    [switch]$SkipModeSelection
)

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$script:GUIRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Import core modules
. (Join-Path $script:ModuleRoot "core\SecretManager.ps1")
. (Join-Path $script:ModuleRoot "core\TweakEngine.ps1")
. (Join-Path $script:ModuleRoot "core\SystemProbe.ps1")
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
$script:SettingsPath = Join-Path $script:ModuleRoot "config\settings.json"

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
    if (Test-Path $script:SettingsPath) {
        try {
            $loaded = Get-Content $script:SettingsPath -Raw | ConvertFrom-Json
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
    
    $Settings | ConvertTo-Json -Depth 10 | Set-Content $script:SettingsPath -Encoding UTF8
}

# Load current settings
$script:Settings = Get-TGFSettings

# Load language
function Get-Strings {
    param([string]$Lang = "en")
    $langFile = Join-Path $script:ModuleRoot "i18n\$Lang.json"
    if (-not (Test-Path $langFile)) { $langFile = Join-Path $script:ModuleRoot "i18n\en.json" }
    return Get-Content $langFile -Raw | ConvertFrom-Json
}

$script:Strings = Get-Strings -Lang $Language
$script:CurrentLanguage = $Language
$script:IsBeginnerMode = $BeginnerMode

# Theme colors based on saved settings
$isDarkTheme = ($script:Settings.theme -eq "dark")

# Color definitions
$script:theme = if ($isDarkTheme) {
    @{
        PrimaryBg = "#0d0d0d"; SecondaryBg = "#1a1a1a"; CardBg = "#242424"
        TextPrimary = "#ffffff"; TextSecondary = "#9ca3af"; TextMuted = "#6b7280"
        BorderColor = "#374151"; HeaderBg = "#0d0d0d"; AccentColor = "#9333ea"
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
        
        <Grid Grid.Row="1" Margin="30">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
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
                       Foreground="$($script:theme.TextPrimary)" HorizontalAlignment="Center" Margin="0,10,0,10"/>
            <TextBlock Grid.Row="2" Text="$($strings.Question)" FontSize="16" 
                       Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,0,0,25"/>
            
            <StackPanel Grid.Row="3" VerticalAlignment="Center">
                <Button x:Name="BtnBeginner" Margin="0,0,0,10" Padding="15,12" Background="$($script:theme.SecondaryBg)" BorderThickness="1" BorderBrush="$($script:theme.BorderColor)" Cursor="Hand">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="🛡️" FontSize="28" Foreground="#22c55e" VerticalAlignment="Center" Margin="0,0,15,0"/>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="$($strings.BeginnerTitle)" FontSize="16" FontWeight="Bold" Foreground="#22c55e"/>
                            <TextBlock Text="$($strings.BeginnerDesc)" FontSize="11" Foreground="$($script:theme.TextSecondary)" Margin="0,3,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Button>
                <Button x:Name="BtnPro" Margin="0,0,0,10" Padding="15,12" Background="$($script:theme.SecondaryBg)" BorderThickness="1" BorderBrush="$($script:theme.BorderColor)" Cursor="Hand">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="⚡" FontSize="28" Foreground="#ec4899" VerticalAlignment="Center" Margin="0,0,15,0"/>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="$($strings.ProTitle)" FontSize="16" FontWeight="Bold" Foreground="#ec4899"/>
                            <TextBlock Text="$($strings.ProDesc)" FontSize="11" Foreground="$($script:theme.TextSecondary)" Margin="0,3,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Button>
                <Button x:Name="BtnCli" Padding="15,12" Background="$($script:theme.SecondaryBg)" BorderThickness="1" BorderBrush="$($script:theme.BorderColor)" Cursor="Hand">
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="💻" FontSize="28" Foreground="#6366f1" VerticalAlignment="Center" Margin="0,0,15,0"/>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="$($strings.CliTitle)" FontSize="16" FontWeight="Bold" Foreground="#6366f1"/>
                            <TextBlock Text="$($strings.CliDesc)" FontSize="11" Foreground="$($script:theme.TextSecondary)" Margin="0,3,0,0"/>
                        </StackPanel>
                    </StackPanel>
                </Button>
                
                <!-- Disclaimer Warning -->
                <Border Background="#1a1a2e" BorderBrush="#f59e0b" BorderThickness="1" CornerRadius="6" Padding="12" Margin="0,20,0,0">
                    <TextBlock Text="$($strings.Disclaimer)" Foreground="#f59e0b" FontSize="11" TextWrapping="Wrap" TextAlignment="Center"/>
                </Border>
            </StackPanel>
        </Grid>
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
                        "Bewertung gesendet",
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
    $autoDesc = if ($Lang -eq "de") { 
        "Scannt CPU, GPU, RAM, Netzwerk und Software automatisch.`nWendet die optimalen Tweaks für dein System an.`n⏱️ ~3-5 Minuten | 🛡️ Sicher | 🔄 Backup inkl."
    } else { 
        "Automatically scans CPU, GPU, RAM, network and software.`nApplies optimal tweaks for your system.`n⏱️ ~3-5 minutes | 🛡️ Safe | 🔄 Backup incl."
    }
    $questionsLabel = if ($Lang -eq "de") { "📝 Fragen-Wizard" } else { "📝 Question Wizard" }
    $questionsDesc = if ($Lang -eq "de") { 
        "Beantworte 15 Fragen für eine personalisierte Optimierung.`nMehr Kontrolle über jeden einzelnen Tweak.`n⏱️ ~5-10 Minuten | Interaktiv"
    } else { 
        "Answer 15 questions for personalized optimization.`nMore control over each individual tweak.`n⏱️ ~5-10 minutes | Interactive"
    }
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
                    <GradientStop Color="#db2777" Offset="1"/>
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
    
    $script:SelectedMode = "auto"
    
    $modeWindow.FindName('BtnSelect').Add_Click({
        if ($modeWindow.FindName('OptAuto').IsChecked) {
            $script:SelectedMode = "auto"
        } else {
            $script:SelectedMode = "questions"
        }
        $modeWindow.Close()
    })
    
    $modeWindow.ShowDialog() | Out-Null
    
    # ═══════════════════════════════════════════════════════════════════════════
    # AUTO-TUNER MODE: Run Smart Optimization
    # ═══════════════════════════════════════════════════════════════════════════
    if ($script:SelectedMode -eq "auto") {
        # Load SystemProbe
        $probePath = Join-Path $script:ModuleRoot "core\SystemProbe.ps1"
        if (Test-Path $probePath) {
            . $probePath
        }
        
        # Show progress dialog
        $progressTitle = if ($Lang -eq "de") { "🥋 Smart Optimization läuft..." } else { "🥋 Smart Optimization running..." }
        $result = [System.Windows.MessageBox]::Show(
            $(if ($Lang -eq "de") {
                "Der Auto-Tuner wird jetzt dein System scannen und optimieren.`n`n" +
                "• CPU, GPU, RAM und Speicher analysieren`n" +
                "• Netzwerkadapter optimieren`n" +
                "• Installierte Software erkennen`n" +
                "• Optimale Tweaks anwenden`n" +
                "• Backup erstellen`n`n" +
                "Dies kann 3-5 Minuten dauern. Fortfahren?"
            } else {
                "The Auto-Tuner will now scan and optimize your system.`n`n" +
                "• Analyze CPU, GPU, RAM and storage`n" +
                "• Optimize network adapters`n" +
                "• Detect installed software`n" +
                "• Apply optimal tweaks`n" +
                "• Create backup`n`n" +
                "This may take 3-5 minutes. Continue?"
            }),
            $progressTitle,
            "YesNo",
            "Question"
        )
        
        if ($result -eq "Yes") {
            # Run optimization
            $optResult = Invoke-TGFSmartOptimization
            
            if ($optResult.Success) {
                [System.Windows.MessageBox]::Show(
                    $(if ($Lang -eq "de") {
                        "✅ Optimierung abgeschlossen!`n`n" +
                        "Angewendete Tweaks: $($optResult.AppliedTweaks.Count)`n" +
                        "Übersprungen: $($optResult.SkippedTweaks.Count)`n`n" +
                        "Erkannte Konfiguration:`n• $($optResult.Profile.Reasons -join "`n• ")`n`n" +
                        "Backup: $($optResult.BackupPath)"
                    } else {
                        "✅ Optimization complete!`n`n" +
                        "Applied Tweaks: $($optResult.AppliedTweaks.Count)`n" +
                        "Skipped: $($optResult.SkippedTweaks.Count)`n`n" +
                        "Detected Configuration:`n• $($optResult.Profile.Reasons -join "`n• ")`n`n" +
                        "Backup: $($optResult.BackupPath)"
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
            $optionsXaml += "<RadioButton x:Name=`"Opt$i`" Content=`"$($opt.Label)`" GroupName=`"Q$($q.Id)`" Foreground=`"#e5e7eb`" FontSize=`"14`" Margin=`"0,8,0,0`"/>`n"
            $i++
        }
        
        $wizardXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Setup Wizard - Frage $($q.Id)/$($questions.Count)" Height="450" Width="550"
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
                <ProgressBar x:Name="Progress" Height="4" Margin="0,10,0,0" Background="#374151" Foreground="#9333ea" Value="$([math]::Round($q.Id / $questions.Count * 100))" Maximum="100"/>
            </StackPanel>
        </Border>
        
        <!-- Question -->
        <Border Grid.Row="1" Margin="30">
            <StackPanel>
                <TextBlock Text="Frage $($q.Id) von $($questions.Count)" Foreground="$($script:theme.TextSecondary)" FontSize="12" Margin="0,0,0,10"/>
                <TextBlock Text="$($q.Question)" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" TextWrapping="Wrap" Margin="0,0,0,20"/>
                <StackPanel x:Name="OptionsPanel">
                    $optionsXaml
                </StackPanel>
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
    $recommendedProfile = Get-RecommendedProfile -Answers $answers -Tags $allTags
    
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
            <TextBlock Text="$($recommendedProfile.TweakCount) Tweaks werden angewendet" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,0,0,30"/>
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
    
    $resultWindow.ShowDialog() | Out-Null
    
    if ($script:ApplyProfile) {
        # Apply the recommended profile with compatibility filtering
        try {
            New-TGFRestorePoint -Description "TGF5 Wizard - Vor $($recommendedProfile.Name)" | Out-Null
            
            # Pass compatibility result to filter out incompatible tweaks
            $profileResult = Invoke-TGFProfile -ProfileName $recommendedProfile.Name -CreateRestorePoint -CompatibilityResult $script:CompatibilityResult
            
            # Show summary of skipped tweaks if any
            if ($profileResult.SkippedCount -gt 0) {
                $skippedMsg = "⚠️ $($profileResult.SkippedCount) Tweaks wurden übersprungen`n"
                $skippedMsg += "(inkompatibel mit deiner Software)`n`n"
                foreach ($skipped in $profileResult.SkippedTweaks) {
                    $skippedMsg += "• $($skipped.Name)`n"
                }
                [System.Windows.MessageBox]::Show($skippedMsg, "Übersprungene Tweaks", "OK", "Information")
            }
        } catch {
            # Silent fail - will show in main GUI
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
            Start-Process powershell -ArgumentList "-NoExit -ExecutionPolicy Bypass -File `"$cliPath`" -Mode CLI"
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
                
                [System.Windows.MessageBox]::Show($msg, "Kompatibilitäts-Check", "OK", "Warning")
            } else {
                [System.Windows.MessageBox]::Show("✅ Kompatibilitäts-Check abgeschlossen!`n`nKeine Inkompatibilitäten erkannt.`nAlle Tweaks sind sicher für dein System.", "Kompatibilitäts-Check", "OK", "Information")
            }
        } catch {
            Write-Warning "Compatibility check failed: $_"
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
    } catch {
        Write-Error "XAML PARSING ERROR: $($_.Exception.Message)"
        Write-Error "Inner Exception: $($_.Exception.InnerException.Message)"
        return
    }
    
    # Get controls
    $controls = @{}
    $controlNames = @(
        'ModeLabel', 'LanguageSelector', 'HelpBtn', 'SettingsBtn', 'ThemeToggle', 'LogoImage',
        'SysOS', 'SysCPU', 'SysGPU', 'SysRAM',
        'BtnSmartOptimize', 'SmartOptTitle', 'SmartOptDesc', 'SmartOptTag1', 'SmartOptTag2', 'SmartOptTag3',
        'BtnQuickGaming', 'BtnQuickPrivacy', 'BtnQuickDebloat', 'BtnCreateBackup', 'BtnRestorePoint', 'BtnStartWizard', 'BtnCheckAppUpdate',
        'RecentChangesList', 'TweakSearch', 'CategoryList', 'TweakList',
        'BtnSelectAll', 'BtnDeselectAll', 'BtnDryRun', 'BtnApplySelected', 'BtnRollbackAll',
        'BtnProfileSanft2', 'BtnProfileGaming2', 'BtnProfilePrivacy2', 'BtnProfileAudio2',
        'BtnProfileLatency2', 'BtnProfileDebloat2', 'BtnProfileWorkstation2', 'BtnProfileUltimate2',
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
        'BtnBenchmarkBefore', 'BtnBenchmarkAfter', 'BtnBenchmarkCompare', 'BtnBenchmarkCancel',
        'BenchCPU', 'BenchGPU', 'BenchDisk', 'BenchRAM', 'BenchLatency', 'BenchTotal',
        'LeaderboardList', 'BtnLoadLeaderboard', 'BtnUploadScore', 'ChkShareTweaks',
        'BtnSysLBAll', 'BtnSysLBWeek', 'BtnSysLBMonth', 'BtnNetLBAll', 'BtnNetLBWeek', 'BtnNetLBMonth',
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
        'NetworkLeaderboardList', 'BtnLoadNetworkLeaderboard', 'BtnUploadNetworkScore',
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
    $script:CurrentLang = $Language  # Use the actual Language parameter
    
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
        $controls['BtnBrowseStore'].Content = "🛒 Community Store"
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
        if ($langSelector) { $langSelector.SelectedIndex = 1 }
        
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
            $catalog = Get-TGFTweakCatalog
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
                $fgColor = if ($script:IsDarkMode) { "#e5e7eb" } else { "#1a1a1a" }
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
            $catalog = Get-TGFTweakCatalog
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
            $itemBorder.Tag = $tweak.Id
            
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
                    $probeBlock = [ScriptBlock]::Create($tweak.ProbeCommand)
                    $isActive = [bool](& $probeBlock 2>$null)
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
            $statusIcon.ToolTip = if ($isActive) { "Aktiv" } else { "Inaktiv" }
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
            $item.VerticalAlignment = "Center"
            $item.Margin = New-Object System.Windows.Thickness(10,0,0,0)
            $item.Style = $Window.FindResource("ToggleSwitch")
            
            # Set IsChecked based on actual tweak status (from journal)
            try {
                $item.IsChecked = Test-TGFTweakApplied -TweakId $tweak.Id
            } catch {
                $item.IsChecked = $false
            }
            
            # Add event handlers for direct apply/undo
            $item.Add_Checked({
                $toggledTweakId = $this.Tag
                $catalog = Get-TGFTweakCatalog
                $toggledTweak = $catalog | Where-Object { $_.Id -eq $toggledTweakId } | Select-Object -First 1
                
                if ($toggledTweak) {
                    # Disable toggle during operation to prevent race conditions
                    $this.IsEnabled = $false
                    try {
                        $controls['StatusText'].Text = "Wende an: $($toggledTweak.Name)..."
                        $applyResult = Invoke-TGFApply -Tweak $toggledTweak
                        
                        if ($applyResult.Success) {
                            $controls['StatusText'].Text = "✅ $($toggledTweak.Name) angewendet"
                        } else {
                            $controls['StatusText'].Text = "❌ Fehler: $($applyResult.Error)"
                            $this.IsChecked = $false
                        }
                    } catch {
                        $controls['StatusText'].Text = "❌ Fehler: $_"
                        $this.IsChecked = $false
                    } finally {
                        $this.IsEnabled = $true
                    }
                }
            })
            
            $item.Add_Unchecked({
                $toggledTweakId = $this.Tag
                $catalog = Get-TGFTweakCatalog
                $toggledTweak = $catalog | Where-Object { $_.Id -eq $toggledTweakId } | Select-Object -First 1
                
                if ($toggledTweak) {
                    # Disable toggle during operation to prevent race conditions
                    $this.IsEnabled = $false
                    try {
                        $controls['StatusText'].Text = "Rückgängig: $($toggledTweak.Name)..."
                        $undoResult = Invoke-TGFUndo -Tweak $toggledTweak
                        
                        if ($undoResult.Success) {
                            $controls['StatusText'].Text = "✅ $($toggledTweak.Name) zurückgesetzt"
                        } else {
                            $controls['StatusText'].Text = "❌ Fehler: $($undoResult.Error)"
                            $this.IsChecked = $true
                        }
                    } catch {
                        $controls['StatusText'].Text = "❌ Fehler: $_"
                        $this.IsChecked = $true
                    } finally {
                        $this.IsEnabled = $true
                    }
                }
            })
            
            [System.Windows.Controls.Grid]::SetColumn($item, 2)
            $itemGrid.Children.Add($item) | Out-Null
            
            $itemBorder.Child = $itemGrid
            
            # Create rich tooltip with both languages
            $tooltipPanel = New-Object System.Windows.Controls.StackPanel
            $tooltipPanel.MaxWidth = 400
            
            # Title
            $titleBlock = New-Object System.Windows.Controls.TextBlock
            $titleBlock.Text = $tweak.Name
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
            $riskText = switch ($(if ($tweak.Risk) { $tweak.Risk.ToString() } else { "Safe" })) { "Safe" { "Sicher" } "Fast" { "Schnell" } "Experimental" { "Experimentell" } default { "Unbekannt" } }
            $tagsText = if ($tweak.Tags) { ($tweak.Tags -join ", ") } else { "-" }
            $infoBlock.Text = "`n⚠️ Risiko: $riskText`n🏷️ Tags: $tagsText"
            $infoBlock.Foreground = [System.Windows.Media.Brushes]::Gray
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
                $tooltip.Background = $script:BrushConverter.ConvertFromString("#1a1a1a")
                $tooltip.BorderBrush = $script:BrushConverter.ConvertFromString("#9333ea")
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
                }
            }
        } catch {
            Write-Warning "CategoryList SelectionChanged error: $_"
        }
    })
    
    # Tweak Search functionality
    $controls['TweakSearch'].Add_TextChanged({
        $searchText = $controls['TweakSearch'].Text.ToLower()
        if ($searchText.Length -lt 2) {
            # Show all items if search is too short
            foreach ($item in $controls['TweakList'].Items) {
                $item.Visibility = "Visible"
            }
            return
        }
        
        foreach ($item in $controls['TweakList'].Items) {
            if ($item -is [System.Windows.Controls.Border]) {
                $grid = $item.Child
                $nameText = $grid.Children | Where-Object { $_ -is [System.Windows.Controls.TextBlock] } | Select-Object -First 1
                $content = if ($nameText) { $nameText.Text.ToLower() } else { "" }
                $tooltip = if ($item.ToolTip) { $item.ToolTip.Content.ToString().ToLower() } else { "" }
                if ($content -match $searchText -or $tooltip -match $searchText) {
                    $item.Visibility = "Visible"
                } else {
                    $item.Visibility = "Collapsed"
                }
            }
        }
    })
    
    # Helper function to run profile async
    function Invoke-ProfileAsync {
        param([string]$ProfileName, [string]$StatusControl, [object]$Window)
        
        $controls['StatusText'].Text = "Wende $ProfileName Profil an..."
        $Window.Dispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
        
        try {
            $result = Invoke-TGFProfile -ProfileName $ProfileName -CreateRestorePoint
            if ($result.Success) {
                $controls['StatusText'].Text = "$ProfileName Profil angewendet! ($($result.SuccessCount) Tweaks)"
            } else {
                $controls['StatusText'].Text = "$ProfileName - $($result.SuccessCount) OK, $($result.FailCount) Fehler"
            }
        } catch {
            $controls['StatusText'].Text = "Fehler: $_"
        }
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # 🥋 SMART OPTIMIZATION - System-Specific Auto-Tuning
    # ═══════════════════════════════════════════════════════════════════════════════
    if ($controls['BtnSmartOptimize']) {
        $controls['BtnSmartOptimize'].Add_Click({
            # Show confirmation dialog with warning
            $lang = if ($controls['LanguageSelector'].SelectedIndex -eq 0) { "DE" } else { "EN" }
            
            $title = if ($lang -eq "DE") { "System-Spezifische Optimierung" } else { "System-Specific Optimization" }
            $message = if ($lang -eq "DE") {
                "Diese Funktion wird dein System vollständig analysieren und automatisch die optimalen Tweaks anwenden.`n`n" +
                "Was wird gescannt:`n" +
                "• CPU, GPU, RAM, Speicher`n" +
                "• Netzwerkadapter (NIC)`n" +
                "• Installierte Software (Games, Creative Apps, Dev Tools)`n" +
                "• Windows-Einstellungen`n`n" +
                "⏱️ Geschätzte Dauer: 3-5 Minuten`n" +
                "🛡️ Ein Backup wird automatisch erstellt`n`n" +
                "Fortfahren?"
            } else {
                "This function will fully analyze your system and automatically apply optimal tweaks.`n`n" +
                "What will be scanned:`n" +
                "• CPU, GPU, RAM, Storage`n" +
                "• Network Adapter (NIC)`n" +
                "• Installed Software (Games, Creative Apps, Dev Tools)`n" +
                "• Windows Settings`n`n" +
                "⏱️ Estimated time: 3-5 minutes`n" +
                "🛡️ A backup will be created automatically`n`n" +
                "Continue?"
            }
            
            $result = [System.Windows.MessageBox]::Show($message, $title, "YesNo", "Question")
            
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
                        $result = Invoke-TGFSmartOptimization -ProgressCallback $progressCallback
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
                                "• $($result.Profile.Reasons -join "`n• ")`n`n" +
                                "Backup gespeichert unter:`n$($result.BackupPath)"
                            } else {
                                "✅ Smart Optimization completed!`n`n" +
                                "Applied Tweaks: $($result.AppliedTweaks.Count)`n" +
                                "Skipped Tweaks: $($result.SkippedTweaks.Count)`n`n" +
                                "Detected Profile:`n" +
                                "• $($result.Profile.Reasons -join "`n• ")`n`n" +
                                "Backup saved to:`n$($result.BackupPath)"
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
    
    # Quick action buttons
    $controls['BtnQuickGaming'].Add_Click({
        $controls['StatusText'].Text = "Wende Gaming Light Profil an..."
        $Window.Dispatcher.Invoke([Action]{
            try {
                Invoke-TGFProfile -ProfileName "GamingLight" -CreateRestorePoint
                $controls['StatusText'].Text = "Gaming Light Profil angewendet!"
            } catch {
                $controls['StatusText'].Text = "Fehler: $_"
            }
        }, [System.Windows.Threading.DispatcherPriority]::Background)
    })
    
    $controls['BtnQuickPrivacy'].Add_Click({
        $controls['StatusText'].Text = "Wende Privacy Light Profil an..."
        $Window.Dispatcher.Invoke([Action]{
            try {
                Invoke-TGFProfile -ProfileName "PrivacyLight" -CreateRestorePoint
                $controls['StatusText'].Text = "Privacy Light Profil angewendet!"
            } catch {
                $controls['StatusText'].Text = "Fehler: $_"
            }
        }, [System.Windows.Threading.DispatcherPriority]::Background)
    })
    
    $controls['BtnQuickDebloat'].Add_Click({
        $isDE = $script:Settings.language -eq "de"
        $title = if ($isDE) { "🧹 Schnell-Debloat" } else { "🧹 Quick Debloat" }
        $msg = if ($isDE) {
            "Wähle Debloat-Stufe:`n`n[1] 🟢 Light - Nur offensichtlicher Bloat`n[2] 🟡 Standard - Entfernt Telemetrie + Bloatware`n[3] 🔴 Hardcore - Aggressiv + Kernel-Optimierungen`n`nWähle 1, 2 oder 3:"
        } else {
            "Choose Debloat level:`n`n[1] 🟢 Light - Only obvious bloat`n[2] 🟡 Standard - Removes telemetry + bloatware`n[3] 🔴 Hardcore - Aggressive + kernel optimizations`n`nChoose 1, 2 or 3:"
        }
        
        Add-Type -AssemblyName Microsoft.VisualBasic
        $choice = [Microsoft.VisualBasic.Interaction]::InputBox($msg, $title, "2")
        
        if ($choice -in @("1", "2", "3")) {
            $profileName = switch ($choice) {
                "1" { "SanfterBoost" }
                "2" { "DebloatPro" }
                "3" { "Ultimate" }
            }
            $levelName = switch ($choice) {
                "1" { if ($isDE) { "Light" } else { "Light" } }
                "2" { if ($isDE) { "Standard" } else { "Standard" } }
                "3" { if ($isDE) { "Hardcore" } else { "Hardcore" } }
            }
            
            $controls['StatusText'].Text = if ($isDE) { "Wende $levelName Debloat an..." } else { "Applying $levelName Debloat..." }
            $Window.Dispatcher.BeginInvoke([Action]{
                try {
                    Invoke-TGFProfile -ProfileName $profileName -CreateRestorePoint
                    $controls['StatusText'].Text = if ($isDE) { "$levelName Debloat angewendet!" } else { "$levelName Debloat applied!" }
                } catch {
                    $controls['StatusText'].Text = if ($isDE) { "Fehler: $_" } else { "Error: $_" }
                }
            }, [System.Windows.Threading.DispatcherPriority]::Background)
        }
    })
    
    $controls['BtnCreateBackup'].Add_Click({
        $controls['StatusText'].Text = "Erstelle Backup..."
        try {
            $result = Export-TGFRegistryBackup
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
            $controls['StatusText'].Text = "Fehler: $_"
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
                    [System.Windows.MessageBox]::Show($msg, "Kompatibilitäts-Check", "OK", "Warning")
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
                $controls['StatusText'].Text = "Fehler: $_"
                Write-Warning "Wizard error: $_"
            }
        })
    })
    
    # App Update Check button
    $controls['BtnCheckAppUpdate'].Add_Click({
        $controls['StatusText'].Text = "🔄 Prüfe auf Updates..."
        $controls['BtnCheckAppUpdate'].IsEnabled = $false
        $Window.Dispatcher.BeginInvoke([Action]{
            try {
                $currentVersion = "5.0.3"
                $response = Invoke-WebRequest -Uri "https://tp5.tgfsense.work/updates/check?version=$currentVersion" -UseBasicParsing -TimeoutSec 10
                $updateInfo = $response.Content | ConvertFrom-Json
                
                if ($updateInfo.success -and $updateInfo.updateAvailable) {
                    $changelog = if ($updateInfo.changelog) { ($updateInfo.changelog | Select-Object -First 5) -join "`n• " } else { "" }
                    $msg = "🎉 Neue Version verfügbar!`n`n"
                    $msg += "Aktuelle Version: $currentVersion`n"
                    $msg += "Neue Version: $($updateInfo.latestVersion)`n"
                    $msg += "Veröffentlicht: $($updateInfo.releaseDate)`n"
                    if ($updateInfo.fileSize) { $msg += "Größe: $($updateInfo.fileSize)`n" }
                    if ($changelog) { $msg += "`nÄnderungen:`n• $changelog`n" }
                    $msg += "`nJetzt herunterladen?"
                    
                    $result = [System.Windows.MessageBox]::Show($msg, "Update verfügbar", "YesNo", "Information")
                    if ($result -eq "Yes" -and $updateInfo.downloadUrl) {
                        Start-Process $updateInfo.downloadUrl
                        $controls['StatusText'].Text = "Download gestartet..."
                    } else {
                        $controls['StatusText'].Text = "Update übersprungen"
                    }
                } else {
                    [System.Windows.MessageBox]::Show("Du verwendest bereits die neueste Version ($currentVersion)!", "Kein Update", "OK", "Information")
                    $controls['StatusText'].Text = "✅ Keine Updates verfügbar"
                }
            } catch {
                $controls['StatusText'].Text = "❌ Update-Check fehlgeschlagen"
                [System.Windows.MessageBox]::Show("Update-Server nicht erreichbar.`n`nFehler: $_", "Fehler", "OK", "Error")
            }
            $controls['BtnCheckAppUpdate'].IsEnabled = $true
        })
    })
    
    # Helper function to apply profile with skipped tweaks notification
    function Invoke-ProfileWithSkippedInfo {
        param([string]$ProfileName, [string]$DisplayName)
        
        $controls['StatusText'].Text = "Wende $DisplayName an..."
        try {
            # Use compatibility result if available
            $result = Invoke-TGFProfile -ProfileName $ProfileName -CreateRestorePoint -CompatibilityResult $script:CompatibilityResult
            
            $statusMsg = "$DisplayName angewendet! ($($result.SuccessCount) Tweaks)"
            if ($result.SkippedCount -gt 0) {
                $statusMsg += " - $($result.SkippedCount) übersprungen"
            }
            $controls['StatusText'].Text = $statusMsg
            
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
            $controls['StatusText'].Text = "Fehler: $_"
        }
    }
    
    # Profile buttons with status feedback and skipped tweaks notification (in Profile Manager sub-tab)
    if ($controls['BtnProfileSanft2']) { $controls['BtnProfileSanft2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "SanfterBoost" -DisplayName "Sanfter Boost" }) }
    if ($controls['BtnProfileGaming2']) { $controls['BtnProfileGaming2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "GamingLight" -DisplayName "Gaming Light" }) }
    if ($controls['BtnProfilePrivacy2']) { $controls['BtnProfilePrivacy2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "PrivacyLight" -DisplayName "Privacy Light" }) }
    if ($controls['BtnProfileAudio2']) { $controls['BtnProfileAudio2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "AudioProduction" -DisplayName "Audio Production" }) }
    if ($controls['BtnProfileLatency2']) { $controls['BtnProfileLatency2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "LowLatencyPro" -DisplayName "Low-Latency Pro" }) }
    if ($controls['BtnProfileDebloat2']) { $controls['BtnProfileDebloat2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "DebloatPro" -DisplayName "Debloat Pro" }) }
    if ($controls['BtnProfileWorkstation2']) { $controls['BtnProfileWorkstation2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "Workstation" -DisplayName "Workstation" }) }
    if ($controls['BtnProfileUltimate2']) { $controls['BtnProfileUltimate2'].Add_Click({ Invoke-ProfileWithSkippedInfo -ProfileName "Ultimate" -DisplayName "ULTIMATE" }) }
    
    # Rollback Button - Undo all applied tweaks from journal
    $controls['BtnRollbackAll'].Add_Click({
        $controls['StatusText'].Text = "Lade Rollback-Journal..."
        $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal.jsonl"
        
        if (-not (Test-Path $journalPath)) {
            [System.Windows.MessageBox]::Show("Kein Journal gefunden. Es wurden noch keine Tweaks angewendet.", "Rollback", "OK", "Information")
            $controls['StatusText'].Text = "Kein Journal vorhanden"
            return
        }
        
        $result = [System.Windows.MessageBox]::Show(
            "Möchtest du alle angewendeten Tweaks rückgängig machen?`n`nDies wird alle Änderungen aus dem Journal zurücksetzen.",
            "Rollback bestätigen",
            "YesNo",
            "Warning"
        )
        
        if ($result -eq "Yes") {
            $controls['StatusText'].Text = "Führe Rollback aus..."
            try {
                $entries = Get-Content $journalPath | ForEach-Object { $_ | ConvertFrom-Json } | Where-Object { $_.Action -eq "Apply" -and $_.Success }
                $undoCount = 0
                $catalog = Get-TGFTweakCatalog
                
                foreach ($entry in $entries | Sort-Object Timestamp -Descending) {
                    $tweak = $catalog | Where-Object { $_.Id -eq $entry.TweakId } | Select-Object -First 1
                    if ($tweak -and $tweak.UndoCommand) {
                        try {
                            $undoBlock = [ScriptBlock]::Create($tweak.UndoCommand)
                            & $undoBlock | Out-Null
                            $undoCount++
                        } catch {
                            Write-Warning "Fehler beim Undo von $($tweak.Id): $_"
                        }
                    }
                }
                
                $controls['StatusText'].Text = "$undoCount Tweaks zurückgesetzt!"
                [System.Windows.MessageBox]::Show("$undoCount Tweaks wurden erfolgreich zurückgesetzt.`n`nEin Neustart wird empfohlen.", "Rollback abgeschlossen", "OK", "Information")
            } catch {
                $controls['StatusText'].Text = "Rollback Fehler: $_"
                [System.Windows.MessageBox]::Show("Fehler beim Rollback: $_", "Fehler", "OK", "Error")
            }
        } else {
            $controls['StatusText'].Text = "Rollback abgebrochen"
        }
    })
    
    # Tweak List Buttons - Select All
    $controls['BtnSelectAll'].Add_Click({
        foreach ($item in $controls['TweakList'].Items) {
            $cb = Get-TweakCheckBox -item $item
            if ($cb) { $cb.IsChecked = $true }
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
            if ($cb -and $cb.IsChecked) {
                $selectedTweaks += $cb.Tag
            }
        }
        
        if (-not $selectedTweaks -or $selectedTweaks.Count -eq 0) {
            [System.Windows.MessageBox]::Show("Keine Tweaks ausgewählt!", "Testlauf", "OK", "Information")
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
        [System.Windows.MessageBox]::Show("Folgende Tweaks würden angewendet werden:`n`n$resultText", "Testlauf - $($selectedTweaks.Count) Tweaks", "OK", "Information")
        $controls['StatusText'].Text = "Testlauf abgeschlossen"
    })
    
    # Tweak List Buttons - Apply Selected
    $controls['BtnApplySelected'].Add_Click({
        $selectedTweaks = @()
        foreach ($item in $controls['TweakList'].Items) {
            $cb = Get-TweakCheckBox -item $item
            if ($cb -and $cb.IsChecked) {
                $selectedTweaks += $cb.Tag
            }
        }
        
        if (-not $selectedTweaks -or $selectedTweaks.Count -eq 0) {
            [System.Windows.MessageBox]::Show("Keine Tweaks ausgewählt!", "Anwenden", "OK", "Information")
            return
        }
        
        $result = [System.Windows.MessageBox]::Show(
            "Möchtest du $($selectedTweaks.Count) Tweaks anwenden?`n`nEs wird empfohlen, vorher einen Wiederherstellungspunkt zu erstellen.",
            "Tweaks anwenden",
            "YesNo",
            "Question"
        )
        
        if ($result -eq "Yes") {
            $controls['StatusText'].Text = "Wende $($selectedTweaks.Count) Tweaks an..."
            $catalog = Get-TGFTweakCatalog
            $successCount = 0
            $failCount = 0
            
            foreach ($tweakId in $selectedTweaks) {
                $tweak = $catalog | Where-Object { $_.Id -eq $tweakId } | Select-Object -First 1
                if ($tweak -and $tweak.ApplyCommand) {
                    try {
                        $applyBlock = [ScriptBlock]::Create($tweak.ApplyCommand)
                        & $applyBlock | Out-Null
                        $successCount++
                        Write-TGFLog -Level "Info" -Message "Applied: $tweakId" -Component "GUI"
                    } catch {
                        $failCount++
                        Write-TGFLog -Level "Error" -Message "Failed: $tweakId - $_" -Component "GUI"
                    }
                }
            }
            
            $controls['StatusText'].Text = "$successCount Tweaks angewendet, $failCount fehlgeschlagen"
            $controls['AppliedCounter'].Text = "✓ $successCount Angewendet"
            
            if ($failCount -gt 0) {
                [System.Windows.MessageBox]::Show("$successCount Tweaks erfolgreich, $failCount fehlgeschlagen.`n`nDetails im Log.", "Ergebnis", "OK", "Warning")
            } else {
                [System.Windows.MessageBox]::Show("$successCount Tweaks erfolgreich angewendet!", "Ergebnis", "OK", "Information")
            }
        }
    })
    
    # About links
    $controls['BtnWebsite'].Add_Click({ Start-Process "https://thegeekfreaks.de" })
    $controls['BtnGitHub'].Add_Click({ Start-Process "https://github.com/TheGeekFreaks/TGF5-Tuning-Pack" })
    $controls['BtnDiscord'].Add_Click({ Start-Process "https://discord.gg/thegeekfreaks" })
    $controls['BtnBugReport'].Add_Click({ Start-Process "https://github.com/TheGeekFreaks/TGF5-Tuning-Pack/issues/new" })
    $controls['BtnDonate'].Add_Click({ Start-Process "https://paypal.me/thegeekfreaks" })
    
    # Footer quick buttons
    if ($controls['BtnFooterBugReport']) {
        $controls['BtnFooterBugReport'].Add_Click({ Start-Process "https://github.com/TheGeekFreaks/TGF5-Tuning-Pack/issues/new" })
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
                            "RELEASE" { "#ec4899" }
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
            if ($newLang -ne $script:CurrentLang) {
                $script:CurrentLang = $newLang
                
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
                    $Window.FindName('TabProfileManager').Header = "💼 Profil Manager"
                    $Window.FindName('TabAbout').Header = "ℹ️ Über"
                    # Profile Manager Tab DE
                    if ($controls['BtnExportCurrentProfile']) { $controls['BtnExportCurrentProfile'].Content = "📤 Aktuelles exportieren" }
                    if ($controls['BtnImportProfile']) { $controls['BtnImportProfile'].Content = "📥 Profil importieren" }
                    if ($controls['BtnCreateNewProfile']) { $controls['BtnCreateNewProfile'].Content = "➕ Neues Profil" }
                    # Hardcore Tab DE
                    if ($controls['BtnScanTopology']) { $controls['BtnScanTopology'].Content = "🔍 CPU-Topologie scannen" }
                    if ($controls['BtnApplyAffinity']) { $controls['BtnApplyAffinity'].Content = "⚡ Empfohlene Affinität anwenden" }
                    if ($controls['BtnDPCLatencyCheck']) { $controls['BtnDPCLatencyCheck'].Content = "🔬 Latenz-Test starten" }
                    if ($controls['BtnScanMSIX']) { $controls['BtnScanMSIX'].Content = "🔍 Geräte scannen" }
                    if ($controls['BtnEnableAllMSI']) { $controls['BtnEnableAllMSI'].Content = "⚡ MSI für alle aktivieren" }
                    if ($controls['BtnGenerateHardcoreReport']) { $controls['BtnGenerateHardcoreReport'].Content = "📊 Vollständigen Report erstellen" }
                    if ($controls['BtnExportHardcoreReport']) { $controls['BtnExportHardcoreReport'].Content = "💾 Report exportieren" }
                    if ($controls['BtnApplyAllHardcore']) { $controls['BtnApplyAllHardcore'].Content = "☢️ ALLE Hardcore-Tweaks anwenden" }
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
                    $controls['BtnBrowseStore'].Content = "🛒 Community Store"
                    $controls['BtnCheckUpdates'].Content = "📥 Updates prüfen"
                    $controls['BtnCreatePlugin'].Content = "➕ Plugin erstellen"
                    $controls['BtnRefreshNews'].Content = "🔄 Aktualisieren"
                    $controls['BtnOpenDiscord'].Content = "💬 Discord öffnen"
                    # Smart Optimization DE
                    if ($controls['SmartOptTitle']) { $controls['SmartOptTitle'].Text = "🥋 System-Spezifische Optimierung" }
                    if ($controls['SmartOptDesc']) { $controls['SmartOptDesc'].Text = "Scannt CPU, GPU, RAM, Netzwerk, Windows und installierte Software. Wendet automatisch die optimalen Tweaks für dein System an - sicher und ohne Risiko." }
                    if ($controls['SmartOptTag1']) { $controls['SmartOptTag1'].Text = "⏱️ ~3-5 Minuten" }
                    if ($controls['SmartOptTag2']) { $controls['SmartOptTag2'].Text = "🛡️ Sicher" }
                    if ($controls['SmartOptTag3']) { $controls['SmartOptTag3'].Text = "🔄 Backup inkl." }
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
                    $Window.FindName('TabProfileManager').Header = "💼 Profile Manager"
                    $Window.FindName('TabAbout').Header = "ℹ️ About"
                    # Profile Manager Tab EN
                    if ($controls['BtnExportCurrentProfile']) { $controls['BtnExportCurrentProfile'].Content = "📤 Export current" }
                    if ($controls['BtnImportProfile']) { $controls['BtnImportProfile'].Content = "📥 Import profile" }
                    if ($controls['BtnCreateNewProfile']) { $controls['BtnCreateNewProfile'].Content = "➕ New profile" }
                    # Hardcore Tab EN
                    if ($controls['BtnScanTopology']) { $controls['BtnScanTopology'].Content = "🔍 Scan CPU Topology" }
                    if ($controls['BtnApplyAffinity']) { $controls['BtnApplyAffinity'].Content = "⚡ Apply Recommended Affinity" }
                    if ($controls['BtnDPCLatencyCheck']) { $controls['BtnDPCLatencyCheck'].Content = "🔬 Run Latency Test" }
                    if ($controls['BtnScanMSIX']) { $controls['BtnScanMSIX'].Content = "🔍 Scan Devices" }
                    if ($controls['BtnEnableAllMSI']) { $controls['BtnEnableAllMSI'].Content = "⚡ Enable MSI for All" }
                    if ($controls['BtnGenerateHardcoreReport']) { $controls['BtnGenerateHardcoreReport'].Content = "📊 Generate Full Report" }
                    if ($controls['BtnExportHardcoreReport']) { $controls['BtnExportHardcoreReport'].Content = "💾 Export Report" }
                    if ($controls['BtnApplyAllHardcore']) { $controls['BtnApplyAllHardcore'].Content = "☢️ Apply ALL Hardcore Tweaks" }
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
                    $controls['BtnBrowseStore'].Content = "🛒 Community Store"
                    $controls['BtnCheckUpdates'].Content = "📥 Check Updates"
                    $controls['BtnCreatePlugin'].Content = "➕ Create Plugin"
                    $controls['BtnRefreshNews'].Content = "🔄 Refresh"
                    $controls['BtnOpenDiscord'].Content = "💬 Open Discord"
                    # Smart Optimization EN
                    if ($controls['SmartOptTitle']) { $controls['SmartOptTitle'].Text = "🥋 System-Specific Optimization" }
                    if ($controls['SmartOptDesc']) { $controls['SmartOptDesc'].Text = "Scans CPU, GPU, RAM, Network, Windows and installed software. Automatically applies optimal tweaks for your system - safe and without risk." }
                    if ($controls['SmartOptTag1']) { $controls['SmartOptTag1'].Text = "⏱️ ~3-5 minutes" }
                    if ($controls['SmartOptTag2']) { $controls['SmartOptTag2'].Text = "🛡️ Safe" }
                    if ($controls['SmartOptTag3']) { $controls['SmartOptTag3'].Text = "🔄 Backup incl." }
                }
                
                # Reload categories and tweaks with new language
                Get-TGFCategories
            }
        }
    })
    
    # Benchmark Tab Buttons - IN-PROCESS using Runspace (visible in Task Manager)
    $controls['BtnBenchmarkBefore'].Add_Click({
        # Disable buttons and show status
        $controls['BenchRunningIndicator'].Visibility = "Visible"
        $controls['BenchRunningIcon'].Text = "⏳"
        $controls['BenchRunningText'].Text = "CPU Test laeuft..."
        $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BtnBenchmarkBefore'].IsEnabled = $false
        $controls['BtnBenchmarkAfter'].IsEnabled = $false
        $controls['BtnBenchmarkCancel'].Visibility = "Visible"
        $controls['StatusText'].Text = "Benchmark (VOR Tweaks) laeuft - sichtbar im Task Manager!"
        $controls['DashBenchStatus'].Text = "Laeuft..."
        $controls['DashBenchStatus'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BenchmarkProgress'].Value = 5
        $controls['DashBenchCurrent'].Text = "CPU Test..."
        
        # Start benchmark in Runspace (same process - visible in Task Manager)
        $enginePath = Join-Path $script:ModuleRoot "core\BenchmarkEngine.ps1"
        $syncHash = [hashtable]::Synchronized(@{
            Phase = "Starting"
            Percent = 0
            Result = $null
            Error = $null
            Done = $false
        })
        
        $runspace = [RunspaceFactory]::CreateRunspace()
        $runspace.ApartmentState = "STA"
        $runspace.ThreadOptions = "ReuseThread"
        $runspace.Open()
        $runspace.SessionStateProxy.SetVariable("syncHash", $syncHash)
        $runspace.SessionStateProxy.SetVariable("enginePath", $enginePath)
        
        $script:BenchRunspace = $runspace
        $script:BenchSyncHash = $syncHash
        
        $ps = [PowerShell]::Create()
        $ps.Runspace = $runspace
        [void]$ps.AddScript({
            try {
                . $enginePath
                $progressCallback = {
                    param($Phase, $Percent)
                    $syncHash.Phase = $Phase
                    $syncHash.Percent = $Percent
                }
                $result = Start-TGFBenchmark -Type "Before" -ProgressCallback $progressCallback
                $syncHash.Result = $result
            } catch {
                $syncHash.Error = $_.Exception.Message
            }
            $syncHash.Done = $true
        })
        
        $script:BenchPowerShell = $ps
        $script:BenchHandle = $ps.BeginInvoke()
        
        # Progress timer to check runspace status and update UI
        $script:BenchTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:BenchTimer.Interval = [TimeSpan]::FromMilliseconds(200)
        $script:BenchTimer.Add_Tick({
            $sync = $script:BenchSyncHash
            
            # Update progress from sync hash
            $controls['BenchmarkProgress'].Value = $sync.Percent
            $controls['DashBenchCurrent'].Text = $sync.Phase
            $controls['BenchRunningText'].Text = $sync.Phase
            
            if ($sync.Done) {
                $script:BenchTimer.Stop()
                
                # Cleanup runspace
                $script:BenchPowerShell.EndInvoke($script:BenchHandle)
                $script:BenchPowerShell.Dispose()
                $script:BenchRunspace.Close()
                
                # Hide cancel button
                $controls['BtnBenchmarkCancel'].Visibility = "Collapsed"
                
                if ($sync.Error) {
                    $controls['BenchRunningIcon'].Text = "❌"
                    $controls['BenchRunningText'].Text = "Fehler: $($sync.Error)"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                } else {
                    $result = $sync.Result
                    
                    # Update UI with results
                    $controls['BenchmarkProgress'].Value = 100
                    $controls['DashBenchStatus'].Text = "Fertig!"
                    $controls['DashBenchStatus'].Foreground = $script:BrushConverter.ConvertFromString("#4ade80")
                    $controls['DashBenchCurrent'].Text = "Abgeschlossen"
                    $controls['DashLastScore'].Text = $result.TotalScore.ToString()
                    $controls['DashScoreType'].Text = "(VOR Tweaks)"
                    
                    $controls['BenchCPU'].Text = $result.Scores.CPU.ToString()
                    $controls['BenchGPU'].Text = $result.Scores.GPU.ToString()
                    $controls['BenchDisk'].Text = $result.Scores.Disk.ToString()
                    $controls['BenchRAM'].Text = $result.Scores.RAM.ToString()
                    $controls['BenchLatency'].Text = $result.Scores.Latency.ToString()
                    $controls['BenchTotal'].Text = $result.TotalScore.ToString()
                    
                    $controls['BenchRunningIcon'].Text = "✅"
                    $controls['BenchRunningText'].Text = "Fertig! Score: $($result.TotalScore)"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#4ade80")
                    $controls['StatusText'].Text = "Benchmark VOR: $($result.TotalScore)"
                    $script:LastBenchmarkResult = $result
                }
                
                $controls['BtnBenchmarkBefore'].IsEnabled = $true
                $controls['BtnBenchmarkAfter'].IsEnabled = $true
            }
        })
        $script:BenchTimer.Start()
    })
    
    $controls['BtnBenchmarkAfter'].Add_Click({
        # Disable buttons and show status
        $controls['BenchRunningIndicator'].Visibility = "Visible"
        $controls['BenchRunningIcon'].Text = "⏳"
        $controls['BenchRunningText'].Text = "CPU Test laeuft..."
        $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BtnBenchmarkBefore'].IsEnabled = $false
        $controls['BtnBenchmarkAfter'].IsEnabled = $false
        $controls['StatusText'].Text = "Benchmark (NACH Tweaks) laeuft - sichtbar im Task Manager!"
        $controls['DashBenchStatus'].Text = "Laeuft..."
        $controls['DashBenchStatus'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BenchmarkProgress'].Value = 5
        $controls['DashBenchCurrent'].Text = "CPU Test..."
        
        # Start benchmark in Runspace (same process - visible in Task Manager)
        $enginePath = Join-Path $script:ModuleRoot "core\BenchmarkEngine.ps1"
        $syncHash = [hashtable]::Synchronized(@{
            Phase = "Starting"
            Percent = 0
            Result = $null
            Error = $null
            Done = $false
        })
        
        $runspace = [RunspaceFactory]::CreateRunspace()
        $runspace.ApartmentState = "STA"
        $runspace.ThreadOptions = "ReuseThread"
        $runspace.Open()
        $runspace.SessionStateProxy.SetVariable("syncHash", $syncHash)
        $runspace.SessionStateProxy.SetVariable("enginePath", $enginePath)
        
        $script:BenchRunspace = $runspace
        $script:BenchSyncHash = $syncHash
        
        $ps = [PowerShell]::Create()
        $ps.Runspace = $runspace
        [void]$ps.AddScript({
            try {
                . $enginePath
                $progressCallback = {
                    param($Phase, $Percent)
                    $syncHash.Phase = $Phase
                    $syncHash.Percent = $Percent
                }
                $result = Start-TGFBenchmark -Type "After" -ProgressCallback $progressCallback
                $syncHash.Result = $result
            } catch {
                $syncHash.Error = $_.Exception.Message
            }
            $syncHash.Done = $true
        })
        
        $script:BenchPowerShell = $ps
        $script:BenchHandle = $ps.BeginInvoke()
        
        # Progress timer to check runspace status and update UI
        $script:BenchTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:BenchTimer.Interval = [TimeSpan]::FromMilliseconds(200)
        $script:BenchTimer.Add_Tick({
            $sync = $script:BenchSyncHash
            
            # Update progress from sync hash
            $controls['BenchmarkProgress'].Value = $sync.Percent
            $controls['DashBenchCurrent'].Text = $sync.Phase
            $controls['BenchRunningText'].Text = $sync.Phase
            
            if ($sync.Done) {
                $script:BenchTimer.Stop()
                
                # Cleanup runspace
                $script:BenchPowerShell.EndInvoke($script:BenchHandle)
                $script:BenchPowerShell.Dispose()
                $script:BenchRunspace.Close()
                
                if ($sync.Error) {
                    $controls['BenchRunningIcon'].Text = "❌"
                    $controls['BenchRunningText'].Text = "Fehler: $($sync.Error)"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                } else {
                    $result = $sync.Result
                    
                    # Update UI with results
                    $controls['BenchmarkProgress'].Value = 100
                    $controls['DashBenchStatus'].Text = "Fertig!"
                    $controls['DashBenchStatus'].Foreground = $script:BrushConverter.ConvertFromString("#4ade80")
                    $controls['DashBenchCurrent'].Text = "Abgeschlossen"
                    $controls['DashLastScore'].Text = $result.TotalScore.ToString()
                    $controls['DashScoreType'].Text = "(NACH Tweaks)"
                    
                    $controls['BenchCPU'].Text = $result.Scores.CPU.ToString()
                    $controls['BenchGPU'].Text = $result.Scores.GPU.ToString()
                    $controls['BenchDisk'].Text = $result.Scores.Disk.ToString()
                    $controls['BenchRAM'].Text = $result.Scores.RAM.ToString()
                    $controls['BenchLatency'].Text = $result.Scores.Latency.ToString()
                    $controls['BenchTotal'].Text = $result.TotalScore.ToString()
                    
                    $controls['BenchRunningIcon'].Text = "✅"
                    $controls['BenchRunningText'].Text = "Fertig! Score: $($result.TotalScore)"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#4ade80")
                    $controls['StatusText'].Text = "Benchmark NACH: $($result.TotalScore)"
                    $script:LastBenchmarkResult = $result
                }
                
                $controls['BtnBenchmarkBefore'].IsEnabled = $true
                $controls['BtnBenchmarkAfter'].IsEnabled = $true
            }
        })
        $script:BenchTimer.Start()
    })
    
    $controls['BtnBenchmarkCompare'].Add_Click({
        try {
            if (-not (Get-Command Compare-TGFBenchmarks -EA SilentlyContinue)) {
                . "$script:ModuleRoot\core\BenchmarkEngine.ps1"
            }
            $comparison = Compare-TGFBenchmarks
            
            if (-not $comparison.Success) {
                [System.Windows.MessageBox]::Show($comparison.Message, "Vergleich", "OK", "Warning")
                return
            }
            
            $msg = "=== BENCHMARK VERGLEICH ===`n`n"
            $msg += "CPU:     $($comparison.Before.Scores.CPU) → $($comparison.After.Scores.CPU) ($($comparison.PercentChange.CPU)%)`n"
            $msg += "GPU:     $($comparison.Before.Scores.GPU) → $($comparison.After.Scores.GPU) ($($comparison.PercentChange.GPU)%)`n"
            $msg += "Disk:    $($comparison.Before.Scores.Disk) → $($comparison.After.Scores.Disk) ($($comparison.PercentChange.Disk)%)`n"
            $msg += "RAM:     $($comparison.Before.Scores.RAM) → $($comparison.After.Scores.RAM) ($($comparison.PercentChange.RAM)%)`n"
            $msg += "Latency: $($comparison.Before.Scores.Latency) → $($comparison.After.Scores.Latency) ($($comparison.PercentChange.Latency)%)`n`n"
            $msg += "TOTAL:   $($comparison.Before.TotalScore) → $($comparison.After.TotalScore)`n"
            $msg += "Verbesserung: $($comparison.Improvements.Total) Punkte ($($comparison.PercentChange.Total)%)"
            
            [System.Windows.MessageBox]::Show($msg, "Benchmark Vergleich", "OK", "Information")
            $controls['StatusText'].Text = "Verbesserung: $($comparison.PercentChange.Total)%"
        } catch {
            [System.Windows.MessageBox]::Show("Fehler: $_", "Vergleich Fehler", "OK", "Error")
        }
    })
    
    # Leaderboard Period State
    $script:SysLBPeriod = "all"
    $script:NetLBPeriod = "all"
    $script:LBControls = $controls
    
    # Helper function to style tab buttons
    $script:StyleLBTabs = {
        param($type, $active)
        $color = if ($type -eq "sys") { "#a855f7" } else { "#3b82f6" }
        $prefix = if ($type -eq "sys") { "BtnSysLB" } else { "BtnNetLB" }
        foreach ($p in @("All", "Week", "Month")) {
            $btn = $script:LBControls["$prefix$p"]
            if ($btn) {
                if ($p.ToLower() -eq $active -or ($p -eq "All" -and $active -eq "all")) {
                    $btn.Background = $script:BrushConverter.ConvertFromString($color)
                    $btn.Foreground = [System.Windows.Media.Brushes]::White
                } else {
                    $btn.Background = $script:BrushConverter.ConvertFromString("#2d2d2d")
                    $btn.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                }
            }
        }
    }
    
    # Reusable leaderboard loader function (defined BEFORE handlers that use it)
    $script:LoadSystemLeaderboard = {
        $lbList = $script:LBControls['LeaderboardList']
        $statusText = $script:LBControls['StatusText']
        $period = $script:SysLBPeriod
        $periodText = switch ($period) { "all" { "Gesamt" } "week" { "Woche" } "month" { "Monat" } }
        
        if (-not $lbList) { return }
        
        $statusText.Text = "Lade System Leaderboard ($periodText)..."
        $lbList.Children.Clear()
        
        try {
            # Use new secure API
            $apiResult = Get-TGFLeaderboardAPI -Limit 100
            
            # Get entries array
            $entries = @()
            if ($apiResult.Success -and $apiResult.Data.entries) { 
                $entries = @($apiResult.Data.entries) 
            }
            
            if ($entries.Count -eq 0) {
                $emptyText = New-Object System.Windows.Controls.TextBlock
                $emptyText.Text = "Keine Einträge gefunden."
                $emptyText.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                $emptyText.TextAlignment = "Center"
                $emptyText.Margin = New-Object System.Windows.Thickness(0,20,0,0)
                $lbList.Children.Add($emptyText)
                $statusText.Text = "Leaderboard leer"
                return
            }
            
            # Filter by date period (for week/month, only show entries WITH dates in range)
            $now = Get-Date
            
            $filteredEntries = @()
            foreach ($e in $entries) {
                $includeEntry = $false
                
                if ($period -eq "all") {
                    $includeEntry = $true
                } else {
                    # Week/Month require valid date
                    if ($e.date) {
                        try {
                            $entryDate = [DateTime]::Parse($e.date)
                            if ($period -eq "week" -and $entryDate -gt $now.AddDays(-7)) {
                                $includeEntry = $true
                            } elseif ($period -eq "month" -and $entryDate -gt $now.AddDays(-30)) {
                                $includeEntry = $true
                            }
                        } catch { }
                    }
                }
                
                if ($includeEntry) { $filteredEntries += $e }
            }
            
            $filteredEntries = @($filteredEntries)
            if ($filteredEntries.Count -eq 0) {
                $emptyText = New-Object System.Windows.Controls.TextBlock
                $emptyText.Text = "Keine Einträge für $periodText gefunden."
                $emptyText.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                $emptyText.TextAlignment = "Center"
                $emptyText.Margin = New-Object System.Windows.Thickness(0,20,0,0)
                $lbList.Children.Add($emptyText)
                $statusText.Text = "Keine Einträge ($periodText)"
                return
            }
            
            # Sort by score (CDN uses 'score')
            $sortedEntries = $filteredEntries | Sort-Object -Property { if ($_.score) { [int]$_.score } else { 0 } } -Descending | Select-Object -First 15
            $rank = 1
            
            foreach ($entry in $sortedEntries) {
                $item = New-Object System.Windows.Controls.Border
                $item.Background = if ($rank -le 3) { "#1a1a2e" } else { "#1e1e1e" }
                $item.CornerRadius = "6"
                $item.Padding = "10,8"
                $item.Margin = "0,3"
                
                $grid = New-Object System.Windows.Controls.Grid
                $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = "40"
                $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = "*"
                $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = "Auto"
                $grid.ColumnDefinitions.Add($col1)
                $grid.ColumnDefinitions.Add($col2)
                $grid.ColumnDefinitions.Add($col3)
                
                $rankIcon = if ($rank -eq 1) { "🥇" } elseif ($rank -eq 2) { "🥈" } elseif ($rank -eq 3) { "🥉" } else { "#$rank" }
                $rankText = New-Object System.Windows.Controls.TextBlock
                $rankText.Text = $rankIcon
                $rankText.Foreground = "#ffffff"
                $rankText.FontWeight = "Bold"
                $rankText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($rankText, 0)
                
                $nameText = New-Object System.Windows.Controls.TextBlock
                $nickname = if ($entry.nickname) { $entry.nickname } else { "Anonym" }
                $nameText.Text = $nickname
                $nameText.Foreground = "#9ca3af"
                $nameText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($nameText, 1)
                
                $scoreText = New-Object System.Windows.Controls.TextBlock
                $scoreVal = if ($entry.score) { $entry.score } elseif ($entry.totalScore) { $entry.totalScore } else { 0 }
                $scoreText.Text = "{0:N0}" -f $scoreVal
                $scoreText.Foreground = "#a855f7"
                $scoreText.FontSize = 14
                $scoreText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($scoreText, 2)
                
                $grid.Children.Add($rankText)
                $grid.Children.Add($nameText)
                $grid.Children.Add($scoreText)
                $item.Child = $grid
                
                # Store entry data for context menu
                $item.Tag = $entry
                
                # Add context menu for profile import
                $contextMenu = New-Object System.Windows.Controls.ContextMenu
                
                # Import profile menu item
                $menuImport = New-Object System.Windows.Controls.MenuItem
                $menuImport.Header = "📥 Profil importieren"
                $menuImport.Tag = $entry
                $menuImport.IsEnabled = ($entry.shareTweaks -eq $true -and $entry.tweakIds -and $entry.tweakIds.Count -gt 0)
                if (-not $menuImport.IsEnabled) {
                    $menuImport.Header = "📥 Profil nicht verfügbar"
                }
                $menuImport.Add_Click({
                    param($menuSender, $e)
                    $entryData = $menuSender.Tag
                    if ($entryData.tweakIds -and $entryData.tweakIds.Count -gt 0) {
                        $result = [System.Windows.MessageBox]::Show(
                            "Profil von '$($entryData.nickname)' importieren?`n`nScore: $($entryData.score)`nTweaks: $($entryData.tweakIds.Count)`nCPU: $($entryData.cpu)`nGPU: $($entryData.gpu)",
                            "Profil importieren",
                            "YesNo",
                            "Question"
                        )
                        if ($result -eq "Yes") {
                            try {
                                $profileName = "LB_$($entryData.nickname)_$($entryData.score)"
                                $profilePath = Join-Path $env:LOCALAPPDATA "TGF5\profiles\$profileName.json"
                                $profileDir = Split-Path $profilePath
                                if (-not (Test-Path $profileDir)) { New-Item -Path $profileDir -ItemType Directory -Force | Out-Null }
                                
                                $profileData = @{
                                    name = $profileName
                                    description = "Importiert von Leaderboard - Score: $($entryData.score)"
                                    author = $entryData.nickname
                                    tweaks = $entryData.tweakIds
                                    importedAt = (Get-Date).ToString("o")
                                    source = "leaderboard"
                                    originalScore = $entryData.score
                                    hardware = @{ cpu = $entryData.cpu; gpu = $entryData.gpu }
                                }
                                $profileData | ConvertTo-Json -Depth 10 | Set-Content $profilePath -Encoding UTF8
                                [System.Windows.MessageBox]::Show("Profil '$profileName' wurde gespeichert!`n`nDu findest es unter 'Profile'.", "Import erfolgreich", "OK", "Information")
                            } catch {
                                [System.Windows.MessageBox]::Show("Import fehlgeschlagen: $_", "Fehler", "OK", "Error")
                            }
                        }
                    } else {
                        [System.Windows.MessageBox]::Show("Dieser Benutzer hat seine Tweaks nicht geteilt.", "Nicht verfügbar", "OK", "Warning")
                    }
                })
                $contextMenu.Items.Add($menuImport)
                
                # Show details menu item
                $menuDetails = New-Object System.Windows.Controls.MenuItem
                $menuDetails.Header = "ℹ️ Details anzeigen"
                $menuDetails.Tag = $entry
                $menuDetails.Add_Click({
                    param($sender, $e)
                    $entryData = $sender.Tag
                    $tweakInfo = if ($entryData.shareTweaks -and $entryData.tweakIds) { "$($entryData.tweakIds.Count) Tweaks geteilt" } else { "Tweaks nicht geteilt" }
                    [System.Windows.MessageBox]::Show(
                        "Nickname: $($entryData.nickname)`nScore: $($entryData.score)`n`nCPU: $($entryData.cpu)`nGPU: $($entryData.gpu)`n`nBefore: $($entryData.beforeScore)`nAfter: $($entryData.afterScore)`n`n$tweakInfo`n`nDatum: $($entryData.date)",
                        "Leaderboard Details",
                        "OK",
                        "Information"
                    )
                })
                $contextMenu.Items.Add($menuDetails)
                
                $item.ContextMenu = $contextMenu
                $item.Cursor = [System.Windows.Input.Cursors]::Hand
                
                $lbList.Children.Add($item)
                $rank++
            }
            
            $statusText.Text = "System LB ($periodText): $(@($sortedEntries).Count) Einträge"
        } catch {
            $errorText = New-Object System.Windows.Controls.TextBlock
            $errorText.Text = "Leaderboard nicht verfügbar`n(Server offline)"
            $errorText.Foreground = "#6b7280"
            $errorText.HorizontalAlignment = "Center"
            $errorText.TextAlignment = "Center"
            $errorText.Margin = "0,20,0,0"
            $lbList.Children.Add($errorText)
            $statusText.Text = "Leaderboard offline"
        }
    }
    
    $controls['BtnLoadLeaderboard'].Add_Click({ & $script:LoadSystemLeaderboard })
    
    # System Leaderboard Tab Handlers (after function definition)
    $controls['BtnSysLBAll'].Add_Click({ $script:SysLBPeriod = "all"; & $script:StyleLBTabs "sys" "all"; & $script:LoadSystemLeaderboard })
    $controls['BtnSysLBWeek'].Add_Click({ $script:SysLBPeriod = "week"; & $script:StyleLBTabs "sys" "week"; & $script:LoadSystemLeaderboard })
    $controls['BtnSysLBMonth'].Add_Click({ $script:SysLBPeriod = "month"; & $script:StyleLBTabs "sys" "month"; & $script:LoadSystemLeaderboard })
    
    # Network Leaderboard Tab Handlers moved to after LoadNetworkLeaderboard definition (line ~5517)
    
    $controls['BtnUploadScore'].Add_Click({
        if (-not $script:LastBenchmarkResult) {
            [System.Windows.MessageBox]::Show("Bitte führe zuerst einen Benchmark durch!", "Upload", "OK", "Warning")
            return
        }
        
        # Always show nickname input dialog so user can change it
        $userSettings = $null
        try { $userSettings = Get-TGFUserSettings } catch { }
        $defaultNick = if ($userSettings -and $userSettings.nickname) { $userSettings.nickname } else { $env:USERNAME }
        
        Add-Type -AssemblyName Microsoft.VisualBasic
        $nickname = [Microsoft.VisualBasic.Interaction]::InputBox(
            "Gib deinen Nickname für das Leaderboard ein:`n`n(Dieser wird mit deiner Hardware-ID verknüpft um Betrug zu verhindern)",
            "System Benchmark Nickname",
            $defaultNick
        )
        
        if (-not $nickname -or $nickname.Trim() -eq "") {
            [System.Windows.MessageBox]::Show("Nickname ist erforderlich für den Upload!", "Upload", "OK", "Warning")
            return
        }
        
        # Save nickname for future use
        try { Set-TGFBenchmarkNickname -Nickname $nickname | Out-Null } catch { }
        
        $shareTweaks = $controls['ChkShareTweaks'].IsChecked
        $hardwareId = Get-TGFUniqueHardwareId
        
        $result = [System.Windows.MessageBox]::Show(
            "Score hochladen?`n`nNickname: $nickname`nHardware-ID: $($hardwareId.Substring(0,8))...`nScore: $($script:LastBenchmarkResult.TotalScore)`nTweaks teilen: $(if ($shareTweaks) { 'Ja' } else { 'Nein' })",
            "Score hochladen",
            "YesNo",
            "Question"
        )
        
        if ($result -eq "Yes") {
            $controls['StatusText'].Text = "Lade Score hoch (API)..."
            try {
                # Use new secure API for upload
                $upload = Submit-TGFLeaderboardAPI -BenchmarkResult $script:LastBenchmarkResult -Nickname $nickname -ShareTweaks:$shareTweaks
                
                if ($upload.Success) {
                    [System.Windows.MessageBox]::Show("Score hochgeladen!`nRang: $($upload.Rank)`nHardware-ID: $($upload.HardwareId)", "Upload erfolgreich", "OK", "Information")
                    $controls['StatusText'].Text = "Score hochgeladen! Rang: $($upload.Rank)"
                    # Refresh leaderboard after successful upload
                    Start-Sleep -Milliseconds 500
                    & $script:LoadSystemLeaderboard
                } else {
                    [System.Windows.MessageBox]::Show("Upload fehlgeschlagen: $($upload.Error)", "Fehler", "OK", "Error")
                    $controls['StatusText'].Text = "Upload fehlgeschlagen"
                }
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $_", "Upload Fehler", "OK", "Error")
                $controls['StatusText'].Text = "Upload Fehler: $_"
            }
        }
    })
    
    # Apply Theme Function
    function Set-TGFTheme {
        param([bool]$IsDark)
        
        $converter = [System.Windows.Media.BrushConverter]::new()
        
        $bgMain = $converter.ConvertFromString($(if ($IsDark) { "#0d0d0d" } else { "#f0f0f0" }))
        $bgCard = $converter.ConvertFromString($(if ($IsDark) { "#1a1a1a" } else { "#ffffff" }))
        $fgMain = $converter.ConvertFromString($(if ($IsDark) { "#e5e7eb" } else { "#1a1a1a" }))
        $fgMuted = $converter.ConvertFromString($(if ($IsDark) { "#9ca3af" } else { "#4b5563" }))
        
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
  • DPC Latency Check
  • MSI-X Scanner und Aktivierung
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
  • DPC Latency Check
  • MSI-X Scanner and Activation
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
            $script:CurrentLang = $script:Settings.language
            $controls['LanguageSelector'].SelectedIndex = if ($script:CurrentLang -eq "de") { 0 } else { 1 }
            
            $controls['StatusText'].Text = "Einstellungen gespeichert!"
            $settingsWindow.Close()
        })
        
        $settingsWindow.ShowDialog() | Out-Null
    })
    
    # Plugin Tab buttons
    $controls['BtnRefreshPlugins'].Add_Click({
        $controls['StatusText'].Text = "Lade Plugins..."
        try {
            $installed = Get-InstalledPlugins
            $controls['InstalledPluginsList'].Items.Clear()
            if (-not $installed -or $installed.Count -eq 0) {
                $controls['InstalledPluginsList'].Items.Add("Keine Plugins installiert")
            } else {
                foreach ($plugin in $installed) {
                    $item = New-Object System.Windows.Controls.ListBoxItem
                    $item.Content = "📦 $($plugin.Name) v$($plugin.Version)"
                    $item.Foreground = "#e5e7eb"
                    $controls['InstalledPluginsList'].Items.Add($item)
                }
            }
            $controls['StatusText'].Text = "$($installed.Count) Plugin(s) gefunden"
        } catch {
            $controls['StatusText'].Text = "Fehler beim Laden: $_"
        }
    })
    
    $controls['BtnBrowseStore'].Add_Click({
        $controls['StatusText'].Text = "Öffne Community Store..."
        $Window.Dispatcher.BeginInvoke([Action]{
            try {
                $response = Get-AvailablePlugins
                $plugins = if ($response.plugins) { $response.plugins } else { @() }
                
                $controls['AvailablePluginsList'].Items.Clear()
                
                if (-not $plugins -or $plugins.Count -eq 0) {
                    $emptyItem = New-Object System.Windows.Controls.ListBoxItem
                    $emptyItem.Content = "Keine Plugins im Store verfügbar"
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
                        $statusLabel = switch ($plugin.status) { "coming_soon" { "COMING SOON" } "available" { "VERFÜGBAR" } "beta" { "BETA" } default { $plugin.status.ToUpper() } }
                        $statusText.Text = $statusLabel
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
                        $metaText.Text = "von $($plugin.author) • v$($plugin.version)"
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
                        
                        # Rating Stars Display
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
                        }.GetNewClosure())
                        $ratingPanel.Children.Add($rateBtn)
                        
                        $stack.Children.Add($ratingPanel)
                        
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
                            $installBtn.Content = "📥 Installieren"
                            $installBtn.Background = $script:BrushConverter.ConvertFromString("#22c55e")
                            $installBtn.Foreground = [System.Windows.Media.Brushes]::White
                            $installBtn.Add_Click({
                                param($btnSender, $ev)
                                $plugId = $btnSender.Tag
                                $controls['StatusText'].Text = "Installiere $plugId..."
                                try {
                                    $res = Install-TGFPlugin -PluginId $plugId
                                    if ($res.Success) {
                                        [System.Windows.MessageBox]::Show("Plugin installiert! Neustart empfohlen.", "OK", "OK", "Information")
                                        $controls['StatusText'].Text = "Plugin installiert!"
                                    } else { $controls['StatusText'].Text = "Fehler: $($res.Reason)" }
                                } catch { $controls['StatusText'].Text = "Fehler: $_" }
                            }.GetNewClosure())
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
                $controls['StatusText'].Text = "✅ $($plugins.Count) Plugin(s) im Store"
            } catch {
                $controls['StatusText'].Text = "Store nicht erreichbar: $_"
                Write-Warning "Store error: $_"
            }
        })
    })
    
    $controls['BtnCheckUpdates'].Add_Click({
        $controls['StatusText'].Text = "Prüfe auf Updates..."
        try {
            $updates = Get-PluginUpdates
            if (-not $updates -or $updates.Count -eq 0) {
                $controls['StatusText'].Text = "Alle Plugins sind aktuell!"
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
        $docDir = Split-Path $docPath -Parent
        if (-not (Test-Path $docDir)) { New-Item -ItemType Directory -Path $docDir -Force | Out-Null }
        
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
        $docContent | Set-Content -Path $docPath -Encoding UTF8 -Force
        Start-Process $docPath
        $controls['StatusText'].Text = "Plugin-Dokumentation geöffnet"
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
                [System.Windows.MessageBox]::Show("Die Datei ist zu groß!`nMaximale Größe: 20 MB`nDeine Datei: $([math]::Round($fileInfo.Length / 1MB, 2)) MB", "Datei zu groß", "OK", "Warning")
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
                    [System.Windows.MessageBox]::Show("Fehler beim Senden der Metadaten:`n$($metaResult.Error)", "Fehler", "OK", "Error")
                    $controls['StatusText'].Text = "Upload fehlgeschlagen"
                    return
                }
                
                # Upload ZIP file
                $controls['StatusText'].Text = "Lade ZIP hoch..."
                $uploadResult = Submit-TGFPluginZipAPI -PluginId $pluginId -ZipPath $zipPath
                
                if ($uploadResult.Success) {
                    [System.Windows.MessageBox]::Show("Plugin erfolgreich eingereicht!`n`nDein Plugin wird von uns geprüft und`nbei Freigabe im Store veröffentlicht.`n`nSubmission-ID: $($uploadResult.SubmissionId)", "Erfolg", "OK", "Information")
                    $controls['StatusText'].Text = "Plugin eingereicht - wartet auf Review"
                } else {
                    [System.Windows.MessageBox]::Show("Fehler beim Hochladen:`n$($uploadResult.Error)", "Fehler", "OK", "Error")
                    $controls['StatusText'].Text = "Upload fehlgeschlagen"
                }
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $($_.Exception.Message)", "Fehler", "OK", "Error")
                $controls['StatusText'].Text = "Upload fehlgeschlagen"
            }
        } else {
            $controls['StatusText'].Text = "Bereit"
        }
    })
    
    # Plugin category filter and search handlers
    $controls['PluginCategoryFilter'].Add_SelectionChanged({
        # Trigger store refresh with new filter
        $controls['BtnBrowseStore'].RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Button]::ClickEvent)))
    })
    
    $controls['PluginSortOrder'].Add_SelectionChanged({
        # Trigger store refresh with new sort
        $controls['BtnBrowseStore'].RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Button]::ClickEvent)))
    })
    
    $controls['BtnPluginSearch'].Add_Click({
        # Trigger store refresh with search
        $controls['BtnBrowseStore'].RaiseEvent((New-Object System.Windows.RoutedEventArgs([System.Windows.Controls.Button]::ClickEvent)))
    })
    
    # Tools Tab Button Handlers
    $controls['BtnToolLatencyMon'].Add_Click({
        $toolPath = Join-Path $script:ModuleRoot "tools\LatencyMon\LatMon.exe"
        if (Test-Path $toolPath) {
            Start-Process $toolPath
            $controls['StatusText'].Text = "LatencyMon gestartet"
        } else {
            $result = [System.Windows.MessageBox]::Show("LatencyMon nicht gefunden.`nJetzt herunterladen?", "Tool fehlt", "YesNo", "Question")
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
            $result = [System.Windows.MessageBox]::Show("TCP Optimizer nicht gefunden.`nJetzt herunterladen?", "Tool fehlt", "YesNo", "Question")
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
            $result = [System.Windows.MessageBox]::Show("MSI Utility nicht gefunden.`nJetzt herunterladen?", "Tool fehlt", "YesNo", "Question")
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
            $result = [System.Windows.MessageBox]::Show("GPU-Z nicht gefunden.`nJetzt herunterladen?", "Tool fehlt", "YesNo", "Question")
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
            $result = [System.Windows.MessageBox]::Show("CPU-Z nicht gefunden.`nJetzt herunterladen?", "Tool fehlt", "YesNo", "Question")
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
            $result = [System.Windows.MessageBox]::Show("HWiNFO nicht gefunden.`nJetzt herunterladen?", "Tool fehlt", "YesNo", "Question")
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
            $result = [System.Windows.MessageBox]::Show("NVCleanstall nicht gefunden.`nJetzt herunterladen?", "Tool fehlt", "YesNo", "Question")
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
                
                [System.Windows.MessageBox]::Show($msg, "Kompatibilitäts-Scan", "OK", "Information")
                $controls['StatusText'].Text = "Scan abgeschlossen"
            } catch {
                [System.Windows.MessageBox]::Show("Fehler beim Scan: $_", "Fehler", "OK", "Error")
                $controls['StatusText'].Text = "Scan fehlgeschlagen"
            }
        })
    })
    
    # Ultra Instinct NIC Tuner - Direct tuning from home screen
    $controls['BtnTGFNetOptimize'].Add_Click({
        $result = [System.Windows.MessageBox]::Show(
            "⚡ ULTRA INSTINCT NIC TUNING ⚡`n`nVendor-optimierte Einstellungen für:`n• Intel (I219, I225, I226, X550, E810)`n• Realtek (RTL8xxx)`n• Killer (E2xxx, E3xxx)`n• Aquantia/Marvell (AQC, AQtion)`n• Broadcom (NetXtreme)`n• Mellanox (ConnectX)`n• MediaTek/Ralink (WiFi)`n• Qualcomm/Atheros (WiFi)`n• Intel WiFi (AX201-411, BE200)`n`nOptimierungen:`n✓ Flow Control OFF`n✓ Interrupt Moderation OFF`n✓ EEE/Power Saving OFF`n✓ Nagle's Algorithm OFF`n✓ RSS aktiviert`n`nFortfahren?",
            "Ultra Instinct NIC Tuner", "YesNo", "Question"
        )
        if ($result -eq "Yes") {
            $controls['StatusText'].Text = "⚡ Ultra Instinct NIC Tuning läuft..."
            try {
                # Create backup first
                $backupResult = Backup-TGFNICSettings
                if ($backupResult.Success) {
                    $controls['StatusText'].Text = "Backup erstellt: $($backupResult.Path)"
                }
                
                # Apply tuning
                $tuningResults = Invoke-TGFUltraNICTuning
                $totalChanges = ($tuningResults | ForEach-Object { $_.Changes.Count } | Measure-Object -Sum).Sum
                
                $msg = "⚡ ULTRA INSTINCT TUNING ABGESCHLOSSEN ⚡`n`n"
                foreach ($r in $tuningResults) {
                    $msg += "📡 $($r.Adapter) [$($r.Vendor)]`n"
                    $msg += "   $($r.Changes.Count) Optimierungen`n"
                }
                $msg += "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
                $msg += "Gesamt: $totalChanges Änderungen`n"
                $msg += "Backup: $($backupResult.Path)`n`n"
                $msg += "💡 Tipp: Netzwerkadapter neustarten`n   oder PC rebooten für volle Wirkung!"
                
                [System.Windows.MessageBox]::Show($msg, "Ultra Instinct Complete", "OK", "Information")
                $controls['StatusText'].Text = "⚡ $totalChanges NIC-Optimierungen angewendet!"
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
                $controls['StatusText'].Text = "Tuning fehlgeschlagen"
            }
        }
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
            [System.Windows.MessageBox]::Show("Fehler beim Backup: $_", "Fehler", "OK", "Error")
        }
    })
    
    # TGF MSI-X Configurator
    $controls['BtnTGFMsiAll'].Add_Click({
        $result = [System.Windows.MessageBox]::Show("MSI-Mode für ALLE Geräte aktivieren?`n(GPU, USB, NIC)`n`n⚠️ Erfordert Neustart!", "MSI-X Config", "YesNo", "Warning")
        if ($result -eq "Yes") {
            $controls['StatusText'].Text = "Konfiguriere MSI-Mode..."
            try {
                # TweakEngine already loaded
                $msiResult = Set-TGFMsiMode -All
                
                $msg = "MSI-Konfiguration abgeschlossen!`n`n"
                $msg += "Geräte konfiguriert: $($msiResult.Devices.Count)`n`n"
                foreach ($d in $msiResult.Devices) {
                    $msg += "$($d.Type): $($d.Name)`n"
                }
                $msg += "`n⚠️ NEUSTART ERFORDERLICH!"
                
                [System.Windows.MessageBox]::Show($msg, "MSI-X Config", "OK", "Information")
                $controls['StatusText'].Text = "MSI konfiguriert - Neustart erforderlich"
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
            }
        }
    })
    
    $controls['BtnTGFMsiGpu'].Add_Click({
        $controls['StatusText'].Text = "Konfiguriere MSI für GPU..."
        try {
            # TweakEngine already loaded
            $msiResult = Set-TGFMsiMode -GPU
            [System.Windows.MessageBox]::Show("GPU MSI-Mode aktiviert für $($msiResult.Devices.Count) Gerät(e)`n`n⚠️ Neustart erforderlich!", "MSI-X Config", "OK", "Information")
            $controls['StatusText'].Text = "GPU MSI konfiguriert"
        } catch {
            [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
        }
    })
    
    $controls['BtnTGFMsiUsb'].Add_Click({
        $controls['StatusText'].Text = "Konfiguriere MSI für USB..."
        try {
            # TweakEngine already loaded
            $msiResult = Set-TGFMsiMode -USB
            [System.Windows.MessageBox]::Show("USB MSI-Mode aktiviert für $($msiResult.Devices.Count) Gerät(e)`n`n⚠️ Neustart erforderlich!", "MSI-X Config", "OK", "Information")
            $controls['StatusText'].Text = "USB MSI konfiguriert"
        } catch {
            [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
        }
    })
    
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
                    TGFVersion = "5.0.3"
                    PowerShell = $PSVersionTable.PSVersion.ToString()
                    Admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
                }
                
                $exportPath = Join-Path $env:TEMP "TGF5_Debug_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
                $debugInfo | ConvertTo-Json -Depth 5 | Set-Content $exportPath
                
                [System.Windows.Clipboard]::SetText(($debugInfo | ConvertTo-Json -Depth 5))
                [System.Windows.MessageBox]::Show("Debug-Info in Zwischenablage kopiert und gespeichert unter:`n$exportPath", "Debug Export", "OK", "Information")
                $controls['StatusText'].Text = "Debug-Info exportiert"
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $_", "Debug Export", "OK", "Error")
            }
        })
    }
    
    if ($controls['BtnClearLogs']) {
        $controls['BtnClearLogs'].Add_Click({
            $result = [System.Windows.MessageBox]::Show("Alle TGF5 Logs löschen?", "Logs löschen", "YesNo", "Question")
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
                    $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal.jsonl"
                    if (-not (Test-Path $journalPath)) {
                        $controls['TweakHealthStatus'].Text = "⚠️ Keine Tweaks angewendet"
                        $controls['StatusText'].Text = "Keine Tweaks im Journal"
                        return
                    }
                    
                    $journal = Get-Content $journalPath | ForEach-Object { $_ | ConvertFrom-Json }
                    $catalog = Get-TGFTweakCatalog
                    
                    $active = 0
                    $inactive = 0
                    $inactiveTweaks = @()
                    
                    foreach ($entry in $journal) {
                        $tweak = $catalog | Where-Object { $_.Id -eq $entry.TweakId } | Select-Object -First 1
                        if ($tweak -and $tweak.Probe) {
                            try {
                                $probeBlock = [ScriptBlock]::Create($tweak.Probe)
                                $isActive = & $probeBlock
                                if ($isActive) { $active++ } else { $inactive++; $inactiveTweaks += $tweak.Name }
                            } catch { $inactive++; $inactiveTweaks += $tweak.Name }
                        }
                    }
                    
                    if ($inactive -eq 0) {
                        $controls['TweakHealthStatus'].Text = "✅ Alle $active Tweaks aktiv"
                        $controls['TweakHealthStatus'].Foreground = "#22c55e"
                    } else {
                        $controls['TweakHealthStatus'].Text = "⚠️ $inactive von $($active + $inactive) Tweaks inaktiv"
                        $controls['TweakHealthStatus'].Foreground = "#f59e0b"
                    }
                    $controls['StatusText'].Text = "Health Check: $active aktiv, $inactive inaktiv"
                } catch {
                    $controls['TweakHealthStatus'].Text = "❌ Fehler"
                    $controls['StatusText'].Text = "Health Check fehlgeschlagen: $_"
                }
            })
        })
    }
    
    if ($controls['BtnReapplyTweaks']) {
        $controls['BtnReapplyTweaks'].Add_Click({
            $result = [System.Windows.MessageBox]::Show("Alle Tweaks aus dem Journal neu anwenden?`n`nDies wendet alle zuvor konfigurierten Tweaks erneut an.", "Tweaks neu anwenden", "YesNo", "Question")
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "♻️ Wende Tweaks neu an..."
                try {
                    $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal.jsonl"
                    if (Test-Path $journalPath) {
                        $journal = Get-Content $journalPath | ForEach-Object { $_ | ConvertFrom-Json }
                        $catalog = Get-TGFTweakCatalog
                        $applied = 0
                        
                        foreach ($entry in $journal) {
                            $tweak = $catalog | Where-Object { $_.Id -eq $entry.TweakId } | Select-Object -First 1
                            if ($tweak) {
                                $result = Invoke-TGFApply -Tweak $tweak
                                if ($result.Success) { $applied++ }
                            }
                        }
                        
                        [System.Windows.MessageBox]::Show("$applied Tweaks neu angewendet!", "Tweaks angewendet", "OK", "Information")
                        $controls['StatusText'].Text = "$applied Tweaks neu angewendet"
                    }
                } catch {
                    [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
                }
            }
        })
    }
    
    # System Repair Tools
    if ($controls['BtnSFCRepair']) {
        $controls['BtnSFCRepair'].Add_Click({
            $result = [System.Windows.MessageBox]::Show(
                "System-Reparatur starten?`n`nDies führt folgende Befehle aus:`n• DISM /Online /Cleanup-Image /RestoreHealth`n• SFC /scannow`n`nDauer: ca. 10-30 Minuten`nErfordert Administrator-Rechte!",
                "System Reparatur", "YesNo", "Question"
            )
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "[T] Starte System-Reparatur..."
                Start-Process powershell -Verb RunAs -ArgumentList "-NoExit -Command `"Write-Host 'TGF5 System Reparatur' -ForegroundColor Cyan; Write-Host ''; Write-Host '[1/2] DISM RestoreHealth...' -ForegroundColor Yellow; DISM /Online /Cleanup-Image /RestoreHealth; Write-Host ''; Write-Host '[2/2] SFC Scannow...' -ForegroundColor Yellow; sfc /scannow; Write-Host ''; Write-Host 'Fertig! Druecke Enter zum Schliessen.' -ForegroundColor Green; Read-Host`""
                $controls['StatusText'].Text = "System-Reparatur gestartet (externes Fenster)"
            }
        })
    }
    
    if ($controls['BtnResetWU']) {
        $controls['BtnResetWU'].Add_Click({
            $result = [System.Windows.MessageBox]::Show(
                "Windows Update zurücksetzen?`n`nDies stoppt den Update-Dienst und löscht den Cache.`nDanach werden Updates neu heruntergeladen.",
                "Update Reset", "YesNo", "Warning"
            )
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "[~] Setze Windows Update zurück..."
                try {
                    Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
                    Stop-Service bits -Force -ErrorAction SilentlyContinue
                    Remove-Item "$env:SystemRoot\SoftwareDistribution\*" -Recurse -Force -ErrorAction SilentlyContinue
                    Start-Service wuauserv
                    Start-Service bits
                    [System.Windows.MessageBox]::Show("Windows Update Cache gelöscht!`n`nBitte führe Windows Update erneut aus.", "Erfolg", "OK", "Information")
                    $controls['StatusText'].Text = "✅ Windows Update zurückgesetzt"
                } catch {
                    [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
                }
            }
        })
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
                [System.Windows.MessageBox]::Show("Bereinigung abgeschlossen!`n`n$freedMB MB freigegeben", "Disk Cleanup", "OK", "Information")
                $controls['StatusText'].Text = "✅ $freedMB MB freigegeben"
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
            }
        })
    }
    
    if ($controls['BtnExportProfile']) {
        $controls['BtnExportProfile'].Add_Click({
            try {
                $dialog = New-Object Microsoft.Win32.SaveFileDialog
                $dialog.Filter = "JSON Profile (*.json)|*.json"
                $dialog.DefaultExt = ".json"
                $dialog.FileName = "TGF5_Profile_$(Get-Date -Format 'yyyyMMdd')"
                
                if ($dialog.ShowDialog()) {
                    $tweakProfile = @{
                        ExportDate = (Get-Date).ToString("o")
                        Version = "5.0"
                        AppliedTweaks = Get-TGFAppliedTweaks
                        Settings = Get-TGFSettings
                    }
                    $tweakProfile | ConvertTo-Json -Depth 10 | Set-Content $dialog.FileName -Encoding UTF8
                    [System.Windows.MessageBox]::Show("Profil exportiert nach:`n$($dialog.FileName)", "Export", "OK", "Information")
                    $controls['StatusText'].Text = "Profil exportiert"
                }
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $_", "Export Fehler", "OK", "Error")
            }
        })
    }
    
    if ($controls['BtnImportProfile']) {
        $controls['BtnImportProfile'].Add_Click({
            try {
                $dialog = New-Object Microsoft.Win32.OpenFileDialog
                $dialog.Filter = "JSON Profile (*.json)|*.json"
                
                if ($dialog.ShowDialog()) {
                    $tweakProfile = Get-Content $dialog.FileName -Raw | ConvertFrom-Json
                    $tweakCount = if ($tweakProfile.AppliedTweaks) { $tweakProfile.AppliedTweaks.Count } else { 0 }
                    
                    $result = [System.Windows.MessageBox]::Show(
                        "Profil importieren?`n`nVersion: $($tweakProfile.Version)`nExport-Datum: $($tweakProfile.ExportDate)`nTweaks: $tweakCount",
                        "Import", "YesNo", "Question"
                    )
                    
                    if ($result -eq "Yes") {
                        [System.Windows.MessageBox]::Show("Profil-Import wird in zukünftiger Version unterstützt!", "Info", "OK", "Information")
                        $controls['StatusText'].Text = "Profil geladen (Preview)"
                    }
                }
            } catch {
                [System.Windows.MessageBox]::Show("Fehler: $_", "Import Fehler", "OK", "Error")
            }
        })
    }
    
    # DNS Benchmark in Benchmarks Tab (BtnDNSBenchmark2) - Top German DNS Servers (Timer-based async)
    if ($controls['BtnDNSBenchmark2']) {
        $controls['BtnDNSBenchmark2'].Add_Click({
            $controls['BtnDNSBenchmark2'].IsEnabled = $false
            if ($controls['DNSBenchRunningIndicator']) {
                $controls['DNSBenchRunningIndicator'].Visibility = "Visible"
            }
            
            # Top 50 German DNS Servers
            $script:DNSServerList = @(
                # Public High-Speed Resolver (1-20)
                @{Name="DNSForge"; IP="176.9.93.198"; Location="Nuernberg"},
                @{Name="DNSForge 2"; IP="176.9.1.117"; Location="Nuernberg"},
                @{Name="Dismail"; IP="116.203.32.217"; Location="Falkenstein"},
                @{Name="Dismail 2"; IP="159.69.114.157"; Location="Nuernberg"},
                @{Name="Digitalcourage"; IP="5.9.164.112"; Location="Deutschland"},
                @{Name="LibreDNS"; IP="116.202.176.26"; Location="Deutschland"},
                @{Name="FFMUC Frankfurt"; IP="5.1.66.255"; Location="Frankfurt"},
                @{Name="FFMUC Muenchen"; IP="185.150.99.255"; Location="Muenchen"},
                @{Name="DNS.SB"; IP="185.222.222.222"; Location="Falkenstein"},
                @{Name="DNS.SB 2"; IP="45.11.45.11"; Location="Deutschland"},
                @{Name="Digitale Ges."; IP="185.95.218.42"; Location="Zuerich"},
                @{Name="Quad9"; IP="9.9.9.9"; Location="Frankfurt"},
                @{Name="Quad9 Sec"; IP="9.9.9.10"; Location="Frankfurt"},
                @{Name="Cloudflare"; IP="1.1.1.1"; Location="Diverse DE"},
                @{Name="Cloudflare 2"; IP="1.0.0.1"; Location="Diverse DE"},
                @{Name="Google"; IP="8.8.8.8"; Location="Diverse DE"},
                @{Name="Google 2"; IP="8.8.4.4"; Location="Diverse DE"},
                @{Name="UncensoredDNS"; IP="91.239.100.100"; Location="Frankfurt"},
                @{Name="OpenDNS"; IP="208.67.222.222"; Location="Frankfurt"},
                @{Name="CleanBrowsing"; IP="185.228.168.9"; Location="Frankfurt"},
                # ISP Resolver (21-35)
                @{Name="Telekom"; IP="194.25.225.19"; Location="Deutschland"},
                @{Name="Telekom 2"; IP="194.25.225.3"; Location="Deutschland"},
                @{Name="Vodafone"; IP="145.253.2.19"; Location="Duesseldorf"},
                @{Name="Vodafone 2"; IP="145.253.2.75"; Location="Essen"},
                @{Name="O2"; IP="62.109.121.1"; Location="Muenchen"},
                @{Name="O2 2"; IP="62.109.121.2"; Location="Muenchen"},
                @{Name="1&1 Versatel W"; IP="62.220.18.8"; Location="West"},
                @{Name="1&1 Versatel N"; IP="89.246.64.8"; Location="Nord"},
                @{Name="EWE Tel"; IP="212.6.64.161"; Location="Oldenburg"},
                @{Name="EWE Tel 2"; IP="212.6.64.162"; Location="Oldenburg"},
                @{Name="NetCologne"; IP="194.8.194.60"; Location="Koeln"},
                @{Name="M-Net"; IP="82.135.31.211"; Location="Muenchen"},
                @{Name="Wilhelm.tel"; IP="213.209.104.220"; Location="Norderstedt"},
                @{Name="Pyur"; IP="85.239.118.208"; Location="Berlin"},
                @{Name="DNS0.eu"; IP="193.110.81.0"; Location="EU"},
                # Universities (36-45)
                @{Name="BelWue"; IP="129.143.2.1"; Location="Stuttgart"},
                @{Name="BelWue 2"; IP="129.143.2.4"; Location="Stuttgart"},
                @{Name="TU Dresden"; IP="141.30.1.1"; Location="Dresden"},
                @{Name="RWTH Aachen"; IP="134.130.4.1"; Location="Aachen"},
                @{Name="Uni Freiburg"; IP="132.230.200.200"; Location="Freiburg"},
                @{Name="TU Berlin"; IP="130.149.4.20"; Location="Berlin"},
                @{Name="LMU Muenchen"; IP="129.187.214.135"; Location="Muenchen"},
                @{Name="KIT Karlsruhe"; IP="129.13.64.5"; Location="Karlsruhe"},
                @{Name="Uni Koeln"; IP="134.95.4.1"; Location="Koeln"},
                @{Name="Uni Frankfurt"; IP="141.2.1.1"; Location="Frankfurt"},
                # Hosting (46-50)
                @{Name="Hetzner"; IP="213.133.98.98"; Location="Nuernberg"},
                @{Name="Hetzner 2"; IP="213.133.99.99"; Location="Nuernberg"},
                @{Name="Strato"; IP="81.169.163.106"; Location="Berlin"},
                @{Name="IONOS"; IP="212.227.123.16"; Location="Karlsruhe"},
                @{Name="AdGuard"; IP="94.140.14.14"; Location="Frankfurt"}
            )
            $script:DNSResults = @()
            $script:DNSIndex = 0
            $script:DNSTotal = $script:DNSServerList.Count
            
            # Store controls reference for timer
            $script:DNSControls = $controls
            $script:DNSSpinner = @('|', '/', '-', '\')
            $script:DNSSpinIdx = 0
            
            $controls['DNSBenchRunningText'].Text = "Starte Test..."
            $controls['DNSBestResult'].Text = "Initialisiere..."
            
            # Sequential timer-based ping with 3 runs for accuracy
            $script:DNSRun = 1
            $script:DNSMaxRuns = 3
            $script:DNSAllResults = @{}  # Hash: IP -> array of times
            $script:DNSIndex = 0
            
            $script:DNSTimer = New-Object System.Windows.Threading.DispatcherTimer
            $script:DNSTimer.Interval = [TimeSpan]::FromMilliseconds(80)
            $script:DNSTimer.Add_Tick({
                if ($script:DNSIndex -ge $script:DNSTotal) {
                    # End of current run
                    if ($script:DNSRun -lt $script:DNSMaxRuns) {
                        # Start next run
                        $script:DNSRun++
                        $script:DNSIndex = 0
                        $script:DNSControls['DNSBestResult'].Text = "Run $($script:DNSRun)/$($script:DNSMaxRuns)..."
                        return
                    }
                    
                    # All 3 runs done - calculate averages
                    $script:DNSTimer.Stop()
                    $script:DNSControls['DNSBenchRunningIndicator'].Visibility = "Collapsed"
                    $script:DNSControls['BtnDNSBenchmark2'].IsEnabled = $true
                    
                    # Calculate average for each server
                    $script:DNSResults = @()
                    foreach ($dns in $script:DNSServerList) {
                        $times = $script:DNSAllResults[$dns.IP]
                        if ($times -and $times.Count -gt 0) {
                            $avg = [math]::Round(($times | Measure-Object -Average).Average, 1)
                            $script:DNSResults += [PSCustomObject]@{ Name = $dns.Name; IP = $dns.IP; Location = $dns.Location; AvgMs = $avg }
                        }
                    }
                    
                    if ($script:DNSResults.Count -gt 0) {
                        $sorted = $script:DNSResults | Sort-Object AvgMs
                        $best = $sorted | Select-Object -First 1
                        $script:BestDNS = $best
                        
                        $script:DNSControls['DNSBestResult'].Text = "Bester: $($best.Name) - $($best.AvgMs) ms"
                        $script:DNSControls['StatusText'].Text = "DNS: $($best.Name) ($($best.AvgMs) ms)"
                        
                        $top5 = $sorted | Select-Object -First 5
                        $msg = "DNS Benchmark (3 Runs Durchschnitt):`n`n"
                        $rank = 1
                        foreach ($r in $top5) {
                            $msg += "#$rank $($r.Name): $($r.AvgMs) ms`n"
                            $rank++
                        }
                        $msg += "`nBester: $($best.Name) - $($best.IP)"
                        $msg += "`n`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
                        $msg += "`n💡 TIPP: Ultra Instinct NIC Tuner"
                        $msg += "`nFür noch bessere Latenz den NIC Tuner"
                        $msg += "`nim Tools-Tab ausführen! Er optimiert"
                        $msg += "`nNagle, Flow Control, Interrupt Mod."
                        [System.Windows.MessageBox]::Show($msg, "DNS Benchmark", "OK", "Information")
                    } else {
                        $script:DNSControls['DNSBestResult'].Text = "Keine Ergebnisse"
                    }
                    return
                }
                
                # Test one DNS server per tick
                $dns = $script:DNSServerList[$script:DNSIndex]
                $current = $script:DNSIndex + 1
                $totalProgress = (($script:DNSRun - 1) * $script:DNSTotal) + $current
                $totalMax = $script:DNSMaxRuns * $script:DNSTotal
                
                $script:DNSControls['StatusText'].Text = "Run $($script:DNSRun)/3 [$current/$($script:DNSTotal)] $($dns.Name)"
                $script:DNSControls['DNSBenchRunningText'].Text = "[$totalProgress/$totalMax] $($dns.Name)"
                $script:DNSControls['DNSBestResult'].Text = "Run $($script:DNSRun): $($dns.IP)"
                
                # Quick ping with short timeout
                try {
                    $ping = New-Object System.Net.NetworkInformation.Ping
                    $reply = $ping.Send($dns.IP, 400)  # 400ms timeout
                    $ms = if ($reply.Status -eq 'Success') { $reply.RoundtripTime } else { 999 }
                    $ping.Dispose()
                } catch {
                    $ms = 999
                }
                
                # Store result
                if (-not $script:DNSAllResults.ContainsKey($dns.IP)) {
                    $script:DNSAllResults[$dns.IP] = @()
                }
                $script:DNSAllResults[$dns.IP] += $ms
                $script:DNSIndex++
            })
            $script:DNSTimer.Start()
        })
    }
    
    # DNS Apply in Benchmarks Tab (BtnDNSApply2)
    if ($controls['BtnDNSApply2']) {
        $controls['BtnDNSApply2'].Add_Click({
            if (-not $script:BestDNS) {
                [System.Windows.MessageBox]::Show("Bitte zuerst DNS Benchmark ausführen!", "DNS Setzen", "OK", "Warning")
                return
            }
            
            $result = [System.Windows.MessageBox]::Show("DNS auf $($script:BestDNS.Name) ($($script:BestDNS.IP)) setzen?", "DNS Setzen", "YesNo", "Question")
            if ($result -eq "Yes") {
                try {
                    $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
                    foreach ($adapter in $adapters) {
                        Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses @($script:BestDNS.IP, "1.0.0.1") -ErrorAction SilentlyContinue
                    }
                    [System.Windows.MessageBox]::Show("DNS auf $($script:BestDNS.Name) gesetzt!", "DNS Setzen", "OK", "Information")
                    $controls['StatusText'].Text = "DNS gesetzt: $($script:BestDNS.Name)"
                } catch {
                    [System.Windows.MessageBox]::Show("Fehler: $_", "DNS Setzen", "OK", "Error")
                }
            }
        })
    }
    
    # Network Leaderboard - Reusable loader function
    $script:LoadNetworkLeaderboard = {
        $netList = $script:LBControls['NetworkLeaderboardList']
        $statusText = $script:LBControls['StatusText']
        $period = $script:NetLBPeriod
        $periodText = switch ($period) { "all" { "Gesamt" } "week" { "Woche" } "month" { "Monat" } }
        
        if (-not $netList) { return }
        
        $statusText.Text = "Lade Netzwerk LB ($periodText)..."
        $netList.Children.Clear()
        
        try {
            # Use new secure API
            $apiResult = Get-TGFNetworkLeaderboardAPI -Limit 100
            
            $entries = @()
            if ($apiResult.Success -and $apiResult.Data.entries) { 
                $entries = @($apiResult.Data.entries) 
            }
            
            if ($entries.Count -eq 0) {
                $emptyText = New-Object System.Windows.Controls.TextBlock
                $emptyText.Text = "Keine Leaderboard-Daten verfuegbar"
                $emptyText.Foreground = "#9ca3af"
                $emptyText.HorizontalAlignment = "Center"
                $netList.Children.Add($emptyText)
                $statusText.Text = "Leaderboard leer"
                return
            }
            
            # Filter by period using foreach (same pattern as System LB)
            $now = Get-Date
            $filteredEntries = @()
            foreach ($e in $entries) {
                $includeEntry = $false
                
                if ($period -eq "all") {
                    $includeEntry = $true
                } else {
                    # Check both 'date' and 'timestamp' fields (CDN uses timestamp)
                    $dateStr = if ($e.date) { $e.date } elseif ($e.timestamp) { $e.timestamp } else { $null }
                    if ($dateStr) {
                        try {
                            $entryDate = [DateTime]::Parse($dateStr)
                            if ($period -eq "week" -and $entryDate -gt $now.AddDays(-7)) {
                                $includeEntry = $true
                            } elseif ($period -eq "month" -and $entryDate -gt $now.AddDays(-30)) {
                                $includeEntry = $true
                            }
                        } catch { }
                    }
                }
                
                if ($includeEntry) { $filteredEntries += $e }
            }
            
            if ($filteredEntries.Count -eq 0) {
                $emptyText = New-Object System.Windows.Controls.TextBlock
                $emptyText.Text = "Keine Einträge für $periodText gefunden."
                $emptyText.Foreground = "#9ca3af"
                $emptyText.HorizontalAlignment = "Center"
                $emptyText.TextAlignment = "Center"
                $emptyText.Margin = New-Object System.Windows.Thickness(0,20,0,0)
                $netList.Children.Add($emptyText)
                $statusText.Text = "Keine Einträge ($periodText)"
                return
            }
            
            # Sort by avgPing (lower is better)
            $sortedEntries = $filteredEntries | Sort-Object -Property { if ($_.avgPing) { [double]$_.avgPing } else { 9999 } } | Select-Object -First 15
            $rank = 1
            
            foreach ($entry in $sortedEntries) {
                $item = New-Object System.Windows.Controls.Border
                $item.Background = if ($rank -le 3) { "#1a1a2e" } else { "#1e1e1e" }
                $item.CornerRadius = "6"
                $item.Padding = "10,8"
                $item.Margin = "0,3"
                
                $grid = New-Object System.Windows.Controls.Grid
                $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = "30"
                $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = "*"
                $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = "Auto"
                $grid.ColumnDefinitions.Add($col1)
                $grid.ColumnDefinitions.Add($col2)
                $grid.ColumnDefinitions.Add($col3)
                
                $rankIcon = if ($rank -eq 1) { "🥇" } elseif ($rank -eq 2) { "🥈" } elseif ($rank -eq 3) { "🥉" } else { "#$rank" }
                $rankText = New-Object System.Windows.Controls.TextBlock
                $rankText.Text = $rankIcon
                $rankText.Foreground = "#ffffff"
                $rankText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($rankText, 0)
                
                $nameText = New-Object System.Windows.Controls.TextBlock
                $nameText.Text = if ($entry.nickname) { $entry.nickname } elseif ($entry.username) { $entry.username } else { "Anonym" }
                $nameText.Foreground = "#9ca3af"
                $nameText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($nameText, 1)
                
                $scoreText = New-Object System.Windows.Controls.TextBlock
                $pingVal = if ($entry.avgPing) { $entry.avgPing } else { "?" }
                $scoreText.Text = "$pingVal ms"
                $scoreText.Foreground = "#3b82f6"
                $scoreText.FontWeight = "Bold"
                $scoreText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($scoreText, 2)
                
                $grid.Children.Add($rankText)
                $grid.Children.Add($nameText)
                $grid.Children.Add($scoreText)
                $item.Child = $grid
                
                $netList.Children.Add($item)
                $rank++
            }
            
            $statusText.Text = "Netzwerk LB ($periodText): $(@($sortedEntries).Count) Einträge"
        } catch {
            $errorText = New-Object System.Windows.Controls.TextBlock
            $errorText.Text = "Leaderboard nicht verfügbar`n(Server offline)"
            $errorText.Foreground = "#6b7280"
            $errorText.HorizontalAlignment = "Center"
            $errorText.TextAlignment = "Center"
            $errorText.Margin = "0,20,0,0"
            $netList.Children.Add($errorText)
            $statusText.Text = "Netzwerk-Leaderboard offline"
        }
    }
    
    # Network Leaderboard Buttons
    if ($controls['BtnLoadNetworkLeaderboard']) {
        $controls['BtnLoadNetworkLeaderboard'].Add_Click({ & $script:LoadNetworkLeaderboard })
    }
    
    # Network Leaderboard Tab Handlers (after function definition)
    $controls['BtnNetLBAll'].Add_Click({ $script:NetLBPeriod = "all"; & $script:StyleLBTabs "net" "all"; & $script:LoadNetworkLeaderboard })
    $controls['BtnNetLBWeek'].Add_Click({ $script:NetLBPeriod = "week"; & $script:StyleLBTabs "net" "week"; & $script:LoadNetworkLeaderboard })
    $controls['BtnNetLBMonth'].Add_Click({ $script:NetLBPeriod = "month"; & $script:StyleLBTabs "net" "month"; & $script:LoadNetworkLeaderboard })
    
    if ($controls['BtnUploadNetworkScore']) {
        $controls['BtnUploadNetworkScore'].Add_Click({
            try {
                if (-not $script:LastNetworkBenchmark) {
                    [System.Windows.MessageBox]::Show("Bitte führe zuerst einen Netzwerk-Benchmark durch!", "Upload", "OK", "Warning")
                    return
                }
                
                # Try to load BenchmarkEngine if not already loaded
                $benchmarkPath = Join-Path $script:ModuleRoot "core\BenchmarkEngine.ps1"
                if (Test-Path $benchmarkPath) {
                    . $benchmarkPath
                }
                
                # Get nickname - always show input dialog so user can change it
                $userSettings = $null
                try { $userSettings = Get-TGFUserSettings } catch { }
                $defaultNick = if ($userSettings -and $userSettings.nickname) { $userSettings.nickname } else { $env:USERNAME }
                
                Add-Type -AssemblyName Microsoft.VisualBasic
                $nickname = [Microsoft.VisualBasic.Interaction]::InputBox(
                    "Gib deinen Nickname für das Netzwerk-Leaderboard ein:",
                    "Netzwerk Benchmark Nickname",
                    $defaultNick
                )
                if (-not $nickname -or $nickname.Trim() -eq "") {
                    [System.Windows.MessageBox]::Show("Nickname erforderlich!", "Upload", "OK", "Warning")
                    return
                }
                
                # Save nickname for future use
                try { Set-TGFBenchmarkNickname -Nickname $nickname | Out-Null } catch { }
                
                $hardwareId = Get-TGFUniqueHardwareId
                $avgPing = $script:LastNetworkBenchmark.AvgPing
                
                $confirmResult = [System.Windows.MessageBox]::Show(
                    "Netzwerk-Score hochladen?`n`nNickname: $nickname`nHardware-ID: $($hardwareId.Substring(0,8))...`nØ Ping: $avgPing ms`nCDN: $($script:LastNetworkBenchmark.CDN) ms`nCloudflare: $($script:LastNetworkBenchmark.CF) ms`nGoogle: $($script:LastNetworkBenchmark.Google) ms",
                    "Netzwerk Score hochladen",
                    "YesNo",
                    "Question"
                )
                
                if ($confirmResult -eq "Yes") {
                    $controls['StatusText'].Text = "Lade Netzwerk-Score hoch (API)..."
                    
                    # Use new secure API for upload
                    $upload = Submit-TGFNetworkLeaderboardAPI -Nickname $nickname -AvgPing $avgPing -CDNPing $script:LastNetworkBenchmark.CDN -CFPing $script:LastNetworkBenchmark.CF -GooglePing $script:LastNetworkBenchmark.Google -BestDNS $script:LastNetworkBenchmark.BestDNS
                    
                    if ($upload.Success) {
                        [System.Windows.MessageBox]::Show("Netzwerk-Score hochgeladen!`nRang: $($upload.Rank)`nØ Ping: $avgPing ms", "Upload erfolgreich", "OK", "Information")
                        $controls['StatusText'].Text = "Netzwerk-Score hochgeladen! Rang: $($upload.Rank)"
                    } else {
                        [System.Windows.MessageBox]::Show("Upload fehlgeschlagen: $($upload.Error)", "Upload Fehler", "OK", "Warning")
                        $controls['StatusText'].Text = "Netzwerk-Score Upload fehlgeschlagen"
                    }
                    
                    # Refresh leaderboard display
                    & $script:LoadNetworkLeaderboard
                }
            } catch {
                [System.Windows.MessageBox]::Show("Upload Fehler: $_", "Fehler", "OK", "Error")
            }
        })
    }
    
    # Load last benchmark result from local storage
    function Get-TGFLastBenchmarkResult {
        $benchPath = Join-Path $env:LOCALAPPDATA "TGF5\benchmarks\my_score.json"
        if (Test-Path $benchPath) {
            try {
                $saved = Get-Content $benchPath -Raw | ConvertFrom-Json
                
                # Update Benchmark Tab display
                if ($saved.totalScore) {
                    $controls['BenchCPU'].Text = $saved.scores.CPU.ToString()
                    $controls['BenchGPU'].Text = $saved.scores.GPU.ToString()
                    $controls['BenchDisk'].Text = $saved.scores.Disk.ToString()
                    $controls['BenchRAM'].Text = $saved.scores.RAM.ToString()
                    $controls['BenchLatency'].Text = $saved.scores.Latency.ToString()
                    $controls['BenchTotal'].Text = $saved.totalScore.ToString()
                    
                    # Update Dashboard
                    $controls['DashLastScore'].Text = $saved.totalScore.ToString()
                    
                    # Determine type based on before/after
                    if ($saved.afterScore -gt 0) {
                        $controls['DashScoreType'].Text = "(NACH Tweaks)"
                    } elseif ($saved.beforeScore -gt 0) {
                        $controls['DashScoreType'].Text = "(VOR Tweaks)"
                    }
                    
                    # Store for comparison
                    $script:LastBenchmarkResult = @{
                        Id = $saved.id
                        Type = if ($saved.afterScore -gt 0) { "After" } else { "Before" }
                        TotalScore = $saved.totalScore
                        Scores = @{
                            CPU = $saved.scores.CPU
                            GPU = $saved.scores.GPU
                            Disk = $saved.scores.Disk
                            RAM = $saved.scores.RAM
                            Latency = $saved.scores.Latency
                        }
                        SystemInfo = $saved.systemInfo
                    }
                    
                    Write-Host "[Benchmark] Loaded last result: $($saved.totalScore)" -ForegroundColor Green
                }
            } catch {
                Write-Warning "Failed to load last benchmark: $_"
            }
        }
    }
    
    # Update tweak counters
    function Update-TweakCounters {
        $catalogPath = Join-Path $script:ModuleRoot "catalog"
        $catalogs = Get-ChildItem $catalogPath -Filter "*.json" -EA SilentlyContinue
        $totalTweaks = 0
        foreach ($cat in $catalogs) {
            $content = Get-Content $cat.FullName -Raw | ConvertFrom-Json
            $totalTweaks += $content.tweaks.Count
        }
        $catalogCount = $catalogs.Count
        
        # Count applied tweaks from journal
        $appliedCount = 0
        $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal.jsonl"
        if (Test-Path $journalPath) {
            try {
                $journalEntries = Get-Content $journalPath | ForEach-Object { $_ | ConvertFrom-Json }
                $appliedTweaks = @{}
                foreach ($entry in $journalEntries) {
                    if ($entry.Action -eq "Apply" -and $entry.Success) {
                        $appliedTweaks[$entry.TweakId] = $true
                    } elseif ($entry.Action -eq "Undo" -and $entry.Success) {
                        $appliedTweaks.Remove($entry.TweakId)
                    }
                }
                $appliedCount = $appliedTweaks.Count
            } catch {
                Write-Warning "Failed to count applied tweaks: $_"
            }
        }
        
        $controls['TweakCountTotal'].Text = $totalTweaks.ToString()
        $controls['CatalogCount'].Text = $catalogCount.ToString()
        $controls['TweakCountActive'].Text = $appliedCount.ToString()
        $catalogLabel = if ($script:UseGermanCounter -or $script:CurrentLang -eq "de") { "Kataloge" } else { "Catalogs" }
        $controls['TweakCounter'].Text = "[D] $totalTweaks Tweaks | $catalogCount $catalogLabel | $appliedCount Aktiv"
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
        try {
            $selectedTab = $controls['MainTabControl'].SelectedItem
            if (-not $selectedTab) { return }
            
            $tabName = ""
            $tabHeader = ""
            try { $tabName = if ($selectedTab.Name) { $selectedTab.Name.ToString() } else { "" } } catch { }
            try { $tabHeader = if ($selectedTab.Header) { $selectedTab.Header.ToString() } else { "" } } catch { }
            
            # TWEAKS TAB - Run compatibility check synchronously with popup
            if (($tabName -eq "TabTweaks" -or $tabHeader -match "Tweaks") -and -not $script:CompatibilityChecked) {
                $script:CompatibilityChecked = $true
                $controls['StatusText'].Text = "Pruefe Kompatibilitaet..."
                
                try {
                    $script:CompatibilityResult = Get-TGFSystemCompatibility
                    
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
                            
                            [System.Windows.MessageBox]::Show($msg, "Kompatibilitaets-Warnung", "OK", "Warning")
                            $controls['StatusText'].Text = "$($unsafeTweaks.Count) inkompatible Tweaks"
                        } else {
                            $controls['StatusText'].Text = "System kompatibel"
                        }
                    } else {
                        $controls['StatusText'].Text = "Tweaks bereit"
                    }
                } catch {
                    $controls['StatusText'].Text = "Tweaks bereit"
                }
            }
            
            # BENCHMARK TAB - Load leaderboard on EVERY tab switch
            elseif ($tabName -eq "TabBenchmark" -or $tabHeader -match "Benchmark") {
                $controls['StatusText'].Text = "Lade Leaderboards..."
                $Window.Dispatcher.BeginInvoke([Action]{
                    & $script:LoadSystemLeaderboard
                    & $script:LoadNetworkLeaderboard
                }, [System.Windows.Threading.DispatcherPriority]::Background)
            }
            
            # PLUGINS TAB - Load plugins and store (always refresh)
            elseif ($tabName -eq "TabPlugins" -or $tabHeader -match "Plugins") {
                $controls['StatusText'].Text = "Lade Plugins und Store..."
                $Window.Dispatcher.BeginInvoke([Action]{
                    try {
                        # Load installed plugins with mod-like UI
                        if ($controls['InstalledPluginsList']) {
                            $controls['InstalledPluginsList'].Items.Clear()
                            
                            # Use new PluginManager to get installed plugins
                            $installedPlugins = Get-InstalledPlugins
                            
                            if ($installedPlugins -and $installedPlugins.Count -gt 0) {
                                foreach ($plugin in $installedPlugins) {
                                    # Create plugin card
                                    $pluginCard = New-Object System.Windows.Controls.Border
                                    $pluginCard.Background = $script:BrushConverter.ConvertFromString("#1e1e1e")
                                    $pluginCard.CornerRadius = New-Object System.Windows.CornerRadius(8)
                                    $pluginCard.Padding = New-Object System.Windows.Thickness(12)
                                    $pluginCard.Margin = New-Object System.Windows.Thickness(0,0,0,10)
                                    $pluginCard.Tag = $plugin.Id
                                    
                                    $stack = New-Object System.Windows.Controls.StackPanel
                                    
                                    # Header with name and status
                                    $headerPanel = New-Object System.Windows.Controls.DockPanel
                                    $headerPanel.LastChildFill = $true
                                    
                                    # Enabled toggle
                                    $enabledBadge = New-Object System.Windows.Controls.Border
                                    $enabledColor = if ($plugin.Enabled) { "#22c55e" } else { "#6b7280" }
                                    $enabledBadge.Background = $script:BrushConverter.ConvertFromString($enabledColor)
                                    $enabledBadge.CornerRadius = New-Object System.Windows.CornerRadius(4)
                                    $enabledBadge.Padding = New-Object System.Windows.Thickness(6,2,6,2)
                                    $enabledBadge.Margin = New-Object System.Windows.Thickness(0,0,8,0)
                                    [System.Windows.Controls.DockPanel]::SetDock($enabledBadge, "Right")
                                    $enabledText = New-Object System.Windows.Controls.TextBlock
                                    $enabledText.Text = if ($plugin.Enabled) { "AKTIV" } else { "DEAKTIVIERT" }
                                    $enabledText.FontSize = 9
                                    $enabledText.FontWeight = "Bold"
                                    $enabledText.Foreground = [System.Windows.Media.Brushes]::White
                                    $enabledBadge.Child = $enabledText
                                    $headerPanel.Children.Add($enabledBadge)
                                    
                                    # Plugin name
                                    $nameText = New-Object System.Windows.Controls.TextBlock
                                    $pluginName = if ($script:CurrentLang -eq "de" -and $plugin.NameDE) { $plugin.NameDE } else { $plugin.Name }
                                    $nameText.Text = "🔌 $pluginName v$($plugin.Version)"
                                    $nameText.FontWeight = "Bold"
                                    $nameText.FontSize = 14
                                    $nameText.Foreground = [System.Windows.Media.Brushes]::White
                                    $headerPanel.Children.Add($nameText)
                                    $stack.Children.Add($headerPanel)
                                    
                                    # Author and category
                                    $metaText = New-Object System.Windows.Controls.TextBlock
                                    $metaText.Text = "von $($plugin.Author) • $($plugin.Category)"
                                    $metaText.FontSize = 11
                                    $metaText.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                                    $metaText.Margin = New-Object System.Windows.Thickness(0,4,0,8)
                                    $stack.Children.Add($metaText)
                                    
                                    # Description
                                    $descText = New-Object System.Windows.Controls.TextBlock
                                    $pluginDesc = if ($script:CurrentLang -eq "de" -and $plugin.DescriptionDE) { $plugin.DescriptionDE } else { $plugin.Description }
                                    $descText.Text = $pluginDesc
                                    $descText.TextWrapping = "Wrap"
                                    $descText.FontSize = 12
                                    $descText.Foreground = $script:BrushConverter.ConvertFromString("#e5e7eb")
                                    $descText.Margin = New-Object System.Windows.Thickness(0,0,0,10)
                                    $stack.Children.Add($descText)
                                    
                                    # Try to load plugin actions
                                    $pluginId = $plugin.Id
                                    try {
                                        $loadResult = Import-TGFPlugin -PluginId $pluginId
                                        if ($loadResult.Success -and $loadResult.Actions -and $loadResult.Actions.Count -gt 0) {
                                            # Action buttons panel
                                            $actionsLabel = New-Object System.Windows.Controls.TextBlock
                                            $actionsLabel.Text = "Aktionen:"
                                            $actionsLabel.FontSize = 11
                                            $actionsLabel.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                                            $actionsLabel.Margin = New-Object System.Windows.Thickness(0,0,0,6)
                                            $stack.Children.Add($actionsLabel)
                                            
                                            $buttonPanel = New-Object System.Windows.Controls.WrapPanel
                                            foreach ($action in $loadResult.Actions) {
                                                $btn = New-Object System.Windows.Controls.Button
                                                $actionName = if ($script:CurrentLang -eq "de" -and $action.NameDE) { $action.NameDE } else { $action.Name }
                                                $btn.Content = $actionName
                                                $btn.Padding = New-Object System.Windows.Thickness(10,5,10,5)
                                                $btn.Margin = New-Object System.Windows.Thickness(0,0,6,6)
                                                $riskColor = switch ($action.Risk) { "Safe" { "#22c55e" } "Fast" { "#f59e0b" } "Experimental" { "#ef4444" } default { "#3b82f6" } }
                                                $btn.Background = $script:BrushConverter.ConvertFromString($riskColor)
                                                $btn.Foreground = [System.Windows.Media.Brushes]::White
                                                $btn.Tag = @{ PluginId = $pluginId; ActionId = $action.Id; ActionName = $actionName }
                                                $btn.Add_Click({
                                                    param($clickSender, $clickArgs)
                                                    $actionInfo = $clickSender.Tag
                                                    $confirmResult = [System.Windows.MessageBox]::Show(
                                                        "Plugin-Aktion ausführen?`n`nPlugin: $($actionInfo.PluginId)`nAktion: $($actionInfo.ActionName)",
                                                        "Plugin-Aktion",
                                                        "YesNo",
                                                        "Question"
                                                    )
                                                    if ($confirmResult -eq "Yes") {
                                                        try {
                                                            $script:LBControls['StatusText'].Text = "Führe Plugin-Aktion aus..."
                                                            $execResult = Invoke-TGFPluginAction -PluginId $actionInfo.PluginId -Action $actionInfo.ActionId
                                                            if ($execResult.Success) {
                                                                $msg = "Aktion erfolgreich!`n`n$($execResult.Message)"
                                                                if ($execResult.Changes) { $msg += "`n`nÄnderungen:`n$($execResult.Changes -join "`n")" }
                                                                if ($execResult.Results) { $msg += "`n`nErgebnisse: $($execResult.Results | ConvertTo-Json -Compress)" }
                                                                [System.Windows.MessageBox]::Show($msg, "Erfolg", "OK", "Information")
                                                                $script:LBControls['StatusText'].Text = "Plugin-Aktion abgeschlossen"
                                                            } else {
                                                                [System.Windows.MessageBox]::Show("Fehler: $($execResult.Error)", "Fehler", "OK", "Error")
                                                                $script:LBControls['StatusText'].Text = "Plugin-Aktion fehlgeschlagen"
                                                            }
                                                        } catch {
                                                            [System.Windows.MessageBox]::Show("Ausführungsfehler: $_", "Fehler", "OK", "Error")
                                                        }
                                                    }
                                                })
                                                $buttonPanel.Children.Add($btn)
                                            }
                                            $stack.Children.Add($buttonPanel)
                                        }
                                    } catch { }
                                    
                                    $pluginCard.Child = $stack
                                    $controls['InstalledPluginsList'].Items.Add($pluginCard)
                                }
                            } else {
                                $emptyItem = New-Object System.Windows.Controls.ListBoxItem
                                $emptyItem.Content = "Keine Plugins installiert"
                                $emptyItem.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                                $controls['InstalledPluginsList'].Items.Add($emptyItem)
                            }
                        }
                        
                        # Load community store using Get-AvailablePlugins (API -> CDN -> GitHub -> Local)
                        if ($controls['AvailablePluginsList']) {
                            $controls['AvailablePluginsList'].Items.Clear()
                            $controls['AvailablePluginsList'].Items.Add("Lade Community Store...")
                            try {
                                # Use new PluginManager function with proper fallback chain
                                $storeResponse = Get-AvailablePlugins
                                $storePlugins = if ($storeResponse.plugins) { $storeResponse.plugins } else { @() }
                                $storeSource = if ($storeResponse.source) { $storeResponse.source } else { "unknown" }
                                
                                $controls['AvailablePluginsList'].Items.Clear()
                                if ($storePlugins -and $storePlugins.Count -gt 0) {
                                    foreach ($sp in $storePlugins) {
                                        $item = New-Object System.Windows.Controls.ListBoxItem
                                        $spName = if ($script:CurrentLang -eq "de" -and $sp.nameDE) { $sp.nameDE } else { $sp.name }
                                        $spDesc = if ($script:CurrentLang -eq "de" -and $sp.descriptionDE) { $sp.descriptionDE } else { $sp.description }
                                        $item.Content = "$spName v$($sp.version) - $spDesc"
                                        $item.Foreground = $script:BrushConverter.ConvertFromString("#d1d5db")
                                        $item.Tag = $sp
                                        $controls['AvailablePluginsList'].Items.Add($item)
                                    }
                                    $controls['StatusText'].Text = "$($storePlugins.Count) Plugins geladen ($storeSource)"
                                } else {
                                    $controls['AvailablePluginsList'].Items.Add("Keine Plugins im Store verfuegbar")
                                    $controls['StatusText'].Text = "Store leer ($storeSource)"
                                }
                            } catch {
                                $controls['AvailablePluginsList'].Items.Clear()
                                $controls['AvailablePluginsList'].Items.Add("Store nicht erreichbar - Offline-Modus")
                                $controls['StatusText'].Text = "Store Fehler: $_"
                            }
                        } else {
                            $controls['StatusText'].Text = "Plugins geladen"
                        }
                    } catch { $controls['StatusText'].Text = "Plugins bereit" }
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
                                    "RELEASE" { "#ec4899" }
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
                    Write-Host "[DEBUG] Auto-loading Tasks..."
                    if ($controls['TaskList']) {
                        $controls['TaskList'].Items.Clear()
                        $controls['StatusText'].Text = "Lade Tasks..."
                        try {
                            $tasks = Get-TGFScheduledTasks -Filter "All"
                            foreach ($task in ($tasks | Select-Object -First 50)) {
                                $item = New-Object System.Windows.Controls.ListBoxItem
                                $state = if ($task.State -eq "Ready") { "✅" } elseif ($task.State -eq "Disabled") { "⛔" } else { "⏸️" }
                                $item.Content = "$state $($task.Name) [$($task.Category)]"
                                $item.Foreground = $script:BrushConverter.ConvertFromString("#e2e8f0")
                                $item.Tag = $task
                                $controls['TaskList'].Items.Add($item)
                            }
                            $controls['StatusText'].Text = "$($tasks.Count) Tasks geladen"
                        } catch {
                            $controls['StatusText'].Text = "Fehler beim Laden der Tasks"
                        }
                    }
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
                    Write-Host "[DEBUG] Auto-loading Firewall..."
                    $controls['StatusText'].Text = "Lade Firewall-Regeln..."
                    
                    # Use dispatcher to load async and not freeze GUI
                    $Window.Dispatcher.BeginInvoke([Action]{
                        try {
                            if ($controls['FirewallList']) {
                                $controls['FirewallList'].Items.Clear()
                                $loadingText = New-Object System.Windows.Controls.TextBlock
                                $loadingText.Text = "Lade Firewall-Regeln..."
                                $loadingText.Foreground = $script:BrushConverter.ConvertFromString("#facc15")
                                $loadingText.HorizontalAlignment = "Center"
                                $controls['FirewallList'].Items.Add($loadingText)
                            }
                        } catch { }
                        
                        # Defer actual loading to let UI update
                        $Window.Dispatcher.BeginInvoke([Action]{
                            try {
                                $rules = Get-NetFirewallRule -EA SilentlyContinue | Select-Object -First 50 | ForEach-Object {
                                    [PSCustomObject]@{
                                        Name = $_.Name
                                        DisplayName = $_.DisplayName
                                        Direction = $_.Direction.ToString()
                                        Action = $_.Action.ToString()
                                        Enabled = $_.Enabled.ToString()
                                    }
                                }
                                
                                $controls['FirewallList'].Items.Clear()
                                foreach ($rule in $rules) {
                                    $item = New-Object System.Windows.Controls.ListBoxItem
                                    $action = if ($rule.Action -eq "Allow") { "[ALLOW]" } else { "[BLOCK]" }
                                    $dir = if ($rule.Direction -eq "Inbound") { "[IN]" } else { "[OUT]" }
                                    $item.Content = "$action $dir $($rule.DisplayName)"
                                    $item.Foreground = if ($rule.Action -eq "Allow") { $script:BrushConverter.ConvertFromString("#4ade80") } else { $script:BrushConverter.ConvertFromString("#ef4444") }
                                    $item.Tag = $rule.Name
                                    $controls['FirewallList'].Items.Add($item)
                                }
                                $controls['StatusText'].Text = "$(@($rules).Count) Firewall-Regeln geladen"
                            } catch {
                                $controls['StatusText'].Text = "Firewall-Regeln: Fehler"
                            }
                        }, [System.Windows.Threading.DispatcherPriority]::Background)
                    }, [System.Windows.Threading.DispatcherPriority]::Background)
                }
            } catch { }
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
    
    $Window.Dispatcher.InvokeAsync({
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
                $currentDNS = Get-TGFCurrentDNS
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
    
    # Show window
    $Window.ShowDialog() | Out-Null
}

# Export (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function Start-TGFGui
}