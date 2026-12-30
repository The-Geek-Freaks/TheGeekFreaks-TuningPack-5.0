#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Tab Event Handlers
.DESCRIPTION
    Event handlers for Tools, Hardcore, and Profile tabs.
    Loaded by MainWindow.ps1 via dot-sourcing.
#>


function ConvertTo-TGFClassicTabText {
    param([string]$Text)
    if (Get-Command ConvertTo-TGFClassicDialogText -CommandType Function -ErrorAction SilentlyContinue) {return ConvertTo-TGFClassicDialogText $Text}
    if ('TgfLanguage' -as [type]) { return [TgfLanguage]::Text($Text) }
    return $Text
}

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
                $checkbox.IsChecked = $script:SelectedApps.Contains($app.WinGet)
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
                [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicTabText "Bitte wähle mindestens eine App aus."), (ConvertTo-TGFClassicTabText "Keine Auswahl"), "OK", "Information")
                return
            }
            
            $controls['StatusText'].Text = "Installiere $($script:SelectedApps.Count) Apps..."
            $catalog = Get-TGFAppCatalog
            $allApps = $catalog.Values | ForEach-Object { $_ } | Where-Object { $script:SelectedApps.Contains($_.WinGet) }
            
            $results = Install-TGFAppBatch -Apps $allApps -PreferredManager "WinGet"
            $success = @($results | Where-Object { $_.Success }).Count
            $failed = @($results | Where-Object { -not $_.Success }).Count
            
            $controls['StatusText'].Text = (ConvertTo-TGFClassicTabText '{0} Apps installiert, {1} fehlgeschlagen') -f $success,$failed
            [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Installation abgeschlossen:`n✅ {0} erfolgreich`n❌ {1} fehlgeschlagen") -f $success,$failed), "App Installation", "OK", "Information")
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
                        $success = @($results | Where-Object { $_.Success }).Count
                        if (-not $success) { throw $results.Error }
                        $controls['StatusText'].Text = "DNS auf $providerKey gesetzt ($success Adapter)"
                        $controls['CurrentDNSText'].Text = (Get-TGFDNSProviders)[$providerKey].Name
                        [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "DNS erfolgreich auf {0} gesetzt!") -f $providerKey), (ConvertTo-TGFClassicTabText "DNS Konfiguration"), "OK", "Information")
                    } catch {
                        $controls['StatusText'].Text = "DNS Fehler: $_"
                        [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicTabText "DNS Fehler"), "OK", "Error")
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
            try { Reset-TGFDNSToDefault } catch { $controls['StatusText'].Text = "DNS-Fehler: $_"; return }
            $controls['StatusText'].Text = "DNS auf DHCP zurückgesetzt"
            $controls['CurrentDNSText'].Text = "DHCP (Automatisch)"
            [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicTabText "DNS wurde auf automatisch (DHCP) zurückgesetzt."), "DNS Reset", "OK", "Information")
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
                if ($controls['BtnDNSBenchmark2'].IsEnabled) { $controls['BtnDNSBenchmark2'].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent)) }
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
                (ConvertTo-TGFClassicTabText "Folgende Runtimes werden installiert:`n`n• Visual C++ 2015-2022 (x64)`n• Visual C++ 2015-2022 (x86)`n• .NET Desktop Runtime 8`n• DirectX End-User Runtime`n`nFortfahren?"),
                (ConvertTo-TGFClassicTabText "Alle Runtimes installieren"),
                "YesNo",
                "Question"
            )
            
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "Installiere alle Essential Runtimes..."
                $this.IsEnabled = $false
                $this.Content = "Installiere..."
                
                $results = Install-TGFAllRuntimes
                $success = @($results | Where-Object { $_.Success }).Count
                $failed = @($results | Where-Object { -not $_.Success }).Count
                
                $this.Content = "🚀 Alle Essential Runtimes installieren"
                $this.IsEnabled = $true
                $controls['StatusText'].Text = (ConvertTo-TGFClassicTabText '{0} Runtimes installiert, {1} fehlgeschlagen') -f $success,$failed
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Runtime Installation abgeschlossen:`n✅ {0} erfolgreich`n❌ {1} fehlgeschlagen") -f $success,$failed), "Runtime Installation", "OK", "Information")
            }
        })
    }
    
    # ═══════════════════════════════════════════════════════════════════════════════
    # SCHEDULED TASKS TAB HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    $script:CurrentTaskFilter = "All"
    
    $script:PopulateTaskList = {
        param([string]$Filter = "All")
        $script:CurrentTaskFilter = $Filter
        
        if ($controls['TaskList']) {
            $controls['TaskList'].Items.Clear()
            $controls['StatusText'].Text = "Lade geplante Aufgaben..."
            
            try {
                $tasks = Get-TGFScheduledTasks -Filter $Filter
            } catch {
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
    
    if ($controls['BtnDisableSelectedTasks']) {
        $controls['BtnDisableSelectedTasks'].Add_Click({
            $selected = @($controls['TaskList'].Items | ForEach-Object {
                if ($_ -is [System.Windows.Controls.Border] -and $_.Child -is [System.Windows.Controls.Grid]) {
                    $_.Child.Children | Where-Object { $_ -is [System.Windows.Controls.CheckBox] -and $_.IsChecked -and $_.Tag } | ForEach-Object { [string]$_.Tag }
                }
            })
            if ($selected.Count -eq 0) { $controls['StatusText'].Text = 'Keine Aufgaben ausgewählt'; return }
            $answer = [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "{0} ausgewählte Aufgaben deaktivieren?`n`n{1}") -f $($selected.Count),$($selected -join "`n")), (ConvertTo-TGFClassicTabText "Aufgaben deaktivieren"), 'YesNo', 'Warning')
            if ($answer -ne 'Yes') { return }
            $ok = 0; $errors = @()
            foreach ($fullPath in $selected) {
                try {
                    $separator = $fullPath.LastIndexOf('\')
                    if ($separator -lt 0 -or $separator -eq ($fullPath.Length - 1)) { throw "Ungültiger Aufgabenpfad: $fullPath" }
                    $taskPath = $fullPath.Substring(0, $separator + 1)
                    $taskName = $fullPath.Substring($separator + 1)
                    $response = @(Set-TGFScheduledTaskState -TaskPath $taskPath -TaskName $taskName -Action Disable)
                    $result = $response[-1]
                    if (-not $result.Success) { throw $result.Message }
                    $ok++
                } catch { $errors += "$fullPath : $_" }
            }
            & $script:PopulateTaskList $script:CurrentTaskFilter
            $controls['StatusText'].Text = (ConvertTo-TGFClassicTabText '{0} Aufgaben deaktiviert, {1} fehlgeschlagen') -f $ok,$errors.Count
            if ($errors.Count) { [System.Windows.MessageBox]::Show(($errors -join "`n"), (ConvertTo-TGFClassicTabText "Fehler beim Deaktivieren"), 'OK', 'Warning') | Out-Null }
        })
    }

    if ($controls['BtnDisableAllTelemetry']) {
        $controls['BtnDisableAllTelemetry'].Add_Click({
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicTabText "Alle Telemetry-Tasks deaktivieren?`n`nDies blockiert Windows-Datenerfassung."), "Telemetry Tasks", "YesNo", "Question")
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "Deaktiviere Telemetry Tasks..."
                $results = Disable-TGFAllTelemetryTasks
                $success = @($results | Where-Object { $_.Success }).Count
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
            
            if ($script:FWTimer) { $script:FWTimer.Stop() }
            if ($script:FWJob -and (Get-Job -Id $script:FWJob.Id -ErrorAction SilentlyContinue)) {
                Remove-Job -Job $script:FWJob -Force -ErrorAction SilentlyContinue
            }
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
    
    if ($controls['BtnTaskFilterAll']) { 
        $controls['BtnTaskFilterAll'].Add_Click({ 
            & $script:PopulateTaskList "All" 
        }) 
    }
    if ($controls['BtnTaskFilterTelemetry']) { 
        $controls['BtnTaskFilterTelemetry'].Add_Click({ 
            & $script:PopulateTaskList "Telemetry" 
        }) 
    }
    if ($controls['BtnTaskFilterMaint']) { 
        $controls['BtnTaskFilterMaint'].Add_Click({ 
            & $script:PopulateTaskList "Maintenance" 
        }) 
    }
    if ($controls['BtnTaskFilterMS']) { 
        $controls['BtnTaskFilterMS'].Add_Click({ 
            & $script:PopulateTaskList "Microsoft" 
        }) 
    }
    
    # Firewall filter buttons
    if ($controls['BtnFWFilterAll']) { 
        $controls['BtnFWFilterAll'].Add_Click({ 
            & $script:PopulateFirewallList "All" 
        }) 
    }
    if ($controls['BtnFWFilterGaming']) { 
        $controls['BtnFWFilterGaming'].Add_Click({ 
            & $script:PopulateFirewallList "Gaming" 
        }) 
    }
    if ($controls['BtnFWFilterTelemetry']) { 
        $controls['BtnFWFilterTelemetry'].Add_Click({ 
            & $script:PopulateFirewallList "Telemetry" 
        }) 
    }
    if ($controls['BtnFWFilterBlocked']) { 
        $controls['BtnFWFilterBlocked'].Add_Click({ 
            & $script:PopulateFirewallList "Blocked" 
        }) 
    }
    
    if ($controls['BtnAddTelemetryBlocks']) {
        $controls['BtnAddTelemetryBlocks'].Add_Click({
            $result = [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicTabText "Telemetry-Blocker Firewall-Regeln hinzufügen?`n`nBlockiert Windows-Telemetrie auf Netzwerkebene."), "Telemetry Blocker", "YesNo", "Question")
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "Füge Telemetry-Blocker hinzu..."
                $results = Add-TGFTelemetryBlockRules
                $success = @($results | Where-Object { $_.Success }).Count
                $controls['StatusText'].Text = "$success Blocker-Regeln hinzugefügt"
                & $script:PopulateFirewallList "Blocked"
            }
        })
    }
    
    if ($controls['BtnAddCustomRule']) {
        $controls['BtnAddCustomRule'].Add_Click({
            Add-Type -AssemblyName Microsoft.VisualBasic
            $name = [Microsoft.VisualBasic.Interaction]::InputBox('Name der Regel:', 'Ausgehende Programmverbindung blockieren')
            if ([string]::IsNullOrWhiteSpace($name)) { return }
            $program = [Microsoft.VisualBasic.Interaction]::InputBox('Vollständiger Pfad zur EXE:', 'Ausgehende Programmverbindung blockieren')
            if ([string]::IsNullOrWhiteSpace($program)) { return }
            if (-not (Test-Path -LiteralPath $program -PathType Leaf) -or [IO.Path]::GetExtension($program) -ine '.exe') {
                $controls['StatusText'].Text = 'Bitte eine vorhandene EXE-Datei angeben'; return
            }
            $answer = [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Ausgehende Verbindungen dieses Programms blockieren?`n`n{0}`n{1}") -f $name,$program), (ConvertTo-TGFClassicTabText 'Firewall-Regel erstellen'), 'YesNo', 'Warning')
            if ($answer -ne 'Yes') { return }
            try {
                $response = @(New-TGFFirewallRule -DisplayName $name -Direction Outbound -Action Block -Program $program -Protocol 'Any')
                $result = $response[-1]
                if (-not $result.Success) { throw $result.Message }
                & $script:PopulateFirewallList $script:CurrentFWFilter
                $controls['StatusText'].Text = 'Firewall-Regel erstellt'
            } catch { $controls['StatusText'].Text = "Firewall-Fehler: $_" }
        })
    }

    $script:GetSelectedFirewallRule = {
        $item = $controls['FirewallList'].SelectedItem
        $name = if ($item) { [string]$item.Tag } else { '' }
        if (-not $name -or [System.Management.Automation.WildcardPattern]::ContainsWildcardCharacters($name)) { throw 'Bitte eine eindeutig identifizierbare Regel auswählen.' }
        $matches = @(Get-NetFirewallRule -Name $name -ErrorAction Stop | Where-Object { $_.Name -ceq $name })
        if ($matches.Count -ne 1) { throw 'Die ausgewählte Regel ist nicht mehr eindeutig vorhanden.' }
        return $matches[0]
    }
    if ($controls['BtnToggleRule']) {
        $controls['BtnToggleRule'].Add_Click({
            try {
                $rule = & $script:GetSelectedFirewallRule
                $action = if ($rule.Enabled.ToString() -eq 'True') { 'Disable' } else { 'Enable' }
                $verb = if ($action -eq 'Disable') { ConvertTo-TGFClassicTabText 'deaktivieren' } else { ConvertTo-TGFClassicTabText 'aktivieren' }
                if ([System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Firewall-Regel '{0}' {1}?") -f $($rule.DisplayName),$verb), (ConvertTo-TGFClassicTabText "Firewall-Regel"), 'YesNo', 'Warning') -ne 'Yes') { return }
                $result = Set-TGFFirewallRuleState -Name $rule.Name -Action $action
                if (-not $result.Success) { throw $result.Message }
                & $script:PopulateFirewallList $script:CurrentFWFilter
                $controls['StatusText'].Text = "Firewall-Regel: $verb erfolgreich"
            } catch { $controls['StatusText'].Text = "Firewall-Fehler: $_" }
        })
    }
    if ($controls['BtnDeleteRule']) {
        $controls['BtnDeleteRule'].Add_Click({
            try {
                $rule = & $script:GetSelectedFirewallRule
                if ([System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Firewall-Regel '{0}' dauerhaft löschen?") -f $($rule.DisplayName)), (ConvertTo-TGFClassicTabText "Firewall-Regel löschen"), 'YesNo', 'Warning') -ne 'Yes') { return }
                $result = Remove-TGFFirewallRule -Name $rule.Name
                if (-not $result.Success) { throw $result.Message }
                & $script:PopulateFirewallList $script:CurrentFWFilter
                $controls['StatusText'].Text = 'Firewall-Regel gelöscht'
            } catch { $controls['StatusText'].Text = "Firewall-Fehler: $_" }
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
                $activation = Set-TGFActivePowerPlan -GUID $result.GUID
                if (-not $activation.Success) {
                    $controls['StatusText'].Text = "Energieplan erstellt, Aktivierung fehlgeschlagen: $($activation.Message)"
                    return
                }
                $controls['StatusText'].Text = "Ultra Performance Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Power Plan '{0}' wurde erstellt und aktiviert!") -f $($result.Name)), "Power Plan", "OK", "Information")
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
                $activation = Set-TGFActivePowerPlan -GUID $result.GUID
                if (-not $activation.Success) {
                    $controls['StatusText'].Text = "Energieplan erstellt, Aktivierung fehlgeschlagen: $($activation.Message)"
                    return
                }
                $controls['StatusText'].Text = "Low Latency Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Power Plan '{0}' wurde erstellt und aktiviert!") -f $($result.Name)), "Power Plan", "OK", "Information")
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
                $activation = Set-TGFActivePowerPlan -GUID $result.GUID
                if (-not $activation.Success) {
                    $controls['StatusText'].Text = "Energieplan erstellt, Aktivierung fehlgeschlagen: $($activation.Message)"
                    return
                }
                $controls['StatusText'].Text = "Balanced Gaming Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Power Plan '{0}' wurde erstellt und aktiviert!") -f $($result.Name)), "Power Plan", "OK", "Information")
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
                $activation = Set-TGFActivePowerPlan -GUID $result.GUID
                if (-not $activation.Success) {
                    $controls['StatusText'].Text = "Energieplan erstellt, Aktivierung fehlgeschlagen: $($activation.Message)"
                    return
                }
                $controls['StatusText'].Text = "Streaming Plan erstellt und aktiviert!"
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Power Plan '{0}' wurde erstellt und aktiviert!") -f $($result.Name)), "Power Plan", "OK", "Information")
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
                $scoreBar.Foreground = $script:BrushConverter.ConvertFromString("#a78bfa")
                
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
    
    if ($controls['BtnNICAutoTune']) {
        $controls['BtnNICAutoTune'].Add_Click({
            $controls['StatusText'].Text = "🔍 Auto-Detection läuft..."
            
            try {
                # Step 1: Detect active NIC
                $activeNIC = Get-TGFActiveNIC
                
                if (-not $activeNIC) {
                    [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicTabText "Kein aktiver Netzwerkadapter gefunden!`n`nStelle sicher, dass du mit dem Netzwerk verbunden bist."), (ConvertTo-TGFClassicTabText "Kein Adapter"), "OK", "Warning")
                    return
                }
                
                if ($activeNIC.IsVPN) {
                    [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Aktiver Adapter ist ein VPN!`n`nBitte VPN trennen für NIC-Tuning.`nVPN: {0}") -f $($activeNIC.Name)), (ConvertTo-TGFClassicTabText "VPN erkannt"), "OK", "Warning")
                    return
                }
                
                # Step 2: Show detected NIC and ask for confirmation
                $issueList = ""
                
                $msg = "🚀 AUTO-TUNE READY`n`n"
                $msg += (ConvertTo-TGFClassicTabText "Erkannter Adapter:`n")
                $msg += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
                $msg += "📡 $($activeNIC.Name)`n"
                $msg += "🏭 Vendor: $($activeNIC.Vendor)`n"
                $msg += "⚡ Speed: $($activeNIC.Speed)`n"
                $msg += "🌐 IP: $($activeNIC.IPAddress)`n"
                $msg += "🚪 Gateway: $($activeNIC.Gateway)`n"
                $msg += ((ConvertTo-TGFClassicTabText "Treiberangaben erfasst: {0} %. Keine Leistungsbewertung.") -f $($activeNIC.Score))
                $msg += $issueList
                $msg += "`n`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
                $dryRun=[bool]$controls['ChkNICDryRun'].IsChecked
                $msg += if($dryRun){(ConvertTo-TGFClassicTabText "Vorschau ohne Änderungen anzeigen?")}else{(ConvertTo-TGFClassicTabText "Eine Adaptersicherung wird erstellt. Verbindung kann unterbrochen werden. Fortfahren?")}
                
                $result = [System.Windows.MessageBox]::Show($msg, "Auto-Tune", "YesNo", "Question", "No")
                
                if ($result -eq "Yes") {
                    $controls['StatusText'].Text = "⚡ Auto-Tune: $($activeNIC.Name)..."
                    
                    # Step 3: Run Auto-Tune
                    $tuneResult = Invoke-TGFAutoTune -DryRun:$dryRun -ExpectedGuid $activeNIC.InterfaceGuid
                    if($dryRun -and $tuneResult.Success){
                        $controls['StatusText'].Text="Vorschau · $($tuneResult.Changes.Count) geplante Änderungen"
                        [void][Windows.MessageBox]::Show(($tuneResult.Changes -join [Environment]::NewLine),'Auto-Tune · Vorschau')
                        return
                    }
                    
                    if ($tuneResult.Success) {
                        $changeCount = $tuneResult.Changes.Count
                        
                        $successMsg = (ConvertTo-TGFClassicTabText "✅ AUTO-TUNE ABGESCHLOSSEN!`n`n")
                        $successMsg += "📡 $($activeNIC.Name)`n"
                        $successMsg += ((ConvertTo-TGFClassicTabText "🏭 {0} Profil angewendet`n") -f $($activeNIC.Vendor))
                        $successMsg += ((ConvertTo-TGFClassicTabText "⚙️ {0} Optimierungen`n") -f $changeCount)
                        if ($tuneResult.BackupPath) {
                            $successMsg += "💾 Backup: $(Split-Path $tuneResult.BackupPath -Leaf)`n"
                        }
                        $successMsg += "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
                        $successMsg += (ConvertTo-TGFClassicTabText "💡 Tipp: PC neustarten für volle Wirkung!")
                        
                        [System.Windows.MessageBox]::Show($successMsg, "Auto-Tune Complete", "OK", "Information")
                        $controls['StatusText'].Text = "✅ Auto-Tune: $changeCount Optimierungen für $($activeNIC.Vendor)"
                        & $script:PopulateNICStatus
                    } else {
                        [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $($tuneResult.Error)), (ConvertTo-TGFClassicTabText (ConvertTo-TGFClassicTabText "Auto-Tune Fehler")), "OK", "Error")
                        $controls['StatusText'].Text = "Auto-Tune fehlgeschlagen"
                    }
                }
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
                $controls['StatusText'].Text = (ConvertTo-TGFClassicTabText (ConvertTo-TGFClassicTabText "Auto-Tune Fehler"))
            }
        })
    }
    
    foreach($key in 'BtnNICTuneNormal','BtnNICTuneAggressive') {
        if (-not $controls[$key]) {continue}
        $controls[$key].Add_Click({
            try {
                $aggressive=$this.Name -eq 'BtnNICTuneAggressive'
                $dryRun=[bool]$controls['ChkNICDryRun'].IsChecked
                $adapter=Get-TGFRequiredPhysicalAdapter
                if(-not $dryRun){
                    $message=((ConvertTo-TGFClassicTabText "Adapter {0} sichern und Treiber- sowie TCP-Einstellungen ändern? Die Verbindung kann abbrechen.") -f $($adapter.Name))
                    if($aggressive){$message+=(ConvertTo-TGFClassicTabText " Zusätzlich werden RSC und QoS deaktiviert. Die Sicherung erfasst diese beiden Optionen nicht vollständig.")}
                    if([Windows.MessageBox]::Show($message,(ConvertTo-TGFClassicTabText 'Netzwerkadapter'),'YesNo','Warning','No') -ne 'Yes'){return}
                }
                $r=Invoke-TGFAutoTune -Aggressive:$aggressive -DryRun:$dryRun -ExpectedGuid $adapter.InterfaceGuid
                if(-not $r.Success){throw $r.Error}
                $controls['StatusText'].Text=if($dryRun){"Vorschau · $($r.Changes.Count) geplante Änderungen"}else{"$($r.Changes.Count) Änderungen · Sicherung $($r.BackupPath)"}
                & $script:PopulateNICStatus
            } catch { $controls['StatusText'].Text="Adapteränderung nicht abgeschlossen. $_" }
        })
    }

    # 🔥 HARDCORE 10GbE NIC Tuning
    if ($controls['BtnNICHardcore']) {
        $controls['BtnNICHardcore'].Add_Click({
            $result = [System.Windows.MessageBox]::Show(
                (ConvertTo-TGFClassicTabText "Erweiterte Einstellungen für den aktiven physischen Adapter`n`n") +
                (ConvertTo-TGFClassicTabText "Vor dem Schreiben wird der Adapter gesichert. Das Werkzeug ändert TCP-Bestätigungen und verfügbare Empfangs- und Sendepuffer.`n`n") +
                (ConvertTo-TGFClassicTabText "Globale TCP-Einstellungen, Firewall und Multimedia-Planung bleiben unverändert. Adapteränderungen können die Verbindung unterbrechen und müssen nicht schneller sein.`n`n") +
                (ConvertTo-TGFClassicTabText "Fortfahren?"),
                (ConvertTo-TGFClassicTabText "Erweiterte Adapteroptionen"),
                "YesNo",
                "Warning",
                "No"
            )
            
            if ($result -eq "Yes") {
                $dryRun = $controls['ChkNICDryRun'].IsChecked
                $controls['StatusText'].Text = "🔥 Führe Hardcore 10GbE Tuning durch..."
                $controls['BtnNICHardcore'].IsEnabled = $false
                
                try {
                    $hardcoreResult = Invoke-TGFHardcoreNICTuning -DryRun:$dryRun
                    
                    $summary = @()
                    $summary += "SYSTEM: $($hardcoreResult.SystemTweaks.Count) Tweaks"
                    $summary += "TCP STACK: $($hardcoreResult.TCPStackTweaks.Count) Tweaks"
                    $summary += "INTERFACE: $($hardcoreResult.InterfaceTweaks.Count) Tweaks"
                    $summary += "HARDWARE: $($hardcoreResult.HardwareTweaks.Count) Tweaks"
                    
                    if ($hardcoreResult.Success) {
                        $totalTweaks = $hardcoreResult.SystemTweaks.Count + $hardcoreResult.TCPStackTweaks.Count + $hardcoreResult.InterfaceTweaks.Count + $hardcoreResult.HardwareTweaks.Count
                        
                        if ($dryRun) {
                            $controls['StatusText'].Text = "[DRY-RUN] $totalTweaks Hardcore-Tweaks würden angewendet"
                        } else {
                            $controls['StatusText'].Text = "🔥 HARDCORE: $totalTweaks Adapteränderungen angewendet."
                        }
                        
                        $detailMsg = "🔥 HARDCORE 10GbE Tuning " + $(if ($dryRun) { "(DRY-RUN)" } else { (ConvertTo-TGFClassicTabText "ABGESCHLOSSEN") }) + "!`n`n"
                        $detailMsg += (ConvertTo-TGFClassicTabText "Zusammenfassung:`n")
                        $detailMsg += "• $($summary -join "`n• ")`n`n"
                        
                        if ($hardcoreResult.Errors.Count -gt 0) {
                            $detailMsg += ((ConvertTo-TGFClassicTabText "Warnungen:`n• {0}`n`n") -f $($hardcoreResult.Errors -join "`n• "))
                        }
                        
                        if (-not $dryRun) {
                            $detailMsg += ((ConvertTo-TGFClassicTabText "Adaptersicherung · {0}") -f $($hardcoreResult.BackupPath))
                        }
                        
                        [System.Windows.MessageBox]::Show($detailMsg, "HARDCORE 10GbE", "OK", "Information")
                    } else {
                        $controls['StatusText'].Text = "❌ Hardcore Tuning fehlgeschlagen"
                        [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $($hardcoreResult.Errors -join ', ')), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
                    }
                } catch {
                    $controls['StatusText'].Text = "❌ Fehler: $($_.Exception.Message)"
                    [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $($_.Exception.Message)), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
                }
                
                $controls['BtnNICHardcore'].IsEnabled = $true
                & $script:PopulateNICStatus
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
                $reportText += "$($nic.Status): $($nic.Score)`n"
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
    
    if ($controls['BtnNICLatencyTest']) {
        $controls['BtnNICLatencyTest'].Add_Click({
            $controls['StatusText'].Text = "📶 Teste Netzwerk-Latenz..."
            try {
                $result = Test-TGFNetworkLatency -PingCount 10
                
                $msg = "═══ NETZWERK LATENZ TEST ═══`n`n"
                foreach ($r in $result.Results) {
                    $icon = switch ($r.Status) { "Excellent" { "🟢" } "Good" { "🟡" } "Fair" { "🟠" } default { "🔴" } }
                    $msg += "$icon $($r.Target)`n"
                    if ($r.AvgLatency -gt 0) {
                        $msg += "   Avg: $($r.AvgLatency) ms | Jitter: $($r.Jitter) ms`n"
                        $msg += "   Min: $($r.MinLatency) ms | Max: $($r.MaxLatency) ms`n"
                    } else {
                        $msg += "   Status: $($r.Status)`n"
                    }
                }
                $msg += "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
                $msg += ((ConvertTo-TGFClassicTabText "Gesamtstatus: {0}`n") -f $($result.OverallStatus))
                $msg += ((ConvertTo-TGFClassicTabText "Bestes Ziel: {0}`n") -f $($result.BestTarget))
                $msg += "Avg Jitter: $($result.AvgJitter) ms"
                
                [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicTabText "Latenz Test"), "OK", "Information")
                $controls['StatusText'].Text = "Latenz: $($result.OverallStatus) - Jitter: $($result.AvgJitter) ms"
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
            }
        })
    }
    
    if ($controls['BtnNICBackup']) {
        $controls['BtnNICBackup'].Add_Click({
            $controls['StatusText'].Text = "💾 Erstelle NIC-Backup..."
            try {
                $result = Backup-TGFNICSettings
                if ($result.Success) {
                    $msg = (ConvertTo-TGFClassicTabText "✅ NIC-BACKUP ERSTELLT`n`n")
                    $msg += ((ConvertTo-TGFClassicTabText "Pfad: {0}`n") -f $($result.Path))
                    $msg += "Adapter: $($result.AdapterCount)`n`n"
                    
                    $backups = Get-TGFNICBackups
                    if ($backups.Count -gt 0) {
                        $msg += "━━━━━━━━━━━━━━━━━━━━━━━━━━━━`n"
                        $msg += (ConvertTo-TGFClassicTabText "Alle Backups:`n")
                        foreach ($b in $backups | Select-Object -First 5) {
                            $msg += "📁 $($b.FileName)`n"
                        }
                    }
                    
                    [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicTabText "NIC Backup"), "OK", "Information")
                    $controls['StatusText'].Text = "Backup erstellt: $($result.Path)"
                    & $script:PopulateNICStatus
                }
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
            }
        })
    }
    
    if ($controls['BtnNICRestore']) {
        $controls['BtnNICRestore'].Add_Click({
            $backups = Get-TGFNICBackups
            if ($backups.Count -eq 0) {
                [System.Windows.MessageBox]::Show((ConvertTo-TGFClassicTabText "Keine Backups gefunden!`n`nErstelle zuerst ein Backup mit dem Backup-Button."), (ConvertTo-TGFClassicTabText "Kein Backup"), "OK", "Warning")
                return
            }
            
            $msg = (ConvertTo-TGFClassicTabText "Verfügbare Backups:`n`n")
            $i = 1
            foreach ($b in $backups | Select-Object -First 5) {
                $msg += "[$i] $($b.FileName)`n    $($b.Created) | $($b.AdapterCount) Adapter`n"
                $i++
            }
            $msg += (ConvertTo-TGFClassicTabText "`nNeuestes Backup wiederherstellen?")
            
            $result = [System.Windows.MessageBox]::Show($msg, (ConvertTo-TGFClassicTabText "NIC Restore"), "YesNo", "Question")
            if ($result -eq "Yes") {
                $controls['StatusText'].Text = "🔄 Stelle NIC-Einstellungen wieder her..."
                try {
                    $latestBackup = $backups | Select-Object -First 1
                    $restoreResult = Restore-TGFNICSettings -BackupPath $latestBackup.Path
                    
                    if ($restoreResult.Success) {
                        $totalChanges = ($restoreResult.RestoredAdapters | ForEach-Object { $_.Changes.Count } | Measure-Object -Sum).Sum
                        [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "✅ Wiederherstellung abgeschlossen!`n`n{0} Einstellungen wiederhergestellt.`n`nNeustart empfohlen für volle Wirkung.") -f $totalChanges), "Restore Complete", "OK", "Information")
                        $controls['StatusText'].Text = "Restore: $totalChanges Einstellungen wiederhergestellt"
                        & $script:PopulateNICStatus
                    } else {
                        [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $($restoreResult.Error)), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
                    }
                } catch {
                    [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
                }
            }
        })
    }
    
    # 🔗 NIC BONDING / TEAMING - Full Setup Wizard
    if ($controls['BtnNICBonding']) {
        $controls['BtnNICBonding'].Add_Click({
            $controls['StatusText'].Text = "🔗 Starte NIC Bonding Setup..."
            
            try {
                $status = Get-TGFNICBondingStatus
                
                # STEP 1: Check prerequisites
                if (-not $status.HyperVAvailable -and -not $status.LBFOAvailable) {
                    $installMsg = "🔗 NIC BONDING SETUP`n`n"
                    $installMsg += (ConvertTo-TGFClassicTabText "Für NIC Bonding wird Hyper-V benötigt.`n`n")
                    $installMsg += (ConvertTo-TGFClassicTabText "Hyper-V jetzt automatisch installieren?`n`n")
                    $installMsg += (ConvertTo-TGFClassicTabText "⚠️ Erfordert Neustart nach Installation!")
                    
                    $installResult = [System.Windows.MessageBox]::Show($installMsg, (ConvertTo-TGFClassicTabText "Hyper-V Installation"), "YesNo", "Question")
                    
                    if ($installResult -eq "Yes") {
                        $controls['StatusText'].Text = "📦 Installiere Hyper-V..."
                        $controls['BtnNICBonding'].IsEnabled = $false
                        
                        try {
                            Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All -NoRestart -EA Stop
                            
                            [System.Windows.MessageBox]::Show(
                                (ConvertTo-TGFClassicTabText "✅ Hyper-V erfolgreich installiert!`n`n") +
                                (ConvertTo-TGFClassicTabText "⚠️ WICHTIG: PC JETZT NEUSTARTEN!`n`n") +
                                (ConvertTo-TGFClassicTabText "Nach dem Neustart kannst du NIC Bonding nutzen."),
                                (ConvertTo-TGFClassicTabText "Installation abgeschlossen"),
                                "OK",
                                "Information"
                            )
                            $controls['StatusText'].Text = "✅ Hyper-V installiert - Neustart erforderlich!"
                        } catch {
                            [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler bei Installation: {0}") -f $_), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
                            $controls['StatusText'].Text = "❌ Hyper-V Installation fehlgeschlagen"
                        }
                        
                        $controls['BtnNICBonding'].IsEnabled = $true
                        return
                    } else {
                        return
                    }
                }
                
                # STEP 2: Check for bondable NICs
                if ($status.BondableNICs.Count -eq 0) {
                    $noNICMsg = "🔗 NIC BONDING`n`n"
                    $noNICMsg += (ConvertTo-TGFClassicTabText "Keine bondable NICs gefunden!`n`n")
                    $noNICMsg += (ConvertTo-TGFClassicTabText "Für NIC Bonding benötigst du:`n")
                    $noNICMsg += (ConvertTo-TGFClassicTabText "• Mindestens 2 physische NICs`n")
                    $noNICMsg += (ConvertTo-TGFClassicTabText "• Gleiche Geschwindigkeit (z.B. 2x 1 Gbps)`n")
                    $noNICMsg += (ConvertTo-TGFClassicTabText "• Gleicher Media-Typ`n`n")
                    $noNICMsg += (ConvertTo-TGFClassicTabText "Verfügbare NICs:`n")
                    foreach ($nic in $status.AvailableNICs) {
                        $icon = if ($nic.Status -eq 'Up') { "🟢" } else { "🔴" }
                        $noNICMsg += "  $icon $($nic.Name) - $($nic.Speed)`n"
                    }
                    
                    [System.Windows.MessageBox]::Show($noNICMsg, (ConvertTo-TGFClassicTabText "Keine bondable NICs"), "OK", "Warning")
                    return
                }
                
                # STEP 3: Show Setup Wizard
                $setupMsg = "═══ 🔗 NIC BONDING SETUP WIZARD ═══`n`n"
                $setupMsg += (ConvertTo-TGFClassicTabText "BONDABLE NICs GEFUNDEN:`n")
                foreach ($group in $status.BondableNICs) {
                    $setupMsg += "  ⚡ $($group.Count)x $($group.Speed): $($group.NICs -join ', ')`n"
                }
                $setupMsg += "`n"
                $setupMsg += (ConvertTo-TGFClassicTabText "TEAMING-METHODE:`n")
                $setupMsg += "  → " + $(if ($status.HyperVAvailable) { "Hyper-V SET (Switch Embedded Teaming)" } else { "LBFO (Load Balancing Failover)" }) + "`n`n"
                $setupMsg += (ConvertTo-TGFClassicTabText "VORTEILE:`n")
                $setupMsg += (ConvertTo-TGFClassicTabText "  • Höhere Bandbreite (kombiniert)`n  • Redundanz bei Ausfall`n  • Load Balancing`n`n")
                $setupMsg += (ConvertTo-TGFClassicTabText "⚠️ Netzwerk wird kurz unterbrochen!`n`n")
                $setupMsg += (ConvertTo-TGFClassicTabText "Team jetzt erstellen?")
                
                $setupResult = [System.Windows.MessageBox]::Show($setupMsg, "🔗 NIC Bonding Setup", "YesNo", "Question")
                
                if ($setupResult -eq "Yes") {
                    # STEP 4: Configuration Dialog
                    $firstGroup = $status.BondableNICs | Select-Object -First 1
                    
                    # Simple input dialog for team name
                    Add-Type -AssemblyName Microsoft.VisualBasic
                    $teamName = [Microsoft.VisualBasic.Interaction]::InputBox(
                        (ConvertTo-TGFClassicTabText "Team-Name eingeben:`n`nStandard: TGF-Bond0"),
                        (ConvertTo-TGFClassicTabText "Team-Name"),
                        "TGF-Bond0"
                    )
                    
                    if ([string]::IsNullOrWhiteSpace($teamName)) {
                        $controls['StatusText'].Text = "❌ Abgebrochen"
                        return
                    }
                    
                    # Input validation - prevent injection and invalid characters
                    if ($teamName -notmatch '^[a-zA-Z0-9_-]{1,15}$') {
                        [System.Windows.MessageBox]::Show(
                            (ConvertTo-TGFClassicTabText "❌ Ungültiger Team-Name!`n`n") +
                            (ConvertTo-TGFClassicTabText "Erlaubt sind nur:`n") +
                            (ConvertTo-TGFClassicTabText "• Buchstaben (a-z, A-Z)`n") +
                            (ConvertTo-TGFClassicTabText "• Zahlen (0-9)`n") +
                            (ConvertTo-TGFClassicTabText "• Bindestriche und Unterstriche`n") +
                            (ConvertTo-TGFClassicTabText "• Maximal 15 Zeichen"),
                            (ConvertTo-TGFClassicTabText "Validation Fehler"),
                            "OK",
                            "Error"
                        )
                        $controls['StatusText'].Text = "❌ Ungültiger Team-Name"
                        return
                    }
                    
                    # STEP 5: Create Team
                    $controls['StatusText'].Text = "🔗 Erstelle NIC Team '$teamName'..."
                    $controls['BtnNICBonding'].IsEnabled = $false
                    
                    $teamResult = New-TGFNICTeam -TeamName $teamName -Members $firstGroup.NICs -UseHyperVSET:$status.HyperVAvailable
                    
                    if ($teamResult.Success) {
                        $successMsg = (ConvertTo-TGFClassicTabText "✅ NIC TEAM ERFOLGREICH ERSTELLT!`n`n")
                        $successMsg += "═══════════════════════════════════`n"
                        $successMsg += ((ConvertTo-TGFClassicTabText "Team-Name: {0}`n") -f $($teamResult.TeamName))
                        $successMsg += ((ConvertTo-TGFClassicTabText "Methode: {0}`n") -f $($teamResult.Method))
                        $successMsg += "Virtual Adapter: $($teamResult.VirtualAdapter)`n"
                        $successMsg += ((ConvertTo-TGFClassicTabText "Mitglieder: {0}`n") -f $($firstGroup.NICs -join ', '))
                        $successMsg += ((ConvertTo-TGFClassicTabText "Kombinierte Bandbreite: {0} x {1}`n") -f $($firstGroup.Speed),$($firstGroup.Count))
                        $successMsg += "═══════════════════════════════════`n`n"
                        $successMsg += (ConvertTo-TGFClassicTabText "Das Netzwerk läuft jetzt über den gebondeten Adapter!`n`n")
                        $successMsg += (ConvertTo-TGFClassicTabText "💡 TIPP: Teste die Verbindung mit dem Latenz-Test.")
                        
                        [System.Windows.MessageBox]::Show($successMsg, (ConvertTo-TGFClassicTabText "🔗 Team erstellt"), "OK", "Information")
                        $controls['StatusText'].Text = "✅ NIC Team '$teamName' aktiv!"
                        
                        # Refresh NIC status
                        & $script:PopulateNICStatus
                    } else {
                        [System.Windows.MessageBox]::Show(
                            (ConvertTo-TGFClassicTabText "❌ Team-Erstellung fehlgeschlagen!`n`n") +
                            ((ConvertTo-TGFClassicTabText "Fehler: {0}`n`n") -f $($teamResult.Message)) +
                            (ConvertTo-TGFClassicTabText "Mögliche Ursachen:`n") +
                            (ConvertTo-TGFClassicTabText "• NICs sind bereits in Verwendung`n") +
                            (ConvertTo-TGFClassicTabText "• Treiber-Inkompatibilität`n") +
                            (ConvertTo-TGFClassicTabText "• Unzureichende Berechtigungen"),
                            "Fehler",
                            "OK",
                            "Error"
                        )
                        $controls['StatusText'].Text = "❌ Team-Erstellung fehlgeschlagen"
                    }
                    
                    $controls['BtnNICBonding'].IsEnabled = $true
                }
                
            } catch {
                [System.Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Fehler: {0}") -f $_), (ConvertTo-TGFClassicTabText "Fehler"), "OK", "Error")
                $controls['StatusText'].Text = "❌ Fehler bei NIC Bonding Setup"
                $controls['BtnNICBonding'].IsEnabled = $true
            }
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
                $controls['TopologyCCDs'].Text = "CCD-Zuordnung: unbekannt"
                $controls['TopologyHybrid'].Text = "Effizienzklassen: $($topology.EfficiencyClasses -join ', ') (P/E unbekannt)"
                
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
                $reportText += "  Prozessorgruppen: $(@($report.CPUTopology.ProcessorGroups).Count)`n"
                $reportText += "  Effizienzklassen: $($report.CPUTopology.EfficiencyClasses -join ', ')`n"
                $reportText += "  CCD, P-/E- und bevorzugte Kerne: unbekannt`n"
                $reportText += "  $($report.CPUTopology.Note)`n"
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
            $items = @(Get-TGFTweakCatalog | Where-Object { $_.Category -match 'hardcore' })
            $lines = foreach ($item in $items) { "[$($item.Risk)] $($item.Id)  $($item.NameDE)" }
            $controls['HardcoreReportText'].Text = (@('Experimentelle Änderungen einzeln im Katalog prüfen. Keine Änderungen durchgeführt.','') + $lines) -join [Environment]::NewLine
            $controls['StatusText'].Text = (ConvertTo-TGFClassicTabText '{0} Einträge geprüft') -f $items.Count
        })
    }

    if ($controls['BtnApplyAffinity']) {
        $controls['BtnApplyAffinity'].Content = 'Interrupt-Zuordnung einzeln prüfen'
        $controls['BtnApplyAffinity'].Add_Click({
            try {
                $dialog = New-Object System.Windows.Window
                $dialog.Title=ConvertTo-TGFClassicTabText 'Interrupt-Zuordnung pro Gerät'; $dialog.Width=680; $dialog.Height=520; $dialog.MinWidth=520; $dialog.MinHeight=420; $dialog.WindowStartupLocation='CenterOwner'; $dialog.Owner=$Window
                $panel=New-Object System.Windows.Controls.StackPanel; $panel.Margin='18'; $dialog.Content=$panel
                $intro=New-Object System.Windows.Controls.TextBlock; $intro.Text=ConvertTo-TGFClassicTabText 'Ein PCI-Gerät und logische Prozessoren in Gruppe 0 wählen. Nur Systeme mit einer Gruppe werden unterstützt. Die tatsächliche Zuordnung hängt vom Treiber ab.'; $intro.TextWrapping='Wrap'; $panel.Children.Add($intro)|Out-Null
                $pick=New-Object System.Windows.Controls.ComboBox; $pick.Margin='0,12,0,8'; $pick.DisplayMemberPath='Label'; $panel.Children.Add($pick)|Out-Null
                $devices=@(Get-PnpDevice -Status OK -ErrorAction Stop | Where-Object { $_.InstanceId -match '^PCI\\' } | ForEach-Object { [pscustomobject]@{Id=$_.InstanceId;Label=($_.FriendlyName+' · '+$_.InstanceId)} })
                $pick.ItemsSource=$devices
                $hint=New-Object System.Windows.Controls.TextBlock; $hint.Text=ConvertTo-TGFClassicTabText 'Logische Prozessoren als kommagetrennte Nummern eingeben (z. B. 0,2):'; $hint.TextWrapping='Wrap'; $panel.Children.Add($hint)|Out-Null
                $cpu=New-Object System.Windows.Controls.TextBox; $cpu.Margin='0,6,0,8'; $panel.Children.Add($cpu)|Out-Null
                $available=New-Object System.Windows.Controls.TextBlock; $available.TextWrapping='Wrap'; $available.Text='Windows-CPU-Sets: '+(@((Get-TGFCPUTopology).CpuSets | ForEach-Object {"Gruppe $($_.Group): $($_.Logical)"}) -join ', '); $panel.Children.Add($available)|Out-Null
                $result=New-Object System.Windows.Controls.TextBox; $result.IsReadOnly=$true; $result.TextWrapping='Wrap'; $result.VerticalScrollBarVisibility='Auto'; $result.Height=150; $result.Margin='0,10,0,8'; $panel.Children.Add($result)|Out-Null
                $buttons=New-Object System.Windows.Controls.StackPanel; $buttons.Orientation='Horizontal'; $panel.Children.Add($buttons)|Out-Null
                foreach($label in @('Vorschau','Anwenden','Rücknahme')) {
                    $button=New-Object System.Windows.Controls.Button; $button.Tag=$label; $button.Content=ConvertTo-TGFClassicTabText $label; $button.MinWidth=110; $button.Margin='0,0,8,0'; $buttons.Children.Add($button)|Out-Null
                    $button.Add_Click({
                        try {
                            if(!$pick.SelectedItem){throw 'Bitte ein Gerät auswählen.'}
                            if($cpu.Text -notmatch '^\s*\d+(\s*,\s*\d+)*\s*$'){throw 'Bitte logische Prozessoren als Nummern mit Komma angeben.'}
                            $threads=@($cpu.Text.Split(',') | ForEach-Object {[int]$_.Trim()})
                            $preview=Invoke-TGFIndividualInterruptAffinity -DeviceID $pick.SelectedItem.Id -Threads $threads
                            $result.Text=ConvertTo-TGFClassicTabText $preview.Message
                            if(!$preview.Success -or $this.Tag -eq 'Vorschau'){return}
                            $action=if($this.Tag -eq 'Rücknahme'){'Undo'}else{'Apply'}
                            $question=(ConvertTo-TGFClassicTabText $preview.Message)+(ConvertTo-TGFClassicTabText "`n`nDiese konkrete Aktion jetzt ausführen?")
                            if([Windows.MessageBox]::Show($dialog,$question,(ConvertTo-TGFClassicTabText 'Bestätigung'),[Windows.MessageBoxButton]::YesNo,[Windows.MessageBoxImage]::Warning,[Windows.MessageBoxResult]::No) -ne [Windows.MessageBoxResult]::Yes){return}
                            $outcome=Invoke-TGFIndividualInterruptAffinity -DeviceID $pick.SelectedItem.Id -Threads $threads -Action $action -Stamp $preview.Stamp -Confirmed
                            $result.Text=ConvertTo-TGFClassicTabText $outcome.Message
                        } catch { $result.Text=ConvertTo-TGFClassicTabText $_.Exception.Message }
                    }.GetNewClosure())
                }
                [void]$dialog.ShowDialog()
            } catch { [void][Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Geräteauswahl fehlgeschlagen: {0}") -f $_),(ConvertTo-TGFClassicTabText 'Interrupt-Zuordnung'),'OK','Error') }
        })
    }

    if ($controls['BtnDPCLatencyCheck']) {
        $controls['BtnDPCLatencyCheck'].Add_Click({
            $controls['StatusText'].Text = "Measuring sleep scheduling jitter (10 samples)..."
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
                        $controls['StatusText'].Text = "Sleep jitter: $($result.Issues -join '; ')"
                    } else {
                        $controls['StatusText'].Text = "Sleep jitter measurement complete - $($result.Rating)"
                    }
                } catch {
                    $controls['StatusText'].Text = "Sleep jitter error: $_"
                }
            }, [System.Windows.Threading.DispatcherPriority]::Background)
        })
    }
    
    if ($controls['BtnScanMSIX']) {
        $controls['BtnScanMSIX'].Content = 'MSI-Vorgaben anzeigen'
        $controls['BtnScanMSIX'].Add_Click({
            try {
                $devices = @(Get-TGFMSIXStatus)
                $lines = @('PCI-Geräte: Registry-Vorgaben', 'Die aktive Interruptart sowie MSI-/MSI-X-Fähigkeit sind daraus nicht bestimmbar.', '')
                foreach ($dev in $devices) {
                    $lines += "$($dev.Name) [$($dev.Type)]"
                    $lines += "  Geräte-ID: $($dev.DeviceID)"
                    $lines += "  Windows-Fähigkeit: $(if($dev.InterruptCapabilityKnown){'MSI='+$dev.MSISupported+', MSI-X='+$dev.MSIXSupported}else{'unbekannt'}); aktive Interruptart: unbekannt"
                    $lines += "  $($dev.MSIRequested); Affinitätsrichtlinie: $($dev.AffinityPolicy); Maske: $($dev.AffinityMask)"
                    if ($dev.Error) { $lines += "  Lesefehler: $($dev.Error)" }
                }
                $controls['HardcoreReportText'].Text = $lines -join [Environment]::NewLine
                $controls['StatusText'].Text = (ConvertTo-TGFClassicTabText '{0} PCI-Geräte geprüft; aktive Interruptart unbekannt') -f $devices.Count
            } catch { $controls['StatusText'].Text = "PCI-Abfrage fehlgeschlagen: $_" }
        })
    }

    if ($controls['BtnEnableAllMSI']) {
        $controls['BtnEnableAllMSI'].Content = 'MSI-Vorgabe einzeln prüfen'
        $controls['BtnEnableAllMSI'].Add_Click({
            try {
                $dialog=New-Object Windows.Window; $dialog.Title=ConvertTo-TGFClassicTabText 'MSI-Vorgabe pro Gerät'; $dialog.Width=680; $dialog.Height=480; $dialog.MinWidth=520; $dialog.MinHeight=400; $dialog.WindowStartupLocation='CenterOwner'; $dialog.Owner=$Window
                $panel=New-Object Windows.Controls.StackPanel; $panel.Margin='18'; $dialog.Content=$panel
                $intro=New-Object Windows.Controls.TextBlock; $intro.Text=ConvertTo-TGFClassicTabText 'PCI-Gerät und Vorgabe einzeln wählen. Die von Windows gemeldete Fähigkeit belegt nicht die aktuell aktive Interruptart.'; $intro.TextWrapping='Wrap'; $panel.Children.Add($intro)|Out-Null
                $pick=New-Object Windows.Controls.ComboBox; $pick.Margin='0,12,0,8'; $pick.DisplayMemberPath='Label'; $panel.Children.Add($pick)|Out-Null
                $filter=[string]$controls['BtnEnableAllMSI'].Tag
                $pick.ItemsSource=@(Get-PnpDevice -Status OK -ErrorAction Stop | Where-Object {$_.InstanceId -match '^PCI\\' -and (($filter -notin @('GPU','USB')) -or ($filter -eq 'GPU' -and $_.Class -eq 'Display') -or ($filter -eq 'USB' -and $_.Class -eq 'USB'))} | ForEach-Object {[pscustomobject]@{Id=$_.InstanceId;Label=($_.FriendlyName+' · '+$_.InstanceId)}})
                $mode=New-Object Windows.Controls.ComboBox; $mode.ItemsSource=@((ConvertTo-TGFClassicTabText 'MSI anfordern'),(ConvertTo-TGFClassicTabText 'MSI nicht anfordern')); $mode.Margin='0,0,0,8'; $panel.Children.Add($mode)|Out-Null
                $result=New-Object Windows.Controls.TextBox; $result.IsReadOnly=$true; $result.TextWrapping='Wrap'; $result.VerticalScrollBarVisibility='Auto'; $result.Height=180; $panel.Children.Add($result)|Out-Null
                $buttons=New-Object Windows.Controls.StackPanel; $buttons.Orientation='Horizontal'; $buttons.Margin='0,10,0,0'; $panel.Children.Add($buttons)|Out-Null
                foreach($label in @('Vorschau','Anwenden','Rücknahme')) {
                    $button=New-Object Windows.Controls.Button; $button.Tag=$label; $button.Content=ConvertTo-TGFClassicTabText $label; $button.MinWidth=110; $button.Margin='0,0,8,0'; $buttons.Children.Add($button)|Out-Null
                    $button.Add_Click({
                        try {
                            if(!$pick.SelectedItem -or $mode.SelectedIndex -lt 0){throw 'Bitte Gerät und Vorgabe auswählen.'}
                            $enabled=($mode.SelectedIndex -eq 0)
                            $preview=Invoke-TGFIndividualDeviceMSI -DeviceID $pick.SelectedItem.Id -Enable $enabled
                            $result.Text=ConvertTo-TGFClassicTabText $preview.Message
                            if(!$preview.Success -or $this.Tag -eq 'Vorschau'){return}
                            $action=if($this.Tag -eq 'Rücknahme'){'Undo'}else{'Apply'}
                            if($action -eq 'Apply' -and !$preview.CanApply){$result.Text+="`nKein neuer Wert verfügbar. Prüfe Gerätefähigkeit, aktuellen Wert und vorhandene Sicherung.";return}
                            if([Windows.MessageBox]::Show($dialog,((ConvertTo-TGFClassicTabText $preview.Message)+(ConvertTo-TGFClassicTabText "`n`nDiese konkrete Aktion jetzt ausführen?")),(ConvertTo-TGFClassicTabText 'Bestätigung'),[Windows.MessageBoxButton]::YesNo,[Windows.MessageBoxImage]::Warning,[Windows.MessageBoxResult]::No) -ne [Windows.MessageBoxResult]::Yes){return}
                            $outcome=Invoke-TGFIndividualDeviceMSI -DeviceID $pick.SelectedItem.Id -Enable $enabled -Action $action -Stamp $preview.Stamp -Confirmed
                            $result.Text=ConvertTo-TGFClassicTabText $outcome.Message
                        } catch { $result.Text=ConvertTo-TGFClassicTabText $_.Exception.Message }
                    }.GetNewClosure())
                }
                [void]$dialog.ShowDialog()
            } catch {[void][Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Geräteauswahl fehlgeschlagen: {0}") -f $_),'MSI','OK','Error')}
        })
    }

    # ═══════════════════════════════════════════════════════════════════════════════
    # PROFILE MANAGER EVENT HANDLERS
    # ═══════════════════════════════════════════════════════════════════════════════
    
    # Helper function to refresh custom profiles list
    $script:RefreshCustomProfiles = {
        try {
            $customProfiles = @(Get-TGFCustomProfiles)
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
                            $controls['StatusText'].Text = "$($applyResult.SuccessCount) OK, $($applyResult.FailCount) failed, $($applyResult.SkippedCount) skipped"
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
            try {
                $ids = @(foreach ($row in $controls['TweakList'].Items) {
                    $cb = Get-TweakCheckBox $row
                    if ($cb.IsEnabled -and $cb.IsChecked -and $row.Visibility -eq 'Visible') { $cb.Tag }
                })
                if (-not $ids.Count) { throw 'Zuerst Tweaks auswählen.' }
                Add-Type -AssemblyName Microsoft.VisualBasic
                $name = [Microsoft.VisualBasic.Interaction]::InputBox('Name der Auswahl', 'Als Profil speichern')
                if ([string]::IsNullOrWhiteSpace($name)) { return }
                $created = New-TGFCustomProfile -Name $name -TweakIds $ids
                & $script:RefreshCustomProfiles
                $controls['StatusText'].Text = "Gespeichert unter Eigene Profile: $($created.Profile.name)"
            } catch { $controls['StatusText'].Text = "Profil nicht gespeichert. $_" }
        })
    }

    if ($controls['CustomProfilesList']) {
        $controls['CustomProfilesList'].AddHandler([Windows.Controls.Button]::ClickEvent, [Windows.RoutedEventHandler]{
            param($sender, $eventArgs)
            $button = $eventArgs.OriginalSource
            if ($button -isnot [Windows.Controls.Button]) { return }
            $item = $button.DataContext
            try {
                $file = Get-Item -LiteralPath $item.Path -ErrorAction Stop
                if ($file.DirectoryName -ne $script:CustomProfilesPath -or $file.Extension -ne '.json' -or
                    ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Ungültige Profildatei.' }
                $data = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-TGFProfileJson
                if ($data.id -ne $item.Id) { throw 'Profil hat sich geändert. Bitte aktualisieren.' }
                switch ($button.CommandParameter) {
                    'Apply' {
                        $message = @($item.Name, '', ($data.tweaks -join ', '), '', 'Profil anwenden?') -join [Environment]::NewLine
                        if ([Windows.MessageBox]::Show($message,(ConvertTo-TGFClassicTabText 'Profil prüfen'),'YesNo','Question','No') -ne 'Yes') { return }
                        $outcome = Invoke-TGFProfileFromData -ProfileData $data
                        if ($outcome.Success) { $null = Set-TGFActiveProfile -ProfileData $data }
                        $controls['StatusText'].Text = (ConvertTo-TGFClassicTabText '{0} angewendet, {1} Fehler, {2} übersprungen') -f $outcome.SuccessCount,$outcome.FailCount,$outcome.SkippedCount
                        Update-TweakCounters
                    }
                    'Export' {
                        $dialog = New-Object Microsoft.Win32.SaveFileDialog
                        $dialog.Filter = 'TGF Profil (*.json)|*.json'
                        $dialog.FileName = $file.Name
                        if (-not $dialog.ShowDialog()) { return }
                        if ($dialog.FileName -eq $file.FullName) { throw 'Anderen Speicherort auswählen.' }
                        # Only share settings and their name, not local network, hardware or account details.
                        @{ name = $data.name; tweaks = @($data.tweaks); formatVersion = 2 } |
                            ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop
                        $controls['StatusText'].Text = 'Profil exportiert'
                    }
                    'Delete' {
                        if ([Windows.MessageBox]::Show(((ConvertTo-TGFClassicTabText "Profil '{0}' löschen? Die Windows-Einstellungen bleiben unverändert.") -f $($item.Name)),(ConvertTo-TGFClassicTabText "Profil entfernen"),'YesNo','Warning','No') -ne 'Yes') { return }
                        Remove-Item -LiteralPath $file.FullName -ErrorAction Stop
                        $controls['StatusText'].Text = 'Profil entfernt'
                    }
                }
                & $script:RefreshCustomProfiles
            } catch { $controls['StatusText'].Text = "Profilfehler: $_" }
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
