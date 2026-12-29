#Requires -Version 5.1
# Explicit online action, pinned to Microsoft winget-cli v1.30.320.
$script:TGFWinGetBootstrapVersion=[version]'1.30.320.0'
$script:TGFWinGetBootstrapBase='https://github.com/microsoft/winget-cli/releases/download/v1.30.320/'
$script:TGFWinGetBundle='Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle'
$script:TGFWinGetBundleSha='B2E5161A4E767B18965712A709DDB1B9C01E277A315DEB0E125637FA2E627A3C'
$script:TGFWinGetDependencySha='30201A7A84D2204EC2F22729794F86F726CDE5C6F33437D1E54A2BC113B500A0'
$script:TGFWinGetDependencies=@('Microsoft.VCLibs.140.00_14.0.33519.0_x64.appx','Microsoft.VCLibs.140.00.UWPDesktop_14.0.33728.0_x64.appx','Microsoft.WindowsAppRuntime.1.8_8000.616.304.0_x64.appx')
function Get-TGFWinGetBootstrapState {
 try{
  if([IntPtr]::Size -ne 8 -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64'){throw 'Nur Windows x64 wird unterstützt.'}
  $found=@(Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction Stop|Where-Object {$_.PublisherId -eq '8wekyb3d8bbwe' -and !$_.IsResourcePackage -and !$_.IsFramework})
  if($found.Count -gt 1){throw 'App-Installer-Inventar ist nicht eindeutig.'}
  $p=$found|Select-Object -First 1
  if($p){$version=[version]$p.Version;$status=[string]$p.Status}else{$version=$null;$status='Nicht installiert'}
  [pscustomobject]@{Known=$true;Installed=[bool]$p;Version=$version;Status=$status;Error=''}
 }catch{[pscustomobject]@{Known=$false;Installed=$false;Version=$null;Status='Unbekannt';Error=$_.Exception.Message}}
}
function Get-TGFWinGetBootstrapFileHash {param([string]$Path) (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash}
function Test-TGFWinGetBootstrapSignature {
 param([string]$Path)
 $sig=Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop
 return ($sig.Status -eq 'Valid' -and $sig.SignerCertificate -and $sig.SignerCertificate.Subject -match '(?i)(^|,)\s*O\s*=\s*Microsoft Corporation\s*(,|$)')
}
function Save-TGFWinGetBootstrapDownload {
 param([string]$Name,[string]$Destination,[long]$Limit)
 if($Name -cnotin @($script:TGFWinGetBundle,'DesktopAppInstaller_Dependencies.zip')){throw 'Unbekannte Download-Datei.'}
 $uri=[uri]($script:TGFWinGetBootstrapBase+$Name)
 for($hop=0;$hop -lt 6;$hop++){
  if($uri.Scheme -cne 'https' -or $uri.UserInfo -or $uri.Port -ne 443 -or $uri.Host -cnotin @('github.com','release-assets.githubusercontent.com','objects.githubusercontent.com','github-releases.githubusercontent.com')){throw 'Download-Weiterleitung ist nicht erlaubt.'}
  $req=[Net.HttpWebRequest]::Create($uri);$req.AllowAutoRedirect=$false;$req.Timeout=30000;$req.ReadWriteTimeout=30000;$req.UserAgent='TGF-Tuning-Pack/5.0';$req.Method='GET'
  $response=$null
  try{
   $response=[Net.HttpWebResponse]$req.GetResponse()
   if([int]$response.StatusCode -in 301,302,303,307,308){$location=$response.Headers['Location'];if(!$location){throw 'Weiterleitung ohne Ziel.'};$uri=[uri]::new($uri,$location);continue}
   if([int]$response.StatusCode -ne 200 -or ($response.ContentLength -gt $Limit)){throw 'Ungültige Downloadgröße oder Antwort.'}
   $stream=$response.GetResponseStream();$file=[IO.File]::Open($Destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$buffer=New-Object byte[] 65536;$total=0L;$clock=[Diagnostics.Stopwatch]::StartNew();while(($read=$stream.Read($buffer,0,$buffer.Length)) -gt 0){$total+=$read;if($total -gt $Limit -or $clock.Elapsed.TotalMinutes -gt 10){throw 'Downloadlimit überschritten.'};$file.Write($buffer,0,$read)};if(!$total -or ($response.ContentLength -ge 0 -and $total -ne $response.ContentLength)){throw 'Download unvollständig.'};$file.Flush($true)}finally{$file.Dispose();$stream.Dispose()}
   return
  }finally{if($response){$response.Dispose()}}
 }
 throw 'Zu viele Weiterleitungen.'
}
function Expand-TGFWinGetBootstrapDependencies {
 param([string]$Archive,[string]$Directory)
 Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
 $zip=[IO.Compression.ZipFile]::OpenRead($Archive)
 try{
  $result=@();$total=0L
  foreach($name in $script:TGFWinGetDependencies){
   $entry=@($zip.Entries|Where-Object {$_.FullName.Replace('\','/') -ceq ('x64/'+$name)})
   if($entry.Count -ne 1 -or $entry[0].Length -le 0 -or $entry[0].Length -gt 150MB -or (($entry[0].ExternalAttributes -shr 16) -band 0xF000) -eq 0xA000){throw 'Abhängigkeit fehlt, ist doppelt oder ungültig.'}
   $total+=$entry[0].Length;if($total -gt 300MB){throw 'Abhängigkeiten zu groß.'}
   $path=Join-Path $Directory $name;$source=$entry[0].Open();$dest=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$source.CopyTo($dest);$dest.Flush($true)}finally{$dest.Dispose();$source.Dispose()}
   if((Get-Item -LiteralPath $path).Length -ne $entry[0].Length -or !(Test-TGFWinGetBootstrapSignature $path)){throw 'Microsoft-Signatur einer Abhängigkeit ist ungültig.'}
   $result+=$path
  }
  return $result
 }finally{$zip.Dispose()}
}
function Install-TGFWinGetBootstrapPackage {
 param([string]$Bundle,[string[]]$Dependencies)
 foreach($path in $Dependencies){
  $filename=[IO.Path]::GetFileName($path)
  if($filename -cnotin $script:TGFWinGetDependencies -or $filename -cnotmatch '^([^_]+)_([^_]+)_x64\.appx$'){throw 'Unbekannte Abhängigkeit.'}
  $name=$Matches[1];$required=[version]$Matches[2]
  $installed=@(Get-AppxPackage -Name $name -ErrorAction Stop|Where-Object {$_.PublisherId -eq '8wekyb3d8bbwe' -and $_.Architecture -eq 'X64' -and $_.Status -eq 'Ok' -and [version]$_.Version -ge $required})
  if(-not $installed.Count){Add-AppxPackage -Path $path -ErrorAction Stop}
 }
 Add-AppxPackage -Path $Bundle -ErrorAction Stop
}
function Get-TGFWinGetBootstrapTempRoot { Get-Item -LiteralPath ([IO.Path]::GetTempPath()) -Force -ErrorAction Stop }
function Remove-TGFWinGetBootstrapFiles {
 param([string]$Directory)
 $dir=Get-Item -LiteralPath $Directory -Force -ErrorAction Stop
 if(!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $dir.Name -notmatch '^TGF-WinGet-[a-f0-9]{32}$'){throw 'Ungültiger Arbeitsordner.'}
 $allowed=@($script:TGFWinGetBundle,'DesktopAppInstaller_Dependencies.zip')+$script:TGFWinGetDependencies
 $entries=@(Get-ChildItem -LiteralPath $dir.FullName -Force -ErrorAction Stop)
 foreach($entry in $entries){if($entry.PSIsContainer -or ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $entry.Name -cnotin $allowed){throw 'Unerwarteter Inhalt bleibt im Arbeitsordner erhalten.'}}
 foreach($entry in $entries){[IO.File]::Delete($entry.FullName)}
 [IO.Directory]::Delete($dir.FullName,$false)
}
function Invoke-TGFWinGetBootstrap {
 [CmdletBinding()]param([Parameter(Mandatory)][ValidateSet('Preview','Apply')][string]$Action,[switch]$Confirmed)
 $dir=$null;$result=$null;$attempted=$false
 try{
  $state=Get-TGFWinGetBootstrapState
  if(!$state.Known){throw "App Installer nicht eindeutig lesbar. $($state.Error)"}
  if($state.Installed -and $state.Version -ge $script:TGFWinGetBootstrapVersion){return [pscustomobject]@{Success=$true;Changed=$false;CanApply=$false;Message="App Installer $($state.Version) ist bereits aktuell oder neuer. Keine Herabstufung."}}
  if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Changed=$false;CanApply=$true;Message="App Installer $($state.Status) $($state.Version). Microsoft-Paket $script:TGFWinGetBootstrapVersion und drei Abhängigkeiten werden nach Bestätigung heruntergeladen. Microsoft-Paketbedingungen gelten."}}
  if(!$Confirmed){throw 'Ausdrückliche Bestätigung erforderlich.'}
  $temp=Get-TGFWinGetBootstrapTempRoot
  if(!$temp.PSIsContainer -or ($temp.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Temporärer Ordner nicht eindeutig.'}
  $dir=Join-Path $temp.FullName ('TGF-WinGet-'+[guid]::NewGuid().ToString('N'))
  if(Test-Path -LiteralPath $dir){throw 'Arbeitsordner existiert bereits.'};[void][IO.Directory]::CreateDirectory($dir)
  $bundle=Join-Path $dir $script:TGFWinGetBundle;$archive=Join-Path $dir 'DesktopAppInstaller_Dependencies.zip'
  Save-TGFWinGetBootstrapDownload -Name $script:TGFWinGetBundle -Destination $bundle -Limit 900MB
  Save-TGFWinGetBootstrapDownload -Name 'DesktopAppInstaller_Dependencies.zip' -Destination $archive -Limit 350MB
  if((Get-TGFWinGetBootstrapFileHash $bundle) -cne $script:TGFWinGetBundleSha -or (Get-TGFWinGetBootstrapFileHash $archive) -cne $script:TGFWinGetDependencySha){throw 'Microsoft-Dateiprüfsumme stimmt nicht überein.'}
  if(!(Test-TGFWinGetBootstrapSignature $bundle)){throw 'Microsoft-Signatur des App Installers ist ungültig.'}
  $dependencies=@(Expand-TGFWinGetBootstrapDependencies -Archive $archive -Directory $dir)
  if($dependencies.Count -ne 3){throw 'Drei geprüfte Abhängigkeiten erforderlich.'}
  $current=Get-TGFWinGetBootstrapState
  if(!$current.Known -or ($current.Installed -and $current.Version -ge $script:TGFWinGetBootstrapVersion)){throw 'App Installer wurde zwischenzeitlich geändert oder ist bereits aktuell.'}
  $attempted=$true
  Install-TGFWinGetBootstrapPackage -Bundle $bundle -Dependencies $dependencies
  $after=Get-TGFWinGetBootstrapState
  if(!$after.Known -or !$after.Installed -or $after.Version -lt $script:TGFWinGetBootstrapVersion -or $after.Status -ne 'Ok'){throw 'Installation wurde im Paketstatus nicht bestätigt. Windows-App-Installer prüfen.'}
  $result=[pscustomobject]@{Success=$true;Changed=$true;CanApply=$false;Message="App Installer $($after.Version) ist im aktuellen Konto registriert. WinGet-Quellen und Anwendungen wurden nicht geprüft."}
 }catch{$result=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;MayHaveChanged=$attempted;Message=($_.Exception.Message+$(if($attempted){' Die Installation wurde gestartet. Der tatsächliche Paketstatus muss überprüft werden.'}else{''}))}}
 finally{if($dir -and (Test-Path -LiteralPath $dir)){try{Remove-TGFWinGetBootstrapFiles -Directory $dir}catch{$result=[pscustomobject]@{Success=$false;Changed=if($result){$result.Changed}else{$false};CanApply=$false;Message="$(if($result){$result.Message}) Arbeitsordner blieb erhalten: $dir. $($_.Exception.Message)"}}}}
 return $result
}
