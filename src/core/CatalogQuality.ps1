#Requires -Version 5.1
# Quality metadata does not execute catalog commands or establish measured performance.
function Get-TGFCatalogQuality {
    param([Parameter(Mandatory)][array]$Catalog)
    $quality = @{}
    $groups = @{}
    $usage = @{}
    $profileDir = Join-Path (Split-Path $PSScriptRoot -Parent) 'profiles'
    foreach ($file in @(Get-ChildItem -LiteralPath $profileDir -Filter '*.json' -File -ErrorAction Stop)) {
        $profile = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        foreach ($id in @($profile.tweaks)) { if ($id) { $usage[$id] = 1 + [int]$usage[$id] } }
    }
    foreach ($tweak in $Catalog) {
        $command = [string]$tweak.ApplyCommand
        $id = [string]$tweak.Id
        if (-not $id -or $quality.ContainsKey($id)) { throw "Missing or duplicate catalog ID: $id" }
        $entry = @{ Label='Wirkung nicht belegt'; Reason='Leistungswirkung wurde nicht unabhängig gemessen.'; CanonicalId=$id; Siblings=@(); Blocked=$false; CategoryCode='unverified' }
        if ($tweak.PolicyTemplate) {
            $entry.Label = 'Richtlinie'
            $entry.CategoryCode = 'documented'
            $entry.Reason = "Windows-Vorlage $($tweak.PolicyTemplate). Eine Leistungssteigerung ist dadurch nicht belegt."
        }
        if ($command -match '^\s*Write-Host\b') {
            $entry.Label='Manuelle Anleitung'; $entry.CategoryCode='manual'; $entry.Reason='Dieser Eintrag beschreibt einen manuellen Schritt.'
        } elseif ($tweak.Risk.ToString() -eq 'Experimental') {
            $entry.Label='Experimentell'; $entry.CategoryCode='experimental'; $entry.Reason='Wirkung und Nebenwirkungen hängen vom System ab.'
        } elseif ($tweak.Category -match 'gpu|nvidia|amd|intel|hardware|usb|nic|driver') {
            $entry.Label='Hardwareabhängig'; $entry.CategoryCode='hardware'; $entry.Reason='Wirkung und Verfügbarkeit hängen von Hardware und Treiber ab.'
        }
        if ($command -match 'DirectXUserGlobalSettings|DisableShaderCache|KMD_EnableLargeBar|RMEnableReBAR|RmGpuReBarScaleFactor|RMEnableResizableBAR|PP_ThermalAutoThrottlingEnable' -or $id -in @('TGF-BIOS-005','TGF-DX-001','TGF-DX-002')) {
            $entry.Label='Nicht verlässlich'; $entry.CategoryCode='unverified'; $entry.Blocked=$true
            $entry.Reason='Die behauptete Wirkung ist nicht nachgewiesen oder die Änderung überschreibt zusammengesetzte Einstellungen.'
        }
        if ($id -eq 'TGF-BIOS-013') {
            $entry.Label='Sensorhinweis'; $entry.CategoryCode='manual'; $entry.Blocked=$true
            $entry.Reason='Eine ACPI-Zone ist kein verlässlicher CPU-Kernsensor. Im Hardware Doctor Sensorquelle prüfen.'
        }
        if ($id -eq 'TGF-INTL-005') {
            $entry.Label='Falsch bezeichnet'; $entry.CategoryCode='unverified'; $entry.Blocked=$true
            $entry.Reason='Power Throttling ist keine Abschaltung des thermischen CPU-Schutzes.'
        }
        if ($command -match 'mouclass.*MouseDataQueueSize.*kbdclass.*KeyboardDataQueueSize') {
            $entry.Label='Experimentell'; $entry.CategoryCode='experimental'; $entry.Reason='Ändert Warteschlangen, nicht die USB-Abfragerate.'
        }
        # A safety gate always applies to the actual command, including legacy aliases.
        $entry.SourceUrl = [string]$tweak.SourceUrl
        if ($command -match '(?i)\bbcdedit(?:\.exe)?\b.*\b(useplatformtick|useplatformclock|disabledynamictick|tscsyncpolicy)\b') {
            $entry.Label='Nur zur Fehlersuche'; $entry.CategoryCode='debug'; $entry.Blocked=$true
            $entry.Reason='Microsoft dokumentiert diesen Startparameter für die Fehlersuche. Er garantiert weder eine bestimmte Timerauflösung noch bessere Latenzen.'
            $entry.SourceUrl='https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/bcdedit--set'
        } elseif ($command -match '(?i)UserPreferencesMask') {
            $entry.Label='Sammelwert'; $entry.CategoryCode='overlap'; $entry.Blocked=$true
            $entry.Reason='Ein fest vorgegebenes Bytefeld überschreibt mehrere Einstellungen gemeinsam. In Desktop & Eingabe lassen sich die Funktionen einzeln ändern.'
            $entry.SourceUrl='https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-systemparametersinfow'
        } elseif ($command -match '(?i)Multimedia\\SystemProfile' -and $command -match '(?i)(SystemResponsiveness\W+-Value\s+0\b|GPU Priority|SFIO Priority)') {
            $entry.Label='MMCSS geprüft'; $entry.CategoryCode='mmcss'; $entry.Blocked=$true
            $reasons=@()
            if($command -match 'SystemResponsiveness\W+-Value\s+0\b'){$reasons+='Windows behandelt den Wert 0 bei SystemResponsiveness wie 20. Die versprochene Freigabe der reservierten CPU-Zeit tritt so nicht ein.'}
            if($command -match 'GPU Priority|SFIO Priority'){$reasons+='Microsoft führt GPU Priority und SFIO Priority bei MMCSS als ungenutzt.'}
            if($command -match 'Scheduling Category' -and $command -match '\bHigh\b'){$reasons+='Für die hohe Klasse behandelt Windows die Aufgabenpriorität als 2.'}
            if($command.Contains(';')){$reasons+='Die kombinierte Aktion enthält zusätzlich weitere Änderungen und wird als Ganzes gesperrt.'}
            $entry.Reason=$reasons -join ' '
            $entry.SourceUrl='https://learn.microsoft.com/en-us/windows/win32/procthread/multimedia-class-scheduler-service'
        }
        if ($command -match '(?i)\bbcdedit(?:\.exe)?\b.*\brecoveryenabled\s+(no|off|0)\b') {
            $entry.Label='Wiederherstellung schützen';$entry.CategoryCode='recovery';$entry.Blocked=$true
            $entry.Reason='Die Windows-Startwiederherstellung bleibt verfügbar. Ein Vorteil für Spiele ist nicht belegt.'
            $entry.SourceUrl='https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/windows-recovery-environment--windows-re--technical-reference'
        }
        if ($command -match '\b(TaskbarDa|ShellFeedsTaskbarViewMode)\b') {
            $entry.Label='Über Windows einstellen'; $entry.CategoryCode='taskbar-settings'; $entry.Blocked=$true
            $entry.Reason='Windows hat im VM-Test den direkten Schreibzugriff verweigert. Windows 11 → Taskleisteneinstellungen → Widgets ausschalten. Windows 10 → Rechtsklick auf die Taskleiste → Neuigkeiten und interessante Themen → Ausschalten. Die Option kann je nach Edition fehlen.'
            $entry.SourceUrl='https://support.microsoft.com/en-gb/windows/experience/stay-up-to-date-with-news-and-interests'
        }
        if ($command -match '^\s*Stop-Service\b' -and $command -match '\b(WdiSystemHost|WdiServiceHost)\b') {
            $entry.Label='Diagnosedienst';$entry.CategoryCode='service-recovery';$entry.Blocked=$true
            $entry.Reason='Windows verwaltet den Start der Diagnosehosts. Im VM-Test ließ sich der laufende Systemhost nach dem Stoppen nicht direkt wieder starten.'
            $entry.SourceUrl='https://learn.microsoft.com/en-us/windows/win32/services/service-security-and-access-rights'
        }
        $quality[$id] = $entry
        if ($command -and $command -notmatch '^\s*(Write-Host|\$true\s*$)' ) {
            $vendor = if (($tweak.Tags -join ' ') -match '(?i)\b(amd|nvidia|intel)\b') { $Matches[1].ToLowerInvariant() } else { '' }
            $scope = @($tweak.Scope | Sort-Object) -join ','
            $editions = @($tweak.Editions | Sort-Object) -join ','
            $key = $command.Trim() + '|' + $scope + '|' + $vendor + '|' + $tweak.MinBuild + '|' + $tweak.MinWindows11Build + '|' + $tweak.MaxBuild + '|' + $editions + '|' + $tweak.UndoCommand + '|' + $tweak.ProbeCommand + '|' + $tweak.RequiresReboot + '|' + $tweak.Risk
            if (-not $groups.ContainsKey($key)) { $groups[$key] = [Collections.Generic.List[string]]::new() }
            $groups[$key].Add($id)
        }
    }
    foreach ($group in $groups.Values) {
        if ($group.Count -lt 2) { continue }
        $sorted = @($group | Sort-Object @{Expression={ -[int]$usage[$_] }}, @{Expression={ $_ }})
        foreach ($id in $sorted) {
            $quality[$id].CanonicalId = $sorted[0]
            $quality[$id].Siblings = @($sorted | Where-Object { $_ -ne $id })
        }
    }
    return $quality
}
