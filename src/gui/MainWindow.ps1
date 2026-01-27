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

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$script:GUIRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Import core modules
. (Join-Path $script:ModuleRoot "core\TweakEngine.ps1")
. (Join-Path $script:ModuleRoot "core\SetupWizard.ps1")
. (Join-Path $script:ModuleRoot "core\CDNManager.ps1")
. (Join-Path $script:ModuleRoot "core\AdvancedTools.ps1")
. (Join-Path $script:ModuleRoot "core\APIClient.ps1")
. (Join-Path $script:ModuleRoot "plugins\PluginManager.ps1")

# Reset CDN circuit breaker on GUI start (clear any previous failures)
try { Reset-TGFCircuitBreaker } catch { }

# Import GUI helpers (modular split for maintainability)
. (Join-Path $script:GUIRoot "MainWindow.Helpers.ps1")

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
$XAML = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="TheGeekFreaks Tuning Pack 5.0"
        Height="850" Width="1280"
        MinHeight="700" MinWidth="1000"
        WindowStartupLocation="CenterScreen"
        Background="$($script:theme.PrimaryBg)"
        AllowsTransparency="False">
    
    <Window.Resources>
        <!-- Dynamic Theme Colors -->
        <SolidColorBrush x:Key="PrimaryBg" Color="$($script:theme.PrimaryBg)"/>
        <SolidColorBrush x:Key="SecondaryBg" Color="$($script:theme.SecondaryBg)"/>
        <SolidColorBrush x:Key="CardBg" Color="$($script:theme.CardBg)"/>
        <SolidColorBrush x:Key="AccentColor" Color="#9333ea"/>
        <SolidColorBrush x:Key="AccentHover" Color="#a855f7"/>
        <SolidColorBrush x:Key="HighlightColor" Color="#ec4899"/>
        <SolidColorBrush x:Key="TextPrimary" Color="$($script:theme.TextPrimary)"/>
        <SolidColorBrush x:Key="TextSecondary" Color="$($script:theme.TextSecondary)"/>
        <SolidColorBrush x:Key="TextMuted" Color="$($script:theme.TextMuted)"/>
        <SolidColorBrush x:Key="BorderColor" Color="$($script:theme.BorderColor)"/>
        <SolidColorBrush x:Key="SafeColor" Color="#22c55e"/>
        <SolidColorBrush x:Key="FastColor" Color="#eab308"/>
        <SolidColorBrush x:Key="ExperimentalColor" Color="#ef4444"/>
        
        <!-- Modern Button Style with Gradient -->
        <Style TargetType="Button">
            <Setter Property="Background" Value="#9333ea"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="16,10"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="Medium"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="border" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                    <GradientStop Color="#9333ea" Offset="0"/>
                                    <GradientStop Color="#7c3aed" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                            <Border.Effect>
                                <DropShadowEffect Color="#9333ea" BlurRadius="15" Opacity="0.3" ShadowDepth="0"/>
                            </Border.Effect>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Background">
                                    <Setter.Value>
                                        <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                            <GradientStop Color="#a855f7" Offset="0"/>
                                            <GradientStop Color="#8b5cf6" Offset="1"/>
                                        </LinearGradientBrush>
                                    </Setter.Value>
                                </Setter>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Background" Value="#7c3aed"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        
        <!-- Modern Tab Style -->
        <Style TargetType="TabItem">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="$($script:theme.TextSecondary)"/>
            <Setter Property="Padding" Value="20,12"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TabItem">
                        <Border x:Name="Border" Background="Transparent" CornerRadius="8" Padding="{TemplateBinding Padding}" Margin="2,0">
                            <ContentPresenter ContentSource="Header" HorizontalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Border" Property="Background" Value="$($script:theme.CardBg)"/>
                                <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        
        <!-- Modern CheckBox Style -->
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
            <Setter Property="Margin" Value="8,6"/>
            <Setter Property="FontSize" Value="13"/>
        </Style>
        
        <!-- Card Style for Panels -->
        <Style x:Key="CardPanel" TargetType="Border">
            <Setter Property="Background" Value="$($script:theme.SecondaryBg)"/>
            <Setter Property="CornerRadius" Value="12"/>
            <Setter Property="Padding" Value="20"/>
            <Setter Property="BorderBrush" Value="$($script:theme.BorderColor)"/>
            <Setter Property="BorderThickness" Value="1"/>
        </Style>
        
        <!-- Modern Button Style (Named) -->
        <Style x:Key="ModernButton" TargetType="Button">
            <Setter Property="Background" Value="$($script:theme.CardBg)"/>
            <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="$($script:theme.BorderColor)"/>
            <Setter Property="Padding" Value="12,8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}" 
                                BorderBrush="{TemplateBinding BorderBrush}" 
                                BorderThickness="{TemplateBinding BorderThickness}" 
                                CornerRadius="6" 
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="$($script:theme.SecondaryBg)"/>
                </Trigger>
            </Style.Triggers>
        </Style>
        
        <!-- Accent Button Style -->
        <Style x:Key="AccentButton" TargetType="Button">
            <Setter Property="Background" Value="#9333ea"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="15,10"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border Background="{TemplateBinding Background}" 
                                CornerRadius="8" 
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="#a855f7"/>
                </Trigger>
            </Style.Triggers>
        </Style>
        
        <!-- ListBox Style -->
        <Style TargetType="ListBox">
            <Setter Property="Background" Value="$($script:theme.SecondaryBg)"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
        </Style>
        
        <!-- TextBox Style -->
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="$($script:theme.CardBg)"/>
            <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
            <Setter Property="BorderBrush" Value="$($script:theme.BorderColor)"/>
            <Setter Property="Padding" Value="12,10"/>
            <Setter Property="FontSize" Value="13"/>
        </Style>
        
        <!-- ComboBox Style with Dynamic Theme -->
        <Style TargetType="ComboBox">
            <Setter Property="Background" Value="$($script:theme.CardBg)"/>
            <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
            <Setter Property="BorderBrush" Value="$($script:theme.BorderColor)"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleButton" Grid.Column="2" Focusable="false"
                                IsChecked="{Binding Path=IsDropDownOpen,Mode=TwoWay,RelativeSource={RelativeSource TemplatedParent}}"
                                ClickMode="Press">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="Border" Background="$($script:theme.CardBg)" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1" CornerRadius="6">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="30"/>
                                                </Grid.ColumnDefinitions>
                                                <ContentPresenter Grid.Column="0"/>
                                                <Path Grid.Column="1" Data="M0,0 L4,4 L8,0" Stroke="#9ca3af" StrokeThickness="1.5" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="Border" Property="BorderBrush" Value="#9333ea"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" 
                                Margin="10,8,30,8" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False" PopupAnimation="Slide">
                                <Border Background="$($script:theme.SecondaryBg)" BorderBrush="#374151" BorderThickness="1" CornerRadius="6" Margin="0,2,0,0" MinWidth="{TemplateBinding ActualWidth}">
                                    <ScrollViewer MaxHeight="200">
                                        <ItemsPresenter/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        
        <!-- ComboBoxItem Style -->
        <Style TargetType="ComboBoxItem">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#e5e7eb"/>
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#374151"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#9333ea"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        
        <!-- Toggle Switch Style for CheckBoxes -->
        <Style x:Key="ToggleSwitch" TargetType="CheckBox">
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <Grid Width="44" Height="24">
                            <Border x:Name="Background" CornerRadius="12" Background="#374151" Cursor="Hand"/>
                            <Border x:Name="ThumbOff" Width="20" Height="20" CornerRadius="10" Background="#9ca3af" HorizontalAlignment="Left" Margin="2,0,0,0" VerticalAlignment="Center"/>
                            <Border x:Name="ThumbOn" Width="20" Height="20" CornerRadius="10" Background="#fff" HorizontalAlignment="Right" Margin="0,0,2,0" VerticalAlignment="Center" Visibility="Collapsed"/>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="Background" Property="Background" Value="#9333ea"/>
                                <Setter TargetName="ThumbOff" Property="Visibility" Value="Collapsed"/>
                                <Setter TargetName="ThumbOn" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Background" Property="Opacity" Value="0.85"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        
        <!-- Modern Scrollbar Style -->
        <Style TargetType="ScrollBar">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Width" Value="10"/>
            <Setter Property="MinWidth" Value="10"/>
        </Style>
        <Style x:Key="ScrollBarThumb" TargetType="Thumb">
            <Setter Property="Background" Value="#4b5563"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Thumb">
                        <Border Background="{TemplateBinding Background}" CornerRadius="5"/>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="#6b7280"/>
                </Trigger>
            </Style.Triggers>
        </Style>
        <Style TargetType="ScrollViewer">
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ScrollViewer">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <ScrollContentPresenter Grid.Column="0"/>
                            <ScrollBar x:Name="PART_VerticalScrollBar" Grid.Column="1" 
                                       Value="{TemplateBinding VerticalOffset}"
                                       Maximum="{TemplateBinding ScrollableHeight}"
                                       ViewportSize="{TemplateBinding ViewportHeight}"
                                       Visibility="{TemplateBinding ComputedVerticalScrollBarVisibility}"
                                       Width="12" Background="Transparent">
                                <ScrollBar.Template>
                                    <ControlTemplate TargetType="ScrollBar">
                                        <Border Background="#1f2937" CornerRadius="4" Margin="2">
                                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                                <Track.Thumb>
                                                    <Thumb Background="#6366f1">
                                                        <Thumb.Template>
                                                            <ControlTemplate TargetType="Thumb">
                                                                <Border Background="{TemplateBinding Background}" CornerRadius="4" Margin="1"/>
                                                            </ControlTemplate>
                                                        </Thumb.Template>
                                                    </Thumb>
                                                </Track.Thumb>
                                            </Track>
                                        </Border>
                                    </ControlTemplate>
                                </ScrollBar.Template>
                            </ScrollBar>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>
    
    <Grid>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        
        <!-- Modern Header with Logo -->
        <Border Grid.Row="0" Padding="24,16">
            <Border.Background>
                <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                    <GradientStop Color="$($script:theme.SecondaryBg)" Offset="0"/>
                    <GradientStop Color="$($script:theme.CardBg)" Offset="1"/>
                </LinearGradientBrush>
            </Border.Background>
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                
                <!-- Logo and Title -->
                <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                    <Ellipse Width="45" Height="45" Margin="0,0,15,0">
                        <Ellipse.Fill>
                            <ImageBrush x:Name="LogoImage" Stretch="UniformToFill"/>
                        </Ellipse.Fill>
                        <Ellipse.Effect>
                            <DropShadowEffect Color="#9333ea" BlurRadius="20" Opacity="0.5" ShadowDepth="0"/>
                        </Ellipse.Effect>
                    </Ellipse>
                    <StackPanel VerticalAlignment="Center">
                        <TextBlock Text="THEGEEKFREAKS" FontSize="11" FontWeight="Bold" Foreground="$($script:theme.TextSecondary)"/>
                        <TextBlock Text="TUNING PACK 5.0" FontSize="22" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)" Margin="0,-2,0,0"/>
                    </StackPanel>
                    <Border CornerRadius="6" Padding="10,5" Margin="20,0,0,0" VerticalAlignment="Center">
                        <Border.Background>
                            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                <GradientStop Color="#9333ea" Offset="0"/>
                                <GradientStop Color="#ec4899" Offset="1"/>
                            </LinearGradientBrush>
                        </Border.Background>
                        <TextBlock x:Name="ModeLabel" Text="PROFI MODUS" FontSize="10" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)"/>
                    </Border>
                </StackPanel>
                
                <!-- Right Controls -->
                <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                    <!-- Language selector removed - set in startup dialog -->
                    <ComboBox x:Name="LanguageSelector" Width="130" Margin="0,0,12,0" SelectedIndex="0" Visibility="Collapsed">
                        <ComboBoxItem Content="Deutsch" Tag="de"/>
                        <ComboBoxItem Content="English" Tag="en"/>
                    </ComboBox>
                    <Button x:Name="HelpBtn" Content="❓" Width="48" Height="48" FontSize="22" ToolTip="Hilfe / Help" Padding="0"/>
                    <Button x:Name="ThemeToggle" Content="🌙" Width="48" Height="48" FontSize="22" Margin="8,0,0,0" ToolTip="Dark/Light Mode" Padding="0"/>
                    <Button x:Name="SettingsBtn" Content="⚙️" Width="48" Height="48" FontSize="22" Margin="8,0,0,0" Padding="0" ToolTip="Einstellungen"/>
                </StackPanel>
            </Grid>
        </Border>
        
        <!-- Main Content -->
        <TabControl x:Name="MainTabControl" Grid.Row="1" Background="Transparent" BorderThickness="0" Margin="10">
            
            <!-- Dashboard Tab -->
            <TabItem x:Name="TabDashboard" Header="📊 Dashboard">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <Grid Margin="20">
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        
                        <!-- System Info Cards -->
                        <UniformGrid Grid.Row="0" Columns="4" Margin="0,0,0,20">
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="💻 System" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysOS" Text="Windows 11" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="🔧 CPU" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysCPU" Text="Loading..." Foreground="$($script:theme.TextPrimary)" FontSize="14" TextTrimming="CharacterEllipsis" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="🎮 GPU" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysGPU" Text="Loading..." Foreground="$($script:theme.TextPrimary)" FontSize="14" TextTrimming="CharacterEllipsis" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="💾 RAM" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysRAM" Text="0 GB" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                        </UniformGrid>
                        
                        <!-- Quick Actions -->
                        <Border Grid.Row="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,20" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="⚡ Quick Actions" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,15"/>
                                <WrapPanel>
                                    <Button x:Name="BtnQuickGaming" Content="🎮 Gaming Boost" Margin="5" ToolTip="Schnelle Gaming-Optimierungen anwenden"/>
                                    <Button x:Name="BtnQuickPrivacy" Content="🔒 Privacy Fix" Margin="5" ToolTip="Datenschutz-Tweaks anwenden"/>
                                    <Button x:Name="BtnQuickDebloat" Content="🗑️ Debloat" Margin="5" ToolTip="Unnötige Apps und Dienste entfernen"/>
                                    <Button x:Name="BtnCreateBackup" Content="💾 Backup" Margin="5" ToolTip="Registry-Backup erstellen"/>
                                    <Button x:Name="BtnRestorePoint" Content="🔄 Wiederherstellungspunkt" Margin="5" ToolTip="Windows Wiederherstellungspunkt erstellen"/>
                                    <Button x:Name="BtnStartWizard" Content="🧙 Easy Wizard" Margin="5" Background="#9333ea"/>
                                    <Button x:Name="BtnCheckAppUpdate" Content="🔄 Update prüfen" Margin="5" Background="#3b82f6" ToolTip="Auf neue Version prüfen"/>
                                </WrapPanel>
                            </StackPanel>
                        </Border>
                        
                        <!-- Benchmark Status -->
                        <Border Grid.Row="2" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                
                                <!-- Benchmark Progress -->
                                <StackPanel Grid.Column="0" Margin="0,0,10,0">
                                    <TextBlock Text="🏁 Benchmark Status" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,0,10"/>
                                    <Border x:Name="BenchmarkProgressPanel" Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                                <TextBlock Text="Status:" Foreground="$($script:theme.TextSecondary)" Width="60"/>
                                                <TextBlock x:Name="DashBenchStatus" Text="Bereit" Foreground="#4ade80" FontWeight="Bold"/>
                                            </StackPanel>
                                            <ProgressBar x:Name="BenchmarkProgress" Height="20" Minimum="0" Maximum="100" Value="0" Margin="0,5,0,10"/>
                                            <StackPanel Orientation="Horizontal">
                                                <TextBlock Text="Aktuell:" Foreground="$($script:theme.TextSecondary)" Width="60"/>
                                                <TextBlock x:Name="DashBenchCurrent" Text="---" Foreground="$($script:theme.TextPrimary)"/>
                                            </StackPanel>
                                        </StackPanel>
                                    </Border>
                                    
                                    <!-- Last Scores Mini -->
                                    <TextBlock Text="Letzter Score:" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,15,0,5"/>
                                    <StackPanel Orientation="Horizontal">
                                        <Border Background="#a855f7" CornerRadius="4" Padding="8,4" Margin="0,0,5,0">
                                            <TextBlock x:Name="DashLastScore" Text="---" Foreground="White" FontWeight="Bold" FontSize="14"/>
                                        </Border>
                                        <TextBlock x:Name="DashScoreType" Text="" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" FontSize="12"/>
                                    </StackPanel>
                                </StackPanel>
                                
                                <!-- Recent Changes -->
                                <StackPanel Grid.Column="1" Margin="10,0,0,0">
                                    <TextBlock Text="[L] Letzte Änderungen" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,0,10"/>
                                    <ListBox x:Name="RecentChangesList" Height="150" Background="Transparent">
                                        <ListBoxItem Foreground="#4ade80">✓ Keine Änderungen</ListBoxItem>
                                    </ListBox>
                                </StackPanel>
                            </Grid>
                        </Border>
                    </Grid>
                </ScrollViewer>
            </TabItem>
            
            <!-- News Tab -->
            <TabItem x:Name="TabNews" Header="📰 News">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>
                    
                    <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,15">
                        <TextBlock Text="📰 TheGeekFreaks News" Foreground="$($script:theme.TextPrimary)" FontSize="20" FontWeight="Bold" VerticalAlignment="Center"/>
                        <Button x:Name="BtnRefreshNews" Content="🔄 Refresh" Margin="20,0,0,0"/>
                        <Button x:Name="BtnOpenDiscord" Content="💬 Open Discord" Margin="10,0,0,0"/>
                    </StackPanel>
                    
                    <Border Grid.Row="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                        <ScrollViewer VerticalScrollBarVisibility="Auto">
                            <StackPanel x:Name="NewsContainer">
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="🎉 TGF Tuning Pack 5.0 Released!" Foreground="#ec4899" FontWeight="Bold" FontSize="14"/>
                                        <TextBlock Text="Januar 2026" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,3,0,8"/>
                                        <TextBlock Text="The most comprehensive Windows tweaker is here! 101 catalogs with 1500+ tweaks, modern GUI, plugin system, and full undo support." Foreground="$($script:theme.TextPrimary)" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="📢 Join Our Discord Community" Foreground="#4ade80" FontWeight="Bold" FontSize="14"/>
                                        <TextBlock Text="Always" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,3,0,8"/>
                                        <TextBlock Text="Get support, share benchmarks, and stay updated with the latest tweaks. discord.gg/thegeekfreaks" Foreground="$($script:theme.TextPrimary)" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="⚠️ Windows 11 24H2 Compatibility" Foreground="#facc15" FontWeight="Bold" FontSize="14"/>
                                        <TextBlock Text="Januar 2026" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,3,0,8"/>
                                        <TextBlock Text="All tweaks have been tested and verified on Windows 11 24H2 (Build 26100). Some VBS/HVCI tweaks may require Secure Boot disabled." Foreground="$($script:theme.TextPrimary)" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </ScrollViewer>
                    </Border>
                </Grid>
            </TabItem>
            
            <!-- Tweaks Tab -->
            <TabItem x:Name="TabTweaks" Header="🔧 Tweaks">
                <Grid Margin="20">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="280"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    
                    <!-- Categories -->
                    <Border Grid.Column="0" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="0,0,10,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            <TextBlock Grid.Row="0" x:Name="CategoriesTitle" Text="📂 Kategorien" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,0,10"/>
                            <Grid Grid.Row="1" Margin="0,0,0,10">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" Text="🔍" FontSize="16" VerticalAlignment="Center" Margin="0,0,8,0" Foreground="White"/>
                                <TextBox Grid.Column="1" x:Name="TweakSearch" Text="" Padding="8"/>
                            </Grid>
                            <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" CanContentScroll="True">
                                <ListBox x:Name="CategoryList" Background="Transparent" BorderThickness="0" ScrollViewer.CanContentScroll="True" ScrollViewer.VerticalScrollBarVisibility="Disabled">
                                    <!-- Categories loaded dynamically at startup -->
                                </ListBox>
                            </ScrollViewer>
                        </Grid>
                    </Border>
                    
                    <!-- Tweak List -->
                    <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="10,0,0,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>
                            
                            <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,15">
                                <TextBlock x:Name="AvailableTweaksTitle" Text="Verfügbare Tweaks" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold"/>
                                <Border Background="#4ade80" CornerRadius="3" Padding="5,2" Margin="10,0,5,0">
                                    <TextBlock Text="S" Foreground="Black" FontSize="10" FontWeight="Bold"/>
                                </Border>
                                <TextBlock x:Name="LblSafe" Text="Sicher" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,10,0"/>
                                <Border Background="#facc15" CornerRadius="3" Padding="5,2">
                                    <TextBlock Text="F" Foreground="Black" FontSize="10" FontWeight="Bold"/>
                                </Border>
                                <TextBlock x:Name="LblFast" Text="Schnell" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="5,0,10,0"/>
                                <Border Background="#ef4444" CornerRadius="3" Padding="5,2">
                                    <TextBlock Text="X" Foreground="$($script:theme.TextPrimary)" FontSize="10" FontWeight="Bold"/>
                                </Border>
                                <TextBlock x:Name="LblExperimental" Text="Experimentell" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="5,0,0,0"/>
                            </StackPanel>
                            
                            <ListBox x:Name="TweakList" Grid.Row="1" Background="Transparent" BorderThickness="0"/>
                            
                            <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,15,0,0">
                                <Button x:Name="BtnSelectAll" Content="Alle auswählen" Margin="5"/>
                                <Button x:Name="BtnDeselectAll" Content="Alle abwählen" Margin="5"/>
                                <Button x:Name="BtnDryRun" Content="🔍 Testlauf" Margin="5"/>
                                <Button x:Name="BtnApplySelected" Content="✓ Ausgewählte anwenden" Margin="5" Background="#4ade80"/>
                                <Button x:Name="BtnRollbackAll" Content="↩️ Rollback" Margin="5" Background="#ef4444" Foreground="White"/>
                            </StackPanel>
                        </Grid>
                    </Border>
                </Grid>
            </TabItem>
            
            <!-- Plugins Tab -->
            <TabItem x:Name="TabPlugins" Header="🔌 Plugins">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>
                    
                    <StackPanel Grid.Row="0" Margin="0,0,0,20">
                        <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                            <Button x:Name="BtnRefreshPlugins" Content="🔄 Refresh" Margin="0,0,10,0"/>
                            <Button x:Name="BtnBrowseStore" Content="🛒 Community Store" Margin="0,0,10,0"/>
                            <Button x:Name="BtnCheckUpdates" Content="📥 Check Updates" Margin="0,0,10,0"/>
                            <Button x:Name="BtnCreatePlugin" Content="➕ Create Plugin" Margin="0,0,10,0" Background="#9333ea"/>
                            <Button x:Name="BtnSubmitPlugin" Content="📤 Plugin einreichen" Background="#f59e0b" Foreground="White"/>
                        </StackPanel>
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="Kategorie:" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,8,0"/>
                            <ComboBox x:Name="PluginCategoryFilter" Width="180" Margin="0,0,15,0">
                                <ComboBoxItem Content="🗂️ Alle Kategorien" IsSelected="True" Tag="all"/>
                            </ComboBox>
                            <TextBlock Text="Sortierung:" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,8,0"/>
                            <ComboBox x:Name="PluginSortOrder" Width="150" Margin="0,0,15,0">
                                <ComboBoxItem Content="📥 Downloads" IsSelected="True" Tag="downloads"/>
                                <ComboBoxItem Content="🆕 Neueste" Tag="newest"/>
                                <ComboBoxItem Content="🔤 Name" Tag="name"/>
                            </ComboBox>
                            <TextBox x:Name="PluginSearchBox" Width="200" Background="#1e1e1e" Foreground="White" Padding="8,5" ToolTip="Suchen..."/>
                            <Button x:Name="BtnPluginSearch" Content="🔍" Margin="5,0,0,0" Padding="8,5"/>
                        </StackPanel>
                    </StackPanel>
                    
                    <Grid Grid.Row="1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        
                        <Border Grid.Column="0" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,10,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="📦 Installierte Plugins" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,0,15"/>
                                <ListBox x:Name="InstalledPluginsList" Height="400" Background="Transparent">
                                    <ListBoxItem Foreground="$($script:theme.TextSecondary)">Keine Plugins installiert</ListBoxItem>
                                </ListBox>
                            </StackPanel>
                        </Border>
                        
                        <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="10,0,0,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="🌐 Community Store" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,0,15"/>
                                <ListBox x:Name="AvailablePluginsList" Height="400" Background="Transparent">
                                    <ListBoxItem Foreground="$($script:theme.TextSecondary)">Klicke 'Community Store' zum Stöbern</ListBoxItem>
                                </ListBox>
                            </StackPanel>
                        </Border>
                    </Grid>
                </Grid>
            </TabItem>
            
            <!-- Profile Manager Tab -->
            <TabItem x:Name="TabProfileManager" Header="💼 Profil Manager">
                <TabControl x:Name="ProfileManagerSubTabs" Background="Transparent" BorderThickness="0" Margin="10">
                    <TabItem Header="📦 Vordefinierte Profile">
                        <ScrollViewer VerticalScrollBarVisibility="Auto">
                            <Grid Margin="20">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                
                                <!-- Beginner Profiles -->
                                <Border Grid.Column="0" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,10,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                    <StackPanel>
                                        <TextBlock Text="🌱 Einsteiger Profile" Foreground="#4ade80" FontSize="18" FontWeight="Bold" Margin="0,0,0,20"/>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Sanfter Boost" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Sichere minimale Optimierungen" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileSanft2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Gaming Light" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Gaming-fokussiert, geringes Risiko" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileGaming2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Privacy Light" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Datenschutz ohne Probleme" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfilePrivacy2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15">
                                            <StackPanel>
                                                <TextBlock Text="🎵 Audio Production" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Für Musikproduktion &amp; DAWs" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileAudio2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                    </StackPanel>
                                </Border>
                                
                                <!-- Pro Profiles -->
                                <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="10,0,0,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                    <StackPanel>
                                        <TextBlock Text="🔥 Profi Profile" Foreground="#ec4899" FontSize="18" FontWeight="Bold" Margin="0,0,0,20"/>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Low-Latency Pro" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Aggressive Latenz-Optimierung" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileLatency2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Debloat Pro" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Bloatware umfassend entfernen" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileDebloat2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="💼 Workstation Pro" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Max Datenübertragung &amp; Stabilität" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileWorkstation2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10" BorderBrush="#ef4444" BorderThickness="1">
                                            <StackPanel>
                                                <TextBlock Text="⚠️ ULTIMATE" Foreground="#ef4444" FontWeight="Bold"/>
                                                <TextBlock Text="ALLE Tweaks - NUR FÜR EXPERTEN!" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileUltimate2" Content="Anwenden" HorizontalAlignment="Left" Margin="0,10,0,0" Background="#ef4444"/>
                                            </StackPanel>
                                        </Border>
                                    </StackPanel>
                                </Border>
                            </Grid>
                        </ScrollViewer>
                    </TabItem>
                    
                    <!-- Sub-Tab: Eigene Profile -->
                    <TabItem Header="📁 Eigene Profile">
                        <Grid Margin="20">
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            
                            <!-- Header with Actions -->
                            <Border Grid.Row="0" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="0,0,0,15">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    
                                    <StackPanel Grid.Column="0">
                                        <TextBlock Text="💼 Eigene Profile verwalten" FontSize="18" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock x:Name="ActiveProfileText" Text="Aktives Profil: Keines" Foreground="$($script:theme.TextSecondary)" FontSize="12" Margin="0,5,0,0"/>
                                    </StackPanel>
                                    
                                    <StackPanel Grid.Column="1" Orientation="Horizontal">
                                        <Button x:Name="BtnExportCurrentProfile" Content="📤 Aktuelles exportieren" Style="{StaticResource ModernButton}" Margin="0,0,10,0" ToolTip="Exportiert alle aktuellen Einstellungen als Profil"/>
                                        <Button x:Name="BtnImportProfile" Content="📥 Profil importieren" Style="{StaticResource ModernButton}" Margin="0,0,10,0" ToolTip="Importiert ein Profil aus einer Datei"/>
                                        <Button x:Name="BtnRefreshCustomProfiles" Content="🔄 Aktualisieren" Padding="10,5" ToolTip="Profile-Liste aktualisieren"/>
                                    </StackPanel>
                                </Grid>
                            </Border>
                            
                            <!-- Custom Profile List -->
                            <Border Grid.Row="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15">
                                <ListBox x:Name="CustomProfilesList" Background="Transparent" BorderThickness="0">
                                    <ListBox.ItemTemplate>
                                        <DataTemplate>
                                            <Border Background="#1e1e2e" CornerRadius="8" Padding="12" Margin="0,0,0,8">
                                                <Grid>
                                                    <Grid.ColumnDefinitions>
                                                        <ColumnDefinition Width="*"/>
                                                        <ColumnDefinition Width="Auto"/>
                                                    </Grid.ColumnDefinitions>
                                                    
                                                    <StackPanel Grid.Column="0">
                                                        <TextBlock Text="{Binding Name}" FontWeight="Bold" Foreground="#e5e7eb" FontSize="14"/>
                                                        <StackPanel Orientation="Horizontal" Margin="0,4,0,0">
                                                            <TextBlock Text="{Binding TweakCount}" Foreground="#9ca3af" FontSize="11"/>
                                                            <TextBlock Text=" Tweaks | " Foreground="#6b7280" FontSize="11"/>
                                                            <TextBlock Text="{Binding RiskLevel}" Foreground="#f472b6" FontSize="11"/>
                                                            <TextBlock Text=" | " Foreground="#6b7280" FontSize="11"/>
                                                            <TextBlock Text="{Binding Author}" Foreground="#60a5fa" FontSize="11"/>
                                                        </StackPanel>
                                                        <TextBlock Text="{Binding ModifiedAt}" Foreground="#4b5563" FontSize="10" Margin="0,2,0,0"/>
                                                    </StackPanel>
                                                    
                                                    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                                        <Button Content="▶" Width="32" Height="32" Margin="0,0,5,0" ToolTip="Profil anwenden" Tag="{Binding Id}" Background="#7c3aed"/>
                                                        <Button Content="📤" Width="32" Height="32" Margin="0,0,5,0" ToolTip="Exportieren" Tag="{Binding Path}"/>
                                                        <Button Content="🗑️" Width="32" Height="32" ToolTip="Löschen" Tag="{Binding Id}" Background="#dc2626"/>
                                                    </StackPanel>
                                                </Grid>
                                            </Border>
                                        </DataTemplate>
                                    </ListBox.ItemTemplate>
                                </ListBox>
                            </Border>
                        </Grid>
                    </TabItem>
                    
                </TabControl>
            </TabItem>
            
            <!-- Tools Tab - Now contains sub-tabs -->
            <TabItem x:Name="TabTools" Header="🛠️ Tools">
                <TabControl x:Name="ToolsSubTabs" Background="Transparent" BorderThickness="0" Margin="10">
                    
                    <!-- Sub-Tab: System Tools -->
                    <TabItem Header="🔧 System">
                        <ScrollViewer VerticalScrollBarVisibility="Auto">
                            <StackPanel Margin="20">
                        
                        <TextBlock Text="🛠️ System Tools" Foreground="$($script:theme.TextPrimary)" FontSize="20" FontWeight="Bold" Margin="0,0,0,15"/>
                        
                        <WrapPanel>
                            <!-- LatencyMon -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="⏱️ LatencyMon" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="DPC Latency Monitor" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolLatencyMon" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- TCP Optimizer -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="🌐 TCP Optimizer" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Netzwerk-Optimierung" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolTCPOptimizer" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- MSI Utility -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="⚡ MSI Utility" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="MSI-X Mode Konfiguration" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolMSIUtil" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Device Cleanup -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="[C] Device Cleanup" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Versteckte Geräte entfernen" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolDeviceCleanup" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- GPU-Z -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="🎮 GPU-Z" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="GPU Information Tool" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolGPUZ" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- CPU-Z -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="💻 CPU-Z" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="CPU Information Tool" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolCPUZ" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- HWiNFO -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="[D] HWiNFO" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Hardware Monitor" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolHWInfo" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- NVCleanstall -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="🟢 NVCleanstall" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="NVIDIA Treiber Cleaner" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnToolNVClean" Content="Starten" Padding="10,5"/>
                                </StackPanel>
                            </Border>
                        </WrapPanel>
                        
                        <!-- TGF Eigene Tools Separator -->
                        <TextBlock Text="⚡ TGF Eigene Tools" Foreground="$($script:theme.TextPrimary)" FontSize="20" FontWeight="Bold" Margin="0,20,0,15"/>
                        
                        <WrapPanel>
                            <!-- System Kompatibilitäts-Scan -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#9333ea" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="🔍 Kompatibilitäts-Scan" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Prüft Anti-Cheat, Games, Software" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnTGFCompatScan" Content="Scannen" Padding="10,5" Background="#9333ea" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- TGF TCP/NIC Optimizer -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#9333ea" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="🌐 TGF Netzwerk-Optimizer" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Optimiert alle NICs für Gaming" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <StackPanel Orientation="Horizontal">
                                        <Button x:Name="BtnTGFNetOptimize" Content="Optimieren" Padding="8,5" Background="#9333ea" Foreground="White" Margin="0,0,5,0"/>
                                        <Button x:Name="BtnTGFNetDryRun" Content="Test" Padding="8,5"/>
                                    </StackPanel>
                                </StackPanel>
                            </Border>
                            
                            <!-- TGF MSI-X Configurator -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#9333ea" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="⚡ TGF MSI-X Config" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="MSI-Mode für GPU/USB/NIC" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <StackPanel Orientation="Horizontal">
                                        <Button x:Name="BtnTGFMsiAll" Content="Alle" Padding="8,5" Background="#9333ea" Foreground="White" Margin="0,0,5,0"/>
                                        <Button x:Name="BtnTGFMsiGpu" Content="GPU" Padding="8,5" Margin="0,0,5,0"/>
                                        <Button x:Name="BtnTGFMsiUsb" Content="USB" Padding="8,5"/>
                                    </StackPanel>
                                </StackPanel>
                            </Border>
                            
                            <!-- DNS Optimizer - Redirects to Benchmarks -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#22c55e" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[W] DNS Optimizer" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Schnellsten DNS finden" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnDNSBenchmark" Content="[?] DNS Test starten" Padding="8,5" Background="#22c55e" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            </WrapPanel>
                        
                        <!-- System Repair Tools -->
                        <TextBlock Text="[*] System Reparatur" Foreground="$($script:theme.TextPrimary)" FontSize="20" FontWeight="Bold" Margin="0,25,0,15"/>
                        
                        <WrapPanel>
                            <!-- SFC/DISM Repair -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#3b82f6" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[T] System File Checker" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="SFC + DISM Reparatur" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnSFCRepair" Content="Reparieren" Padding="10,5" Background="#3b82f6" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Windows Update Reset -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#3b82f6" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[~] Update Reset" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Windows Update Cache leeren" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnResetWU" Content="Reset" Padding="10,5" Background="#3b82f6" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Disk Cleanup -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#3b82f6" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[C] Disk Cleanup" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Temp-Dateien &amp; Cache löschen" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnDiskCleanup" Content="Bereinigen" Padding="10,5" Background="#3b82f6" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Profile Export/Import -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#a855f7" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[S] Tweak Profile" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Einstellungen exportieren/importieren" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <StackPanel Orientation="Horizontal">
                                        <Button x:Name="BtnExportSettingsFile" Content="Export" Padding="8,5" Background="#a855f7" Foreground="White" Margin="0,0,5,0"/>
                                        <Button x:Name="BtnImportSettingsFile" Content="Import" Padding="8,5"/>
                                    </StackPanel>
                                </StackPanel>
                            </Border>
                        </WrapPanel>
                        
                        <!-- Debug & Logging Section -->
                        <TextBlock Text="[#] Debug and Logging" Foreground="$($script:theme.TextPrimary)" FontSize="20" FontWeight="Bold" Margin="0,25,0,15"/>
                        
                        <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel>
                                <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
                                    <Button x:Name="BtnOpenLogFolder" Content="[D] Log-Ordner" Padding="10,5" Margin="0,0,10,0"/>
                                    <Button x:Name="BtnExportDebugInfo" Content="[L] Debug-Info exportieren" Padding="10,5" Margin="0,0,10,0"/>
                                    <Button x:Name="BtnClearLogs" Content="[X] Logs loeschen" Padding="10,5"/>
                                    <CheckBox x:Name="ChkVerboseLogging" Content="Verbose Logging" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="20,0,0,0"/>
                                </StackPanel>
                                <Border Background="#0d0d0d" CornerRadius="6" Padding="10" MaxHeight="150">
                                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                                        <TextBlock x:Name="DebugLogOutput" Text="[Log] TGF5 gestartet..." Foreground="#6b7280" FontFamily="Consolas" FontSize="11" TextWrapping="Wrap"/>
                                    </ScrollViewer>
                                </Border>
                            </StackPanel>
                        </Border>
                        
                        <!-- Tweak Health Check Section -->
                        <TextBlock Text="[~] Tweak Status Check" Foreground="$($script:theme.TextPrimary)" FontSize="20" FontWeight="Bold" Margin="0,25,0,15"/>
                        
                        <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="Prüft ob Windows-Updates deine Tweaks zurückgesetzt haben" Foreground="$($script:theme.TextSecondary)" Margin="0,0,0,10"/>
                                <StackPanel Orientation="Horizontal">
                                    <Button x:Name="BtnCheckTweakHealth" Content="🔍 Tweaks prüfen" Padding="12,8" Background="#f59e0b" Foreground="White" Margin="0,0,10,0"/>
                                    <Button x:Name="BtnReapplyTweaks" Content="♻️ Tweaks neu anwenden" Padding="12,8" Margin="0,0,10,0"/>
                                    <TextBlock x:Name="TweakHealthStatus" Text="" Foreground="#22c55e" VerticalAlignment="Center" FontWeight="Bold"/>
                                </StackPanel>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                        </ScrollViewer>
                    </TabItem>
                    
                    <!-- Sub-Tab: Apps -->
                    <TabItem x:Name="TabApps" Header="📦 Apps">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    
                    <!-- Header -->
                    <StackPanel Grid.Row="0" Margin="0,0,0,15">
                        <TextBlock Text="📦 App Installer" FontSize="24" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)"/>
                        <TextBlock Text="Installiere Apps via WinGet oder Chocolatey" Foreground="$($script:theme.TextSecondary)" Margin="0,5,0,0"/>
                        <StackPanel Orientation="Horizontal" Margin="0,10,0,0">
                            <Border x:Name="WinGetStatus" Background="$($script:theme.CardBg)" CornerRadius="5" Padding="8,4" Margin="0,0,10,0">
                                <TextBlock Text="WinGet: Prüfe..." Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                            </Border>
                            <Border x:Name="ChocoStatus" Background="$($script:theme.CardBg)" CornerRadius="5" Padding="8,4">
                                <TextBlock Text="Chocolatey: Prüfe..." Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                            </Border>
                        </StackPanel>
                    </StackPanel>
                    
                    <!-- App Categories -->
                    <Grid Grid.Row="1">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="200"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        
                        <!-- Category List -->
                        <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="10" Margin="0,0,10,0">
                            <StackPanel>
                                <TextBlock Text="Kategorien" FontWeight="SemiBold" Foreground="$($script:theme.TextPrimary)" Margin="0,0,0,10"/>
                                <Button x:Name="BtnAppCatGaming" Content="[G] Gaming" Style="{StaticResource ModernButton}" HorizontalContentAlignment="Left" Margin="0,2"/>
                                <Button x:Name="BtnAppCatBrowsers" Content="🌐 Browser" Style="{StaticResource ModernButton}" HorizontalContentAlignment="Left" Margin="0,2"/>
                                <Button x:Name="BtnAppCatMultimedia" Content="🎬 Multimedia" Style="{StaticResource ModernButton}" HorizontalContentAlignment="Left" Margin="0,2"/>
                                <Button x:Name="BtnAppCatUtilities" Content="[*] Utilities" Style="{StaticResource ModernButton}" HorizontalContentAlignment="Left" Margin="0,2"/>
                                <Button x:Name="BtnAppCatDev" Content="💻 Development" Style="{StaticResource ModernButton}" HorizontalContentAlignment="Left" Margin="0,2"/>
                                <Button x:Name="BtnAppCatComm" Content="[M] Communication" Style="{StaticResource ModernButton}" HorizontalContentAlignment="Left" Margin="0,2"/>
                            </StackPanel>
                        </Border>
                        
                        <!-- App List -->
                        <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                </Grid.RowDefinitions>
                                <TextBlock x:Name="AppCategoryTitle" Text="[G] Gaming Apps" FontWeight="SemiBold" FontSize="16" Foreground="$($script:theme.TextPrimary)" Margin="0,0,0,10"/>
                                <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                                    <ItemsControl x:Name="AppList"/>
                                </ScrollViewer>
                            </Grid>
                        </Border>
                    </Grid>
                    
                    <!-- Install Button -->
                    <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,15,0,0">
                        <Button x:Name="BtnInstallWinGet" Content="📥 WinGet installieren" Style="{StaticResource ModernButton}" Margin="0,0,10,0"/>
                        <Button x:Name="BtnInstallChoco" Content="🍫 Chocolatey installieren" Style="{StaticResource ModernButton}" Margin="0,0,10,0"/>
                        <Button x:Name="BtnInstallSelectedApps" Content="✅ Ausgewählte installieren" Style="{StaticResource AccentButton}" Padding="20,10"/>
                    </StackPanel>
                </Grid>
                    </TabItem>
                    
                    <!-- Sub-Tab: DNS -->
                    <TabItem x:Name="TabDNS" Header="🌐 DNS">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    
                    <!-- Header -->
                    <StackPanel Grid.Row="0" Margin="0,0,0,15">
                        <TextBlock Text="🌐 DNS-over-HTTPS Konfiguration" FontSize="24" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)"/>
                        <TextBlock Text="Wähle einen sicheren DNS-Provider für mehr Privatsphäre und Sicherheit" Foreground="$($script:theme.TextSecondary)" Margin="0,5,0,0"/>
                        <Border x:Name="CurrentDNSInfo" Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15,10" Margin="0,10,0,0">
                            <StackPanel Orientation="Horizontal">
                                <TextBlock Text="Aktueller DNS: " Foreground="$($script:theme.TextSecondary)"/>
                                <TextBlock x:Name="CurrentDNSText" Text="Wird ermittelt..." Foreground="$($script:theme.AccentColor)" FontWeight="SemiBold"/>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                    
                    <!-- DNS Provider Grid -->
                    <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                        <ItemsControl x:Name="DNSProviderList"/>
                    </ScrollViewer>
                    
                    <!-- Actions -->
                    <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,15,0,0">
                        <Button x:Name="BtnResetDNS" Content="[~] Auf DHCP zurücksetzen" Style="{StaticResource ModernButton}" Margin="0,0,10,0"/>
                        <Button x:Name="BtnTestDNS" Content="🧪 DNS Latenz testen" Style="{StaticResource ModernButton}" Margin="0,0,10,0"/>
                        <CheckBox x:Name="ChkEnableDoH" Content="DNS-over-HTTPS aktivieren (Win11)" Foreground="$($script:theme.TextPrimary)" VerticalAlignment="Center" IsChecked="True"/>
                    </StackPanel>
                </Grid>
                    </TabItem>
                    
                    <!-- Sub-Tab: Runtimes -->
                    <TabItem x:Name="TabRuntimes" Header="⚙️ Runtimes">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    
                    <!-- Header -->
                    <StackPanel Grid.Row="0" Margin="0,0,0,15">
                        <TextBlock Text="⚙️ Runtime Installer" FontSize="24" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)"/>
                        <TextBlock Text="Installiere wichtige Laufzeitumgebungen für Spiele und Anwendungen" Foreground="$($script:theme.TextSecondary)" Margin="0,5,0,0"/>
                    </StackPanel>
                    
                    <!-- Runtime List -->
                    <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="RuntimeList">
                            <!-- VC++ 2015-2022 x64 -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,10">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Text="[*]" FontSize="32" VerticalAlignment="Center" Margin="0,0,15,0"/>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock Text="Visual C++ 2015-2022 Redistributable (x64)" FontWeight="SemiBold" FontSize="14" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock Text="Benötigt von den meisten Spielen und Anwendungen" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    </StackPanel>
                                    <Button x:Name="BtnInstallVCx64" Grid.Column="2" Content="Installieren" Style="{StaticResource AccentButton}" Padding="15,8"/>
                                </Grid>
                            </Border>
                            
                            <!-- VC++ 2015-2022 x86 -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,10">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Text="[*]" FontSize="32" VerticalAlignment="Center" Margin="0,0,15,0"/>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock Text="Visual C++ 2015-2022 Redistributable (x86)" FontWeight="SemiBold" FontSize="14" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock Text="32-Bit Version für ältere Anwendungen" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    </StackPanel>
                                    <Button x:Name="BtnInstallVCx86" Grid.Column="2" Content="Installieren" Style="{StaticResource AccentButton}" Padding="15,8"/>
                                </Grid>
                            </Border>
                            
                            <!-- .NET 8 -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,10">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Text="💜" FontSize="32" VerticalAlignment="Center" Margin="0,0,15,0"/>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock Text=".NET Desktop Runtime 8.0" FontWeight="SemiBold" FontSize="14" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock Text="Für moderne .NET 8 Desktop-Anwendungen" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    </StackPanel>
                                    <Button x:Name="BtnInstallDotNet8" Grid.Column="2" Content="Installieren" Style="{StaticResource AccentButton}" Padding="15,8"/>
                                </Grid>
                            </Border>
                            
                            <!-- .NET 6 LTS -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,10">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Text="💜" FontSize="32" VerticalAlignment="Center" Margin="0,0,15,0"/>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock Text=".NET Desktop Runtime 6.0 (LTS)" FontWeight="SemiBold" FontSize="14" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock Text="Long-Term-Support für .NET 6 Anwendungen" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    </StackPanel>
                                    <Button x:Name="BtnInstallDotNet6" Grid.Column="2" Content="Installieren" Style="{StaticResource AccentButton}" Padding="15,8"/>
                                </Grid>
                            </Border>
                            
                            <!-- DirectX -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,10">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Text="[G]" FontSize="32" VerticalAlignment="Center" Margin="0,0,15,0"/>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock Text="DirectX End-User Runtime" FontWeight="SemiBold" FontSize="14" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock Text="Legacy DirectX Komponenten für ältere Spiele" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    </StackPanel>
                                    <Button x:Name="BtnInstallDirectX" Grid.Column="2" Content="Installieren" Style="{StaticResource AccentButton}" Padding="15,8"/>
                                </Grid>
                            </Border>
                            
                            <!-- XNA Framework -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,10">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Text="🕹️" FontSize="32" VerticalAlignment="Center" Margin="0,0,15,0"/>
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center">
                                        <TextBlock Text="XNA Framework 4.0" FontWeight="SemiBold" FontSize="14" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock Text="Für XNA/MonoGame Indie-Spiele (Terraria, Stardew Valley, etc.)" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    </StackPanel>
                                    <Button x:Name="BtnInstallXNA" Grid.Column="2" Content="Installieren" Style="{StaticResource AccentButton}" Padding="15,8"/>
                                </Grid>
                            </Border>
                        </StackPanel>
                    </ScrollViewer>
                    
                    <!-- Install All Button -->
                    <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,15,0,0">
                        <Button x:Name="BtnInstallAllRuntimes" Content="🚀 Alle Essential Runtimes installieren" Style="{StaticResource AccentButton}" Padding="30,12" FontSize="14"/>
                    </StackPanel>
                </Grid>
                    </TabItem>
                    
                    <!-- Sub-Tab: Tasks -->
                    <TabItem x:Name="TabTasks" Header="📋 Tasks">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    
                    <!-- Header -->
                    <StackPanel Grid.Row="0" Margin="0,0,0,15">
                        <TextBlock Text="📋 Scheduled Task Manager" Foreground="$($script:theme.TextPrimary)" FontSize="22" FontWeight="Bold"/>
                        <TextBlock Text="Verwalte geplante Aufgaben - deaktiviere Telemetrie und unnötige Tasks" Foreground="$($script:theme.TextSecondary)" Margin="0,5,0,0"/>
                    </StackPanel>
                    
                    <!-- Filter Buttons -->
                    <StackPanel Grid.Row="0" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,0,0,10">
                        <Button x:Name="BtnTaskFilterAll" Content="Alle" Padding="12,6" Margin="0,0,5,0"/>
                        <Button x:Name="BtnTaskFilterTelemetry" Content="🔴 Telemetry" Padding="12,6" Margin="0,0,5,0" Background="#ef4444"/>
                        <Button x:Name="BtnTaskFilterMaint" Content="🟡 Maintenance" Padding="12,6" Margin="0,0,5,0" Background="#eab308"/>
                        <Button x:Name="BtnTaskFilterMS" Content="🔵 Microsoft" Padding="12,6" Background="#3b82f6"/>
                    </StackPanel>
                    
                    <!-- Task List -->
                    <Border Grid.Row="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="10">
                        <ListBox x:Name="TaskList" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
                    </Border>
                    
                    <!-- Actions -->
                    <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,15,0,0">
                        <Button x:Name="BtnDisableSelectedTasks" Content="🚫 Ausgewählte deaktivieren" Style="{StaticResource AccentButton}" Padding="20,10" Margin="0,0,10,0"/>
                        <Button x:Name="BtnDisableAllTelemetry" Content="🛡️ Alle Telemetry-Tasks deaktivieren" Padding="20,10" Background="#ef4444" Foreground="White"/>
                        <Button x:Name="BtnRefreshTasks" Content="🔄 Aktualisieren" Padding="20,10" Margin="10,0,0,0"/>
                    </StackPanel>
                </Grid>
                    </TabItem>
                    
                    <!-- Sub-Tab: Firewall -->
                    <TabItem x:Name="TabFirewall" Header="🔥 Firewall">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    
                    <!-- Header -->
                    <Grid Grid.Row="0" Margin="0,0,0,15">
                        <StackPanel>
                            <TextBlock Text="🔥 Firewall Rules Manager" Foreground="$($script:theme.TextPrimary)" FontSize="22" FontWeight="Bold"/>
                            <TextBlock Text="Verwalte Firewall-Regeln - blockiere Telemetry und optimiere Gaming-Traffic" Foreground="$($script:theme.TextSecondary)" Margin="0,5,0,0"/>
                        </StackPanel>
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                            <Button x:Name="BtnFWFilterAll" Content="Alle" Padding="10,6" Margin="0,0,5,0"/>
                            <Button x:Name="BtnFWFilterGaming" Content="[G] Gaming" Padding="10,6" Margin="0,0,5,0" Background="#22c55e"/>
                            <Button x:Name="BtnFWFilterTelemetry" Content="🔴 Telemetry" Padding="10,6" Margin="0,0,5,0" Background="#ef4444"/>
                            <Button x:Name="BtnFWFilterBlocked" Content="🚫 Blocked" Padding="10,6" Background="#f97316"/>
                        </StackPanel>
                    </Grid>
                    
                    <!-- Rules List -->
                    <Border Grid.Row="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="10">
                        <ListBox x:Name="FirewallList" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
                    </Border>
                    
                    <!-- Actions -->
                    <Grid Grid.Row="2" Margin="0,15,0,0">
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Left">
                            <Button x:Name="BtnAddTelemetryBlocks" Content="🛡️ Telemetry-Blocker hinzufügen" Padding="15,10" Background="#ef4444" Foreground="White" Margin="0,0,10,0"/>
                            <Button x:Name="BtnAddCustomRule" Content="➕ Neue Regel" Padding="15,10" Style="{StaticResource AccentButton}"/>
                        </StackPanel>
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                            <Button x:Name="BtnToggleRule" Content="[~] Aktivieren/Deaktivieren" Padding="15,10" Margin="0,0,10,0"/>
                            <Button x:Name="BtnDeleteRule" Content="🗑️ Löschen" Padding="15,10" Background="#dc2626" Foreground="White"/>
                        </StackPanel>
                    </Grid>
                </Grid>
                    </TabItem>
                    
                    <!-- Sub-Tab: Power -->
                    <TabItem x:Name="TabPower" Header="⚡ Power">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>
                    
                    <!-- Header -->
                    <StackPanel Grid.Row="0" Margin="0,0,0,20">
                        <TextBlock Text="⚡ Custom Power Plan Creator" Foreground="$($script:theme.TextPrimary)" FontSize="22" FontWeight="Bold"/>
                        <TextBlock Text="Erstelle optimierte Energiesparpläne für Gaming, Streaming oder maximale Leistung" Foreground="$($script:theme.TextSecondary)" Margin="0,5,0,0"/>
                    </StackPanel>
                    
                    <!-- Power Plan Presets -->
                    <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
                        <WrapPanel x:Name="PowerPlanList" Orientation="Horizontal">
                            <!-- Ultra Performance -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="0,0,15,15" Width="300">
                                <StackPanel>
                                    <TextBlock Text="🚀" FontSize="40" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                    <TextBlock Text="Ultra Performance" FontWeight="Bold" FontSize="18" Foreground="$($script:theme.TextPrimary)" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Maximale Leistung, kein Stromsparen. Ideal für Desktop-Gaming." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" TextAlignment="Center" Margin="0,10,0,15"/>
                                    <StackPanel>
                                        <TextBlock Text="• CPU: 100% Minimum" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Aggressive Turbo Boost" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Kein Sleep/Hibernate" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• USB Suspend deaktiviert" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    </StackPanel>
                                    <Button x:Name="BtnCreateUltraPower" Content="Erstellen &amp; Aktivieren" Style="{StaticResource AccentButton}" Padding="15,10" Margin="0,15,0,0" HorizontalAlignment="Stretch"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Low Latency -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="0,0,15,15" Width="300">
                                <StackPanel>
                                    <TextBlock Text="⚡" FontSize="40" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                    <TextBlock Text="Low Latency Gaming" FontWeight="Bold" FontSize="18" Foreground="$($script:theme.TextPrimary)" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Optimiert für Competitive Gaming mit niedrigster Latenz." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" TextAlignment="Center" Margin="0,10,0,15"/>
                                    <StackPanel>
                                        <TextBlock Text="• Schnelle CPU-Reaktion" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Minimale State-Transitions" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Max Latency Sensitivity" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Instant Boost" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    </StackPanel>
                                    <Button x:Name="BtnCreateLowLatencyPower" Content="Erstellen &amp; Aktivieren" Style="{StaticResource AccentButton}" Padding="15,10" Margin="0,15,0,0" HorizontalAlignment="Stretch"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Balanced Gaming -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="0,0,15,15" Width="300">
                                <StackPanel>
                                    <TextBlock Text="⚖️" FontSize="40" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                    <TextBlock Text="Balanced Gaming" FontWeight="Bold" FontSize="18" Foreground="$($script:theme.TextPrimary)" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Balance zwischen Leistung und Energieverbrauch." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" TextAlignment="Center" Margin="0,10,0,15"/>
                                    <StackPanel>
                                        <TextBlock Text="• CPU: 50-100%" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Normaler Turbo Boost" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Display-Timeout aktiv" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Kein Sleep während Gaming" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    </StackPanel>
                                    <Button x:Name="BtnCreateBalancedPower" Content="Erstellen &amp; Aktivieren" Style="{StaticResource AccentButton}" Padding="15,10" Margin="0,15,0,0" HorizontalAlignment="Stretch"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Streaming -->
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="0,0,15,15" Width="300">
                                <StackPanel>
                                    <TextBlock Text="📺" FontSize="40" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                    <TextBlock Text="Streaming/Recording" FontWeight="Bold" FontSize="18" Foreground="$($script:theme.TextPrimary)" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Optimiert für OBS/Streaming mit Encoder-Headroom." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" TextAlignment="Center" Margin="0,10,0,15"/>
                                    <StackPanel>
                                        <TextBlock Text="• CPU: 80-100%" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Core Parking für Encoder" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• USB stabil (Capture Cards)" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                        <TextBlock Text="• Kein Sleep" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    </StackPanel>
                                    <Button x:Name="BtnCreateStreamingPower" Content="Erstellen &amp; Aktivieren" Style="{StaticResource AccentButton}" Padding="15,10" Margin="0,15,0,0" HorizontalAlignment="Stretch"/>
                                </StackPanel>
                            </Border>
                        </WrapPanel>
                    </ScrollViewer>
                </Grid>
                    </TabItem>
                    
                    <!-- Sub-Tab: NIC Tuner -->
                    <TabItem x:Name="TabNIC" Header="🌐 NIC Tuner">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                    </Grid.RowDefinitions>
                    
                    <!-- Header -->
                    <StackPanel Grid.Row="0" Margin="0,0,0,15">
                        <TextBlock Text="🌐 Ultra Instinct NIC Tuner" Foreground="$($script:theme.TextPrimary)" FontSize="22" FontWeight="Bold"/>
                        <TextBlock Text="Vendor-spezifische Netzwerkkarten-Optimierung für minimale Latenz" Foreground="$($script:theme.TextSecondary)" Margin="0,5,0,0"/>
                    </StackPanel>
                    
                    <!-- NIC Status Cards -->
                    <ItemsControl x:Name="NICStatusList" Grid.Row="1" Margin="0,0,0,15">
                        <ItemsControl.ItemsPanel>
                            <ItemsPanelTemplate>
                                <WrapPanel Orientation="Horizontal"/>
                            </ItemsPanelTemplate>
                        </ItemsControl.ItemsPanel>
                    </ItemsControl>
                    
                    <!-- NIC Properties List -->
                    <Border Grid.Row="2" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                            </Grid.RowDefinitions>
                            <TextBlock Text="[D] NIC Properties &amp; Optimization Score" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" FontSize="14" Margin="0,0,0,10"/>
                            <ListBox x:Name="NICPropertyList" Grid.Row="1" Background="Transparent" BorderThickness="0"/>
                        </Grid>
                    </Border>
                    
                    <!-- Actions -->
                    <Grid Grid.Row="3" Margin="0,15,0,0">
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Left">
                            <Button x:Name="BtnNICAnalyze" Content="🔍 Analysieren" Padding="20,10" Margin="0,0,10,0"/>
                            <Button x:Name="BtnNICTuneNormal" Content="🎯 Standard Tuning" Style="{StaticResource AccentButton}" Padding="20,10" Margin="0,0,10,0"/>
                            <Button x:Name="BtnNICTuneAggressive" Content="⚡ Ultra Instinct Tuning" Padding="20,10" Background="#f97316" Foreground="White"/>
                        </StackPanel>
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                            <CheckBox x:Name="ChkNICDryRun" Content="Dry-Run (nur zeigen)" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,15,0"/>
                            <Button x:Name="BtnNICReport" Content="📄 Report erstellen" Padding="15,10"/>
                        </StackPanel>
                    </Grid>
                </Grid>
                    </TabItem>
                    
                </TabControl>
            </TabItem>
            
            <!-- Benchmarks Tab -->
            <TabItem x:Name="TabBenchmark" Header="📊 Benchmarks">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                <StackPanel Margin="20">
                    
                    <!-- System Benchmark Section -->
                    <Grid Margin="0,0,0,20">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        
                        <!-- Left: Run Benchmark -->
                        <Border Grid.Column="0" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,10,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="🏁 System Benchmark" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,15"/>
                                
                                <TextBlock Text="Messe die Leistung deines Systems vor und nach dem Tuning." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" Margin="0,0,0,10"/>
                                
                                <!-- Running Status Indicator -->
                                <Border x:Name="BenchRunningIndicator" Background="#1e1e1e" CornerRadius="6" Padding="10" Margin="0,0,0,15" Visibility="Collapsed">
                                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                        <TextBlock x:Name="BenchRunningIcon" Text="⏳" FontSize="18" Margin="0,0,8,0"/>
                                        <TextBlock x:Name="BenchRunningText" Text="Benchmark läuft..." Foreground="#facc15" FontWeight="Bold" VerticalAlignment="Center"/>
                                    </StackPanel>
                                </Border>
                                
                                <!-- Benchmark Buttons -->
                                <Button x:Name="BtnBenchmarkBefore" Content="📏 Benchmark VOR Tweaks" Margin="0,0,0,10" Padding="15,12"/>
                                <Button x:Name="BtnBenchmarkAfter" Content="🚀 Benchmark NACH Tweaks" Margin="0,0,0,10" Padding="15,12" Background="#4ade80"/>
                                <Button x:Name="BtnBenchmarkCompare" Content="[D] Vergleichen" Margin="0,0,0,20" Padding="15,12" Background="#facc15" Foreground="Black"/>
                                
                                <!-- Last Results -->
                                <TextBlock Text="Letztes Ergebnis:" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,10,0,10"/>
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15">
                                    <StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="CPU:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchCPU" Text="---" Foreground="#4ade80" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="GPU:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchGPU" Text="---" Foreground="#facc15" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="Disk:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchDisk" Text="---" Foreground="#22c55e" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="RAM:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchRAM" Text="---" Foreground="#3b82f6" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="Latency:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchLatency" Text="---" Foreground="#ec4899" FontWeight="Bold"/>
                                        </StackPanel>
                                        <Border Background="$($script:theme.SecondaryBg)" CornerRadius="4" Padding="10" Margin="0,10,0,0">
                                            <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                                <TextBlock Text="TOTAL:" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,10,0"/>
                                                <TextBlock x:Name="BenchTotal" Text="---" Foreground="#a855f7" FontSize="24" FontWeight="Bold"/>
                                            </StackPanel>
                                        </Border>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </Border>
                        
                        <!-- Right: Leaderboard with Tabs -->
                        <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="10,0,0,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                
                                <TextBlock Grid.Row="0" Text="🏆 System Leaderboard" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,10"/>
                                
                                <!-- Period Tabs -->
                                <StackPanel Grid.Row="1" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,10">
                                    <Button x:Name="BtnSysLBAll" Content="Gesamt" Padding="12,6" Margin="2" Background="#a855f7" Foreground="White"/>
                                    <Button x:Name="BtnSysLBWeek" Content="Woche" Padding="12,6" Margin="2"/>
                                    <Button x:Name="BtnSysLBMonth" Content="Monat" Padding="12,6" Margin="2"/>
                                </StackPanel>
                                
                                <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" MaxHeight="200">
                                    <StackPanel x:Name="LeaderboardList">
                                        <TextBlock Text="Lade Leaderboard..." Foreground="$($script:theme.TextSecondary)" FontStyle="Italic" HorizontalAlignment="Center" Margin="0,20,0,0"/>
                                    </StackPanel>
                                </ScrollViewer>
                                
                                <StackPanel Grid.Row="3" Margin="0,10,0,0">
                                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                        <Button x:Name="BtnLoadLeaderboard" Content="Aktualisieren" Margin="3" Padding="10,6"/>
                                        <Button x:Name="BtnUploadScore" Content="📤 Upload" Margin="3" Padding="10,6" Background="#a855f7"/>
                                    </StackPanel>
                                    <CheckBox x:Name="ChkShareTweaks" Content="Tweaks teilen" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,5,0,0" FontSize="11"/>
                                </StackPanel>
                            </Grid>
                        </Border>
                    </Grid>
                    
                    <!-- Network Benchmark Section -->
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        
                        <!-- Left: Network + DNS Benchmark -->
                        <Border Grid.Column="0" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,10,0" BorderBrush="#3b82f6" BorderThickness="2">
                            <StackPanel>
                                <TextBlock Text="📡 Netzwerk Benchmark" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,15"/>
                                
                                <TextBlock Text="Teste Ping, Latenz, Jitter und Packet Loss zu wichtigen Servern." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" Margin="0,0,0,10"/>
                                
                                <!-- Network Running Indicator -->
                                <Border x:Name="NetBenchRunningIndicator" Background="#1e1e1e" CornerRadius="6" Padding="10" Margin="0,0,0,15" Visibility="Collapsed">
                                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                        <TextBlock Text="⏳" FontSize="18" Margin="0,0,8,0"/>
                                        <TextBlock x:Name="NetBenchRunningText" Text="Teste Netzwerk..." Foreground="#3b82f6" FontWeight="Bold" VerticalAlignment="Center"/>
                                    </StackPanel>
                                </Border>
                                
                                <Button x:Name="BtnNetworkBenchmark" Content="📡 Netzwerk testen" Margin="0,0,0,10" Padding="15,12" Background="#3b82f6" Foreground="White"/>
                                
                                <!-- Network Results -->
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                                    <StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                            <TextBlock Text="TGF CDN:" Foreground="$($script:theme.TextSecondary)" Width="100"/>
                                            <TextBlock x:Name="NetPingCDN" Text="---" Foreground="#3b82f6" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                            <TextBlock Text="Cloudflare:" Foreground="$($script:theme.TextSecondary)" Width="100"/>
                                            <TextBlock x:Name="NetPingCF" Text="---" Foreground="#22c55e" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal">
                                            <TextBlock Text="Google:" Foreground="$($script:theme.TextSecondary)" Width="100"/>
                                            <TextBlock x:Name="NetPingGoogle" Text="---" Foreground="#facc15" FontWeight="Bold"/>
                                        </StackPanel>
                                    </StackPanel>
                                </Border>
                                
                                <!-- DNS Benchmark -->
                                <TextBlock Text="🌍 DNS Benchmark" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,20,0,10"/>
                                
                                <Border x:Name="DNSBenchRunningIndicator" Background="#1e1e1e" CornerRadius="6" Padding="10" Margin="0,0,0,10" Visibility="Collapsed">
                                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                        <TextBlock Text="⏳" FontSize="18" Margin="0,0,8,0"/>
                                        <TextBlock x:Name="DNSBenchRunningText" Text="Teste 50 DNS-Server (3 Runs)..." Foreground="#22c55e" FontWeight="Bold" VerticalAlignment="Center"/>
                                    </StackPanel>
                                </Border>
                                
                                <StackPanel Orientation="Horizontal">
                                    <Button x:Name="BtnDNSBenchmark2" Content="🔍 DNS testen" Padding="12,8" Background="#22c55e" Foreground="White" Margin="0,0,10,0"/>
                                    <Button x:Name="BtnDNSApply2" Content="✓ Besten setzen" Padding="12,8"/>
                                </StackPanel>
                                
                                <TextBlock x:Name="DNSBestResult" Text="" Foreground="#22c55e" FontWeight="Bold" Margin="0,10,0,0"/>
                            </StackPanel>
                        </Border>
                        
                        <!-- Right: Network Leaderboard with Tabs -->
                        <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="10,0,0,0" BorderBrush="#3b82f6" BorderThickness="2">
                            <Grid>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="*"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                
                                <TextBlock Grid.Row="0" Text="🌐 Netzwerk Leaderboard" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,10"/>
                                
                                <!-- Period Tabs -->
                                <StackPanel Grid.Row="1" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,10">
                                    <Button x:Name="BtnNetLBAll" Content="Gesamt" Padding="12,6" Margin="2" Background="#3b82f6" Foreground="White"/>
                                    <Button x:Name="BtnNetLBWeek" Content="Woche" Padding="12,6" Margin="2"/>
                                    <Button x:Name="BtnNetLBMonth" Content="Monat" Padding="12,6" Margin="2"/>
                                </StackPanel>
                                
                                <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" MaxHeight="180">
                                    <StackPanel x:Name="NetworkLeaderboardList">
                                        <TextBlock Text="Lade Leaderboard..." Foreground="$($script:theme.TextSecondary)" FontStyle="Italic" HorizontalAlignment="Center" Margin="0,20,0,0"/>
                                    </StackPanel>
                                </ScrollViewer>
                                
                                <StackPanel Grid.Row="3" Margin="0,10,0,0" Orientation="Horizontal" HorizontalAlignment="Center">
                                    <Button x:Name="BtnLoadNetworkLeaderboard" Content="Aktualisieren" Margin="3" Padding="10,6"/>
                                    <Button x:Name="BtnUploadNetworkScore" Content="📤 Upload" Margin="3" Padding="10,6" Background="#3b82f6" Foreground="White"/>
                                </StackPanel>
                            </Grid>
                        </Border>
                    </Grid>
                    
                </StackPanel>
                </ScrollViewer>
            </TabItem>
            
            <!-- Hardcore Tab -->
            <TabItem x:Name="TabHardcore" Header="☢️ Hardcore">
                <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <Grid Margin="20">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="350"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    
                    <!-- Left: CPU Topology -->
                    <Border Grid.Column="0" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="0,0,10,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                        <StackPanel>
                            <TextBlock Text="🧠 CPU-Topologie" FontSize="18" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)" Margin="0,0,0,15"/>
                            
                            <Button x:Name="BtnScanTopology" Content="🔍 CPU-Topologie scannen" Style="{StaticResource ModernButton}" Margin="0,0,0,10" ToolTip="Analysiert CPU-Architektur: CCDs, P/E-Cores, NUMA-Nodes"/>
                            
                            <Border Background="#1e1e2e" CornerRadius="8" Padding="10" Margin="0,0,0,10">
                                <StackPanel>
                                    <TextBlock x:Name="TopologyCPUName" Text="CPU: -" Foreground="$($script:theme.TextSecondary)" FontSize="12" TextWrapping="Wrap"/>
                                    <TextBlock x:Name="TopologyVendor" Text="Vendor: -" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="TopologyCores" Text="Cores: -" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="TopologyThreads" Text="Threads: -" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="TopologyCCDs" Text="CCDs: -" Foreground="#f472b6" FontSize="12"/>
                                    <TextBlock x:Name="TopologyHybrid" Text="Hybrid: -" Foreground="#60a5fa" FontSize="12"/>
                                </StackPanel>
                            </Border>
                            
                            <TextBlock Text="🎯 Affinitäts-Empfehlungen" FontSize="14" FontWeight="SemiBold" Foreground="$($script:theme.TextPrimary)" Margin="0,10,0,10"/>
                            
                            <Border Background="#1e1e2e" CornerRadius="8" Padding="10">
                                <StackPanel>
                                    <TextBlock x:Name="AffinityStrategy" Text="Strategy: -" Foreground="#22c55e" FontSize="12" FontWeight="Bold"/>
                                    <TextBlock x:Name="AffinityUSB" Text="🖱️ USB/Mouse: -" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,5,0,0"/>
                                    <TextBlock x:Name="AffinityGPU" Text="🎮 GPU: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="AffinityNVMe" Text="💾 NVMe: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="AffinityNetwork" Text="🌐 Network: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                </StackPanel>
                            </Border>
                            
                            <Button x:Name="BtnApplyAffinity" Content="⚡ Empfohlene Affinität anwenden" Style="{StaticResource ModernButton}" Margin="0,15,0,0" Background="#7c3aed" ToolTip="Zeigt optimale Interrupt-Affinity-Masken für GPU/NVMe/USB"/>
                            
                            <TextBlock Text="⚡ DPC-Latenz-Prüfung" FontSize="14" FontWeight="SemiBold" Foreground="$($script:theme.TextPrimary)" Margin="0,20,0,10"/>
                            <Button x:Name="BtnDPCLatencyCheck" Content="🔬 Latenz-Test starten" Style="{StaticResource ModernButton}" Margin="0,0,0,5" ToolTip="Misst DPC/ISR Latenz - Wichtig für Audio und Gaming"/>
                            <Border Background="#1e1e2e" CornerRadius="8" Padding="10">
                                <StackPanel>
                                    <TextBlock x:Name="DPCLatencyRating" Text="Rating: -" Foreground="#facc15" FontSize="12" FontWeight="Bold"/>
                                    <TextBlock x:Name="DPCLatencyAvg" Text="Average: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="DPCLatencyMax" Text="Maximum: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="DPCInterrupts" Text="Interrupts/s: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                </StackPanel>
                            </Border>
                            
                            <TextBlock Text="🔌 MSI-X Scanner" FontSize="14" FontWeight="SemiBold" Foreground="$($script:theme.TextPrimary)" Margin="0,15,0,10"/>
                            <Button x:Name="BtnScanMSIX" Content="🔍 Scan Devices" Style="{StaticResource ModernButton}" Margin="0,0,0,5" ToolTip="Scannt PCI-Geräte auf MSI/MSI-X Unterstützung"/>
                            <Button x:Name="BtnEnableAllMSI" Content="⚡ Enable MSI for All" Style="{StaticResource ModernButton}" Background="#059669" ToolTip="Aktiviert Message Signaled Interrupts für geringere Latenz"/>
                        </StackPanel>
                    </Border>
                    
                    <!-- Right: Hardcore Tools & Report -->
                    <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="10,0,0,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>
                            
                            <StackPanel Grid.Row="0">
                                <TextBlock Text="⚡ Hardcore Report" FontSize="18" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)" Margin="0,0,0,10"/>
                                <Button x:Name="BtnGenerateHardcoreReport" Content="📊 Vollständigen Report erstellen" Style="{StaticResource ModernButton}" Margin="0,0,0,10" ToolTip="Erstellt detaillierten Hardcore-Optimierungs-Report"/>
                            </StackPanel>
                            
                            <Border Grid.Row="1" Background="#0d0d14" CornerRadius="8" Padding="10">
                                <ScrollViewer VerticalScrollBarVisibility="Auto">
                                    <TextBox x:Name="HardcoreReportText" 
                                             Text="Klicke 'Vollständigen Report erstellen' um dein System zu analysieren..." 
                                             Background="Transparent" 
                                             Foreground="#94a3b8" 
                                             BorderThickness="0" 
                                             FontFamily="Consolas" 
                                             FontSize="11" 
                                             IsReadOnly="True" 
                                             TextWrapping="Wrap"
                                             AcceptsReturn="True"/>
                                </ScrollViewer>
                            </Border>
                            
                            <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,10,0,0">
                                <Button x:Name="BtnExportHardcoreReport" Content="💾 Export Report" Style="{StaticResource ModernButton}" Margin="0,0,10,0"/>
                                <Button x:Name="BtnApplyAllHardcore" Content="☢️ Apply ALL Hardcore Tweaks" Style="{StaticResource ModernButton}" Background="#dc2626" ToolTip="⚠️ GEFÄHRLICH! Wendet ALLE experimentellen Tweaks an!"/>
                            </StackPanel>
                        </Grid>
                    </Border>
                </Grid>
                </ScrollViewer>
            </TabItem>
            
            <!-- About Tab -->
            <TabItem x:Name="TabAbout" Header="ℹ️ About">
                <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                <Border Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="30" Margin="20" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                    <StackPanel HorizontalAlignment="Center">
                        <!-- Logo + Title inline -->
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,10,0,0">
                            <TextBlock Text="⚡" FontSize="36" VerticalAlignment="Center" Margin="0,0,10,0"/>
                            <TextBlock Text="TheGeekFreaks Tuning Pack 5.0" FontSize="28" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)" VerticalAlignment="Center"/>
                        </StackPanel>
                        <TextBlock Text="The Ultimate Windows Tweaker" FontSize="16" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,5,0,15"/>
                        
                        <TextBlock Text="Version 5.0.0" Foreground="#ec4899" HorizontalAlignment="Center"/>
                        <TextBlock Text="Windows 10/11/LTSC Compatible" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,5,0,20"/>
                        
                        <!-- Tweak Statistics -->
                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,20">
                            <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                <StackPanel Margin="0,0,30,0">
                                    <TextBlock x:Name="TweakCountTotal" Text="1509" FontSize="28" FontWeight="Bold" Foreground="#4ade80" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Total Tweaks" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center"/>
                                </StackPanel>
                                <StackPanel Margin="0,0,30,0">
                                    <TextBlock x:Name="CatalogCount" Text="101" FontSize="28" FontWeight="Bold" Foreground="#facc15" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Catalogs" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center"/>
                                </StackPanel>
                                <StackPanel>
                                    <TextBlock x:Name="TweakCountActive" Text="0" FontSize="28" FontWeight="Bold" Foreground="#ec4899" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Applied" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center"/>
                                </StackPanel>
                            </StackPanel>
                        </Border>
                        
                        <TextBlock Text="Created by Alexander Zuber-Jatzke" Foreground="$($script:theme.TextPrimary)" HorizontalAlignment="Center" FontWeight="Bold"/>
                        <TextBlock Text="TheGeekFreaks Team" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,3,0,20"/>
                        
                        <!-- Action Buttons -->
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,0,0,15">
                            <Button x:Name="BtnWebsite" Content="🌐 Website" Margin="5"/>
                            <Button x:Name="BtnGitHub" Content="📂 GitHub" Margin="5"/>
                            <Button x:Name="BtnDiscord" Content="[M] Discord" Margin="5"/>
                            <Button x:Name="BtnBugReport" Content="🐛 Bug Report" Margin="5" Background="#ef4444"/>
                        </StackPanel>
                        
                        <!-- Support/Donate -->
                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                            <StackPanel HorizontalAlignment="Center">
                                <TextBlock Text="❤️ Support This Project" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" HorizontalAlignment="Center"/>
                                <TextBlock Text="If you find this tool useful, consider supporting development" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,5,0,10" TextWrapping="Wrap"/>
                                <Button x:Name="BtnDonate" Content="☕ Buy Me a Coffee" Background="#ec4899" Padding="20,10"/>
                            </StackPanel>
                        </Border>
                        
                        <!-- Copyright -->
                        <TextBlock Text="© 2026 Alexander Zuber-Jatzke - TheGeekFreaks" Foreground="#666" HorizontalAlignment="Center" Margin="0,20,0,0" FontSize="11"/>
                        <TextBlock Text="All rights reserved. Made with ❤️ in Germany" Foreground="#555" HorizontalAlignment="Center" FontSize="10"/>
                    </StackPanel>
                </Border>
                </ScrollViewer>
            </TabItem>
        </TabControl>
        
        <!-- Modern Footer with Branding -->
        <Border Grid.Row="2" Padding="15,10">
            <Border.Background>
                <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                    <GradientStop Color="$($script:theme.SecondaryBg)" Offset="0"/>
                    <GradientStop Color="$($script:theme.CardBg)" Offset="1"/>
                </LinearGradientBrush>
            </Border.Background>
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                
                <!-- Status + Counters Row -->
                <TextBlock x:Name="StatusText" Text="Bereit" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" FontSize="13"/>
                
                <StackPanel Grid.Column="1" Orientation="Horizontal" Margin="0,0,15,0">
                    <Border Background="$($script:theme.CardBg)" CornerRadius="6" Padding="10,5" Margin="0,0,8,0" BorderBrush="#374151" BorderThickness="1">
                        <TextBlock x:Name="TweakCounter" Text="[D] 1547 Tweaks" Foreground="#22c55e" FontSize="11"/>
                    </Border>
                    <Border Background="$($script:theme.CardBg)" CornerRadius="6" Padding="10,5" BorderBrush="#374151" BorderThickness="1">
                        <TextBlock x:Name="AppliedCounter" Text="✓ 0 Aktiv" Foreground="#eab308" FontSize="11"/>
                    </Border>
                </StackPanel>
                
                <!-- Quick Actions -->
                <StackPanel Grid.Column="2" Orientation="Horizontal" Margin="0,0,15,0">
                    <Button x:Name="BtnFooterBugReport" Content="🐛" ToolTip="Bug melden auf GitHub" Background="Transparent" Foreground="#9ca3af" BorderThickness="0" Padding="8,4" FontSize="14" Cursor="Hand"/>
                    <Button x:Name="BtnFooterDonate" Content="☕" ToolTip="Projekt unterstützen" Background="Transparent" Foreground="#f59e0b" BorderThickness="0" Padding="8,4" FontSize="14" Cursor="Hand"/>
                </StackPanel>
                
                <!-- Version + Admin -->
                <StackPanel Grid.Column="3" Orientation="Horizontal">
                    <TextBlock Text="Admin: " Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" FontSize="11"/>
                    <TextBlock x:Name="AdminStatus" Text="✓" Foreground="#22c55e" VerticalAlignment="Center" Margin="0,0,12,0" FontSize="11"/>
                    <TextBlock x:Name="VersionText" Text="v5.0.0" Foreground="#6b7280" VerticalAlignment="Center" FontSize="11"/>
                </StackPanel>
                
                <!-- Copyright Row -->
                <TextBlock Grid.Row="1" Grid.ColumnSpan="4" x:Name="CopyrightText" 
                           Text="© 2026 Alexander Zuber-Jatzke - TheGeekFreaks | thegeekfreaks.de" 
                           Foreground="#4b5563" FontSize="10" Margin="0,6,0,0" 
                           HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Grid>
        </Border>
    </Grid>
</Window>
"@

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
    
    $questions = Get-WizardQuestionsForGUI -Language $Lang
    $answers = @{}
    $allTags = @()
    
    $bannerPath = Join-Path (Split-Path $script:ModuleRoot -Parent) "docs\banner.png"
    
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
        'BtnBenchmarkBefore', 'BtnBenchmarkAfter', 'BtnBenchmarkCompare',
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
        'TabNIC', 'NICStatusList', 'NICPropertyList', 'BtnNICAnalyze', 'BtnNICTuneNormal', 'BtnNICTuneAggressive', 'ChkNICDryRun', 'BtnNICReport',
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
    function Load-Categories {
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
            Write-Warning "Load-Categories error: $_"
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
                $currentVersion = "5.0.0"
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
                }
                
                # Reload categories and tweaks with new language
                Load-Categories
            }
        }
    })
    
    # Benchmark Tab Buttons - TRUE ASYNC with Background Job
    $controls['BtnBenchmarkBefore'].Add_Click({
        # Disable buttons and show status
        $controls['BenchRunningIndicator'].Visibility = "Visible"
        $controls['BenchRunningIcon'].Text = "..."
        $controls['BenchRunningText'].Text = "CPU Test laeuft..."
        $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BtnBenchmarkBefore'].IsEnabled = $false
        $controls['BtnBenchmarkAfter'].IsEnabled = $false
        $controls['StatusText'].Text = "Benchmark (VOR Tweaks) laeuft..."
        $controls['DashBenchStatus'].Text = "Laeuft..."
        $controls['DashBenchStatus'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BenchmarkProgress'].Value = 10
        $controls['DashBenchCurrent'].Text = "CPU Test..."
        
        # Start benchmark in background job
        $enginePath = Join-Path $script:ModuleRoot "core\BenchmarkEngine.ps1"
        $script:BenchJob = Start-Job -ScriptBlock {
            param($path, $type)
            . $path
            Start-TGFBenchmark -Type $type
        } -ArgumentList $enginePath, "Before"
        
        # Progress timer to check job status
        $script:BenchPhase = 0
        $script:BenchTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:BenchTimer.Interval = [TimeSpan]::FromMilliseconds(500)
        $script:BenchTimer.Add_Tick({
            $job = $script:BenchJob
            if ($job.State -eq "Completed") {
                $script:BenchTimer.Stop()
                try {
                    $result = Receive-Job $job
                    Remove-Job $job
                    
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
                    
                    $controls['BenchRunningIcon'].Text = "[OK]"
                    $controls['BenchRunningText'].Text = "Fertig! Score: $($result.TotalScore)"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#4ade80")
                    $controls['StatusText'].Text = "Benchmark VOR: $($result.TotalScore)"
                    $script:LastBenchmarkResult = $result
                } catch {
                    $controls['BenchRunningIcon'].Text = "[X]"
                    $controls['BenchRunningText'].Text = "Fehler: $_"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                }
                $controls['BtnBenchmarkBefore'].IsEnabled = $true
                $controls['BtnBenchmarkAfter'].IsEnabled = $true
            } elseif ($job.State -eq "Failed") {
                $script:BenchTimer.Stop()
                $controls['BenchRunningIcon'].Text = "[X]"
                $controls['BenchRunningText'].Text = "Job fehlgeschlagen"
                $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                $controls['BtnBenchmarkBefore'].IsEnabled = $true
                $controls['BtnBenchmarkAfter'].IsEnabled = $true
                Remove-Job $job -Force
            } else {
                # Update progress animation
                $script:BenchPhase++
                $progress = [Math]::Min(90, $script:BenchPhase * 5)
                $controls['BenchmarkProgress'].Value = $progress
                $phase = switch ([int]($script:BenchPhase / 4)) {
                    0 { "CPU Test..." }
                    1 { "GPU Analyse..." }
                    2 { "Disk Test..." }
                    3 { "RAM Test..." }
                    4 { "Latenz Test..." }
                    default { "Finalisiere..." }
                }
                $controls['DashBenchCurrent'].Text = $phase
                $controls['BenchRunningText'].Text = $phase
            }
        })
        $script:BenchTimer.Start()
    })
    
    $controls['BtnBenchmarkAfter'].Add_Click({
        # Disable buttons and show status
        $controls['BenchRunningIndicator'].Visibility = "Visible"
        $controls['BenchRunningIcon'].Text = "..."
        $controls['BenchRunningText'].Text = "CPU Test laeuft..."
        $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BtnBenchmarkBefore'].IsEnabled = $false
        $controls['BtnBenchmarkAfter'].IsEnabled = $false
        $controls['StatusText'].Text = "Benchmark (NACH Tweaks) laeuft..."
        $controls['DashBenchStatus'].Text = "Laeuft..."
        $controls['DashBenchStatus'].Foreground = $script:BrushConverter.ConvertFromString("#facc15")
        $controls['BenchmarkProgress'].Value = 10
        $controls['DashBenchCurrent'].Text = "CPU Test..."
        
        # Start benchmark in background job
        $enginePath = Join-Path $script:ModuleRoot "core\BenchmarkEngine.ps1"
        $script:BenchJob = Start-Job -ScriptBlock {
            param($path, $type)
            . $path
            Start-TGFBenchmark -Type $type
        } -ArgumentList $enginePath, "After"
        
        # Progress timer to check job status
        $script:BenchPhase = 0
        $script:BenchTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:BenchTimer.Interval = [TimeSpan]::FromMilliseconds(500)
        $script:BenchTimer.Add_Tick({
            $job = $script:BenchJob
            if ($job.State -eq "Completed") {
                $script:BenchTimer.Stop()
                try {
                    $result = Receive-Job $job
                    Remove-Job $job
                    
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
                    
                    $controls['BenchRunningIcon'].Text = "[OK]"
                    $controls['BenchRunningText'].Text = "Fertig! Score: $($result.TotalScore)"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#4ade80")
                    $controls['StatusText'].Text = "Benchmark NACH: $($result.TotalScore)"
                    $script:LastBenchmarkResult = $result
                } catch {
                    $controls['BenchRunningIcon'].Text = "[X]"
                    $controls['BenchRunningText'].Text = "Fehler: $_"
                    $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                }
                $controls['BtnBenchmarkBefore'].IsEnabled = $true
                $controls['BtnBenchmarkAfter'].IsEnabled = $true
            } elseif ($job.State -eq "Failed") {
                $script:BenchTimer.Stop()
                $controls['BenchRunningIcon'].Text = "[X]"
                $controls['BenchRunningText'].Text = "Job fehlgeschlagen"
                $controls['BenchRunningText'].Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                $controls['BtnBenchmarkBefore'].IsEnabled = $true
                $controls['BtnBenchmarkAfter'].IsEnabled = $true
                Remove-Job $job -Force
            } else {
                # Update progress animation
                $script:BenchPhase++
                $progress = [Math]::Min(90, $script:BenchPhase * 5)
                $controls['BenchmarkProgress'].Value = $progress
                $phase = switch ([int]($script:BenchPhase / 4)) {
                    0 { "CPU Test..." }
                    1 { "GPU Analyse..." }
                    2 { "Disk Test..." }
                    3 { "RAM Test..." }
                    4 { "Latenz Test..." }
                    default { "Finalisiere..." }
                }
                $controls['DashBenchCurrent'].Text = $phase
                $controls['BenchRunningText'].Text = $phase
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
    function Apply-Theme {
        param([bool]$IsDark)
        
        $converter = [System.Windows.Media.BrushConverter]::new()
        
        $bgMain = $converter.ConvertFromString($(if ($IsDark) { "#0d0d0d" } else { "#f0f0f0" }))
        $bgCard = $converter.ConvertFromString($(if ($IsDark) { "#1a1a1a" } else { "#ffffff" }))
        $bgHeader = $converter.ConvertFromString($(if ($IsDark) { "#0d0d0d" } else { "#e5e5e5" }))
        $fgMain = $converter.ConvertFromString($(if ($IsDark) { "#e5e7eb" } else { "#1a1a1a" }))
        $fgMuted = $converter.ConvertFromString($(if ($IsDark) { "#9ca3af" } else { "#4b5563" }))
        $borderBrush = $converter.ConvertFromString($(if ($IsDark) { "#2a2a2a" } else { "#d1d5db" }))
        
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
            Apply-Theme -IsDark $script:IsDarkMode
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
    $toolsPath = Join-Path $script:ModuleRoot "tools"
    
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
    
    # TGF Netzwerk-Optimizer - Redirect to Benchmarks Tab
    $controls['BtnTGFNetOptimize'].Add_Click({
        # Switch to Benchmarks tab
        $benchTab = $controls['MainTabControl'].Items | Where-Object { $_.Header -match "Benchmark" }
        if ($benchTab) {
            $controls['MainTabControl'].SelectedItem = $benchTab
            $controls['StatusText'].Text = "Wechsle zu Benchmarks - starte DNS Test..."
            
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
    
    $controls['BtnTGFNetDryRun'].Add_Click({
        $controls['StatusText'].Text = "Erkenne Netzwerk-Adapter..."
        try {
            # Get all physical network adapters with detailed info
            $nics = Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' }
            
            $msg = "=== ERKANNTE NETZWERK-ADAPTER ===`n`n"
            
            foreach ($nic in $nics) {
                # Get driver info
                $driver = Get-NetAdapterAdvancedProperty -Name $nic.Name -ErrorAction SilentlyContinue | Select-Object -First 1
                $driverInfo = Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceName -eq $nic.InterfaceDescription } | Select-Object -First 1
                
                $speed = if ($nic.LinkSpeed) { $nic.LinkSpeed } else { "Unbekannt" }
                $manufacturer = if ($driverInfo.Manufacturer) { $driverInfo.Manufacturer } else { "Unbekannt" }
                $driverVer = if ($driverInfo.DriverVersion) { $driverInfo.DriverVersion } else { "N/A" }
                
                $msg += "📡 $($nic.Name)`n"
                $msg += "   Beschreibung: $($nic.InterfaceDescription)`n"
                $msg += "   Hersteller: $manufacturer`n"
                $msg += "   Speed: $speed`n"
                $msg += "   MAC: $($nic.MacAddress)`n"
                $msg += "   Treiber: v$driverVer`n`n"
            }
            
            $msg += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
            $msg += "Empfohlene Tweaks:`n"
            $msg += "• Power Saving deaktivieren`n"
            $msg += "• RSS/RSC aktivieren`n"
            $msg += "• Interrupt Moderation optimieren`n"
            $msg += "• Nagle's Algorithm deaktivieren"
            
            [System.Windows.MessageBox]::Show($msg, "NIC-Erkennung", "OK", "Information")
            $controls['StatusText'].Text = "$($nics.Count) Adapter erkannt"
        } catch {
            [System.Windows.MessageBox]::Show("Fehler: $_", "Fehler", "OK", "Error")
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
                    TGFVersion = "5.0.0"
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
    function Load-LastBenchmarkResult {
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
    Load-LastBenchmarkResult
    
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
    
    # Initialize - Load all categories dynamically
    try {
        Load-Categories
    } catch {
        Write-Warning "Load-Categories CRASHED: $_"
    }
    
    # Startup Check - Verify applied tweaks are still active
    $controls['StatusText'].Text = "Bereit"
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # APP INSTALLER TAB HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    # Track selected apps
    $script:SelectedApps = [System.Collections.Generic.HashSet[string]]::new()
    $script:CurrentAppCategory = "Gaming"
    
    # Function to populate app list
    $script:PopulateAppList = {
        param($Category)
        $script:CurrentAppCategory = $Category
        $appCatalog = Get-TGFAppCatalog
        if (-not $appCatalog) { return }
        $apps = $appCatalog[$Category]
        if (-not $apps) { return }
        
        if ($controls['AppList']) {
            $controls['AppList'].Items.Clear()
            $controls['AppCategoryTitle'].Text = switch ($Category) {
                "Gaming" { "[G] Gaming Apps" }
                "Browsers" { "🌐 Browser" }
                "Multimedia" { "🎬 Multimedia" }
                "Utilities" { "[*] Utilities" }
                "Development" { "💻 Development" }
                "Communication" { "[M] Communication" }
                default { $Category }
            }
            
            foreach ($app in $apps) {
                $border = New-Object System.Windows.Controls.Border
                $border.Background = $script:BrushConverter.ConvertFromString("#2a2a3e")
                $border.CornerRadius = New-Object System.Windows.CornerRadius(8)
                $border.Padding = New-Object System.Windows.Thickness(15,10,15,10)
                $border.Margin = New-Object System.Windows.Thickness(0,0,0,8)
                
                $grid = New-Object System.Windows.Controls.Grid
                $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = "Auto"
                $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = "*"
                $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = "Auto"
                $grid.ColumnDefinitions.Add($col1)
                $grid.ColumnDefinitions.Add($col2)
                $grid.ColumnDefinitions.Add($col3)
                
                $checkbox = New-Object System.Windows.Controls.CheckBox
                $checkbox.VerticalAlignment = "Center"
                $checkbox.Margin = New-Object System.Windows.Thickness(0,0,10,0)
                $checkbox.Tag = $app.WinGet
                $checkbox.Add_Checked({ $script:SelectedApps.Add($this.Tag) | Out-Null })
                $checkbox.Add_Unchecked({ $script:SelectedApps.Remove($this.Tag) | Out-Null })
                [System.Windows.Controls.Grid]::SetColumn($checkbox, 0)
                
                $namePanel = New-Object System.Windows.Controls.StackPanel
                $namePanel.Orientation = "Horizontal"
                $namePanel.VerticalAlignment = "Center"
                $iconText = New-Object System.Windows.Controls.TextBlock
                $iconText.Text = $app.Icon
                $iconText.FontSize = 18
                $iconText.Margin = New-Object System.Windows.Thickness(0,0,8,0)
                $nameText = New-Object System.Windows.Controls.TextBlock
                $nameText.Text = $app.Name
                $nameText.Foreground = $script:BrushConverter.ConvertFromString("#e2e8f0")
                $nameText.FontWeight = "SemiBold"
                $namePanel.Children.Add($iconText)
                $namePanel.Children.Add($nameText)
                [System.Windows.Controls.Grid]::SetColumn($namePanel, 1)
                
                $idText = New-Object System.Windows.Controls.TextBlock
                $idText.Text = $app.WinGet
                $idText.Foreground = $script:BrushConverter.ConvertFromString("#64748b")
                $idText.FontSize = 11
                $idText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($idText, 2)
                
                $grid.Children.Add($checkbox)
                $grid.Children.Add($namePanel)
                $grid.Children.Add($idText)
                $border.Child = $grid
                $controls['AppList'].Items.Add($border)
            }
        }
    }
    
    # Category buttons
    if ($controls['BtnAppCatGaming']) { $controls['BtnAppCatGaming'].Add_Click({ & $script:PopulateAppList "Gaming" }) }
    if ($controls['BtnAppCatBrowsers']) { $controls['BtnAppCatBrowsers'].Add_Click({ & $script:PopulateAppList "Browsers" }) }
    if ($controls['BtnAppCatMultimedia']) { $controls['BtnAppCatMultimedia'].Add_Click({ & $script:PopulateAppList "Multimedia" }) }
    if ($controls['BtnAppCatUtilities']) { $controls['BtnAppCatUtilities'].Add_Click({ & $script:PopulateAppList "Utilities" }) }
    if ($controls['BtnAppCatDev']) { $controls['BtnAppCatDev'].Add_Click({ & $script:PopulateAppList "Development" }) }
    if ($controls['BtnAppCatComm']) { $controls['BtnAppCatComm'].Add_Click({ & $script:PopulateAppList "Communication" }) }
    
    # Install WinGet
    if ($controls['BtnInstallWinGet']) {
        $controls['BtnInstallWinGet'].Add_Click({
            $controls['StatusText'].Text = "Installiere WinGet..."
            $result = Install-TGFWinGet
            if ($result) {
                $controls['StatusText'].Text = "WinGet erfolgreich installiert!"
                $controls['WinGetStatus'].Child.Text = "WinGet: ✅ Installiert"
            } else {
                $controls['StatusText'].Text = "WinGet Installation fehlgeschlagen"
            }
        })
    }
    
    # Install Chocolatey
    if ($controls['BtnInstallChoco']) {
        $controls['BtnInstallChoco'].Add_Click({
            $controls['StatusText'].Text = "Installiere Chocolatey..."
            $result = Install-TGFChocolatey
            if ($result) {
                $controls['StatusText'].Text = "Chocolatey erfolgreich installiert!"
                $controls['ChocoStatus'].Child.Text = "Chocolatey: ✅ Installiert"
            } else {
                $controls['StatusText'].Text = "Chocolatey Installation fehlgeschlagen"
            }
        })
    }
    
    # Install Selected Apps
    if ($controls['BtnInstallSelectedApps']) {
        $controls['BtnInstallSelectedApps'].Add_Click({
            if ($script:SelectedApps.Count -eq 0) {
                [System.Windows.MessageBox]::Show("Bitte wähle mindestens eine App aus.", "Keine Auswahl", "OK", "Information")
                return
            }
            
            $controls['StatusText'].Text = "Installiere $($script:SelectedApps.Count) Apps..."
            $catalog = Get-TGFAppCatalog
            $allApps = $catalog.Values | ForEach-Object { $_ } | Where-Object { $script:SelectedApps.Contains($_.WinGet) }
            
            $results = Install-TGFAppBatch -Apps $allApps -PreferredManager "WinGet"
            $success = ($results | Where-Object { $_.Success }).Count
            $failed = ($results | Where-Object { -not $_.Success }).Count
            
            $controls['StatusText'].Text = "$success Apps installiert, $failed fehlgeschlagen"
            [System.Windows.MessageBox]::Show("Installation abgeschlossen:`n✅ $success erfolgreich`n❌ $failed fehlgeschlagen", "App Installation", "OK", "Information")
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # DNS TAB HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    $script:PopulateDNSProviders = {
        $providers = Get-TGFDNSProviders
        if (-not $providers) { return }
        if ($controls['DNSProviderList']) {
            $controls['DNSProviderList'].Items.Clear()
            
            $wrapPanel = New-Object System.Windows.Controls.WrapPanel
            $wrapPanel.Orientation = "Horizontal"
            
            foreach ($key in $providers.Keys) {
                $provider = $providers[$key]
                
                $border = New-Object System.Windows.Controls.Border
                $border.Background = $script:BrushConverter.ConvertFromString("#2a2a3e")
                $border.CornerRadius = New-Object System.Windows.CornerRadius(10)
                $border.Padding = New-Object System.Windows.Thickness(20)
                $border.Margin = New-Object System.Windows.Thickness(0,0,15,15)
                $border.Width = 280
                $border.Cursor = [System.Windows.Input.Cursors]::Hand
                $border.Tag = $key
                
                $stack = New-Object System.Windows.Controls.StackPanel
                
                $header = New-Object System.Windows.Controls.StackPanel
                $header.Orientation = "Horizontal"
                $header.Margin = New-Object System.Windows.Thickness(0,0,0,10)
                
                $icon = New-Object System.Windows.Controls.TextBlock
                $icon.Text = $provider.Icon
                $icon.FontSize = 28
                $icon.Margin = New-Object System.Windows.Thickness(0,0,10,0)
                
                $name = New-Object System.Windows.Controls.TextBlock
                $name.Text = $provider.Name
                $name.FontWeight = "Bold"
                $name.FontSize = 16
                $name.Foreground = $script:BrushConverter.ConvertFromString("#e2e8f0")
                $name.VerticalAlignment = "Center"
                
                $header.Children.Add($icon)
                $header.Children.Add($name)
                
                $desc = New-Object System.Windows.Controls.TextBlock
                $desc.Text = $provider.Description
                $desc.Foreground = $script:BrushConverter.ConvertFromString("#94a3b8")
                $desc.FontSize = 12
                $desc.Margin = New-Object System.Windows.Thickness(0,0,0,10)
                
                $dns = New-Object System.Windows.Controls.TextBlock
                $dns.Text = "DNS: $($provider.IPv4Primary), $($provider.IPv4Secondary)"
                $dns.Foreground = $script:BrushConverter.ConvertFromString("#64748b")
                $dns.FontSize = 10
                
                $applyBtn = New-Object System.Windows.Controls.Button
                $applyBtn.Content = "✅ Anwenden"
                $applyBtn.Padding = New-Object System.Windows.Thickness(15,8,15,8)
                $applyBtn.Margin = New-Object System.Windows.Thickness(0,15,0,0)
                $applyBtn.Background = $script:BrushConverter.ConvertFromString("#6366f1")
                $applyBtn.Foreground = $script:BrushConverter.ConvertFromString("#ffffff")
                $applyBtn.BorderThickness = New-Object System.Windows.Thickness(0)
                $applyBtn.Tag = $key
                $applyBtn.Add_Click({
                    $providerKey = $this.Tag
                    $enableDoH = $controls['ChkEnableDoH'].IsChecked
                    $controls['StatusText'].Text = "Setze DNS auf $providerKey..."
                    
                    try {
                        $results = Set-TGFDNSProvider -ProviderKey $providerKey -EnableDoH:$enableDoH
                        $success = ($results | Where-Object { $_.Success }).Count
                        $controls['StatusText'].Text = "DNS auf $providerKey gesetzt ($success Adapter)"
                        $controls['CurrentDNSText'].Text = (Get-TGFDNSProviders)[$providerKey].Name
                        [System.Windows.MessageBox]::Show("DNS erfolgreich auf $providerKey gesetzt!", "DNS Konfiguration", "OK", "Information")
                    } catch {
                        $controls['StatusText'].Text = "DNS Fehler: $_"
                        [System.Windows.MessageBox]::Show("Fehler: $_", "DNS Fehler", "OK", "Error")
                    }
                })
                
                $stack.Children.Add($header)
                $stack.Children.Add($desc)
                $stack.Children.Add($dns)
                $stack.Children.Add($applyBtn)
                $border.Child = $stack
                
                $wrapPanel.Children.Add($border)
            }
            
            $controls['DNSProviderList'].Items.Add($wrapPanel)
        }
    }
    
    # Reset DNS
    if ($controls['BtnResetDNS']) {
        $controls['BtnResetDNS'].Add_Click({
            $controls['StatusText'].Text = "Setze DNS auf DHCP zurück..."
            Reset-TGFDNSToDefault
            $controls['StatusText'].Text = "DNS auf DHCP zurückgesetzt"
            $controls['CurrentDNSText'].Text = "DHCP (Automatisch)"
            [System.Windows.MessageBox]::Show("DNS wurde auf automatisch (DHCP) zurückgesetzt.", "DNS Reset", "OK", "Information")
        })
    }
    
    # Test DNS
    if ($controls['BtnTestDNS']) {
        $controls['BtnTestDNS'].Add_Click({
            $controls['StatusText'].Text = "Teste DNS Latenz..."
            # Redirect to benchmark tab DNS test
            $benchTab = $controls['MainTabControl'].Items | Where-Object { $_.Header -match "Benchmark" }
            if ($benchTab) {
                $controls['MainTabControl'].SelectedItem = $benchTab
            }
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # RUNTIME INSTALLER HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    # VC++ x64
    if ($controls['BtnInstallVCx64']) {
        $controls['BtnInstallVCx64'].Add_Click({
            $controls['StatusText'].Text = "Installiere Visual C++ 2015-2022 (x64)..."
            $this.IsEnabled = $false
            $this.Content = "Installiere..."
            $result = Install-TGFRuntime -RuntimeKey "VCRedist2015-2022_x64"
            $this.Content = if ($result.Success) { "✅ Installiert" } else { "❌ Fehler" }
            $controls['StatusText'].Text = $result.Message
        })
    }
    
    # VC++ x86
    if ($controls['BtnInstallVCx86']) {
        $controls['BtnInstallVCx86'].Add_Click({
            $controls['StatusText'].Text = "Installiere Visual C++ 2015-2022 (x86)..."
            $this.IsEnabled = $false
            $this.Content = "Installiere..."
            $result = Install-TGFRuntime -RuntimeKey "VCRedist2015-2022_x86"
            $this.Content = if ($result.Success) { "✅ Installiert" } else { "❌ Fehler" }
            $controls['StatusText'].Text = $result.Message
        })
    }
    
    # .NET 8
    if ($controls['BtnInstallDotNet8']) {
        $controls['BtnInstallDotNet8'].Add_Click({
            $controls['StatusText'].Text = "Installiere .NET Desktop Runtime 8..."
            $this.IsEnabled = $false
            $this.Content = "Installiere..."
            $result = Install-TGFRuntime -RuntimeKey "DotNet8Desktop"
            $this.Content = if ($result.Success) { "✅ Installiert" } else { "❌ Fehler" }
            $controls['StatusText'].Text = $result.Message
        })
    }
    
    # .NET 6
    if ($controls['BtnInstallDotNet6']) {
        $controls['BtnInstallDotNet6'].Add_Click({
            $controls['StatusText'].Text = "Installiere .NET Desktop Runtime 6..."
            $this.IsEnabled = $false
            $this.Content = "Installiere..."
            $result = Install-TGFRuntime -RuntimeKey "DotNet6Desktop"
            $this.Content = if ($result.Success) { "✅ Installiert" } else { "❌ Fehler" }
            $controls['StatusText'].Text = $result.Message
        })
    }
    
    # DirectX
    if ($controls['BtnInstallDirectX']) {
        $controls['BtnInstallDirectX'].Add_Click({
            $controls['StatusText'].Text = "Installiere DirectX End-User Runtime..."
            $this.IsEnabled = $false
            $this.Content = "Installiere..."
            $result = Install-TGFRuntime -RuntimeKey "DirectX"
            $this.Content = if ($result.Success) { "✅ Installiert" } else { "❌ Fehler" }
            $controls['StatusText'].Text = $result.Message
        })
    }
    
    # XNA
    if ($controls['BtnInstallXNA']) {
        $controls['BtnInstallXNA'].Add_Click({
            $controls['StatusText'].Text = "Installiere XNA Framework 4.0..."
            $this.IsEnabled = $false
            $this.Content = "Installiere..."
            $result = Install-TGFRuntime -RuntimeKey "XNAFramework"
            $this.Content = if ($result.Success) { "✅ Installiert" } else { "❌ Fehler" }
            $controls['StatusText'].Text = $result.Message
        })
    }
    
    # Install All Runtimes
    if ($controls['BtnInstallAllRuntimes']) {
        $controls['BtnInstallAllRuntimes'].Add_Click({
            $result = [System.Windows.MessageBox]::Show(
                "Folgende Runtimes werden installiert:`n`n• Visual C++ 2015-2022 (x64)`n• Visual C++ 2015-2022 (x86)`n• .NET Desktop Runtime 8`n• DirectX End-User Runtime`n`nFortfahren?",
                "Alle Runtimes installieren",
                "YesNo",
                "Question"
            )
            
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "Installiere alle Essential Runtimes..."
                $this.IsEnabled = $false
                $this.Content = "Installiere..."
                
                $results = Install-TGFAllRuntimes
                $success = ($results | Where-Object { $_.Success }).Count
                $failed = ($results | Where-Object { -not $_.Success }).Count
                
                $this.Content = "🚀 Alle Essential Runtimes installieren"
                $this.IsEnabled = $true
                $controls['StatusText'].Text = "$success Runtimes installiert, $failed fehlgeschlagen"
                [System.Windows.MessageBox]::Show("Runtime Installation abgeschlossen:`n✅ $success erfolgreich`n❌ $failed fehlgeschlagen", "Runtime Installation", "OK", "Information")
            }
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # SCHEDULED TASKS TAB HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    $script:CurrentTaskFilter = "All"
    
    $script:PopulateTaskList = {
        param([string]$Filter = "All")
        Write-Host "[DEBUG] PopulateTaskList called with filter: $Filter"
        $script:CurrentTaskFilter = $Filter
        
        if ($controls['TaskList']) {
            Write-Host "[DEBUG] TaskList control found, clearing..."
            $controls['TaskList'].Items.Clear()
            $controls['StatusText'].Text = "Lade geplante Aufgaben..."
            
            try {
                $tasks = Get-TGFScheduledTasks -Filter $Filter
                Write-Host "[DEBUG] Got $($tasks.Count) tasks"
            } catch {
                Write-Host "[DEBUG] Error getting tasks: $_"
                $tasks = @()
            }
            
            foreach ($task in $tasks | Select-Object -First 100) {
                $border = New-Object System.Windows.Controls.Border
                $border.Background = $script:BrushConverter.ConvertFromString("#2a2a3e")
                $border.CornerRadius = New-Object System.Windows.CornerRadius(6)
                $border.Padding = New-Object System.Windows.Thickness(12,8,12,8)
                $border.Margin = New-Object System.Windows.Thickness(0,0,0,5)
                
                $grid = New-Object System.Windows.Controls.Grid
                $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = "Auto"
                $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = "*"
                $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = "Auto"
                $col4 = New-Object System.Windows.Controls.ColumnDefinition; $col4.Width = "Auto"
                $grid.ColumnDefinitions.Add($col1); $grid.ColumnDefinitions.Add($col2)
                $grid.ColumnDefinitions.Add($col3); $grid.ColumnDefinitions.Add($col4)
                
                $checkbox = New-Object System.Windows.Controls.CheckBox
                $checkbox.VerticalAlignment = "Center"
                $checkbox.Margin = New-Object System.Windows.Thickness(0,0,10,0)
                $checkbox.Tag = $task.FullPath
                [System.Windows.Controls.Grid]::SetColumn($checkbox, 0)
                
                $nameStack = New-Object System.Windows.Controls.StackPanel
                $nameText = New-Object System.Windows.Controls.TextBlock
                $nameText.Text = $task.Name
                $nameText.Foreground = $script:BrushConverter.ConvertFromString("#e2e8f0")
                $nameText.FontWeight = "SemiBold"
                $pathText = New-Object System.Windows.Controls.TextBlock
                $pathText.Text = $task.Path
                $pathText.Foreground = $script:BrushConverter.ConvertFromString("#64748b")
                $pathText.FontSize = 10
                $nameStack.Children.Add($nameText)
                $nameStack.Children.Add($pathText)
                [System.Windows.Controls.Grid]::SetColumn($nameStack, 1)
                
                $catBadge = New-Object System.Windows.Controls.Border
                $catBadge.CornerRadius = New-Object System.Windows.CornerRadius(4)
                $catBadge.Padding = New-Object System.Windows.Thickness(8,2,8,2)
                $catBadge.Margin = New-Object System.Windows.Thickness(10,0,10,0)
                $catBadge.Background = switch ($task.Category) {
                    "Telemetry" { $script:BrushConverter.ConvertFromString("#ef4444") }
                    "Maintenance" { $script:BrushConverter.ConvertFromString("#eab308") }
                    "Microsoft" { $script:BrushConverter.ConvertFromString("#3b82f6") }
                    default { $script:BrushConverter.ConvertFromString("#6b7280") }
                }
                $catText = New-Object System.Windows.Controls.TextBlock
                $catText.Text = $task.Category
                $catText.Foreground = $script:BrushConverter.ConvertFromString("#ffffff")
                $catText.FontSize = 10
                $catBadge.Child = $catText
                [System.Windows.Controls.Grid]::SetColumn($catBadge, 2)
                
                $stateText = New-Object System.Windows.Controls.TextBlock
                $stateText.Text = if ($task.State -eq "Ready") { "✅" } else { "⏸️" }
                $stateText.FontSize = 16
                $stateText.VerticalAlignment = "Center"
                [System.Windows.Controls.Grid]::SetColumn($stateText, 3)
                
                $grid.Children.Add($checkbox)
                $grid.Children.Add($nameStack)
                $grid.Children.Add($catBadge)
                $grid.Children.Add($stateText)
                $border.Child = $grid
                $controls['TaskList'].Items.Add($border)
            }
            
            $controls['StatusText'].Text = "$($tasks.Count) Tasks geladen (Filter: $Filter)"
        }
    }
    
    if ($controls['BtnRefreshTasks']) { $controls['BtnRefreshTasks'].Add_Click({ & $script:PopulateTaskList $script:CurrentTaskFilter }) }
    
    if ($controls['BtnDisableAllTelemetry']) {
        $controls['BtnDisableAllTelemetry'].Add_Click({
            $result = [System.Windows.MessageBox]::Show("Alle Telemetry-Tasks deaktivieren?`n`nDies blockiert Windows-Datenerfassung.", "Telemetry Tasks", "YesNo", "Question")
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "Deaktiviere Telemetry Tasks..."
                $results = Disable-TGFAllTelemetryTasks
                $success = ($results | Where-Object { $_.Success }).Count
                $controls['StatusText'].Text = "$success Telemetry-Tasks deaktiviert"
                & $script:PopulateTaskList "Telemetry"
            }
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # FIREWALL TAB HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    $script:CurrentFWFilter = "All"
    
    # Async Firewall loader to prevent GUI freeze
    $script:PopulateFirewallList = {
        param([string]$Filter = "All")
        $script:CurrentFWFilter = $Filter
        
        if ($controls['FirewallList']) {
            $controls['FirewallList'].Items.Clear()
            $controls['StatusText'].Text = "Lade Firewall-Regeln..."
            
            # Show loading indicator
            $loadingText = New-Object System.Windows.Controls.TextBlock
            $loadingText.Text = "Lade Firewall-Regeln... (kann einige Sekunden dauern)"
            $loadingText.Foreground = $script:BrushConverter.ConvertFromString("#facc15")
            $loadingText.HorizontalAlignment = "Center"
            $loadingText.Margin = New-Object System.Windows.Thickness(0,20,0,0)
            $controls['FirewallList'].Items.Add($loadingText)
            
            # Start background job
            $script:FWJob = Start-Job -ScriptBlock {
                param($filter)
                $rules = Get-NetFirewallRule -EA SilentlyContinue | ForEach-Object {
                    $category = switch -Regex ($_.DisplayName) {
                        "Steam|Epic|Origin|Battle\.net|Riot|Discord|Xbox|Game" { "Gaming" }
                        "Telemetry|DiagTrack|CEIP|Feedback|Compatibility" { "Telemetry" }
                        "Microsoft|Windows|Edge|Defender" { "Microsoft" }
                        default { "ThirdParty" }
                    }
                    [PSCustomObject]@{
                        Name = $_.Name
                        DisplayName = $_.DisplayName
                        Direction = $_.Direction.ToString()
                        Action = $_.Action.ToString()
                        Enabled = $_.Enabled.ToString()
                        Category = $category
                    }
                }
                if ($filter -ne "All") {
                    if ($filter -eq "Blocked") { $rules = $rules | Where-Object { $_.Action -eq "Block" } }
                    else { $rules = $rules | Where-Object { $_.Category -eq $filter } }
                }
                $rules | Sort-Object Category, DisplayName | Select-Object -First 100
            } -ArgumentList $Filter
            
            # Timer to check job completion
            $script:FWTimer = New-Object System.Windows.Threading.DispatcherTimer
            $script:FWTimer.Interval = [TimeSpan]::FromMilliseconds(500)
            $script:FWTimer.Add_Tick({
                $job = $script:FWJob
                if ($job.State -eq "Completed") {
                    $script:FWTimer.Stop()
                    $rules = Receive-Job $job
                    Remove-Job $job -Force
                    
                    $controls['FirewallList'].Items.Clear()
                    foreach ($rule in $rules) {
                        $border = New-Object System.Windows.Controls.Border
                        $border.Background = $script:BrushConverter.ConvertFromString("#2a2a3e")
                        $border.CornerRadius = New-Object System.Windows.CornerRadius(6)
                        $border.Padding = New-Object System.Windows.Thickness(12,8,12,8)
                        $border.Margin = New-Object System.Windows.Thickness(0,0,0,5)
                        $border.Tag = $rule.Name
                        
                        $grid = New-Object System.Windows.Controls.Grid
                        $col1 = New-Object System.Windows.Controls.ColumnDefinition; $col1.Width = "Auto"
                        $col2 = New-Object System.Windows.Controls.ColumnDefinition; $col2.Width = "*"
                        $col3 = New-Object System.Windows.Controls.ColumnDefinition; $col3.Width = "Auto"
                        $col4 = New-Object System.Windows.Controls.ColumnDefinition; $col4.Width = "Auto"
                        $grid.ColumnDefinitions.Add($col1); $grid.ColumnDefinitions.Add($col2)
                        $grid.ColumnDefinitions.Add($col3); $grid.ColumnDefinitions.Add($col4)
                        
                        $dirIcon = New-Object System.Windows.Controls.TextBlock
                        $dirIcon.Text = if ($rule.Direction -eq "Inbound") { "[IN]" } else { "[OUT]" }
                        $dirIcon.FontSize = 11
                        $dirIcon.Foreground = $script:BrushConverter.ConvertFromString("#9ca3af")
                        $dirIcon.Margin = New-Object System.Windows.Thickness(0,0,10,0)
                        $dirIcon.VerticalAlignment = "Center"
                        [System.Windows.Controls.Grid]::SetColumn($dirIcon, 0)
                        
                        $nameText = New-Object System.Windows.Controls.TextBlock
                        $nameText.Text = $rule.DisplayName
                        $nameText.Foreground = $script:BrushConverter.ConvertFromString("#e2e8f0")
                        $nameText.VerticalAlignment = "Center"
                        $nameText.TextTrimming = "CharacterEllipsis"
                        [System.Windows.Controls.Grid]::SetColumn($nameText, 1)
                        
                        $actionBadge = New-Object System.Windows.Controls.Border
                        $actionBadge.CornerRadius = New-Object System.Windows.CornerRadius(4)
                        $actionBadge.Padding = New-Object System.Windows.Thickness(8,2,8,2)
                        $actionBadge.Margin = New-Object System.Windows.Thickness(10,0,10,0)
                        $actionBadge.Background = if ($rule.Action -eq "Allow") { $script:BrushConverter.ConvertFromString("#22c55e") } else { $script:BrushConverter.ConvertFromString("#ef4444") }
                        $actionText = New-Object System.Windows.Controls.TextBlock
                        $actionText.Text = $rule.Action
                        $actionText.Foreground = $script:BrushConverter.ConvertFromString("#ffffff")
                        $actionText.FontSize = 10
                        $actionBadge.Child = $actionText
                        [System.Windows.Controls.Grid]::SetColumn($actionBadge, 2)
                        
                        $enabledText = New-Object System.Windows.Controls.TextBlock
                        $enabledText.Text = if ($rule.Enabled -eq "True") { "[ON]" } else { "[OFF]" }
                        $enabledText.FontSize = 11
                        $enabledText.Foreground = if ($rule.Enabled -eq "True") { $script:BrushConverter.ConvertFromString("#4ade80") } else { $script:BrushConverter.ConvertFromString("#ef4444") }
                        $enabledText.VerticalAlignment = "Center"
                        [System.Windows.Controls.Grid]::SetColumn($enabledText, 3)
                        
                        $grid.Children.Add($dirIcon)
                        $grid.Children.Add($nameText)
                        $grid.Children.Add($actionBadge)
                        $grid.Children.Add($enabledText)
                        $border.Child = $grid
                        $controls['FirewallList'].Items.Add($border)
                    }
                    $controls['StatusText'].Text = "$(@($rules).Count) Regeln geladen"
                }
                elseif ($job.State -eq "Failed") {
                    $script:FWTimer.Stop()
                    Remove-Job $job -Force
                    $controls['FirewallList'].Items.Clear()
                    $errText = New-Object System.Windows.Controls.TextBlock
                    $errText.Text = "Fehler beim Laden der Firewall-Regeln"
                    $errText.Foreground = $script:BrushConverter.ConvertFromString("#ef4444")
                    $controls['FirewallList'].Items.Add($errText)
                    $controls['StatusText'].Text = "Firewall-Fehler"
                }
            })
            $script:FWTimer.Start()
        }
    }
    
    # Auto-load Tasks when Refresh is clicked or first filter click
    $script:TasksLoaded = $false
    $script:FirewallLoaded = $false
    
    # Load tasks on first filter button click
    $script:LoadTasksOnce = {
        if (-not $script:TasksLoaded) {
            $script:TasksLoaded = $true
            & $script:PopulateTaskList "All"
        }
    }
    
    # Load firewall on first filter button click
    $script:LoadFirewallOnce = {
        if (-not $script:FirewallLoaded) {
            $script:FirewallLoaded = $true
            & $script:PopulateFirewallList "All"
        }
    }
    
    # Debug: Check if controls are found
    Write-Host "[DEBUG] BtnTaskFilterAll: $($controls['BtnTaskFilterAll'] -ne $null)"
    Write-Host "[DEBUG] BtnFWFilterAll: $($controls['BtnFWFilterAll'] -ne $null)"
    Write-Host "[DEBUG] TaskList: $($controls['TaskList'] -ne $null)"
    Write-Host "[DEBUG] FirewallList: $($controls['FirewallList'] -ne $null)"
    
    # Override filter buttons to also trigger initial load
    if ($controls['BtnTaskFilterAll']) { 
        $controls['BtnTaskFilterAll'].Add_Click({ 
            Write-Host "[DEBUG] BtnTaskFilterAll clicked!"
            & $script:LoadTasksOnce
            & $script:PopulateTaskList "All" 
        }) 
    }
    if ($controls['BtnTaskFilterTelemetry']) { 
        $controls['BtnTaskFilterTelemetry'].Add_Click({ 
            & $script:LoadTasksOnce
            & $script:PopulateTaskList "Telemetry" 
        }) 
    }
    if ($controls['BtnTaskFilterMaint']) { 
        $controls['BtnTaskFilterMaint'].Add_Click({ 
            & $script:LoadTasksOnce
            & $script:PopulateTaskList "Maintenance" 
        }) 
    }
    if ($controls['BtnTaskFilterMS']) { 
        $controls['BtnTaskFilterMS'].Add_Click({ 
            & $script:LoadTasksOnce
            & $script:PopulateTaskList "Microsoft" 
        }) 
    }
    
    # Firewall filter buttons
    if ($controls['BtnFWFilterAll']) { 
        $controls['BtnFWFilterAll'].Add_Click({ 
            & $script:LoadFirewallOnce
            & $script:PopulateFirewallList "All" 
        }) 
    }
    if ($controls['BtnFWFilterGaming']) { 
        $controls['BtnFWFilterGaming'].Add_Click({ 
            & $script:LoadFirewallOnce
            & $script:PopulateFirewallList "Gaming" 
        }) 
    }
    if ($controls['BtnFWFilterTelemetry']) { 
        $controls['BtnFWFilterTelemetry'].Add_Click({ 
            & $script:LoadFirewallOnce
            & $script:PopulateFirewallList "Telemetry" 
        }) 
    }
    if ($controls['BtnFWFilterBlocked']) { 
        $controls['BtnFWFilterBlocked'].Add_Click({ 
            & $script:LoadFirewallOnce
            & $script:PopulateFirewallList "Blocked" 
        }) 
    }
    
    if ($controls['BtnAddTelemetryBlocks']) {
        $controls['BtnAddTelemetryBlocks'].Add_Click({
            $result = [System.Windows.MessageBox]::Show("Telemetry-Blocker Firewall-Regeln hinzufügen?`n`nBlockiert Windows-Telemetrie auf Netzwerkebene.", "Telemetry Blocker", "YesNo", "Question")
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "Füge Telemetry-Blocker hinzu..."
                $results = Add-TGFTelemetryBlockRules
                $success = ($results | Where-Object { $_.Success }).Count
                $controls['StatusText'].Text = "$success Blocker-Regeln hinzugefügt"
                & $script:PopulateFirewallList "Blocked"
            }
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # POWER PLAN TAB HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    if ($controls['BtnCreateUltraPower']) {
        $controls['BtnCreateUltraPower'].Add_Click({
            $controls['StatusText'].Text = "Erstelle Ultra Performance Plan..."
            $result = New-TGFPowerPlan -PresetName "TGF-UltraPerformance"
            if ($result.Success) {
                Set-TGFActivePowerPlan -GUID $result.GUID
                $controls['StatusText'].Text = "Ultra Performance Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show("Power Plan '$($result.Name)' wurde erstellt und aktiviert!", "Power Plan", "OK", "Information")
            } else {
                $controls['StatusText'].Text = "Fehler: $($result.Message)"
            }
        })
    }
    
    if ($controls['BtnCreateLowLatencyPower']) {
        $controls['BtnCreateLowLatencyPower'].Add_Click({
            $controls['StatusText'].Text = "Erstelle Low Latency Plan..."
            $result = New-TGFPowerPlan -PresetName "TGF-LowLatency"
            if ($result.Success) {
                Set-TGFActivePowerPlan -GUID $result.GUID
                $controls['StatusText'].Text = "Low Latency Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show("Power Plan '$($result.Name)' wurde erstellt und aktiviert!", "Power Plan", "OK", "Information")
            } else {
                $controls['StatusText'].Text = "Fehler: $($result.Message)"
            }
        })
    }
    
    if ($controls['BtnCreateBalancedPower']) {
        $controls['BtnCreateBalancedPower'].Add_Click({
            $controls['StatusText'].Text = "Erstelle Balanced Gaming Plan..."
            $result = New-TGFPowerPlan -PresetName "TGF-Balanced"
            if ($result.Success) {
                Set-TGFActivePowerPlan -GUID $result.GUID
                $controls['StatusText'].Text = "Balanced Gaming Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show("Power Plan '$($result.Name)' wurde erstellt und aktiviert!", "Power Plan", "OK", "Information")
            } else {
                $controls['StatusText'].Text = "Fehler: $($result.Message)"
            }
        })
    }
    
    if ($controls['BtnCreateStreamingPower']) {
        $controls['BtnCreateStreamingPower'].Add_Click({
            $controls['StatusText'].Text = "Erstelle Streaming Plan..."
            $result = New-TGFPowerPlan -PresetName "TGF-Streaming"
            if ($result.Success) {
                Set-TGFActivePowerPlan -GUID $result.GUID
                $controls['StatusText'].Text = "Streaming Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show("Power Plan '$($result.Name)' wurde erstellt und aktiviert!", "Power Plan", "OK", "Information")
            } else {
                $controls['StatusText'].Text = "Fehler: $($result.Message)"
            }
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # ULTRA NIC TUNER HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    $script:PopulateNICStatus = {
        if ($controls['NICStatusList'] -and $controls['NICPropertyList']) {
            $controls['NICStatusList'].Items.Clear()
            $controls['NICPropertyList'].Items.Clear()
            
            $report = Get-TGFNICTuningReport
            
            foreach ($nic in $report) {
                # Status Card
                $card = New-Object System.Windows.Controls.Border
                $card.Background = $script:BrushConverter.ConvertFromString("#2a2a3e")
                $card.CornerRadius = New-Object System.Windows.CornerRadius(10)
                $card.Padding = New-Object System.Windows.Thickness(15)
                $card.Margin = New-Object System.Windows.Thickness(0,0,15,0)
                $card.MinWidth = 280
                
                $stack = New-Object System.Windows.Controls.StackPanel
                
                $header = New-Object System.Windows.Controls.StackPanel
                $header.Orientation = "Horizontal"
                $vendorIcon = New-Object System.Windows.Controls.TextBlock
                $vendorIcon.Text = switch ($nic.Vendor) { "Intel" { "🔵" } "Realtek" { "🔴" } "Killer" { "💀" } default { "🌐" } }
                $vendorIcon.FontSize = 24
                $vendorIcon.Margin = New-Object System.Windows.Thickness(0,0,10,0)
                $vendorText = New-Object System.Windows.Controls.TextBlock
                $vendorText.Text = $nic.Vendor
                $vendorText.FontWeight = "Bold"
                $vendorText.FontSize = 16
                $vendorText.Foreground = $script:BrushConverter.ConvertFromString("#e2e8f0")
                $vendorText.VerticalAlignment = "Center"
                $header.Children.Add($vendorIcon)
                $header.Children.Add($vendorText)
                
                $adapterName = New-Object System.Windows.Controls.TextBlock
                $adapterName.Text = $nic.Adapter
                $adapterName.Foreground = $script:BrushConverter.ConvertFromString("#94a3b8")
                $adapterName.Margin = New-Object System.Windows.Thickness(0,5,0,10)
                
                $speedText = New-Object System.Windows.Controls.TextBlock
                $speedText.Text = "Speed: $($nic.Speed)"
                $speedText.Foreground = $script:BrushConverter.ConvertFromString("#64748b")
                $speedText.FontSize = 11
                
                $scoreBar = New-Object System.Windows.Controls.ProgressBar
                $scoreBar.Value = $nic.ScorePercent
                $scoreBar.Maximum = 100
                $scoreBar.Height = 8
                $scoreBar.Margin = New-Object System.Windows.Thickness(0,10,0,5)
                $scoreBar.Foreground = if ($nic.ScorePercent -ge 80) { $script:BrushConverter.ConvertFromString("#22c55e") } elseif ($nic.ScorePercent -ge 50) { $script:BrushConverter.ConvertFromString("#eab308") } else { $script:BrushConverter.ConvertFromString("#ef4444") }
                
                $statusText = New-Object System.Windows.Controls.TextBlock
                $statusText.Text = "$($nic.Status) ($($nic.Score))"
                $statusText.FontWeight = "Bold"
                $statusText.HorizontalAlignment = "Center"
                $statusText.Foreground = $script:BrushConverter.ConvertFromString("#e2e8f0")
                
                $stack.Children.Add($header)
                $stack.Children.Add($adapterName)
                $stack.Children.Add($speedText)
                $stack.Children.Add($scoreBar)
                $stack.Children.Add($statusText)
                $card.Child = $stack
                $controls['NICStatusList'].Items.Add($card)
                
                # Issues in property list
                foreach ($issue in $nic.Issues) {
                    $issueBorder = New-Object System.Windows.Controls.Border
                    $issueBorder.Background = $script:BrushConverter.ConvertFromString("#3f3f46")
                    $issueBorder.CornerRadius = New-Object System.Windows.CornerRadius(4)
                    $issueBorder.Padding = New-Object System.Windows.Thickness(10,5,10,5)
                    $issueBorder.Margin = New-Object System.Windows.Thickness(0,0,0,3)
                    $issueText = New-Object System.Windows.Controls.TextBlock
                    $issueText.Text = "⚠️ $($nic.Adapter): $issue"
                    $issueText.Foreground = $script:BrushConverter.ConvertFromString("#fbbf24")
                    $issueBorder.Child = $issueText
                    $controls['NICPropertyList'].Items.Add($issueBorder)
                }
            }
        }
    }
    
    if ($controls['BtnNICAnalyze']) { $controls['BtnNICAnalyze'].Add_Click({ & $script:PopulateNICStatus }) }
    
    if ($controls['BtnNICTuneNormal']) {
        $controls['BtnNICTuneNormal'].Add_Click({
            $dryRun = $controls['ChkNICDryRun'].IsChecked
            $controls['StatusText'].Text = "Führe Standard NIC Tuning durch..."
            $results = Invoke-TGFUltraNICTuning -DryRun:$dryRun
            $totalChanges = ($results | ForEach-Object { $_.Changes.Count } | Measure-Object -Sum).Sum
            $controls['StatusText'].Text = if ($dryRun) { "[DRY-RUN] $totalChanges Änderungen würden vorgenommen" } else { "$totalChanges NIC-Optimierungen angewendet" }
            & $script:PopulateNICStatus
        })
    }
    
    if ($controls['BtnNICTuneAggressive']) {
        $controls['BtnNICTuneAggressive'].Add_Click({
            $result = [System.Windows.MessageBox]::Show("Ultra Instinct NIC Tuning anwenden?`n`nDies wendet aggressive Low-Latency Einstellungen an:`n• Alle Offloads deaktiviert`n• Nagle's Algorithm deaktiviert`n• RSS CPU Affinity optimiert`n• QoS deaktiviert`n`nKann bei einigen NICs Probleme verursachen.", "Ultra Instinct Tuning", "YesNo", "Warning")
            if ($result -eq "Yes") {
                $dryRun = $controls['ChkNICDryRun'].IsChecked
                $controls['StatusText'].Text = "Führe Ultra Instinct NIC Tuning durch..."
                $results = Invoke-TGFUltraNICTuning -Aggressive -DryRun:$dryRun
                $totalChanges = ($results | ForEach-Object { $_.Changes.Count } | Measure-Object -Sum).Sum
                $controls['StatusText'].Text = if ($dryRun) { "[DRY-RUN] $totalChanges aggressive Änderungen" } else { "🔥 Ultra Instinct: $totalChanges Optimierungen!" }
                & $script:PopulateNICStatus
                if (-not $dryRun) {
                    [System.Windows.MessageBox]::Show("Ultra Instinct NIC Tuning abgeschlossen!`n`n$totalChanges Optimierungen angewendet.`n`nFür volle Wirkung: Netzwerkadapter neu starten oder PC rebooten.", "Ultra Instinct", "OK", "Information")
                }
            }
        })
    }
    
    if ($controls['BtnNICReport']) {
        $controls['BtnNICReport'].Add_Click({
            $report = Get-TGFNICTuningReport
            $reportText = "=== TGF Ultra NIC Tuning Report ===`n`n"
            foreach ($nic in $report) {
                $reportText += "Adapter: $($nic.Adapter)`n"
                $reportText += "Vendor: $($nic.Vendor)`n"
                $reportText += "Speed: $($nic.Speed)`n"
                $reportText += "Score: $($nic.Score) - $($nic.Status)`n"
                if ($nic.Issues.Count -gt 0) {
                    $reportText += "Issues:`n"
                    foreach ($issue in $nic.Issues) { $reportText += "  - $issue`n" }
                }
                $reportText += "`n"
            }
            $reportPath = Join-Path $env:TEMP "TGF_NIC_Report_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
            $reportText | Set-Content -Path $reportPath -Encoding UTF8
            Start-Process notepad.exe $reportPath
            $controls['StatusText'].Text = "NIC Report erstellt: $reportPath"
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # HARDCORE TAB EVENT HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    if ($controls['BtnScanTopology']) {
        $controls['BtnScanTopology'].Add_Click({
            try {
                $controls['StatusText'].Text = "Scanning CPU Topology..."
                $topology = Get-TGFCPUTopology
                
                $controls['TopologyCPUName'].Text = "CPU: $($topology.Name)"
                $controls['TopologyVendor'].Text = "Vendor: $($topology.Vendor)"
                $controls['TopologyCores'].Text = "Cores: $($topology.PhysicalCores)"
                $controls['TopologyThreads'].Text = "Threads: $($topology.LogicalProcessors)"
                $controls['TopologyCCDs'].Text = "CCDs: $(if ($topology.CCDs.Count -gt 0) { $topology.CCDs.Count } else { 'N/A' })"
                $controls['TopologyHybrid'].Text = "Hybrid (P/E): $(if ($topology.IsHybrid) { 'Yes (P:' + $topology.PCores.Count + ' E:' + $topology.ECores.Count + ')' } else { 'No' })"
                
                $recommendations = Get-TGFInterruptAffinityRecommendation
                $controls['AffinityStrategy'].Text = "Strategy: $($recommendations.Strategy)"
                $controls['AffinityUSB'].Text = "🖱️ USB/Mouse: $($recommendations.USB_Mouse.Mask)"
                $controls['AffinityGPU'].Text = "🎮 GPU: $($recommendations.GPU.Mask)"
                $controls['AffinityNVMe'].Text = "💾 NVMe: $($recommendations.NVMe.Mask)"
                $controls['AffinityNetwork'].Text = "🌐 Network: $($recommendations.Network.Mask)"
                
                $controls['StatusText'].Text = "CPU Topology scan complete"
            } catch {
                $controls['StatusText'].Text = "Error scanning topology: $_"
            }
        })
    }
    
    if ($controls['BtnGenerateHardcoreReport']) {
        $controls['BtnGenerateHardcoreReport'].Add_Click({
            try {
                $controls['StatusText'].Text = "Generating Hardcore Report..."
                $report = Get-TGFHardcoreReport
                
                $reportText = "═══════════════════════════════════════════════════════════════`n"
                $reportText += "  TGF HARDCORE OPTIMIZATION REPORT`n"
                $reportText += "  Generated: $($report.Timestamp)`n"
                $reportText += "═══════════════════════════════════════════════════════════════`n`n"
                
                $reportText += "▶ CPU TOPOLOGY`n"
                $reportText += "  Name: $($report.CPUTopology.Name)`n"
                $reportText += "  Vendor: $($report.CPUTopology.Vendor)`n"
                $reportText += "  Cores: $($report.CPUTopology.PhysicalCores) | Threads: $($report.CPUTopology.LogicalProcessors)`n"
                $reportText += "  Threadripper/HEDT: $($report.CPUTopology.IsThreadripper)`n"
                $reportText += "  Hybrid (P/E): $($report.CPUTopology.IsHybrid)`n"
                if ($report.CPUTopology.CCDs.Count -gt 0) {
                    $reportText += "  CCDs: $($report.CPUTopology.CCDs.Count)`n"
                    foreach ($ccd in $report.CPUTopology.CCDs) {
                        $reportText += "    CCD$($ccd.Index): Cores $($ccd.StartCore)-$($ccd.EndCore)`n"
                    }
                }
                $reportText += "`n"
                
                $reportText += "▶ AFFINITY STRATEGY`n"
                $reportText += "  Strategy: $($report.AffinityRecommendations.Strategy)`n"
                $reportText += "  $($report.AffinityRecommendations.Description)`n`n"
                $reportText += "  USB/Mouse: $($report.AffinityRecommendations.USB_Mouse.Mask)`n"
                $reportText += "    → $($report.AffinityRecommendations.USB_Mouse.Reason)`n"
                $reportText += "  GPU: $($report.AffinityRecommendations.GPU.Mask)`n"
                $reportText += "    → $($report.AffinityRecommendations.GPU.Reason)`n"
                $reportText += "  NVMe: $($report.AffinityRecommendations.NVMe.Mask)`n"
                $reportText += "    → $($report.AffinityRecommendations.NVMe.Reason)`n"
                $reportText += "  Network: $($report.AffinityRecommendations.Network.Mask)`n"
                $reportText += "    → $($report.AffinityRecommendations.Network.Reason)`n`n"
                
                $reportText += "▶ CURRENT SETTINGS`n"
                $reportText += "  Win32PrioritySeparation: $($report.CurrentSettings.Win32PrioritySeparation)`n"
                $reportText += "  ThreadDpcEnable: $($report.CurrentSettings.ThreadDpcEnable)`n"
                $reportText += "  DisablePagingExecutive: $($report.CurrentSettings.DisablePagingExecutive)`n"
                $reportText += "  MemoryCompression: $($report.CurrentSettings.MemoryCompression)`n`n"
                
                $reportText += "▶ RECOMMENDATIONS`n"
                foreach ($rec in $report.Recommendations) {
                    $reportText += "  • $rec`n"
                }
                
                $controls['HardcoreReportText'].Text = $reportText
                $controls['StatusText'].Text = "Hardcore Report generated"
            } catch {
                $controls['StatusText'].Text = "Error generating report: $_"
                $controls['HardcoreReportText'].Text = "Error: $_"
            }
        })
    }
    
    if ($controls['BtnExportHardcoreReport']) {
        $controls['BtnExportHardcoreReport'].Add_Click({
            $reportPath = Join-Path $env:TEMP "TGF_Hardcore_Report_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
            $controls['HardcoreReportText'].Text | Set-Content -Path $reportPath -Encoding UTF8
            Start-Process notepad.exe $reportPath
            $controls['StatusText'].Text = "Report exported: $reportPath"
        })
    }
    
    if ($controls['BtnApplyAllHardcore']) {
        $controls['BtnApplyAllHardcore'].Add_Click({
            # Get all hardcore tweaks from catalog
            $hardcoreTweaks = @()
            try {
                $catalog = Get-TGFTweakCatalog
                $hardcoreTweaks = @($catalog | Where-Object { $_.Category -match "hardcore" })
            } catch { 
                Write-Warning "Failed to load hardcore tweaks: $_"
            }
            
            # Build detailed tweak list
            $isDE = $script:Settings.language -eq "de"
            $tweakList = ""
            $kernelCount = 0
            $securityCount = 0
            
            foreach ($tweak in $hardcoreTweaks) {
                $name = if ($isDE -and $tweak.nameDE) { $tweak.nameDE } else { $tweak.name }
                $risk = $tweak.risk
                $riskIcon = switch ($risk) { "Fast" { "🟢" } "Medium" { "🟡" } "Slow" { "🔴" } default { "⚪" } }
                $tweakList += "$riskIcon $name`n"
                if ($tweak.category -eq "hardcore_kernel") { $kernelCount++ } else { $securityCount++ }
            }
            
            $warningTitle = if ($isDE) { "☢️ HARDCORE MODUS - WARNUNG!" } else { "☢️ HARDCORE MODE - WARNING!" }
            $warningMsg = if ($isDE) {
                "⚠️ ACHTUNG: GEFÄHRLICHE OPERATION! ⚠️`n`n" +
                "Dies wird $($hardcoreTweaks.Count) HARDCORE-TWEAKS anwenden:`n" +
                "• $kernelCount Kernel-Optimierungen`n" +
                "• $securityCount Sicherheits-/BCD-Änderungen`n`n" +
                "═══════════════════════════════════`n" +
                "ENTHALTENE TWEAKS:`n" +
                "═══════════════════════════════════`n" +
                "$tweakList`n" +
                "═══════════════════════════════════`n`n" +
                "⚠️ RISIKEN:`n" +
                "• System kann instabil werden`n" +
                "• Spectre/Meltdown Schutz wird DEAKTIVIERT`n" +
                "• VBS/HVCI wird DEAKTIVIERT`n" +
                "• Einige Tweaks können Boot-Probleme verursachen`n" +
                "• NUR für isolierte Gaming-Systeme empfohlen`n`n" +
                "✅ VORAUSSETZUNGEN:`n" +
                "• Vollständiges System-Backup erstellt`n" +
                "• Wiederherstellungspunkt vorhanden`n" +
                "• BIOS-Zugang für Notfall verfügbar`n`n" +
                "Bist du ABSOLUT SICHER?"
            } else {
                "⚠️ WARNING: DANGEROUS OPERATION! ⚠️`n`n" +
                "This will apply $($hardcoreTweaks.Count) HARDCORE TWEAKS:`n" +
                "• $kernelCount Kernel optimizations`n" +
                "• $securityCount Security/BCD modifications`n`n" +
                "═══════════════════════════════════`n" +
                "INCLUDED TWEAKS:`n" +
                "═══════════════════════════════════`n" +
                "$tweakList`n" +
                "═══════════════════════════════════`n`n" +
                "⚠️ RISKS:`n" +
                "• System may become unstable`n" +
                "• Spectre/Meltdown protection DISABLED`n" +
                "• VBS/HVCI will be DISABLED`n" +
                "• Some tweaks may cause boot issues`n" +
                "• ONLY recommended for isolated gaming systems`n`n" +
                "✅ PREREQUISITES:`n" +
                "• Full system backup created`n" +
                "• Restore point available`n" +
                "• BIOS access for emergency available`n`n" +
                "Are you ABSOLUTELY SURE?"
            }
            
            $result = [System.Windows.MessageBox]::Show($warningMsg, $warningTitle, [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
            
            if ($result -eq [System.Windows.MessageBoxResult]::Yes) {
                # Second confirmation
                $confirm2 = if ($isDE) {
                    "LETZTE WARNUNG!`n`nDiese Änderungen können NICHT automatisch rückgängig gemacht werden!`n`nTippe 'HARDCORE' ein um fortzufahren:"
                } else {
                    "FINAL WARNING!`n`nThese changes CANNOT be automatically undone!`n`nType 'HARDCORE' to proceed:"
                }
                
                # Use InputBox workaround
                Add-Type -AssemblyName Microsoft.VisualBasic
                $confirmInput = [Microsoft.VisualBasic.Interaction]::InputBox($confirm2, $warningTitle, "")
                
                if ($confirmInput -eq "HARDCORE") {
                    $controls['StatusText'].Text = if ($isDE) { "Wende Hardcore-Tweaks an..." } else { "Applying hardcore tweaks..." }
                    $applied = 0
                    $failed = 0
                    
                    foreach ($tweak in $hardcoreTweaks) {
                        try {
                            $script:TweakEngine.ApplyTweak($tweak.Id)
                            $applied++
                        } catch { 
                            $failed++
                        }
                    }
                    
                    $doneMsg = if ($isDE) {
                        "$applied Hardcore-Tweaks angewendet.`n$failed fehlgeschlagen.`n`nBitte NEUSTARTEN für Änderungen!"
                    } else {
                        "$applied hardcore tweaks applied.`n$failed failed.`n`nPlease REBOOT for changes to take effect!"
                    }
                    $controls['StatusText'].Text = if ($isDE) { "$applied Tweaks angewendet. NEUSTART ERFORDERLICH!" } else { "$applied tweaks applied. REBOOT REQUIRED!" }
                    [System.Windows.MessageBox]::Show($doneMsg, "Complete", "OK", "Information")
                } else {
                    $controls['StatusText'].Text = if ($isDE) { "Hardcore-Modus abgebrochen." } else { "Hardcore mode cancelled."  }
                }
            }
        })
    }
    
    if ($controls['BtnApplyAffinity']) {
        $controls['BtnApplyAffinity'].Add_Click({
            $controls['StatusText'].Text = "Affinity application requires manual device selection - see report for masks"
            [System.Windows.MessageBox]::Show("Interrupt affinity masks have been calculated.`n`nTo apply them:`n1. Open Device Manager`n2. Find your GPU/NVMe/USB device`n3. Use the masks shown in the topology panel`n`nAutomatic application requires elevated privileges and device enumeration.", "Affinity Info", "OK", "Information")
        })
    }
    
    if ($controls['BtnDPCLatencyCheck']) {
        $controls['BtnDPCLatencyCheck'].Add_Click({
            $controls['StatusText'].Text = "Running DPC Latency Test (10 samples)..."
            $controls['DPCLatencyRating'].Text = "Rating: Testing..."
            
            $Window.Dispatcher.BeginInvoke([Action]{
                try {
                    $result = Get-TGFDPCLatencyCheck -SampleCount 10 -IntervalMs 100
                    
                    $ratingColor = switch -Regex ($result.Rating) {
                        "Excellent" { "#22c55e" }
                        "Good" { "#84cc16" }
                        "Acceptable" { "#facc15" }
                        default { "#ef4444" }
                    }
                    
                    $controls['DPCLatencyRating'].Text = "Rating: $($result.Rating)"
                    $controls['DPCLatencyRating'].Foreground = $script:BrushConverter.ConvertFromString($ratingColor)
                    $controls['DPCLatencyAvg'].Text = "Average: $($result.Average) µs"
                    $controls['DPCLatencyMax'].Text = "Maximum: $($result.Maximum) µs"
                    $controls['DPCInterrupts'].Text = "Interrupts/s: $($result.InterruptsPerSec)"
                    
                    if ($result.Issues.Count -gt 0) {
                        $controls['StatusText'].Text = "DPC Test: $($result.Issues -join '; ')"
                    } else {
                        $controls['StatusText'].Text = "DPC Latency Test complete - $($result.Rating)"
                    }
                } catch {
                    $controls['StatusText'].Text = "DPC Test Error: $_"
                }
            }, [System.Windows.Threading.DispatcherPriority]::Background)
        })
    }
    
    if ($controls['BtnScanMSIX']) {
        $controls['BtnScanMSIX'].Add_Click({
            $controls['StatusText'].Text = "Scanning PCI devices for MSI-X status..."
            
            $Window.Dispatcher.BeginInvoke([Action]{
                try {
                    $devices = Get-TGFMSIXStatus
                    $critical = $devices | Where-Object { $_.Type -in @("GPU", "Storage", "Network", "USB") }
                    
                    $reportText = "═══════════════════════════════════════════════════════════════`n"
                    $reportText += "  MSI-X DEVICE SCAN RESULTS`n"
                    $reportText += "═══════════════════════════════════════════════════════════════`n`n"
                    
                    foreach ($type in @("GPU", "Storage", "Network", "USB", "Audio")) {
                        $typeDevices = $devices | Where-Object { $_.Type -eq $type }
                        if ($typeDevices) {
                            $reportText += "▶ $type DEVICES`n"
                            foreach ($dev in $typeDevices) {
                                $msiStatus = if ($dev.MSIEnabled) { "[MSI ON]" } else { "[MSI OFF]" }
                                $reportText += "  $msiStatus $($dev.Name)`n"
                                $reportText += "    Affinity: $($dev.AffinityPolicy) | Mask: $($dev.AffinityMask)`n"
                            }
                            $reportText += "`n"
                        }
                    }
                    
                    $msiOff = @($critical | Where-Object { -not $_.MSIEnabled }).Count
                    if ($msiOff -gt 0) {
                        $reportText += "⚠️ WARNING: $msiOff critical devices have MSI disabled!`n"
                        $reportText += "   Click 'Enable MSI for All' to optimize.`n"
                    }
                    
                    $controls['HardcoreReportText'].Text = $reportText
                    $controls['StatusText'].Text = "MSI-X Scan complete - $(@($devices).Count) devices found, $msiOff need optimization"
                } catch {
                    $controls['StatusText'].Text = "MSI-X Scan Error: $_"
                }
            }, [System.Windows.Threading.DispatcherPriority]::Background)
        })
    }
    
    if ($controls['BtnEnableAllMSI']) {
        $controls['BtnEnableAllMSI'].Add_Click({
            $result = [System.Windows.MessageBox]::Show(
                "This will enable MSI (Message Signaled Interrupts) for all compatible PCI devices.`n`nMSI reduces latency by allowing devices to send interrupts directly to the CPU.`n`nA REBOOT will be required.`n`nProceed?",
                "Enable MSI for All Devices",
                [System.Windows.MessageBoxButton]::YesNo,
                [System.Windows.MessageBoxImage]::Question
            )
            
            if ($result -eq [System.Windows.MessageBoxResult]::Yes) {
                $controls['StatusText'].Text = "Enabling MSI for all devices..."
                
                try {
                    $devices = Get-TGFMSIXStatus | Where-Object { $_.Type -in @("GPU", "Storage", "Network", "USB") -and -not $_.MSIEnabled }
                    $enabled = 0
                    
                    foreach ($dev in $devices) {
                        $res = Set-TGFDeviceMSI -DeviceID $dev.DeviceID -Enable $true
                        if ($res.Success) { $enabled++ }
                    }
                    
                    $controls['StatusText'].Text = "MSI enabled for $enabled devices. REBOOT REQUIRED!"
                    [System.Windows.MessageBox]::Show("MSI enabled for $enabled devices.`n`nPlease REBOOT your system for changes to take effect.", "MSI Configuration Complete", "OK", "Information")
                } catch {
                    $controls['StatusText'].Text = "MSI Enable Error: $_"
                }
            }
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # PROFILE MANAGER EVENT HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    # Helper function to refresh custom profiles list
    $script:RefreshCustomProfiles = {
        try {
            $customProfiles = Get-TGFCustomProfiles
            if ($controls['CustomProfilesList']) {
                $controls['CustomProfilesList'].ItemsSource = $customProfiles
            }
            
            # Update active profile text
            $activeProfile = Get-TGFActiveProfile
            if ($activeProfile -and $controls['ActiveProfileText']) {
                $controls['ActiveProfileText'].Text = "Aktives Profil: $($activeProfile.name) ($($activeProfile.tweaks.Count) Tweaks)"
            }
        } catch { }
    }
    
    if ($controls['BtnExportCurrentProfile']) {
        $controls['BtnExportCurrentProfile'].Add_Click({
            $isDE = $script:Settings.language -eq "de"
            $title = if ($isDE) { "📤 Profil exportieren" } else { "📤 Export Profile" }
            $prompt = if ($isDE) { "Gib einen Namen für das Profil ein:" } else { "Enter a name for the profile:" }
            
            Add-Type -AssemblyName Microsoft.VisualBasic
            $name = [Microsoft.VisualBasic.Interaction]::InputBox($prompt, $title, "Mein Profil $(Get-Date -Format 'yyyy-MM-dd')")
            
            if ($name) {
                $controls['StatusText'].Text = if ($isDE) { "Exportiere Profil..." } else { "Exporting profile..." }
                
                try {
                    $result = Export-TGFProfile -Name $name -IncludeBenchmark
                    
                    if ($result.Success) {
                        $controls['StatusText'].Text = if ($isDE) { "Profil exportiert: $($result.TweakCount) Tweaks" } else { "Profile exported: $($result.TweakCount) tweaks" }
                        [System.Windows.MessageBox]::Show(
                            $(if ($isDE) { "Profil erfolgreich exportiert!`n`nName: $name`nTweaks: $($result.TweakCount)`nPfad: $($result.Path)" } else { "Profile exported successfully!`n`nName: $name`nTweaks: $($result.TweakCount)`nPath: $($result.Path)" }),
                            $title, "OK", "Information"
                        )
                        & $script:RefreshCustomProfiles
                    } else {
                        $controls['StatusText'].Text = if ($isDE) { "Export fehlgeschlagen: $($result.Error)" } else { "Export failed: $($result.Error)" }
                    }
                } catch {
                    $controls['StatusText'].Text = if ($isDE) { "Export Fehler: $_" } else { "Export error: $_" }
                }
            }
        })
    }
    
    if ($controls['BtnImportProfile']) {
        $controls['BtnImportProfile'].Add_Click({
            $isDE = $script:Settings.language -eq "de"
            
            $openDialog = New-Object Microsoft.Win32.OpenFileDialog
            $openDialog.Filter = "JSON Profile (*.json)|*.json|All Files (*.*)|*.*"
            $openDialog.Title = if ($isDE) { "Profil importieren" } else { "Import Profile" }
            
            if ($openDialog.ShowDialog()) {
                $controls['StatusText'].Text = if ($isDE) { "Importiere Profil..." } else { "Importing profile..." }
                
                try {
                    $result = Import-TGFProfile -Path $openDialog.FileName
                    
                    if ($result.Success) {
                        $applyNow = [System.Windows.MessageBox]::Show(
                            $(if ($isDE) { "Profil importiert: $($result.Profile.name)`n$($result.TweakCount) Tweaks`n`nJetzt anwenden?" } else { "Profile imported: $($result.Profile.name)`n$($result.TweakCount) tweaks`n`nApply now?" }),
                            $(if ($isDE) { "Profil importiert" } else { "Profile Imported" }),
                            [System.Windows.MessageBoxButton]::YesNo,
                            [System.Windows.MessageBoxImage]::Question
                        )
                        
                        if ($applyNow -eq [System.Windows.MessageBoxResult]::Yes) {
                            $applyResult = Invoke-TGFProfileFromData -ProfileData $result.Profile
                            $controls['StatusText'].Text = if ($isDE) { "$($applyResult.SuccessCount) Tweaks angewendet" } else { "$($applyResult.SuccessCount) tweaks applied" }
                        } else {
                            $controls['StatusText'].Text = if ($isDE) { "Profil importiert (nicht angewendet)" } else { "Profile imported (not applied)" }
                        }
                        
                        & $script:RefreshCustomProfiles
                    } else {
                        $controls['StatusText'].Text = if ($isDE) { "Import fehlgeschlagen: $($result.Error)" } else { "Import failed: $($result.Error)" }
                    }
                } catch {
                    $controls['StatusText'].Text = if ($isDE) { "Import Fehler: $_" } else { "Import error: $_" }
                }
            }
        })
    }
    
    if ($controls['BtnCreateNewProfile']) {
        $controls['BtnCreateNewProfile'].Add_Click({
            $isDE = $script:Settings.language -eq "de"
            $msg = if ($isDE) {
                "Um ein neues Profil zu erstellen:`n`n1. Gehe zum Tweaks Tab`n2. Wähle die gewünschten Tweaks aus`n3. Wende sie an`n4. Komme hierher zurück und klicke 'Aktuelles exportieren'"
            } else {
                "To create a new profile:`n`n1. Go to Tweaks tab`n2. Select desired tweaks`n3. Apply them`n4. Come back here and click 'Export current'"
            }
            [System.Windows.MessageBox]::Show($msg, $(if ($isDE) { "Neues Profil erstellen" } else { "Create New Profile" }), "OK", "Information")
        })
    }
    
    if ($controls['BtnRefreshCustomProfiles']) {
        $controls['BtnRefreshCustomProfiles'].Add_Click({
            & $script:RefreshCustomProfiles
            $controls['StatusText'].Text = "Profile aktualisiert"
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # EASTER EGG: Konami Code Detection
    # ═══════════════════════════════════════════════════════════════════════════════
    
    $script:KonamiSequence = @()
    $script:KonamiCode = @("Up", "Up", "Down", "Down", "Left", "Right", "Left", "Right", "B", "A")
    
    $Window.Add_KeyDown({
        param($senderObj, $e)
        try {
            $key = $e.Key.ToString()
            $script:KonamiSequence += $key
            if ($script:KonamiSequence -and $script:KonamiSequence.Count -gt 10) { 
                $script:KonamiSequence = @($script:KonamiSequence | Select-Object -Last 10)
            }
            
            $match = $true
            if ($script:KonamiSequence -and $script:KonamiCode) {
                for ($i = 0; $i -lt [Math]::Min($script:KonamiSequence.Count, $script:KonamiCode.Count); $i++) {
                    if ($script:KonamiSequence[$i] -ne $script:KonamiCode[$i]) { $match = $false; break }
                }
                
                if ($match -and $script:KonamiSequence.Count -eq 10) {
                    $result = Invoke-TGFKonamiCode
                    if ($result -and $result.Triggered) {
                        $script:Settings.showExperimental = $true
                        [System.Windows.MessageBox]::Show($result.Art, "[G] GOD MODE UNLOCKED [G]", "OK", "None")
                        $controls['StatusText'].Text = "[G] GOD MODE ACTIVATED - Experimental Tweaks enabled!"
                    }
                    $script:KonamiSequence = @()
                }
            }
        } catch { }
    })
    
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