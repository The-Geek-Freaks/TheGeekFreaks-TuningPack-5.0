#Requires -Version 5.1
# Supported application controls for the current Windows user.
# https://support.microsoft.com/en-us/onedrive/turn-off-disable-or-uninstall-onedrive
# https://learn.microsoft.com/en-us/powershell/module/appx/remove-appxpackage
$script:TGFParitySoftware=[ordered]@{
 WPFTweaksWidget=@{Title='Widgets verwalten';Description='Widgets per Richtlinie deaktivieren oder Windows Web Experience Pack und regulär entfernbare Widgets-Runtime für das gewählte Konto entfernen. App-Daten können betroffen sein.';Options=@('current','allusers','policy');Risk='Hoch'}
 WPFTweaksWindowsAI=@{Title='Windows-KI verwalten';Description='Copilot, Paint, Editor-KI, Recall, KI-Dienst, CoreAI-Status, KI-Einstellungsseite und lokales Edge-Modell getrennt verwalten. Die Paketoptionen können App-Daten entfernen. Die Microsoft-365-App betrifft bei dieser Auswahl alle Benutzer.';Options=@('copilot','copilot-allusers','notepad','recall','fabric','ai-page','office-allusers','coreai','paint-cocreator','paint-fill','paint-image','copilot-provisioned','office-provisioned','edge-local-ai','coreai-off');Risk='Hoch'}
 WPFTweaksRemoveEdge=@{Title='Microsoft Edge verwalten';Description='Edge nach Bestätigung deinstallieren oder über WinGet erneut installieren. Verfügbarkeit und Lizenzdialoge hängen von der Paketquelle ab.';Options=@('WinGet','Registrierte Deinstallation','reinstall');Risk='Hoch'}
 WPFTweaksRemoveOneDrive=@{Title='OneDrive verwalten';Description='OneDrive deinstallieren, erneut installieren oder Synchronisierung per Richtlinie beziehungsweise Dienstvorlage verwalten. Nur online verfügbare Dateien können unzugänglich sein.';Options=@('uninstall','policy','reinstall','onesync');Risk='Hoch'}
 WPFOOSUbutton=@{Title='O&O ShutUp10++ öffnen';Description='Eine vorhandene, signierte Herstellerdatei wählen oder direkt vom Hersteller herunterladen. Das externe Programm verwaltet seine eigenen Optionen.';Options=@('download');Risk='Hoch'}
}
function Get-TGFParitySoftware {
 foreach($key in $script:TGFParitySoftware.Keys){$v=$script:TGFParitySoftware[$key];[pscustomobject]@{Key=$key;Title=$v.Title;Description=$v.Description;CanUndo=($key -in 'WPFTweaksWindowsAI','WPFTweaksWidget','WPFTweaksRemoveOneDrive');Risk=$v.Risk;Options=$v.Options}}
}
function Get-TGFParityProvisioned {
 param([string]$Option)
 $name=switch($Option){'copilot-provisioned'{'Microsoft.Copilot'} 'office-provisioned'{'Microsoft.MicrosoftOfficeHub'} default{throw 'Paketoption nicht unterstützt.'}}
 $entries=@(Get-AppxProvisionedPackage -Online -ErrorAction Stop|Where-Object {$_.DisplayName -ceq $name})
 foreach($p in $entries){
  if($p.PackageName -isnot [string] -or $p.PackageName -cnotmatch ('^'+[regex]::Escape($name)+'_[A-Za-z0-9._~-]+_8wekyb3d8bbwe$')){throw 'Bereitgestelltes Paket nicht eindeutig Microsoft zuzuordnen.'}
 }
 return $entries
}
function Get-TGFParityPolicyEnvironment {
 param([int]$MinimumBuild=22000)
 $v=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
 $computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
 if($null -eq $computer.PartOfDomain -or $computer.PartOfDomain){throw 'Domänenstatus unbekannt oder Gerät verwaltet.'}
 if([string]$v.EditionID -notmatch '^(Professional|Enterprise|Education|IoTEnterprise)' -or [int]$v.CurrentBuildNumber -lt $MinimumBuild){throw 'Diese Richtlinie ist für die vorliegende Edition oder Buildnummer nicht verfügbar.'}
 $mdm='HKLM:\SOFTWARE\Microsoft\Provisioning\OMADM\Accounts'
 if((Test-Path -LiteralPath $mdm) -and @(Get-ChildItem -LiteralPath $mdm -ErrorAction Stop).Count){throw 'MDM-Hinweis erkannt. Keine Richtlinie ändern.'}
 $ds=Join-Path $env:SystemRoot 'System32\dsregcmd.exe'
 $output=@(& $ds /status 2>&1);if($LASTEXITCODE -ne 0){throw 'Geräteregistrierung nicht lesbar.'}
 foreach($name in 'AzureAdJoined','EnterpriseJoined','WorkplaceJoined'){
  $line=@($output|Where-Object {$_ -match ('^\s*'+$name+'\s*:\s*(YES|NO)\s*$')})
  if($line.Count -ne 1 -or $line[0] -match ':\s*YES\s*$'){throw 'Cloud-Verwaltung oder Registrierung nicht eindeutig ausgeschlossen.'}
 }
 return $true
}
function Get-TGFParityOneSyncTemplate {
 $v=Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\OneSyncSvc' -ErrorAction Stop
 # SERVICE_USER_SHARE_PROCESS (0x60) is the template, not an instance (0xE0).
 $exe=[regex]::Escape((Join-Path ([Environment]::SystemDirectory) 'svchost.exe'))
 $image=[Environment]::ExpandEnvironmentVariables([string]$v.ImagePath).Trim()
 if($null -eq $v -or [int]$v.Type -ne 96 -or [int]$v.Start -notin 2,3,4 -or $image -notmatch ('^"?'+$exe+'"?\s+-k\s+UnistackSvcGroup(?:\s+-p)?$')){throw 'OneSyncSvc-Vorlage fehlt oder ist nicht eindeutig zuordenbar.'}
 # The delay bit belongs to a different value. Neither apply nor undo writes it.
 if([int]$v.DelayedAutoStart -notin 0,1){throw 'Unbekannter Wert für den verzögerten Start.'}
 return [int]$v.Start
}
function Get-TGFParityReinstallId {
 param([string]$Key)
 switch($Key){'WPFTweaksRemoveOneDrive'{'Microsoft.OneDrive'} 'WPFTweaksRemoveEdge'{'Microsoft.Edge'} default{throw 'Nicht unterstütztes Paket.'}}
}
function Get-TGFParityAIPolicyEnvironment {
 $v=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
 $build=0;$revision=0
 if(-not [int]::TryParse([string]$v.CurrentBuildNumber,[ref]$build) -or -not [int]::TryParse([string]$v.UBR,[ref]$revision)){throw 'Windows-Build nicht eindeutig lesbar.'}
 if([string]$v.EditionID -notmatch '^(Professional|Enterprise|Education|IoTEnterprise)'){throw 'Diese Richtlinie ist für diese Windows-Edition nicht dokumentiert.'}
 if(($build -notin 22621,22631,26100 -and $build -lt 26200) -or ($build -in 22621,22631 -and $revision -lt 4870) -or ($build -eq 26100 -and $revision -lt 3360)){throw 'Für diese Richtlinie ist ein neuerer dokumentierter Windows-Build erforderlich.'}
 return [pscustomobject]@{Build=$build;Revision=$revision;Edition=$v.EditionID}
}
function Get-TGFParityRecallState {
 $f=Get-WindowsOptionalFeature -Online -FeatureName 'Recall' -ErrorAction Stop
 if($f.FeatureName -ne 'Recall' -or [string]$f.State -notin 'Enabled','Disabled'){throw 'Recall-Status nicht eindeutig oder ausstehender Neustart.'}
 return [string]$f.State
}
function Get-TGFParityFabricState {
 $s=Get-CimInstance Win32_Service -Filter "Name='WSAIFabricSvc'" -ErrorAction Stop
 if(-not $s -or $s.Name -cne 'WSAIFabricSvc' -or $s.StartMode -notin 'Auto','Manual','Disabled'){throw 'KI-Dienst fehlt oder Starttyp unbekannt.'}
 $d=Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\WSAIFabricSvc' -Name DelayedAutoStart -ErrorAction SilentlyContinue
 if($s.StartMode -eq 'Auto' -and $d.DelayedAutoStart -eq 1){throw 'Verzögerter Autostart wird nicht automatisch geändert.'}
 return [string]$s.StartMode
}
function Get-TGFParityAIBackupPath {
 param([string]$Option)
 if($Option -notin 'recall','fabric'){throw 'Ungültige KI-Option.'}
 Join-Path $env:LOCALAPPDATA "TGF5\parity-ai\$Option.json"
}
function Save-TGFParityAIBackup {
 param([string]$Option,[string]$Original)
 $path=Get-TGFParityAIBackupPath $Option
 [void][IO.Directory]::CreateDirectory((Split-Path -Parent $path))
 $bytes=[Text.Encoding]::UTF8.GetBytes((@{Version=1;Option=$Option;Original=$Original}|ConvertTo-Json -Compress))
 $file=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$file.Write($bytes,0,$bytes.Length);$file.Flush($true)}finally{$file.Dispose()}
}
function Read-TGFParityAIBackup {
 param([string]$Option)
 $path=Get-TGFParityAIBackupPath $Option;$f=Get-Item -LiteralPath $path -ErrorAction Stop
 if($f.Length -gt 4096 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Sicherung.'}
 $b=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 $allowed=if($Option -eq 'recall'){@('Enabled')}else{@('Auto','Manual')}
 if($b.Version -ne 1 -or $b.Option -cne $Option -or $b.Original -cnotin $allowed){throw 'Ungültiger Ursprungszustand.'}
 return $b
}
function Remove-TGFParityAIBackup {param([string]$Option) Remove-Item -LiteralPath (Get-TGFParityAIBackupPath $Option) -ErrorAction Stop}
function Test-TGFParitySignature {
 param([string]$Path,[string]$Publisher,[string]$Product)
 $file=Get-Item -LiteralPath $Path -ErrorAction Stop
 if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Programmdatei.'}
 $signature=Get-AuthenticodeSignature -FilePath $file.FullName -ErrorAction Stop
 if($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch $Publisher){throw 'Gültige Herstellersignatur fehlt.'}
 if($Product -and $file.VersionInfo.ProductName -notmatch $Product){throw 'Programmidentität stimmt nicht.'}
 return $file.FullName
}
function Get-TGFSoftwareAppx {
 param([string]$Name,[switch]$AllUsers)
 @(Get-AppxPackage -Name $Name -AllUsers:$AllUsers -ErrorAction Stop|Where-Object {$_.Name -ceq $Name -and -not $_.IsFramework -and -not $_.IsResourcePackage})
}
function Get-TGFParityWinGet {
 $packages=@(Get-AppxPackage -Name 'Microsoft.DesktopAppInstaller' -ErrorAction Stop|Where-Object {$_.Name -ceq 'Microsoft.DesktopAppInstaller' -and $_.PublisherId -ceq '8wekyb3d8bbwe' -and $_.InstallLocation})
 if($packages.Count -ne 1){throw 'Microsoft-App-Installer nicht eindeutig verfügbar.'}
 return Test-TGFParityWinGetPackage $packages[0]
}
function Test-TGFParityWinGetPackage {
 param($Package)
 if($Package.SignatureKind -notin 'Store','System' -or [string]$Package.Status -ne 'Ok'){throw 'App-Installer-Signatur oder Paketstatus nicht bestätigt.'}
 $root=[IO.Path]::GetFullPath([string]$Package.InstallLocation).TrimEnd('\')
 $protected=Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WindowsApps'
 if(-not $root.StartsWith(([IO.Path]::GetFullPath($protected).TrimEnd('\')+'\'),[StringComparison]::OrdinalIgnoreCase)){throw 'App-Installer liegt außerhalb des WindowsApps-Verzeichnisses.'}
 $dir=Get-Item -LiteralPath $root -Force -ErrorAction Stop
 if($dir.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpftes Paketverzeichnis.'}
 $path=Join-Path $root 'winget.exe'
 $file=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige WinGet-Programmdatei.'}
 $signature=Get-AuthenticodeSignature -FilePath $path -ErrorAction Stop
 if($signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match '(?i)(^|,\s*)O=Microsoft Corporation(,|$)'){return $file.FullName}
 throw 'WinGet-Dateisignatur nicht bestätigt; eine Paketprüfung ohne authentifizierte Blockliste reicht nicht aus.'
}
function Get-TGFParitySoftwareEntries {
 param([ValidateSet('Edge','OneDrive')][string]$Product)
 $expected=if($Product -eq 'Edge'){'Microsoft Edge'}else{'Microsoft OneDrive'}
 $roots=@('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
 $found=@()
 foreach($root in $roots){
  if(-not (Test-Path -LiteralPath $root)){continue}
  foreach($child in @(Get-ChildItem -LiteralPath $root -ErrorAction Stop)){
   $v=Get-ItemProperty -LiteralPath $child.PSPath -ErrorAction Stop
   if($v.DisplayName -ceq $expected -and $v.Publisher -match '(?i)^Microsoft Corporation$'){$found+=$v}
  }
 }
 $found
}
function Get-TGFParityInstalledSoftware {
 param([ValidateSet('Edge','OneDrive')][string]$Product)
 return @(Get-TGFParitySoftwareEntries $Product).Count -gt 0
}
function Get-TGFParityOfficialDownload {
 $folder=Join-Path $env:LOCALAPPDATA 'TGF5\vendor'
 [void][IO.Directory]::CreateDirectory($folder)
 $path=Join-Path $folder ('OOSU10-'+[guid]::NewGuid().ToString('N')+'.exe')
 $request=[Net.HttpWebRequest]::Create('https://dl5.oo-software.com/files/ooshutup10/OOSU10.exe')
 $request.AllowAutoRedirect=$false;$request.Timeout=30000;$request.ReadWriteTimeout=30000
 $response=$null;$file=$null;$created=$false
 try{
  $response=$request.GetResponse()
  if([int]$response.StatusCode -ne 200 -or $response.ContentLength -gt 150MB){throw 'Herstellerdownload nicht verfügbar oder zu groß.'}
  $file=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$created=$true
  $inputStream=$response.GetResponseStream()
  try{
   $buffer=[byte[]]::new(65536);$total=0
   while(($n=$inputStream.Read($buffer,0,$buffer.Length)) -gt 0){$total+=$n;if($total -gt 150MB){throw 'Download überschreitet Größenlimit.'};$file.Write($buffer,0,$n)}
  }finally{$inputStream.Dispose();$file.Dispose();$file=$null}
  if($total -lt 100000){throw 'Herstellerdownload unvollständig.'}
  $verified=Test-TGFParitySignature -Path $path -Publisher '(?i)(^|,\s*)O=O&O Software GmbH(,|$)' -Product '(?i)ShutUp10'
  return $verified
 }catch{if($file){$file.Dispose();$file=$null};if($created -and [IO.File]::Exists($path)){[IO.File]::Delete($path)};throw}
 finally{if($response){$response.Dispose()}}
}
function Test-TGFParityAppx {
 param([string]$Name,[switch]$AllUsers)
 $all=@(Get-AppxPackage -PackageTypeFilter Main,Bundle,Framework,Resource -AllUsers:$AllUsers -ErrorAction Stop)
 $matches=@($all|Where-Object {$_.Name -ceq $Name -and -not $_.IsResourcePackage})
 foreach($item in $matches){
  $publisher=if($Name -cin 'MicrosoftWindows.Client.WebExperience','MicrosoftWindows.Client.CoreAI'){'cw5n1h2txyewy'}else{'8wekyb3d8bbwe'}
  if($item.NonRemovable -or [string]$item.SignatureKind -ceq 'System'){throw 'Windows meldet das Paket als systemgeschützt oder nicht entfernbar. Es wird nicht entfernt.'}
  if($item.PublisherId -cne $publisher -or $item.IsFramework -or $item.SignatureKind -cne 'Store'){throw 'Paketidentität oder Entfernbarkeit nicht bestätigt.'}
  foreach($other in $all){if($other.Name -ne $Name -and @($other.Dependencies|Where-Object {$_.PackageFullName -eq $item.PackageFullName}).Count){throw 'Ein anderes Paket hängt von dieser App ab.'}}
 }
 $bundles=@($matches|Where-Object IsBundle)
 if($bundles.Count){return @($bundles|Sort-Object PackageFullName -Unique)}
 return @($matches|Sort-Object PackageFullName -Unique)
}
function Test-TGFEdgeWinGetTrace {
 param([string]$Text,[int]$ProcessNumber)
 # Only the Windows App Installer log for this particular process can link
 # WinGet's generic uninstall failure to Chromium's UNINSTALL_SUCCESSFUL.
 if($ProcessNumber -le 0 -or $Text.Length -gt 1048576){return $false}
 $steps=@(
  ('(?m)\[CORE\] Process: winget\.exe\['+$ProcessNumber+'\],'),
  "(?m)\[CLI \] WinGet invoked with arguments: 'uninstall' '--id' 'Microsoft\.Edge' '--exact' '--source' 'winget'\s*$",
  '(?m)\[CLI \] UninstallString uninstaller failed: 19\s*$',
  '(?m)\[CLI \] Terminating context: 0x8a150030(?:\s|$)'
 )
 $offset=-1
 foreach($step in $steps){
  $hits=[regex]::Matches($Text,$step)
  if($hits.Count -ne 1 -or $hits[0].Index -le $offset){return $false}
  $offset=$hits[0].Index
 }
 return $true
}
function Test-TGFEdgeWinGetOutcome {
 param([int]$ProcessNumber,[datetime]$SinceUtc)
 try{
  $dir=Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\LocalState\DiagOutputDir'
  $folder=Get-Item -LiteralPath $dir -Force -ErrorAction Stop
  if(!$folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)){return $false}
  $matchCount=0
  foreach($file in Get-ChildItem -LiteralPath $dir -File -Filter 'WinGet-*.log' -ErrorAction Stop){
   if($file.CreationTimeUtc -lt $SinceUtc -or $file.Length -gt 1048576 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
   if(Test-TGFEdgeWinGetTrace -Text ([IO.File]::ReadAllText($file.FullName)) -ProcessNumber $ProcessNumber){$matchCount++}
  }
  return $matchCount -eq 1
 }catch{return $false}
}
function Get-TGFParityRemovalResult {
 param([ValidateSet('Edge','OneDrive')][string]$Product,[int]$ExitCode,[switch]$RegisteredEdgeSetup,[switch]$RegisteredEdgeMsi,[switch]$WinGetSetupConfirmed)
 # A vendor process can return an error after it has already removed the registration.
 $registered=Get-TGFParityInstalledSoftware $Product
 $processName=if($Product -eq 'Edge'){'msedge.exe'}else{'OneDrive.exe'}
 $running=@(Get-CimInstance Win32_Process -Filter "Name='$processName'" -ErrorAction Stop).Count
 $status=if($registered){"$Product ist weiterhin im Windows-Softwareinventar registriert."}else{"$Product ist im Windows-Softwareinventar nicht mehr registriert."}
 $status+=" Laufende Prozesse: $running. Programmdateien und Nutzerdaten werden nicht gezielt gelöscht."
 # Chromium InstallStatus 19 is UNINSTALL_SUCCESSFUL for setup.exe, not for WinGet.
 # https://chromium.googlesource.com/chromium/src/+/refs/tags/117.0.5938.26/chrome/installer/util/util_constants.h
 if($RegisteredEdgeSetup -and $Product -eq 'Edge' -and $ExitCode -in 0,19){
  $browser=Join-Path (Get-TGFParityEdgeBase) 'msedge.exe'
  $present=Test-Path -LiteralPath $browser -ErrorAction Stop
  $status+=" Microsoft-Setup meldet Exitcode $ExitCode. Browserdatei "+$(if($present){'weiter vorhanden.'}else{'nicht mehr vorhanden.'})
  return [pscustomobject]@{Success=(!$registered -and !$running -and !$present);Message=$status;Changed=(!$registered)}
 }
 if($WinGetSetupConfirmed -and $Product -eq 'Edge' -and $ExitCode -eq -1978335184 -and !$registered -and !$running){
  $browser=Join-Path (Get-TGFParityEdgeBase) 'msedge.exe'
  if(!(Test-Path -LiteralPath $browser -ErrorAction Stop)){
   return [pscustomobject]@{Success=$true;Changed=$true;WinGetExitCode=$ExitCode;SetupExitCode=19;Message='Edge entfernt. WinGet meldet 0x8A150030, das zugehörige Microsoft-Setup meldet Erfolg (19). Installation, Browserdatei und laufende Prozesse sind nicht mehr vorhanden. Keine erneute Deinstallation nötig.'}
  }
 }
 if($RegisteredEdgeMsi -and $Product -eq 'Edge' -and $ExitCode -eq 0){
  $present=Test-Path -LiteralPath (Join-Path (Get-TGFParityEdgeBase) 'msedge.exe') -ErrorAction Stop
  $status+=" Windows Installer meldet Exitcode 0. Browserdatei "+$(if($present){'weiter vorhanden.'}else{'nicht mehr vorhanden.'})
  return [pscustomobject]@{Success=(!$registered -and !$running -and !$present);Message=$status;Changed=(!$registered)}
 }
 if($ExitCode -ne 0){
  $hex='0x{0:X8}' -f ([BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$ExitCode),0))
  return [pscustomobject]@{Success=$false;Message="$status Das Deinstallationsprogramm meldete Exitcode $ExitCode ($hex). Der Prozess meldete keinen Erfolg; der Inventarstatus ist keine vollständige Bestätigung der Entfernung. Vor einer Wiederholung Zustand prüfen.";Changed=(!$registered)}
 }
 return [pscustomobject]@{Success=(!$registered -and !$running);Message=$status;Changed=(!$registered)}
}
function Get-TGFParityEdgeBase {
 $base=[Environment]::GetFolderPath('ProgramFilesX86')
 if(!$base){$base=[Environment]::GetFolderPath('ProgramFiles')}
 Join-Path $base 'Microsoft\Edge\Application'
}
function Get-TGFParityEdgeBrowserVersion {
 param([string]$Path)
 return [string](Get-Item -LiteralPath $Path -ErrorAction Stop).VersionInfo.ProductVersion
}
function Get-TGFParityEdgeMsiInfo {
 param([string]$ProductCode)
 $installer=New-Object -ComObject WindowsInstaller.Installer
 try {
  return [pscustomobject]@{Name=$installer.ProductInfo($ProductCode,'InstalledProductName');Publisher=$installer.ProductInfo($ProductCode,'Publisher');Version=$installer.ProductInfo($ProductCode,'VersionString')}
 }finally{if([Runtime.InteropServices.Marshal]::IsComObject($installer)){[void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($installer)}}
}
function Get-TGFParityEdgeUninstaller {
 param($Entry)
 if(!$Entry -or $Entry.PSPath -notmatch '::HKEY_LOCAL_MACHINE\\' -or $Entry.DisplayName -cne 'Microsoft Edge' -or $Entry.Publisher -cne 'Microsoft Corporation' -or
    $Entry.NoRemove -or $Entry.DisplayVersion -cnotmatch '\A[0-9]+(?:\.[0-9]+){3}\z'){
  throw 'Windows meldet keine eindeutig entfernbare Microsoft-Edge-Installation.'
 }
 if($Entry.WindowsInstaller -eq 1){
  $code=[string]$Entry.PSChildName
  if($code -cnotmatch '\A\{[0-9A-Fa-f]{8}-(?:[0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}\}\z' -or -not ([string]$Entry.PSPath).EndsWith('\'+$code,[StringComparison]::OrdinalIgnoreCase) -or ([string]$Entry.UninstallString).Trim() -cnotmatch ('\AMsiExec\.exe /X'+[regex]::Escape($code)+'\z')){throw 'Nicht unterstützte Edge-MSI-Registrierung.'}
  $info=Get-TGFParityEdgeMsiInfo $code
  if($info.Name -cne 'Microsoft Edge' -or $info.Publisher -cne 'Microsoft Corporation' -or $info.Version -cne $Entry.DisplayVersion){throw 'Windows-Installer-Produktidentität nicht bestätigt.'}
  $browser=Join-Path (Get-TGFParityEdgeBase) 'msedge.exe'
  $null=Test-TGFParitySignature -Path $browser -Publisher '(?i)(^|,\s*)O=Microsoft Corporation(,|$)' -Product '(?i)\bEdge\b'
  if((Get-TGFParityEdgeBrowserVersion $browser) -cne $Entry.DisplayVersion){throw 'Edge-Dateiversion stimmt nicht mit der Registrierung überein.'}
  $exe=Join-Path ([Environment]::SystemDirectory) 'msiexec.exe'
  $null=Test-TGFParitySignature -Path $exe -Publisher '(?i)(^|,\s*)O=Microsoft Corporation(,|$)' -Product '(?i)Windows Installer'
  return [pscustomobject]@{Exe=$exe;Arguments=('/X'+$code+' /norestart');Kind='MSI'}
 }
 $path=Join-Path (Get-TGFParityEdgeBase) "$($Entry.DisplayVersion)\Installer\setup.exe"
 $flags='--uninstall --msedge --system-level --verbose-logging'
 if(([string]$Entry.UninstallString).Trim() -ne ('"'+$path+'" '+$flags)){throw 'Der registrierte Setup-Befehl entspricht keinem unterstützten Edge-Deinstaller.'}
 # Never run the registry command line. Use the fixed path and arguments that were checked.
 $exe=Test-TGFParitySignature -Path $path -Publisher '(?i)(^|,\s*)O=Microsoft Corporation(,|$)' -Product '(?i)\bEdge\b'
 [pscustomobject]@{Exe=$exe;Arguments=$flags;Kind='Setup'}
}
function Get-TGFParityOneDriveUninstaller {
 $roots=@('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
 $candidates=@()
 foreach($root in $roots){
  if(-not (Test-Path -LiteralPath $root)){continue}
  foreach($child in @(Get-ChildItem -LiteralPath $root -ErrorAction Stop)){
   $v=Get-ItemProperty -LiteralPath $child.PSPath -ErrorAction Stop
   if($v.DisplayName -cne 'Microsoft OneDrive' -or $v.Publisher -notmatch '(?i)^Microsoft Corporation$'){continue}
   $command=[Environment]::ExpandEnvironmentVariables([string]$v.UninstallString).Trim()
   if($command -notmatch '^(?:"([^"]+OneDriveSetup\.exe)"|([^"]+OneDriveSetup\.exe))\s+/uninstall\s*$'){continue}
   $file=if($Matches[1]){$Matches[1]}else{$Matches[2]}
   $full=[IO.Path]::GetFullPath($file)
   $allowed=@([Environment]::GetFolderPath('Windows'),$env:LOCALAPPDATA,[Environment]::GetFolderPath('ProgramFiles'),[Environment]::GetFolderPath('ProgramFilesX86'))
   if(-not @($allowed|Where-Object {$_ -and $full.StartsWith(([IO.Path]::GetFullPath($_).TrimEnd('\')+'\'),[StringComparison]::OrdinalIgnoreCase)}).Count){continue}
   $candidates+=Test-TGFParitySignature -Path $full -Publisher '(?i)(^|,\s*)O=Microsoft Corporation(,|$)' -Product '(?i)OneDrive'
  }
 }
 $candidates=@($candidates|Sort-Object -Unique)
 if($candidates.Count -ne 1){throw 'Kein eindeutig registrierter und signierter OneDrive-Deinstaller. Windows-Appverwaltung prüfen.'}
 return $candidates[0]
}
function Invoke-TGFParitySoftware {
 [CmdletBinding()]param([string]$Key,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Option='',[switch]$Confirmed)
 $changed=$false
 try{
  if(-not $script:TGFParitySoftware.Contains($Key)){throw 'Unbekannte Aktion.'}
  if($Action -eq 'Undo' -and -not (($Key -eq 'WPFTweaksWindowsAI' -and $Option -in 'notepad','recall','fabric','ai-page','paint-cocreator','paint-fill','paint-image','edge-local-ai','coreai-off') -or ($Option -eq 'policy' -and $Key -in 'WPFTweaksWidget','WPFTweaksRemoveOneDrive') -or ($Key -eq 'WPFTweaksRemoveOneDrive' -and $Option -eq 'onesync'))){throw 'Automatische Rücknahme nicht verfügbar. Wiederherstellung über Windows-Appverwaltung oder Store prüfen.'}
  if($Action -ne 'Preview' -and -not $Confirmed){throw 'Bestätigung erforderlich.'}
  if($Option -ceq 'reinstall' -and $Key -in 'WPFTweaksRemoveOneDrive','WPFTweaksRemoveEdge'){
   $product=if($Key -eq 'WPFTweaksRemoveEdge'){'Edge'}else{'OneDrive'}
   if(Get-TGFParityInstalledSoftware $product){return [pscustomobject]@{Success=$true;CanApply=$false;Message="$product ist bereits im Windows-Softwareinventar registriert. Keine Änderung.";Changed=$false}}
   $processName=if($product -eq 'Edge'){'msedge.exe'}else{'OneDrive.exe'}
   if(@(Get-CimInstance Win32_Process -Filter "Name='$processName'" -ErrorAction Stop).Count){throw "$product läuft noch. Vor der Installation den Zustand prüfen."}
   $id=Get-TGFParityReinstallId $Key
   $exe=Get-TGFParityWinGet
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;CanApply=$true;Message="$product fehlt im Softwareinventar. WinGet verwendet $id. Paketquelle und Lizenz können eine Bestätigung verlangen.";Changed=$false}}
   $p=Start-Process -FilePath $exe -ArgumentList @('install','--id',$id,'--exact','--source','winget','--no-upgrade') -PassThru -Wait -ErrorAction Stop
   try{$code=$p.ExitCode}finally{$p.Dispose()}
   $registered=Get-TGFParityInstalledSoftware $product
   if($code -ne 0){return [pscustomobject]@{Success=$false;Message="WinGet meldet Exitcode $code. Registrierung vorhanden: $registered. Vor Wiederholung prüfen.";Changed=$registered}}
   if(-not $registered){return [pscustomobject]@{Success=$false;Message='WinGet meldet Erfolg, aber keine eindeutige Windows-Registrierung wurde gefunden.';Changed=$false}}
   return [pscustomobject]@{Success=$true;Message="$product ist im Windows-Softwareinventar registriert.";Changed=$true}
  }
  if($Key -eq 'WPFTweaksRemoveOneDrive' -and $Option -ceq 'onesync'){
   $null=Get-TGFParityPolicyEnvironment -MinimumBuild 15063
   $start=Get-TGFParityOneSyncTemplate
   $plan=@(@{Path='HKLM:\SYSTEM\CurrentControlSet\Services\OneSyncSvc';Name='Start';Value=4;Kind='DWord';Exists=$true})
   $snapshot=Join-Path $script:Config.BackupPath 'TGF-WINUTIL-ONESYNC-TEMPLATE.clixml'
   $saved=Test-Path -LiteralPath $snapshot
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;HasBackup=$saved;CanApply=(!$saved -and $start -ne 4);Message="OneSyncSvc-Vorlage · Starttyp $start. Für künftige Benutzerinstanzen wird der Start deaktiviert. Mail- und Kontaktsynchronisierung können ausfallen. Laufende Instanzen und die Einstellung für verzögerten Start bleiben erhalten.";Changed=$false}}
   Assert-TGFWriteAccess
   $id='TGF-WINUTIL-ONESYNC-TEMPLATE'
   if($Action -eq 'Apply' -and (Test-Path -LiteralPath $snapshot)){throw 'Sicherung vorhanden. Zuerst zurücknehmen.'}
   if($Action -eq 'Apply' -and $start -eq 4){return [pscustomobject]@{Success=$true;CanApply=$false;Message='Vorlage ist bereits deaktiviert. Kein Originalzustand gesichert.';Changed=$false}}
   $null=New-Item -ItemType Directory -Path $script:Config.BackupPath -Force -ErrorAction Stop
   Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo:($Action -eq 'Undo')
   $after=Get-TGFParityOneSyncTemplate
   if($Action -eq 'Apply' -and $after -ne 4){throw 'OneSyncSvc-Rücklesen fehlgeschlagen.'}
   return [pscustomobject]@{Success=$true;Message="OneSyncSvc-Vorlage zurückgelesen: $after. Laufende Instanzen wurden nicht gestoppt.";Changed=$true}
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -in 'copilot-provisioned','office-provisioned'){
   $before=@(Get-TGFParityProvisioned $Option)
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;CanApply=($before.Count -gt 0);Message="$($before.Count) bereitgestellte Pakete. $($before.PackageName -join ', ') Die Bereitstellung für neue Konten wird entfernt. Bestehende Konten und deren App-Daten bleiben unverändert. Keine automatische Rücknahme.";Changed=$false}}
   Assert-TGFWriteAccess
   if(-not $before.Count){return [pscustomobject]@{Success=$true;CanApply=$false;Message='Paket ist nicht bereitgestellt.';Changed=$false}}
   foreach($p in $before){$null=Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop;$changed=$true}
   $after=@(Get-TGFParityProvisioned $Option)
   if($after.Count){throw 'Bereitgestelltes Paket weiterhin vorhanden. Ergebnis prüfen.'}
   return [pscustomobject]@{Success=$true;Message='Bereitstellung entfernt und erneut geprüft. Bestehende Konten bleiben unverändert.';Changed=$true}
  }
  if($Option -ceq 'policy' -and $Key -in 'WPFTweaksWidget','WPFTweaksRemoveOneDrive'){
   $widgets=$Key -eq 'WPFTweaksWidget'
   $null=Get-TGFParityPolicyEnvironment -MinimumBuild $(if($widgets){22000}else{15063})
   $path=if($widgets){'HKLM:\SOFTWARE\Policies\Microsoft\Dsh'}else{'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive'}
   $name=if($widgets){'AllowNewsAndInterests'}else{'DisableFileSyncNGSC'}
   $id=if($widgets){'TGF-WINUTIL-WIDGET-POLICY'}else{'TGF-WINUTIL-ONEDRIVE-POLICY'}
   $target=if($widgets){0}else{1}
   $plan=@(@{Path=$path;Name=$name;Value=$target;Kind='DWord';Exists=$true})
   $snapshot=Join-Path $script:Config.BackupPath "$id.clixml"
   $saved=Test-Path -LiteralPath $snapshot
   $current=Read-TGFRegistryValue $plan[0]
   $description=if($widgets){'Widgets werden für alle Konten abgeschaltet. Die App bleibt installiert.'}else{'OneDrive-Synchronisierung wird geräteweit blockiert. Nur online verfügbare Dateien können unzugänglich sein.'}
   if($Action -eq 'Preview' -and $saved){
    return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$true;Changed=$false;Message="Sicherung für $name vorhanden. Vor der Rücknahme prüft TGF auf fremde Änderungen. Aktueller Wert: $($current.Value)."}
   }
   if($Action -ne 'Undo' -and $current.Exists){throw 'Bestehende Richtlinie bleibt erhalten. Keine Änderung.'}
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;CanApply=$true;HasBackup=$false;Message=$description;Changed=$false}}
   Assert-TGFWriteAccess
   if($Action -eq 'Apply' -and $saved){throw 'Sicherung vorhanden. Zuerst zurücknehmen.'}
   $null=New-Item -ItemType Directory -Path $script:Config.BackupPath -Force -ErrorAction Stop
   if($widgets -and $Action -eq 'Apply'){
    # Some Windows builds grant access to Dsh but refuse this individual value.
    $denied=Invoke-TGFSerialized {
     if(Test-Path -LiteralPath $snapshot){throw 'Sicherung vorhanden. Zuerst zurücknehmen.'}
     try{
      $null=Invoke-TGFRegistryChangeCore -Id $id -Plan $plan -ExpectedBefore @($current)
      $false
     }catch{
      $rootError=$_.Exception.GetBaseException()
      if($rootError -isnot [ComponentModel.Win32Exception] -or $rootError.NativeErrorCode -ne 5 -or
         !(Test-Path -LiteralPath $snapshot -PathType Leaf) -or !(Test-TGFRegistryPlan @($current))){throw}
      # Only a verified, unchanged target may release this attempt's new snapshot.
      $null=Invoke-TGFRegistryChangeCore -Id $id -Plan $plan -Undo
      if(!(Test-TGFRegistryPlan @($current)) -or (Test-Path -LiteralPath $snapshot)){throw}
      $true
     }
    }
    if($denied){
     return [pscustomobject]@{Success=$false;Changed=$false;Protected=$true;HasBackup=$false;Message='Windows blockiert diese Widget-Richtlinie. Der Ausgangszustand ist bestätigt. Unter „Taskleiste öffnen“ kannst du die Schaltfläche für dein Konto ausblenden.'}
    }
   }else{Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo:($Action -eq 'Undo')}
   return [pscustomobject]@{Success=$true;Message=$(if($Action -eq 'Undo'){'Ursprüngliche Richtlinie wiederhergestellt und geprüft.'}else{'Richtlinie gesichert und zurückgelesen. '+$description});Changed=$true}
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -ceq 'edge-local-ai'){
   $null=Get-TGFParityPolicyEnvironment -MinimumBuild 22000
   $entries=@(Get-TGFParitySoftwareEntries Edge)
   $version=$null
   if($entries.Count -ne 1 -or -not [version]::TryParse([string]$entries[0].DisplayVersion,[ref]$version) -or $version.Major -lt 132){throw 'Microsoft Edge ab Version 132 muss eindeutig im Softwareinventar erkannt werden.'}
   $name='GenAILocalFoundationalModelSettings';$id='TGF-WINUTIL-EDGE-LOCAL-AI'
   $plan=@(@{Path='HKLM:\SOFTWARE\Policies\Microsoft\Edge';Name=$name;Value=1;Kind='DWord';Exists=$true})
   $user=@{Path='HKCU:\SOFTWARE\Policies\Microsoft\Edge';Name=$name}
   $snapshot=Join-Path $script:Config.BackupPath "$id.clixml"
   $saved=Test-Path -LiteralPath $snapshot
   $current=Read-TGFRegistryValue $plan[0]
   $userPolicy=Read-TGFRegistryValue $user
   if($userPolicy.Exists){throw 'Eine benutzerspezifische Edge-Richtlinie ist bereits gesetzt. Nichts ändern.'}
   $description='Edge ab Version 132: Die Richtlinie verhindert Download und lokale Inferenz des Edge-Basismodells. Ein bereits heruntergeladenes Modell wird von Edge gelöscht. Die Rücknahme stellt nur die Richtlinie wieder her; Edge kann das Modell später erneut herunterladen. CoreAI und andere Apps bleiben unverändert. Wirkung in Edge prüfen.'
   if($Action -eq 'Preview'){
    if($saved){return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$true;Changed=$false;Message=('Sicherung vorhanden. '+$description)}}
    if($current.Exists){throw 'Eine geräteweite Edge-Richtlinie ist bereits gesetzt. Nichts ändern.'}
    return [pscustomobject]@{Success=$true;CanApply=$true;HasBackup=$false;Changed=$false;Message=$description}
   }
   Assert-TGFWriteAccess
   if($Action -eq 'Apply' -and ($saved -or $current.Exists)){throw 'Eine Sicherung oder vorhandene Edge-Richtlinie verhindert die Änderung.'}
   if($Action -eq 'Undo' -and !$saved){throw 'Keine passende Edge-Richtliniensicherung vorhanden.'}
   $null=New-Item -ItemType Directory -Path $script:Config.BackupPath -Force -ErrorAction Stop
   Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo:($Action -eq 'Undo')
   return [pscustomobject]@{Success=$true;Changed=$true;Message=$(if($Action -eq 'Undo'){'Ursprüngliche Edge-Richtlinie wiederhergestellt und geprüft. Ein gelöschtes Modell wurde nicht wiederhergestellt.'}else{'Edge-Richtlinie gesichert und zurückgelesen. '+$description})}
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -in 'paint-cocreator','paint-fill','paint-image'){
   $name=switch($Option){'paint-cocreator'{'DisableCocreator'} 'paint-fill'{'DisableGenerativeFill'} 'paint-image'{'DisableImageCreator'}}
   $id='TGF-WINUTIL-'+$name
   $plan=@(@{Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint';Name=$name;Value=1;Kind='DWord';Exists=$true})
   $snapshot=Join-Path $script:Config.BackupPath "$id.clixml"
   $saved=Test-Path -LiteralPath $snapshot
   if($Action -ne 'Undo'){
    $current=Read-TGFRegistryValue $plan[0]
    if($saved -and $Action -eq 'Preview'){
     return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$true;Changed=$false;Message="Paint · $name. Sicherung vorhanden. Vor der Rücknahme prüft TGF den aktuellen Wert."}
    }
    $envInfo=Get-TGFParityAIPolicyEnvironment
    if($current.Exists){throw 'Eine Paint-Richtlinie ist bereits gesetzt. Sie bleibt erhalten.'}
   }
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;CanApply=$true;HasBackup=$false;Message="Paint-Richtlinie $name auf Windows $($envInfo.Build).$($envInfo.Revision) verfügbar. Gilt für alle Konten. Andere Paint-Funktionen bleiben erhalten.";Changed=$false}}
   Assert-TGFWriteAccess
   if($Action -eq 'Apply' -and $saved){throw 'Sicherung vorhanden. Zuerst zurücknehmen.'}
   $null=New-Item -ItemType Directory -Path $script:Config.BackupPath -Force -ErrorAction Stop
   Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo:($Action -eq 'Undo')
   return [pscustomobject]@{Success=$true;Message="Paint-Richtlinie $name gesichert und zurückgelesen.";Changed=$true}
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -in 'recall','fabric'){
   $original=if($Option -eq 'recall'){Get-TGFParityRecallState}else{Get-TGFParityFabricState}
   $target='Disabled'
   if($Action -eq 'Preview'){
    $hasSaved=Test-Path -LiteralPath (Get-TGFParityAIBackupPath $Option) -PathType Leaf
    $saved=if($hasSaved){Read-TGFParityAIBackup $Option}else{$null}
    $conflict=($saved -and $original -notin @($target,$saved.Original))
    $note=if($conflict){'Zustand extern geändert; Sicherung bleibt erhalten.'}elseif($saved){'Eigene Sicherung vorhanden.'}elseif($original -eq $target){'Bereits deaktiviert; kein Ausgangszustand gesichert.'}else{'Ausgangszustand wird vor der Änderung gesichert.'}
    return [pscustomobject]@{Success=$true;Message="$Option · aktueller Zustand $original. $note Beim Dienst wird nur der Starttyp geändert; Recall kann einen Neustart erfordern.";CanApply=(!$saved -and $original -ne $target);HasBackup=([bool]$saved -and -not $conflict);Changed=$false}
   }
   Assert-TGFWriteAccess
   if($Action -eq 'Undo'){
    $saved=Read-TGFParityAIBackup $Option
    if($original -ne $target -and $original -ne $saved.Original){throw 'Zustand extern geändert. Sicherung bleibt erhalten.'}
    $target=$saved.Original
   }else{
    if($original -eq $target){return [pscustomobject]@{Success=$true;Message='Option ist bereits deaktiviert. Kein ursprünglicher Zustand gesichert.';Changed=$false}}
    Save-TGFParityAIBackup $Option $original
    $saved=Read-TGFParityAIBackup $Option
    if($saved.Original -ne $original){throw 'Sicherung nicht bestätigt.'}
   }
   $check=if($Option -eq 'recall'){Get-TGFParityRecallState}else{Get-TGFParityFabricState}
   if($check -ne $original){throw 'Zustand zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
   if($check -ne $target){
    if($Option -eq 'recall'){
     $result=if($target -eq 'Disabled'){Disable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction Stop}else{Enable-WindowsOptionalFeature -Online -FeatureName 'Recall' -NoRestart -ErrorAction Stop}
    }else{
     $start=if($target -eq 'Auto'){'Automatic'}else{$target}
     Set-Service -Name 'WSAIFabricSvc' -StartupType $start -ErrorAction Stop
    }
    $changed=$true
   }
   $after=if($Option -eq 'recall'){Get-TGFParityRecallState}else{Get-TGFParityFabricState}
   if($after -ne $target){throw 'Rücklesen fehlgeschlagen oder Neustart ausstehend. Sicherung bleibt erhalten.'}
   if($Action -eq 'Undo'){Remove-TGFParityAIBackup $Option}
   return [pscustomobject]@{Success=$true;Message="$Option · $after bestätigt. Kein automatischer Neustart.";Changed=$changed}
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -eq 'ai-page'){
   $plan=@(@{Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer';Name='SettingsPageVisibility';Value='hide:aicomponents';Kind='String';Exists=$true})
   $state=Read-TGFRegistryValue $plan[0]
   $id='TGF-PARITY-AI-PAGE'
   $saved=Test-Path -LiteralPath (Join-Path $script:Config.BackupPath ($id+'.clixml'))
   if($Action -eq 'Preview'){
    return [pscustomobject]@{Success=$true;Message="Einstellungsseite für KI-Komponenten ausblenden. Gilt für alle Benutzer. Aktuell: $(if($state.Exists){$state.Value}else{'Windows-Standard'}). Andere Seitenrichtlinien werden nicht überschrieben.";CanApply=(!$saved -and !$state.Exists);HasBackup=$saved;Changed=$false}
   }
   Assert-TGFWriteAccess
   if($Action -eq 'Apply' -and ($saved -or $state.Exists)){throw 'Sicherung oder andere Seitenrichtlinie vorhanden.'}
   $null=Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo:($Action -eq 'Undo')
   return [pscustomobject]@{Success=$true;Changed=$true;Message='Seitenrichtlinie geändert und zurückgelesen.'}
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -eq 'notepad'){
   $plan=@(@{Path='HKLM:\SOFTWARE\Policies\WindowsNotepad';Name='DisableAIFeatures';Value=1;Kind='DWord';Exists=$true})
   $id='TGF-WINUTIL-NOTEPAD-AI'
   $path=Join-Path $script:Config.BackupPath ($id+'.clixml')
   $saved=Test-Path -LiteralPath $path
   $current=Read-TGFRegistryValue $plan[0]
   if($Action -eq 'Preview'){
    $scope='Editor-KI-Richtlinie für alle Konten. Windows 11 ab 22H2 und Editorversion 11.2503.16.0 oder neuer erforderlich.'
    if($saved){return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$true;Message=('TGF-Sicherung vorhanden. Vor der Rücknahme prüft TGF den aktuellen Wert. '+$scope);Changed=$false}}
    if($current.Exists){return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$false;Message=('Eine vorhandene Editor-Richtlinie bleibt erhalten. '+$scope);Changed=$false}}
    $null=Get-TGFParityPolicyEnvironment -MinimumBuild 22621
    return [pscustomobject]@{Success=$true;CanApply=$true;HasBackup=$false;Message=('Ziel: DisableAIFeatures=1. '+$scope);Changed=$false}
   }
   Assert-TGFWriteAccess
   if($Action -eq 'Apply'){
    $null=Get-TGFParityPolicyEnvironment -MinimumBuild 22621
    if($saved -or $current.Exists){throw 'Sicherung oder vorhandene Editor-Richtlinie verhindert die Änderung.'}
   }elseif(!$saved){throw 'Keine passende Editor-Richtliniensicherung vorhanden.'}
   Invoke-TGFSerialized {
    $current=Read-TGFRegistryValue $plan[0];$saved=Test-Path -LiteralPath $path
    if($Action -eq 'Apply' -and ($saved -or $current.Exists)){throw 'Sicherung oder vorhandene Editor-Richtlinie verhindert die Änderung.'}
    if($Action -eq 'Undo' -and !$saved){throw 'Keine passende Editor-Richtliniensicherung vorhanden.'}
    $null=New-Item -ItemType Directory -Path $script:Config.BackupPath -Force -ErrorAction Stop
    $null=Invoke-TGFRegistryChangeCore -Id $id -Plan $plan -Undo:($Action -eq 'Undo')
   }
   return [pscustomobject]@{Success=$true;Message=$(if($Action -eq 'Undo'){'Ursprüngliche Editor-Richtlinie wiederhergestellt und geprüft.'}else{'Editor-KI-Richtlinie gesichert und zurückgelesen.'});Changed=$true}
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -ceq 'coreai-off'){
   . (Join-Path $PSScriptRoot 'CoreAiControl.ps1')
   return Invoke-TGFCoreAiControl -Action $Action -Confirmed:$Confirmed
  }
  if($Key -eq 'WPFTweaksWindowsAI' -and $Option -ceq 'coreai'){
   if($Action -ne 'Preview'){throw 'CoreAI-Diagnose verändert das Paket nicht. Die separate Statusoption muss gewählt werden.'}
   $packages=@(Get-AppxPackage -Name 'MicrosoftWindows.Client.CoreAI' -ErrorAction Stop|Where-Object {$_.Name -ceq 'MicrosoftWindows.Client.CoreAI' -and -not $_.IsResourcePackage})
   if(@($packages|Where-Object {$_.PublisherId -cne 'cw5n1h2txyewy'}).Count){throw 'CoreAI-Paketidentität ist nicht eindeutig Microsoft zugeordnet.'}
   $status=if(!$packages.Count){'Im aktuellen Konto wurde kein CoreAI-Paket gefunden.'}elseif(@($packages|Where-Object {$_.NonRemovable -or [string]$_.SignatureKind -ceq 'System'}).Count){'Windows meldet CoreAI als systemgeschützt oder nicht entfernbar.'}else{'CoreAI ist vorhanden; eine verlässliche vollständige Entfernbarkeit ist nicht belegt.'}
   $message=$status+[Environment]::NewLine+'Diese Diagnose lässt CoreAI unverändert. Die separate Option coreai-off prüft den Windows-Paketstatus; Windows kann sie ablehnen. Cocreator, generatives Füllen und Image Creator lassen sich auf unterstützten Systemen für Paint einzeln einschränken; diese Richtlinien betreffen nur Paint.'
   return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$false;Changed=$false;Message=$message}
  }
  if($Key -in 'WPFTweaksWidget','WPFTweaksWindowsAI'){
   if(($Key -eq 'WPFTweaksWidget' -and $Option -notin '','current','allusers') -or ($Key -eq 'WPFTweaksWindowsAI' -and $Option -notin '','copilot','copilot-allusers','office-allusers')){throw 'Unbekannte App-Option.'}
   $allUsers=($Option -in 'allusers','copilot-allusers','office-allusers')
   if($allUsers -and $Action -ne 'Preview'){Assert-TGFWriteAccess}
   $names=if($Key -eq 'WPFTweaksWidget'){@('MicrosoftWindows.Client.WebExperience','Microsoft.WidgetsPlatformRuntime')}elseif($Option -eq 'office-allusers'){@('Microsoft.MicrosoftOfficeHub')}else{@('Microsoft.Copilot')}
   $packages=@(foreach($name in $names){Test-TGFParityAppx $name -AllUsers:$allUsers})
   $scope=if($allUsers){'alle Konten'}else{'das aktuelle Konto'}
   if($Action -eq 'Preview' -and !$packages.Count){return [pscustomobject]@{Success=$true;Message="Für $scope sind keine passenden Pakete vorhanden.";Changed=$false;CanApply=$false}}
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Message="$($names -join ', ') · $($packages.Count) bestätigte Pakete für $scope. $($packages.PackageFullName -join ', '). App-Daten können verloren gehen; bereitgestellte Pakete bleiben bestehen.";Changed=$false;CanApply=($packages.Count -gt 0)}}
   if(-not $packages.Count){return [pscustomobject]@{Success=$true;Message="Kein passendes Paket für $scope vorhanden.";Changed=$false}}
   foreach($p in $packages){Remove-AppxPackage -Package $p.PackageFullName -AllUsers:$allUsers -ErrorAction Stop;$changed=$true}
   $after=@(foreach($name in $names){Get-TGFSoftwareAppx $name -AllUsers:$allUsers})
   if($after.Count){throw 'Paket weiterhin vorhanden. Ergebnis in Windows prüfen.'}
   return [pscustomobject]@{Success=$true;Message="Paket für $scope entfernt und Status erneut gelesen.";Changed=$true}
  }
  if($Key -eq 'WPFTweaksRemoveEdge'){
   $entries=@(Get-TGFParitySoftwareEntries Edge)
   if(!$entries.Count){return [pscustomobject]@{Success=$true;Message='Microsoft Edge im Windows-Softwareinventar nicht gefunden.';Changed=$false;CanApply=$false}}
   if($entries.Count -ne 1){throw 'Mehrere Edge-Installationen registriert. Prüfe die installierten Apps in Windows.'}
   $entry=$entries[0]
   if(!$Option){$Option='WinGet'}
   if($Option -cnotin 'WinGet','Registrierte Deinstallation'){throw 'Unbekannte Edge-Deinstallation.'}
   if($entry.NoRemove){
    return [pscustomobject]@{Success=($Action -eq 'Preview');CanApply=$false;Message="Windows hat die Deinstallation von Edge $($entry.DisplayVersion) gesperrt (NoRemove). Prüfe Einstellungen → Apps → Installierte Apps.";Changed=$false}
   }
   $directSetup=$false;$directMsi=$false;$verifiedSetup=$false
   if($Option -ceq 'WinGet'){
    $exe=Get-TGFParityWinGet
    $arguments=@('uninstall','--id','Microsoft.Edge','--exact','--source','winget')
    $note='WinGet benötigt eine erreichbare Paketquelle.'
    if($Action -eq 'Apply' -and $entry.WindowsInstaller -ne 1 -and $entry.UninstallString){
     # WinGet remains usable for other registrations. They do not qualify for code 19.
     try{
      $registeredSetup=Get-TGFParityEdgeUninstaller $entry
      $verifiedSetup=$registeredSetup.Kind -ceq 'Setup' -and (Test-Path -LiteralPath (Join-Path (Get-TGFParityEdgeBase) 'msedge.exe') -PathType Leaf -ErrorAction Stop)
     }catch{$verifiedSetup=$false}
    }
   }else{
    $setup=Get-TGFParityEdgeUninstaller $entry
    $exe=$setup.Exe
    $arguments=$setup.Arguments
    $directSetup=($setup.Kind -ceq 'Setup');$directMsi=($setup.Kind -ceq 'MSI')
    $note='Das registrierte, signierte Microsoft-Setup startet direkt.'
   }
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Message="Edge $($entry.DisplayVersion) entfernen. $note Schließe vorher alle Edge-Fenster.";Changed=$false;CanApply=$true}}
   $since=[DateTime]::UtcNow
   $p=Start-Process -FilePath $exe -ArgumentList $arguments -PassThru -Wait -ErrorAction Stop
   try{$code=$p.ExitCode;$processNumber=$p.Id}finally{$p.Dispose()}
   $changed=$true
   $confirmedSetup=$verifiedSetup -and $code -eq -1978335184 -and (Test-TGFEdgeWinGetOutcome -ProcessNumber $processNumber -SinceUtc $since)
   return Get-TGFParityRemovalResult -Product Edge -ExitCode $code -WinGetSetupConfirmed:$confirmedSetup -RegisteredEdgeSetup:$directSetup -RegisteredEdgeMsi:$directMsi
  }
  if($Key -eq 'WPFTweaksRemoveOneDrive'){
   if($Option -cnotin '','uninstall'){throw 'Unbekannte OneDrive-Option.'}
   if(-not (Get-TGFParityInstalledSoftware OneDrive)){return [pscustomobject]@{Success=$true;Message='OneDrive im Windows-Softwareinventar nicht gefunden.';Changed=$false;CanApply=$false}}
   $exe=Get-TGFParityOneDriveUninstaller
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Message='Signierte Microsoft-OneDriveSetup-Datei gefunden. Windows-Deinstallation wird nach Bestätigung gestartet.';Changed=$false}}
   $p=Start-Process -FilePath $exe -ArgumentList '/uninstall' -PassThru -Wait -ErrorAction Stop
   try{$code=$p.ExitCode}finally{$p.Dispose()}
   $changed=$true
   return Get-TGFParityRemovalResult -Product OneDrive -ExitCode $code
  }
  if($Option -ceq 'download'){
   if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Message='O&O ShutUp10 wird direkt von dl5.oo-software.com heruntergeladen und vor dem Start auf Signatur und Produktidentität geprüft.';Changed=$false}}
   $exe=Get-TGFParityOfficialDownload
   $null=Start-Process -FilePath $exe -PassThru -ErrorAction Stop
   return [pscustomobject]@{Success=$true;Message="Signierte Herstellerdatei gestartet. Lokale Datei: $exe";Changed=$false}
  }
  if(-not $Option){throw 'Bitte vorhandene O&O-ShutUp10++-EXE auswählen.'}
  $exe=Test-TGFParitySignature -Path $Option -Publisher '(?i)(^|,\s*)O=O&O Software GmbH(,|$)' -Product '(?i)ShutUp10'
  if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Message='Signierte O&O-ShutUp10++-Datei bestätigt.';Changed=$false}}
  $null=Start-Process -FilePath $exe -PassThru -ErrorAction Stop
  return [pscustomobject]@{Success=$true;Message='O&O ShutUp10++ gestartet. Änderungen werden dort separat gesteuert.';Changed=$false}
 }catch{[pscustomobject]@{Success=$false;Message=$_.Exception.Message;Changed=$changed}}
}
