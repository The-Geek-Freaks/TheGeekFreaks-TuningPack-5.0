#Requires -Version 5.1
function Show-TGFFileSurvey {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, System.Windows.Forms
    if(-not ('TGF.FileSurvey' -as [type])){
        Add-Type -Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\FileSurvey.cs') -ErrorAction Stop
    }
    $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Dateien prüfen" Width="1040" Height="740" MinHeight="540" MinWidth="745" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#372D50"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,8"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Margin" Value="0,3,8,3"/></Style>
 <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 <Style TargetType="ListView"><Setter Property="Background" Value="#201E29"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderThickness" Value="0"/><Setter Property="SelectionMode" Value="Single"/><Setter Property="VirtualizingPanel.IsVirtualizing" Value="True"/><Setter Property="VirtualizingPanel.VirtualizationMode" Value="Recycling"/></Style>
 <Style TargetType="ListViewItem"><Setter Property="Padding" Value="6,7"/></Style>
 <Style TargetType="TabItem"><Setter Property="Padding" Value="11,8"/><Setter Property="Foreground" Value="#191720"/><Setter Property="Background" Value="#DED8EF"/></Style>
</Window.Resources>
<Grid Margin="22,16"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel>
 <TextBlock Text="TGF 5.0.1    /    WINDOWS" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold"/>
 <TextBlock Text="Wo steckt der Speicherplatz?" FontSize="25" FontWeight="SemiBold" Margin="0,3,0,6"/>
 <TextBlock Text="Wähle einen lokalen Ordner. TGF vergleicht gleich große Dateien per SHA-256 und zählt Hardlinks nur einmal. Die Prüfung verändert keine Dateien." Foreground="#CDC9DE"/>
 <DockPanel Margin="0,12,0,5">
  <Button x:Name="Choose" DockPanel.Dock="Right" Content="Ordner wählen" Margin="8,0,0,0"/>
  <TextBox x:Name="Folder" Background="#242231" Foreground="White" BorderBrush="#5A526B" Padding="8,6" AutomationProperties.Name="Lokaler Ordner"/>
 </DockPanel>
 <WrapPanel>
  <TextBlock Text="Duplikate ab" Margin="0,0,8,0"/>
  <ComboBox x:Name="Threshold" Width="115" Padding="7,5" SelectedIndex="1" VerticalAlignment="Center" Margin="0,0,10,0" AutomationProperties.Name="Mindestgröße"><ComboBoxItem Content="1 B"/><ComboBoxItem Content="1 MiB"/><ComboBoxItem Content="10 MiB"/><ComboBoxItem Content="100 MiB"/></ComboBox>
  <Button x:Name="Scan" Content="Ordner prüfen" Background="#7442C1"/>
  <Button x:Name="Cancel" Content="Abbrechen" IsEnabled="False"/>
  <Button x:Name="PickFile" Content="Sperre einer Datei prüfen"/>
 </WrapPanel>
 <UniformGrid Columns="3" Margin="0,10,0,11">
  <Border Background="#282533" Padding="12,9" CornerRadius="8" Margin="0,0,6,0"><StackPanel><TextBlock Text="Dateien" Foreground="#CDC9DE"/><TextBlock x:Name="Count" Text="–" FontSize="21" FontWeight="SemiBold"/></StackPanel></Border>
  <Border Background="#282533" Padding="12,9" CornerRadius="8" Margin="3,0"><StackPanel><TextBlock Text="Logische Größe" Foreground="#CDC9DE"/><TextBlock x:Name="Total" Text="–" FontSize="21" FontWeight="SemiBold"/></StackPanel></Border>
  <Border Background="#422E62" Padding="12,9" CornerRadius="8" Margin="6,0,0,0"><StackPanel><TextBlock Text="Zusätzliche Kopien" Foreground="#E1D2F8"/><TextBlock x:Name="Extra" Text="–" FontSize="21" FontWeight="SemiBold"/></StackPanel></Border>
 </UniformGrid>
</StackPanel>
<TabControl Grid.Row="1" x:Name="Tabs" Background="#201E29" BorderBrush="#473F58" Padding="3">
 <TabItem Header="Duplikate">
  <ListView x:Name="Copies"><ListView.View><GridView>
   <GridViewColumn Header="Gruppe" Width="76" DisplayMemberBinding="{Binding Group}"/>
   <GridViewColumn Header="Dateien" Width="82" DisplayMemberBinding="{Binding Copies}"/>
   <GridViewColumn Header="Größe" Width="108" DisplayMemberBinding="{Binding Size}"/>
   <GridViewColumn Header="Pfad" Width="530" DisplayMemberBinding="{Binding FullName}"/>
   <GridViewColumn Header="SHA-256" Width="565" DisplayMemberBinding="{Binding Digest}"/>
  </GridView></ListView.View></ListView>
 </TabItem>
 <TabItem Header="Größte Dateien">
  <ListView x:Name="Largest"><ListView.View><GridView>
   <GridViewColumn Header="Größe" Width="120" DisplayMemberBinding="{Binding Size}"/>
   <GridViewColumn Header="Pfad" Width="790" DisplayMemberBinding="{Binding FullName}"/>
  </GridView></ListView.View></ListView>
 </TabItem>
 <TabItem Header="Dateitypen">
  <ListView x:Name="Types"><ListView.View><GridView>
   <GridViewColumn Header="Endung" Width="175" DisplayMemberBinding="{Binding Extension}"/>
   <GridViewColumn Header="Dateien" Width="128" DisplayMemberBinding="{Binding Count}"/>
   <GridViewColumn Header="Größe" Width="150" DisplayMemberBinding="{Binding Size}"/>
   <GridViewColumn Header="Anteil (%)" Width="148" DisplayMemberBinding="{Binding Percent}"/>
  </GridView></ListView.View></ListView>
 </TabItem>
 <TabItem Header="Offene Datei"><DockPanel>
  <TextBlock DockPanel.Dock="Top" x:Name="Resource" Foreground="#DACBFF" Margin="10" Text="Datei über die Schaltfläche oben oder aus einem Ergebnis auswählen."/>
  <ListView x:Name="Locks"><ListView.View><GridView>
   <GridViewColumn Header="PID" Width="100" DisplayMemberBinding="{Binding Pid}"/>
   <GridViewColumn Header="Programm" Width="320" DisplayMemberBinding="{Binding Name}"/>
   <GridViewColumn Header="Dienst" Width="285" DisplayMemberBinding="{Binding Service}"/>
  </GridView></ListView.View></ListView>
 </DockPanel></TabItem>
</TabControl>
<StackPanel Grid.Row="2" Margin="0,8,0,0">
 <TextBlock x:Name="Status" Text="Maximal 100.000 Einträge und 20 GiB Hashdaten. Verknüpfte Ordner und Cloud-Platzhalter werden übersprungen." Foreground="#CBB6FF"/>
 <WrapPanel Margin="0,6,0,3">
  <Button x:Name="Reveal" Content="Im Explorer zeigen" IsEnabled="False"/>
  <Button x:Name="Inspect" Content="Sperre prüfen" IsEnabled="False"/>
  <Button x:Name="Save" Content="Bericht mit Pfaden speichern" IsEnabled="False"/>
 </WrapPanel>
 <TextBlock Text="Die Größen beziehen sich auf Dateiinhalte. Der tatsächlich belegte Platz kann abweichen. TGF löscht nichts und beendet keine Programme." FontSize="12" Foreground="#C6C1D8"/>
</StackPanel>
</Grid></Window>
'@
    $reader=[Xml.XmlNodeReader]::new([xml]$xaml)
    try{$window=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){$window.Owner=$Owner}
    $ui=@{}
    foreach($match in [regex]::Matches($xaml,'x:Name="(\w+)"')){
        $name=$match.Groups[1].Value
        $ui[$name]=$window.FindName($name)
        if(-not $ui[$name]){throw "File view control missing: $name"}
    }
    $state=@{Task=$null;Scan=$null;Report=$null;Summary='';Path=''}
    $timer=[Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[TimeSpan]::FromMilliseconds(250)
    function Get-TGFSelectedFile {
        if($ui.Tabs.SelectedIndex -eq 0){return $ui.Copies.SelectedItem.FullName}
        if($ui.Tabs.SelectedIndex -eq 1){return $ui.Largest.SelectedItem.FullName}
        if($ui.Tabs.SelectedIndex -eq 3 -and $state.Path){return $state.Path}
        return $null
    }
    function Update-TGFFileButtons {
        $busy=$null -ne $state.Task
        foreach($key in 'Choose','Scan','PickFile','Threshold','Folder'){$ui[$key].IsEnabled=-not $busy}
        $ui.Cancel.IsEnabled=$busy -and $null -ne $state.Scan
        $ui.Save.IsEnabled=-not $busy -and $null -ne $state.Report
        $ui.Inspect.IsEnabled=$ui.Reveal.IsEnabled=-not $busy -and [bool](Get-TGFSelectedFile)
    }
    function Show-TGFFileUsers([string]$file){
        if(-not $file -or $state.Task){return}
        $ui.Locks.ItemsSource=$null;$ui.Resource.Text=$file;$state.Path=$file
        $ui.Tabs.SelectedIndex=3
        $state.Task=[TGF.FileUsers]::Query($file)
        $ui.Status.Text=& $tr 'Windows prüft, welche Programme auf die Datei zugreifen…'
        Update-TGFFileButtons
        $timer.Start()
    }
    $ui.Tabs.Add_SelectionChanged({
        Update-TGFFileButtons
        if(-not $state.Task -and $ui.Tabs.SelectedIndex -ne 3 -and $state.Summary){$ui.Status.Text=$state.Summary}
    })
    if($SelfTest){
        try{
            $ui.Largest.ItemsSource=@([pscustomobject]@{FullName='fixture';Size='1 KiB'})
            $ui.Tabs.SelectedIndex=1;$ui.Largest.SelectedIndex=0;Update-TGFFileButtons
            return @{Success=($ui.Tabs.Items.Count -eq 4 -and $ui.Inspect.IsEnabled -and -not $ui.Save.IsEnabled -and (Get-TGFSelectedFile) -eq 'fixture')}
        }finally{$window.Close()}
    }
    $ui.Choose.Add_Click({
        $dialog=[Windows.Forms.FolderBrowserDialog]::new()
        try{
            $dialog.ShowNewFolderButton=$false
            $dialog.Description=& $tr 'Lokalen Ordner für die Analyse wählen'
            if($dialog.ShowDialog() -eq 'OK'){$ui.Folder.Text=$dialog.SelectedPath}
        }finally{$dialog.Dispose()}
    })
    $ui.Scan.Add_Click({
        if($state.Task){return}
        if(-not $ui.Folder.Text.Trim()){$ui.Status.Text=& $tr 'Bitte zuerst einen lokalen Ordner wählen.';return}
        $state.Report=$null;$state.Summary='';$state.Path=''
        foreach($k in 'Copies','Largest','Types','Locks'){$ui[$k].ItemsSource=$null}
        $ui.Resource.Text='';$ui.Tabs.SelectedIndex=0
        foreach($k in 'Count','Total','Extra'){$ui[$k].Text='–'}
        try{
            $minimum=@(1,1MB,10MB,100MB)[$ui.Threshold.SelectedIndex]
            $state.Scan=[TGF.FileSurvey]::new($ui.Folder.Text.Trim(),$minimum)
            $state.Task=$state.Scan.Start()
            Update-TGFFileButtons
            $timer.Start()
        }catch{$state.Scan=$null;$state.Task=$null;Update-TGFFileButtons;$ui.Status.Text=$_.Exception.Message}
    })
    $ui.Cancel.Add_Click({if($state.Scan){$state.Scan.Cancel();$ui.Cancel.IsEnabled=$false}})
    $ui.PickFile.Add_Click({
        $dialog=[Microsoft.Win32.OpenFileDialog]::new()
        $dialog.DereferenceLinks=$false
        if($dialog.ShowDialog()){Show-TGFFileUsers $dialog.FileName}
    })
    $ui.Inspect.Add_Click({Show-TGFFileUsers (Get-TGFSelectedFile)})
    $ui.Reveal.Add_Click({
        try{
            $file=[TGF.FileUsers]::CheckFile((Get-TGFSelectedFile))
            Start-Process -FilePath (Join-Path $env:SystemRoot 'explorer.exe') -ArgumentList ('/select,"'+$file+'"') -ErrorAction Stop
        }catch{$ui.Status.Text=& $tr $_.Exception.GetBaseException().Message}
    })
    $ui.Save.Add_Click({
        if(-not $state.Report){return}
        $dialog=[Microsoft.Win32.SaveFileDialog]::new()
        $dialog.FileName='TGF-Files-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json'
        $dialog.Filter='JSON|*.json';$dialog.DefaultExt='.json'
        if(-not $dialog.ShowDialog()){return}
        try{
            $bytes=[Text.Encoding]::UTF8.GetBytes(($state.Report|ConvertTo-Json -Depth 6))
            $stream=[IO.File]::Open($dialog.FileName,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
            $ui.Status.Text=(& $tr 'Gespeichert')+'   ·   '+$dialog.FileName
        }catch{$ui.Status.Text=$_.Exception.Message}
    })
    $timer.Add_Tick({
        if(-not $state.Task.IsCompleted){
            if($state.Scan){$ui.Status.Text=(& $tr 'Einträge geprüft')+" $($state.Scan.Visited)   ·   SHA-256 $($state.Scan.Computed)"}
            return
        }
        $timer.Stop()
        try{
            $r=$state.Task.GetAwaiter().GetResult()
            if($state.Scan){
                $state.Report=$r
                $ui.Copies.ItemsSource=$r.Duplicates;$ui.Largest.ItemsSource=$r.Largest;$ui.Types.ItemsSource=$r.Types
                $ui.Count.Text='{0:N0}' -f $r.Files
                $ui.Total.Text=[TGF.FileSurvey]::SizeText($r.Bytes)
                $ui.Extra.Text=[TGF.FileSurvey]::SizeText($r.ExtraBytes)
                $state.Summary=(& $tr 'Gruppen')+" $($r.Groups)   ·   SHA-256 $($r.Hashed)   ·   Hardlinks $($r.HardLinks)   ·   "+(& $tr 'Übersprungen')+" $($r.Skipped)   ·   "+('{0:N1} s' -f ($r.Milliseconds/1000))
                if($r.Limited){$state.Summary+='   ·   '+(& $tr 'Grenze erreicht. Ergebnis unvollständig.')}
                if($r.Files -gt 200){$state.Summary+='   ·   '+(& $tr 'Die Größenliste zeigt die ersten 200 Dateien.')}
                $ui.Status.Text=$state.Summary
                if(-not $r.Groups){$ui.Tabs.SelectedIndex=1}
            }else{
                $ui.Locks.ItemsSource=$r.Users
                $ui.Status.Text=if($r.Users.Length){& $tr 'Windows meldet diese Programme. Speichere offene Arbeit vor dem Schließen.'}
                    else{& $tr 'Windows meldet keine Programme. Der Zugriff kann trotzdem eingeschränkt sein.'}
                if($r.RebootReasons){$ui.Status.Text+="   ·   Restart Manager $($r.RebootReasons)"}
            }
        }catch{
            $cause=$_.Exception.GetBaseException()
            $ui.Status.Text=if($cause -is [OperationCanceledException]){& $tr 'Abgebrochen'}else{& $tr $cause.Message}
        }finally{
            $state.Task.Dispose();$state.Task=$null;$state.Scan=$null
            Update-TGFFileButtons
        }
    })
    $window.Add_Closed({$timer.Stop();if($state.Scan){$state.Scan.Cancel()}})
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
