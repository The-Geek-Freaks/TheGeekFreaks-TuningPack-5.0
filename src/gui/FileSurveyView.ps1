#Requires -Version 5.1
function ConvertTo-TGFFileTypeSummary {
    param($Report)
    if(!$Report){throw 'Kein Bericht vorhanden.'}
    [ordered]@{format='tgf-filesurvey-types-v1';logicalBytes=$Report.Bytes;files=$Report.Files;limited=$Report.Limited;skipped=$Report.Skipped;types=@($Report.Types|Select-Object Extension,Count,Bytes,Percent)}
}
function Show-TGFFileSurvey {
    param($Owner,[switch]$SelfTest,$SelfTestReport)
    Add-Type -AssemblyName PresentationFramework, System.Windows.Forms
    if(-not ('TGF.FileSurvey' -as [type])){
        Add-Type -Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\FileSurvey.cs') -ErrorAction Stop
    }
    $tr={param([string]$text) if('TgfLanguage' -as [type]){[TgfLanguage]::Text($text)}else{$text}}
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Dateien prüfen" Width="1040" Height="740" MinHeight="540" MinWidth="745" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#372D50"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,8"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Margin" Value="0,3,8,3"/></Style>
 <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="VerticalAlignment" Value="Center"/></Style>
 <Style TargetType="ListView"><Setter Property="Background" Value="#201E29"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderThickness" Value="0"/><Setter Property="SelectionMode" Value="Single"/><Setter Property="VirtualizingPanel.IsVirtualizing" Value="True"/><Setter Property="VirtualizingPanel.VirtualizationMode" Value="Recycling"/></Style>
 <Style TargetType="ListViewItem"><Setter Property="Padding" Value="6,7"/></Style>
 <Style TargetType="TabItem"><Setter Property="Padding" Value="11,8"/><Setter Property="Foreground" Value="#191720"/><Setter Property="Background" Value="#DED8EF"/></Style>
</Window.Resources>
<Grid Margin="22,16"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel>
 <TextBlock Text="TGF 5.0.2    /    WINDOWS" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold"/>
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
 <TabItem Header="Speicherkarte"><Grid Margin="8"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <DockPanel><Button x:Name="MapUp" Content="Eine Ebene zurück" DockPanel.Dock="Right" IsEnabled="False"/><TextBlock x:Name="MapPath" Text="Zuerst Ordner prüfen" TextTrimming="CharacterEllipsis"/></DockPanel>
  <Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="2*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
   <Canvas x:Name="MapCanvas" Background="#17151E" ClipToBounds="True" Margin="0,8,8,8" AutomationProperties.Name="Speicherkarte"/>
   <ListView Grid.Column="1" x:Name="MapList" Margin="0,8,0,8" AutomationProperties.Name="Dateien und Ordner"><ListView.View><GridView><GridViewColumn Header="Name" DisplayMemberBinding="{Binding Name}" Width="175"/><GridViewColumn Header="Größe" DisplayMemberBinding="{Binding Size}" Width="100"/></GridView></ListView.View></ListView>
  </Grid><StackPanel Grid.Row="2"><TextBlock Text="Flächen entsprechen der logischen Dateigröße. Die Karte zeigt höchstens 100 größte Einträge dieser Ebene; weitere und Nullgrößen stehen in der Liste. Leere Ordner erscheinen nicht." Foreground="#CDC9DE"/><WrapPanel><TextBlock Text="Dateityp" Margin="0,0,8,0"/><ComboBox x:Name="MapType" Width="120" Padding="6" AutomationProperties.Name="Dateitypfilter"/><TextBox x:Name="MapSearch" Width="130" Margin="8,0" Padding="5" AutomationProperties.Name="Name filtern"/><ComboBox x:Name="MapSort" Width="125" SelectedIndex="0" AutomationProperties.Name="Sortierung"><ComboBoxItem Content="Größe"/><ComboBoxItem Content="Name"/></ComboBox><Button x:Name="MapOpen" Content="Ordner öffnen" IsEnabled="False"/><Button x:Name="MapExport" Content="Typübersicht exportieren" IsEnabled="False"/></WrapPanel></StackPanel>
 </Grid></TabItem>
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
    $state=@{Task=$null;Scan=$null;Report=$null;Summary='';Path='';MapPath='';MapEntries=@();MapHit=@()}
    function Update-TGFMap {
        if(!$state.Report -or !$state.MapPath){return}
        $type=if($ui.MapType.SelectedIndex -gt 0){[string]$ui.MapType.SelectedItem}else{''}
        $query=$ui.MapSearch.Text.Trim()
        $allEntries=@([TGF.FileSurvey]::MapChildren($state.Report,$state.MapPath,$type)|Where-Object {!$query -or $_.Name.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0})
        $state.MapEntries=if($ui.MapSort.SelectedIndex -eq 1){@($allEntries|Sort-Object Name)}else{$allEntries}
        $drawEntries=@($allEntries|Select-Object -First 100)
        $ui.MapPath.Text=$state.MapPath;$ui.MapList.ItemsSource=$state.MapEntries
        $ui.MapUp.IsEnabled=($state.MapPath.TrimEnd('\') -ine $state.Report.Root.TrimEnd('\'))
        $ui.MapCanvas.Children.Clear();$state.MapHit=@()
        $width=$ui.MapCanvas.ActualWidth;$height=$ui.MapCanvas.ActualHeight
        $sum=($allEntries|Measure-Object -Property Bytes -Sum).Sum
        if($width -lt 1 -or $height -lt 1 -or !$sum){return}
        $x=0.0;$y=0.0;$remainingW=$width;$remainingH=$height;$remainingBytes=[double]$sum
        $drawing=[Windows.Media.DrawingGroup]::new();$context=$drawing.Open();$pen=[Windows.Media.Pen]::new([Windows.Media.Brushes]::Black,1)
        $colors=@('#6245A6','#346F85','#A05A5B','#558268','#8C694B','#664D86')
        try{for($i=0;$i -lt $drawEntries.Count;$i++){
            $item=$drawEntries[$i];if($item.Bytes -le 0){continue}
            if($remainingBytes -le 0 -or $remainingW -le 0 -or $remainingH -le 0){break}
            $ratio=[Math]::Min(1.0,[double]$item.Bytes/$remainingBytes)
            if($remainingW -ge $remainingH){$w=$remainingW*$ratio;$h=$remainingH}else{$w=$remainingW;$h=$remainingH*$ratio}
            if($w -le 0 -or $h -le 0){continue}
            $rect=[Windows.Rect]::new($x,$y,$w,$h);$brush=[Windows.Media.BrushConverter]::new().ConvertFromString($colors[$i%$colors.Count]);$context.DrawRectangle($brush,$pen,$rect)
            if($w -ge 60 -and $h -ge 25){$label=[Windows.Media.FormattedText]::new($item.Name,[Globalization.CultureInfo]::CurrentUICulture,[Windows.FlowDirection]::LeftToRight,[Windows.Media.Typeface]::new('Segoe UI'),12,[Windows.Media.Brushes]::White);$label.MaxTextWidth=[Math]::Max(1,$w-8);$label.MaxTextHeight=[Math]::Max(1,$h-8);$label.Trimming='CharacterEllipsis';$context.DrawText($label,[Windows.Point]::new($x+4,$y+4))}
            $state.MapHit+=@([pscustomobject]@{Rect=$rect;Item=$item})
            if($remainingW -ge $remainingH){$x+=$w;$remainingW-=$w}else{$y+=$h;$remainingH-=$h};$remainingBytes-=[double]$item.Bytes
        }
        if($remainingBytes -gt 0 -and $remainingW -gt 0 -and $remainingH -gt 0){$rect=[Windows.Rect]::new($x,$y,$remainingW,$remainingH);$context.DrawRectangle([Windows.Media.Brushes]::SlateGray,$pen,$rect);$state.MapHit+=@([pscustomobject]@{Rect=$rect;Item=$null})}
        }finally{$context.Close()}
        $image=[Windows.Controls.Image]::new();$image.Source=[Windows.Media.DrawingImage]::new($drawing);$image.Width=$width;$image.Height=$height;$image.Stretch='Fill';$image.IsHitTestVisible=$false;[void]$ui.MapCanvas.Children.Add($image)
    }
    $ui.MapType.Add_SelectionChanged({Update-TGFMap})
    $mapSearchTimer=[Windows.Threading.DispatcherTimer]::new();$mapSearchTimer.Interval=[TimeSpan]::FromMilliseconds(250)
    $mapSearchTimer.Add_Tick({$mapSearchTimer.Stop();Update-TGFMap})
    $ui.MapSearch.Add_TextChanged({$mapSearchTimer.Stop();$mapSearchTimer.Start()})
    $ui.MapSort.Add_SelectionChanged({Update-TGFMap})
    $ui.MapCanvas.Add_SizeChanged({Update-TGFMap})
    $ui.MapCanvas.Add_MouseMove({$point=$_.GetPosition($ui.MapCanvas);$hit=@($state.MapHit|Where-Object {$_.Rect.Contains($point)}|Select-Object -First 1);$ui.MapCanvas.ToolTip=if(!$hit.Count){$null}elseif($hit[0].Item){$hit[0].Item.Name+' · '+$hit[0].Item.Size}else{& $tr 'Weitere Einträge'}})
    $ui.MapCanvas.Add_MouseLeftButtonUp({$point=$_.GetPosition($ui.MapCanvas);$hit=@($state.MapHit|Where-Object {$_.Rect.Contains($point) -and $_.Item}|Select-Object -First 1);if($hit.Count){$ui.MapList.SelectedItem=$hit[0].Item;if($hit[0].Item.IsFolder){$state.MapPath=$hit[0].Item.Path;Update-TGFMap}}})
    $ui.MapList.Add_SelectionChanged({$ui.MapOpen.IsEnabled=[bool]($ui.MapList.SelectedItem -and $ui.MapList.SelectedItem.IsFolder);Update-TGFFileButtons})
    $ui.MapOpen.Add_Click({if($ui.MapList.SelectedItem -and $ui.MapList.SelectedItem.IsFolder){$state.MapPath=$ui.MapList.SelectedItem.Path;Update-TGFMap}})
    $ui.MapUp.Add_Click({if($state.Report -and $ui.MapUp.IsEnabled){$state.MapPath=[IO.Path]::GetDirectoryName($state.MapPath);Update-TGFMap}})
    $ui.MapExport.Add_Click({
        if(!$state.Report -or $state.Task){return}
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON|*.json';$d.FileName='TGF-Dateitypen.json'
        if(!$d.ShowDialog()){return}
        try{
            $aggregate=ConvertTo-TGFFileTypeSummary $state.Report
            $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $aggregate -Depth 4))
            $stream=[IO.File]::Open($d.FileName,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
            $ui.Status.Text=(& $tr 'Gespeichert')+'   ·   '+$d.FileName
        }catch{$ui.Status.Text=$_.Exception.Message}
    })
    $timer=[Windows.Threading.DispatcherTimer]::new()
    $timer.Interval=[TimeSpan]::FromMilliseconds(250)
    function Get-TGFSelectedFile {
        if($ui.Tabs.SelectedIndex -eq 0){return $ui.Copies.SelectedItem.FullName}
        if($ui.Tabs.SelectedIndex -eq 1){return $ui.Largest.SelectedItem.FullName}
        if($ui.Tabs.SelectedIndex -eq 3 -and $state.Path){return $state.Path}
        if($ui.Tabs.SelectedIndex -eq 4 -and $ui.MapList.SelectedItem -and !$ui.MapList.SelectedItem.IsFolder){return $ui.MapList.SelectedItem.Path}
        return $null
    }
    function Update-TGFFileButtons {
        $busy=$null -ne $state.Task
        foreach($key in 'Choose','Scan','PickFile','Threshold','Folder'){$ui[$key].IsEnabled=-not $busy}
        $ui.Cancel.IsEnabled=$busy -and $null -ne $state.Scan
        $ui.Save.IsEnabled=-not $busy -and $null -ne $state.Report
        $ui.MapExport.IsEnabled=-not $busy -and $null -ne $state.Report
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
            if($SelfTestReport){
                $state.Report=$SelfTestReport;$state.MapPath=$SelfTestReport.Root;$ui.MapType.ItemsSource=@('Alle')+@($SelfTestReport.Types|ForEach-Object Extension);$ui.MapType.SelectedIndex=0
                $ui.Tabs.SelectedIndex=4;$ui.MapCanvas.Measure([Windows.Size]::new(500,300));$ui.MapCanvas.Arrange([Windows.Rect]::new(0,0,500,300));Update-TGFMap
                if(!$ui.MapList.Items.Count -or !$ui.MapCanvas.Children.Count){throw 'Map fixture not drawn'}
                $areaSum=0.0;foreach($tile in $state.MapHit){$areaSum+=$tile.Rect.Width*$tile.Rect.Height}
                if($SelfTestReport.Bytes -gt 0 -and [Math]::Abs($areaSum-($ui.MapCanvas.ActualWidth*$ui.MapCanvas.ActualHeight)) -gt 1.0){throw 'Map area does not match scanned total'}
                $folder=@($state.MapEntries|Where-Object IsFolder|Select-Object -First 1)
                if($folder.Count){$ui.MapList.SelectedItem=$folder[0];$ui.MapOpen.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent));if($state.MapPath -ne $folder[0].Path -or !$ui.MapUp.IsEnabled){throw 'Map drilldown failed'};$ui.MapUp.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent));if($state.MapPath.TrimEnd('\') -ne $SelfTestReport.Root.TrimEnd('\')){throw 'Map up failed'}}
                $ui.MapSort.SelectedIndex=1;Update-TGFMap;if($ui.MapList.Items.Count -ne $state.MapEntries.Count){throw 'Map sorting lost entries'}
                $ui.MapSearch.Text='no-such-fixture-entry';Update-TGFMap;if($ui.MapList.Items.Count){throw 'Map name filter failed'};$ui.MapSearch.Clear();Update-TGFMap
                $ui.Tabs.SelectedIndex=1;$ui.Largest.SelectedIndex=0;Update-TGFFileButtons
            }
            return @{Success=($ui.Tabs.Items.Count -eq 5 -and $ui.Inspect.IsEnabled -and ($ui.Save.IsEnabled -eq [bool]$SelfTestReport) -and (Get-TGFSelectedFile) -eq 'fixture' -and $ui.MapCanvas -and $ui.MapList -and $ui.MapType)}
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
        foreach($k in 'Copies','Largest','Types','Locks','MapList'){$ui[$k].ItemsSource=$null}
        $state.MapPath='';$state.MapEntries=@();$ui.MapCanvas.Children.Clear();$ui.MapPath.Text='Zuerst Ordner prüfen';$ui.MapUp.IsEnabled=$false;$ui.MapOpen.IsEnabled=$false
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
            $bytes=[Text.Encoding]::UTF8.GetBytes(($state.Report|Select-Object * -ExcludeProperty MapFiles|ConvertTo-Json -Depth 6))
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
                $state.MapPath=$r.Root;$ui.MapType.ItemsSource=@('Alle')+@($r.Types|ForEach-Object Extension);$ui.MapType.SelectedIndex=0;Update-TGFMap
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
    $window.Add_Closed({$timer.Stop();$mapSearchTimer.Stop();if($state.Scan){$state.Scan.Cancel()}})
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
