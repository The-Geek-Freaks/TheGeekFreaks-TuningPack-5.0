#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
foreach($file in @('src\core\AccountProfiles.ps1','src\gui\AccountProfilesView.ps1')){$t=$null;$e=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root $file),[ref]$t,[ref]$e);if($e.Count){throw $e[0]}}
. (Join-Path $root 'src\core\AccountProfiles.ps1')
$script:sid='S-1-5-21-111-222-333-1001';$script:failReadback=$false;$script:state=@{Exists=$false;Kind='';Value=$null};$script:journal=$null;$script:writes=0;$script:blocked=$false
function Assert-TGFAccountProfile {param($Sid) if($Sid -cne $script:sid){throw 'unknown account'};return @{Sid=$Sid;Name='Fixture';Domain='Test'}}
$legacy=@([pscustomobject]@{Name='ForceActiveDesktopOn';Kind='DWord';Value=1},[pscustomobject]@{Name='NoActiveDesktop';Kind='DWord';Value=1},[pscustomobject]@{Name='NoActiveDesktopChanges';Kind='DWord';Value=1})
if(-not (Test-TGFAccountPolicyEntries -Entries $legacy -Id Extensions)){throw 'Unrelated default desktop policies incorrectly block'}
foreach($policy in 'NoFolderOptions','ClassicShell'){
 if(Test-TGFAccountPolicyEntries -Entries @([pscustomobject]@{Name=$policy;Kind='DWord';Value=1}) -Id Extensions){throw ('Enabled policy did not block: '+$policy)}
 if(-not (Test-TGFAccountPolicyEntries -Entries @([pscustomobject]@{Name=$policy;Kind='DWord';Value=0}) -Id Extensions)){throw ('Disabled policy incorrectly blocks: '+$policy)}
 if(Test-TGFAccountPolicyEntries -Entries @([pscustomobject]@{Name=$policy;Kind='String';Value='0'}) -Id Extensions){throw ('Unexpected policy type did not block: '+$policy)}
}
if(Test-TGFAccountPolicyEntries -Entries @([pscustomobject]@{Name='HideFileExt';Kind='DWord';Value=0}) -Id Extensions){throw 'Specific managed preference did not block'}
function Assert-TGFAccountPolicies {param($Sid,$Id) if($script:blocked){throw 'managed'}}
function Get-TGFAccountValue {param($Sid,$Id) return @{}+$script:state}
function Set-TGFAccountValue {param($Sid,$Id,$State) $script:writes++;$script:state=@{}+$State;if($script:failReadback){throw 'mock write failed after state change'}}
function Read-TGFAccountJournal {param($Sid,$Id) return $script:journal}
function Write-TGFAccountJournal {param($Record) if($script:journal){throw 'duplicate'};$script:journal=$Record}
function Remove-TGFAccountJournal {param($Sid,$Id) $script:journal=$null}
function Check($condition,$message){if(!$condition){throw $message}}
$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions
Check ($p.Success -and $p.CanApply -and !$p.CanUndo -and !$script:writes) 'Preview must not write'
$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions -Action Apply -Stamp $p.Stamp
Check (!$r.Success -and !$script:writes) 'Missing consent must block'
$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions -Action Apply -Confirmed -Stamp 'stale'
Check (!$r.Success -and !$script:writes) 'Stale preview must block'
$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions -Action Apply -Confirmed -Stamp $p.Stamp
Check ($r.Success -and $script:writes -eq 1 -and $script:journal -and $script:state.Value -eq 0) 'Apply and journal failed'
$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions
Check ($p.CanUndo -and !$p.CanApply) 'Journal should enable undo only'
$script:state=@{Exists=$true;Kind='DWord';Value=3}
$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions -Action Undo -Confirmed -Stamp $p.Stamp
Check (!$r.Success -and $script:state.Value -eq 3 -and $script:journal) 'Drift must preserve external value and journal'
$script:state=@{Exists=$true;Kind='DWord';Value=0};$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions
$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Extensions -Action Undo -Confirmed -Stamp $p.Stamp
Check ($r.Success -and !$script:state.Exists -and !$script:journal) 'Undo must restore absence'
$script:state=@{Exists=$true;Kind='DWord';Value=7};$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Checkboxes
$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Checkboxes -Action Apply -Confirmed -Stamp $p.Stamp
$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Checkboxes;$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Checkboxes -Action Undo -Confirmed -Stamp $p.Stamp
Check ($r.Success -and $script:state.Value -eq 7 -and $script:state.Kind -eq 'DWord') 'Undo must restore exact DWORD'
$script:state=@{Exists=$true;Kind='DWord';Value=9};$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Types
$script:failReadback=$true;$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Types -Action Apply -Confirmed -Stamp $p.Stamp;$script:failReadback=$false
Check (!$r.Success -and $null -eq $r.Changed -and $script:journal -and $script:state.Value -eq 1) 'Partial failure must preserve journal and report unknown change'
$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Types;$r=Invoke-TGFAccountProfile -Sid $script:sid -Id Types -Action Undo -Confirmed -Stamp $p.Stamp
Check ($r.Success -and $script:state.Value -eq 9 -and !$script:journal) 'Recovery after partial failure failed'
$script:blocked=$true;$p=Invoke-TGFAccountProfile -Sid $script:sid -Id Types
Check (!$p.Success) 'Policy must block preview and mutation'
$p=Invoke-TGFAccountProfile -Sid 'S-1-5-21-111-222-333-9999' -Id Extensions
Check (!$p.Success) 'Unknown account must be blocked'
. (Join-Path $root 'src\gui\AccountProfilesView.ps1')
$gui=Show-TGFAccountProfiles -SelfTest
Check $gui.Success 'WPF self-test failed'
'PASS isolated account preview, consent, drift, typed/absent undo, policies and WPF'

# Exercise the actual value functions against an in-memory registry fixture.
$tokens=$null;$errors=$null;$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'src\core\AccountProfiles.ps1'),[ref]$tokens,[ref]$errors)
foreach($name in 'Get-TGFAccountValue','Set-TGFAccountValue'){$f=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true);. ([scriptblock]::Create($f.Extent.Text))}
$script:keyExists=$false;$script:values=@{};$script:key=[pscustomobject]@{};$script:parent=[pscustomobject]@{};$script:rootKey=[pscustomobject]@{}
$script:key|Add-Member ScriptMethod GetValueNames {return @($script:values.Keys)}
$script:key|Add-Member ScriptMethod GetValueKind {param($n) return [Microsoft.Win32.RegistryValueKind]::DWord}
$script:key|Add-Member ScriptMethod GetValue {param($n,$d,$o) return $script:values[$n]}
$script:key|Add-Member ScriptMethod SetValue {param($n,$v,$k) $script:values[$n]=[int]$v}
$script:key|Add-Member ScriptMethod DeleteValue {param($n,$throw) $script:values.Remove($n)}
$script:key|Add-Member ScriptMethod Flush {}
$script:key|Add-Member ScriptMethod Dispose {}
$script:parent|Add-Member ScriptMethod OpenSubKey {param($n,$write) if($script:keyExists){return $script:key};return $null}
$script:parent|Add-Member ScriptMethod CreateSubKey {param($n) $script:keyExists=$true;return $script:key}
$script:parent|Add-Member ScriptMethod Dispose {}
$script:rootKey|Add-Member ScriptMethod OpenSubKey {param($n,$write) if($n -eq $script:TGFAccountSubkey){if($script:keyExists){return $script:key};return $null};return $script:parent}
$script:rootKey|Add-Member ScriptMethod Dispose {}
function Open-TGFAccountRoot {param($Sid) return $script:rootKey}
$absent=Get-TGFAccountValue -Sid $script:sid -Id Extensions
Check (!$absent.Exists -and !$script:keyExists) 'Missing Advanced key must preview as absent'
Set-TGFAccountValue -Sid $script:sid -Id Extensions -State @{Exists=$true;Kind='DWord';Value=0}
Check ($script:keyExists -and $script:values.HideFileExt -eq 0) 'Apply must create Advanced and write fixed value'
$script:values.Foreign=7
Set-TGFAccountValue -Sid $script:sid -Id Extensions -State $absent
Check ($script:keyExists -and !$script:values.ContainsKey('HideFileExt') -and $script:values.Foreign -eq 7) 'Undo must preserve key and foreign value'
'PASS irrelevant/active/malformed policies and absent Advanced key fixture'
