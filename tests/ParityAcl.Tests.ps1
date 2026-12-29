#Requires -Version 5.1
# No actual ACL, registry, service or process mutation.
param([Parameter(Mandatory)][string]$FixtureDirectory)
$ErrorActionPreference='Stop'
if(!(Test-Path -LiteralPath $FixtureDirectory -PathType Container)){throw 'Existing isolated fixture directory required.'}
. (Join-Path $PSScriptRoot '..\src\core\ParityAcl.ps1')
Add-Type -Path (Join-Path $PSScriptRoot '..\src\core\ParityAcl.cs') -ErrorAction Stop
$base='D:(A;;FA;;;SY)'
foreach($sample in @(@($true,$false,2),@($false,$false,6),@($false,$true,7))){
 $sddl=[TGF.ParityAclHandle]::BuildDeny($base,[bool]$sample[0],[bool]$sample[1]);$parsed=[Security.AccessControl.RawSecurityDescriptor]::new($sddl)
 $entry=@($parsed.DiscretionaryAcl|Where-Object {$_.AceQualifier -eq 'AccessDenied' -and $_.SecurityIdentifier.Value -eq 'S-1-1-0'})
 if($entry.Count -ne 1 -or $entry[0].AccessMask -ne [int]$sample[2]){throw 'Wrong ACL access mask'}
}
$rejected=$false;try{$null=[TGF.ParityAclHandle]::BuildDeny($base,$true,$true)}catch{$rejected=$true};if(!$rejected){throw 'Directory read deny accepted'}
foreach($sample in @(@('D:AI(A;;0x2;;;WD)','D:(A;;0x2;;;WD)'),@('D:PAI(D;;0x2;;;WD)','D:P(D;;0x2;;;WD)'),@('D:AR(A;;0x2;;;WD)','D:AR(A;;0x2;;;WD)'),@('D:(A;;0x2;;;WD)AI','D:(A;;0x2;;;WD)AI'))){
 if([TGF.ParityAclHandle]::Normalize($sample[0]) -cne $sample[1] -or (ConvertTo-TGFParityAclComparable $sample[0]) -cne $sample[1]){throw 'Wrong ACL normalization'}
}
$testExe=(Get-Item -LiteralPath (Join-Path $PSScriptRoot '..\src\core\ParityAcl.cs')).FullName
$read=[TGF.ParityAclHandle]::ForSignature($testExe)
try{
 $sig=Get-AuthenticodeSignature -LiteralPath $testExe -ErrorAction Stop
 if(!$sig -or $read.Hash() -cne (Get-FileHash -LiteralPath $testExe -Algorithm SHA256).Hash){throw 'Signature sharing or SHA-256 mismatch'}
}finally{$read.Dispose()}
$script:original='D:original';$script:current=$script:original;$script:identity='A'*40;$script:writes=0;$script:present=$true;$script:empty=$true
function Initialize-TGFParityAcl {}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Get-TGFParityAclTargets {param($Key,[switch]$AllowMissing) if($Key -eq 'WPFTweaksDisableStoreSearch'){@('C:\Fake\Target','C:\Fake\Target\store0.db')}else{'C:\Fake\Target'}}
function Get-TGFParityAclSnapshotPath {param($Key) Join-Path $FixtureDirectory ($Key+'.json')}
function Test-Path {param($LiteralPath,$PathType) if($LiteralPath -eq 'C:\Fake\Target'){return $script:present};if($LiteralPath -like 'C:\Fake\Target.tgf-folder-*'){return [bool]$script:folders[$LiteralPath]};if($LiteralPath -like 'C:\Fake\Target\*'){return [bool]$script:files[$LiteralPath]};Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath}
function New-TGFParityAclEmptyDirectory {param($Path) if($script:present){throw 'already exists'};$script:present=$true;if($script:folderMode){$script:identity='B'*40}}
function Open-TGFParityAclHandle {param($Path,[switch]$AllowDelete)
 $h=[pscustomobject]@{Identity=$(if($Path -like 'C:\Fake\Target.tgf-folder-*'){$script:folders[$Path]}else{$script:identity});IsDirectory=($Path -eq 'C:\Fake\Target' -or $Path -like 'C:\Fake\Target.tgf-folder-*')}
 $h|Add-Member ScriptMethod Read { if($this.MockPath -like '*store0.db'){$script:storeState}else{$script:current} }
 $h|Add-Member ScriptMethod WithDeny {param($s,$read) $s+$(if($read){'-read-deny'}else{'-deny'})}
 $h|Add-Member ScriptMethod Change {param($old,$new) if((ConvertTo-TGFParityAclComparable $this.Read()) -cne (ConvertTo-TGFParityAclComparable $old)){throw 'ACL drift'};if($this.MockPath -like '*store0.db'){$script:storeState=$new}else{$script:current=$new};$script:writes++}
 $h|Add-Member ScriptMethod Dispose {}
 $h|Add-Member ScriptMethod Hash { $script:fileHash }
 $h|Add-Member ScriptMethod DeleteEmpty {if(!$script:empty){throw 'Directory not empty'};$script:present=$false}
 $h|Add-Member NoteProperty MockPath $Path
 $h|Add-Member ScriptMethod RenameSibling {param($Destination) if($script:files[$Destination]){throw 'destination exists'};$script:files[$this.MockPath]=$false;$script:files[$Destination]=$true}
 $h|Add-Member ScriptMethod RenameDirectorySibling {param($Destination) if($this.MockPath -eq 'C:\Fake\Target'){$script:present=$false;$script:folders[$Destination]=$this.Identity}else{$script:folders.Remove($this.MockPath);$script:identity=$this.Identity;$script:present=$true}}
 return $h
}
$key='WPFTweaksLogiBlock';$file=Get-TGFParityAclSnapshotPath $key
if(Test-Path -LiteralPath $file){throw 'Fixture path already exists'}
$v=Invoke-TGFParityAcl -Key $key -Action Preview
if(!$v.Success -or $script:writes -or (Test-Path $file)){throw 'Preview modified state'}
$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Apply}catch{$rejected=$true}
if(!$rejected -or $script:writes){throw 'Missing consent'}
$v=Invoke-TGFParityAcl -Key $key -Action Apply -Confirmed
if(!$v.Success -or $script:current -cne 'D:original-deny' -or !(Test-Path $file)){throw 'Apply'}
$script:identity='B'*40;$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed}catch{$rejected=$true}
if(!$rejected -or !(Test-Path $file)){throw 'Replacement not rejected'}
$script:identity='A'*40;$script:current='D:external';$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed}catch{$rejected=$true}
if(!$rejected -or $script:current -ne 'D:external' -or !(Test-Path $file)){throw 'External ACL overwritten'}
$script:current='D:AIoriginal-deny';$v=Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed
if(!$v.Success -or $script:current -cne $script:original -or (Test-Path $file)){throw 'Undo'}
$script:present=$false;$script:current=$script:original
$v=Invoke-TGFParityAcl -Key $key -Action Preview
if(!$v.Success -or $script:present -or (Test-Path $file)){throw 'Missing preview created a folder'}
$v=Invoke-TGFParityAcl -Key $key -Action Apply -Confirmed
if(!$v.Success -or !$script:present -or !(Get-Content $file -Raw|ConvertFrom-Json).Created){throw 'Creation not recorded'}
$script:identity='B'*40;$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed}catch{$rejected=$true}
if(!$rejected -or !$script:present -or !(Test-Path $file)){throw 'Replacement removed'}
$script:identity='A'*40;$script:empty=$false;$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed}catch{$rejected=$true}
if(!$rejected -or !$script:present -or !(Test-Path $file)){throw 'Nonempty directory removed'}
$script:empty=$true;$v=Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed
if(!$v.Success -or $script:present -or (Test-Path $file)){throw 'Empty created directory not removed'}
$script:present=$true;$script:current=$script:original;$script:files=@{};$script:fileHash='C'*64
$original='C:\Fake\Target\logi_download_assistant.exe';$held=$original+'.tgf-5-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';$script:files[$original]=$true
function Get-TGFParityVendorFiles {param($Key,$Directory) [pscustomobject]@{Original=$original;Held=$held;Identity=('A'*40);Sha256=('C'*64)}}
$v=Invoke-TGFParityAcl -Key $key -Action Apply -Confirmed -PreserveVendorFiles
if(!$v.Success -or $script:files[$original] -or !$script:files[$held]){throw 'Vendor installer not safely held'}
$script:files[$original]=$true;$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed}catch{$rejected=$true}
if(!$rejected -or !$script:files[$original] -or !$script:files[$held] -or !(Test-Path $file)){throw 'Vendor target conflict overwritten'}
$script:files[$original]=$false;$script:fileHash='D'*64;$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed}catch{$rejected=$true}
if(!$rejected -or !$script:files[$held] -or (Test-Path $original) -or !(Test-Path $file)){throw 'Changed vendor file restored'}
$script:fileHash='C'*64;$v=Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed
if(!$v.Success -or !$script:files[$original] -or $script:files[$held] -or (Test-Path $file)){throw 'Vendor restore'}
$storeKey='WPFTweaksDisableStoreSearch';$storeFile=Get-TGFParityAclSnapshotPath $storeKey
$script:original='D:original';$script:current=$script:original;$script:storeState='D:catalog';$script:files['C:\Fake\Target\store0.db']=$true
$v=Invoke-TGFParityAcl -Key $storeKey -Action Preview -LockCatalogReads
if(!$v.Success -or $script:current -ne $script:original -or $script:storeState -ne 'D:catalog' -or (Test-Path $storeFile)){throw 'Store preview changed state'}
$v=Invoke-TGFParityAcl -Key $storeKey -Action Apply -Confirmed -LockCatalogReads
if(!$v.Success -or $script:current -ne 'D:original-deny' -or $script:storeState -ne 'D:catalog-read-deny'){throw "Store restrictions wrong: $($v.Success), $script:current, $script:storeState"}
$record=Get-Content $storeFile -Raw|ConvertFrom-Json
if($record.Items[0].ReadLocked -or !$record.Items[1].ReadLocked){throw 'Store read scope not recorded'}
$v=Invoke-TGFParityAcl -Key $storeKey -Action Undo -Confirmed
if(!$v.Success -or $script:current -ne $script:original -or $script:storeState -ne 'D:catalog' -or (Test-Path $storeFile)){throw 'Store mode not restored'}
$script:folderMode=$true;$script:folders=@{};$script:identity='A'*40;$script:present=$true;$script:empty=$true;$script:current='D:original'
$v=Invoke-TGFParityAcl -Key $key -Action Preview -PreserveVendorFolder
if(!$v.Success -or !$script:present -or $script:folders.Count -or (Test-Path $file)){throw 'Folder preview changed state'}
$v=Invoke-TGFParityAcl -Key $key -Action Apply -Confirmed -PreserveVendorFolder
$record=Get-Content $file -Raw|ConvertFrom-Json
if(!$v.Success -or !$script:present -or $script:identity -ne ('B'*40) -or $script:folders.Count -ne 1 -or $record.FolderMove.Identity -ne ('A'*40)){throw 'Folder not backed up'}
$script:empty=$false;$rejected=$false;try{Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed}catch{$rejected=$true}
if(!$rejected -or !$script:present -or $script:folders.Count -ne 1 -or !(Test-Path $file)){throw 'Nonempty replacement lost'}
$script:empty=$true;$v=Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed
if(!$v.Success -or !$script:present -or $script:identity -ne ('A'*40) -or $script:folders.Count -or (Test-Path $file)){throw 'Original folder not restored'}
$heldFolder='C:\Fake\Target.tgf-folder-bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'
$script:folders=@{};$script:folders[$heldFolder]='A'*40;$script:present=$false;$script:identity='A'*40
Save-TGFParityAclRecord $file @{Format='tgf-acl-v1';Key=$key;Pending=$true;Items=@();FolderMove=@{Original='C:\Fake\Target';Held=$heldFolder;Identity=('A'*40)}}
$v=Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed
if(!$v.Success -or !$script:present -or $script:folders.Count -or (Test-Path $file)){throw 'Interrupted folder move not recovered'}
$script:current=$script:original;$v=Invoke-TGFParityAcl -Key $key -Action Apply -Confirmed -PreserveVendorFolder
if(!$v.Success){throw 'Second folder move'}
$script:present=$false
$v=Invoke-TGFParityAcl -Key $key -Action Undo -Confirmed
if(!$v.Success -or !$script:present -or $script:folders.Count -or (Test-Path $file)){throw 'Interrupted folder undo not recovered'}
'PASS mock ACL preview, approval, snapshot, replacement, drift and undo'
