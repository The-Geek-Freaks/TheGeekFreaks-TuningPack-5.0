#Requires -Version 5.1
function Show-TGFGameTrials {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
    $engine=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\GameTrials.ps1'
    . $engine
    $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
  Title="TGF 5.0.2 · Cyberpunk 2077" Width="1100" Height="792" MinWidth="740" MinHeight="500" WindowStartupLocation="CenterOwner" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#473465"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,8"/><Setter Property="Margin" Value="0,0,9,5"/><Setter Property="BorderThickness" Value="0"/></Style>
 <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="Foreground" Value="#EAE9F5"/></Style>
 <Style TargetType="ComboBox"><Setter Property="Padding" Value="7,5"/><Setter Property="Margin" Value="0,0,8,6"/></Style>
 <Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#302940"/><Setter Property="Foreground" Value="#E5D9FC"/><Setter Property="Padding" Value="9,9"/></Style>
 <Style TargetType="DataGridCell"><Setter Property="Foreground" Value="#F6F5FB"/><Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="Background" Value="#493567"/></Trigger></Style.Triggers></Style>
 <Style TargetType="TextBlock" x:Key="Cell"><Setter Property="VerticalAlignment" Value="Center"/><Setter Property="Foreground" Value="White"/><Setter Property="Margin" Value="8,0"/></Style>
</Window.Resources>
<ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel Margin="24,18">
 <TextBlock Text="TGF 5.0.2    /    GAMING &amp; GERÄTE" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/>
 <TextBlock Text="Cyberpunk 2077" FontWeight="Bold" FontSize="26" Margin="0,4,0,4"/>
 <TextBlock Text="Hier kannst du vorhandene Benchmarkberichte auswerten. TGF startet kein Spiel." Foreground="#C1BFD1" Margin="0,0,0,15"/>
 <TextBlock Text="Drei Aufnahmen vergleichen" FontSize="19" FontWeight="SemiBold" Margin="0,0,0,3"/>
 <TextBlock Text="Wähle die beiden Ausgangsmessungen A und A2 sowie eine Änderung dazwischen. Die drei Ordner brauchen je eine summary.json und frames.csv." Foreground="#BFBDD0"/>
 <Grid Margin="0,10,0,6"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions>
  <StackPanel><TextBlock Text="A · Vorher" Foreground="#B9A4FF" Margin="0,0,0,4"/><ComboBox x:Name="A" DisplayMemberPath="Label" AutomationProperties.Name="Vorher"/></StackPanel>
  <StackPanel Grid.Column="1"><TextBlock Text="B · Änderung" Foreground="#7EE7C6" Margin="0,0,0,4"/><ComboBox x:Name="B" DisplayMemberPath="Label" AutomationProperties.Name="Änderung"/></StackPanel>
  <StackPanel Grid.Column="2"><TextBlock Text="A2 · Kontrolle" Foreground="#B9A4FF" Margin="0,0,0,4"/><ComboBox x:Name="A2" DisplayMemberPath="Label" AutomationProperties.Name="Kontrolllauf"/></StackPanel>
 </Grid>
 <WrapPanel>
  <TextBlock Text="Ziel in FPS" Margin="0,7,10,0"/>
  <TextBox x:Name="Budget" Text="60" Width="68" Padding="8,6" Margin="0,0,15,6" AutomationProperties.Name="Ziel in FPS"/>
  <Button x:Name="Compare" Content="Auswerten" Background="#6B35FF" FontWeight="SemiBold"/>
  <Button x:Name="Browse" Content="Berichtsordner wählen"/>
  <Button x:Name="Export" Content="Vergleich speichern" IsEnabled="False"/>
 </WrapPanel>
 <Border CornerRadius="8" Padding="13,10" Background="#2A223D" Margin="0,6,0,10"><StackPanel>
  <TextBlock x:Name="Verdict" FontWeight="SemiBold" FontSize="15"/>
  <TextBlock x:Name="Info" FontSize="13" Foreground="#CCC3E1" Margin="0,5,0,0"/>
 </StackPanel></Border>
 <DataGrid x:Name="Rows" Height="211" Background="#1B1C26" BorderBrush="#3B3848" HeadersVisibility="Column" AutoGenerateColumns="False" CanUserAddRows="False" IsReadOnly="True" RowHeight="34" RowBackground="#262530" AlternatingRowBackground="#242531" SelectionMode="Single" GridLinesVisibility="Horizontal" HorizontalGridLinesBrush="#303141">
  <DataGrid.Columns>
   <DataGridTextColumn Header="Messwert" Width="*" MinWidth="125" Binding="{Binding Title}" ElementStyle="{StaticResource Cell}"/>
   <DataGridTextColumn Header="Vorher" Width="84" Binding="{Binding Before}" ElementStyle="{StaticResource Cell}"/>
   <DataGridTextColumn Header="Test" Width="84" Binding="{Binding Test}" ElementStyle="{StaticResource Cell}"/>
   <DataGridTextColumn Header="Kontrolle" Width="90" Binding="{Binding Control}" ElementStyle="{StaticResource Cell}"/>
   <DataGridTextColumn Header="Differenz" Width="105" Binding="{Binding Delta}" ElementStyle="{StaticResource Cell}"/>
   <DataGridTextColumn Header="Einordnung" Width="100" Binding="{Binding Signal}" ElementStyle="{StaticResource Cell}"/>
  </DataGrid.Columns>
 </DataGrid>
 <TextBlock Text="Referenz ist der Mittelwert aus A und A2. Die letzte Zeile zeigt die Änderung in Prozentpunkten. Bei p99 und dem Anteil über Budget ist weniger besser. Die Aufnahmen belegen weder Hintergrundlast noch Prozessbindung." Margin="0,10,0,4" FontSize="12" Foreground="#BDBBCE"/>
 <TextBlock Text="SPIELOPTIONEN" FontWeight="SemiBold" FontSize="12" Foreground="#B9A4FF" Margin="0,20,0,8"/>
 <Border CornerRadius="10" Background="#262530" Padding="16">
  <StackPanel>
   <TextBlock Text="Einzelne Grafikoption" FontWeight="SemiBold" FontSize="17"/>
   <WrapPanel Margin="0,10,0,0">
    <ComboBox x:Name="Option" DisplayMemberPath="Label" Width="246" AutomationProperties.Name="Grafikoption"/>
    <TextBlock x:Name="Value" VerticalAlignment="Center" MinWidth="128" Margin="0,0,12,6"/>
    <Button x:Name="Toggle" Content="Ändern" IsEnabled="False"/>
    <Button x:Name="Restore" Content="Ursprung wiederherstellen" IsEnabled="False"/>
    <Button x:Name="Refresh" Content="Einlesen"/>
   </WrapPanel>
   <TextBlock x:Name="Description" Foreground="#C4C1D3" FontSize="13"/>
   <TextBlock x:Name="Feedback" Margin="0,5,0,0" Foreground="#E3BE8A" FontSize="13"/>
  </StackPanel>
 </Border>
</StackPanel></ScrollViewer>
</Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup))
    try {$w=[Windows.Markup.XamlReader]::Load($reader)} finally {$reader.Dispose()}
    if($Owner){$w.Owner=$Owner}
    $area=[Windows.SystemParameters]::WorkArea
    $w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height)
    $w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height
    $ui=@{}
    foreach($n in 'Option','Value','Toggle','Restore','Refresh','Description','Feedback','A','B','A2','Budget','Compare','Browse','Export','Rows','Verdict','Info'){
        $ui[$n]=$w.FindName($n)
        if(-not $ui[$n]){throw "Fehlendes Element $n"}
    }
    $state=@{Worker=$null;Handle=$null;Report=$null;Value=$null;Dir=$script:TGFGameResults;Options=$script:TGFGameSwitches}
    $ui.Option.ItemsSource=@(foreach($k in $state.Options.Keys){[pscustomobject]@{Id=$k;Label=$state.Options[$k]}})
    $describe={
        $item=$ui.Option.SelectedItem
        $ui.Toggle.IsEnabled=$false; $ui.Restore.IsEnabled=$false; $ui.Feedback.Text=''
        $ui.Value.Text='Unbekannt';$ui.Toggle.Content='Ändern'
        $ui.Description.Text=switch ($item.Id) {
            'RayTracedReflections' {'Beeinflusst Spiegelungen auf glänzenden Flächen. Benötigt aktives Raytracing.'}
            'RayTracedLocalShadows' {'Beeinflusst Schatten lokaler Lichtquellen. Benötigt aktives Raytracing.'}
            'RayTracedSunShadows' {'Beeinflusst Sonnenschatten. Benötigt aktives Raytracing.'}
            'FilmGrain' {'Ändert die sichtbare Körnung des Bildes.'}
            'DepthOfField' {'Beeinflusst den Unschärfeeffekt außerhalb des Fokusbereichs.'}
            default {'Ändert den Farbsaum an Bildkanten.'}
        }
        try {
            . $engine
            if(-not (Test-Path -LiteralPath $script:TGFGameSettings -PathType Leaf)){throw 'Keine lokale UserSettings.json. Berichte können unabhängig davon gelesen werden.'}
            $text=Read-TGFGameSettings
            $state.Value=(Get-TGFGameSettingMatch $text $item.Id).Value -eq 'true'
            $ui.Value.Text=if($state.Value){'Eingeschaltet'}else{'Ausgeschaltet'}
            $ui.Toggle.Content=if($state.Value){'Ausschalten'}else{'Einschalten'}
            $held=Test-Path -LiteralPath (Get-TGFGameTrialPath $item.Id)
            $ui.Restore.IsEnabled=$held
            $ui.Toggle.IsEnabled=-not $held
            $ui.Feedback.Text=if($held){'Sicherung vorhanden. Zuerst den Ursprungswert wiederherstellen.'}else{'Änderungen werden erst nach Bestätigung bei geschlossenem Spiel geschrieben.'}
        } catch { $ui.Feedback.Text=$_.Exception.Message }
    }.GetNewClosure()
    $change={
        param([bool]$undo)
        $item=$ui.Option.SelectedItem
        $action=if($undo){$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Restore original'}else{'Ursprung wiederherstellen'})}elseif($state.Value){$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Turn off'}else{'Ausschalten'})}else{$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Turn on'}else{'Einschalten'})}
        $q="$($item.Label) · $action" + [Environment]::NewLine + $(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'UserSettings.json for the current account will be changed. Continue?'}else{'Die Datei UserSettings.json des aktuellen Kontos wird geändert. Fortfahren?'})
        if([Windows.MessageBox]::Show($w,$q,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Graphics setting'}else{'Grafikoption'}),'YesNo','Question','No') -ne 'Yes'){return}
        try{
            . $engine
            if($undo){$null=Set-TGFGameOption -Setting $item.Id -Restore}
            else {$null=Set-TGFGameOption -Setting $item.Id -Enabled (!$state.Value) -Expected $state.Value}
            & $describe
            $ui.Feedback.Text='Wert gespeichert und zurückgelesen. '+$ui.Feedback.Text
        } catch { $msg=$_.Exception.Message; & $describe; $ui.Feedback.Text=$msg }
    }.GetNewClosure()
    $ui.Toggle.Add_Click({& $change $false}.GetNewClosure())
    $ui.Restore.Add_Click({& $change $true}.GetNewClosure())
    $ui.Option.Add_SelectionChanged({& $describe}.GetNewClosure())
    $ui.Refresh.Add_Click({& $describe}.GetNewClosure())
    $clear={
        $state.Report=$null;$ui.Rows.ItemsSource=$null;$ui.Export.IsEnabled=$false
        $ui.Verdict.Text='Drei verschiedene Aufnahmen in zeitlicher Reihenfolge auswählen.'
        $ui.Info.Text='Es werden nur die ausgewählten Dateien gelesen.'
    }.GetNewClosure()
    $list={
        & $clear
        $items=@()
        if(Test-Path -LiteralPath $state.Dir -PathType Container){
            $items=@(foreach($dir in @(Get-ChildItem -LiteralPath $state.Dir -Directory -ErrorAction SilentlyContinue|Where-Object Name -match '^benchmark_\d{4}-\d\d-\d\d_\d\d-\d\d-\d\d$'|Sort-Object Name -Descending|Select-Object -First 100)){
                if((Test-Path -LiteralPath (Join-Path $dir.FullName 'summary.json')) -and (Test-Path -LiteralPath (Join-Path $dir.FullName 'frames.csv'))){
                    [pscustomobject]@{Label=$dir.Name.Substring(10).Replace('_','  ');Path=$dir.FullName}
                }
            })
        }
        foreach($key in 'A','B','A2'){$ui[$key].ItemsSource=$items}
        $template='{0} vollständige Berichtsordner gefunden. Bei Bedarf den übergeordneten Ordner auswählen.'
        $ui.Info.Text=($(if('TgfLanguage' -as [type]){[TgfLanguage]::Text($template)}else{$template}) -f $items.Count)
    }.GetNewClosure()
    $display={
        param($data)
        $titles=@{Fps='Durchschnitt · FPS';OneLow='1 % Low · FPS';TailLow='0,1 % Low · FPS';P99Ms='p99 · ms';AboveBudgetPct='Über Budget · %'}
        $rows=@(foreach($entry in $data.Comparison.Metrics){
            $delta=if($entry.Metric -eq 'AboveBudgetPct'){'{0:+0.00;-0.00;0.00} Pp.' -f $entry.Delta}elseif($null -ne $entry.DeltaPct){'{0:+0.00;-0.00;0.00} %' -f $entry.DeltaPct}else{'–'}
            [pscustomobject]@{Title=$titles[$entry.Metric];Before=('{0:N2}' -f $entry.Before);Test=('{0:N2}' -f $entry.Test);Control=('{0:N2}' -f $entry.Control);Delta=$delta;Signal=$entry.Signal}
        })
        $ui.Rows.ItemsSource=$rows
        $ui.Verdict.Text=$data.Comparison.Verdict
        $changeName=if($data.Comparison.ChangedSettings.Count){$data.Comparison.ChangedSettings[0]}else{'Gleiche gemeldete Optionen'}
        $ui.Info.Text=('{0} · {1} FPS Ziel · A zu A2 {2:N2} % · {3}' -f $data.A.Resolution,$data.A.BudgetFps,$data.Comparison.BaselineDriftPct,$changeName)
        $state.Report=$data;$ui.Export.IsEnabled=$true
    }.GetNewClosure()
    $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[timespan]::FromMilliseconds(150)
    $finish={
        $timer.Stop()
        if($state.Worker){$state.Worker.Dispose();$state.Worker=$null}
        foreach($key in 'Browse','Compare','Budget','A','B','A2'){$ui[$key].IsEnabled=$true}
    }.GetNewClosure()
    $timer.Add_Tick({
        if(-not $state.Worker -or -not $state.Handle.IsCompleted){return}
        try{
            $result=@($state.Worker.EndInvoke($state.Handle))[-1]
            if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
            if(-not $result.Comparison){throw 'Kein vergleichbares Ergebnis.'}
            & $display $result
        }catch{$ui.Verdict.Text=$_.Exception.Message}finally{& $finish}
    }.GetNewClosure())
    $ui.Compare.Add_Click({
        & $clear
        $budget=0
        if(-not [int]::TryParse($ui.Budget.Text,[ref]$budget) -or $budget -lt 1 -or $budget -gt 1000){$ui.Verdict.Text='Ziel von 1 bis 1.000 FPS angeben.';return}
        if(-not $ui.A.SelectedItem -or -not $ui.B.SelectedItem -or -not $ui.A2.SelectedItem){return}
        try{
            foreach($key in 'Browse','Compare','Budget','A','B','A2'){$ui[$key].IsEnabled=$false}
            $ui.Verdict.Text='Framezeiten werden aus den drei lokalen Dateien gelesen …'
            $state.Worker=[PowerShell]::Create()
            $null=$state.Worker.AddScript({
                param($core,$first,$second,$third,$target)
                $ErrorActionPreference='Stop';. $core
                $a=Read-TGFGameBenchmark $first $target
                $b=Read-TGFGameBenchmark $second $target
                $c=Read-TGFGameBenchmark $third $target
                [pscustomobject]@{A=$a;B=$b;A2=$c;Comparison=(Compare-TGFGameBenchmarks $a $b $c)}
            }).AddArgument($engine).AddArgument($ui.A.SelectedItem.Path).AddArgument($ui.B.SelectedItem.Path).AddArgument($ui.A2.SelectedItem.Path).AddArgument($budget)
            $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
        }catch{$ui.Verdict.Text=$_.Exception.Message;& $finish}
    }.GetNewClosure())
    $ui.Browse.Add_Click({
        Add-Type -AssemblyName System.Windows.Forms
        $dialog=New-Object Windows.Forms.FolderBrowserDialog
        try{
            $dialog.Description='Ordner mit den Unterordnern benchmark_JJJJ-MM-TT_HH-MM-SS wählen'
            if($dialog.ShowDialog() -eq 'OK'){$state.Dir=$dialog.SelectedPath;& $list}
        }finally{$dialog.Dispose()}
    }.GetNewClosure())
    $ui.Export.Add_Click({
        if(-not $state.Report){return}
        $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='TGF-Vergleich (*.json)|*.json';$dialog.FileName='TGF-Spielvergleich.json'
        if($dialog.ShowDialog($w)){
            try {$state.Report|ConvertTo-Json -Depth 10 |Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop;$ui.Info.Text='Ergebnis mit Grafikoptionen und Hardwaremodell gespeichert.'}
            catch {$ui.Info.Text=$_.Exception.Message}
        }
    }.GetNewClosure())
    foreach($key in 'A','B','A2'){$ui[$key].Add_SelectionChanged({& $clear}.GetNewClosure())}
    $ui.Budget.Add_TextChanged({& $clear}.GetNewClosure())
    $w.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose()}}.GetNewClosure())
    if($SelfTest){
        try {
            $sample=[pscustomobject]@{Run='A';Fps=80;OneLow=64;TailLow=45;AboveBudgetPct=10;P99Ms=18;DurationSec=60;Frames=4800;BudgetFps=60;Settings=[pscustomobject]@{rayTracedReflections=$true}}
            $b=$sample.PSObject.Copy();$b.Run='B';$b.Fps=90;$b.Settings=[pscustomobject]@{rayTracedReflections=$false}
            $c=$sample.PSObject.Copy();$c.Run='C'
            & $display @{A=$sample;Comparison=(Compare-TGFGameBenchmarks $sample $b $c)}
            if($ui.Rows.Items.Count -ne 5 -or !$ui.Export.IsEnabled){throw 'Offlinevergleich fehlt.'}
            $ui.Budget.Text='90'
            if($ui.Export.IsEnabled){throw 'Veraltetes Ergebnis aktiv.'}
            return @{Success=$true}
        } finally {$w.Close()}
    }
    $ui.Option.SelectedIndex=0
    & $list
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
