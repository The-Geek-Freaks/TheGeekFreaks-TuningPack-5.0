#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$dict=Get-Content (Join-Path $root 'src\i18n\online.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
Add-Type -TypeDefinition "using System.Collections.Generic; public static class TgfLanguage { public static bool English=false; public static Dictionary<string,string> Map=new Dictionary<string,string>(); public static string Text(string s) { string v; return English && Map.TryGetValue(s,out v) ? v : s; } }"
foreach($p in $dict.PSObject.Properties){[TgfLanguage]::Map[$p.Name]=[string]$p.Value}
. (Join-Path $root 'src\gui\OnlineHubView.ps1')
if((Get-TGFHubRankBadge -Kind cpu -Rank 2 -Score 100 -Own $false).Text -cne 'Silber'){throw 'German fallback failed'}
[TgfLanguage]::English=$true
if((Get-TGFHubRankBadge -Kind cpu -Rank 2 -Score 100 -Own $false).Text -cne 'Silver'){throw 'English rank failed'}
if((Get-TGFHubText 'Abbrechen') -cne 'Cancel'){throw 'English state failed'}
$fmt=Get-TGFHubText 'Eigenen Eintrag von {0} löschen? Bereich: {1} · Kennung: {2}. Diese Aktion kann nicht automatisch rückgängig gemacht werden.'
$msg=$fmt -f 'Alias_1','cpu','abc123'
if($msg -notmatch 'Alias_1' -or $msg -notmatch 'abc123' -or $msg -notmatch 'cannot be automatically undone'){throw 'Consent message failed'}
[TgfLanguage]::English=$false
'PASS localized fixed UI messages, rank and consent with identity intact'
