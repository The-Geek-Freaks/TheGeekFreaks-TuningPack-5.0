#Requires -Version 5.1
# Pure fixtures only: no adapter enumeration or achievement-file access.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\gui\NetworkLab.ps1')
$guid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
$suggestion=[pscustomobject]@{InterfaceGuid=$guid;InterfaceIndex=7;Profile='throughput'}
$item=[pscustomobject]@{Guid=$guid;Index=7;Virtual=$false;Status='Up'}
$r=Resolve-TGFNetworkSuggestion $suggestion @($item) @('throughput')
if(!$r -or $r.Index -ne 7 -or $r.Profile -cne 'throughput'){throw 'Valid suggestion rejected'}
foreach($bad in @(
 [pscustomobject]@{Guid='bbbbbbbb-bbbb-cccc-dddd-eeeeeeeeeeee';Index=7;Virtual=$false;Status='Up'},
 [pscustomobject]@{Guid=$guid;Index=8;Virtual=$false;Status='Up'},
 [pscustomobject]@{Guid=$guid;Index=7;Virtual=$true;Status='Up'},
 [pscustomobject]@{Guid=$guid;Index=7;Virtual=$false;Status='Down'}
)){if(Resolve-TGFNetworkSuggestion $suggestion @($bad) @('throughput')){throw 'Wrong adapter accepted'}}
if(Resolve-TGFNetworkSuggestion $suggestion @($item,$item) @('throughput')){throw 'Duplicate adapter accepted'}
if(Resolve-TGFNetworkSuggestion $suggestion @($item) @('balanced')){throw 'Unknown profile accepted'}
$source=${function:Add-TGFNetworkAchievement}.ToString().Replace(". (Join-Path `$Core 'SocialFeatures.ps1')",'')
Set-Item Function:\Test-TGFNetworkAchievement -Value ([scriptblock]::Create($source))
$script:events=@()
function Add-TGFVerifiedAchievementEvent {param($Kind,$EvidenceId,[switch]$Confirmed) $script:events+=@("$Kind|$EvidenceId|$Confirmed")}
Test-TGFNetworkAchievement -Result @{Success=$true;Changed=$true} -Action AdvisorPreview -Core 'ignored'
Test-TGFNetworkAchievement -Result @{Success=$false;Changed=$true} -Action AdvisorApply -Core 'ignored'
Test-TGFNetworkAchievement -Result @{Success=$true;Changed=$false} -Action AdvisorApply -Core 'ignored'
if($script:events.Count){throw 'Unverified achievement recorded'}
Test-TGFNetworkAchievement -Result @{Success=$true;Changed=$true} -Action AdvisorApply -Core 'ignored'
if($script:events.Count -ne 1 -or $script:events[0] -cne 'Network|adapter-option|True'){throw 'Verified event missing or not data-minimizing'}
'PASS exact adapter GUID/index selection, failure/no-op and verified event mocks'
