#Requires -Version 5.1
# No process, service, network or host writes. Mock only.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\WindowsRepair.ps1')
& {
 $script:msixRoot=Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WindowsApps\Microsoft.PowerShell_7.7.1.0_x64__8wekyb3d8bbwe'
 $script:pkg=[pscustomobject]@{Name='Microsoft.PowerShell';PublisherId='8wekyb3d8bbwe';SignatureKind='Store';Status='Ok';IsFramework=$false;IsResourcePackage=$false;InstallLocation=$script:msixRoot}
 function Get-AppxPackage {param($Name,$ErrorAction) $script:pkg}
 function Test-Path {param($LiteralPath,$PathType) $false}
 function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction) [pscustomobject]@{Attributes=if($script:linked){[IO.FileAttributes]::ReparsePoint}else{[IO.FileAttributes]::Normal};PSIsContainer=$false;VersionInfo=[pscustomobject]@{ProductName='PowerShell';ProductMajorPart=7}}}
 function Get-AuthenticodeSignature {param($LiteralPath,$ErrorAction) [pscustomobject]@{Status=if($script:badSig){'NotSigned'}else{'Valid'};SignerCertificate=[pscustomobject]@{Subject='CN=Microsoft, O=Microsoft Corporation, C=US'}}}
 if((Get-TGFRepairPowerShell7) -cne (Join-Path $script:msixRoot 'pwsh.exe')){throw 'Registered MSIX was not recognized'}
 $script:badSig=$true;$failed=$false;try{Get-TGFRepairPowerShell7}catch{$failed=$true};if(!$failed){throw 'Unsigned executable accepted'};$script:badSig=$false
 $script:linked=$true;if(Get-TGFRepairRegisteredPowerShell7){throw 'Reparse package accepted'};$script:linked=$false
 $script:pkg.PublisherId='attacker';if(Get-TGFRepairRegisteredPowerShell7){throw 'Wrong publisher accepted'};$script:pkg.PublisherId='8wekyb3d8bbwe'
 $script:pkg.InstallLocation='C:\fixture\fake';if(Get-TGFRepairRegisteredPowerShell7){throw 'Unprotected package path accepted'}
}
$expected=[ordered]@{
 CheckHealth=@('dism.exe','/Online /Cleanup-Image /CheckHealth',$false)
 ScanHealth=@('dism.exe','/Online /Cleanup-Image /ScanHealth',$false)
 RestoreHealth=@('dism.exe','/Online /Cleanup-Image /RestoreHealth',$true)
 VerifyOnly=@('sfc.exe','/verifyonly',$false)
 ScanNow=@('sfc.exe','/scannow',$true)
 TimeStatus=@('w32tm.exe','/query /status',$false)
 TimeResync=@('w32tm.exe','/resync',$true)
 WingetStatus=@('pwsh7','',$false)
 WingetRepair=@('pwsh7','',$true)
}
if($script:WindowsRepairActions.Count -ne $expected.Count){throw 'Incorrect allowlist size'}
foreach($id in $expected.Keys){
 $entry=$script:WindowsRepairActions[$id];$spec=$expected[$id]
 if(-not $entry -or $entry.Exe -cne $spec[0] -or $entry.Arguments -cne $spec[1] -or $entry.Repair -ne $spec[2]){throw "Incorrect allowed action $id"}
}
$r=Get-TGFWindowsRepairResult -Action VerifyOnly -ExitCode 0 -Output 'fixture' -ErrorText ''
if(-not $r.Completed -or $r.Interpretation -notmatch 'Bericht' -or $r.Interpretation -match 'gesund|repariert|keine Fehler'){throw 'Zero exit code misrepresented'}
$r=Get-TGFWindowsRepairResult -Action ScanNow -ExitCode 87 -Output '' -ErrorText 'failure'
if($r.Completed -or $r.ExitCode -ne 87 -or $r.Interpretation -notmatch '87'){throw 'Non-zero exit lost'}
function Test-TGFRepairAdmin {$true}
& {
 function Get-Module {param([switch]$ListAvailable,$Name) return @()}
 function Get-Command {param($Name,$Module,$ErrorAction) @{Parameters=@{RegisterByFamilyName=1;MainPackage=1}}}
 function Add-AppxPackage {param([switch]$RegisterByFamilyName,$MainPackage,$ErrorAction) if(!$RegisterByFamilyName -or $MainPackage -cne 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe'){throw 'Unexpected registration'};$script:registered=$true}
 function Get-AppxPackage {param($Name,$ErrorAction) @{PackageFamilyName='Microsoft.DesktopAppInstaller_8wekyb3d8bbwe';PublisherId=$script:publisher;Status='Ok';SignatureKind='Store';Version='1.30.320.0';InstallLocation='C:\TGFMock'}}
 function Test-Path {param($LiteralPath,$PathType) $LiteralPath -eq 'C:\TGFMock\winget.exe'}
 $script:publisher='8wekyb3d8bbwe';$script:registered=$false
 $r=Invoke-TGFWindowsRepairStep -Action WingetRepair
 if(!$r.Completed -or !$script:registered -or $r.Output -notmatch '1.30.320.0'){throw 'Registration fallback failed'}
 $script:publisher='other'
 $refused=$false;try{$null=Invoke-TGFWindowsRepairStep -Action WingetRepair}catch{$refused=$true}
 if(!$refused){throw 'Wrong App Installer identity accepted'}
}
$script:calls=@()
function Invoke-TGFWindowsRepairStep {param($Action)
 $script:calls+= $Action
 if($Action -eq 'ScanHealth'){return Get-TGFWindowsRepairResult -Action $Action -ExitCode 5 -Output '' -ErrorText 'fixture'}
 return Get-TGFWindowsRepairResult -Action $Action -ExitCode 0 -Output 'fixture' -ErrorText ''
}
$sync=@{CancelRequested=$false}
$r=Invoke-TGFWindowsRepairSeries -Actions @('CheckHealth','ScanHealth','ScanNow') -Sync $sync
if($r.Results.Count -ne 2 -or ($script:calls -join ',') -ne 'CheckHealth,ScanHealth' -or $r.Message -notmatch 'Fehler'){throw 'Should stop after failure'}
$script:calls=@();$sync.CancelRequested=$true
$r=Invoke-TGFWindowsRepairSeries -Actions @('CheckHealth') -Sync $sync
if(-not $r.Cancelled -or $r.Results.Count -ne 0 -or $script:calls.Count){throw 'Cancelled action executed'}
$reject=$false
try {Invoke-TGFWindowsRepairSeries -Actions @('CheckHealth','CheckHealth') -Sync @{}}catch{$reject=$true}
if(-not $reject){throw 'Duplicate action accepted'}
$reject=$false
try {Invoke-TGFWindowsRepairSeries -Actions @('DeleteEverything') -Sync @{}}catch{$reject=$true}
if(-not $reject){throw 'Unknown action accepted'}
$script:calls=@();$sync=@{CancelRequested=$false}
$r=Invoke-TGFWindowsRepairSeries -Actions @('TimeResync') -Sync $sync
if(($script:calls -join ',') -ne 'TimeResync,TimeStatus' -or $r.Results.Count -ne 2){throw 'Time resync did not read back status'}
if($script:WindowsRepairActions.TimeResync.Arguments -ne '/resync' -or $script:WindowsRepairActions.TimeStatus.Arguments -ne '/query /status'){throw 'Time source changed'}
if($script:TGFWinGetRepairScript -notmatch 'Repair-WinGetPackageManager' -or $script:TGFWinGetRepairScript -match 'Install-Module|Invoke-WebRequest|Invoke-Expression| -Force'){throw 'WinGet repair boundary failed'}
$script:opened=@()
function Start-Process {param($FilePath,$ErrorAction) $script:opened+=$FilePath}
$rejected=$false;try {Open-TGFRepairPage -Page WingetStore}catch{$rejected=$true}
if(-not $rejected -or $script:opened.Count){throw 'Page opened without explicit action'}
function Get-TGFRepairBuild {22000}
$null=Open-TGFRepairPage -Page WingetStore -Confirmed
$null=Open-TGFRepairPage -Page NetworkReset -Confirmed
if($script:opened[0] -cne 'ms-windows-store://pdp/?productid=9NBLGGH4NNS1' -or $script:opened[1] -cne 'ms-settings:network-advancedsettings'){throw 'Page target changed'}
function Get-TGFRepairBuild {17763}
$null=Open-TGFRepairPage -Page NetworkReset -Confirmed
if($script:opened[2] -cne 'ms-settings:network-status'){throw 'Windows 10 page target changed'}
. (Join-Path $root 'gui\WindowsRepairView.ps1')
if(-not (Show-TGFWindowsRepair -SelfTest).Success){throw 'WPF failed'}
$source=Get-Content (Join-Path $root 'gui\MainWindow.ps1') -Raw
$begin=$source.IndexOf('    # Both legacy shortcuts')
$end=$source.IndexOf("    if ("+'$controls['+"'BtnDiskCleanup'"+'])',$begin)
if($begin -lt 0 -or $end -lt 0){throw 'Legacy shortcut boundaries missing'}
$area=$source.Substring($begin,$end-$begin)
if($area -notmatch 'BtnSFCRepair' -or $area -notmatch 'BtnResetWU' -or $area -notmatch 'Show-TGFWindowsRepair' -or $area -match 'Stop-Service|Remove-Item|Start-Service|RestoreHealth|scannow'){throw 'Legacy shortcut is unsafe'}
'PASS exit-code presentation, failure stop, cancellation, command allowlist, legacy handlers and WPF'
