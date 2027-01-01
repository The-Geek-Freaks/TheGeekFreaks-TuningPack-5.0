#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ParitySoftware.ps1')
if(@(Get-TGFParitySoftware).Count -ne 5){throw 'Aktionen fehlen'}
$script:calls=0;$script:packages=@([pscustomobject]@{Name='Microsoft.Copilot';PackageFullName='Copilot_1';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';Dependencies=@()})
function Get-AppxPackage {param($Name,$PackageTypeFilter,[switch]$AllUsers,$ErrorAction) if($Name){@($script:packages|Where-Object Name -eq $Name)}else{$script:packages}}
try { Test-TGFParityWinGetPackage ([pscustomobject]@{SignatureKind='None';Status='Ok';InstallLocation='C:\fixture'}) ; throw 'Unsicheres Paket akzeptiert' } catch { if($_.Exception.Message -eq 'Unsicheres Paket akzeptiert'){throw} }
try { Test-TGFParityWinGetPackage ([pscustomobject]@{SignatureKind='Store';Status='Modified';InstallLocation='C:\fixture'}) ; throw 'Beschädigtes Paket akzeptiert' } catch { if($_.Exception.Message -eq 'Beschädigtes Paket akzeptiert'){throw} }
function Remove-AppxPackage {param($Package,[switch]$AllUsers,$ErrorAction) $script:calls++;$script:packages=@()}
function Start-Process {param($FilePath,$ArgumentList,[switch]$PassThru,[switch]$Wait,$ErrorAction) $script:calls++;$p=[pscustomobject]@{ExitCode=0};$p|Add-Member ScriptMethod Dispose {};return $p}
function Test-TGFParitySignature {param($Path,$Publisher,$Product) if($Path -match 'unsigned'){throw 'Ungültige Signatur'};'C:\mock.exe'}
function Get-CimInstance {param($ClassName,$Filter,$ErrorAction) @()}
function Get-Command {param($Name,$CommandType,$ErrorAction) [pscustomobject]@{Source='C:\mock.exe'}}
function Get-TGFParitySoftwareEntries {param($Product) }
function Get-TGFParityOfficialDownload {'C:\mock.exe'}
function Get-TGFParityWinGet {'C:\mock-winget.exe'}
function Get-TGFParityAIPolicyEnvironment {[pscustomobject]@{Build=26100;Revision=4349;Edition='Professional'}}
function Get-TGFParityPolicyEnvironment {$true}
function Get-AppxProvisionedPackage {param([switch]$Online,$ErrorAction) $script:provisioned}
function Remove-AppxProvisionedPackage {param([switch]$Online,$PackageName,$ErrorAction) $script:calls++;$script:provisioned=@()}
function Read-TGFRegistryValue {param($Target) @{Exists=$false}}
function Assert-TGFWriteAccess {}
function Test-Path {param($LiteralPath) $false}
function New-Item {param($ItemType,$Path,[switch]$Force,$ErrorAction)}
function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo) $script:calls++}
function Invoke-TGFSerialized {param([scriptblock]$Operation) & $Operation}
function Invoke-TGFRegistryChangeCore {param($Id,$Plan,[switch]$Undo) $script:calls++}
function Get-TGFParityRecallState {$script:recall}
function Get-TGFParityFabricState {$script:fabric}
function Save-TGFParityAIBackup {param($Option,$Original) $script:aiBackup=@{Option=$Option;Original=$Original}}
function Read-TGFParityAIBackup {param($Option) $script:aiBackup}
function Remove-TGFParityAIBackup {param($Option) $script:aiBackup=$null}
function Disable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:recall='Disabled'}
function Enable-WindowsOptionalFeature {param([switch]$Online,$FeatureName,[switch]$NoRestart,$ErrorAction) $script:recall='Enabled'}
function Set-Service {param($Name,$StartupType,$ErrorAction) $script:fabric=if($StartupType -eq 'Automatic'){'Auto'}else{$StartupType}}
$script:Config=@{BackupPath='C:\fixture'}
$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.Copilot';PackageName='Microsoft.Copilot_1.2.3.4_neutral__8wekyb3d8bbwe'})
$before=$script:calls
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option 'copilot-provisioned' -Action Preview).CanApply -or $script:calls -ne $before){throw 'Bereitstellungsvorschau verändert Zustand'}
if((Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option 'copilot-provisioned' -Action Apply).Success){throw 'Bestätigung ausgelassen'}
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option 'copilot-provisioned' -Action Apply -Confirmed).Success -or $script:provisioned.Count){throw 'Bereitstellung nicht überprüft'}
$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.Copilot';PackageName='Microsoft.Copilot_1.2.3.4_neutral__malicious'})
if((Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option 'copilot-provisioned' -Action Preview).Success){throw 'Fremdpaket akzeptiert'}
$script:calls=0
$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview
if(-not $p.Success -or $p.Changed -or $script:calls){throw 'Vorschau verändert Zustand'}
$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply
if($p.Success -or $script:calls){throw 'Fehlende Bestätigung akzeptiert'}
$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Confirmed
if(-not $p.Success -or -not $p.Changed -or $script:calls -ne 1){throw 'Copilot-Rücklesen fehlgeschlagen'}
if((Invoke-TGFParitySoftware -Key WPFTweaksRemoveEdge -Action Apply -Confirmed).Changed){throw 'Öffnen als Änderung dargestellt'}
$script:edgeCalls=0
function Get-TGFParitySoftwareEntries {param($Product) $script:edgeCalls++;if($script:edgeCalls -eq 1){[pscustomobject]@{NoRemove=0;DisplayVersion='137.0.3296.68'}}}
$edge=Invoke-TGFParitySoftware -Key WPFTweaksRemoveEdge -Action Apply -Confirmed
if(-not $edge.Success -or -not $edge.Changed -or $script:edgeCalls -ne 2){throw 'Edge-Inventar nicht erneut gelesen'}
$before=$script:calls
if(-not (Invoke-TGFParitySoftware -Key WPFOOSUbutton -Action Preview -Option download).Success -or $script:calls -ne $before){throw 'Downloadvorschau mutiert'}
if(-not (Invoke-TGFParitySoftware -Key WPFOOSUbutton -Action Apply -Option download -Confirmed).Success -or $script:calls -ne ($before+1)){throw 'Herstellerdownload nicht gestartet'}
$before=$script:calls
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option notepad).Success -or $script:calls -ne $before){throw 'Editor-Vorschau fehlerhaft'}
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Option notepad -Confirmed).Success -or $script:calls -ne ($before+1)){throw 'Editor-Regel fehlerhaft'}
& {
 $script:npState=@{Exists=$true;Kind='DWord';Value=0};$script:npBackup=$false;$script:npWrites=0
 function Read-TGFRegistryValue {param($Target) $script:npState.Clone()}
 function Test-Path {param($LiteralPath) $script:npBackup}
 function Invoke-TGFRegistryChangeCore {param($Id,$Plan,[switch]$Undo)
  if($Undo){if(!$script:npBackup -or $script:npState.Value -ne 1){throw 'External conflict'};$script:npState=@{Exists=$false};$script:npBackup=$false}
  else{if($script:npBackup -or $script:npState.Exists){throw 'Existing value'};$script:npState=@{Exists=$true;Kind='DWord';Value=1};$script:npBackup=$true}
  $script:npWrites++
 }
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option notepad
 if(!$p.Success -or $p.CanApply -or $p.HasBackup){throw 'Existing Notepad policy not blocked'}
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Option notepad -Confirmed
 if($p.Success -or $script:npWrites -or $script:npState.Value -ne 0){throw 'Existing Notepad policy overwritten'}
 $script:npState=@{Exists=$false}
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Option notepad -Confirmed
 if(!$p.Success -or !$script:npBackup -or $script:npWrites -ne 1){throw 'Notepad apply failed'}
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option notepad
 if(!$p.HasBackup -or $p.CanApply){throw 'Notepad backup not visible'}
 $script:npState.Value=9
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Undo -Option notepad -Confirmed
 if($p.Success -or !$script:npBackup -or $script:npState.Value -ne 9){throw 'Notepad foreign change overwritten'}
 $script:npState.Value=1
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Undo -Option notepad -Confirmed
 if(!$p.Success -or $script:npBackup -or $script:npState.Exists){throw 'Notepad undo failed'}
}
& {
 $script:widgetReceipt=$false
 $script:originMatches=$true
 function Test-Path {param($LiteralPath,$PathType) $script:widgetReceipt}
 function Test-TGFRegistryPlan {param($Plan) $script:originMatches}
 function Invoke-TGFRegistryChangeCore {
  param($Id,$Plan,[switch]$Undo,$ExpectedBefore)
  if($Undo){$script:widgetReceipt=$false;return}
  if(!$ExpectedBefore){throw 'Missing expected widget state'}
  $script:widgetReceipt=$true
  throw [ComponentModel.Win32Exception]::new(5)
 }
 $blocked=Invoke-TGFParitySoftware -Key WPFTweaksWidget -Option policy -Action Apply -Confirmed
 if($blocked.Success -or $blocked.Changed -or !$blocked.Protected -or $script:widgetReceipt){throw ('Incorrect protected widget result '+$blocked.Message)}
 $script:originMatches=$false
 $blocked=Invoke-TGFParitySoftware -Key WPFTweaksWidget -Option policy -Action Apply -Confirmed
 if($blocked.Success -or $blocked.Protected -or !$script:widgetReceipt){throw 'Dropped a widget receipt after an intervening change'}
}
foreach($key in 'WPFTweaksWidget','WPFTweaksRemoveOneDrive'){
 $before=$script:calls
 if(-not (Invoke-TGFParitySoftware -Key $key -Option policy -Action Preview).Success -or $script:calls -ne $before){throw 'Richtlinienvorschau mutierte'}
 if(-not (Invoke-TGFParitySoftware -Key $key -Option policy -Action Apply -Confirmed).Success -or $script:calls -ne ($before+1)){throw 'Richtlinie nicht angewendet'}
 if(-not (Invoke-TGFParitySoftware -Key $key -Option policy -Action Undo -Confirmed).Success -or $script:calls -ne ($before+2)){throw 'Richtlinie nicht zurückgenommen'}
}
foreach($option in 'paint-cocreator','paint-fill','paint-image'){
 $before=$script:calls
 if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option $option).Success -or $script:calls -ne $before){throw 'Paint-Vorschau fehlerhaft'}
 if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Option $option -Confirmed).Success -or $script:calls -ne ($before+1)){throw 'Paint-Regel nicht gesetzt'}
 if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Undo -Option $option -Confirmed).Success -or $script:calls -ne ($before+2)){throw 'Paint-Rücknahme fehlgeschlagen'}
}
$script:recall='Enabled';$script:aiBackup=$null
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Option recall -Confirmed).Success -or $script:recall -ne 'Disabled'){throw 'Recall-Änderung fehlgeschlagen'}
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Undo -Option recall -Confirmed).Success -or $script:recall -ne 'Enabled' -or $script:aiBackup){throw 'Recall-Rücknahme fehlgeschlagen'}
$script:fabric='Auto';$script:aiBackup=$null
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Option fabric -Confirmed).Success -or $script:fabric -ne 'Disabled'){throw 'Dienständerung fehlgeschlagen'}
$script:fabric='Manual'
if((Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Undo -Option fabric -Confirmed).Success -or -not $script:aiBackup){throw 'Fremder Starttyp überschrieben'}
$script:fabric='Disabled'
if(-not (Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Undo -Option fabric -Confirmed).Success -or $script:fabric -ne 'Auto'){throw 'Dienst-Rücknahme fehlgeschlagen'}
& {
 function Test-Path {param($LiteralPath,$PathType) [bool]$script:aiBackup}
 $script:fabric='Auto';$script:aiBackup=$null
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option fabric
 if(!$p.Success -or !$p.CanApply -or $p.HasBackup){throw 'Initial KI service preview wrong'}
 $script:aiBackup=@{Option='fabric';Original='Auto'};$script:fabric='Disabled'
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option fabric
 if(!$p.Success -or $p.CanApply -or !$p.HasBackup){throw 'KI service backup not shown'}
 $script:fabric='Manual'
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option fabric
 if(!$p.Success -or $p.HasBackup -or $p.CanApply -or $p.Message -notmatch 'extern geändert'){throw 'KI service conflict not shown'}
 $script:aiBackup=$null
}
$before=$script:calls
if((Invoke-TGFParitySoftware -Key WPFOOSUbutton -Action Apply -Option 'unsigned.exe' -Confirmed).Success -or $script:calls -ne $before){throw 'Fremde Datei gestartet'}
if((Invoke-TGFParitySoftware -Key WPFTweaksWidget -Action Undo -Confirmed).Success){throw 'Rücknahme behauptet'}
$script:packages=@([pscustomobject]@{Name='MicrosoftWindows.Client.WebExperience';PackageFullName='Widget_1';PublisherId='other';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';Dependencies=@()})
if((Invoke-TGFParitySoftware -Key WPFTweaksWidget -Action Apply -Confirmed).Success){throw 'Fremder Publisher akzeptiert'}
'PASS Paketidentität, Bestätigung, Mockentfernung, Signatur und ehrliche Ergebnisse'

$script:stillInstalled=$false
function Get-TGFParityInstalledSoftware {param($Product) $script:stillInstalled}
$partial=Get-TGFParityRemovalResult -Product OneDrive -ExitCode -2147219813
if($partial.Success -or !$partial.Changed -or $partial.Message -notmatch 'nicht mehr registriert' -or $partial.Message -notmatch '-2147219813'){throw 'Observed partial uninstall lost'}
$script:stillInstalled=$true
if((Get-TGFParityRemovalResult -Product Edge -ExitCode 0).Success){throw 'Vendor exit alone did not prove removal'}
'PASS removal inventory checked even on nonzero installer exit'

$script:packages=@([pscustomobject]@{Name='MicrosoftWindows.Client.WebExperience';PackageFullName='Widget_1';PublisherId='cw5n1h2txyewy';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';Dependencies=@()})
$p=Invoke-TGFParitySoftware -Key WPFTweaksWidget -Option allusers -Action Preview
if(!$p.Success -or !$p.CanApply -or $p.Changed){throw 'Windows Web Experience publisher not recognized'}
$script:packages[0].NonRemovable=$true
if((Invoke-TGFParitySoftware -Key WPFTweaksWidget -Option allusers -Action Preview).Success){throw 'Protected package accepted'}
'PASS platform-specific publisher, affected audience and nonremovable guard'

$script:stillInstalled=$false
function Get-CimInstance {param($ClassName,$Filter,$ErrorAction) [pscustomobject]@{Name='msedge.exe'}}
$r=Get-TGFParityRemovalResult -Product Edge -ExitCode 0
if($r.Success -or !$r.Changed){throw 'Running processes ignored'}
$script:stillInstalled=$true
$script:registration=[pscustomobject]@{PSPath='Microsoft.PowerShell.Core\Registry::HKEY_CURRENT_USER\Software\Test';NoRemove=1;DisplayName='Microsoft Edge';Publisher='Microsoft Corporation';DisplayVersion='137.0.3296.68';UninstallString=''}
function Get-TGFParitySoftwareEntries {param($Product) $script:registration}
$before=$script:calls
foreach($o in 'WinGet','Registrierte Deinstallation'){
 $p=Invoke-TGFParitySoftware -Key WPFTweaksRemoveEdge -Action Preview -Option $o
 if(!$p.Success -or $p.CanApply -or $p.Message -notmatch 'NoRemove'){throw 'NoRemove not visible'}
 if((Invoke-TGFParitySoftware -Key WPFTweaksRemoveEdge -Action Apply -Option $o -Confirmed).Success -or $script:calls -ne $before){throw 'NoRemove ignored'}
}
$single=$script:registration
$script:registration=@($single,$single)
if((Invoke-TGFParitySoftware -Key WPFTweaksRemoveEdge -Action Apply -Option WinGet -Confirmed).Success -or $script:calls -ne $before){throw 'Ambiguous Edge registration ignored'}
$script:registration=$single
$script:registration.NoRemove=0
$script:registration.PSPath='Microsoft.PowerShell.Core\Registry::HKEY_LOCAL_MACHINE\Software\Test'

$base=[Environment]::GetFolderPath('ProgramFilesX86')
if(!$base){$base=[Environment]::GetFolderPath('ProgramFiles')}
$script:registration.UninstallString='"'+$base+'\Microsoft\Edge\Application\137.0.3296.68\Installer\setup.exe" --uninstall --msedge --system-level --verbose-logging'
$setup=Get-TGFParityEdgeUninstaller $script:registration
if($setup.Exe -ne 'C:\mock.exe' -or $setup.Arguments -ne '--uninstall --msedge --system-level --verbose-logging'){throw 'Fixed installer mismatch'}
$script:registration.UninstallString+=' --extra'
if((Invoke-TGFParitySoftware -Key WPFTweaksRemoveEdge -Action Apply -Option 'Registrierte Deinstallation' -Confirmed).Success -or $script:calls -ne $before){throw 'Unexpected installer arguments executed'}
'PASS Edge signed installer selection, NoRemove, running process and argument checks'

$script:stillInstalled=$false
$script:browserActive=$false
$script:browserExists=$false
function Get-CimInstance {param($ClassName,$Filter,$ErrorAction) if($script:browserActive){[pscustomobject]@{Name='msedge.exe'}}}
function Test-Path {param($LiteralPath,$ErrorAction) if($LiteralPath -notlike '*\Microsoft\Edge\Application\msedge.exe'){throw 'Unexpected file probe'};$script:browserExists}
$r=Get-TGFParityRemovalResult -Product Edge -ExitCode 19 -RegisteredEdgeSetup
if(!$r.Success -or !$r.Changed -or $r.Message -notmatch '19'){throw 'Edge installer status not recognized'}
if((Get-TGFParityRemovalResult -Product Edge -ExitCode 19).Success){throw 'WinGet inherited direct installer code'}
if((Get-TGFParityRemovalResult -Product OneDrive -ExitCode 19 -RegisteredEdgeSetup).Success){throw 'OneDrive inherited Edge code'}
foreach($block in 'stillInstalled','browserActive','browserExists'){
 Set-Variable -Scope Script -Name $block -Value $true
 if((Get-TGFParityRemovalResult -Product Edge -ExitCode 19 -RegisteredEdgeSetup).Success){throw "Missing readback: $block"}
 Set-Variable -Scope Script -Name $block -Value $false
}
if((Get-TGFParityRemovalResult -Product Edge -ExitCode 20 -RegisteredEdgeSetup).Success){throw 'Installer failure ignored'}
'PASS direct Edge code 19 with inventory, process and browser path readback'

& {
 $script:installCalls=0;$script:registered=$false;$script:lastArgs=@()
 function Get-TGFParityInstalledSoftware {param($Product) $script:registered}
 function Get-CimInstance {param($ClassName,$Filter,$ErrorAction) @()}
 function Get-TGFParityWinGet {'C:\mock-winget.exe'}
 function Start-Process {param($FilePath,$ArgumentList,[switch]$PassThru,[switch]$Wait,$ErrorAction)
  $script:installCalls++;$script:lastArgs=$ArgumentList;$script:registered=$true
  $p=[pscustomobject]@{ExitCode=0};$p|Add-Member ScriptMethod Dispose {};return $p
 }
 foreach($product in @(@('WPFTweaksRemoveEdge','Microsoft.Edge'),@('WPFTweaksRemoveOneDrive','Microsoft.OneDrive'))){
  $script:registered=$false;$before=$script:installCalls
  $preview=Invoke-TGFParitySoftware -Key $product[0] -Option reinstall -Action Preview
  if(-not $preview.Success -or $script:installCalls -ne $before){throw 'Installationsvorschau mutierte'}
  if((Invoke-TGFParitySoftware -Key $product[0] -Option reinstall -Action Apply).Success){throw 'Bestätigung ausgelassen'}
  $actual=Invoke-TGFParitySoftware -Key $product[0] -Option reinstall -Action Apply -Confirmed
  if(-not $actual.Success -or -not $actual.Changed -or $script:lastArgs[2] -cne $product[1] -or $script:lastArgs -contains '--accept-package-agreements'){throw 'Falsche Installation oder Rücklesung'}
  $again=Invoke-TGFParitySoftware -Key $product[0] -Option reinstall -Action Apply -Confirmed
  if(-not $again.Success -or $again.Changed -or $script:installCalls -ne ($before+1)){throw 'Vorhandene Registrierung nicht respektiert'}
 }
}
& {
 & {
 $script:oneType=96
 function Get-ItemProperty {param($LiteralPath,$ErrorAction) [pscustomobject]@{Type=$script:oneType;Start=2;DelayedAutoStart=1;ImagePath=((Join-Path ([Environment]::SystemDirectory) 'svchost.exe')+' -k UnistackSvcGroup')}}
 if((Get-TGFParityOneSyncTemplate) -ne 2){throw 'Windows 11 OneSync template not recognized'}
 $script:oneType=224
 $blocked=$false;try{Get-TGFParityOneSyncTemplate}catch{$blocked=$true}
 if(!$blocked){throw 'Instance confused with service template'}
}
$script:template=3;$script:savedTemplate=$null;$script:templateWrites=0
 function Get-TGFParityOneSyncTemplate {$script:template}
 function Test-Path {param($LiteralPath) $false}
 function New-Item {param($ItemType,$Path,[switch]$Force,$ErrorAction)}
 function Assert-TGFWriteAccess {}
 function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo)
  if($Id -ne 'TGF-WINUTIL-ONESYNC-TEMPLATE' -or $Plan[0].Path -ne 'HKLM:\SYSTEM\CurrentControlSet\Services\OneSyncSvc'){throw 'Falsches Ziel'}
  if($Undo){if($script:template -ne 4){throw 'Konflikt'};$script:template=$script:savedTemplate;$script:savedTemplate=$null}else{$script:savedTemplate=$script:template;$script:template=4}
  $script:templateWrites++
 }
 $before=$script:templateWrites
 if(-not (Invoke-TGFParitySoftware -Key WPFTweaksRemoveOneDrive -Option onesync -Action Preview).CanApply -or $script:templateWrites -ne $before){throw 'Vorlagenvorschau mutierte'}
 if(-not (Invoke-TGFParitySoftware -Key WPFTweaksRemoveOneDrive -Option onesync -Action Apply -Confirmed).Success -or $script:template -ne 4){throw 'Vorlagenänderung fehlgeschlagen'}
 $script:template=2
 if((Invoke-TGFParitySoftware -Key WPFTweaksRemoveOneDrive -Option onesync -Action Undo -Confirmed).Success -or $script:template -ne 2){throw 'Fremder Startwert überschrieben'}
 $script:template=4
 if(-not (Invoke-TGFParitySoftware -Key WPFTweaksRemoveOneDrive -Option onesync -Action Undo -Confirmed).Success -or $script:template -ne 3){throw 'Vorlagenrücknahme fehlgeschlagen'}
}
'PASS feste Wiederinstallation und konfliktgeschützte Dienstvorlage mit Mocks'

# Guest63: Microsoft Edge may be registered through Windows Installer.
function Get-TGFParityEdgeBrowserVersion {param($Path) '159.0.4402.70'}
function Get-TGFParityEdgeMsiInfo {param($ProductCode) [pscustomobject]@{Name='Microsoft Edge';Publisher='Microsoft Corporation';Version='159.0.4402.70'}}
function Test-TGFParitySignature {param($Path,$Publisher,$Product) return $Path}
$code='{7310277B-2DEA-3F7C-A70E-987D7DB48873}'
$msi=[pscustomobject]@{PSPath='Microsoft.PowerShell.Core\Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\'+$code;PSChildName=$code;DisplayName='Microsoft Edge';Publisher='Microsoft Corporation';NoRemove=0;DisplayVersion='159.0.4402.70';WindowsInstaller=1;UninstallString=('MsiExec.exe /X'+$code)}
$cmd=Get-TGFParityEdgeUninstaller $msi
if($cmd.Kind -cne 'MSI' -or $cmd.Arguments -cne ('/X'+$code+' /norestart') -or $cmd.Exe -notlike '*\msiexec.exe'){throw 'Known MSI identity rejected'}
$msi.UninstallString+=' /quiet';try{$null=Get-TGFParityEdgeUninstaller $msi;throw 'Unvalidated MSI arguments accepted'}catch{if($_.Exception.Message -eq 'Unvalidated MSI arguments accepted'){throw}}
$msi.UninstallString=('MsiExec.exe /X'+$code);$msi.NoRemove=1;try{$null=Get-TGFParityEdgeUninstaller $msi;throw 'NoRemove bypassed'}catch{if($_.Exception.Message -eq 'NoRemove bypassed'){throw}}
$script:registration=$null;$script:running=$false;$script:browserExists=$false
if(!(Get-TGFParityRemovalResult -Product Edge -ExitCode 0 -RegisteredEdgeMsi).Success){throw 'MSI success readback rejected'}
$script:browserExists=$true;if((Get-TGFParityRemovalResult -Product Edge -ExitCode 0 -RegisteredEdgeMsi).Success){throw 'MSI browser still exists'}
$script:browserExists=$false;$hex=Get-TGFParityRemovalResult -Product Edge -ExitCode ([int]-1978335184)
if($hex.Success -or !$hex.Changed -or $hex.Message -notmatch '0x8A150030'){throw 'WinGet failure or hex status misreported'}
'PASS guest63 exact MSI, protection guards, readback and WinGet error distinction'

$script:packages=@([pscustomobject]@{Name='MicrosoftWindows.Client.CoreAI';PackageFullName='MicrosoftWindows.Client.CoreAI_1.0.0.0_x64__cw5n1h2txyewy';PublisherId='cw5n1h2txyewy';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$true;SignatureKind='System';Dependencies=@()})
$before=$script:calls;$ai=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option coreai
if(!$ai.Success -or $ai.CanApply -or $ai.Changed -or $script:calls -ne $before -or $ai.Message -notmatch 'systemgeschützt' -or $ai.Message -notmatch 'nur Paint'){throw 'CoreAI protection or alternative incorrectly reported'}
$blocked=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Apply -Option coreai -Confirmed
if($blocked.Success -or $blocked.Changed -or $script:calls -ne $before){throw 'Protected CoreAI mutation was not blocked'}
$script:packages=@([pscustomobject]@{Name='MicrosoftWindows.Client.CoreAI';PackageFullName='untrusted';PublisherId='bad';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';Dependencies=@()})
$bad=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option coreai
if($bad.Success -or $bad.CanApply -or $script:calls -ne $before){throw 'Untrusted CoreAI identity accepted'}
$script:packages=@()
$absent=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Action Preview -Option coreai
if(!$absent.Success -or $absent.CanApply -or $absent.Message -notmatch 'kein CoreAI-Paket'){throw 'Missing CoreAI state misreported'}
'PASS CoreAI system protection is explained and preserved'

& {
 $script:edgePolicyExists=$false;$script:edgeUserPolicy=$false;$script:edgeSnapshot=$false;$script:edgePolicyWrites=0;$script:edgeVersion='132.0.0.0';$script:edgeManaged=$false
 function Get-TGFParityPolicyEnvironment {param($MinimumBuild) if($script:edgeManaged){throw 'Managed'};$true}
 function Get-TGFParitySoftwareEntries {param($Product) [pscustomobject]@{DisplayVersion=$script:edgeVersion}}
 function Test-Path {param($LiteralPath) $script:edgeSnapshot}
 function Read-TGFRegistryValue {param($Target) @{Exists=if($Target.Path -like 'HKCU:*'){$script:edgeUserPolicy}else{$script:edgePolicyExists};Kind='DWord';Value=1}}
 function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo)
  if($Id -cne 'TGF-WINUTIL-EDGE-LOCAL-AI' -or $Plan.Count -ne 1 -or $Plan[0].Name -cne 'GenAILocalFoundationalModelSettings' -or $Plan[0].Value -ne 1){throw 'Wrong Edge policy'}
  $script:edgePolicyWrites++;$script:edgePolicyExists=!$Undo;$script:edgeSnapshot=!$Undo
 }
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Preview
 if(!$p.Success -or !$p.CanApply -or $p.Message -notmatch 'gelöscht' -or $p.Message -notmatch 'CoreAI' -or $script:edgePolicyWrites){throw 'Edge preview missing scope or deletion warning'}
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Apply
 if($p.Success -or $script:edgePolicyWrites){throw 'Edge confirmation bypassed'}
 $script:edgeUserPolicy=$true;$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Apply -Confirmed
 if($p.Success -or $script:edgePolicyWrites){throw 'User policy overwritten'}
 $script:edgeUserPolicy=$false;$script:edgePolicyExists=$true;$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Apply -Confirmed
 if($p.Success -or $script:edgePolicyWrites){throw 'Machine policy overwritten'}
 $script:edgePolicyExists=$false;$script:edgeManaged=$true;$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Apply -Confirmed
 if($p.Success -or $script:edgePolicyWrites){throw 'Managed device accepted'}
 $script:edgeManaged=$false;$script:edgeVersion='131.0.0.0';$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Preview
 if($p.Success -or $script:edgePolicyWrites){throw 'Unsupported Edge version accepted'}
 $script:edgeVersion='132.0.0.0';$p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Apply -Confirmed
 if(!$p.Success -or !$p.Changed -or !$script:edgeSnapshot -or $script:edgePolicyWrites -ne 1){throw 'Edge policy apply failed'}
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Preview
 if(!$p.Success -or !$p.HasBackup -or $p.CanApply){throw 'Edge backup not offered'}
 $p=Invoke-TGFParitySoftware -Key WPFTweaksWindowsAI -Option edge-local-ai -Action Undo -Confirmed
 if(!$p.Success -or !$p.Changed -or $script:edgeSnapshot -or $script:edgePolicyWrites -ne 2 -or $p.Message -notmatch 'nicht wiederhergestellt'){throw 'Edge policy undo failed'}
}
'PASS Edge local model policy mock preview, consent, version, management, conflicts and undo'

$msi.NoRemove=0
function Get-TGFParityEdgeBrowserVersion {param($Path) '1.0.0.0'}
try{$null=Get-TGFParityEdgeUninstaller $msi;throw 'Mismatched Edge binary version accepted'}catch{if($_.Exception.Message -eq 'Mismatched Edge binary version accepted'){throw}}
'PASS Edge MSI binary version mismatch blocked'

$trace=@(
 '00:01 [CORE] Process: winget.exe[8260], Level[1]',
 "00:02 [CLI ] WinGet invoked with arguments: 'uninstall' '--id' 'Microsoft.Edge' '--exact' '--source' 'winget'",
 '00:08 [CLI ] UninstallString uninstaller failed: 19',
 '00:08 [CLI ] Terminating context: 0x8a150030 at WinGet'
) -join [Environment]::NewLine
if(!(Test-TGFEdgeWinGetTrace $trace 8260)){throw 'Installer success not correlated'}
foreach($wrong in @($trace.Replace('8260','8261'),$trace.Replace('19','20'),$trace.Replace('Microsoft.Edge','Microsoft.OneDrive'),$trace.Replace('0030','0031'),($trace+[Environment]::NewLine+$trace))){
 if(Test-TGFEdgeWinGetTrace $wrong 8260){throw 'Unrelated or ambiguous process trace accepted'}
}
$script:stillInstalled=$false;$script:browserActive=$false;$script:browserExists=$false
$reconciled=Get-TGFParityRemovalResult Edge -1978335184 -WinGetSetupConfirmed
if(!$reconciled.Success -or $reconciled.SetupExitCode -ne 19 -or $reconciled.WinGetExitCode -ne -1978335184){throw 'Live Edge removal evidence lost'}
foreach($block in 'stillInstalled','browserActive','browserExists'){
 Set-Variable -Scope Script -Name $block -Value $true
 if((Get-TGFParityRemovalResult Edge -1978335184 -WinGetSetupConfirmed).Success){throw "Missing Edge verification: $block"}
 Set-Variable -Scope Script -Name $block -Value $false
}
'PASS WinGet process, command, status, inventory, file and running Edge correlation'
