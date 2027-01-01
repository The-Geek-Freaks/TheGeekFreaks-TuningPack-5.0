#Requires -Version 5.1
function Show-TGFTrialComparison {
    param([string[]]$Paths,$Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
    $english=('TgfLanguage' -as [type]) -and [TgfLanguage]::Code -eq 'en'
    $t={param($de,$en) if($english){if($en){$en}else{[TgfLanguage]::Text($de)}}else{$de}}
    if(!$Paths){
        $pick=[Microsoft.Win32.OpenFileDialog]::new()
        $pick.Filter='TGF CPU (*.json)|*.json'
        $pick.Title=& $t 'Bis zu 24 CPU-Messreihen auswählen' 'Select up to 24 CPU reports'
        $pick.Multiselect=$true
        if(!$pick.ShowDialog()){return}
        $Paths=$pick.FileNames
    }
    if($Paths.Length -gt 24){throw (& $t 'Bis zu 24 Dateien auf einmal auswählen.' 'Choose up to 24 files at once.')}
    $reports=@(foreach($path in $Paths){
        try{Read-TGFTrialReport $path}
        catch{throw ((& $t 'CPU-Messreihe ungültig oder unvollständig' 'Invalid or incomplete CPU report')+' · '+[IO.Path]::GetFileName($path))}
    })|Sort-Object Time,Preset
    $reports=@($reports)
    $xml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Width="1080" Height="706" MinWidth="670" MinHeight="480" WindowStartupLocation="CenterScreen" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" UseLayoutRounding="True">
 <Window.Resources>
  <Style TargetType="TextBlock"><Setter Property="VerticalAlignment" Value="Center"/><Setter Property="TextWrapping" Value="Wrap"/></Style>
  <Style TargetType="ListBoxItem">
   <Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Foreground" Value="#F2F1FA"/>
   <Setter Property="Background" Value="#211F2B"/><Setter Property="Margin" Value="0,0,0,4"/>
   <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem">
    <Border Name="Area" BorderThickness="1" BorderBrush="Transparent" Background="{TemplateBinding Background}" CornerRadius="7" Padding="13,11"><ContentPresenter/></Border>
    <ControlTemplate.Triggers>
     <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Area" Property="Background" Value="#342F47"/></Trigger>
     <Trigger Property="IsSelected" Value="True"><Setter TargetName="Area" Property="BorderBrush" Value="#A886F3"/><Setter TargetName="Area" Property="Background" Value="#39295C"/></Trigger>
     <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Area" Property="BorderBrush" Value="White"/></Trigger>
    </ControlTemplate.Triggers>
   </ControlTemplate></Setter.Value></Setter>
  </Style>
 </Window.Resources>
 <ScrollViewer HorizontalScrollBarVisibility="Auto" VerticalScrollBarVisibility="Auto">
 <Grid Margin="24,19" MinWidth="888" MinHeight="570">
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*" MinHeight="140"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <DockPanel>
   <ComboBox x:Name="Metric" DockPanel.Dock="Right" VerticalAlignment="Center" MinWidth="172" Padding="10,6"/>
   <StackPanel>
    <TextBlock Text="TGF   /   CPU LAB     •     A → B → A2" FontWeight="SemiBold" Foreground="#FFB163" FontSize="13"/>
    <TextBlock x:Name="Heading" FontWeight="Bold" FontSize="28" Margin="0,3,14,0"/>
   </StackPanel>
  </DockPanel>
  <TextBlock x:Name="Explanation" Grid.Row="1" Foreground="#CAC5DB" Margin="0,7,0,13"/>
  <Grid x:Name="Labels" Grid.Row="2" Margin="14,0,14,8"/>
  <ListBox Grid.Row="3" x:Name="Results" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled" ScrollViewer.VerticalScrollBarVisibility="Auto"/>
  <Border Grid.Row="4" Background="#272332" BorderThickness="3,0,0,0" BorderBrush="#F79750" CornerRadius="4" Margin="0,10,0,8" Padding="14,11">
   <StackPanel>
    <TextBlock x:Name="Verdict" FontWeight="SemiBold" FontSize="16" Foreground="#F5E9FF"/>
    <TextBlock x:Name="Conditions" Foreground="#D6D1E4" Margin="0,5,0,0"/>
    <TextBlock x:Name="Setting" Foreground="#D6D1E4" Margin="0,3,0,0"/>
    <TextBlock x:Name="Raw" Foreground="#CAC4DC" Margin="0,3,0,0" FontSize="13"/>
   </StackPanel>
  </Border>
  <DockPanel Grid.Row="5">
   <Button x:Name="Close" DockPanel.Dock="Right" IsCancel="True" Background="#583B97" Foreground="White" BorderThickness="0" Padding="20,7" Margin="15,0,0,0"/>
   <TextBlock x:Name="Caution" Foreground="#B9B2CC" FontSize="13"/>
  </DockPanel>
 </Grid>
 </ScrollViewer>
</Window>
'@
    $rd=[Xml.XmlNodeReader]::new([xml]$xml)
    try{$window=[Windows.Markup.XamlReader]::Load($rd)}finally{$rd.Dispose()}
    $controls=@{}
    foreach($match in [regex]::Matches($xml,'x:Name="(\w+)"')){
        $name=$match.Groups[1].Value
        $controls[$name]=$window.FindName($name)
    }
    if($Owner -and $Owner.IsVisible){$window.Owner=$Owner;$window.WindowStartupLocation='CenterOwner'}
    $window.Width=[Math]::Min([Windows.SystemParameters]::WorkArea.Width,$window.Width)
    $window.Height=[Math]::Min([Windows.SystemParameters]::WorkArea.Height,$window.Height)
    $controls.Heading.Text=& $t 'CPU-Messreihen im Vergleich' 'CPU trial comparison'
    $window.Title='TGF 5.0.2 · '+$controls.Heading.Text
    $controls.Explanation.Text=& $t 'A ist der Ausgangswert, B das Testprofil und A2 die Kontrolle nach der Rücknahme. Δ vergleicht B mit dem Mittel aus A und A2.' 'A is the baseline, B is the trial and A2 is the check after undo. Δ compares B to the average of A and A2.'
    $controls.Caution.Text=& $t 'Jede Zeile hat eine eigene Referenz. Vergleiche nur Tests vom selben Gerät unter gleichen Bedingungen.' 'Each row has its own baseline. Only compare trials on the same device under matching conditions.'
    $controls.Close.Content=& $t 'Schließen' 'Close'
    $controls.Close.Add_Click({$window.Close()})
    $labels=@((& $t 'Profil' 'Profile'),(& $t 'Strom' 'Power'),'A','B','A2','Δ',(& $t 'Drift' 'Drift'),(& $t 'Streuung' 'Spread'))
    $metricNames=@((& $t 'Gesamtwert' 'Overall score'),(& $t 'Ein Thread' 'Single thread'),(& $t 'Mehrere Threads' 'Multi-threaded'))
    $keys='Score','SingleThread','MultiThread'
    $controls.Metric.ItemsSource=$metricNames
    [Windows.Automation.AutomationProperties]::SetName($controls.Metric,(& $t 'Messwert' 'Metric'))
    [Windows.Automation.AutomationProperties]::SetName($controls.Results,$controls.Heading.Text)
    function Add-TrialCells($grid,$cells,[bool]$header){
        foreach($i in 0..7){
            $col=[Windows.Controls.ColumnDefinition]::new()
            $col.Width=[Windows.GridLength]::new((2.75,0.82,1,1,1,1.05,1,1.1)[$i],[Windows.GridUnitType]::Star)
            $null=$grid.ColumnDefinitions.Add($col)
            $cell=[Windows.Controls.TextBlock]::new()
            $cell.Text=$cells[$i]
            $cell.FontSize=if($header){13}else{15}
            if($i -ge 2){$cell.TextAlignment='Right'}
            if($i -eq 1){$cell.TextAlignment='Center'}
            if($header){
                $cell.Foreground='#C8B3F9'
                $tip=switch($i){
                    2 {& $t 'Median vor der Änderung' 'Median before applying the profile'}
                    3 {& $t 'Median mit dem Testprofil' 'Median with the trial profile'}
                    4 {& $t 'Median nach der Rücknahme' 'Median after restoration'}
                    5 {& $t 'Abstand zwischen B und dem Mittelwert von A und A2' 'Change in B relative to the average of A and A2'}
                    6 {& $t 'Abstand zwischen A und A2 im Verhältnis zu ihrem Mittelwert' 'Difference between A and A2 relative to their average'}
                    7 {& $t 'Größter Abstand zwischen Minimum und Maximum einer Phase, geteilt durch ihren Median' 'Largest difference between maximum and minimum within a phase, divided by its median'}
                }
                if($tip){$cell.ToolTip=$tip;[Windows.Automation.AutomationProperties]::SetHelpText($cell,$tip)}
            }
            if($i -in 0,5){$cell.FontWeight='SemiBold'}
            if(!$header -and $i -eq 5){$cell.Foreground='#FFBC76'}
            [Windows.Controls.Grid]::SetColumn($cell,$i)
            $null=$grid.Children.Add($cell)
        }
    }
    Add-TrialCells $controls.Labels $labels $true
    $culture=[Globalization.CultureInfo]::GetCultureInfo($(if($english){'en-US'}else{'de-DE'}))
    function Set-TrialDetails {
        $selected=$controls.Results.SelectedItem
        if(!$selected){return}
        $row=$selected.Tag
        $result=$row.($keys[$controls.Metric.SelectedIndex])
        if(!$result){
            $controls.Verdict.Text=& $t 'Für diese ältere Messreihe gibt es nur den Gesamtwert.' 'This earlier report only contains the overall score.'
            $controls.Conditions.Text=$row.File
            $controls.Setting.Text=$controls.Raw.Text=''
            return
        }
        $controls.Verdict.Text=& $t $result.Interpretation
        $details=if($row.Time){
            $row.Time.ToLocalTime().ToString('g',$culture)+'    ·    '+$row.Workers+' Threads    ·    '+$row.Runs+(& $t ' Werte pro Phase' ' samples per phase')
        }else{& $t 'Einzelwert · 3 Messungen pro Phase' 'Single setting · 3 samples per phase'}
        $controls.Conditions.Text=$details+'    ·    '+$row.File
        $controls.Setting.Text=if($row.Workers){
            (& $t 'Min. / Max. / Boost / aktive Kerne / Energiepräferenz' 'Min / Max / Boost / active cores / energy preference')+'    '+$row.Settings
        }else{$row.Settings}
        $controls.Raw.Text=@(foreach($k in 'A','B','Control'){
            $title=if($k -eq 'Control'){'A2'}else{$k}
            $title+'   '+(@(foreach($s in $result.$k.Samples){$s.ToString('0.##',$culture)}) -join '  ')
        }) -join '      •      '
    }
    function Update-TrialRows {
        $index=[Math]::Max(0,$controls.Results.SelectedIndex)
        $controls.Results.Items.Clear()
        $metric=$keys[$controls.Metric.SelectedIndex]
        foreach($row in $reports){
            $title=if($row.Preset -eq 'Custom'){& $t 'Eigene CPU-Werte'}elseif($row.Workers){& $t $script:ProcessorPresets[$row.Preset].Label}else{& $t $script:TrialSettings[$row.Preset].Name}
            $supply=if($row.Mode -eq 'AC'){& $t 'Netz' 'AC'}else{& $t 'Akku' 'Battery'}
            $cells=@($title,$supply)
            $result=$row.$metric
            if($result){
                foreach($phase in 'A','B','Control'){$cells+=$result.$phase.Median.ToString('N0',$culture)}
                $cells+=$result.Delta.ToString('+0.00;-0.00;0.00',$culture)+' %'
                foreach($prop in 'Drift','Spread'){$cells+=$result.$prop.ToString('0.00',$culture)+' %'}
            }else{$cells+=@('–')*6}
            $grid=[Windows.Controls.Grid]::new()
            Add-TrialCells $grid $cells $false
            $item=[Windows.Controls.ListBoxItem]::new()
            $item.Tag=$row
            $item.Content=$grid
            $item.ToolTip=$row.File
            [Windows.Automation.AutomationProperties]::SetName($item,(@(foreach($i in 0..7){$labels[$i]+' '+$cells[$i]}) -join ', '))
            $null=$controls.Results.Items.Add($item)
        }
        $controls.Results.SelectedIndex=$index
    }
    $controls.Results.Add_SelectionChanged({Set-TrialDetails})
    $controls.Metric.Add_SelectionChanged({Update-TrialRows})
    $controls.Metric.SelectedIndex=0
    if($SelfTest){
        try{
            foreach($i in 0,1,2){
                $controls.Metric.SelectedIndex=$i
                if($controls.Results.Items.Count -ne $reports.Count -or !$controls.Verdict.Text){throw 'Missing comparison'}
            }
            return $controls.Heading.Text
        }finally{$window.Close()}
    }
    $null=$window.ShowDialog()
}
