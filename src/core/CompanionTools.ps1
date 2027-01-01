#Requires -Version 5.1
function Get-TGFCompanionDefinitions {
 @(
  @{Id='latencymon';Name='LatencyMon';Exe='LatMon.exe';Folder='LatencyMon';Url='https://www.resplendence.com/latencymon';Risk=$false},
  @{Id='tcp';Name='TCP Optimizer';Exe='TCPOptimizer.exe';Folder='TCPOptimizer';Url='https://www.speedguide.net/downloads.php';Risk=$true},
  @{Id='msi';Name='MSI Utility';Exe='MSI_util_v3.exe';Folder='MSIUtil';Url='https://forums.guru3d.com/threads/windows-line-based-vs-message-signaled-based-interrupts-msi-tool.378044/';Risk=$true},
  @{Id='cleanup';Name='Device Cleanup';Exe='DeviceCleanup.exe';Folder='DeviceCleanup';Url='https://www.uwe-sieber.de/misc_tools_e.html';Risk=$true},
  @{Id='gpuz';Name='GPU-Z';Exe='GPU-Z.exe';Folder='GPU-Z';Url='https://www.techpowerup.com/gpuz/';Risk=$false},
  @{Id='cpuz';Name='CPU-Z';Exe='cpuz.exe';Folder='CPU-Z';Url='https://www.cpuid.com/softwares/cpu-z.html';Risk=$false},
  @{Id='hwinfo';Name='HWiNFO';Exe='HWiNFO64.exe';Folder='HWiNFO';Url='https://www.hwinfo.com/download/';Risk=$false},
  @{Id='nvclean';Name='NVCleanstall';Exe='NVCleanstall.exe';Folder='NVCleanstall';Url='https://www.techpowerup.com/nvcleanstall/';Risk=$true}
 )|ForEach-Object {[pscustomobject]$_}
}
function Get-TGFCompanionConfigPath {Join-Path $env:LOCALAPPDATA 'TGF5\companion-paths.json'}
function Read-TGFCompanionPaths {
 $path=Get-TGFCompanionConfigPath
 if(!(Test-Path -LiteralPath $path)){return @{}}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 16384 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid path settings.'}
 $obj=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 $out=@{};foreach($p in $obj.PSObject.Properties){if($p.Name -cnotin @((Get-TGFCompanionDefinitions).Id) -or $p.Value -isnot [string] -or $p.Value.Length -gt 1024){throw 'Invalid saved tool path.'};$out[$p.Name]=$p.Value}
 return $out
}
function Save-TGFCompanionPath {
 param([string]$Id,[string]$Path)
 if($Id -cnotin @((Get-TGFCompanionDefinitions).Id) -or $Path -notmatch '\A[A-Za-z]:\\[^*?<>|"\r\n]+\.exe\z'){throw 'Invalid tool path.'}
 $paths=Read-TGFCompanionPaths;$paths[$Id]=[IO.Path]::GetFullPath($Path)
 $file=Get-TGFCompanionConfigPath;$dir=Split-Path -Parent $file;[void][IO.Directory]::CreateDirectory($dir)
 $folder=Get-Item -LiteralPath $dir -Force;if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked settings folder.'}
 $tmp=Join-Path $dir ('companion-'+[guid]::NewGuid().ToString('N')+'.part');$created=$false
 try {$bytes=[Text.Encoding]::UTF8.GetBytes(($paths|ConvertTo-Json -Compress));$f=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$created=$true;try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()};if([IO.File]::Exists($file)){[IO.File]::Replace($tmp,$file,$null)}else{[IO.File]::Move($tmp,$file)}}finally{if($created -and [IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
}
function Get-TGFCompanionCandidates {
 param($Tool)
 $root=Split-Path -Parent $PSScriptRoot;$out=@();$saved=Read-TGFCompanionPaths
 if($saved[$Tool.Id]){$out+=@([string]$saved[$Tool.Id])}
 $out+=@(Join-Path (Join-Path (Join-Path $root 'tools') $Tool.Folder) $Tool.Exe)
 foreach($base in @([Environment]::GetFolderPath('ProgramFiles'),[Environment]::GetFolderPath('ProgramFilesX86'))){
  if(!$base){continue}
  $out+=@(Join-Path (Join-Path $base $Tool.Folder) $Tool.Exe)
  if($Tool.Id -ceq 'cpuz'){$out+=@(Join-Path $base 'CPUID\CPU-Z\cpuz.exe');$out+=@(Join-Path $base 'CPUID\CPU-Z\cpuz_x64.exe')}
  if($Tool.Id -ceq 'latencymon'){$out+=@(Join-Path $base 'LatencyMon\LatMon.exe')}
 }

 return @($out|Select-Object -Unique)
}
function Get-TGFCompanionProof {
 param([string]$Path)
 if($Path -notmatch '\A[A-Za-z]:\\[^*?<>|"\r\n]+\.exe\z'){throw 'Select a local EXE file.'}
 $f=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'The file must be a regular EXE.'}
 $sig=Get-AuthenticodeSignature -LiteralPath $f.FullName -ErrorAction Stop
 return [pscustomobject]@{Path=$f.FullName;Version=[string]$f.VersionInfo.FileVersion;Product=[string]$f.VersionInfo.ProductName;Signature=[string]$sig.Status;Publisher=$(if($sig.SignerCertificate){[string]$sig.SignerCertificate.Subject}else{''});Hash=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256 -ErrorAction Stop).Hash}
}
function Start-TGFCompanion {
 param($Proof)
 if(!$Proof -or !$Proof.Hash){throw 'Preview required.'}
 $current=Get-TGFCompanionProof $Proof.Path
 if($current.Hash -cne $Proof.Hash -or $current.Signature -cne $Proof.Signature){throw 'File changed; review again.'}
 Start-Process -FilePath $current.Path -WorkingDirectory (Split-Path -Parent $current.Path) -ErrorAction Stop | Out-Null
}
