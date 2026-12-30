# No host settings or UI changes; exercise language helpers with a mock class.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$files=@('src/gui/MainWindow.ps1','src/gui/MainWindow.TabHandlers.ps1','src/gui/GuidedSetupView.ps1','src/launcher.ps1')
foreach($file in $files){$errors=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root $file),[ref]$null,[ref]$errors);if($errors){throw "$file parser: $errors"}}
$main=Get-Content (Join-Path $root 'src/gui/MainWindow.ps1') -Raw -Encoding UTF8
if($main -notmatch '\[TgfLanguage\]::Override\(\$Language\)' -or $main -notmatch '\[TgfLanguage\]::Override\(\[string\]\$newLang\)'){throw 'Classic language is not synchronized on entry and change'}
$tabs=Get-Content (Join-Path $root 'src/gui/MainWindow.TabHandlers.ps1') -Raw -Encoding UTF8
if(@([regex]::Matches($tabs,'\$this.Tag -eq ''Vorschau''')).Count -ne 2 -or @([regex]::Matches($tabs,'\$this.Tag -eq ''Rücknahme''')).Count -ne 2){throw 'Dialog actions must use stable tags'}
$folder=Join-Path $root 'src/i18n'
$files=@(Get-ChildItem $folder -Filter '*.en.json' -File)
$all=@{};foreach($file in $files){$o=Get-Content $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json;foreach($p in $o.PSObject.Properties){if($all.ContainsKey($p.Name)){throw "Duplicate translation: $($p.Name)"};$all[$p.Name]=$p.Value}}
foreach($key in @('Gerät: {0}','Gruppe 0, logische Prozessoren: {0}, Maske {1}.','MSI anfordern','Vorzustand: {0}')){if(!$all.ContainsKey($key)){throw "Translation missing: $key"}}
$own=Get-Content (Join-Path $folder 'main-runtime.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
foreach($p in $own.PSObject.Properties){$a=@([regex]::Matches($p.Name,'\{\d+\}')|ForEach-Object Value|Sort-Object);$b=@([regex]::Matches($p.Value,'\{\d+\}')|ForEach-Object Value|Sort-Object);if(($a -join ',') -cne ($b -join ',')){throw "Placeholder mismatch: $($p.Name)"}}
'PASS PowerShell parser, language synchronization, stable dialog tags, dictionary uniqueness and placeholders'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
[void][Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
$previous=[TgfLanguage]::Code
try{
 [TgfLanguage]::Override('en')
 $preview=[TgfLanguage]::Text("Gerät: Test`nPCI\VEN_1234\ABC`nGruppe 0, logische Prozessoren: 0, 2, Maske 0x5.`nSicherung vorhanden: True.")
 if($preview -notmatch 'Device: Test' -or $preview -notmatch 'Group 0, logical processors: 0, 2, mask 0x5\.' -or $preview -notmatch 'Backup exists: True\.' -or $preview -notmatch 'PCI\\VEN_1234\\ABC'){throw "Dynamic preview translation failed: $preview"}
}finally{[TgfLanguage]::Override($previous)}
'PASS dynamic preview translation; device ID preserved'
