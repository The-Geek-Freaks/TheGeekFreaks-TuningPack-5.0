$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\UpdateManager.ps1')
function Invoke-RestMethod {param($Uri,$Headers,$TimeoutSec,[switch]$UseBasicParsing,$MaximumRedirection,$ErrorAction)
 [pscustomobject]@{draft=$false;prerelease=$false;tag_name='v5.0';body='[Windows source abcdef0](https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/commit/abcdef0123456789abcdef0123456789abcdef01)';assets=@([pscustomobject]@{name='TGF-Tuning-Pack-5.0.zip';digest=('sha256:'+'a'*64);browser_download_url='https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0.zip';size=1})}
}
# ModuleRoot only influences the optional marker lookup; no files are written.
$script:ModuleRoot=Join-Path $env:TEMP ('tgf-no-marker-'+[guid]::NewGuid().ToString('N'))
$r=Get-TGFUpdateInfo
if(!$r.Success -or $r.Status -ne 'unknown' -or $r.UpdateAvailable){throw ($r | ConvertTo-Json -Compress)}
if((Start-TGFUpdate -UpdateInfo $r).Success){throw 'Automatic update must remain disabled'}
'PASS mocked release and unknown build identity'
$root=Join-Path $env:TEMP ('tgf-update-test-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try {
 function Invoke-WebRequest {param($Uri,$OutFile,[switch]$UseBasicParsing,$TimeoutSec,$ErrorAction) [IO.File]::WriteAllText($OutFile,'corrupt fixture')}
 $r=Save-TGFReleaseDownload -UpdateInfo @{Success=$true;DownloadUrl='https://github.com/The-Geek-Freaks/TheGeekFreaks-TuningPack-5.0/releases/download/v5.0/TGF-Tuning-Pack-5.0.zip';Checksum=('a'*64)} -Directory $root
 if($r.Success -or @(Get-ChildItem -LiteralPath $root -Recurse -File).Count){throw 'Corrupt or partial download was retained'}
 'PASS corrupt download removed'
}finally{[IO.Directory]::Delete($root,$true)}
