$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\UpdateManager.ps1')
function Invoke-RestMethod {param($Uri,$Headers,$TimeoutSec,[switch]$UseBasicParsing,$MaximumRedirection,$ErrorAction)
 [pscustomobject]@{draft=$false;prerelease=$false;tag_name='v5.0.1';body='[Windows source abcdef0](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/commit/abcdef0123456789abcdef0123456789abcdef01)';assets=@([pscustomobject]@{name='TGF-Tuning-Pack-5.0.1.zip';digest=('sha256:'+'a'*64);browser_download_url='https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.zip';size=1})}
}
# ModuleRoot only influences the optional marker lookup; no files are written.
$script:ModuleRoot=Join-Path $env:TEMP ('tgf-no-marker-'+[guid]::NewGuid().ToString('N'))
$r=Get-TGFUpdateInfo
if(!$r.Success -or $r.Status -ne 'unknown' -or $r.UpdateAvailable){throw ($r | ConvertTo-Json -Compress)}
if((Start-TGFUpdate -UpdateInfo $r).Success){throw 'Automatic update must remain disabled'}
if((Start-TGFUpdate -UpdateInfo $r -Force -Directory $env:TEMP).Success){throw 'Force must not replace confirmation'}
$preview=Start-TGFUpdate -UpdateInfo $r -DryRun
if(!$preview.Success -or $preview.Changed -or $preview.Checksum -cne $r.Checksum){throw 'Update preview'}
'PASS mocked release and unknown build identity'
$root=Join-Path $env:TEMP ('tgf-update-test-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try {
 function Invoke-WebRequest {param($Uri,$OutFile,[switch]$UseBasicParsing,$TimeoutSec,$ErrorAction) [IO.File]::WriteAllText($OutFile,'corrupt fixture')}
 $r=Save-TGFReleaseDownload -UpdateInfo @{Success=$true;DownloadUrl='https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0.1/TGF-Tuning-Pack-5.0.1.zip';Checksum=('a'*64)} -Directory $root
 if($r.Success -or @(Get-ChildItem -LiteralPath $root -Recurse -File).Count){throw 'Corrupt or partial download was retained'}
 'PASS corrupt download removed'
}finally{[IO.Directory]::Delete($root,$true)}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$dir=Join-Path $env:TEMP ('tgf-stage-test-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($dir)
try{
 $archive=Join-Path $dir 'fixture.zip';$z=[IO.Compression.ZipFile]::Open($archive,'Create')
 try{
  [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z,(Join-Path $PSScriptRoot '..\TGF5.exe'),'TGF-Tuning-Pack-5.0.1/TGF5.exe')
  foreach($name in 'src/launcher.ps1','src/modules.json'){$e=$z.CreateEntry('TGF-Tuning-Pack-5.0.1/'+$name);$w=[IO.StreamWriter]::new($e.Open());try{$w.Write('fixture')}finally{$w.Dispose()}}
 }finally{$z.Dispose()}
 $script:fixtureHash=(Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
 function Get-TGFUpdateInfo {return @{Success=$true;Checksum=$script:fixtureHash;ReleaseSource=('a'*40)}}
 $info=Get-TGFUpdateInfo;$r=Expand-TGFVerifiedRelease -Archive $archive -Directory $dir -UpdateInfo $info
 if(!$r.Success -or !(Test-Path -LiteralPath $r.Executable)){throw "Valid archive: $($r.Error)"}
 $z=[IO.Compression.ZipFile]::Open($archive,'Update');try{$e=$z.CreateEntry('TGF-Tuning-Pack-5.0.1/../escape.txt');$w=[IO.StreamWriter]::new($e.Open());try{$w.Write('fixture')}finally{$w.Dispose()}}finally{$z.Dispose()}
 $script:fixtureHash=(Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant();$r=Expand-TGFVerifiedRelease -Archive $archive -Directory $dir -UpdateInfo (Get-TGFUpdateInfo)
 if($r.Success -or (Test-Path (Join-Path $dir 'escape.txt'))){throw 'Traversal accepted'}
 'PASS staged archive and traversal rejection'
}finally{[IO.Directory]::Delete($dir,$true)}
