#Requires -Version 5.1
# Profile mutation is completely mocked. The bundled text is read but never executed.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\ParityProfile.ps1')
$script:Config=@{BackupPath='C:\fixture\backups'}
$expectedProfile=Join-Path (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell') 'Microsoft.PowerShell_profile.ps1'
if((Get-TGFCTTPaths).Profile -cne $expectedProfile){throw 'Current-user console profile path incorrect'}
& {
 function Get-Command {param($Name,$CommandType,[switch]$All,$ErrorAction) [pscustomobject]@{Source='C:\fixture\untrusted\pwsh.exe'}}
 function Get-AppxPackage {param($Name,$ErrorAction) @()}
 function Test-Path {param($LiteralPath,$PathType) $true}
 function Get-AuthenticodeSignature {param($FilePath,$ErrorAction)
  if($FilePath -eq (Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe') -and -not $script:invalidSignature){[pscustomobject]@{Status='Valid';SignerCertificate=[pscustomobject]@{Subject='CN=Microsoft, O=Microsoft Corporation, C=US'}}}
  else{[pscustomobject]@{Status='NotSigned';SignerCertificate=$null}}
 }
 Test-TGFCTTPowerShell7
 $script:invalidSignature=$true;$failed=$false;try{Test-TGFCTTPowerShell7}catch{$failed=$true};$script:invalidSignature=$false
 if(-not $failed){throw 'Unsigned PowerShell accepted'}
}
& {
 $script:msixRoot=Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WindowsApps\Microsoft.PowerShell_7.7.1.0_x64__8wekyb3d8bbwe'
 $script:pkg=[pscustomobject]@{Name='Microsoft.PowerShell';PublisherId='8wekyb3d8bbwe';SignatureKind='Store';Status='Ok';IsFramework=$false;IsResourcePackage=$false;InstallLocation=$script:msixRoot}
 function Get-AppxPackage {param($Name,$ErrorAction) $script:pkg}
 function Get-Command {param($Name,$CommandType,[switch]$All,$ErrorAction) @()}
 function Test-Path {param($LiteralPath,$PathType) $false}
 function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction) [pscustomobject]@{Attributes=if($script:linked){[IO.FileAttributes]::ReparsePoint}else{[IO.FileAttributes]::Normal};PSIsContainer=$false;VersionInfo=[pscustomobject]@{ProductName='PowerShell';ProductMajorPart=7}}}
 function Get-AuthenticodeSignature {param($LiteralPath,$ErrorAction) [pscustomobject]@{Status=if($script:badSig){'NotSigned'}else{'Valid'};SignerCertificate=[pscustomobject]@{Subject='CN=Microsoft, O=Microsoft Corporation, C=US'}}}
 if((Get-TGFCTTRegisteredPowerShell7) -cne (Join-Path $script:msixRoot 'pwsh.exe')){throw 'Registered MSIX was not recognized'}
 Test-TGFCTTPowerShell7
 $script:badSig=$true;if(Get-TGFCTTRegisteredPowerShell7){throw 'Unsigned package executable accepted'};$script:badSig=$false
 $script:linked=$true;if(Get-TGFCTTRegisteredPowerShell7){throw 'Reparse package accepted'};$script:linked=$false
 $script:pkg.PublisherId='attacker';if(Get-TGFCTTRegisteredPowerShell7){throw 'Wrong publisher accepted'};$script:pkg.PublisherId='8wekyb3d8bbwe'
 $script:pkg.InstallLocation='C:\fixture\fake';if(Get-TGFCTTRegisteredPowerShell7){throw 'Unprotected package path accepted'}
}
$payload=Get-TGFCTTPayload
if((Get-TGFCTTBytesHash $payload) -cne $script:CTTPatchedSha){throw 'Pinned payload hash mismatch'}
$text=[Text.UTF8Encoding]::new($false,$true).GetString($payload)
foreach($pattern in @('(?m)^\s{4}\. \$script:CustomProfile\s*$','(?m)^Initialize-OptionalModule\s*$','(?m)^Initialize-PromptTool\s*$','(?m)^Invoke-ScheduledProfileUpdate\s*$','(?m)^Initialize-PSReadLine\s*$')){
 if([regex]::IsMatch($text,$pattern)){throw "Unchecked startup action remains: $pattern"}
}
if($text -notmatch 'Get-AuthenticodeSignature' -or $text -notmatch 'Microsoft Corporation' -or $text -notmatch 'function Initialize-PromptTool' -or $text -notmatch 'function Update-Profile'){throw 'Signed PSReadLine guard or explicit upstream helpers missing'}
$parse=$null;$null=[Management.Automation.Language.Parser]::ParseInput($text,[ref]$null,[ref]$parse)
if($parse.Count){throw 'Pinned profile has syntax errors'}
$manifestPath=Join-Path $root 'config\ctt-profile.json'
$licensePath=Join-Path $root 'config\ctt-profile-LICENSE.txt'
$manifestText=[IO.File]::ReadAllText((Resolve-Path $manifestPath))
if((Get-TGFCTTBytesHash ([IO.File]::ReadAllBytes((Resolve-Path $licensePath)))) -cne $script:CTTLicenseSha){throw 'Bundled MIT license mismatch'}
& {
 $script:fixtureManifest=$manifestText
 function Test-TGFCTTNoLink {param($Path)}
 function Get-Item {param($LiteralPath,$ErrorAction) [pscustomobject]@{Length=$script:fixtureManifest.Length;PSIsContainer=$false}}
 function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:fixtureManifest}
 foreach($field in 'commit','sha256','patchedSha256','licenseSha256','license','profileBase64'){
  $data=$manifestText|ConvertFrom-Json
  $data.$field=if($field -eq 'profileBase64'){'AA=='}else{'tampered'}
  $script:fixtureManifest=$data|ConvertTo-Json -Depth 4 -Compress
  $rejected=$false;try {Get-TGFCTTPayload}catch{$rejected=$true}
  if(-not $rejected){throw "Tampered manifest accepted: $field"}
 }
}
& {
 function Test-Path {param($LiteralPath) return $true}
 function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction)
  [pscustomobject]@{Attributes=if($LiteralPath -eq 'C:\Fixture\Linked'){[IO.FileAttributes]::ReparsePoint}else{[IO.FileAttributes]::Normal}}
 }
 $rejected=$false;try {Test-TGFCTTNoLink 'C:\Fixture\Linked\profile.ps1'}catch{$rejected=$true}
 if(-not $rejected){throw 'Linked ancestor accepted'}
}
$localPayload=Get-TGFCTTPayload -Option 'CTT Lokal (PowerShell 7)'
if((Get-TGFCTTBytesHash $localPayload) -cne $script:CTTLocalSha -or
   $localPayload.Length -le $payload.Length){throw 'Local CTT payload mismatch'}
$prefix=[byte[]]::new($payload.Length);[Array]::Copy($localPayload,0,$prefix,0,$payload.Length)
if((Get-TGFCTTBytesHash $prefix) -cne $script:CTTPatchedSha){throw 'Local variant changed base profile'}
$localText=[Text.UTF8Encoding]::new($false,$true).GetString($localPayload)
$localErrors=$null;$localAst=[Management.Automation.Language.Parser]::ParseInput($script:CTTLocalSnippet,[ref]$null,[ref]$localErrors)
if($localErrors.Count){throw 'Local prompt snippet syntax errors'}
foreach($name in 'ConvertFrom-TGFCTTThemeJson','Set-TGFCTTLocalPrompt'){
 $def=$localAst.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true)
 if(-not $def){throw "Missing helper $name"}
 . ([scriptblock]::Create($def.Extent.Text))
}
$theme=ConvertFrom-TGFCTTThemeJson '{"Schema":"tgf-ctt-theme-v1","PathColor":"Cyan","PromptColor":"Green","ShowTime":true}'
if($theme.PathColor -ne 'Cyan' -or -not $theme.ShowTime){throw 'Valid declarative theme rejected'}
foreach($bad in @(
 '{"Schema":"tgf-ctt-theme-v1","PathColor":"Red;Invoke-Expression","PromptColor":"Green","ShowTime":true}',
 '{"Schema":"tgf-ctt-theme-v1","PathColor":"Cyan","PromptColor":"Green","ShowTime":"true"}',
 '{"Schema":"tgf-ctt-theme-v1","PathColor":"Cyan","PromptColor":"Green","ShowTime":true,"command":"bad"}'
)){
 $reject=$false;try {ConvertFrom-TGFCTTThemeJson $bad}catch{$reject=$true}
 if(-not $reject){throw 'Invalid or executable-looking theme accepted'}
}
Set-TGFCTTLocalPrompt -PathColor Magenta -PromptColor Yellow -ShowTime
if($script:TGFCTTTheme.PathColor -ne 'Magenta' -or $script:TGFCTTTheme.PromptColor -ne 'Yellow' -or -not $script:TGFCTTTheme.ShowTime){throw 'Session prompt settings failed'}
if($localText -notmatch 'FileMode\]::CreateNew' -or $localText -notmatch 'SupportsShouldProcess' -or
   $script:CTTLocalSnippet -match 'Invoke-WebRequest|Invoke-RestMethod|Invoke-Expression|Start-Process|\.exe'){throw 'Local prompt must remain data-only and no-clobber'}
$script:fixturePayload=$payload
$script:fixtureLocal=$localPayload
$script:fakeFiles=@{}
$script:fakePaths=@{Profile='C:\TGF-fixture\PowerShell\Microsoft.PowerShell_profile.ps1';Snapshot='C:\TGF-fixture\backups\TGF-CTT-PROFILE-pwsh7.json'}
$script:failHash=$null
function Get-TGFCTTPayload {param($Option) if($Option -ceq 'CTT Lokal (PowerShell 7)'){return ,$script:fixtureLocal};return ,$script:fixturePayload}
function Get-TGFCTTPaths {[pscustomobject]$script:fakePaths}
function Test-TGFCTTNoLink {param($Path)}
function Get-TGFCTTUserSid {'S-1-5-21-TEST'}
function Test-TGFCTTPowerShell7 {if($script:noPwsh){throw 'pwsh missing'}}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param($Operation) & $Operation}
function New-Item {param($ItemType,$Path,[switch]$Force,$ErrorAction)}
function Test-Path {param($LiteralPath,$PathType)
 if($LiteralPath -eq $script:fakePaths.Profile -or $LiteralPath -eq $script:fakePaths.Snapshot){return $script:fakeFiles.ContainsKey($LiteralPath)}
 return $true
}
function Get-Item {param($LiteralPath,[switch]$Force,$ErrorAction)
 if(-not $script:fakeFiles.ContainsKey($LiteralPath)){throw 'Mock file missing'}
 [pscustomobject]@{PSIsContainer=$false;Length=$script:fakeFiles[$LiteralPath].Length;Attributes=[IO.FileAttributes]::Normal}
}
function Open-TGFCTTFile {param([string]$Path,[bool]$Create)
 if($Create -and $script:fakeFiles.ContainsKey($Path)){throw 'Mock file already exists'}
 if(-not $Create -and -not $script:fakeFiles.ContainsKey($Path)){throw 'Mock file missing'}
 $inner=[IO.MemoryStream]::new()
 if($script:fakeFiles.ContainsKey($Path)){$initial=[byte[]]$script:fakeFiles[$Path];$inner.Write($initial,0,$initial.Length)}
 $inner.Position=0
 if($Create){$script:fakeFiles[$Path]=[byte[]]@()}
 $stream=[pscustomobject]@{Path=$Path;Inner=$inner;Deleted=$false}
 $stream|Add-Member ScriptProperty Length {$this.Inner.Length}
 $stream|Add-Member ScriptProperty Position {$this.Inner.Position} {$this.Inner.Position=$args[0]}
 $stream|Add-Member ScriptMethod Read {param($bytes,$offset,$count) $this.Inner.Read($bytes,$offset,$count)}
 $stream|Add-Member ScriptMethod SetLength {param($length) $this.Inner.SetLength($length)}
 $stream|Add-Member ScriptMethod Write {param($bytes,$offset,$count)
  if($script:failHash -and (Get-TGFCTTBytesHash $bytes) -ceq $script:failHash){$script:failHash=$null;throw 'Simulated write failure'}
  $this.Inner.Write($bytes,$offset,$count)
 }
 $stream|Add-Member ScriptMethod Flush {param($flush)}
 $stream|Add-Member ScriptMethod Dispose {if($this.Deleted){$script:fakeFiles.Remove($this.Path)}else{$script:fakeFiles[$this.Path]=$this.Inner.ToArray()};$this.Inner.Dispose()}
 return $stream
}
function Remove-TGFCTTOpenFile {param($Stream) $Stream.Deleted=$true}
function Save-TGFCTTSnapshot {param($Path,$Snapshot)
 if($script:fakeFiles.ContainsKey($Path)){throw 'Mock snapshot exists'}
 $script:fakeFiles[$Path]=[Text.Encoding]::UTF8.GetBytes(($Snapshot|ConvertTo-Json -Compress))
}
$key='WPFWinUtilInstallPSProfile';$remove='WPFWinUtilUninstallPSProfile';$option='CTT Offline (PowerShell 7)'
$original=[Text.Encoding]::UTF8.GetBytes("ORIGINAL-profile")
$script:fakeFiles[$script:fakePaths.Profile]=$original
$preview=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Preview)
if($preview.Count -ne 1 -or -not $preview[0].Success -or $preview[0].Changed -or $script:fakeFiles.Count -ne 1){throw 'Preview modified files'}
if(!$preview[0].CanApply -or $preview[0].HasBackup){throw 'Invalid installation preview'}
$script:noPwsh=$true
$p=Invoke-TGFParityProfile -Key $key -Option $option -Action Preview
if($p.CanApply -or $p.Message -notmatch 'pwsh missing'){throw 'Missing PowerShell 7 enabled installation'}
$p=Invoke-TGFParityProfile -Key $remove -Option $option -Action Preview
if($p.CanApply -or $p.HasBackup){throw 'Missing snapshot enabled removal'}
$script:noPwsh=$false
$blocked=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply)
if($blocked.Count -ne 1 -or $blocked[0].Success -or $script:fakeFiles.Count -ne 1){throw 'Unconfirmed action accepted'}
$apply=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply -Confirmed)
if($apply.Count -ne 1 -or -not $apply[0].Success -or -not $apply[0].Changed -or
   (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne $script:CTTPatchedSha -or
   -not $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot)){throw "Apply failed: $($apply[0].Message)"}
$script:noPwsh=$true
$p=Invoke-TGFParityProfile -Key $key -Option $option -Action Preview
if($p.CanApply -or !$p.HasBackup){throw 'Snapshot did not block reinstall'}
$p=Invoke-TGFParityProfile -Key $remove -Option $option -Action Preview
if(!$p.CanApply -or !$p.HasBackup){throw 'Existing snapshot inaccessible without PowerShell 7'}
$script:noPwsh=$false
$double=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply -Confirmed)
if($double.Count -ne 1 -or $double[0].Success){throw 'Existing snapshot overwritten'}
$snapshotBytes=[byte[]]$script:fakeFiles[$script:fakePaths.Snapshot]
$originalSnapshot=[Text.Encoding]::UTF8.GetString($snapshotBytes)
foreach($field in 'OriginalHash','AppliedHash','Target','UserSid'){
 $snap=$originalSnapshot|ConvertFrom-Json
 $snap.$field='tampered'
 $script:fakeFiles[$script:fakePaths.Snapshot]=[Text.Encoding]::UTF8.GetBytes(($snap|ConvertTo-Json -Compress))
 $rejected=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Undo -Confirmed)
 if($rejected.Count -ne 1 -or $rejected[0].Success -or
    (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne $script:CTTPatchedSha){throw "Tampered snapshot accepted: $field"}
}
$script:fakeFiles[$script:fakePaths.Snapshot]=$snapshotBytes
$script:fakeFiles[$script:fakePaths.Profile]=[Text.Encoding]::UTF8.GetBytes('external edit')
$conflictPreview=Invoke-TGFParityProfile -Key $remove -Option $option -Action Preview
if($conflictPreview.CanApply -or $conflictPreview.Message -notmatch 'zwischenzeitlich geändert'){throw 'Conflict preview incorrectly allows restoration'}
$conflict=@(Invoke-TGFParityProfile -Key $remove -Option $option -Action Apply -Confirmed)
if($conflict.Count -ne 1 -or $conflict[0].Success -or -not $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot) -or
   [Text.Encoding]::UTF8.GetString($script:fakeFiles[$script:fakePaths.Profile]) -ne 'external edit'){throw 'Foreign profile overwritten'}
$script:fakeFiles[$script:fakePaths.Profile]=$payload
$undo=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Undo -Confirmed)
if($undo.Count -ne 1 -or -not $undo[0].Success -or $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot) -or
   (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne (Get-TGFCTTBytesHash $original)){throw "Original not restored: $($undo[0].Message)"}
$repeat=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply -Confirmed)
if($repeat.Count -ne 1 -or -not $repeat[0].Success){throw 'Repeated apply failed'}
function Get-TGFCTTPayload {throw 'Mock missing bundled source'}
$undo=@(Invoke-TGFParityProfile -Key $remove -Option $option -Action Apply -Confirmed)
function Get-TGFCTTPayload {param($Option) if($Option -ceq 'CTT Lokal (PowerShell 7)'){return ,$script:fixtureLocal};return ,$script:fixturePayload}
if($undo.Count -ne 1 -or -not $undo[0].Success){throw 'Explicit uninstall did not restore'}
$script:fakeFiles.Clear()
$apply=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply -Confirmed)
$undo=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Undo -Confirmed)
if($apply.Count -ne 1 -or -not $apply[0].Success -or $undo.Count -ne 1 -or -not $undo[0].Success -or $script:fakeFiles.Count){throw 'Originally missing profile not restored to absence'}
$script:fakeFiles.Clear();$script:fakeFiles[$script:fakePaths.Profile]=$payload
$already=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply -Confirmed)
if($already.Count -ne 1 -or -not $already[0].Success -or $already[0].Changed -or $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot)){throw 'Identical CTT file should be unchanged'}
$script:fakeFiles.Clear();$script:fakeFiles[$script:fakePaths.Profile]=$original
$script:failHash=$script:CTTPatchedSha
$failed=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply -Confirmed)
if($failed.Count -ne 1 -or $failed[0].Success -or $failed[0].Changed -or
   (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne (Get-TGFCTTBytesHash $original) -or
   -not $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot)){throw 'Apply failure did not retain safely restored profile and snapshot'}
$retry=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Undo -Confirmed)
if($retry.Count -ne 1 -or -not $retry[0].Success -or $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot)){throw 'Restored-original cleanup retry failed'}
$apply=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Apply -Confirmed)
$script:failHash=Get-TGFCTTBytesHash $original
$failed=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Undo -Confirmed)
if($failed.Count -ne 1 -or $failed[0].Success -or -not $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot) -or
   (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne $script:CTTPatchedSha){throw 'Undo failure did not restore CTT and retain original'}
$retry=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Undo -Confirmed)
if($retry.Count -ne 1 -or -not $retry[0].Success -or (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne (Get-TGFCTTBytesHash $original)){throw 'Undo retry failed'}
$bad=@(Invoke-TGFParityProfile -Key $key -Option 'another path' -Action Preview)
if($bad.Count -ne 1 -or $bad[0].Success){throw 'Unknown option accepted'}
'PASS pinned source and guarded startup, no-confirm, byte-exact backup, absent profile, external conflict, apply/undo failures and retry'

$localOption='CTT Lokal (PowerShell 7)'
$script:fakeFiles.Clear();$script:fakeFiles[$script:fakePaths.Profile]=$original
$localPreview=@(Invoke-TGFParityProfile -Key $key -Option $localOption -Action Preview)
if($localPreview.Count -ne 1 -or -not $localPreview[0].Success -or -not $localPreview[0].CanApply -or $localPreview[0].Message -notmatch 'farbigen Prompt'){throw 'Local option preview missing'}
$localApply=@(Invoke-TGFParityProfile -Key $key -Option $localOption -Action Apply -Confirmed)
if($localApply.Count -ne 1 -or -not $localApply[0].Success -or
   (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne $script:CTTLocalSha){throw "Local install failed: $($localApply[0].Message)"}
$wrongPreview=@(Invoke-TGFParityProfile -Key $remove -Option $option -Action Preview)
if($wrongPreview.Count -ne 1 -or $wrongPreview[0].CanApply){throw 'Offline option may not offer local variant restore'}
$wrongUndo=@(Invoke-TGFParityProfile -Key $key -Option $option -Action Undo -Confirmed)
if($wrongUndo.Count -ne 1 -or $wrongUndo[0].Success -or -not $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot)){throw 'Cross-variant restore was accepted'}
$localUndo=@(Invoke-TGFParityProfile -Key $key -Option $localOption -Action Undo -Confirmed)
if($localUndo.Count -ne 1 -or -not $localUndo[0].Success -or $script:fakeFiles.ContainsKey($script:fakePaths.Snapshot) -or
   (Get-TGFCTTBytesHash $script:fakeFiles[$script:fakePaths.Profile]) -cne (Get-TGFCTTBytesHash $original)){throw 'Local option restore failed'}
'PASS local prompt, declarative configuration, no-clobber, local profile and cross-variant restore protection'
