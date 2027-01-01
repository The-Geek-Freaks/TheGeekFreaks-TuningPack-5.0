#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\ShellPreferences.ps1')
$script:value=0;$script:saved=$null;$script:build=@{Build=26340;Revision=9577};$script:writes=0
function Get-TGFShellBuild {return $script:build}
$script:policy=''
function Test-TGFShellPolicy {param($Definition) return $script:policy}
$script:policy='LockedStartLayout'
if((Invoke-TGFShellPreference -Id preview -Value 1).Success -or $script:writes){throw 'Policy bypass'}
$script:policy=''
function Read-TGFRegistryValue {param($Target) return @{Path=$Target.Path;Name=$Target.Name;Exists=$true;Kind='DWord';Value=$script:value}}
function Write-TGFRegistryValue {param($Target,$Expected) if($Expected.Value -ne $script:value){throw 'conflict'};$script:value=$Target.Value;$script:writes++}
function Test-TGFRegistryEqual {param($a,$b) return ($a.Exists -eq $b.Exists -and $a.Kind -ceq $b.Kind -and $a.Value -eq $b.Value)}
function Read-TGFShellReceipt {param($Definition) return $script:saved}
function Invoke-TGFRegistryChangeCore {
 param([string]$Id,[array]$Plan,[array]$ExpectedBefore,[switch]$Undo)
 if($ExpectedBefore.Count -ne 1 -or $ExpectedBefore[0].Value -ne $script:value){throw 'Missing expected value'}
 if(!$Undo){$script:saved=@{Id=$Id;Original=$script:value;Target=$Plan[0].Value};Write-TGFRegistryValue $Plan[0] $ExpectedBefore[0]}
 else{if($Id -cne $script:saved.Id -or $Plan[0].Value -ne $script:saved.Target){throw 'Wrong target'};$script:value=$script:saved.Original;$script:saved=$null}
}
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param($Operation) & $Operation}
$p=Invoke-TGFShellPreference -Id preview -Value 1
if(!$p.Success -or !$p.CanApply -or !$p.Stamp -or $script:writes){throw 'preview failed'}
if((Invoke-TGFShellPreference -Id preview -Value 1 -Action Apply -Stamp $p.Stamp).Success){throw 'confirmation bypassed'}
$a=Invoke-TGFShellPreference -Id preview -Value 1 -Action Apply -Stamp $p.Stamp -Confirmed
if(!$a.Success -or $script:value -ne 1 -or $script:saved.Original -ne 0){throw 'apply failed'}
$p=Invoke-TGFShellPreference -Id preview -Value 0
if(!$p.HasBackup){throw 'backup absent'}
$script:value=0
$u=Invoke-TGFShellPreference -Id preview -Value 0 -Action Undo -Stamp $p.Stamp -Confirmed
if($u.Success -or $script:value -ne 0 -or !$script:saved){throw 'stale preview accepted'}
$script:value=1;$p=Invoke-TGFShellPreference -Id preview -Value 0
$u=Invoke-TGFShellPreference -Id preview -Value 0 -Action Undo -Stamp $p.Stamp -Confirmed
if(!$u.Success -or $script:value -ne 0 -or $script:saved){throw 'undo failed'}
$script:build=@{Build=26340;Revision=9576}
if((Invoke-TGFShellPreference -Id preview -Value 0).Success){throw 'unsupported build accepted'}
$script:build=@{Build=28000;Revision=3086}
if(!(Invoke-TGFShellPreference -Id startsize -Value 2).Success){throw 'start menu preview failed'}
. (Join-Path $root 'src\gui\ShellPreferencesView.ps1')
if(!(Show-TGFShellPreferences -SelfTest).Success){throw 'WPF self-test failed'}
'PASS build gates, mock apply/readback/undo, stale preview, consent and WPF'
