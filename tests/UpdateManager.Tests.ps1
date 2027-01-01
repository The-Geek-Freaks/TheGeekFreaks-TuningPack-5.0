$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\UpdateManager.ps1')
function Get-TGFNativeOffer {
 [pscustomobject]@{available=$false;current='5.0.2';version='5.0.2';commit=('a'*40);id=('b'*64);digest=('sha256:'+'a'*64);asset='TGF-Tuning-Pack-5.0.2.zip';size=1}
}
# ModuleRoot only influences the optional marker lookup; no files are written.
$script:ModuleRoot=Join-Path $env:TEMP ('tgf-no-marker-'+[guid]::NewGuid().ToString('N'))
$r=Get-TGFUpdateInfo
if(!$r.Success -or $r.Status -ne 'unknown' -or $r.UpdateAvailable){throw ($r | ConvertTo-Json -Compress)}
if((Start-TGFUpdate -UpdateInfo $r).Success){throw 'Automatic update must remain disabled'}
if((Start-TGFUpdate -UpdateInfo $r -Force -Directory $env:TEMP).Success){throw 'Force must not replace confirmation'}
$preview=Start-TGFUpdate -UpdateInfo $r -DryRun
if(!$preview.Success -or $preview.Changed -or $preview.Checksum -cne $r.Checksum){throw 'Update preview'}
if((Invoke-TGFUpdateAndRestart -UpdateScript 'foreign.ps1' -Confirmed).Success){throw 'Script substitution accepted'}
function Get-TGFNativeOffer {
 [pscustomobject]@{available=$true;current='5.0.2';version='5.0.10';commit=('a'*40);id=('b'*64);digest=('sha256:'+'a'*64);asset='TGF-Tuning-Pack-5.0.10.zip';size=1}
}
$future=Get-TGFUpdateInfo
if(!$future.UpdateAvailable -or $future.Status -ne 'available' -or !$future.DownloadUrl.EndsWith('/v5.0.10/TGF-Tuning-Pack-5.0.10.zip')){throw 'Future release detection'}
'PASS mocked release, future release and unknown build identity'
$root=Join-Path $env:TEMP ('tgf-update-test-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try {
 function Invoke-WebRequest {param($Uri,$OutFile,[switch]$UseBasicParsing,$TimeoutSec,$ErrorAction) [IO.File]::WriteAllText($OutFile,'corrupt fixture')}
 $r=Save-TGFReleaseDownload -UpdateInfo @{Success=$true;LatestVersion='5.0.2';DownloadUrl='https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.2/TGF-Tuning-Pack-5.0.2.zip';Checksum=('a'*64)} -Directory $root
 if($r.Success -or @(Get-ChildItem -LiteralPath $root -Recurse -File).Count){throw 'Corrupt or partial download was retained'}
 'PASS corrupt download removed'
}finally{[IO.Directory]::Delete($root,$true)}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$dir=Join-Path $env:TEMP ('tgf-stage-test-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($dir)
try{
 $archive=Join-Path $dir 'fixture.zip';$z=[IO.Compression.ZipFile]::Open($archive,'Create')
 try{
  [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,(Join-Path $PSScriptRoot '..\TGF5.exe'),'TGF-Tuning-Pack-5.0.2/TGF5.exe')
  foreach($name in 'src/launcher.ps1','src/modules.json'){$e=$z.CreateEntry('TGF-Tuning-Pack-5.0.2/'+$name);$w=[IO.StreamWriter]::new($e.Open());try{$w.Write('fixture')}finally{$w.Dispose()}}
 }finally{$z.Dispose()}
 $script:fixtureHash=(Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
 function Get-TGFUpdateInfo {return @{Success=$true;LatestVersion='5.0.2';Checksum=$script:fixtureHash;ReleaseSource=('a'*40)}}
 $info=Get-TGFUpdateInfo;$r=Expand-TGFVerifiedRelease -Archive $archive -Directory $dir -UpdateInfo $info
 if(!$r.Success -or !(Test-Path -LiteralPath $r.Executable)){throw "Valid archive: $($r.Error)"}
 $z=[IO.Compression.ZipFile]::Open($archive,'Update');try{$e=$z.CreateEntry('TGF-Tuning-Pack-5.0.2/../escape.txt');$w=[IO.StreamWriter]::new($e.Open());try{$w.Write('fixture')}finally{$w.Dispose()}}finally{$z.Dispose()}
 $script:fixtureHash=(Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant();$r=Expand-TGFVerifiedRelease -Archive $archive -Directory $dir -UpdateInfo (Get-TGFUpdateInfo)
 if($r.Success -or (Test-Path (Join-Path $dir 'escape.txt'))){throw 'Traversal accepted'}
 'PASS staged archive and traversal rejection'
}finally{[IO.Directory]::Delete($dir,$true)}
