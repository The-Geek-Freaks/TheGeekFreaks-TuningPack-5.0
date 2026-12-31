#Requires -Version 5.1
# Sets one provider of the DNS catalog on the physical adapter that carries the IPv4 default route and
# keeps a record for the way back. Reading works without elevation. Writing needs an elevated caller;
# nothing in this file raises rights on its own.
if (-not (Get-Command Get-TGFDnsCatalog -CommandType Function -ErrorAction SilentlyContinue)) { . (Join-Path $PSScriptRoot 'DnsBenchmark.ps1') }

function Test-TGFDnsApplyAdmin {
    $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Get-TGFDnsApplyRecordPath { Join-Path $env:LOCALAPPDATA 'TGF5\dns-apply.json' }
function Test-TGFDnsRestoreAvailable {
    # A standard user may have picked a different administrator at the Windows prompt.
    # Only the elevated worker can check that account's saved settings.
    if (-not (Test-TGFDnsApplyAdmin)) { return $true }
    Test-Path -LiteralPath (Get-TGFDnsApplyRecordPath) -PathType Leaf -ErrorAction SilentlyContinue
}
function Get-TGFDnsApplyAdapter {
    $adapter = Get-TGFRequiredPhysicalAdapter
    if (-not $adapter -or [string]$adapter.Status -ne 'Up') { throw 'Kein aktiver physischer Standardadapter.' }
    return $adapter
}
# Windows keeps hand-set servers in NameServer. An empty value means the servers come from DHCP or the router.
function Get-TGFDnsApplySource {
    param([Parameter(Mandatory)][string]$Guid, [ValidateSet('IPv4', 'IPv6')][string]$Family = 'IPv4')
    $branch = if ($Family -eq 'IPv4') { 'Tcpip' } else { 'Tcpip6' }
    $props = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$branch\Parameters\Interfaces\$Guid" -ErrorAction Stop
    if ([string]::IsNullOrWhiteSpace([string]$props.NameServer)) { 'Automatic' } else { 'Manual' }
}
function Get-TGFDnsApplyState {
    param([Parameter(Mandatory)][int]$Index, [ValidateSet('IPv4', 'IPv6')][string]$Family = 'IPv4')
    $adapter = Get-NetAdapter -InterfaceIndex $Index -ErrorAction Stop
    $guid = ([guid]$adapter.InterfaceGuid).ToString('B')
    $servers = @((Get-DnsClientServerAddress -InterfaceIndex $Index -AddressFamily $Family -ErrorAction Stop).ServerAddresses | Where-Object { $_ })
    return @{ Guid = $guid; Index = $Index; Family = $Family; Source = (Get-TGFDnsApplySource -Guid $guid -Family $Family); Servers = $servers }
}
function Test-TGFDnsApplyAddress {
    param([string]$Address, [ValidateSet('IPv4', 'IPv6')][string]$Family)
    $parsed = $null
    if (-not [Net.IPAddress]::TryParse($Address, [ref]$parsed)) { return $false }
    $expected = if ($Family -eq 'IPv4') { [Net.Sockets.AddressFamily]::InterNetwork } else { [Net.Sockets.AddressFamily]::InterNetworkV6 }
    return $parsed.AddressFamily -eq $expected
}
function Test-TGFDnsApplyMatch {
    param($Actual, [string]$Source, [string[]]$Servers)
    if ($Actual.Source -ne $Source) { return $false }
    if ($Source -ne 'Manual') { return $true }
    $current = @($Actual.Servers); $expected = @($Servers)
    if ($current.Count -ne $expected.Count) { return $false }
    for ($i = 0; $i -lt $current.Count; $i++) {
        $a = $null; $b = $null
        if (-not [Net.IPAddress]::TryParse([string]$current[$i], [ref]$a) -or -not [Net.IPAddress]::TryParse([string]$expected[$i], [ref]$b) -or -not $a.Equals($b)) { return $false }
    }
    return $true
}
# IPv4 always. IPv6 only when the provider publishes a pair and the adapter has an IPv6 default route;
# otherwise the router's IPv6 resolver would keep answering next to the new IPv4 servers.
function Get-TGFDnsApplyTargets {
    param([Parameter(Mandatory)][string]$ProviderKey, [Parameter(Mandatory)][int]$Index)
    $catalog = Get-TGFDnsCatalog
    $key = @($catalog.Keys | Where-Object { $_ -ceq $ProviderKey })
    if ($key.Count -ne 1) { throw 'Unbekannter DNS-Anbieter.' }
    $provider = $catalog[$key[0]]
    $targets = [ordered]@{ IPv4 = @([string]$provider.IPv4Primary, [string]$provider.IPv4Secondary) }
    $routed = @(Get-NetRoute -InterfaceIndex $Index -AddressFamily IPv6 -DestinationPrefix '::/0' -ErrorAction SilentlyContinue).Count -gt 0
    if ($routed -and $provider.IPv6Primary -and $provider.IPv6Secondary) { $targets.IPv6 = @([string]$provider.IPv6Primary, [string]$provider.IPv6Secondary) }
    foreach ($family in @($targets.Keys)) {
        foreach ($address in $targets[$family]) { if (-not (Test-TGFDnsApplyAddress $address $family)) { throw 'Katalogadresse ungültig.' } }
    }
    return @{ Key = $key[0]; Provider = $provider; Targets = $targets; Ipv6Untouched = ($routed -and -not $targets.Contains('IPv6')) }
}
# Read-only. Shows what a change would do before anyone confirms it.
# Bind the confirmed adapter, current settings and target addresses across the elevation prompt.
# The token only checks for a stale preview. The worker always obtains addresses from the local catalog.
function Get-TGFDnsPreviewId {
    param([guid]$AdapterId, [string]$ProviderKey, [array]$Families)
    $parts = @($AdapterId.ToString('D'), $ProviderKey)
    foreach ($row in $Families) {
        $parts += @($row.Family, $row.BeforeSource, (@($row.BeforeServers) -join ','), (@($row.AppliedServers) -join ','))
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($parts -join '|')))).Replace('-','') }
    finally { $sha.Dispose() }
}
function Get-TGFDnsApplyPreview {
    param([Parameter(Mandatory)][string]$ProviderKey)
    $adapter = Get-TGFDnsApplyAdapter
    $plan = Get-TGFDnsApplyTargets -ProviderKey $ProviderKey -Index $adapter.ifIndex
    $families = @(foreach ($family in $plan.Targets.Keys) {
            $now = Get-TGFDnsApplyState -Index $adapter.ifIndex -Family $family
            if ([guid]$now.Guid -ne [guid]$adapter.InterfaceGuid) { throw 'Adapter hat sich geändert.' }
            [pscustomobject]@{ Family = $family; BeforeSource = $now.Source; BeforeServers = @($now.Servers); AppliedServers = @($plan.Targets[$family])
                Unchanged = (Test-TGFDnsApplyMatch $now 'Manual' $plan.Targets[$family]) }
        })
    [pscustomobject]@{ ProviderKey = $plan.Key; Name = $plan.Provider.Name; Purpose = $plan.Provider.Purpose; Adapter = [string]$adapter.Name
        PreviewId = Get-TGFDnsPreviewId $adapter.InterfaceGuid $plan.Key $families
        Guid = ([guid]$adapter.InterfaceGuid).ToString('B'); Families = $families; Ipv6Untouched = $plan.Ipv6Untouched
        Unchanged = (@($families | Where-Object { -not $_.Unchanged }).Count -eq 0); Admin = (Test-TGFDnsApplyAdmin) }
}
function Read-TGFDnsApplyRecord {
    $path = Get-TGFDnsApplyRecordPath
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    $item = Get-Item -LiteralPath $path -Force -ErrorAction Stop
    if ($item.Length -gt 16384 -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'DNS-Sicherung ist nicht lesbar.' }
    $data = Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    $guid = [guid]::Empty
    $entries = @($data.Families)
    if ($data.Schema -cne 'tgf-dns-apply-v1' -or -not [guid]::TryParse([string]$data.Guid, [ref]$guid) -or $data.ProviderKey -isnot [string] -or $entries.Count -lt 1 -or $entries.Count -gt 2) { throw 'DNS-Sicherung ungültig.' }
    $seen = @{}
    foreach ($entry in $entries) {
        $family = [string]$entry.Family
        if ($family -cnotin 'IPv4', 'IPv6' -or $seen.ContainsKey($family) -or $entry.BeforeSource -cnotin 'Automatic', 'Manual') { throw 'DNS-Sicherung ungültig.' }
        $seen[$family] = $true
        $before = @($entry.BeforeServers | Where-Object { $_ }); $applied = @($entry.AppliedServers | Where-Object { $_ })
        if ($before.Count -gt 8 -or $applied.Count -ne 2 -or ($entry.BeforeSource -ceq 'Manual' -and -not $before.Count)) { throw 'DNS-Sicherung ungültig.' }
        foreach ($address in @($before + $applied)) { if (-not (Test-TGFDnsApplyAddress ([string]$address) $family)) { throw 'DNS-Sicherung ungültig.' } }
    }
    return [pscustomobject]@{ Schema = 'tgf-dns-apply-v1'; Created = [string]$data.Created; Guid = $guid.ToString('B'); Adapter = [string]$data.Adapter; ProviderKey = [string]$data.ProviderKey
        Families = @(foreach ($entry in $entries) { [pscustomobject]@{ Family = [string]$entry.Family; BeforeSource = [string]$entry.BeforeSource
                    BeforeServers = @($entry.BeforeServers | Where-Object { $_ } | ForEach-Object { [string]$_ }); AppliedServers = @($entry.AppliedServers | ForEach-Object { [string]$_ }) } }) }
}
function Write-TGFDnsApplyRecord {
    param([Parameter(Mandatory)]$Record)
    $path = Get-TGFDnsApplyRecordPath
    $folder = Split-Path -Parent $path
    $directory = [IO.Directory]::CreateDirectory($folder)
    if ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Verknüpfter Ordner für die DNS-Sicherung ist nicht zulässig.' }
    $tmp = Join-Path $folder ('dns-apply-' + [guid]::NewGuid().ToString('N') + '.tmp')
    try {
        $bytes = [Text.UTF8Encoding]::new($false).GetBytes(($Record | ConvertTo-Json -Depth 6))
        $stream = [IO.File]::Open($tmp, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try { $stream.Write($bytes, 0, $bytes.Length); $stream.Flush($true) } finally { $stream.Dispose() }
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            if ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Verknüpfte DNS-Sicherung ist nicht zulässig.' }
            # PowerShell turns $null into an empty string for string parameters; Replace needs a real null for "no backup file".
            [IO.File]::Replace($tmp, $path, [NullString]::Value)
        } else { [IO.File]::Move($tmp, $path) }
    } finally { if (Test-Path -LiteralPath $tmp -PathType Leaf) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue } }
}
function Remove-TGFDnsApplyRecord {
    $path = Get-TGFDnsApplyRecordPath
    if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path -Force -ErrorAction Stop }
}
function Set-TGFDnsApplyFamily {
    param([Parameter(Mandatory)][int]$Index, [Parameter(Mandatory)][string]$Family, [Parameter(Mandatory)][string]$Source, [string[]]$Servers = @())
    $target = Get-DnsClientServerAddress -InterfaceIndex $Index -AddressFamily $Family -ErrorAction Stop
    if ($Source -eq 'Automatic') { Set-DnsClientServerAddress -InputObject $target -ResetServerAddresses -ErrorAction Stop }
    else { Set-DnsClientServerAddress -InputObject $target -ServerAddresses @($Servers) -ErrorAction Stop }
    $after = Get-TGFDnsApplyState -Index $Index -Family $Family
    if (-not (Test-TGFDnsApplyMatch $after $Source $Servers)) { throw "DNS-Rücklesen fehlgeschlagen ($Family)." }
}
# One query to one of the new servers, with the probe the benchmark uses. Returns its status text.
function Invoke-TGFDnsApplyProbe {
    param([Parameter(Mandatory)][string]$Server, [Parameter(Mandatory)][string]$Domain)
    if (-not ('TGF.DnsProbe' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'DnsProbe.cs') -ErrorAction Stop }
    $elapsed = 0.0
    [string][TGF.DnsProbe]::Query($Server, $Domain, 1, 1200, [ref]$elapsed)
}
# Asks the servers that were just set, not the Windows resolver: that one may answer through another adapter
# and needs close to a minute to give up on unreachable servers. One address from one server is enough.
function Test-TGFDnsApplyResolution {
    param([Parameter(Mandatory)][string[]]$Servers)
    foreach ($round in 1, 2) {
        foreach ($domain in @(Get-TGFDnsDomains | Select-Object -First 2)) {
            foreach ($server in $Servers) {
                try { if ((Invoke-TGFDnsApplyProbe -Server $server -Domain $domain) -eq 'OK') { return $true } }
                catch { Write-Verbose "$server · $domain · $($_.Exception.Message)" }
            }
        }
        if ($round -eq 1) { Start-Sleep -Milliseconds 500 }
    }
    return $false
}
# Puts every listed family back to the state it had when this call began. Returns the families that could not be restored.
function Undo-TGFDnsApplyEntries {
    param([Parameter(Mandatory)][int]$Index, [array]$Entries)
    @(foreach ($entry in @($Entries)) {
            try { Set-TGFDnsApplyFamily -Index $Index -Family $entry.Family -Source $entry.StartSource -Servers @($entry.StartServers) }
            catch { "$($entry.Family): $($_.Exception.Message)" }
        })
}
function Set-TGFDnsProviderServers {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$ProviderKey, [ValidatePattern('\A[0-9A-Fa-f]{64}\z')][string]$PreviewId)
    if (-not (Test-TGFDnsApplyAdmin)) { throw 'Administratorrechte erforderlich.' }
    $adapter = Get-TGFDnsApplyAdapter
    $index = [int]$adapter.ifIndex
    $guid = ([guid]$adapter.InterfaceGuid).ToString('B')
    $plan = Get-TGFDnsApplyTargets -ProviderKey $ProviderKey -Index $index
    # A missing receipt is fine. An unreadable one may still be the user's only way back.
    $previous = Read-TGFDnsApplyRecord
    # One record, one adapter. Replacing it would lose the way back for the adapter that was changed first.
    if ($previous -and $previous.Guid -ine $guid) { throw ('Für den Adapter „{0}“ ist noch eine DNS-Sicherung offen. Bitte dort zuerst die vorherige Einstellung wiederherstellen.' -f $previous.Adapter) }
    $entries = @(foreach ($family in $plan.Targets.Keys) {
            $now = Get-TGFDnsApplyState -Index $index -Family $family
            if ($now.Guid -ine $guid) { throw 'Adapter hat sich geändert.' }
            $beforeSource = $now.Source; $beforeServers = @($now.Servers)
            # A second change keeps the first saved state, so the way back still leads to the setting before TGF touched it.
            $old = if ($previous) { @($previous.Families | Where-Object { $_.Family -ceq $family }) | Select-Object -First 1 }
            if ($old -and (Test-TGFDnsApplyMatch $now 'Manual' @($old.AppliedServers))) { $beforeSource = $old.BeforeSource; $beforeServers = @($old.BeforeServers) }
            [pscustomobject]@{ Family = $family; BeforeSource = $beforeSource; BeforeServers = $beforeServers; AppliedSource = 'Manual'; AppliedServers = @($plan.Targets[$family])
                StartSource = $now.Source; StartServers = @($now.Servers); Keep = $true }
        })
    if ($PreviewId) {
        $current = @(foreach ($entry in $entries) {
            [pscustomobject]@{ Family=$entry.Family; BeforeSource=$entry.StartSource; BeforeServers=$entry.StartServers; AppliedServers=$entry.AppliedServers }
        })
        if ($PreviewId -ine (Get-TGFDnsPreviewId $guid $plan.Key $current)) {
            $drift = [InvalidOperationException]::new('Die DNS-Vorschau ist veraltet. Bitte Adapter und Adressen erneut prüfen.')
            $drift.Data['TgfDrift'] = $true
            throw $drift
        }
    }
    # A family the earlier provider set and the new one does not cover goes back to its saved state.
    if ($previous) {
        foreach ($old in @($previous.Families | Where-Object { -not $plan.Targets.Contains([string]$_.Family) })) {
            $now = Get-TGFDnsApplyState -Index $index -Family $old.Family
            if (-not (Test-TGFDnsApplyMatch $now 'Manual' @($old.AppliedServers))) { continue }
            $entries += [pscustomobject]@{ Family = $old.Family; BeforeSource = $old.BeforeSource; BeforeServers = @($old.BeforeServers); AppliedSource = $old.BeforeSource; AppliedServers = @($old.BeforeServers)
                StartSource = $now.Source; StartServers = @($now.Servers); Keep = $false }
        }
    }
    $needs = @($entries | Where-Object { -not (Test-TGFDnsApplyMatch (Get-TGFDnsApplyState -Index $index -Family $_.Family) $_.AppliedSource $_.AppliedServers) })
    $result = [ordered]@{ Success = $true; Changed = $false; RolledBack = $false; ProviderKey = $plan.Key; Name = $plan.Provider.Name; Adapter = [string]$adapter.Name
        Families = @($plan.Targets.Keys); Ipv6Untouched = $plan.Ipv6Untouched; Message = '' }
    # Typographic quotes end a double-quoted PowerShell string, so these messages use single quotes and -f.
    if (-not $needs.Count) { $result.Message = '{0} ist auf „{1}“ bereits gesetzt.' -f $plan.Provider.Name, $adapter.Name; return [pscustomobject]$result }
    $record = [ordered]@{ Schema = 'tgf-dns-apply-v1'; Created = (Get-Date).ToString('o'); Guid = $guid; Adapter = [string]$adapter.Name; ProviderKey = $plan.Key
        Families = @($entries | Where-Object Keep | ForEach-Object { [ordered]@{ Family = $_.Family; BeforeSource = $_.BeforeSource; BeforeServers = @($_.BeforeServers); AppliedServers = @($_.AppliedServers) } }) }
    Write-TGFDnsApplyRecord $record
    $failure = $null
    try {
        foreach ($entry in $needs) { Set-TGFDnsApplyFamily -Index $index -Family $entry.Family -Source $entry.AppliedSource -Servers @($entry.AppliedServers) }
        try { Clear-DnsClientCache -ErrorAction Stop } catch { Write-Verbose "DNS-Cache nicht geleert: $($_.Exception.Message)" }
        if (-not (Test-TGFDnsApplyResolution -Servers @($plan.Targets['IPv4']))) { $failure = "Mit $($plan.Provider.Name) ließ sich kein Testname auflösen." }
    } catch { $failure = $_.Exception.Message }
    if (-not $failure) {
        $result.Changed = $true
        $result.Message = '{0} auf „{1}“ gesetzt und zurückgelesen ({2}). Namensauflösung geprüft. Die vorherige Einstellung ist gesichert.' -f $plan.Provider.Name, $adapter.Name, ($result.Families -join ', ')
        return [pscustomobject]$result
    }
    # Back to the state this call started from. The saved record goes back to what it was as well.
    $stuck = @(Undo-TGFDnsApplyEntries -Index $index -Entries $needs)
    try { Clear-DnsClientCache -ErrorAction Stop } catch { Write-Verbose "DNS-Cache nicht geleert: $($_.Exception.Message)" }
    if ($stuck.Count) {
        $problem = [InvalidOperationException]::new("$failure Die vorherige Einstellung ließ sich nicht vollständig zurücksetzen ($($stuck -join '; ')). Die Sicherung bleibt erhalten.")
        $problem.Data['TgfRestoreFailed'] = $true
        throw $problem
    }
    if ($previous) { Write-TGFDnsApplyRecord $previous } else { Remove-TGFDnsApplyRecord }
    $result.Success = $false; $result.RolledBack = $true
    $result.Message = "$failure Die vorherige Einstellung ist wieder aktiv; es wurde nichts dauerhaft geändert."
    return [pscustomobject]$result
}
function Restore-TGFDnsProviderServers {
    [CmdletBinding()]param()
    if (-not (Test-TGFDnsApplyAdmin)) { throw 'Administratorrechte erforderlich.' }
    $record = Read-TGFDnsApplyRecord
    if (-not $record) { return [pscustomobject]@{ Success = $true; Changed = $false; NoRecord = $true; Message = 'Keine gesicherte DNS-Einstellung vorhanden. Nichts geändert.' } }
    $found = @(Get-NetAdapter -ErrorAction Stop | Where-Object { ([guid]$_.InterfaceGuid) -eq ([guid]$record.Guid) })
    if ($found.Count -ne 1) { throw 'Gesicherter Adapter nicht eindeutig verfügbar.' }
    $index = [int]$found[0].ifIndex
    $todo = @(foreach ($entry in $record.Families) {
            $now = Get-TGFDnsApplyState -Index $index -Family $entry.Family
            if (Test-TGFDnsApplyMatch $now $entry.BeforeSource @($entry.BeforeServers)) { continue }
            if (-not (Test-TGFDnsApplyMatch $now 'Manual' @($entry.AppliedServers))) { throw 'DNS wurde zwischenzeitlich geändert. Die Sicherung bleibt erhalten.' }
            $entry
        })
    foreach ($entry in $todo) { Set-TGFDnsApplyFamily -Index $index -Family $entry.Family -Source $entry.BeforeSource -Servers @($entry.BeforeServers) }
    Remove-TGFDnsApplyRecord
    try { Clear-DnsClientCache -ErrorAction Stop } catch { Write-Verbose "DNS-Cache nicht geleert: $($_.Exception.Message)" }
    return [pscustomobject]@{ Success = $true; Changed = ($todo.Count -gt 0); NoRecord = $false; Adapter = [string]$found[0].Name
        Message = ('Vorherige DNS-Einstellung auf „{0}“ wiederhergestellt und zurückgelesen.' -f $found[0].Name) }
}
# Read-only summary for the DNS window: what the adapter uses now and whether a saved setting is visible to this account.
function Get-TGFDnsApplyStatus {
    $adapter = Get-TGFDnsApplyAdapter
    $families = @(foreach ($family in 'IPv4', 'IPv6') {
            try { $now = Get-TGFDnsApplyState -Index $adapter.ifIndex -Family $family; [pscustomobject]@{ Family = $family; Source = $now.Source; Servers = @($now.Servers) } }
            catch { Write-Verbose "$family · $($_.Exception.Message)" }
        })
    $record = $null
    try { $record = Read-TGFDnsApplyRecord } catch { Write-Verbose $_.Exception.Message }
    [pscustomobject]@{ Adapter = [string]$adapter.Name; Families = $families; HasRecord = [bool]$record; RecordProvider = if ($record) { $record.ProviderKey } else { $null } }
}
