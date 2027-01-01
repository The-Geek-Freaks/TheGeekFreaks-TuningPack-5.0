#Requires -Version 5.1
# Real receipt and parser; all driver, log and registry access is simulated.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AdvancedTools.ps1')
$original=$env:LOCALAPPDATA
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('tgf-nic-test-'+[guid]::NewGuid().ToString('N'))
if(Test-Path $fixture){throw 'Duplicate fixture'}
$script:device=[pscustomobject]@{Name='Lab';InterfaceGuid='{a12cabe7-4974-4d63-958f-dbcd6b7b7551}';InterfaceDescription='Fixture';Status='Up'}
function Get-TGFRequiredPhysicalAdapter { $script:device }
function Get-NetAdapter {param([switch]$Physical,$ErrorAction) $script:device }
function Get-TGFNICVendor {param($Adapter) 'Fixture'}
function Get-NetAdapterAdvancedProperty {param($Name,$ErrorAction)
    foreach($key in $script:driver.Keys){
        [pscustomobject]@{RegistryKeyword=$key;RegistryValue=@($script:driver[$key]);ValidRegistryValues=@('0','1','2','256','512')}
    }
}
function Set-NetAdapterAdvancedProperty {param($InputObject,$RegistryValue,[switch]$NoRestart,$ErrorAction)
    if(!$NoRestart -or !$InputObject.RegistryKeyword){throw 'Adapter write not bound to exact property'}
    $script:driver[$InputObject.RegistryKeyword]=$RegistryValue
}
function Get-TGFNicTcpState {param($Guid,$Name)
    @{Name=$Name;Exists=$script:tcp.ContainsKey($Name);Value=$script:tcp[$Name];Kind='DWord';Path='mock'}
}
function Write-TGFRegistryValue {param($Target,$Expected)
    if($Target.Path -ne 'mock' -or $Target.Name -ne $Expected.Name){throw 'Unbound write'}
    if($Target.Name -ceq $script:skipWrite -and $Target.Exists){return}
    if($Target.Exists){$script:tcp[$Target.Name]=$Target.Value}else{$script:tcp.Remove($Target.Name)}
}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Write-TGFLog {param($Message,$Level)}
function Test-NicFixtureInitial {
    if($script:tcp.Count -ne 1 -or $script:tcp.TcpAckFrequency -ne 2 -or $script:driver['*RSS'] -ne '0' -or $script:driver['*ReceiveBuffers'] -ne '256'){throw 'Initial state not restored'}
}
try {
    $env:LOCALAPPDATA=$fixture
    $script:driver=@{'*RSS'='0';'*RscIPv4'='1';'*ReceiveBuffers'='256';'*Other'='1'}
    $script:tcp=@{TcpAckFrequency=2}
    $script:device|Add-Member -NotePropertyName ifIndex -NotePropertyValue 6
    $offer=@([pscustomobject]@{InterfaceGuid=$script:device.InterfaceGuid;InterfaceIndex=6;LinkBitsPerSecond=10000000000})
    $suggested=Get-TGFSmartNicProposal $offer
    if(!$suggested.Stamp -or $suggested.Lines.Count -ne 4){throw 'High-speed plan missing'}
    $script:tcp.TcpAckFrequency=3
    $stalePlan=Invoke-TGFHardcoreNICTuning -ExpectedStamp $suggested.Stamp
    if($stalePlan.Success -or $stalePlan.BackupPath -or $script:tcp.TcpAckFrequency -ne 3){throw 'Stale plan allowed'}
    $script:tcp.TcpAckFrequency=2
    $offer[0].LinkBitsPerSecond=1000000000
    if(Get-TGFSmartNicProposal $offer){throw '1 GbE classified as 10 GbE'}
    $pre=Invoke-TGFUltraNICTuning -Aggressive -DryRun
    if($pre.Changes.Count -ne 5 -or (Test-Path $fixture)){throw "Bad preview $($pre.Changes.Count)"}
    $apply=Invoke-TGFUltraNICTuning -Aggressive
    if($apply.Errors.Count -or $apply.Changes.Count -ne 5){throw "Missing apply proof $($apply.Errors)"}
    $file=$apply.BackupPath
    $saved=Get-TGFNicBackupData $file
    if($saved.Adapters[0].TcpIpTypes.TCPNoDelay -cne 'absent' -or $saved.Tracking.Steps.Count -ne 5){throw 'Invalid receipt'}
    $preview=Restore-TGFNICSettings $file -DryRun
    $script:driver['*Other']='2'
    $script:tcp.TcpAckFrequency=9
    $stale=Restore-TGFNICSettings $file -Confirmed -Stamp $preview.Stamp
    if($stale.Success -or $script:tcp.Count -ne 3){throw 'Stale consent accepted'}
    $preview=Restore-TGFNICSettings $file -DryRun
    $rollback=Restore-TGFNICSettings $file -Confirmed -Stamp $preview.Stamp
    if($rollback.Success -or $script:tcp.Count -ne 1 -or $script:tcp.TcpAckFrequency -ne 9 -or $script:driver['*RSS'] -ne 0 -or $script:driver['*Other'] -ne 2){throw "Drift/partial undo failure $($rollback.Error)"}
    $script:tcp.TcpAckFrequency=1
    $view=Restore-TGFNICSettings $file -DryRun
    $u=Restore-TGFNICSettings $file -Confirmed -Stamp $view.Stamp
    if(!$u.Success -or @(Get-TGFNICBackups).Count){throw "Tracked restore $($u.Error)"}
    Test-NicFixtureInitial
    $hard=Invoke-TGFHardcoreNICTuning
    if(!$hard.Success -or $hard.HardwareTweaks.Count -ne 1 -or $hard.InterfaceTweaks.Count -ne 3){throw "Hardware change failure $($hard.Errors)"}
    $view=Restore-TGFNICSettings $hard.BackupPath -DryRun
    $u=Restore-TGFNICSettings $hard.BackupPath -Stamp $view.Stamp -Confirmed
    if(!$u.Success){throw "Hardware restore $($u.Error)"}
    Test-NicFixtureInitial
    $script:skipWrite='TCPNoDelay'
    $r=Invoke-TGFUltraNICTuning -Aggressive
    if(!$r.Errors.Count -or $r.Changes.Count){throw 'Failure accepted'}
    Test-NicFixtureInitial
    $manual=Backup-TGFNICSettings
    $script:driver['*Other']='1'
    $preview=Restore-TGFNICSettings $manual.Path -DryRun
    if(!$preview.Manual -or !$preview.Success -or $preview.Preview.Count -ne 1){throw "Manual preview $($preview.Error)"}
    if((Restore-TGFNICSettings $manual.Path).Success){throw 'Unconfirmed full backup accepted'}
    $u=Restore-TGFNICSettings $manual.Path -Confirmed -Stamp $preview.Stamp
    if(!$u.Success -or $script:driver['*Other'] -ne '2'){throw "Manual restore $($u.Error)"}
    'PASS Ultra, hardware, driver limits, TCP absence, failed readback, rollback, drift, manual consent and retry'
}finally{
    $env:LOCALAPPDATA=$original
    if([IO.Directory]::Exists($fixture) -and (Split-Path $fixture -Parent).TrimEnd('\') -eq [IO.Path]::GetTempPath().TrimEnd('\') -and (Split-Path $fixture -Leaf) -match '^tgf-nic-test-[a-f0-9]{32}$'){[IO.Directory]::Delete($fixture,$true)}
}
