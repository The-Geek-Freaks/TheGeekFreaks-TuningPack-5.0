#Requires -Version 5.1
param([switch]$ConfirmDisposable,[string[]]$Only=@(),[switch]$SkipActions)
$ErrorActionPreference='Stop'
if(!$ConfirmDisposable -or $env:COMPUTERNAME -cne 'TGF5-LAB' -or $env:USERNAME -cne 'TGFTest'){throw 'Only for the disposable TGF test guest.'}
$root=Join-Path $PSScriptRoot '..\src\core'
foreach($module in 'TweakEngine','WinUtilActions','DnsBenchmark','DnsApply','ParitySystem'){. (Join-Path $root ($module+'.ps1'))}
Assert-TGFWriteAccess
$a=Get-TGFDnsApplyAdapter
$idx=[int]$a.ifIndex
function Read-LabDns {
    $out=@{}
    foreach($family in 'IPv4','IPv6'){
        $s=Get-TGFDnsApplyState $idx $family
        if([guid]$s.Guid -ne [guid]$a.InterfaceGuid){throw 'Adapter changed'}
        $out[$family]=$s
    }
    $out
}
function Confirm-LabDns($before){
    $after=Read-LabDns
    foreach($family in 'IPv4','IPv6'){
        if(!(Test-TGFDnsApplyMatch $after[$family] $before[$family].Source @($before[$family].Servers))){throw "DNS $family mismatch"}
    }
}
$original=Read-LabDns
if($original.IPv4.Source -ne 'Automatic' -or (Read-TGFDnsApplyRecord) -or (Test-Path -LiteralPath (Get-TGFParityFile WPFchangedns))){throw 'Fresh DHCP test adapter required'}
$catalog=Get-TGFDnsCatalog
if($catalog.Count -ne 36){throw 'Update DNS catalog tests'}
$tested=0
foreach($key in @($catalog.Keys|Sort-Object)){
    if($Only.Count -and $key -cnotin $Only){continue}
    $preview=Get-TGFDnsApplyPreview $key
    if([guid]$preview.Guid -ne [guid]$a.InterfaceGuid -or $preview.Unchanged){throw 'Invalid DNS preview'}
    $applied=Set-TGFDnsProviderServers $key -PreviewId $preview.PreviewId
    if(!$applied.Success){
        Confirm-LabDns $original
        if(!$applied.RolledBack -or (Read-TGFDnsApplyRecord)){throw "No confirmed automatic DNS restoration for $key"}
        "DNSTEST $key FailedProbeRestored"
        continue
    }
    if(!$applied.Changed -or !(Read-TGFDnsApplyRecord)){throw 'Missing DNS change receipt'}
    try{
        $now=Read-LabDns
        foreach($row in $preview.Families){
            if(!(Test-TGFDnsApplyMatch $now[$row.Family] 'Manual' @($row.AppliedServers))){throw 'Wrong DNS servers'}
        }
    }finally{
        $undo=Restore-TGFDnsProviderServers
        if(!$undo.Success -or !$undo.Changed -or (Read-TGFDnsApplyRecord)){throw "Restore failed for $key"}
    }
    Confirm-LabDns $original
    "DNSTEST $key Restored"
    $tested++
}
"DNSTEST verified $tested"
if($SkipActions){return}
$options=@((Get-TGFParitySystem|Where-Object Key -ceq 'WPFchangedns').Options)
if($options.Count -ne 11){throw 'DNS variants changed'}
foreach($option in $options){
    $auto=$option -in 'Default','DHCP'
    if($auto){
        # Exercise the switch back to DHCP from a real, temporary manual address pair.
        $inputObject=Get-DnsClientServerAddress -InterfaceIndex $idx -AddressFamily IPv4 -ErrorAction Stop
        Set-DnsClientServerAddress -InputObject $inputObject -ServerAddresses @('1.1.1.1','1.0.0.1') -ErrorAction Stop
    }
    try{
        $before=Read-LabDns
        if($auto -and $before.IPv4.Source -ne 'Manual'){throw 'No manual seed'}
        $pre=Invoke-TGFWinUtilAction -Key WPFchangedns -Action Preview -Option $option
        if(!$pre.Success -or !$pre.CanApply -or $pre.HasBackup){throw "$option $($pre.Message)"}
        $r=Invoke-TGFWinUtilAction -Key WPFchangedns -Action Apply -Option $option -Stamp $pre.Stamp -Confirmed
        if(!$r.Success -and !$r.Changed -and $option -eq 'Fastest'){
            Confirm-LabDns $before
            "DNSACTION $option Declined $($r.Message)"
            continue
        }
        if(!$r.Success -or !$r.Changed){throw "$option $($r.Message)"}
        $now=Read-LabDns
        if($auto){if($now.IPv4.Source -ne 'Automatic'){throw 'DHCP switch failed'}}
        elseif($option -eq 'Fastest'){
            if($now.IPv4.Source -ne 'Manual' -or ($now.IPv4.Servers -join ',') -notin '1.1.1.1,1.0.0.1','8.8.8.8,8.8.4.4'){throw 'Unknown automatic result'}
        }elseif(!(Test-TGFDnsApplyMatch $now.IPv4 Manual @((Get-TGFParityDnsProvider $option).IPv4))){throw 'DNS provider mismatch'}
        $pre=Invoke-TGFWinUtilAction -Key WPFchangedns -Action Preview -Option $option
        $undo=Invoke-TGFWinUtilAction -Key WPFchangedns -Action Undo -Option $option -Stamp $pre.Stamp -Confirmed
        if(!$undo.Success -or (Test-Path -LiteralPath (Get-TGFParityFile WPFchangedns))){throw "DNS undo failed $($undo.Message)"}
        Confirm-LabDns $before
    }finally{
        if($auto){Set-DnsClientServerAddress -InputObject $inputObject -ResetServerAddresses -ErrorAction Stop}
    }
    Confirm-LabDns $original
    "DNSACTION $option Restored"
}
'PASS DNS actions and original settings confirmed'
