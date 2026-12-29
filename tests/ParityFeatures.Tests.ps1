$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\src\core\SystemPanels.ps1"
. "$PSScriptRoot\..\src\core\ParityFeatures.ps1"
function Assert-True($ok,$message){if(-not $ok){throw $message}}
$items=@(Get-TGFParityFeatures)
Assert-True ($items.Count -eq 28) "Expected 28 features, got $($items.Count)"
Assert-True (@($items.Key | Select-Object -Unique).Count -eq 28) 'Keys must be unique'
$nfsSample='User : rwx'+[Environment]::NewLine+'Group : r-x'+[Environment]::NewLine+'Others : r-x'
if((ConvertFrom-TGFNfsAccess $nfsSample) -cne '755'){throw 'nfsadmin format not parsed'}
$bad=$false;try{$null=ConvertFrom-TGFNfsAccess 'User: rwx'}catch{$bad=$true}
if(!$bad){throw 'Incomplete NFS status accepted'}
$script:opens=0
# Live Windows probes are exercised in the guest suite.
function Get-TGFParityFeatureSummary {param($Key,$Option) "Simuliert $Key $Option"}
function Get-TGFFeatureImpactSnapshot {param($Ids) foreach($id in $Ids){[pscustomobject]@{Id=$id;Original='Disabled'}}}
function Resolve-TGFFeatureSelection {param([string[]]$Ids) return $Ids}
function Open-TGFSystemPanel {param($Id,[switch]$Confirmed) $script:opens++; return @{Success=$true;Message=$Id}}
& {
 function Test-Path {param($LiteralPath) if($LiteralPath -ne $script:TGFFeatureJournal){throw 'Unexpected file access'};return $false}
 function Get-TGFFeaturePreview {param($Ids) foreach($id in $Ids){[pscustomobject]@{Id=$id;State='Disabled';Ready=$true;Message='Simuliert WPFFeatureInstall · Simuliert WPFFeaturenfs'}}}
foreach($item in $items){
 $r=Invoke-TGFParityFeatures -Key $item.Key -Action Preview
 Assert-True ($r.Success -and -not $r.Changed -and $r.Message.Contains("Simuliert $($item.Key)")) "Preview failed: $($item.Key)"
 $r=Invoke-TGFParityFeatures -Key $item.Key -Action Apply
 Assert-True (-not $r.Success -and -not $r.Changed) "Confirmation bypass: $($item.Key)"
}
$nfs=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option Client -Action Preview
Assert-True ($nfs.CanApply -and !$nfs.HasBackup) 'Initial NFS state'
function Test-Path {param($LiteralPath) $true}
function Read-TGFFeatureSnapshot { [pscustomobject]@{Items=@([pscustomobject]@{Id='NFS-Administration';Original='Disabled'});CreatedAt='mock'} }
$nfs=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option Client -Action Preview
Assert-True (!$nfs.CanApply -and !$nfs.HasBackup) 'Different NFS scope'
 $feature=Invoke-TGFParityFeatures -Key WPFFeatureInstall -Option NetFx3 -Action Preview
 Assert-True ($feature.Success -and !$feature.CanApply -and !$feature.HasBackup) 'NFS journal did not block a foreign feature selection'
$nfs=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'Client und Verwaltung' -Action Preview
Assert-True (!$nfs.CanApply -and $nfs.HasBackup) 'Matching NFS scope'
 function Read-TGFFeatureSnapshot { [pscustomobject]@{OwnerKey='WPFFeatureInstall';OwnerOption='DirectPlay';Selection=@('LegacyComponents','DirectPlay');Items=@([pscustomobject]@{Id='DirectPlay';Original='Disabled'});CreatedAt='mock'} }
 $feature=Invoke-TGFParityFeatures -Key WPFFeatureInstall -Option DirectPlay -Action Preview
 Assert-True (!$feature.CanApply -and $feature.HasBackup) 'Owned feature journal not offered for undo'
 $feature=Invoke-TGFParityFeatures -Key WPFFeatureInstall -Option LegacyComponents -Action Preview
 Assert-True (!$feature.CanApply -and !$feature.HasBackup) 'Wrong option claimed feature journal'
$wrong=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Dateimodus 755 ohne Rechteausweitung' -Action Undo -Confirmed
Assert-True (!$wrong.Success -and !$wrong.Changed) 'NFS mode cannot undo feature selection'
}
Assert-True ($script:opens -eq 0) 'Preview or missing confirmation opened a panel'
function Start-TGFRegistryBackupTask {param([switch]$Confirmed) @{Success=$false;Started=$true;Pending=$true;Message='Abschluss noch nicht bestätigt'}}
$pending=Invoke-TGFParityFeatures -Key WPFFeatureRegBackup -Option 'Sicherung starten' -Action Apply -Confirmed
Assert-True (-not $pending.Success -and $pending.Changed -and $pending.Message -match 'nicht bestätigt') 'Started RegBack timeout misreported as no attempt or success'
$r=Invoke-TGFParityFeatures -Key WPFPanelMouse -Action Apply -Confirmed
Assert-True ($r.Success -and -not $r.Changed -and $script:opens -eq 1) 'Panel dispatch failed'
$r=Invoke-TGFParityFeatures -Key WPFPanelMouse -Action Undo -Confirmed
Assert-True (-not $r.Success -and $script:opens -eq 1) 'Panel undo should fail'
$r=Invoke-TGFParityFeatures -Key WPFPanelMouse -Action Apply -Option 'bad' -Confirmed
Assert-True (-not $r.Success -and $script:opens -eq 1) 'Invalid option should fail'
function Get-TGFFeaturePreview {param($Ids) foreach($id in $Ids){[pscustomobject]@{Id=$id;State='Disabled'}}}
function Invoke-TGFFeatureSelection {param($Ids,[switch]$Confirmed,$OwnerKey,$OwnerOption) $script:featureIds=@($Ids);$script:featureOwner=@($OwnerKey,$OwnerOption);return @{Success=$true;Message='OK';RestartNeeded=$false}}
$missing=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option Client -Action Apply -Confirmed
Assert-True (!$missing.Success -and !$script:featureOwner) 'No impact preview must prevent the change'
$r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option Client -Action Apply -Confirmed -PreviewToken (Get-TGFFeatureImpactToken -Rows @(Get-TGFFeatureImpactSnapshot @('ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure')))
Assert-True ($r.Success -and $r.Changed -and $script:featureIds.Count -eq 2 -and $script:featureOwner[0] -ceq 'WPFFeaturenfs' -and $script:featureOwner[1] -ceq 'Client') 'NFS selection failed'
& {
 function Read-TGFFeatureSnapshot {[pscustomobject]@{Items=@([pscustomobject]@{Id='ServicesForNFS-ClientOnly';Original='Disabled'})}}
 function Get-TGFFeaturePreview {param($Ids) [pscustomobject]@{Id='ServicesForNFS-ClientOnly';State='Enabled'}}
 function Undo-TGFFeatureSelection {param($NfsSelection,$ExpectedImpact,[switch]$Confirmed,[switch]$ApproveImplicit,$ExpectedImplicit)
  if(!$Confirmed -or !$ApproveImplicit -or $NfsSelection.Count -ne 2 -or $ExpectedImpact -cne ('A'*64) -or $ExpectedImplicit -cne ('B'*64)){throw 'Incomplete NFS authorization'}
  @{Success=$true;Message='OK'}
 }
 $legacy=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option Client -Action Undo -Confirmed -PreviewToken ('A'*64) -ImplicitApproval ('B'*64)
 Assert-True ($legacy.Success -and $legacy.Changed) "NFS undo confirmation missing $($legacy.Message)"
}
function Invoke-TGFWindowsRepairStep {param($Action) $script:repair=$Action;[pscustomobject]@{Completed=$false;Interpretation='Fehler';Output='';ErrorText='test'}}
$r=Invoke-TGFParityFeatures -Key WPFPanelDISM -Option CheckHealth -Action Apply -Confirmed
Assert-True (-not $r.Success -and $script:repair -eq 'CheckHealth') 'Repair failure hidden'
Write-Output 'ParityFeatures mocked tests passed: 28 keys, confirmation, dispatch, selection, failure.'
$script:Config=@{BackupPath=(Join-Path ([IO.Path]::GetTempPath()) ('tgf-parity-test-'+[guid]::NewGuid().ToString('N')))}
[void][IO.Directory]::CreateDirectory($script:Config.BackupPath)
try {
 function Invoke-TGFSerialized {param([scriptblock]$Body) & $Body}
 $script:bcd=[pscustomobject]@{Id='{00000000-0000-0000-0000-000000000001}';Exists=$true;Value=1}
 function Get-TGFParityBcdState {return $script:bcd.PSObject.Copy()}
 function Set-TGFParityBcdState {param($State) $script:bcd=[pscustomobject]@{Id=$State.Id;Exists=$State.Exists;Value=$State.Value}}
 $r=Invoke-TGFParityFeatures -Key WPFFeatureEnableLegacyRecovery -Action Apply -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $script:bcd.Value -eq 0) ('BCD apply: '+$r.Message)
 $script:bcd.Value=1
 $r=Invoke-TGFParityFeatures -Key WPFFeatureEnableLegacyRecovery -Action Undo -Confirmed
 Assert-True (-not $r.Success -and $script:bcd.Value -eq 1) 'BCD conflict not blocked'
 $script:bcd.Value=0
 $r=Invoke-TGFParityFeatures -Key WPFFeatureEnableLegacyRecovery -Action Undo -Confirmed
 Assert-True ($r.Success -and $script:bcd.Value -eq 1) ('BCD restore failed: '+$r.Message)
 Assert-True (-not (Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'TGF-PARITY-BCD.json'))) 'BCD snapshot not released'
 $r=Invoke-TGFParityFeatures -Key WPFFeatureEnableLegacyRecovery -Action Apply -Confirmed
 Assert-True ($r.Success -and $script:bcd.Value -eq 0) ('BCD repeat failed: '+$r.Message)
 $r=Invoke-TGFParityFeatures -Key WPFFeatureEnableLegacyRecovery -Action Undo -Confirmed
 Assert-True ($r.Success -and $script:bcd.Value -eq 1) ('BCD repeat restore failed: '+$r.Message)
 function Invoke-TGFParityNative {param($Executable,$Arguments) $script:lastExe=$Executable;[pscustomobject]@{ExitCode=0;Output='mock'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'Winsock zurücksetzen' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $script:lastExe -eq 'netsh.exe') ('Winsock dispatch failed: '+$r.Message+' exe='+$script:lastExe)
 function Get-WindowsCapability {param([switch]$Online,$Name,$ErrorAction) [pscustomobject]@{Name='OpenSSH.Server~~~~0.0.1.0';State=$(if($script:sshInstalled){'Installed'}else{'NotPresent'})}}
 function Add-WindowsCapability {param([switch]$Online,$Name,$ErrorAction) $script:sshInstalled=$true;[pscustomobject]@{RestartNeeded=$false}}
 function Get-NetFirewallRule {param($Name,$ErrorAction) [pscustomobject]@{Enabled='True'}}
 $script:sshInstalled=$false
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilSSHServer -Action Apply -Option 'Installieren' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $r.Message -match 'Firewallregel: True') ('SSH install failed: '+$r.Message)
 $script:profileFile=Join-Path $script:Config.BackupPath 'Microsoft.PowerShell_profile.ps1'
 $script:exeFile=Join-Path $script:Config.BackupPath 'TGF5.exe'
 [IO.File]::WriteAllText($script:profileFile,'# existing profile')
 [IO.File]::WriteAllText($script:exeFile,'simulated executable - never run')
 function Get-TGFParityProfilePaths {param($Option) [pscustomobject]@{Profile=$script:profileFile;Snapshot=(Join-Path $script:Config.BackupPath 'profile.json');Exe=$script:exeFile}}
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilInstallPSProfile -Action Apply -Option 'PowerShell 7' -Confirmed
 Assert-True ($r.Success -and $r.Changed) ('Profile install failed: '+$r.Message)
 $installed=[IO.File]::ReadAllText($script:profileFile)
 Assert-True ($installed.Contains('# existing profile') -and $installed.Contains('function global:Start-TGF5')) 'Existing profile or function absent'
 [IO.File]::AppendAllText($script:profileFile,'# other change')
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilInstallPSProfile -Action Undo -Option 'PowerShell 7' -Confirmed
 Assert-True (-not $r.Success) 'Profile conflict not blocked'
 [IO.File]::WriteAllText($script:profileFile,$installed)
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilUninstallPSProfile -Action Apply -Option 'PowerShell 7' -Confirmed
 Assert-True ($r.Success -and [IO.File]::ReadAllText($script:profileFile) -ceq '# existing profile') ('Profile restore failed: '+$r.Message)
 Assert-True (-not (Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'profile.json'))) 'Profile snapshot not released'
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilInstallPSProfile -Action Apply -Option 'PowerShell 7' -Confirmed
 Assert-True ($r.Success) ('Profile repeat failed: '+$r.Message)
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilInstallPSProfile -Action Undo -Option 'PowerShell 7' -Confirmed
 Assert-True ($r.Success -and [IO.File]::ReadAllText($script:profileFile) -ceq '# existing profile') ('Profile repeat restore failed: '+$r.Message)
 Remove-Item -LiteralPath $script:profileFile -Force
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilInstallPSProfile -Action Apply -Option 'PowerShell 7' -Confirmed
 Assert-True ($r.Success) ('New profile creation failed: '+$r.Message)
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilInstallPSProfile -Action Undo -Option 'PowerShell 7' -Confirmed
 Assert-True ($r.Success -and -not (Test-Path -LiteralPath $script:profileFile)) ('New profile cleanup failed: '+$r.Message)
 function Get-CimInstance {param($ClassName,$ErrorAction) [pscustomobject]@{PartOfDomain=$false}}
 $script:timeStatus='Stopped'
 function Get-Service {param($Name,$ErrorAction) [pscustomobject]@{Name=$Name;Status=$(if($Name -eq 'W32Time'){$script:timeStatus}else{'Running'})}}
 function Start-Service {param($Name,$ErrorAction) if($Name -eq 'W32Time'){$script:timeStatus='Running'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Apply -Option 'Status' -Confirmed
 Assert-True ($r.Success -and -not $r.Changed -and $r.Message -match 'Gestoppt') 'Stopped time service status missing'
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Apply -Option 'Zeitdienst starten'
 Assert-True (-not $r.Success -and $script:timeStatus -eq 'Stopped') 'Time service started without confirmation'
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Apply -Option 'Zeitdienst starten' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $script:timeStatus -eq 'Running') ('Time service start failed: '+$r.Message)
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Apply -Option 'Zeitdienst starten' -Confirmed
 Assert-True ($r.Success -and -not $r.Changed) 'Running time service start should be a no-op'
 function Test-Path {param($LiteralPath,$PathType,$ErrorAction) if($LiteralPath -eq 'HKLM:\SOFTWARE\Policies\Microsoft\W32Time'){return $false};Microsoft.PowerShell.Management\Test-Path @PSBoundParameters}
 function Test-TGFRegistryPlan {param($Plan) return [bool]$script:ntpRestored}
 function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo,[switch]$KeepSnapshot) $script:ntpCall=[pscustomobject]@{Id=$Id;Undo=[bool]$Undo;Count=$Plan.Count};if($Undo){$script:ntpRestored=$true}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Apply -Option 'NTP-Pool konfigurieren' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $script:ntpCall.Count -eq 2 -and $script:lastExe -eq 'w32tm.exe') ('NTP apply failed: '+$r.Message)
 $snapshotPath=Join-Path $script:Config.BackupPath 'TGF-PARITY-NTP.clixml'
 @([pscustomobject]@{Path='HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters';Name='NtpServer';Exists=$true;Kind='String';Value='old'},[pscustomobject]@{Path='HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\Parameters';Name='Type';Exists=$true;Kind='String';Value='old'}) | Export-Clixml -LiteralPath $snapshotPath
 $script:refreshExit=1
 function Invoke-TGFParityNative {param($Executable,$Arguments) $script:lastExe=$Executable;[pscustomobject]@{ExitCode=$script:refreshExit;Output='mock'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Undo -Confirmed
 Assert-True (-not $r.Success -and $script:ntpCall.Undo -and (Test-Path -LiteralPath $snapshotPath)) 'NTP failed refresh must keep snapshot'
 $script:refreshExit=0
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Undo -Confirmed
 Assert-True ($r.Success -and $script:ntpCall.Undo -and -not (Test-Path -LiteralPath $snapshotPath)) ('NTP undo retry failed: '+$r.Message)
 function Get-CimInstance {param($ClassName,$ErrorAction) [pscustomobject]@{PartOfDomain=$true}}
 $script:ntpCall=$null
 $r=Invoke-TGFParityFeatures -Key WPFFixesNTPPool -Action Apply -Option 'NTP-Pool konfigurieren' -Confirmed
 Assert-True (-not $r.Success -and $null -eq $script:ntpCall) 'Domain time policy bypassed'
 function Restart-Service {param($Name,$ErrorAction) if($Name -eq 'bits'){throw 'mock failure'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Dienste neu starten' -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and $r.Message -match 'wuauserv') 'Partial service failure hidden'
 function Add-WindowsCapability {param([switch]$Online,$Name,$ErrorAction) throw 'mock partial failure'}
 $script:sshInstalled=$false
 $r=Invoke-TGFParityFeatures -Key WPFWinUtilSSHServer -Action Apply -Option 'Installieren' -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and $r.Message -match 'teilweise') 'SSH partial failure hidden'
 $script:serviceState=@{bits='Running';wuauserv='Running'}
 $script:cryptDependencies=@()
 function Get-Service {param($Name,$ErrorAction) [pscustomobject]@{Name=$Name;Status=$script:serviceState[$Name];DependentServices=$(if($Name -eq 'cryptsvc'){$script:cryptDependencies}else{@()})}}
 function Stop-Service {param($Name,$ErrorAction) $script:serviceState[$Name]='Stopped'}
 function Start-Service {param($Name,$ErrorAction) $script:serviceState[$Name]='Running'}
 function Move-TGFParityUpdateDownload {return 'C:\mock\Download.TGF5.mock'}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Download-Cache zurücksetzen' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $r.Message -match 'Download.TGF5.mock' -and $script:serviceState.bits -eq 'Running' -and $script:serviceState.wuauserv -eq 'Running') ('Cache reset failed: '+$r.Message)
 $script:serviceState=@{bits='Stopped';wuauserv='Running'}
 function Move-TGFParityUpdateDownload {throw 'mock move error'}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Download-Cache zurücksetzen' -Confirmed
 Assert-True (-not $r.Success -and $script:serviceState.bits -eq 'Stopped' -and $script:serviceState.wuauserv -eq 'Running') ('Cache failure did not restore service states: '+$r.Message)
 $script:serviceState=@{bits='Stopped';wuauserv='Running'}
 function Move-TGFParityUpdateDownload {$script:serviceState.bits='Running';return 'C:\mock\retained'}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Download-Cache zurücksetzen' -Confirmed
 Assert-True (-not $r.Success -and $r.Message -match 'bits' -and $script:serviceState.bits -eq 'Running') 'External service state change was not reported or was overwritten'
 function Get-NfsClientConfiguration {param($ErrorAction) [pscustomobject]@{ServiceState='Running';Authentication='Krb5'}}
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Konfiguration anzeigen' -Action Apply -Confirmed
 Assert-True ($r.Success -and -not $r.Changed -and $r.Message -match 'Krb5') ('NFS diagnostics failed: '+$r.Message)
 $script:nfsMode='700';$script:nfsWrites=0
 function Get-NfsClientConfiguration {param($ErrorAction) [pscustomobject]@{DefaultAccessMode=$script:nfsMode}}
 function Set-NfsClientConfiguration {param($DefaultAccessMode,[switch]$Confirm,$ErrorAction) $script:nfsWrites++;$script:nfsMode=[string]$DefaultAccessMode}
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Dateimodus 755 ohne Rechteausweitung' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $script:nfsWrites -eq 0 -and $script:nfsMode -eq '700') 'NFS permissions unexpectedly broadened'
 $script:nfsMode='777'
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Dateimodus 755 ohne Rechteausweitung' -Action Apply -Confirmed
 Assert-True ($r.Success -and $script:nfsWrites -eq 1 -and $script:nfsMode -eq '755') ('NFS restriction failed: '+$r.Message)
 $originalSystemRoot=$env:SystemRoot
 $originalLocalAppData=$env:LOCALAPPDATA
 try {
  $env:SystemRoot=Join-Path $script:Config.BackupPath 'mock-windows'
  $env:LOCALAPPDATA=Join-Path $script:Config.BackupPath 'mock-localappdata'
  [void][IO.Directory]::CreateDirectory((Join-Path $env:SystemRoot 'SoftwareDistribution\DataStore'))
  [void][IO.Directory]::CreateDirectory((Join-Path $env:SystemRoot 'System32\catroot2'))
  $datastore=Move-TGFParityUpdateComponent -Kind DataStore
  $catroot=Move-TGFParityUpdateComponent -Kind Catroot2
  Assert-True ((Test-Path -LiteralPath $datastore) -and (Test-Path -LiteralPath $catroot)) 'Simulated retained update folders missing'
  function Invoke-TGFParityIpResetNative {param($ResetLog) $script:ipCalled=($ResetLog -match 'netsh-[a-f0-9]{32}\.txt$');[IO.File]::WriteAllText($ResetLog,'Reset completed.');[pscustomobject]@{ExitCode=0;Output='Simulated reset output'}}
  $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'TCP/IP zurücksetzen' -Confirmed
  Assert-True ($r.Success -and $r.Changed -and $script:ipCalled -and $r.Message -match 'Simulated reset output') ('TCP/IP dispatch failed: '+$r.Message)
  function Invoke-TGFParityIpResetNative {param($ResetLog) [IO.File]::WriteAllText($ResetLog,'Reset failed. Access is denied.');[pscustomobject]@{ExitCode=0;Output='Reset completed.'}}
  $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'TCP/IP zurücksetzen' -Confirmed
  Assert-True (-not $r.Success -and $r.Message -match 'Zugriff verweigert') 'Native log failure hidden by zero exit code'
  function Invoke-TGFParityIpResetNative {param($ResetLog) [pscustomobject]@{ExitCode=0;Output='Reset completed.'}}
  $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'TCP/IP zurücksetzen' -Confirmed
  Assert-True (-not $r.Success -and $r.Message -match 'Protokoll fehlt') 'Missing native log accepted'
  function Invoke-TGFParityIpResetNative {[pscustomobject]@{ExitCode=0;Output='Reset failed. Access is denied.'}}
  $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'TCP/IP zurücksetzen' -Confirmed
  Assert-True (-not $r.Success -and $r.Changed) 'TCP/IP log failure hidden by zero exit code'
  function Invoke-TGFParityIpResetNative {[pscustomobject]@{ExitCode=1;Output='Resetting , failed. Access is denied.'}}
  $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'TCP/IP zurücksetzen' -Confirmed
  Assert-True (-not $r.Success -and $r.Changed -and $r.Message -match 'Zugriff verweigert' -and $r.Message -match 'unvollständig' -and $r.Message -match 'Exitcode 1') 'TCP/IP denied error was not explained'
 } finally {$env:SystemRoot=$originalSystemRoot;$env:LOCALAPPDATA=$originalLocalAppData}
 function Move-TGFParityUpdateComponent {param($Kind) $script:movedKind=$Kind;return 'C:\mock\retained'}
 $script:serviceState=@{bits='Running';wuauserv='Running';cryptsvc='Running'}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Signaturcache zurücksetzen' -Confirmed
 Assert-True ($r.Success -and $script:movedKind -eq 'Catroot2' -and $script:serviceState.cryptsvc -eq 'Running') ('Catroot2 dispatch failed: '+$r.Message)
 $script:movedKind=$null
 $script:cryptDependencies=@([pscustomobject]@{Name='AppIDSvc';Status='Running'},[pscustomobject]@{Name='applockerfltr';Status='Running'})
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Signaturcache zurücksetzen' -Confirmed
 Assert-True (-not $r.Success -and -not $r.Changed -and $r.Message -match 'AppIDSvc' -and $null -eq $script:movedKind -and $script:serviceState.bits -eq 'Running') 'Active cryptsvc dependency was not blocked before service changes'
 $script:cryptDependencies=@()
 $script:mockJobs=@([pscustomobject]@{JobId='A'},[pscustomobject]@{JobId='B'})
 function Get-BitsTransfer {param($ErrorAction) return $script:mockJobs}
 function Remove-BitsTransfer {param($BitsJob,[switch]$Confirm,$ErrorAction) $script:mockJobs=@($script:mockJobs | Where-Object JobId -ne $BitsJob.JobId)}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Eigene BITS-Aufträge abbrechen' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $script:mockJobs.Count -eq 0) ('BITS removal failed: '+$r.Message)
 $script:wsusEmpty=$false;$script:wsusUndo=$false;$script:managed=$false
 function Get-CimInstance {param($ClassName,$ErrorAction) [pscustomobject]@{PartOfDomain=$script:managed}}
 function Test-Path {param($LiteralPath,$PathType,$ErrorAction) if($LiteralPath -like 'HKLM:*'){return [bool]$script:policyPresent};Microsoft.PowerShell.Management\Test-Path @PSBoundParameters}
 function Test-TGFRegistryPlan {param($Plan) return $script:wsusEmpty}
 function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo,[switch]$KeepSnapshot) $script:wsusUndo=[bool]$Undo;$script:wsusEmpty=(-not $Undo)}
 $script:originalRegistryContent=${function:Test-TGFParityRegistryKeyHasContent}
 function Test-TGFParityRegistryKeyHasContent {param($Path) return [bool]$script:policyPresent}
 $script:managed=$true
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'WSUS-Clientkennungen zurücksetzen' -Confirmed
 Assert-True (-not $r.Success -and -not $script:wsusEmpty) 'Domain WSUS identity guard failed'
 $script:managed=$false;$script:policyPresent=$true
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'WSUS-Clientkennungen zurücksetzen' -Confirmed
 Assert-True (-not $r.Success -and -not $script:wsusEmpty) 'Managed policy guard failed'
 $script:policyPresent=$false
 $script:managed=$false
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'WSUS-Clientkennungen zurücksetzen' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $script:wsusEmpty) ('WSUS reset failed: '+$r.Message)
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Undo -Option 'WSUS-Clientkennungen zurücksetzen' -Confirmed
 Assert-True ($r.Success -and $script:wsusUndo -and -not $script:wsusEmpty) ('WSUS undo failed: '+$r.Message)
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Undo -Option 'Dienste neu starten' -Confirmed
 Assert-True (-not $r.Success) 'Unsupported update undo should fail'
 $script:combinedSteps=@()
 function Invoke-TGFParityNative {param($Executable,$Arguments) $script:combinedSteps+=@('winsock');[pscustomobject]@{ExitCode=0;Output='mock'}}
 function Invoke-TGFParityIpReset {$script:combinedSteps+=@('ip');[pscustomobject]@{Success=$true;Changed=$true;Message='mock ip'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'Winsock und TCP/IP zurücksetzen' -Confirmed
 Assert-True ($r.Success -and ($script:combinedSteps -join ',') -ceq 'winsock,ip') ('Combined network repair failed: '+$r.Message)
 function Invoke-TGFParityNative {param($Executable,$Arguments) [pscustomobject]@{ExitCode=1;Output='mock failure'}}
 $script:combinedSteps=@()
 $r=Invoke-TGFParityFeatures -Key WPFFixesNetwork -Action Apply -Option 'Winsock und TCP/IP zurücksetzen' -Confirmed
 Assert-True (-not $r.Success -and $script:combinedSteps.Count -eq 0) 'TCP/IP should not run after winsock failure'
 $script:serviceState['NfsRdr']='Running'
 $script:nfsIdle=$true
 function Test-TGFParityNfsIdle {$script:nfsIdle}
 $script:nfsState='Running';$script:nfsDeps=@();$script:nfsStopCount=0;$script:nfsFailStop=$false
 function Get-Service {param($Name,$ErrorAction) if($Name -eq 'NfsClnt'){return [pscustomobject]@{Name=$Name;Status=$script:nfsState;CanStop=$true;DependentServices=$script:nfsDeps}};return [pscustomobject]@{Name=$Name;Status=$script:serviceState[$Name];CanStop=$true;DependentServices=@()}}
 function Stop-Service {param($Name,$ErrorAction) if($Name -eq 'NfsClnt'){$script:nfsStopCount++;$script:nfsState='Stopped';if($script:nfsFailStop){throw 'mock stop failure'}}else{$script:serviceState[$Name]='Stopped'}}
 function Start-Service {param($Name,$ErrorAction) if($Name -eq 'NfsClnt'){$script:nfsState='Running'}else{$script:serviceState[$Name]='Running'}}
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Clientdienst neu starten' -Action Apply
 Assert-True (-not $r.Success -and $script:nfsStopCount -eq 0) 'NFS service restart bypassed confirmation'
 $script:nfsState='Stopped'
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Clientdienst neu starten' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and -not $r.Changed -and $script:nfsStopCount -eq 0) 'Stopped NFS service should not be started by restart option'
 $script:nfsState='Running'
 $script:nfsDeps=@([pscustomobject]@{Name='Dependent';Status='Running'})
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Clientdienst neu starten' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and -not $r.Changed -and $script:nfsStopCount -eq 0) 'NFS dependency did not block restart'
 $script:nfsDeps=@()
 $script:nfsIdle=$false
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Clientdienst neu starten' -Action Apply -Confirmed
 Assert-True (!$r.Success -and !$r.Changed -and $script:nfsStopCount -eq 0) 'Mounted share not protected'
 $script:nfsIdle=$true
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Clientdienst neu starten' -Action Apply -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $script:nfsState -eq 'Running' -and $script:nfsStopCount -eq 1) ('NFS restart failed: '+$r.Message)
 $script:nfsFailStop=$true
 $r=Invoke-TGFParityFeatures -Key WPFFeaturenfs -Option 'NFS-Clientdienst neu starten' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and $script:nfsState -eq 'Running') 'NFS stop failure did not restore running service'
 $oldCache=${function:Invoke-TGFParityUpdateCacheReset};$oldScan=${function:Invoke-TGFParityUpdateScan}
 $oldStartMode=${function:Get-TGFParityUpdateServiceStartMode}
 $script:updateModes=@{bits='Manual';wuauserv='Manual'}
 function Get-TGFParityUpdateServiceStartMode {param($Name) $script:updateModes[$Name]}
 $script:updateStarts=@()
 function Start-Service {param($Name,$ErrorAction) $script:updateStarts+=@($Name);if($Name -eq 'bits'){throw 'BITS must not be started explicitly'};$script:serviceState[$Name]='Running'}
 $script:serviceState=@{bits='Running';wuauserv='Running'};$script:repairSteps=@();$script:cacheOk=$true;$script:scanOk=$true
 function Invoke-TGFParityUpdateCacheReset {param($Kind) $script:repairSteps+=@('cache');if($script:stopAfterCache){$script:serviceState.bits='Stopped'};[pscustomobject]@{Success=$script:cacheOk;Changed=$true;Message='mock retained cache'}}
 function Invoke-TGFParityUpdateScan {$script:repairSteps+=@('scan');if($script:stopAfterScan){$script:serviceState.bits='Stopped'};[pscustomobject]@{Success=$script:scanOk;Changed=$false;Message='mock scan'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True ($r.Success -and $r.Changed -and ($script:repairSteps -join ',') -ceq 'cache,scan' -and $r.Message -match 'retained cache') ('Update repair sequence failed: '+$r.Message)
 $script:repairSteps=@();$script:cacheOk=$false
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and ($script:repairSteps -join ',') -ceq 'cache') 'Scan ran after unsuccessful cache repair'
 $script:repairSteps=@();$script:cacheOk=$true;$script:scanOk=$false
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and $r.Message -match 'retained cache') 'Scan failure hid retained cache'
 $script:repairSteps=@();$script:scanOk=$true;$script:stopAfterScan=$true
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and $r.Message -match 'Dienststatus abweichend') 'Update repair hid service drift after scan'
 $script:stopAfterScan=$false;$script:serviceState.bits='Running'
 $script:repairSteps=@();$script:scanOk=$true;$script:stopAfterCache=$true
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and ($script:repairSteps -join ',') -ceq 'cache') 'Scan ran despite service stopping after cache reset'
 $script:stopAfterCache=$false
 $script:repairSteps=@();$script:serviceState.bits='Stopped'
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True ($r.Success -and $r.Changed -and ($script:repairSteps -join ',') -ceq 'cache,scan' -and $script:serviceState.bits -eq 'Stopped' -and $script:serviceState.wuauserv -eq 'Running' -and 'bits' -notin $script:updateStarts) ('Stopped BITS was started unnecessarily: '+$r.Message)
 $script:repairSteps=@();$script:serviceState=@{bits='Stopped';wuauserv='Stopped'};$script:scanOk=$false
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and $script:serviceState.bits -eq 'Stopped' -and $script:serviceState.wuauserv -eq 'Stopped' -and $r.Message -match 'mock scan') 'Scan failure did not restore stopped services'
 $script:repairSteps=@();$script:scanOk=$true;$script:updateModes.bits='Disabled'
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and -not $r.Changed -and $script:repairSteps.Count -eq 0 -and $script:serviceState.bits -eq 'Stopped') 'Disabled service was not rejected before mutation'
 $script:updateModes.bits='Manual';$script:serviceState.bits='StartPending';$script:repairSteps=@()
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and -not $r.Changed -and $script:repairSteps.Count -eq 0) 'Pending service was not rejected'
 $script:serviceState=@{bits='Stopped';wuauserv='Stopped'};$script:repairSteps=@()
 function Start-Service {param($Name,$ErrorAction) if($Name -eq 'wuauserv'){throw 'mock start failure'};$script:serviceState[$Name]='Running'}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $r.Changed -and $script:serviceState.bits -eq 'Stopped' -and $script:serviceState.wuauserv -eq 'Stopped' -and ($script:repairSteps -join ',') -ceq 'cache') 'Partial start failure did not restore services'
 function Start-Service {param($Name,$ErrorAction) $script:updateStarts+=@($Name);if($Name -eq 'bits'){throw 'BITS must not be started explicitly'};$script:serviceState[$Name]='Running'}
 $script:serviceState=@{bits='Stopped';wuauserv='Running'};$script:repairSteps=@()
 function Invoke-TGFParityUpdateScan {$script:repairSteps+=@('scan');$script:updateModes.bits='Disabled';[pscustomobject]@{Success=$true;Changed=$false;Message='mock scan'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True (-not $r.Success -and $script:serviceState.bits -eq 'Stopped' -and $r.Message -match 'Dienststatus abweichend' -and $script:updateModes.bits -eq 'Disabled') 'External disabled mode overwritten or hidden'
 $script:updateModes.bits='Manual'
 $script:serviceState=@{bits='Stopped';wuauserv='Running'};$script:repairSteps=@();$script:updateStarts=@()
 function Invoke-TGFParityUpdateScan {$script:repairSteps+=@('scan');$script:serviceState.bits='Running';$script:updateModes.bits='Auto';[pscustomobject]@{Success=$true;Changed=$true;Message='mock scan'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Option 'Download-Cache reparieren und Updates suchen' -Action Apply -Confirmed
 Assert-True ($r.Success -and ($script:repairSteps -join ',') -ceq 'cache,scan' -and 'bits' -notin $script:updateStarts -and $script:serviceState.bits -eq 'Running' -and $script:updateModes.bits -eq 'Auto' -and $r.Message -match 'Windows oder eine andere Aktion' -and $r.Message -match 'TGF setzt ihn nicht zurück') ('Windows-managed BITS transition mishandled: '+$r.Message)
 Set-Item -Path Function:\Invoke-TGFParityUpdateCacheReset -Value $oldCache
 Set-Item -Path Function:\Invoke-TGFParityUpdateScan -Value $oldScan
 Set-Item -Path Function:\Get-TGFParityUpdateServiceStartMode -Value $oldStartMode
 $script:fakeSearcher=[pscustomobject]@{}
 $script:fakeSearcher|Add-Member -MemberType ScriptMethod -Name Search -Value {param($Criteria) [pscustomobject]@{ResultCode=2;Updates=@('A','B')}}
 $script:fakeSession=[pscustomobject]@{}
 $script:fakeSession|Add-Member -MemberType ScriptMethod -Name CreateUpdateSearcher -Value {return $script:fakeSearcher}
 function New-Object {param($ComObject,$ErrorAction) if($ComObject -eq 'Microsoft.Update.Session'){return $script:fakeSession};throw 'Unexpected object creation'}
 $script:realOnlineProcess=${function:Invoke-TGFParityOnlineScanProcess}
 $script:mockOnlineChild=[pscustomobject]@{TimedOut=$false;ExitCode=0;Output='{"Kind":"result","ResultCode":2,"Count":2,"Warnings":[]}';ErrorText=''}
 function Invoke-TGFParityOnlineScanProcess {param($TimeoutSeconds) return $script:mockOnlineChild}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Suche starten' -Confirmed
 Assert-True ($r.Success -and $r.Message -match '2') ('Mock WUA search failed: '+$r.Message)
 $script:mockOnlineChild=[pscustomobject]@{TimedOut=$false;ExitCode=0;Output='{"Kind":"error","Codes": ["0x8024402C"],"Detail":"Mock offline"}';ErrorText=''}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Suche starten' -Confirmed
 Assert-True (-not $r.Success -and $r.Message -match '0x8024402C' -and $r.Message -match 'Proxy') ('Offline WUA error was not explained: '+$r.Message)
 $script:mockOnlineChild=[pscustomobject]@{TimedOut=$true;ExitCode=$null;Output='';ErrorText=''}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Suche starten' -Confirmed
 Assert-True (-not $r.Success -and $r.Message -match '90 Sekunden' -and $r.Message -match 'Hintergrund') 'Online timeout was not reported honestly'
 $script:mockOnlineChild=[pscustomobject]@{TimedOut=$false;ExitCode=0;Output='{"Kind":"result","ResultCode":3,"Count":1,"Warnings":[{"HResult":"0x80240001","Message":"mock warning"}]}';ErrorText=''}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Suche starten' -Confirmed
 Assert-True (-not $r.Success -and $r.Message -match '0x80240001' -and $r.Message -match 'Treffer 1') 'Partial online result was hidden'
 $script:fakeSearcher|Add-Member -Force -MemberType ScriptMethod -Name GetTotalHistoryCount -Value {return 2}
 $script:fakeSearcher|Add-Member -Force -MemberType ScriptMethod -Name QueryHistory -Value {param($Start,$Count) return @([pscustomobject]@{Date=[datetime]'2026-01-02';ResultCode=4;HResult=-2145107924;Title='Mock Update A'},[pscustomobject]@{Date=[datetime]'2026-01-01';ResultCode=2;HResult=0;Title='Mock Update B'})}
 $script:fakeSystemInfo=[pscustomobject]@{RebootRequired=$true}
 function New-Object {param($ComObject,$ErrorAction) if($ComObject -eq 'Microsoft.Update.Session'){return $script:fakeSession};if($ComObject -eq 'Microsoft.Update.SystemInfo'){return $script:fakeSystemInfo};throw 'Unexpected object creation'}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Verlauf prüfen' -Confirmed
 Assert-True ($r.Success -and -not $r.Changed -and $r.Message -match 'Mock Update A' -and $r.Message -match '0x8024402C') ('Update history failed: '+$r.Message)
 $script:fakeSearcher|Add-Member -Force -MemberType ScriptMethod -Name GetTotalHistoryCount -Value {return 0}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Verlauf prüfen' -Confirmed
 Assert-True ($r.Success -and $r.Message -match 'keinen Verlauf') 'Empty update history failed'
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Neustartstatus prüfen' -Confirmed
 Assert-True ($r.Success -and -not $r.Changed -and $r.Message -match 'ausstehenden Neustart') 'Pending reboot state failed'
 $script:fakeSystemInfo.RebootRequired=$false
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Neustartstatus prüfen' -Confirmed
 Assert-True ($r.Success -and $r.Message -match 'Andere Komponenten') 'Clear reboot state was overstated'
 $script:proxyCalls=@()
 function Invoke-TGFParityNative {param($Executable,$Arguments) $script:proxyCalls+=@(($Arguments -join ' '));if($Arguments[-1] -eq 'advproxy'){return [pscustomobject]@{ExitCode=1;Output='unsupported'}};return [pscustomobject]@{ExitCode=0;Output='mock direct access'}}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'WinHTTP-Proxy anzeigen'
 Assert-True (-not $r.Success -and $script:proxyCalls.Count -eq 0) 'Proxy diagnostic ran without confirmation'
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'WinHTTP-Proxy anzeigen' -Confirmed
 Assert-True ($r.Success -and -not $r.Changed -and $r.Message -match 'einfache Proxyeinstellung' -and ($script:proxyCalls -join ',') -ceq 'winhttp show advproxy,winhttp show proxy') ('WinHTTP fallback failed: '+$r.Message)
 function Test-Path {param($LiteralPath,$PathType,$ErrorAction) if($LiteralPath -like '*.dll'){return ($LiteralPath -like '*wuapi.dll' -or $LiteralPath -like '*mshtml.dll')};if($LiteralPath -eq 'HKLM:\SOFTWARE\Policies\Microsoft\W32Time'){return $false};Microsoft.PowerShell.Management\Test-Path @PSBoundParameters}
 function Test-TGFParityNoLink {param($Path)}
 function Get-AuthenticodeSignature {param($LiteralPath,$ErrorAction) [pscustomobject]@{Status='Valid';SignerCertificate=[pscustomobject]@{Subject='CN=Microsoft Windows, O=Microsoft Corporation, C=US'}}}
 function Test-TGFParityDllExport {param($Path) return ([bool]$script:exportPresent -and $Path -notlike '*mshtml.dll')}
 $script:exportPresent=$true
 function Test-TGFParityWuApiReady {return $script:healthyApi}
 $script:healthyApi=$true
 function Invoke-TGFParityRegisterDll {param($Path) if($script:healthyApi){throw 'Working COM registration must be left intact'};return $script:registerExit}
 $working=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Komponenten registrieren' -Confirmed
 Assert-True ($working.Success -and !$working.Changed -and $working.Message -match 'bereits registriert') 'Preflight must distinguish a healthy Update API from a failed registration'
 $script:healthyApi=$false
 $script:registerExit=0
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Komponenten registrieren' -Confirmed
 Assert-True ($r.Success -and $r.Changed -and $r.Message -match '1 erfolgreich' -and $r.Message -match 'mshtml.dll') ('Mock DLL registration failed: '+$r.Message)
 $comProbe=Test-TGFParityWuApiCom
 Assert-True ($comProbe -match 'Suchobjekt lassen sich erstellen' -and $comProbe -match 'nicht durchgeführt') 'Mock WUA-COM diagnostic failed'
 $script:registerExit=5
 $script:wuComChecks=0
 function Test-TGFParityWuApiCom {$script:wuComChecks++;return 'Mock WUA-COM verfügbar'}
 $r=Invoke-TGFParityFeatures -Key WPFFixesUpdate -Action Apply -Option 'Update-Komponenten registrieren' -Confirmed
 Assert-True (-not $r.Success -and $r.Message -match 'wuapi.dll' -and $r.Message -match 'Exitcode 5' -and $r.Message -match 'Mock WUA-COM verfügbar' -and $r.Message -match 'bleibt als fehlgeschlagen' -and $script:wuComChecks -eq 1) 'Failed DLL registration or COM diagnostic hidden'
 $script:registryValues=@();$script:registrySubkeys=@()
 $script:fakeRegistryKey=[pscustomobject]@{}
 $script:fakeRegistryKey|Add-Member -MemberType ScriptMethod -Name GetValueNames -Value {return $script:registryValues}
 $script:fakeRegistryKey|Add-Member -MemberType ScriptMethod -Name GetSubKeyNames -Value {return $script:registrySubkeys}
 $script:fakeRegistryKey|Add-Member -MemberType ScriptMethod -Name GetValue -Value {param($Name) return $script:defaultValue}
 function Test-Path {param($LiteralPath,$PathType,$ErrorAction) return $true}
 function Get-Item {param($LiteralPath,$Force,$ErrorAction) return $script:fakeRegistryKey}
 Assert-True (-not (& $script:originalRegistryContent -Path 'HKLM:\mock')) 'Empty registry key should not be treated as managed'
 $script:registryValues=@('');$script:defaultValue=''
 Assert-True (-not (& $script:originalRegistryContent -Path 'HKLM:\mock')) 'Empty unnamed default should not block'
 $script:defaultValue='configured'
 Assert-True (& $script:originalRegistryContent -Path 'HKLM:\mock') 'Nonempty unnamed default must block'
 $script:registryValues=@('PolicyValue')
 Assert-True (& $script:originalRegistryContent -Path 'HKLM:\mock') 'Nonempty registry policy must be blocked'
 $script:registryValues=@();$script:registrySubkeys=@('Managed')
 Assert-True (& $script:originalRegistryContent -Path 'HKLM:\mock') 'MDM subkey must be blocked'
 $script:procFinishes=$true;$script:procKilled=$false
 $script:fakeStream=[pscustomobject]@{}
 $script:fakeStream|Add-Member -MemberType ScriptMethod -Name ReadToEndAsync -Value {$task=[System.Threading.Tasks.TaskCompletionSource[string]]::new();$task.SetResult('{"Kind":"result","ResultCode":2,"Count":2,"Warnings":[]}');return $task.Task}
 $script:fakeProc=[pscustomobject]@{StartInfo=$null;StandardOutput=$script:fakeStream;StandardError=$script:fakeStream;ExitCode=0}
 $script:fakeProc|Add-Member -MemberType ScriptMethod -Name Start -Value {return $true}
 $script:fakeProc|Add-Member -MemberType ScriptMethod -Name WaitForExit -Value {param($Milliseconds) if($Milliseconds -eq 1000){return $script:procFinishes};return $true}
 $script:fakeProc|Add-Member -MemberType ScriptMethod -Name Kill -Value {$script:procKilled=$true}
 $script:fakeProc|Add-Member -MemberType ScriptMethod -Name Dispose -Value {}
 function New-TGFParityOnlineProcess {return $script:fakeProc}
 $worker=& $script:realOnlineProcess -TimeoutSeconds 1
 Assert-True (-not $worker.TimedOut -and $worker.Output -match '"Kind":"result"') 'Bounded worker normal result failed'
 $script:procFinishes=$false
 $worker=& $script:realOnlineProcess -TimeoutSeconds 1
 Assert-True ($worker.TimedOut -and $script:procKilled) 'Bounded worker timeout did not kill its own child'
 $encoded=([string]$script:fakeProc.StartInfo.Arguments -split ' -EncodedCommand ',2)[1]
 $childText=[Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($encoded))
 $script:fakeSearcher|Add-Member -Force -MemberType NoteProperty -Name Online -Value $false
 $script:fakeSearcher|Add-Member -Force -MemberType ScriptMethod -Name Search -Value {param($Criteria) [pscustomobject]@{ResultCode=2;Updates=@('A');Warnings=@()}}
 $childResult=(& ([scriptblock]::Create($childText)))|ConvertFrom-Json
 Assert-True ($childResult.Kind -eq 'result' -and $childResult.ResultCode -eq 2 -and $childResult.Count -eq 1 -and $script:fakeSearcher.Online) 'Fixed online child payload did not perform mocked WUA search'
 $script:fakeSearcher|Add-Member -Force -MemberType ScriptMethod -Name Search -Value {param($Criteria) throw [Runtime.InteropServices.COMException]::new('Mock offline',-2145107924)}
 $childResult=(& ([scriptblock]::Create($childText)))|ConvertFrom-Json
 Assert-True ($childResult.Kind -eq 'error' -and '0x8024402C' -in $childResult.Codes) 'Fixed online child payload lost HRESULT'
 Write-Output 'Additional mocked BCD, profile, NTP, update, Winsock and SSH tests passed.'
} finally {
 $owned=[IO.Path]::GetFullPath($script:Config.BackupPath)
 if($owned.StartsWith([IO.Path]::GetFullPath([IO.Path]::GetTempPath()),[StringComparison]::OrdinalIgnoreCase) -and (Split-Path $owned -Leaf) -match '^tgf-parity-test-[0-9a-f]{32}$') {Remove-Item -LiteralPath $owned -Recurse -Force -ErrorAction Stop}
}
