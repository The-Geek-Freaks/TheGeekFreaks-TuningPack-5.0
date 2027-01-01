$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TGFQoSPlugin.ps1')
$old=$env:LOCALAPPDATA;$dir=Join-Path $env:TEMP ('tgf-qos-test-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($dir);$env:LOCALAPPDATA=$dir
try {
 $script:rule=$null;$script:writes=0
 function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction) if($LiteralPath -eq 'C:\Apps\test.exe'){if($script:missing){throw 'EXE missing'};return [pscustomobject]@{PSIsContainer=$false;Attributes=[IO.FileAttributes]::Normal}};Microsoft.PowerShell.Management\Get-Item -LiteralPath $LiteralPath -Force}
 function Get-NetQosPolicy {param($ErrorAction) if($script:rule){$script:rule}}
 function New-NetQosPolicy {param($Name,$AppPathNameMatchCondition,$DSCPAction,$ErrorAction) $script:writes++;$script:rule=[pscustomobject]@{Name=$Name;AppPathNameMatchCondition=$AppPathNameMatchCondition;DSCPAction=$DSCPAction;CimInstanceProperties=@([pscustomobject]@{Name='Name';Value=$Name},[pscustomobject]@{Name='DSCPAction';Value=$DSCPAction})}}
 function Remove-NetQosPolicy {param($Name,[switch]$Confirm,$ErrorAction) $script:writes++;$script:rule=$null}
 function Assert-TGFWriteAccess {}
 $p=Invoke-TGFQoSPlugin -Mode Preview -AppPath 'C:\Apps\test.exe'
 if(!$p.Success -or $script:writes){throw $p.Message}
 $bad=Invoke-TGFQoSPlugin -Mode Apply -AppPath 'C:\Apps\test.exe' -Stamp 'bad' -Confirmed
 if($bad.Success -or $script:writes){throw 'stale preview accepted'}
 $r=Invoke-TGFQoSPlugin -Mode Apply -AppPath 'C:\Apps\test.exe' -Stamp $p.Stamp -Confirmed
 if(!$r.Success){throw $r.Message}
 $script:missing=$true
 $p=Invoke-TGFQoSPlugin -Mode Preview -AppPath 'C:\Apps\test.exe' -Dscp 17
 if($p.OriginalDscp -ne 34){throw 'original DSCP missing'}
 if(!$p.HasBackup){throw $p.Message}
 $script:rule.CimInstanceProperties[1].Value=12
 $conflict=Invoke-TGFQoSPlugin -Mode Undo -AppPath 'C:\Apps\test.exe' -Dscp 17 -Stamp $p.Stamp -Confirmed
 if($conflict.Success -or $script:writes -ne 1){throw 'changed rule was removed'}
 $script:rule.CimInstanceProperties[1].Value=34
 $p=Invoke-TGFQoSPlugin -Mode Preview -AppPath 'C:\Apps\test.exe' -Dscp 17
 $r=Invoke-TGFQoSPlugin -Mode Undo -AppPath 'C:\Apps\test.exe' -Dscp 17 -Stamp $p.Stamp -Confirmed
 if(!$r.Success -or $script:rule){throw $r.Message}
 $script:missing=$false
 $p=Invoke-TGFQoSPlugin -Mode Preview -AppPath 'C:\Apps\test.exe'
 function New-NetQosPolicy {param($Name,$AppPathNameMatchCondition,$DSCPAction,$ErrorAction) throw 'synthetic creation failure'}
 $r=Invoke-TGFQoSPlugin -Mode Apply -AppPath 'C:\Apps\test.exe' -Stamp $p.Stamp -Confirmed
 if($r.Success -or $r.Message -notmatch 'TGF5-App-'){throw 'pending failure not reported with rule name'}
 $p=Invoke-TGFQoSPlugin -Mode Preview -AppPath 'C:\Apps\test.exe'
 if($p.Success -or $p.Message -notmatch 'Pending QoS journal'){throw 'pending journal not preserved'}
 'PASS pending journal retained after creation failure'
 'PASS mocked QoS preview, guarded apply and undo'
}finally{$env:LOCALAPPDATA=$old;[IO.Directory]::Delete($dir,$true)}
