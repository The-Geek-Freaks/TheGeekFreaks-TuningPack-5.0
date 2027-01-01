#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0.1 - GUI Helper Functions
.DESCRIPTION
    Reusable UI helper functions extracted from MainWindow.ps1 for better maintainability.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.1
#>

# ============================================================================
# LEADERBOARD HELPERS
# ============================================================================

function New-TGFLeaderboardEntry {
    <#
    .SYNOPSIS
        Creates a styled leaderboard entry UI element.
    .PARAMETER Rank
        The ranking position (1-based).
    .PARAMETER Nickname
        Player nickname to display.
    .PARAMETER Score
        Score value as string (already formatted).
    .PARAMETER AccentColor
        Hex color for the score text (default: purple).
    #>
    param(
        [int]$Rank,
        [string]$Nickname,
        [string]$Score,
        [string]$AccentColor = "#a855f7"
    )
    
    $item = New-Object System.Windows.Controls.Border
    $item.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString($(if ($Rank -le 3) { "#1a1a2e" } else { "#1e1e1e" }))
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
    $nameText.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#9ca3af")
    $nameText.VerticalAlignment = "Center"
    $nameText.TextTrimming = "CharacterEllipsis"
    [System.Windows.Controls.Grid]::SetColumn($nameText, 1)
    
    # Score
    $scoreText = New-Object System.Windows.Controls.TextBlock
    $scoreText.Text = $Score
    $scoreText.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($AccentColor)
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

function New-TGFLeaderboardError {
    <#
    .SYNOPSIS
        Creates an error message UI element for leaderboard errors.
    #>
    param(
        [string]$Message,
        [string]$ErrorDetail = ""
    )
    
    $errorText = New-Object System.Windows.Controls.TextBlock
    $fullMsg = if ($ErrorDetail) { "$Message`n`nFehler: $ErrorDetail" } else { $Message }
    $errorText.Text = $fullMsg
    $errorText.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#6b7280")
    $errorText.HorizontalAlignment = "Center"
    $errorText.TextAlignment = "Center"
    $errorText.TextWrapping = "Wrap"
    $errorText.Margin = New-Object System.Windows.Thickness(0,20,0,0)
    return $errorText
}

function New-TGFLeaderboardEmpty {
    <#
    .SYNOPSIS
        Creates an empty state UI element for when leaderboard has no entries.
    #>
    param([string]$Message = "Keine Einträge gefunden.`nSei der Erste!")
    
    $emptyText = New-Object System.Windows.Controls.TextBlock
    $emptyText.Text = $Message
    $emptyText.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#9ca3af")
    $emptyText.TextAlignment = "Center"
    $emptyText.Margin = New-Object System.Windows.Thickness(0,20,0,0)
    return $emptyText
}

# ============================================================================
# THEME HELPERS
# ============================================================================

function Get-TGFThemeColors {
    <#
    .SYNOPSIS
        Returns theme color palette based on dark/light mode.
    #>
    param([bool]$IsDarkMode = $true)
    
    if ($IsDarkMode) {
        return @{
            PrimaryBg = "#131218"
            SecondaryBg = "#201F29"
            CardBg = "#262530"
            TextPrimary = "#FAF9FF"
            TextSecondary = "#CDCBD8"
            BorderColor = "#3B3848"
            AccentPurple = "#BDA8FF"
            AccentGreen = "#66CEF8"
            AccentBlue = "#3b82f6"
            AccentRed = "#ef4444"
            AccentYellow = "#facc15"
        }
    } else {
        return @{
            PrimaryBg = "#f5f5f5"
            SecondaryBg = "#ffffff"
            CardBg = "#fafafa"
            TextPrimary = "#1a1a1a"
            TextSecondary = "#6b7280"
            BorderColor = "#e5e7eb"
            AccentPurple = "#9333ea"
            AccentGreen = "#22c55e"
            AccentBlue = "#3b82f6"
            AccentRed = "#ef4444"
            AccentYellow = "#facc15"
        }
    }
}

# ============================================================================
# UI ELEMENT HELPERS
# ============================================================================

function New-TGFStatusCard {
    <#
    .SYNOPSIS
        Creates a styled status card UI element.
    #>
    param(
        [string]$Icon,
        [string]$Title,
        [string]$Value,
        [string]$Color = "#9333ea"
    )
    
    $card = New-Object System.Windows.Controls.Border
    $card.Background = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1e1e1e")
    $card.CornerRadius = New-Object System.Windows.CornerRadius(8)
    $card.Padding = New-Object System.Windows.Thickness(15)
    $card.Margin = New-Object System.Windows.Thickness(5)
    
    $stack = New-Object System.Windows.Controls.StackPanel
    
    $iconBlock = New-Object System.Windows.Controls.TextBlock
    $iconBlock.Text = $Icon
    $iconBlock.FontSize = 24
    $iconBlock.HorizontalAlignment = "Center"
    $stack.Children.Add($iconBlock)
    
    $titleBlock = New-Object System.Windows.Controls.TextBlock
    $titleBlock.Text = $Title
    $titleBlock.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#9ca3af")
    $titleBlock.FontSize = 11
    $titleBlock.HorizontalAlignment = "Center"
    $titleBlock.Margin = New-Object System.Windows.Thickness(0,5,0,0)
    $stack.Children.Add($titleBlock)
    
    $valueBlock = New-Object System.Windows.Controls.TextBlock
    $valueBlock.Text = $Value
    $valueBlock.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($Color)
    $valueBlock.FontSize = 18
    $valueBlock.FontWeight = "Bold"
    $valueBlock.HorizontalAlignment = "Center"
    $valueBlock.Margin = New-Object System.Windows.Thickness(0,3,0,0)
    $stack.Children.Add($valueBlock)
    
    $card.Child = $stack
    return $card
}

function Invoke-TGFDispatcher {
    <#
    .SYNOPSIS
        Safely invokes an action on the WPF dispatcher with error handling.
    #>
    param(
        [System.Windows.Threading.Dispatcher]$Dispatcher,
        [scriptblock]$Action,
        [string]$Context = "UI Update"
    )
    
    try {
        $Dispatcher.Invoke($Action)
    }
    catch {
        Write-Warning "[$Context] Dispatcher error: $($_.Exception.Message)"
    }
}

function Invoke-TGFDispatcherAsync {
    <#
    .SYNOPSIS
        Asynchronously invokes an action on the WPF dispatcher with error handling.
    #>
    param(
        [System.Windows.Threading.Dispatcher]$Dispatcher,
        [scriptblock]$Action,
        [string]$Context = "Async UI Update"
    )
    
    $wrappedAction = [Action]{
        try {
            & $Action
        }
        catch {
            Write-Warning "[$Context] Async dispatcher error: $($_.Exception.Message)"
        }
    }
    
    $Dispatcher.BeginInvoke($wrappedAction)
}

# ============================================================================
# DATA FORMATTING HELPERS
# ============================================================================

function Format-TGFScore {
    <#
    .SYNOPSIS
        Formats a numeric score for display.
    #>
    param([object]$Score)
    
    if ($null -eq $Score) { return "---" }
    if ($Score -is [string]) { return $Score }
    
    try {
        return $Score.ToString("N0")
    }
    catch {
        return $Score.ToString()
    }
}

function Format-TGFPing {
    <#
    .SYNOPSIS
        Formats a ping value with ms suffix and color indicator.
    #>
    param([double]$PingMs)
    
    $formatted = "{0:N1} ms" -f $PingMs
    $color = if ($PingMs -lt 20) { "#22c55e" } 
             elseif ($PingMs -lt 50) { "#facc15" } 
             else { "#ef4444" }
    
    return @{
        Text = $formatted
        Color = $color
    }
}

function Format-TGFBytes {
    <#
    .SYNOPSIS
        Formats bytes into human-readable format.
    #>
    param([long]$Bytes)
    
    if ($Bytes -lt 1KB) { return "$Bytes B" }
    if ($Bytes -lt 1MB) { return "{0:N1} KB" -f ($Bytes / 1KB) }
    if ($Bytes -lt 1GB) { return "{0:N1} MB" -f ($Bytes / 1MB) }
    return "{0:N2} GB" -f ($Bytes / 1GB)
}

# ═══════════════════════════════════════════════════════════════════════════════
# 🥋 CODE KUNG FU: Advanced UI Performance Techniques
# ═══════════════════════════════════════════════════════════════════════════════

# Debounce wrapper - prevents UI event spam (e.g., rapid button clicks)
$script:DebounceTimers = @{}
function Invoke-TGFDebounced {
    <#
    .SYNOPSIS
        Debounces an action to prevent rapid-fire execution.
    .DESCRIPTION
        If called multiple times within the delay period, only the last call executes.
        Perfect for search boxes, resize events, or button spam protection.
    #>
    param(
        [string]$Key,
        [scriptblock]$Action,
        [int]$DelayMs = 300
    )
    
    # Cancel existing timer for this key
    if ($script:DebounceTimers[$Key]) {
        $script:DebounceTimers[$Key].Stop()
        $script:DebounceTimers[$Key] = $null
    }
    
    # Create new timer
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds($DelayMs)
    $timer.Add_Tick({
        $timer.Stop()
        $script:DebounceTimers[$Key] = $null
        try { & $Action } catch { Write-Warning "Debounced action error: $_" }
    }.GetNewClosure())
    
    $script:DebounceTimers[$Key] = $timer
    $timer.Start()
}

# Throttle wrapper - ensures minimum time between executions
$script:ThrottleLastRun = @{}
function Invoke-TGFThrottled {
    <#
    .SYNOPSIS
        Throttles an action to run at most once per interval.
    .DESCRIPTION
        Unlike debounce, this executes immediately but prevents subsequent calls
        until the cooldown expires. Good for scroll events or API rate limiting.
    #>
    param(
        [string]$Key,
        [scriptblock]$Action,
        [int]$CooldownMs = 500
    )
    
    $now = [DateTime]::Now
    $lastRun = $script:ThrottleLastRun[$Key]
    
    if (-not $lastRun -or ($now - $lastRun).TotalMilliseconds -ge $CooldownMs) {
        $script:ThrottleLastRun[$Key] = $now
        try { & $Action } catch { Write-Warning "Throttled action error: $_" }
    }
}

# Lazy loading wrapper for expensive UI operations
function New-TGFLazyLoader {
    <#
    .SYNOPSIS
        Creates a lazy-loading wrapper that defers expensive operations.
    .DESCRIPTION
        Returns a closure that loads data only when first accessed.
        Subsequent calls return cached result.
    #>
    param([scriptblock]$LoadAction)
    
    $cache = @{ Loaded = $false; Value = $null; Error = $null }
    
    return {
        if (-not $cache.Loaded) {
            try {
                $cache.Value = & $LoadAction
                $cache.Loaded = $true
            } catch {
                $cache.Error = $_
                $cache.Loaded = $true
            }
        }
        if ($cache.Error) { throw $cache.Error }
        return $cache.Value
    }.GetNewClosure()
}

# Virtual scrolling helper - only render visible items
function Get-TGFVisibleRange {
    <#
    .SYNOPSIS
        Calculates visible item range for virtual scrolling.
    #>
    param(
        [int]$ScrollOffset,
        [int]$ViewportHeight,
        [int]$ItemHeight,
        [int]$TotalItems,
        [int]$Buffer = 5
    )
    
    $firstVisible = [Math]::Max(0, [Math]::Floor($ScrollOffset / $ItemHeight) - $Buffer)
    $visibleCount = [Math]::Ceiling($ViewportHeight / $ItemHeight) + (2 * $Buffer)
    $lastVisible = [Math]::Min($TotalItems - 1, $firstVisible + $visibleCount)
    
    return @{
        Start = $firstVisible
        End = $lastVisible
        Count = $lastVisible - $firstVisible + 1
    }
}
