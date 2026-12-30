#Requires -Version 5.1
# No network, file mutations, or Windows settings. Simulates WP and a local exchange.
$ErrorActionPreference='Stop'
function Get-TGFTweakCatalog {
 $x=[pscustomobject]@{Id='TGF-OK-001';Name='Example';NameDE='Beispiel';Quality=@{Blocked=$false};Risk='Safe'}
 $x|Add-Member ScriptMethod IsApplicable {$true}
 return $x
}
. (Join-Path $PSScriptRoot '..\src\core\OnlineHub.ps1')
. (Join-Path $PSScriptRoot '..\src\core\HubWorkflow.ps1')
function Get-TGFHubBuild { '26100' }
function Read-TGFHubFile {param($Path) $script:local}
function Get-TGFSystemCompatibility {@{Success=$true}}
function Test-TGFTweakCompatibility {@{Safe=$true}}
function Get-TGFAppliedTweaks {@()}
function Invoke-TGFOnlineTransport {
 param($Method,$Path,$Body)
 $script:calls++
 if($Method -ne 'GET'){throw 'Unexpected write'}
 if($script:offline){throw (Get-TGFOnlineFailure ([Net.WebException]::new('from Windows',[Net.WebExceptionStatus]::Timeout)))}
 return [pscustomobject]@{ok=$true;rows=$script:rows}
}
function Save-TGFHubProfile {param($Profile,$Path) $script:written=$Profile}
function Open-TGFHubProfile {param($Profile) $script:launched=$Profile}
$script:calls=0
$script:local=[pscustomobject]@{name='Test';tweaks=@('TGF-OK-001');command='Never execute file content'}
$l=Invoke-TGFHubWorkflow -Action Local -Kind profile -Path 'C:\fixture.json'
if(!$l.Success -or !$l.CanOpen -or !$l.LocalRow.LocalFile -or !$l.Stamp -or $l.LocalRow.PSObject.Properties.Name -contains 'command'){throw "Local review failed $($l.Message)"}
$a=@{Kind='profile';Row=$l.LocalRow;Stamp=$l.Stamp}
if((Invoke-TGFHubWorkflow @a -Action Open).Success -or $script:launched){throw 'Missing consent'}
$r=Invoke-TGFHubWorkflow @a -Action Save -Path 'C:\saved.json'
if(!$r.Success -or $script:written.formatVersion -ne 2 -or $script:written.tweaks[0] -cne 'TGF-OK-001' -or $script:written.PSObject.Properties.Name.Count -ne 3){throw 'Unexpected export'}
$l.LocalRow.profileName='Other'
if((Invoke-TGFHubWorkflow @a -Action Open -Confirmed).Success -or $script:launched){throw 'Stale local review'}
foreach($ids in @(,@('TGF-UNKNOWN-001')) + @(,@('TGF-OK-001','TGF-OK-001'))){
 $script:local.tweaks=$ids
 if((Invoke-TGFHubWorkflow -Action Local -Kind profile -Path 'C:\fixture.json').Success){throw 'Bad local IDs accepted'}
}
if($script:calls){throw 'Local review reached network'}
$script:offline=$true
$r=Invoke-TGFHubWorkflow -Action List -Kind profile
if($r.Success -or $r.Message -notmatch 'nicht erreichbar' -or $script:calls -ne 1){throw "No offline message: $($r.Message)"}
$script:offline=$false
$good=New-TGFOnlinePayload -Kind profile -Alias 'Alex' -Score 0 -ProfileName 'Gaming' -ShareProfile -TweakIds @('TGF-OK-001') -WindowsBuild '26100'
$good|Add-Member NoteProperty id ('a'*32)
$good|Add-Member NoteProperty rank 2
$good|Add-Member NoteProperty date '2026-12-28T10:00:00Z'
$script:rows=@([pscustomobject]@{kind='broken'},$good)
$r=Invoke-TGFHubWorkflow -Action List -Kind profile
if(!$r.Success -or $r.Rows.Count -ne 1 -or $r.Rows[0].rank -ne 2 -or $r.Skipped -ne 1){throw "Bad row suppressed the list or changed ranks: $($r.Message)"}
$script:rows=@([pscustomobject]@{kind='broken'})
if((Invoke-TGFHubWorkflow -Action List -Kind profile).Success){throw 'Malformed board treated as empty'}
$script:rows=@()
$r=Invoke-TGFHubWorkflow -Action List -Kind profile
if(!$r.Success -or $r.Rows.Count){throw 'Empty board reported as failure'}
'PASS offline file review, consent, stale selection, no network, timeout, malformed and empty boards'
