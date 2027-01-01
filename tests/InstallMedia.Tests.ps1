#Requires -Version 5.1
# Mocked servicing and a tiny private cleanup fixture. Never invoke DISM or mount a disk.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\InstallMedia.ps1')
$driverRows=@([pscustomobject]@{Name='gpu.inf';Status='DISM akzeptiert'},[pscustomobject]@{Name='other.inf';Status='DISM akzeptiert'})
Set-TGFMediaDriverEvidence -Rows $driverRows -Inventory @([pscustomobject]@{OriginalFileName='C:\Fixture\gpu.inf'})
if($driverRows[0].Status -ne 'INF-Name im Abbild gelistet' -or $driverRows[1].Status -ne 'DISM akzeptiert · nicht eindeutig zuordenbar'){throw 'Driver evidence misclassified'}
$bundleParent=Join-Path ([IO.Path]::GetTempPath()) ('TGF-BundleTest-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($bundleParent)
try{
 Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
 $local=Join-Path $bundleParent 'local';[void][IO.Directory]::CreateDirectory($local)
 foreach($folder in 'src/core','src/catalog','src/config','src/gui','src/profiles','src/i18n','doc') {[void][IO.Directory]::CreateDirectory((Join-Path $local $folder))}
 $files=@('TGF5.exe','src/launcher.ps1','src/core/TweakEngine.ps1','src/core/SetupPlan.ps1','src/gui/SetupPlanView.ps1','src/modules.json','src/core/TGF5.Native.dll','src/gui/Shell.xaml','src/core/Configurator.ps1','src/gui/ConfiguratorView.ps1')
 $files+=@(0..199|ForEach-Object {'doc/fill'+$_+'.txt'})
 foreach($f in $files){[IO.File]::WriteAllText((Join-Path $local $f),'fixture')}
 $zipFile=Join-Path $bundleParent 'fixture.zip'
 $zip=[IO.Compression.ZipFile]::Open($zipFile,[IO.Compression.ZipArchiveMode]::Create)
 try {foreach($f in $files){[void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $local $f),('TGF-Tuning-Pack-5.0.1/'+$f))}}finally{$zip.Dispose()}
 $r=Test-TGFMediaBundle -BundleZip $zipFile -SourceRoot $local
 if(-not $r.Success -or $r.Count -ne $files.Count){throw 'Valid bundle refused'}
 $mount=Join-Path $bundleParent 'offline';[void][IO.Directory]::CreateDirectory($mount)
 $plan=Join-Path $bundleParent 'plan.json'
 [IO.File]::WriteAllText($plan,'{"format":"tgf-setup-v1","name":"Fixture","packages":[],"tweaks":["TGF-FPS-001"],"features":[],"removeApps":[],"updates":null}')
 $bundle=Add-TGFMediaBundle -BundleZip $zipFile -SourceRoot $local -Mount $mount -PlanPath $plan
 $setup=Join-Path $mount 'ProgramData\TGF5\Setup'
 $entry=Get-Content -LiteralPath (Join-Path $setup 'TGF-Plan-oeffnen.cmd') -Raw
 if($bundle.Count -ne $files.Count -or $entry -notmatch '-OpenPlan' -or -not (Test-Path -LiteralPath (Join-Path $setup 'TGF\TGF5.exe')) -or -not (Test-Path -LiteralPath (Join-Path $setup 'TGF-Plan.json'))){throw 'Bundle was not installed into the offline image'}
 $blocked=$false;try {Add-TGFMediaBundle -BundleZip $zipFile -SourceRoot $local -Mount $mount -PlanPath $plan}catch{$blocked=$true}
 if(-not $blocked){throw 'Existing offline setup overwritten'}
 [IO.File]::WriteAllText((Join-Path $local 'TGF5.exe'),'foreign')
 $blocked=$false;try {Test-TGFMediaBundle -BundleZip $zipFile -SourceRoot $local}catch{$blocked=$true}
 if(-not $blocked){throw 'Changed bundle was accepted'}
}finally{
 if([IO.Path]::GetDirectoryName($bundleParent) -ne [IO.Path]::GetTempPath().TrimEnd('\') -or [IO.Path]::GetFileName($bundleParent) -notmatch '^TGF-BundleTest-[a-f0-9]{32}$'){throw 'Invalid fixture cleanup path'}
 if(Test-Path -LiteralPath $bundleParent){Remove-Item -LiteralPath $bundleParent -Recurse -Force -ErrorAction Stop}
}
if((Test-TGFMediaPlanJson '{"format":"tgf-setup-v1","name":"Fixture","packages":[],"tweaks":["TGF-FPS-001"],"features":[],"removeApps":[],"updates":null}') -ne 'tgf-setup-v1'){throw 'Setup plan rejected'}
if((Test-TGFMediaPlanJson '{"format":"tgf-migration-v1","sourcePackages":[],"targetPackages":[],"unknown":[]}') -ne 'tgf-migration-v1'){throw 'Migration plan rejected'}
foreach($bad in @('{"format":"tgf-setup-v1","tweaks":["TGF-FPS-001"]}','{"format":"tgf-setup-v1","name":"Fixture","packages":[],"tweaks":["TGF-FPS-001"],"features":[],"removeApps":[],"updates":null,"run":"x"}','{"format":"tgf-setup-v1","tweaks":["bad;command"]}','{"format":"unknown"}','{"format":"tgf-migration-v1"}')){
 $failed=$false;try{$null=Test-TGFMediaPlanJson $bad}catch{$failed=$true}
 if(-not $failed){throw 'Invalid plan accepted'}
}
$testParent=Join-Path ([IO.Path]::GetTempPath()) ('TGF-ImageTest-'+[guid]::NewGuid().ToString('N'))
$work=Join-Path $testParent ('TGF-ISO-'+[guid]::NewGuid().ToString('N'))
$iso=Join-Path $testParent 'fixture.iso';$dir=Join-Path $work 'media';$sample=Join-Path $dir 'input.txt'
[void][IO.Directory]::CreateDirectory($dir)
try{
 [IO.File]::WriteAllText($iso,'image');[IO.File]::WriteAllText($sample,'fixture')
 $known=@{};$known[$dir]=$true
 $blocked=$false
 try{Clear-TGFMediaCopy $work $iso $known}catch{$blocked=$true}
 if(!$blocked -or ![IO.File]::Exists($sample)){throw 'Unexpected file removed'}
 $known[$sample]=$true
 Clear-TGFMediaCopy $work $iso $known
 if([IO.Directory]::Exists($work) -or [IO.File]::ReadAllText($iso) -ne 'image'){throw 'Private workspace cleanup failed'}
}finally{
 foreach($file in $iso,$sample){if([IO.File]::Exists($file)){[IO.File]::Delete($file)}}
 foreach($folder in $dir,$work,$testParent){if([IO.Directory]::Exists($folder)){[IO.Directory]::Delete($folder,$false)}}
}
$script:attached=$false;$script:mounts=0;$script:dismounts=0
function Assert-TGFMediaPlainPath {
 param([string]$Path,[bool]$Directory)
 if($Path -eq 'C:\fake.iso'){return [pscustomobject]@{FullName=$Path;Extension='.iso';Length=1GB;PSIsContainer=$false}}
 if($Path -eq 'C:\output'){return [pscustomobject]@{FullName=$Path;PSIsContainer=$true;PSDrive=[pscustomobject]@{Free=100GB}}}
 throw 'bad path'
}
function Get-TGFMediaOscdimg {'C:\fake-oscdimg.exe'}
function Test-Path {param($LiteralPath,$PathType) if($LiteralPath -like '*install.wim'){return $true};return $false}
function Get-DiskImage {param($ImagePath,$ErrorAction) [pscustomobject]@{Attached=$script:attached}}
function Mount-DiskImage {param($ImagePath,$Access,$ErrorAction) $script:attached=$true;$script:mounts++}
function Dismount-DiskImage {param($ImagePath,$ErrorAction) $script:attached=$false;$script:dismounts++}
function Get-Volume {process{[pscustomobject]@{DriveLetter='Z'}}}
function Get-WindowsImage {param($ImagePath,$ErrorAction) [pscustomobject]@{ImageIndex=1;ImageName='Test';ImageDescription='Fixture'}}
$r=Get-TGFMediaPreflight -IsoPath 'C:\fake.iso' -OutputPath 'C:\output\test.iso' -Index 1
if(-not $r.Success){throw "Valid preflight failed $($r.Errors)"}
$r=Get-TGFMediaPreflight -IsoPath 'C:\fake.iso' -OutputPath 'C:\output\test.iso' -Index 1 -RemoveApps @('Microsoft.WindowsStore')
if($r.Success){throw 'Protected package accepted'}
$r=Get-TGFMediaPreflight -IsoPath 'C:\fake.iso' -OutputPath 'C:\output\test.iso' -Index 0
if($r.Success){throw 'Invalid edition accepted'}
$ed=@(Get-TGFMediaEditions -IsoPath 'C:\fake.iso')
if($ed.Count -ne 1 -or $ed[0].Index -ne 1 -or $script:mounts -ne 1 -or $script:dismounts -ne 1){throw 'Edition discovery did not unmount own ISO'}
$script:attached=$true;$rejected=$false
try{Get-TGFMediaEditions -IsoPath 'C:\fake.iso'}catch{$rejected=$true}
if(-not $rejected -or $script:dismounts -ne 1){throw 'Foreign ISO mount was affected'}
$script:attached=$false
function Get-WindowsImage {param($ImagePath,$ErrorAction) throw 'synthetic image error'}
$rejected=$false;try{Get-TGFMediaEditions -IsoPath 'C:\fake.iso'}catch{$rejected=$true}
if(-not $rejected -or $script:attached -or $script:dismounts -ne 2){throw 'Error did not unmount own source'}
$code=Microsoft.PowerShell.Management\Get-Content (Join-Path $root 'src\core\InstallMedia.ps1') -Raw
foreach($required in 'Export-WindowsImage','Mount-WindowsImage','Dismount-WindowsImage','-Discard','-CheckIntegrity','bootdata:2','-udfver102','CancelRequested','File]::Move'){
 if($code -notmatch [regex]::Escape($required)){throw "Missing $required"}
}
if($code -match 'SetupComplete|BypassTPMCheck|BypassSecureBootCheck|SkipMachineOOBE'){throw 'Unrequested setup bypass found'}
'PASS preflight, app allowlist, index, edition, foreign mount and error cleanup, static media workflow'
