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
        $controls['BtnApplyAffinity'].Content = 'Interrupt-Zuordnung einzeln prüfen'
        $controls['BtnApplyAffinity'].Add_Click({
            try {
                $dialog = New-Object System.Windows.Window
                $dialog.Title='Interrupt-Zuordnung pro Gerät'; $dialog.Width=680; $dialog.Height=520; $dialog.MinWidth=520; $dialog.MinHeight=420; $dialog.WindowStartupLocation='CenterOwner'; $dialog.Owner=$Window
                $panel=New-Object System.Windows.Controls.StackPanel; $panel.Margin='18'; $dialog.Content=$panel
                $intro=New-Object System.Windows.Controls.TextBlock; $intro.Text='Ein PCI-Gerät und logische Prozessoren in Gruppe 0 wählen. Nur Systeme mit einer Gruppe werden unterstützt. Die tatsächliche Zuordnung hängt vom Treiber ab.'; $intro.TextWrapping='Wrap'; $panel.Children.Add($intro)|Out-Null
                $pick=New-Object System.Windows.Controls.ComboBox; $pick.Margin='0,12,0,8'; $pick.DisplayMemberPath='Label'; $panel.Children.Add($pick)|Out-Null
                $devices=@(Get-PnpDevice -Status OK -ErrorAction Stop | Where-Object { $_.InstanceId -match '^PCI\\' } | ForEach-Object { [pscustomobject]@{Id=$_.InstanceId;Label=($_.FriendlyName+' · '+$_.InstanceId)} })
                $pick.ItemsSource=$devices
                $hint=New-Object System.Windows.Controls.TextBlock; $hint.Text='Logische Prozessoren als kommagetrennte Nummern eingeben (z. B. 0,2):'; $hint.TextWrapping='Wrap'; $panel.Children.Add($hint)|Out-Null
                $cpu=New-Object System.Windows.Controls.TextBox; $cpu.Margin='0,6,0,8'; $panel.Children.Add($cpu)|Out-Null
                $available=New-Object System.Windows.Controls.TextBlock; $available.TextWrapping='Wrap'; $available.Text='Windows-CPU-Sets: '+(@((Get-TGFCPUTopology).CpuSets | ForEach-Object {"Gruppe $($_.Group): $($_.Logical)"}) -join ', '); $panel.Children.Add($available)|Out-Null
                $result=New-Object System.Windows.Controls.TextBox; $result.IsReadOnly=$true; $result.TextWrapping='Wrap'; $result.VerticalScrollBarVisibility='Auto'; $result.Height=150; $result.Margin='0,10,0,8'; $panel.Children.Add($result)|Out-Null
                $buttons=New-Object System.Windows.Controls.StackPanel; $buttons.Orientation='Horizontal'; $panel.Children.Add($buttons)|Out-Null
                foreach($label in @('Vorschau','Anwenden','Rücknahme')) {
                    $button=New-Object System.Windows.Controls.Button; $button.Content=$label; $button.MinWidth=110; $button.Margin='0,0,8,0'; $buttons.Children.Add($button)|Out-Null
                    $button.Add_Click({
                        try {
                            if(!$pick.SelectedItem){throw 'Bitte ein Gerät auswählen.'}
                            if($cpu.Text -notmatch '^\s*\d+(\s*,\s*\d+)*\s*$'){throw 'Bitte logische Prozessoren als Nummern mit Komma angeben.'}
                            $threads=@($cpu.Text.Split(',') | ForEach-Object {[int]$_.Trim()})
                            $preview=Invoke-TGFIndividualInterruptAffinity -DeviceID $pick.SelectedItem.Id -Threads $threads
                            $result.Text=$preview.Message
                            if(!$preview.Success -or $this.Content -eq 'Vorschau'){return}
                            $action=if($this.Content -eq 'Rücknahme'){'Undo'}else{'Apply'}
                            $question=$preview.Message+"`n`nDiese konkrete Aktion jetzt ausführen?"
                            if([Windows.MessageBox]::Show($dialog,$question,'Bestätigung',[Windows.MessageBoxButton]::YesNo,[Windows.MessageBoxImage]::Warning,[Windows.MessageBoxResult]::No) -ne [Windows.MessageBoxResult]::Yes){return}
                            $outcome=Invoke-TGFIndividualInterruptAffinity -DeviceID $pick.SelectedItem.Id -Threads $threads -Action $action -Stamp $preview.Stamp -Confirmed
                            $result.Text=$outcome.Message
                        } catch { $result.Text=$_.Exception.Message }
                    }.GetNewClosure())
                }
                [void]$dialog.ShowDialog()
            } catch { [void][Windows.MessageBox]::Show("Geräteauswahl fehlgeschlagen: $_",'Interrupt-Zuordnung','OK','Error') }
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
        $controls['BtnScanMSIX'].Content = 'MSI-Vorgaben anzeigen'
        $controls['BtnScanMSIX'].Add_Click({
            try {
                $devices = @(Get-TGFMSIXStatus)
                $lines = @('PCI-Geräte: Registry-Vorgaben', 'Die aktive Interruptart sowie MSI-/MSI-X-Fähigkeit sind daraus nicht bestimmbar.', '')
                foreach ($dev in $devices) {
                    $lines += "$($dev.Name) [$($dev.Type)]"
                    $lines += "  Geräte-ID: $($dev.DeviceID)"
                    $lines += "  $($dev.MSIRequested); Affinitätsrichtlinie: $($dev.AffinityPolicy); Maske: $($dev.AffinityMask)"
                    if ($dev.Error) { $lines += "  Lesefehler: $($dev.Error)" }
                }
                $controls['HardcoreReportText'].Text = $lines -join [Environment]::NewLine
                $controls['StatusText'].Text = "$($devices.Count) PCI-Geräte geprüft; aktive Interruptart unbekannt"
            } catch { $controls['StatusText'].Text = "PCI-Abfrage fehlgeschlagen: $_" }
        })
    }

    if ($controls['BtnEnableAllMSI']) {
        $controls['BtnEnableAllMSI'].Content = 'Hinweise zu MSI'
        $controls['BtnEnableAllMSI'].Add_Click({
            [void][System.Windows.MessageBox]::Show('MSISupported ist eine Registry-Vorgabe und belegt weder die Gerätefähigkeit noch die tatsächlich aktive Interruptart. Die frühere Massenänderung ist gesperrt. Es wurde nichts geändert.', 'MSI / MSI-X', 'OK', 'Information')
            $controls['StatusText'].Text = 'Keine MSI-Massenänderung durchgeführt'
        })
    }

