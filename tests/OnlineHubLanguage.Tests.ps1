#Requires -Version 5.1
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Web.Extensions
$dict=Get-Content (Join-Path $PSScriptRoot '..\src\i18n\online.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
Add-Type -TypeDefinition @'
using System.Collections.Generic;
public static class TgfLanguage {
 public static bool English=true;
 public static Dictionary<string,string> Values=new Dictionary<string,string>();
 public static string Text(string value){string v;return Values.TryGetValue(value,out v)?v:value;}
}
'@
foreach($p in $dict.PSObject.Properties){[TgfLanguage]::Values[$p.Name]=[string]$p.Value}
function Get-TGFTweakCatalog {
 $item=[pscustomobject]@{Id='TGF-TEST';Name='English setting';NameDE='Deutsche Einstellung';Risk='Safe'}
 $item|Add-Member ScriptMethod IsApplicable {$true};$item
}
function Get-TGFOnlineBoard {throw 'Network not allowed'}
function Test-TGFOnlineId {return $true}
. (Join-Path $PSScriptRoot '..\src\core\HubWorkflow.ps1')
. (Join-Path $PSScriptRoot '..\src\gui\OnlineHubView.ps1')
function ConvertTo-TGFOnlineProfile {param($Row) [pscustomobject]@{name='Creator profile';tweaks=@('TGF-TEST')} }
function Get-TGFSystemCompatibility {@{Success=$true}}
function Test-TGFTweakCompatibility {@{Safe=$true}}
function Get-TGFAppliedTweaks {@()}
$row=[pscustomobject]@{id='aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';kind='profile';profileShared=$true;ProfileUnavailable=$false}
$result=Invoke-TGFHubWorkflow -Action Compare -Kind profile -Row $row
if(-not $result.Success -or $result.Message -notmatch 'English setting' -or $result.Message -match 'Deutsche Einstellung' -or $result.Message -notmatch 'Risk Safe'){throw "English profile preview failed: $($result.Message)"}
if((Get-TGFHubText '{0:N2} CPU-Pkt.') -notmatch 'CPU'){throw 'Score translation missing'}
if((Get-TGFHubRankBadge -Kind system -Rank 2 -Score 100 -Own $false).Text -ne 'Silver'){throw 'Rank badge not translated'}
if((Get-TGFHubText 'Gesamter Zeitraum') -cne 'All time'){throw 'Missing all-time period'}
if(-not (Show-TGFOnlineHub -SelfTest).Success){throw 'Hub WPF failed'}
& {
 function Get-TGFOnlineBoard {throw 'Ungültiges Feld: Alias'}
 $validation=Invoke-TGFHubWorkflow -Action List -Kind profile
 if($validation.Success -or $validation.Message -cne 'Invalid field: Alias'){throw "Field name not preserved: $($validation.Message)"}
}
[TgfLanguage]::English=$false
$result=Invoke-TGFHubWorkflow -Action Compare -Kind profile -Row $row
if($result.Message -notmatch 'Deutsche Einstellung'){throw 'German fallback failed'}
'PASS: English profile, risk, score, badge, WPF and German fallback'
