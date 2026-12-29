#Requires -Version 5.1
# No network, installation, settings or registry writes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AppQueue.ps1')
. (Join-Path $PSScriptRoot '..\src\core\VendorPackage.ps1')

$expected=@{
 'AIMP.AIMP'='aimp.ru'
 'ES-DE.EmulationStation-DE'='packages.es-de.org'
 'TeamSpeakSystems.TeamSpeakClient.Beta.6'='files.teamspeak-services.com'
 'Tonec.InternetDownloadManager'='download.internetdownloadmanager.com'
 'VirtualDesktop.Streamer'='files.vrdesktop.net'
 'Microsoft.Sysinternals.ProcessExplorer'='download.sysinternals.com'
 'MHNexus.HxD'='download.fileeagle.com'
}
$catalog=Get-TGFQueueCatalog
foreach($id in $catalog.Keys){
 $pkg=Get-TGFVendorPackage -Id $id
 if(!$expected.ContainsKey($id)){if($pkg){throw "Unexpected alternate source $id"};continue}
 if($null -eq $pkg -or $pkg.Id -cne $id){throw "Missing source $id"}
 $url=[uri]$pkg.Url
 if($url.Scheme -cne 'https' -or $url.Host -cne $expected[$id] -or $url.Port -ne 443 -or $url.UserInfo -or $url.Query -or $url.Fragment){throw "Unexpected vendor URL for $id"}
 if($pkg.FileName -cnotmatch '\A[a-zA-Z0-9._-]+\.(exe|msi)\z' -or $pkg.Bytes -gt 300MB -or $pkg.Bytes -lt 1MB){throw 'Invalid target or size'}
 foreach($hash in $pkg.SHA256,$pkg.FileHash){if($hash -cnotmatch '^[A-F0-9]{64}$'){throw "Missing checksum for $id"}}
 if($id -ceq 'MHNexus.HxD'){
  if(!$pkg.Mirror -or $pkg.Signer -or $pkg.SHA256 -cne '5065041C7B03C24B9533A5B32B33DB58F2B4924CD84BED41834FF2DB51C1CB7C' -or $pkg.FileHash -ceq $pkg.SHA256){throw 'HxD archive no longer matches the Windows package manifest'}
 }elseif($pkg.Mirror -or $pkg.Signer -cnotmatch '^[A-F0-9]{40}$'){throw "Missing vendor certificate pin for $id"}
 if($pkg.Portable -ne ($id -ceq 'Microsoft.Sysinternals.ProcessExplorer')){throw 'Wrong portable behavior'}
}
if(@($expected.Keys|Where-Object {!$catalog.ContainsKey($_)}).Count){throw 'An approved source is not in the application catalog'}
if((Get-TGFVendorPackage 'AIMP.AIMP --version') -or (Get-TGFVendorPackage 'https://example.com/tool.exe')){throw 'Untrusted package source'}
$script:launched=$false
function Start-Process { $script:launched=$true }
foreach($attempt in @(@{Id='AIMP.AIMP';File='C:\invalid.exe'},@{Id='AIMP.AIMP';File='C:\invalid.exe';Confirmed=$true})){
 $rejected=$false
 try{Start-TGFVendorPackage @attempt}catch{$rejected=$true}
 if(!$rejected -or $script:launched){throw 'Unapproved launch'}
}
& {
 $pkg=Get-TGFVendorPackage 'VirtualDesktop.Streamer'
 $script:sampleHash=$pkg.FileHash
 $script:thumb=$pkg.Signer
 $script:signatureStatus='Valid'
 function Get-Item {[pscustomobject]@{Attributes=[IO.FileAttributes]::Normal;PSIsContainer=$false}}
 function Get-FileHash {[pscustomobject]@{Hash=$script:sampleHash}}
 function Get-AuthenticodeSignature {[pscustomobject]@{Status=$script:signatureStatus;SignerCertificate=[pscustomobject]@{Thumbprint=$script:thumb}}}
 Assert-TGFVendorSignature $pkg 'mock'
 foreach($test in 'mismatch','invalid','wrongSigner'){
  $script:sampleHash=if($test -eq 'mismatch'){'A'*64}else{$pkg.FileHash}
  $script:signatureStatus=if($test -eq 'invalid'){'NotSigned'}else{'Valid'}
  $script:thumb=if($test -eq 'wrongSigner'){'F'*40}else{$pkg.Signer}
  $failed=$false;try{Assert-TGFVendorSignature $pkg 'mock'}catch{$failed=$true}
  if(!$failed){throw "Invalid vendor evidence accepted: $test"}
 }
}
'PASS seven pinned sources, digest, signing authority, path and confirmation gates'
