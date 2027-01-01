#Requires -Version 5.1
# This module never executes free-form catalog commands. Only known reversible operations enter quick apply.
function Get-TGFPlanRows {
    [CmdletBinding()]
    param([array]$Catalog, [hashtable]$Compatibility, [string[]]$ActiveIds, [hashtable]$TargetOwners, [string]$Language = '')
    if(-not $Language){$Language=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'en'}else{'de'}}
    $de = $Language -eq 'de'
    $translate = !$de -and ('TgfLanguage' -as [type]) -and [TgfLanguage]::English
    $active = @{}
    foreach ($id in $ActiveIds) { $active[$id] = $true }
    if ($null -eq $TargetOwners) { $TargetOwners = Get-TGFActiveTargets -Catalog $Catalog -ActiveIds $ActiveIds }
    $serviceMap = $null
    $memoryState = $null
    foreach ($tweak in $Catalog) {
        $id = $tweak.Id
        $name = if ($de -and $tweak.NameDE) { $tweak.NameDE } else { $tweak.Name }
        $description = if ($de -and $tweak.DescriptionDE) { $tweak.DescriptionDE } else { $tweak.Description }
        $command = $tweak.ApplyCommand
        $risk = $tweak.Risk.ToString()
        $kind = 'Catalog'
        $state = 'Pro'
        $targetKeys = @()
        $detail = @()
        $supported = $false
        $service = Get-TGFServicePlan $command
        $registry = @(Get-TGFRegistryPlan $command)
        $check = Test-TGFTweakCompatibility -TweakId $id -CompatibilityResult $Compatibility
        try {
            if ($registry.Count) {
                $kind = 'Registry'
                $state = 'Set'
                foreach ($target in $registry) {
                    $targetKeys += "$($target.Path)\$($target.Name)"
                    $current = Read-TGFRegistryValue $target
                    $from = if ($current.Exists) { "$($current.Value) [$($current.Kind)]" } else { '∅' }
                    $to = if ($target.Exists) { "$($target.Value) [$($target.Kind)]" } else { '∅' }
                    $detail += "$($target.Path) · $($target.Name)    $from → $to"
                    if (-not (Test-TGFRegistryEqual $current $target)) { $state = 'Ready' }
                }
                $supported = $true
                if (!$active[$id] -and $id -match '^TGF-502-(CHROME|EDGE)-' -and $current.Exists -and $state -ne 'Set') {
                    $state='Conflict'
                    $supported=$false
                    $detail += if($de){'Eine vorhandene Browser-Richtlinie hat Vorrang.'}else{'An existing browser policy takes precedence.'}
                }
            } elseif ($service) {
                $kind = 'Service'
                $targetKeys += "service/$($service.Name)"
                if ($null -eq $serviceMap) {
                    $serviceMap = @{}
                    try {
                        foreach ($instance in Get-CimInstance Win32_Service -Property Name,StartMode,State,AcceptStop -ErrorAction Stop) {
                            $serviceMap[$instance.Name] = $instance
                        }
                    } catch { Write-Verbose $_ }
                }
                $current = $serviceMap[$service.Name]
                if ($current -and !(Test-TGFServiceStopSupported $current) -and !$active[$id]) {
                    $state='Unavailable'
                    $detail += if($de){"$($service.Name) · Der Dienst akzeptiert derzeit keinen Stopp."}else{"$($service.Name) · This service cannot be stopped right now."}
                } elseif ($current) {
                    $state = if ($current.State -eq 'Stopped' -and $current.StartMode -eq $service.StartupType) { 'Set' } else { 'Ready' }
                    $detail += "$($service.Name)    $($current.State) / $($current.StartMode) → Stopped / $($service.StartupType)"
                    $supported = $true
                } else { $state = 'Unavailable' }
            } elseif ($id -cmatch '^TGF-BIOS-0(0[1-9]|1[0-5])$') {
                $kind='Report'
                $state='Report'
                $detail+='Hardware Doctor · BIOS / UEFI'
            } elseif ($command -match '-MMAgent ' -and ($memory=Get-TGFMemoryTargetPlan $id $command)) {
                $kind='MemoryTarget'
                $targetKeys+="memory/$($memory.Name)"
                if(!$memoryState){$memoryState=Get-TGFMemoryState}
                $enabled=$memoryState.($memory.Name)
                $state=if($enabled -eq $memory.Enabled){'Set'}else{'Ready'}
                $on=if($de){'Ein'}else{'On'}
                $off=if($de){'Aus'}else{'Off'}
                $detail+="$($memory.Name)    $(if($enabled){$on}else{$off}) → $(if($memory.Enabled){$on}else{$off})"
                $detail+=if($de){'Gilt für alle Konten. Nach einem Neustart erneut messen.'}else{'Applies to all accounts. Repeat the test after a restart.'}
                $supported=$true
            } elseif ($task = Get-TGFTaskTargetPlan $command) {
                $kind = 'TaskTarget'
                $targetKeys += "task/$($task.Path)"
                $taskState = Get-TGFTaskTargetState $task
                $detail += $task.Path
                if (!$taskState -or $taskState.Running) {
                    $state='Unavailable'
                    $detail += if($taskState){if($de){'Aufgabe läuft.'}else{'Task is running.'}}elseif($de){'Aufgabe fehlt.'}else{'Task is missing.'}
                } else {
                    $state=if($taskState.Enabled){'Ready'}else{'Set'}
                    $detail += if($taskState.Enabled){if($de){'Aktiviert → deaktiviert'}else{'Enabled → disabled'}}elseif($de){'Bereits deaktiviert'}else{'Already disabled'}
                    $supported=$true
                }
            } elseif ($power = Get-TGFPowerTargetPlan $command) {
                $kind = 'PowerTarget'
                $powerState = Get-TGFPowerTargetState $power
                $state = 'Set'
                foreach($pt in $powerState.Targets){
                    $targetKeys += "power/$($pt.Mode)/$($pt.Group)/$($pt.Guid)"
                    $detail += "$($pt.Mode) · $($pt.Guid)   $($pt.Value) → $($pt.Wanted)"
                    if($pt.Value -ne $pt.Wanted){$state='Ready'}
                }
                $supported = $true
            } elseif ($command -eq 'Set-TGFMouseFix') {
                $kind = 'Mouse'
                $supported = $true
                $scale = Get-TGFDisplayScale
                $curve = @(Get-TGFMousePlan $scale)
                foreach ($target in $curve) { $targetKeys += "$($target.Path)\$($target.Name)" }
                $state = if (Test-TGFRegistryPlan $curve) { 'Set' } else { 'Ready' }
                $detail += "Windows $scale % · TGF X/Y · 6/11"
                $supported = $true
            } elseif ($command -eq 'Set-TGFUltimatePlan') {
                $kind = 'Power'
                $targetKeys += 'power/active'
                $state = if (Test-TGFUltimatePlan) { 'Set' } else { 'Ready' }
                $detail += 'Windows → Ultimate Performance'
                $supported = $true
            } elseif ($command -match '^\s*Write-Host\b') {
                $kind = 'Guide'
                $state = 'Manual'
                $detail += ($command -replace '^Write-Host\s+', '').Trim("'")
            } else {
                $detail += $command
            }
        } catch { $state = 'Unavailable'; $detail += $_.Exception.Message }
        if (-not $tweak.IsApplicable()) {
            $state = 'OS'
            if ($tweak.MinWindows11Build) { $detail += "Windows 10 ≥ $($tweak.MinBuild) · Windows 11 ≥ $($tweak.MinWindows11Build)" }
            elseif ($tweak.MinBuild) { $detail += if($de){"Ab Windows-Build $($tweak.MinBuild)"}else{"Requires Windows build $($tweak.MinBuild) or later"} }
            if ($tweak.MinRevision) { $detail += if($de){"Ab Revision $($tweak.MinRevision) auf den Builds $($tweak.RevisionBuilds -join ', ')"}else{"Requires revision $($tweak.MinRevision) or later on builds $($tweak.RevisionBuilds -join ', ')"} }
            if ($tweak.Editions) { $detail += $(if($de){'Editionen: '}else{'Editions: '}) + ($tweak.Editions -join ', ') }
        }
        elseif (-not $Compatibility.Success -or -not $check.Safe) { $state = 'Conflict'; $detail += $check.Reasons }
        elseif ($supported -and ($risk -eq 'Experimental' -or $tweak.Recommendation -eq 'NotRecommended' -or
                $tweak.Category -match 'security|hardcore|defender|mitigation|firewall|kernel|bcd|underground')) { $state = 'Pro' }
        if ($tweak.Quality.Blocked) { $state = 'Blocked' }
        $canUndo = $supported -and $active.ContainsKey($id)
        foreach ($key in $targetKeys) {
            if ($TargetOwners[$key] -and $TargetOwners[$key] -ne $id) {
                $detail += if($de){"Dieses Ziel gehört zu $($TargetOwners[$key]). Zuerst diesen Eintrag zurücknehmen."}else{"Undo $($TargetOwners[$key]) first. It controls this setting."}
                $state = 'Conflict'
            }
        }
        if ($canUndo) {
            $canUndo = switch ($kind) {
                'MemoryTarget' { (Read-TGFMemoryTargetSnapshot $memory.Name).Id -ceq $id }
                'TaskTarget' { Test-Path -LiteralPath (Join-Path $script:TGFTaskTargetFolder "$id.json") -PathType Leaf }
                'PowerTarget' { Test-Path -LiteralPath (Join-Path $script:TGFPowerTargetFolder "$id.json") -PathType Leaf }
                'Power' { Test-Path -LiteralPath (Get-TGFUltimateStatePath) -PathType Leaf }
                'Service' {
                    $saved = Read-TGFServiceSnapshot (Join-Path $env:LOCALAPPDATA "TGF5\service-state\$($service.Name).json")
                    [bool]($saved -and $saved.Id -eq $id -and $saved.Name -eq $service.Name -and $saved.AppliedType -eq $service.StartupType)
                }
                default { Test-Path -LiteralPath (Join-Path $script:Config.BackupPath "$id.clixml") -PathType Leaf }
            }
            $state = if ($canUndo) { 'Active' } else { 'Missing' }
        }
        $word = if ($de) {
            switch ($state) {
                'Report' { 'Bericht' } 'Blocked' { 'Gesperrt' } 'Missing' { 'Ohne Sicherung' } 'Ready' { 'Bereit' } 'Set' { 'Bereits gesetzt' } 'Conflict' { 'Konflikt' } 'Active' { 'Im Journal' }
                'OS' { 'Version / Edition' } 'Unavailable' { 'Nicht verfügbar' } 'Manual' { 'Anleitung' } default { 'Profi-Modus' }
            }
        } else {
            switch($state){
                'Missing' {'No backup'} 'Set' {'Already set'} 'Active' {'In journal'}
                'OS' {'Version / edition'} 'Pro' {'Advanced mode'} 'Manual' {'Guide'} default {$state}
            }
        }
        $qualityLabel=$tweak.Quality.Label
        $qualityReason=$tweak.Quality.Reason
        if($translate){
            $qualityLabel=[TgfLanguage]::Text($qualityLabel)
            $qualityReason=[TgfLanguage]::Text($qualityReason)
        }
        [pscustomobject]@{
            Id = $id; Name = $name; Description = if ($tweak.Quality.Blocked -and $qualityReason) { $qualityReason } else { $description }; Category = $tweak.Category; Risk = $risk
            Mark = ''
            RiskLabel = if($de){
                switch ($risk) { 'Safe' { 'Niedrig' } 'Fast' { 'Erhöht' } default { 'Hoch' } }
            }else{
                switch ($risk) { 'Safe' { 'Low' } 'Fast' { 'Elevated' } default { 'High' } }
            }
            State = $state; Status = $word; Kind = $kind; CanApply = ($state -eq 'Ready' -and $supported)
            CanUndo = $canUndo; Targets = $targetKeys; Reboot = $tweak.RequiresReboot
            Detail = ($detail -join [Environment]::NewLine); Tweak = $tweak
            QualityLabel = $qualityLabel; QualityReason = $qualityReason
            CanonicalId = $tweak.Quality.CanonicalId
            SearchText = "$id $($tweak.Quality.Label) $($tweak.Quality.Siblings -join ' ') $($tweak.Name) $($tweak.NameDE) $($tweak.Tags -join ' ') $($tweak.Category) $description"
        }
    }
}

function Resolve-TGFSelection {
    param([string[]]$Ids, [array]$Rows, [switch]$Undo)
    $known = @{}
    foreach ($row in $Rows) { $known[$row.Id] = $row }
    $seen = @{}
    $targets = @{}
    $plan = @()
    foreach ($id in $Ids) {
        $row = $known[$id]
        if (-not $row -or $seen.ContainsKey($id)) { throw "Unbekannte oder doppelte Kennung $id" }
        $seen[$id] = $true
        if (($Undo -and -not $row.CanUndo) -or (-not $Undo -and -not $row.CanApply)) {
            throw "$id · $($row.Status)"
        }
        foreach ($key in $row.Targets) {
            if ($targets.ContainsKey($key)) { throw "Gleiches Ziel bei $id und $($targets[$key]). Bitte nur einen Eintrag wählen." }
            $targets[$key] = $id
        }
        $plan += $row
    }
    if (-not $plan.Count) { throw 'Keine passenden Einträge ausgewählt.' }
    $plan
}

function Invoke-TGFReviewedSelection {
    param([string[]]$Ids, [switch]$Undo)
    # Re-evaluate the exact IDs after elevation. The launching process cannot pass commands or paths.
    Assert-TGFWriteAccess
    Add-Type -AssemblyName PresentationFramework
    $all = @(Get-TGFTweakCatalog)
    $catalog = @($all | Where-Object { $Ids -contains $_.Id })
    $active = @(Get-TGFAppliedTweaks) + @(Get-TGFRecoveryIds)
    $owners = Get-TGFActiveTargets $all $active
    $english = (('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    $rows = @(Get-TGFPlanRows -TargetOwners $owners -Catalog $catalog -Compatibility (Get-TGFSystemCompatibility) -ActiveIds $active -Language $(if($english){'en'}else{'de'}))
    $plan = @(Resolve-TGFSelection -Ids $Ids -Rows $rows -Undo:$Undo)
    $action = if ($Undo) { 'Zurücknehmen' } else { 'Anwenden' }
    if (-not (Confirm-TGFPlan -Action $action -Plan $plan -Undo:$Undo)) { return 4 }
    if (-not $Undo) { Assert-TGFBatchTargets -Catalog $all -Ids $Ids }
    $TGFChangeSession = [guid]::NewGuid().ToString('N')
    $completed = @()
    $failures = @()
    $cleanupWarnings = @()
    foreach ($row in $plan) {
        try {
            $entry = if ($Undo) { Invoke-TGFUndo $row.Tweak } else { Invoke-TGFApply $row.Tweak }
            if (-not $entry.Success) { throw $entry.Error }
            $line=Get-TGFRollbackCleanupLine -Id $row.Id -Result $entry
            if($line){$cleanupWarnings += $line}
            $completed += $row.Id
        } catch { $failures += "$($row.Id) · $_" }
    }
    $result = if($english){"$($completed.Count) succeeded, $($failures.Count) failed."}else{"$($completed.Count) erfolgreich, $($failures.Count) fehlgeschlagen."}
    if ($failures.Count) { $result += [Environment]::NewLine + ($failures -join [Environment]::NewLine) }
    if ($cleanupWarnings.Count) { $result += [Environment]::NewLine + ($cleanupWarnings -join [Environment]::NewLine) }
    $actionLabel=if($english){if($Undo){'Undo'}else{'Apply'}}else{$action}
    [Windows.MessageBox]::Show($result, "TGF 5.0.2 · $actionLabel", 'OK', $(if ($failures.Count -or $cleanupWarnings.Count) { 'Warning' } else { 'Information' })) | Out-Null
    if ($failures.Count) { return 3 }
    return 0
}

function Confirm-TGFPlan {
    param([string]$Action, [array]$Plan, [switch]$Undo)
    Add-Type -AssemblyName PresentationFramework
    $review = New-Object Windows.Window
    $english = (('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    $actionLabel = if($english){if($Undo){'Undo'}else{'Apply'}}else{$Action}
    $review.Title = "TGF 5.0.2 · $actionLabel"
    $review.Width = 740
    $review.Height = 520
    $review.WindowStartupLocation = 'CenterScreen'
    $review.Background = '#131318'
    $box = New-Object Windows.Controls.DockPanel
    $box.Margin = '22'
    $review.Content = $box
    $button = New-Object Windows.Controls.Button
    $button.Content = "$actionLabel ($($plan.Count))"
    $button.Height = 42
    $button.Margin = '0,14,0,0'
    $button.Background = '#7c3aed'
    $button.Foreground = 'White'
    $button.Add_Click({ $review.DialogResult = $true })
    [Windows.Controls.DockPanel]::SetDock($button, 'Bottom')
    $null = $box.Children.Add($button)
    $text = New-Object Windows.Controls.TextBox
    $text.IsReadOnly = $true
    $text.TextWrapping = 'Wrap'
    $text.VerticalScrollBarVisibility = 'Auto'
    $text.FontSize = 14
    $text.Background = '#1c1c24'
    $text.Foreground = '#f6f5ff'
    $text.Padding = '14'
    $lines = foreach ($row in $plan) {
        "$($row.Name) · $($row.Id) · $($row.RiskLabel)"
        if ($Undo) { if($english){'Restore the backed-up state'}else{'Gesicherten Zustand wiederherstellen'} } else { $row.Detail }
        if ($row.Reboot) { if($english){'Restart or sign-in required'}else{'Neustart oder erneute Anmeldung erforderlich'} }
        ''
    }
    $accountLabel=if($english){'Windows account'}else{'Windows-Konto'}
    $closeLabel=if($english){'Close the window to cancel.'}else{'Zum Abbrechen Fenster schließen.'}
    $text.Text = (@("$accountLabel $env:USERNAME · $closeLabel",'') + $lines) -join [Environment]::NewLine
    $null = $box.Children.Add($text)
    return [bool]$review.ShowDialog()
}
