#Requires -Version 5.1

function Show-TGFReviewConfirmation {
 param($Owner,$Entry,[string]$Option,[ValidateSet('Apply','Undo')][string]$Mode,[string]$Message,[string]$Path='',[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $dialog=[Windows.Window]::new()
 $dialog.Title='Tweak-Prüfung · Bestätigung';$dialog.Owner=$Owner;$dialog.WindowStartupLocation='CenterOwner'
 $dialog.Width=760;$dialog.Height=510;$dialog.MinWidth=420;$dialog.MinHeight=320
 $dialog.MaxWidth=[Windows.SystemParameters]::WorkArea.Width;$dialog.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $dialog.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#1A1922');$dialog.Foreground=[Windows.Media.Brushes]::White;$dialog.FontFamily=[Windows.Media.FontFamily]::new('Segoe UI');$dialog.FontSize=14
 $grid=[Windows.Controls.Grid]::new();$grid.Margin='20';$dialog.Content=$grid
 foreach($height in 'Auto','*','Auto'){$row=[Windows.Controls.RowDefinition]::new();$row.Height=[Windows.GridLengthConverter]::new().ConvertFromString($height);$grid.RowDefinitions.Add($row)}
 $header=[Windows.Controls.StackPanel]::new()
 $title=[Windows.Controls.TextBlock]::new();$title.Text=if($Mode -eq 'Apply'){'Einzelaktion bestätigen'}else{'Gesicherten Wert zurücknehmen'};$title.FontSize=21;$title.FontWeight='Bold';$title.Foreground=[Windows.Media.Brushes]::White;$title.TextWrapping='Wrap';[void]$header.Children.Add($title)
 $item=[Windows.Controls.TextBlock]::new();$item.Text=$Entry.Title+$(if($Option){[Environment]::NewLine+'Variante: '+$Option}else{''});$item.TextWrapping='Wrap';$item.Foreground=[Windows.Media.Brushes]::White;$item.Margin='0,5,0,10';[void]$header.Children.Add($item)
 [void]$grid.Children.Add($header)
 $completeMessage=if($Entry.Route -eq 'AppGraphics'){('Ausgewählte EXE: '+$Path+[Environment]::NewLine+[Environment]::NewLine+$Message)}else{$Message}
 $detail=[Windows.Controls.TextBox]::new();$detail.Text=$completeMessage;$detail.Name='ReviewConfirmationMessage';$detail.IsReadOnly=$true;$detail.AcceptsReturn=$true;$detail.TextWrapping='Wrap';$detail.VerticalScrollBarVisibility='Auto';$detail.HorizontalScrollBarVisibility='Disabled';$detail.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#262530');$detail.Foreground=[Windows.Media.Brushes]::White;$detail.BorderThickness=0;$detail.Padding='12';[Windows.Automation.AutomationProperties]::SetName($detail,'Vollständiges Prüfergebnis und Warnungen');[Windows.Controls.Grid]::SetRow($detail,1);[void]$grid.Children.Add($detail)
 $bar=[Windows.Controls.WrapPanel]::new();$bar.Margin='0,12,0,0';[Windows.Controls.Grid]::SetRow($bar,2);[void]$grid.Children.Add($bar)
 $accept=[Windows.Controls.Button]::new();$accept.Content=if($Mode -eq 'Apply'){'Einzeln anwenden'}else{'Gesicherten Wert zurücknehmen'};$accept.Padding='14,8';$accept.Margin='0,0,8,6';$accept.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#6B35FF');$accept.Foreground=[Windows.Media.Brushes]::White
 $cancel=[Windows.Controls.Button]::new();$cancel.Content='Abbrechen';$cancel.Padding='14,8';$cancel.Margin='0,0,0,6';$cancel.IsCancel=$true;$cancel.IsDefault=$true
 [void]$bar.Children.Add($cancel);[void]$bar.Children.Add($accept)
 $accept.Add_Click({$dialog.DialogResult=$true}.GetNewClosure())
 if($SelfTest){try{return @{Success=($detail.Text -ceq $completeMessage -and $detail.VerticalScrollBarVisibility -eq 'Auto' -and $cancel.IsDefault -and -not $accept.IsDefault);Displayed=$detail.Text}}finally{$dialog.Close()}}
 return ($dialog.ShowDialog() -eq $true)
}

function Show-TGFReviewLab {
 [CmdletBinding()]param($Owner,[switch]$SelfTest,[string]$InitialId='')
 if([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'){throw 'Die Tweak-Prüfung benötigt einen STA-Thread.'}
 $ErrorActionPreference='Stop'
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 . (Join-Path $core 'ReviewLab.ps1')
 $entries=@(Get-TGFReviewEntries |Sort-Object Group,Title,Id)
 if(-not $entries.Count){throw 'Keine prüfbaren ältere Einträge vorhanden.'}
 $xaml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Tweak-Prüfung" Width="1080" Height="750" MinWidth="780" MinHeight="540" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner" UseLayoutRounding="True">
 <Window.Resources>
  <Style TargetType="Button"><Setter Property="Background" Value="#49366B"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,8"/><Setter Property="Margin" Value="0,0,8,7"/><Setter Property="BorderBrush" Value="#665C7B"/><Setter Property="Cursor" Value="Hand"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
  <Style TargetType="ComboBox"><Setter Property="Padding" Value="7,5"/><Setter Property="Margin" Value="0,0,0,8"/></Style>
  <Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style>
  <Style TargetType="ListBoxItem"><Setter Property="Margin" Value="1,2,5,2"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><Border x:Name="Tile" CornerRadius="7" Padding="9,7" Background="#262530" BorderBrush="Transparent" BorderThickness="1"><ContentPresenter/></Border><ControlTemplate.Triggers><Trigger Property="IsSelected" Value="True"><Setter TargetName="Tile" Property="Background" Value="#392551"/><Setter TargetName="Tile" Property="BorderBrush" Value="#B9A4FF"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Tile" Property="BorderBrush" Value="White"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
 </Window.Resources>
 <Grid Margin="20,16">
  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <DockPanel Margin="0,0,0,12">
   <Border DockPanel.Dock="Right" Background="#173E35" CornerRadius="8" Padding="10,6" VerticalAlignment="Center"><TextBlock x:Name="Count" Foreground="#71E6BA" FontWeight="SemiBold"/></Border>
   <StackPanel><TextBlock Text="TGF 5.0.1    /    OPTIMIERUNG" Foreground="#FF893E" FontSize="11" FontWeight="ExtraBold"/><TextBlock Text="Tweak-Prüfung" FontSize="25" FontWeight="Bold"/><TextBlock Text="Gesperrte ältere Einträge verstehen und einzeln prüfen" FontSize="12" Foreground="#CDCBD8"/></StackPanel>
  </DockPanel>
  <Grid Grid.Row="1">
   <Grid.ColumnDefinitions><ColumnDefinition Width="34*" MinWidth="215"/><ColumnDefinition Width="66*"/></Grid.ColumnDefinitions>
   <Grid Margin="0,0,14,0" x:Name="Navigation">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
    <TextBox x:Name="Search" Padding="9,7" Margin="0,0,0,8" Background="#262530" Foreground="White" BorderBrush="#5B5870" CaretBrush="White" AutomationProperties.Name="Tweak oder Kennung suchen"/>
    <ComboBox Grid.Row="1" x:Name="Group" AutomationProperties.Name="Bereich wählen"/>
    <ComboBox Grid.Row="2" x:Name="StatusFilter" AutomationProperties.Name="Prüfstatus wählen"><ComboBoxItem Content="Alle Status"/><ComboBoxItem Content="Einzelaktion"/><ComboBoxItem Content="Diagnose"/></ComboBox>
    <ListBox Grid.Row="3" x:Name="Entries" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled" AutomationProperties.Name="ältere Einträge">
     <ListBox.ItemTemplate><DataTemplate><StackPanel><TextBlock Text="{Binding Title}" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/><TextBlock Text="{Binding Id}" FontSize="11" Foreground="#BBB7CC" Margin="0,2,0,0"/></StackPanel></DataTemplate></ListBox.ItemTemplate>
    </ListBox>
   </Grid>
   <Border Grid.Column="1" Background="#201F29" CornerRadius="12" Padding="16">
    <Grid><Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
     <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel>
      <TextBlock x:Name="Heading" Text="Eintrag auswählen" FontSize="21" FontWeight="Bold"/>
      <TextBlock x:Name="Meta" Margin="0,5,0,10" Foreground="#B9A4FF" FontSize="12"/>
      <TextBlock Text="WAS DIESE VARIANTE MACHT" Foreground="#CDCBD8" FontSize="11" FontWeight="SemiBold"/>
      <TextBlock x:Name="Description" Margin="0,4,0,10"/>
      <TextBlock Text="WARUM DER ALTBEFEHL GESPERRT IST" Foreground="#F4BE87" FontSize="11" FontWeight="SemiBold"/>
      <TextBlock x:Name="Reason" Margin="0,4,0,11" Foreground="#F4D6B0"/>
      <TextBlock x:Name="OptionLabel" Text="NEUE VARIANTE" Foreground="#CDCBD8" FontSize="11" FontWeight="SemiBold" Margin="0,0,0,4"/>
      <ComboBox x:Name="Option" AutomationProperties.Name="Neue Variante auswählen" HorizontalContentAlignment="Stretch"/>
      <StackPanel x:Name="PathPanel" Visibility="Collapsed">
       <TextBlock Text="PROGRAMMDATEI" Foreground="#AFA9C2" FontSize="11" FontWeight="SemiBold" Margin="0,0,0,4"/>
       <Button x:Name="ChooseFile" Content="EXE-Datei auswählen" HorizontalAlignment="Left"/>
       <TextBox x:Name="Path" Text="Noch keine Datei ausgewählt." IsReadOnly="True" TextWrapping="Wrap" MaxHeight="78" VerticalScrollBarVisibility="Auto" Background="#262530" Foreground="White" BorderThickness="0" Padding="8" Margin="0,0,0,9" AutomationProperties.Name="Ausgewählte Programmdatei"/>
      </StackPanel>
      <TextBlock x:Name="Warning" Foreground="#F4BE87" FontSize="12" Margin="0,0,0,7"/>
      <TextBlock Text="ERGEBNIS DER PRÜFUNG" Foreground="#CDCBD8" FontSize="11" FontWeight="SemiBold" Margin="0,0,0,4"/>
      <TextBox x:Name="Result" Background="#15151B" Foreground="#E1DEEE" Padding="10" BorderThickness="0" MinHeight="92" MaxHeight="180" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" AutomationProperties.Name="Ergebnis der Vorschau"/>
     </StackPanel></ScrollViewer>
     <WrapPanel Grid.Row="1" Margin="0,10,0,0"><Button x:Name="Preview" Content="Vorschau prüfen" Background="#205548"/><Button x:Name="Apply" Content="Einzeln anwenden" Background="#6B35FF"/><Button x:Name="Undo" Content="Gesicherten Wert zurücknehmen"/></WrapPanel>
    </Grid>
   </Border>
  </Grid>
  <DockPanel Grid.Row="2" Margin="0,11,0,0"><Button x:Name="CancelPreview" DockPanel.Dock="Right" Content="Prüfung abbrechen" Padding="8,4" Margin="8,0,0,0" IsEnabled="False"/><ProgressBar x:Name="Busy" DockPanel.Dock="Right" Width="80" Height="5" IsIndeterminate="True" Foreground="#BE9DF9" Visibility="Collapsed"/><TextBlock x:Name="Status" Foreground="#C3C0D3" FontSize="12" Text="Bereit. Es wurde nichts geändert."/></DockPanel>
 </Grid>
</Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
 $area=[Windows.SystemParameters]::WorkArea;$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height
 $u=@{};foreach($n in 'Count','Navigation','Search','Group','StatusFilter','Entries','Heading','Meta','Description','Reason','OptionLabel','Option','PathPanel','ChooseFile','Path','Warning','Result','Preview','Apply','Undo','Busy','CancelPreview','Status'){$u[$n]=$w.FindName($n);if(!$u[$n]){throw "Fehlendes Steuerelement $n"}}
 $s=@{Entry=$null;Option='';Ticket=$null;TicketId='';TicketOption='';Path='';TicketPath='';Worker=$null;Handle=$null;Pending='';Prompt=$false;Selecting=$false;CancelRequested=$false}
 $u.Group.ItemsSource=@('Alle Bereiche')+@($entries|ForEach-Object Group|Where-Object {$_}|Sort-Object -Unique)
 $u.Group.SelectedIndex=0;$u.StatusFilter.SelectedIndex=0
 $s.Buttons={
  $busy=$s.Prompt -or $null -ne $s.Worker;$selected=$null -ne $s.Entry
  $ready=(!$busy -and $selected -and $s.Ticket -and $s.Ticket.Success -and $s.Ticket.Stamp -and $s.TicketId -ceq $s.Entry.Id -and $s.TicketOption -ceq $s.Option -and ($s.Entry.Route -ne 'AppGraphics' -or ($s.Path -and $s.TicketPath -ceq $s.Path)))
  $u.Navigation.IsEnabled=!$busy;$u.Option.IsEnabled=!$busy;$u.ChooseFile.IsEnabled=!$busy;$u.Preview.IsEnabled=(!$busy -and $selected -and ($s.Entry.Route -ne 'AppGraphics' -or [bool]$s.Path))
  $u.Apply.IsEnabled=([bool]($ready -and $s.Ticket.CanApply -and $s.Entry.Status -eq 'Einzelaktion'))
  $u.Undo.IsEnabled=([bool]($ready -and $s.Entry.Status -eq 'Einzelaktion' -and $s.Entry.CanUndo -and $s.Ticket.HasBackup))
  $u.Undo.Visibility=if($selected -and $s.Entry.Status -eq 'Einzelaktion' -and $s.Entry.CanUndo){'Visible'}else{'Collapsed'}
  $u.Busy.Visibility=if($busy){'Visible'}else{'Collapsed'}
  $u.CancelPreview.IsEnabled=($null -ne $s.Worker -and $s.Pending -eq 'Preview' -and -not $s.CancelRequested)
  $u.Warning.Text=if(!$selected){''}elseif($s.Entry.Status -eq 'Diagnose'){'Dieser Eintrag bietet eine lesende Diagnose.'}elseif($ready -and $s.Ticket.HasBackup){'Eine passende Sicherung ist vorhanden. Rücknahme erfordert eine Bestätigung.'}elseif($s.Entry.CanUndo){'Eine Rücknahme ist nur mit passender Sicherung möglich.'}else{'Für diese Variante ist keine automatische Rücknahme verfügbar.'}
 }.GetNewClosure()
 $s.Reset={
  $s.Ticket=$null;$s.TicketId='';$s.TicketOption='';$s.TicketPath=''
  $u.Result.Text=if($s.Entry){'Wähle „Vorschau prüfen“. Bis zur Bestätigung wird nichts angewendet.'}else{''}
  $u.Status.Text='Bereit. Es wurde nichts geändert.';& $s.Buttons
 }.GetNewClosure()
 $s.Select={
  $s.Selecting=$true
  try{
   $s.Entry=$u.Entries.SelectedItem;$d=$s.Entry;$s.Option='';$s.Path=''
   $u.Path.Text='Noch keine Datei ausgewählt.';$u.PathPanel.Visibility=if($d -and $d.Route -eq 'AppGraphics'){'Visible'}else{'Collapsed'}
   $u.Heading.Text=if($d){$d.Title}else{'Keine Treffer'}
   $u.Meta.Text=if($d){
    $label="$($d.Id) · $($d.Group) · $($d.Status)"
    if($d.Original -and $d.Original -ne $d.Title){$label+=[Environment]::NewLine+'Ursprünglicher Name: '+$d.Original}
    $label
   }else{''}
   $u.Description.Text=if($d){$d.Description}else{'Suche ändern oder einen anderen Bereich wählen.'}
   $u.Reason.Text=if($d){$d.Reason}else{''}
   $options=@(if($d){$d.Options|Where-Object {$_ -is [string] -and $_}})
   $u.Option.ItemsSource=$options;$u.Option.Visibility=if($options.Count){'Visible'}else{'Collapsed'};$u.OptionLabel.Visibility=$u.Option.Visibility
   if($options.Count){$u.Option.SelectedIndex=0;$s.Option=[string]$u.Option.SelectedItem}
  }finally{$s.Selecting=$false}
  & $s.Reset
 }.GetNewClosure()
 $s.Filter={
  $term=$u.Search.Text.Trim();$group=[string]$u.Group.SelectedItem;$status=if($u.StatusFilter.SelectedItem){[string]$u.StatusFilter.SelectedItem.Content}else{'Alle Status'}
  $result=@(foreach($e in $entries){
   if($group -and $group -ne 'Alle Bereiche' -and $e.Group -ne $group){continue}
   if($status -ne 'Alle Status' -and $e.Status -ne $status){continue}
   if($term -and ($e.Id+' '+$e.Title+' '+$e.Original+' '+$e.Group+' '+$e.Reason+' '+$e.Description).IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
   $e
  })
  $u.Entries.ItemsSource=$result;$u.Count.Text="$($result.Count) von $($entries.Count)"
  if($result.Count){$u.Entries.SelectedIndex=0;$u.Entries.ScrollIntoView($u.Entries.SelectedItem)}else{& $s.Select}
 }.GetNewClosure()
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $s.Run={
  param([ValidateSet('Preview','Apply','Undo')][string]$mode)
  if($s.Worker -or $s.Prompt -or !$s.Entry){return}
  $entry=$s.Entry;$option=[string]$s.Option;$path=if($entry.Route -eq 'AppGraphics'){[string]$s.Path}else{''};$stamp=''
  if($entry.Route -eq 'AppGraphics' -and !$path){$u.Status.Text='Bitte zuerst eine lokale EXE-Datei auswählen.';return}
  if($mode -ne 'Preview'){
   if(!$u[$mode].IsEnabled -or !$s.Ticket){return}
   $stamp=[string]$s.Ticket.Stamp
   $s.Prompt=$true
   try{& $s.Buttons;$answer=Show-TGFReviewConfirmation -Owner $w -Entry $entry -Option $option -Mode $mode -Message ([string]$s.Ticket.Message) -Path $path}
   finally{$s.Prompt=$false;& $s.Buttons}
   if(-not $answer){$u.Status.Text='Abgebrochen. Es wurde keine Aktion gestartet.';return}
   if(!$s.Ticket -or $s.Ticket.Stamp -cne $stamp -or $s.Entry.Id -cne $entry.Id -or $s.Option -cne $option -or ($entry.Route -eq 'AppGraphics' -and $s.Path -cne $path)){& $s.Reset;$u.Status.Text='Die Auswahl hat sich geändert. Bitte erneut prüfen.';return}
  }
  $s.Ticket=$null;$s.Pending=$mode;$s.CancelRequested=$false
  try{
   $s.Worker=[PowerShell]::Create()
   $null=$s.Worker.AddScript({
    param($base,$id,$action,$variant,$token,$chosenPath,$needsPath)
    $ErrorActionPreference='Stop'
    . (Join-Path $base 'TweakEngine.ps1') -ReadOnly:($action -eq 'Preview') 6>$null 3>$null
    . (Join-Path $base 'ReviewLab.ps1')
    if($needsPath){Invoke-TGFReviewAction -Id $id -Action $action -Option $variant -Path $chosenPath -Stamp $token -Confirmed:($action -ne 'Preview')}
    else{Invoke-TGFReviewAction -Id $id -Action $action -Option $variant -Stamp $token -Confirmed:($action -ne 'Preview')}
   }).AddArgument($core).AddArgument($entry.Id).AddArgument($mode).AddArgument($option).AddArgument($stamp).AddArgument($path).AddArgument([bool]($entry.Route -eq 'AppGraphics'))
   & $s.Buttons;$u.Status.Text=if($mode -eq 'Preview'){'Die Auswahl wird geprüft …'}else{'Die bestätigte Aktion wird bearbeitet …'}
   $s.Handle=$s.Worker.BeginInvoke();$timer.Start()
  }catch{if($s.Worker){$s.Worker.Dispose();$s.Worker=$null};& $s.Buttons;$u.Status.Text="Start fehlgeschlagen: $($_.Exception.Message)"}
 }.GetNewClosure()
 $timer.Add_Tick({
  if(!$s.Worker -or !$s.Handle -or !$s.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $out=@($s.Worker.EndInvoke($s.Handle))
   if($s.Worker.HadErrors){throw $s.Worker.Streams.Error[0]}
   if($out.Count -ne 1 -or $out[0].Success -isnot [bool] -or $out[0].Changed -isnot [bool]){throw 'Ergebnis unklar. Zustand vor einer Wiederholung prüfen.'}
   $r=$out[0];$u.Result.Text=[string]$r.Message;$u.Result.ScrollToHome()
   if($s.Pending -eq 'Preview' -and $r.Success -and $r.Stamp){$s.Ticket=$r;$s.TicketId=$s.Entry.Id;$s.TicketOption=$s.Option;$s.TicketPath=if($s.Entry.Route -eq 'AppGraphics'){$s.Path}else{''}}
   $u.Status.Text=if(!$r.Success){if($r.Changed){'Nicht abgeschlossen. Zustand und Sicherung prüfen.'}else{'Prüfung oder Aktion nicht abgeschlossen.'}}elseif($s.Pending -eq 'Preview'){'Vorschau abgeschlossen. Keine Änderung ausgeführt.'}elseif($r.Changed){'Aktion abgeschlossen. Für eine weitere Aktion erneut prüfen.'}else{'Abgeschlossen. Keine Änderung gemeldet.'}
  }catch{$s.Ticket=$null;if($s.CancelRequested){$u.Result.Text='Die Vorschau wurde abgebrochen.';$u.Status.Text='Abgebrochen. Es wurde nichts angewendet.'}else{$u.Result.Text=$_.Exception.Message;$u.Status.Text='Ergebnis nicht bestätigt. Zustand vor Wiederholung prüfen.'}}
  finally{$s.Worker.Dispose();$s.Worker=$null;$s.Handle=$null;$s.Pending='';& $s.Buttons}
 }.GetNewClosure())
 $u.ChooseFile.Add_Click({
  if($s.Worker -or $s.Prompt -or !$s.Entry -or $s.Entry.Route -ne 'AppGraphics'){return}
  $dialog=[Microsoft.Win32.OpenFileDialog]::new()
  $dialog.Title='Lokale Programmdatei auswählen';$dialog.Filter='Anwendungen (*.exe)|*.exe';$dialog.CheckFileExists=$true;$dialog.Multiselect=$false
  if($dialog.ShowDialog($w) -ne $true){return}
  try{
   $file=Get-Item -LiteralPath $dialog.FileName -ErrorAction Stop
   if($file.PSIsContainer -or $file.Extension -ine '.exe' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Bitte eine reguläre EXE-Datei auswählen.'}
   $full=[IO.Path]::GetFullPath($file.FullName)
   if($full.StartsWith('\\')){throw 'Bitte eine lokale Datei wählen.'}
   $drive=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))
   if($drive.DriveType -eq [IO.DriveType]::Network){throw 'Bitte eine lokale Datei wählen.'}
   if($s.Path -cne $full){$s.Path=$full;$u.Path.Text=$full;& $s.Reset;$u.Status.Text='Datei ausgewählt. Bitte die Vorschau erneut prüfen.'}
  }catch{$u.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $u.CancelPreview.Add_Click({
  if($s.Worker -and $s.Pending -eq 'Preview' -and -not $s.CancelRequested){
   $s.CancelRequested=$true;$u.Status.Text='Vorschau wird abgebrochen …'
   try{$null=$s.Worker.BeginStop($null,$null)}catch{$u.Status.Text='Abbruch angefordert. Bitte warten.'}
   & $s.Buttons
  }
 }.GetNewClosure())
 $u.Entries.Add_SelectionChanged({if(!$s.Selecting){& $s.Select}}.GetNewClosure())
 $u.Option.Add_SelectionChanged({if(!$s.Selecting){$s.Option=[string]$u.Option.SelectedItem;& $s.Reset}}.GetNewClosure())
 $u.Search.Add_TextChanged({& $s.Filter}.GetNewClosure())
 $u.Group.Add_SelectionChanged({& $s.Filter}.GetNewClosure())
 $u.StatusFilter.Add_SelectionChanged({& $s.Filter}.GetNewClosure())
 foreach($mode in 'Preview','Apply','Undo'){$button=$u[$mode];$button.Tag=$mode;$button.Add_Click({& $s.Run ([string]$this.Tag)}.GetNewClosure())}
 $w.Add_Closing({param($sender,$eventArgs) if($s.Worker){$eventArgs.Cancel=$true;$u.Status.Text='Bitte die laufende Prüfung oder Aktion abwarten.'}}.GetNewClosure())
 & $s.Filter
 if($InitialId){
  $wanted=@($u.Entries.Items|Where-Object {$_.Id -ceq $InitialId})
  if($wanted.Count -ne 1){$timer.Stop();$w.Close();throw 'Diese Kennung ist nicht in der Tweak-Prüfung enthalten.'}
  $u.Entries.SelectedItem=$wanted[0];$u.Entries.ScrollIntoView($wanted[0])
 }
 if($SelfTest){
  try{
   if(!$s.Entry -or $u.Apply.IsEnabled -or $u.Undo.IsEnabled -or $u.CancelPreview.IsEnabled -or ($s.Entry.Route -eq 'AppGraphics' -and $u.Preview.IsEnabled) -or ($s.Entry.Route -ne 'AppGraphics' -and !$u.Preview.IsEnabled)){throw 'Anfangszustand fehlerhaft.'}
   $original=@($entries|Where-Object {$_.Original -and $_.Original -ne $_.Title})|Select-Object -First 1
   if($original){
    $u.Search.Text=$original.Original
    $matched=@($u.Entries.Items|Where-Object {$_.Id -ceq $original.Id})
    if($matched.Count -ne 1){throw 'Ursprünglicher Name nicht suchbar.'}
    $u.Entries.SelectedItem=$matched[0]
    if($u.Meta.Text -notmatch [regex]::Escape([string]$original.Original)){throw 'Ursprünglicher Name nicht sichtbar.'}
    $u.Search.Clear()
   }
   $appEntry=@($u.Entries.Items|Where-Object Route -eq 'AppGraphics')|Select-Object -First 1
   if($appEntry){
    $u.Entries.SelectedItem=$appEntry
    if($u.PathPanel.Visibility -ne 'Visible' -or $u.Preview.IsEnabled){throw 'EXE-Auswahl fehlt oder Vorschau ohne Datei möglich.'}
    $s.Path='C:\\Mock\\game.exe';& $s.Buttons
    if(!$u.Preview.IsEnabled){throw 'Vorschau mit ausgewählter EXE fehlt.'}
    $s.Ticket=[pscustomobject]@{Success=$true;Stamp='mock';CanApply=$true;HasBackup=$true}
    $s.TicketId=$s.Entry.Id;$s.TicketOption=$s.Option;$s.TicketPath=$s.Path;& $s.Buttons
    if(!$u.Apply.IsEnabled -or !$u.Undo.IsEnabled){throw 'Gültige EXE-Vorschau nicht verwendbar.'}
    $s.Path='C:\\Mock\\other.exe';& $s.Buttons
    if($u.Apply.IsEnabled -or $u.Undo.IsEnabled){throw 'Alte EXE-Vorschau bleibt gültig.'}
    & $s.Reset
   }
   $single=@($u.Entries.Items|Where-Object {@($_.Options).Count -eq 1 -and $_.Options[0]})|Select-Object -First 1
   if($single){
    $u.Entries.SelectedItem=$single
    if($u.Option.Items.Count -ne 1 -or [string]$u.Option.Items[0] -cne [string]$single.Options[0]){throw 'Einzelne Variante wurde nicht als eigener Eintrag dargestellt.'}
   }
   $known=$s.Entry.Id;$u.Search.Text=$known
   if($u.Entries.Items.Count -ne 1 -or $s.Entry.Id -cne $known -or $u.Apply.IsEnabled){throw 'Suche oder Vorschauzustand fehlerhaft.'}
   $u.Search.Text='kein-treffer-tgf'
   if($u.Entries.Items.Count -or $u.Preview.IsEnabled -or $s.Ticket){throw 'Leere Suche fehlerhaft.'}
   $u.Search.Clear();$u.StatusFilter.SelectedIndex=2
   if(@($u.Entries.Items|Where-Object Status -ne 'Diagnose').Count){throw 'Statusfilter fehlerhaft.'}
   return @{Success=$true;Entries=$entries.Count}
  }finally{$timer.Stop();$w.Close()}
 }
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
