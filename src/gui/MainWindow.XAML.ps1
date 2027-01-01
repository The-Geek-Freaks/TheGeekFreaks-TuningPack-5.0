#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0.2 - XAML Definition
.DESCRIPTION
    WPF XAML markup for main window. Loaded by MainWindow.ps1.
.NOTES
    This file contains only the XAML string definition.
#>

# XAML Definition for Modern 2026 UI - Dynamic Theme
# Theme colors are injected from MainWindow.ps1 via $script:theme
$XAML = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="TheGeekFreaks Tuning Pack 5.0.2"
        Height="850" Width="1280"
        MinHeight="700" MinWidth="1000"
        WindowStartupLocation="CenterScreen"
        Background="$($script:theme.PrimaryBg)"
        FontFamily="Segoe UI"
        AllowsTransparency="False">
    
    <Window.Resources>
        <!-- Dynamic Theme Colors -->
        <SolidColorBrush x:Key="PrimaryBg" Color="$($script:theme.PrimaryBg)"/>
        <SolidColorBrush x:Key="SecondaryBg" Color="$($script:theme.SecondaryBg)"/>
        <SolidColorBrush x:Key="CardBg" Color="$($script:theme.CardBg)"/>
        <SolidColorBrush x:Key="AccentColor" Color="$($script:theme.AccentColor)"/>
        <SolidColorBrush x:Key="AccentHover" Color="#BDA8FF"/>
        <SolidColorBrush x:Key="HighlightColor" Color="#3559D8"/>
        <SolidColorBrush x:Key="TextPrimary" Color="$($script:theme.TextPrimary)"/>
        <SolidColorBrush x:Key="TextSecondary" Color="$($script:theme.TextSecondary)"/>
        <SolidColorBrush x:Key="TextMuted" Color="$($script:theme.TextMuted)"/>
        <SolidColorBrush x:Key="BorderColor" Color="$($script:theme.BorderColor)"/>
        <SolidColorBrush x:Key="SafeColor" Color="$(if ($script:Settings.theme -eq 'dark') {'#66CEF8'} else {'#075985'})"/>
        <SolidColorBrush x:Key="FastColor" Color="#eab308"/>
        <SolidColorBrush x:Key="ExperimentalColor" Color="#ef4444"/>
        
        <!-- Default buttons retain explicitly selected semantic backgrounds. -->
        <Style TargetType="Button">
            <Setter Property="Background" Value="$($script:theme.AccentColor)"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderBrush" Value="Transparent"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="16,10"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="Medium"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="border" CornerRadius="8" Padding="{TemplateBinding Padding}"
                                Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="True"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="border" Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/></Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="border" Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/><Setter TargetName="border" Property="BorderThickness" Value="2"/></Trigger>
                            <Trigger Property="IsPressed" Value="True"><Setter TargetName="border" Property="Opacity" Value="0.72"/></Trigger>
                            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="border" Property="Opacity" Value="0.45"/></Trigger>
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
                        <Border x:Name="Border" Background="Transparent" BorderBrush="Transparent" BorderThickness="1" CornerRadius="8" Padding="{TemplateBinding Padding}" Margin="2,0">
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
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="Border" Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/>
                                <Setter TargetName="Border" Property="BorderThickness" Value="2"/>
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
                        <Border x:Name="FocusSurface" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}" 
                                BorderThickness="{TemplateBinding BorderThickness}" 
                                CornerRadius="8"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="True"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="FocusSurface" Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/>
                                <Setter TargetName="FocusSurface" Property="BorderThickness" Value="2"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True"><Setter Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/></Trigger>
                <Trigger Property="IsKeyboardFocused" Value="True"><Setter Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/><Setter Property="BorderThickness" Value="2"/></Trigger>
                <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.45"/></Trigger>
            </Style.Triggers>
        </Style>
        
        <!-- Accent Button Style -->
        <Style x:Key="AccentButton" TargetType="Button">
            <Setter Property="Background" Value="#6836F8"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="15,10"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="FocusSurface" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                                CornerRadius="8"
                                Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="True"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="FocusSurface" Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/>
                                <Setter TargetName="FocusSurface" Property="BorderThickness" Value="2"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="#7D58F9"/>
                </Trigger>
                <Trigger Property="IsKeyboardFocused" Value="True"><Setter Property="BorderBrush" Value="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})"/><Setter Property="BorderThickness" Value="2"/></Trigger>
                <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.45"/></Trigger>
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
                                                <Setter TargetName="Border" Property="BorderBrush" Value="#6836F8"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="ContentSite" IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" 
                                Margin="10,8,30,8" VerticalAlignment="Center" HorizontalAlignment="Left"/>
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False" PopupAnimation="Slide">
                                <Border Background="$($script:theme.SecondaryBg)" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1" CornerRadius="8" Margin="0,2,0,0" MinWidth="{TemplateBinding ActualWidth}">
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
            <Setter Property="Foreground" Value="$($script:theme.TextPrimary)"/>
            <Setter Property="Padding" Value="10,8"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="$($script:theme.BorderColor)"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#6836F8"/><Setter Property="Foreground" Value="White"/>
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
                                <Setter TargetName="Background" Property="Background" Value="#6836F8"/>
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
                                        <Border Background="$($script:theme.SecondaryBg)" CornerRadius="4" Margin="2">
                                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                                <Track.Thumb>
                                                    <Thumb Background="#9C7BD5">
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
                            <DropShadowEffect Color="#6836F8" BlurRadius="20" Opacity="0.5" ShadowDepth="0"/>
                        </Ellipse.Effect>
                    </Ellipse>
                    <StackPanel VerticalAlignment="Center">
                        <TextBlock Text="THEGEEKFREAKS" FontSize="11" FontWeight="Bold" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})"/>
                        <TextBlock Text="TUNING PACK 5.0.2" FontSize="22" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)" Margin="0,-2,0,0"/>
                    </StackPanel>
                    <Border CornerRadius="6" Padding="10,5" Margin="20,0,0,0" VerticalAlignment="Center">
                        <Border.Background>
                            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                <GradientStop Color="#6836F8" Offset="0"/>
                                <GradientStop Color="#3559D8" Offset="1"/>
                            </LinearGradientBrush>
                        </Border.Background>
                        <TextBlock x:Name="ModeLabel" Text="PROFI MODUS" FontSize="10" FontWeight="Bold" Foreground="White"/>
                    </Border>
                </StackPanel>
                
                <!-- Right Controls -->
                <StackPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Center" VerticalAlignment="Center">
                    <Button x:Name="BtnCrumbHome" Content="TGF" FontWeight="SemiBold" Padding="8,4" Background="Transparent" BorderThickness="0" Foreground="$($script:theme.TextPrimary)"/>
                    <TextBlock x:Name="LocationPath" Foreground="$($script:theme.TextSecondary)" TextTrimming="CharacterEllipsis" MaxWidth="300" VerticalAlignment="Center"/>
                </StackPanel>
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
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>
                        <StackPanel Grid.Row="0" HorizontalAlignment="Right" VerticalAlignment="Top" Orientation="Horizontal" Margin="0,0,6,0" Panel.ZIndex="2">
                            <Button x:Name="BtnDashboardHistory" Content="Journal" Padding="10,6" Margin="0,0,6,0"/>
                            <Button x:Name="BtnDashboardStats" Content="Community" Padding="10,6" Margin="0,0,6,0"/>
                            <Button x:Name="BtnDashboardAwards" Content="Auszeichnungen" Padding="10,6"/>
                            <Button x:Name="BtnDashboardShare" Content="Vergleich kopieren" Padding="10,6" Margin="6,0,0,0"/>
                            <Button x:Name="BtnDashboardTour" Content="Tour" Padding="12,6" Margin="6,0,0,0"/>
                        </StackPanel>
                        
                        <!-- System Info Cards -->
                        <UniformGrid Grid.Row="0" Columns="4" Margin="0,42,0,20">
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="💻 System" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysOS" Text="Windows 11" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="44" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="🔧 CPU" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysCPU" Text="Loading..." Foreground="$($script:theme.TextPrimary)" FontSize="14" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="44" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="🎮 GPU" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysGPU" Text="Loading..." Foreground="$($script:theme.TextPrimary)" FontSize="14" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="44" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Background="$($script:theme.SecondaryBg)" CornerRadius="12" Padding="20" Margin="6" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock Text="💾 RAM" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="SysRAM" Text="0 GB" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,5,0,0"/>
                                </StackPanel>
                            </Border>
                        </UniformGrid>
                        
                        <!-- 🥋 SMART OPTIMIZATION - Hero Button -->
                        <Border Grid.Row="1" CornerRadius="16" Padding="25" Margin="0,0,0,20" BorderBrush="#BDA8FF" BorderThickness="2">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                    <GradientStop Color="#6836F8" Offset="0"/>
                                    <GradientStop Color="#2959C4" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                
                                <StackPanel Grid.Column="0" VerticalAlignment="Center">
                                    <TextBlock x:Name="SmartOptTitle" Text="Automatische Optimierung" Foreground="White" FontSize="22" FontWeight="Bold"/>
                                    <TextBlock x:Name="SmartOptDesc" HorizontalAlignment="Left" Text="Prüft die installierte Software. Wendet Sanfter Boost an und aktiviert bei erkannten Spielen den Spielmodus." Foreground="#e0e0e0" FontSize="13" TextWrapping="Wrap" Margin="0,8,0,0" MaxWidth="600"/>
                                    <StackPanel Orientation="Horizontal" Margin="0,12,0,0">
                                        <Border Background="#1a1a2e" CornerRadius="8" Padding="12,6" Margin="0,0,10,0" BorderBrush="#40ffffff" BorderThickness="1">
                                            <TextBlock x:Name="SmartOptTag1" Text="Systemcheck" Foreground="White" FontSize="12" FontWeight="Bold"/>
                                        </Border>
                                        <Border Background="#1a1a2e" CornerRadius="8" Padding="12,6" Margin="0,0,10,0" BorderBrush="#40ffffff" BorderThickness="1">
                                            <TextBlock x:Name="SmartOptTag2" Text="Kompatibilitätsprüfung" Foreground="White" FontSize="12" FontWeight="Bold"/>
                                        </Border>
                                        <Border Background="#1a1a2e" CornerRadius="8" Padding="12,6" BorderBrush="#40ffffff" BorderThickness="1">
                                            <TextBlock x:Name="SmartOptTag3" Text="Registry-Sicherung" Foreground="White" FontSize="12" FontWeight="Bold"/>
                                        </Border>
                                    </StackPanel>
                                </StackPanel>
                                
                                <Button x:Name="BtnSmartOptimize" Grid.Column="1" Width="200" Height="75" Margin="20,0,0,0" FontSize="16" FontWeight="Bold" Cursor="Hand">
                                    <Button.Template>
                                        <ControlTemplate TargetType="Button">
                                            <Border x:Name="border" CornerRadius="14" BorderBrush="#60ffffff" BorderThickness="2">
                                                <Border.Background>
                                                    <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                                        <GradientStop Color="#ffffff" Offset="0"/>
                                                        <GradientStop Color="#f0f0f0" Offset="1"/>
                                                    </LinearGradientBrush>
                                                </Border.Background>
                                                <StackPanel HorizontalAlignment="Center" VerticalAlignment="Center">
                                                    <TextBlock Text="🚀" FontSize="32" HorizontalAlignment="Center" Margin="0,0,0,6" Foreground="#7c3aed"/>
                                                    <TextBlock x:Name="BtnSmartOptText" Text="Jetzt optimieren" Foreground="#7c3aed" FontWeight="Bold" FontSize="14" HorizontalAlignment="Center"/>
                                                </StackPanel>
                                                <Border.Effect>
                                                    <DropShadowEffect Color="#ffffff" BlurRadius="15" ShadowDepth="0" Opacity="0.6"/>
                                                </Border.Effect>
                                            </Border>
                                            <ControlTemplate.Triggers>
                                                <Trigger Property="IsMouseOver" Value="True">
                                                    <Setter TargetName="border" Property="Background">
                                                        <Setter.Value>
                                                            <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                                                <GradientStop Color="#ffffff" Offset="0"/>
                                                                <GradientStop Color="#e0e0e0" Offset="1"/>
                                                            </LinearGradientBrush>
                                                        </Setter.Value>
                                                    </Setter>
                                                </Trigger>
                                            </ControlTemplate.Triggers>
                                        </ControlTemplate>
                                    </Button.Template>
                                </Button>
                            </Grid>
                        </Border>
                        
                        <!-- Schnellzugriff -->
                        <Border Grid.Row="2" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,20" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel>
                                <TextBlock Text="⚡ Schnellzugriff" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,15"/>
                                <WrapPanel>
                                    <Button x:Name="BtnQuickGaming" Content="🎮 Gaming Boost" Margin="5" ToolTip="Schnelle Gaming-Optimierungen anwenden"/>
                                    <Button x:Name="BtnQuickPrivacy" Content="🔒 Privacy Fix" Margin="5" ToolTip="Datenschutz-Tweaks anwenden"/>
                                    <Button x:Name="BtnQuickDebloat" Content="🗑️ Debloat" Margin="5" ToolTip="App-Vorschläge und automatische Installationen begrenzen"/>
                                    <Button x:Name="BtnCreateBackup" Content="💾 Backup" Margin="5" ToolTip="Registry-Backup erstellen"/>
                                    <Button x:Name="BtnRestorePoint" Content="🔄 Wiederherstellungspunkt" Margin="5" ToolTip="Windows Wiederherstellungspunkt erstellen"/>
                                    <Button x:Name="BtnStartWizard" Content="🧙 Easy Wizard" Margin="5" Background="#6836F8"/>
                                    <Button x:Name="BtnCheckAppUpdate" Content="🔄 Update prüfen" Margin="5" Background="#1D4ED8" ToolTip="Auf neue Version prüfen"/>
                                </WrapPanel>
                            </StackPanel>
                        </Border>
                        
                        <!-- Before/After Comparison -->
                        <Border Grid.Row="3" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="0,0,0,20" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1" x:Name="ComparisonWidget" Visibility="Collapsed">
                            <StackPanel>
                                <TextBlock x:Name="CompareHeading" Text="📊 Leistungsvergleich" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,15"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    
                                    <Border Grid.Column="0" Background="#1e1e1e" CornerRadius="8" Padding="15">
                                        <StackPanel>
                                            <TextBlock x:Name="CompareBeforeLabel" Text="Vorher" Foreground="#BBBCC7" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                            <TextBlock x:Name="CompareBeforeScore" Text="---" Foreground="#9ca3af" FontSize="32" FontWeight="Bold" HorizontalAlignment="Center"/>
                                        </StackPanel>
                                    </Border>
                                    
                                    <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="20,0">
                                        <TextBlock Text="→" FontSize="32" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})" HorizontalAlignment="Center"/>
                                        <TextBlock x:Name="CompareImprovement" Text="---" Foreground="{StaticResource SafeColor}" FontWeight="Bold" FontSize="16" HorizontalAlignment="Center" Margin="0,5,0,0"/>
                                    </StackPanel>
                                    
                                    <Border Grid.Column="2" Background="#1e1e1e" CornerRadius="8" Padding="15">
                                        <StackPanel>
                                            <TextBlock x:Name="CompareAfterLabel" Text="Nachher" Foreground="{StaticResource SafeColor}" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,10"/>
                                            <TextBlock x:Name="CompareAfterScore" Text="---" Foreground="{StaticResource SafeColor}" FontSize="32" FontWeight="Bold" HorizontalAlignment="Center"/>
                                        </StackPanel>
                                    </Border>
                                </Grid>
                            </StackPanel>
                        </Border>
                        
                        <!-- Benchmark Status -->
                        <Border Grid.Row="4" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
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
                                                <TextBlock x:Name="DashBenchStatus" Text="Bereit" Foreground="{StaticResource SafeColor}" FontWeight="Bold"/>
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
                                    <TextBlock Text="Letzte Änderungen" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,0,10"/>
                                    <ListBox x:Name="RecentChangesList" Height="150" Background="Transparent">
                                        <ListBoxItem Foreground="{StaticResource SafeColor}">✓ Keine Änderungen</ListBoxItem>
                                    </ListBox>
                                </StackPanel>
                            </Grid>
                        </Border>
                    </Grid>
                </ScrollViewer>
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
                                <TextBox Grid.Column="1" x:Name="TweakSearch" Height="33" VerticalContentAlignment="Center" ToolTip="In der aktuellen Kategorie nach Name, ID oder Stichwort suchen" Text="" Padding="8"/>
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
                                <TextBlock x:Name="AvailableTweaksTitle" Text="Auswahl" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold"/>
                                <Border Background="#66CEF8" CornerRadius="3" Padding="5,2" Margin="10,0,5,0">
                                    <TextBlock Text="S" Foreground="Black" FontSize="10" FontWeight="Bold"/>
                                </Border>
                                <TextBlock x:Name="LblSafe" Text="Niedrig" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,10,0"/>
                                <Border Background="#facc15" CornerRadius="3" Padding="5,2">
                                    <TextBlock Text="F" Foreground="Black" FontSize="10" FontWeight="Bold"/>
                                </Border>
                                <TextBlock x:Name="LblFast" Text="Erhöht" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="5,0,10,0"/>
                                <Border Background="#ef4444" CornerRadius="3" Padding="5,2">
                                    <TextBlock Text="X" Foreground="$($script:theme.TextPrimary)" FontSize="10" FontWeight="Bold"/>
                                </Border>
                                <TextBlock x:Name="LblExperimental" Text="Experimentell" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="5,0,0,0"/>
                            </StackPanel>
                            
                            <ListBox x:Name="TweakList" Grid.Row="1" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
                                <ListBox.ItemContainerStyle>
                                    <Style TargetType="ListBoxItem">
                                        <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
                                        <Setter Property="Padding" Value="0"/>
                                        <Setter Property="Template">
                                            <Setter.Value>
                                                <ControlTemplate TargetType="ListBoxItem">
                                                    <ContentPresenter HorizontalAlignment="Stretch"/>
                                                </ControlTemplate>
                                            </Setter.Value>
                                        </Setter>
                                    </Style>
                                </ListBox.ItemContainerStyle>
                            </ListBox>
                            
                            <StackPanel Grid.Row="2" Margin="0,12,0,0">
                                <WrapPanel HorizontalAlignment="Right">
                                    <Button x:Name="BtnSelectAll" Content="Alle auswählen" Margin="5"/>
                                    <Button x:Name="BtnDeselectAll" Content="Alle abwählen" Margin="5"/>
                                    <Button x:Name="BtnCreateNewProfile" Content="Als Profil speichern" Margin="5" ToolTip="Aktuelle Auswahl speichern, ohne sie anzuwenden"/>
                                    <Button x:Name="BtnDryRun" Content="🔍 Testlauf" Margin="5"/>
                                    <Button x:Name="BtnApplySelected" Content="✓ Ausgewählte anwenden" Margin="5" Background="#166534"/>
                                </WrapPanel>
                                <WrapPanel HorizontalAlignment="Right">
                                    <Button x:Name="BtnRollbackAll" Content="↩️ Alle Tweaks zurücknehmen" Margin="5" Background="#B91C1C" Foreground="White" ToolTip="Alle angewendeten Tweaks nach Bestätigung zurücknehmen, soweit möglich"/>
                                </WrapPanel>
                            </StackPanel>
                        </Grid>
                    </Border>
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
                                        <TextBlock Text="🌱 Einsteigerprofile" Foreground="{StaticResource SafeColor}" FontSize="18" FontWeight="Bold" Margin="0,0,0,20"/>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Sanfter Boost" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Animationen und personalisierte Vorschläge reduzieren" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileSanft2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Gaming Light" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Spielmodus aktivieren, Mausbeschleunigung ausschalten" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileGaming2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Privacy Light" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Werbe-ID und Vorschläge begrenzen" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfilePrivacy2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15">
                                            <StackPanel>
                                                <TextBlock Text="🎵 Audio Production" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Hinweistöne und automatische Absenkung abschalten" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileAudio2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                                            <StackPanel>
                                                <TextBlock Text="Studio &amp; Monitore" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Trennt Taskleisten nach Bildschirm und virtuellem Desktop" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileStudio" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                                            <StackPanel>
                                                <TextBlock Text="Streaming &amp; Präsentation" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Blendet zuletzt verwendete Dateien, App-Abzeichen und Hinweistöne aus" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileStreaming" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                                            <StackPanel>
                                                <TextBlock Text="Dateien &amp; Medien" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Zeigt Dateiendungen, Dateitypsymbole, leere Kartenleser und Zusammenführungshinweise" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileFileStudio" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                                            <StackPanel>
                                                <TextBlock Text="Präzise Eingabe" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Stellt die Ziehschwelle auf acht Pixel" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfilePrecision" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                    </StackPanel>
                                </Border>
                                
                                <!-- Pro Profiles -->
                                <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="20" Margin="10,0,0,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                                    <StackPanel>
                                        <TextBlock Text="🔥 Profiprofile" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})" FontSize="18" FontWeight="Bold" Margin="0,0,0,20"/>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Privacy Hardcore" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Verlauf, Diagnosedaten und Websuche begrenzen" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileHardPrivacy" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Low-Latency Pro" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Maus, Tastatur und Windows-Spielaufnahme" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileLatency2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="Debloat Pro" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Automatische App-Installationen begrenzen" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileDebloat2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                            <StackPanel>
                                                <TextBlock Text="💼 Workstation Pro" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold"/>
                                                <TextBlock Text="Dateiendungen, Pfade und Explorer-Vorlage" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileWorkstation2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0"/>
                                            </StackPanel>
                                        </Border>
                                        
                                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10" BorderBrush="#ef4444" BorderThickness="1">
                                            <StackPanel>
                                                <TextBlock Text="⚠️ ULTIMATE" Foreground="#ef4444" FontWeight="Bold"/>
                                                <TextBlock Text="Gaming und Desktop mit höherem Stromverbrauch" Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap"/>
                                                <Button x:Name="BtnProfileUltimate2" Content="Vorschau" HorizontalAlignment="Left" Margin="0,10,0,0" Background="#B91C1C"/>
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
                                <StackPanel>
                                    <StackPanel Margin="0,0,0,8">
                                        <TextBlock Text="💼 Eigene Profile verwalten" FontSize="18" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)"/>
                                        <TextBlock x:Name="ActiveProfileText" Text="Aktives Profil: Keines" Foreground="$($script:theme.TextSecondary)" FontSize="12" Margin="0,5,0,0"/>
                                    </StackPanel>
                                    
                                    <WrapPanel>
                                        <Button x:Name="BtnExportCurrentProfile" Content="📤 Aktuelles exportieren" Style="{StaticResource ModernButton}" Margin="0,0,10,0" ToolTip="Exportiert alle aktuellen Einstellungen als Profil"/>
                                        <Button x:Name="BtnImportProfile" Content="📥 Profil importieren" Style="{StaticResource ModernButton}" Margin="0,0,10,0" ToolTip="Importiert ein Profil aus einer Datei"/>
                                        <Button x:Name="BtnRefreshCustomProfiles" Content="🔄 Aktualisieren" Padding="10,5" ToolTip="Profile-Liste aktualisieren"/>
                                        <Button x:Name="BtnHubProfile" Content="🌐 Profil-Hub" Padding="10,5" Margin="10,0,0,0" ToolTip="Online-Profile im TGF-Hub öffnen"/>
                                    </WrapPanel>
                                </StackPanel>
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
                                                            <TextBlock Text="{Binding RiskLevel}" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#66CEF8'} else {'#075985'})" FontSize="11"/>
                                                            <TextBlock Text=" | " Foreground="#6b7280" FontSize="11"/>
                                                            <TextBlock Text="{Binding Author}" Foreground="#60a5fa" FontSize="11"/>
                                                        </StackPanel>
                                                        <TextBlock Text="{Binding ModifiedAt}" Foreground="#4b5563" FontSize="10" Margin="0,2,0,0"/>
                                                    </StackPanel>
                                                    
                                                    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                                        <Button Content="▶" Width="32" Height="32" Margin="0,0,5,0" CommandParameter="Apply" ToolTip="Profil anwenden" Tag="{Binding Id}" Background="#7c3aed"/>
                                                        <Button Content="📤" Width="32" Height="32" Margin="0,0,5,0" CommandParameter="Export" ToolTip="Exportieren" Tag="{Binding Path}"/>
                                                        <Button Content="🗑️" Width="32" Height="32" CommandParameter="Delete" ToolTip="Löschen" Tag="{Binding Id}" Background="#B91C1C"/>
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
                                    <Button x:Name="BtnTGFCompatScan" Content="Scannen" Padding="10,5" Background="#6836F8" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Ultra Instinct NIC Tuner Quick Access -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#f59e0b" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="⚡ Ultra Instinct NIC" Foreground="#f59e0b" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Vendor-optimiertes NIC Tuning" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <StackPanel Orientation="Horizontal">
                                        <Button x:Name="BtnTGFNetOptimize" Content="⚡ Tunen" Padding="8,5" Background="#f59e0b" Foreground="Black" FontWeight="Bold" Margin="0,0,5,0"/>
                                        <Button x:Name="BtnTGFNetDryRun" Content="Backup" Padding="8,5"/>
                                    </StackPanel>
                                </StackPanel>
                            </Border>
                            
                            <!-- TGF MSI-X Configurator -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#9333ea" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="PCI-Interrupts" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Geräte filtern und einzeln prüfen" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <StackPanel Orientation="Horizontal">
                                        <Button x:Name="BtnTGFMsiAll" Content="Alle" Padding="8,5" Background="#6836F8" Foreground="White" Margin="0,0,5,0"/>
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
                                    <Button x:Name="BtnDNSBenchmark" Content="[?] DNS Test starten" Padding="8,5" Background="#166534" Foreground="White"/>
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
                                    <TextBlock Text="SFC und DISM auswählen" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnSFCRepair" Content="Prüfen…" Padding="10,5" Background="#1D4ED8" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Windows Update Reset -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#3b82f6" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[~] Windows Update" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Problembehandlung und Systemprüfung öffnen" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnResetWU" Content="Öffnen…" Padding="10,5" Background="#1D4ED8" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Disk Cleanup -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#3b82f6" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[C] Disk Cleanup" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Temp-Dateien &amp; Cache löschen" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <Button x:Name="BtnDiskCleanup" Content="Bereinigen" Padding="10,5" Background="#1D4ED8" Foreground="White"/>
                                </StackPanel>
                            </Border>
                            
                            <!-- Profile Export/Import -->
                            <Border Background="#1a1a2e" CornerRadius="10" Padding="15" Margin="5" Width="200" BorderBrush="#BDA8FF" BorderThickness="2">
                                <StackPanel>
                                    <TextBlock Text="[S] Tweak Profile" Foreground="$($script:theme.TextPrimary)" FontSize="14" FontWeight="Bold"/>
                                    <TextBlock Text="Einstellungen exportieren/importieren" Foreground="$($script:theme.TextSecondary)" FontSize="11" TextWrapping="Wrap" Margin="0,5,0,10"/>
                                    <StackPanel Orientation="Horizontal">
                                        <Button x:Name="BtnExportSettingsFile" Content="Export" Padding="8,5" Background="#6D28D9" Foreground="White" Margin="0,0,5,0"/>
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
                                    <Button x:Name="BtnCheckTweakHealth" Content="🔍 Tweaks prüfen" Padding="12,8" Background="#92400E" Foreground="White" Margin="0,0,10,0"/>
                                    <Button x:Name="BtnReapplyTweaks" Content="♻️ Tweaks neu anwenden" Padding="12,8" Margin="0,0,10,0"/>
                                    <TextBlock x:Name="TweakHealthStatus" Text="" Foreground="{StaticResource SafeColor}" VerticalAlignment="Center" FontWeight="Bold"/>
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
                        <Button x:Name="BtnTaskFilterTelemetry" Content="🔴 Telemetry" Padding="12,6" Margin="0,0,5,0" Background="#B91C1C"/>
                        <Button x:Name="BtnTaskFilterMaint" Content="🟡 Maintenance" Padding="12,6" Margin="0,0,5,0" Background="#854D0E"/>
                        <Button x:Name="BtnTaskFilterMS" Content="🔵 Microsoft" Padding="12,6" Background="#1D4ED8"/>
                    </StackPanel>
                    
                    <!-- Task List -->
                    <Border Grid.Row="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="10">
                        <ListBox x:Name="TaskList" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
                    </Border>
                    
                    <!-- Actions -->
                    <StackPanel Grid.Row="2" Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,15,0,0">
                        <Button x:Name="BtnDisableSelectedTasks" Content="🚫 Ausgewählte deaktivieren" Style="{StaticResource AccentButton}" Padding="20,10" Margin="0,0,10,0"/>
                        <Button x:Name="BtnDisableAllTelemetry" Content="🛡️ Alle Telemetry-Tasks deaktivieren" Padding="20,10" Background="#B91C1C" Foreground="White"/>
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
                            <Button x:Name="BtnFWFilterGaming" Content="[G] Gaming" Padding="10,6" Margin="0,0,5,0" Background="#166534"/>
                            <Button x:Name="BtnFWFilterTelemetry" Content="🔴 Telemetry" Padding="10,6" Margin="0,0,5,0" Background="#B91C1C"/>
                            <Button x:Name="BtnFWFilterBlocked" Content="🚫 Blocked" Padding="10,6" Background="#9A3412"/>
                        </StackPanel>
                    </Grid>
                    
                    <!-- Rules List -->
                    <Border Grid.Row="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="10">
                        <ListBox x:Name="FirewallList" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled"/>
                    </Border>
                    
                    <!-- Actions -->
                    <Grid Grid.Row="2" Margin="0,15,0,0">
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Left">
                            <Button x:Name="BtnAddTelemetryBlocks" Content="🛡️ Telemetry-Blocker hinzufügen" Padding="15,10" Background="#B91C1C" Foreground="White" Margin="0,0,10,0"/>
                            <Button x:Name="BtnAddCustomRule" Content="➕ Neue Regel" Padding="15,10" Style="{StaticResource AccentButton}"/>
                        </StackPanel>
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                            <Button x:Name="BtnToggleRule" Content="[~] Aktivieren/Deaktivieren" Padding="15,10" Margin="0,0,10,0"/>
                            <Button x:Name="BtnDeleteRule" Content="🗑️ Löschen" Padding="15,10" Background="#B91C1C" Foreground="White"/>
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
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
                        
                        <!-- Primary Action (Hero) -->
                        <StackPanel Grid.Row="0" Margin="0,0,0,15">
                            <Button x:Name="BtnNICAutoTune" Content="🚀 AUTO-TUNE" Padding="30,15" Background="#047857" Foreground="White" FontWeight="Bold" FontSize="16" HorizontalAlignment="Stretch"/>
                            <TextBlock Text="Automatische Erkennung und Optimierung des aktiven Netzwerkadapters" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,5,0,0" HorizontalAlignment="Center"/>
                        </StackPanel>
                        
                        <!-- Secondary Actions (Tuning Options) -->
                        <StackPanel Grid.Row="1" Margin="0,0,0,15">
                            <TextBlock Text="Manuelle Optimierung:" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,0,0,8"/>
                            <StackPanel Orientation="Horizontal">
                                <Button x:Name="BtnNICAnalyze" Content="🔍 Analysieren" Padding="15,8" Margin="0,0,8,0"/>
                                <Button x:Name="BtnNICTuneNormal" Content="🎯 Standard" Padding="15,8" Margin="0,0,8,0"/>
                                <Button x:Name="BtnNICTuneAggressive" Content="⚡ Aggressive" Padding="15,8" Background="#9A3412" Foreground="White" Margin="0,0,8,0"/>
                                <Button x:Name="BtnNICHardcore" Content="🔥 HARDCORE 10GbE" Padding="15,8" Background="#B91C1C" Foreground="White" FontWeight="Bold" ToolTip="Adapterbezogene TCP-Einstellungen und Empfangs- bzw. Sendepuffer"/>
                            </StackPanel>
                        </StackPanel>
                        
                        <!-- Tertiary Actions (Tools & Settings) -->
                        <Grid Grid.Row="2">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <StackPanel Grid.Column="0" Orientation="Horizontal">
                                <Button x:Name="BtnNICLatencyTest" Content="📶 Latenz" Padding="12,6" Margin="0,0,8,0" FontSize="12"/>
                                <Button x:Name="BtnNICBonding" Content="🔗 Bonding" Padding="12,6" Background="#4338CA" Foreground="White" Margin="0,0,8,0" FontSize="12" ToolTip="Link Aggregation / Teaming"/>
                                <Button x:Name="BtnTeamSetup" Content="Hyper-V / SET" Padding="10,6" Margin="0,0,8,0" FontSize="12"/>
                                <Button x:Name="BtnNICReport" Content="📄 Report" Padding="12,6" Margin="0,0,8,0" FontSize="12"/>
                            </StackPanel>
                            <StackPanel Grid.Column="1" Orientation="Horizontal">
                                <Button x:Name="BtnNICBackup" Content="💾 Backup" Padding="12,6" Margin="0,0,8,0" FontSize="12"/>
                                <Button x:Name="BtnNICRestore" Content="🔄 Restore" Padding="12,6" Margin="0,0,15,0" FontSize="12"/>
                                <CheckBox x:Name="ChkNICDryRun" Content="Dry-Run" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center"/>
                            </StackPanel>
                        </Grid>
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
                                
                                <Button x:Name="BtnSeries" Content="Messreihen und Verlauf" Margin="0,0,0,10" Padding="12,9"/>
                                <Button x:Name="BtnFrames" Content="Spielanalyse aus CSV" Margin="0,0,0,10" Padding="12,9"/>
                                <Button x:Name="BtnSystemScan" Content="System- und Netzdiagnose" Margin="0,0,0,10" Padding="12,9"/>
                                <!-- Benchmark Buttons -->
                                <Button x:Name="BtnBenchmarkBefore" Content="📏 Benchmark VOR Tweaks" Margin="0,0,0,10" Padding="15,12"/>
                                <Button x:Name="BtnBenchmarkAfter" Content="🚀 Benchmark NACH Tweaks" Margin="0,0,0,10" Padding="15,12" Background="#166534"/>
                                <Button x:Name="BtnBenchmarkCompare" Content="[D] Vergleichen" Margin="0,0,0,10" Padding="15,12" Background="#facc15" Foreground="Black"/>
                                <Button x:Name="BtnBenchmarkCancel" Content="❌ Abbrechen" Margin="0,0,0,20" Padding="15,12" Background="#B91C1C" Foreground="White" Visibility="Collapsed"/>
                                
                                <!-- Last Results -->
                                <TextBlock Text="Letztes Ergebnis:" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" Margin="0,10,0,10"/>
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15">
                                    <StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="CPU:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchCPU" Text="---" Foreground="{StaticResource SafeColor}" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="GPU" ToolTip="Direct3D 11 Compute · Rechentest, keine Spiele-FPS" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchGPU" Text="---" Foreground="#facc15" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="Disk:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchDisk" Text="---" Foreground="{StaticResource SafeColor}" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="RAM:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchRAM" Text="---" Foreground="#3b82f6" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
                                            <TextBlock Text="Latency:" Foreground="$($script:theme.TextSecondary)" Width="80"/>
                                            <TextBlock x:Name="BenchLatency" Text="---" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})" FontWeight="Bold"/>
                                        </StackPanel>
                                        <Border Background="$($script:theme.SecondaryBg)" CornerRadius="4" Padding="10" Margin="0,10,0,0">
                                            <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                                <TextBlock Text="TOTAL:" Foreground="$($script:theme.TextPrimary)" FontSize="16" FontWeight="Bold" Margin="0,0,10,0"/>
                                                <TextBlock x:Name="BenchTotal" Text="---" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#BDA8FF'} else {'#5D27A8'})" FontSize="24" FontWeight="Bold"/>
                                            </StackPanel>
                                        </Border>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </Border>
                        
                        <!-- System Hub -->
                        <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="10,0,0,0" BorderBrush="$($script:theme.BorderColor)" BorderThickness="1">
                            <StackPanel><TextBlock Text="🏆 System-Rangliste" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,10"/>
                                <TextBlock Text="Online-Vergleiche und Freigaben findest du im TGF-Hub. Lokale Benchmarks bleiben hier." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" Margin="0,0,0,12"/>
                                <Button x:Name="BtnHubSystem" Content="System-Hub öffnen" HorizontalAlignment="Left" Padding="12,8" Background="#6D28D9"/></StackPanel>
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
                                
                                <Button x:Name="BtnNetworkBenchmark" Content="📡 Netzwerk testen" Margin="0,0,0,10" Padding="15,12" Background="#1D4ED8" Foreground="White"/>
                                
                                <!-- Network Results -->
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                                    <StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                            <TextBlock Text="TGF CDN:" Foreground="$($script:theme.TextSecondary)" Width="100"/>
                                            <TextBlock x:Name="NetPingCDN" Text="---" Foreground="#3b82f6" FontWeight="Bold"/>
                                        </StackPanel>
                                        <StackPanel Orientation="Horizontal" Margin="0,0,0,5">
                                            <TextBlock Text="Cloudflare:" Foreground="$($script:theme.TextSecondary)" Width="100"/>
                                            <TextBlock x:Name="NetPingCF" Text="---" Foreground="{StaticResource SafeColor}" FontWeight="Bold"/>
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
                                        <TextBlock x:Name="DNSBenchRunningText" Text="Teste drei DNS-Anfragen je Anbieter…" Foreground="{StaticResource SafeColor}" FontWeight="Bold" VerticalAlignment="Center"/>
                                    </StackPanel>
                                </Border>
                                
                                <StackPanel Orientation="Horizontal">
                                    <Button x:Name="BtnDNSBenchmark2" Content="🔍 DNS-Kurztest" Padding="12,8" Background="#166534" Foreground="White" Margin="0,0,10,0"/>
                                    <Button x:Name="BtnDNSApply2" Content="✓ Besten setzen" Padding="12,8"/>
                                </StackPanel>
                                
                                <TextBlock x:Name="DNSBestResult" Text="" Foreground="{StaticResource SafeColor}" FontWeight="Bold" Margin="0,10,0,0"/>
                            </StackPanel>
                        </Border>
                        
                        <!-- DNS Hub -->
                        <Border Grid.Column="1" Background="$($script:theme.SecondaryBg)" CornerRadius="10" Padding="15" Margin="10,0,0,0" BorderBrush="#3b82f6" BorderThickness="2">
                            <StackPanel><TextBlock Text="🌐 DNS-Rangliste" Foreground="$($script:theme.TextPrimary)" FontSize="18" FontWeight="Bold" Margin="0,0,0,10"/>
                                <TextBlock Text="DNS-Vergleiche findest du im TGF-Hub. Messungen auf diesem PC bleiben hier verfügbar." Foreground="$($script:theme.TextSecondary)" TextWrapping="Wrap" Margin="0,0,0,12"/>
                                <Button x:Name="BtnHubDns" Content="DNS-Hub öffnen" HorizontalAlignment="Left" Padding="12,8" Background="#1D4ED8"/></StackPanel>
                        </Border>
                    </Grid>
                    
                </StackPanel>
                </ScrollViewer>
            </TabItem>
            
            <!-- Plugins Tab -->
            <TabItem x:Name="TabPlugins" Header="🔌 Plugins">
                <Grid Margin="20">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>

                    <StackPanel Grid.Row="0" Margin="0,0,0,20">
                        <WrapPanel Orientation="Horizontal" Margin="0,0,0,10">
                            <Button x:Name="BtnRefreshPlugins" Content="🔄 Refresh" Margin="0,0,10,0"/>
                            <Button x:Name="BtnBrowseStore" Content="🛒 Community Store" Margin="0,0,10,0"/>
                            <Button x:Name="BtnCheckUpdates" Content="📥 Check Updates" Margin="0,0,10,0"/>
                            <Button x:Name="BtnCreatePlugin" Content="➕ Create Plugin" Margin="0,0,10,0" Background="#6836F8"/>
                            <Button x:Name="BtnSubmitPlugin" Content="📤 Plugin einreichen" Margin="0,0,10,0" Background="#92400E" Foreground="White"/>
                            <Button x:Name="BtnPluginCommunity" Content="Community" Margin="0,0,10,0"/>
                            <Button x:Name="BtnPluginArchive" Content="ZIP importieren" Background="#454156"/>
                        </WrapPanel>
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="Kategorie:" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,8,0"/>
                            <ComboBox x:Name="PluginCategoryFilter" Width="180" Margin="0,0,15,0">
                                <ComboBoxItem Content="🗂️ Alle Kategorien" IsSelected="True" Tag="all"/>
                            </ComboBox>
                            <TextBlock Text="Sortierung:" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" Margin="0,0,8,0"/>
                            <ComboBox x:Name="PluginSortOrder" Width="150" Margin="0,0,15,0">
                                <ComboBoxItem Content="TGF" IsSelected="True" Tag="catalog"/>
                                <ComboBoxItem Content="Kategorie" Tag="category"/>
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
                                        <TextBlock Text="🎉 TGF Tuning Pack 5.0.2" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})" FontWeight="Bold" FontSize="14"/>
                                        <TextBlock Text="Januar 2026" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,3,0,8"/>
                                        <TextBlock Text="Preview profile changes and check the available rollback method before applying." Foreground="$($script:theme.TextPrimary)" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="📢 Join Our Discord Community" Foreground="{StaticResource SafeColor}" FontWeight="Bold" FontSize="14"/>
                                        <TextBlock Text="Always" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,3,0,8"/>
                                        <TextBlock Text="Get support, share benchmarks, and stay updated with the latest tweaks. discord.gg/thegeekfreaks" Foreground="$($script:theme.TextPrimary)" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                                <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                                    <StackPanel>
                                        <TextBlock Text="⚠️ Windows-Kompatibilität" Foreground="#facc15" FontWeight="Bold" FontSize="14"/>
                                        <TextBlock Text="Vor jeder Änderung prüfen" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,3,0,8"/>
                                        <TextBlock Text="Verfügbarkeit und Wirkung hängen von Windows-Version und Hardware ab. Prüfe die Vorschau und den Rückweg für jede Auswahl." Foreground="$($script:theme.TextPrimary)" TextWrapping="Wrap"/>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </ScrollViewer>
                    </Border>
                </Grid>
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
                            
                            <Button x:Name="BtnScanTopology" Content="🔍 CPU-Topologie scannen" Style="{StaticResource ModernButton}" Margin="0,0,0,10" ToolTip="Liest CPU-Sets, Prozessorgruppen und NUMA-Knoten aus Windows."/>
                            
                            <Border Background="#1e1e2e" CornerRadius="8" Padding="10" Margin="0,0,0,10">
                                <StackPanel>
                                    <TextBlock x:Name="TopologyCPUName" Text="CPU: -" Foreground="$($script:theme.TextSecondary)" FontSize="12" TextWrapping="Wrap"/>
                                    <TextBlock x:Name="TopologyVendor" Text="Vendor: -" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="TopologyCores" Text="Cores: -" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="TopologyThreads" Text="Threads: -" Foreground="$($script:theme.TextSecondary)" FontSize="12"/>
                                    <TextBlock x:Name="TopologyCCDs" Text="CCDs: -" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#66CEF8'} else {'#075985'})" FontSize="12"/>
                                    <TextBlock x:Name="TopologyHybrid" Text="Hybrid: -" Foreground="#60a5fa" FontSize="12"/>
                                </StackPanel>
                            </Border>
                            
                            <TextBlock Text="Interrupt-Zuordnung" FontSize="14" FontWeight="SemiBold" Foreground="$($script:theme.TextPrimary)" Margin="0,10,0,10"/>
                            
                            <Border Background="#1e1e2e" CornerRadius="8" Padding="10">
                                <StackPanel>
                                    <TextBlock x:Name="AffinityStrategy" Text="Strategy: -" Foreground="{StaticResource SafeColor}" FontSize="12" FontWeight="Bold"/>
                                    <TextBlock x:Name="AffinityUSB" Text="🖱️ USB/Mouse: -" Foreground="$($script:theme.TextSecondary)" FontSize="11" Margin="0,5,0,0"/>
                                    <TextBlock x:Name="AffinityGPU" Text="🎮 GPU: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="AffinityNVMe" Text="💾 NVMe: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="AffinityNetwork" Text="🌐 Network: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                </StackPanel>
                            </Border>
                            
                            <Button x:Name="BtnApplyAffinity" Content="Interrupt-Zuordnung einzeln prüfen" Style="{StaticResource ModernButton}" Margin="0,15,0,0" Background="#7c3aed" ToolTip="Wähle ein Gerät und prüfe eine eigene CPU-Zuordnung mit Sicherung."/>
                            
                            <TextBlock Text="⚡ Sleep-Scheduling-Jitter" FontSize="14" FontWeight="SemiBold" Foreground="$($script:theme.TextPrimary)" Margin="0,20,0,10"/>
                            <Button x:Name="BtnDPCLatencyCheck" Content="🔬 Sleep-Jitter messen" Style="{StaticResource ModernButton}" Margin="0,0,0,5" ToolTip="Misst die Abweichung von Sleep-Intervallen, keine DPC- oder ISR-Latenz"/>
                            <Border Background="#1e1e2e" CornerRadius="8" Padding="10">
                                <StackPanel>
                                    <TextBlock x:Name="DPCLatencyRating" Text="Rating: -" Foreground="#facc15" FontSize="12" FontWeight="Bold"/>
                                    <TextBlock x:Name="DPCLatencyAvg" Text="Average: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="DPCLatencyMax" Text="Maximum: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                    <TextBlock x:Name="DPCInterrupts" Text="Interrupts/s: -" Foreground="$($script:theme.TextSecondary)" FontSize="11"/>
                                </StackPanel>
                            </Border>
                            
                            <TextBlock Text="PCI-Interrupts" FontSize="14" FontWeight="SemiBold" Foreground="$($script:theme.TextPrimary)" Margin="0,15,0,10"/>
                            <Button x:Name="BtnScanMSIX" Content="🔍 Scan Devices" Style="{StaticResource ModernButton}" Margin="0,0,0,5" ToolTip="Prüft die von Windows gemeldeten PCI-Fähigkeiten und die Registry-Vorgabe."/>
                            <Button x:Name="BtnEnableAllMSI" Content="MSI für ein Gerät prüfen" Style="{StaticResource ModernButton}" Background="#047857" ToolTip="Hardwarefähigkeit und Treibervorgabe prüfen. Eine Änderung erfordert eine Bestätigung."/>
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
                                <Button x:Name="BtnApplyAllHardcore" Content="Experimentelle Tweaks prüfen" Style="{StaticResource ModernButton}" Background="#B91C1C" ToolTip="Zeigt die betroffenen Einstellungen und Risiken an."/>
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
                            <TextBlock Text="TheGeekFreaks Tuning Pack 5.0.2" FontSize="28" FontWeight="Bold" Foreground="$($script:theme.TextPrimary)" VerticalAlignment="Center"/>
                        </StackPanel>
                        <TextBlock Text="The Ultimate Windows Tweaker" FontSize="16" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,5,0,15"/>
                        
                        <TextBlock Text="Version 5.0.2" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})" HorizontalAlignment="Center"/>
                        <TextBlock Text="Windows 10/11/LTSC Compatible" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,5,0,20"/>
                        
                        <!-- Tweak Statistics -->
                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,0,0,20">
                            <StackPanel Orientation="Horizontal" HorizontalAlignment="Center">
                                <StackPanel Margin="0,0,30,0">
                                    <TextBlock x:Name="TweakCountTotal" Text="1509" FontSize="28" FontWeight="Bold" Foreground="{StaticResource SafeColor}" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Total Tweaks" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center"/>
                                </StackPanel>
                                <StackPanel Margin="0,0,30,0">
                                    <TextBlock x:Name="CatalogCount" Text="101" FontSize="28" FontWeight="Bold" Foreground="#facc15" HorizontalAlignment="Center"/>
                                    <TextBlock Text="Catalogs" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center"/>
                                </StackPanel>
                                <StackPanel>
                                    <TextBlock x:Name="TweakCountActive" Text="0" FontSize="28" FontWeight="Bold" Foreground="$(if ($script:Settings.theme -eq 'dark') {'#FF893E'} else {'#994000'})" HorizontalAlignment="Center"/>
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
                            <Button x:Name="BtnBugReport" Content="🐛 Bug Report" Margin="5" Background="#B91C1C"/>
                        </StackPanel>
                        
                        <!-- Support/Donate -->
                        <Border Background="$($script:theme.CardBg)" CornerRadius="8" Padding="15" Margin="0,10,0,0">
                            <StackPanel HorizontalAlignment="Center">
                                <TextBlock Text="❤️ Support This Project" Foreground="$($script:theme.TextPrimary)" FontWeight="Bold" HorizontalAlignment="Center"/>
                                <TextBlock Text="If you find this tool useful, consider supporting development" Foreground="$($script:theme.TextSecondary)" HorizontalAlignment="Center" Margin="0,5,0,10" TextWrapping="Wrap"/>
                                <Button x:Name="BtnDonate" Content="☕ Buy Me a Coffee" Background="#9D174D" Padding="20,10"/>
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
                <TextBlock x:Name="StatusText" TextTrimming="CharacterEllipsis" ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}" Text="Bereit" Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" FontSize="13"/>
                
                <StackPanel Grid.Column="1" Orientation="Horizontal" Margin="0,0,15,0">
                    <Border Background="$($script:theme.CardBg)" CornerRadius="6" Padding="10,5" Margin="0,0,8,0" BorderBrush="#374151" BorderThickness="1">
                        <TextBlock x:Name="TweakCounter" Text="[D] 1547 Tweaks" Foreground="{StaticResource SafeColor}" FontSize="11"/>
                    </Border>
                    <Border Background="$($script:theme.CardBg)" CornerRadius="6" Padding="10,5" BorderBrush="#374151" BorderThickness="1">
                        <TextBlock x:Name="AppliedCounter" Text="✓ 0 Aktiv" Foreground="#eab308" FontSize="11"/>
                    </Border>
                </StackPanel>
                
                <!-- Schnellzugriff -->
                <StackPanel Grid.Column="2" Orientation="Horizontal" Margin="0,0,15,0">
                    <Button x:Name="BtnFooterBugReport" Content="🐛" ToolTip="Bug melden auf GitHub" Background="Transparent" Foreground="#9ca3af" BorderThickness="0" Padding="8,4" FontSize="14" Cursor="Hand"/>
                    <Button x:Name="BtnFooterDonate" Content="☕" ToolTip="Projekt unterstützen" Background="Transparent" Foreground="#f59e0b" BorderThickness="0" Padding="8,4" FontSize="14" Cursor="Hand"/>
                </StackPanel>
                
                <!-- Version + Admin -->
                <StackPanel Grid.Column="3" Orientation="Horizontal">
                    <TextBlock Text="Admin: " Foreground="$($script:theme.TextSecondary)" VerticalAlignment="Center" FontSize="11"/>
                    <TextBlock x:Name="AdminStatus" Text="✓" Foreground="{StaticResource SafeColor}" VerticalAlignment="Center" Margin="0,0,12,0" FontSize="11"/>
                    <TextBlock x:Name="VersionText" Text="v5.0.2" Foreground="#6b7280" VerticalAlignment="Center" FontSize="11"/>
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
