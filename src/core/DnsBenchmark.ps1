#Requires -Version 5.1
. (Join-Path $PSScriptRoot 'AppInstaller.ps1')
. (Join-Path $PSScriptRoot 'AdvancedTools.ps1')
. (Join-Path $PSScriptRoot 'DnsHttps.ps1')
. (Join-Path $PSScriptRoot 'DnsTls.ps1')

function Get-TGFDnsDomains { @('example.com','example.net','example.org','cloudflare.com','wikipedia.org') }
# Additional public UDP resolvers; names, addresses and filter purposes are provider claims, not tested privacy guarantees.
function Get-TGFDnsCatalog {
 $base=Get-TGFDNSProviders
 $extra=[ordered]@{
  Quad9Unfiltered=@{Name='Quad9 ungefiltert';IPv4Primary='9.9.9.10';IPv4Secondary='149.112.112.10';Purpose='Ungefiltert';Source='https://docs.quad9.net/services/'}
  Quad9ECS=@{Name='Quad9 Sicherheit + ECS';IPv4Primary='9.9.9.11';IPv4Secondary='149.112.112.11';Purpose='Sicherheit';Source='https://docs.quad9.net/services/'}
  Quad9UnfilteredECS=@{Name='Quad9 ungefiltert + ECS';IPv4Primary='9.9.9.12';IPv4Secondary='149.112.112.12';Purpose='Ungefiltert';Source='https://docs.quad9.net/services/'}
  AdGuardUnfiltered=@{Name='AdGuard ungefiltert';IPv4Primary='94.140.14.140';IPv4Secondary='94.140.14.141';Purpose='Ungefiltert';Source='https://adguard-dns.io/en/public-dns.html'}
  ControlD=@{Name='Control D ungefiltert';IPv4Primary='76.76.2.0';IPv4Secondary='76.76.10.0';Purpose='Ungefiltert';Source='https://docs.controld.com/docs/free-dns'}
  ControlDMalware=@{Name='Control D Malware';IPv4Primary='76.76.2.1';IPv4Secondary='76.76.10.1';Purpose='Sicherheit';Source='https://docs.controld.com/docs/free-dns'}
  ControlDAds=@{Name='Control D Werbung';IPv4Primary='76.76.2.2';IPv4Secondary='76.76.10.2';Purpose='Werbung';Source='https://docs.controld.com/docs/free-dns'}
  ControlDFamily=@{Name='Control D Familie';IPv4Primary='76.76.2.4';IPv4Secondary='76.76.10.4';Purpose='Familie';Source='https://docs.controld.com/docs/free-dns'}
  CleanSecurity=@{Name='CleanBrowsing Sicherheit';IPv4Primary='185.228.168.9';IPv4Secondary='185.228.169.9';Purpose='Sicherheit';Source='https://cleanbrowsing.org/filters'}
  CleanFamily=@{Name='CleanBrowsing Familie';IPv4Primary='185.228.168.168';IPv4Secondary='185.228.169.168';Purpose='Familie';Source='https://cleanbrowsing.org/filters'}
  CleanAdult=@{Name='CleanBrowsing Erwachseneninhalte';IPv4Primary='185.228.168.10';IPv4Secondary='185.228.169.11';Purpose='Familie';Source='https://cleanbrowsing.org/filters'}
  DNSSB=@{Name='DNS.SB';IPv4Primary='185.222.222.222';IPv4Secondary='45.11.45.11';Purpose='Ungefiltert';Source='https://dns.sb/servers/'}
  OpenDNSFamily=@{Name='OpenDNS FamilyShield';IPv4Primary='208.67.222.123';IPv4Secondary='208.67.220.123';Purpose='Familie';Source='https://www.opendns.com/setupguide/'}
 }
 $catalog=@{}
 $catalog['DnsForge']=@{Name='dnsforge · Normal';Purpose='Werbung';IPv4Primary='49.12.67.122';IPv4Secondary='91.99.154.175';IPv6Primary='2a01:4f8:c013:29d::122';IPv6Secondary='2a01:4f8:c010:8c35::175';Source='https://dnsforge.de/';Base=$false}
 $catalog['DnsForgeClean']=@{Name='dnsforge · Clean';Purpose='Familie';IPv4Primary='49.12.223.2';IPv4Secondary='49.12.43.208';IPv6Primary='2a01:4f8:c17:4fbc::2';IPv6Secondary='2a01:4f8:c012:ed89::208';Source='https://dnsforge.de/';Base=$false}
 $catalog['DnsForgeHard']=@{Name='dnsforge · Hard';Purpose='Werbung';IPv4Primary='49.12.222.213';IPv4Secondary='88.198.122.154';IPv6Primary='2a01:4f8:c17:2c61::213';IPv6Secondary='2a01:4f8:c013:5ec0::154';Source='https://dnsforge.de/';Base=$false}
 $catalog['DnsForgeBlank']=@{Name='dnsforge · Blank';Purpose='Ungefiltert';IPv4Primary='138.199.149.249';IPv4Secondary='78.47.71.194';IPv6Primary='2a01:4f8:c17:7aa5::249';IPv6Secondary='2a01:4f8:c013:aae9::194';Source='https://dnsforge.de/';Base=$false}
 $catalog['FFMUC']=@{Name='Freifunk München';Purpose='Ungefiltert';IPv4Primary='5.1.66.255';IPv4Secondary='185.150.99.255';IPv6Primary='2001:678:e68:f000::';IPv6Secondary='2001:678:ed0:f000::';Source='https://www.ffmuc.net/dns-privacy/';Base=$false}
 # DNS4EU publishes different primary and secondary suffixes for the unfiltered pair.
 foreach($pair in @(
  @('Dns4EuProtect','DNS4EU Schutz','Sicherheit',1,201),
  @('Dns4EuFamily','DNS4EU Kinderfilter','Familie',12,212),
  @('Dns4EuAds','DNS4EU Werbefilter','Werbung',13,213),
  @('Dns4EuFamilyAds','DNS4EU Kinder- und Werbefilter','Familie',11,211),
  @('Dns4EuOpen','DNS4EU ungefiltert','Ungefiltert',100,200)
 )){
  $catalog[$pair[0]]=@{Name=$pair[1];Purpose=$pair[2];IPv4Primary="86.54.11.$($pair[3])";IPv4Secondary="86.54.11.$($pair[4])"
   IPv6Primary="2a13:1001::86:54:11:$($pair[3])";IPv6Secondary="2a13:1001::86:54:11:$($pair[4])"
   Source='https://www.joindns4.eu/for-public';Base=$false}
 }
 foreach($pair in @(@('ControlDOisdFull','OISD Full',32),@('ControlDOisdBasic','OISD Basic',33),@('ControlDStevenBlack','StevenBlack Unified',35),@('ControlDOneHosts','1Hosts Lite',38))){
  $catalog[$pair[0]]=@{Name="Control D · $($pair[1])";Purpose='Werbung';IPv4Primary="76.76.2.$($pair[2])";IPv4Secondary="76.76.10.$($pair[2])"
   IPv6Primary="2606:1a40::$($pair[2])";IPv6Secondary="2606:1a40:1::$($pair[2])"
   Source='https://docs.controld.com/docs/free-dns';Base=$false}
 }
 foreach($key in $base.Keys){
  $p=$base[$key]
  $purpose=switch($key){'Cloudflare'{'Ungefiltert'} 'Google'{'Ungefiltert'} 'CloudflareMalware'{'Sicherheit'} 'Quad9'{'Sicherheit'} 'CloudflareFamily'{'Familie'} 'AdGuardFamily'{'Familie'} 'AdGuard'{'Werbung'} default{'Unbekannt'}}
  $source=switch -Regex ($key){'^Cloudflare'{'https://developers.cloudflare.com/1.1.1.1/ip-addresses/'} '^Google$'{'https://developers.google.com/speed/public-dns/docs/using'} '^Quad9$'{'https://docs.quad9.net/services/'} '^AdGuard'{'https://adguard-dns.io/en/public-dns.html'} '^OpenDNS$'{'https://www.opendns.com/setupguide/'} '^NextDNS$'{'https://help.nextdns.io/t/g9ymzgt/'} default{''}}
  $catalog[$key]=@{Name=$p.Name;IPv4Primary=$p.IPv4Primary;IPv4Secondary=$p.IPv4Secondary;IPv6Primary=$p.IPv6Primary;IPv6Secondary=$p.IPv6Secondary;Purpose=$purpose;Source=$source;Base=$true}
 }
 $v6=@{
  Quad9Unfiltered=@('2620:fe::10','2620:fe::fe:10');Quad9ECS=@('2620:fe::11','2620:fe::fe:11');Quad9UnfilteredECS=@('2620:fe::12','2620:fe::fe:12')
  AdGuardUnfiltered=@('2a10:50c0::1:ff','2a10:50c0::2:ff');ControlD=@('2606:1a40::0','2606:1a40:1::0');ControlDMalware=@('2606:1a40::1','2606:1a40:1::1')
  ControlDAds=@('2606:1a40::2','2606:1a40:1::2');ControlDFamily=@('2606:1a40::4','2606:1a40:1::4');CleanSecurity=@('2a0d:2a00:1::2','2a0d:2a00:2::2')
  CleanFamily=@('2a0d:2a00:1::','2a0d:2a00:2::');CleanAdult=@('2a0d:2a00:1::1','2a0d:2a00:2::1');DNSSB=@('2a09::','2a11::')
 }
 foreach($key in $extra.Keys){$p=$extra[$key];$ips=@($v6[$key]);$catalog[$key]=@{Name=$p.Name;IPv4Primary=$p.IPv4Primary;IPv4Secondary=$p.IPv4Secondary;IPv6Primary=if($ips.Count -ge 2){$ips[0]}else{$null};IPv6Secondary=if($ips.Count -ge 2){$ips[1]}else{$null};Purpose=$p.Purpose;Source=$p.Source;Base=$false}}
 return $catalog
}
function Get-TGFDnsRecommendation {
 param([array]$Rows,[string]$Profile='Standard',[bool]$Changed)
 if($Changed){return 'Keine Empfehlung: Adapter oder DNS-Konfiguration wechselte während der Messung.'}
 if(@($Rows|Where-Object {$_.PrivateAddresses -gt 0}).Count){return 'Keine Empfehlung: Mindestens ein Resolver lieferte für einen öffentlichen Testnamen eine private Adresse. Split-DNS, Filter oder Umleitung sind mögliche Ursachen; dies ist kein Beweis für Manipulation.'}
 $purpose=if($Profile -in 'Ungefiltert','Sicherheit','Familie','Werbung'){$Profile}else{'Ungefiltert'}
 $groups=@($Rows|Where-Object {$_.ProviderKey -and $_.Purpose -eq $purpose}|Group-Object ProviderKey)
 $pairs=@(foreach($group in $groups){
  $primary=@($group.Group|Where-Object {$_.Role -eq 'Hauptserver' -and $_.Eligible});$secondary=@($group.Group|Where-Object {$_.Role -eq 'Ersatzserver' -and $_.Eligible})
  if($primary.Count -eq 1 -and $secondary.Count -eq 1){[pscustomobject]@{Name=$primary[0].Server;Median=([double]$primary[0].MedianMs+[double]$secondary[0].MedianMs)/2;P95=[math]::Max([double]$primary[0].P95Ms,[double]$secondary[0].P95Ms);Source=$primary[0].Source}}
 })

 $eligible=@($Rows|Where-Object Eligible|Sort-Object MedianMs)
 if($eligible.Count -ge 5 -and $eligible[-1].MedianMs -lt 2 -and ($eligible[-1].MedianMs-$eligible[0].MedianMs) -lt 1){return 'Keine Empfehlung: Ähnliche Zeiten können auf gemeinsamen Cache oder DNS-Umleitung hinweisen. Das ist kein Nachweis einer Umleitung.'}
 if(-not $pairs.Count){return "Keine Empfehlung für ${purpose}: Beide Server eines Anbieters müssen vollständig antworten. Ausfälle und Filter in der Tabelle prüfen."}
 $ranked=@($pairs|Sort-Object P95,Median)
 $best=$ranked[0]
 if($ranked.Count -gt 1 -and [math]::Abs($ranked[1].P95-$best.P95) -lt 1 -and [math]::Abs($ranked[1].Median-$best.Median) -lt 1){return ('Kein klarer Zeitvorteil für '+$purpose+': Die besten vollständigen Anbieter liegen bei Median und p95 unter 1 ms auseinander. Zweck, Filter und Datenschutz prüfen; UDP ist unverschlüsselt.')}
 return ('Vorschlag für '+$purpose+': '+$best.Name+'; beide Server vollständig, mittlerer Median '+('{0:N2}' -f $best.Median)+' ms, schlechterer p95 '+('{0:N2}' -f $best.P95)+' ms. Nur fünf Testnamen; Filterwirkung und Datenschutz sind nicht gemessen. UDP ist unverschlüsselt.')
}
# Fastest complete provider pairs of one measurement, independent of the chosen purpose and of the
# cautious recommendation above. Entries carry keys and timings only; addresses stay in the catalog.
function Get-TGFDnsFastest {
    param([array]$Rows,[bool]$Changed,[ValidateRange(1,10)][int]$Top=3,[string]$Purpose='')
    if($Changed){return @()}
    $adapter=@($Rows|Where-Object {$_.Reference -eq 1 -and $_.Eligible})|Select-Object -First 1
    $pairs=@(foreach($group in @($Rows|Where-Object {$_.ProviderKey}|Group-Object ProviderKey)){
        $primary=@($group.Group|Where-Object {$_.Role -eq 'Hauptserver' -and $_.Eligible})
        $secondary=@($group.Group|Where-Object {$_.Role -eq 'Ersatzserver' -and $_.Eligible})
        if($primary.Count -ne 1 -or $secondary.Count -ne 1){continue}
        $median=[math]::Round(([double]$primary[0].MedianMs+[double]$secondary[0].MedianMs)/2,3)
        [pscustomobject][ordered]@{
            Rank=0; ProviderKey=[string]$group.Name; Name=$primary[0].Server; Purpose=$primary[0].Purpose
            MedianMs=$median; P95Ms=[math]::Round([math]::Max([double]$primary[0].P95Ms,[double]$secondary[0].P95Ms),3)
            AdapterGainMs=if($adapter){[math]::Round([double]$adapter.MedianMs-$median,3)}else{$null}
            Current=($primary[0].Reference -gt 0 -and $secondary[0].Reference -gt 0)
        }
    })
    # The rank counts every complete provider. A purpose only narrows which entries are returned.
    $rank=0
    $ranked=@($pairs|Sort-Object MedianMs,P95Ms,Name|ForEach-Object {$rank++;$_.Rank=$rank;$_})
    if($Purpose){$ranked=@($ranked|Where-Object {$_.Purpose -eq $Purpose})}
    @($ranked|Select-Object -First $Top)
}
function Get-TGFDnsFastestNote {
    param([array]$Rows,[array]$Fastest,[bool]$Changed)
    if($Changed){return 'Keine Bestenliste: Adapter oder DNS-Konfiguration wechselte während der Messung.'}
    if(-not @($Fastest).Count){return 'Keine Bestenliste: Kein Anbieter hat mit Haupt- und Ersatzserver vollständig geantwortet.'}
    if(@($Rows|Where-Object {$_.PrivateAddresses -gt 0}).Count){return 'Vorsicht: Mindestens ein Resolver lieferte eine private Adresse. Bei Umleitung oder Split-DNS sagt die Rangfolge wenig aus.'}
    $eligible=@($Rows|Where-Object Eligible|Sort-Object MedianMs)
    if($eligible.Count -ge 5 -and $eligible[-1].MedianMs -lt 2 -and ($eligible[-1].MedianMs-$eligible[0].MedianMs) -lt 1){return 'Vorsicht: Alle Zeiten liegen sehr dicht beieinander. Ein gemeinsamer Cache oder eine DNS-Umleitung ist möglich; ein Wechsel bringt dann wenig.'}
    if(@($Fastest).Count -gt 1 -and ([double]$Fastest[1].MedianMs-[double]$Fastest[0].MedianMs) -lt 1){return 'Die schnellsten Anbieter liegen unter 1 ms auseinander. Zweck und Filter dürfen dann entscheiden.'}
    return 'Rangfolge nach dem mittleren Median von Haupt- und Ersatzserver. Nur fünf Testnamen; Filterwirkung und Datenschutz sind nicht gemessen.'
}
function Get-TGFResolverContext {
    param([ValidateSet('IPv4','IPv6')][string]$Transport='IPv4')
    if($Transport -eq 'IPv6'){
        $routes=@(Get-NetRoute -AddressFamily IPv6 -DestinationPrefix '::/0' -ErrorAction SilentlyContinue|ForEach-Object {
            $interface=Get-NetIPInterface -InterfaceIndex $_.ifIndex -AddressFamily IPv6 -ErrorAction SilentlyContinue
            if($interface -and [string]$interface.ConnectionState -eq 'Connected'){[pscustomobject]@{Index=$_.ifIndex;Metric=([long]$_.RouteMetric+[long]$interface.InterfaceMetric)}}
        }|Sort-Object Metric,Index)
        $index=if($routes.Count){$routes[0].Index}else{$null}
    }else{
        $adapter=Get-TGFPrimaryPhysicalAdapter
        $index=if($adapter){$adapter.ifIndex}else{$null}
    }
    if(-not $index){return @{Index=$null;Servers=@()}}
    $addresses=@(Get-DnsClientServerAddress -InterfaceIndex $index -AddressFamily $Transport -ErrorAction SilentlyContinue|
        ForEach-Object {$_.ServerAddresses}|Where-Object {$_ -and $_ -notin '0.0.0.0','::'}|Select-Object -Unique -First 2)
    return @{Index=$index;Servers=$addresses}
}
function Get-TGFDnsMedian {
    param([array]$Samples)
    $durations=@($Samples | Where-Object Status -eq 'OK' | ForEach-Object {[double]$_.Ms} | Sort-Object)
    if (-not $durations.Count) {return $null}
    $middle=[int][Math]::Floor($durations.Count/2)
    if ($durations.Count%2) {return $durations[$middle]}
    return [math]::Round(($durations[$middle]+$durations[$middle-1])/2,3)
}
function Get-TGFDnsStatistics {
    param([Parameter(Mandatory)]$Endpoint,[Parameter(Mandatory)][array]$Samples,[int]$Expected)
    $good=@($Samples | Where-Object Status -eq 'OK')
    $bad=@($Samples | Where-Object Status -ne 'OK' | Group-Object Status | ForEach-Object { "$($_.Count) × $($_.Name)" })
    $median=$null; $p95=$null; $min=$null; $max=$null
    if ($good.Count) {
        $sorted=@($good.Ms | Sort-Object)
        $median=Get-TGFDnsMedian $good
        $p95=$sorted[[int][math]::Ceiling($good.Count*.95)-1]
        $min=$sorted[0];$max=$sorted[-1]
    }
    [pscustomobject][ordered]@{
        Server=$Endpoint.Name; Role=$Endpoint.Role; Reference=$Endpoint.Reference; ProviderKey=$Endpoint.ProviderKey; Purpose=$Endpoint.Purpose; Source=$Endpoint.Source
        Received=$good.Count; Requested=$Expected; Eligible=($good.Count -eq $Expected -and $Expected -gt 0)
        MedianMs=$median; P95Ms=$p95; MinMs=$min; MaxMs=$max
        MissingPct=[math]::Round(100*($Expected-$good.Count)/$Expected,1)
        Empty=@($Samples | Where-Object Status -eq 'NoData').Count
        PrivateAddresses=@($Samples | Where-Object Status -eq 'PrivateAddress').Count
        Timeouts=@($Samples | Where-Object Status -eq 'TimedOut').Count
        FirstPassMs=Get-TGFDnsMedian @($Samples | Select-Object -First 5)
        RepeatMs=Get-TGFDnsMedian @($Samples | Select-Object -Skip 5)
        Errors=($bad -join ', '); Samples=$Samples
    }
}
function Invoke-TGFResolverQuery {
    param([string]$Server,[string]$Domain,[int]$Kind,[int]$TimeoutMs)
    $elapsed=0.0
    $status=[TGF.DnsProbe]::Query($Server,$Domain,$Kind,$TimeoutMs,[ref]$elapsed)
    [pscustomobject]@{Domain=$Domain; Status=$status; Ms=if ($status -eq 'OK') {[math]::Round($elapsed,3)}}
}
function Get-TGFWindowsDnsCheck {
    param([string[]]$Domains,[ValidateSet('A','AAAA')][string]$Record,[hashtable]$Sync=@{})
    # The Windows resolver may use cached answers. Keep it out of the UDP ranking.
    foreach($domain in $Domains) {
        if ($Sync.CancelRequested) {throw [OperationCanceledException]::new('DNS-Messung abgebrochen.')}
        try {
            $entries=@(Resolve-DnsName -Name $domain -Type $Record -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop |
                Where-Object { [string]$_.Type -eq $Record -and $_.IPAddress })
            [pscustomobject]@{Domain=$domain;Records=$entries.Count;Status=if($entries.Count){'OK'}else{'NoData'}}
        } catch { [pscustomobject]@{Domain=$domain;Records=0;Status='Error'} }
    }
}
function Invoke-TGFDnsSeries {
    [CmdletBinding()]param(
        [ValidateRange(5,40)][int]$Count=10,
        [ValidateSet('A','AAAA')][string]$Record='A',
        [hashtable]$Sync=@{},
        [ValidateSet('IPv4','IPv6')][string]$Transport='IPv4',
        [ValidateSet('Standard','Alle','Ungefiltert','Sicherheit','Familie','Werbung')][string]$Profile='Standard',
        [string[]]$ProviderIds=@()
    )
    if (-not ('TGF.DnsProbe' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'DnsProbe.cs') -ErrorAction Stop }
    $started=Get-Date
    $domains=@(Get-TGFDnsDomains)
    $kind=if ($Record -eq 'A') {1} else {28}
    $providers=Get-TGFDnsCatalog
    foreach($id in $ProviderIds){if(-not $providers.ContainsKey($id)){throw 'Unbekannte Anbieterauswahl.'}}
    $context=Get-TGFResolverContext -Transport $Transport
    $servers=[ordered]@{}
    foreach ($key in @($providers.Keys | Sort-Object)) {
        $provider=$providers[$key]
        if($ProviderIds.Count -and $key -notin $ProviderIds){continue}
        if(-not $ProviderIds.Count -and $Profile -eq 'Standard' -and -not $provider.Base){continue}
        if(-not $ProviderIds.Count -and $Profile -notin 'Standard','Alle' -and $provider.Purpose -ne $Profile){continue}
        foreach ($role in 'Primary','Secondary') {
            $ip=$provider.("$Transport$role")
            if (-not $ip) {continue}
            $servers[$ip]=@{Name=$provider.Name; Role=if($role -eq 'Primary'){'Hauptserver'}else{'Ersatzserver'}; Reference=0; ProviderKey=$key; Purpose=$provider.Purpose; Source=$provider.Source}
        }
    }
    $i=0
    foreach ($ip in $context.Servers) {
        $i++
        if ($servers.Contains($ip)) { $servers[$ip].Reference=$i }
        else { $servers[$ip]=@{Name='Adapter-DNS';Role="Position $i";Reference=$i} }
    }
    $ips=@($servers.Keys)
    if (-not $ips.Count) {throw 'Keine DNS-Server verfügbar.'}
    $history=@{}
    foreach ($ip in $ips) { $history[$ip]=[Collections.Generic.List[object]]::new() }
    $Sync.Total=$Count*$ips.Count; $Sync.Done=0
    # Change the first resolver in every round. All see the same names, no simultaneous load.
    for ($round=0;$round -lt $Count;$round++) {
        $domain=$domains[$round%$domains.Count]
        for ($step=0;$step -lt $ips.Count;$step++) {
            if ($Sync.CancelRequested) {throw [OperationCanceledException]::new('DNS-Messung abgebrochen.')}
            $ip=$ips[($round+$step)%$ips.Count]
            $Sync.Current=$servers[$ip].Name
            $sample=Invoke-TGFResolverQuery -Server $ip -Domain $domain -Kind $kind -TimeoutMs 800
            $history[$ip].Add($sample)
            $Sync.Done++
        }
    }
    $Sync.Current='Windows-Kontrolle'
    $windows=@(Get-TGFWindowsDnsCheck -Domains $domains -Record $Record -Sync $Sync)
    if ($Sync.CancelRequested) {throw [OperationCanceledException]::new('DNS-Messung abgebrochen.')}
    $after=Get-TGFResolverContext -Transport $Transport
    $changed=$after.Index -ne $context.Index -or ($after.Servers -join ',') -ne ($context.Servers -join ',')
    $rows=@(foreach ($ip in $ips) {
        Get-TGFDnsStatistics -Endpoint $servers[$ip] -Samples $history[$ip].ToArray() -Expected $Count
    })
    New-TGFDnsReport -Rows $rows -Windows $windows -Changed $changed -Count $Count -Record $Record -Start $started.ToString('o') -End (Get-Date).ToString('o') -Profile $Profile -Transport $Transport
}
function New-TGFDnsReport {
    param([array]$Rows,[array]$Windows,[bool]$Changed,[int]$Count,[string]$Record,[string]$Start,[string]$End,[string]$Profile='Standard',[ValidateSet('IPv4','IPv6')][string]$Transport='IPv4')
    $domains=@(Get-TGFDnsDomains)
    $rows=@($rows|Sort-Object @{Expression='Received';Descending=$true},MedianMs,P95Ms,Server,Role)
    $complete=@($rows|Where-Object Eligible)
    $summary=Get-TGFDnsInterpretation -Rows $rows -Changed $changed
    $windowsOk=@($windows|Where-Object Status -eq 'OK').Count
    $fastest=@(Get-TGFDnsFastest -Rows $rows -Changed $Changed)
    [pscustomobject][ordered]@{
        Schema='tgf-dns-v1'; StartedAt=$Start; FinishedAt=$End; Profile=$Profile; Recommendation=(Get-TGFDnsRecommendation -Rows $rows -Profile $Profile -Changed $Changed)
        Fastest=$fastest; FastestNote=(Get-TGFDnsFastestNote -Rows $rows -Fastest $fastest -Changed $Changed)
        # Shown next to the three fastest when all of them filter, so a filter is never the only quick choice.
        FastestUnfiltered=(@(Get-TGFDnsFastest -Rows $rows -Changed $Changed -Purpose 'Ungefiltert' -Top 1)|Select-Object -First 1)
        Protocol=('UDP/53 '+$Transport); Transport=$Transport; Record=$Record; TimeoutMs=800; Domains=$domains; Count=$Count
        Requests=$Count*$rows.Count; Answered=($rows|Measure-Object -Property Received -Sum).Sum
        Empty=($rows|Measure-Object -Property Empty -Sum).Sum; Timeouts=($rows|Measure-Object -Property Timeouts -Sum).Sum; PrivateAddresses=($rows|Measure-Object -Property PrivateAddresses -Sum).Sum
        WindowsControl=$windows; WindowsResolved=$windowsOk
        CompleteServers=$complete.Count; ReferenceServers=@($rows|Where-Object Reference -gt 0).Count; ContextChanged=$changed
        Success=(!$changed -and $complete.Count -gt 0); Summary=$summary; Results=$rows
        Note='Alle Zeiten in ms. Nur fehlerfreie Reihen werden gewertet. DNS-Caches der Anbieter, VPN und Umleitungen können die Ergebnisse beeinflussen. Position 1 und 2 sind DNS-Einträge des ermittelten Adapters; VPN und Routing können die Zuordnung beeinflussen. Die Windows-Resolverwahl kann abweichen.'
    }
}

function Get-TGFDnsInterpretation {
    param([array]$Rows,[bool]$Changed)
    $complete=@($Rows|Where-Object Eligible|Sort-Object MedianMs,P95Ms)
    $reference=$Rows|Where-Object Reference -eq 1|Select-Object -First 1
    if ($changed) { 'Adapter oder DNS-Konfiguration hat gewechselt. Messung wiederholen.' }
    elseif (@($Rows|Where-Object {$_.PrivateAddresses -gt 0}).Count) { 'Ein öffentlicher Testname ergab eine private Adresse. Split-DNS, Filter oder DNS-Umleitung sind möglich; keine Rangfolge.' }
    elseif ($Rows.Count -and @($Rows | Where-Object { $_.Empty -ne $_.Requested }).Count -eq 0) {
        'Die Server haben geantwortet, aber keine passenden Adressen geliefert. Keine Rangfolge für diesen Eintragstyp.'
    }
    elseif (-not $complete.Count) { 'Keine vollständige Reihe. Einzelne Antworten und Zeitüberschreitungen in der Tabelle prüfen.' }
    elseif ($complete.Count -ge 5 -and $complete[-1].MedianMs -lt 2 -and ($complete[-1].MedianMs-$complete[0].MedianMs) -lt 1) {
            'Sehr ähnliche Antwortzeiten. Ein gemeinsamer Cache oder eine DNS-Umleitung ist möglich. Kein klarer Vorteil durch einen Wechsel.'
        }
        else {
            $best=$complete[0]
            $label=('{0} · {1} · Median {2:N2} ms · p95 {3:N2} ms' -f $best.Server,$best.Role,$best.MedianMs,$best.P95Ms)
            if ($reference -and $reference.Eligible) {
                $difference=$reference.MedianMs-$best.MedianMs
                if ($difference -lt 1) { "$label · Unter 1 ms Abstand zum ersten Adapter-DNS." }
                else { "$label · {0:N2} ms vor dem ersten Adapter-DNS." -f $difference }
            } elseif ($reference) { "$label · Adapter-DNS hatte Ausfälle." }
            else { "$label · Keine Adapter-Referenz verfügbar." }
        }
}
function Start-TGFDnsBenchmark {
    [CmdletBinding()]param([ValidateRange(5,40)][int]$Count=10,[ValidateSet('A','AAAA')][string]$Record='A',[hashtable]$Sync=@{},[ValidateSet('Standard','Alle','Ungefiltert','Sicherheit','Familie','Werbung')][string]$Profile='Standard',[string[]]$ProviderIds=@(),[ValidateSet('IPv4','IPv6')][string]$Transport='IPv4')
    $mutex=[Threading.Mutex]::new($false,'Local\TGF5-NetworkLab-Active')
    $held=$false
    try {
        try {$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException] {$held=$true}
        if (-not $held) {throw 'Eine andere Netzwerkmessung läuft. Bitte nach deren Ende erneut starten.'}
        Invoke-TGFDnsSeries -Count $Count -Record $Record -Sync $Sync -Profile $Profile -ProviderIds $ProviderIds -Transport $Transport
    } finally { if ($held){$mutex.ReleaseMutex()}; $mutex.Dispose() }
}

function Test-TGFDnsRankingPath {
 param([string]$Path)
 $part=[IO.Path]::GetFullPath($Path)
 while($part){if(Test-Path -LiteralPath $part){$item=Get-Item -LiteralPath $part -Force -ErrorAction Stop;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Rankingpfad ist nicht zulässig.'}};$parent=Split-Path -Parent $part;if(-not $parent -or $parent -eq $part){break};$part=$parent}
}
function Test-TGFDnsRankingOwned {
 param([string]$Path)
 Test-TGFDnsRankingPath $Path
 $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($item.PSIsContainer -or $item.Length -gt 8192){throw 'Vorhandene DNS-Rankingdatei ist nicht als TGF-Kandidat erkennbar.'}
 $data=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 $fields=@($data.PSObject.Properties.Name);$required=@('kind','score','provider','runs','created')
 if($fields.Count -ne 5 -or @($required|Where-Object {$_ -cnotin $fields}).Count -or $data.kind -cne 'dns' -or $data.provider -isnot [string] -or -not (Get-TGFDnsCatalog).ContainsKey($data.provider) -or $data.score -isnot [ValueType] -or $data.score -is [bool] -or [double]::IsNaN([double]$data.score) -or [double]::IsInfinity([double]$data.score) -or [double]$data.score -lt 0 -or [double]$data.score -gt 60000 -or $data.runs -isnot [int] -or $data.runs -lt 10 -or $data.runs -gt 40){throw 'Vorhandene DNS-Rankingdatei ist nicht als TGF-Kandidat erkennbar.'}
 $when=[datetimeoffset]::MinValue;if(-not [datetimeoffset]::TryParse([string]$data.created,[ref]$when)){throw 'Ungültiges Kandidatendatum.'}
 return (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash
}
function Get-TGFDnsRankingCandidate {
 param($Result)
 if($null -eq $Result){return $null}
 $data=Import-TGFDnsBenchmark -Json ($Result|ConvertTo-Json -Depth 12 -Compress)
 if(-not $data.Success -or $data.ContextChanged -or $data.Record -cne 'A' -or $data.Transport -cne 'IPv4' -or $data.Count -lt 10 -or $data.Recommendation -cnotmatch '^Vorschlag für ' -or $data.Summary -match 'DNS-Umleitung|gemeinsamer Cache'){return $null}
 $purpose=if($data.Profile -in 'Ungefiltert','Sicherheit','Familie','Werbung'){$data.Profile}else{'Ungefiltert'}
 $groups=@($data.Results|Where-Object {$_.ProviderKey -and $_.Purpose -ceq $purpose}|Group-Object ProviderKey)
 $pairs=@(foreach($group in $groups){
  $a=@($group.Group|Where-Object {$_.Role -ceq 'Hauptserver' -and $_.Eligible});$b=@($group.Group|Where-Object {$_.Role -ceq 'Ersatzserver' -and $_.Eligible})
  if($a.Count -eq 1 -and $b.Count -eq 1){[pscustomobject]@{Provider=$group.Name;P95=[math]::Max([double]$a[0].P95Ms,[double]$b[0].P95Ms);Median=([double]$a[0].MedianMs+[double]$b[0].MedianMs)/2}}
 })
 $pairs=@($pairs|Sort-Object P95,Median)
 if($pairs.Count -lt 2 -or ($pairs[1].P95-$pairs[0].P95) -lt 1 -or $pairs[0].P95 -lt 0 -or $pairs[0].P95 -gt 60000){return $null}
 if(-not (Get-TGFDnsCatalog).ContainsKey([string]$pairs[0].Provider)){throw 'Empfohlener DNS-Anbieter nicht im Katalog.'}
 return [pscustomobject][ordered]@{kind='dns';score=[math]::Round([double]$pairs[0].P95,3);provider=[string]$pairs[0].Provider;runs=[int]$data.Count;created=[datetime]::UtcNow.ToString('o')}
}
function Save-TGFDnsRankingCandidate {
 [CmdletBinding()]param($Result)
 $folder=Join-Path $env:LOCALAPPDATA 'TGF5\benchmarks';$path=Join-Path $folder 'dns_latest.json'
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-DnsRankingCandidate');$held=$false;$tmp=$null
 try{
  try{$held=$mutex.WaitOne([TimeSpan]::FromSeconds(10))}catch [Threading.AbandonedMutexException]{$held=$true}
  if(-not $held){throw 'DNS-Ranking wird bereits aktualisiert.'}
  Test-TGFDnsRankingPath $path
  $oldHash=if(Test-Path -LiteralPath $path -PathType Leaf){Test-TGFDnsRankingOwned $path}else{$null}
  try{$candidate=Get-TGFDnsRankingCandidate $Result}
  catch{
   $failure=$_.Exception.Message
   if($oldHash){Test-TGFDnsRankingPath $path;if((Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash -cne $oldHash){throw 'DNS-Kandidat wurde zwischenzeitlich geändert und bleibt erhalten.'};Remove-Item -LiteralPath $path -ErrorAction Stop}
   throw ('DNS-Ergebnis ungültig; vorheriger eigener Kandidat entfernt, sofern vorhanden. '+$failure)
  }
  if(-not $candidate){
   if($oldHash){Test-TGFDnsRankingPath $path;if((Get-FileHash -LiteralPath $path -Algorithm SHA256 -ErrorAction Stop).Hash -cne $oldHash){throw 'DNS-Kandidat wurde zwischenzeitlich geändert.'};Remove-Item -LiteralPath $path -ErrorAction Stop}
   return [pscustomobject]@{Success=$true;Saved=$false;Message='Kein eindeutiger vergleichbarer DNS-Spitzenreiter; kein lokaler Rankingkandidat vorhanden.'}
  }
  Test-TGFDnsRankingPath $folder;[void][IO.Directory]::CreateDirectory($folder);Test-TGFDnsRankingPath $path
  $tmp=Join-Path $folder ('dns-candidate-'+[guid]::NewGuid().ToString('N')+'.tmp')
  $bytes=[Text.Encoding]::UTF8.GetBytes(($candidate|ConvertTo-Json -Compress));$stream=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
  if($oldHash){
   if((Test-TGFDnsRankingOwned $path) -cne $oldHash){throw 'DNS-Kandidat wurde zwischenzeitlich geändert.'}
   $backup=$tmp+'.previous'
   if(Test-Path -LiteralPath $backup){throw 'Temporäres Sicherungsziel existiert bereits.'}
   [IO.File]::Replace($tmp,$path,$backup)
   if((Get-FileHash -LiteralPath $backup -Algorithm SHA256 -ErrorAction Stop).Hash -cne $oldHash){throw ('Vorherige Datei weicht ab und bleibt erhalten: '+$backup)}
   Remove-Item -LiteralPath $backup -ErrorAction Stop
  }else{[IO.File]::Move($tmp,$path)}
  $tmp=$null
  return [pscustomobject]@{Success=$true;Saved=$true;Message=('Lokaler DNS-Rankingkandidat gespeichert: '+$candidate.provider+', p95 '+$candidate.score+' ms. Keine Veröffentlichung.');Candidate=$candidate}
 }finally{
  try{if($tmp -and (Test-Path -LiteralPath $tmp -PathType Leaf)){Remove-Item -LiteralPath $tmp -Force -ErrorAction Stop}}
  finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
 }
}
function Import-TGFDnsBenchmark {
    param([Parameter(Mandatory)][string]$Json)
    if($Json.Length -gt 1MB){throw 'DNS-Berichte dürfen höchstens 1 MiB groß sein.'}
    $data=$Json|ConvertFrom-Json -ErrorAction Stop
    $domains=@(Get-TGFDnsDomains)
    if ($data -is [array] -or $data.Schema -cne 'tgf-dns-v1' -or $data.Protocol -notin 'UDP/53 IPv4','UDP/53 IPv6' -or
        $data.Record -notin 'A','AAAA' -or ($data.Count -isnot [int] -and $data.Count -isnot [long]) -or
        $data.Count -lt 5 -or $data.Count -gt 40 -or $data.ContextChanged -isnot [bool] -or
        $data.Results -isnot [array] -or $data.Results.Count -lt 1 -or $data.Results.Count -gt 80 -or
        $data.WindowsControl.Count -ne $domains.Count) {throw 'Ungültiges DNS-Berichtsformat.'}
    $when=[datetimeoffset]::MinValue
    if(-not [datetimeoffset]::TryParse([string]$data.StartedAt,[ref]$when) -or -not [datetimeoffset]::TryParse([string]$data.FinishedAt,[ref]$when)) {throw 'Ungültige Zeitstempel im Bericht.'}
    $catalog=Get-TGFDnsCatalog
    $known=@('Adapter-DNS') + @($catalog.Values | ForEach-Object { $_.Name })
    $transport=if($data.Protocol -eq 'UDP/53 IPv6'){'IPv6'}else{'IPv4'}
    $profile=if($data.Profile){[string]$data.Profile}else{'Standard'}
    if($profile -notin 'Standard','Alle','Ungefiltert','Sicherheit','Familie','Werbung'){throw 'Ungültiges DNS-Profil.'}
    $seen=@{}
    $rows=@(foreach($row in $data.Results){
        $key="$($row.Server)|$($row.Role)"
        if ($seen[$key] -or $row.Server -notin $known -or $row.Role -notin 'Hauptserver','Ersatzserver','Position 1','Position 2' -or
            $row.Reference -notin 0,1,2 -or $row.Samples -isnot [array] -or $row.Samples.Count -ne $data.Count) {throw 'Ungültige Serverliste.'}
        $seen[$key]=$true
        $samples=@(for($i=0;$i -lt $data.Count;$i++){
            $sample=$row.Samples[$i]
            if ($sample.Domain -ne $domains[$i%5] -or $sample.Status -isnot [string] -or $sample.Status -notmatch '^[a-zA-Z0-9 ]{1,40}$') {throw 'Ungültige DNS-Einzelmessung.'}
            if($sample.Status -eq 'OK' -and ($sample.Ms -isnot [ValueType] -or $sample.Ms -is [bool] -or
                $sample.Ms -lt 0 -or $sample.Ms -gt 60000 -or [double]::IsNaN([double]$sample.Ms))){throw 'Ungültige Zeitangabe.'}
            [pscustomobject]@{Domain=$sample.Domain;Status=$sample.Status;Ms=if($sample.Status -eq 'OK'){[double]$sample.Ms}}
        })
        $providerKey=@($catalog.Keys|Where-Object {$catalog[$_].Name -ceq $row.Server}|Select-Object -First 1)
        $provider=if($providerKey.Count){$catalog[$providerKey[0]]}else{$null}
        Get-TGFDnsStatistics @{Name=$row.Server;Role=$row.Role;Reference=[int]$row.Reference;ProviderKey=if($providerKey.Count){$providerKey[0]}else{$null};Purpose=$provider.Purpose;Source=$provider.Source} $samples $data.Count
    })
    $windows=@(for($i=0;$i -lt $domains.Count;$i++) {
        $wc=$data.WindowsControl[$i]
        if ($wc.Domain -ne $domains[$i] -or $wc.Status -notin 'OK','NoData','Error' -or $wc.Records -notmatch '^\d{1,4}$' -or
            (($wc.Status -eq 'OK') -ne ([int]$wc.Records -gt 0))) {throw 'Ungültige Windows-Kontrolle.'}
        [pscustomobject]@{Domain=$wc.Domain;Records=[int]$wc.Records;Status=$wc.Status}
    })
    # Rebuild all displayed metrics from samples. Never make a request to an imported destination.
    New-TGFDnsReport -Rows $rows -Windows $windows -Changed $data.ContextChanged -Count $data.Count -Record $data.Record -Start $data.StartedAt -End $data.FinishedAt -Profile $profile -Transport $transport
}
