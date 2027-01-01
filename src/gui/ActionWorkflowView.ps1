#Requires -Version 5.1
function Show-TGFActionWorkflow {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $en=('TgfLanguage' -as [type]) -and [TgfLanguage]::English
 $actions=@(Get-TGFParityCatalog|Sort-Object Title)
 $state=@{Plan=$null;Rows=@();Catalog=$null}
 $lang={param([string]$de,[string]$english)if($en){$english}else{$de}}.GetNewClosure()
 $tr={param([string]$v)if($en){[TgfLanguage]::Text($v)}else{$v}}.GetNewClosure()
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2" FontFamily="Segoe UI" Height="685" Width="1050" MinWidth="690" MinHeight="460" Background="#15141B" Foreground="#F6F5FB" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#342F43"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,8"/><Setter Property="BorderBrush" Value="#534B63"/><Setter Property="Margin" Value="0,0,9,7"/><Setter Property="FontWeight" Value="SemiBold"/>
 <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#18151D"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value=".58"/></Trigger></Style.Triggers></Style>
 <Style TargetType="ComboBox"><Setter Property="Padding" Value="7,8"/><Setter Property="Margin" Value="0,0,9,7"/></Style>
</Window.Resources>
<Grid Margin="22"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel Margin="0,0,0,15"><TextBlock x:Name="Title" FontSize="25" FontWeight="Bold"/><TextBlock x:Name="Help" TextWrapping="Wrap" Foreground="#CCC6DD" Margin="0,5,0,0"/></StackPanel>
<WrapPanel Grid.Row="1">
 <Button x:Name="Load"/><ComboBox x:Name="Preset" Width="190" SelectedIndex="0"><ComboBoxItem Tag="FileWork"/><ComboBoxItem Tag="QuietDesktop"/><ComboBoxItem Tag="LocalAI"/><ComboBoxItem>Standard</ComboBoxItem><ComboBoxItem>Minimal</ComboBoxItem><ComboBoxItem>Advanced</ComboBoxItem><ComboBoxItem>AppxDefault</ComboBoxItem></ComboBox>
 <Button x:Name="Use"/><Button x:Name="Save"/><Button x:Name="New"/>
</WrapPanel>
<Grid Grid.Row="2" Margin="0,8,0,12"><Grid.ColumnDefinitions><ColumnDefinition Width="5*"/><ColumnDefinition Width="4*"/></Grid.ColumnDefinitions>
<DockPanel Margin="0,0,14,0">
 <TextBlock x:Name="ListLabel" DockPanel.Dock="Top" Foreground="#CBB6FF" Margin="0,0,0,8"/>
 <ListBox x:Name="Steps" Background="#211E2B" BorderBrush="#413C52" ScrollViewer.HorizontalScrollBarVisibility="Disabled">
  <ListBox.ItemContainerStyle><Style TargetType="ListBoxItem"><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Padding" Value="11,8"/><Setter Property="Foreground" Value="#F6F5FB"/>
    <Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="Foreground" Value="#18151D"/></Trigger><Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#18151D"/></Trigger></Style.Triggers></Style></ListBox.ItemContainerStyle>
  <ListBox.ItemTemplate><DataTemplate><DockPanel><TextBlock DockPanel.Dock="Right" Text="{Binding Result}" FontWeight="SemiBold" Margin="10,0,0,0"/><TextBlock Text="{Binding Label}" TextWrapping="Wrap"/></DockPanel></DataTemplate></ListBox.ItemTemplate>
 </ListBox>
</DockPanel>
<Border Grid.Column="1" Padding="16" Background="#211E2B" CornerRadius="12" BorderBrush="#413C52" BorderThickness="1">
 <DockPanel><TextBlock x:Name="Heading" DockPanel.Dock="Top" TextWrapping="Wrap" Foreground="#F7F1FF" FontSize="19" FontWeight="SemiBold" Margin="0,0,0,8"/>
 <WrapPanel DockPanel.Dock="Bottom"><Button x:Name="Review" Background="#6637E7"/><Button x:Name="Remove"/><Button x:Name="MoveUp" Content="↑"/><Button x:Name="MoveDown" Content="↓"/></WrapPanel>
 <ScrollViewer VerticalScrollBarVisibility="Auto"><TextBlock x:Name="Detail" TextWrapping="Wrap" Foreground="#D9D3E5" Margin="0,0,0,12"/></ScrollViewer></DockPanel>
</Border>
</Grid>
<DockPanel Grid.Row="3"><Button x:Name="Add" DockPanel.Dock="Right"/><ComboBox x:Name="Available" IsTextSearchEnabled="True" DisplayMemberPath="Label" TextSearch.TextPath="Label"/></DockPanel>
<TextBlock x:Name="Feedback" Grid.Row="4" Margin="0,6,0,0" TextWrapping="Wrap" Foreground="#D2C5F8"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}
 $w.MaxWidth=[Windows.SystemParameters]::WorkArea.Width;$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $u=@{};foreach($n in 'Title','Help','Load','Preset','Use','Save','New','Steps','ListLabel','Heading','Detail','Review','Remove','MoveUp','MoveDown','Available','Add','Feedback'){$u[$n]=$w.FindName($n);if(!$u[$n]){throw $n}}
 $u.Title.Text=& $lang 'Windows-Abläufe' 'Windows workflows'
 $w.Title='TGF 5.0.2 · '+$u.Title.Text
 $u.Help.Text=& $lang 'Lade eine Auswahl oder stelle einen eigenen Ablauf zusammen. Prüfe jeden Schritt vor der Ausführung. Beim Öffnen und Speichern wird nichts angewendet.' 'Open a selection or build your own workflow. Review each step before running it. Opening and saving never applies changes.'
 $u.Load.Content=& $lang 'JSON öffnen' 'Open JSON'
 $u.Use.Content=& $lang 'Vorlage laden' 'Load preset'
 $u.New.Content=& $lang 'Leeren' 'Clear'
 $u.Save.Content=& $lang 'Ablauf speichern' 'Save workflow'
 $u.Review.Content=& $lang 'Schritt prüfen' 'Review step'
 $u.Add.Content=& $lang 'Schritt hinzufügen' 'Add step'
 $presets=@{}
 foreach($i in 0..2){
  $option=$u.Preset.Items[$i]
  $d=New-TGFLocalWorkflow -Preset $option.Tag -English:$en
  $presets[$option.Tag]=$d
  $option.Content=$d.name
 }
 $aiTitles=@{
  'notepad'=(& $lang 'Editor · KI-Funktionen' 'Notepad · AI features')
  'paint-cocreator'='Paint · Cocreator'
  'paint-fill'=(& $lang 'Paint · Generatives Füllen' 'Paint · Generative fill')
  'paint-image'=(& $lang 'Paint · Bildersteller' 'Paint · Image Creator')
  'edge-local-ai'=(& $lang 'Edge · Lokales KI-Modell' 'Edge · Local AI model')
  'fabric'=(& $lang 'Windows · KI-Dienst' 'Windows · AI service')
 }
 $u.MoveUp.ToolTip=& $lang 'Schritt nach oben' 'Move step up'
 $u.MoveDown.ToolTip=& $lang 'Schritt nach unten' 'Move step down'
 foreach($b in $u.MoveUp,$u.MoveDown){[Windows.Automation.AutomationProperties]::SetName($b,$b.ToolTip)}
 $u.Remove.Content=& $lang 'Herausnehmen' 'Remove step'
 [Windows.Automation.AutomationProperties]::SetName($u.Preset,$u.Use.Content)
 [Windows.Automation.AutomationProperties]::SetName($u.Available,$u.Add.Content)
 $u.Feedback.Text=& $lang 'Unterstützt TGF-Abläufe, Setup-Pläne und WinUtil-JSON. Die Ausführung verwendet lokale TGF-Aktionen.' 'Supports TGF workflows, setup plans and WinUtil JSON. Steps use local TGF actions.'
 $u.Available.ItemsSource=@($actions|ForEach-Object {[pscustomobject]@{Label=(& $tr $_.Title);Key=$_.Key}}|Sort-Object Label)
 $u.Available.SelectedIndex=0
 $status=@{Ready=(& $lang 'Offen' 'Ready');Preview=(& $lang 'Geprüft' 'Reviewed');Apply=(& $lang 'Ausgeführt' 'Applied');Undo=(& $lang 'Zurückgenommen' 'Undone');Failed=(& $lang 'Prüfen' 'Check');Reboot=(& $lang 'Neustart' 'Restart')}
 $allowMove={
  $i=$u.Steps.SelectedIndex
  $first=[int]($null -ne $state.Plan.setup)
  $u.MoveUp.IsEnabled=($i -gt $first)
  $u.MoveDown.IsEnabled=($i -ge $first -and $i+1 -lt $state.Rows.Count)
 }.GetNewClosure()
 $draw={
  param([int]$index=0)
  $u.ListLabel.Text=$state.Plan.name+'  ·  '+$state.Rows.Count+' '+(& $lang 'Schritte' 'steps')
  $u.Steps.ItemsSource=@(foreach($r in $state.Rows){
   $label=if($r.Key -ceq 'Setup'){& $lang 'Setup-Plan' 'Setup plan'}else{& $tr $r.Title}
   if($r.Key -ceq 'WPFTweaksWindowsAI' -and $r.Option -and $aiTitles[$r.Option]){$label=$aiTitles[$r.Option]}
   elseif($r.Option -in 'Ein','Aus'){$label+=' · '+(& $tr $r.Option)}
   [pscustomobject]@{Label=$label;Result=$status[$r.State];Row=$r}
  })
  & $allowMove
  $u.Save.IsEnabled=$state.Rows.Count -gt 0
  $u.Review.IsEnabled=$u.Save.IsEnabled;$u.Remove.IsEnabled=$u.Save.IsEnabled
  if($state.Rows.Count){$u.Steps.SelectedIndex=[Math]::Max(0,[Math]::Min($state.Rows.Count-1,$index));$u.Steps.ScrollIntoView($u.Steps.SelectedItem)}
  else{$u.Heading.Text=& $lang 'Dein erster Schritt' 'Your first step';$u.Detail.Text=& $lang 'Wähle unten eine Aktion oder lade oben eine Vorlage.' 'Choose an action below or load a preset above.'}
 }.GetNewClosure()
 $move={
  param([int]$direction)
  $idx=$u.Steps.SelectedIndex
  $n=$idx-[int]($null -ne $state.Plan.setup)
  $other=$n+$direction
  if($n -lt 0 -or $other -lt 0 -or $other -ge $state.Plan.actions.Count){return}
  $state.Plan.actions[$n],$state.Plan.actions[$other]=$state.Plan.actions[$other],$state.Plan.actions[$n]
  $state.Rows[$idx],$state.Rows[$idx+$direction]=$state.Rows[$idx+$direction],$state.Rows[$idx]
  & $draw ($idx+$direction)
 }.GetNewClosure()
 $u.MoveUp.Add_Click({& $move -1}.GetNewClosure())
 $u.MoveDown.Add_Click({& $move 1}.GetNewClosure())
 $u.Steps.Add_SelectionChanged({
  & $allowMove
  $sel=$u.Steps.SelectedItem;if(!$sel){return}
  $r=$sel.Row;$u.Heading.Text=$sel.Label
  if($r.Key -ceq 'Setup'){
   $p=$state.Plan.setup
   $u.Detail.Text=(& $lang 'Gemeinsam im Setup-Plan prüfen' 'Review together in the setup plan')+[Environment]::NewLine+
    "$($p.packages.Count) Apps · $($p.tweaks.Count) Tweaks · $($p.features.Count) Features · $($p.removeApps.Count) "+(& $lang 'Entfernungen' 'removals')
   if($p.updates){$u.Detail.Text+=[Environment]::NewLine+'Windows Update · '+$p.updates}
  }else{
   $a=@($actions|Where-Object Key -CEQ $r.Key)[0]
   $u.Detail.Text=(& $tr $a.Description)+[Environment]::NewLine+[Environment]::NewLine+(& $lang 'Risiko' 'Risk')+' · '+(& $tr $a.Risk)
   if($r.Option){$u.Detail.Text+=[Environment]::NewLine+(& $lang 'Auswahl' 'Selection')+' · '+(& $tr $r.Option)}
  }
 }.GetNewClosure())
 $empty={
  $state.Plan=[pscustomobject][ordered]@{format='tgf-windows-workflow-v1';name='Windows';setup=$null;actions=@()}
  $state.Rows=@();& $draw
 }.GetNewClosure()
 $use={
  param($text)
  if(!$state.Catalog){$state.Catalog=@(Get-TGFTweakCatalog)}
  $plan=ConvertFrom-TGFActionWorkflow -Text $text -Actions $actions -Catalog $state.Catalog
  $state.Plan=$plan;$state.Rows=@(Get-TGFWorkflowRows $plan $actions)
  & $draw
  $u.Feedback.Text=& $lang 'Auswahl geladen. Prüfe die Zielwirkung der einzelnen TGF-Optionen. Ein gespeicherter Ablauf enthält keine Freigaben.' 'Selection loaded. Review the effect of each TGF option. A saved workflow carries no approvals.'
 }.GetNewClosure()
 $replace={
  if(!$state.Rows.Count){return $true}
  return [Windows.MessageBox]::Show($w,(& $lang 'Aktuellen Ablauf ersetzen? Ungespeicherte Auswahlen gehen verloren.' 'Replace this workflow? Unsaved choices will be lost.'),$w.Title,'YesNo','Question','No') -eq 'Yes'
 }.GetNewClosure()
 $u.New.Add_Click({if(& $replace){& $empty}}.GetNewClosure())
 $u.Use.Add_Click({try{
  if(!(& $replace)){return}
  $preset=$u.Preset.SelectedItem
  if($preset.Tag -and $presets[$preset.Tag]){
   & $use (ConvertTo-Json -InputObject $presets[$preset.Tag] -Depth 6 -Compress)
   if($preset.Tag -eq 'LocalAI'){
    $u.Feedback.Text=& $lang 'Jede Funktion einzeln prüfen. Das CoreAI-Systempaket bleibt erhalten. Der letzte Schritt ändert den Starttyp des KI-Dienstes.' 'Review each feature separately. The CoreAI system package stays installed. The last step changes the AI service startup type.'
   }
   return
  }
  $key=$preset.Content
  & $use (ConvertTo-Json -InputObject @(Get-TGFWinUtilPreset $key) -Compress)
  $state.Plan.name=$key;& $draw
 }catch{$u.Feedback.Text=$_.Exception.Message}}.GetNewClosure())
 $u.Load.Add_Click({try{
  $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='JSON (*.json)|*.json'
  if(!$d.ShowDialog($w) -or !(& $replace)){return}
  if(!$state.Catalog){$state.Catalog=@(Get-TGFTweakCatalog)}
  $plan=Read-TGFActionWorkflow $d.FileName $actions $state.Catalog
  & $use (ConvertTo-TGFActionWorkflow $plan $actions)
 }catch{$u.Feedback.Text=$_.Exception.Message}}.GetNewClosure())
 $u.Save.Add_Click({try{
  $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON (*.json)|*.json';$d.FileName='TGF-Windows.json';$d.Title=& $lang 'Ablauf unter neuem Namen speichern' 'Save workflow to a new file'
  if(!$d.ShowDialog($w)){return}
  if(Test-Path -LiteralPath $d.FileName){throw (& $lang 'Wähle einen neuen Dateinamen.' 'Choose a new file name.')}
  Write-TGFWorkflowFile $d.FileName (ConvertTo-TGFActionWorkflow $state.Plan $actions)
  $u.Feedback.Text=& $lang 'Auswahl gespeichert. Ausführung und Bestätigungen werden nicht exportiert.' 'Choices saved. Execution state and approvals stay in this session.'
 }catch{$u.Feedback.Text=$_.Exception.Message}}.GetNewClosure())
 $u.Add.Add_Click({
  $choice=$u.Available.SelectedItem;if(!$choice){return}
  if($choice.Key -cin $state.Rows.Key){$u.Feedback.Text=& $lang 'Bereits im Ablauf.' 'Already in the workflow.';return}
  $state.Plan.actions+=@([pscustomobject]@{key=$choice.Key;option=''})
  $state.Rows+=@([pscustomobject]@{Key=$choice.Key;Step=$state.Plan.actions.Count;Title=$choice.Label;Option='';State='Ready'})
  & $draw ($state.Rows.Count-1)
 }.GetNewClosure())
 $u.Remove.Add_Click({
  $sel=$u.Steps.SelectedItem;if(!$sel){return}
  $idx=$u.Steps.SelectedIndex
  if($sel.Row.Key -ceq 'Setup'){$state.Plan.setup=$null}else{
   $n=$idx-[int]($null -ne $state.Plan.setup)
   $state.Plan.actions=@(for($j=0;$j -lt $state.Plan.actions.Count;$j++){if($j -ne $n){$state.Plan.actions[$j]}})
  }
  $state.Rows=@(for($j=0;$j -lt $state.Rows.Count;$j++){if($j -ne $idx){$state.Rows[$j]}})
  $u.Feedback.Text=& $lang 'Eintrag aus der Liste genommen. Der Windows-Zustand bleibt unverändert.' 'Removed from the list. Windows settings remain unchanged.'
  & $draw $idx
 }.GetNewClosure())
 $u.Review.Add_Click({
  $sel=$u.Steps.SelectedItem;if(!$sel){return}
  $idx=$u.Steps.SelectedIndex;$r=$sel.Row;$outcome=@{};$temp=$null
  try{
   if($r.Key -ceq 'Setup'){
    $file=Join-Path $env:LOCALAPPDATA ('TGF5\flow-'+[guid]::NewGuid().ToString('N')+'.json')
    $payload=ConvertTo-Json -InputObject $state.Plan.setup -Depth 6
    Write-TGFWorkflowFile $file $payload
    $temp=$file
    Show-TGFSetupPlan -Owner $w -PlanPath $temp -Outcome $outcome
   }else{
    $locked=@($state.Rows|Where-Object Key -ceq $r.Key).Count -gt 1
    Show-TGFWinUtilActions -Owner $w -ActionKey $r.Key -InitialOption $r.Option -Outcome $outcome -LockOption:$locked
    if($outcome.Selection){
     $r.Option=$outcome.Selection
     $state.Plan.actions[$idx-[int]($null -ne $state.Plan.setup)].option=$r.Option
    }
   }
   if($outcome.Action -in 'Apply','Preview','Undo'){
    $r.State=if(!$outcome.Success){'Failed'}elseif($outcome.Pending){'Reboot'}elseif($outcome.Option -and $outcome.Option -cne $r.Option){'Ready'}else{$outcome.Action}
    $u.Feedback.Text=& $tr $outcome.Detail
    if($r.State -eq 'Apply' -and $idx+1 -lt $state.Rows.Count){$idx++}
   }
   & $draw $idx
  }catch{$u.Feedback.Text=$_.Exception.Message}
  finally{
   if($temp -and (Test-Path -LiteralPath $temp -PathType Leaf)){
    try{$f=Get-Item -LiteralPath $temp -Force -ErrorAction Stop;if(!($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -and $f.Length -le 1MB -and [IO.File]::ReadAllText($temp) -ceq $payload){[IO.File]::Delete($temp)}}catch{$u.Feedback.Text=$_.Exception.Message}
   }
  }
 }.GetNewClosure())
 & $empty
 if($SelfTest){
  try{
   if($u.Save.IsEnabled -or !$u.Available.Items.Count){throw 'Initial state failed.'}
   $u.Add.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
   if($state.Rows.Count -ne 1 -or !$u.Save.IsEnabled){throw 'Workflow selection failed.'}
   $u.Remove.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
   if($state.Rows.Count -or $u.Save.IsEnabled){throw 'Workflow removal failed.'}
   $u.Preset.SelectedIndex=2
   $u.Use.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
   if($state.Rows.Count -ne 6 -or $state.Rows[0].Option -cne 'notepad' -or $u.MoveUp.IsEnabled){throw ('AI preset failed. '+$u.Feedback.Text)}
   $u.MoveDown.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
   if($u.Steps.SelectedIndex -ne 1 -or $state.Rows[1].Option -cne 'notepad' -or $state.Plan.actions[1].option -cne 'notepad'){throw 'Move failed'}
   $u.Remove.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
   if($state.Rows.Count -ne 5 -or $state.Plan.actions.Count -ne 5 -or 'notepad' -cin $state.Plan.actions.option){throw 'Wrong AI step removed'}
   return @{Success=$true}
  }finally{$w.Close()}
 }
 $null=if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()}
}
