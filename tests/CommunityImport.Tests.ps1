#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\plugins\CommunityImport.ps1')
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$base=Join-Path ([IO.Path]::GetTempPath()) ('tgf-community-test-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($base)
$script:PluginConfig=@{InstalledPath=$base};$script:signatureValid=$true
function Get-AuthenticodeSignature { param($LiteralPath,$ErrorAction) [pscustomobject]@{Status=$(if($script:signatureValid){'Valid'}else{'NotSigned'});SignerCertificate=[pscustomobject]@{Subject='CN=Fixture';Thumbprint='FIXTURE'}} }
function New-FixtureZip($path,$manifest,$code='test') {
 $z=[IO.Compression.ZipFile]::Open($path,[IO.Compression.ZipArchiveMode]::Create)
 try{foreach($pair in @(@('plugin.json',$manifest),@('main.ps1',$code))){$writer=[IO.StreamWriter]::new($z.CreateEntry($pair[0]).Open(),[Text.UTF8Encoding]::new($false));try{$writer.Write($pair[1])}finally{$writer.Dispose()}}}finally{$z.Dispose()}
}
try{
 $manifest='{"id":"fixture","name":"Fixture","nameDE":"Fixture","description":"Description","descriptionDE":"Beschreibung","author":"Tester","version":"1.0.0","category":"tools","tags":[],"riskLevel":"Safe"}'
 $zip=Join-Path $base 'input.zip';New-FixtureZip $zip $manifest
 $p=Import-TGFCommunityArchive -Path $zip -Preview
 if(!$p.Success -or $p.Changed -or !$p.Stamp -or $p.Publisher -ne 'CN=Fixture'){throw "Preview failed: $($p.Message)"}
 if((Import-TGFCommunityArchive -Path $zip -Confirmed -Stamp ('0'*64)).Success){throw 'Wrong stamp accepted'}
 $script:signatureValid=$false
 if((Import-TGFCommunityArchive -Path $zip -Preview).Success){throw 'Unsigned script accepted'}
 $script:signatureValid=$true
 $changed=Join-Path $base 'changed.zip';New-FixtureZip $changed $manifest 'different'
 if((Import-TGFCommunityArchive -Path $changed -Confirmed -Stamp $p.Stamp).Success){throw 'Changed ZIP accepted'}
 $bad=Join-Path $base 'duplicate.zip';New-FixtureZip $bad ($manifest.Replace('"name":"Fixture"','"name":"Fixture","name":"Other"'))
 if((Import-TGFCommunityArchive -Path $bad -Preview).Success){throw 'Duplicate key accepted'}
 $traversal=Join-Path $base 'traversal.zip'
 $z=[IO.Compression.ZipFile]::Open($traversal,[IO.Compression.ZipArchiveMode]::Create)
 try{[void]$z.CreateEntry('../escape.ps1');[void]$z.CreateEntry('plugin.json')}finally{$z.Dispose()}
 if((Import-TGFCommunityArchive -Path $traversal -Preview).Success){throw 'Traversal accepted'}
 $reserved=Join-Path $base 'reserved.zip';New-FixtureZip $reserved ($manifest.Replace('fixture','tgf-reserved'))
 if((Import-TGFCommunityArchive -Path $reserved -Preview).Success){throw 'Reserved ID accepted'}
 $result=Import-TGFCommunityArchive -Path $zip -Confirmed -Stamp $p.Stamp
 if(!$result.Success -or !$result.Changed){throw "Install failed: $($result.Message)"}
 $m=Get-Content -LiteralPath (Join-Path $base 'fixture\plugin.json') -Raw -Encoding UTF8|ConvertFrom-Json
 if($m.enabled -ne $false -or (Import-TGFCommunityArchive -Path $zip -Preview).Success){throw 'Disabled state or existing ID check failed'}
 'PASS mocked preview, stamp, changed ZIP, unsigned script, duplicate keys and disabled install'
}finally{if(Test-Path -LiteralPath $base){Remove-Item -LiteralPath $base -Recurse -Force}}
