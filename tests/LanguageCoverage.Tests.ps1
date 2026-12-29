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
 $entries=@(Get-TGFParityCatalog)
 $variants=0
 foreach($entry in $entries){
  $variants+=[Math]::Max(1,$entry.Options.Count)
  if([TgfLanguage]::Text($entry.Description) -ceq $entry.Description){throw "Missing English action description for $($entry.Key)"}
  if([TgfLanguage]::Text($entry.Risk) -ceq $entry.Risk){throw "Missing English risk for $($entry.Key)"}
  if($entry.Group -eq 'Appx'){
   if(!(Test-TGFWinUtilUndo $entry 'Aktuelles Konto') -or (Test-TGFWinUtilUndo $entry 'Alle Konten') -or (Test-TGFWinUtilUndo $entry 'Bereitstellung')){throw "Incorrect recovery scope for $($entry.Key)"}
  }
 }
 if($variants -ne 314 -or $entries.Count -ne 120){throw "Unexpected action count $variants"}
 $catalog=@(Get-TGFTweakCatalog)
 if($catalog.Count -ne 1694 -or @($catalog|Where-Object {!$_.Name -or !$_.Description}).Count){throw 'Missing English catalog fields'}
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
 $log='C:\TGF\dns.log. TCP/IP-Reset Exitcode 1. Windows-Protokoll: Original'
 $tcp='Winsock-Reset angenommen. TCP/IP-Reset Exitcode 1. Windows meldet bei mindestens einem Schritt „Zugriff verweigert“; der Reset ist unvollständig. Windows-Berechtigungen und Protokoll prüfen. Neustart kann erforderlich sein; ein funktionierendes Netzwerk ist nicht nachgewiesen. Vollständige Windows-Ausgabe auf Fehler prüfen: '+$log
 $translated=ConvertTo-TGFActionText $tcp
 if(!$translated.StartsWith('Winsock reset accepted. TCP/IP reset returned 1. Windows denied access') -or !$translated.EndsWith($log)){throw 'Invalid network summary or modified native output'}
 [TgfLanguage]::Override('de')
 if((ConvertTo-TGFActionText $tcp) -cne $tcp){throw 'German network message was modified'}
 [TgfLanguage]::Override('en')
 $value='sample {0} $env:USERNAME'
 $line=(ConvertTo-TGFClassicTabText 'DNS erfolgreich auf {0} gesetzt!') -f $value
 if($line -cne "DNS was set to $value."){throw "Dynamic text changed the supplied value: $line"}
 'PASS 1694 catalog entries, 120 descriptions, 314 options, four DE/EN WPF views and classic text interpolation'
}finally{[TgfLanguage]::Override($old)}
