#Requires -Version 5.1
function Show-TGFWinUtilActions {
 param($Owner,[switch]$SelfTest,[string]$ActionKey='')
 $ErrorActionPreference='Stop'
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 . (Join-Path $core 'WinUtilActions.ps1')
 $entries=@(Get-TGFParityCatalog|Sort-Object Category,Title)
 $undoCheck=${function:Test-TGFWinUtilUndo}
 $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'WinUtilActions.xaml'))
 try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $u=@{}
 foreach($n in 'Count','Navigation','Search','Group','Choices','Scope','Heading','Info','OptionLabel','Option','ChooseFile','Warning','Result','Code','Preview','Apply','Undo','Explorer','Refresh','RestartExplorer','Status','Busy'){
  $u[$n]=$w.FindName($n);if(!$u[$n]){throw "Fehlendes Steuerelement $n"}
 }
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
  'ai-page'='KI-Seite in den Einstellungen ausblenden';'coreai'='CoreAI entfernen, falls Windows dies erlaubt';'office-allusers'='Microsoft 365 Copilot für alle Benutzer entfernen';current='Aktuelles Konto';allusers='Alle Benutzerkonten';'copilot-allusers'='Copilot für alle Benutzer entfernen';download='Von O&O herunterladen und nach Signaturprüfung öffnen';copilot='Copilot im aktuellen Konto entfernen';notepad='KI-Funktionen im Windows-Editor deaktivieren';recall='Windows Recall deaktivieren';fabric='Start des KI-Dienstes abschalten'}
 $u.Group.ItemsSource=@('Alle Bereiche','WinUtil-Vergleich (20)')+@($entries.Category|Sort-Object -Unique)+@('Vorlage · Standard','Vorlage · Minimal','Vorlage · Advanced','Vorlage · AppxDefault')
 $u.Group.SelectedIndex=0
 $s.Buttons={
  $busy=$s.Prompt -or $null -ne $s.Worker
  $selected=$null -ne $s.Entry
  $ready=(!$busy -and $selected -and $s.Ticket -and $s.Ticket.Stamp -and $s.Ticket.Key -ceq $s.Entry.Key -and $s.Ticket.Option -ceq $s.Option)
  $canUndo=& $undoCheck $s.Entry $s.Option
  $u.Navigation.IsHitTestVisible=!$busy
  $u.Search.IsReadOnly=$busy
  $u.Group.IsEnabled=!$busy
  $u.Choices.IsEnabled=!$busy
  $u.Option.IsEnabled=!$busy;$u.ChooseFile.IsEnabled=!$busy
  $u.Preview.IsEnabled=(!$busy -and $selected)
  $u.Apply.IsEnabled=($ready -and $s.Ticket.CanApply)
  $u.Undo.IsEnabled=($ready -and $canUndo -and $s.Ticket.HasBackup -ne $false)
  $u.Undo.Visibility=if($canUndo){'Visible'}else{'Collapsed'}
  $u.Refresh.IsEnabled=$ready;$u.RestartExplorer.IsEnabled=$ready
  $u.Explorer.Visibility=if($s.Entry.Explorer){'Visible'}else{'Collapsed'}
  $u.Busy.Visibility=if($busy){'Visible'}else{'Collapsed'}
  $u.Warning.Text=if(!$selected){''}elseif($s.Entry.Key -eq 'WPFRemoveUltPerf' -and $canUndo){'Export vor dem Zurücksetzen. Bestehende Pläne werden beim Wiederherstellen nicht überschrieben.'}elseif($canUndo -and $ready -and $s.Ticket.HasBackup -eq $false){'Für diese Funktion liegt noch keine Sicherung vor.'}elseif($canUndo){'Rücknahme mit passender TGF-Sicherung möglich.'}elseif($s.Entry.Risk -eq 'Niedrig'){'Die weitere Auswahl erfolgt in Windows.'}else{'Keine automatische Rücknahme für diese Auswahl.'}
 }.GetNewClosure()
 $s.Reset={
  $s.Ticket=$null
  $u.Result.Text=if($s.Entry){'Wähle „Vorschau prüfen“, um die Aktion vor der Ausführung zu kontrollieren.'}else{''}
  $u.Status.Text="Aktives Windows-Konto · $([Security.Principal.WindowsIdentity]::GetCurrent().Name)   ·   Vorschau ohne Änderungen"
  & $s.Buttons
 }.GetNewClosure()
 $s.Select={
  $s.InSelection=$true
  try{
   $s.Entry=$u.Choices.SelectedItem
   $d=$s.Entry;$s.Option=''
   $u.Heading.Text=if($d){$d.Title}else{'Keine Treffer'}
   $u.Info.Text=if($d.Comparison){$d.Description+[Environment]::NewLine+[Environment]::NewLine+'WinUtil · '+$d.Comparison.status+' · '+$d.Comparison.note}elseif($d){$d.Description}else{'Versuche einen anderen Suchbegriff oder wähle alle Bereiche.'}
   $u.Scope.Text=if($d){"$($d.Category)    ·    Risiko $($d.Risk)"}else{''}
   $u.Code.Text=if($d){"WinUtil 26.12.13    /    $($d.Key)"}else{''}
   $options=@(foreach($value in $d.Options){
    if($value){[pscustomobject]@{Id=$value;Label=if($labels.ContainsKey($value)){$labels[$value]}else{$value}}}
   })
   $u.Option.ItemsSource=$options
   $u.Option.Visibility=if($options.Count){'Visible'}else{'Collapsed'}
   $u.OptionLabel.Visibility=$u.Option.Visibility
   $u.ChooseFile.Visibility=if($d.Key -eq 'WPFOOSUbutton'){'Visible'}else{'Collapsed'}
   if($options.Count){$u.Option.SelectedIndex=0;$s.Option=$options[0].Id}
  }finally{$s.InSelection=$false}
  & $s.Reset
 }.GetNewClosure()
 $s.Filter={
  $term=$u.Search.Text.Trim();$filter=[string]$u.Group.SelectedItem
  $result=@(foreach($e in $entries){
   if($filter -ceq 'WinUtil-Vergleich (20)'){if(!$e.Comparison){continue}}
   elseif($filter.StartsWith('Vorlage · ')){if($filter.Substring(10) -notin $e.Presets){continue}}
   elseif($u.Group.SelectedIndex -gt 0 -and $e.Category -ne $filter){continue}
   if($term -and ($e.Title+' '+$e.Key+' '+$e.Description).IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
   $e
  })
  $u.Choices.ItemsSource=$result
  $u.Count.Text="$($result.Count) von $($entries.Count)"
  if($result.Count){$u.Choices.SelectedIndex=0;$u.Choices.ScrollIntoView($u.Choices.SelectedItem)}else{& $s.Select}
  if($filter.StartsWith('Vorlage · ')){$u.Status.Text='Einzelaktionen der Vorlage. Direkt übernehmbare Einträge findest du unter PC-Umzug → Preset prüfen.'}
 }.GetNewClosure()
 $s.Run={
  param($action)
  if($s.Worker -or $s.Prompt -or !$s.Entry){return}
  $item=$s.Entry
  $stamp=''
  if($action -ne 'Preview'){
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
   $question=$item.Title+$choice+[Environment]::NewLine+[Environment]::NewLine+$detail+[Environment]::NewLine+[Environment]::NewLine+$what+'?'
   $s.Prompt=$true
   try{
    & $s.Buttons
    $answer=[Windows.MessageBox]::Show($w,$question,'TGF 5.0 · Auswahl bestätigen','YesNo','Warning','No')
   }finally{$s.Prompt=$false;& $s.Buttons}
   if($answer -ne 'Yes'){
    $u.Status.Text='Abgebrochen. Es wurde keine Aktion gestartet.';return
   }
   if(!$s.Ticket -or $s.Ticket.Stamp -cne $stamp -or $s.Entry.Key -cne $item.Key){$u.Status.Text='Auswahl geändert. Bitte erneut prüfen.';return}
  }
  $s.Ticket=$null;$s.Pending=$action
  try{
   $s.Worker=[PowerShell]::Create()
   $null=$s.Worker.AddScript({
    param($base,$id,$mode,$choice,$token)
    $ErrorActionPreference='Stop'
    . (Join-Path $base 'TweakEngine.ps1') -ReadOnly:($mode -eq 'Preview') 6>$null 3>$null
    . (Join-Path $base 'WinUtilActions.ps1')
    Invoke-TGFWinUtilAction -Key $id -Action $mode -Option $choice -Stamp $token -Confirmed:($mode -ne 'Preview')
   }).AddArgument($core).AddArgument($item.Key).AddArgument($action).AddArgument($s.Option).AddArgument($stamp)
   & $s.Buttons
   $u.Status.Text=if($action -eq 'Preview'){'Die Auswahl wird geprüft …'}else{'Windows bearbeitet die bestätigte Aktion …'}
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
   $r=$out[0];$u.Result.Text=$r.Message;$u.Result.ScrollToHome()
   if($s.Pending -eq 'Preview'){$s.Ticket=$r}
   $u.Status.Text=if(!$r.Success){if($r.Changed){'Nicht abgeschlossen. Mögliche Teiländerung prüfen.'}else{'Aktion nicht verfügbar. Siehe Prüfhinweis.'}}
     elseif($s.Pending -eq 'Preview'){'Vorschau abgeschlossen. Du entscheidest, ob du fortfahren möchtest.'}
     elseif($r.Changed){'Änderung ausgeführt. Vor einem weiteren Schritt erneut prüfen.'}else{'Vorgang beendet. Beachte den Ergebnistext.'}
  }catch{$u.Status.Text='Fehler bei der Ausführung.';$u.Result.Text=$_.Exception.Message}
  finally{$s.Worker.Dispose();$s.Worker=$null;& $s.Buttons}
 }.GetNewClosure())
 $u.Search.Add_TextChanged({& $s.Filter}.GetNewClosure())
 $u.Group.Add_SelectionChanged({& $s.Filter}.GetNewClosure())
 $u.Choices.Add_SelectionChanged({& $s.Select}.GetNewClosure())
 $u.Option.Add_SelectionChanged({if(!$s.InSelection){$s.Option=[string]$u.Option.SelectedItem.Id;& $s.Reset}}.GetNewClosure())
 $u.ChooseFile.Add_Click({
  $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='O&O ShutUp10++ (*.exe)|*.exe'
  if($dialog.ShowDialog($w)){
   $row=[pscustomobject]@{Id=$dialog.FileName;Label=$dialog.FileName}
   $u.Option.ItemsSource=@($u.Option.ItemsSource[0],$row);$u.Option.SelectedIndex=1
  }
 }.GetNewClosure())
 foreach($n in 'Preview','Apply','Undo','Refresh','RestartExplorer'){
  $u[$n].Tag=$n;$u[$n].Add_Click({param($sender,$eventArgs) & $s.Run $sender.Tag}.GetNewClosure())
 }
 $w.Add_Closing({param($sender,$eventArgs)if($s.Worker){$eventArgs.Cancel=$true;$u.Status.Text='Bitte den laufenden Vorgang zuerst abschließen lassen.'}}.GetNewClosure())
 & $s.Filter
 if($ActionKey){
  $pick=$entries|Where-Object Key -ceq $ActionKey
  if(!$pick){throw 'Unbekannte Aktion.'}
  $u.Choices.SelectedItem=$pick;$u.Choices.ScrollIntoView($pick)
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
   $u.Search.Clear();$u.Group.SelectedItem='WinUtil-Vergleich (20)'
   if($u.Choices.Items.Count -ne 20 -or $u.Info.Text -notmatch 'WinUtil ·'){throw 'Vergleichsfilter'}
   $u.Group.SelectedItem='Vorlage · AppxDefault'
   if($u.Choices.Items.Count -ne 18){throw 'AppX-Auswahl'}
   $u.Search.Text='nichts-finden-42'
   if($u.Apply.IsEnabled -or $u.Preview.IsEnabled -or $u.Undo.IsEnabled){throw 'Leere Auswahl'}
   return @{Success=$true}
  }finally{$w.Close()}
 }
 $null=$w.ShowDialog()
}
