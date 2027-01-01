#Requires -Version 5.1
# Only fixed HKCU targets. Selection, profiles and imported data cannot supply a path or a command.
function Get-TGFShellDefinitions {
 if($script:TGFShellOptions){return $script:TGFShellOptions}
 $cv='HKCU:\Software\Microsoft\Windows\CurrentVersion'
 $keys=@{
  adv="$cv\Explorer\Advanced";expl="$cv\Explorer";ops="$cv\Explorer\OperationStatusManager"
  start="$cv\Start";search="$cv\Search";developer="$cv\Explorer\Advanced\TaskbarDeveloperSettings"
  phone="$cv\Start\Companions\Microsoft.YourPhone_8wekyb3d8bbwe";icons="$cv\Explorer\HideDesktopIcons\NewStartPanel"
  ease='HKCU:\Control Panel\Accessibility';access='HKCU:\Software\Microsoft\Accessibility'
 }
 # An asterisk requires a valid existing value from the phased rollout.
 $table=@'
Group|Id|NameDE|Name|Key|ValueName|Branch|DE|EN|Choices|Policy
explorer|launch|Startordner|Open Explorer at|adv|LaunchTo|22000|Dieser PC/Home/Downloads/OneDrive|This PC/Home/Downloads/OneDrive|1,2,3,4|NoFolderOptions
explorer|letters|Laufwerksbuchstaben|Drive letters|expl|ShowDriveLettersFirst|19041|Nach dem Namen/Netzlaufwerke zuerst/Ausblenden/Vor dem Namen|After name/Network drives first/Hide/Before name|0,1,2,4|NoFolderOptions
explorer|copy|Kopierdialog mit Details|File transfer details|ops|EnthusiastMode|19041
explorer|preload|Explorer im Hintergrund vorladen|Preload Explorer windows|adv|ShouldPrelaunchFileExplorer|26100*||||DisableFileExplorerPrelaunch
explorer|typing|Tippen in Ordnern|Typing in folders|adv|TypeAhead|19041|Passenden Eintrag markieren/Suchfeld verwenden|Select matching item/Type into search box|0,1|NoFolderOptions
explorer|status|Statusleiste|Status bar|adv|ShowStatusBar|19041
explorer|previewtype|Dateityp auf Miniaturansichten|Type icon on thumbnails|adv|ShowTypeOverlay|19041
explorer|menus|Menüleiste immer anzeigen|Always show menus|adv|AlwaysShowMenus|19041
explorer|compact|Kompaktansicht|Compact view|adv|UseCompactMode|22000
explorer|merge|Fragen bei Ordnerkonflikten ausblenden|Hide folder merge conflicts|adv|HideMergeConflicts|19041
explorer|colors|Verschlüsselte und komprimierte Dateien farblich markieren|Color encrypted and compressed files|adv|ShowEncryptCompressedColor|19041
explorer|empty|Leere Laufwerke ausblenden|Hide empty drives|adv|HideDrivesWithNoMedia|19041
explorer|navall|Alle Ordner im Navigationsbereich|Show all folders in navigation pane|adv|NavPaneShowAllFolders|19041
explorer|navcloud|Cloudstatus im Navigationsbereich|Cloud availability in navigation pane|adv|NavPaneShowAllCloudStates|19041
explorer|restore|Ordner nach der Anmeldung wieder öffnen|Reopen folders after sign-in|adv|PersistBrowsers|19041
explorer|separate|Eigenen Prozess für Ordnerfenster verwenden|Use a separate process for folder windows|adv|SeparateProcess|19041
explorer|freq|Häufig verwendete Ordner im Schnellzugriff|Frequent folders in Quick access|expl|ShowFrequent|19041||||NoRecentDocsHistory
explorer|recent|Zuletzt verwendete Dateien im Schnellzugriff|Recent files in Quick access|expl|ShowRecent|19041||||NoRecentDocsHistory
explorer|info|Hinweise zu Ordnern und Dateien|Pop-up descriptions for folders and files|adv|ShowInfoTip|19041
explorer|folderinfo|Ordnergröße in Hinweisen|Folder size in tooltips|adv|FolderContentsInfoTip|19041
taskbar|monitors|Schaltflächen auf mehreren Monitoren|Buttons on multiple displays|adv|MMTaskbarMode|22000|Alle Taskleisten/Hauptmonitor und Fensterbildschirm/Nur Fensterbildschirm|All taskbars/Main and active displays/Active display only|0,1,2|NoSetTaskbar
taskbar|combine|Schaltflächen gruppieren|Combine buttons|adv|TaskbarGlomLevel|22631|Immer/Bei voller Taskleiste/Nie|Always/When full/Never|0,1,2|NoTaskGrouping
taskbar|combineother|Weitere Monitore gruppieren|Combine buttons on other displays|adv|MMTaskbarGlomLevel|22631|Immer/Bei voller Taskleiste/Nie|Always/When full/Never|0,1,2|NoTaskGrouping
taskbar|showother|Taskleiste auf allen Bildschirmen|Show taskbar on all displays|adv|MMTaskbarEnabled|19041||||NoSetTaskbar
taskbar|position|Position der Taskleiste|Taskbar position|adv|TaskbarLocation|layout|Unten/Oben/Links/Rechts|Bottom/Top/Left/Right|3,1,0,2|DisableTaskbarPosition
taskbar|barsize|Größe der Taskleiste|Taskbar size|adv|TaskbarSize|layout|Standard/Klein|Default/Small|0,1|DisableTaskbarSize
taskbar|iconsize|Kleine Taskleistensymbole|Small taskbar buttons|adv|IconSizePreference|26100*|Immer/Bei voller Taskleiste/Nie|Always/When full/Never|0,2,1|DisableTaskbarSize
taskbar|preview|Taskleistenvorschau|Taskbar previews|adv|TaskbarPreviewMode|experimental|Miniatur/Liste|Thumbnail/List|0,1|NoSetTaskbar
taskbar|notifyclock|Uhr im Benachrichtigungscenter|Clock in notification center|adv|ShowClockInNotificationCenter|26100*
taskbar|badges|Benachrichtigungsmarken|Taskbar badges|adv|TaskbarBadges|19041
taskbar|flashing|Blinkende Programmsymbole|Flashing app buttons|adv|TaskbarFlashing|22000
taskbar|desktopcorner|Am rechten Rand den Desktop anzeigen|Show desktop in the far corner|adv|TaskbarSd|22000
taskbar|attention|Benachrichtigungsglocke|Notification bell|adv|ShowNotificationIcon|26100*
taskbar|search|Suchfeld|Search box|search|SearchboxTaskbarMode|22631|Aus/Symbol/Symbol und Text/Suchfeld|Hide/Icon/Icon and label/Search box|0,1,3,2|ConfigureSearchOnTaskbarMode
taskbar|taskend|„Task beenden“ im Kontextmenü|End task in the context menu|developer|TaskbarEndTask|22631
start|startsize|Größe des Startmenüs|Start menu size|start|StartMenuSize|layout|Automatisch/Klein/Groß|Automatic/Small/Large|0,1,2|LockedStartLayout
start|apps|Ansicht „Alle Apps“|All apps view|start|AllAppsViewMode|newstart|Kategorien/Raster/Liste|Category/Grid/List|0,1,2|NoStartMenuMorePrograms,HideCategoryView,LockedStartLayout
start|identity|Kontoname und Bild ausblenden|Hide account name and picture|start|HideUserInformation|layout||||LockedStartLayout
start|pinsection|Bereich „Angeheftet“|Pinned section|start|ShowPinnedSection|layout||||LockedStartLayout
start|recentsection|Bereich „Zuletzt“|Recent section|start|ShowRecentSection|layout||||HideRecommendedSection,LockedStartLayout
start|appssection|Bereich „Alle Apps“|All apps section|start|ShowAllAppsSection|layout||||NoStartMenuMorePrograms,LockedStartLayout
start|installed|Kürzlich installierte Apps|Recently added apps|start|ShowRecentList|newstart||||HideRecentlyAddedApps
start|used|Häufig verwendete Apps|Frequently used apps|start|ShowFrequentList|newstart||||ShowOrHideMostUsedApps,NoStartMenuMFUprogramsList
start|account|Hinweise zum Konto|Account notifications|adv|Start_AccountNotifications|22631
start|mobile|Smartphone im Startmenü|Phone Link panel|phone|IsEnabled|22631*
windows|alttab|App-Tabs mit Alt+Tab|App tabs in Alt+Tab|adv|MultiTaskingAltTabFilter|22000|Bis zu 20 Tabs/5 Tabs/3 Tabs/Nur Fenster|Up to 20 tabs/5 tabs/3 tabs/Windows only|0,1,2,3|BrowserAltTabBlowout
windows|desktopbar|Taskleiste und virtuelle Desktops|Taskbar on virtual desktops|adv|VirtualDesktopTaskbarFilter|19041|Alle Desktops/Aktueller Desktop|All desktops/Current desktop|0,1
windows|desktopalt|Alt+Tab und virtuelle Desktops|Alt+Tab on virtual desktops|adv|VirtualDesktopAltTabFilter|19041|Alle Desktops/Aktueller Desktop|All desktops/Current desktop|0,1
windows|maximize|Apps maximiert öffnen|Start apps maximized|access|MaximizeWindowsByDefault|26220*
windows|snapping|Fenster beim Andocken vorschlagen|Show Snap Assist suggestions|adv|SnapAssist|19041
windows|bar|Andockleiste am oberen Rand|Snap bar at top of screen|adv|EnableSnapBar|22621
windows|layouts|Andocklayouts am Maximieren-Symbol|Snap layouts on the maximize button|adv|EnableSnapAssistFlyout|22000
windows|groups|Angedockte Fenstergruppen anzeigen|Show groups of snapped windows|adv|EnableTaskGroups|22000
windows|shake|Schütteln der Titelleiste|Title bar window shake|adv|DisallowShaking|22000|Aus/Ein|Off/On|1,0|NoWindowMinimizingShortcuts
desktop|spotlight|Spotlight-Symbol ausblenden|Hide Spotlight desktop icon|icons|{2cc5ca98-6485-489a-920e-b3e88a6ccce3}|22000||||DisableSpotlightCollectionOnDesktop
desktop|messages|Dauer von Benachrichtigungen|Notification duration|ease|MessageDuration|19041|5 Sekunden/7 Sekunden/15 Sekunden/30 Sekunden/1 Minute/5 Minuten|5 seconds/7 seconds/15 seconds/30 seconds/1 minute/5 minutes|5,7,15,30,60,300
desktop|pc|„Dieser PC“ auf dem Desktop|This PC desktop icon|icons|{20D04FE0-3AEA-1069-A2D8-08002B30309D}|19041|Aus/Ein|Off/On|1,0|NoDesktop
desktop|bin|Papierkorb auf dem Desktop|Recycle Bin desktop icon|icons|{645FF040-5081-101B-9F08-00AA002F954E}|19041|Aus/Ein|Off/On|1,0|NoDesktop
desktop|userfolder|Benutzerordner auf dem Desktop|User files desktop icon|icons|{59031A47-3F72-44A7-89C5-5595FE6B30EE}|19041|Aus/Ein|Off/On|1,0|NoDesktop
desktop|network|Netzwerk auf dem Desktop|Network desktop icon|icons|{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}|19041|Aus/Ein|Off/On|1,0|NoDesktop
desktop|control|Systemsteuerung auf dem Desktop|Control Panel desktop icon|icons|{5399E694-6CE5-4D6C-8FCE-1D8870FDCBA0}|19041|Aus/Ein|Off/On|1,0|NoDesktop
'@
 $script:TGFShellOptions=@(foreach($row in ($table|ConvertFrom-Csv -Delimiter '|')){
  $values=if($row.Choices){[int[]]$row.Choices.Split(',')}else{[int[]]@(0,1)}
  $de=if($row.DE){$row.DE.Split('/')}else{@('Aus','Ein')}
  $en=if($row.EN){$row.EN.Split('/')}else{@('Off','On')}
  if(!$keys[$row.Key] -or $de.Count -ne $values.Count -or $en.Count -ne $values.Count){throw 'Invalid preference definition.'}
  [pscustomobject]@{
   Id=$row.Id;Group=$row.Group;Name=$row.Name;NameDE=$row.NameDE;Path=$keys[$row.Key];ValueName=$row.ValueName
   Values=$values;LabelsDE=$de;Labels=$en;Branch=$row.Branch.TrimEnd('*')
   Existing=($row.Branch.EndsWith('*') -or $row.Branch -in 'layout','experimental','newstart')
   Policies=@($row.ValueName)+@(([string]$row.Policy).Split(',')|Where-Object {$_})
  }
 })
 return $script:TGFShellOptions
}
function Get-TGFShellBuild {
 $v=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
 return @{Build=[int]$v.CurrentBuildNumber;Revision=[int]$v.UBR}
}
function Test-TGFShellBuild {
 param($Definition,$Version)
 $b=$Version.Build;$r=$Version.Revision
 switch($Definition.Branch){
  'experimental' {return ($b -eq 26340 -and $r -ge 9577)}
  'layout' {return (($b -in 26100,26200 -and $r -ge 9278) -or ($b -eq 28000 -and $r -ge 3086) -or ($b -eq 26300 -and $r -ge 9278))}
  'newstart' {return (($b -in 26100,26200 -and $r -ge 7019) -or $b -ge 26300)}
  default {return ($b -ge [int]$Definition.Branch)}
 }
}
function Test-TGFShellPolicy {
 param($Definition)
 $targets=@($Definition.Policies)
 if($Definition.Group -eq 'explorer'){$targets+='NoFolderOptions'}
 if($Definition.Group -eq 'taskbar'){$targets+='NoSetTaskbar'}
 if($Definition.Group -eq 'start'){$targets+='LockedStartLayout'}
 foreach($hive in [Microsoft.Win32.Registry]::CurrentUser,[Microsoft.Win32.Registry]::LocalMachine){
  foreach($subkey in 'SOFTWARE\Policies\Microsoft\Windows\Explorer','SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer','SOFTWARE\Policies\Microsoft\Windows\CloudContent'){
   $key=$hive.OpenSubKey($subkey,$false)
   if(!$key){continue}
   try{foreach($n in $key.GetValueNames()){if($n -in $targets){return $n}}}finally{$key.Dispose()}
  }
 }
 return ''
}
# Store one immutable snapshot in the shared registry journal. The ID
# records only the known option and target. This lets the main catalog
# detect duplicate targets and recover interrupted writes too.
function Get-TGFShellReceiptPath {
 param([ValidatePattern('^[a-z0-9]+$')][string]$Id)
 $items=@(Get-ChildItem -LiteralPath $script:Config.BackupPath -File -Filter "TGF-SHELL-$Id-*.clixml" -ErrorAction Stop)
 if(!$items.Count){return (Join-Path $script:Config.BackupPath "TGF-SHELL-$Id-none.clixml")}
 if($items.Count -ne 1 -or $items[0].Length -gt 65536 -or ($items[0].Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid preference backup.'}
 return $items[0].FullName
}
function Read-TGFShellReceipt {
 param($Definition)
 $path=Get-TGFShellReceiptPath $Definition.Id
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){return $null}
 $id=[IO.Path]::GetFileNameWithoutExtension($path)
 if($id -cnotmatch ('^TGF-SHELL-'+$Definition.Id+'-([0-9]{1,6})$')){throw 'Invalid preference backup name.'}
 $target=[int]$Matches[1]
 $snap=@(Import-Clixml -LiteralPath $path -ErrorAction Stop)
 if($target -notin $Definition.Values -or $snap.Count -ne 1){throw 'Invalid preference backup target.'}
 $v=$snap[0]
 if($v.Path -ine $Definition.Path -or $v.Name -ine $Definition.ValueName -or $v.Exists -isnot [bool] -or ($v.Exists -and ($v.Kind -ine 'DWord' -or $null -eq $v.Value -or $v.Value -notin $Definition.Values))){throw 'Invalid preference backup data.'}
 return @{Id=$id;Original=$(if($v.Exists){[int]$v.Value}else{$null});Target=$target}
}
function Get-TGFShellDigest {param([string]$Text) $sha=[Security.Cryptography.SHA256]::Create();try{([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)))).Replace('-','')}finally{$sha.Dispose()}}
function Format-TGFShellChoice {
 param($Definition,$Number,[string]$Language)
 if($null -eq $Number){if($Language -eq 'en'){return 'Windows default'};return 'Windows-Vorgabe'}
 $pos=[array]::IndexOf([int[]]$Definition.Values,[int]$Number)
 if($pos -lt 0){return [string]$Number}
 $text=if($Language -eq 'en'){$Definition.Labels[$pos]}else{$Definition.LabelsDE[$pos]}
 return "$text ($Number)"
}
function Invoke-TGFShellPreferenceCore {
 [CmdletBinding()]param([string]$Id,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[int]$Value=0,[string]$Stamp='',[switch]$Confirmed,[ValidateSet('de','en')][string]$Language='de')
 $changed=$false
 $en=$Language -eq 'en'
 function LocalShellText([string]$de,[string]$english){if($en){return $english};return $de}
 try{
  $d=@(Get-TGFShellDefinitions|Where-Object Id -CEQ $Id)[0]
  if(!$d -or $Value -notin $d.Values){throw (LocalShellText 'Option oder Wert unbekannt.' 'Unknown option or value.')}
  $build=Get-TGFShellBuild
  $plan=@{Path=$d.Path;Name=$d.ValueName;Exists=$true;Kind='DWord';Value=[int]$Value}
  $saved=Read-TGFShellReceipt $d
  if(!$saved -and !(Test-TGFShellBuild $d $build)){
   throw (LocalShellText "Auf Build $($build.Build).$($build.Revision) nicht freigegeben." "Not available on build $($build.Build).$($build.Revision).")
  }
  $policy=Test-TGFShellPolicy $d
  if($policy){throw (LocalShellText "Richtlinie gefunden ($policy). Keine Änderung." "Policy detected ($policy). No change.")}
  if(!$saved -and $Id -eq 'launch' -and $Value -eq 4 -and !($env:OneDrive -and (Test-Path -LiteralPath $env:OneDrive -PathType Container))){
   throw (LocalShellText 'Kein lokaler OneDrive-Ordner gefunden.' 'No local OneDrive folder found.')
  }
  $before=Read-TGFRegistryValue $plan
  if(!$before -or ($before.Exists -and ($before.Kind -ine 'DWord' -or $before.Value -notin $d.Values))){throw (LocalShellText 'Unbekannter Wert oder Typ. Die Einstellung bleibt unverändert.' 'Unknown value or type. The setting is unchanged.')}
  if(!$saved -and $d.Existing -and !$before.Exists){throw (LocalShellText 'Noch nicht verfügbar. Prüfe zuerst, ob Windows die Option in den Einstellungen anbietet, und wähle sie dort einmal aus.' 'Not available yet. Check whether Windows offers this option in Settings and select it there once.')}
  if(!$saved -and $Id -in 'pinsection','appssection','recentsection' -and $Value -eq 0){
   $other=@(Get-TGFShellDefinitions|Where-Object {$_.Id -in 'pinsection','appssection','recentsection' -and $_.Id -ne $Id})
   $none=$true
   foreach($option in $other){
    $s=Read-TGFRegistryValue @{Path=$option.Path;Name=$option.ValueName}
    if(!$s.Exists -or $s.Value -eq 1){$none=$false}
   }
   if($none){throw (LocalShellText 'Lass mindestens einen Bereich im Startmenü sichtbar.' 'Keep at least one Start menu section visible.')}
  }
  $current=if($before.Exists){[int]$before.Value}else{$null}
  $original=if($saved){$saved.Original}else{$null}
  $isOriginal=$saved -and $current -eq $original
  $canUndo=$saved -and ($current -eq $saved.Target -or $isOriginal)
  $canApply=!$saved -and ($null -eq $current -or $current -ne $Value)
  $token=Get-TGFShellDigest ($Id+'|'+$Value+'|'+$before.Exists+'|'+$current+'|'+$build.Build+'|'+$build.Revision+'|'+$(if($saved){"$($saved.Original):$($saved.Target)"}else{'none'}))
  $old=Format-TGFShellChoice $d $current $Language
  $new=Format-TGFShellChoice $d $Value $Language
  $message=LocalShellText "Aktuell   $old    →    Auswahl   $new" "Current   $old    →    Selection   $new"
  if($saved){
   $initial=Format-TGFShellChoice $d $original $Language
   $message+=[Environment]::NewLine+(LocalShellText "Rücknahme stellt «$initial» wieder her." "Undo restores «$initial».")
   if(!$canUndo){$message+=[Environment]::NewLine+(LocalShellText 'Fremdänderung erkannt. Die Sicherung bleibt erhalten.' 'External change detected. Your backup is retained.')}
   elseif($isOriginal){$message+=[Environment]::NewLine+(LocalShellText 'Der ursprüngliche Wert ist bereits aktiv. Rücknahme schließt nur die Sicherung ab.' 'The original is active. Undo only closes this backup.')}
  }elseif(!$canApply){$message+=[Environment]::NewLine+(LocalShellText 'Der gewünschte Wert ist bereits aktiv.' 'The requested value is already active.')}
  $message+=[Environment]::NewLine+[Environment]::NewLine+$d.Path+[Environment]::NewLine+$d.ValueName
  if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Changed=$false;Message=$message;Stamp=$token;HasBackup=[bool]$saved;CanUndo=[bool]$canUndo;CanApply=[bool]$canApply}}
  if(!$Confirmed -or !$Stamp -or $Stamp -cne $token){throw (LocalShellText 'Bitte eine aktuelle Vorschau bestätigen.' 'Confirm a current preview first.')}
  Assert-TGFWriteAccess
  if($Action -eq 'Apply'){
   if(!$canApply){throw (LocalShellText 'Keine Änderung möglich. Prüfe Auswahl und Sicherung.' 'No change available. Check the selection and backup.')}
   $changed=$true
   Invoke-TGFRegistryChangeCore -Id "TGF-SHELL-$Id-$Value" -Plan @($plan) -ExpectedBefore @($before)
   return [pscustomobject]@{Success=$true;Changed=$true;Message=(LocalShellText 'Wert geschrieben und geprüft. Je nach Einstellung musst du den Explorer neu starten oder dich neu anmelden.' 'Value written and verified. You may need to restart Explorer or sign out.')}
  }
  if(!$canUndo){throw (LocalShellText 'Sicherung fehlt oder der Wert hat sich geändert. Nichts überschrieben.' 'Missing backup or external change. Nothing overwritten.')}
  $changed=!$isOriginal
  $plan.Value=[int]$saved.Target
  Invoke-TGFRegistryChangeCore -Id $saved.Id -Plan @($plan) -ExpectedBefore @($before) -Undo
  return [pscustomobject]@{Success=$true;Changed=$changed;Message=(LocalShellText 'Ursprünglichen Zustand wiederhergestellt und geprüft. Eventuell musst du dich neu anmelden.' 'Original state restored and verified. You may need to sign out.')}
 }catch{return [pscustomobject]@{Success=$false;Changed=$changed;Message=$_.Exception.Message;Stamp='';HasBackup=[bool]$saved;CanApply=$false;CanUndo=$false}}
}
function Invoke-TGFShellPreference {
 [CmdletBinding()]param([string]$Id,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[int]$Value=0,[string]$Stamp='',[switch]$Confirmed,[ValidateSet('de','en')][string]$Language='de')
 if(!(Get-Command Invoke-TGFSerialized -ErrorAction SilentlyContinue)){return [pscustomobject]@{Success=$false;Changed=$false;Message='Serialization is unavailable.';Stamp='';HasBackup=$false;CanApply=$false;CanUndo=$false}}
 Invoke-TGFSerialized {Invoke-TGFShellPreferenceCore -Id $Id -Action $Action -Value $Value -Stamp $Stamp -Confirmed:$Confirmed -Language $Language}
}
