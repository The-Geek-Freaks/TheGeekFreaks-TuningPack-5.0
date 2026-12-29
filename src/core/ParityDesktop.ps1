#Requires -Version 5.1
# Fixed registry data from WinUtil 26.12.13. No WinUtil scripts are executed.
function Get-TGFParityDesktopData {
 $file=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\parity-desktop.json'
 $text=[IO.File]::ReadAllText($file,[Text.UTF8Encoding]::new($false,$true)).Replace([string][char]13,'')
 $sha=[Security.Cryptography.SHA256]::Create()
 try{$digest=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))).Replace('-','')}finally{$sha.Dispose()}
 if($digest -cne '019694C7C64F29B50E9DCC8B27922835ECD9A075779489DC2C969C636C0F33BE'){throw 'Aktionsdaten stimmen nicht mit der geprüften Version überein.'}
 $data=ConvertFrom-Json -InputObject $text -ErrorAction Stop
 if($data.Count -ne 34 -or @($data.key|Sort-Object -Unique).Count -ne 34){throw 'Desktop-Katalog ungültig.'}
 $data
}
function Get-TGFParityDesktop {
 foreach($item in Get-TGFParityDesktopData){
  $count=@($item.targets|Where-Object {$_.path -match '^HK(CU|LM):\\' -or ($item.key -eq 'WPFToggleNumLock' -and $_.path -eq 'HKU:\.Default\Control Panel\Keyboard' -and $_.name -eq 'InitialKeyboardIndicators')}).Count
  if($item.key -in 'WPFMultiplaneOverlay','WPFTweaksRightClickMenu','WPFTweaksDisableExplorerAutoDiscovery'){$count=1}
  $what=if($count -eq 1){'TGF sichert den bisherigen Wert und prüft das Ergebnis.'}else{"TGF sichert die bisherigen $count Werte und prüft das Ergebnis."}
  if($item.key -eq 'WPFToggleShowExt'){$what='Zeigt Dateiendungen wie .pdf und .exe im Explorer. Bei einer Umbenennung sollte die Endung erhalten bleiben.'}
  if($item.key -eq 'WPFToggleHiddenFiles'){$what='Zeigt versteckte Dateien im Explorer. Geschützte Systemdateien bleiben von dieser Einstellung unberührt.'}
  if($item.key -eq 'WPFToggleTaskbarAlignment'){$what='Ein zentriert die Symbole. Aus verschiebt sie nach links. Die Funktion hängt von der Windows-Version ab.'}
  if($item.key -eq 'WPFToggleStartMenuRecommendations'){$what='Die Variante Aus verändert auch eine Richtlinie für Bildungsumgebungen. Die Wirkung hängt von Edition und Windows-Build ab.'}
  if($item.key -eq 'WPFToggleDarkMode'){$what='Schaltet das Design für Windows und unterstützte Programme gemeinsam um.'}
  if($item.key -eq 'WPFTweaksWPBT'){$what='Begrenzt die automatische Ausführung von Herstellerprogrammen aus der Firmware beim Windows-Start. Herstellerfunktionen können entfallen. Neustart erforderlich.'}
  if($item.key -eq 'WPFTweaksUTC'){$what='Windows behandelt die Hardwareuhr als UTC. Prüfe bei mehreren Betriebssystemen die Zeitzone und Uhrzeit nach dem Neustart.'}
  if($item.key -eq 'WPFToggleS3Sleep'){$what='Diese Änderung betrifft den Energiesparmodus. Ein nicht unterstützter Schlafzustand kann zu Problemen beim Aufwachen führen. Neustart erforderlich.'}
  if($item.key -eq 'WPFToggleDetailedBSoD'){$what='Zeigt bei unterstützten Windows-Versionen zusätzliche Informationen zum Stoppfehler. Es wird kein Absturz ausgelöst.'}
  if($item.key -eq 'WPFTweaksDisplay'){$what='Ändert zehn Einzelwerte und die Windows-Maske für visuelle Effekte. Fensterdarstellung, Tastaturverzögerung, Animationen und Menügeschwindigkeit sind betroffen.'}
  if($item.key -eq 'WPFTweaksActivity'){$what='Unterbindet das Veröffentlichen und Hochladen von Windows-Aktivitäten. Der Aktivitätsfeed bleibt aktiviert.'}
  if($item.key -eq 'WPFTweaksBraveDebloat'){$what='Setzt zwölf geräteweite Brave-Richtlinien. Unter anderem werden Rewards und Wallet deaktiviert. Alle Zielwerte stehen in der Vorschau.'}
  if($item.key -eq 'WPFTweaksEdgeDebloat'){$what='Setzt 17 geräteweite Edge-Richtlinien, unter anderem für Personalisierung und Verknüpfungen. Prüfe alle Zielwerte vor der Bestätigung.'}
  if($item.key -eq 'WPFTweaksDisableNotifications'){$what='Deaktiviert die Hinweise und das Benachrichtigungscenter. Wichtige Meldungen können dadurch unsichtbar werden.'}
  if($item.key -eq 'WPFToggleNumLock'){$what='Setzt den Startwert für die Tastatur im eigenen Konto und auf dem Windows-Anmeldebildschirm.'}
  if($item.key -like 'WPFToggle*' -and $item.partial -and $item.key -ne 'WPFToggleNumLock'){$what+=' Änderungen werden eventuell erst nach der Anmeldung sichtbar. Explorer kann separat aktualisiert werden.'}
  if($item.key -eq 'WPFTweaksRightClickMenu'){$what='Setzt zwei Explorer-Registrierungswerte für unterschiedliche Windows-Builds. Bestehende Werte werden gesichert. Wirkung abhängig vom Build. Explorer gegebenenfalls separat neu starten.'}
  if($item.key -eq 'WPFTweaksDisableExplorerAutoDiscovery'){$what='Sichert die gespeicherten Explorer-Ordneransichten und setzt die allgemeine Ansicht. Bei der Rücknahme werden geänderte Ansichten gesondert behandelt.'}
  if($item.key -eq 'WPFMultiplaneOverlay'){$what='Legt abhängig von der Auswahl zwei Grafikwerte fest oder entfernt sie. Die Wirkung hängt vom Grafiktreiber ab. TGF sichert die ursprünglichen Werte.'}
  if($item.key -eq 'WPFTweaksRazerBlock'){$count=1;$what='Beschränkt Schreibrechte des Razer-Ordners. Optional werden signierte Installer oder der gesamte Ordner im gleichen übergeordneten Ordner gesichert. Laufende Programme werden nicht beendet. Zwei systemweite Treiberrichtlinien wirken auf alle Geräte.'}
  if($item.key -eq 'WPFTweaksLogiBlock'){$count=1;$what='Beschränkt Schreibrechte des Logitech-Ordners. Optional werden signierte Installer oder der gesamte Ordner im gleichen übergeordneten Ordner gesichert. Laufende Programme werden nicht beendet.'}
  if($item.key -eq 'WPFTweaksDisableStoreSearch'){$count=1;$what='Beschränkt das Anlegen neuer Store-Kataloge und Schreiben in vorhandene store*.db. Wahlweise wird deren Lesen gesperrt. Der Store-Ordner selbst bleibt lesbar. Das kann Store-Funktionen beeinträchtigen.'}
  $options=if($item.key -eq 'WPFMultiplaneOverlay'){@('Enabled','Disabled (Compatibility)','Fully Disabled')}elseif($item.key -in 'WPFTweaksRazerBlock','WPFTweaksLogiBlock'){@('Nur Schreibschutz','Herstellerdateien sichern','Gesamten Herstellerordner sichern')}elseif($item.key -eq 'WPFTweaksDisableStoreSearch'){@('Nur Schreiben sperren','Kataloge lesen und schreiben sperren')}elseif($item.toggle){@('Ein','Aus')}else{@()}
  $title=switch($item.key){
   'WPFTweaksDisableExplorerAutoDiscovery'{'Automatische Ordnertyp-Erkennung'}
   'WPFToggleHideSettingsHome'{'Startseite der Windows-Einstellungen anzeigen'}
   'WPFToggleTaskbarAlignment'{'Taskleistensymbole zentrieren'}
   default{[string]$item.title}
  }
  [pscustomobject]@{Key=$item.key;Title=$title;Description=$what;CanUndo=($count -gt 0);Risk='Hoch';Options=$options}
 }
}
function Get-TGFParityDesktopPlan {
 param([string]$Key,[string]$Option='')
 $item=@(Get-TGFParityDesktopData|Where-Object key -CEQ $Key)
 if($item.Count -ne 1 -or $Key -cnotmatch '^WPF[A-Za-z0-9]+$'){throw 'Unbekannte Desktop-Funktion.'}
 if($Key -eq 'WPFMultiplaneOverlay'){
  if($Option -notin 'Enabled','Disabled (Compatibility)','Fully Disabled'){throw 'Overlay-Variante auswählen.'}
  $a=@{Path='HKLM:\SOFTWARE\Microsoft\Windows\Dwm';Name='OverlayTestMode';Kind='DWord';Value=5;Exists=($Option -ne 'Enabled')}
  $b=@{Path='HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers';Name='DisableOverlays';Kind='DWord';Value=1;Exists=($Option -eq 'Fully Disabled')}
  return @($a,$b)
 }
 if($Key -eq 'WPFTweaksRightClickMenu'){
  return @(@{Path='HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32';Name='';Kind='String';Value='';Exists=$true},@{Path='HKCU:\Software\Classes\CLSID\{51668040-5e31-4023-bbe3-149163bd80f1}\InprocServer32';Name='';Kind='String';Value='';Exists=$true})
 }
 if($Key -eq 'WPFTweaksDisableExplorerAutoDiscovery'){
  return @(@{Path='HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell';Name='FolderType';Kind='String';Value='NotSpecified';Exists=$true})
 }
 if($item[0].toggle){if(!$Option){$Option='Ein'};if($Option -notin 'Ein','Aus'){throw 'Ein oder Aus auswählen.'}}
 elseif($Option){throw 'Diese Funktion besitzt keine auswählbaren Unteroptionen.'}
 $plan=@(foreach($row in $item[0].targets){
  if($row.path -notmatch '^HK(CU|LM):\\[^*?]+$' -and !($Key -eq 'WPFToggleNumLock' -and $row.path -eq 'HKU:\.Default\Control Panel\Keyboard' -and $row.name -eq 'InitialKeyboardIndicators')){continue}
  if(!$row.name -or $row.name -match '[*?\x00]' -or $row.kind -cnotin 'DWord','QWord','String'){throw 'Ungültiges Registry-Ziel.'}
  $raw=if($item[0].toggle -and $Option -eq 'Aus'){$row.inverse}else{$row.value}
  if($null -eq $raw){throw 'Gegenwert ist nicht hinterlegt.'}
  $exists=$raw -cne '<RemoveEntry>'
  $value=if(!$exists){$null}else{switch($row.kind){'DWord'{[int]::Parse($raw,[Globalization.CultureInfo]::InvariantCulture)} 'QWord'{[long]::Parse($raw,[Globalization.CultureInfo]::InvariantCulture)} default{[string]$raw}}}
  @{Path=[string]$row.path;Name=[string]$row.name;Kind=[string]$row.kind;Value=$value;Exists=$exists}
 })
 if($Key -eq 'WPFTweaksDisplay'){
  $plan+=@{Path='HKCU:\Control Panel\Desktop';Name='UserPreferencesMask';Kind='Binary';Value=[byte[]](144,18,3,128,16,0,0,0);Exists=$true}
 }
 if(!$plan.Count){throw 'Kein unterstützter statischer Registry-Weg vorhanden.'}
 $seen=@{};foreach($p in $plan){$k=$p.Path+[char]0+$p.Name;if($seen.ContainsKey($k)){throw 'Doppeltes Registry-Ziel.'};$seen[$k]=$true}
 return $plan
}
function Invoke-TGFParityDesktop {
 [CmdletBinding()]param([string]$Key,[ValidateSet('Preview','Apply','Undo','Refresh','RestartExplorer')][string]$Action,[string]$Option='',[switch]$Confirmed)
 try{
  if($Key -eq 'WPFTweaksDisableExplorerAutoDiscovery' -and $Action -in 'Preview','Apply','Undo'){
   if($Option){throw 'Unbekannte Option.'}
   . (Join-Path $PSScriptRoot 'ParityFolders.ps1')
   return Invoke-TGFParityFolders -Action $Action -Confirmed:$Confirmed
  }
  if($Key -in 'WPFTweaksDisableStoreSearch','WPFTweaksRazerBlock','WPFTweaksLogiBlock' -and $Action -in 'Preview','Apply','Undo'){
   . (Join-Path $PSScriptRoot 'ParityAcl.ps1')
   if($Key -in 'WPFTweaksRazerBlock','WPFTweaksLogiBlock' -and $Option -notin '','Nur Schreibschutz','Herstellerdateien sichern','Gesamten Herstellerordner sichern'){throw 'Unbekannte Herstellerauswahl.'}
   if($Key -eq 'WPFTweaksDisableStoreSearch' -and $Option -notin '','Nur Schreiben sperren','Kataloge lesen und schreiben sperren'){throw 'Unbekannte Store-Auswahl.'}
   $preserve=$Option -eq 'Herstellerdateien sichern'
   $preserveFolder=$Option -eq 'Gesamten Herstellerordner sichern'
   $lockReads=$Option -eq 'Kataloge lesen und schreiben sperren'
   if($Action -eq 'Preview'){
    $file=Get-TGFParityAclSnapshotPath $Key
    $hasAcl=Test-Path -LiteralPath $file -PathType Leaf
    $hasPolicy=$Key -eq 'WPFTweaksRazerBlock' -and (Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'TGF-PARITY-WPFTweaksRazerBlock.clixml') -PathType Leaf)
    if($hasAcl -or $hasPolicy){
     $note=if($hasAcl){'Zugriffsrechte und gesicherte Dateien werden vor der Rücknahme auf Konflikte geprüft.'}else{'Die Rücknahme der Zugriffsrechte ist bereits abgeschlossen.'}
     if($hasPolicy){$note+=' Auch die beiden gesicherten Treiberrichtlinien werden zurückgesetzt.'}
     return [pscustomobject]@{Success=$true;Changed=$false;CanApply=$false;HasBackup=$true;Message=$note}
    }
   }
   if($Key -eq 'WPFTweaksRazerBlock' -and $Action -eq 'Preview'){
    $a=Invoke-TGFParityAcl -Key $Key -Action Preview -PreserveVendorFiles:$preserve -PreserveVendorFolder:$preserveFolder
    $p=@(Get-TGFParityDesktopPlan $Key)
    $values=@(foreach($row in $p){$v=Read-TGFRegistryValue $row;"$($row.Name): $(if($v.Exists){$v.Value}else{'nicht vorhanden'}) → $($row.Value)"})
    return [pscustomobject]@{Success=$true;Changed=$false;HasBackup=$false;Message=($a.Message+[Environment]::NewLine+($values -join [Environment]::NewLine))}
   }
   if($Key -ne 'WPFTweaksRazerBlock'){
    $res=Invoke-TGFParityAcl -Key $Key -Action $Action -Confirmed:$Confirmed -PreserveVendorFiles:$preserve -PreserveVendorFolder:$preserveFolder -LockCatalogReads:$lockReads
    if($Action -eq 'Preview'){$res|Add-Member -NotePropertyName HasBackup -NotePropertyValue $false -Force}
    return $res
   }
   if(!$Confirmed){throw 'Bestätigung erforderlich.'}
   $plan=@(Get-TGFParityDesktopPlan $Key);$id='TGF-PARITY-'+$Key
   if($Action -eq 'Apply'){
    $acl=Invoke-TGFParityAcl -Key $Key -Action Apply -Confirmed -PreserveVendorFiles:$preserve -PreserveVendorFolder:$preserveFolder
    try{Invoke-TGFRegistryChange -Id $id -Plan $plan}catch{try{$null=Invoke-TGFParityAcl -Key $Key -Action Undo -Confirmed}catch{Write-Warning 'ACL-Sicherung bleibt erhalten.'};throw}
   }else{
    $policy=Join-Path $script:Config.BackupPath ($id+'.clixml')
    $hasPolicy=Test-Path -LiteralPath $policy -PathType Leaf
    $hasAcl=Test-Path -LiteralPath (Get-TGFParityAclSnapshotPath $Key) -PathType Leaf
    if(!$hasAcl -and !$hasPolicy){throw 'Keine passende Razer-Sicherung vorhanden.'}
    if($hasPolicy){Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo -KeepSnapshot}
    if($hasAcl){$acl=Invoke-TGFParityAcl -Key $Key -Action Undo -Confirmed}
    if($hasPolicy){Remove-Item -LiteralPath $policy -ErrorAction Stop}
    return [pscustomobject]@{Success=$true;Changed=$true;Message='Die gesicherten Razer-Einstellungen wurden wiederhergestellt.'}
   }
   return [pscustomobject]@{Success=$true;Changed=$true;Message='ACL und geräteweite Treiberrichtlinien geprüft. '+$acl.Message}
  }
  if($Action -eq 'RestartExplorer'){
   if(!$Confirmed){throw 'Der Explorer-Neustart benötigt eine separate Bestätigung.'}
   if($Key -notin 'WPFToggleDarkMode','WPFToggleShowExt','WPFToggleHiddenFiles','WPFToggleTaskbarAlignment','WPFToggleStartMenuRecommendations','WPFTweaksRightClickMenu','WPFTweaksDisableExplorerAutoDiscovery'){throw 'Für diese Auswahl ist kein Explorer-Neustart vorgesehen.'}
   $session=[Diagnostics.Process]::GetCurrentProcess().SessionId
   $processes=@(Get-Process -Name explorer -ErrorAction Stop|Where-Object {$_.SessionId -eq $session})
   if(!$processes.Count){throw 'In dieser Sitzung läuft kein Explorer.'}
   foreach($process in $processes){Stop-Process -Id $process.Id -ErrorAction Stop}
   Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ErrorAction Stop
   return [pscustomobject]@{Success=$true;Message='Explorer-Neustart für die aktuelle Sitzung angefordert. Geöffnete Explorer-Fenster können geschlossen sein.';Changed=$true}
  }
  if($Action -eq 'Refresh'){
   if(!$Confirmed){throw 'Bestätigung erforderlich.'}
   if($Key -notin 'WPFToggleDarkMode','WPFToggleShowExt','WPFToggleHiddenFiles','WPFToggleTaskbarAlignment','WPFToggleStartMenuRecommendations','WPFTweaksRightClickMenu','WPFTweaksDisableExplorerAutoDiscovery'){throw 'Für diese Auswahl ist keine Explorer-Aktualisierung vorgesehen.'}
   if(-not ('TGF.ParityDesktopNotify' -as [type])){Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF { public static class ParityDesktopNotify {
 [DllImport("shell32.dll")] static extern void SHChangeNotify(uint e,uint f,IntPtr a,IntPtr b);
 [DllImport("user32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern IntPtr SendMessageTimeout(IntPtr w,uint m,IntPtr p,string s,uint f,uint timeout,out IntPtr result);
 public static void Refresh(){SHChangeNotify(0x08000000,0,IntPtr.Zero,IntPtr.Zero);IntPtr result;SendMessageTimeout((IntPtr)0xffff,0x001a,IntPtr.Zero,"ImmersiveColorSet",2,2000,out result);}
} }
'@ -ErrorAction Stop}
   [TGF.ParityDesktopNotify]::Refresh()
   return [pscustomobject]@{Success=$true;Message='Windows wurde über die Änderung informiert. Falls nötig abmelden oder Explorer separat neu starten.';Changed=$false}
  }
  $plan=@(Get-TGFParityDesktopPlan $Key $Option)
  $id='TGF-PARITY-'+$Key
  $snapshot=Join-Path $script:Config.BackupPath ($id+'.clixml')
  if($Action -eq 'Preview'){
   $rows=@(foreach($p in $plan){$v=Read-TGFRegistryValue $p; $before=if($v.Exists){"$($v.Value) [$($v.Kind)]"}else{'nicht vorhanden'};$after=if($p.Exists){"$($p.Value) [$($p.Kind)]"}else{'entfernen'};"$($p.Path) · $($p.Name): $before → $after"})
   $saved=Test-Path -LiteralPath $snapshot -PathType Leaf
   if($saved){$rows+='Eine Sicherung liegt vor. Zum Zurücknehmen dieselbe Variante wählen wie beim Anwenden.'}
   return [pscustomobject]@{Success=$true;Message=($rows -join [Environment]::NewLine);Changed=$false;CanApply=(!$saved);HasBackup=[bool]$saved}
  }
  if(!$Confirmed){throw 'Bestätigung erforderlich.'}
  Assert-TGFWriteAccess
  if($Action -eq 'Undo'){
   if(!(Test-Path -LiteralPath $snapshot -PathType Leaf)){throw 'Keine Sicherung vorhanden.'}
   Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo
   return [pscustomobject]@{Success=$true;Message='Gesicherte Registry-Werte wurden zurückgelesen und wiederhergestellt.';Changed=$true}
  }
  if((Test-TGFRegistryPlan $plan) -and !(Test-Path -LiteralPath $snapshot -PathType Leaf)){return [pscustomobject]@{Success=$true;Message='Alle Werte sind bereits gesetzt. Keine Sicherung erstellt.';Changed=$false}}
  if(Test-Path -LiteralPath $snapshot){throw 'Für diese Funktion gibt es bereits eine Sicherung. Zuerst mit der vorherigen Auswahl zurücknehmen.'}
  Invoke-TGFRegistryChange -Id $id -Plan $plan
  return [pscustomobject]@{Success=$true;Message='Registry-Werte gesichert, gesetzt und zurückgelesen.';Changed=$true}
 }catch{return [pscustomobject]@{Success=$false;Message=$_.Exception.Message;Changed=$false}}
}
