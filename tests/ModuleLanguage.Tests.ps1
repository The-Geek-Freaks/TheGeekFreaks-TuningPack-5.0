#Requires -Version 5.1
# Offline language presentation tests; no device scan or system change.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
. (Join-Path $root 'src\gui\DiagnosticsView.ps1')
$old=[TgfLanguage]::Code
try {
 [TgfLanguage]::Override('en')
 $source=[pscustomobject]@{Section='Geräte';Title='Arbeitsspeicher';Status='Check';Value='C:\Temp\{literal}';Detail='User text: Arbeitsspeicher';SettingsUri='ms-settings:devices'}
 $row=ConvertTo-TGFDiagnosticDisplayRow $source
 if($row.Title -cne 'Memory' -or $row.Section -cne 'Devices'){throw 'Known bound labels not translated'}
 if($row.Value -cne $source.Value -or $row.Detail -cne $source.Detail -or $row.Status -cne 'Check' -or $row.SettingsUri -cne $source.SettingsUri -or $source.Title -cne 'Arbeitsspeicher'){throw 'Original row or user content changed'}
 $source.Detail='Aktuell verfügbarer Arbeitsspeicher. Windows verwendet freien Speicher auch als Cache.'
 $row=ConvertTo-TGFDiagnosticDisplayRow $source
 if($row.Detail -notlike 'Currently available memory*'){throw 'Known static diagnostic detail not translated'}
 $fmt=[TgfLanguage]::Text('Prüfung abgeschlossen · {0} Einträge')
 if(($fmt -f 42) -cne 'Check completed · 42 entries'){throw 'Dynamic scan count incorrect'}
 $fmt=[TgfLanguage]::Text('{0} Geräte. Nicht aktive Einträge sind kein zeitlich belegter Trennungsverlauf.')
 if(($fmt -f 3) -notlike '3 devices.*not a time-verified*'){throw 'Input history caveat lost'}
 [TgfLanguage]::Override('de')
 if((ConvertTo-TGFDiagnosticDisplayRow $source).Title -cne 'Arbeitsspeicher'){throw 'German row changed'}
 foreach($file in 'DiagnosticsView.ps1','GameReadiness.ps1','HardwareDoctorView.ps1','DisplayLabView.ps1','GameTrialsView.ps1','InputLab.ps1'){
  $tokens=$null;$errors=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root "src\gui\$file"),[ref]$tokens,[ref]$errors)
  if($errors.Count){throw "Parser error: $file"}
 }
 'PASS bound diagnostic labels, unchanged user data and IDs, dynamic count, caveat, DE and parsers'
}finally{[TgfLanguage]::Override($old)}
