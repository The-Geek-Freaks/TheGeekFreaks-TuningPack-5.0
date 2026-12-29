#Requires -Version 5.1
function Get-TGFGuideToolLaunch {
    param([Parameter(Mandatory)][ValidateSet('Network','DNS')][string]$Tool,[Parameter(Mandatory)][string]$Launcher)
    if(-not [IO.Path]::IsPathRooted($Launcher) -or [IO.Path]::GetFileName($Launcher) -ine 'TGF5.exe'){throw 'Ungültiger TGF-Programmstart.'}
    return @{FilePath=$Launcher;ArgumentList=@('-Tool',$Tool);WindowStyle='Hidden';ErrorAction='Stop'}
}

function Show-TGFGuidedSetup {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
    $src=Split-Path -Parent $PSScriptRoot
    $core=Join-Path $src 'core'
    $root=Split-Path -Parent $src
    $exe=Join-Path $root 'TGF5.exe'
    $logic=Join-Path $core 'GuidedSetup.ps1'
    . $logic
    $profiles=@(Get-TGFGuideChoices)
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'GuidedSetup.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
    $area=[Windows.SystemParameters]::WorkArea
    $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
    $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
    $u=@{}
    foreach($n in 'TitleText','Intro','Step','Progress','Pages','Start','Stable','Unsure','History','NetworkStart','NetworkHelp','ProblemNetwork','OpenNetwork','OpenDns','Goals','GoalList','GoalFilter','GoalTip','Problem','Stability','Monitor','Choose','Changes','All','None','Review','Summary','Confirm','Finish','Outcome','Again','Revert','HistoryPage','Batches','Back','Save','Next','Cancel','Status','Footer','Detail','Busy'){
        $u[$n]=$w.FindName($n)
        if(!$u[$n]){throw "Fehlendes Element $n"}
    }
    $s=@{Page='';Preview=$null;Rows=@();Checks=@();History=@();Worker=$null;Handle=$null;Process=$null;Mode='';Finished=$false;Profile=$null;Session='';IdList=@();Ready=$false;NetworkReturn='Start';TestLaunches=@()}
    $groups=@(
        @('EasyEveryday','EasyPrivacy','EasyLaptop'),
        @('EasyGaming','EasyClips','EasyCalls'),
        @('EasyFiles','EasyClicks','EasyResume'),
        @('EasyPresent','EasyDesk','EasyMultiDisplay')
    )
    $timer=[Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[timespan]::FromMilliseconds(160)
    $s.SetBusy={
        param([bool]$value,[string]$message='')
        $u.Pages.IsEnabled=!$value
        $u.Footer.IsEnabled=!$value
        $u.Busy.Visibility=if($value){'Visible'}else{'Collapsed'}
        $u.Status.Text=$message
    }.GetNewClosure()
    $s.Refresh={
        if($s.Page -eq 'Choose'){
            $selected=@($s.Checks|Where-Object {$_.IsChecked -and $_.IsEnabled})
            $s.Rows=@($selected|ForEach-Object {$_.Tag})
            $u.Next.IsEnabled=$selected.Count -gt 0
            $u.Save.IsEnabled=$selected.Count -gt 0
            $u.Next.Content=if($s.Session){'Rücknahme prüfen →'}else{'Auswahl prüfen →'}
            $u.Status.Text=if($s.Checks.Count -eq 0){'Für dein System gibt es hier nichts zu ändern.'}
                           elseif(!@($s.Checks|Where-Object IsEnabled).Count){'Kein offener Schritt. Die Gründe stehen bei den Einstellungen.'}
                           elseif(!$selected.Count){'Wähle mindestens eine Einstellung oder gehe zurück.'}
                           else{"$($selected.Count) von $($s.Checks.Count) ausgewählt. Noch nichts geändert."}
        }elseif($s.Page -eq 'Review'){
            $u.Next.IsEnabled=($u.Confirm.IsChecked -eq $true -and $s.Rows.Count -gt 0)
        }elseif($s.Page -eq 'Goals'){
            $u.Next.IsEnabled=$null -ne $u.GoalList.SelectedItem
            $u.GoalTip.Text=if($u.GoalList.SelectedItem){$u.GoalList.SelectedItem.descriptionDE}else{'Wähle das Ziel, das am besten zu dir passt.'}
        }elseif($s.Page -eq 'HistoryPage'){$u.Next.IsEnabled=$null -ne $u.Batches.SelectedItem}
    }.GetNewClosure()
    $s.CheckedHandler={& $s.Refresh}.GetNewClosure()
    $s.Show={
        param([string]$page)
        $s.Page=$page
        foreach($k in 'Start','Goals','Problem','NetworkHelp','Choose','Review','Finish','HistoryPage'){$u[$k].Visibility=if($page -eq $k){'Visible'}else{'Collapsed'}}
        $u.Status.Text=''
        $u.Next.Visibility=if($page -in 'Goals','Choose','Review','HistoryPage'){'Visible'}else{'Collapsed'}
        $u.Back.Visibility=if($page -in 'Start','Finish'){'Collapsed'}else{'Visible'}
        $u.Save.Visibility=if($page -in 'Choose','Review' -and !$s.Session){'Visible'}else{'Collapsed'}
        $u.Cancel.Content=if($page -eq 'Finish'){'Fertig'}else{'Schließen'}
        $u.Next.Content='Weiter →';$u.Next.IsEnabled=$true
        $num=1
        switch($page){
            'Start' {
                $s.Session='';$s.Profile=$null;$s.Rows=@();$s.Preview=$null;$s.Checks=@()
                $u.TitleText.Text='Wie läuft dein PC gerade?'
                $u.Intro.Text='Wähle dein Ziel. Vor Änderungen siehst du die Auswahl und bestätigst sie gesondert.'
                $u.Status.Text='Keine Spiele, Lasttests oder Installationen starten automatisch.'
            }
            'Goals' {
                $num=2;$s.Session='';$u.TitleText.Text='Was möchtest du verbessern?'
                $u.Intro.Text='Wähle ein Ziel oder einen Bereich. Danach prüft TGF die verfügbaren Schritte und zeigt sie dir einzeln.'
                $u.Next.Content='PC prüfen →'
            }
            'Problem' {
                $num=2;$u.TitleText.Text='Erst die Ursache eingrenzen'
                $u.Intro.Text='Bei Abstürzen, Bluescreens oder Unsicherheit bleibt der Assistent im Lesemodus.'
                $u.Status.Text='Dieser Weg setzt keine Einstellungen. Du kannst jederzeit zurück.'
            }
            'NetworkHelp' {
                $num=2;$u.TitleText.Text='Internet und DNS prüfen'
                $u.Intro.Text='Wähle die passende Diagnose. Ein Test startet erst nach deiner Auswahl im jeweiligen Werkzeug.'
                $u.Status.Text='Bei instabilem PC vorerst ohne Durchsatz- und Belastungstest arbeiten.'
            }
            'HistoryPage' {
                $num=2;$u.TitleText.Text='Was möchtest du zurücknehmen?'
                $u.Intro.Text='Wähle einen früheren Durchgang. Danach prüft TGF die Sicherungen und zeigt die verfügbaren Rücknahmen einzeln.'
                $u.Next.Content='Sicherung prüfen →'
                if(!$s.History.Count){$u.Status.Text='Es gibt derzeit keine aktiven Änderungen aus dem Assistenten.'}
            }
            'Choose' {
                $num=3;$u.TitleText.Text=if($s.Session){'Zurücknehmen · '+$s.Preview.Name}else{$s.Preview.Name}
                $u.Intro.Text=if($s.Session){'Angehakte Schritte werden auf ihren gesicherten Zustand zurückgesetzt.'}else{'Prüfe die Beschreibungen. Entferne den Haken bei allem, was du behalten möchtest. Ausgegraute Punkte bleiben unverändert.'}
                $u.Changes.Children.Clear();$s.Checks=@()
                foreach($r in $s.Preview.Rows){
                    $card=[Windows.Controls.Border]::new();$card.Background='#1C2232';$card.CornerRadius='10';$card.Padding='15,12';$card.Margin='0,0,9,9'
                    $panel=[Windows.Controls.StackPanel]::new()
                    $box=[Windows.Controls.CheckBox]::new();$box.Content=$r.Title;$box.FontWeight='SemiBold';$box.FontSize=15;$box.Foreground='#FAFAFF'
                    $box.Tag=$r;$box.IsEnabled=$r.Ready;$box.IsChecked=$r.Ready
                    [Windows.Automation.AutomationProperties]::SetAutomationId($box,('Choose-'+$r.Id))
                    $box.Add_Checked($s.CheckedHandler);$box.Add_Unchecked($s.CheckedHandler)
                    $s.Checks+=@($box)
                    [void]$panel.Children.Add($box)
                    $hint=[Windows.Controls.TextBlock]::new();$hint.TextWrapping='Wrap';$hint.Margin='18,5,0,0';$hint.FontSize=13
                    $hint.Text=if(!$r.Ready){$r.Why+' · '+$r.Hint}elseif($s.Session){'Gesicherten Wert wiederherstellen. Bisherige Änderung · '+$r.Hint}else{$r.Hint}
                    $hint.Foreground=if($r.Ready){'#CAD4E5'}else{'#FFD594'}
                    [void]$panel.Children.Add($hint)
                    $card.Child=$panel;[void]$u.Changes.Children.Add($card)
                }
                $u.Changes.Parent.ScrollToHome()
            }
            'Review' {
                $num=4;$u.TitleText.Text='Passt deine Auswahl?'
                $u.Intro.Text=if($s.Session){'Die folgenden Einstellungen werden aus der Sicherung wiederhergestellt.'}else{'TGF sichert die ausgewählten Benutzerwerte vor dem Ändern. Die Sicherung gilt für dieses Windows-Konto und ist kein vollständiges Backup.'}
                $u.Summary.Text=($s.Rows|ForEach-Object {'✓   '+$_.Title}) -join [Environment]::NewLine
                $u.Detail.Text=($s.Rows|ForEach-Object {if($s.Session){$_.Id+' · Sicherung dieses Durchgangs'}else{$_.Id+' · '+$_.Detail}}) -join [Environment]::NewLine
                $u.Confirm.IsChecked=$false
                $u.Confirm.Content=if($s.Session){'Ja, ich möchte diese Schritte zurücknehmen.'}else{'Ja, ich möchte genau diese Einstellungen ändern.'}
                $u.Next.Content=if($s.Session){'Jetzt zurücknehmen'}else{'Jetzt anwenden'}
                $u.Status.Text='Windows kann nach Administratorrechten fragen. Verwende dasselbe Windows-Konto.'
            }
            'Finish' {
                $num=5;$u.TitleText.Text=if($s.Finished){if($s.Session){'Zurückgenommen'}else{'Deine Auswahl ist eingestellt'}}else{'Vorgang angehalten'}
                $u.Intro.Text=$s.Result
                $u.Outcome.Text=($s.Rows|ForEach-Object {$_.Title}) -join [Environment]::NewLine
                $u.Revert.Visibility=if($s.Finished -and !$s.Session){'Visible'}else{'Collapsed'}
                $u.Status.Text=if($s.Finished){'Einige Änderungen werden erst nach dem erneuten Anmelden sichtbar. TGF startet den PC nicht neu.'}else{'Prüfe bei Bedarf im Tweak-Katalog den Bereich Rücknahme.'}
            }
        }
        $u.Step.Text=if($page -eq 'Problem'){'NUR PRÜFEN'}else{"SCHRITT $num VON 5"}
        $u.Progress.Value=$num
        & $s.Refresh
    }.GetNewClosure()
    $s.Run={
        param($mode)
        if($s.Worker -or $s.Process){return}
        $s.Mode=$mode
        & $s.SetBusy $true $(if($mode -eq 'History'){'Lese das lokale Änderungsprotokoll …'}else{'Prüfe Windows-Version, aktuelle Einstellungen und Sicherungen …'})
        try{
            $s.Worker=[PowerShell]::Create()
            $null=$s.Worker.AddScript({
                param($core,$mode,$profile,$session)
                $ErrorActionPreference='Stop'
                . (Join-Path $core 'TweakEngine.ps1') -ReadOnly
                . (Join-Path $core 'GuidedSetup.ps1')
                if($mode -eq 'History'){
                    . (Join-Path $core 'Stability.ps1')
                    $presets=@(Get-TGFGuideChoices)
                    $batches=@(foreach($b in Get-TGFGuideHistory $script:Config.JournalPath){
                        $preset=$presets|Where-Object id -ceq $b.Profile|Select-Object -First 1
                        if($preset){
                            $stamp=ConvertTo-TGFJournalTime $b.Timestamp
                            $time=if($stamp){$stamp.LocalDateTime.ToString('dd.MM.yyyy HH:mm:ss')}else{'Datum unbekannt'}
                            [pscustomobject]@{Profile=$b.Profile;Session=$b.Session;Label="$($preset.nameDE)   ·   $($b.Ids.Count) aktiv   ·   $time"}
                        }
                    })
                    return @{Batches=$batches}
                }
                . (Join-Path $core 'SetupPlan.ps1')
                Get-TGFGuidePreview -Profile $profile -UndoSession $session
            }).AddArgument($core).AddArgument($mode).AddArgument($s.Profile).AddArgument($s.Session)
            $s.Handle=$s.Worker.BeginInvoke();$timer.Start()
        }catch{
            if($s.Worker){$s.Worker.Dispose();$s.Worker=$null}
            & $s.SetBusy $false "Prüfung konnte nicht starten. $($_.Exception.Message)"
        }
    }.GetNewClosure()
    $s.Commit={
        if($s.Worker -or $s.Process -or $s.Page -ne 'Review' -or !$u.Confirm.IsChecked -or !$s.Rows.Count){return}
        try{
            . $logic
            $p=$s.Preview
            $digest=Get-TGFGuideDigest $p.Profile $p.Sid $p.UndoSession $s.Rows
            $ids=$s.Rows.Id -join ','
            $opts=@{FilePath=$exe;ArgumentList="-GuideCommit $($p.Profile) $ids $($p.Sid) $digest";WorkingDirectory=$root;WindowStyle='Hidden';PassThru=$true;ErrorAction='Stop'}
            if($p.UndoSession){$opts.ArgumentList+=' '+$p.UndoSession}
            if(!([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){$opts.Verb='RunAs'}
            & $s.SetBusy $true 'Sicherung und Einstellungen werden erneut geprüft. Bitte warte auf das Ergebnis.'
            $s.Process=Start-Process @opts
            if(!$s.Process){throw 'Kein Prozess gestartet.'}
            $null=$s.Process.Handle
            $timer.Start()
        }catch{
            if($s.Process){$s.Process.Dispose();$s.Process=$null}
            $u.Confirm.IsChecked=$false
            & $s.SetBusy $false "Abgebrochen oder nicht gestartet. $($_.Exception.Message)"
        }
    }.GetNewClosure()
    $timer.Add_Tick({
        if($s.Process){
            if(!$s.Process.HasExited){return}
            $timer.Stop();$code=$s.Process.ExitCode;$s.Process.Dispose();$s.Process=$null
            & $s.SetBusy $false
            $s.Finished=($null -ne $code -and $code -eq 0)
            $s.Result=switch($code){
                0 {if($s.Session){'Die gesicherten Werte wurden wiederhergestellt und geprüft.'}else{'TGF hat die Werte nach dem Schreiben geprüft. Du kannst sie jetzt oder beim nächsten Start zurücknehmen.'}}
                5 {'Die Änderung ist fehlgeschlagen. Für die Auswahl ist keine offene Sicherung übrig.'}
                6 {'Ein Teil der Auswahl konnte nicht sicher zurückgesetzt werden. Öffne den Tweak-Katalog und prüfe die Rücknahme.'}
                7 {'Das Windows-Konto hat gewechselt oder die Rechte fehlen. Bitte im ursprünglichen Konto neu prüfen.'}
                default {'Die Prüfung oder Anwendung konnte nicht abgeschlossen werden. Bitte prüfe die Auswahl erneut.'}
            }
            & $s.Show 'Finish'
            return
        }
        if(!$s.Worker -or !$s.Handle.IsCompleted){return}
        $timer.Stop()
        try{
            $out=@($s.Worker.EndInvoke($s.Handle))
            if($s.Worker.HadErrors){throw $s.Worker.Streams.Error[0]}
            $res=$out[-1]
            & $s.SetBusy $false
            if($s.Mode -eq 'History'){
                $s.History=@($res.Batches);$u.Batches.ItemsSource=$s.History
                if($s.History.Count){$u.Batches.SelectedIndex=0}
                & $s.Show 'HistoryPage'
            }else{
                if(!$res.Rows.Count){throw 'Keine Einstellungen zum Prüfen gefunden.'}
                $s.Preview=$res;& $s.Show 'Choose'
            }
        }catch{& $s.SetBusy $false "Prüfung nicht möglich. $($_.Exception.Message)"}
        finally{$s.Worker.Dispose();$s.Worker=$null;$s.Handle=$null}
    }.GetNewClosure())
    $u.Stable.Add_Click({& $s.Show 'Goals'}.GetNewClosure())
    $u.NetworkStart.Add_Click({$s.NetworkReturn='Start';& $s.Show 'NetworkHelp'}.GetNewClosure())
    $u.ProblemNetwork.Add_Click({$s.NetworkReturn='Problem';& $s.Show 'NetworkHelp'}.GetNewClosure())
    $openTool={
        param([ValidateSet('Network','DNS')][string]$id)
        try {
            $launch=Get-TGFGuideToolLaunch -Tool $id -Launcher $exe
            if($SelfTest){$s.TestLaunches+=@($launch)}else{Start-Process @launch}
            $u.Status.Text=if($id -eq 'DNS'){'DNS-Benchmark geöffnet. Die Messung beginnt erst nach deinem Start.'}else{'Netzwerklabor geöffnet. Wähle bei Bedarf eine Ruhe-Messung.'}
        }catch{$u.Status.Text="Werkzeug konnte nicht geöffnet werden: $($_.Exception.Message)"}
    }.GetNewClosure()
    $u.OpenNetwork.Add_Click({& $openTool 'Network'}.GetNewClosure())
    $u.OpenDns.Add_Click({& $openTool 'DNS'}.GetNewClosure())
    $u.Unsure.Add_Click({& $s.Show 'Problem'}.GetNewClosure())
    $u.History.Add_Click({& $s.Run 'History'}.GetNewClosure())
    $u.Again.Add_Click({& $s.Show 'Start'}.GetNewClosure())
    $u.Revert.Add_Click({& $s.Run 'History'}.GetNewClosure())
    $u.Monitor.Add_Click({try{Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\perfmon.exe') -ArgumentList '/rel' -ErrorAction Stop}catch{$u.Status.Text=$_.Exception.Message}}.GetNewClosure())
    $u.Stability.Add_Click({try{Start-Process -FilePath $exe -ArgumentList '-Tool Stability' -WindowStyle Hidden -ErrorAction Stop}catch{$u.Status.Text=$_.Exception.Message}}.GetNewClosure())
    $u.Back.Add_Click({
        switch($s.Page){
            'Goals' {& $s.Show 'Start'}
            'Problem' {& $s.Show 'Start'}
            'NetworkHelp' {& $s.Show $s.NetworkReturn}
            'HistoryPage' {& $s.Show 'Start'}
            'Choose' {if($s.Session){& $s.Show 'HistoryPage'}else{& $s.Show 'Goals'}}
            'Review' {
                $keep=@($s.Rows.Id);& $s.Show 'Choose'
                foreach($box in $s.Checks){$box.IsChecked=$box.IsEnabled -and $box.Tag.Id -in $keep}
            }
        }
    }.GetNewClosure())
    $u.Next.Add_Click({
        switch($s.Page){
            'Goals' {if($u.GoalList.SelectedItem){$s.Profile=$u.GoalList.SelectedItem.id;$s.Session='';& $s.Run 'Preview'}}
            'HistoryPage' {if($u.Batches.SelectedItem){$s.Profile=$u.Batches.SelectedItem.Profile;$s.Session=$u.Batches.SelectedItem.Session;& $s.Run 'Preview'}}
            'Choose' {if($s.Rows.Count){& $s.Show 'Review'}}
            'Review' {& $s.Commit}
        }
    }.GetNewClosure())
    $u.All.Add_Click({foreach($box in $s.Checks){if($box.IsEnabled){$box.IsChecked=$true}}}.GetNewClosure())
    $u.None.Add_Click({foreach($box in $s.Checks){$box.IsChecked=$false}}.GetNewClosure())
    $u.GoalFilter.Add_SelectionChanged({
        $i=$u.GoalFilter.SelectedIndex
        $u.GoalList.ItemsSource=if($i -le 0){$profiles}else{@($profiles|Where-Object {$_.id -in $groups[$i-1]})}
        & $s.Refresh
    }.GetNewClosure())
    $u.GoalList.Add_SelectionChanged({& $s.Refresh}.GetNewClosure())
    $u.Batches.Add_SelectionChanged({& $s.Refresh}.GetNewClosure())
    $u.Confirm.Add_Checked({& $s.Refresh}.GetNewClosure());$u.Confirm.Add_Unchecked({& $s.Refresh}.GetNewClosure())
    $u.Save.Add_Click({
        if(!$s.Rows.Count -or $s.Session){return}
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='TGF-Setupplan (*.json)|*.json';$d.FileName=$s.Profile+'.json'
        if($d.ShowDialog($w)){
            try{
                $plan=[ordered]@{format='tgf-setup-v1';name=$s.Preview.Name;packages=@();tweaks=@($s.Rows|ForEach-Object Id);features=@();removeApps=@();updates=$null}
                [IO.File]::WriteAllText($d.FileName,($plan|ConvertTo-Json -Depth 4),[Text.UTF8Encoding]::new($false))
                $u.Status.Text='Plan gespeichert. Kein weiterer Schritt erforderlich.'
            }catch{$u.Status.Text=$_.Exception.Message}
        }
    }.GetNewClosure())
    $u.Cancel.Add_Click({$w.Close()}.GetNewClosure())
    $w.Add_Closing({param($sender,$eventArgs)if($s.Process){$eventArgs.Cancel=$true;$u.Status.Text='Bitte warte, bis TGF den laufenden Schritt geprüft hat.'}}.GetNewClosure())
    $w.Add_Closed({$timer.Stop();if($s.Worker){$s.Worker.Stop();$s.Worker.Dispose()}}.GetNewClosure())
    $u.GoalList.ItemsSource=$profiles
    & $s.Show 'Start'
    if($SelfTest){
        try{
            $click=[Windows.Controls.Button]::ClickEvent
            $u.Unsure.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Problem' -or $u.Next.Visibility -ne 'Collapsed'){throw 'Diagnoseweg fehlerhaft'}
            $u.ProblemNetwork.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'NetworkHelp' -or $u.Next.Visibility -ne 'Collapsed'){throw 'Netzwerk-Prüfweg fehlerhaft'}
            $u.OpenNetwork.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            $u.OpenDns.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.TestLaunches.Count -ne 2 -or ($s.TestLaunches[0].ArgumentList -join ' ') -ne '-Tool Network' -or ($s.TestLaunches[1].ArgumentList -join ' ') -ne '-Tool DNS'){throw 'Diagnoseaufruf fehlerhaft'}
            $u.Back.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Problem'){throw 'Rückweg zum Prüfweg fehlerhaft'}
            $u.Back.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            $u.NetworkStart.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'NetworkHelp'){throw 'Netzwerkeinstieg fehlerhaft'}
            $u.Back.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Start'){throw 'Netzwerk-Rückweg fehlerhaft'}
            $u.Stable.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Goals' -or $u.Next.IsEnabled -or $u.GoalList.Items.Count -ne 12){throw 'Zielauswahl fehlerhaft'}
            $u.GoalFilter.SelectedIndex=2
            if($u.GoalList.Items.Count -ne 3){throw 'Filter fehlerhaft'}
            $s.Preview=@{Name='Test';Rows=@(@{Id='A';Title='Test';Ready=$true;Hint='Test'},@{Id='B';Title='Nein';Ready=$false;Why='Nicht bereit'})}
            & $s.Show 'Choose'
            if($s.Rows.Count -ne 1 -or $s.Checks[1].IsEnabled){throw 'Vorauswahl fehlerhaft'}
            $u.None.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Rows.Count -or $u.Next.IsEnabled){throw 'Abwahl fehlerhaft'}
            $s.Checks[0].IsChecked=$true
            if($s.Rows.Count -ne 1 -or !$u.Next.IsEnabled){throw 'Erneute Auswahl fehlerhaft'}
            $u.Next.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($u.Next.IsEnabled -or $s.Page -ne 'Review'){throw 'Bestätigung fehlt'}
            $u.Confirm.IsChecked=$true
            if(!$u.Next.IsEnabled){throw 'Bestätigung unwirksam'}
            $u.Back.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Choose' -or $s.Rows.Count -ne 1){throw 'Zurück fehlerhaft'}
            return @{Success=$true}
        }finally{$w.Close()}
    }
    $null=$w.ShowDialog()
}
