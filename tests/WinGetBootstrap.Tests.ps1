#Requires -Version 5.1
# Mocks only. No network, package install or Windows configuration is used.
param([Parameter(Mandatory)][string]$FixtureDirectory)
$ErrorActionPreference='Stop'
if(!(Test-Path -LiteralPath $FixtureDirectory -PathType Container)){throw 'An existing task-owned fixture directory is required.'}
. (Join-Path $PSScriptRoot '..\src\core\WinGetBootstrap.ps1')
$actualExtractor=(Get-Command Expand-TGFWinGetBootstrapDependencies -CommandType Function).ScriptBlock
$actualInstaller=(Get-Command Install-TGFWinGetBootstrapPackage -CommandType Function).ScriptBlock
$script:packageCalls=@()
function Get-AppxPackage {param($Name) if($Name -eq 'Microsoft.VCLibs.140.00'){[pscustomobject]@{PublisherId='8wekyb3d8bbwe';Architecture='X64';Status='Ok';Version='14.0.33519.0'}}}
function Add-AppxPackage {param($Path) $script:packageCalls+= $Path }
$deps=@($script:TGFWinGetDependencies|ForEach-Object {Join-Path $FixtureDirectory $_})
& $actualInstaller -Bundle 'fixture.msixbundle' -Dependencies $deps
if($script:packageCalls.Count -ne 3 -or $script:packageCalls[0] -ne $deps[1] -or $script:packageCalls[1] -ne $deps[2] -or $script:packageCalls[2] -ne 'fixture.msixbundle'){throw 'Dependency installation order or version filtering incorrect'}
$script:packageCalls=@()
function Add-AppxPackage {param($Path) $script:packageCalls+=$Path;throw 'Dependency failed'}
$blocked=$false;try{& $actualInstaller -Bundle 'fixture.msixbundle' -Dependencies $deps}catch{$blocked=$true}
if(!$blocked -or $script:packageCalls.Count -ne 1 -or $script:packageCalls -contains 'fixture.msixbundle'){throw 'Failed dependency did not stop bundle'}
$blocked=$false;try{& $actualInstaller -Bundle 'fixture.msixbundle' -Dependencies @('unknown.appx')}catch{$blocked=$true};if(!$blocked){throw 'Unknown dependency accepted'}
$script:initial=[pscustomobject]@{Known=$true;Installed=$true;Version=[version]'1.20.0.0';Status='Ok';Error=''}
$script:stateCalls=0;$script:downloads=0;$script:installations=0;$script:validSignature=$true;$script:badHash=$false;$script:race=$false;$script:failInstall=$false
function Get-TGFWinGetBootstrapState {
 $script:stateCalls++
 if($script:race -and $script:stateCalls -gt 1){return [pscustomobject]@{Known=$true;Installed=$true;Version=[version]'2.0.0.0';Status='Ok'}}
 if($script:installations -and !$script:failInstall){return [pscustomobject]@{Known=$true;Installed=$true;Version=[version]'1.30.320.0';Status='Ok'}}
 return $script:initial
}
function Get-TGFWinGetBootstrapTempRoot {Get-Item -LiteralPath $FixtureDirectory}
function Save-TGFWinGetBootstrapDownload {param($Name,$Destination,$Limit) $script:downloads++;[IO.File]::WriteAllText($Destination,'fixture')}
function Get-TGFWinGetBootstrapFileHash {param($Path) if($script:badHash){return 'BAD'};if($Path -like '*.zip'){return $script:TGFWinGetDependencySha};return $script:TGFWinGetBundleSha}
function Test-TGFWinGetBootstrapSignature {param($Path) $script:validSignature}
function Expand-TGFWinGetBootstrapDependencies {param($Archive,$Directory) @('one','two','three')}
function Install-TGFWinGetBootstrapPackage {param($Bundle,$Dependencies) $script:installations++;if($script:failInstall){throw 'fixture error'}}
function Reset-Fixture {$script:stateCalls=0;$script:downloads=0;$script:installations=0;$script:validSignature=$true;$script:badHash=$false;$script:race=$false;$script:failInstall=$false;$script:initial=[pscustomobject]@{Known=$true;Installed=$true;Version=[version]'1.20.0.0';Status='Ok';Error=''}}
function Assert-Clean {if(@(Get-ChildItem -LiteralPath $FixtureDirectory -Force).Count){throw 'Temporary folder left behind'}}
Reset-Fixture;$r=Invoke-TGFWinGetBootstrap -Action Preview
if(!$r.Success -or !$r.CanApply -or $r.Changed -or $script:downloads -or $script:installations){throw 'Preview mutated state'}
$r=Invoke-TGFWinGetBootstrap -Action Apply
if($r.Success -or $script:downloads -or $script:installations){throw 'Unconfirmed install'}
foreach($version in '1.30.320.0','2.0.0.0'){
 Reset-Fixture;$script:initial.Version=[version]$version
 $r=Invoke-TGFWinGetBootstrap -Action Apply -Confirmed
 if(!$r.Success -or $r.CanApply -or $r.Changed -or $script:downloads){throw 'Downgrade gate'}
}
Reset-Fixture;$script:initial.Known=$false;$r=Invoke-TGFWinGetBootstrap -Action Apply -Confirmed
if($r.Success -or $script:downloads){throw 'Unknown state allowed'}
Reset-Fixture;$script:badHash=$true;$r=Invoke-TGFWinGetBootstrap -Action Apply -Confirmed
if($r.Success -or $script:installations){throw 'Invalid hash accepted'};Assert-Clean
Reset-Fixture;$script:validSignature=$false;$r=Invoke-TGFWinGetBootstrap -Action Apply -Confirmed
if($r.Success -or $script:installations){throw 'Invalid signer accepted'};Assert-Clean
Reset-Fixture;$script:race=$true;$r=Invoke-TGFWinGetBootstrap -Action Apply -Confirmed
if($r.Success -or $script:installations){throw 'Newer concurrent install downgraded'};Assert-Clean
Reset-Fixture;$script:failInstall=$true;$r=Invoke-TGFWinGetBootstrap -Action Apply -Confirmed
if($r.Success -or !$r.MayHaveChanged -or $script:installations -ne 1){throw 'Ambiguous package failure not reported'};Assert-Clean
Reset-Fixture;$r=Invoke-TGFWinGetBootstrap -Action Apply -Confirmed
if(!$r.Success -or !$r.Changed -or $r.CanApply -or $script:installations -ne 1 -or $script:downloads -ne 2){throw "Install failed $($r.Message)"};Assert-Clean
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$archive=Join-Path $FixtureDirectory 'fixture.zip';$extract=Join-Path $FixtureDirectory 'output'
[void][IO.Directory]::CreateDirectory($extract)
try{
 $zip=[IO.Compression.ZipFile]::Open($archive,[IO.Compression.ZipArchiveMode]::Create)
 try{
  foreach($name in $script:TGFWinGetDependencies){$entry=$zip.CreateEntry('x64/'+$name);$s=$entry.Open();try{$s.WriteByte(42)}finally{$s.Dispose()}}
  $entry=$zip.CreateEntry('../escape.appx');$s=$entry.Open();try{$s.WriteByte(42)}finally{$s.Dispose()}
 }finally{$zip.Dispose()}
 $paths=@(& $actualExtractor -Archive $archive -Directory $extract)
 if($paths.Count -ne 3 -or (Test-Path (Join-Path $FixtureDirectory 'escape.appx'))){throw 'ZIP extraction paths'}
 foreach($path in $paths){[IO.File]::Delete($path)}
 $script:validSignature=$false;$blocked=$false;try{$null=& $actualExtractor -Archive $archive -Directory $extract}catch{$blocked=$true}
 if(!$blocked){throw 'Unsigned dependency accepted'}
}finally{
 foreach($name in $script:TGFWinGetDependencies){$p=Join-Path $extract $name;if([IO.File]::Exists($p)){[IO.File]::Delete($p)}}
 if([IO.Directory]::Exists($extract)){[IO.Directory]::Delete($extract,$false)}
 if([IO.File]::Exists($archive)){[IO.File]::Delete($archive)}
}
Assert-Clean
'PASS WinGet bootstrap preview, confirmation, version guard, hash, signature, race, errors and cleanup'
