#Requires -Version 5.1
function Show-TGFExperimentView {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
    . (Join-Path $core 'Experiment.ps1')
    $xml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="TGF 5.0 · Wirksamkeitstest" Width="870" Height="630" MinHeight="540" MinWidth="760" WindowStartupLocation="CenterOwner" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14">
<Window.Resources>
    <Style TargetType="Button"><Setter Property="Background" Value="#443569"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,9"/><Setter Property="Margin" Value="0,0,9,0"/><Setter Property="BorderThickness" Value="0"/></Style>
    <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/></Style>
</Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel>
<TextBlock Text="TGF 5.0    /    MESSEN" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/>
<TextBlock Text="Was bringt die Änderung?" FontSize="26" FontWeight="Bold" Margin="0,4,0,7"/>
<TextBlock Text="Ein CPU-Test in drei Phasen mit je drei Messungen. Die ausgewählte Netzbetriebseinstellung wird nur für die mittlere Phase geändert und danach wiederhergestellt." Margin="0,0,0,17" Foreground="#CECDDF"/>
<Border Background="#1E1F2A" Padding="16" CornerRadius="10">
<StackPanel>
<WrapPanel><ComboBox x:Name="Setting" Width="320" Padding="8,5" DisplayMemberPath="Label" AutomationProperties.Name="Einstellung"/>
<TextBlock x:Name="Current" Margin="16,0,12,0" VerticalAlignment="Center"/><ComboBox x:Name="Target" Width="152" Padding="8,5" AutomationProperties.Name="Zielwert"/></WrapPanel>
<TextBlock x:Name="Note" Margin="2,10,0,0" Foreground="#C9C4DE" FontSize="13"/>
</StackPanel>
</Border>
</StackPanel>
<Grid Grid.Row="1" Margin="0,20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
<UniformGrid Columns="3">
<Border Background="#262530" CornerRadius="8" Padding="15" Margin="0,0,6,0"><StackPanel><TextBlock Text="A   ·   Vorher" Foreground="#C7C4DA"/><TextBlock x:Name="A" Text="–" FontWeight="Bold" Margin="0,5" FontSize="24"/></StackPanel></Border>
<Border Background="#422E62" CornerRadius="8" Padding="15" Margin="3,0"><StackPanel><TextBlock Text="B   ·   Testwert" Foreground="#DED1FA"/><TextBlock x:Name="B" Text="–" FontWeight="Bold" Margin="0,5" FontSize="24"/></StackPanel></Border>
<Border Background="#262530" CornerRadius="8" Padding="15" Margin="6,0,0,0"><StackPanel><TextBlock Text="A2   ·   Nach Rücknahme" Foreground="#C7C4DA"/><TextBlock x:Name="Control" Text="–" FontWeight="Bold" Margin="0,5" FontSize="24"/></StackPanel></Border>
</UniformGrid>
<TextBlock Grid.Row="1" Text="Angezeigt wird der Median der CPU-Rohpunkte. Bei überlappenden Bereichen oder über 5 % Abweichung der Kontrollwerte gibt es keine eindeutige Empfehlung." FontSize="13" Foreground="#B6B4C9" Margin="0,10,0,7"/>
<ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto"><TextBlock x:Name="Status" Text="Während der Messung am Netzteil bleiben und keine anderen Lasttests starten." Foreground="#BFA9EF" Margin="0,8,0,0"/></ScrollViewer>
</Grid>
<WrapPanel Grid.Row="2"><Button x:Name="Begin" Content="Test prüfen und starten" Background="#7442C1"/><Button x:Name="Stop" IsEnabled="False" Content="Abbrechen"/><Button x:Name="Restore" Content="Offene Sicherung wiederherstellen"/></WrapPanel>
</Grid></Window>
'@
    $rd = [Xml.XmlNodeReader]::new([xml]$xml)
    try { $w=[Windows.Markup.XamlReader]::Load($rd) } finally { $rd.Dispose() }
    if ($Owner) { $w.Owner=$Owner }
    $ui=@{}
    foreach ($n in 'Setting','Current','Target','Note','A','B','Control','Status','Begin','Stop','Restore') { $ui[$n]=$w.FindName($n) }
    $state=@{Worker=$null;Current=$null;Handle=$null;Sync=$null}
    function Refresh-Experiment {
        $ui.Restore.IsEnabled=Test-Path -LiteralPath $script:TrialFile
        $ui.Begin.IsEnabled=$false
        $key=$ui.Setting.SelectedItem.Id
        if (-not $key) { return }
        try {
            $s=Get-TGFTrialState $key
            $state.Current=$s
            $ui.Current.Text=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Current $($s.Value)    →"}else{"Aktuell $($s.Value)    →"}
            $ui.Target.ItemsSource=@($script:TrialSettings[$key].Choices | Where-Object { $_ -ne $s.Value })
            $ui.Target.SelectedIndex=0
            $ui.Note.Text=if ($key -eq 'Boost') { '0 = aus · 1 = aktiviert · 2 = aggressiv. Die genaue Wirkung ist prozessorabhängig.' } else { 'Prozent des Leistungsbereichs. Mehr Leistung kann die Leistungsaufnahme und Wärme erhöhen.' }
            $ui.Begin.IsEnabled=$s.OnAC -and -not $ui.Restore.IsEnabled
            if ($ui.Restore.IsEnabled) { $ui.Status.Text='Offene Testsicherung gefunden. Zuerst wiederherstellen.' }
            elseif (-not $s.OnAC) { $ui.Status.Text='Eindeutiger Netzbetrieb erforderlich.' }
        } catch { $ui.Note.Text="Nicht verfügbar: $_" }
    }
    $ui.Setting.ItemsSource=@(foreach ($k in $script:TrialSettings.Keys) { [pscustomobject]@{Id=$k;Label=$script:TrialSettings[$k].Name} })
    if ($SelfTest) {
        try { return @{Success=($ui.Setting.Items.Count -eq 3 -and $null -ne $ui.Restore)} } finally { $w.Close() }
    }
    $ui.Setting.Add_SelectionChanged({Refresh-Experiment})
    $ui.Setting.SelectedIndex=0
    $timer=[Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $timer.Add_Tick({
        $ui.Status.Text=$state.Sync.Message
        if (-not $state.Handle.IsCompleted) { return }
        $timer.Stop()
        try {
            $null=$state.Worker.EndInvoke($state.Handle)
            $r=$state.Sync.Response
            if (-not $r.Restored) { throw 'Keine verifizierte Rücknahme.' }
            foreach ($k in 'A','B','Control') {
                $ui[$k].Text='{0:N0}' -f $r[$k].Median
                $ui[$k].ToolTip=($r[$k].Samples -join ' · ')
            }
            $ui.Status.Text=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Change $($r.Delta) % · Control deviation $($r.Drift) % · Original state restored. $([TgfLanguage]::Text([string]$r.Interpretation))"}else{"Änderung $($r.Delta) % · Kontrollabweichung $($r.Drift) % · Ursprung wiederhergestellt. $($r.Interpretation)"}
        } catch { $ui.Status.Text="Messung beendet. $_" }
        finally {
            $state.Worker.Dispose(); $state.Worker=$null
            $ui.Setting.IsEnabled=$true; $ui.Target.IsEnabled=$true; $ui.Stop.IsEnabled=$false
            Refresh-Experiment
        }
    })
    $ui.Begin.Add_Click({
        $s=$state.Current
        $target=[int]$ui.Target.SelectedItem
        if ([Windows.MessageBox]::Show($(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Run three CPU test phases? $($ui.Setting.SelectedItem.Label) will temporarily change from $($s.Value) to $target. The original value will be backed up first."}else{"Drei CPU-Testphasen ausführen? $($ui.Setting.SelectedItem.Label) wechselt zeitweise von $($s.Value) auf $target. Der Originalwert wird vorher gesichert."}),'TGF 5.0','YesNo','Question','No') -ne 'Yes') {return}
        $ui.Begin.IsEnabled=$false; $ui.Setting.IsEnabled=$false; $ui.Target.IsEnabled=$false; $ui.Stop.IsEnabled=$true
        foreach ($k in 'A','B','Control') { $ui[$k].Text='–'; $ui[$k].ToolTip=$null }
        $state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='Starte Messreihe…'})
        $state.Worker=[PowerShell]::Create()
        $null=$state.Worker.AddScript({
            param($root,$s,$target,$sync)
            $ErrorActionPreference='Stop'
            . (Join-Path $root 'TweakEngine.ps1')
            . (Join-Path $root 'BenchmarkEngine.ps1')
            . (Join-Path $root 'Experiment.ps1')
            $sync.Response=Start-TGFTrial -Setting $s.Setting -Target $target -Expected $s.Value -Scheme $s.Scheme -Sync $sync
        }).AddArgument($core).AddArgument($s).AddArgument($target).AddArgument($state.Sync)
        $state.Handle=$state.Worker.BeginInvoke()
        $timer.Start()
    })
    $ui.Stop.Add_Click({ $state.Sync.CancelRequested=$true; $ui.Stop.IsEnabled=$false })
    $w.Add_Closing({ param($sender,$eventArgs)
        if ($state.Worker) { $eventArgs.Cancel=$true; $state.Sync.CancelRequested=$true; $ui.Status.Text='Warte auf sichere Rücknahme…' }
    })
    $ui.Restore.Add_Click({
        if ([Windows.MessageBox]::Show($(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Restore the saved power plan value?'}else{'Gespeicherten Wert des Energieplans wiederherstellen?'}), 'TGF 5.0', 'YesNo','Question','No') -ne 'Yes') { return }
        try { Restore-TGFTrial; $ui.Status.Text='Ausgangswert geprüft und wiederhergestellt.' }
        catch { $ui.Status.Text="Rücknahme fehlgeschlagen: $_" }
        Refresh-Experiment
    })
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
