#Requires -Version 5.1
. (Join-Path $PSScriptRoot 'NetworkQuality.ps1')
. (Join-Path $PSScriptRoot 'AdapterAdvisor.ps1')

function Test-TGFNetworkLabAdmin {
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Assert-TGFNetworkLabAdmin { if (-not (Test-TGFNetworkLabAdmin)) { throw 'Administratorrechte erforderlich.' } }
function Get-TGFNetworkLabLatency {
    param([Parameter(Mandatory)][string]$Target, [ValidateRange(5,40)][int]$Count=10, [hashtable]$CancelState)
    Get-TGFNetworkQuality -Target $Target -Count $Count -CancelState $CancelState
}
function Compare-TGFNetworkLabLatency {
    param([Parameter(Mandatory)]$Idle, [Parameter(Mandatory)]$Loaded)
    if (-not $Idle.Success -or -not $Loaded.Success -or $Idle.Target -ne $Loaded.Target) { throw 'Zwei erfolgreiche Messungen desselben Ziels erforderlich.' }
    return @{ Target=$Idle.Target; IdleMedianMs=$Idle.MedianMs; LoadedMedianMs=$Loaded.MedianMs; MedianIncreaseMs=[math]::Round($Loaded.MedianMs-$Idle.MedianMs,2); IdleP95Ms=$Idle.P95Ms; LoadedP95Ms=$Loaded.P95Ms; Note='Belastung muss während der zweiten Messung extern bestehen. Ergebnis ist eine Momentaufnahme, keine Klassifizierung.' }
}
function Get-TGFNetworkLabMtu {
    param([Parameter(Mandatory)][string]$Target, [ValidateRange(576,1500)][int]$MinMtu=576, [ValidateRange(576,1500)][int]$MaxMtu=1500)
    $ip=$null
    if (-not [Net.IPAddress]::TryParse($Target,[ref]$ip) -or $ip.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork) { throw 'Eine einzelne IPv4-Adresse erforderlich.' }
    if ($MinMtu -gt $MaxMtu) { throw 'Ungültiger MTU-Bereich.' }
    $ping=New-Object Net.NetworkInformation.Ping
    try {
        $option=New-Object Net.NetworkInformation.PingOptions(64,$true)
        $best=$null; $trials=@(); $low=$MinMtu; $high=$MaxMtu
        while ($low -le $high) {
            $candidate=[int][math]::Floor(($low+$high)/2)
            try { $reply=$ping.Send($ip,1000,(New-Object byte[] ($candidate-28)),$option); $status=[string]$reply.Status } catch { $status='Error' }
            $trials+=@{MTU=$candidate;Status=$status}
            if ($status -eq 'Success') { $best=$candidate; $low=$candidate+1 }
            elseif ($status -eq 'PacketTooBig') { $high=$candidate-1 }
            else { return @{Success=$false;Target=$Target;BestObservedMtu=$best;Trials=$trials;Error="Keine eindeutige DF-Antwort ($status). ICMP-Filter können das Ergebnis verhindern."} }
        }
        return @{Success=($null -ne $best); Target=$Target; BestObservedMtu=$best; Trials=$trials; Error=if ($null -eq $best) {'Keine Größe bestätigt.'} else {$null}; Note='Größte im gewählten Bereich bestätigte IPv4-Paketgröße, keine Garantie für andere Ziele.'}
    } finally { $ping.Dispose() }
}
function Get-TGFNetworkLabStatus {
    $connections=@(Get-NetTCPConnection -ErrorAction Stop | Group-Object State | ForEach-Object { @{State=$_.Name;Count=$_.Count} })
    $adapters=@(Get-NetAdapter -ErrorAction Stop | ForEach-Object {
        $adapter=$_; $statistics=Get-NetAdapterStatistics -Name $adapter.Name -ErrorAction SilentlyContinue
        @{ Index=$adapter.ifIndex; Name=$adapter.Name; Status=[string]$adapter.Status; LinkSpeed=[string]$adapter.LinkSpeed; Description=$adapter.InterfaceDescription; VirtualOrVPN=[bool](($adapter.Name+' '+$adapter.InterfaceDescription) -match 'virtual|vpn|tunnel|wireguard|tailscale|tap|hyper-v|vmware'); ReceivedBytes=$statistics.ReceivedBytes; SentBytes=$statistics.SentBytes; ReceivedErrors=$statistics.ReceivedPacketErrors; SentErrors=$statistics.OutboundPacketErrors }
    })
    return @{Success=$true;Timestamp=(Get-Date).ToString('o');TcpStates=$connections;Adapters=$adapters;Note='Zählerstände seit Adapterstart. Virtuell/VPN ist eine Heuristik.'}
}
function Get-TGFNetworkLabAdapterDetails {
    param([Parameter(Mandatory)][int]$InterfaceIndex)
    $adapter=Get-NetAdapter -InterfaceIndex $InterfaceIndex -ErrorAction Stop
    $items=@()
    try {
        $items=@(Get-NetAdapterAdvancedProperty -Name $adapter.Name -ErrorAction Stop | Where-Object {
            $_.RegistryKeyword -match '(?i)InterruptModeration|RSS|Checksum|Lso|Rsc|FlowControl|EEE'
        } | ForEach-Object { [pscustomobject]@{
            Name=[string]$_.DisplayName; Keyword=[string]$_.RegistryKeyword
            Value=if([string]::IsNullOrWhiteSpace([string]$_.DisplayValue)){'Unbekannt'}else{[string]$_.DisplayValue}
        } })
        $advanced=if($items.Count){'Gelesen'}else{'Keine passenden Eigenschaften gemeldet'}
    } catch { $advanced='Nicht verfügbar' }
    $rss='Unbekannt'
    try {
        $r=Get-NetAdapterRss -Name $adapter.Name -ErrorAction Stop
        if($null -ne $r.Enabled){$rss=[string]$r.Enabled}
    } catch {}
    $tcp='Unbekannt'
    try {
        $t=Get-NetTCPSetting -SettingName Internet -ErrorAction Stop | Select-Object -First 1
        if($null -ne $t.AutoTuningLevelLocal){$tcp=[string]$t.AutoTuningLevelLocal}
    } catch {}
    return @{Success=$true;Name=$adapter.Name;Index=$adapter.ifIndex;Status=[string]$adapter.Status
        Advanced=$advanced;Properties=$items;RSS=$rss;TcpAutoTuning=$tcp
        Note='Lesender Treiberstatus. Interruptmoderation, Offloads und RSS hängen von Hardware und Last ab. TCP-Wert gilt für die Internet-Vorlage und muss nicht jeder Verbindung entsprechen.'}
}
function Get-TGFNetworkLabWlan {
    $exe=Join-Path $env:SystemRoot 'System32\netsh.exe'
    $interfaces=@(& $exe wlan show interfaces 2>&1); $exit=$LASTEXITCODE
    $events=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WLAN-AutoConfig/Operational';StartTime=(Get-Date).AddDays(-7)} -MaxEvents 40 -ErrorAction SilentlyContinue | Select-Object TimeCreated,Id,LevelDisplayName,Message)
    return @{Success=($exit -eq 0); Interfaces=$interfaces; Events=$events; Error=if ($exit -ne 0) {"netsh exit $exit"} else {$null}; Note='WLAN-Ereignisse und Schnittstellenstatus; Informationen können Netzwerknamen enthalten.'}
}
function Get-TGFNetworkLabDns {
    param([Parameter(Mandatory)][string]$Target,[ValidateRange(2,10)][int]$Count=3)
    $numeric = $null
    if (-not (Test-TGFNetworkTarget $Target) -or [Net.IPAddress]::TryParse($Target,[ref]$numeric)) { throw 'Für eine DNS-Messung einen Hostnamen statt einer IP-Adresse eingeben.' }
    $samples=@()
    for ($i=0;$i -lt $Count;$i++) {
        $watch=[Diagnostics.Stopwatch]::StartNew()
        try { $addresses=@([Net.Dns]::GetHostAddresses($Target) | ForEach-Object { $_.ToString() }); $watch.Stop(); $samples+=@{Success=$true;Milliseconds=[math]::Round($watch.Elapsed.TotalMilliseconds,2);Addresses=$addresses} }
        catch { $watch.Stop(); $samples+=@{Success=$false;Milliseconds=[math]::Round($watch.Elapsed.TotalMilliseconds,2);Error=$_.Exception.Message} }
    }
    return @{Target=$Target;Samples=$samples; Note='Erste und wiederholte Auflösung über den bestehenden Systemresolver. Cachezustand ist unbekannt, es wird kein Cache geleert.'}
}
function Get-TGFNetworkLabHistory {
    param([Parameter(Mandatory)][string]$Target,[ValidateRange(1,30)][int]$Rounds=6,[ValidateRange(5,40)][int]$Count=10,[hashtable]$CancelState)
    $history=@()
    for ($i=0;$i -lt $Rounds;$i++) {
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Netzdiagnose abgebrochen') }
        $history+=@{Timestamp=(Get-Date).ToString('o');Result=(Get-TGFNetworkQuality -Target $Target -Count $Count -CancelState $CancelState)}
    }
    return @{Target=$Target;Rounds=$Rounds;History=$history;Note='Aufeinanderfolgende Messreihen ohne Durchsatzmessung.'}
}
function Invoke-TGFNetworkLabThroughput {
    param([Parameter(Mandatory)][string]$Server,[ValidateRange(1,65535)][int]$Port=5201,[ValidateRange(1,15)][int]$Seconds=5)
    if (-not (Test-TGFNetworkTarget $Server)) { throw 'Ein gültiger Servername oder eine IP-Adresse erforderlich.' }
    $iperf=Get-Command iperf3.exe -ErrorAction SilentlyContinue
    if (-not $iperf) { throw 'iperf3.exe fehlt. Ein eigener iperf3-Server und eine lokale iperf3-Installation sind erforderlich.' }
    $process=New-Object Diagnostics.Process
    $process.StartInfo=New-Object Diagnostics.ProcessStartInfo
    $process.StartInfo.FileName=$iperf.Source; $process.StartInfo.Arguments="-c $Server -p $Port -t $Seconds -J"
    $process.StartInfo.UseShellExecute=$false; $process.StartInfo.CreateNoWindow=$true; $process.StartInfo.RedirectStandardOutput=$true; $process.StartInfo.RedirectStandardError=$true
    $started=$false
    try {
        $started=$process.Start(); if (-not $started) {throw 'iperf3 konnte nicht gestartet werden.'}
        $out=$process.StandardOutput.ReadToEndAsync(); $err=$process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(($Seconds+15)*1000)) {throw 'iperf3 Zeitlimit überschritten.'}
        if ($process.ExitCode -ne 0) {throw "iperf3 Fehler: $($err.Result)"}
        $data=$out.Result | ConvertFrom-Json -ErrorAction Stop
        if ($data.error) {throw [string]$data.error}
        if (-not $data.end.sum_received) {throw 'iperf3 lieferte keinen Empfangsdurchsatz.'}
        return @{Success=$true;Server=$Server;Port=$Port;Seconds=$Seconds;BitsPerSecond=[double]$data.end.sum_received.bits_per_second;Retransmits=$data.end.sum_sent.retransmits;Note='Eigenständiger TCP-Durchsatzlauf; parallel wird kein Ping gestartet.'}
    } finally {if ($started -and -not $process.HasExited) {$process.Kill();$process.WaitForExit()};$process.Dispose()}
}
function New-TGFNetworkLabQos {
    param([Parameter(Mandatory)][string]$Program,[ValidateRange(64000,10000000000)][long]$BitsPerSecond)
    Assert-TGFNetworkLabAdmin
    if (-not (Test-Path -LiteralPath $Program -PathType Leaf) -or [IO.Path]::GetExtension($Program) -ine '.exe') {throw 'Vorhandene EXE-Datei erforderlich.'}
    $name='TGF5-Temporary-'+[guid]::NewGuid().ToString('N')
    $null=New-NetQosPolicy -Name $name -AppPathNameMatchCondition ([IO.Path]::GetFullPath($Program)) -ThrottleRateActionBitsPerSecond $BitsPerSecond -PolicyStore ActiveStore -ErrorAction Stop
    return @{Success=$true;Name=$name;Program=$Program;BitsPerSecond=$BitsPerSecond;Note='Nur ActiveStore, bleibt bis zum Entfernen oder Neustart aktiv.'}
}
function Remove-TGFNetworkLabQos {
    param([Parameter(Mandatory)][string]$Name)
    Assert-TGFNetworkLabAdmin
    if ($Name -notmatch '^TGF5-Temporary-[a-f0-9]{32}$') {throw 'Ungültiger TGF-Regelname.'}
    Remove-NetQosPolicy -Name $Name -PolicyStore ActiveStore -Confirm:$false -ErrorAction Stop
    return @{Success=$true;Name=$Name}
}
function Get-TGFNetworkLabQos { @(Get-NetQosPolicy -PolicyStore ActiveStore -ErrorAction Stop | Where-Object {$_.Name -match '^TGF5-Temporary-[a-f0-9]{32}$'} | Select-Object Name,AppPathNameMatchCondition,ThrottleRateActionBitsPerSecond) }
function Get-TGFNetworkLabSettings {
    param([Parameter(Mandatory)][int]$InterfaceIndex)
    $adapter=Get-NetAdapter -InterfaceIndex $InterfaceIndex -ErrorAction Stop
    $dns=@(Get-DnsClientServerAddress -InterfaceIndex $InterfaceIndex -ErrorAction Stop | ForEach-Object {@{AddressFamily=[int]$_.AddressFamily;ServerAddresses=@($_.ServerAddresses)}})
    $ip=@(Get-NetIPInterface -InterfaceIndex $InterfaceIndex -ErrorAction Stop | ForEach-Object {@{AddressFamily=[string]$_.AddressFamily;MTU=$_.NlMtu;Dhcp=[string]$_.Dhcp}})
    return @{Version=1;Captured=(Get-Date).ToString('o');InterfaceIndex=$InterfaceIndex;InterfaceGuid=([guid]$adapter.InterfaceGuid).ToString('B');Name=$adapter.Name;Dns=$dns;IPInterfaces=$ip;Note='Momentaufnahme. Automatische DNS-Quelle wird über das IPv4- und IPv6-Nameserver-Registryfeld erkannt.'}
}
function Export-TGFNetworkLabSettings {
    param([Parameter(Mandatory)][int]$InterfaceIndex,[Parameter(Mandatory)][string]$Path)
    $snapshot=Get-TGFNetworkLabSettings -InterfaceIndex $InterfaceIndex
    $guid=$snapshot.InterfaceGuid
    $snapshot.DnsSources=@{}
    foreach($family in @('Tcpip','Tcpip6')) {
        $key="HKLM:\SYSTEM\CurrentControlSet\Services\$family\Parameters\Interfaces\$guid"
        if (-not (Test-Path -LiteralPath $key)) { throw "DNS-Sicherungsquelle nicht verfügbar: $family" }
        $value=(Get-ItemProperty -LiteralPath $key -ErrorAction Stop).NameServer
        $snapshot.DnsSources[$family]=if ([string]::IsNullOrWhiteSpace($value)) {'Automatic'} else {'Manual'}
    }
    $snapshot | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Path -Encoding UTF8 -ErrorAction Stop
    return $snapshot
}
function Set-TGFNetworkLabDnsAutomatic {
    param([Parameter(Mandatory)][int]$InterfaceIndex,[Parameter(Mandatory)][string]$BackupPath)
    Assert-TGFNetworkLabAdmin
    if (Test-Path -LiteralPath $BackupPath) {throw 'Sicherungsdatei existiert bereits.'}
    $snapshot=Export-TGFNetworkLabSettings -InterfaceIndex $InterfaceIndex -Path $BackupPath
    Set-DnsClientServerAddress -InterfaceIndex $InterfaceIndex -ResetServerAddresses -ErrorAction Stop
    return @{Success=$true;BackupPath=$BackupPath;Snapshot=$snapshot;Note='DNS beider Adressfamilien auf automatisch gesetzt.'}
}
function Restore-TGFNetworkLabSettings {
    param([Parameter(Mandatory)][string]$Path)
    Assert-TGFNetworkLabAdmin
    $snapshot=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
    if ($snapshot.Version -ne 1 -or -not $snapshot.InterfaceGuid -or -not $snapshot.DnsSources) {throw 'Ungültige oder unvollständige Sicherung.'}
    $adapters=@(Get-NetAdapter -ErrorAction Stop | Where-Object { ([guid]$_.InterfaceGuid) -eq ([guid]$snapshot.InterfaceGuid) })
    if ($adapters.Count -ne 1) {throw 'Schnittstelle der Sicherung nicht eindeutig gefunden.'}
    $index=$adapters[0].ifIndex
    foreach($entry in $snapshot.Dns) {
        $family=if ($entry.AddressFamily -in @(2,'IPv4')) {'Tcpip'} elseif ($entry.AddressFamily -in @(23,'IPv6')) {'Tcpip6'} else {throw 'Unbekannte Adressfamilie.'}
        if ($snapshot.DnsSources.$family -notin @('Automatic','Manual')) {throw 'DNS-Quelle fehlt.'}
        if ($snapshot.DnsSources.$family -eq 'Manual' -and -not @($entry.ServerAddresses).Count) {throw 'Manuelle DNS-Adressen fehlen.'}
    }
    foreach($entry in $snapshot.IPInterfaces) {
        if ($entry.AddressFamily -notin @('IPv4','IPv6') -or [int]$entry.MTU -lt 576 -or [int]$entry.MTU -gt 65535) { throw 'Ungültige Schnittstellen-MTU in Sicherung.' }
    }
    foreach($entry in $snapshot.Dns) {
        $family=if ($entry.AddressFamily -in @(2,'IPv4')) {'Tcpip'} else {'Tcpip6'}
        $familyName=if ($family -eq 'Tcpip') {'IPv4'} else {'IPv6'}
        $dnsObject = Get-DnsClientServerAddress -InterfaceIndex $index -AddressFamily $familyName -ErrorAction Stop
        if ($snapshot.DnsSources.$family -eq 'Automatic') {Set-DnsClientServerAddress -InputObject $dnsObject -ResetServerAddresses -ErrorAction Stop}
        else {Set-DnsClientServerAddress -InputObject $dnsObject -ServerAddresses @($entry.ServerAddresses) -ErrorAction Stop}
    }
    foreach($entry in $snapshot.IPInterfaces) {Set-NetIPInterface -InterfaceIndex $index -AddressFamily $entry.AddressFamily -NlMtuBytes ([uint32]$entry.MTU) -ErrorAction Stop}
    return @{Success=$true;InterfaceIndex=$index;Note='DNS-Quelle und Schnittstellen-MTU wiederhergestellt; IP-Adressen und Routen bleiben unverändert.'}
}
