#Requires -Version 5.1
# WinUtil keys select local handlers. No script or command from an import is executed.
function Get-TGFParityGroup {
 param([ValidateSet('Desktop','Appx','Services','Features','Software','System','Policy')][string]$Group)
 . (Join-Path $PSScriptRoot "Parity$Group.ps1")
 & ("Get-TGFParity"+$Group)
}
function Get-TGFParityCatalog {
 $ErrorActionPreference='Stop'
 $groups=[ordered]@{
  Desktop='Windows & Desktop';Services='Dienste';System='Energie & Netzwerk'
  Features='Werkzeuge & Reparatur';Software='Programme';Policy='Schutz & Zugriff';Appx='Windows-Apps'
 }
 $map=Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'config\winutil-import.json') -Raw -Encoding UTF8|ConvertFrom-Json
 $comparison=Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'config\winutil-comparison.json') -Raw -Encoding UTF8 | ConvertFrom-Json
 if(@($comparison.PSObject.Properties).Count -ne 20){throw 'Die Hinweise zu den Windows-Aktionen sind unvollständig.'}
 $expected=@($map.entries|Where-Object status -cne 'Vollständig'|ForEach-Object key)
 $seen=@{}
 $rows=@(foreach($group in $groups.Keys){
   foreach($def in Get-TGFParityGroup $group){
    $id=[string]$def.Key
    if($id -cnotmatch '\AWPF[A-Za-z0-9._+-]{1,140}\z' -or $id -cnotin $expected -or $seen.ContainsKey($id) -or
       !$def.Title -or !$def.Description -or $def.CanUndo -isnot [bool]){throw "Ungültige oder doppelte Funktion $id."}
    $seen[$id]=$true
    $choices=@($def.Options|Where-Object {$_})
    if(@($choices|Sort-Object -Unique).Count -ne $choices.Count){throw "Doppelte Option für $id."}
    $presets=@(foreach($p in $map.presets.PSObject.Properties){if($id -cin $p.Value){$p.Name}})
    [pscustomobject]@{
      Key=$id;Group=$group;Category=$groups[$group];Title=[string]$def.Title
      StoreId=if($group -ceq 'Appx'){$def.StoreId}else{''}
      Comparison=$comparison.$id
      Description=[string]$def.Description;Risk=[string]$def.Risk;Options=$choices;Presets=$presets
      CanUndo=($def.CanUndo -or $id -ceq 'WPFTweaksWindowsAI')
      Explorer=($id -cin 'WPFToggleDarkMode','WPFToggleShowExt','WPFToggleHiddenFiles','WPFToggleTaskbarAlignment','WPFToggleStartMenuRecommendations','WPFTweaksRightClickMenu','WPFTweaksDisableExplorerAutoDiscovery')
    }
   }
 })
 if(@($rows|Where-Object Comparison).Count -ne 20 -or $rows.Count -ne $expected.Count -or $map.version -cne '26.12.13'){throw "Aktionsliste unvollständig. Fehlend: $(@($expected|Where-Object {!$seen.ContainsKey($_)}) -join ', ')"}
 $rows
}
function Get-TGFParityStamp {
 param($Entry,[string]$Option,$Preview)
 $components=@($Entry.Key,$Entry.Group,$Entry.Title,$Entry.Description,$Option,
    [Security.Principal.WindowsIdentity]::GetCurrent().User.Value,[string]$Preview.Success,[string]$Preview.CanApply,[string]$Preview.HasBackup,[string]$Preview.Message,[string]$Preview.PreviewToken)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{
  $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -Compress -InputObject $components))
  [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')
 }finally{$sha.Dispose()}
}
# These Windows AI choices share their package identity and original removal receipt
# with the Windows Apps view. The outer preview stamp still binds the user's selection.
function Get-TGFWinUtilAppBinding {
 param([string]$Group,[string]$Key,[string]$Option)
 if($Group -ceq 'Appx'){return @{Key=$Key;Scope=$Option}}
 if($Group -cne 'Software' -or $Key -cne 'WPFTweaksWindowsAI'){return}
 switch -CaseSensitive ($Option){
  'copilot' {return @{Key='WPFAppxMicrosoft_Copilot';Scope='Aktuelles Konto'}}
  'copilot-provisioned' {return @{Key='WPFAppxMicrosoft_Copilot';Scope='Bereitstellung'}}
  'office-provisioned' {return @{Key='WPFAppxMicrosoft_MicrosoftOfficeHub';Scope='Bereitstellung'}}
 }
}
function Invoke-TGFParityHandler {
 param([ValidateSet('Desktop','Appx','Services','Features','Software','System','Policy')][string]$Group,
       [string]$Key,[string]$Action,[string]$Option,[string]$Token,[string]$ImplicitApproval)
 $binding=Get-TGFWinUtilAppBinding $Group $Key $Option
 if($binding){$Group='Appx';$Key=$binding.Key;$Option=$binding.Scope}
 # Each handler has its own function scope so internal helpers cannot shadow each other.
 . (Join-Path $PSScriptRoot "Parity$Group.ps1")
 $invokeArgs=@{Key=$Key;Action=$Action;Option=$Option;Confirmed=($Action -ne 'Preview')}
 if($Group -in 'System','Policy','Features','Appx'){$invokeArgs.PreviewToken=$Token}
 if($Group -in 'Features','Appx' -and $Action -eq 'Undo'){$invokeArgs.ImplicitApproval=$ImplicitApproval}
 $response=@(& ("Invoke-TGFParity"+$Group) @invokeArgs)
 if($response.Count -ne 1 -or $response[0].Success -isnot [bool] -or $response[0].Changed -isnot [bool] -or !$response[0].Message){
  throw "Kein eindeutiges Ergebnis von $Key. Zustand vor einer Wiederholung prüfen."
 }
 $response[0]
}
function Test-TGFWinUtilUndo {
 param($Entry,[string]$Option)
 if(!$Entry.CanUndo){return $false}
 $binding=Get-TGFWinUtilAppBinding $Entry.Group $Entry.Key $Option
 if($binding){return ($binding.Scope -cin 'Aktuelles Konto','Bereitstellung')}
 switch($Entry.Key){
  'WPFFeaturenfs' {return ($Option -cin 'Client','Client und Verwaltung')}
  'WPFTweaksWidget' {return ($Option -ceq 'policy')}
  'WPFTweaksRemoveOneDrive' {return ($Option -cin 'policy','onesync')}
  'WPFTweaksWindowsAI' {return ($Option -cin 'notepad','recall','fabric','ai-page','paint-cocreator','paint-fill','paint-image','edge-local-ai','coreai-off')}
  'WPFFixesNTPPool' {return ($Option -ceq 'NTP-Pool konfigurieren')}
  'WPFFixesUpdate' {return ($Option -ceq 'WSUS-Clientkennungen zurücksetzen')}
  'WPFFeatureRegBackup' {return ($Option -ceq 'Aktivieren')}
  'WPFRemoveUltPerf' {return ($Option -ceq 'Alle Windows-Pläne zurücksetzen')}
  'WPFTweaksDeleteTempFiles' {return ($Option -ceq 'Quarantäne')}
  default {return $true}
 }
}
function Get-TGFWinUtilRecoveryInfo {
 param($Entry,[string]$Option)
 if(Test-TGFWinUtilUndo $Entry $Option){return [pscustomobject]@{Kind='Undo';Text='Rücknahme: Eigener TGF-Rückweg, sofern eine passende Sicherung vorhanden und der aktuelle Zustand geeignet ist.'}}
 $binding=Get-TGFWinUtilAppBinding $Entry.Group $Entry.Key $Option
 if($Entry.Group -eq 'Appx' -or ($binding -and $binding.Scope -ceq 'Alle Konten')){return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Keine automatische Wiederherstellung für alle Konten. Apps gegebenenfalls je Konto über den Microsoft Store neu installieren; App-Daten und frühere Einstellungen sind nicht gesichert.'}}
 if($Entry.Key -like 'WPFPanel*' -and $Entry.Key -ne 'WPFPanelDISM'){return [pscustomobject]@{Kind='Open';Text='Rücknahme: TGF öffnet eine Windows-Ansicht und ändert dabei keine Einstellung. Änderungen in Windows dort selbst prüfen und zurücknehmen.'}}
 switch($Entry.Key){
  'WPFTweaksRestorePoint' {return [pscustomobject]@{Kind='OneTime';Text='Rücknahme: Ein angelegter Wiederherstellungspunkt ist eine einmalige Windows-Aktion. Computerschutz und Speicherbelegung bei Bedarf in Windows prüfen; ein Punkt ist keine Datensicherung.'}}
  'WPFTweaksDiskCleanup' {if($Option -ceq 'Windows-Dialog'){return [pscustomobject]@{Kind='Open';Text='Rücknahme: TGF öffnet die Windows-Bereinigung. Auswahl und mögliche Löschung erfolgen dort; gelöschte Dateien lassen sich nicht durch TGF zurückholen.'}};return [pscustomobject]@{Kind='Irreversible';Text='Rücknahme: Die Bereinigung lässt sich nicht durch TGF rückgängig machen. Gelöschte Daten gegebenenfalls aus eigener Sicherung wiederherstellen; ResetBase kann Update-Deinstallation dauerhaft verhindern.'}}
  'WPFTweaksDeleteTempFiles' {return [pscustomobject]@{Kind='Irreversible';Text='Rücknahme: Endgültig gelöschte Dateien kann TGF nicht wiederherstellen. Bei Bedarf eine eigene Datensicherung verwenden.'}}
  'WPFRemoveUltPerf' {return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Der bestätigte TGF-Plan wird entfernt und kann nicht automatisch wiederhergestellt werden. Vorherigen Plan in Windows auswählen; gegebenenfalls einen eigenen Planimport verwenden.'}}
  'WPFFeaturenfs' {if($Option -ceq 'NFS-Konfiguration anzeigen'){return [pscustomobject]@{Kind='ReadOnly';Text='Rücknahme: Nur Anzeige; TGF ändert keinen Windows-Zustand.'}};return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Keine automatische Rücknahme dieses NFS-Schritts. Einstellungen oder Dienstzustand bei Bedarf gezielt in Windows prüfen.'}}
  'WPFFeatureRegBackup' {return [pscustomobject]@{Kind='OneTime';Text='Rücknahme: Die Windows-Sicherungsaufgabe wird einmalig gestartet. Eine fertige Sicherung und deren Wiederherstellbarkeit müssen separat geprüft werden.'}}
  'WPFWinUtilSSHServer' {if($Option -ceq 'Status'){return [pscustomobject]@{Kind='ReadOnly';Text='Rücknahme: Nur Anzeige; TGF ändert keinen Windows-Zustand.'}};return [pscustomobject]@{Kind='Manual';Text='Rücknahme: OpenSSH-Komponente, Dienst und mögliche Firewallregel bei Bedarf einzeln in Windows verwalten. Keine automatische Wiederherstellung zugesagt.'}}
  'WPFFixesNTPPool' {if($Option -ceq 'Status'){return [pscustomobject]@{Kind='ReadOnly';Text='Rücknahme: Nur Anzeige; TGF ändert keinen Windows-Zustand.'}};return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Dienststart oder Zeitsynchronisation hat keinen automatischen Undo. Dienstzustand und Zeitquelle bei Bedarf in Windows prüfen.'}}
  'WPFFixesUpdate' {
   if($Option -ceq 'Einstellungen'){return [pscustomobject]@{Kind='Open';Text='Rücknahme: TGF öffnet eine Windows-Ansicht und ändert dabei keine Einstellung. Änderungen in Windows dort selbst prüfen und zurücknehmen.'}}
   if($Option -in 'Lokalen Updatekatalog prüfen','WinHTTP-Proxy anzeigen','Update-Verlauf prüfen','Update-Neustartstatus prüfen'){return [pscustomobject]@{Kind='ReadOnly';Text='Rücknahme: Nur Anzeige; TGF ändert keinen Windows-Zustand.'}}
   return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Für diesen Reparaturschritt gibt es kein automatisches Undo. Meldung und gegebenenfalls erhaltene Cache-Sicherungen prüfen; abgebrochene BITS-Aufträge sind nicht wiederherstellbar.'}
  }
  'WPFFixesNetwork' {if($Option -ceq 'Einstellungen'){return [pscustomobject]@{Kind='Open';Text='Rücknahme: TGF öffnet eine Windows-Ansicht und ändert dabei keine Einstellung. Änderungen in Windows dort selbst prüfen und zurücknehmen.'}};return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Netzwerk- oder Cache-Reset hat keinen automatischen Undo. Verbindung und Adapterkonfiguration in Windows prüfen; eine eigene Systemsicherung kann erforderlich sein.'}}
  'WPFFixesWinget' {if($Option -ceq 'Diagnose'){return [pscustomobject]@{Kind='ReadOnly';Text='Rücknahme: Nur Anzeige; TGF ändert keinen Windows-Zustand.'}};return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Diese App-Installer-Reparatur oder Installation hat keinen automatischen Undo. Paketstatus in Windows prüfen; App-Daten werden nicht wiederhergestellt.'}}
  'WPFPanelDISM' {if($Option -in 'CheckHealth','ScanHealth','VerifyOnly'){return [pscustomobject]@{Kind='ReadOnly';Text='Rücknahme: Prüfschritt ohne beabsichtigte Reparatur; Windows kann Protokolle oder Prüfstatus aktualisieren.'}};return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Windows-Systemreparaturen haben keinen automatischen Undo. Ergebnis und eigene Systemsicherung prüfen.'}}
  'WPFWinUtilUninstallPSProfile' {return [pscustomobject]@{Kind='OneTime';Text='Rücknahme: Diese Aktion stellt ein zuvor von TGF gesichertes PowerShell-Profil wieder her. Eine erneute Installation ist eine separate Entscheidung.'}}
  'WPFTweaksWindowsAI' {if($Option -ceq 'coreai'){return [pscustomobject]@{Kind='ReadOnly';Text='Rücknahme: Nur Anzeige; TGF ändert keinen Windows-Zustand.'}};return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Eine Entfernung für alle Konten hat keinen automatischen Undo. Apps gegebenenfalls je Konto im Microsoft Store neu installieren; App-Daten sind nicht gesichert.'}}
  'WPFTweaksWidget' {return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Eine Entfernung für alle Konten hat keinen automatischen Undo. Apps gegebenenfalls je Konto im Microsoft Store neu installieren; App-Daten sind nicht gesichert.'}}
  'WPFTweaksRemoveEdge' {return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Installation und Deinstallation haben keinen automatischen Undo. Microsoft Edge bei Bedarf über Windows oder eine vertrauenswürdige Quelle verwalten; Daten und genaue Version sind nicht garantiert.'}}
  'WPFTweaksRemoveOneDrive' {return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Installation und Deinstallation haben keinen automatischen Undo. OneDrive bei Bedarf über Windows oder eine vertrauenswürdige Quelle verwalten; nur online verfügbare Dateien beachten.'}}
  'WPFOOSUbutton' {return [pscustomobject]@{Kind='External';Text='Rücknahme: Das externe Herstellerprogramm verwaltet eigene Änderungen. Einstellungen und Rückweg dort gesondert prüfen.'}}
  'WPFTweaksDisableBitLocker' {return [pscustomobject]@{Kind='Open';Text='Rücknahme: TGF öffnet eine Windows-Ansicht und ändert dabei keine Einstellung. Änderungen in Windows dort selbst prüfen und zurücknehmen.'}}
  default {return [pscustomobject]@{Kind='Manual';Text='Rücknahme: Kein automatischer TGF-Rückweg für diese Auswahl. Ergebnis und ursprünglichen Zustand vor einer weiteren Änderung prüfen.'}}
 }
}
function Invoke-TGFWinUtilAction {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Key,
  [ValidateSet('Preview','Apply','Undo','Refresh','RestartExplorer')][string]$Action='Preview',
  [string]$Option='',[string]$Stamp='',[switch]$Confirmed,[string]$ImplicitApproval='',[switch]$RebuildAdapters)
 $ErrorActionPreference='Stop'
 $attempt=$false
 try{
  $entry=Get-TGFParityCatalog|Where-Object Key -ceq $Key
  if(!$entry){throw 'Unbekannte Windows-Aktion.'}
  if(!$Option -and $entry.Options.Count){$Option=$entry.Options[0]}
  $classic=!$RebuildAdapters -and $Key -ceq 'WPFFixesNetwork' -and $Option -cin 'TCP/IP zurücksetzen','Winsock und TCP/IP zurücksetzen'
  $localFile=$Key -ceq 'WPFOOSUbutton' -and $Option -match '\A[a-z]:\\[^:]+\.exe\z'
  if(!$localFile -and $Option -and $Option -cnotin $entry.Options){throw 'Unbekannte Option.'}
  if($Action -eq 'Undo' -and !(Test-TGFWinUtilUndo $entry $Option)){throw 'Diese Variante hat keine automatische Rücknahme.'}
  if($Action -in 'Refresh','RestartExplorer' -and !$entry.Explorer){throw 'Für diese Auswahl ist kein Explorer-Neustart vorgesehen.'}
  if($Action -ne 'Preview'){
   if(!$Confirmed -or $Stamp -cnotmatch '\A[A-F0-9]{64}\z'){throw 'Vorschau und Bestätigung fehlen.'}
   Assert-TGFWriteAccess
  }
  if($RebuildAdapters -or $classic){
   if($Key -cne 'WPFFixesNetwork' -or $Action -cnotin 'Preview','Apply' -or $Option -cnotin 'TCP/IP zurücksetzen','Winsock und TCP/IP zurücksetzen'){throw 'Keine TCP/IP-Option ausgewählt.'}
   . (Join-Path $PSScriptRoot 'ParityFeatures.ps1')
   . (Join-Path $PSScriptRoot 'AdapterRepair.ps1')
   $preview=Invoke-TGFAdapterRepair -Classic:$classic -Action Preview -Option $Option
  }else{$preview=Invoke-TGFParityHandler $entry.Group $Key Preview $Option}
  $current=Get-TGFParityStamp $entry $Option $preview
  $recovery=Get-TGFWinUtilRecoveryInfo $entry $Option
  if($preview.LocalUncertain){
   $recovery=[pscustomobject]@{Kind='Manual';Text='Lokale Rücknahme nicht gesichert. Windows kann beim Entfernen auch die Paketdateien löschen.'}
  }
  $applyAllowed=$preview.Success -and $preview.CanApply -ne $false -and ($Key -ne 'WPFTweaksDeleteTempFiles' -or !!$preview.PreviewToken)
  if($Action -eq 'Preview'){
    return [pscustomobject]@{Success=$preview.Success;Message=$preview.Message;Changed=$false;Stamp=$current;Key=$Key;Option=$Option;CanApply=$applyAllowed;HasBackup=$preview.HasBackup;RecoveryKind=$recovery.Kind;RecoveryText=$recovery.Text;StoreReady=[bool]$preview.StoreReady;InboxHash=$preview.InboxHash;InboxVersion=$preview.InboxVersion;ImplicitToken=$preview.ImplicitToken;ImplicitNames=$preview.ImplicitNames;RebuildAdapters=[bool]$RebuildAdapters;Reconnected=[bool]$preview.Reconnected;RestartPending=[bool]$preview.RestartPending}
  }
  if($current -cne $Stamp){throw 'Die Vorschau passt nicht mehr zur Auswahl oder zum System. Bitte erneut prüfen.'}
  if($Action -eq 'Apply' -and !$applyAllowed){throw $preview.Message}
  if($Action -eq 'Undo' -and $preview.HasBackup -eq $false){throw 'Keine passende Sicherung für diese Auswahl.'}
  if($RebuildAdapters -or $classic){
   if(!$preview.ImplicitToken -or $ImplicitApproval -cne $preview.ImplicitToken){throw 'Netzwerkreparatur separat bestätigen.'}
   $result=Invoke-TGFAdapterRepair -Classic:$classic -Action Apply -Option $Option -PreviewToken $preview.PreviewToken -ImplicitApproval $ImplicitApproval -Confirmed
   $result | Add-Member -NotePropertyName RecoveryKind -NotePropertyValue $recovery.Kind -Force
   $result | Add-Member -NotePropertyName RecoveryText -NotePropertyValue $recovery.Text -Force
   return $result
  }
  if($Action -eq 'Undo' -and $preview.ImplicitToken -and $ImplicitApproval -cne $preview.ImplicitToken){
   if(Get-TGFWinUtilAppBinding $entry.Group $Key $Option){throw 'Wiederbereitstellung und Auswirkungen auf bestehende Benutzer gesondert bestätigen.'}
   throw ('Mitaktivierte Komponenten zuerst separat bestätigen. '+$preview.ImplicitNames)
  }
  $attempt=$true
  $result=Invoke-TGFParityHandler $entry.Group $Key $Action $Option $preview.PreviewToken $ImplicitApproval
  $result | Add-Member -NotePropertyName RecoveryKind -NotePropertyValue $recovery.Kind -Force
  $result | Add-Member -NotePropertyName RecoveryText -NotePropertyValue $recovery.Text -Force
  return $result
 }catch{
  $failure=$_.Exception.Message
  if(!$recovery -and $entry){try{$recovery=Get-TGFWinUtilRecoveryInfo $entry $Option}catch{}}
  [pscustomobject]@{Success=$false;Message=$failure;Changed=$attempt;Stamp='';CanApply=$false;Key=$Key;Option=$Option;RecoveryKind=$recovery.Kind;RecoveryText=$recovery.Text}
 }
}
