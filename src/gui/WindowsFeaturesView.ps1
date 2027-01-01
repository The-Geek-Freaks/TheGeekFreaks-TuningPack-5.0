#Requires -Version 5.1
function ConvertTo-TGFFeatureViewText {
 param([AllowEmptyString()][string]$Text)
 if(-not ('TgfLanguage' -as [type]) -or -not [TgfLanguage]::English){return $Text}
 $exact=[TgfLanguage]::Text($Text)
 if($exact -cne $Text){return $exact}
 $parts=@('Lokale .NET-Quelle ausgewählt. Sie muss zur Windows-Version passen; keine Onlinequelle wird verwendet.','Windows Update ist als .NET-Quelle gewählt; Richtlinien und Netzwerk können den Download blockieren.','Komponenteninhalt fehlt. Eine passende .NET-Quelle kann ausgewählt werden.','Ausstehender Neustart. Keine weitere Änderung.','Aktivierung geplant.','Bereits aktiviert.',' Gilt für den Windows-NFS-Client. Authentifizierung und Benutzerzuordnung bleiben unverändert.',' Anwendungen und Hardware müssen den Windows-Hypervisor unterstützen.',' Verfügbarkeit und weitere erforderliche Komponenten hängen von Windows-Edition und Verwaltungsziel ab.',' Für WSL 2 wird zusätzlich die Plattform für virtuelle Computer benötigt. Status: ','. WSL 1 benötigt diese Plattform nicht zwingend.','Kein Store-Paket für das aktuelle Konto erkannt.','WSL-Store-Paketversion nicht verfügbar.','WSL-Store-Paket für dieses Konto: ','Paketversion nicht verfügbar.','Elternfunktion fehlt oder ist nicht bereit: ','Feature oder Elternfunktion nicht lesbar: ','Diese vor der Aktivierung deaktivierten Komponenten sind inzwischen aktiv. Nur nach Prüfung und gesonderter Bestätigung zurücknehmen: ','Mitaktivierte Komponenten: ','Keine zusätzlich mitaktivierten Komponenten festgestellt.','Aktive fremde Feature-Abhängigkeiten: ','. Sicherung bleibt erhalten.','Fortsetzung fehlgeschlagen; Sicherung bleibt erhalten. ','Vorgang unvollständig. ','Keine Feature-Änderung festgestellt; die eigene Sicherung wurde freigegeben.','Sicherung bleibt erhalten.','Diese Sicherung gehört zu Windows-Aktionen und muss dort fortgesetzt werden.','Diese Sicherung gehört zu Windows-Aktionen und muss dort zurückgenommen werden.')
 foreach($part in $parts){if($Text.Contains($part)){$Text=$Text.Replace($part,[TgfLanguage]::Text($part))}}
 return $Text
}
function Show-TGFWindowsFeatures {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\WindowsFeatures.ps1';. $core
 $xml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Windows-Features" Width="980" Height="700" MinWidth="780" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Optionale Windows-Funktionen" FontSize="25" FontWeight="Bold" Margin="0,4,0,6"/><TextBlock Text="Mehrere Funktionen auswählen. Erst die Vorschau liest Status und Abhängigkeiten." Foreground="#C5C4D8" TextWrapping="Wrap" Margin="0,0,0,14"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="3*"/></Grid.ColumnDefinitions>
<ListBox x:Name="Options" SelectionMode="Extended" DisplayMemberPath="Name" Background="#262530" Foreground="White" BorderBrush="#3B3848"/>
<TextBox x:Name="Output" Grid.Column="1" Background="#262530" Foreground="White" BorderThickness="0" Padding="14" Margin="14,0,0,0" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/></Grid>
<WrapPanel Grid.Row="2" Margin="0,12,0,0"><Button x:Name="OnlineSource" Content=".NET über Windows Update" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Source" Content=".NET-Quelle wählen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Preview" Content="Auswahl prüfen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Apply" Content="Aktivieren" Padding="12,8" Margin="0,0,8,8" IsEnabled="False"/><Button x:Name="Resume" Content="Nach Neustart fortsetzen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Undo" Content="Eigene Änderungen zurücknehmen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Ssh" Content="OpenSSH prüfen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="More" Content="Windows-Optionen öffnen" Padding="12,8" Margin="0,0,8,8"/><Button x:Name="Finish" Content="Sicherung abschließen" Padding="12,8" Margin="0,0,8,8"/></WrapPanel>
<TextBlock x:Name="Status" Grid.Row="3" Foreground="#B9A4FF" TextWrapping="Wrap" Text="Kein automatischer Neustart. Je nach Edition und Hardware können Funktionen fehlen."/>
</Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if('TgfLanguage' -as [type]){[TgfLanguage]::TranslateWindow($w)}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in 'Options','Output','Source','OnlineSource','Preview','Apply','Resume','Undo','Finish','Ssh','More','Status'){$ui[$n]=$w.FindName($n)}
 $translate=${function:ConvertTo-TGFFeatureViewText}
 $ui.Options.ItemsSource=@(Get-TGFFeatureChoices|ForEach-Object {[pscustomobject]@{Id=$_.Id;Name=(& $translate $_.Name)}})
 $state=@{Worker=$null;Handle=$null;Action=$null;Ids=@();PreviewIds=@();Source='';PreviewSource='';ImpactToken=''};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $run={param($action,$ids)
  if($state.Worker){return}
  $state.Action=$action;$state.Ids=$ids;$ui.Apply.IsEnabled=$false
  foreach($n in 'Options','Source','OnlineSource','Preview','Resume','Undo','Finish','Ssh','More'){$ui[$n].IsEnabled=$false}
  $ui.Status.Text=(& $translate 'Windows-Featurestatus wird bearbeitet …')
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript('param($core,$action,$ids,$source,$expectedImpact,$expectedImplicit) $ErrorActionPreference="Stop";. $core;switch($action){Ssh {Get-TGFOpenSSHStatus} Preview {$rows=@(Get-TGFFeaturePreview -Ids $ids -Source $source);$all=@(Get-TGFFeatureImpactSnapshot -Ids $ids);$impact=@($all|Where-Object {$_.Id -notin $ids}|ForEach-Object {[pscustomobject]@{Id=$_.Id;State=$_.Original}});[pscustomobject]@{Rows=$rows;Impact=$impact;ImpactToken=(Get-TGFFeatureImpactToken -Rows $all)}} Apply {if($source -eq "[WindowsUpdate]"){Invoke-TGFFeatureSelection -Ids $ids -UseWindowsUpdate -ExpectedImpact $expectedImpact -Confirmed}else{Invoke-TGFFeatureSelection -Ids $ids -Source $source -ExpectedImpact $expectedImpact -Confirmed}} ResumePreview {$snapshot=Read-TGFFeatureSnapshot;if($snapshot.OwnerKey){throw "Diese Sicherung gehört zu Windows-Aktionen und muss dort fortgesetzt werden."};$all=@(Get-TGFFeatureImpactSnapshot -Ids @($snapshot.Selection));[pscustomobject]@{ResumeRows=$all;ImpactToken=(Get-TGFFeatureImpactToken -Rows $all)}} Resume {$snapshot=Read-TGFFeatureSnapshot;if($snapshot.OwnerKey){throw "Diese Sicherung gehört zu Windows-Aktionen und muss dort fortgesetzt werden."};if($snapshot.Source -eq "[WindowsUpdate]"){Invoke-TGFFeatureSelection -Ids @($snapshot.Selection) -UseWindowsUpdate -Continue -ExpectedImpact $expectedImpact -Confirmed}else{Invoke-TGFFeatureSelection -Ids @($snapshot.Selection) -Source ([string]$snapshot.Source) -Continue -ExpectedImpact $expectedImpact -Confirmed}} UndoPreview {$snapshot=Read-TGFFeatureSnapshot;if($snapshot.OwnerKey){throw "Diese Sicherung gehört zu Windows-Aktionen und muss dort zurückgenommen werden."};$undo=Get-TGFFeatureRecoveryPreview;[pscustomobject]@{ResumeRows=$undo.Rows;ImpactToken=$undo.ImpactToken;UndoInfo=$undo.UndoInfo}} Undo {Undo-TGFFeatureSelection -ExpectedImpact $expectedImpact -Confirmed} UndoImplicit {Undo-TGFFeatureSelection -ApproveImplicit -ExpectedImplicit $expectedImplicit -ExpectedImpact $expectedImpact -Confirmed} Finish {Complete-TGFFeatureRecovery -Confirmed}}').AddArgument($core).AddArgument($action).AddArgument($ids).AddArgument($state.Source).AddArgument($state.ImpactToken).AddArgument($state.ImplicitToken)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose();$state.Worker=$null};foreach($n in 'Options','Source','OnlineSource','Preview','Resume','Undo','Finish','Ssh','More'){$ui[$n].IsEnabled=$true};$ui.Status.Text=& $translate $_.Exception.Message}
 }.GetNewClosure()
 $timer.Add_Tick({
  if(-not $state.Worker -or -not $state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $res=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   if($state.Action -eq 'Ssh'){
    $ui.Output.Text=(($res|ForEach-Object {"$($_.Name) · $((& $translate $_.Status))"}) -join [Environment]::NewLine)+[Environment]::NewLine+[Environment]::NewLine+(& $translate 'Unter Windows-Optionen lassen sich Client und Server getrennt installieren. SSH-Server können eingehende Verbindungen ermöglichen. Zugang und Firewall vor dem Start prüfen.')
    $ui.Status.Text=(& $translate 'Status gelesen. Dienste und Firewall bleiben unverändert.')
   }elseif($state.Action -eq 'UndoPreview'){
    $preview=$res[-1];$state.ImpactToken=$preview.ImpactToken
    $ui.Output.Text=(& $translate 'Aktueller Auswirkungsbereich vor Rücknahme:')+[Environment]::NewLine+(($preview.ResumeRows|ForEach-Object {"$($_.Id) · $($_.Original)"}) -join [Environment]::NewLine)+[Environment]::NewLine+(& $translate $preview.UndoInfo)
    if([Windows.MessageBox]::Show($w,(& $translate 'Die oben gezeigten gesicherten Feature-Änderungen zurücknehmen? Fremde Abhängigkeiten blockieren die Rücknahme.'),(& $translate 'Windows-Features'),'YesNo','Warning','No') -eq 'Yes'){$state.PendingUndo=$true}
    $ui.Status.Text=(& $translate 'Rücknahmevorschau gelesen.')
   }elseif($state.Action -eq 'ResumePreview'){
    $preview=$res[-1];$state.ImpactToken=$preview.ImpactToken
    $ui.Output.Text=(& $translate 'Gesicherte Auswahl und aktueller Auswirkungsbereich:')+[Environment]::NewLine+(($preview.ResumeRows|ForEach-Object {"$($_.Id) · $($_.Original)"}) -join [Environment]::NewLine)
    if([Windows.MessageBox]::Show($w,(& $translate 'Die oben gezeigten Feature-Auswirkungen nach dem Neustart fortsetzen? Die gespeicherte Quelle muss verfügbar sein.'),(& $translate 'Windows-Features'),'YesNo','Question','No') -eq 'Yes'){$state.PendingResume=$true}
    $ui.Status.Text=(& $translate 'Fortsetzungsvorschau gelesen.')
   }elseif($state.Action -eq 'Preview'){
    $preview=$res[-1];$rows=@($preview.Rows);$impact=@($preview.Impact)
    $ui.Output.Text=($rows|ForEach-Object {
     $d=@($_.Dependencies|ForEach-Object {"$($_.Id) $($_.State)"})
     "$((& $translate $_.Name)) · $($_.State) · $((& $translate $_.Message))"+$(if($d.Count){' · '+($d -join ', ')}else{''})
    }) -join [Environment]::NewLine
    if($impact.Count){$ui.Output.Text += [Environment]::NewLine+[Environment]::NewLine+(& $translate 'Mögliche automatisch mitaktivierte Komponenten:')+[Environment]::NewLine+(($impact|ForEach-Object {"$($_.Id) · $($_.State)"}) -join [Environment]::NewLine)}
    $state.PreviewIds=@($state.Ids);$state.PreviewSource=$state.Source;$state.ImpactToken=$preview.ImpactToken
    $ui.Apply.IsEnabled=($rows.Count -eq $state.Ids.Count -and @($rows|Where-Object {-not $_.Ready}).Count -eq 0)
    $ui.Status.Text=(& $translate 'Prüfung abgeschlossen. Aktivieren erfordert eine Bestätigung.')
   }else{
    $item=$res[-1]
    $ui.Output.Text=& $translate $item.Message
    if($item.RestartNeeded){$ui.Output.Text += [Environment]::NewLine+(& $translate 'Windows meldet einen erforderlichen Neustart. TGF startet nicht neu.')}
    if($item.Details){$ui.Output.Text += [Environment]::NewLine+(($item.Details|ForEach-Object {"$($_.Id) · $($_.State)"}) -join [Environment]::NewLine)}
    $ui.Status.Text=if($item.Success){(& $translate 'Vorgang abgeschlossen.')}else{(& $translate 'Vorgang unvollständig.')}
    if($state.Action -eq 'Undo' -and $item.NeedsImplicitApproval){
     if([Windows.MessageBox]::Show($w,(& $translate $item.Message),(& $translate 'Zusätzliche Komponenten zurücknehmen'),'YesNo','Warning','No') -eq 'Yes'){$state.ImplicitToken=$item.ImplicitToken;$state.PendingUndoImplicit=$true}
    }
   }
  }catch{$ui.Status.Text=& $translate $_.Exception.Message}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;foreach($n in 'Options','Source','OnlineSource','Preview','Resume','Undo','Finish','Ssh','More'){$ui[$n].IsEnabled=$true};if($state.PendingResume){$state.PendingResume=$false;& $state.Run 'Resume' @()}elseif($state.PendingUndo){$state.PendingUndo=$false;& $state.Run 'Undo' @()}elseif($state.PendingUndoImplicit){$state.PendingUndoImplicit=$false;& $state.Run 'UndoImplicit' @()}}
 }.GetNewClosure())
 $ui.OnlineSource.Add_Click({$state.Source='[WindowsUpdate]';$state.PreviewIds=@();$ui.Apply.IsEnabled=$false;$ui.Status.Text=(& $translate 'Windows Update als .NET-Quelle gewählt. Auswahl erneut prüfen; die Netzwerkrichtlinien bleiben unverändert.')}.GetNewClosure())
 $ui.Source.Add_Click({
  Add-Type -AssemblyName System.Windows.Forms
  $dialog=[Windows.Forms.FolderBrowserDialog]::new()
  try{$dialog.Description=(& $translate 'Passenden sources\sxs-Ordner vom gleichen Windows-Installationsmedium auswählen');if($dialog.ShowDialog() -eq 'OK'){$state.Source=$dialog.SelectedPath;$state.PreviewIds=@();$ui.Apply.IsEnabled=$false;$ui.Status.Text=(& $translate 'Quelle gewählt. Auswahl erneut prüfen: ')+$state.Source}}
  finally{$dialog.Dispose()}
 }.GetNewClosure())
 $state.Run=$run
 $ui.Ssh.Add_Click({& $run 'Ssh' @()}.GetNewClosure())
 $ui.More.Add_Click({try{Start-Process -FilePath 'ms-settings:optionalfeatures' -ErrorAction Stop}catch{$ui.Status.Text=& $translate $_.Exception.Message}}.GetNewClosure())
 $ui.Options.Add_SelectionChanged({$state.PreviewIds=@();$ui.Apply.IsEnabled=$false}.GetNewClosure())
 $ui.Preview.Add_Click({$ids=@($ui.Options.SelectedItems|ForEach-Object Id);if(-not $ids.Count){$ui.Status.Text=(& $translate 'Funktionen auswählen.');return};& $run 'Preview' $ids}.GetNewClosure())
 $ui.Apply.Add_Click({
  $ids=@($ui.Options.SelectedItems|ForEach-Object Id)
  if(($ids -join ',') -cne ($state.PreviewIds -join ',') -or $state.Source -cne $state.PreviewSource){return}
  $summary=($ui.Options.SelectedItems|ForEach-Object Name) -join ', '
  if([Windows.MessageBox]::Show($w,((& $translate 'Folgende Windows-Funktionen aktivieren? {0}. Mögliche automatisch mitaktivierte Komponenten stehen in der Vorschau. Eine Sicherung wird erstellt. Windows kann einen Neustart benötigen.') -f $summary),(& $translate 'Windows-Features'),'YesNo','Warning','No') -ne 'Yes'){return}
  & $run 'Apply' $ids
 }.GetNewClosure())
 $ui.Resume.Add_Click({& $run 'ResumePreview' @()}.GetNewClosure())
 $ui.Undo.Add_Click({& $run 'UndoPreview' @()}.GetNewClosure())
 $ui.Finish.Add_Click({
  if([Windows.MessageBox]::Show($w,(& $translate 'Die Sicherung abschließen, nachdem alle ursprünglichen Zustände wiederhergestellt sind?'),(& $translate 'Windows-Features'),'YesNo','Question','No') -ne 'Yes'){return}
  & $run 'Finish' @()
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs)  if($state.Worker){$eventArgs.Cancel=$true;$ui.Status.Text=(& $translate 'Bitte den Windows-Vorgang abschließen lassen.')}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop()}.GetNewClosure())
 if($SelfTest){try{
  $valid=($ui.Options.Items.Count -eq 16 -and -not $ui.Apply.IsEnabled)
  if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){$sample=@($ui.Options.Items|Where-Object Id -eq 'VirtualMachinePlatform')[0];$valid=$valid -and $sample.Name -ceq 'Virtual Machine Platform' -and (& $translate 'Aktivierung geplant.') -ceq 'Enablement planned.'}
  $click=[Windows.Controls.Button]::ClickEvent
  $ui.OnlineSource.RaiseEvent([Windows.RoutedEventArgs]::new($click))
  $valid=$valid -and $state.Source -ceq '[WindowsUpdate]' -and !$state.Worker
  $ui.Preview.RaiseEvent([Windows.RoutedEventArgs]::new($click))
  $valid=$valid -and !$state.Worker -and !$ui.Apply.IsEnabled -and $ui.Status.Text -ceq (& $translate 'Funktionen auswählen.')
  return @{Success=$valid}
 }finally{$w.Close()}}
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
