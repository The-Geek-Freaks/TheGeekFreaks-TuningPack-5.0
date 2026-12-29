#Requires -Version 5.1
# Standalone vendor releases. Never pass a vendor hash or an override to WinGet.
# Check the complete download and extracted file. HxD is the exact unsigned WinGet archive.
function Get-TGFVendorPackage {
 param([Parameter(Mandatory)][string]$Id)
 switch -CaseSensitive ($Id){
  # https://github.com/microsoft/winget-pkgs/blob/master/manifests/m/MHNexus/HxD/2.5/MHNexus.HxD.installer.yaml
  'MHNexus.HxD' {return [pscustomobject]@{
   Id=$Id;Name='HxD';Version='2.5';Portable=$false;FileName='HxDSetup.exe'
   Url='https://download.fileeagle.com/files/2021/10/HxDSetup.zip';Bytes=3348036
   SHA256='5065041C7B03C24B9533A5B32B33DB58F2B4924CD84BED41834FF2DB51C1CB7C'
   FileHash='DCCFA4B16AA79E273CC7FFC35493C495A7FD09F92A4B790F2DC41C65F64D5378'
   Signer='';Mirror=$true
  }}
  'AIMP.AIMP' {return [pscustomobject]@{
   Id=$Id;Name='AIMP';Version='5.40.2732';Portable=$false;FileName='AIMP-5.40.2732.exe'
   Url='https://aimp.ru/files/desktop/builds/aimp_5.40.2732_w64.exe';Bytes=21989176
   SHA256='D4203429C334B794F2726208141A3934222CAD57CDB8436E7CD93CB6F6295484';FileHash='D4203429C334B794F2726208141A3934222CAD57CDB8436E7CD93CB6F6295484'
   Signer='860327AAB0DA9C08AFDD8B6C762CB6AFEEB362BF'
  }}
  'ES-DE.EmulationStation-DE' {return [pscustomobject]@{
   Id=$Id;Name='ES-DE';Version='3.5.0';Portable=$false;FileName='ES-DE-3.5.0-x64.exe'
   Url='https://packages.es-de.org/release/3.5.0/ES-DE_3.5.0-x64.exe';Bytes=122119184
   SHA256='D673FC0B7AF87B537D71EABCE7C1BB28EDA39AE025B7F99122DDD94217EBE909';FileHash='D673FC0B7AF87B537D71EABCE7C1BB28EDA39AE025B7F99122DDD94217EBE909'
   Signer='6DC8CB4D9C3D33246F4951D2B9A844D6B93F397B'
  }}
  'TeamSpeakSystems.TeamSpeakClient.Beta.6' {return [pscustomobject]@{
   Id=$Id;Name='TeamSpeak';Version='6.0.0-beta5.3';Portable=$false;FileName='TeamSpeak-6-beta5.3.msi'
   Url='https://files.teamspeak-services.com/pre_releases/client/6.0.0-beta5.3/teamspeak-client.msi';Bytes=214994944
   SHA256='E591B16FF3CD7A1B7856EAC02A532DACA86B480FAB6562945B48157DCF46A7B7';FileHash='E591B16FF3CD7A1B7856EAC02A532DACA86B480FAB6562945B48157DCF46A7B7'
   Signer='D0256BEDE7AA0F98F1C77634911492AF80C83513'
  }}
  'Tonec.InternetDownloadManager' {return [pscustomobject]@{
   Id=$Id;Name='Internet Download Manager';Version='6.43 build 21';Portable=$false;FileName='idman643build21.exe'
   Url='https://download.internetdownloadmanager.com/idman643build21.exe';Bytes=12565904
   SHA256='8BE8F81888E387AB4A801E9012339E1E254295FD6377197CE56AFA1EF374131C';FileHash='8BE8F81888E387AB4A801E9012339E1E254295FD6377197CE56AFA1EF374131C'
   Signer='A981553534E647B89ED7CFA9783E1CF9EEC0C353'
  }}
  'VirtualDesktop.Streamer' {return [pscustomobject]@{
   Id=$Id;Name='Virtual Desktop Streamer';Version='1.34.26';Portable=$false;FileName='VirtualDesktop.Streamer.Setup.exe'
   Url='https://files.vrdesktop.net/files/VirtualDesktop.Streamer.Setup.exe';Bytes=78149584
   SHA256='1034B427785A3474DC6273EE0C3D4A7AF8DC0EF782D0DDF8D20B001F3E677256';FileHash='1034B427785A3474DC6273EE0C3D4A7AF8DC0EF782D0DDF8D20B001F3E677256'
   Signer='BD5BABAEB670B978F5D1CD46C88615253E6D4DDA'
  }}
  'Microsoft.Sysinternals.ProcessExplorer' {return [pscustomobject]@{
   Id=$Id;Name='Process Explorer';Version='17.22';Portable=$true;FileName='procexp64.exe'
   Url='https://download.sysinternals.com/files/ProcessExplorer.zip';Bytes=4365729
   SHA256='6DE3A2E79344720EADB5751817D5EAA35B8FDD5541FBC25E08F21F69E3884A22';FileHash='D5A3D8ED5EF2F50920CC36CE53C722C1CDFE25860223D4CFD8A03A081D0455FF'
   Signer='AB172913A2960A224809EE8A0C371CD47A079B72'
  }}
 }
}
function Get-TGFVendorMessage {
 param([string]$De,[string]$En)
 if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){return $En}
 $De
}
function Assert-TGFVendorLocation {
 param([string]$Path)
 $root=[Environment]::GetFolderPath('LocalApplicationData')
 $full=[IO.Path]::GetFullPath($Path)
 if(!$root -or !$full.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or $full -ine $Path){throw 'Invalid download location.'}
 for($p=[IO.DirectoryInfo]::new($full);$p -and $p.FullName.Length -ge $root.Length;$p=$p.Parent){
  if($p.Exists -and ($p.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Linked download folder.'}
 }
}
function Assert-TGFVendorSignature {
 param($Package,[string]$Path)
 $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash -cne $Package.FileHash){
  throw (Get-TGFVendorMessage 'Die Prüfsumme stimmt nicht mit der freigegebenen Version überein.' 'The file does not match the approved version.')
 }
 $sig=Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop
 if($Package.Id -ceq 'MHNexus.HxD' -and $Package.Mirror -eq $true -and $sig.Status -eq 'NotSigned'){return}
 if(!$Package.Signer -or $sig.Status -ne 'Valid' -or $sig.SignerCertificate.Thumbprint -cne $Package.Signer){
  throw (Get-TGFVendorMessage 'Die Herstellersignatur konnte nicht bestätigt werden.' 'The vendor signature could not be verified.')
 }
}
function Save-TGFVendorPackage {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Id)
 $ErrorActionPreference='Stop'
 $pkg=Get-TGFVendorPackage $Id
 if(!$pkg){throw (Get-TGFVendorMessage 'Keine geprüfte Herstellerquelle.' 'No verified vendor source.')}
 if(![Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64'){throw 'Windows x64 required.'}
 if($pkg.Portable -and [Environment]::OSVersion.Version.Build -lt 22000 -and [int](Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' CurrentBuildNumber) -lt 22000){throw 'Process Explorer 17.22 requires Windows 11 or later.'}
 $root=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'TGF5\Downloads'
 $dir=Join-Path $root ([guid]::NewGuid().ToString('N'))
 Assert-TGFVendorLocation $dir
 $null=[IO.Directory]::CreateDirectory($dir)
 Assert-TGFVendorLocation $dir
 $part=Join-Path $dir 'vendor.part'
 $target=Join-Path $dir $pkg.FileName
 $complete=$false
 try{
  $request=[Net.HttpWebRequest]::Create([uri]$pkg.Url)
  $request.AllowAutoRedirect=$false
  $request.Timeout=45000
  $request.ReadWriteTimeout=45000
  $request.UserAgent='TGF-Tuning-Pack/5.0'
  $response=$request.GetResponse()
  try{
   if([int]$response.StatusCode -ne 200 -or ($response.ContentLength -ge 0 -and $response.ContentLength -ne $pkg.Bytes)){throw (Get-TGFVendorMessage 'Die Herstellerdatei hat sich geändert. Download gestoppt.' 'The vendor file changed. Download stopped.')}
   $source=$response.GetResponseStream()
   $stream=[IO.File]::Open($part,'CreateNew','Write','None')
   try{
    $buf=New-Object byte[] 131072
    $clock=[Diagnostics.Stopwatch]::StartNew()
    while(($n=$source.Read($buf,0,$buf.Length)) -gt 0){
     if($clock.Elapsed.TotalMinutes -gt 10 -or ($stream.Length+$n) -gt $pkg.Bytes){throw 'Download limit exceeded.'}
     $stream.Write($buf,0,$n)
    }
    if($stream.Length -ne $pkg.Bytes){throw 'Incomplete download.'}
   }finally{$stream.Dispose();$source.Dispose()}
  }finally{$response.Dispose()}
  if((Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash -cne $pkg.SHA256){throw (Get-TGFVendorMessage 'Prüfsumme der Herstellerdatei abweichend. Download verworfen.' 'Vendor checksum mismatch. Download discarded.')}
  if($pkg.Portable -or $pkg.Mirror){
   Add-Type -AssemblyName System.IO.Compression.FileSystem
   $archive=[IO.Compression.ZipFile]::OpenRead($part)
   try{
    $entry=@($archive.Entries|Where-Object FullName -ceq $pkg.FileName)
    if($entry.Count -ne 1 -or $entry[0].Length -gt 20MB){throw 'Invalid application archive.'}
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry[0],$target)
   }finally{$archive.Dispose()}
  }else{[IO.File]::Move($part,$target)}
  Assert-TGFVendorSignature $pkg $target
  # The shell must apply Windows download protections even to a verified file.
  Set-Content -LiteralPath $target -Stream Zone.Identifier -Value @('[ZoneTransfer]','ZoneId=3',('HostUrl='+$pkg.Url)) -Encoding ASCII -ErrorAction Stop
  $complete=$true
  [pscustomobject]@{Id=$Id;File=$target;Portable=$pkg.Portable;Version=$pkg.Version;Mirror=[bool]$pkg.Mirror}
 }finally{
  Assert-TGFVendorLocation $dir
  if([IO.File]::Exists($part)){[IO.File]::Delete($part)}
  if(!$complete){
   if([IO.File]::Exists($target)){[IO.File]::Delete($target)}
   if([IO.Directory]::Exists($dir) -and ![IO.Directory]::GetFileSystemEntries($dir).Length){[IO.Directory]::Delete($dir)}
  }
 }
}
function Start-TGFVendorPackage {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Id,[Parameter(Mandatory)][string]$File,[switch]$Confirmed)
 if(!$Confirmed){throw (Get-TGFVendorMessage 'Bestätigung erforderlich.' 'Confirmation required.')}
 $pkg=Get-TGFVendorPackage $Id
 $root=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'TGF5\Downloads'
 $dir=[IO.Path]::GetDirectoryName($File)
 if(!$pkg -or !$dir -or [IO.Path]::GetDirectoryName($dir) -ine $root -or [IO.Path]::GetFileName($dir) -cnotmatch '\A[0-9a-f]{32}\z' -or [IO.Path]::GetFileName($File) -cne $pkg.FileName){throw 'Invalid vendor download.'}
 Assert-TGFVendorLocation $dir
 $locked=[IO.File]::Open($File,'Open','Read','Read')
 try{
  Assert-TGFVendorSignature $pkg $File
  if($pkg.Portable){Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList ('"'+$dir+'"') -ErrorAction Stop}
  else{Start-Process -FilePath $File -WorkingDirectory $dir -ErrorAction Stop}
 }finally{$locked.Dispose()}
}
