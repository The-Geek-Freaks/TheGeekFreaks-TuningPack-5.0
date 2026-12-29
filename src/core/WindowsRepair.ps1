#Requires -Version 5.1
# Fixed commands only. No shell evaluation and no service/cache changes.
$script:WindowsRepairActions=[ordered]@{
 CheckHealth=@{Label='DISM CheckHealth';Exe='dism.exe';Arguments='/Online /Cleanup-Image /CheckHealth';Repair=$false;Help='Liest vorhandenen Zustand des Komponentenabbilds. Kein vollständiger Scan.'}
 ScanHealth=@{Label='DISM ScanHealth';Exe='dism.exe';Arguments='/Online /Cleanup-Image /ScanHealth';Repair=$false;Help='Prüft das Komponentenabbild. Kann länger dauern.'}
 RestoreHealth=@{Label='DISM RestoreHealth';Exe='dism.exe';Arguments='/Online /Cleanup-Image /RestoreHealth';Repair=$true;Help='Versucht die Reparatur. Windows Update kann als Quelle verwendet werden.'}
 VerifyOnly=@{Label='SFC VerifyOnly';Exe='sfc.exe';Arguments='/verifyonly';Repair=$false;Help='Prüft geschützte Systemdateien, ohne diese mit SFC zu reparieren.'}
 ScanNow=@{Label='SFC ScanNow';Exe='sfc.exe';Arguments='/scannow';Repair=$true;Help='Prüft und repariert geschützte Systemdateien, soweit möglich.'}
 TimeStatus=@{Label='Windows-Zeitstatus';Exe='w32tm.exe';Arguments='/query /status';Repair=$false;Help='Zeigt den Status des Windows-Zeitdienstes und dessen aktuelle Quelle.'}
 TimeResync=@{Label='Windows-Zeit synchronisieren';Exe='w32tm.exe';Arguments='/resync';Repair=$true;Help='Fordert eine Zeitsynchronisation mit der bereits konfigurierten Quelle an. Ändert die aktuelle Systemzeit.'}
 WingetStatus=@{Label='WinGet-Diagnose';Exe='pwsh7';Arguments='';Repair=$false;Help='Zeigt installierten App Installer und verfügbare WinGet-Module.'}
 WingetRepair=@{Label='WinGet-Reparatur';Exe='pwsh7';Arguments='';Repair=$true;Help='Nutzt ein vorhandenes Microsoft-signiertes WinGet-Modul. Fehlt das Modul, fordert TGF die Windows-Registrierung des App Installers für dieses Konto an. Die Modulreparatur kann Pakete aus dem Internet laden.'}
}
# Microsoft documents the module for PowerShell 7. These fixed scripts take no user input.
$script:TGFWinGetStatusScript=@'
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$pkg=Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction SilentlyContinue
if($pkg){"App Installer: $($pkg.Version) · $($pkg.Status)"}else{'App Installer ist für dieses Konto nicht verfügbar.'}
$mods=@(Get-Module -ListAvailable -Name Microsoft.WinGet.Client | Sort-Object Version -Descending)
if($mods.Count){"WinGet-Client-Module gefunden: $($mods.Count). Reparierbarkeit und Signaturen werden erst beim Reparaturversuch geprüft."}else{'Kein WinGet-Client-Modul vorhanden. Microsoft Store öffnen.'}
'@
$script:TGFWinGetRepairScript=@'
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
try {
 $mods=@(Get-Module -ListAvailable -Name Microsoft.WinGet.Client | Sort-Object Version -Descending)
 if(-not $mods.Count){throw 'Kein vorhandenes Microsoft.WinGet.Client-Modul. App Installer im Microsoft Store prüfen.'}
 $chosen=$mods[0]
 $files=@(Get-ChildItem -LiteralPath $chosen.ModuleBase -File -Recurse -ErrorAction Stop | Where-Object Extension -in '.ps1','.psm1','.psd1','.dll')
 if(-not $files.Count){throw 'Moduldateien fehlen.'}
 foreach($f in $files){
  if($f.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfte Moduldatei wird nicht geladen.'}
  $sig=Get-AuthenticodeSignature -LiteralPath $f.FullName -ErrorAction Stop
  if($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?i)Microsoft Corporation'){throw 'Moduldateien sind nicht vollständig als Microsoft-signiert verifiziert. App Installer im Store prüfen.'}
 }
 Import-Module -Name $chosen.Path -ErrorAction Stop
 $cmd=Get-Command -Name Repair-WinGetPackageManager -Module Microsoft.WinGet.Client -ErrorAction Stop
 & $cmd -ErrorAction Stop
 $pkg=Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction SilentlyContinue
 if($pkg){"Nachprüfung App Installer: $($pkg.Version) · $($pkg.Status)"}else{'Nachprüfung: App Installer für dieses Konto nicht sichtbar.'}
} catch { [Console]::Error.WriteLine($_.Exception.Message); exit 1 }
'@
function Test-TGFRepairAdmin {
 $p=[Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
 $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Get-TGFRepairRegisteredPowerShell7 {
 try{$packages=@(Get-AppxPackage -Name 'Microsoft.PowerShell' -ErrorAction Stop)}catch{return}
 $appsRoot=[IO.Path]::GetFullPath((Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WindowsApps')).TrimEnd('\')+'\'
 foreach($pkg in $packages){
  if($pkg.Name -cne 'Microsoft.PowerShell' -or $pkg.PublisherId -cne '8wekyb3d8bbwe' -or $pkg.SignatureKind -notin 'Store','System' -or [string]$pkg.Status -ne 'Ok' -or $pkg.IsFramework -or $pkg.IsResourcePackage -or -not $pkg.InstallLocation){continue}
  try{
   $dir=[IO.Path]::GetFullPath([string]$pkg.InstallLocation).TrimEnd('\')
   if(-not $dir.StartsWith($appsRoot,[StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Parent $dir) -ine $appsRoot.TrimEnd('\')){continue}
   $folder=Get-Item -LiteralPath $dir -Force -ErrorAction Stop
   if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
   $path=Join-Path $dir 'pwsh.exe';$file=Get-Item -LiteralPath $path -Force -ErrorAction Stop
   if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.VersionInfo.ProductName -cne 'PowerShell' -or $file.VersionInfo.ProductMajorPart -lt 7){continue}
   $sig=Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
   if($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match '(?i)(^|,\s*)O=Microsoft Corporation(,|$)'){return $path}
  }catch{continue}
 }
}
function Get-TGFRepairPowerShell7 {
 $path=Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PowerShell\7\pwsh.exe'
 if(Test-Path -LiteralPath $path -PathType Leaf){
  try{$signature=Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
   if($signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match '(?i)(^|,\s*)O=Microsoft Corporation(,|$)'){return $path}
  }catch{}
 }
 $registered=Get-TGFRepairRegisteredPowerShell7
 if($registered){return $registered}
 throw 'PowerShell 7 fehlt oder eine gültige Microsoft-Signatur wurde nicht bestätigt.'
}
function Get-TGFWindowsRepairResult {
 param([string]$Action,[int]$ExitCode,[string]$Output,[string]$ErrorText)
 $a=$script:WindowsRepairActions[$Action];if(-not $a){throw 'Unbekannter Reparaturschritt.'}
 [pscustomobject]@{
   Action=$Action;Label=$a.Label;ExitCode=$ExitCode;Completed=($ExitCode -eq 0)
   Interpretation=if($ExitCode -eq 0){'Befehl mit Exitcode 0 beendet. Den Windows-Bericht zur Bewertung lesen.'}else{"Befehl mit Exitcode $ExitCode beendet. Ausgabe und Windows-Protokolle prüfen."}
   Output=([string]$Output).Trim();ErrorText=([string]$ErrorText).Trim()
 }
}
# https://learn.microsoft.com/windows/package-manager/winget/
function Repair-TGFWinGetRegistration {
 $family='Microsoft.DesktopAppInstaller_8wekyb3d8bbwe'
 $cmd=Get-Command -Name Add-AppxPackage -Module Appx -ErrorAction Stop
 if(!$cmd.Parameters.ContainsKey('RegisterByFamilyName') -or !$cmd.Parameters.ContainsKey('MainPackage')){
  throw 'Diese Windows-Version bietet keine Paketregistrierung per Familienname. Wähle App Installer installieren oder aktualisieren.'
 }
 $null=Add-AppxPackage -RegisterByFamilyName -MainPackage $family -ErrorAction Stop
 $items=@(Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction Stop | Where-Object {
  $_.PackageFamilyName -ceq $family -and $_.PublisherId -ceq '8wekyb3d8bbwe' -and $_.SignatureKind -in 'Store','System' -and [string]$_.Status -eq 'Ok'
 })
 if($items.Count -ne 1 -or !$items[0].InstallLocation -or !(Test-Path -LiteralPath (Join-Path $items[0].InstallLocation 'winget.exe') -PathType Leaf)){
  throw 'Die WinGet-Registrierung wurde angefordert, konnte aber nicht bestätigt werden. Prüfe App Installer und Ausführungsaliase.'
 }
 return Get-TGFWindowsRepairResult -Action WingetRepair -ExitCode 0 -Output "App Installer $($items[0].Version) für dieses Konto registriert. Die Paketdatei winget.exe ist vorhanden. Paketquellen wurden nicht geprüft." -ErrorText ''
}
function Invoke-TGFWindowsRepairStep {
 param([ValidateSet('CheckHealth','ScanHealth','RestoreHealth','VerifyOnly','ScanNow','TimeStatus','TimeResync','WingetStatus','WingetRepair')][string]$Action)
 if(-not (Test-TGFRepairAdmin)){throw 'Administratorrechte erforderlich.'}
 $a=$script:WindowsRepairActions[$Action]
 if($Action -eq 'WingetRepair' -and !@(Get-Module -ListAvailable -Name Microsoft.WinGet.Client).Count){
  return Repair-TGFWinGetRegistration
 }
 $info=[Diagnostics.ProcessStartInfo]::new()
 if($a.Exe -eq 'pwsh7'){
  $info.FileName=Get-TGFRepairPowerShell7
  $child=if($Action -eq 'WingetRepair'){$script:TGFWinGetRepairScript}else{$script:TGFWinGetStatusScript}
  $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($child))
  $info.Arguments='-NoLogo -NoProfile -NonInteractive -EncodedCommand '+$encoded
 }else{
  $info.FileName=Join-Path $env:SystemRoot ('System32\'+$a.Exe)
  $info.Arguments=$a.Arguments
 }
 $info.UseShellExecute=$false;$info.CreateNoWindow=$true
 $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
 $encoding=if($a.Exe -eq 'sfc.exe'){[Text.Encoding]::Unicode}elseif($a.Exe -eq 'pwsh7'){[Text.Encoding]::UTF8}else{[Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage)}
 $info.StandardOutputEncoding=$encoding;$info.StandardErrorEncoding=$encoding
 $process=[Diagnostics.Process]::new();$process.StartInfo=$info
 try {
  if(-not $process.Start()){throw 'Start fehlgeschlagen.'}
  $stdout=$process.StandardOutput.ReadToEndAsync();$stderr=$process.StandardError.ReadToEndAsync()
  $process.WaitForExit()
  $out=$stdout.Result;$err=$stderr.Result
  if($out.Length -gt 30000){$out=$out.Substring($out.Length-30000)}
  if($err.Length -gt 10000){$err=$err.Substring($err.Length-10000)}
  Get-TGFWindowsRepairResult -Action $Action -ExitCode $process.ExitCode -Output $out -ErrorText $err
 } finally {$process.Dispose()}
}
function Get-TGFRepairBuild {
 try{$value=(Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber;return [int]$value}catch{return 0}
}
function Open-TGFRepairPage {
 [CmdletBinding()]param([ValidateSet('NetworkHelp','NetworkReset','WingetStore')][string]$Page,[switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 switch($Page){
  'NetworkHelp' {$target='ms-settings:troubleshoot'}
  'NetworkReset' {$target=if((Get-TGFRepairBuild) -ge 22000){'ms-settings:network-advancedsettings'}else{'ms-settings:network-status'}}
  'WingetStore' {$target='ms-windows-store://pdp/?productid=9NBLGGH4NNS1'}
 }
 Start-Process -FilePath $target -ErrorAction Stop
 @{Success=$true;Message='Windows-Ansicht geöffnet. Weitere Aktionen erfolgen erst dort.'}
}
function Invoke-TGFWindowsRepairSeries {
 param([Parameter(Mandatory)][string[]]$Actions,[Parameter(Mandatory)][hashtable]$Sync)
 if(-not $Actions.Count -or $Actions.Count -gt 9 -or @($Actions|Select-Object -Unique).Count -ne $Actions.Count){throw 'Bitte unterschiedliche Schritte auswählen.'}
 foreach($action in $Actions){if(-not $script:WindowsRepairActions.Contains($action)){throw 'Unbekannter Reparaturschritt.'}}
 if(-not (Test-TGFRepairAdmin)){throw 'Administratorrechte erforderlich.'}
 $results=[Collections.Generic.List[object]]::new()
 foreach($action in $Actions){
  if($Sync.CancelRequested){break}
  $Sync.Message="$($script:WindowsRepairActions[$action].Label) läuft. Ein Abbruch erfolgt nach diesem Schritt."
  $result=Invoke-TGFWindowsRepairStep -Action $action
  $results.Add($result)
  if(-not $result.Completed){break}
  if($action -eq 'TimeResync'){
   $Sync.Message='Zeitdienst wird nach der Synchronisation erneut gelesen.'
   $after=Invoke-TGFWindowsRepairStep -Action TimeStatus
   $results.Add($after)
   if(-not $after.Completed){break}
  }
 }
 $Sync.Message=if($Sync.CancelRequested){'Weitere Schritte abgebrochen.'}elseif($results.Count -and -not $results[$results.Count-1].Completed){'Ein Schritt meldete einen Fehler. Windows-Ausgabe und Exitcode prüfen.'}else{'Ausgewählte Schritte abgeschlossen. Windows-Ausgaben prüfen.'}
 return @{Results=$results.ToArray();Cancelled=[bool]$Sync.CancelRequested;Requested=$Actions.Count;Message=$Sync.Message}
}
