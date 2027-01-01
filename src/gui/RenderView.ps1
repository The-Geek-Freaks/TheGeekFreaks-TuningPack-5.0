#Requires -Version 5.1
function Show-TGFRenderView {
    param($Owner, [switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Title="TGF Render-Benchmark" Width="760" Height="650" MinWidth="600" MinHeight="500" WindowStartupLocation="CenterOwner" Background="#0D0D0F" Foreground="#F4F6FF" FontFamily="Segoe UI">
 <Grid Margin="22"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <StackPanel><TextBlock Text="TGF 5.0.1    /    MESSEN" FontSize="11" Foreground="#C4A0FF" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Direct3D 11 · Renderprüfung" FontSize="23" FontWeight="SemiBold"/><TextBlock Text="Hardwarebenchmark oder WARP-Softwaretest auswählen" Foreground="#B0B3C2" Margin="0,6,0,14"/></StackPanel>
  <Border Grid.Row="1" Background="#080D16" CornerRadius="8" Padding="4"><Image Name="Preview" Stretch="Uniform"/></Border>
  <TextBlock Name="Result" Grid.Row="2" Text="Bereit für die Messung" FontSize="18" Margin="0,16,0,4" TextWrapping="Wrap"/>
  <TextBlock Name="Detail" Grid.Row="3" Text="Die Vorschau zeigt das zuletzt gerenderte Bild. Die FPS gelten nur für diese Szene." Foreground="#CDCBD8" TextWrapping="Wrap" Margin="0,0,0,16"/>
  <WrapPanel Grid.Row="4"><ComboBox Name="RenderMode" SelectedIndex="0" Width="245" Margin="0,0,10,5"><ComboBoxItem Content="GPU · Hardwarebenchmark" Tag="Hardware"/><ComboBoxItem Content="WARP · Software-Funktionstest" Tag="WarpCheck"/></ComboBox><Button Name="Run" Content="Auswahl starten" HorizontalAlignment="Left" Padding="18,9" Background="#812DE0" Foreground="White" BorderThickness="0"/></WrapPanel>
 </Grid>
</Window>
"@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml))
    try { $window=[Windows.Markup.XamlReader]::Load($reader) } finally { $reader.Dispose() }
    if ($Owner) { $window.Owner=$Owner }
    $window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $button=$window.FindName('Run'); $mode=$window.FindName('RenderMode'); $label=$window.FindName('Result'); $detail=$window.FindName('Detail'); $preview=$window.FindName('Preview')
    $state=@{ Worker=$null; Handle=$null; Mode='Hardware'; Cancel=[hashtable]::Synchronized(@{CancelRequested=$false}) }
    $module=Join-Path (Split-Path $PSScriptRoot -Parent) 'core\RenderBench.ps1'
    $timer=[Windows.Threading.DispatcherTimer]::new(); $timer.Interval=[TimeSpan]::FromMilliseconds(100)
    $timer.Add_Tick({
        if (-not $state.Handle.IsCompleted) { return }
        $timer.Stop()
        try {
            $data=@($state.Worker.EndInvoke($state.Handle)) | Select-Object -Last 1
            if (-not $data.Success) { throw $data.Error }
            $bytes=[Convert]::FromBase64String($data.FrameBase64)
            $bitmap=[Windows.Media.Imaging.BitmapSource]::Create($data.FrameWidth,$data.FrameHeight,96,96,[Windows.Media.PixelFormats]::Bgra32,$null,$bytes,$data.FrameWidth*4)
            $bitmap.Freeze(); $preview.Source=$bitmap
            if($state.Mode -eq 'WarpCheck'){
                $label.Text='WARP-Funktionstest bestanden'
                $detail.Text="Microsoft WARP · CPU-Software-Rasterung · $($data.Resolution) · $($data.ColoredPixels) farbige Pixel. Kein GPU-Benchmark und keine Ranglistenwertung."
            }else{
                $label.Text=('{0:N2} FPS · {1:N3} ms pro Bild' -f $data.FramesPerSecond,$data.Milliseconds)
                $detail.Text="$($data.GPUName) · $($data.Resolution) · Median aus $($data.Samples) Messungen mit je $($data.FramesPerBatch) Bildern. Synthetische Szene, kein Spiele-FPS."
            }
        } catch { $label.Text='Messung nicht verfügbar'; $detail.Text=$_.Exception.Message }
        finally { $state.Worker.Dispose(); $state.Worker=$null; $state.Handle=$null; $button.IsEnabled=$true; $mode.IsEnabled=$true; $button.Content='Erneut starten' }
    }.GetNewClosure())
    $button.Add_Click({
        $state.Mode=[string]$mode.SelectedItem.Tag
        if($state.Mode -notin 'Hardware','WarpCheck'){$label.Text='Bitte eine Prüfart auswählen.';return}
        $button.IsEnabled=$false; $mode.IsEnabled=$false; $label.Text='Prüfung läuft …'; $detail.Text=if($state.Mode -eq 'WarpCheck'){'WARP rendert ein einzelnes Bild auf der CPU.'}else{'Die GPU rendert die Szene außerhalb des Bildschirms.'}
        $state.Cancel.CancelRequested=$false
        $state.Worker=[PowerShell]::Create()
        [void]$state.Worker.AddScript('param($module,$cancel,$mode) . $module; Invoke-TGFRenderBench -CancelState $cancel -Mode $mode').AddArgument($module).AddArgument($state.Cancel).AddArgument($state.Mode)
        $state.Handle=$state.Worker.BeginInvoke(); $timer.Start()
    }.GetNewClosure())
    $window.Add_Closing({ if ($state.Worker) { $state.Cancel.CancelRequested=$true } }.GetNewClosure())
    $window.Add_Closed({ if ($state.Worker) { $timer.Stop(); $state.Worker.Stop(); $state.Worker.Dispose(); $state.Worker=$null } }.GetNewClosure())
    if ($SelfTest) { if($mode.Items.Count -ne 2 -or $mode.SelectedItem.Tag -ne 'Hardware'){throw 'Render-Auswahl unvollständig'}; $window.ShowActivated=$false; $window.Opacity=0; $window.ShowInTaskbar=$false; $window.Show(); $window.Close(); return @{Success=$true} }
    [void]$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
