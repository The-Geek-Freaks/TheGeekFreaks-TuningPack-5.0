#Requires -Version 5.1
function Format-TGFProcessBoostError {
 param([string]$Message,[bool]$English)
 if($English){return $Message}
 switch -Regex ($Message) {
  'without administrator elevation' {return 'TGF ohne Administratorrechte starten.'}
  'Elevated applications' {return 'Apps mit Administratorrechten sind ausgeschlossen.'}
  'Different account' {return 'Die App gehört zu einem anderen Benutzerkonto.'}
  'normal-priority' {return 'Nur Apps mit normaler Prioritätsklasse werden unterstützt.'}
  'Process exited' {return 'Die App wurde beendet.'}
  'changed since preview' {return 'Der Zustand hat sich seit der Vorschau geändert.'}
  'no longer eligible|not an eligible|not an allowed|identity changed' {return 'Die App ist nicht mehr für diese Aktion geeignet.'}
  'Critical process' {return 'Kritischer Prozess oder Schutzprüfung nicht verfügbar.'}
  'Readback failed' {return 'Rücklesen fehlgeschlagen; die Sitzung bleibt zur Wiederherstellung erhalten.'}
  'Restore readback failed' {return 'Wiederherstellung nicht bestätigt; die Sitzung bleibt erhalten.'}
  default {return 'Aktion fehlgeschlagen: '+$Message}
 }
}
function Show-TGFProcessBoost {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\ProcessBoost.ps1')
 $en=$false;try{$en=[bool][TgfLanguage]::English}catch{}
 $w=[Windows.Window]::new();$w.Title=if($en){'TGF · Temporary process boost'}else{'TGF · Temporärer Prozess-Boost'};$w.Width=700;$w.Height=490;$w.MinWidth=600;$w.MinHeight=400;$w.Background='#131218';$w.Foreground='White';$w.WindowStartupLocation='CenterScreen';if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
 $root=[Windows.Controls.DockPanel]::new();$root.Margin='20';$w.Content=$root
 $info=[Windows.Controls.TextBlock]::new();$info.TextWrapping='Wrap';$info.Margin='0,0,0,12';$info.Text=if($en){'Select a visible ordinary app, preview and confirm. Enables or disables Windows dynamic thread priority boosts until you undo, close normally or exit the target app. The priority class stays the same. If TGF crashes, restart the target app to reset it.'}else{'Sichtbare normale App auswählen, prüfen und bestätigen. Windows kann einzelne Threads vorübergehend bevorzugen. Die Prioritätsklasse bleibt gleich. Rücknahme und normales Schließen stellen den alten Wert wieder her. Nach einem Absturz von TGF die Ziel-App neu starten.'};[Windows.Controls.DockPanel]::SetDock($info,'Top');[void]$root.Children.Add($info)
 $choice=[Windows.Controls.ComboBox]::new();$choice.DisplayMemberPath='Label';$choice.Margin='0,0,0,10';$choice.ItemsSource=@([pscustomobject]@{Enabled=$true;Label=if($en){'Enable dynamic boost'}else{'Dynamischen Boost aktivieren'}},[pscustomobject]@{Enabled=$false;Label=if($en){'Disable dynamic boost'}else{'Dynamischen Boost deaktivieren'}});$choice.SelectedIndex=1;[Windows.Controls.DockPanel]::SetDock($choice,'Top');[void]$root.Children.Add($choice)
 $buttons=[Windows.Controls.WrapPanel]::new();$buttons.Margin='0,10,0,0';[Windows.Controls.DockPanel]::SetDock($buttons,'Bottom');[void]$root.Children.Add($buttons)
 $status=[Windows.Controls.TextBlock]::new();$status.TextWrapping='Wrap';$status.Margin='0,10,0,0';[Windows.Controls.DockPanel]::SetDock($status,'Bottom');[void]$root.Children.Add($status)
 $list=[Windows.Controls.ListBox]::new();$list.DisplayMemberPath='Label';[void]$root.Children.Add($list)
 $b=@{};foreach($e in @(@('Refresh','Refresh','Aktualisieren'),@('Preview','Preview','Vorschau'),@('Apply','Apply choice','Auswahl anwenden'),@('Undo','Restore','Zurücknehmen'))){$x=[Windows.Controls.Button]::new();$x.Content=if($en){$e[1]}else{$e[2]};$x.Padding='12,7';$x.Margin='0,0,8,7';[void]$buttons.Children.Add($x);$b[$e[0]]=$x};$b.Apply.IsEnabled=$false;$b.Undo.IsEnabled=$false
 $state=@{Session=$null;Busy=$false}
 $refresh={if($state.Session -and $state.Session.Applied){return};if($state.Session){try{Close-TGFProcessBoostSession $state.Session|Out-Null;$state.Session=$null}catch{$status.Text=Format-TGFProcessBoostError $_.Exception.Message $en;return}};$b.Apply.IsEnabled=$false;$list.ItemsSource=@(Get-TGFProcessBoostCandidates)
  $b.Preview.IsEnabled=$list.Items.Count -gt 0
  if(!$list.Items.Count){$status.Text=if($en){'No eligible window found. Open an app such as Notepad without administrator rights, then refresh.'}else{'Kein passendes Fenster gefunden. Öffne zum Beispiel Editor ohne Administratorrechte und wähle Aktualisieren.'}}else{$status.Text=''}
 }.GetNewClosure()
 $b.Refresh.Add_Click({& $refresh}.GetNewClosure())
 $list.Add_SelectionChanged({if($state.Session -and !$state.Session.Applied){try{Close-TGFProcessBoostSession $state.Session|Out-Null;$state.Session=$null}catch{$status.Text=Format-TGFProcessBoostError $_.Exception.Message $en}};$b.Apply.IsEnabled=$false}.GetNewClosure())
 $choice.Add_SelectionChanged({if($state.Session -and !$state.Session.Applied){try{Close-TGFProcessBoostSession $state.Session|Out-Null;$state.Session=$null}catch{$status.Text=Format-TGFProcessBoostError $_.Exception.Message $en}};$b.Apply.IsEnabled=$false}.GetNewClosure())
 $b.Preview.Add_Click({if($state.Busy -or !$list.SelectedItem -or ($state.Session -and $state.Session.Applied)){return};$state.Busy=$true;try{if($state.Session){Close-TGFProcessBoostSession $state.Session|Out-Null};$state.Session=New-TGFProcessBoostPreview -Id ([int]$list.SelectedItem.Id) -Enabled ([bool]$choice.SelectedItem.Enabled);$s=$state.Session;$label={param($on) if($on){if($en){'On'}else{'Ein'}}elseif($en){'Off'}else{'Aus'}}
  $status.Text=$list.SelectedItem.Label+'   ·   '+(& $label $s.Before)+' → '+(& $label $s.After)
  if($s.Before -eq $s.After){$status.Text+=if($en){' · Already set'}else{' · Bereits aktiv'}};$b.Apply.IsEnabled=($s.Before -ne $s.After)}catch{$state.Session=$null;$b.Apply.IsEnabled=$false;$status.Text=Format-TGFProcessBoostError $_.Exception.Message $en}finally{$state.Busy=$false}}.GetNewClosure())
 $b.Apply.Add_Click({if($state.Busy -or !$state.Session){return};$q=$list.SelectedItem.Label+[Environment]::NewLine+$choice.SelectedItem.Label+'?';if([Windows.MessageBox]::Show($w,$q,$w.Title,'YesNo','Question','No') -ne 'Yes'){return};$state.Busy=$true;try{$null=Invoke-TGFProcessBoostApply $state.Session -Confirmed;$status.Text=if($en){'Boost setting applied and verified. Restore or close to undo.'}else{'Boost-Einstellung angewendet und geprüft. Zurücknehmen oder Fenster schließen für die Wiederherstellung.'}}catch{$status.Text=Format-TGFProcessBoostError $_.Exception.Message $en}finally{$b.Apply.IsEnabled=$false;$b.Undo.IsEnabled=[bool]$state.Session.Applied;$list.IsEnabled=!$state.Session.Applied;$choice.IsEnabled=!$state.Session.Applied;$b.Refresh.IsEnabled=!$state.Session.Applied;$b.Preview.IsEnabled=!$state.Session.Applied;$state.Busy=$false}}.GetNewClosure())
 $b.Undo.Add_Click({if($state.Busy -or !$state.Session){return};$state.Busy=$true;try{$null=Close-TGFProcessBoostSession $state.Session;$state.Session=$null;$status.Text=if($en){'Original state restored, or the application has exited.'}else{'Ursprünglicher Zustand wiederhergestellt oder die App wurde beendet.'};$b.Undo.IsEnabled=$false;$list.IsEnabled=$true;$choice.IsEnabled=$true;$b.Refresh.IsEnabled=$true;$b.Preview.IsEnabled=$true}catch{$status.Text=Format-TGFProcessBoostError $_.Exception.Message $en}finally{$state.Busy=$false}}.GetNewClosure())
 $w.Add_Closing({param($sender,$event) if($state.Session){try{Close-TGFProcessBoostSession $state.Session|Out-Null;$state.Session=$null}catch{$event.Cancel=$true;$status.Text=if($en){'Restore failed; the window remains open: '+$_.Exception.Message}else{'Wiederherstellung fehlgeschlagen; das Fenster bleibt offen: '+(Format-TGFProcessBoostError $_.Exception.Message $false)}}}}.GetNewClosure())
 if($SelfTest){try{return @{Success=(!$b.Apply.IsEnabled -and !$b.Undo.IsEnabled -and $null -ne $list -and $choice.Items.Count -eq 2 -and $choice.SelectedIndex -eq 1)}}finally{$w.Close()}}
 & $refresh
 $null=if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()}
}
