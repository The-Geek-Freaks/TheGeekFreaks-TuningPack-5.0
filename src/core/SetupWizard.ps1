#Requires -Version 5.1

<#
.SYNOPSIS
    TGF Tuning Pack 5.0 - Setup Wizard
.DESCRIPTION
    Beginner-friendly wizard that asks questions to determine optimal profile and tweaks.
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
            @{ Id = "displays"; LabelEN = "Multiple monitors"; LabelDE = "Studio mit mehreren Monitoren"; Tags = @("studio") }
            @{ Id = "media"; LabelEN = "Photo and media libraries"; LabelDE = "Dateien und Medienarchiv"; Tags = @("explorer") }
            @{ Id = "precision"; LabelEN = "Precise mouse input"; LabelDE = "Präzise Mauseingabe"; Tags = @("mouse") }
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
        QuestionEN = "Prioritize reducing suggested apps?"
        QuestionDE = "Soll das Profil vor allem App-Vorschläge reduzieren?"
        Options = @(
            @{ Id = "none"; LabelEN = "No, prefer the usage profile"; LabelDE = "Nein, Nutzungsprofil bevorzugen"; Tags = @() }
            @{ Id = "moderate"; LabelEN = "Yes, limit suggestions and automatic installs"; LabelDE = "Ja, Vorschläge und automatische Installationen begrenzen"; Tags = @("debloat") }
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
function Invoke-TGFSmartWizardPlan {
    param([ValidateSet('de','en')][string]$Language='de',[scriptblock]$Ask,[scriptblock]$ProgressCallback)
    $preview=Invoke-TGFSmartOptimization -DryRun
    if(-not $preview.Success -or -not @($preview.Plan).Count){
        Write-Host $(if($Language -eq 'de'){'Keine bestätigbare Auswahl. Es wurde nichts angewendet.'}else{'No selection is ready for confirmation. Nothing was applied.'})
        return @{Success=$false;Cancelled=$false;Preview=$preview;Errors=@($preview.Errors)}
    }
    $approved=@($preview.Plan)
    Write-Host $(if($Language -eq 'de'){'Vorschau der Kennungen:'}else{'Preview of IDs:'})
    foreach($id in $approved){Write-Host "  • $id"}
    $reasons=if($Language -eq 'de'){$preview.Profile.ReasonsDE}else{$preview.Profile.Reasons}
    foreach($reason in $reasons){Write-Host "  • $reason"}
    $prompt=if($Language -eq 'de'){'Diese Auswahl anwenden? [J/N]'}else{'Apply this selection? [Y/N]'}
    $answer=& $Ask $prompt
    if($answer -notmatch '^(?i:y|j|yes|ja)$'){return @{Success=$false;Cancelled=$true;Preview=$preview;Errors=@()}}
    $result=Invoke-TGFSmartOptimization -ApprovedIds $approved -ProgressCallback $ProgressCallback
    if($result.NeedsRestoreConsent){
        Write-Host $result.RestoreMessage
        $prompt=if($Language -eq 'de'){'Windows-Wiederherstellungspunkt nicht bestätigt. Ohne diesen Schutz fortfahren? [J/N]'}else{'Windows restore point not confirmed. Continue without this protection? [Y/N]'}
        $answer=& $Ask $prompt
        if($answer -notmatch '^(?i:y|j|yes|ja)$'){return $result}
        return Invoke-TGFSmartOptimization -ApprovedIds $approved -ProgressCallback $ProgressCallback -AllowWithoutRestorePoint
    }
    return $result
}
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
    $autoDesc = if ($Language -eq 'de') { 'Prüft die Kompatibilität und wendet Sanfter Boost an.' } else { 'Check compatibility and apply Gentle Boost.' }

    $questionsTitle = if ($Language -eq "de") { "Fragen-Wizard" } else { "Question Wizard" }
    $questionsDesc = if ($Language -eq "de") {
        "Beantworte sechs Fragen fuer eine personalisierte Optimierung."
    } else {
        "Answer six questions for personalized optimization."
    }
    
    Write-Host "  $modeQuestion" -ForegroundColor Yellow
    Write-Host "  ─────────────────────────────────────────────────────" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "  [1] 🥋 $autoTitle" -ForegroundColor Green
    Write-Host "      $autoDesc" -ForegroundColor Gray
    Write-Host "      ⏱️ " -NoNewline -ForegroundColor DarkGray
    Write-Host $(if ($Language -eq "de") { "~3-5 Minuten | Mit Vorschau und Bestätigung" } else { "~3-5 minutes | Preview and confirmation" }) -ForegroundColor DarkGray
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
            
            $result = Invoke-TGFSmartWizardPlan -Language $Language -ProgressCallback $progressCallback -Ask {param($prompt) Read-Host $prompt}
            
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
                Write-Host $(if ($Language -eq 'de') { 'Einzelsicherungen und Rücknahme im TGF-Journal prüfen.' } else { 'Review individual backups and undo in the TGF journal.' }) -ForegroundColor DarkGray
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
    }
    
    if ($modeChoice -ne '2') { return @{ Applied = $false; Cancelled = $true } }
    # Option 2: QUESTION WIZARD (Original flow)
    # ═══════════════════════════════════════════════════════════════════════════
    Write-Host ""
    Write-Host "  ╔══════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "  ║        📝 QUESTION WIZARD - PROFILE SELECTION                     ║" -ForegroundColor Cyan
    Write-Host "  ╚══════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
    
    $step = 0
    foreach ($q in $script:WizardQuestions) {
        $step++
        $questionText = if ($Language -eq "de") { $q.QuestionDE } else { $q.QuestionEN }
        
        Write-Host ""
        Write-Host "  [$step/$($script:WizardQuestions.Count)] $questionText" -ForegroundColor Yellow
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
            Write-Warning "Invalid choice. No changes were made."
            return @{ Applied = $false; Cancelled = $true }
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
    
    Get-TGFPreview -ProfileName $selectedProfile.ProfileId -Language $Language | Format-Table Status,Name,Undo -Wrap | Out-Host
    $confirm = Read-Host "Apply this profile now? [J/Y/N]"
    $applied = $false
    if ($confirm -match '^[jy]$') {
        # The list shown to the user is exactly the list passed to the profile engine.
        $outcome = Invoke-TGFProfile -ProfileName $selectedProfile.ProfileId -CreateRestorePoint:($allTags -contains 'restore_point')
        $successCount = $outcome.SuccessCount
        $applied = $outcome.Success
        if (-not $applied) {
            Write-Warning "$($outcome.FailCount) failed, $($outcome.SkippedCount) skipped."
            return @{ Answers = $answers; Tags = $allTags; Profile = $selectedProfile; Applied = $false; Result = $outcome }
        }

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
        if ($reboot -match "^[YyJj]$") {
            Restart-Computer
        }
    } else {
        Write-Host ""
        Write-Host "  Optimization cancelled. You can run the wizard again anytime." -ForegroundColor Yellow
    }
    
    return @{
        Answers = $answers
        Tags = $allTags
        Profile = $selectedProfile
        Applied = $applied
    }
}

# Determine recommended profile based on answers
function Get-RecommendedProfile {
    param(
        [hashtable]$Answers,
        [string[]]$Tags
    )
    
    $profileId = 'SanfterBoost'
    if ($Answers[10] -eq 'moderate') {
        $profileId = if ($Answers[2] -eq 'beginner') { 'PrivacyLight' } else { 'DebloatPro' }
    } elseif ($Answers[1] -eq 'music') { $profileId = 'AudioProduction' }
    elseif ($Answers[1] -eq 'streaming') { $profileId = 'Streaming' }
    elseif ($Answers[1] -eq 'displays') { $profileId = 'Studio' }
    elseif ($Answers[1] -eq 'media') { $profileId = 'FileStudio' }
    elseif ($Answers[1] -eq 'precision') { $profileId = 'Precision' }
    elseif ($Answers[4] -eq 'privacy_max') { $profileId = if ($Answers[2] -eq 'expert') { 'PrivacyHardcore' } else { 'PrivacyLight' } }
    elseif ($Answers[1] -eq 'gaming') {
        $profileId = 'GamingLight'
        if ($Answers[2] -eq 'expert' -and $Answers[9] -eq 'critical' -and $Tags -notcontains 'streaming') {
            $profileId = 'LowLatencyPro'
        }
    } elseif ($Answers[1] -in 'work','workstation' -and $Answers[2] -ne 'beginner') {
        $profileId = 'Workstation'
    }
    $data = Get-TGFProfileDefinition $profileId
    $selectedProfile = @{
        ProfileId = $data.id; Name = $data.name; Description = $data.description; DescriptionDE = $data.descriptionDE
        TweakCount = $data.tweaks.Count; RiskLevel = $data.riskLevel; RequiresReboot = $data.requiresReboot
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
        $exclusions += "TGF-FPS-010-FPS-GAMING"  # Hibernation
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
        
        $results = @(Measure-TGFDNSProviders | ForEach-Object {
            @{ Provider = @{ Name = $_.Key }; AvgLatency = $_.AvgMs }
        })
        if (-not $results.Count) { Write-Warning 'No provider answered all three queries.' }

        if ($results.Count -gt 0) {
            $fastest = $results | Sort-Object AvgLatency | Select-Object -First 1
            
            Write-Host ""
            Write-Host "  [+] Fastest: $($fastest.Provider.Name) ($($fastest.AvgLatency)ms)" -ForegroundColor Green
            
            if ($choice -eq "1") {
                # Auto-apply
                Write-Host "  [*] Applying $($fastest.Provider.Name) DNS..." -ForegroundColor Cyan
                try {
                    $dns = @(Set-TGFDNSProvider -ProviderKey $fastest.Provider.Name)
                    if ($dns.Count -ne 1 -or -not $dns[0].Success) { throw "DNS failed: $($dns.Error)" }
                    Write-Host "  [+] DNS configured!" -ForegroundColor Green
                } catch {
                    Write-Host "  [-] Failed to apply DNS: $($_.Exception.Message)" -ForegroundColor Red
                }
                return @{ Applied = [bool]($dns.Count -eq 1 -and $dns[0].Success); Provider = $fastest.Provider.Name }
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
                        $dns = @(Set-TGFDNSProvider -ProviderKey $selected.Provider.Name)
                        if ($dns.Count -ne 1 -or -not $dns[0].Success) { throw "DNS failed: $($dns.Error)" }
                        Write-Host "  [+] DNS configured!" -ForegroundColor Green
                    } catch {
                        Write-Host "  [-] Failed: $($_.Exception.Message)" -ForegroundColor Red
                    }
                    return @{ Applied = [bool]($dns.Count -eq 1 -and $dns[0].Success); Provider = $selected.Provider.Name }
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
        $statusColor = "Gray"
        Write-Host "  • $($nic.Adapter)" -ForegroundColor White
        Write-Host "    Vendor: $($nic.Vendor) | Treiberangaben erfasst: " -NoNewline -ForegroundColor Gray
        Write-Host "$($nic.Score)" -ForegroundColor $statusColor
    }
    
    Write-Host ""
    Write-Host "  $questionText" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "    [1] Standard Tuning (adapter backup)" -ForegroundColor Green
    Write-Host "    [2] Aggressive (RSC/QoS off, not fully covered by backup)" -ForegroundColor Yellow
    Write-Host "    [3] Skip NIC optimization" -ForegroundColor White
    Write-Host ""
    Write-Host "  Select option (1-3): " -NoNewline -ForegroundColor Cyan
    $choice = Read-Host
    
    if ($choice -in '1','2') {
        $mode=if($choice -eq '2'){'Aggressive'}else{'Standard'}
        $outcome=Invoke-TGFAutoTune -Aggressive:($choice -eq '2')
        if(-not $outcome.Success){Write-Warning $outcome.Error}
        else {Write-Host "  $($outcome.Changes.Count) changes. Backup $($outcome.BackupPath)"}
        return @{Applied=($outcome.Success -and $outcome.Changes.Count -gt 0);Mode=$mode;Changes=$outcome.Changes.Count}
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
            $activation = Set-TGFActivePowerPlan -GUID $result.GUID
            if (-not $activation.Success) { throw $activation.Message }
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
    
    $step = 0
    foreach ($q in $script:WizardQuestions) {
        $step++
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
            Step = $step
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

