#Requires -Version 5.1
function Read-TGFSelectionProfile {
    param([string]$Json,[hashtable]$Index)
    $source = ConvertFrom-Json -InputObject $Json -ErrorAction Stop
    if ($source -is [array] -or $source.name -isnot [string] -or [string]::IsNullOrWhiteSpace($source.name) -or
        $source.name.Length -gt 120 -or $source.tweaks -isnot [array] -or -not $source.tweaks.Count) {
        throw 'Das Profil benötigt einen Namen und eine Liste mit Tweak-IDs.'
    }
    $used = @{}
    foreach ($id in $source.tweaks) {
        if ($id -isnot [string] -or -not $Index.ContainsKey($id) -or $used.ContainsKey($id)) {
            throw "Unbekannte oder doppelte Tweak-ID im Profil: $id"
        }
        $used[$id] = $true
    }
    # Never carry external commands, machine identifiers or runtime parameters into a plan.
    return @{ name=$source.name; tweaks=@($source.tweaks); description="Opened profile · $($source.name) · Only compatible changes can be selected."; descriptionDE="Geöffnetes Profil · $($source.name) · Nur passende Änderungen sind auswählbar." }
}

function Open-TGFLocalSelectionProfile {
    param([string]$Json,[hashtable]$Index,$Owner,[switch]$English,[switch]$SelfTest,[switch]$PreferOriginal)
    # Keep online imports on the strict, data-only reader. Only an explicit
    # local file selection can offer the migration dialog and save a copy.
    $data=ConvertFrom-Json -InputObject $Json -ErrorAction Stop
    if ($data -is [array] -or $data.tweaks -isnot [array] -or $data.name -isnot [string] -or $data.name.Length -gt 114) {
        return Read-TGFSelectionProfile -Json $Json -Index $Index
    }
    if (!$data.id -and !@($data.tweaks | Where-Object { $_ -isnot [string] -or !$Index.ContainsKey($_) }).Count) {
        return Read-TGFSelectionProfile -Json $Json -Index $Index
    }
    $src=Split-Path -Parent $PSScriptRoot
    if (!(Get-Command Get-TGFTweakCatalog -ErrorAction SilentlyContinue)) {
        . (Join-Path $src 'core\TweakEngine.ps1') -ReadOnly
    }
    . (Join-Path $src 'core\ProfileManager.ps1')
    . (Join-Path $PSScriptRoot 'ProfileMigration.ps1')
    $preview=Import-TGFProfile -JsonString $Json -Preview
    if (!$preview.Success) { throw $preview.Error }
    if ($preview.Plan.NeedsReview) {
        $selection=Show-TGFProfileMigration -Plan $preview.Plan -Owner $Owner -English:$English -SelfTest:$SelfTest -PreferOriginal:$PreferOriginal
        if (!$selection) { return }
        $copy=Import-TGFProfile -JsonString $Json @selection
        if (!$copy.Success) { throw $copy.Error }
        $Json=$copy.Profile | ConvertTo-Json -Depth 4 -Compress
    }
    return Read-TGFSelectionProfile -Json $Json -Index $Index
}

function Get-TGFEntryReviewId {
    param($Row)
    if (!$Row -or $Row.Id -cnotmatch '\ATGF-[A-Z0-9-]{1,100}\z') {return}
    if ($Row.Tweak.Quality.Blocked) {return $Row.Id}
    if ($Row.Id -cin 'TGF-LAT-026','TGF-DRV-014','TGF-PWE-012','TGF-PWE-013') {
        return 'TGF-GPU-010-GPU-GRAPHICS'
    }
}

function Test-TGFDirectSingleRow {
 param($Row)
 return [bool]($Row -and $Row.Kind -eq 'Registry' -and [string]$Row.Risk -eq 'Safe' -and $Row.Tweak -and $Row.Tweak.BeginnerSafe -eq $true -and $Row.Tweak.Quality -and $Row.Tweak.Quality.Blocked -eq $false -and ($Row.CanApply -xor $Row.CanUndo))
}
function Show-TGFStartCenter {
    [CmdletBinding()]
    param($Owner, [switch]$SelfTest,[ValidatePattern("^[a-f0-9]{32}$")][string]$SharedProfile)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $src = Split-Path -Parent $PSScriptRoot
    $launcher = Join-Path (Split-Path -Parent $src) 'TGF5.exe'
    $reader = [Xml.XmlNodeReader]::new([xml](Get-Content -LiteralPath (Join-Path $PSScriptRoot 'StartCenter.xaml') -Encoding UTF8 -Raw))
    try { $window = [Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Close() }
    if ($Owner) { $window.Owner = $Owner; $window.WindowStartupLocation = "CenterOwner" }
    $window.MaxHeight = [Windows.SystemParameters]::WorkArea.Height
    $window.MaxWidth = [Windows.SystemParameters]::WorkArea.Width
    $view = @{}
    foreach ($name in 'DirectMode','OpenTools','LastSession','Import','SaveChoice','FrameTimes','Benchmark','Diagnostics','OpenSettings','OpenFirmware','ReviewLegacy','Reload','Profiles','Search','Hint','Summary','SystemName','Hardware','ProfileInfo','Count','Entries','Code','Title','Description','Kind','Detail','Notice','ChooseProfile','Toggle','SingleApply','SingleUndo','Clear','Foot','Review','Logo') {
        $view[$name] = $window.FindName($name)
        if (-not $view[$name]) { throw "Missing control $name" }
    }
    $view.Logo.Source = [Windows.Media.Imaging.BitmapImage]::new([uri](Join-Path $src 'Bilder\tgf-logo.png'))
    $state = [hashtable]::Synchronized(@{
        Pick = [ordered]@{}; Items = @(); Filtered = @(); Index = @{}; Tests = $false
        Profiles = @{}; Worker = $null; Handle = $null; Exception = $null; Undo = $false
    })
    $inEnglish=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    if($inEnglish){$view.SingleApply.Content='Apply individually …';$view.SingleUndo.Content='Undo individually …'}
    $directColumn=@($view.Entries.Columns|Where-Object Header -eq 'Direkt')[0]
    if(-not $directColumn){throw 'Direktmodus-Spalte fehlt.'}
    if($inEnglish){$view.DirectMode.Content='Direct mode';$view.DirectMode.ToolTip='Each switch opens individual review and confirmation.';$directColumn.Header='Direct'}
    $state.Language=if($inEnglish){'en'}else{'de'}
    $labels = [ordered]@{
        GamingLight='Gaming Light'; GameVoice='Gaming & Sprachchat'; GameClips='Gaming & Clips'
        SanfterBoost='Sanfter Boost'; PrivacyLight='Privacy Light'
        AudioProduction='Audio Production'; Streaming='Streaming'; Studio='Studio & Monitore'
        FileStudio='Dateien & Medien'; Precision='Präzise Eingabe'; Workstation='Workstation'; LowLatencyPro='Low-Latency Pro'
        DebloatPro='Debloat Pro'; PrivacyHardcore='Privacy Hardcore'; Ultimate='Ultimate'
    }
    foreach($code in 'StorageKeep','TravelDesk','SearchDesk','LocalStyle','SensorChoice','ContactChoice','QuietSharing'){
        $def=Get-Content -LiteralPath (Join-Path $src "profiles\$code.json") -Raw -Encoding UTF8|ConvertFrom-Json
        $labels[$code]=if($inEnglish){$def.name}else{$def.nameDE}
    }
    $guideInfo=Get-Content -LiteralPath (Join-Path $src 'config\guided.json') -Raw -Encoding UTF8|ConvertFrom-Json
    foreach($code in $guideInfo.profiles){
        if($code -cnotmatch '^Easy[A-Za-z]{2,40}$' -or $labels.Contains($code)){throw 'Ungültiges Einsteigerprofil.'}
        $def=Get-Content -LiteralPath (Join-Path $src "profiles\$code.json") -Raw -Encoding UTF8|ConvertFrom-Json
        $labels[$code]=if($inEnglish){'Easy · '+$def.name}else{'Einfach · '+$def.nameDE}
    }
    $links = @{
        input='ms-settings:mousetouchpad'; mouse='ms-settings:mousetouchpad'; gpu='ms-settings:display-advancedgraphics'
        gpu_vendor='ms-settings:display-advancedgraphics'; audio='ms-settings:sound'; audio_extended='ms-settings:sound'
        networking='ms-settings:network'; network='ms-settings:network'; nic='ms-settings:network'
        gaming='ms-settings:gaming-gamemode'; fps='ms-settings:display-advancedgraphics'
        taskbar='ms-settings:taskbar'; desktop='ms-settings:multitasking'; notifications='ms-settings:notifications'
        visual='ms-settings:easeofaccess-visualeffects'; startup='ms-settings:startupapps'; power='ms-settings:powersleep'
        storage='ms-settings:storagesense'; disk_storage='ms-settings:storagesense'; disk='ms-settings:storagesense'
        win11='ms-settings:display'; privacy='ms-settings:privacy-general'
    }
    function Update-TGFSelectionInfo {
        $count = $state.Pick.Count
        $view.Review.IsEnabled = ($count -gt 0 -and -not $state.Child)
        $view.Clear.IsEnabled = $count -gt 0
        $view.SaveChoice.IsEnabled = ($count -gt 0 -and -not $state.Undo)
        $view.Review.Content = if ($count -and $state.Undo) { if($inEnglish){"Review undo ($count)"}else{"Rücknahme prüfen ($count)"} } else { if($inEnglish){"Review selection ($count)"}else{"Auswahl prüfen ($count)"} }
        $view.Foot.Text = if ($count) { if($inEnglish){"$count selected · The selection is retained when changing views."}else{"$count markiert · Die Auswahl bleibt beim Wechsel der Ansicht erhalten."} } else { if($inEnglish){'Changes require review and confirmation with administrator rights.'}else{'Änderungen erst nach Prüfung und Bestätigung mit Administratorrechten.'} }
        $row = $view.Entries.SelectedItem
        $view.Toggle.IsEnabled = ($row -and ($row.CanApply -or $row.CanUndo))
        $view.SingleApply.IsEnabled = [bool]($row -and $row.CanApply -and -not $state.Child)
        $view.SingleUndo.IsEnabled = [bool]($row -and $row.CanUndo -and -not $state.Child)
        $view.Toggle.Content = if ($row -and $state.Pick.Contains($row.Id)) { 'Aus Auswahl entfernen' }
            elseif ($row.CanUndo) { 'Für Rücknahme markieren' } else { 'Zur Auswahl hinzufügen' }
        if($inEnglish){$view.Toggle.Content=[TgfLanguage]::Text([string]$view.Toggle.Content)}
    }
    function Update-TGFDetails {
        $row = $view.Entries.SelectedItem
        $view.Code.Text = $row.Id
        $view.Title.Text = $row.Name
        $view.Description.Text = $row.Description
        $view.Detail.Text = $row.Detail
        if ($row.QualityLabel -and $row.QualityReason -ne $row.Description) {
            $view.Detail.Text += [Environment]::NewLine + [Environment]::NewLine + $row.QualityLabel + [Environment]::NewLine + $row.QualityReason
            if ($row.CanonicalId -and $row.CanonicalId -ne $row.Id) { $view.Detail.Text += [Environment]::NewLine + $(if($inEnglish){"Primary entry · $($row.CanonicalId)"}else{"Haupteintrag · $($row.CanonicalId)"}) }
        }
        if ($row.Tweak.Quality.SourceUrl -match '^https://') {
            $view.Detail.Text += [Environment]::NewLine + [Environment]::NewLine + $(if($inEnglish){'Source · '}else{'Quelle · '}) + $row.Tweak.Quality.SourceUrl
        }
        $link = $links[[string]$row.Category]
        if ($row.Id -like 'TGF-NEW-DO-*') { $link = 'ms-settings:delivery-optimization' }
        if ($row.Id -eq 'TGF-NEW-SCROLL') { $link = 'ms-settings:easeofaccess-visualeffects' }
        if ($row.Id -eq 'TGF-NEW-BATTERY') { $link = 'ms-settings:powersleep' }
        if ($row.Category -eq 'startmenu') { $link = 'ms-settings:personalization-start' }
        if ($row.Id -eq 'TGF-FPS-002') { $link = 'ms-settings:gaming-gamedvr' }
        if ($row.Id -eq 'TGF-FPS-001') { $link = 'ms-settings:gaming-gamemode' }
        if ($row.Id -like 'TGF-52-*CLIP*') { $link = 'ms-settings:clipboard' }
        if ($row.Id -like 'TGF-PLAY-*') {
            $link = switch ($row.Id) {
                'TGF-PLAY-FOCUS' { 'ms-settings:notifications' }
                'TGF-PLAY-ACCESS' { 'ms-settings:easeofaccess-keyboard' }
                'TGF-PLAY-HDR' { 'ms-settings:display' }
                'TGF-PLAY-WINDOWED' { 'ms-settings:display-advancedgraphics' }
                default { 'ms-settings:gaming-gamedvr' }
            }
        }
        if ($row.Tweak.Quality.CategoryCode -eq 'taskbar-settings') { $link = 'ms-settings:taskbar' }
        $reviewId=Get-TGFEntryReviewId $row
        $view.ReviewLegacy.Visibility=if($reviewId){'Visible'}else{'Collapsed'}
        $view.ReviewLegacy.Content=if($reviewId -and $reviewId -cne $row.Id){
            $link='ms-settings:display-advancedgraphics'
            if($inEnglish){'Alternative · choose GPU per app'}else{'Alternative · GPU je App wählen'}
        }elseif($inEnglish){'Review individual action'}else{'Einzelaktion prüfen'}
        $firmware=($row.Id -cmatch '^TGF-BIOS-0(0[1-9]|1[0-5])$')
        $view.OpenFirmware.Visibility=if($firmware){'Visible'}else{'Collapsed'}
        $view.OpenFirmware.Content=if($inEnglish){'Check BIOS and UEFI'}else{'BIOS und UEFI prüfen'}
        if($firmware){
            $link=$null
            $view.Detail.Text=if($inEnglish){'Open the read-only hardware report for this item. Firmware settings stay unchanged.'}else{'Öffne den Hardwarebericht zu diesem Eintrag. Die Firmware-Einstellungen bleiben unverändert.'}
        }
        $view.OpenSettings.Tag = $link
        $view.OpenSettings.Visibility = if ($link) { 'Visible' } else { 'Collapsed' }
        $view.Kind.Text = switch ($row.Kind) {
            'Registry' { 'REGISTRY   ·   IST → ZIEL' }
            'Service' { 'DIENST   ·   IST → ZIEL' }
            'Mouse' { 'MAUSKURVE' }
            'Power' { 'ENERGIESCHEMA' }
            'Report' { 'BIOS / UEFI' }
            'MemoryTarget' { 'RAM   ·   MMAgent' }
            'TaskTarget' { 'GEPLANTE AUFGABE' }
            'PowerTarget' { 'ENERGIEWERT   ·   IST → ZIEL' }
            'Guide' { 'ANLEITUNG' }
            'Catalog' { 'KATALOGBEFEHL' }
            default { '' }
        }
        if($inEnglish){$view.Kind.Text=[TgfLanguage]::Text([string]$view.Kind.Text)}
        $view.Notice.Text = switch ($row.State) {
            'Blocked' { 'Gesperrt. Die ursprüngliche Aktion wird nicht ausgeführt.' }
            'Missing' { 'Sicherungsdatei fehlt. Kein automatisches Zurücksetzen möglich.' }
            'Conflict' { 'Konflikt mit einer aktiven Änderung, erkannter Software oder der Systemprüfung.' }
            'Set' { 'Die geprüften Werte entsprechen bereits dem Ziel.' }
            'Active' { 'Im Journal erfasst. Eine Rücknahme verwendet die gespeicherten Originalwerte.' }
            'Pro' { 'Im Profi-Modus einzeln prüfen. Eine vollständige Rücknahme ist nicht garantiert.' }
            'OS' { 'Für diesen Windows-Build oder diese Edition nicht vorgesehen.' }
            'Unavailable' { 'Dienst oder Voraussetzung fehlt auf diesem System.' }
            'Ready' { if ($row.Id -match '^TGF-(52|PLUS|PLAY|RES|NEW)-') { if($inEnglish){$row.Tweak.Notes}else{$row.Tweak.NotesDE} } elseif ($row.Reboot) { 'Abmeldung oder Neustart erforderlich.' } else { 'Originalwerte werden beim Anwenden gesichert.' } }
            default { '' }
        }
        if($firmware){
            $view.Notice.Text=if($inEnglish){'Read-only. No application or rollback needed.'}else{'Nur Anzeige. Kein Anwenden und keine Rücknahme erforderlich.'}
        }elseif($inEnglish){$view.Notice.Text=[TgfLanguage]::Text([string]$view.Notice.Text)}
        Update-TGFSelectionInfo
    }
    function Update-TGFEntries {
        $key = $view.Profiles.SelectedItem.Tag
        if (-not $key) { return }
        $query = $view.Search.Text.Trim()
        $view.Hint.Visibility = if ($query) { 'Collapsed' } else { 'Visible' }
        $definition = $state.Profiles[$key]
        $source = switch ($key) {
            'new' { $view.ProfileInfo.Text = 'Desktop, Eingabe und Richtlinien. Verfügbarkeit abhängig von Edition und Windows-Build.'; $state.Items | Where-Object { $_.Id -match '^TGF-(52|PLUS)-' } }
            'extras' {
                $view.ProfileInfo.Text='Neue Einzeloptionen. Die Updategrenzen wirken geräteweit. Erst Auswirkung und mögliche Nachteile lesen.'
                $state.Items | Where-Object Id -like 'TGF-NEW-*'
            }
            'windows50' {
                $view.ProfileInfo.Text='Windows, Edge und Brave. Diese Richtlinien wirken geräteweit. Vorhandene IT-Vorgaben und unterstützte Versionen zuerst prüfen.'
                $state.Items | Where-Object Id -match '^TGF-50-(WINDOWS|BROWSER)-'
            }
            'permissions50' {
                $view.ProfileInfo.Text='Windows-Apps und ihre Berechtigungen. Die Richtlinien gelten für alle Konten. Prüfe benötigte Geräte, Anrufe und Aufnahmen vor der Auswahl.'
                $state.Items | Where-Object Id -like 'TGF-50-APP-*'
            }
            'preferences50' {
                $view.ProfileInfo.Text='Speicheroptimierung, Suche, PC-Synchronisierung und Anmeldung. Die Edition und der Windows-Build bestimmen, welche Richtlinien verfügbar sind.'
                $state.Items | Where-Object Id -like 'TGF-50-PREF-*'
            }
            'research' {
                $view.ProfileInfo.Text='Geprüfte Windows-Richtlinien und Anleitungen. Quelle, Versionsgrenzen und Nebenwirkungen vor jeder Änderung lesen.'
                $state.Items | Where-Object Id -like 'TGF-RES-*'
            }
            'play' {
                $view.ProfileInfo.Text='Spiele, Eingabe, Aufzeichnung und Grafik. Eine einzelne Option prüfen. Die Ansicht zeigt auch manuelle Hinweise und gesperrte Aktionen.'
                $state.Items | Where-Object { ($_.CanonicalId -eq $_.Id -or $_.CanUndo) -and ($_.Id -like 'TGF-PLAY-*' -or $_.Category -match 'gaming|fps|^gpu|directx|gamebar|game_mode|overlays|^input$|^mouse$') } | Sort-Object @{Expression={if ($_.Id -like 'TGF-PLAY-*'){0}else{1}}},Name
            }
            'blocked' { $view.ProfileInfo.Text = 'Der Altbefehl bleibt gesperrt. Wähle eine Zeile und dann „Einzelaktion prüfen“ für die Alternative oder Diagnose.'; $state.Items | Where-Object { $_.Tweak.Quality.Blocked } }
            'aliases' { $view.ProfileInfo.Text = 'Diese Kennungen haben dieselben Befehle und Einsatzbereiche wie ihre Haupteinträge.'; $state.Items | Where-Object { $_.CanonicalId -and $_.CanonicalId -ne $_.Id } }
            'available' { $view.ProfileInfo.Text = 'Nur verfügbare Änderungen mit Sicherung. Prüfe das Ziel vor der Auswahl.'; $state.Items | Where-Object { $_.CanApply -and $_.CanonicalId -eq $_.Id } }
            'all' { $view.ProfileInfo.Text = 'Gleiche Einträge sind zusammengefasst. Auch frühere Kennungen lassen sich suchen.'; $state.Items | Where-Object { $_.CanonicalId -eq $_.Id -or $_.CanUndo -or ($query -and $_.Id -eq $query) } }
            'chosen' { $view.ProfileInfo.Text = 'Alle markierten Änderungen. Zum Entfernen erneut auswählen.'; $state.Pick.Values }
            'history' {
                $view.ProfileInfo.Text = 'Einträge mit gesichertem Ursprung. Die letzte Sitzung lässt sich gezielt auswählen.'
                if ($state.Result.Legacy) { $view.ProfileInfo.Text += $(if($inEnglish){" $($state.Result.Legacy) older entries remain in the previous journal."}else{" $($state.Result.Legacy) ältere Einträge bleiben im bisherigen Journal."}) }
                $state.Items | Where-Object { $_.CanUndo -or $_.State -eq 'Missing' }
            }
            default { $view.ProfileInfo.Text = if($inEnglish -and $definition.description){$definition.description}else{$definition.descriptionDE}; foreach ($id in $definition.tweaks) { $state.Index[$id] } }
        }
        if($inEnglish -and $key -ne 'history'){$view.ProfileInfo.Text=[TgfLanguage]::Text([string]$view.ProfileInfo.Text)}
        elseif($inEnglish -and $key -eq 'history'){$view.ProfileInfo.Text=[TgfLanguage]::Text('Einträge mit gesichertem Ursprung. Die letzte Sitzung lässt sich gezielt auswählen.')+$(if($state.Result.Legacy){" $($state.Result.Legacy) older entries remain in the previous journal."}else{''})}
        $rows = if ($query) { $source | Where-Object { $_.SearchText.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0 } } else { $source }
        $state.Filtered = @($rows | Where-Object { $_ })
        $open = @($state.Filtered | Where-Object CanApply).Count
        $view.ChooseProfile.IsEnabled = ($null -ne $definition -and $open -gt 0)
        $view.LastSession.Visibility = if ($key -eq 'history') { 'Visible' } else { 'Collapsed' }
        $view.LastSession.IsEnabled = $state.Result.Batch.Success -and $state.Result.Batch.Count -gt 0
        if ($key -eq 'history' -and -not $state.Result.Batch.Success) { $view.ProfileInfo.Text=$state.Result.Batch.Error }
        $view['Count'].Text = if($inEnglish){"$($state.Filtered.Count) entries · $open ready"}else{"$($state.Filtered.Count) Einträge · $open bereit"}
        $view.Entries.ItemsSource = $state.Filtered
        if ($state.Filtered.Count) { $view.Entries.SelectedIndex = 0 }
        Update-TGFDetails
    }
    function Set-TGFMark {
        param($Row,[switch]$AddOnly)
        if (-not $Row -or (-not $Row.CanApply -and -not $Row.CanUndo)) { return }
        if ($state.Pick.Contains($Row.Id)) {
            if (-not $AddOnly) { $state.Pick.Remove($Row.Id); $Row.Mark = '' }
            return
        }
        if ($state.Pick.Count -and $state.Undo -ne $Row.CanUndo) { throw 'Anwenden und Rücknahme getrennt auswählen.' }
        foreach ($picked in $state.Pick.Values) {
            foreach ($target in $Row.Targets) {
                if ($target -in $picked.Targets) { throw "Gleiches Ziel wie $($picked.Id). Bitte einen der beiden Einträge wählen." }
            }
        }
        $state.Undo = $Row.CanUndo
        $state.Pick[$Row.Id] = $Row
        $Row.Mark = '✓'
    }
    function Switch-TGFMark {
        try {
            Set-TGFMark $view.Entries.SelectedItem
            if ($view.Profiles.SelectedItem.Tag -eq 'chosen') { Update-TGFEntries }
            else { $view.Entries.Items.Refresh(); Update-TGFSelectionInfo }
        } catch { $view.Foot.Text = $_.Exception.Message }
    }
    function Clear-TGFMarks {
        foreach ($item in $state.Pick.Values) { $item.Mark = '' }
        $state.Pick.Clear()
        $state.Undo = $false
        Update-TGFEntries
    }
    function Start-TGFScan {
        if ($state.Worker) { return }
        foreach ($key in 'DirectMode','Reload','Import','SaveChoice','Review','Toggle','SingleApply','SingleUndo','ChooseProfile','Clear','Search','Profiles','Entries') { $view[$key].IsEnabled = $false }
        $view.Summary.Text = 'Prüfe Windows…'
        $state.Worker = [PowerShell]::Create()
        $null = $state.Worker.AddScript({
            param($root,$shared)
            $ErrorActionPreference = 'Stop'
            . (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
            . (Join-Path $root 'core\Planner.ps1')
            $info = Get-TGFSystemInfo
            $catalog = @(Get-TGFTweakCatalog)
            $compat = Get-TGFSystemCompatibility
            $activeIds = @(Get-TGFAppliedTweaks) + @(Get-TGFRecoveryIds)
            $rows = @(Get-TGFPlanRows -Catalog $catalog -Compatibility $compat -ActiveIds $activeIds -Language $shared.Language)
            $shared.Result = @{ Rows = $rows; Info = $info; Checked = $compat.Success; Batch = Get-TGFLastSession -JournalPath $script:Config.JournalPath; Legacy = @(Get-TGFAppliedTweaks -Legacy).Count }
        }).AddArgument($src).AddArgument($state)
        $state.Handle = $state.Worker.BeginInvoke()
        $timer.Start()
    }
    $timer = [Windows.Threading.DispatcherTimer]::new()
    $timer.Interval = [TimeSpan]::FromMilliseconds(150)
    $timer.Add_Tick({
        if (-not $state.Handle.IsCompleted) { return }
        $timer.Stop()
        try {
            $null = $state.Worker.EndInvoke($state.Handle)
            $info = $state.Result.Info
            $state.Items = @($state.Result.Rows)
            if (-not $state.Items.Count) { throw 'Keine Katalogdaten erhalten.' }
            $savedIds=if($state.PreserveDirect){@($state.Pick.Keys)}else{@()};$savedUndo=[bool]$state.Undo
            $state.Pick.Clear()
            $state.Undo = $false
            $state.Index = @{}
            foreach ($row in $state.Items) {
                $row | Add-Member -NotePropertyName DirectAllowed -NotePropertyValue (Test-TGFDirectSingleRow $row) -Force
                $row | Add-Member -NotePropertyName DirectValue -NotePropertyValue $(if($row.CanUndo){$true}elseif($row.CanApply){$false}else{$null}) -Force
                $state.Index[$row.Id] = $row
            }
            foreach($id in $savedIds){$row=$state.Index[$id];if($row -and (($savedUndo -and $row.CanUndo) -or (-not $savedUndo -and $row.CanApply))){$state.Pick[$id]=$row;$row.Mark='✓';$state.Undo=$savedUndo}}
            $state.PreserveDirect=$false
            $view.SystemName.Text = "$($info.OSName) · Build $($info.OSBuild)"
            $view.Hardware.Text = "$($info.CPU)  ·  $($info.GPU)  ·  $($info.RAM) GB RAM"
            $view.Hardware.ToolTip = $view.Hardware.Text
            $template='{0} Einträge   ·   {1} bereit'
            $view.Summary.Text = ($(if($inEnglish){[TgfLanguage]::Text($template)}else{$template}) -f $state.Items.Count,@($state.Items | Where-Object CanApply).Count)
            $view.Profiles.IsEnabled = $true
            $view.Import.IsEnabled = $true
            $view.Search.IsEnabled = $true
            $view.Entries.IsEnabled = $true
            if ($view.Profiles.SelectedIndex -lt 0) { $view.Profiles.SelectedIndex = 4 }
            else { Update-TGFEntries }
            if ($SharedProfile -and !$state.SharedLoaded) {
                $state.SharedLoaded=$true
                $inbox=Join-Path $env:LOCALAPPDATA 'TGF5\profile-inbox'
                $file=Get-Item -LiteralPath (Join-Path $inbox ($SharedProfile+'.json')) -ErrorAction Stop
                if($file.Length -gt 1MB -or $file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or ($file.Directory.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige lokale Profilübergabe.'}
                $received=Read-TGFSelectionProfile -Json ([IO.File]::ReadAllText($file.FullName)) -Index $state.Index
                if(@($received.tweaks|Where-Object {$state.Index[$_].Tweak.Quality.Blocked}).Count){throw 'Profil enthält gesperrte Einstellungen.'}
                $state.Profiles['imported']=$received
                $state.ImportedItem=[Windows.Controls.ListBoxItem]::new()
                $state.ImportedItem.Tag='imported'
                $state.ImportedItem.Content=if($inEnglish){'Online profile'}else{'Online-Profil'}
                $state.ImportedItem.ToolTip=$received.name
                $null=$view.Profiles.Items.Add($state.ImportedItem)
                $view.Profiles.SelectedItem=$state.ImportedItem
                $view.Profiles.ScrollIntoView($state.ImportedItem)
                Update-TGFEntries
                $view.Foot.Text='Online-Profil geöffnet. Noch nichts übernommen. Wähle die passenden Einstellungen aus.'
                Remove-Item -LiteralPath $file.FullName -ErrorAction Stop
            }
            if (-not $state.Result.Checked) { $view.Foot.Text = 'Kompatibilitätsprüfung fehlgeschlagen. Keine Änderungen verfügbar.' }
            if ($SelfTest) {
                $view.Reload.IsEnabled = $true
            $view.DirectMode.IsEnabled = $true
                $view.Profiles.SelectedIndex = 0
                $view.Search.Text = 'TGF-MOU-002'
                if ($state.Filtered.Count -ne 1 -or $view.Entries.SelectedItem.Id -ne 'TGF-MOU-002') { throw 'Katalogsuche fehlgeschlagen.' }
                $view.Search.Clear()
                $candidate = $state.Items | Where-Object CanApply | Select-Object -First 1
                if ($candidate) {
                    $view.Entries.SelectedItem = $candidate
                    $view.Toggle.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
                    if ($state.Pick.Count -ne 1) { throw 'Markierung fehlgeschlagen.' }
                    $view.Clear.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
                    if ($state.Pick.Count) { throw 'Abwahl fehlgeschlagen.' }
                }
                $view.Profiles.SelectedIndex = 1
                if ($state.Filtered.Count -lt 1 -or $state.Filtered.Count -ne @($state.Items | Where-Object Id -match '^TGF-(52|PLUS)-').Count) { throw 'New catalog group not available.' }
                $view.Profiles.SelectedIndex = 2
                if (@($state.Filtered | Where-Object Id -like 'TGF-PLAY-*').Count -ne 8) { throw 'Gaming-Einträge fehlen.' }
                $view.Profiles.SelectedIndex = 3
                if ($state.Filtered.Count -ne 15 -or $view.Detail.Text -notmatch 'https://learn.microsoft.com/') { throw 'Fundstücke oder Quellen fehlen.' }
                $view.Profiles.SelectedIndex = 4
                if($state.Filtered.Count -ne 9){throw 'Neue Einzeloptionen fehlen.'}
                $view.Profiles.SelectedIndex = 5
                if($view.Profiles.SelectedItem.Tag -ne 'windows50' -or $state.Filtered.Count -ne 12){throw 'Windows- und Browseroptionen fehlen.'}
                foreach($filter in 'permissions50','preferences50','StorageKeep','EasyArchive'){
                    $view.Profiles.SelectedItem=@($view.Profiles.Items|Where-Object Tag -eq $filter)[0]
                    $expected=@{permissions50=25;preferences50=22;StorageKeep=3;EasyArchive=4}[$filter]
                    if($view.Profiles.SelectedItem.Tag -ne $filter -or $state.Filtered.Count -ne $expected){throw "Missing catalog selection $filter"}
                }
                $state.Tests = $true
                $window.Close()
            }
        } catch {
            $state.Exception = $_.Exception.Message
            $view.Summary.Text = 'Prüfung fehlgeschlagen'
            $view.Foot.Text = $state.Exception
            if ($SelfTest) { $window.Close() }
        } finally {
            $state.Worker.Dispose()
            $state.Worker = $null
            $view.Reload.IsEnabled = $true
            $view.DirectMode.IsEnabled = $true
        }
    })
    $view.Search.Add_TextChanged({ Update-TGFEntries })
    $view.Profiles.Add_SelectionChanged({ $view.Search.Clear(); Update-TGFEntries })
    $view.Entries.Add_SelectionChanged({ Update-TGFDetails })
    $view.Entries.Add_MouseDoubleClick({ param($sender,$eventArgs)
        if ([Windows.Controls.ItemsControl]::ContainerFromElement($sender,$eventArgs.OriginalSource) -is [Windows.Controls.DataGridRow]) { Switch-TGFMark }
    })
    $view.Entries.Add_PreviewKeyDown({ param($sender,$eventArgs)
        if ($eventArgs.Key -eq 'Space') { $eventArgs.Handled = $true; Switch-TGFMark }
    })
    $view.Toggle.Add_Click({ Switch-TGFMark })
    $view.Clear.Add_Click({ Clear-TGFMarks })
    $view.Reload.Add_Click({
        if ($state.Pick.Count -and [Windows.MessageBox]::Show($(if($inEnglish){'Checking again clears your selection. Continue?'}else{'Die erneute Prüfung leert die Auswahl. Fortfahren?'}), $(if($inEnglish){'Check again'}else{'Neu prüfen'}), 'YesNo', 'Question','No') -ne 'Yes') { return }
        Start-TGFScan
    })
    $view.ChooseProfile.Add_Click({
        try {
            foreach ($entry in $state.Filtered) { if ($entry.CanApply) { Set-TGFMark $entry -AddOnly } }
            $view.Entries.Items.Refresh()
            Update-TGFSelectionInfo
        } catch {
            $view.Entries.Items.Refresh()
            Update-TGFSelectionInfo
            $view.Foot.Text = $_.Exception.Message
        }
    })
    $view.LastSession.Add_Click({
        try {
            $batch=$state.Result.Batch
            if (-not $batch.Success -or -not $batch.Count) { throw 'Keine wiederherstellbare letzte Sitzung.' }
            $rows=@(foreach ($id in $batch.Ids) {
                if (-not $state.Index.ContainsKey($id) -or -not $state.Index[$id].CanUndo) {
                    throw "Keine automatische Rücknahme für $id. Einträge einzeln prüfen."
                }
                $state.Index[$id]
            })
            Clear-TGFMarks
            foreach ($row in $rows) { Set-TGFMark $row -AddOnly }
            $view.Profiles.SelectedItem = $view.Profiles.Items | Where-Object Tag -eq 'chosen' | Select-Object -First 1
            Update-TGFEntries
        } catch { Clear-TGFMarks; $view.Foot.Text = $_.Exception.Message }
    })
    $view.SaveChoice.Add_Click({
        if ($state.Undo -or -not $state.Pick.Count) { return }
        $dialog = [Microsoft.Win32.SaveFileDialog]::new()
        $dialog.Filter='TGF-Profil (*.json)|*.json'
        $dialog.FileName='Meine Auswahl.json'
        if ($dialog.ShowDialog($window)) {
            try {
                $name = [IO.Path]::GetFileNameWithoutExtension($dialog.FileName)
                if ($name.Length -gt 120) { throw 'Profilname zu lang.' }
                [ordered]@{formatVersion=2; name=$name; tweaks=@($state.Pick.Keys)} |
                    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop
                $template='Profil gespeichert · {0}';$view.Foot.Text = ($(if($inEnglish){[TgfLanguage]::Text($template)}else{$template}) -f $name)
            } catch { $template='Speichern fehlgeschlagen: {0}';$view.Foot.Text = ($(if($inEnglish){[TgfLanguage]::Text($template)}else{$template}) -f $_) }
        }
    })
    function Show-TGFLocalSelection {
        param([string]$Raw,[switch]$Original)
        if(!$state.Index.Count -or $state.Worker -or $state.Child){throw $(if($inEnglish){'Please finish the current review first.'}else{'Zuerst die aktuelle Prüfung abschließen.'})}
        $profile=Open-TGFLocalSelectionProfile -Json $Raw -Index $state.Index -Owner $window -English:$inEnglish -PreferOriginal:$Original
        if (!$profile) { return }
        if ($state.Pick.Count -and [Windows.MessageBox]::Show($(if($inEnglish){"Clear your selection and review the profile '$($profile.name)'?"}else{"Auswahl leeren und Profil '$($profile.name)' ansehen?"}),$(if($inEnglish){'TGF profile'}else{'TGF-Profil'}),'YesNo','Question','No') -ne 'Yes') { return }
        Clear-TGFMarks
        $state.Profiles['imported'] = $profile
        if (-not $state.ImportedItem) {
            $state.ImportedItem = [Windows.Controls.ListBoxItem]::new()
            $state.ImportedItem.Tag='imported'
            $null = $view.Profiles.Items.Add($state.ImportedItem)
        }
        $state.ImportedItem.Content = if ($inEnglish) { 'Opened profile' } else { 'Geöffnetes Profil' }
        $state.ImportedItem.ToolTip = $profile.name
        $view.Profiles.SelectedItem=$state.ImportedItem
        $view.Profiles.ScrollIntoView($state.ImportedItem)
        $view.Search.Clear()
        Update-TGFEntries
    }
    $view.Import.Add_Click({
        $dialog=[Microsoft.Win32.OpenFileDialog]::new()
        $dialog.Filter='TGF (*.json)|*.json'
        if(!$dialog.ShowDialog($window)){return}
        try{
            $file=Get-Item -LiteralPath $dialog.FileName -ErrorAction Stop
            if ($file.Length -gt 1MB) {throw 'Profile exceeds 1 MiB.'}
            Show-TGFLocalSelection -Raw (Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 -ErrorAction Stop)
        }catch{$view.Foot.Text=$_.Exception.Message}
    })
    $alphaButton=$window.FindName('AlphaProfiles')
    $alphaButton.Content=if($inEnglish){'Original alpha presets…'}else{'Originale Alpha-Profile …'}
    $alphaButton.ToolTip=if($inEnglish){'Review the original selections from 5.0.3 before saving a copy.'}else{'Die ursprüngliche Auswahl aus 5.0.3 vor dem Speichern der Kopie prüfen.'}
    $alphaMenu=[Windows.Controls.ContextMenu]::new()
    $alphaMenu.PlacementTarget=$alphaButton
    $alphaMenu.Placement='Right'
    $alphaButton.ContextMenu=$alphaMenu
    $archive=Get-Content -LiteralPath (Join-Path $src 'config\alpha-5.0.3-profiles.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach($preset in $archive){
        $option=[Windows.Controls.MenuItem]::new()
        $option.Header="$($preset.name)    ·    $($preset.tweaks.Count)"
        $option.Tag=ConvertTo-Json -InputObject $preset -Depth 4 -Compress
        $option.Add_Click({
            try{ Show-TGFLocalSelection -Raw $this.Tag -Original }
            catch{$view.Foot.Text=$_.Exception.Message}
        })
        $null=$alphaMenu.Items.Add($option)
    }
    $alphaButton.Add_Click({if(!$state.Worker -and !$state.Child){$alphaMenu.IsOpen=$true}})
    if($SelfTest -and $alphaMenu.Items.Count -ne 8){throw 'Original alpha menu incomplete'}
    $view.ReviewLegacy.Add_Click({
        $row=$view.Entries.SelectedItem
        $reviewId=Get-TGFEntryReviewId $row
        if(!$reviewId){return}
        try{Start-Process -FilePath (Join-Path (Split-Path -Parent $src) 'TGF5.exe') -ArgumentList @('-ReviewTweak',$reviewId) -WindowStyle Hidden -ErrorAction Stop}
        catch{$view.Foot.Text=$_.Exception.Message}
    })
    $view.OpenFirmware.Add_Click({
        $row=$view.Entries.SelectedItem
        if($row.Id -cnotmatch '^TGF-BIOS-0(0[1-9]|1[0-5])$'){return}
        try{
            . (Join-Path $src 'gui\HardwareDoctorView.ps1')
            Show-TGFHardwareDoctor -Owner ([Windows.Window]::GetWindow($view.OpenFirmware)) -FirmwareId $row.Id
        }catch{$view.Foot.Text=$_.Exception.Message}
    })
    $view.OpenSettings.Add_Click({
        if ($view.OpenSettings.Tag) {
            try { Start-Process -FilePath $view.OpenSettings.Tag -ErrorAction Stop }
            catch { $view.Foot.Text = 'Diese Einstellungsseite ist auf diesem PC nicht verfügbar.' }
        }
    })
    $window.Add_PreviewKeyDown({
        param($sender,$eventArgs)
        if ($eventArgs.Key -eq 'F' -and [Windows.Input.Keyboard]::Modifiers -eq 'Control') {
            $view.Profiles.SelectedIndex = 0
            $null = $view.Search.Focus()
            $view.Search.SelectAll()
            $eventArgs.Handled = $true
        } elseif ($eventArgs.Key -eq 'Escape' -and $view.Search.Text) {
            $view.Search.Clear()
            $eventArgs.Handled = $true
        }
    })
    $view.Diagnostics.Add_Click({
        try { . (Join-Path $src 'gui\DiagnosticsView.ps1'); Show-TGFDiagnosticsView -Owner $window }
        catch { $template='Systemcheck: {0}';$view.Foot.Text = ($(if($inEnglish){[TgfLanguage]::Text($template)}else{$template}) -f $_) }
    })
    $view.Benchmark.Add_Click({
        try { . (Join-Path $src 'gui\BenchmarkView.ps1'); Show-TGFBenchmarkView -Owner $window }
        catch { $view.Foot.Text = "Benchmark: $_" }
    })
    $view.FrameTimes.Add_Click({
        try { . (Join-Path $src 'gui\FrameView.ps1'); Show-TGFFrameView -Owner $window }
        catch { $template='Spielanalyse: {0}';$view.Foot.Text = ($(if($inEnglish){[TgfLanguage]::Text($template)}else{$template}) -f $_) }
    })
    $view.OpenTools.Add_Click({
        try { Start-Process -FilePath $launcher -ArgumentList '-Mode GUI' -WindowStyle Hidden -ErrorAction Stop }
        catch { $view.Foot.Text = $_.Exception.Message }
    })
    $startReview={param([string[]]$selection,[bool]$undo,[bool]$single)
        try {
            if($state.Child -or !$selection.Count -or @($selection|Where-Object {$_ -cnotmatch '^TGF-[A-Za-z0-9-]+$'}).Count){throw 'Ungültige Auswahl.'}
            $ids = $selection -join ','
            if ($ids.Length -gt 16000) { throw 'Bitte in kleineren Gruppen prüfen.' }
            $flag = if ($undo) { '-UndoSelection' } else { '-Selection' }
            $process = Start-Process -FilePath $launcher -ArgumentList "$flag $ids" -WindowStyle Hidden -PassThru -ErrorAction Stop
            $view.Review.IsEnabled = $false
            $view.SingleApply.IsEnabled=$false;$view.SingleUndo.IsEnabled=$false
            $view.Reload.IsEnabled = $false
            $view.Foot.Text = if($inEnglish){'Waiting for review and confirmation in the second window…'}else{'Warte auf die Prüfung und Bestätigung im zweiten Fenster…'}
            $state.SingleReview=$single
            $state.Child = $process
            $childTimer.Start()
        } catch { $view.Foot.Text = $_.Exception.Message }
    }
    $view.DirectMode.Add_Checked({if(-not $state.Child -and -not $state.Worker){$directColumn.Visibility='Visible'}})
    $view.DirectMode.Add_Unchecked({$directColumn.Visibility='Collapsed'})
    $view.Entries.AddHandler([Windows.Controls.Primitives.ButtonBase]::ClickEvent,[Windows.RoutedEventHandler]{
        param($sender,$eventArgs)
        $box=$eventArgs.OriginalSource
        if($box -isnot [Windows.Controls.CheckBox] -or $box.Tag -ne 'DirectAction'){return}
        $row=$box.DataContext
        if($row){$box.SetCurrentValue([Windows.Controls.Primitives.ToggleButton]::IsCheckedProperty,[bool]$row.CanUndo)}
        $eventArgs.Handled=$true
        if(-not $view.DirectMode.IsChecked -or $state.Worker -or $state.Child -or -not (Test-TGFDirectSingleRow $row)){return}
        $state.DirectPending=$true
        & $startReview @([string]$row.Id) ([bool]$row.CanUndo) $true
        if($state.Child){foreach($key in 'DirectMode','Entries','Profiles','Search','Toggle','ChooseProfile','Clear'){$view[$key].IsEnabled=$false}}
        if(-not $state.Child){$state.DirectPending=$false;$state.PreserveDirect=$true;Start-TGFScan}
    })
    $view.Review.Add_Click({& $startReview @($state.Pick.Keys) ([bool]$state.Undo) $false})
    $view.SingleApply.Add_Click({$row=$view.Entries.SelectedItem;if($row -and $row.CanApply){& $startReview @([string]$row.Id) $false $true}})
    $view.SingleUndo.Add_Click({$row=$view.Entries.SelectedItem;if($row -and $row.CanUndo){& $startReview @([string]$row.Id) $true $true}})
    $childTimer = [Windows.Threading.DispatcherTimer]::new()
    $childTimer.Interval = [TimeSpan]::FromMilliseconds(300)
    $childTimer.Add_Tick({
        if (-not $state.Child.HasExited) { return }
        $childTimer.Stop()
        $code = $state.Child.ExitCode
        $state.Child.Dispose()
        $state.Child = $null
        $view.Reload.IsEnabled = $true
        if($state.DirectPending){$state.DirectPending=$false;$state.PreserveDirect=$true;Start-TGFScan;return}
        if (($code -eq 0 -or $code -eq 3) -and $state.SingleReview) { Update-TGFSelectionInfo; $view.Foot.Text=if($inEnglish){'Individual action finished. Reload to refresh status; your selection remains.'}else{'Einzelaktion beendet. Status bei Bedarf neu laden; die Auswahl bleibt erhalten.'} }
        elseif ($code -eq 0 -or $code -eq 3) { Start-TGFScan }
        else { Update-TGFSelectionInfo; $view.Foot.Text = 'Vorgang abgebrochen oder nicht verfügbar.' }
    })
    foreach ($key in $labels.Keys) {
        $file = Join-Path $src "profiles\$key.json"
        $state.Profiles[$key] = Get-Content -LiteralPath $file -Encoding UTF8 -Raw | ConvertFrom-Json
    }
    $labels['new'] = 'Desktop & Eingabe'
    $labels['play'] = 'Gaming & Grafik'
    $labels['extras'] = 'Neue Einzeloptionen'
    $labels['windows50'] = 'Windows & Browser'
    $labels['permissions50'] = 'App-Berechtigungen'
    $labels['preferences50'] = 'Speicher, Suche & Sync'
    $labels['research'] = 'Windows-Fundstücke'
    $labels['blocked'] = 'Gesperrte Aktionen'
    $labels['aliases'] = 'Weitere Kennungen'
    $labels['available'] = 'Auf diesem PC'
    $labels['all'] = 'Gesamter Katalog'
    $labels['chosen'] = 'Meine Auswahl'
    $labels['history'] = 'Rücknahme'
    $sections = @('all','new','play','research','extras','windows50','permissions50','preferences50','available','chosen','history')
    $order = $sections + @($labels.Keys | Where-Object { $_ -notin $sections -and $_ -notin 'blocked','aliases' }) + @('blocked','aliases')
    foreach ($key in $order) {
        $item = [Windows.Controls.ListBoxItem]::new()
        $item.Tag = $key
        $item.Content = if($inEnglish){[TgfLanguage]::Text($labels[$key])}else{$labels[$key]}
        $item.ToolTip=$item.Content
        if ($key -eq 'GamingLight') { $item.Margin = '0,14,0,1' }
        $null = $view.Profiles.Items.Add($item)
    }
    if ($SelfTest) {
        $window.Opacity = 0
        $window.ShowActivated = $false
        $window.ShowInTaskbar = $false
    }
    $window.Add_Loaded({
        try { Start-TGFScan }
        catch { $state.Exception = $_.Exception.Message; $view.Foot.Text = $state.Exception; if ($SelfTest) { $window.Close() } }
    })
    $null = $(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
    $timer.Stop()
    $childTimer.Stop()
    if ($state.Worker) { $state.Worker.Stop(); $state.Worker.Dispose() }
    if ($SelfTest) {
        if (-not $state.Tests) { throw "Startcenter fehlgeschlagen. $($state.Exception)" }
        "PASS: WPF dispatcher, $($state.Items.Count) catalog entries, $($state.Profiles.Count) profiles, search and selection"
    }
}
