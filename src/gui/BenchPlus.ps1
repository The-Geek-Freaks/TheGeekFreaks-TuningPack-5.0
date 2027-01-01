#Requires -Version 5.1
function Show-TGFBenchPlus {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework
    $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\BenchPlus.ps1'
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Praxistests" Width="940" Height="660" MinWidth="760" MinHeight="560" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner"><Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#433563"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderBrush" Value="#625882"/></Style></Window.Resources><Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.1    /    MESSEN" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Praxistests" FontSize="25" FontWeight="Bold" Margin="0,5,0,14"/><WrapPanel Margin="0,0,0,10">
<TextBlock Text="Version" VerticalAlignment="Center"/><ComboBox Name="FFmpeg" Width="212" Padding="8,4" Margin="9,0" DisplayMemberPath="Label" AutomationProperties.Name="FFmpeg-Version"/>
<Button Name="Choose" Content="ffmpeg.exe auswählen" Padding="10,5" Margin="0,0,16,0"/>
<TextBlock Text="Encoder" VerticalAlignment="Center"/><ComboBox Name="Encoder" Width="144" Padding="8,4" Margin="9,0" AutomationProperties.Name="Videoencoder"/>
</WrapPanel>
<TextBlock Text="4K und 8K verwenden ein lokales Testbild. Der Test zeichnet weder Bildschirm noch Mikrofon auf." TextWrapping="Wrap" Foreground="#C5C4D8" Margin="0,0,0,14"/>
</StackPanel><ScrollViewer Grid.Row="1" MaxHeight="175" VerticalScrollBarVisibility="Auto"><WrapPanel><Button x:Name="Compress" Content="Deflate messen" Padding="14,8" Margin="0,0,8,8"/><Button x:Name="Boot" Content="Startverlauf lesen" Padding="14,8" Margin="0,0,8,8"/><Button x:Name="Encoders" Content="FFmpeg-Encoder prüfen" Padding="14,8" Margin="0,0,8,8"/></WrapPanel></ScrollViewer><TextBox x:Name="Output" Grid.Row="2" Background="#262530" Foreground="White" BorderThickness="0" Padding="14" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/><TextBlock x:Name="Status" Grid.Row="3" Text="Messung startet erst nach Auswahl." Margin="0,12,0,0" Foreground="#B9A4FF"/></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml)); try {$window=[Windows.Markup.XamlReader]::Load($reader)} finally {$reader.Dispose()}
    if($Owner){$window.Owner=$Owner}
    $ui=@{}; foreach($name in 'Compress','Boot','Encoders','Output','Status','FFmpeg','Encoder','Choose'){$ui[$name]=$window.FindName($name)}
    . $core
    $ui.Encoder.ItemsSource=@('libx264','h264_nvenc','hevc_nvenc','h264_amf','h264_qsv')
    $ui.Encoder.SelectedIndex=0
    foreach ($app in @(Get-TGFVideoTools)) { $null=$ui.FFmpeg.Items.Add($app) }
    if ($ui.FFmpeg.Items.Count) { $ui.FFmpeg.SelectedIndex=0 }
    $ui.Choose.Add_Click({
        $dialog=[Microsoft.Win32.OpenFileDialog]::new()
        $dialog.Filter='FFmpeg|ffmpeg.exe'
        if ($dialog.ShowDialog($window)) {
            $entry=[pscustomobject]@{Label='Eigene FFmpeg-Version'; Path=(Resolve-TGFVideoTool $dialog.FileName)}
            $null=$ui.FFmpeg.Items.Add($entry)
            $ui.FFmpeg.SelectedItem=$entry
        }
    })
    $panel=$ui.Compress.Parent
    foreach($action in @(@{Name='Memory';Text='RAM messen'},@{Name='Disk1';Text='Datenträger QD1'},@{Name='Disk32';Text='Datenträger QD32'},@{Name='Direct1';Text='Direkt QD1'},@{Name='Direct32';Text='Direkt QD32'},@{Name='Encode4';Text='4K Encoder'},@{Name='Encode8';Text='8K Encoder'},@{Name='Rate';Text='Aufnahmebedarf'},@{Name='Recording';Text='Aufnahmeordner testen'},@{Name='App';Text='App-Start'})) {
        $button=[Windows.Controls.Button]::new();$button.Content=$action.Text;$button.Margin='0,0,8,8';$button.Padding='14,8';$button.Tag=$action.Name;$null=$panel.Children.Add($button);$ui[$action.Name]=$button
    }
    if($SelfTest){if(-not $ui.Compress -or -not $ui.Output){throw 'Controls fehlen'}; $window.Close();return @{Success=$true}}
    $ui.Output.Text=@(
        'Deflate misst das Packen und Entpacken mit anschließender Datenprüfung.'
        'RAM vergleicht drei Blockgrößen. Zugriffszeiten enthalten den Laufzeitaufwand.'
        ''
        'Datenträger verwendet gepufferte Zugriffe. Direkt umgeht den Windows-Dateicache.'
        'QD1 / QD32 stehen für die angeforderte Anzahl paralleler Operationen.'
        'Die Testdatei wird neu angelegt und danach entfernt.'
        ''
        'Für Video die FFmpeg-Version und den Encoder wählen. Der Encoder muss zum Treiber passen.'
        'App-Start öffnet die ausgewählte Anwendung erst nach Bestätigung.'
    ) -join [Environment]::NewLine
    $state=@{Worker=$null;Handle=$null}; $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
    $keys=@('Compress','Boot','Encoders','Memory','Disk1','Disk32','Direct1','Direct32','Encode4','Encode8','Rate','Recording','App','FFmpeg','Encoder','Choose')
    $start={param($operation,$argument) if($state.Worker){return}; $state.Operation=$operation;$ui.Status.Text='Läuft …';foreach($key in $keys){$ui[$key].IsEnabled=$false};$state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($core,$operation,$argument,$ffmpeg) . $core; . (Join-Path (Split-Path -Parent $core) "BenchPlusDirect.ps1"); switch($operation){ compression {Invoke-TGFCompressionBenchmark}; boot {Get-TGFBenchPlusBootEvents -Count 20 -Summary}; encoder {Get-TGFBenchPlusEncoders -FFmpegPath $ffmpeg}; Memory {Invoke-TGFMemorySweep}; Disk1 {Invoke-TGFDiskBench -Directory $env:TEMP -QueueDepth 1}; Disk32 {Invoke-TGFDiskBench -Directory $env:TEMP -QueueDepth 32}; Direct1 {Invoke-TGFDirectDisk -Directory $argument -QueueDepth 1}; Direct32 {Invoke-TGFDirectDisk -Directory $argument -QueueDepth 32}; Encode4 {Invoke-TGFEncoderBench -FFmpegPath $ffmpeg -Encoder $argument}; Encode8 {Invoke-TGFEncoderBench -FFmpegPath $ffmpeg -Encoder $argument -Resolution 7680x4320}; Rate {Get-TGFRecordingRequirement -MegabitsPerSecond ([double]$argument)}; Recording {Invoke-TGFRecordingDiskTest -Directory $argument.Directory -BitrateMbps $argument.Bitrate}; App {Invoke-TGFAppStartupBenchmark -Executable $argument} }').AddArgument($core).AddArgument($operation).AddArgument($argument).AddArgument($ui.FFmpeg.SelectedItem.Path);$state.Handle=$state.Worker.BeginInvoke();$timer.Start()}.GetNewClosure()
    $timer.Add_Tick({if(-not $state.Handle.IsCompleted){return};$timer.Stop();try {$result=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]};if($state.Operation -eq 'Recording' -and $result.Count){$r=$result[-1];$history=for($i=0;$i -lt $r.SamplesMiBs.Count;$i++){ '{0,3} MiB   {1,8:N2} MiB/s' -f ($i+1),$r.SamplesMiBs[$i] };$ui.Output.Text=@("Aufnahmetest · $($r.BitrateMbps) Mbit/s","$($r.WrittenMiB) MiB in $($r.ElapsedSeconds) s · $($r.LimitReason)","Schreibrate gesamt $($r.SustainedMiBs) MiB/s · Minimum $($r.MinimumMiBs) MiB/s · Mittel der Intervalle $($r.AverageIntervalMiBs) MiB/s","Bedarf $($r.RequiredMiBs) MiB/s · Reserve am Minimum $($r.MinimumReservePercent) %",'', $r.Note,'','Verlauf je 1 MiB inklusive Flush') + $history -join [Environment]::NewLine}else{$ui.Output.Text=if ($result.Count) { ($result | Format-List | Out-String) } else { 'Keine auswertbaren Daten verfügbar.' }};$ui.Status.Text='Abgeschlossen.'}catch{$ui.Status.Text="Fehler: $_"}finally{$state.Worker.Dispose();$state.Worker=$null;foreach($key in $keys){$ui[$key].IsEnabled=$true}}}.GetNewClosure())
    $ui.Compress.Add_Click({& $start 'compression'}.GetNewClosure());$ui.Boot.Add_Click({& $start 'boot'}.GetNewClosure());$ui.Encoders.Add_Click({& $start 'encoder'}.GetNewClosure())
    foreach($name in 'Memory','Disk1','Disk32'){$ui[$name].Add_Click({& $start $this.Tag}.GetNewClosure())}
    foreach($name in 'Direct1','Direct32'){$ui[$name].Add_Click({Add-Type -AssemblyName System.Windows.Forms;$dialog=[Windows.Forms.FolderBrowserDialog]::new();try{$dialog.Description='Ordner für eine temporäre 32-MiB-Testdatei auswählen';if($dialog.ShowDialog() -eq 'OK'){& $start $this.Tag $dialog.SelectedPath}}finally{$dialog.Dispose()}}.GetNewClosure())}
    foreach ($name in 'Encode4','Encode8') {
        $ui[$name].Add_Click({ & $start $this.Tag ([string]$ui.Encoder.SelectedItem) }.GetNewClosure())
    }
    $ui.Rate.Add_Click({Add-Type -AssemblyName Microsoft.VisualBasic;$rate=[Microsoft.VisualBasic.Interaction]::InputBox('Bitrate in Mbit/s','Aufnahmebedarf','100');if($rate -match '^\d+(\.\d+)?$'){& $start 'Rate' $rate}}.GetNewClosure())
    $ui.Recording.Add_Click({Add-Type -AssemblyName Microsoft.VisualBasic,System.Windows.Forms;$rate=[Microsoft.VisualBasic.Interaction]::InputBox('Geplante Bitrate in Mbit/s','Aufnahmeordner testen','100');$bitrate=0.0;if(-not [double]::TryParse($rate,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::CurrentCulture,[ref]$bitrate) -or $bitrate -lt 1 -or $bitrate -gt 100000){$ui.Status.Text='Bitte eine Bitrate zwischen 1 und 100000 Mbit/s eingeben.';return};$dialog=[Windows.Forms.FolderBrowserDialog]::new();try{$dialog.Description='Aufnahmeordner für kurze Schreibprobe wählen';if($dialog.ShowDialog() -eq 'OK'){& $start 'Recording' @{Directory=$dialog.SelectedPath;Bitrate=$bitrate}}}finally{$dialog.Dispose()}}.GetNewClosure())
    $ui.App.Add_Click({$dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='Anwendungen (*.exe)|*.exe';if($dialog.ShowDialog($window)){if([Windows.MessageBox]::Show($(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Launch this application?`n$($dialog.FileName)"}else{"Diese Anwendung starten?`n$($dialog.FileName)"}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Startup time'}else{'Startzeit'}),'YesNo','Question') -eq 'Yes'){& $start 'App' $dialog.FileName}}}.GetNewClosure())
    $window.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose()}}.GetNewClosure());$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
