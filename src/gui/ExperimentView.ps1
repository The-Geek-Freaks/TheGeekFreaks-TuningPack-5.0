#Requires -Version 5.1
function Show-TGFExperimentView {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
    if(-not (Get-Command Assert-TGFWriteAccess -ErrorAction SilentlyContinue)){. (Join-Path $core 'TweakEngine.ps1')}
    . (Join-Path $core 'Experiment.ps1')
    . (Join-Path $core 'TrialReports.ps1')
    . (Join-Path $PSScriptRoot 'TrialReportsView.ps1')
    $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    $xml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="TGF 5.0.2 · Wirksamkeitstest" Width="1000" Height="790" MinHeight="540" MinWidth="745" WindowStartupLocation="CenterOwner" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#3A2E54"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,9"/><Setter Property="Margin" Value="0,3,8,3"/><Setter Property="BorderThickness" Value="0"/></Style>
 <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 <Style TargetType="ComboBox"><Setter Property="Padding" Value="7,5"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 <Style TargetType="TextBox"><Setter Property="Padding" Value="6,4"/><Setter Property="Background" Value="#302D40"/><Setter Property="BorderBrush" Value="#665C7B"/><Setter Property="Foreground" Value="White"/></Style>
</Window.Resources>
<Grid Margin="22,16"><Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel Margin="0,0,10,0">
<TextBlock Text="TGF 5.0.2    /    MESSEN" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold"/>
<TextBlock Text="Was bringt die Änderung?" FontSize="25" FontWeight="SemiBold" Margin="0,3,0,5"/>
<TextBlock Text="Erst messen, dann entscheiden. Nur in Phase B gelten die Testwerte. Vor der Kontrollmessung stellt TGF den Ausgangszustand wieder her." Foreground="#CECDDF" Margin="0,0,0,12"/>
<Border x:Name="Editor" Background="#22202D" CornerRadius="9" Padding="14">
<StackPanel>
 <WrapPanel>
  <ComboBox x:Name="Setting" Width="259" DisplayMemberPath="Label" AutomationProperties.Name="Einstellung" Margin="0,0,10,6"/>
  <ComboBox x:Name="Power" Width="158" SelectedIndex="0" Margin="0,0,10,6" AutomationProperties.Name="Stromquelle"><ComboBoxItem Content="Netzbetrieb"/><ComboBoxItem Content="Akkubetrieb"/></ComboBox>
  <ComboBox x:Name="Repeats" Width="85" Margin="0,0,7,6" AutomationProperties.Name="Messungen je Phase"/>
  <TextBlock x:Name="Units" Text="Messungen je Phase" Margin="0,0,8,6"/>
  <Button x:Name="Refresh" Content="Neu lesen" Margin="0,0,0,6" Padding="12,6"/>
 </WrapPanel>
 <WrapPanel x:Name="Single" Visibility="Collapsed"><TextBlock x:Name="Current" Margin="0,0,12,0"/><ComboBox x:Name="Target" Width="145" AutomationProperties.Name="Zielwert"/></WrapPanel>
 <UniformGrid x:Name="Fields" Columns="5" Margin="0,5,0,0"/>
 <TextBlock x:Name="Note" Margin="0,9,0,0" Foreground="#C9C4DE" FontSize="13"/>
</StackPanel>
</Border>
<UniformGrid Columns="3" Margin="0,13,0,10">
 <Border Background="#262530" CornerRadius="8" Padding="13" Margin="0,0,6,0"><StackPanel><TextBlock Text="A   ·   Vorher" Foreground="#C7C4DA"/><TextBlock x:Name="A" Text="–" FontWeight="SemiBold" Margin="0,3" FontSize="23"/><TextBlock x:Name="ARange" Foreground="#C7C4DA" FontSize="12"/></StackPanel></Border>
 <Border Background="#422E62" CornerRadius="8" Padding="13" Margin="3,0"><StackPanel><TextBlock Text="B   ·   Testwert" Foreground="#E0D4FA"/><TextBlock x:Name="B" Text="–" FontWeight="SemiBold" Margin="0,3" FontSize="23"/><TextBlock x:Name="BRange" Foreground="#E0D4FA" FontSize="12"/></StackPanel></Border>
 <Border Background="#262530" CornerRadius="8" Padding="13" Margin="6,0,0,0"><StackPanel><TextBlock Text="A2   ·   Nach Rücknahme" Foreground="#C7C4DA"/><TextBlock x:Name="Control" Text="–" FontWeight="SemiBold" Margin="0,3" FontSize="23"/><TextBlock x:Name="ControlRange" Foreground="#C7C4DA" FontSize="12"/></StackPanel></Border>
</UniformGrid>
<TextBlock x:Name="Detail" Foreground="#DFDBF0" Margin="0,0,0,5"/>
<TextBlock Text="CPU-Punkte als Median und Spannweite. Keine Empfehlung bei Überlappung, über 5 % Kontrolldrift, über 10 % Streuung oder unter 2 % Abstand. Keine Aussage über Spiele, Lautstärke oder Akkulaufzeit." Foreground="#B6B4C9" FontSize="13"/>
</StackPanel></ScrollViewer>
<StackPanel Grid.Row="1" Margin="0,7,0,7">
 <ProgressBar x:Name="Progress" Height="4" Minimum="0" Maximum="1" Value="0" Background="#2D2938" Foreground="#A476FF" BorderThickness="0"/>
 <TextBlock x:Name="Status" Text="Während der Messung keine anderen Lasttests starten." Foreground="#CCB6FF" Margin="0,7,0,0"/>
</StackPanel>
<WrapPanel Grid.Row="2"><Button x:Name="Begin" Content="Test prüfen und starten" Background="#7442C1"/><Button x:Name="Stop" IsEnabled="False" Content="Abbrechen"/><Button x:Name="Apply" Content="Werte übernehmen"/><Button x:Name="Restore" Content="Sicherung zurückspielen"/><Button x:Name="Export" IsEnabled="False" Content="Messdaten speichern"/><Button x:Name="Compare" Content="Messreihen vergleichen"/></WrapPanel>
</Grid></Window>
'@
    $rd=[Xml.XmlNodeReader]::new([xml]$xml)
    try{$w=[Windows.Markup.XamlReader]::Load($rd)}finally{$rd.Dispose()}
    if($Owner){$w.Owner=$Owner}
    $ui=@{}
    foreach($match in [regex]::Matches($xml,'x:Name="(\w+)"')){
        $name=$match.Groups[1].Value
        $ui[$name]=$w.FindName($name)
        if(-not $ui[$name]){throw "Trial control missing: $name"}
    }
    $state=@{Worker=$null;Current=$null;Sync=$null;Handle=$null;Result=$null;Updating=$false;Labels=@{};Edits=@{};Legacy=$false}
    foreach($k in $script:ProcessorFields.Keys){
        $col=[Windows.Controls.StackPanel]::new();$col.Margin='0,0,9,0'
        $title=[Windows.Controls.TextBlock]::new()
        $title.Text=& $tr $script:ProcessorFields[$k].Label;$title.MinHeight=36;$title.FontSize=13
        $label=[Windows.Controls.TextBlock]::new();$label.Foreground='#C8B3FF';$label.Margin='0,2,0,4'
        $box=[Windows.Controls.TextBox]::new();$box.MaxLength=3
        [Windows.Automation.AutomationProperties]::SetName($box,$title.Text)
        $state.Labels[$k]=$label;$state.Edits[$k]=$box
        foreach($child in $title,$label,$box){$null=$col.Children.Add($child)}
        $null=$ui.Fields.Children.Add($col)
    }
    $ui.Setting.ItemsSource=@(
        foreach($k in $script:ProcessorPresets.Keys){[pscustomobject]@{Id=$k;Label=(& $tr $script:ProcessorPresets[$k].Label)}}
        [pscustomobject]@{Id='Custom';Label=(& $tr 'Eigene CPU-Werte')}
        foreach($k in $script:TrialSettings.Keys){[pscustomobject]@{Id=$k;Label=(& $tr $script:TrialSettings[$k].Name)}}
    )
    $ui.Repeats.ItemsSource=@(3,5,7);$ui.Repeats.SelectedIndex=0
    if($SelfTest){
        try{return @{Success=($ui.Setting.Items.Count -eq 10 -and $ui.Fields.Children.Count -eq 5 -and $state.Edits.ContainsKey('Preference') -and $ui.Repeats.SelectedItem -eq 3 -and $null -ne $ui.Restore)}}finally{$w.Close()}
    }
    function Get-TGFEditedTrial([string]$kind){
        $custom=@{}
        foreach($k in $script:ProcessorFields.Keys){
            if($state.Edits[$k].Text -notmatch '^[0-9]{1,3}$'){throw 'Ungültiger CPU-Wert.'}
            $custom[$k]=[int]$state.Edits[$k].Text
        }
        New-TGFProcessorRecord $state.Current $ui.Setting.SelectedItem.Id $custom $kind
    }
    function Clear-TGFTrialDisplay {
        foreach($key in 'A','B','Control'){
            $ui[$key].Text='–';$ui[$key].ToolTip=$null;$ui[$key+'Range'].Text=''
        }
        $ui.Progress.Value=0;$ui.Detail.Text='';$state.Result=$null;$ui.Export.IsEnabled=$false
    }
    function Update-TGFTrialButtons {
        if($state.Updating -or $state.Worker){return}
        $ui.Restore.IsEnabled=Test-Path -LiteralPath $script:TrialFile
        $ui.Begin.IsEnabled=$false;$ui.Apply.IsEnabled=$false
        if($ui.Restore.IsEnabled){$ui.Note.Text=& $tr 'Offene Testsicherung gefunden. Zuerst wiederherstellen.';return}
        if(-not $state.Current){return}
        if($state.Legacy){
            $ui.Begin.IsEnabled=$state.Current.OnAC -and $null -ne $ui.Target.SelectedItem
            if(-not $state.Current.OnAC){$ui.Note.Text=& $tr 'Eindeutiger Netzbetrieb erforderlich.'}
            return
        }
        try{
            $preview=Get-TGFEditedTrial Trial
            $ui.Begin.IsEnabled=$state.Current.Supply -eq $preview.Mode
            $ui.Apply.IsEnabled=$true
            $ui.Note.Text=& $tr 'Oben steht der Istwert, darunter das Ziel. Boost 0 = aus, 1 = an, 2 = aggressiv. Höhere Energiesparpräferenz bevorzugt Effizienz. Das Ergebnis hängt von der CPU ab.'
            if(-not $ui.Begin.IsEnabled){$ui.Note.Text+=' '+(& $tr 'Messen geht nur an der ausgewählten Stromquelle.')}
        }catch{$ui.Note.Text=& $tr $_.Exception.Message}
    }
    function Refresh-Experiment {
        if($state.Updating -or $state.Worker -or -not $ui.Setting.SelectedItem){return}
        $state.Updating=$true;$state.Current=$null
        $key=$ui.Setting.SelectedItem.Id
        $state.Legacy=$script:TrialSettings.Contains($key)
        $ui.Single.Visibility=if($state.Legacy){'Visible'}else{'Collapsed'}
        $ui.Fields.Visibility=if($state.Legacy){'Collapsed'}else{'Visible'}
        $ui.Repeats.IsEnabled=$ui.Power.IsEnabled=$ui.Apply.IsEnabled=-not $state.Legacy
        try{
            if($state.Legacy){
                $ui.Power.SelectedIndex=0;$ui.Repeats.SelectedIndex=0
                $s=Get-TGFTrialState $key
                $ui.Current.Text=(& $tr 'Aktuell')+"  $($s.Value)    →"
                $ui.Target.ItemsSource=@($script:TrialSettings[$key].Choices | Where-Object { $_ -ne $s.Value })
                $ui.Target.SelectedIndex=0
                $ui.Note.Text=& $tr 'Einzelwert im Netzbetrieb. Boost 0 = aus, 1 = an, 2 = aggressiv. Höhere Werte können Strombedarf und Wärme erhöhen.'
            }else{
                $mode=if($ui.Power.SelectedIndex -eq 1){'DC'}else{'AC'}
                $s=Get-TGFProcessorSnapshot $mode
                $custom=$key -eq 'Custom'
                foreach($k in $script:ProcessorFields.Keys){
                    $state.Labels[$k].Text=[string]$s.Data[$k]
                    $state.Edits[$k].IsReadOnly=-not $custom
                    $state.Edits[$k].Text=if($custom){[string]$s.Data[$k]}else{[string]$script:ProcessorPresets[$key][$k]}
                }
            }
            $state.Current=$s
        }catch{
            foreach($k in $script:ProcessorFields.Keys){$state.Labels[$k].Text='–';$state.Edits[$k].Text='';$state.Edits[$k].IsReadOnly=$true}
            $ui.Note.Text=(& $tr 'Nicht verfügbar. Einzelwert auswählen oder neu lesen.')+' '+$_.Exception.Message
        }finally{$state.Updating=$false;Update-TGFTrialButtons}
    }
    function Show-TGFTrialReport($result) {
        if(-not $result.Restored){throw 'Keine verifizierte Rücknahme.'}
        $state.Result=$result
        $ui.Export.IsEnabled=$true;$ui.Progress.Value=1
        foreach($k in 'A','B','Control'){
            $ui[$k].Text='{0:N0}' -f $result[$k].Median
            $ui[$k+'Range'].Text='{0:N0} – {1:N0}' -f $result[$k].Min,$result[$k].Max
            $ui[$k].ToolTip=$result[$k].Samples -join ' · '
        }
        $ui.Detail.Text=(& $tr 'Änderung')+" $($result.Delta) %   ·   "+(& $tr 'Kontrolldrift')+" $($result.Drift) %   ·   "+(& $tr 'Streuung')+" $($result.Spread) %"
        if($result.SingleThread){
            $ui.Detail.Text+=[Environment]::NewLine+"Single $($result.SingleThread.Delta) %   ·   Multi $($result.MultiThread.Delta) %   ·   $($result.Workers) "+(& $tr 'Threads im Mehrkerntest')
        }
        $ui.Status.Text=(& $tr 'Ausgangswert geprüft und wiederhergestellt.')+' '+(& $tr $result.Interpretation)
    }
    function Finish-TGFExperiment {
        if($state.Worker){$state.Worker.Dispose()}
        $state.Worker=$null;$state.Handle=$null
        $ui.Editor.IsEnabled=$ui.Compare.IsEnabled=$true;$ui.Stop.IsEnabled=$false
        Update-TGFTrialButtons
    }
    $timer=[Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $timer.Add_Tick({
        $sync=$state.Sync
        if($sync.CancelRequested){$ui.Status.Text=& $tr 'Warte auf sichere Rücknahme…'}
        elseif($sync.Phase -eq 'Undo'){$ui.Status.Text=& $tr 'Ursprung wird wiederhergestellt…'}
        elseif($sync.Phase -in 'A','B','A2'){
            $phase=@{A=0;B=1;A2=2}[$sync.Phase]
            $label=if($sync.Index -eq 0){& $tr 'Aufwärmen'}else{"$($sync.Index) / $($sync.CountPerPhase)"}
            $ui.Status.Text="CPU   ·   $($sync.Phase)   ·   $label"
            $ui.Progress.Value=($phase+($sync.Index/($sync.CountPerPhase+1.0)))/3.0
        }else{$ui.Status.Text=& $tr $sync.Message}
        if(-not $state.Handle.IsCompleted){return}
        $timer.Stop()
        try{
            $null=$state.Worker.EndInvoke($state.Handle)
            if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
            if($sync.Response.Applied){
                $ui.Status.Text=& $tr 'Werte übernommen und geprüft. Die Sicherung bleibt bis zur Rücknahme erhalten.'
            }else{Show-TGFTrialReport $sync.Response}
        }catch{
            $errorText=$_.Exception.GetBaseException().Message
            $ui.Status.Text=if($sync.CancelRequested -and -not (Test-Path -LiteralPath $script:TrialFile)){
                & $tr 'Test abgebrochen. Keine offene Sicherung.'
            }else{& $tr $errorText}
        }finally{Finish-TGFExperiment}
    })
    function Start-TGFExperimentUI([bool]$keep){
        if($state.Worker -or -not $state.Current){return}
        try{
            Assert-TGFWriteAccess
            $s=$state.Current;$target=0;$record=$null
            $kind=if($keep){'Apply'}else{'Trial'}
            $prompt=if($keep){& $tr 'Diese Werte bis zur manuellen Rücknahme übernehmen?'}else{& $tr 'Drei CPU-Testphasen ausführen und die Testwerte danach zurücknehmen?'}
            $prompt+=[Environment]::NewLine+$ui.Setting.SelectedItem.Label+[Environment]::NewLine
            if($state.Legacy){
                if($keep){return}
                $target=[int]$ui.Target.SelectedItem
                $prompt+="AC   $($s.Value) → $target"
            }else{
                $record=Get-TGFEditedTrial $kind
                $prompt+=$record.Mode+'  ·  '+$record.Scheme
                foreach($k in $script:ProcessorFields.Keys){
                    $prompt+=[Environment]::NewLine+(& $tr $script:ProcessorFields[$k].Label)+"   $($record.Original[$k]) → $($record.Target[$k])"
                }
            }
            $prompt+=[Environment]::NewLine+[Environment]::NewLine+(& $tr 'Der Ausgangszustand wird vorher gesichert. Höhere Werte können Strombedarf und Wärme erhöhen.')
            if([Windows.MessageBox]::Show($prompt,'TGF 5.0.2','YesNo','Question','No') -ne 'Yes'){return}
            Clear-TGFTrialDisplay
            $ui.Editor.IsEnabled=$ui.Compare.IsEnabled=$ui.Restore.IsEnabled=$ui.Apply.IsEnabled=$ui.Begin.IsEnabled=$false
            $ui.Stop.IsEnabled=-not $keep
            $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='Starte Messreihe…';CountPerPhase=[int]$ui.Repeats.SelectedItem})
            $state.Worker=[PowerShell]::Create()
            $null=$state.Worker.AddScript({
                param($root,$s,$target,$record,$sync)
                $ErrorActionPreference='Stop'
                . (Join-Path $root 'TweakEngine.ps1')
                . (Join-Path $root 'BenchmarkEngine.ps1')
                . (Join-Path $root 'Experiment.ps1')
                if($record){$sync.Response=Invoke-TGFProcessorProfile $record $sync $sync.CountPerPhase}
                else{$sync.Response=Start-TGFTrial -Setting $s.Setting -Target $target -Expected $s.Value -Scheme $s.Scheme -Sync $sync}
            }).AddArgument($core).AddArgument($s).AddArgument($target).AddArgument($record).AddArgument($state.Sync)
            $state.Handle=$state.Worker.BeginInvoke()
            $timer.Start()
        }catch{$ui.Status.Text=& $tr $_.Exception.Message;Finish-TGFExperiment}
    }
    foreach($picker in $ui.Setting,$ui.Power){$picker.Add_SelectionChanged({if(-not $state.Updating){Clear-TGFTrialDisplay;Refresh-Experiment}})}
    foreach($picker in $ui.Target,$ui.Repeats){$picker.Add_SelectionChanged({if(-not $state.Updating){Clear-TGFTrialDisplay;Update-TGFTrialButtons}})}
    foreach($edit in $state.Edits.Values){$edit.Add_TextChanged({if(-not $state.Updating){Clear-TGFTrialDisplay;Update-TGFTrialButtons}})}
    $ui.Refresh.Add_Click({Clear-TGFTrialDisplay;Refresh-Experiment})
    $ui.Begin.Add_Click({Start-TGFExperimentUI $false})
    $ui.Apply.Add_Click({Start-TGFExperimentUI $true})
    $ui.Stop.Add_Click({$state.Sync.CancelRequested=$true;$ui.Stop.IsEnabled=$false})
    $ui.Compare.Content=& $tr 'Messreihen vergleichen'
    $ui.Compare.Add_Click({
        try{Show-TGFTrialComparison -Owner ([Windows.Window]::GetWindow($ui.Compare))}
        catch{$ui.Status.Text=$_.Exception.Message}
    })
    $ui.Export.Add_Click({
        if(-not $state.Result){return}
        try{
            $dialog=[Microsoft.Win32.SaveFileDialog]::new()
            $dialog.Filter='JSON|*.json';$dialog.DefaultExt='.json'
            $dialog.FileName='TGF-CPU-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json'
            if($dialog.ShowDialog()){
                $bytes=[Text.Encoding]::UTF8.GetBytes(($state.Result|ConvertTo-Json -Depth 10))
                $file=[IO.File]::Open($dialog.FileName,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                try{$file.Write($bytes,0,$bytes.Length)}finally{$file.Dispose()}
                $ui.Status.Text=(& $tr 'Messdaten gespeichert.')+' '+$dialog.FileName
            }
        }catch{$ui.Status.Text=$_.Exception.Message}
    })
    $w.Add_Closing({param($sender,$eventArgs)
        if($state.Worker){$eventArgs.Cancel=$true;$state.Sync.CancelRequested=$true;$ui.Status.Text=& $tr 'Warte auf sichere Rücknahme…'}
    })
    $ui.Restore.Add_Click({
        if([Windows.MessageBox]::Show((& $tr 'Gesicherte CPU-Werte des aktiven Energieplans wiederherstellen?'),'TGF 5.0.2','YesNo','Question','No') -ne 'Yes'){return}
        try{Restore-TGFTrial;$ui.Status.Text=& $tr 'Ausgangswert geprüft und wiederhergestellt.'}
        catch{$ui.Status.Text=& $tr $_.Exception.Message}
        Refresh-Experiment
    })
    $ui.Setting.SelectedIndex=0
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
