#Requires -Version 5.1
# No network traffic and no system change. Adapter, registry source, DNS cmdlets and the record path are replaced.
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\DnsApply.ps1')

$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('tgf-dnsapply-' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($sandbox)
$script:guid = '{11111111-2222-3333-4444-555555555555}'
$script:admin = $true
$script:route6 = $true
$script:resolves = $true
$script:failWrite = $null
$script:writes = [Collections.Generic.List[string]]::new()
$script:dns = @{ IPv4 = @{ Source = 'Automatic'; Servers = @('192.0.2.1') }; IPv6 = @{ Source = 'Automatic'; Servers = @('2001:db8::1') } }

function Test-TGFDnsApplyAdmin { $script:admin }
function Get-TGFDnsApplyRecordPath { Join-Path $sandbox 'dns-apply.json' }
function Get-TGFRequiredPhysicalAdapter { [pscustomobject]@{ Name = 'Mock LAN'; ifIndex = 12; Status = 'Up'; InterfaceGuid = $script:guid } }
function Get-NetAdapter { param($InterfaceIndex, $ErrorAction) [pscustomobject]@{ Name = 'Mock LAN'; ifIndex = 12; Status = 'Up'; InterfaceGuid = $script:guid } }
function Get-NetRoute { param($InterfaceIndex, $AddressFamily, $DestinationPrefix, $ErrorAction) if ($script:route6) { [pscustomobject]@{ DestinationPrefix = '::/0' } } }
function Get-TGFDnsApplySource { param($Guid, $Family) $script:dns[$Family].Source }
function Get-DnsClientServerAddress { param($InterfaceIndex, $AddressFamily, $ErrorAction) [pscustomobject]@{ Family = $AddressFamily; ServerAddresses = @($script:dns[$AddressFamily].Servers) } }
function Set-DnsClientServerAddress {
    param($InputObject, $ServerAddresses, [switch]$ResetServerAddresses, $ErrorAction)
    $family = $InputObject.Family
    if ($script:failWrite -eq $family -and -not $ResetServerAddresses) { throw 'Simulated write failure' }
    $script:writes.Add("$family=" + $(if ($ResetServerAddresses) { 'auto' } else { $ServerAddresses -join ',' }))
    if ($ResetServerAddresses) { $script:dns[$family] = @{ Source = 'Automatic'; Servers = @($(if ($family -eq 'IPv4') { '192.0.2.1' } else { '2001:db8::1' })) } }
    else { $script:dns[$family] = @{ Source = 'Manual'; Servers = @($ServerAddresses) } }
}
function Clear-DnsClientCache { param($ErrorAction) }
$script:probed = [Collections.Generic.List[string]]::new()
function Invoke-TGFDnsApplyProbe { param($Server, $Domain) $script:probed.Add($Server); if ($script:resolves) { 'OK' } else { 'TimedOut' } }
function Start-Sleep { param($Milliseconds) }

function Assert-That { param([bool]$Condition, [string]$Message) if (-not $Condition) { throw $Message } }
function Get-State { param($Family) "$($script:dns[$Family].Source):$($script:dns[$Family].Servers -join ',')" }

try {
    # Fastest list: complete pairs only, ordered by the mean median, no addresses, nothing after a context change.
    function New-Row { param($Key, $Name, $Role, $Median, $P95, [bool]$Eligible = $true, $Reference = 0, $Purpose = 'Ungefiltert') [pscustomobject]@{ Server = $Name; Role = $Role; ProviderKey = $Key; Purpose = $Purpose; Reference = $Reference; Eligible = $Eligible; MedianMs = $Median; P95Ms = $P95
            Received = $(if ($Eligible) { 10 } else { 4 }); Requested = 10; Empty = 0; Timeouts = $(if ($Eligible) { 0 } else { 6 }); PrivateAddresses = 0 } }
    $rows = @(
        (New-Row $null 'Adapter-DNS' 'Position 1' 30 40 $true 1), (New-Row 'Google' 'Google' 'Hauptserver' 20 26), (New-Row 'Google' 'Google' 'Ersatzserver' 22 30),
        (New-Row 'Cloudflare' 'Cloudflare' 'Hauptserver' 9 12), (New-Row 'Cloudflare' 'Cloudflare' 'Ersatzserver' 11 15),
        (New-Row 'Quad9' 'Quad9' 'Hauptserver' 5 6 $true 0 'Sicherheit'), (New-Row 'Quad9' 'Quad9' 'Ersatzserver' $null $null $false 0 'Sicherheit'),
        (New-Row 'AdGuard' 'AdGuard' 'Hauptserver' 14 18 $true 0 'Werbung'), (New-Row 'AdGuard' 'AdGuard' 'Ersatzserver' 14 16 $true 0 'Werbung'),
        (New-Row 'OpenDNS' 'OpenDNS' 'Hauptserver' 40 60), (New-Row 'OpenDNS' 'OpenDNS' 'Ersatzserver' 44 70))
    $fast = @(Get-TGFDnsFastest -Rows $rows -Changed $false)
    # An array has its own Rank property, so the entries are read one by one.
    Assert-That ($fast.Count -eq 3 -and ($fast.ProviderKey -join ',') -ceq 'Cloudflare,AdGuard,Google' -and (($fast | ForEach-Object { $_.Rank }) -join '') -eq '123') 'Fastest list has the wrong order or size'
    Assert-That ($fast[0].MedianMs -eq 10 -and $fast[0].P95Ms -eq 15 -and $fast[0].AdapterGainMs -eq 20 -and -not $fast[0].Current) 'Fastest timings are wrong'
    Assert-That (($fast | ConvertTo-Json -Depth 4) -notmatch '\d+\.\d+\.\d+\.\d+') 'Fastest list contains an address'
    Assert-That (-not @(Get-TGFDnsFastest -Rows $rows -Changed $true).Count) 'A changed network still produced a fastest list'
    Assert-That ((Get-TGFDnsFastestNote -Rows $rows -Fastest $fast -Changed $false) -like 'Rangfolge*') 'Plain ranking note expected'
    Assert-That ((Get-TGFDnsFastestNote -Rows $rows -Fastest @() -Changed $false) -like 'Keine Bestenliste*') 'Missing pairs must be explained'
    $report = New-TGFDnsReport -Rows $rows -Windows @() -Changed $false -Count 10 -Record A -Start (Get-Date).ToString('o') -End (Get-Date).ToString('o')
    Assert-That ($report.Fastest.Count -eq 3 -and $report.Fastest[0].ProviderKey -ceq 'Cloudflare' -and $report.FastestNote) 'Report lacks the fastest list'

    # Preview is read-only and names both families when IPv6 is routed.
    $preview = Get-TGFDnsApplyPreview -ProviderKey Cloudflare
    Assert-That ($preview.Adapter -eq 'Mock LAN' -and ($preview.Families.Family -join ',') -eq 'IPv4,IPv6' -and -not $preview.Unchanged -and -not $script:writes.Count) 'Preview wrote or misses a family'
    Assert-That (($preview.Families[0].AppliedServers -join ',') -eq '1.1.1.1,1.0.0.1') 'Preview shows the wrong pair'

    # Unknown key, wrong case and missing elevation change nothing.
    foreach ($bad in 'Nope', 'cloudflare') { $blocked = $false; try { $null = Set-TGFDnsProviderServers -ProviderKey $bad } catch { $blocked = $true }; Assert-That ($blocked -and -not $script:writes.Count) "Provider key accepted: $bad" }
    $script:admin = $false; $blocked = $false
    # The elevated account may own a receipt that is invisible to the interactive user.
    Assert-That (Test-TGFDnsRestoreAvailable) 'Restore hidden when a different administrator might own the receipt'
    try { $null = Set-TGFDnsProviderServers -ProviderKey Cloudflare } catch { $blocked = $true }
    Assert-That ($blocked -and -not $script:writes.Count -and -not (Test-Path -LiteralPath (Get-TGFDnsApplyRecordPath))) 'Write without elevation'
    $script:admin = $true
    Assert-That (-not (Test-TGFDnsRestoreAvailable)) 'Elevated session falsely offers restore without a receipt'

    # A change between preview and consent must not touch the new network, even without a receipt.
    $savedGuid=$script:guid
    $script:guid='{99999999-2222-3333-4444-555555555555}'
    $blocked=$false
    try { $null=Set-TGFDnsProviderServers -ProviderKey Cloudflare -PreviewId $preview.PreviewId } catch { $blocked=$_.Exception.Data['TgfDrift'] -eq $true }
    Assert-That ($blocked -and -not $script:writes.Count -and -not (Test-Path (Get-TGFDnsApplyRecordPath))) 'Applied to another adapter'
    $script:guid=$savedGuid
    $script:route6=$false
    $blocked=$false
    try { $null=Set-TGFDnsProviderServers -ProviderKey Cloudflare -PreviewId $preview.PreviewId } catch { $blocked=$_.Exception.Data['TgfDrift'] -eq $true }
    Assert-That ($blocked -and -not $script:writes.Count) 'Accepted changed address families'
    $script:route6=$true
    $file=Get-TGFDnsApplyRecordPath
    [IO.File]::WriteAllText($file,'{"Schema":"broken-test","KeepMe":true}')
    $original=(Get-FileHash $file).Hash
    $blocked=$false
    try { $null=Set-TGFDnsProviderServers -ProviderKey Cloudflare } catch { $blocked=$true }
    Assert-That ($blocked -and -not $script:writes.Count -and (Get-FileHash $file).Hash -eq $original) 'Bad receipt was replaced'
    Remove-TGFDnsApplyRecord

    # Apply: record first, both families set and read back.
    $done = Set-TGFDnsProviderServers -ProviderKey Cloudflare -PreviewId $preview.PreviewId
    Assert-That (Test-TGFDnsRestoreAvailable) 'Elevated session cannot restore its saved settings'
    Assert-That ($done.Success -and $done.Changed -and (Get-State IPv4) -eq 'Manual:1.1.1.1,1.0.0.1' -and (Get-State IPv6) -eq 'Manual:2606:4700:4700::1111,2606:4700:4700::1001') 'Provider not applied to both families'
    Assert-That ($script:probed.Count -eq 1 -and $script:probed[0] -eq '1.1.1.1') 'The check after the change did not ask the new server'
    $record = Read-TGFDnsApplyRecord
    Assert-That ($record.ProviderKey -ceq 'Cloudflare' -and $record.Families.Count -eq 2 -and $record.Families[0].BeforeSource -eq 'Automatic') 'Record missing or wrong'
    $again = Set-TGFDnsProviderServers -ProviderKey Cloudflare
    Assert-That ($again.Success -and -not $again.Changed) 'Repeated apply changed something'

    # A second provider keeps the first baseline; one without IPv6 hands IPv6 back.
    $null = Set-TGFDnsProviderServers -ProviderKey Google
    Assert-That ((Read-TGFDnsApplyRecord).Families[0].BeforeSource -eq 'Automatic' -and (Get-State IPv4) -eq 'Manual:8.8.8.8,8.8.4.4') 'Second apply lost the original baseline'
    $null = Set-TGFDnsProviderServers -ProviderKey OpenDNSFamily
    Assert-That ((Get-State IPv4) -eq 'Manual:208.67.222.123,208.67.220.123' -and (Get-State IPv6) -eq 'Automatic:2001:db8::1' -and (Read-TGFDnsApplyRecord).Families.Count -eq 1) 'IPv6 of the earlier provider stayed active'

    # Undo restores the first state and removes the record. A second undo reports that nothing is saved.
    $back = Restore-TGFDnsProviderServers
    Assert-That ($back.Success -and $back.Changed -and (Get-State IPv4) -eq 'Automatic:192.0.2.1' -and -not (Test-Path -LiteralPath (Get-TGFDnsApplyRecordPath))) 'Undo did not restore the original setting'
    Assert-That ((Restore-TGFDnsProviderServers).NoRecord) 'Missing record not reported'

    # Names do not resolve: previous state returns, no record stays behind.
    $script:resolves = $false
    $failed = Set-TGFDnsProviderServers -ProviderKey Quad9
    Assert-That (-not $failed.Success -and $failed.RolledBack -and (Get-State IPv4) -eq 'Automatic:192.0.2.1' -and (Get-State IPv6) -eq 'Automatic:2001:db8::1' -and -not (Test-Path -LiteralPath (Get-TGFDnsApplyRecordPath))) 'Failed resolution left the new servers or a record'
    Assert-That (@($script:probed | Where-Object { $_ -in '9.9.9.9', '149.112.112.112' }).Count -eq 8) 'Both new servers must be asked twice for two names before giving up'
    $script:resolves = $true

    # A write error on the second family returns the first one as well.
    $script:failWrite = 'IPv6'
    $failed = Set-TGFDnsProviderServers -ProviderKey Quad9
    Assert-That (-not $failed.Success -and $failed.RolledBack -and (Get-State IPv4) -eq 'Automatic:192.0.2.1') 'Partial apply was kept'
    $script:failWrite = $null

    # A setting changed by someone else after the apply is not overwritten by undo.
    $null = Set-TGFDnsProviderServers -ProviderKey Cloudflare
    $script:dns.IPv4 = @{ Source = 'Manual'; Servers = @('203.0.113.5') }
    $blocked = $false
    try { $null = Restore-TGFDnsProviderServers } catch { $blocked = $true }
    Assert-That ($blocked -and (Get-State IPv4) -eq 'Manual:203.0.113.5' -and (Test-Path -LiteralPath (Get-TGFDnsApplyRecordPath))) 'Undo overwrote a foreign change'

    # A manipulated record is refused.
    Set-Content -LiteralPath (Get-TGFDnsApplyRecordPath) -Value '{"Schema":"tgf-dns-apply-v1","Guid":"x","ProviderKey":"Cloudflare","Families":[]}' -Encoding UTF8
    $blocked = $false
    try { $null = Read-TGFDnsApplyRecord } catch { $blocked = $true }
    Assert-That $blocked 'Invalid record accepted'

    # Without an IPv6 route only IPv4 changes and the IPv6 resolver stays untouched.
    Remove-TGFDnsApplyRecord
    $script:route6 = $false
    $script:dns = @{ IPv4 = @{ Source = 'Automatic'; Servers = @('192.0.2.1') }; IPv6 = @{ Source = 'Automatic'; Servers = @() } }
    $only4 = Set-TGFDnsProviderServers -ProviderKey Cloudflare
    Assert-That ($only4.Success -and ($only4.Families -join ',') -eq 'IPv4' -and (Get-State IPv6) -eq 'Automatic:') 'IPv6 changed without a route'

    # Hand-set servers come back in their order; a mixed dual stack keeps "automatic" for the other family.
    $null = Restore-TGFDnsProviderServers
    $script:route6 = $true
    $script:dns = @{ IPv4 = @{ Source = 'Manual'; Servers = @('198.51.100.7', '198.51.100.3') }; IPv6 = @{ Source = 'Automatic'; Servers = @('2001:db8::1') } }
    $null = Set-TGFDnsProviderServers -ProviderKey Quad9
    $mixed = Read-TGFDnsApplyRecord
    Assert-That (($mixed.Families[0].BeforeServers -join ',') -eq '198.51.100.7,198.51.100.3' -and $mixed.Families[1].BeforeSource -eq 'Automatic') 'Mixed baseline not recorded'
    $null = Restore-TGFDnsProviderServers
    Assert-That ((Get-State IPv4) -eq 'Manual:198.51.100.7,198.51.100.3' -and (Get-State IPv6) -eq 'Automatic:2001:db8::1') 'Manual order or automatic IPv6 not restored'

    # A record of another adapter blocks a new change instead of being overwritten.
    $null = Set-TGFDnsProviderServers -ProviderKey Cloudflare
    $first = $script:guid; $before = $script:writes.Count
    $script:guid = '{99999999-2222-3333-4444-555555555555}'
    $blocked = $false
    try { $null = Set-TGFDnsProviderServers -ProviderKey Google } catch { $blocked = $true }
    Assert-That ($blocked -and $script:writes.Count -eq $before -and (Read-TGFDnsApplyRecord).Guid -ieq $first) 'Record of another adapter was replaced'
    $script:guid = $first
    $null = Restore-TGFDnsProviderServers

    # The worker refuses malformed calls before it loads anything.
    $worker = Join-Path $root 'core\DnsApplyWorker.ps1'
    foreach ($arguments in @(@(), @('-Provider', 'Cloud flare;x'), @('-Provider', 'Cloudflare', '-Undo'))) {
        & powershell.exe -NoLogo -NoProfile -NonInteractive -File $worker @arguments 2>$null
        Assert-That ($LASTEXITCODE -eq 2) "Worker accepted: $($arguments -join ' ')"
    }
    'PASS fastest list, preview, elevation gate, apply with record, kept baseline, IPv6 hand-back, undo, failed resolution, partial write, foreign change, invalid record, IPv4 only, manual order, mixed dual stack, other adapter, worker arguments'
} finally {
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}
