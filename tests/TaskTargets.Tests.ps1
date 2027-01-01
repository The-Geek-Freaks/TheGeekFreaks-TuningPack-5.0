#Requires -Version 5.1
# All task and filesystem functions are mocked. No scheduled task or host state is accessed.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $PSScriptRoot '..\src\core\TaskTargets.ps1')
$all=@(Get-TGFTweakCatalog)
$recognized=@($all|Where-Object {Get-TGFTaskTargetPlan $_.ApplyCommand})
if($recognized.Count -ne 16){throw "Unexpected task recognition count $($recognized.Count)"}
$plan=Get-TGFTaskTargetPlan "schtasks /Change /TN '\Microsoft\Windows\Maps\MapsUpdateTask' /Disable"
if(-not $plan -or $plan.Path -ne '\Microsoft\Windows\Maps\MapsUpdateTask'){throw 'Exact parser failed'}
foreach($cmd in @("schtasks /Change /TN '\Microsoft\Windows\Maps\*' /Disable","schtasks /Change /TN '\Microsoft\Windows\Maps\MapsUpdateTask' /Disable; whoami","schtasks /Change /TN '\Microsoft\Windows\WindowsUpdate\Automatic App Update' /Disable","Get-ScheduledTask -TaskPath '\Microsoft\Windows\Maps\' | Disable-ScheduledTask","Disable-ScheduledTask -TaskName '\Microsoft\Windows\Shell\FamilySafetyMonitor'")){
 if(Get-TGFTaskTargetPlan $cmd){throw 'Unsafe or broad task accepted'}
}
$xml='<Task xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task"><Settings><Enabled>true</Enabled></Settings><Actions><Exec><Command>fixture.exe</Command></Exec></Actions></Task>'
$h=Get-TGFTaskDefinitionHash $xml
if($h -ne (Get-TGFTaskDefinitionHash $xml.Replace('true','false')) -or $h -eq (Get-TGFTaskDefinitionHash $xml.Replace('fixture.exe','other.exe'))){throw 'Definition comparison failed'}
$blocked=$false;try{Get-TGFTaskDefinitionHash '<!DOCTYPE Task [<!ENTITY x SYSTEM "file:///x">]><Task>&x;</Task>'}catch{$blocked=$true};if(-not $blocked){throw 'DTD accepted'}
function Get-TGFRegisteredTask {param($Plan) $script:mockTask}
$script:mockTask=$null
if($null -ne (Get-TGFTaskTargetState $plan)){throw 'Missing task misreported'}
$script:mockTask=[pscustomobject]@{Xml=$xml;Enabled=$true;State=2}
if(!(Get-TGFTaskTargetState $plan).Running){throw 'Queued task allowed'}
$script:mockTask.State=3
$denied=$false;try{Set-TGFTaskTargetState $plan $false 'changed'}catch{$denied=$true}
if(!$denied -or !$mockTask.Enabled){throw 'Definition replaced before write'}
Set-TGFTaskTargetState $plan $false $h
if($mockTask.Enabled){throw 'Validated write missing'}
$script:value=$true;$script:running=$false;$script:hash=$h;$script:store=@{};$script:writes=0
function Invoke-TGFSerialized {param($Operation) & $Operation}
function Get-TGFTaskTargetState {param($Plan) [pscustomobject]@{Enabled=[bool]$script:value;Running=[bool]$script:running;DefinitionHash=$script:hash}}
function Set-TGFTaskTargetState {param($Plan,[bool]$Enabled) $script:writes++;$script:value=$Enabled}
function Test-Path {param($LiteralPath,$PathType) $script:store.ContainsKey($LiteralPath)}
function Get-ChildItem {param($LiteralPath,$Filter,[switch]$File,$ErrorAction) @()}
function Save-TGFTaskTargetSnapshot {param($Path,$Record) $script:store[$Path]=$Record|ConvertTo-Json|ConvertFrom-Json}
function Read-TGFTaskTargetSnapshot {param($Path) $script:store[$Path]}
function Remove-TGFTaskTargetSnapshot {param($Path) $script:store.Remove($Path)}
$r=Invoke-TGFTaskTargetChange -Id ONE -Plan $plan
if(-not $r.Success -or -not $r.Changed -or $value -or $store.Count -ne 1){throw 'Apply failed'}
$r=Invoke-TGFTaskTargetChange -Id ONE -Plan $plan
if(-not $r.Success -or $r.Changed -or $writes -ne 1){throw 'Reapplication incorrectly reported a change'}
$script:value=$true
foreach($undo in @($false,$true)){
 $blocked=$false;try{Invoke-TGFTaskTargetChange -Id ONE -Plan $plan -Undo:$undo}catch{$blocked=$true}
 if(!$blocked -or $writes -ne 1 -or $store.Count -ne 1){throw 'Externally re-enabled task changed or backup removed'}
}
function Get-ChildItem {param($LiteralPath,$Filter,[switch]$File,$ErrorAction) foreach($k in $script:store.Keys){[pscustomobject]@{FullName=$k}}}
$blocked=$false;try{Invoke-TGFTaskTargetChange -Id TWO -Plan $plan}catch{$blocked=$true}
if(-not $blocked -or $writes -ne 1 -or $store.Count -ne 1){throw 'Alias collision accepted'}
$script:value=$false
$script:hash='foreign';$blocked=$false
try{Invoke-TGFTaskTargetChange -Id ONE -Plan $plan -Undo}catch{$blocked=$true}
if(-not $blocked -or $writes -ne 1 -or $store.Count -ne 1){throw 'Changed definition overwritten'}
$script:hash=$h;$script:running=$true;$blocked=$false
try{Invoke-TGFTaskTargetChange -Id ONE -Plan $plan -Undo}catch{$blocked=$true}
if(-not $blocked -or $writes -ne 1){throw 'Running task touched'}
$script:running=$false;$r=Invoke-TGFTaskTargetChange -Id ONE -Plan $plan -Undo
if(-not $r.Success -or -not $value -or $store.Count){throw 'Undo failed'}
$script:value=$false;$blocked=$false
try{Invoke-TGFTaskTargetChange -Id TWO -Plan $plan}catch{$blocked=$true}
if(-not $blocked -or $store.Count){throw 'Inactive initial task treated as an applied change'}
'PASS exact task parser, guarded mock changes, definition identity and rollback'
