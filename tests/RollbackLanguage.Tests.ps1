#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Add-Type -TypeDefinition "using System.Collections.Generic; public static class TgfLanguage { public static bool English=false; public static Dictionary<string,string> Map=new Dictionary<string,string>(); public static string Text(string s) { string v; return English && Map.TryGetValue(s,out v) ? v : s; } }"
$dict=Get-Content (Join-Path $root 'src\i18n\rollback-fixes.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
foreach($property in $dict.PSObject.Properties){[TgfLanguage]::Map[$property.Name]=[string]$property.Value}
. (Join-Path $root 'src\core\RegistryChanges.ps1')
. (Join-Path $root 'src\core\SessionRollback.ps1')
$de='Rücknahme bestätigt, aber Sicherung konnte nicht entfernt werden. Sicherung vor erneutem Versuch prüfen.'
if((Get-TGFRollbackText $de) -cne $de){throw 'German fallback changed'}
[TgfLanguage]::English=$true
$line=Get-TGFRollbackCleanupLine -Id 'TGF-X' -Result @{CleanupPending=$true}
if($line -notmatch 'Undo was confirmed' -or $line -notmatch 'TGF-X'){throw 'English cleanup warning unavailable'}
$bad=ConvertFrom-TGFSessionJournal @('{')
if($bad.Success -or $bad.Error -notmatch 'Journal line 1 is invalid'){throw 'English session error unavailable'}
[TgfLanguage]::English=$false
'PASS rollback messages and session errors in German and English'
