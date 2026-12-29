#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Interactive Onboarding Tour
.DESCRIPTION
    First-time user tutorial with step-by-step guidance
#>

function Show-TGFOnboardingTour {
    param(
        [Parameter(Mandatory)]
        [hashtable]$Controls,
        [string]$Language = "de"
    )
    
    $tourSteps = if ($Language -eq "de") {
        @(
            @{
                Title = "Willkommen bei TGF Tuning Pack 5.0!"
                Message = "Lass mich dir die wichtigsten Features zeigen.`n`nDieser Guide dauert nur 60 Sekunden."
                HighlightControl = $null
                Action = "Start"
            },
            @{
                Title = "🥋 Smart Optimization"
                Message = "Der schnellste Weg zu optimieren:`n`n1. Klicke auf diesen Button`n2. System wird gescannt`n3. Optimale Tweaks werden automatisch angewendet`n`nPerfekt für Einsteiger!"
                HighlightControl = "BtnSmartOptimize"
                Action = "Highlight"
            },
            @{
                Title = "🔧 Tweaks Tab"
                Message = "Für Profis: Manuelle Tweak-Auswahl`n`n• Toggle-Switches für direktes An/Aus`n• Kategorien für bessere Übersicht`n• Kompatibilitäts-Check inklusive"
                HighlightControl = "TabTweaks"
                Action = "SwitchTab"
            },
            @{
                Title = "🌐 NIC Tuner"
                Message = "Netzwerk-Optimierung:`n`n🚀 AUTO-TUNE: One-Click für aktiven Adapter`n🔥 HARDCORE: Kernel-Level für 10GbE`n🔗 BONDING: Link Aggregation"
                HighlightControl = "TabNIC"
                Action = "SwitchTab"
            },
            @{
                Title = "📊 Benchmarks"
                Message = "Messe deine Performance:`n`n1. Benchmark VOR Tweaks`n2. Tweaks anwenden`n3. Benchmark NACH Tweaks`n4. Vergleichen!`n`nSichtbar im Task Manager!"
                HighlightControl = "TabBenchmark"
                Action = "SwitchTab"
            },
            @{
                Title = "Tour abgeschlossen!"
                Message = "Du bist bereit!`n`nTipp: Starte mit Smart Optimization oder dem Easy Wizard.`n`nViel Erfolg beim Tweaken! 🚀"
                HighlightControl = $null
                Action = "Finish"
            }
        )
    } else {
        @(
            @{
                Title = "Welcome to TGF Tuning Pack 5.0!"
                Message = "Let me show you the key features.`n`nThis guide takes only 60 seconds."
                HighlightControl = $null
                Action = "Start"
            },
            @{
                Title = "🥋 Smart Optimization"
                Message = "The fastest way to optimize:`n`n1. Click this button`n2. System gets scanned`n3. Optimal tweaks applied automatically`n`nPerfect for beginners!"
                HighlightControl = "BtnSmartOptimize"
                Action = "Highlight"
            },
            @{
                Title = "🔧 Tweaks Tab"
                Message = "For pros: Manual tweak selection`n`n• Toggle switches for direct on/off`n• Categories for better overview`n• Compatibility check included"
                HighlightControl = "TabTweaks"
                Action = "SwitchTab"
            },
            @{
                Title = "🌐 NIC Tuner"
                Message = "Network optimization:`n`n🚀 AUTO-TUNE: One-click for active adapter`n🔥 HARDCORE: Kernel-level for 10GbE`n🔗 BONDING: Link aggregation"
                HighlightControl = "TabNIC"
                Action = "SwitchTab"
            },
            @{
                Title = "📊 Benchmarks"
                Message = "Measure your performance:`n`n1. Benchmark BEFORE tweaks`n2. Apply tweaks`n3. Benchmark AFTER tweaks`n4. Compare!`n`nVisible in Task Manager!"
                HighlightControl = "TabBenchmark"
                Action = "SwitchTab"
            },
            @{
                Title = "Tour completed!"
                Message = "You're ready!`n`nTip: Start with Smart Optimization or Easy Wizard.`n`nHappy tweaking! 🚀"
                HighlightControl = $null
                Action = "Finish"
            }
        )
    }
    
    $currentStep = 0
    $tourActive = $true
    
    while ($tourActive -and $currentStep -lt $tourSteps.Count) {
        $step = $tourSteps[$currentStep]
        
        # Show dialog
        $result = [System.Windows.MessageBox]::Show(
            $step.Message,
            "$($currentStep + 1)/$($tourSteps.Count) - $($step.Title)",
            $(if ($currentStep -eq $tourSteps.Count - 1) { "OK" } else { "OKCancel" }),
            "Information"
        )
        
        if ($result -eq "Cancel") {
            $tourActive = $false
            break
        }
        
        # Perform action
        if ($step.Action -eq "SwitchTab" -and $step.HighlightControl) {
            $tabControl = $Controls['MainTabControl']
            $tab = $Controls[$step.HighlightControl]
            if ($tab -and $tabControl) {
                $tabControl.SelectedItem = $tab
                Start-Sleep -Milliseconds 300
            }
        }
        
        $currentStep++
    }
    
    # Mark tour as completed
    $settingsPath = Join-Path $env:LOCALAPPDATA "TGF5\settings.json"
    if (Test-Path $settingsPath) {
        try {
            $settings = Get-Content $settingsPath -Raw | ConvertFrom-Json
            $settings | Add-Member -NotePropertyName "onboardingCompleted" -NotePropertyValue $true -Force
            $settings | ConvertTo-Json | Set-Content $settingsPath -Encoding UTF8
        } catch { }
    }
}

# Export
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function 'Show-TGFOnboardingTour'
}
