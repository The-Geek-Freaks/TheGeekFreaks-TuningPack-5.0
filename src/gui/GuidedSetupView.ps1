#Requires -Version 5.1
function Get-TGFGuideToolLaunch {
    param([Parameter(Mandatory)][ValidateSet('Network','DNS')][string]$Tool,[Parameter(Mandatory)][string]$Launcher)
    if(-not [IO.Path]::IsPathRooted($Launcher) -or [IO.Path]::GetFileName($Launcher) -ine 'TGF5.exe'){throw 'Ungültiger TGF-Programmstart.'}
    return @{FilePath=$Launcher;ArgumentList=@('-Tool',$Tool);WindowStyle='Hidden';ErrorAction='Stop'}
}

function Get-TGFGuideCommitDisplay {
    param($Code,[bool]$UndoSession)
    $finished=($null -ne $Code -and $Code -in 0,8)
    $message=switch($Code){
        0 {if($UndoSession){Get-TGFGuideLanguageText 'Die gesicherten Werte wurden wiederhergestellt und geprüft.'}else{Get-TGFGuideLanguageText 'TGF hat die Werte nach dem Schreiben geprüft. Du kannst sie jetzt oder beim nächsten Start zurücknehmen.'}}
        8 {Get-TGFGuideLanguageText 'Die ausgewählten Schritte wurden abgeschlossen und geprüft. Mindestens eine Sicherung konnte nicht entfernt werden. Prüfe im Tweak-Katalog die offenen Sicherungen, bevor du es erneut versuchst.'}
        5 {Get-TGFGuideLanguageText 'Die Änderung ist fehlgeschlagen. Für die Auswahl ist keine offene Sicherung übrig.'}
        6 {Get-TGFGuideLanguageText 'Der Vorgang ist nicht vollständig abgeschlossen oder Sicherungen sind noch offen. Öffne den Tweak-Katalog und prüfe den Zustand.'}
        7 {Get-TGFGuideLanguageText 'Das Windows-Konto hat gewechselt oder die Rechte fehlen. Bitte im ursprünglichen Konto neu prüfen.'}
        default {Get-TGFGuideLanguageText 'Die Prüfung oder Anwendung konnte nicht abgeschlossen werden. Bitte prüfe die Auswahl erneut.'}
    }
    return @{Finished=$finished;Message=$message}
}

function Show-TGFGuidedSetup {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
    $src=Split-Path -Parent $PSScriptRoot
    $core=Join-Path $src 'core'
    $root=Split-Path -Parent $src
    $exe=Join-Path $root 'TGF5.exe'
    $logic=Join-Path $core 'GuidedSetup.ps1'
    $questionLogic=Join-Path $core 'GuidedQuestions.ps1'
    . $questionLogic
    $questions=@(Get-TGFGuideQuestions)
    . $logic
    $profiles=@(foreach($profile in Get-TGFGuideChoices){
        $display=$profile.PSObject.Copy()
        $display.nameDE=Get-TGFGuideProfileText $profile.id Name
        $display.goalDE=Get-TGFGuideProfileText $profile.id Goal
        $display.descriptionDE=Get-TGFGuideProfileText $profile.id Description
        $display
    })
    $reader=[Xml.XmlReader]::Create((Join-Path $PSScriptRoot 'GuidedSetup.xaml'))
    try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if('TgfLanguage' -as [type]){[TgfLanguage]::TranslateWindow($w)}
    if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
    $area=[Windows.SystemParameters]::WorkArea
    $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
    $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
    $u=@{}
    foreach($n in 'TitleText','Intro','Step','Progress','Pages','Start','QuestionStart','Questions','QuestionText','QuestionAnswers','QuestionResults','QuestionResultText','QuestionSafety','QuestionOther','QuestionList','Stable','Unsure','History','NetworkStart','NetworkHelp','ProblemNetwork','OpenNetwork','OpenDns','Goals','GoalList','GoalFilter','GoalTip','Problem','Stability','Monitor','Choose','Changes','All','None','Review','Summary','Confirm','Finish','Outcome','Again','Revert','HistoryPage','Batches','Back','Save','Next','Cancel','Status','Footer','Detail','Busy'){
        $u[$n]=$w.FindName($n)
        if(!$u[$n]){throw "Fehlendes Element $n"}
    }
    $s=@{Page='';Preview=$null;Rows=@();Checks=@();History=@();Worker=$null;Handle=$null;Process=$null;Mode='';Finished=$false;Profile=$null;Session='';IdList=@();Ready=$false;NetworkReturn='Start';ProblemReturn='Start';GoalsReturn='Goals';QuestionIndex=0;Answers=@{};QuestionOutcome=$null;TestLaunches=@()}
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
        . $questionLogic
        if($s.Page -eq 'Choose'){
            $selected=@($s.Checks|Where-Object {$_.IsChecked -and $_.IsEnabled})
            $s.Rows=@($selected|ForEach-Object {$_.Tag})
            $u.Next.IsEnabled=$selected.Count -gt 0
            $u.Save.IsEnabled=$selected.Count -gt 0
            $u.Next.Content=if($s.Session){(Get-TGFGuideLanguageText 'Rücknahme prüfen →')}else{(Get-TGFGuideLanguageText 'Auswahl prüfen →')}
            $u.Status.Text=if($s.Checks.Count -eq 0){(Get-TGFGuideLanguageText 'Für dein System gibt es hier nichts zu ändern.')}
                           elseif(!@($s.Checks|Where-Object IsEnabled).Count){(Get-TGFGuideLanguageText 'Kein offener Schritt. Die Gründe stehen bei den Einstellungen.')}
                           elseif(!$selected.Count){(Get-TGFGuideLanguageText 'Wähle mindestens eine Einstellung oder gehe zurück.')}
                           else{((Get-TGFGuideLanguageText '{0} von {1} ausgewählt. Noch nichts geändert.') -f $selected.Count,$s.Checks.Count)}
        }elseif($s.Page -eq 'Review'){
            $u.Next.IsEnabled=($u.Confirm.IsChecked -eq $true -and $s.Rows.Count -gt 0)
        }elseif($s.Page -eq 'Goals'){
            $u.Next.IsEnabled=$null -ne $u.GoalList.SelectedItem
            $u.GoalTip.Text=if($u.GoalList.SelectedItem){$u.GoalList.SelectedItem.descriptionDE}else{(Get-TGFGuideLanguageText 'Wähle das Ziel, das am besten zu dir passt.')}
        }elseif($s.Page -eq 'QuestionResults'){
            $u.Next.IsEnabled=($s.QuestionOutcome.Route -eq 'Recommendations' -and $null -ne $u.QuestionList.SelectedItem)
        }elseif($s.Page -eq 'HistoryPage'){$u.Next.IsEnabled=$null -ne $u.Batches.SelectedItem}
    }.GetNewClosure()
    $s.CheckedHandler={& $s.Refresh}.GetNewClosure()
    $s.Show={
        param([string]$page)
        . $questionLogic
        $s.Page=$page
        foreach($k in 'Start','Goals','Questions','QuestionResults','Problem','NetworkHelp','Choose','Review','Finish','HistoryPage'){$u[$k].Visibility=if($page -eq $k){'Visible'}else{'Collapsed'}}
        $u.Status.Text=''
        $u.Next.Visibility=if($page -in 'Goals','Questions','QuestionResults','Choose','Review','HistoryPage'){'Visible'}else{'Collapsed'}
        $u.Back.Visibility=if($page -in 'Start','Finish'){'Collapsed'}else{'Visible'}
        $u.Save.Visibility=if($page -in 'Choose','Review' -and !$s.Session){'Visible'}else{'Collapsed'}
        $u.Cancel.Content=if($page -eq 'Finish'){(Get-TGFGuideLanguageText 'Fertig')}else{(Get-TGFGuideLanguageText 'Schließen')}
        $u.Next.Content=(Get-TGFGuideLanguageText 'Weiter →');$u.Next.IsEnabled=$true
        $num=1
        switch($page){
            'Start' {
                $s.Session='';$s.Profile=$null;$s.Rows=@();$s.Preview=$null;$s.Checks=@()
                $u.TitleText.Text=(Get-TGFGuideLanguageText 'Wie läuft dein PC gerade?')
                $u.Intro.Text=(Get-TGFGuideLanguageText 'Wähle dein Ziel. Vor Änderungen siehst du die Auswahl und bestätigst sie gesondert.')
                $u.Status.Text=(Get-TGFGuideLanguageText 'Keine Spiele, Lasttests oder Installationen starten automatisch.')
            }
            'Questions' {
                $num=$s.QuestionIndex+1;$u.TitleText.Text=(Get-TGFGuideLanguageText 'Was passt zu dir?')
                $u.Intro.Text=(Get-TGFGuideLanguageText 'Beantworte die Fragen in deinem Tempo. Es wird nichts automatisch geändert.')
                $question=$questions[$s.QuestionIndex];$u.QuestionText.Text=$question.Text
                $answer=if($s.Answers.ContainsKey($question.Id)){$s.Answers[$question.Id]}else{'Skip'}
                $u.QuestionAnswers.SelectedIndex=switch($answer){'Yes'{0} 'No'{1} default{2}}
                $u.Next.Content=if($s.QuestionIndex -eq ($questions.Count-1)){(Get-TGFGuideLanguageText 'Ergebnis ansehen →')}else{(Get-TGFGuideLanguageText 'Nächste Frage →')}
                $u.Status.Text=(Get-TGFGuideLanguageText 'Du kannst mit Zurück jede Antwort ändern.')
            }
            'QuestionResults' {
                $num=$questions.Count;$u.TitleText.Text=(Get-TGFGuideLanguageText 'Deine passenden Ziele')
                $u.Intro.Text=(Get-TGFGuideLanguageText 'Die Vorschläge beruhen nur auf deinen Antworten; sie sind keine Messung deines PCs.')
                . $questionLogic
                $s.QuestionOutcome=Get-TGFGuideQuestionRecommendations -Answers $s.Answers -Profiles $profiles
                $u.QuestionResultText.Text=$s.QuestionOutcome.Message
                $u.QuestionList.ItemsSource=@($s.QuestionOutcome.Choices);$u.QuestionList.SelectedIndex=-1
                $u.QuestionSafety.Visibility=if($s.QuestionOutcome.Route -eq 'Problem'){'Visible'}else{'Collapsed'}
                $u.QuestionOther.Visibility=if($s.QuestionOutcome.Route -eq 'Problem'){'Collapsed'}else{'Visible'}
                $u.Next.Content=(Get-TGFGuideLanguageText 'Ziel prüfen →')
                $u.Status.Text=((Get-TGFGuideLanguageText '{0} von {1} Fragen beantwortet. Noch nichts geändert.') -f $s.QuestionOutcome.Answered,$questions.Count)
            }
            'Goals' {
                $num=2;$s.Session='';$u.TitleText.Text=(Get-TGFGuideLanguageText 'Was möchtest du verbessern?')
                $u.Intro.Text=(Get-TGFGuideLanguageText 'Wähle ein Ziel oder einen Bereich. Danach prüft TGF die verfügbaren Schritte und zeigt sie dir einzeln.')
                $u.Next.Content=(Get-TGFGuideLanguageText 'PC prüfen →')
            }
            'Problem' {
                $num=2;$u.TitleText.Text=(Get-TGFGuideLanguageText 'Erst die Ursache eingrenzen')
                $u.Intro.Text=(Get-TGFGuideLanguageText 'Bei Abstürzen, Bluescreens oder Unsicherheit bleibt der Assistent im Lesemodus.')
                $u.Status.Text=(Get-TGFGuideLanguageText 'Dieser Weg setzt keine Einstellungen. Du kannst jederzeit zurück.')
            }
            'NetworkHelp' {
                $num=2;$u.TitleText.Text=(Get-TGFGuideLanguageText 'Internet und DNS prüfen')
                $u.Intro.Text=(Get-TGFGuideLanguageText 'Wähle die passende Diagnose. Ein Test startet erst nach deiner Auswahl im jeweiligen Werkzeug.')
                $u.Status.Text=(Get-TGFGuideLanguageText 'Bei instabilem PC vorerst ohne Durchsatz- und Belastungstest arbeiten.')
            }
            'HistoryPage' {
                $num=2;$u.TitleText.Text=(Get-TGFGuideLanguageText 'Was möchtest du zurücknehmen?')
                $u.Intro.Text=(Get-TGFGuideLanguageText 'Wähle einen früheren Durchgang. Danach prüft TGF die Sicherungen und zeigt die verfügbaren Rücknahmen einzeln.')
                $u.Next.Content=(Get-TGFGuideLanguageText 'Sicherung prüfen →')
                if(!$s.History.Count){$u.Status.Text=(Get-TGFGuideLanguageText 'Es gibt derzeit keine aktiven Änderungen aus dem Assistenten.')}
            }
            'Choose' {
                $num=3;$profileTitle=if($s.Profile -and $s.Profile -in $profiles.id){Get-TGFGuideProfileText $s.Profile Name}else{$s.Preview.Name}
                $u.TitleText.Text=if($s.Session){(Get-TGFGuideLanguageText 'Zurücknehmen · ')+$profileTitle}else{$profileTitle}
                $u.Intro.Text=if($s.Session){(Get-TGFGuideLanguageText 'Angehakte Schritte werden auf ihren gesicherten Zustand zurückgesetzt.')}else{(Get-TGFGuideLanguageText 'Prüfe die Beschreibungen. Entferne den Haken bei allem, was du behalten möchtest. Ausgegraute Punkte bleiben unverändert.')}
                $u.Changes.Children.Clear();$s.Checks=@()
                foreach($r in $s.Preview.Rows){
                    $card=[Windows.Controls.Border]::new();$card.Background='#1C2232';$card.CornerRadius='10';$card.Padding='15,12';$card.Margin='0,0,9,9'
                    $panel=[Windows.Controls.StackPanel]::new()
                    $box=[Windows.Controls.CheckBox]::new();$box.Content=Get-TGFGuideActionText $r.Id 'title' $r.Title;$box.FontWeight='SemiBold';$box.FontSize=15;$box.Foreground='#FAFAFF'
                    $box.Tag=$r;$box.IsEnabled=$r.Ready;$box.IsChecked=$r.Ready
                    [Windows.Automation.AutomationProperties]::SetAutomationId($box,('Choose-'+$r.Id))
                    $box.Add_Checked($s.CheckedHandler);$box.Add_Unchecked($s.CheckedHandler)
                    $s.Checks+=@($box)
                    [void]$panel.Children.Add($box)
                    $hint=[Windows.Controls.TextBlock]::new();$hint.TextWrapping='Wrap';$hint.Margin='18,5,0,0';$hint.FontSize=13
                    $hintText=Get-TGFGuideActionText $r.Id 'hint' $r.Hint
                    $hint.Text=if(!$r.Ready){(Get-TGFGuideReasonText $r.Why)+' · '+$hintText}elseif($s.Session){(Get-TGFGuideLanguageText 'Gesicherten Wert wiederherstellen. Bisherige Änderung · ')+$hintText}else{$hintText}
                    $hint.Foreground=if($r.Ready){'#CAD4E5'}else{'#FFD594'}
                    [void]$panel.Children.Add($hint)
                    $card.Child=$panel;[void]$u.Changes.Children.Add($card)
                }
                $u.Changes.Parent.ScrollToHome()
            }
            'Review' {
                $num=4;$u.TitleText.Text=(Get-TGFGuideLanguageText 'Passt deine Auswahl?')
                $u.Intro.Text=if($s.Session){(Get-TGFGuideLanguageText 'Die folgenden Einstellungen werden aus der Sicherung wiederhergestellt.')}else{(Get-TGFGuideLanguageText 'TGF sichert die ausgewählten Benutzerwerte vor dem Ändern. Die Sicherung gilt für dieses Windows-Konto und ist kein vollständiges Backup.')}
                $u.Summary.Text=($s.Rows|ForEach-Object {'✓   '+(Get-TGFGuideActionText $_.Id 'title' $_.Title)}) -join [Environment]::NewLine
                $u.Detail.Text=($s.Rows|ForEach-Object {if($s.Session){$_.Id+(Get-TGFGuideLanguageText ' · Sicherung dieses Durchgangs')}else{$_.Id+' · '+(Get-TGFGuideLanguageText ([string]$_.Detail))}}) -join [Environment]::NewLine
                $u.Confirm.IsChecked=$false
                $u.Confirm.Content=if($s.Session){(Get-TGFGuideLanguageText 'Ja, ich möchte diese Schritte zurücknehmen.')}else{(Get-TGFGuideLanguageText 'Ja, ich möchte genau diese Einstellungen ändern.')}
                $u.Next.Content=if($s.Session){(Get-TGFGuideLanguageText 'Jetzt zurücknehmen')}else{(Get-TGFGuideLanguageText 'Jetzt anwenden')}
                $u.Status.Text=(Get-TGFGuideLanguageText 'Windows kann nach Administratorrechten fragen. Verwende dasselbe Windows-Konto.')
            }
            'Finish' {
                $num=5;$u.TitleText.Text=if($s.Finished){if($s.Session){(Get-TGFGuideLanguageText 'Zurückgenommen')}else{(Get-TGFGuideLanguageText 'Deine Auswahl ist eingestellt')}}else{(Get-TGFGuideLanguageText 'Vorgang angehalten')}
                $u.Intro.Text=$s.Result
                $u.Outcome.Text=($s.Rows|ForEach-Object {Get-TGFGuideActionText $_.Id 'title' $_.Title}) -join [Environment]::NewLine
                $u.Revert.Visibility=if($s.Finished -and !$s.Session){'Visible'}else{'Collapsed'}
                $u.Status.Text=if($s.Finished){(Get-TGFGuideLanguageText 'Einige Änderungen werden erst nach dem erneuten Anmelden sichtbar. TGF startet den PC nicht neu.')}else{(Get-TGFGuideLanguageText 'Prüfe bei Bedarf im Tweak-Katalog den Bereich Rücknahme.')}
            }
        }
        $u.Progress.Maximum=if($page -in 'Questions','QuestionResults'){$questions.Count}else{5}
        $u.Step.Text=if($page -eq 'Problem'){(Get-TGFGuideLanguageText 'NUR PRÜFEN')}elseif($page -eq 'Questions'){((Get-TGFGuideLanguageText 'FRAGE {0} VON {1}') -f $num,$questions.Count)}elseif($page -eq 'QuestionResults'){(Get-TGFGuideLanguageText 'FRAGEN · ERGEBNIS')}else{((Get-TGFGuideLanguageText 'SCHRITT {0} VON 5') -f $num)}
        $u.Progress.Value=$num
        & $s.Refresh
    }.GetNewClosure()
    $s.Run={
        param($mode)
        . $questionLogic
        if($s.Worker -or $s.Process){return}
        $s.Mode=$mode
        & $s.SetBusy $true $(if($mode -eq 'History'){(Get-TGFGuideLanguageText 'Lese das lokale Änderungsprotokoll …')}else{(Get-TGFGuideLanguageText 'Prüfe Windows-Version, aktuelle Einstellungen und Sicherungen …')})
        try{
            $s.Worker=[PowerShell]::Create()
            $null=$s.Worker.AddScript({
                param($core,$mode,$profile,$session)
                $ErrorActionPreference='Stop'
                . (Join-Path $core 'TweakEngine.ps1') -ReadOnly
                . (Join-Path $core 'GuidedSetup.ps1')
                . (Join-Path $core 'GuidedQuestions.ps1')
                if($mode -eq 'History'){
                    . (Join-Path $core 'Stability.ps1')
                    $presets=@(Get-TGFGuideChoices)
                    $batches=@(foreach($b in Get-TGFGuideHistory $script:Config.JournalPath){
                        $preset=$presets|Where-Object id -ceq $b.Profile|Select-Object -First 1
                        if($preset){
                            $stamp=ConvertTo-TGFJournalTime $b.Timestamp
                            $time=if($stamp){$stamp.LocalDateTime.ToString('g')}else{Get-TGFGuideLanguageText 'Datum unbekannt'}
                            [pscustomobject]@{Profile=$b.Profile;Session=$b.Session;Label=((Get-TGFGuideLanguageText '{0}   ·   {1} aktiv   ·   {2}') -f (Get-TGFGuideProfileText $preset.id Name),$b.Ids.Count,$time)}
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
            & $s.SetBusy $false ((Get-TGFGuideLanguageText 'Prüfung konnte nicht starten. {0}') -f $_.Exception.Message)
        }
    }.GetNewClosure()
    $s.Commit={
        . $questionLogic
        if($s.Worker -or $s.Process -or $s.Page -ne 'Review' -or !$u.Confirm.IsChecked -or !$s.Rows.Count){return}
        try{
            . $logic
            $p=$s.Preview
            $digest=Get-TGFGuideDigest $p.Profile $p.Sid $p.UndoSession $s.Rows
            $ids=$s.Rows.Id -join ','
            $opts=@{FilePath=$exe;ArgumentList="-GuideCommit $($p.Profile) $ids $($p.Sid) $digest";WorkingDirectory=$root;WindowStyle='Hidden';PassThru=$true;ErrorAction='Stop'}
            if($p.UndoSession){$opts.ArgumentList+=' '+$p.UndoSession}
            if(!([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){$opts.Verb='RunAs'}
            & $s.SetBusy $true (Get-TGFGuideLanguageText 'Sicherung und Einstellungen werden erneut geprüft. Bitte warte auf das Ergebnis.')
            $s.Process=Start-Process @opts
            if(!$s.Process){throw 'Kein Prozess gestartet.'}
            $null=$s.Process.Handle
            $timer.Start()
        }catch{
            if($s.Process){$s.Process.Dispose();$s.Process=$null}
            $u.Confirm.IsChecked=$false
            & $s.SetBusy $false ((Get-TGFGuideLanguageText 'Abgebrochen oder nicht gestartet. {0}') -f $_.Exception.Message)
        }
    }.GetNewClosure()
    $timer.Add_Tick({
        . $questionLogic
        if($s.Process){
            if(!$s.Process.HasExited){return}
            $timer.Stop();$code=$s.Process.ExitCode;$s.Process.Dispose();$s.Process=$null
            & $s.SetBusy $false
            $display=Get-TGFGuideCommitDisplay -Code $code -UndoSession ([bool]$s.Session)
            $s.Finished=$display.Finished;$s.Result=$display.Message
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
                if(!$res.Rows.Count){throw (Get-TGFGuideLanguageText 'Keine Einstellungen zum Prüfen gefunden.')}
                $s.Preview=$res;& $s.Show 'Choose'
            }
        }catch{& $s.SetBusy $false ((Get-TGFGuideLanguageText 'Prüfung nicht möglich. {0}') -f $_.Exception.Message)}
        finally{$s.Worker.Dispose();$s.Worker=$null;$s.Handle=$null}
    }.GetNewClosure())
    $u.Stable.Add_Click({$s.GoalsReturn='Goals';& $s.Show 'Goals'}.GetNewClosure())
    $u.QuestionStart.Add_Click({$s.Answers=@{};$s.QuestionIndex=0;$s.GoalsReturn='QuestionsResult';& $s.Show 'Questions'}.GetNewClosure())
    $u.QuestionOther.Add_Click({$s.GoalsReturn='Goals';& $s.Show 'Goals'}.GetNewClosure())
    $u.QuestionSafety.Add_Click({$s.ProblemReturn='QuestionResults';& $s.Show 'Problem'}.GetNewClosure())
    $u.QuestionList.Add_SelectionChanged({& $s.Refresh}.GetNewClosure())
    $u.NetworkStart.Add_Click({$s.NetworkReturn='Start';& $s.Show 'NetworkHelp'}.GetNewClosure())
    $u.ProblemNetwork.Add_Click({$s.NetworkReturn='Problem';& $s.Show 'NetworkHelp'}.GetNewClosure())
    $openTool={
        param([ValidateSet('Network','DNS')][string]$id)
        . $questionLogic
        $modulePath=Join-Path $src 'gui\GuidedSetupView.ps1'
        . $modulePath
        try {
            $launch=Get-TGFGuideToolLaunch -Tool $id -Launcher $exe
            if($SelfTest){$s.TestLaunches+=@($launch)}else{Start-Process @launch}
            $u.Status.Text=if($id -eq 'DNS'){(Get-TGFGuideLanguageText 'DNS-Benchmark geöffnet. Die Messung beginnt erst nach deinem Start.')}else{(Get-TGFGuideLanguageText 'Netzwerklabor geöffnet. Wähle bei Bedarf eine Ruhe-Messung.')}
        }catch{$u.Status.Text=((Get-TGFGuideLanguageText 'Werkzeug konnte nicht geöffnet werden: {0}') -f $_.Exception.Message)}
    }.GetNewClosure()
    $u.OpenNetwork.Add_Click({& $openTool 'Network'}.GetNewClosure())
    $u.OpenDns.Add_Click({& $openTool 'DNS'}.GetNewClosure())
    $u.Unsure.Add_Click({$s.ProblemReturn='Start';& $s.Show 'Problem'}.GetNewClosure())
    $u.History.Add_Click({& $s.Run 'History'}.GetNewClosure())
    $u.Again.Add_Click({& $s.Show 'Start'}.GetNewClosure())
    $u.Revert.Add_Click({& $s.Run 'History'}.GetNewClosure())
    $u.Monitor.Add_Click({try{Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\perfmon.exe') -ArgumentList '/rel' -ErrorAction Stop}catch{$u.Status.Text=Get-TGFGuideLanguageText $_.Exception.Message}}.GetNewClosure())
    $u.Stability.Add_Click({try{Start-Process -FilePath $exe -ArgumentList '-Tool Stability' -WindowStyle Hidden -ErrorAction Stop}catch{$u.Status.Text=Get-TGFGuideLanguageText $_.Exception.Message}}.GetNewClosure())
    $u.Back.Add_Click({
        switch($s.Page){
            'Goals' {& $s.Show 'Start'}
            'Questions' {$s.Answers[$questions[$s.QuestionIndex].Id]=[string]$u.QuestionAnswers.SelectedItem.Tag;if($s.QuestionIndex -gt 0){$s.QuestionIndex--;& $s.Show 'Questions'}else{& $s.Show 'Start'}}
            'QuestionResults' {$s.QuestionIndex=$questions.Count-1;& $s.Show 'Questions'}
            'Problem' {& $s.Show $s.ProblemReturn}
            'NetworkHelp' {& $s.Show $s.NetworkReturn}
            'HistoryPage' {& $s.Show 'Start'}
            'Choose' {if($s.Session){& $s.Show 'HistoryPage'}else{& $s.Show $s.GoalsReturn}}
            'Review' {
                $keep=@($s.Rows.Id);& $s.Show 'Choose'
                foreach($box in $s.Checks){$box.IsChecked=$box.IsEnabled -and $box.Tag.Id -in $keep}
            }
        }
    }.GetNewClosure())
    $u.Next.Add_Click({
        switch($s.Page){
            'Questions' {
                $s.Answers[$questions[$s.QuestionIndex].Id]=[string]$u.QuestionAnswers.SelectedItem.Tag
                if($s.QuestionIndex -lt ($questions.Count-1)){$s.QuestionIndex++;& $s.Show 'Questions'}else{& $s.Show 'QuestionResults'}
            }
            'QuestionResults' {if($u.QuestionList.SelectedItem){$s.Profile=$u.QuestionList.SelectedItem.Id;$s.Session='';$s.GoalsReturn='QuestionResults';& $s.Run 'Preview'}}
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
        . $questionLogic
        if(!$s.Rows.Count -or $s.Session){return}
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='TGF-Setupplan (*.json)|*.json';$d.FileName=$s.Profile+'.json'
        if($d.ShowDialog($w)){
            try{
                $plan=[ordered]@{format='tgf-setup-v1';name=$s.Preview.Name;packages=@();tweaks=@($s.Rows|ForEach-Object Id);features=@();removeApps=@();updates=$null}
                [IO.File]::WriteAllText($d.FileName,($plan|ConvertTo-Json -Depth 4),[Text.UTF8Encoding]::new($false))
                $u.Status.Text=(Get-TGFGuideLanguageText 'Plan gespeichert. Kein weiterer Schritt erforderlich.')
            }catch{$u.Status.Text=Get-TGFGuideLanguageText $_.Exception.Message}
        }
    }.GetNewClosure())
    $u.Cancel.Add_Click({$w.Close()}.GetNewClosure())
    $w.Add_Closing({param($sender,$eventArgs)if($s.Process){$eventArgs.Cancel=$true;$u.Status.Text=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Please wait until TGF finishes checking the current step.'}else{'Bitte warte, bis TGF den laufenden Schritt geprüft hat.'}}}.GetNewClosure())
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
            $u.QuestionStart.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Questions' -or $s.QuestionIndex -ne 0 -or $questions.Count -ne 19){throw 'Frageneinstieg fehlerhaft'}
            $u.QuestionAnswers.SelectedIndex=1;$u.Next.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            $u.QuestionAnswers.SelectedIndex=0;$u.Next.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            $u.Back.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.QuestionIndex -ne 1 -or $u.QuestionAnswers.SelectedIndex -ne 0){throw 'Frage zurück oder gespeicherte Antwort fehlerhaft'}
            $u.Next.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            for($i=2;$i -lt $questions.Count;$i++){$u.Next.RaiseEvent([Windows.RoutedEventArgs]::new($click))}
            if($s.Page -ne 'QuestionResults' -or $u.QuestionList.Items.Count -ne 1 -or $u.Next.IsEnabled){throw 'Frageergebnis oder Auswahlpflicht fehlerhaft'}
            $u.QuestionList.SelectedIndex=0
            if(!$u.Next.IsEnabled -or $u.QuestionList.SelectedItem.Id -ne 'EasyEveryday'){throw 'Empfehlungsauswahl fehlerhaft'}
            $s.Answers=@{stability='Yes'};$s.QuestionIndex=$questions.Count-1;& $s.Show 'Questions'
            $u.Next.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'QuestionResults' -or $u.QuestionSafety.Visibility -ne 'Visible' -or $u.Next.IsEnabled){throw 'Sicherheitsweg der Fragen fehlerhaft'}
            $u.QuestionSafety.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Problem'){throw 'Stabilitätsweg nicht geöffnet'}
            $u.Back.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'QuestionResults'){throw 'Rückweg zum Frageergebnis fehlerhaft'}
            $s.Answers=@{};$s.QuestionIndex=$questions.Count-1;& $s.Show 'Questions'
            $u.Next.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($u.QuestionList.Items.Count -ne 0 -or $u.Next.IsEnabled){throw 'Übersprungene Fragen ergaben falsche Auswahl'}
            $u.QuestionOther.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Goals'){throw 'Weg zur offenen Zielauswahl fehlerhaft'}
            & $s.Show 'Start'
            $u.Stable.RaiseEvent([Windows.RoutedEventArgs]::new($click))
            if($s.Page -ne 'Goals' -or $u.Next.IsEnabled -or $u.GoalList.Items.Count -ne $profiles.Count -or $profiles.Count -ne 16){throw 'Zielauswahl fehlerhaft'}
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
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
