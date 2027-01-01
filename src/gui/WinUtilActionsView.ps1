#Requires -Version 5.1
function ConvertTo-TGFActionText {
 param([string]$Text)
 if(-not ('TgfLanguage' -as [type]) -or -not [TgfLanguage]::English){return $Text}
 if($Text.StartsWith('Windows hat den CoreAI-Status abgelehnt.')){
  $lines=$Text -split '\r?\n',2
  return [TgfLanguage]::Text($lines[0])+[Environment]::NewLine+$lines[1]
 }
 if($Text -match '^Aktiver Energieplan: ([a-fA-F0-9-]+)\. (Für den älteren TGF-Plan fehlt der ursprüngliche Prüfwert\. Kein Plan wird gelöscht\. Den zuvor aktiven Plan über Windows-Energieoptionen auswählen und den TGF-Plan dort nach eigener Prüfung verwalten\.)$'){
  return 'Active power plan: '+$Matches[1]+'. '+[TgfLanguage]::Text($Matches[2])
 }
 if($Text -match '^(TGF-Sicherung vorhanden\. Vor der Rücknahme prüft TGF den aktuellen Wert\.|Eine vorhandene Editor-Richtlinie bleibt erhalten\.|Ziel: DisableAIFeatures=1\.) (Editor-KI-Richtlinie für alle Konten\. Windows 11 ab 22H2 und Editorversion 11\.2503\.16\.0 oder neuer erforderlich\.)$'){
  return ([TgfLanguage]::Text($Matches[1])+' '+[TgfLanguage]::Text($Matches[2]))
 }
 if($Text -cmatch '^(recall|fabric) · aktueller Zustand (\w+)\. (Zustand extern geändert; Sicherung bleibt erhalten\.|Eigene Sicherung vorhanden\.|Bereits deaktiviert; kein Ausgangszustand gesichert\.|Ausgangszustand wird vor der Änderung gesichert\.) Beim Dienst wird nur der Starttyp geändert; Recall kann einen Neustart erfordern\.$'){
  $option=$Matches[1];$status=$Matches[2];$note=[TgfLanguage]::Text($Matches[3])
  return "$option · current state $status. $note Only the service startup type is changed; Recall may require a restart."
 }
 if($Text -match '(?s)^CoreAI nicht bestätigt: (.+)$'){
  $cause=$Matches[1]
  if($cause -cmatch '^CoreAI-Fremdstatus ([A-Za-z]+) ist aktiv oder unbekannt\. Keine Änderung\.$'){return "CoreAI status flag $($Matches[1]) is active or unknown. Nothing changed."}
  return 'CoreAI not confirmed. '+[TgfLanguage]::Text($cause)
 }
 if($Text -match '^(Sicherung vorhanden\. |Edge-Richtlinie gesichert und zurückgelesen\. )(Edge ab Version 132: .+)$'){
  $lead=if($Matches[1].StartsWith('Sicherung')){'Backup available. '}else{'Edge policy saved and verified. '}
  return $lead+[TgfLanguage]::Text($Matches[2])
 }
 if($Text -cmatch '^Windows-Build ([0-9]+) · CoreAI (MicrosoftWindows\.Client\.CoreAI_[A-Za-z0-9._~-]+) · Disabled=(True|False)\. Windows kann diesen Statusvorgang für das geschützte Paket ablehnen\. Der Status kann paketweit wirken und abhängige Windows-KI-Funktionen beeinträchtigen; welche Funktionen betroffen sind, ist nicht geprüft\. Das Paket wird nicht entfernt\. (Eigener Beleg vorhanden\.|Bereits deaktiviert; kein eigener Beleg\.|Vor dem Deaktivieren wird der aktuelle Status gesichert\.)$'){
  $build=$Matches[1];$package=$Matches[2];$disabled=$Matches[3];$ending=[TgfLanguage]::Text($Matches[4])
  return "Windows build $build · CoreAI $package · Disabled=$disabled. Windows may reject this status change for the protected package. The status may affect the entire package and dependent Windows AI features; the affected features have not been tested. The package is not removed. $ending"
 }
 # Translate TGF's network summary only. Keep the native log and its paths verbatim.
 if($Text -match '^(?:Winsock-Reset angenommen\. )?TCP/IP-Reset Exitcode -?\d+\.|^Winsock-Reset(?: fehlgeschlagen| angenommen,|: Exitcode)'){
  $summary=$Text
  $native=''
  if($Text -match '(?s)^(.+?\.log\. |.+?Windows-Protokoll prüfen\. |.+?wiederhergestellt werden\. )(.+)$'){
   $summary=$Matches[1];$native=$Matches[2]
  }
  $parts=[ordered]@{
   'Winsock-Reset angenommen. '='Winsock reset accepted. '
   'Winsock-Reset angenommen, TCP/IP-Reset nicht bestätigt: '='Winsock reset accepted. TCP/IP reset not confirmed: '
   'Winsock-Reset fehlgeschlagen (Exitcode '='Winsock reset failed (exit code '
   '); TCP/IP wurde nicht gestartet. Neustart und Windows-Protokoll prüfen.'='). TCP/IP reset did not run. Check whether a restart is required and review the Windows log.'
   'Winsock-Reset: Exitcode '='Winsock reset returned '
   'Ein Neustart ist erforderlich; entfernte Erweiterungen können nicht automatisch wiederhergestellt werden.'='Restart required. Removed extensions cannot be restored automatically.'
   'TCP/IP-Reset Exitcode '='TCP/IP reset returned '
   'Windows meldet bei mindestens einem Schritt „Zugriff verweigert“; der Reset ist unvollständig. Windows-Berechtigungen und Protokoll prüfen.'='Windows denied access during at least one step. The reset is incomplete. Check Windows permissions and the log.'
   'Windows-Protokoll fehlt; der Ablauf kann nicht vollständig bestätigt werden.'='Windows did not create its log. The reset could not be fully verified.'
   'Windows-Protokoll konnte nicht sicher gelesen werden; der Ablauf kann nicht vollständig bestätigt werden.'='The Windows log could not be read safely. The reset could not be fully verified.'
   'Windows-Protokoll: '='Windows log: '
   'Neustart kann erforderlich sein; ein funktionierendes Netzwerk ist nicht nachgewiesen. Vollständige Windows-Ausgabe auf Fehler prüfen: '='A restart may be required. Connectivity is unconfirmed. Check the full Windows output for errors: '
  }
  foreach($pair in $parts.GetEnumerator()){$summary=$summary.Replace($pair.Key,$pair.Value)}
  return $summary+$native
 }
 if($Text -match '(?s)^(.+?) Inventarsicherung: (.+?)\. Bestätigt bearbeitete Pakete: (\d+)\. Nach einem Änderungsversuch kann der Zustand teilweise verändert sein\.$'){
  return [TgfLanguage]::Text($Matches[1])+' Inventory: '+$Matches[2]+'. Confirmed changes: '+$Matches[3]+'. Some changes may already have taken effect.'
 }
 if($Text -match '(?s)^Kein Windows-Aufruf\. Eigener Beleg zurückgesetzt\. (.*)$'){
  return 'Windows was not called. Your removal record was restored. '+[TgfLanguage]::Text($Matches[1])
 }
 if($Text -match '(?s)^Kein Windows-Aufruf\. Beleg konnte nicht sicher zurückgesetzt werden: (.+?) Ursprünglicher Fehler: (.+)$'){
  return 'Windows was not called. Could not restore the removal record safely. '+[TgfLanguage]::Text($Matches[1])+' Original error: '+[TgfLanguage]::Text($Matches[2])
 }
 if($Text -match '^(Klassischer TCP/IP-Reset mit netsh\.|Alle protokollierten netsh-Schritte|TCP/IP-Reset unvollständig oder nicht eindeutig\.)'){
  return (@($Text -split '\r?\n'|ForEach-Object {if($_ -match '^Adapter · (.*)$'){'Adapters · '+$Matches[1]}elseif($_ -match '^(?:netsh · Exit |[A-Za-z]:\\)'){$_}else{[TgfLanguage]::Text($_)}}) -join [Environment]::NewLine)
 }
 $translated=[TgfLanguage]::Text($Text)
 if($translated -cne $Text){return $translated}
 if($Text -match '^([0-9]+) Paket\(e\) für (Aktuelles Konto|Alle Konten|Bereitstellung) entfernt und nicht mehr im entsprechenden Inventar gefunden\. Nur Inventar gesichert: (.+)\. App-Daten sind nicht gesichert\.$'){
  return ('Removed '+$Matches[1]+' package(s) for '+[TgfLanguage]::Text($Matches[2])+'; they no longer appear in the relevant inventory. Inventory only was backed up: '+$Matches[3]+'. App data is not backed up.')
 }
 # AppX preview consists of fixed explanations plus variable package names and scope.
 if($Text -match '^Vorschau (.+?) · (Aktuelles Konto|Alle Konten|Bereitstellung) · ([0-9]+) Paket\(e\)\. (.*)$'){
  $name=[TgfLanguage]::Text($Matches[1]);$scope=[TgfLanguage]::Text($Matches[2]);$count=$Matches[3];$body=$Matches[4]
  $parts=[ordered]@{
   'Originalpaket auf dem Systemlaufwerk nicht eindeutig bestätigt; Entfernung gesperrt.'='Removal is blocked because the original package could not be verified on the system drive.'
   'Keine passenden Pakete gefunden.'='No matching packages found.'
   'Entfernt die Bereitstellung für zukünftige Konten. Bereits registrierte Pakete und App-Daten werden separat behandelt. Für andere bereitgestellte Pakete sind Abhängigkeiten nicht vollständig prüfbar.'='Removes provisioning for future accounts. Already registered packages and app data are handled separately. Dependencies for other provisioned packages cannot be checked completely.'
   'Betrifft alle Benutzerkonten. App-Daten können verloren gehen.'='Affects all user accounts. App data may be lost.'
   'Betrifft das aktuelle Konto. App-Daten können verloren gehen.'='Affects the current account. App data may be lost.'
   'Inventar ist keine Sicherung der App-Daten. Zusätzliche Schritte aus dem Quellprofil werden ausgelassen. Rücknahme:'='Inventory is not an app data backup. Extra steps from the source profile are skipped. Undo:'
   'Kein bestätigter eigener Entfernungsbeleg vorhanden.'='No confirmed removal record exists for this account.'
   'Das aktuelle Konto enthält bereits eine andere Paketversion; automatische Rücknahme gesperrt.'='Another version is already installed in this account. Automatic undo is blocked.'
   'Ursprüngliches Paket ist bereits registriert; nur den eigenen Beleg abschließen.'='The original package is already registered. Only the local removal record will be closed.'
   'Das aktuelle Konto enthält bereits eine Paketversion; automatische Rücknahme gesperrt.'='The current account already has a package version; automatic undo is blocked.'
   'Die ursprüngliche Paketversion ist im Inventar aller Konten nicht nachweisbar.'='The original package version is not found in the all-accounts inventory.'
   'Eine andere Paketversion ist vorhanden; automatische Rücknahme gesperrt.'='A different package version is present; automatic undo is blocked.'
   'Paketversion oder Herausgeber weicht vom Beleg ab.'='Package version or publisher differs from the record.'
   'Exakte ursprüngliche Paketidentität ist im Inventar aller Konten nachgewiesen.'='The exact original package identity is confirmed in the all-accounts inventory.'
   'App-Daten sind nicht gesichert.'='App data is not backed up.'
  }
  # Translate only the documented status at the end of the preview, not package names.
  if($body -match '(?s)^(.* Rücknahme: )(.+?)( App-Daten sind nicht gesichert\.)$'){
   $body=$Matches[1]+[TgfLanguage]::Text($Matches[2])+$Matches[3]
  }
  foreach($pair in $parts.GetEnumerator()){$body=$body.Replace($pair.Key,$pair.Value)}
  return "Preview $name · $scope · $count package(s). $body"
 }
 return $translated
}
function Get-TGFWinUtilAppUndoDialog {
 param([string]$Scope,[string]$PreviewMessage)
 $account='Entfernung nicht bestätigt. Ursprüngliches Paket ist unverändert registriert; nur den eigenen offenen Beleg abschließen. Nur fortfahren, wenn der frühere Windows-Vorgang beendet ist.'
 $provision='Entfernung nicht bestätigt. Ursprüngliche Bereitstellung ist unverändert vorhanden; nur den eigenen offenen Beleg abschließen. Nur fortfahren, wenn der frühere Windows-Vorgang beendet ist.'
 $reason=if($Scope -ceq 'Aktuelles Konto'){$account}elseif($Scope -ceq 'Bereitstellung'){$provision}else{''}
 if($reason -and $PreviewMessage.Contains('Rücknahme: '+$reason+' App-Daten sind nicht gesichert.')){
  return @{What='Offenen Beleg abschließen';Detail=$reason}
 }
 $already=if($Scope -ceq 'Aktuelles Konto'){'Ursprüngliches Paket ist bereits registriert; nur den eigenen Beleg abschließen.'}elseif($Scope -ceq 'Bereitstellung'){'Ursprüngliche Bereitstellung bereits bestätigt; nur eigenen Beleg abschließen. Opt-outs und App-Daten sind nicht gesichert.'}else{''}
 if($already -and $PreviewMessage.Contains('Rücknahme: '+$already+' App-Daten sind nicht gesichert.')){
  return @{What='Offenen Beleg abschließen';Detail=$already}
 }
 if($Scope -ceq 'Bereitstellung'){return @{What='Erneut bereitstellen';Detail='Die App wird für neue Konten wieder bereitgestellt. Auch bestehende Konten können betroffen sein. Frühere Deinstallationen und App-Daten sind nicht gesichert.'}}
 return @{What='Gesicherten Zustand wiederherstellen';Detail='Die ursprüngliche lokal verfügbare Paketversion für das aktive Konto registrieren. Gelöschte App-Daten werden nicht wiederhergestellt.'}
}
function Get-TGFWinUtilAiWarning {
 param([string]$Key,[string]$Option)
 if($Key -cne 'WPFTweaksWindowsAI'){return ''}
 switch -CaseSensitive ($Option){
  'edge-local-ai' {'Edge kann ein bereits heruntergeladenes lokales Modell löschen. Die Rücknahme stellt nur die Richtlinie wieder her, nicht die Modelldatei.'}
  'coreai-off' {'Der CoreAI-Status kann paketweit wirken und abhängige Windows-KI-Funktionen beeinträchtigen. Welche Funktionen betroffen sind, ist nicht geprüft. Windows kann die Änderung ablehnen; das Paket wird nicht entfernt.'}
  default {''}
 }
}
function Show-TGFWinUtilActions {
 param($Owner,[switch]$SelfTest,[string]$ActionKey='',[string]$InitialOption='',[hashtable]$Outcome,[switch]$LockOption)
 $ErrorActionPreference='Stop'
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 . (Join-Path $core 'WinUtilActions.ps1')
 $entries=@(Get-TGFParityCatalog|Sort-Object Category,Title)
 foreach($entry in $entries){$entry|Add-Member -NotePropertyName DisplayTitle -NotePropertyValue (ConvertTo-TGFActionText $entry.Title);$entry|Add-Member -NotePropertyName DisplayCategory -NotePropertyValue (ConvertTo-TGFActionText $entry.Category)}
 $appBinding=${function:Get-TGFWinUtilAppBinding}
 $undoCheck=${function:Test-TGFWinUtilUndo}
 $markup=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'WinUtilActions.xaml')).Replace('{Binding Title}','{Binding DisplayTitle}').Replace('{Binding Category}','{Binding DisplayCategory}')
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup))
 try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $u=@{}
 foreach($n in 'Count','Navigation','Search','Group','Choices','Scope','Heading','Info','OptionLabel','Option','ChooseFile','Reinstall','StorePanel','StoreInstall','InboxInstall','AcceptStoreSource','NetworkRecovery','WidgetSettings','Rebuild','Warning','Result','Code','Preview','Apply','Undo','Explorer','Refresh','RestartExplorer','Status','Busy'){
  $u[$n]=$w.FindName($n);if(!$u[$n]){throw "Fehlendes Steuerelement $n"}
 }
 $u.StoreInstall.Content=ConvertTo-TGFActionText 'Im aktuellen Konto neu installieren'
 $u.AcceptStoreSource.Content.Text=ConvertTo-TGFActionText 'Ich akzeptiere die Quellenbedingungen des Microsoft Store und die Übermittlung meiner Region.'
 $u.WidgetSettings.Content=ConvertTo-TGFActionText 'Taskleiste öffnen'
 $u.WidgetSettings.ToolTip=ConvertTo-TGFActionText 'Widgets für das aktuelle Konto ein- oder ausblenden'
 $s=@{Entry=$null;Option='';Worker=$null;Ticket=$null;Pending='';Prompt=$false;InSelection=$false}
 $timer=[Windows.Threading.DispatcherTimer]::new()
 $timer.Interval=[timespan]::FromMilliseconds(160)
 $labels=@{
  'reinstall'='Über WinGet neu installieren'
  'onesync'='OneSyncSvc-Vorlage für künftige Benutzerinstanzen deaktivieren'
  'policy'='Per Richtlinie für alle Konten deaktivieren'
  'uninstall'='Registrierte Microsoft-Deinstallation'
  'copilot-provisioned'='Copilot für zukünftige Konten entfernen'
  'office-provisioned'='Microsoft 365 Copilot für zukünftige Konten entfernen'
  'paint-cocreator'='Paint · Cocreator deaktivieren'
  'paint-fill'='Paint · Generatives Füllen deaktivieren'
  'paint-image'='Paint · Bildersteller deaktivieren'
  'edge-local-ai'='Lokales Edge-Basismodell per Richtlinie deaktivieren'
  'coreai-off'='CoreAI-Paket deaktivieren'
  'ai-page'='KI-Seite in den Einstellungen ausblenden';'coreai'='CoreAI-Status und unterstützte Alternativen prüfen';'office-allusers'='Microsoft 365 Copilot für alle Benutzer entfernen';current='Aktuelles Konto';allusers='Alle Benutzerkonten';'copilot-allusers'='Copilot für alle Benutzer entfernen';download='Von O&O herunterladen und nach Signaturprüfung öffnen';copilot='Copilot im aktuellen Konto entfernen';notepad='KI-Funktionen im Windows-Editor deaktivieren';recall='Windows Recall deaktivieren';fabric='Start des KI-Dienstes abschalten'}
 $groupIds=@('Alle Bereiche','Hinweise zur Umsetzung (20)')+@($entries.Category|Sort-Object -Unique)+@('Vorlage · Standard','Vorlage · Minimal','Vorlage · Advanced','Vorlage · AppxDefault')
 $u.Group.DisplayMemberPath='Label'
 $u.Group.ItemsSource=@(foreach($name in $groupIds){[pscustomobject]@{Id=$name;Label=ConvertTo-TGFActionText $name}})
 $u.Group.SelectedIndex=0
 $s.Buttons={
  $busy=$s.Prompt -or $null -ne $s.Worker
  $selected=$null -ne $s.Entry
  $ready=(!$busy -and $selected -and $s.Ticket -and $s.Ticket.Stamp -and $s.Ticket.Key -ceq $s.Entry.Key -and $s.Ticket.Option -ceq $s.Option)
  $canUndo=& $undoCheck $s.Entry $s.Option
  $s.Binding=& $appBinding $s.Entry.Group $s.Entry.Key $s.Option
  $u.Navigation.IsHitTestVisible=!$busy
  $u.Search.IsReadOnly=$busy
  $u.Group.IsEnabled=$u.Search.IsEnabled=(!$busy -and !$LockOption)
  $u.Choices.IsEnabled=(!$busy -and !$LockOption)
  $u.Option.IsEnabled=(!$busy -and !$LockOption);$u.ChooseFile.IsEnabled=!$busy
  $u.Reinstall.IsEnabled=(!$busy -and $selected)
  $storeReady=$ready -and $s.Ticket.StoreReady -and $s.Entry.Group -ceq 'Appx' -and $s.Option -ceq 'Aktuelles Konto'
  $u.StorePanel.Visibility=if($storeReady){'Visible'}else{'Collapsed'}
  $u.StoreInstall.IsEnabled=$u.AcceptStoreSource.IsEnabled=[bool]$storeReady
  $u.InboxInstall.IsEnabled=$storeReady -and $s.Ticket.InboxHash -cmatch '\A[0-9A-F]{64}\z'
  $u.InboxInstall.Visibility=if($u.InboxInstall.IsEnabled){'Visible'}else{'Collapsed'}
  if($u.InboxInstall.IsEnabled){$u.InboxInstall.Content=(ConvertTo-TGFActionText 'Aus Windows installieren')+' · '+$s.Ticket.InboxVersion}
  $u.WidgetSettings.IsEnabled=(!$busy -and $selected)
  $u.WidgetSettings.Visibility=if($s.Entry.Key -ceq 'WPFTweaksWidget'){'Visible'}else{'Collapsed'}
  $u.NetworkRecovery.IsEnabled=(!$busy -and $selected)
  $u.Rebuild.IsEnabled=(!$busy -and $selected)
  $u.Rebuild.Visibility=if($s.Entry.Key -ceq 'WPFFixesNetwork' -and $s.Option -cin 'TCP/IP zurücksetzen','Winsock und TCP/IP zurücksetzen'){'Visible'}else{'Collapsed'}
  $u.Preview.IsEnabled=(!$busy -and $selected)
  $u.Apply.IsEnabled=($ready -and $s.Ticket.CanApply)
  $u.Undo.IsEnabled=($ready -and $canUndo -and $s.Ticket.HasBackup -ne $false)
  $u.Undo.Content=ConvertTo-TGFActionText $(if($s.Binding.Scope -ceq 'Bereitstellung'){'Erneut bereitstellen'}else{'Zurücknehmen'})
  $u.Undo.Visibility=if($canUndo){'Visible'}else{'Collapsed'}
  $u.Refresh.IsEnabled=$ready;$u.RestartExplorer.IsEnabled=$ready
  $u.Explorer.Visibility=if($s.Entry.Explorer){'Visible'}else{'Collapsed'}
  $u.Busy.Visibility=if($busy){'Visible'}else{'Collapsed'}
  $u.Warning.Text=ConvertTo-TGFActionText $(if(!$selected){''}elseif($u.Rebuild.Visibility -eq 'Visible' -and $u.Rebuild.IsChecked){'Alle Adapter werden getrennt. Sicherungen vor dem Start prüfen.'}elseif($s.Binding.Scope -ceq 'Bereitstellung'){'Erneute Bereitstellung ist nur mit dem Originalpaket und einem eigenen Beleg möglich.'}elseif($s.Entry.Key -eq 'WPFRemoveUltPerf' -and $canUndo){'Export vor dem Zurücksetzen. Bestehende Pläne werden beim Wiederherstellen nicht überschrieben.'}elseif($canUndo -and $ready -and $s.Ticket.HasBackup -eq $false){'Für diese Funktion liegt noch keine Sicherung vor.'}elseif($canUndo){'Rücknahme mit passender TGF-Sicherung möglich.'}elseif($s.Entry.Risk -eq 'Niedrig'){'Die weitere Auswahl erfolgt in Windows.'}else{'Keine automatische Rücknahme für diese Auswahl.'})
  $aiWarning=Get-TGFWinUtilAiWarning $s.Entry.Key $s.Option
  if($aiWarning){$u.Warning.Text=(ConvertTo-TGFActionText $aiWarning)+[Environment]::NewLine+$u.Warning.Text}
 }.GetNewClosure()
 $s.Reset={
  $u.AcceptStoreSource.IsChecked=$false
  $s.Ticket=$null
  $u.NetworkRecovery.Visibility='Collapsed'
  if(!$s.KeepMode){$u.Rebuild.IsChecked=$false}
  $u.Result.Text=if($s.Entry){ConvertTo-TGFActionText 'Wähle „Vorschau prüfen“, um die Aktion vor der Ausführung zu kontrollieren.'}else{''}
  $u.Status.Text=(ConvertTo-TGFActionText 'Aktives Windows-Konto')+" · $([Security.Principal.WindowsIdentity]::GetCurrent().Name)   ·   "+(ConvertTo-TGFActionText 'Vorschau ohne Änderungen')
  & $s.Buttons
 }.GetNewClosure()
 $s.Select={
  $s.InSelection=$true
  try{
   $s.Entry=$u.Choices.SelectedItem
   $d=$s.Entry;$s.Option=''
   $u.Heading.Text=if($d){ConvertTo-TGFActionText $d.Title}else{ConvertTo-TGFActionText 'Keine Treffer'}
   $u.Info.Text=if($d.Comparison){(ConvertTo-TGFActionText $d.Description)+[Environment]::NewLine+[Environment]::NewLine+$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Details · '}else{'Hinweis · '})+(ConvertTo-TGFActionText $d.Comparison.status)+' · '+(ConvertTo-TGFActionText $d.Comparison.note)}elseif($d){ConvertTo-TGFActionText $d.Description}else{ConvertTo-TGFActionText 'Versuche einen anderen Suchbegriff oder wähle alle Bereiche.'}
   if($d.Group -ceq 'Appx'){$u.Info.Text+=[Environment]::NewLine+(ConvertTo-TGFActionText 'Rücknahme für das aktuelle Konto und separate Wiederbereitstellung nur mit passendem Originalpaket. Keine Wiederherstellung von App-Daten oder aller Konten.')}
   $u.Scope.Text=if($d){(ConvertTo-TGFActionText $d.Category)+'    ·    '+(ConvertTo-TGFActionText 'Risiko')+' '+(ConvertTo-TGFActionText $d.Risk)}else{''}
   $u.Code.Text=if($d){if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Windows actions'}else{'Windows-Aktionen'}}else{''}
   $options=@(foreach($value in $d.Options){
    if($value){[pscustomobject]@{Id=$value;Label=ConvertTo-TGFActionText $(if($labels.ContainsKey($value)){$labels[$value]}else{$value})}}
   })
   $u.Option.ItemsSource=$options
   $u.Option.Visibility=if($options.Count){'Visible'}else{'Collapsed'}
   $u.OptionLabel.Visibility=$u.Option.Visibility
   $u.Reinstall.Visibility=if($d -and $d.Group -ceq 'Appx' -and $d.StoreId -cmatch '\A[A-Z0-9]{12,16}\z'){'Visible'}else{'Collapsed'}
   $u.ChooseFile.Visibility=if($d.Key -eq 'WPFOOSUbutton'){'Visible'}else{'Collapsed'}
   if($options.Count){$u.Option.SelectedIndex=0;$s.Option=$options[0].Id}
  }finally{$s.InSelection=$false}
  & $s.Reset
 }.GetNewClosure()
 $s.Filter={
  $term=$u.Search.Text.Trim();$filter=if($u.Group.SelectedIndex -ge 0){$groupIds[$u.Group.SelectedIndex]}else{''}
  $result=@(foreach($e in $entries){
   if($filter -ceq 'Hinweise zur Umsetzung (20)'){if(!$e.Comparison){continue}}
   elseif($filter.StartsWith('Vorlage · ')){if($filter.Substring(10) -notin $e.Presets){continue}}
   elseif($u.Group.SelectedIndex -gt 0 -and $e.Category -ne $filter){continue}
   if($term -and ($e.Title+' '+$e.DisplayTitle+' '+$e.Key+' '+$e.Description+' '+(ConvertTo-TGFActionText $e.Description)).IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
   $e
  })
  $u.Choices.ItemsSource=$result
  $u.Count.Text=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"$($result.Count) of $($entries.Count)"}else{"$($result.Count) von $($entries.Count)"}
  if($result.Count){$u.Choices.SelectedIndex=0;$u.Choices.ScrollIntoView($u.Choices.SelectedItem)}else{& $s.Select}
  if($filter.StartsWith('Vorlage · ')){$u.Status.Text=ConvertTo-TGFActionText 'Einzelaktionen der Vorlage. Direkt übernehmbare Einträge findest du unter PC-Umzug → Preset prüfen.'}
 }.GetNewClosure()
 $s.Run={
  param($action)
  if($s.Worker -or $s.Prompt -or !$s.Entry){return}
  $item=$s.Entry
  $extended=$u.Rebuild.Visibility -eq 'Visible' -and [bool]$u.Rebuild.IsChecked
  $classic=$u.Rebuild.Visibility -eq 'Visible' -and !$extended
  $stamp='';$implicit=''
  if($action -cin 'StoreInstall','InboxInstall'){
   $offline=$action -ceq 'InboxInstall'
   if(!$u[$action].IsEnabled -or !$s.Ticket.StoreReady -or $item.Group -cne 'Appx' -or
      $item.StoreId -cnotmatch '\A[A-Z0-9]{12,16}\z' -or $s.Option -cne 'Aktuelles Konto'){return}
   $stamp=$item.StoreId
   $implicit=if($offline){$s.Ticket.InboxHash}elseif($u.AcceptStoreSource.IsChecked){'source'}else{''}
   $lines=@(
    (ConvertTo-TGFActionText $item.Title)+' · '+$stamp
    if($offline){
     (ConvertTo-TGFActionText 'Signiertes Paket aus Windows installieren? Diese Version kann älter sein. Persönliche App-Daten werden nicht wiederhergestellt.')
     'Windows · '+$s.Ticket.InboxVersion
    }else{
     (ConvertTo-TGFActionText 'Aktuelle Store-Version über WinGet installieren? Die ursprüngliche Fassung und persönliche App-Daten werden nicht wiederhergestellt.')
     $(if($implicit){ConvertTo-TGFActionText 'Mit Zustimmung zu den Quellenbedingungen und Übermittlung der Region.'}else{ConvertTo-TGFActionText 'Neue Bedingungen werden nicht automatisch bestätigt.'})
    }
   )
   $s.Prompt=$true
   try{
    & $s.Buttons
    $answer=[Windows.MessageBox]::Show($w,($lines -join ([Environment]::NewLine+[Environment]::NewLine)),$(if($offline){'TGF · Windows'}else{'TGF · Microsoft Store'}),'YesNo','Question','No')
   }finally{$s.Prompt=$false;$u.AcceptStoreSource.IsChecked=$false;& $s.Buttons}
   if($answer -ne 'Yes' -or $s.Entry.Key -cne $item.Key -or !$s.Ticket.StoreReady){return}
  }elseif($action -ne 'Preview'){
   if(!$u[$action].IsEnabled -or !$s.Ticket){return}
   $stamp=$s.Ticket.Stamp
   $what=switch($action){'Apply'{'Ausführen'}'Undo'{'Gesicherten Zustand wiederherstellen'}'Refresh'{'Windows über Änderungen informieren'}'RestartExplorer'{'Explorer neu starten und alle Explorer-Fenster dieser Sitzung schließen'}}
   $choice=if($s.Option){[Environment]::NewLine+[string]$u.Option.SelectedItem.Label}else{''}
   $detail=if($action -in 'Refresh','RestartExplorer'){'Laufende Kopier- und Verschiebevorgänge zuerst abschließen.'}else{$item.Description+[Environment]::NewLine+$u.Warning.Text}
   if($action -eq 'Apply'){
    if($s.Option -eq 'CTT Offline (PowerShell 7)' -and $item.Key -eq 'WPFWinUtilInstallPSProfile'){
     $detail='Ersetzt das Konsolenprofil von PowerShell 7 nach einer Sicherung. Der feste CTT-Stand lädt beim Start keine Profilupdates. Die manuellen CTT-Befehle winutil und winutildev können Code aus dem Internet laden und ausführen.'
    }elseif($item.Key -eq 'WPFTweaksDeleteTempFiles' -and $s.Option -ne 'Quarantäne'){
     $detail='Endgültig löschen? Es gibt keine Rücknahme. Prüfe den Bereich und schließe laufende Anwendungen.'+[Environment]::NewLine+(($s.Ticket.Message -split '\r?\n' | Select-Object -First 3) -join [Environment]::NewLine)
    }elseif($item.Key -eq 'WPFRemoveUltPerf' -and $s.Option -eq 'Alle Windows-Pläne zurücksetzen'){
     $detail='Alle Energiepläne werden zurückgesetzt. Eigene Pläne werden vorher exportiert. Bei identischen GUIDs bleibt eine manuelle Wiederherstellung nötig.'
    }elseif($item.Key -eq 'WPFTweaksDiskCleanup' -and $s.Option -eq 'Bereinigung mit ResetBase'){
     $detail='Entfernt temporäre Daten und alte Komponenten. Danach lassen sich die aktuell installierten Updates nicht mehr einzeln deinstallieren. Dieser Schritt ist endgültig.'
    }
   }
   if($item.Key -ceq 'WPFTweaksTelemetry' -and $s.Option -ceq 'Nur mein Konto'){
    $detail='Nur eigene Einstellungen für Werbung, Spracheingabe, Personalisierung, Startverlauf und Feedback. Dienste und Richtlinien bleiben unverändert.'
   }
   if($action -eq 'Undo' -and $s.Binding){
    $appDialog=Get-TGFWinUtilAppUndoDialog -Scope $s.Binding.Scope -PreviewMessage $s.Ticket.Message
    $what=$appDialog.What;$detail=$appDialog.Detail
    if($what -cne 'Offenen Beleg abschließen'){$detail+=[Environment]::NewLine+[Environment]::NewLine+(ConvertTo-TGFActionText $s.Ticket.Message)}
   }
   if($action -eq 'Apply' -and $item.Key -ceq 'WPFFeatureInstall' -and $s.Option -ceq 'NetFx3'){
    $detail+=[Environment]::NewLine+'Fehlende .NET-Komponenten über Windows Update beziehen. Es können Datenkosten entstehen.'
   }
   if($extended -or $classic){$detail=$s.Ticket.Message}
   if($action -eq 'Apply' -and $s.Ticket.RecoveryKind -cin 'Manual','Irreversible','OneTime','External'){
    $detail+=[Environment]::NewLine+[Environment]::NewLine+(ConvertTo-TGFActionText $s.Ticket.RecoveryText)
   }
   $question=(ConvertTo-TGFActionText $item.Title)+$choice+[Environment]::NewLine+[Environment]::NewLine+(ConvertTo-TGFActionText $detail)+[Environment]::NewLine+[Environment]::NewLine+(ConvertTo-TGFActionText $what)+'?'
   $s.Prompt=$true
   try{
    & $s.Buttons
    $answer=[Windows.MessageBox]::Show($w,$question,(ConvertTo-TGFActionText 'TGF 5.0.2 · Auswahl bestätigen'),'YesNo','Warning','No')
    if($answer -eq 'Yes' -and ($action -eq 'Undo' -or $extended -or $classic) -and $s.Ticket.ImplicitToken){
     $prompt=if($extended){ConvertTo-TGFActionText 'Verbindung jetzt trennen und alle Adapter neu einrichten? Ein Neustart ist erforderlich. Das Inventar ist keine vollständige Sicherung.'}
     elseif($classic){ConvertTo-TGFActionText 'Löschrecht für Administratoren auf NSI 26 kurzzeitig ergänzen und TCP/IP jetzt zurücksetzen? Die Verbindung kann abbrechen. Ein Neustart ist erforderlich.'}
     elseif($s.Binding){ConvertTo-TGFActionText 'Wiederbereitstellung trotz möglicher Auswirkungen auf bisherige Abwahlen bestätigen?'}
     else{(ConvertTo-TGFActionText 'Auch die folgenden von Windows mitaktivierten Komponenten deaktivieren?')+[Environment]::NewLine+$s.Ticket.ImplicitNames}
     $answer=[Windows.MessageBox]::Show($w,$prompt,(ConvertTo-TGFActionText 'TGF 5.0.2 · Auswahl bestätigen'),'YesNo','Warning','No')
     if($answer -eq 'Yes'){$implicit=$s.Ticket.ImplicitToken}
    }
   }finally{$s.Prompt=$false;& $s.Buttons}
   if($answer -ne 'Yes'){
    $u.Status.Text=ConvertTo-TGFActionText 'Abgebrochen. Es wurde keine Aktion gestartet.';return
   }
   if(!$s.Ticket -or $s.Ticket.Stamp -cne $stamp -or $s.Entry.Key -cne $item.Key){$u.Status.Text=ConvertTo-TGFActionText 'Auswahl geändert. Bitte erneut prüfen.';return}
  }
  $s.Ticket=$null;$s.Pending=$action
  try{
   $s.Worker=[PowerShell]::Create()
   $null=$s.Worker.AddScript({
    param($base,$id,$mode,$choice,$token,$approval,$rebuild,$appx)
    $ErrorActionPreference='Stop'
    $invokeAction={
     param($base,$id,$mode,$choice,$token,$approval,$rebuild)
     $ErrorActionPreference='Stop'
     . (Join-Path $base 'TweakEngine.ps1') -ReadOnly:($mode -eq 'Preview') 6>$null 3>$null
     . (Join-Path $base 'WinUtilActions.ps1')
     if($mode -cin 'StoreInstall','InboxInstall'){
      . (Join-Path $base 'ParityAppx.ps1')
      . (Join-Path $base 'ParitySoftware.ps1')
      . (Join-Path $base 'StoreReinstall.ps1')
      if($mode -ceq 'InboxInstall'){
       if($approval -cnotmatch '\A[0-9A-F]{64}\z'){throw 'Ungültige Paketprüfung.'}
       return Install-TGFParityStoreApp -Key $id -ExpectedId $token -Confirmed -InboxHash $approval
      }
      return Install-TGFParityStoreApp -Key $id -ExpectedId $token -Confirmed -AcceptSourceTerms:($approval -ceq 'source')
     }
     Invoke-TGFWinUtilAction -Key $id -Action $mode -Option $choice -Stamp $token -ImplicitApproval $approval -RebuildAdapters:$rebuild -Confirmed:($mode -ne 'Preview')
    }
    if(!$appx){return & $invokeAction $base $id $mode $choice $token $approval $rebuild}
    # The Appx module can fail to initialize inside the embedded CLR host.
    # Run the selected action once in the Windows PowerShell process.
    # Keep every argument separate, including the preview and approval tokens.
    $instance=[Management.Automation.Runspaces.PowerShellProcessInstance]::new()
    $session=$null;$pipe=$null
    try{
     $session=[Management.Automation.Runspaces.RunspaceFactory]::CreateOutOfProcessRunspace($null,$instance)
     $session.Open()
     $pipe=[PowerShell]::Create()
     $pipe.Runspace=$session
     $null=$pipe.AddScript($invokeAction.ToString()).AddArgument($base).AddArgument($id).AddArgument($mode).AddArgument($choice).AddArgument($token).AddArgument($approval).AddArgument($rebuild)
     $result=$pipe.Invoke()
     if($pipe.HadErrors){throw $pipe.Streams.Error[0]}
     $result
    }finally{
     if($pipe){$pipe.Dispose()}
     if($session){$session.Dispose()}
     $instance.Dispose()
    }
   }).AddArgument($core).AddArgument($item.Key).AddArgument($action).AddArgument($s.Option).AddArgument($stamp).AddArgument($implicit).AddArgument($extended).AddArgument(($item.Group -ceq 'Appx' -or $item.Key -ceq 'WPFTweaksWindowsAI'))
   & $s.Buttons
   $u.Status.Text=ConvertTo-TGFActionText $(if($action -eq 'Preview'){'Die Auswahl wird geprüft …'}else{'Windows bearbeitet die bestätigte Aktion …'})
   $s.Handle=$s.Worker.BeginInvoke();$timer.Start()
  }catch{
   if($s.Worker){$s.Worker.Dispose();$s.Worker=$null}
   & $s.Buttons;$u.Status.Text=$_.Exception.Message
  }
 }.GetNewClosure()
 $timer.Add_Tick({
  if(!$s.Worker -or !$s.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $out=@($s.Worker.EndInvoke($s.Handle))
   if($s.Worker.HadErrors){throw $s.Worker.Streams.Error[0]}
   if($out.Count -ne 1 -or $out[0].Success -isnot [bool]){throw 'Ergebnis unklar. Zustand vor einer Wiederholung prüfen.'}
   $r=$out[0];$u.Result.Text=ConvertTo-TGFActionText $r.Message
   if($r.RecoveryText){$u.Result.Text+=[Environment]::NewLine+[Environment]::NewLine+(ConvertTo-TGFActionText $r.RecoveryText)}
   $u.Result.ScrollToHome()
   if($s.Pending -eq 'Preview'){$s.Ticket=$r}
   if($null -ne $Outcome -and $s.Entry.Key -ceq $ActionKey -and $s.Pending -cnotin 'StoreInstall','InboxInstall'){
    $Outcome.Action=$s.Pending
    $Outcome.Success=[bool]$r.Success
    $Outcome.Detail=[string]$r.Message
    $Outcome.Pending=[bool]$r.RestartPending
    if($s.Option -cin @($s.Entry.Options)){$Outcome.Option=$s.Option}
   }
   if($s.Pending -eq 'Apply' -and $s.Entry.Key -ceq 'WPFFixesNetwork' -and $s.Option -in 'TCP/IP zurücksetzen','Winsock und TCP/IP zurücksetzen'){
    $u.NetworkRecovery.Visibility=if($r.Success){'Collapsed'}else{'Visible'}
   }
   $u.Status.Text=ConvertTo-TGFActionText $(if(!$r.Success -and $u.NetworkRecovery.Visibility -eq 'Visible' -and !$u.Rebuild.IsChecked){'Windows-Meldung prüfen. Falls nötig, „Erweitert“ wählen und die Vorschau erneut prüfen.'}
     elseif($r.Success -and $r.RestartPending){'Neustart erforderlich. Danach dieselbe Vorschau erneut prüfen.'}
     elseif($r.Success -and $r.Reconnected){'Adapter und Netzwerkroute nach Neustart bestätigt.'}
     elseif(!$r.Success){if($r.Changed){'Nicht abgeschlossen. Mögliche Teiländerung prüfen.'}else{'Aktion nicht verfügbar. Siehe Prüfhinweis.'}}
     elseif($s.Pending -eq 'Preview'){'Vorschau abgeschlossen. Du entscheidest, ob du fortfahren möchtest.'}
     elseif($r.Changed){'Änderung ausgeführt. Vor einem weiteren Schritt erneut prüfen.'}else{'Vorgang beendet. Beachte den Ergebnistext.'})
  }catch{$u.Status.Text=ConvertTo-TGFActionText 'Fehler bei der Ausführung.';$u.Result.Text=ConvertTo-TGFActionText $_.Exception.Message}
  finally{$s.Worker.Dispose();$s.Worker=$null;& $s.Buttons}
 }.GetNewClosure())
 $u.Search.Add_TextChanged({& $s.Filter}.GetNewClosure())
 $u.Group.Add_SelectionChanged({& $s.Filter}.GetNewClosure())
 $u.Choices.Add_SelectionChanged({& $s.Select}.GetNewClosure())
 $u.Option.Add_SelectionChanged({if(!$s.InSelection){$s.Option=[string]$u.Option.SelectedItem.Id;& $s.Reset}}.GetNewClosure())
 $s.ChangeMode={
  if($s.Worker -or $s.Prompt -or $s.KeepMode -or $s.InSelection){return}
  $s.KeepMode=$true
  try{& $s.Reset}finally{$s.KeepMode=$false}
 }.GetNewClosure()
 $u.Rebuild.Add_Checked($s.ChangeMode)
 $u.Rebuild.Add_Unchecked($s.ChangeMode)
 $u.WidgetSettings.Add_Click({
  if($s.Worker -or $s.Prompt -or $s.Entry.Key -cne 'WPFTweaksWidget'){return}
  try{
   Start-Process -FilePath 'ms-settings:taskbar' -ErrorAction Stop
   $u.Status.Text=ConvertTo-TGFActionText 'Unter „Taskleistenelemente“ den Schalter für Widgets wählen. Das gilt nur für dein Konto.'
  }catch{$u.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $u.NetworkRecovery.Add_Click({
  if($s.Worker -or $s.Prompt -or $s.Entry.Key -cne 'WPFFixesNetwork' -or $u.NetworkRecovery.Visibility -ne 'Visible'){return}
  $modern=[int](Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' CurrentBuildNumber) -ge 22000
  $target=if($modern){'ms-settings:network-advancedsettings'}else{'ms-settings:network-status'}
  try{
   Start-Process -FilePath $target -ErrorAction Stop
   $u.Status.Text=ConvertTo-TGFActionText 'In Windows „Netzwerk zurücksetzen“ wählen. Vorher VPN, virtuelle Switches und feste IP-Einstellungen sichern. Die Bestätigung entfernt Adapter und startet den PC neu.'
  }catch{$u.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $u.Reinstall.Add_Click({
  if($s.Worker -or $s.Prompt -or $s.Entry.Group -cne 'Appx' -or $s.Entry.StoreId -cnotmatch '\A[A-Z0-9]{12,16}\z'){return}
  try{
   Start-Process -FilePath ('ms-windows-store://pdp/?ProductId='+$s.Entry.StoreId) -ErrorAction Stop
   $u.Status.Text=ConvertTo-TGFActionText 'Store-Seite geöffnet. Installation, Verfügbarkeit und Lizenz im Store prüfen.'
  }catch{$u.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $u.ChooseFile.Add_Click({
  $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='O&O ShutUp10++ (*.exe)|*.exe'
  if($dialog.ShowDialog($w)){
   $row=[pscustomobject]@{Id=$dialog.FileName;Label=$dialog.FileName}
   $u.Option.ItemsSource=@($u.Option.ItemsSource[0],$row);$u.Option.SelectedIndex=1
  }
 }.GetNewClosure())
 foreach($n in 'Preview','Apply','Undo','Refresh','RestartExplorer','StoreInstall','InboxInstall'){
  $u[$n].Tag=$n;$u[$n].Add_Click({param($sender,$eventArgs) & $s.Run $sender.Tag}.GetNewClosure())
 }
 $w.Add_Closing({param($sender,$eventArgs)if($s.Worker){$eventArgs.Cancel=$true;$u.Status.Text=ConvertTo-TGFActionText 'Bitte den laufenden Vorgang zuerst abschließen lassen.'}}.GetNewClosure())
 & $s.Filter
 if($ActionKey){
  $pick=$entries|Where-Object Key -ceq $ActionKey
  if(!$pick){throw 'Unbekannte Aktion.'}
  $u.Choices.SelectedItem=$pick;$u.Choices.ScrollIntoView($pick)
  if($InitialOption){
   $preferred=@($u.Option.Items|Where-Object Id -CEQ $InitialOption)
   if($preferred.Count -ne 1){throw 'Unbekannte Option.'}
   $u.Option.SelectedItem=$preferred[0]
  }
  if($null -ne $Outcome){
   $u.Navigation.Visibility='Collapsed'
   if($u.Navigation.Parent -is [Windows.Controls.Grid]){$u.Navigation.Parent.ColumnDefinitions[0].Width=[Windows.GridLength]::new(0)}
   $w.Add_Closing({if(!$s.Worker -and $s.Entry.Key -ceq $ActionKey -and $s.Option -cin @($s.Entry.Options)){$Outcome.Selection=$s.Option}}.GetNewClosure())
  }
 }
 if($SelfTest){
  try{
   if($entries.Count -ne 120 -or !$s.Entry -or $u.Apply.IsEnabled){throw 'Initialzustand falsch'}
   $u.Search.Text='WPFToggleNumLock'
   if($u.Choices.Items.Count -ne 1 -or $s.Entry.Key -cne 'WPFToggleNumLock'){throw 'Suchfilter'}
   $s.Ticket=@{Key=$s.Entry.Key;Option=$s.Option;Stamp='A'*64;CanApply=$true};& $s.Buttons
   if(!$u.Apply.IsEnabled){throw 'Freigabe'}
   $u.Option.SelectedIndex=1
   if($u.Apply.IsEnabled -or $s.Ticket){throw 'Veraltete Freigabe'}
   $u.Search.Text='WPFFixesNetwork'
   if($u.NetworkRecovery.Visibility -ne 'Collapsed'){throw 'Network recovery visible before an error'}
   $u.Option.SelectedIndex=2
   if($u.Rebuild.Visibility -ne 'Collapsed'){throw 'Adapter repair offered for Winsock only'}
   $u.Option.SelectedIndex=3
   if($u.Rebuild.Visibility -ne 'Visible'){throw 'Adapter repair missing'}
   $s.Ticket=@{Key=$s.Entry.Key;Option=$s.Option;Stamp='A'*64;CanApply=$true}
   $u.Rebuild.IsChecked=$true
   if($s.Ticket -or $u.Apply.IsEnabled){throw 'Changed repair mode retained approval'}
   $u.Option.SelectedIndex=4
   if($u.Rebuild.IsChecked -or $u.Rebuild.Visibility -ne 'Visible'){throw 'Repair choice carried across options'}
   $u.Search.Clear();$u.Group.SelectedIndex=[array]::IndexOf($groupIds,'Hinweise zur Umsetzung (20)')
   if($u.Choices.Items.Count -ne 20 -or $u.Info.Text -notmatch '(Details|Hinweis) ·'){throw 'Vergleichsfilter'}
   $u.Group.SelectedIndex=[array]::IndexOf($groupIds,'Vorlage · AppxDefault')
   if($u.Choices.Items.Count -ne 18){throw 'AppX-Auswahl'}
   $u.Search.Text='nichts-finden-42'
   if($u.Apply.IsEnabled -or $u.Preview.IsEnabled -or $u.Undo.IsEnabled){throw 'Leere Auswahl'}
   return @{Success=$true}
  }finally{$w.Close()}
 }
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
