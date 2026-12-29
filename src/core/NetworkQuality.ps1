#Requires -Version 5.1

function Test-TGFNetworkTarget {
    param([Parameter(Mandatory)][string]$Target)
    if ($Target.Length -gt 253 -or $Target -ne $Target.Trim() -or $Target -match '[\s/\\:@\[\]?#]') {
        # Colons are allowed in IPv6 addresses, never in a hostname or URL.
        $ip = $null
        if (-not [Net.IPAddress]::TryParse($Target, [ref]$ip) -or $Target -ne $Target.Trim()) { return $false }
        return $true
    }
    $ip = $null
    if ([Net.IPAddress]::TryParse($Target, [ref]$ip)) { return $true }
    if ([Uri]::CheckHostName($Target) -ne [UriHostNameType]::Dns) { return $false }
    return ($Target -match '^(?=.{1,253}\.?$)(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)*[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.?$')
}

function Invoke-TGFNetworkPingSample {
    param([string]$Target, [int]$TimeoutMs = 1000, [hashtable]$CancelState)
    $ping = New-Object System.Net.NetworkInformation.Ping
    try {
        $task = $ping.SendPingAsync($Target, $TimeoutMs)
        while (-not $task.IsCompleted) {
            if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Netzdiagnose abgebrochen') }
            Start-Sleep -Milliseconds 50
        }
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Netzdiagnose abgebrochen') }
        $reply = $task.GetAwaiter().GetResult()
        return @{ Success = ($reply.Status -eq [Net.NetworkInformation.IPStatus]::Success); LatencyMs = if ($reply.Status -eq [Net.NetworkInformation.IPStatus]::Success) { [double]$reply.RoundtripTime } else { $null }; Status = [string]$reply.Status }
    } catch [OperationCanceledException] { throw } catch {
        return @{ Success=$false; LatencyMs=$null; Status='Error'; Error=$_.Exception.Message }
    } finally { $ping.Dispose() }
}

function Get-TGFNetworkPercentile {
    param([double[]]$Values, [double]$Percentile)
    if (-not $Values.Count) { return $null }
    $sorted = @($Values | Sort-Object)
    $rank = [Math]::Max(0, [Math]::Ceiling($Percentile / 100 * $sorted.Count) - 1)
    return [double]$sorted[$rank]
}

function Get-TGFNetworkQuality {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Target,
        [ValidateRange(5,40)][int]$Count = 10,
        [hashtable]$CancelState
    )
    if (-not (Test-TGFNetworkTarget -Target $Target)) { throw 'Bitte genau eine gültige IP-Adresse oder einen DNS-Hostnamen angeben.' }
    $samples = @(); $latencies = @(); $deltas = @(); $previous = $null
    for ($i = 1; $i -le $Count; $i++) {
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Netzdiagnose abgebrochen') }
        $reply = Invoke-TGFNetworkPingSample -Target $Target -TimeoutMs 1000 -CancelState $CancelState
        $sample = @{ Index=$i; Success=[bool]$reply.Success; LatencyMs=$null; Status=[string]$reply.Status }
        if ($reply.Success -and $null -ne $reply.LatencyMs) {
            $current = [double]$reply.LatencyMs
            $sample.LatencyMs = $current
            $latencies += $current
            if ($null -ne $previous) { $deltas += [math]::Abs($current - $previous) }
            $previous = $current
        } else {
            $sample.Success = $false
            $previous = $null
            if ($reply.Error) { $sample.Error = $reply.Error }
        }
        $samples += $sample
        if ($i -lt $Count) {
            for ($delay = 0; $delay -lt 5; $delay++) {
                if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Netzdiagnose abgebrochen') }
                Start-Sleep -Milliseconds 50
            }
        }
    }
    $received = $latencies.Count
    $median = $null
    if ($received) {
        $sorted = @($latencies | Sort-Object)
        $mid = [int][Math]::Floor($received / 2)
        $median = if ($received % 2) { [double]$sorted[$mid] } else { ([double]$sorted[$mid - 1] + [double]$sorted[$mid]) / 2 }
    }
    $jitter = if ($deltas.Count) { [Math]::Round(($deltas | Measure-Object -Average).Average, 2) } else { $null }
    return @{
        Success = ($received -gt 0); Status = if ($received -eq $Count) { 'Complete' } elseif ($received -gt 0) { 'Partial' } else { 'Unavailable' }
        Target = $Target; Count = $Count; Received = $received; Lost = $Count - $received
        LossPercent = [Math]::Round(100.0 * ($Count - $received) / $Count, 2)
        MedianMs = $median; P95Ms = if ($received) { Get-TGFNetworkPercentile -Values $latencies -Percentile 95 } else { $null }
        JitterMs = $jitter; JitterPairs = $deltas.Count; Samples = $samples
        Method = 'Aufeinanderfolgende ICMP-Pings, 1 Sekunde Timeout; Jitter aus direkt benachbarten Antworten.'
        Error = if ($received -eq 0) { 'Keine ICMP-Antwort erhalten. Das Ziel oder eine Firewall kann ICMP blockieren.' } else { $null }
    }
}

function Get-TGFRouteSummary {
    [CmdletBinding()]
    param()
    try {
        $routes = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Sort-Object RouteMetric, InterfaceMetric)
        $items = @($routes | ForEach-Object {
            $route = $_
            $iface = Get-NetIPInterface -InterfaceIndex $route.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1
            $adapter = Get-NetAdapter -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue | Select-Object -First 1
            $description = [string]$adapter.InterfaceDescription
            @{
                InterfaceIndex = $route.InterfaceIndex; InterfaceAlias = $route.InterfaceAlias
                NextHop = $route.NextHop; RouteMetric = $route.RouteMetric; InterfaceMetric = $route.InterfaceMetric
                MTU = if ($iface) { $iface.NlMtu } else { $null }
                VirtualOrVPN = [bool](($description + ' ' + $route.InterfaceAlias) -match 'virtual|vpn|tunnel|wireguard|tailscale|tap|tun|hyper-v|vmware')
            }
        })
        return @{ Success=$true; Routes=$items; Scope='Passive IPv4-Standardrouten; tatsächliche Zielroute kann abweichen.'; Error=$null }
    } catch { return @{ Success=$false; Routes=@(); Scope='IPv4-Standardrouten'; Error=$_.Exception.Message } }
}
