#Requires -Version 5.1
# Offline. Parse catalog data and exercise the real language class without changing the saved selection.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
[TgfLanguage]::Attach()
$old=[TgfLanguage]::Code
try{
 . (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
 . (Join-Path $root 'src\core\WinUtilActions.ps1')
 [TgfLanguage]::Override('en')
 # Cover each newly inventoried static label and dynamically assigned status.
 $coverage=Get-Content -LiteralPath (Join-Path $root 'src\i18n\coverage.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
 $coverageProperties=@($coverage.PSObject.Properties)
 if($coverageProperties.Count -ne 74){throw "Unexpected coverage inventory size: $($coverageProperties.Count)"}
 foreach($property in $coverageProperties){
  if([TgfLanguage]::Text($property.Name) -cne [string]$property.Value){throw "Missing or conflicting English text: $($property.Name)"}
 }
 [TgfLanguage]::Override('de')
 foreach($property in $coverageProperties){if([TgfLanguage]::Text($property.Name) -cne $property.Name){throw "German text changed: $($property.Name)"}}
 [TgfLanguage]::Override('en')
 $userPath='C:\Temp\Alternative Quelle prüfen\{0}.json'
 if([TgfLanguage]::Text($userPath) -cne $userPath){throw 'User path modified by translation'}
 $format=[TgfLanguage]::Text('{0} Einträge   ·   {1} bereit')
 if(($format -f 'C:\Users\Test {unsafe}',7) -cne 'C:\Users\Test {unsafe} entries   ·   7 ready'){throw 'Dynamic value changed during interpolation'}
 if([TgfLanguage]::Text('13 Einträge') -notmatch '^13 (entries|items)$'){throw 'Count-prefixed label not translated'}
 if([TgfLanguage]::Text('UserName Einträge') -cne 'UserName Einträge'){throw 'A user name was treated as a count'}
 $repair=Get-Content (Join-Path $root 'src\i18n\repair.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
 foreach($item in $repair.PSObject.Properties){
  if([TgfLanguage]::Text($item.Name) -cne $item.Value){throw "Missing repair translation: $($item.Name)"}
 }
 $statuses=@(Get-ChildItem (Join-Path $root 'src\i18n') -Filter '*-status.en.json')
 foreach($file in $statuses){
  $map=Get-Content $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json
  foreach($label in $map.PSObject.Properties){
   if([TgfLanguage]::Text($label.Name) -cne $label.Value){throw "Status text mismatch in $($file.Name) / $($label.Name)"}
  }
 }
 $entries=@(Get-TGFParityCatalog)
 $variants=0
 foreach($entry in $entries){
  $variants+=[Math]::Max(1,$entry.Options.Count)
  if([TgfLanguage]::Text($entry.Description) -ceq $entry.Description){throw "Missing English action description for $($entry.Key)"}
  if([TgfLanguage]::Text($entry.Risk) -ceq $entry.Risk){throw "Missing English risk for $($entry.Key)"}
  if($entry.Group -eq 'Appx'){
   if(!(Test-TGFWinUtilUndo $entry 'Aktuelles Konto') -or (Test-TGFWinUtilUndo $entry 'Alle Konten') -or !(Test-TGFWinUtilUndo $entry 'Bereitstellung') -or (Test-TGFWinUtilUndo $entry 'Fremder Bereich')){throw "Incorrect recovery scope for $($entry.Key)"}
  }
 }
 if($variants -ne 316 -or $entries.Count -ne 120){throw "Unexpected action count $variants"}
 $ai=@($entries|Where-Object Key -ceq 'WPFTweaksWindowsAI')
 foreach($option in 'edge-local-ai','coreai-off'){
  if($ai.Count -ne 1 -or $option -cnotin $ai[0].Options -or !(Test-TGFWinUtilUndo $ai[0] $option)){throw "Missing AI option or undo: $option"}
 }
 $catalog=@(Get-TGFTweakCatalog)
 if($catalog.Count -ne 1775 -or @($catalog|Where-Object {!$_.Name -or !$_.Description}).Count){throw 'Missing English catalog fields'}
 $quality=@($catalog|ForEach-Object {$_.Quality.Label;$_.Quality.Reason}|Where-Object {$_}|Sort-Object -Unique)
 foreach($label in $quality){
  if([TgfLanguage]::Text($label) -ceq $label){throw "Untranslated catalog quality label: $label"}
 }
 . (Join-Path $root 'src\core\Planner.ps1')
 $sample=@($catalog|Where-Object Id -eq 'TGF-52-DRAGX')
 if($sample.Count -ne 1){throw 'Missing import sample'}
 $row=Get-TGFPlanRows -Catalog $sample -Compatibility @{Success=$true} -ActiveIds @() -TargetOwners @{} -Language en
 if($row.RiskLabel -cne 'Low' -or $row.QualityLabel -match 'Wirkung' -or $row.QualityReason -match 'Leistung'){throw 'Imported profile shows German risk or evidence in English'}
 foreach($view in 'AppQueueView','WinUtilActionsView','WindowsFeaturesView','RegistryBackupView'){
  . (Join-Path $root "src\gui\$view.ps1")
 }
 foreach($lang in 'de','en'){
  [TgfLanguage]::Override($lang)
  foreach($window in 'Show-TGFAppQueue','Show-TGFWinUtilActions','Show-TGFWindowsFeatures','Show-TGFRegistryBackup'){
   $response=& $window -SelfTest
   if(!$response.Success){throw "$window failed for $lang"}
  }
 }
 # Exercise classic template interpolation without starting the complete application.
 foreach($pair in @(@('MainWindow','ConvertTo-TGFClassicDialogText'),@('MainWindow.TabHandlers','ConvertTo-TGFClassicTabText'))){
  $parseErrors=$null
  $ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $root ('src\gui\'+$pair[0]+'.ps1')),[ref]$null,[ref]$parseErrors)
  if($parseErrors){throw $parseErrors[0]}
  $def=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -ceq $pair[1]},$true)
  if(!$def){throw "Missing helper $($pair[1])"}
  . ([scriptblock]::Create($def.Extent.Text))
 }
 [TgfLanguage]::Override('en')
 foreach($text in 'Im Microsoft Store ansehen','Neuinstallation prüfen. Frühere App-Daten lassen sich damit nicht zurückholen.','Eine andere Paketversion ist vorhanden; automatische Rücknahme gesperrt.','Windows hat die Deinstallation von Edge 159.0.4402.70 gesperrt (NoRemove). Prüfe Einstellungen → Apps → Installierte Apps.'){
  if((ConvertTo-TGFActionText $text) -ceq $text){throw "Missing translation: $text"}
 }
 if((ConvertTo-TGFActionText 'CoreAI nicht bestätigt: Windows 11 ist für diese CoreAI-Option erforderlich.') -cne 'CoreAI not confirmed. This CoreAI option requires Windows 11.'){throw 'CoreAI gate untranslated'}
 $package='MicrosoftWindows.Client.CoreAI_1.2.3.4_x64__cw5n1h2txyewy'
 $corePreview="Windows-Build 26100 · CoreAI $package · Disabled=False. Windows kann diesen Statusvorgang für das geschützte Paket ablehnen. Der Status kann paketweit wirken und abhängige Windows-KI-Funktionen beeinträchtigen; welche Funktionen betroffen sind, ist nicht geprüft. Das Paket wird nicht entfernt. Vor dem Deaktivieren wird der aktuelle Status gesichert."
 $translatedCore=ConvertTo-TGFActionText $corePreview
 if($translatedCore -notlike '*Windows may reject*' -or $translatedCore -notlike '*entire package*' -or $translatedCore -notlike '*not removed*' -or !$translatedCore.Contains($package)){throw 'CoreAI preview warning or package identity changed'}
 foreach($option in 'edge-local-ai','coreai-off'){
  $warning=Get-TGFWinUtilAiWarning -Key 'WPFTweaksWindowsAI' -Option $option
  if(!$warning -or (ConvertTo-TGFActionText $warning) -ceq $warning){throw "Missing AI warning translation: $option"}
 }
 $pending='Entfernung nicht bestätigt. Ursprüngliches Paket ist unverändert registriert; nur den eigenen offenen Beleg abschließen. Nur fortfahren, wenn der frühere Windows-Vorgang beendet ist.'
 $preview='Vorschau Test · Aktuelles Konto · 0 Paket(e). Keine passenden Pakete gefunden.. Betrifft das aktuelle Konto. App-Daten können verloren gehen. Inventar ist keine Sicherung der App-Daten. Zusätzliche Schritte aus dem Quellprofil werden ausgelassen. Rücknahme: '+$pending+' App-Daten sind nicht gesichert.'
 $dialog=Get-TGFWinUtilAppUndoDialog -Scope 'Aktuelles Konto' -PreviewMessage $preview
 if($dialog.What -cne 'Offenen Beleg abschließen' -or $dialog.Detail -cne $pending -or (ConvertTo-TGFActionText $dialog.Detail) -ceq $dialog.Detail){throw 'Pending account record confirmation is misleading or untranslated'}
 $pendingProvision='Entfernung nicht bestätigt. Ursprüngliche Bereitstellung ist unverändert vorhanden; nur den eigenen offenen Beleg abschließen. Nur fortfahren, wenn der frühere Windows-Vorgang beendet ist.'
 $dialog=Get-TGFWinUtilAppUndoDialog -Scope 'Bereitstellung' -PreviewMessage ('Rücknahme: '+$pendingProvision+' App-Daten sind nicht gesichert.')
 if($dialog.What -cne 'Offenen Beleg abschließen' -or $dialog.Detail -cne $pendingProvision){throw 'Pending provisioning confirmation is misleading'}
 $dialog=Get-TGFWinUtilAppUndoDialog -Scope 'Aktuelles Konto' -PreviewMessage 'Rücknahme: Exakte ursprüngliche Paketidentität ist im Inventar aller Konten nachgewiesen. App-Daten sind nicht gesichert.'
 if($dialog.What -cne 'Gesicherten Zustand wiederherstellen'){throw 'Normal app restoration mislabeled'}
 $dialog=Get-TGFWinUtilAppUndoDialog -Scope 'Aktuelles Konto' -PreviewMessage 'Rücknahme: Ursprüngliches Paket ist bereits registriert; nur den eigenen Beleg abschließen. App-Daten sind nicht gesichert.'
 if($dialog.What -cne 'Offenen Beleg abschließen'){throw 'Already restored package mislabeled'}
 $log='C:\TGF\dns.log. TCP/IP-Reset Exitcode 1. Windows-Protokoll: Original'
 $tcp='Winsock-Reset angenommen. TCP/IP-Reset Exitcode 1. Windows meldet bei mindestens einem Schritt „Zugriff verweigert“; der Reset ist unvollständig. Windows-Berechtigungen und Protokoll prüfen. Neustart kann erforderlich sein; ein funktionierendes Netzwerk ist nicht nachgewiesen. Vollständige Windows-Ausgabe auf Fehler prüfen: '+$log
 $translated=ConvertTo-TGFActionText $tcp
 if(!$translated.StartsWith('Winsock reset accepted. TCP/IP reset returned 1. Windows denied access') -or !$translated.EndsWith($log)){throw 'Invalid network summary or modified native output'}
 [TgfLanguage]::Override('de')
 if((ConvertTo-TGFActionText $tcp) -cne $tcp){throw 'German network message was modified'}
 [TgfLanguage]::Override('en')
 $changed=ConvertTo-TGFActionText 'Kein Windows-Aufruf. Eigener Beleg zurückgesetzt. Bereitstellung oder Paketstatus hat sich geändert.'
 if($changed -notlike '*record was restored*state changed.*'){throw 'Untranslated reprovisioning race result'}
 $core='Windows meldet CoreAI als systemgeschützt oder nicht entfernbar.'
 if((ConvertTo-TGFActionText $core) -notlike 'Windows reports*'){throw 'CoreAI diagnosis not translated'}
 $app='Vorschau Test · Bereitstellung · 0 Paket(e). Keine passenden Pakete gefunden. Inventar ist keine Sicherung der App-Daten. Zusätzliche Schritte aus dem Quellprofil werden ausgelassen. Rücknahme: Originalpaket nachgewiesen. Wiederbereitstellung kann vorhandene Benutzer und frühere Deinstallationen beeinflussen; App-Daten und Opt-outs sind nicht gesichert. App-Daten sind nicht gesichert.'
 if((ConvertTo-TGFActionText $app) -notlike '*Original package verified.*' -or (ConvertTo-TGFActionText $app) -match 'Bereitstellung|Rücknahme|nicht gesichert'){throw 'Provisioning warning not translated'}
 $value='sample {0} $env:USERNAME'
 $line=(ConvertTo-TGFClassicTabText 'DNS erfolgreich auf {0} gesetzt!') -f $value
 if($line -cne "DNS was set to $value."){throw "Dynamic text changed the supplied value: $line"}
 'PASS 1775 catalog entries, 120 descriptions, 316 options, four DE/EN WPF views, AI warnings, app undo dialogs and classic text interpolation'
}finally{[TgfLanguage]::Override($old)}
