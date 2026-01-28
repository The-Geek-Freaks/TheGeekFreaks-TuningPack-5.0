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
    