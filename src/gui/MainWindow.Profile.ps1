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
    