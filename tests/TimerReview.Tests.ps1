#Requires -Version 5.1
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\src\core\TimerReview.ps1"
function Assert-True($ok,$message){if(-not $ok){throw $message}}
$oldLocal=$env:LOCALAPPDATA
$owned=Join-Path ([IO.Path]::GetTempPath()) ('tgf-timer-test-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($owned);$env:LOCALAPPDATA=$owned
try{
 function Invoke-TGFSerialized {param([scriptblock]$Operation) & $Operation}
 $script:mockGate=$true;$script:mockInherited=$false;$script:mockExists=$true;$script:mockValue='yes';$script:mockId='11111111-2222-3333-4444-555555555555';$script:writes=0
 $script:realEnvironmentGate=${function:Test-TGFTimerReviewSafeEnvironment}
 function Test-TGFTimerReviewSafeEnvironment {[pscustomobject]@{Safe=$script:mockGate;Reason=if($script:mockGate){'Mock sicher'}else{'Mock unsicher'}}}
 function Get-TGFTimerReviewBcd {param($Name) [pscustomobject]@{Id=$script:mockId;Name=$Name;Exists=$script:mockExists;Value=if($script:mockExists){if($Name -eq 'tscsyncpolicy'){'Enhanced'}else{$script:mockValue}}else{$null};Inherited=$script:mockInherited}}
 function Invoke-TGFTimerReviewBcdEdit {param($Operation,$State,$Value) $script:writes++;if($Operation -eq 'Delete'){$script:mockExists=$false}else{$script:mockExists=$true;$script:mockValue=$Value}}
 Assert-True ($script:TGFTimerReviewIds.Count -eq 21) 'Expected 21 timer IDs'
 $expected=@('TGF-BCD-001','TGF-BCD-002','TGF-BCD-003','TGF-BCD-004','TGF-HCS-003','TGF-HCS-004','TGF-HCS-005','TGF-HCS-006','TGF-KERN-011','TGF-LAT-001','TGF-LAT-002','TGF-LAT-003','TGF-LATE-001','TGF-LATE-002','TGF-LATE-003','TGF-LATE-004','TGF-TMR-001','TGF-TMR-002','TGF-TMR-003','TGF-TMR-004','TGF-TMR-005')
 Assert-True (@(Compare-Object @($script:TGFTimerReviewIds.Keys|Sort-Object) @($expected|Sort-Object)).Count -eq 0) 'Timer allowlist differs from the catalog IDs'
 foreach($id in $script:TGFTimerReviewIds.Keys){$r=Invoke-TGFTimerReview -Id $id -Action Preview;Assert-True ($r.Success -and -not $r.Changed -and $r.Stamp) "Preview failed: $id"}
 foreach($id in 'TGF-KERN-011','TGF-TMR-001'){$r=Invoke-TGFTimerReview -Id $id -Action Preview;Assert-True (-not $r.CanApply) "Combined action must remain diagnostic: $id"}
 $r=Invoke-TGFTimerReview -Id 'TGF-NOT-ALLOWED' -Action Preview;Assert-True (-not $r.Success) 'Unknown ID accepted'
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Apply -Stamp 'bad' -Confirmed;Assert-True (-not $r.Success -and $script:writes -eq 0) 'Stale stamp accepted'
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Apply -Stamp $v.Stamp;Assert-True (-not $r.Success -and $script:writes -eq 0) 'Missing confirmation accepted'
 $script:mockGate=$false
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Apply -Stamp $v.Stamp -Confirmed;Assert-True (-not $r.Success -and $script:writes -eq 0) 'Changed safety gate accepted'
 $script:mockGate=$true;$script:mockInherited=$true
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview;Assert-True ($r.Success -and -not $r.CanApply) 'Inherited override not blocked'
 $script:mockInherited=$false
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Apply -Stamp $v.Stamp -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $r.HasBackup -and -not $script:mockExists) ('Timer apply failed: '+$r.Message)
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 Assert-True ($v.HasBackup -and -not $v.CanApply) 'Backup was not shown'
 $other=Invoke-TGFTimerReview -Id 'TGF-LAT-001' -Action Preview;Assert-True (-not $other.Success) 'Alias ownership collision accepted'
 $script:mockExists=$true
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Undo -Stamp $v.Stamp -Confirmed;Assert-True (-not $r.Success) 'Changed value bypassed stamp'
 $script:mockExists=$false
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Undo -Stamp $v.Stamp -Confirmed
 Assert-True ($r.Success -and $r.Changed -and -not $r.HasBackup -and $script:mockExists -and $script:mockValue -eq 'yes') ('Timer undo failed: '+$r.Message)
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Apply -Stamp $v.Stamp -Confirmed
 Assert-True ($r.Success) 'Repeat apply failed'
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Undo -Stamp $v.Stamp -Confirmed
 Assert-True ($r.Success) 'Repeat undo failed'
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Apply -Stamp $v.Stamp -Confirmed
 Assert-True ($r.Success) 'No-op undo setup failed'
 $script:mockExists=$true;$script:mockValue='yes';$beforeWrites=$script:writes
 $v=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Preview
 $r=Invoke-TGFTimerReview -Id 'TGF-BCD-001' -Action Undo -Stamp $v.Stamp -Confirmed
 Assert-True ($r.Success -and -not $r.Changed -and -not $r.HasBackup -and $script:writes -eq $beforeWrites) 'Already restored value did not release its own snapshot safely'
 $script:managed=$false;$script:encryption='FullyDecrypted';$script:encryptionPercentage=0;$script:registryManaged=$false
 function Get-TGFTimerManagement {[pscustomobject]@{Known=$true;Domain=$script:managed;Mdm=$script:isMdm;Cloud=$script:isCloud}}
 function Get-CimInstance {param($ClassName,$Filter,$ErrorAction) if($ClassName -eq 'Win32_ComputerSystem'){return [pscustomobject]@{PartOfDomain=$script:managed}};return [pscustomobject]@{DriveType=3}}
 function Get-Command {param($Name,$ErrorAction) if($Name -eq 'Get-BitLockerVolume'){return [pscustomobject]@{Name=$Name}}}
 function Get-BitLockerVolume {param($MountPoint,$ErrorAction) [pscustomobject]@{MountPoint=$MountPoint;VolumeType='OperatingSystem';VolumeStatus=$script:encryption;ProtectionStatus='Off';EncryptionPercentage=$script:encryptionPercentage}}
 function Test-Path {param($LiteralPath,$PathType,$ErrorAction) if($LiteralPath -like 'HKLM:*'){return $script:registryManaged};Microsoft.PowerShell.Management\Test-Path @PSBoundParameters}
 $oldSystemDrive=$env:SystemDrive;$env:SystemDrive='C:'
 try{
  $gate=& $script:realEnvironmentGate;Assert-True $gate.Safe ('Safe mock unexpectedly blocked: '+$gate.Reason)
  $script:isMdm=$true;$gate=& $script:realEnvironmentGate;Assert-True (!$gate.Safe) 'MDM not blocked';$script:isMdm=$false
  $script:isCloud=$true;$gate=& $script:realEnvironmentGate;Assert-True (!$gate.Safe) 'Entra not blocked';$script:isCloud=$false
  $script:managed=$true;$gate=& $script:realEnvironmentGate;Assert-True (-not $gate.Safe) 'Domain machine not blocked';$script:managed=$false
  $script:encryption='FullyEncrypted';$gate=& $script:realEnvironmentGate;Assert-True (-not $gate.Safe) 'Encrypted machine not blocked';$script:encryption='FullyDecrypted'
  $script:encryptionPercentage=$null;$gate=& $script:realEnvironmentGate;Assert-True (-not $gate.Safe) 'Missing encryption percentage not blocked';$script:encryptionPercentage=0
  function Get-ChildItem {param($LiteralPath,$ErrorAction) throw 'Mock enrollment read error'}
  $script:registryManaged=$true;$gate=& $script:realEnvironmentGate;Assert-True (-not $gate.Safe) 'Unreadable management state not blocked'
 }finally{$env:SystemDrive=$oldSystemDrive}
 $script:childGuid='22222222-2222-2222-2222-222222222222'
 $root=[pscustomobject]@{Id='11111111-1111-1111-1111-111111111111'}
 function Invoke-CimMethod {param($InputObject,$MethodName,$Arguments,$ErrorAction)
  if($MethodName -eq 'EnumerateElementTypes'){if($InputObject.Id -eq '11111111-1111-1111-1111-111111111111'){return [pscustomobject]@{ReturnValue=$true;Types=@([uint32]0x14000006)}};return [pscustomobject]@{ReturnValue=$true;Types=@([uint32]0x260000a5)}}
  if($MethodName -eq 'GetElement'){return [pscustomobject]@{ReturnValue=$true;Element=[pscustomobject]@{Ids=@($script:childGuid)}}}
  if($MethodName -eq 'OpenObject'){return [pscustomobject]@{ReturnValue=$true;Object=[pscustomobject]@{Id=$script:childGuid}}}
  throw 'Unexpected mocked CIM operation'
 }
 Assert-True (Get-TGFTimerReviewInheritance -Store ([pscustomobject]@{}) -Object $root -Target ([uint32]0x260000a5) -Seen @{}) 'Inherited timer was not detected through BCD graph'
 Assert-True (-not (Get-TGFTimerReviewInheritance -Store ([pscustomobject]@{}) -Object $root -Target ([uint32]0x260000a4) -Seen @{})) 'Unrelated inherited timer falsely detected'
 Write-Output 'TimerReview mocked tests passed: 21 IDs, confirmation, gate, inheritance, collision, apply/undo/repeat.'
} finally {
 $env:LOCALAPPDATA=$oldLocal
 $path=[IO.Path]::GetFullPath($owned)
 if($path.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()),[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $path -Leaf) -match '^tgf-timer-test-[0-9a-f]{32}$'){Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop}
}