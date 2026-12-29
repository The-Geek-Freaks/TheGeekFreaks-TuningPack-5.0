#Requires -Version 5.1
# Only edit a single documented global preference in an existing local settings.json.
$script:TerminalFiles=[ordered]@{
 Stable='Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
 Preview='Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json'
 Unpackaged='Microsoft\Windows Terminal\settings.json'
}
$script:TerminalBackup=Join-Path $env:LOCALAPPDATA 'TGF5\terminal-options'
$script:TerminalOptions=[ordered]@{
 copyOnSelect=@('Kopieren','Markierten Text sofort kopieren','Ersetzt die Zwischenablage bei jeder Auswahl. Bei vertraulichen Inhalten beachten.')
 copyFormatting=@('Kopieren','Formatierung mitkopieren','Nur Text, HTML, RTF oder alle Formate.',[ordered]@{'false'='Nur Text';'true'='Alle Formate';'"html"'='HTML';'"rtf"'='RTF';'"none"'='Nur Text (none)';'"all"'='Alle Formate (all)'})
 trimBlockSelection=@('Kopieren','Leerzeichen am Ende von Blockauswahlen entfernen','Ausgeschaltet bleibt die Spaltenbreite beim Kopieren erhalten.')
 trimPaste=@('Kopieren','Leerraum am Ende eingefügter Texte entfernen','Kann gewollte abschließende Leerzeichen entfernen.')
 snapToGridOnResize=@('Fenster','Fenster auf Zeichenraster einrasten','Passt die Fenstergröße an volle Zeichenzellen an.')
 showResizeOverlay=@('Fenster','Größe beim Ziehen einblenden','Zeigt die Spalten- und Zeilenzahl beim Ändern der Fenstergröße.')
 minimizeToNotificationArea=@('Fenster','In den Infobereich minimieren','Das minimierte Fenster ist über das Terminal-Symbol im Infobereich erreichbar.')
 alwaysShowNotificationIcon=@('Fenster','Terminal-Symbol im Infobereich behalten','Beim Minimieren in den Infobereich kann das Symbol trotzdem erscheinen.')
 alwaysOnTop=@('Fenster','Immer im Vordergrund','Hält das Terminal über anderen Fenstern.')
 disableAnimations=@('Fenster','Terminal-Animationen abschalten','Betrifft die Oberfläche des Terminals.')
 showTerminalTitleInTitlebar=@('Fenster','Aktiven Titel im Fenstertitel anzeigen','Ein neues Terminalfenster kann erforderlich sein.')
 alwaysShowTabs=@('Tabs','Tableiste auch bei einem Tab zeigen','Nur wirksam, wenn die Tabs außerhalb der Titelleiste liegen.')
 showTabsFullscreen=@('Tabs','Tabs im Vollbild zeigen','Betrifft den Vollbildmodus.')
 newTabPosition=@('Tabs','Position neuer Tabs','Wählt, an welcher Stelle sich neue Tabs öffnen.',[ordered]@{'"afterCurrentTab"'='Nach aktuellem Tab';'"afterLastTab"'='Am Ende'})
 showTabsInTitlebar=@('Tabs','Tabs in der Titelleiste','Zum Übernehmen ein neues Terminalfenster öffnen.')
 useAcrylicInTabRow=@('Tabs','Acryl-Hintergrund für die Tableiste','Abhängig von Windows-Transparenzeffekten und Terminalversion. Ein neues Fenster kann erforderlich sein.')
 tabWidthMode=@('Tabs','Breite der Tabs','Kompakt verkleinert inaktive Tabs auf Symbolbreite.',[ordered]@{'"equal"'='Gleich breit';'"titleLength"'='Nach Titellänge';'"compact"'='Kompakt'})
 launchMode=@('Start','Fenstermodus beim Start','Gilt beim Start eines neuen Fensters.',[ordered]@{'"default"'='Normal';'"maximized"'='Maximiert';'"fullscreen"'='Vollbild';'"focus"'='Fokus';'"maximizedFocus"'='Fokus, maximiert'})
 windowingBehavior=@('Start','Fenster für neue Sitzungen','Ein explizites Fensterargument beim Start hat Vorrang.',[ordered]@{'"useNew"'='Neues Fenster';'"useExisting"'='Aktueller Desktop';'"useAnyExisting"'='Alle Desktops'})
 initialCols=@('Start','Spalten beim Start','Für ein normales Fenster. Maximierte Fenster können die Angabe ignorieren.',[ordered]@{'80'='80';'100'='100';'120'='120';'140'='140';'160'='160';'180'='180';'200'='200'})
 initialRows=@('Start','Zeilen beim Start','Für ein normales Fenster. Maximierte Fenster können die Angabe ignorieren.',[ordered]@{'24'='24';'30'='30';'36'='36';'40'='40';'50'='50';'60'='60';'70'='70'})
}
function Get-TGFTerminalDefinition {
 param([string]$Edition,[string]$Key)
 if($Edition -cnotin @($script:TerminalFiles.Keys) -or $Key -cnotin @($script:TerminalOptions.Keys)){throw 'Unbekannte Terminal-Option.'}
 $def=$script:TerminalOptions[$Key]
 $options=if($def.Count -eq 4){$def[3]}else{[ordered]@{'true'='Ein';'false'='Aus'}}
 [pscustomobject]@{Edition=$Edition;Key=$Key;Title=$def[1];Choices=$options;File=(Join-Path $env:LOCALAPPDATA $script:TerminalFiles[$Edition]);Backup=(Join-Path $script:TerminalBackup "$Edition-$Key.json")}
}
function Initialize-TGFEditor {
 if(-not ('TGF.TerminalJson' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'TerminalJson.cs') -ErrorAction Stop}
}
function Read-TGFTerminalFile {
 param($Definition)
 if(-not (Test-Path -LiteralPath $Definition.File -PathType Leaf)){throw 'Keine vorhandene settings.json für diese Ausgabe.'}
 $f=Get-Item -LiteralPath $Definition.File -ErrorAction Stop
 if($f.Length -gt 2MB -or $f.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Datei ist zu groß oder verknüpft.'}
 [Text.UTF8Encoding]::new($false,$true).GetString([IO.File]::ReadAllBytes($f.FullName))
}
function Get-TGFPreferenceToken {
 param($Definition,[string]$Token)
 if([string]::IsNullOrEmpty($Token)){return '@missing'}
 if($Token -ceq 'null' -or $Token -cin @($Definition.Choices.Keys)){return $Token}
 if($Definition.Key -in 'initialCols','initialRows' -and $Token -cmatch '^(0|[1-9][0-9]{0,4})$'){return $Token}
 throw 'Der vorhandene Wert ist in dieser Terminalversion nicht eindeutig lesbar.'
}
function Get-TGFPreferenceValue {
 param($Definition,[string]$Text)
 Initialize-TGFEditor
 $editor=[TGF.TerminalJson]::new($Text)
 Get-TGFPreferenceToken $Definition ($editor.Read($Definition.Key))
}
function Save-TGFPreferenceFile {
 param($Definition,[string]$Before,[string]$After)
 $temp=$Definition.File+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
 $old=$temp+'.old';$owned=$false
 try {
  $bytes=[Text.Encoding]::UTF8.GetBytes($After)
  $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  $owned=$true
  try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
  if(-not [string]::Equals((Read-TGFTerminalFile $Definition),$Before,[StringComparison]::Ordinal)){throw 'Terminal-Datei wurde zwischenzeitlich geändert. Erneut einlesen.'}
  [IO.File]::Replace($temp,$Definition.File,$old)
  $replaced=[Text.UTF8Encoding]::new($false,$true).GetString([IO.File]::ReadAllBytes($old))
  if(-not [string]::Equals($replaced,$Before,[StringComparison]::Ordinal) -or -not [string]::Equals((Read-TGFTerminalFile $Definition),$After,[StringComparison]::Ordinal)){
   throw "Gleichzeitige Dateiänderung. Vorherige Datei erhalten unter $old"
  }
  [IO.File]::Delete($old)
 }finally{if($owned -and [IO.File]::Exists($temp)){[IO.File]::Delete($temp)}}
}
function Save-TGFPreferenceBackup {
 param($Definition,$Record)
 $null=[IO.Directory]::CreateDirectory($script:TerminalBackup)
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open($Definition.Backup,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Read-TGFPreferenceBackup {
 param($Definition)
 if(-not (Test-Path -LiteralPath $Definition.Backup -PathType Leaf)){return $null}
 $rec=Get-Content -LiteralPath $Definition.Backup -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($rec -is [array] -or $rec.Version -ne 1 -or $rec.Key -cne $Definition.Key -or $rec.Edition -cne $Definition.Edition -or
    $rec.Applied -isnot [string] -or $rec.Applied -cnotin @($Definition.Choices.Keys) -or $rec.Original -isnot [string] -or $rec.Applied -ceq $rec.Original){throw 'Ungültige Optionssicherung.'}
 if($rec.Original -cne '@missing' -and (Get-TGFPreferenceToken $Definition $rec.Original) -cne $rec.Original){throw 'Unbekannter Ursprungswert.'}
 return $rec
}
function Remove-TGFPreferenceBackup {param($Definition) Remove-Item -LiteralPath $Definition.Backup -ErrorAction Stop}
function Set-TGFTerminalPreference {
 [CmdletBinding()]param([string]$Edition,[string]$Key,[string]$Expected,[string]$Target,[switch]$Undo)
 $def=Get-TGFTerminalDefinition $Edition $Key
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-TerminalOptions')
 $held=$false
 try {
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true}
  if(-not $held){throw 'Ein anderer Terminal-Vorgang läuft noch.'}
  $before=Read-TGFTerminalFile $def
  $value=Get-TGFPreferenceValue $def $before
  if($value -cne $Expected){throw 'Der Wert wurde extern geändert. Erneut einlesen.'}
  $record=Read-TGFPreferenceBackup $def
  if($Undo) {
   if(-not $record){throw 'Keine Sicherung gefunden.'}
   if($value -cne $record.Original -and $value -cne $record.Applied){throw 'Die Option wurde inzwischen anderweitig geändert. Die Sicherung bleibt erhalten.'}
   $Target=$record.Original
  }else{
   if($record){throw 'Vorhandene Sicherung zuerst zurücknehmen.'}
   if($Target -cnotin @($def.Choices.Keys) -or $Target -ceq $value){throw 'Ungültiger oder bereits gesetzter Zielwert.'}
  }
  $after=[TGF.TerminalJson]::new($before).Change($Key,$Target,($Target -ceq '@missing'))
  if(-not $Undo) {
   Save-TGFPreferenceBackup $def @{Version=1;Key=$Key;Edition=$Edition;Original=$value;Applied=$Target}
   $check=Read-TGFPreferenceBackup $def
   if($check.Applied -cne $Target -or $check.Original -cne $value){throw 'Sicherung konnte nicht bestätigt werden.'}
  }
  if($value -cne $Target){Save-TGFPreferenceFile $def $before $after}
  if((Get-TGFPreferenceValue $def (Read-TGFTerminalFile $def)) -cne $Target){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
  if($Undo){Remove-TGFPreferenceBackup $def}
  @{Success=$true;Key=$Key;Value=$Target}
 }finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
