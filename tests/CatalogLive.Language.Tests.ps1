#Requires -Version 5.1
# Offline language checks; no tweaks, profile actions, or user data changes.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
$old=[TgfLanguage]::Code
try {
 $map=Get-Content -LiteralPath (Join-Path $root 'src\i18n\catalog-live.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
 [TgfLanguage]::Override('en')
 foreach($p in $map.PSObject.Properties){if([TgfLanguage]::Text($p.Name) -cne $p.Value){throw "Missing English mapping: $($p.Name)"}}
 $template=[TgfLanguage]::Text('{0} angewendet, {1} Fehler, {2} übersprungen')
 $value='C:\Temp\{literal}'
 if(($template -f $value,2,3) -cne 'C:\Temp\{literal} applied, 2 errors, 3 skipped'){throw 'Dynamic value changed'}
 [TgfLanguage]::Override('de')
 if([TgfLanguage]::Text('Ohne Sicherung') -cne 'Ohne Sicherung'){throw 'German text changed'}
 foreach($name in 'MainWindow.ps1','MainWindow.TabHandlers.ps1','StartCenter.ps1'){
  $tokens=$null;$errors=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root "src\gui\$name"),[ref]$tokens,[ref]$errors)
  if($errors.Count){throw "Parser error: $name"}
 }
 'PASS live catalog translations, German fallback, dynamic values, and GUI parsers'
}finally{[TgfLanguage]::Override($old)}
