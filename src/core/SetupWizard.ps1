#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - 10-Question Setup Wizard
.DESCRIPTION
    Beginner-friendly wizard that asks 10 questions to determine optimal profile and tweaks.
.NOTES
    Author: TheGeekFreaks Team
    Version: 5.0.0
#>

$script:WizardRoot = $PSScriptRoot
$script:ModuleRoot = Split-Path -Parent $PSScriptRoot

# Wizard Questions Configuration
$script:WizardQuestions = @(
    @{
        Id = 1
        QuestionEN = "What is your primary use for this computer?"
        QuestionDE = "Was ist dein Hauptverwendungszweck für diesen Computer?"
        Options = @(
            @{ Id = "gaming"; LabelEN = "Gaming"; LabelDE = "Gaming"; Tags = @("gaming", "fps", "latency") }
            @{ Id = "work"; LabelEN = "Work / Productivity"; LabelDE = "Arbeit / Produktivität"; Tags = @("work", "stability") }
            @{ Id = "mixed"; LabelEN = "Mixed (Gaming + Work)"; LabelDE = "Gemischt (Gaming + Arbeit)"; Tags = @("mixed") }
            @{ Id = "streaming"; LabelEN = "Streaming / Content Creation"; LabelDE = "Streaming / Content Creation"; Tags = @("streaming", "encoder") }
            @{ Id = "music"; LabelEN = "Music Production / Audio"; LabelDE = "Musikproduktion / Audio"; Tags = @("audio", "audio_latency", "daw", "asio") }
            @{ Id = "mining"; LabelEN = "Mining / Crypto"; LabelDE = "Mining / Krypto"; Tags = @("mining", "gpu", "power", "stability") }
            @{ Id = "ai_llm"; LabelEN = "AI / LLM / Machine Learning"; LabelDE = "KI / LLM / Machine Learning"; Tags = @("ai", "llm", "gpu", "memory", "cuda") }
            @{ Id = "workstation"; LabelEN = "Workstation (Max Data Transfer)"; LabelDE = "Workstation (Max Datenübertragung)"; Tags = @("workstation", "network", "disk", "memory", "stability") }
        )
    },
    @{
        Id = 2
        QuestionEN = "How experienced are you with Windows tweaking?"
        QuestionDE = "Wie erfahren bist du mit Windows-Tweaking?"
        Options = @(
            @{ Id = "beginner"; LabelEN = "Beginner - Keep it safe"; LabelDE = "Anfänger - Sicher halten"; Tags = @("safe", "beginner") }
            @{ Id = "intermediate"; LabelEN = "Intermediate - Some experience"; LabelDE = "Fortgeschritten - Etwas Erfahrung"; Tags = @("intermediate") }
            @{ Id = "expert"; LabelEN = "Expert - Show me everything"; LabelDE = "Experte - Zeig mir alles"; Tags = @("expert", "experimental") }
        )
    },
    @{
        Id = 3
        QuestionEN = "Is this a Desktop or Laptop?"
        QuestionDE = "Ist dies ein Desktop oder Laptop?"
        Options = @(
            @{ Id = "desktop"; LabelEN = "Desktop PC"; LabelDE = "Desktop PC"; Tags = @("desktop", "power") }
            @{ Id = "laptop"; LabelEN = "Laptop"; LabelDE = "Laptop"; Tags = @("laptop", "battery") }
        )
    },
    @{
        Id = 4
        QuestionEN = "Do you care about Privacy or prefer convenience?"
        QuestionDE = "Ist dir Privatsphäre wichtig oder bevorzugst du Komfort?"
        Options = @(
            @{ Id = "privacy_max"; LabelEN = "Maximum Privacy"; LabelDE = "Maximale Privatsphäre"; Tags = @("privacy", "hardened") }
            @{ Id = "privacy_balanced"; LabelEN = "Balanced"; LabelDE = "Ausgewogen"; Tags = @("privacy", "balanced") }
            @{ Id = "convenience"; LabelEN = "Prefer Convenience"; LabelDE = "Bevorzuge Komfort"; Tags = @("convenience") }
        )
    },
    @{
        Id = 5
        QuestionEN = "What GPU setup do you have?"
        QuestionDE = "Welches GPU-Setup hast du?"
        Options = @(
            @{ Id = "nvidia"; LabelEN = "NVIDIA (dedicated)"; LabelDE = "NVIDIA (dediziert)"; Tags = @("nvidia", "gpu") }
            @{ Id = "amd"; LabelEN = "AMD (dedicated)"; LabelDE = "AMD (dediziert)"; Tags = @("amd", "gpu") }
            @{ Id = "intel"; LabelEN = "Intel (integrated only)"; LabelDE = "Intel (nur integriert)"; Tags = @("intel", "igpu") }
            @{ Id = "hybrid_nvidia"; LabelEN = "Hybrid: Intel/AMD + NVIDIA (Laptop)"; LabelDE = "Hybrid: Intel/AMD + NVIDIA (Laptop)"; Tags = @("nvidia", "hybrid", "optimus", "igpu") }
            @{ Id = "hybrid_amd"; LabelEN = "Hybrid: AMD + AMD (Laptop)"; LabelDE = "Hybrid: AMD + AMD (Laptop)"; Tags = @("amd", "hybrid", "igpu") }
            @{ Id = "multi_gpu"; LabelEN = "Multi-GPU (SLI/CrossFire/NVLink)"; LabelDE = "Multi-GPU (SLI/CrossFire/NVLink)"; Tags = @("multi_gpu", "sli", "nvlink") }
            @{ Id = "unknown"; LabelEN = "I don't know"; LabelDE = "Weiß ich nicht"; Tags = @() }
        )
    },
    @{
        Id = 6
        QuestionEN = "Do you use an Xbox controller?"
        QuestionDE = "Verwendest du einen Xbox Controller?"
        Options = @(
            @{ Id = "yes"; LabelEN = "Yes"; LabelDE = "Ja"; Tags = @("xbox_controller") }
            @{ Id = "no"; LabelEN = "No"; LabelDE = "Nein"; Tags = @("no_xbox") }
        )
    },
    @{
        Id = 7
        QuestionEN = "Do you use a printer regularly?"
        QuestionDE = "Verwendest du regelmäßig einen Drucker?"
        Options = @(
            @{ Id = "yes"; LabelEN = "Yes"; LabelDE = "Ja"; Tags = @("printer") }
            @{ Id = "no"; LabelEN = "No"; LabelDE = "Nein"; Tags = @("no_printer") }
        )
    },
    @{
        Id = 8
        QuestionEN = "What type of storage do you have?"
        QuestionDE = "Welche Art von Speicher hast du?"
        Options = @(
            @{ Id = "nvme"; LabelEN = "NVMe SSD"; LabelDE = "NVMe SSD"; Tags = @("nvme", "ssd") }
            @{ Id = "sata_ssd"; LabelEN = "SATA SSD"; LabelDE = "SATA SSD"; Tags = @("ssd") }
            @{ Id = "hdd"; LabelEN = "HDD (Hard Drive)"; LabelDE = "HDD (Festplatte)"; Tags = @("hdd") }
            @{ Id = "mixed"; LabelEN = "Mixed (SSD + HDD)"; LabelDE = "Gemischt (SSD + HDD)"; Tags = @("ssd", "hdd") }
        )
    },
    @{
        Id = 9
        QuestionEN = "How important is low input latency to you?"
        QuestionDE = "Wie wichtig ist dir niedrige Eingabelatenz?"
        Options = @(
            @{ Id = "critical"; LabelEN = "Critical - Competitive gaming"; LabelDE = "Kritisch - Kompetitives Gaming"; Tags = @("latency", "competitive") }
            @{ Id = "important"; LabelEN = "Important - Casual gaming"; LabelDE = "Wichtig - Casual Gaming"; Tags = @("latency") }
            @{ Id = "not_important"; LabelEN = "Not important"; LabelDE = "Nicht wichtig"; Tags = @() }
        )
    },
    @{
        Id = 10
        QuestionEN = "How much Windows Debloat do you want?"
        QuestionDE = "Wie viel Windows Debloat möchtest du?"
        Options = @(
            @{ Id = "aggressive"; LabelEN = "Aggressive - Remove everything"; LabelDE = "Aggressiv - Alles entfernen"; Tags = @("debloat", "appx", "telemetry") }
            @{ Id = "moderate"; LabelEN = "Moderate - Keep essential apps"; LabelDE = "Moderat - Essentielle Apps behalten"; Tags = @("debloat") }
            @{ Id = "minimal"; LabelEN = "Minimal - Only obvious bloat"; LabelDE = "Minimal - Nur offensichtlicher Bloat"; Tags = @("debloat_light") }
            @{ Id = "none"; LabelEN = "None - Keep everything"; LabelDE = "Keines - Alles behalten"; Tags = @() }
        )
    },
    @{
        Id = 11
        QuestionEN = "Should Windows Defender be kept active?"
        QuestionDE = "Soll Windows Defender aktiv bleiben?"
        Options = @(
            @{ Id = "keep"; LabelEN = "Yes, keep Defender active"; LabelDE = "Ja, Defender aktiv lassen"; Tags = @("keep_defender") }
            @{ Id = "reduce"; LabelEN = "Reduce Defender (less scans)"; LabelDE = "Defender reduzieren (weniger Scans)"; Tags = @("defender_light") }
            @{ Id = "disable"; LabelEN = "Disable Defender (use other AV)"; LabelDE = "Defender deaktivieren (anderes AV)"; Tags = @("disable_defender", "security") }
        )
    },
    @{
        Id = 12
        QuestionEN = "How should Windows Updates be handled?"
        QuestionDE = "Wie sollen Windows Updates behandelt werden?"
        Options = @(
            @{ Id = "auto"; LabelEN = "Automatic (Default)"; LabelDE = "Automatisch (Standard)"; Tags = @() }
            @{ Id = "notify"; LabelEN = "Notify before download"; LabelDE = "Vor Download benachrichtigen"; Tags = @("update_control") }
            @{ Id = "manual"; LabelEN = "Manual only"; LabelDE = "Nur manuell"; Tags = @("update_manual", "update") }
        )
    },
    @{
        Id = 13
        QuestionEN = "Do you need network optimization?"
        QuestionDE = "Brauchst du Netzwerk-Optimierung?"
        Options = @(
            @{ Id = "gaming"; LabelEN = "Yes, for online gaming"; LabelDE = "Ja, für Online-Gaming"; Tags = @("network", "nic", "tcp", "latency") }
            @{ Id = "general"; LabelEN = "Yes, general improvement"; LabelDE = "Ja, generelle Verbesserung"; Tags = @("network", "tcp") }
            @{ Id = "no"; LabelEN = "No, keep default"; LabelDE = "Nein, Standard behalten"; Tags = @() }
        )
    },
    @{
        Id = 14
        QuestionEN = "Is low audio latency important for you?"
        QuestionDE = "Ist niedrige Audio-Latenz wichtig für dich?"
        Options = @(
            @{ Id = "yes"; LabelEN = "Yes, for music/streaming"; LabelDE = "Ja, für Musik/Streaming"; Tags = @("audio", "audio_latency") }
            @{ Id = "gaming"; LabelEN = "Yes, for gaming"; LabelDE = "Ja, für Gaming"; Tags = @("audio", "gaming") }
            @{ Id = "no"; LabelEN = "Not important"; LabelDE = "Nicht wichtig"; Tags = @() }
        )
    },
    @{
        Id = 15
        QuestionEN = "Do you want to enable HARDCORE mode? (Experts only!)"
        QuestionDE = "Möchtest du den HARDCORE-Modus aktivieren? (Nur für Experten!)"
        Options = @(
            @{ Id = "no"; LabelEN = "No - Keep it safe"; LabelDE = "Nein - Sicher bleiben"; Tags = @() }
            @{ Id = "light"; LabelEN = "Light - Some kernel tweaks"; LabelDE = "Leicht - Einige Kernel-Tweaks"; Tags = @("hardcore_light") }
            @{ Id = "full"; LabelEN = "Full HARDCORE - All tweaks (DANGEROUS!)"; LabelDE = "Voller HARDCORE - Alle Tweaks (GEFÄHRLICH!)"; Tags = @("hardcore", "hardcore_kernel", "hardcore_security", "experimental") }
        )
    },
    @{
        Id = 16
        QuestionEN = "Should we create a System Restore Point before applying changes?"
        QuestionDE = "Sollen wir einen Systemwiederherstellungspunkt erstellen?"
        Options = @(
            @{ Id = "yes"; LabelEN = "Yes (Recommended)"; LabelDE = "Ja (Empfohlen)"; Tags = @("restore_point") }
            @{ Id = "no"; LabelEN = "No, skip it"; LabelDE = "Nein, überspringen"; Tags = @() }
        )
    }
)

# Run the wizard in CLI mode
function Start-TGFWizard {
    param(
        [string]$Language = "en"
    )
    
    $answers = @{}
    $allTags = @()
    
    Clear-Host
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "  ║        TGF TUNING PACK 5.0 - SETUP WIZARD                    ║" -ForegroundColor Cyan
    Write-Host "  ║        System Optimization for Everyone                      ║" -ForegroundColor Cyan
    Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
    
    # ═══════════════════════════════════════════════════════════════════════════
    # 🥋 MODE SELECTION: Auto-Tuner vs Questions
    # ═══════════════════════════════════════════════════════════════════════════
    $modeQuestion = if ($Language -eq "de") {
        "Wie moechtest du dein System optimieren?"
    } else {
        "How would you like to optimize your system?"
    }
    
    $autoTitle = if ($Language -eq "de") { "Auto-Tuner (Empfohlen)" } else { "Auto-Tuner (Recommended)" }
    $autoDesc = if ($Language -eq "de") {
        "Scannt dein System automatisch und wendet die optimalen Tweaks an."
    } else {
        "Automatically scans your system and applies optimal tweaks."
    }
    
    $questionsTitle = if ($Language -eq "de") { "Fragen-Wizard" } else { "Question Wizard" }
    $questionsDesc = if ($Language -eq "de") {
        "Beantworte 15 Fragen fuer eine personalisierte Optimierung."
    } else {
        "Answer 15 questions for personalized optimization."
    }
    
    Write-Host "  $modeQuestion" -ForegroundColor Yellow
    Write-Host "  ─────────────────────────────────────────────────────" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "  [1] 🥋 $autoTitle" -ForegroundColor Green
    Write-Host "      $autoDesc" -ForegroundColor Gray
    Write-Host "      ⏱️ " -NoNewline -ForegroundColor DarkGray
    Write-Host $(if ($Language -eq "de") { "~3-5 Minuten | Vollautomatisch" } else { "~3-5 minutes | Fully automatic" }) -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "  [2] 📝 $questionsTitle" -ForegroundColor Cyan
    Write-Host "      $questionsDesc" -ForegroundColor Gray
    Write-Host "      ⏱️ " -NoNewline -ForegroundColor DarkGray
    Write-Host $(if ($Language -eq "de") { "~5-10 Minuten | Interaktiv" } else { "~5-10 minutes | Interactive" }) -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "  " -NoNewline
    Write-Host $(if ($Language -eq "de") { "Auswahl (1-2): " } else { "Select (1-2): " }) -NoNewline -ForegroundColor Cyan
    $modeChoice = Read-Host
    
    # ═══════════════════════════════════════════════════════════════════════════
    # Option 1: AUTO-TUNER (Smart Optimization)
    # ═══════════════════════════════════════════════════════════════════════════
    if ($modeChoice -eq "1") {
        Write-Host ""
        Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Magenta
        Write-Host "  ║     🥋 SMART OPTIMIZATION - AUTO-TUNER                       ║" -ForegroundColor Magenta
        Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Magenta
        Write-Host ""
        
        $confirmText = if ($Language -eq "de") {
            "Der Auto-Tuner wird jetzt:`n" +
            "  • CPU, GPU, RAM und Speicher analysieren`n" +
            "  • Netzwerkadapter scannen`n" +
            "  • Installierte Software erkennen`n" +
            "  • Optimale Tweaks automatisch anwenden`n" +
            "  • Ein Backup erstellen`n`n" +
            "Fortfahren? [J/N]: "
        } else {
            "The Auto-Tuner will now:`n" +
            "  • Analyze CPU, GPU, RAM and storage`n" +
            "  • Scan network adapters`n" +
            "  • Detect installed software`n" +
            "  • Apply optimal tweaks automatically`n" +
            "  • Create a backup`n`n" +
            "Continue? [Y/N]: "
        }
        
        Write-Host $confirmText -ForegroundColor Yellow -NoNewline
        $confirm = Read-Host
        
        if ($confirm -match "^[YyJj]") {
            # Load SystemProbe
            $probePath = Join-Path $script:WizardRoot "SystemProbe.ps1"
            if (Test-Path $probePath) {
                . $probePath
            }
            
            # Run Smart Optimization with progress
            $progressCallback = {
                param($Phase, $Percent, $Detail)
                Write-Host "  [$Percent%] $Phase - $Detail" -ForegroundColor Cyan
            }
            
            $result = Invoke-TGFSmartOptimization -ProgressCallback $progressCallback
            
            Write-Host ""
            if ($result.Success) {
                Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Green
                Write-Host "  ║              ✅ OPTIMIZATION COMPLETE!                       ║" -ForegroundColor Green
                Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Green
                Write-Host ""
                Write-Host "  $(if ($Language -eq 'de') { 'Angewendete Tweaks' } else { 'Applied Tweaks' }): $($result.AppliedTweaks.Count)" -ForegroundColor White
                Write-Host "  $(if ($Language -eq 'de') { 'Uebersprungen' } else { 'Skipped' }): $($result.SkippedTweaks.Count)" -ForegroundColor Gray
                Write-Host ""
                Write-Host "  $(if ($Language -eq 'de') { 'Erkannte Konfiguration' } else { 'Detected Configuration' }):" -ForegroundColor Yellow
                foreach ($reason in $result.Profile.Reasons) {
                    Write-Host "    • $reason" -ForegroundColor Gray
                }
                Write-Host ""
                Write-Host "  $(if ($Language -eq 'de') { 'Backup gespeichert' } else { 'Backup saved' }): $($result.BackupPath)" -ForegroundColor DarkGray
            } else {
                Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Red
                Write-Host "  ║              ❌ ERRORS OCCURRED                              ║" -ForegroundColor Red
                Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Red
                Write-Host ""
                foreach ($err in $result.Errors) {
                    Write-Host "  • $err" -ForegroundColor Red
                }
            }
            
            Write-Host ""
            Write-Host "  $(if ($Language -eq 'de') { 'Druecke Enter zum Beenden...' } else { 'Press Enter to exit...' })" -ForegroundColor DarkGray
            Read-Host
            return $result
        } else {
            Write-Host ""
            Write-Host "  $(if ($Language -eq 'de') { 'Abgebrochen.' } else { 'Cancelled.' })" -ForegroundColor Yellow
            return @{ Success = $false; Cancelled = $true }
        }
    }
    
    # ═══════════════════════════════════════════════════════════════════════════
    # Option 2: QUESTION WIZARD (Original flow)
    # ═══════════════════════════════════════════════════════════════════════════
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "  ║        📝 QUESTION WIZARD - 15 QUESTIONS                     ║" -ForegroundColor Cyan
    Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
    
    foreach ($q in $script:WizardQuestions) {
        $questionText = if ($Language -eq "de") { $q.QuestionDE } else { $q.QuestionEN }
        
        Write-Host ""
        Write-Host "  [$($q.Id)/15] $questionText" -ForegroundColor Yellow
        Write-Host "  ─────────────────────────────────────────────────────" -ForegroundColor DarkGray
        
        $i = 1
        foreach ($opt in $q.Options) {
            $optLabel = if ($Language -eq "de") { $opt.LabelDE } else { $opt.LabelEN }
            Write-Host "    [$i] $optLabel" -ForegroundColor White
            $i++
        }
        
        Write-Host ""
        Write-Host "  Select option (1-$($q.Options.Count)): " -NoNewline -ForegroundColor Cyan
        $choice = Read-Host
        
        # Validate input
        $choiceNum = 0
        if ([int]::TryParse($choice, [ref]$choiceNum) -and $choiceNum -ge 1 -and $choiceNum -le $q.Options.Count) {
            $selectedOption = $q.Options[$choiceNum - 1]
            $answers[$q.Id] = $selectedOption.Id
            $allTags += $selectedOption.Tags
        } else {
            # Default to first option if invalid
            $answers[$q.Id] = $q.Options[0].Id
            $allTags += $q.Options[0].Tags
            Write-Host "  Invalid input, defaulting to: $($q.Options[0].LabelEN)" -ForegroundColor Yellow
        }
    }
    
    # Analyze answers and determine profile
    $selectedProfile = Get-RecommendedProfile -Answers $answers -Tags $allTags
    
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Green
    Write-Host "  ║                    WIZARD COMPLETE!                          ║" -ForegroundColor Green
    Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Green
    Write-Host ""
    Write-Host "  Based on your answers, we recommend:" -ForegroundColor White
    Write-Host ""
    Write-Host "  Profile: " -NoNewline -ForegroundColor Cyan
    Write-Host $selectedProfile.Name -ForegroundColor Yellow
    Write-Host "  Description: $($selectedProfile.Description)" -ForegroundColor Gray
    Write-Host "  Tweaks: $($selectedProfile.TweakCount) tweaks will be applied" -ForegroundColor Gray
    Write-Host "  Risk Level: $($selectedProfile.RiskLevel)" -ForegroundColor Gray
    Write-Host ""
    
    # Show excluded tweaks based on answers
    if ($allTags -contains "xbox_controller") {
        Write-Host "  Note: Xbox controller services will be kept enabled" -ForegroundColor DarkYellow
    }
    if ($allTags -contains "printer") {
        Write-Host "  Note: Print Spooler will be kept enabled" -ForegroundColor DarkYellow
    }
    if ($allTags -notcontains "expert") {
        Write-Host "  Note: Experimental tweaks are hidden (Beginner/Intermediate mode)" -ForegroundColor DarkYellow
    }
    
    Write-Host ""
    Write-Host "  Apply this profile now? [Y/N]: " -NoNewline -ForegroundColor Cyan
    $confirm = Read-Host
    
    if ($confirm -match "^[Yy]") {
        # Create restore point if requested
        if ($allTags -contains "restore_point") {
            Write-Host ""
            Write-Host "  [*] Creating restore point..." -ForegroundColor Cyan
            $rp = New-TGFRestorePoint -Description "TGF5 Wizard - Before Optimization"
            if ($rp.Success) {
                Write-Host "  [+] Restore point created" -ForegroundColor Green
            }
        }
        
        # ═══════════════════════════════════════════════════════════════
        # ULTRA INSTINCT: Dynamic Tweak Selection
        # ═══════════════════════════════════════════════════════════════
        
        Write-Host ""
        Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Magenta
        Write-Host "  ║          ULTRA INSTINCT MODE - DYNAMIC OPTIMIZATION          ║" -ForegroundColor Magenta
        Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Magenta
        
        $exclusions = Get-ExclusionsFromTags -Tags $allTags
        $experienceLevel = $answers[2]  # beginner, intermediate, expert
        
        # Get dynamically selected tweaks based on ALL user tags
        Write-Host ""
        Write-Host "  [*] Analyzing 1500+ tweaks based on your answers..." -ForegroundColor Cyan
        $dynamicTweaks = Get-DynamicTweakSelection -UserTags $allTags -Exclusions $exclusions -ExperienceLevel $experienceLevel
        
        Write-Host "  [+] Found $($dynamicTweaks.Count) matching tweaks for your configuration!" -ForegroundColor Green
        
        # Show breakdown by category
        $byCategory = $dynamicTweaks | Group-Object { $_.Tweak.Category }
        Write-Host ""
        Write-Host "  Breakdown:" -ForegroundColor White
        foreach ($cat in $byCategory | Sort-Object Count -Descending | Select-Object -First 8) {
            Write-Host "    • $($cat.Name): $($cat.Count) tweaks" -ForegroundColor Gray
        }
        
        Write-Host ""
        Write-Host "  [*] Applying $($dynamicTweaks.Count) optimizations..." -ForegroundColor Cyan
        
        $successCount = 0
        $failCount = 0
        $progressInterval = [Math]::Max(1, [Math]::Floor($dynamicTweaks.Count / 20))
        
        for ($i = 0; $i -lt $dynamicTweaks.Count; $i++) {
            $item = $dynamicTweaks[$i]
            $tweak = $item.Tweak
            
            # Show progress every N tweaks
            if ($i % $progressInterval -eq 0) {
                $pct = [Math]::Round(($i / $dynamicTweaks.Count) * 100)
                Write-Host "`r  [$pct%] Applying tweaks... ($i/$($dynamicTweaks.Count))" -NoNewline -ForegroundColor Cyan
            }
            
            try {
                $result = Invoke-TGFApply -Tweak $tweak -Silent
                if ($result.Success) {
                    $successCount++
                } else {
                    $failCount++
                }
            } catch {
                $failCount++
            }
        }
        
        Write-Host "`r  [100%] Tweaks applied!                              " -ForegroundColor Green
        Write-Host ""
        Write-Host "  ✅ $successCount succeeded | ❌ $failCount failed" -ForegroundColor White
        
        # ═══════════════════════════════════════════════════════════════
        # DNS Speed Test (if network optimization requested)
        # ═══════════════════════════════════════════════════════════════
        
        if ($allTags -contains "network" -or $allTags -contains "gaming" -or $allTags -contains "latency") {
            $dnsResult = Invoke-WizardDNSTest -Language $Language
        }
        
        # ═══════════════════════════════════════════════════════════════
        # NIC Tuning (if network optimization requested)
        # ═══════════════════════════════════════════════════════════════
        
        if ($allTags -contains "network" -or $allTags -contains "nic" -or $allTags -contains "latency") {
            $nicResult = Invoke-WizardNICTuning -Language $Language
        }
        
        # ═══════════════════════════════════════════════════════════════
        # Power Plan (always offer for gaming/performance users)
        # ═══════════════════════════════════════════════════════════════
        
        if ($allTags -contains "gaming" -or $allTags -contains "streaming" -or $allTags -contains "power" -or $allTags -contains "latency") {
            $powerResult = Invoke-WizardPowerPlan -Language $Language -UserTags $allTags
        }
        
        # ═══════════════════════════════════════════════════════════════
        # Final Summary
        # ═══════════════════════════════════════════════════════════════
        
        Write-Host ""
        Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Green
        Write-Host "  ║              OPTIMIZATION COMPLETE!                          ║" -ForegroundColor Green
        Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Green
        Write-Host ""
        Write-Host "  Summary:" -ForegroundColor White
        Write-Host "    • Tweaks Applied: $successCount" -ForegroundColor Green
        if ($dnsResult.Applied) {
            Write-Host "    • DNS: $($dnsResult.Provider)" -ForegroundColor Green
        }
        if ($nicResult.Applied) {
            Write-Host "    • NIC Tuning: $($nicResult.Mode) ($($nicResult.Changes) changes)" -ForegroundColor Green
        }
        if ($powerResult.Applied) {
            Write-Host "    • Power Plan: $($powerResult.Plan)" -ForegroundColor Green
        }
        
        Write-Host ""
        Write-Host "  ⚠ A reboot is recommended to apply all changes." -ForegroundColor Yellow
        Write-Host "  Reboot now? [Y/N]: " -NoNewline -ForegroundColor Cyan
        $reboot = Read-Host
        if ($reboot -match "^[Yy]") {
            Restart-Computer -Force
        }
    } else {
        Write-Host ""
        Write-Host "  Optimization cancelled. You can run the wizard again anytime." -ForegroundColor Yellow
    }
    
    return @{
        Answers = $answers
        Tags = $allTags
        Profile = $selectedProfile
        Applied = ($confirm -match "^[Yy]")
    }
}

# Determine recommended profile based on answers
function Get-RecommendedProfile {
    param(
        [hashtable]$Answers,
        [string[]]$Tags
    )
    
    $selectedProfile = @{
        ProfileId = "SanfterBoost"
        Name = "Sanfter Boost (Gentle Boost)"
        Description = "Safe, minimal optimizations for beginners"
        TweakCount = 10
        RiskLevel = "Safe"
        RequiresReboot = $false
    }
    
    # Determine based on use case and experience
    $useCase = $Answers[1]
    $experience = $Answers[2]
    # $isDesktop = $Answers[3] -eq "desktop"
    $privacyLevel = $Answers[4]
    $latencyImportance = $Answers[9]
    
    if ($experience -eq "expert") {
        if ($useCase -eq "gaming" -and $latencyImportance -eq "critical") {
            $selectedProfile = @{
                ProfileId = "LowLatencyPro"
                Name = "Low-Latency Pro"
                Description = "Aggressive latency optimization for competitive gaming"
                TweakCount = 22
                RiskLevel = "Fast"
                RequiresReboot = $true
            }
        } elseif ($privacyLevel -eq "privacy_max") {
            $selectedProfile = @{
                ProfileId = "DebloatPro"
                Name = "Debloat Pro"
                Description = "Extensive debloat with privacy focus"
                TweakCount = 18
                RiskLevel = "Fast"
                RequiresReboot = $true
            }
        } else {
            $selectedProfile = @{
                ProfileId = "LowLatencyPro"
                Name = "Low-Latency Pro"
                Description = "Full performance optimization for experts"
                TweakCount = 22
                RiskLevel = "Fast"
                RequiresReboot = $true
            }
        }
    } elseif ($experience -eq "intermediate") {
        if ($useCase -eq "gaming") {
            $selectedProfile = @{
                ProfileId = "GamingLight"
                Name = "Gaming Light"
                Description = "Gaming focused, balanced risk"
                TweakCount = 13
                RiskLevel = "Safe"
                RequiresReboot = $true
            }
        } elseif ($privacyLevel -eq "privacy_max") {
            $selectedProfile = @{
                ProfileId = "PrivacyLight"
                Name = "Privacy Light"
                Description = "Privacy without breaking things"
                TweakCount = 10
                RiskLevel = "Safe"
                RequiresReboot = $false
            }
        } else {
            $selectedProfile = @{
                ProfileId = "GamingLight"
                Name = "Gaming Light"
                Description = "Balanced optimization for intermediate users"
                TweakCount = 13
                RiskLevel = "Safe"
                RequiresReboot = $true
            }
        }
    } else {
        # Beginner
        if ($useCase -eq "gaming") {
            $selectedProfile = @{
                ProfileId = "GamingLight"
                Name = "Gaming Light"
                Description = "Safe gaming optimizations for beginners"
                TweakCount = 13
                RiskLevel = "Safe"
                RequiresReboot = $true
            }
        } elseif ($privacyLevel -eq "privacy_max") {
            $selectedProfile = @{
                ProfileId = "PrivacyLight"
                Name = "Privacy Light"
                Description = "Safe privacy tweaks"
                TweakCount = 10
                RiskLevel = "Safe"
                RequiresReboot = $false
            }
        } else {
            $selectedProfile = @{
                ProfileId = "SanfterBoost"
                Name = "Sanfter Boost"
                Description = "Gentle, safe optimizations"
                TweakCount = 10
                RiskLevel = "Safe"
                RequiresReboot = $false
            }
        }
    }
    
    return $selectedProfile
}

# Get tweak exclusions based on user answers
function Get-ExclusionsFromTags {
    param(
        [string[]]$Tags
    )
    
    $exclusions = @()
    
    # If using Xbox controller, don't disable Xbox services
    if ($Tags -contains "xbox_controller") {
        $exclusions += "TGF-DEB-003"  # Xbox Game Save
        $exclusions += "TGF-DEB-004"  # Xbox Accessory Service
    }
    
    # If using printer, don't disable spooler
    if ($Tags -contains "printer") {
        $exclusions += "TGF-DEB-008"  # Print Spooler
    }
    
    # If laptop, don't disable power-related services
    if ($Tags -contains "laptop") {
        $exclusions += "TGF-FPS-010"  # Hibernation
    }
    
    # If HDD, don't disable SysMain (Superfetch)
    if ($Tags -contains "hdd" -and $Tags -notcontains "ssd") {
        $exclusions += "TGF-LAT-008"  # SysMain
    }
    
    return $exclusions
}

# ═══════════════════════════════════════════════════════════════════════════════
# ULTRA INSTINCT: Dynamic Tweak Selection from 1500+ Tweaks
# ═══════════════════════════════════════════════════════════════════════════════

function Get-DynamicTweakSelection {
    param(
        [string[]]$UserTags,
        [string[]]$Exclusions,
        [string]$ExperienceLevel = "beginner"
    )
    
    $catalog = Get-TGFTweakCatalog
    $selectedTweaks = @()
    
    # Define tag priority weights
    $tagWeights = @{
        "gaming" = @("fps", "latency", "input", "mouse", "gpu", "directx", "hags", "fso", "gamemode")
        "streaming" = @("encoder", "obs", "audio", "gpu", "network", "priority")
        "audio" = @("audio_latency", "daw", "asio", "mmcss", "priority")
        "work" = @("stability", "memory", "disk", "network")
        "privacy" = @("telemetry", "tracking", "cortana", "advertising", "diagnostics")
        "latency" = @("timer", "interrupt", "dpc", "isr", "polling", "csrss")
        "network" = @("tcp", "nic", "nagle", "dns", "qos", "rss")
        "debloat" = @("appx", "bloatware", "services", "scheduled_tasks")
        "nvidia" = @("nvidia", "nv", "cuda", "gsync")
        "amd" = @("amd", "radeon", "freesync")
        "ssd" = @("trim", "prefetch", "superfetch")
        "memory" = @("memory", "pagefile", "ram", "cache")
    }
    
    # Expand user tags with related tags
    $expandedTags = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($tag in $UserTags) {
        [void]$expandedTags.Add($tag)
        if ($tagWeights.ContainsKey($tag)) {
            foreach ($related in $tagWeights[$tag]) {
                [void]$expandedTags.Add($related)
            }
        }
    }
    
    # Determine max risk level based on experience
    $maxRisk = switch ($ExperienceLevel) {
        "beginner" { "Safe" }
        "intermediate" { "Fast" }
        "expert" { "Experimental" }
        default { "Safe" }
    }
    
    $riskOrder = @{ "Safe" = 1; "Fast" = 2; "Experimental" = 3 }
    $maxRiskValue = $riskOrder[$maxRisk]
    
    foreach ($tweak in $catalog) {
        # Skip if in exclusions
        if ($Exclusions -contains $tweak.Id) { continue }
        
        # Skip if risk too high
        $tweakRiskValue = $riskOrder[$tweak.Risk.ToString()]
        if ($tweakRiskValue -gt $maxRiskValue) { continue }
        
        # Check if tweak matches any user tags
        $tweakTags = $tweak.Tags
        if (-not $tweakTags) { continue }
        
        $matchScore = 0
        foreach ($tweakTag in $tweakTags) {
            if ($expandedTags.Contains($tweakTag)) {
                $matchScore++
            }
        }
        
        # Include tweak if it has at least one matching tag
        if ($matchScore -gt 0) {
            $selectedTweaks += @{
                Tweak = $tweak
                Score = $matchScore
            }
        }
    }
    
    # Sort by match score (best matches first)
    $selectedTweaks = $selectedTweaks | Sort-Object -Property Score -Descending
    
    return $selectedTweaks
}

# ═══════════════════════════════════════════════════════════════════════════════
# DNS Speed Test with Auto-Select
# ═══════════════════════════════════════════════════════════════════════════════

function Invoke-WizardDNSTest {
    param([string]$Language = "en")
    
    $questionText = if ($Language -eq "de") {
        "Soll ein DNS-Speedtest durchgeführt werden, um den schnellsten DNS-Server zu finden?"
    } else {
        "Would you like to run a DNS speed test to find the fastest DNS server?"
    }
    
    Write-Host ""
    Write-Host "  ════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host "  🌐 DNS OPTIMIZATION" -ForegroundColor Cyan
    Write-Host "  ════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  $questionText" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "    [1] Yes, test and auto-select fastest" -ForegroundColor White
    Write-Host "    [2] Yes, test but let me choose" -ForegroundColor White
    Write-Host "    [3] Skip DNS optimization" -ForegroundColor White
    Write-Host ""
    Write-Host "  Select option (1-3): " -NoNewline -ForegroundColor Cyan
    $choice = Read-Host
    
    if ($choice -eq "1" -or $choice -eq "2") {
        Write-Host ""
        Write-Host "  [*] Testing DNS servers..." -ForegroundColor Cyan
        
        $dnsProviders = @(
            @{ Name = "Cloudflare"; Primary = "1.1.1.1"; Secondary = "1.0.0.1" }
            @{ Name = "Google"; Primary = "8.8.8.8"; Secondary = "8.8.4.4" }
            @{ Name = "Quad9"; Primary = "9.9.9.9"; Secondary = "149.112.112.112" }
            @{ Name = "OpenDNS"; Primary = "208.67.222.222"; Secondary = "208.67.220.220" }
            @{ Name = "AdGuard"; Primary = "94.140.14.14"; Secondary = "94.140.15.15" }
        )
        
        $results = @()
        foreach ($provider in $dnsProviders) {
            $times = @()
            for ($i = 0; $i -lt 3; $i++) {
                $ping = Test-Connection -ComputerName $provider.Primary -Count 1 -ErrorAction SilentlyContinue
                if ($ping) {
                    $times += $ping.ResponseTime
                }
            }
            
            if ($times.Count -gt 0) {
                $avg = ($times | Measure-Object -Average).Average
                $results += @{
                    Provider = $provider
                    AvgLatency = [math]::Round($avg, 1)
                }
                Write-Host "      $($provider.Name): $([math]::Round($avg, 1))ms" -ForegroundColor White
            } else {
                Write-Host "      $($provider.Name): Timeout" -ForegroundColor Red
            }
        }
        
        if ($results.Count -gt 0) {
            $fastest = $results | Sort-Object AvgLatency | Select-Object -First 1
            
            Write-Host ""
            Write-Host "  [+] Fastest: $($fastest.Provider.Name) ($($fastest.AvgLatency)ms)" -ForegroundColor Green
            
            if ($choice -eq "1") {
                # Auto-apply
                Write-Host "  [*] Applying $($fastest.Provider.Name) DNS..." -ForegroundColor Cyan
                try {
                    Set-TGFDNSProvider -ProviderName $fastest.Provider.Name
                    Write-Host "  [+] DNS configured!" -ForegroundColor Green
                } catch {
                    Write-Host "  [-] Failed to apply DNS: $($_.Exception.Message)" -ForegroundColor Red
                }
                return @{ Applied = $true; Provider = $fastest.Provider.Name }
            } else {
                # Let user choose
                Write-Host ""
                Write-Host "  Select provider to apply:" -ForegroundColor Yellow
                $i = 1
                foreach ($r in ($results | Sort-Object AvgLatency)) {
                    Write-Host "    [$i] $($r.Provider.Name) - $($r.AvgLatency)ms" -ForegroundColor White
                    $i++
                }
                Write-Host "    [0] Skip" -ForegroundColor Gray
                Write-Host ""
                Write-Host "  Choice: " -NoNewline -ForegroundColor Cyan
                $userChoice = Read-Host
                
                if ($userChoice -match "^\d+$" -and [int]$userChoice -ge 1 -and [int]$userChoice -le $results.Count) {
                    $selected = ($results | Sort-Object AvgLatency)[[int]$userChoice - 1]
                    Write-Host "  [*] Applying $($selected.Provider.Name) DNS..." -ForegroundColor Cyan
                    try {
                        Set-TGFDNSProvider -ProviderName $selected.Provider.Name
                        Write-Host "  [+] DNS configured!" -ForegroundColor Green
                    } catch {
                        Write-Host "  [-] Failed: $($_.Exception.Message)" -ForegroundColor Red
                    }
                    return @{ Applied = $true; Provider = $selected.Provider.Name }
                }
            }
        }
    }
    
    return @{ Applied = $false; Provider = $null }
}

# ═══════════════════════════════════════════════════════════════════════════════
# NIC Tuning Offer
# ═══════════════════════════════════════════════════════════════════════════════

function Invoke-WizardNICTuning {
    param([string]$Language = "en")
    
    $questionText = if ($Language -eq "de") {
        "Soll die Netzwerkkarte für niedrige Latenz optimiert werden?"
    } else {
        "Would you like to optimize your network adapter for low latency?"
    }
    
    Write-Host ""
    Write-Host "  ════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host "  🌐 NIC (Network Adapter) OPTIMIZATION" -ForegroundColor Cyan
    Write-Host "  ════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host ""
    
    # Show detected NICs
    $report = Get-TGFNICTuningReport
    foreach ($nic in $report) {
        $statusColor = if ($nic.ScorePercent -ge 80) { "Green" } elseif ($nic.ScorePercent -ge 50) { "Yellow" } else { "Red" }
        Write-Host "  • $($nic.Adapter)" -ForegroundColor White
        Write-Host "    Vendor: $($nic.Vendor) | Score: " -NoNewline -ForegroundColor Gray
        Write-Host "$($nic.Score)" -ForegroundColor $statusColor
    }
    
    Write-Host ""
    Write-Host "  $questionText" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "    [1] Standard Tuning (Safe)" -ForegroundColor Green
    Write-Host "    [2] Ultra Instinct Tuning (Aggressive)" -ForegroundColor Yellow
    Write-Host "    [3] Skip NIC optimization" -ForegroundColor White
    Write-Host ""
    Write-Host "  Select option (1-3): " -NoNewline -ForegroundColor Cyan
    $choice = Read-Host
    
    if ($choice -eq "1") {
        Write-Host "  [*] Applying standard NIC tuning..." -ForegroundColor Cyan
        $results = Invoke-TGFUltraNICTuning
        $changes = ($results | ForEach-Object { $_.Changes.Count } | Measure-Object -Sum).Sum
        Write-Host "  [+] $changes optimizations applied!" -ForegroundColor Green
        return @{ Applied = $true; Mode = "Standard"; Changes = $changes }
    } elseif ($choice -eq "2") {
        Write-Host "  [*] Applying Ultra Instinct NIC tuning..." -ForegroundColor Yellow
        $results = Invoke-TGFUltraNICTuning -Aggressive
        $changes = ($results | ForEach-Object { $_.Changes.Count } | Measure-Object -Sum).Sum
        Write-Host "  [+] $changes aggressive optimizations applied!" -ForegroundColor Green
        return @{ Applied = $true; Mode = "Aggressive"; Changes = $changes }
    }
    
    return @{ Applied = $false; Mode = $null; Changes = 0 }
}

# ═══════════════════════════════════════════════════════════════════════════════
# Power Plan Recommendation
# ═══════════════════════════════════════════════════════════════════════════════

function Invoke-WizardPowerPlan {
    param(
        [string]$Language = "en",
        [string[]]$UserTags
    )
    
    # Recommend based on tags
    $recommended = "TGF-Balanced"
    if ($UserTags -contains "competitive" -or $UserTags -contains "latency") {
        $recommended = "TGF-LowLatency"
    } elseif ($UserTags -contains "gaming" -and $UserTags -contains "desktop") {
        $recommended = "TGF-UltraPerformance"
    } elseif ($UserTags -contains "streaming" -or $UserTags -contains "encoder") {
        $recommended = "TGF-Streaming"
    }
    
    $questionText = if ($Language -eq "de") {
        "Soll ein optimierter Power Plan erstellt werden?"
    } else {
        "Would you like to create an optimized power plan?"
    }
    
    Write-Host ""
    Write-Host "  ════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host "  ⚡ POWER PLAN OPTIMIZATION" -ForegroundColor Cyan
    Write-Host "  ════════════════════════════════════════════════════════════" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  $questionText" -ForegroundColor Yellow
    Write-Host ""
    
    $recText = if ($recommended -eq "TGF-LowLatency") { "[RECOMMENDED for Competitive]" }
               elseif ($recommended -eq "TGF-UltraPerformance") { "[RECOMMENDED for Desktop Gaming]" }
               elseif ($recommended -eq "TGF-Streaming") { "[RECOMMENDED for Streaming]" }
               else { "[RECOMMENDED]" }
    
    Write-Host "    [1] Ultra Performance - Max power, no sleep $( if ($recommended -eq 'TGF-UltraPerformance') { $recText } )" -ForegroundColor $(if ($recommended -eq 'TGF-UltraPerformance') { "Green" } else { "White" })
    Write-Host "    [2] Low Latency Gaming - Competitive focus $( if ($recommended -eq 'TGF-LowLatency') { $recText } )" -ForegroundColor $(if ($recommended -eq 'TGF-LowLatency') { "Green" } else { "White" })
    Write-Host "    [3] Balanced Gaming - Power efficient $( if ($recommended -eq 'TGF-Balanced') { $recText } )" -ForegroundColor $(if ($recommended -eq 'TGF-Balanced') { "Green" } else { "White" })
    Write-Host "    [4] Streaming - Encoder optimized $( if ($recommended -eq 'TGF-Streaming') { $recText } )" -ForegroundColor $(if ($recommended -eq 'TGF-Streaming') { "Green" } else { "White" })
    Write-Host "    [5] Skip power plan" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  Select option (1-5): " -NoNewline -ForegroundColor Cyan
    $choice = Read-Host
    
    $planMap = @{
        "1" = "TGF-UltraPerformance"
        "2" = "TGF-LowLatency"
        "3" = "TGF-Balanced"
        "4" = "TGF-Streaming"
    }
    
    if ($planMap.ContainsKey($choice)) {
        $planName = $planMap[$choice]
        Write-Host "  [*] Creating $planName power plan..." -ForegroundColor Cyan
        $result = New-TGFPowerPlan -PresetName $planName
        if ($result.Success) {
            Set-TGFActivePowerPlan -GUID $result.GUID
            Write-Host "  [+] Power plan created and activated!" -ForegroundColor Green
            return @{ Applied = $true; Plan = $planName }
        } else {
            Write-Host "  [-] Failed: $($result.Message)" -ForegroundColor Red
        }
    }
    
    return @{ Applied = $false; Plan = $null }
}

# GUI version of wizard (for WPF integration)
function Get-WizardQuestionsForGUI {
    param([string]$Language = "en")
    
    $questions = @()
    
    foreach ($q in $script:WizardQuestions) {
        $questionText = if ($Language -eq "de") { $q.QuestionDE } else { $q.QuestionEN }
        
        $options = @()
        foreach ($opt in $q.Options) {
            $optLabel = if ($Language -eq "de") { $opt.LabelDE } else { $opt.LabelEN }
            $options += @{
                Id = $opt.Id
                Label = $optLabel
                Tags = $opt.Tags
            }
        }
        
        $questions += @{
            Id = $q.Id
            Question = $questionText
            Options = $options
        }
    }
    
    return $questions
}

# Export functions (only when loaded as module)
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'Start-TGFWizard',
        'Get-RecommendedProfile',
        'Get-ExclusionsFromTags',
        'Get-WizardQuestionsForGUI',
        'Get-DynamicTweakSelection',
        'Invoke-WizardDNSTest',
        'Invoke-WizardNICTuning',
        'Invoke-WizardPowerPlan'
    )
}

