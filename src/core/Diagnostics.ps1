#Requires -Version 5.1
# Read-only diagnostics. Collection failures are reported as Unknown.
function Get-TGFDiagnostics {
    [CmdletBinding()]
    param()
    $items = New-Object System.Collections.Generic.List[object]
    function Add-DiagnosticItem {
        param($Section, $Title, $Status, $Value, $Detail, $SettingsUri)
        $items.Add([pscustomobject]@{ Section=$Section; Title=$Title; Status=$Status; Value=[string]$Value; Detail=[string]$Detail; SettingsUri=[string]$SettingsUri })
    }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        Add-DiagnosticItem 'System' 'Windows' 'Info' ("{0} (Build {1})" -f $os.Caption,$os.BuildNumber) 'Von Windows gemeldetes Betriebssystem.' 'ms-settings:about'
        if ([double]$os.TotalVisibleMemorySize -le 0) { throw 'Windows returned no physical memory capacity.' }
        $totalGB = [math]::Round([double]$os.TotalVisibleMemorySize / 1MB, 1)
        $freeGB = [math]::Round([double]$os.FreePhysicalMemory / 1MB, 1)
        Add-DiagnosticItem 'System' 'Arbeitsspeicher' 'Info' ("{0} GB verfügbar von {1} GB" -f $freeGB,$totalGB) 'Aktuell verfügbarer Arbeitsspeicher. Windows verwendet freien Speicher auch als Cache.' 'ms-settings:about'
    } catch { Add-DiagnosticItem 'System' 'Windows and memory' 'Unknown' '' $_.Exception.Message 'ms-settings:about' }
    try {
        $drive = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'" -ErrorAction Stop
        if (-not $drive -or [double]$drive.Size -le 0) { throw 'System volume capacity unavailable.' }
        $freePercent = [math]::Round(100 * [double]$drive.FreeSpace / [double]$drive.Size, 1)
        $status = if ($freePercent -lt 10) { 'Check' } else { 'Info' }
        Add-DiagnosticItem 'Speicher' 'Freier Speicher auf Systemlaufwerk' $status ("{0} GB ({1}%)" -f [math]::Round([double]$drive.FreeSpace / 1GB,1),$freePercent) 'Freier Speicher auf dem Windows-Systemlaufwerk.' 'ms-settings:storagesense'
    } catch { Add-DiagnosticItem 'Speicher' 'Freier Speicher auf Systemlaufwerk' 'Unknown' '' $_.Exception.Message 'ms-settings:storagesense' }
    try {
        $out = & powercfg.exe /getactivescheme 2>&1
        if ($LASTEXITCODE -ne 0) { throw "powercfg exited with code $LASTEXITCODE" }
        $line = ($out | Out-String).Trim()
        if ($line -notmatch '[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}') { throw 'Power scheme output could not be read.' }
        $planName = if ($line -match '\(([^()]*)\)') { $Matches[1] } else { 'Name nicht verfügbar' }
        Add-DiagnosticItem 'Energie' 'Aktiver Energiesparplan' 'Info' $planName 'Aktiver Energiesparplan laut Windows.' 'ms-settings:powersleep'
    } catch { Add-DiagnosticItem 'Energie' 'Aktiver Energiesparplan' 'Unknown' '' $_.Exception.Message 'ms-settings:powersleep' }
    try {
        $paths = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
        $flags = @()
        if (Test-Path -LiteralPath $paths[0] -ErrorAction Stop) { $flags += 'Komponentenwartung' }
        if (Test-Path -LiteralPath $paths[1] -ErrorAction Stop) { $flags += 'Windows Update' }
        $rename = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction Stop
        if ($rename.PendingFileRenameOperations) { $flags += 'Vorgemerkte Dateioperationen' }
        $status = if ($flags.Count) { 'Check' } else { 'Info' }
        $value = if ($flags.Count) { $flags -join ', ' } else { 'Keine Markierung gefunden' }
        Add-DiagnosticItem 'System' 'Ausstehender Neustart' $status $value 'Windows-Update, Komponentenwartung und vorgemerkte Dateioperationen werden geprüft. Die Anzeige allein belegt keine akute Störung.' 'ms-settings:windowsupdate'
    } catch { Add-DiagnosticItem 'System' 'Ausstehender Neustart' 'Unknown' '' $_.Exception.Message 'ms-settings:windowsupdate' }
    try {
        $entries = @(Get-CimInstance Win32_StartupCommand -ErrorAction Stop)
        Add-DiagnosticItem 'Autostart' 'Autostart-Einträge' 'Info' ("{0} Einträge" -f $entries.Count) 'Von Windows gemeldete Einträge. Weitere Autostart-Mechanismen sind möglich.' 'ms-settings:startupapps'
    } catch { Add-DiagnosticItem 'Autostart' 'Autostart-Einträge' 'Unknown' '' $_.Exception.Message 'ms-settings:startupapps' }
    try {
        $devices = @(Get-CimInstance Win32_PnPEntity -Filter 'ConfigManagerErrorCode <> 0' -ErrorAction Stop)
        $disabled = @($devices | Where-Object ConfigManagerErrorCode -eq 22)
        $problems = @($devices | Where-Object { $_.ConfigManagerErrorCode -notin 22,45 -and $_.Present -ne $false })
        $status = if ($problems.Count) { 'Check' } else { 'OK' }
        $examples = @($problems | Select-Object -First 8 | ForEach-Object {
            $reason = if ($_.ConfigManagerErrorCode -eq 10) { 'Start fehlgeschlagen' } else { 'Gerätestatus prüfen' }
            "$($_.Name) · Code $($_.ConfigManagerErrorCode) · $reason"
        })
        $detail = if ($examples.Count) { $examples -join [Environment]::NewLine } else { 'Keine betroffenen angeschlossenen Geräte gemeldet.' }
        Add-DiagnosticItem 'Geräte' 'Geräte mit Fehlern' $status "$($problems.Count) betroffen" $detail 'ms-settings:devices'
        Add-DiagnosticItem 'Geräte' 'Deaktivierte Geräte' 'Info' "$($disabled.Count) deaktiviert" 'Code 22 kennzeichnet deaktivierte Geräte. Die Diagnose zählt sie getrennt und aktiviert keine Geräte.' 'ms-settings:devices'
    } catch { Add-DiagnosticItem 'Geräte' 'Geräte mit Fehlern' 'Unknown' '' $_.Exception.Message 'ms-settings:devices' }
    try {
        $video = @(Get-CimInstance Win32_VideoController -ErrorAction Stop)
        if (-not $video.Count) { throw 'No video controller information returned.' }
        foreach ($gpu in $video) { Add-DiagnosticItem 'Grafik' 'Grafiktreiber' 'Info' ("{0} — {1}" -f $gpu.Name,$gpu.DriverVersion) 'Von Windows gemeldete Treiberversion.' 'ms-settings:display-advancedgraphics' }
    } catch { Add-DiagnosticItem 'Grafik' 'Grafiktreiber' 'Unknown' '' $_.Exception.Message 'ms-settings:display' }
    try {
        $volume = Get-Partition -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction Stop | Get-Volume -ErrorAction Stop
        if (-not $volume.HealthStatus) { throw 'Windows meldet keinen Volume-Zustand.' }
        $status = if ([string]$volume.HealthStatus -eq 'Healthy') { 'OK' } else { 'Check' }
        $value = if ($status -eq 'OK') { 'Fehlerfrei' } else { [string]$volume.HealthStatus }
        Add-DiagnosticItem 'Speicher' 'Zustand des Systemvolumes' $status $value 'Von Windows gemeldeter Volume-Zustand. Dies ist keine vollständige Laufwerksdiagnose.' 'ms-settings:storagesense'
    } catch { Add-DiagnosticItem 'Speicher' 'Zustand des Systemvolumes' 'Unknown' '' $_.Exception.Message 'ms-settings:storagesense' }
    try {
        $routes = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop)
        $interfaces = @(Get-NetIPInterface -AddressFamily IPv4 -ErrorAction Stop)
        $ranked = foreach ($route in $routes) {
            $interface = $interfaces | Where-Object { $_.InterfaceIndex -eq $route.InterfaceIndex } | Select-Object -First 1
            if ($interface) { [pscustomobject]@{ Route=$route; Interface=$interface; Metric=([long]$route.RouteMetric + [long]$interface.InterfaceMetric) } }
        }
        $selected = $ranked | Sort-Object Metric | Select-Object -First 1
        if (-not $selected) { throw 'Keine auswertbare IPv4-Standardroute gefunden.' }
        $adapter = Get-NetAdapter -InterfaceIndex $selected.Route.InterfaceIndex -ErrorAction Stop
        $type = if ($adapter.HardwareInterface) { 'Physischer Adapter' } else { 'Virtueller Adapter oder Tunnel' }
        $detail = if ($adapter.HardwareInterface) { 'Standardroute über einen physischen Netzwerkadapter.' } else { 'Die Standardroute nutzt einen virtuellen Adapter oder Tunnel. Das kann zu einer VPN-Verbindung gehören.' }
        Add-DiagnosticItem 'Netzwerk' 'IPv4-Standardroute' 'Info' $type $detail 'ms-settings:network'
        if ($selected.Interface.NlMtu -gt 0) { Add-DiagnosticItem 'Netzwerk' 'IPv4-MTU' 'Info' ("{0} Byte" -f $selected.Interface.NlMtu) 'MTU der gewählten Schnittstelle laut Windows.' 'ms-settings:network' }
        else { Add-DiagnosticItem 'Netzwerk' 'IPv4-MTU' 'Unknown' '' 'Windows meldet keine MTU.' 'ms-settings:network' }
        try {
            $dns = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter ("InterfaceIndex = {0}" -f [int]$selected.Route.InterfaceIndex) -ErrorAction Stop
            if (-not $dns) { throw 'DNS-Konfiguration der Schnittstelle nicht verfügbar.' }
            if (-not $adapter.InterfaceGuid) { throw 'Schnittstellenkennung für die DNS-Modusprüfung fehlt.' }
            $dnsPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\' + ([guid]$adapter.InterfaceGuid).ToString('B')
            $dnsConfig = Get-ItemProperty -LiteralPath $dnsPath -ErrorAction Stop
            $value = if ($dnsConfig.NameServer) { 'Manuell konfiguriert' } elseif ($dns.DHCPEnabled) { 'Automatisch über DHCP' } else { 'Keine manuelle DNS-Liste, DHCP inaktiv' }
            Add-DiagnosticItem 'Netzwerk' 'DNS-Konfiguration' 'Info' $value 'IPv4-Schnittstellenkonfiguration. Richtlinien, VPN oder verschlüsseltes DNS können die tatsächliche Auflösung beeinflussen.' 'ms-settings:network'
        } catch { Add-DiagnosticItem 'Netzwerk' 'DNS-Konfiguration' 'Unknown' '' $_.Exception.Message 'ms-settings:network' }
    } catch {
        foreach ($title in @('IPv4-Standardroute','IPv4-MTU','DNS-Konfiguration')) { Add-DiagnosticItem 'Netzwerk' $title 'Unknown' '' $_.Exception.Message 'ms-settings:network' }
    }
    try {
        $screens = @($video | Where-Object { $_.CurrentRefreshRate -gt 1 })
        if (-not $screens.Count) { throw 'Windows meldet keine aktuelle Bildwiederholrate.' }
        foreach ($screen in $screens) { Add-DiagnosticItem 'Grafik' 'Bildwiederholrate' 'Info' ("{0} Hz" -f $screen.CurrentRefreshRate) 'Von Windows für den Grafikmodus gemeldeter Wert. Mehrere Monitore können abweichen.' 'ms-settings:display-advanced' }
    } catch { Add-DiagnosticItem 'Grafik' 'Bildwiederholrate' 'Unknown' '' $_.Exception.Message 'ms-settings:display-advanced' }
    return $items.ToArray()
}