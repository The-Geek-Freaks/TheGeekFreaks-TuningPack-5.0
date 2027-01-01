#Requires -Version 5.1
function Get-TGFHubText {
 param([string]$Text)
 if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){return [TgfLanguage]::Text($Text)}
 return $Text
}
function Get-TGFHubRankBadge {
 param($Kind,$Rank,$Score,[bool]$Own)
 $empty=[pscustomobject]@{Text='';Color='#F6F5FB';Visibility='Collapsed'}
 if($Own -or $Kind -cnotin @('system','cpu','dns') -or $null -eq $Score -or [string]$Rank -cnotmatch '^[123]$'){return $empty}
 switch ([string]$Rank) {
  '1' {return [pscustomobject]@{Text='Gold';Color='#FFD369';Visibility='Visible'}}
  '2' {return [pscustomobject]@{Text=(Get-TGFHubText 'Silber');Color='#D7DFEA';Visibility='Visible'}}
  '3' {return [pscustomobject]@{Text='Bronze';Color='#E6A875';Visibility='Visible'}}
 }
}
function Show-TGFHubConsent {
 param($Owner,[string]$Title,[string]$Message,[string]$AcceptText,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $dialog=[Windows.Window]::new();$dialog.Title=$Title;$dialog.Owner=$Owner;$dialog.WindowStartupLocation='CenterOwner'
 $dialog.Width=760;$dialog.Height=510;$dialog.MinWidth=420;$dialog.MinHeight=320
 $dialog.MaxWidth=[Windows.SystemParameters]::WorkArea.Width;$dialog.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $brush=[Windows.Media.BrushConverter]::new();$dialog.Background=$brush.ConvertFromString('#1A1922');$dialog.Foreground=[Windows.Media.Brushes]::White;$dialog.FontFamily=[Windows.Media.FontFamily]::new('Segoe UI');$dialog.FontSize=14
 $grid=[Windows.Controls.Grid]::new();$grid.Margin='20';$dialog.Content=$grid
 foreach($height in 'Auto','*','Auto'){$row=[Windows.Controls.RowDefinition]::new();$row.Height=[Windows.GridLengthConverter]::new().ConvertFromString($height);$grid.RowDefinitions.Add($row)}
 $heading=[Windows.Controls.TextBlock]::new();$heading.Text=$Title;$heading.FontSize=21;$heading.FontWeight='Bold';$heading.Foreground=[Windows.Media.Brushes]::White;$heading.Margin='0,0,0,12';$heading.TextWrapping='Wrap';[void]$grid.Children.Add($heading)
 $body=[Windows.Controls.TextBox]::new();$body.Text=$Message;$body.IsReadOnly=$true;$body.AcceptsReturn=$true;$body.TextWrapping='Wrap';$body.VerticalScrollBarVisibility='Auto';$body.HorizontalScrollBarVisibility='Disabled';$body.Background=$brush.ConvertFromString('#262530');$body.Foreground=[Windows.Media.Brushes]::White;$body.BorderThickness=0;$body.Padding='12';[Windows.Automation.AutomationProperties]::SetName($body,(Get-TGFHubText 'Vollständige Datenvorschau'));[Windows.Controls.Grid]::SetRow($body,1);[void]$grid.Children.Add($body)
 $buttons=[Windows.Controls.WrapPanel]::new();$buttons.Margin='0,12,0,0';[Windows.Controls.Grid]::SetRow($buttons,2);[void]$grid.Children.Add($buttons)
 $cancel=[Windows.Controls.Button]::new();$cancel.Content=(Get-TGFHubText 'Abbrechen');$cancel.Padding='14,8';$cancel.Margin='0,0,8,6';$cancel.IsCancel=$true;$cancel.IsDefault=$true
 $accept=[Windows.Controls.Button]::new();$accept.Content=$AcceptText;$accept.Padding='14,8';$accept.Background=$brush.ConvertFromString('#6B35FF');$accept.Foreground=[Windows.Media.Brushes]::White
 [void]$buttons.Children.Add($cancel);[void]$buttons.Children.Add($accept);$accept.Add_Click({$dialog.DialogResult=$true}.GetNewClosure())
 if($SelfTest){try{return @{Success=($body.Text -ceq $Message -and $body.VerticalScrollBarVisibility -eq 'Auto' -and $cancel.IsDefault -and -not $accept.IsDefault);Displayed=$body.Text}}finally{$dialog.Close()}}
 return ($dialog.ShowDialog() -eq $true)
}
function Show-TGFOnlineHub {
 [CmdletBinding()]param($Owner,[switch]$SelfTest,[ValidateSet('','system','cpu','dns','profile')][string]$InitialKind='')
 if([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'){throw 'Toplisten benötigen einen STA-Thread.'}
 $ErrorActionPreference='Stop'
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $consentDialog=${function:Show-TGFHubConsent}
 $profileDir=Join-Path (Split-Path -Parent $PSScriptRoot) 'profiles'
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 $xaml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Toplisten und Profile" Width="1120" Height="790" MinWidth="780" MinHeight="540" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner" UseLayoutRounding="True">
 <Window.Resources>
  <Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style>
  <Style TargetType="Button"><Setter Property="Background" Value="#49366B"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="11,8"/><Setter Property="Margin" Value="0,0,8,7"/><Setter Property="BorderBrush" Value="#665C7B"/><Setter Property="Cursor" Value="Hand"/><Setter Property="FontWeight" Value="SemiBold"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="Frame" Background="{TemplateBinding Background}" CornerRadius="7" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Frame" Property="BorderBrush" Value="#C0A2FF"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Frame" Property="BorderBrush" Value="White"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="Frame" Property="Opacity" Value=".46"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType="ComboBox"><Setter Property="Padding" Value="8,6"/><Setter Property="Margin" Value="0,0,8,7"/></Style>
  <Style TargetType="ListBoxItem"><Setter Property="Margin" Value="1,2,5,2"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ListBoxItem"><Border x:Name="Tile" CornerRadius="7" Padding="10,8" Background="#262530" BorderBrush="Transparent" BorderThickness="1"><ContentPresenter/></Border><ControlTemplate.Triggers><Trigger Property="IsSelected" Value="True"><Setter TargetName="Tile" Property="Background" Value="#392551"/><Setter TargetName="Tile" Property="BorderBrush" Value="#B9A4FF"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Tile" Property="BorderBrush" Value="White"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
 </Window.Resources>
 <Grid Margin="20,16"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
  <DockPanel Margin="0,0,0,12"><Border DockPanel.Dock="Right" Background="#173E35" CornerRadius="8" Padding="10,6" VerticalAlignment="Center"><TextBlock x:Name="Count" Foreground="#71E6BA" FontWeight="SemiBold" Text="Noch nicht geladen"/></Border><StackPanel><TextBlock Text="TGF 5.0.1 · COMMUNITY" Foreground="#FF893E" FontSize="11" FontWeight="ExtraBold"/><TextBlock Text="Toplisten &amp; Profile" FontSize="25" FontWeight="Bold"/><TextBlock Text="Vergleichen, Profile prüfen und Ergebnisse bewusst teilen" FontSize="12" Foreground="#CDCBD8"/></StackPanel></DockPanel>
  <WrapPanel Grid.Row="1" x:Name="Navigation" Margin="0,0,0,9">
   <Button x:Name="System" Content="System"/><Button x:Name="Cpu" Content="CPU"/><Button x:Name="Dns" Content="DNS"/><Button x:Name="Profiles" Content="Profile"/>
   <ComboBox x:Name="Period" MinWidth="130" SelectedIndex="2" AutomationProperties.Name="Zeitraum"><ComboBoxItem Content="Woche"/><ComboBoxItem Content="Monat"/><ComboBoxItem Content="Gesamter Zeitraum"/></ComboBox>
   <Button x:Name="Load" Content="Liste laden" Background="#205548"/><Button x:Name="Own" Content="Meine Einträge"/>
  </WrapPanel>
  <Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="42*" MinWidth="230"/><ColumnDefinition Width="58*"/></Grid.ColumnDefinitions>
   <Grid Margin="0,0,14,0"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
    <TextBlock x:Name="ListTitle" Text="System · Gesamt" FontWeight="SemiBold" Margin="4,0,0,7"/>
    <ListBox Grid.Row="1" x:Name="Rows" Background="Transparent" BorderThickness="0" ScrollViewer.HorizontalScrollBarVisibility="Disabled" AutomationProperties.Name="Ranglisteneintrag auswählen"><ListBox.ItemTemplate><DataTemplate><StackPanel><DockPanel><TextBlock DockPanel.Dock="Right" Text="{Binding ScoreText}" Foreground="#71E6BA" FontWeight="SemiBold"/><TextBlock DockPanel.Dock="Left" Text="{Binding MedalText}" Foreground="{Binding MedalColor}" Visibility="{Binding MedalVisibility}" FontWeight="Bold" Margin="0,0,9,0"/><TextBlock Text="{Binding Heading}" FontWeight="SemiBold" TextTrimming="CharacterEllipsis" TextWrapping="NoWrap"/></DockPanel><TextBlock Text="{Binding HardwareText}" Foreground="#C3BFD0" FontSize="11" Margin="0,3,0,0"/></StackPanel></DataTemplate></ListBox.ItemTemplate></ListBox>
    <ScrollViewer Grid.Row="1" x:Name="Intro" Background="#131218" VerticalScrollBarVisibility="Auto"><Border VerticalAlignment="Top" CornerRadius="12" Background="#201F29" Padding="19">
     <StackPanel>
      <TextBlock Text="SO FUNKTIONIERT'S" FontSize="11" Foreground="#FF974E" FontWeight="Bold"/>
      <TextBlock x:Name="IntroTitle" Text="Deine Vergleichsgruppe" FontSize="20" FontWeight="SemiBold" Margin="0,6,0,9"/>
      <TextBlock x:Name="IntroText" Foreground="#D8D5E4" Margin="0,0,0,8"/>
      <Separator Background="#423D4E" Margin="0,10"/>
      <TextBlock Text="01    Liste laden" FontWeight="SemiBold" Foreground="#79E6B9"/>
      <TextBlock Text="Wähle oben den Zeitraum. Beim Abruf wird kein eigener Messwert geteilt." Foreground="#CAC5DB" Margin="0,4,0,14"/>
      <TextBlock Text="02    Einen Eintrag prüfen" FontWeight="SemiBold" Foreground="#79E6B9"/>
      <TextBlock Text="Vergleiche das Ergebnis mit deinem PC. Achte auf den Windows-Build und die Hardware." Foreground="#CAC5DB" Margin="0,4,0,14"/>
      <TextBlock Text="03    Profil übernehmen" FontWeight="SemiBold" Foreground="#79E6B9"/>
      <TextBlock Text="Bei freigegebenen Profilen kannst du jede Einstellung im lokalen Katalog prüfen. Es wird nichts automatisch angewendet." Foreground="#CAC5DB" Margin="0,4,0,0"/>
     </StackPanel>
    </Border></ScrollViewer>
   </Grid>
   <Border Grid.Column="1" Background="#201F29" CornerRadius="12" Padding="16"><Grid><Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><StackPanel>
     <TextBlock x:Name="Heading" Text="Eintrag auswählen" FontSize="21" FontWeight="Bold"/>
     <TextBlock x:Name="Detail" Text="Wähle einen Bereich und lade die Liste. Netzwerkzugriffe starten nur auf deinen Klick." Foreground="#CDCBD8" Margin="0,7,0,12"/>
     <TextBlock x:Name="SelectionInfo" Foreground="#C2B0EE" FontSize="12"/>
     <TextBlock Text="VERGLEICH UND PRÜFUNG" FontSize="11" FontWeight="SemiBold" Foreground="#AFA9C2" Margin="0,12,0,5"/>
     <TextBox x:Name="Result" Background="#15151B" Foreground="#E1DEEE" Padding="10" BorderThickness="0" MinHeight="92" MaxHeight="180" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" AutomationProperties.Name="Ergebnis und Datenvorschau"/>
     <Separator Margin="0,14,0,12" Background="#423D4E"/>
     <TextBlock x:Name="ShareTitle" Text="EIGENES ERGEBNIS" FontSize="11" FontWeight="SemiBold" Foreground="#AFA9C2" Margin="0,0,0,5"/>
     <TextBlock Text="Alias · 2 bis 24 Zeichen, Buchstaben, Ziffern, _ oder -" FontSize="12" Foreground="#CDCBD8"/>
     <TextBox x:Name="Alias" MaxLength="24" Padding="8,6" Background="#262530" Foreground="White" BorderBrush="#5B5870" CaretBrush="White" AutomationProperties.Name="Öffentlicher Alias"/>
     <TextBlock x:Name="ProfileNameLabel" Text="Öffentlicher Profilname" FontSize="12" Foreground="#CDCBD8" Margin="0,8,0,3"/>
     <TextBox x:Name="ProfileName" MaxLength="60" Padding="8,6" Background="#262530" Foreground="White" BorderBrush="#5B5870" CaretBrush="White" AutomationProperties.Name="Öffentlicher Profilname"/>
     <CheckBox x:Name="ShareProfile" Content="Tweak-Auswahl mit Ergebnis teilen" Foreground="White" Margin="0,9,0,5" ToolTip="Standardmäßig ausgeschaltet"/>
     <StackPanel x:Name="ProfileFilePanel" Visibility="Collapsed"><WrapPanel><Button x:Name="ChooseFile" Content="Lokales Profil auswählen"/><Button x:Name="Local" Content="Lokal prüfen"/></WrapPanel><TextBox x:Name="ProfilePath" Text="Noch keine Datei ausgewählt." IsReadOnly="True" TextWrapping="Wrap" MaxHeight="70" VerticalScrollBarVisibility="Auto" Background="#262530" Foreground="White" BorderThickness="0" Padding="8" AutomationProperties.Name="Ausgewählte Profildatei"/></StackPanel>
     <TextBlock Text="Vorschau prüfen. Erst ein weiterer Klick und eine Bestätigung senden Daten." FontSize="12" Foreground="#C5C1D2" Margin="0,10,0,0"/>
    </StackPanel></ScrollViewer>
    <StackPanel Grid.Row="1" Margin="0,10,0,0">
     <WrapPanel><Button x:Name="Compare" Content="Mit meinem PC vergleichen"/><Button x:Name="ProfileReview" Content="Profil prüfen"/><Button x:Name="Open" Content="Im Tweak-Katalog öffnen"/><Button x:Name="Save" Content="Profil als JSON speichern"/></WrapPanel>
     <WrapPanel><Button x:Name="Share" Content="Ergebnis teilen · Vorschau"/><Button x:Name="Submit" Content="Veröffentlichen" Background="#6B35FF"/><Button x:Name="Remove" Content="Eigenen Eintrag löschen"/></WrapPanel>
    </StackPanel>
   </Grid></Border>
  </Grid>
  <DockPanel Grid.Row="3" Margin="0,10,0,0"><Button x:Name="Cancel" DockPanel.Dock="Right" Content="Abruf abbrechen" Padding="8,4" Margin="8,0,0,0" IsEnabled="False"/><ProgressBar x:Name="Busy" DockPanel.Dock="Right" Width="65" Height="5" IsIndeterminate="True" Foreground="#BE9DF9" Visibility="Collapsed"/><TextBlock x:Name="Status" Foreground="#C3C0D3" FontSize="12" Text="Bereit. Noch keine Daten abgerufen."/></DockPanel>
 </Grid>
</Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
 $area=[Windows.SystemParameters]::WorkArea;$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height
 $u=@{};foreach($n in 'Count','Navigation','System','Cpu','Dns','Profiles','Period','Load','Own','ListTitle','Intro','IntroTitle','IntroText','Rows','ProfileNameLabel','Heading','Detail','SelectionInfo','Result','ShareTitle','Alias','ProfileName','ShareProfile','ProfileFilePanel','ChooseFile','Local','ProfilePath','Compare','ProfileReview','Open','Save','Share','Submit','Remove','Cancel','Busy','Status'){$u[$n]=$w.FindName($n);if(!$u[$n]){throw "Fehlendes Element $n"}}
 $s=@{Kind=if($InitialKind){$InitialKind}else{'system'};Own=$false;Row=$null;Ticket=$null;TicketRow=$null;ShareTicket=$null;Input=$null;Path='';Worker=$null;Handle=$null;Pending='';Prompt=$false;CancelRequested=$false;TimerClock=$null;Rows=@();Changing=$false;LoadedAt=$null;Stale=$false}
 $kindLabels=@{system='System';cpu='CPU';dns='DNS';profile=(Get-TGFHubText 'Profile')};$periodIds=@('week','month','all')
 $s.GetPeriod={ $periodIds[$u.Period.SelectedIndex] }.GetNewClosure()
 $s.SetButtons={
  $busy=$s.Prompt -or $null -ne $s.Worker;$selected=$null -ne $s.Row
  $hasProfile=(!$s.Stale -and $selected -and [bool]$s.Row.Id -and -not $s.Own -and $s.Row.ProfileShared -eq $true -and !$s.Row.ProfileUnavailable)
  $ready=($hasProfile -and $s.Ticket -and $s.Ticket.Success -and $s.Ticket.Stamp -and $s.TicketRow -ceq [string]$s.Row.Id)
  $u.Local.IsEnabled=(!$busy -and $s.Kind -eq 'profile' -and [bool]$s.Path)
  $u.Navigation.IsEnabled=!$busy;$u.Rows.IsEnabled=!$busy
  foreach($n in 'Alias','ProfileName','ShareProfile','ChooseFile'){$u[$n].IsEnabled=!$busy}
  if($s.Kind -in 'dns','profile'){$u.ShareProfile.IsEnabled=$false}
  $u.Compare.Visibility=if($s.Own -or $hasProfile -or $s.Kind -eq 'profile'){'Collapsed'}else{'Visible'}
  $u.ProfileReview.Visibility=if($hasProfile -and !$ready){'Visible'}else{'Collapsed'}
  $u.Open.Visibility=if($ready -and $s.Ticket.CanOpen){'Visible'}else{'Collapsed'}
  $u.Save.Visibility=$u.Open.Visibility
  $u.Remove.Visibility=if($s.Own -and $selected -and !$s.Row.Unreadable){'Visible'}else{'Collapsed'}
  $u.Compare.IsEnabled=(!$busy -and !$s.Stale -and $selected -and -not $s.Own);$u.ProfileReview.IsEnabled=(!$busy -and $hasProfile)
  $u.Open.IsEnabled=([bool](!$busy -and $ready -and $s.Ticket.CanOpen));$u.Save.IsEnabled=([bool](!$busy -and $ready -and $s.Ticket.CanOpen))
  $u.Remove.IsEnabled=(!$busy -and $selected -and [bool]$s.Row.Id -and $s.Own -and !$s.Row.Unreadable);$u.Share.IsEnabled=!$busy
  $u.Submit.IsEnabled=([bool](!$busy -and $s.ShareTicket -and $s.ShareTicket.Success -and $s.ShareTicket.Stamp -and $s.Input))
  $u.Cancel.IsEnabled=([bool]($s.Worker -and $s.Pending -in 'List','Compare','Own' -and -not $s.CancelRequested))
  $u.Busy.Visibility=if($busy){'Visible'}else{'Collapsed'}
  $u.ProfileFilePanel.Visibility=if($s.Kind -eq 'profile'){'Visible'}else{'Collapsed'}
  $u.ShareProfile.Visibility=if($s.Kind -in 'system','cpu'){'Visible'}else{'Collapsed'}
  $u.ProfileName.Visibility=if($s.Kind -eq 'profile' -or ($u.ShareProfile.IsChecked -and $s.Kind -ne 'dns')){'Visible'}else{'Collapsed'}
  $u.ProfileNameLabel.Visibility=$u.ProfileName.Visibility
  $u.ShareTitle.Text=if($s.Kind -eq 'profile'){(Get-TGFHubText 'EIGENES PROFIL')}else{(Get-TGFHubText 'EIGENES ERGEBNIS')}
  $u.Share.Content=if($s.Kind -eq 'profile'){(Get-TGFHubText 'Profil teilen · Vorschau')}else{(Get-TGFHubText 'Ergebnis teilen · Vorschau')}
 }.GetNewClosure()
 $s.ResetShare={$s.ShareTicket=$null;$s.Input=$null;& $s.SetButtons}.GetNewClosure()
 $s.ResetRow={$s.Ticket=$null;$s.TicketRow=$null;$s.Row=$null;$u.Heading.Text=(Get-TGFHubText 'Eintrag auswählen');$u.Detail.Text=(Get-TGFHubText 'Wähle einen Bereich und lade die Liste. Netzwerkzugriffe starten nur auf deinen Klick.');$u.SelectionInfo.Text='';& $s.SetButtons}.GetNewClosure()
 $s.ClearRows={
  $s.LoadedAt=$null;$s.Stale=$false;$u.Load.Content=Get-TGFHubText 'Liste laden'
  $s.Changing=$true;try{$u.Rows.ItemsSource=$null;$s.Rows=@()}finally{$s.Changing=$false};& $s.ResetRow;$u.Count.Text=(Get-TGFHubText 'Noch nicht geladen');$u.Result.Text=''
  $u.Intro.Visibility='Visible';$u.IntroTitle.Text=if($s.Kind -eq 'profile'){Get-TGFHubText 'Freigegebene Profile'}elseif(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Compare '+$kindLabels[$s.Kind]}else{$kindLabels[$s.Kind]+' vergleichen'}
  $u.IntroText.Text=switch($s.Kind){
   'cpu'{(Get-TGFHubText 'Nur die CPU-Teilwertung zählt. Eine Hardware-Grafikkarte ist dafür nicht nötig.')}
   'dns'{(Get-TGFHubText 'Der p95 zeigt, wie lange 95 % der Abfragen höchstens dauerten. Kleinere Werte sind besser.')}
   'profile'{(Get-TGFHubText 'Finde freigegebene Einstellungen auch ohne Punktzahl. Die neuesten Profile stehen oben.')}
   default{(Get-TGFHubText 'Hier zählen fünf Messungen mit Hardware-GPU. Für virtuelle PCs eignet sich meist die CPU-Liste.')}
  }
 }.GetNewClosure()
 $s.Select={
  $row=$u.Rows.SelectedItem;$s.Ticket=$null;$s.TicketRow=$null;$s.Row=if($row){$row.Source}else{$null}
  if(!$row){$u.Heading.Text=(Get-TGFHubText 'Eintrag auswählen');$u.Detail.Text=(Get-TGFHubText 'Wähle einen Eintrag aus der Liste.');$u.SelectionInfo.Text=''}
  elseif($s.Own){
   $r=$row.Source
   $u.Heading.Text=if($r.Unreadable){Get-TGFHubText 'Beschädigter Beleg'}else{[string]$r.Alias}
   $u.Detail.Text=(Get-TGFHubText 'Bereich: {0} · Kennung: {1}') -f $kindLabels[$r.Kind],$r.Id
   $u.SelectionInfo.Text=if($r.Unreadable){Get-TGFHubText 'Das Löschrecht für diesen Eintrag ist auf diesem PC nicht lesbar. Die Datei bleibt erhalten.'}else{Get-TGFHubText 'Eigener Eintrag. Löschen erfordert eine Bestätigung.'}
  }
  else{$r=$row.Source;$u.Heading.Text=if($r.ProfileName){[string]$r.ProfileName}else{[string]$r.Alias}
   $score=if($s.Own){(Get-TGFHubText 'Eigener Eintrag')}elseif($r.Kind -eq 'dns'){((Get-TGFHubText 'DNS p95 des langsameren Servers: {0:N2} ms · niedriger ist besser') -f $r.Score)}elseif($r.Kind -eq 'cpu'){((Get-TGFHubText 'CPU-Teilwertung: {0:N2} Punkte') -f $r.Score)}elseif($r.Kind -eq 'profile'){(Get-TGFHubText 'Freigegebenes Profil')}else{((Get-TGFHubText 'Systemwertung: {0:N2} Punkte') -f $r.Score)}
   $u.Detail.Text=@("Alias: $($r.Alias)",((Get-TGFHubText 'Rang: {0} · {1}') -f $r.Rank,$score),"CPU: $($r.CpuClass) · GPU: $($r.GpuClass)",((Get-TGFHubText 'Windows-Build: {0} · Läufe: {1}') -f $r.WindowsBuild,$r.Runs),((Get-TGFHubText 'Datum: {0} · Quelle: {1}') -f $r.Date,$r.Provider)) -join [Environment]::NewLine
   $u.SelectionInfo.Text=if($s.Own){(Get-TGFHubText 'Eigener Eintrag. Löschen erfordert eine Bestätigung.')}elseif($r.ProfileUnavailable){(Get-TGFHubText 'Profil gesperrt. Dein Katalog kennt oder erlaubt nicht alle enthaltenen Einstellungen.')}elseif($r.ProfileShared -eq $true){(Get-TGFHubText 'Ein Profil wurde freigegeben. Vor dem Öffnen zuerst mit diesem PC vergleichen.')}else{(Get-TGFHubText 'Kein freigegebenes Profil verfügbar.')}
  }
  if($s.Stale){$u.SelectionInfo.Text=Get-TGFHubText 'Der letzte Abruf ist fehlgeschlagen. Die angezeigte Liste ist veraltet. Lade sie vor dem Profilimport neu.'}
  $u.Result.Text='';& $s.SetButtons
 }.GetNewClosure()
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $s.Run={
  param([ValidateSet('List','Local','Compare','Save','Open','Preview','Submit','Own','Remove')][string]$action,[string]$path='')
  if($s.Worker -or $s.Prompt){return}
  $kind=$s.Kind;$period=& $s.GetPeriod;$row=$s.Row;$token=''
  $alias=$u.Alias.Text.Trim();$name=$u.ProfileName.Text.Trim()
  $share=if($kind -eq 'profile'){$true}elseif($kind -eq 'dns'){$false}else{[bool]$u.ShareProfile.IsChecked}
  if($action -in 'Compare','Save','Open','Remove' -and (!$row -or $s.Stale -or $row.Unreadable)){return}
  if($action -eq 'Local'){
   if($kind -ne 'profile' -or !$s.Path){return}
   $s.Own=$false;& $s.ClearRows;& $s.ResetShare
  }
  if($action -eq 'Remove'){
   if(!$s.Own -or $row.Kind -cnotin @('system','cpu','dns','profile') -or !$row.Id){$u.Status.Text=(Get-TGFHubText 'Eigener Eintrag oder Bereich ist nicht eindeutig.');return}
   $kind=[string]$row.Kind
  }
  if($action -in 'Save','Open'){
   if(!$s.Ticket -or !$s.Ticket.Stamp -or $s.TicketRow -cne [string]$row.Id -or !$s.Ticket.CanOpen){return}
   $token=[string]$s.Ticket.Stamp
  }
  if($action -in 'Preview','Submit'){
   if($alias -cnotmatch '^[A-Za-z0-9_-]{2,24}$'){$u.Status.Text=(Get-TGFHubText 'Bitte einen Alias mit 2 bis 24 erlaubten Zeichen eingeben.');return}
   if($share -and ([string]::IsNullOrWhiteSpace($name) -or $name.Length -gt 60 -or $name -match '[\x00-\x1f]')){$u.Status.Text=(Get-TGFHubText 'Bitte einen Profilnamen mit 1 bis 60 Zeichen eingeben.');return}
   if($kind -eq 'profile' -and !$s.Path){$u.Status.Text=(Get-TGFHubText 'Bitte ein lokales Profil auswählen.');return}
   if($action -eq 'Preview'){$s.ShareTicket=$null;$s.Input=@{Kind=$kind;Period=$period;Alias=$alias;Name=$name;Share=$share;Path=$s.Path}}
   else{
    if(!$s.ShareTicket -or !$s.ShareTicket.Stamp -or !$s.Input){return}
    $v=$s.Input
    if($v.Kind -cne $kind -or $v.Alias -cne $alias -or $v.Name -cne $name -or $v.Share -ne $share -or $v.Path -cne $s.Path){& $s.ResetShare;$u.Status.Text=(Get-TGFHubText 'Angaben geändert. Bitte eine neue Vorschau erstellen.');return}
    $token=[string]$s.ShareTicket.Stamp
   }
  }
  if($action -in 'Open','Submit','Remove'){
   $title=switch($action){'Open'{(Get-TGFHubText 'Profil lokal prüfen')}'Submit'{(Get-TGFHubText 'Daten veröffentlichen')}default{(Get-TGFHubText 'Eigenen Eintrag löschen')}}
   $message=switch($action){'Submit'{[string]$s.ShareTicket.Message}'Open'{(Get-TGFHubText 'Das freigegebene Profil im lokalen Tweak-Katalog öffnen? Es wird dabei nichts angewendet.')+[Environment]::NewLine+[Environment]::NewLine+[string]$s.Ticket.Message}default{((Get-TGFHubText 'Eigenen Eintrag von {0} löschen? Bereich: {1} · Kennung: {2}. Diese Aktion kann nicht automatisch rückgängig gemacht werden.') -f $row.Alias,$kind,$row.Id)}}
   $button=switch($action){'Submit'{(Get-TGFHubText 'Veröffentlichen')}'Open'{(Get-TGFHubText 'Profil öffnen')}default{(Get-TGFHubText 'Eintrag löschen')}}
   $s.Prompt=$true
   try{& $s.SetButtons;$answer=& $consentDialog -Owner $w -Title $title -Message $message -AcceptText $button}
   finally{$s.Prompt=$false;& $s.SetButtons}
   if(!$answer){$u.Status.Text=(Get-TGFHubText 'Abgebrochen. Es wurde nichts gesendet oder geändert.');return}
   if($action -eq 'Submit'){
    $v=$s.Input
    if(!$s.ShareTicket -or $s.ShareTicket.Stamp -cne $token -or !$v -or $v.Kind -cne $s.Kind -or $v.Alias -cne $u.Alias.Text.Trim() -or $v.Name -cne $u.ProfileName.Text.Trim() -or $v.Path -cne $s.Path){& $s.ResetShare;$u.Status.Text=(Get-TGFHubText 'Angaben geändert. Bitte erneut prüfen.');return}
   }elseif($s.Row -ne $row){$u.Status.Text=(Get-TGFHubText 'Eintrag geändert. Bitte erneut prüfen.');return}
  }
  if($action -in 'List','Own'){
   if($action -eq 'List' -and !$s.Own -and $s.LoadedAt -and $s.Rows.Count){
    # Keep only this window's last successful result for the same board and period.
    $s.Stale=$true;$u.Rows.SelectedIndex=-1;& $s.ResetRow
    $u.Count.Text=(Get-TGFHubText 'Offline · Stand {0}') -f $s.LoadedAt
   }else{$s.Own=($action -eq 'Own');& $s.ClearRows}
  }
  if($action -eq 'Compare'){$s.Ticket=$null;$s.TicketRow=$null;$u.Result.Text=''}
  if($action -eq 'Submit'){$s.ShareTicket=$null}
  $s.Pending=$action;$s.CancelRequested=$false
  try{
   $s.Worker=[PowerShell]::Create()
   $null=$s.Worker.AddScript({
    param($base,$task,$kind,$period,$row,$path,$alias,$profileName,$share,$stamp)
    $ErrorActionPreference='Stop'
    . (Join-Path $base 'TweakEngine.ps1') -ReadOnly 6>$null 3>$null
    . (Join-Path $base 'OnlineHub.ps1')
    . (Join-Path $base 'HubWorkflow.ps1')
    Invoke-TGFHubWorkflow -Action $task -Kind $kind -Period $period -Row $row -Path $path -Alias $alias -ProfileName $profileName -ShareProfile:$share -Stamp $stamp -Confirmed:($task -in 'Open','Submit','Remove')
   }).AddArgument($core).AddArgument($action).AddArgument($kind).AddArgument($period).AddArgument($row).AddArgument($(if($action -in 'Preview','Submit','Local'){$s.Path}else{$path})).AddArgument($alias).AddArgument($name).AddArgument([bool]$share).AddArgument($token)
   & $s.SetButtons
   $u.Status.Text=if($action -in 'List','Own'){(Get-TGFHubText 'Daten werden abgerufen …')}elseif($action -eq 'Submit'){(Get-TGFHubText 'Daten werden gesendet …')}elseif($action -eq 'Remove'){(Get-TGFHubText 'Eintrag wird gelöscht …')}else{(Get-TGFHubText 'Auswahl wird geprüft …')}
   $s.Handle=$s.Worker.BeginInvoke();$s.TimerClock=[Diagnostics.Stopwatch]::StartNew();$timer.Start()
  }catch{if($s.Worker){$s.Worker.Dispose();$s.Worker=$null};$s.Pending='';& $s.SetButtons;$u.Status.Text=(Get-TGFHubText 'Start fehlgeschlagen: {0}') -f $_.Exception.Message}

 }.GetNewClosure()
 $timer.Add_Tick({
  if(!$s.Worker -or !$s.Handle){return}
  if(!$s.Handle.IsCompleted){
   if($s.Pending -in 'List','Compare','Own' -and $s.TimerClock.Elapsed.TotalSeconds -gt 30 -and !$s.CancelRequested){$s.CancelRequested=$true;$u.Status.Text=(Get-TGFHubText 'Zeitlimit erreicht. Abruf wird abgebrochen …');try{$null=$s.Worker.BeginStop($null,$null)}catch{};& $s.SetButtons}
   return
  }
  $timer.Stop();$action=$s.Pending
  try{
   $out=@($s.Worker.EndInvoke($s.Handle))
   if($s.Worker.HadErrors){throw $s.Worker.Streams.Error[0]}
   if($out.Count -ne 1 -or $out[0].Success -isnot [bool]){throw (Get-TGFHubText 'Antwort ist unvollständig.')}
   $r=$out[0]
   if(!$r.Success -and $action -eq 'List'){
    $u.Result.Text=[string]$r.Message;$u.Load.Content=Get-TGFHubText 'Erneut versuchen'
    if($s.Stale){
     $u.Status.Text=Get-TGFHubText 'Der letzte Abruf ist fehlgeschlagen. Die angezeigte Liste ist veraltet. Lade sie vor dem Profilimport neu.'
    }else{
     $u.Status.Text=Get-TGFHubText 'Die Liste konnte nicht aktualisiert werden.'
     $u.IntroTitle.Text=Get-TGFHubText 'Liste nicht erreichbar';$u.IntroText.Text=[string]$r.Message
    }
   }elseif(!$r.Success){$u.Result.Text=[string]$r.Message;$u.Status.Text=if($action -in 'Submit','Remove'){(Get-TGFHubText 'Ergebnis nicht bestätigt. Vor einer Wiederholung zuerst „Meine Einträge“ prüfen.')}else{(Get-TGFHubText 'Anfrage nicht abgeschlossen.')}}
   elseif($action -in 'List','Own'){
    $s.Stale=$false
    if(!$s.Own){$s.LoadedAt=[DateTime]::Now.ToString('HH:mm:ss');$u.Load.Content=Get-TGFHubText 'Liste aktualisieren'}
    $s.Rows=@($r.Rows|Where-Object {$null -ne $_});$display=@(foreach($row in $s.Rows){
     $badge=Get-TGFHubRankBadge -Kind $row.Kind -Rank $row.Rank -Score $row.Score -Own ([bool]$s.Own)
     $rank=if(-not $s.Own -and $row.Kind -cne 'profile' -and $row.Rank){'#'+$row.Rank+' · '}else{''}
     $scoreText=if($s.Own -or $row.Kind -eq 'profile' -or $null -eq $row.Score){''}elseif($row.Kind -eq 'dns'){('{0:N2} ms' -f $row.Score)}elseif($row.Kind -eq 'cpu'){((Get-TGFHubText '{0:N2} CPU-Pkt.') -f $row.Score)}else{((Get-TGFHubText '{0:N2} Pkt.') -f $row.Score)}
     $heading=if($row.Kind -eq 'profile' -and $row.ProfileName){[string]$row.ProfileName}else{[string]$row.Alias}
     $parts=if($row.Kind -eq 'dns'){@([string]$row.Provider,[string]$row.WindowsBuild)}elseif($row.Kind -eq 'profile'){@((Get-TGFHubText 'von ')+[string]$row.Alias,[string]$row.CpuClass,[string]$row.GpuClass,[string]$row.WindowsBuild)}else{@([string]$row.CpuClass,[string]$row.GpuClass,[string]$row.WindowsBuild)}
     if($s.Own){
      $heading=if($row.Unreadable){Get-TGFHubText 'Beschädigter Beleg'}else{[string]$row.Alias}
      $parts=@($kindLabels[$row.Kind],[string]$row.Id)
     }
     if($row.ProfileShared){$parts=@($parts)+@(if($row.ProfileUnavailable){(Get-TGFHubText 'Profil nicht kompatibel')}else{((Get-TGFHubText 'Profil · {0} Tweaks') -f $row.tweakIds.Count)})}
     [pscustomobject]@{Source=$row;Heading=$rank+$heading;ScoreText=$scoreText;MedalText=$badge.Text;MedalColor=$badge.Color;MedalVisibility=$badge.Visibility;HardwareText=($parts|Where-Object {$_}) -join ' · '}
    })
    $s.Changing=$true;try{$u.Rows.ItemsSource=$display}finally{$s.Changing=$false}
    $u.Intro.Visibility=if($display.Count){'Collapsed'}else{'Visible'}
    if(!$display.Count){
     $u.IntroTitle.Text=if($s.Own){(Get-TGFHubText 'Noch keine eigenen Einträge')}else{(Get-TGFHubText 'Noch keine Einträge')}
     $u.IntroText.Text=if($s.Own){(Get-TGFHubText 'Du kannst deine Freigaben hier mit demselben Windows-Konto zurücknehmen.')}else{(Get-TGFHubText 'Versuche einen längeren Zeitraum oder eine andere Liste.')}
    }
    $u.Count.Text=if($display.Count -eq 1){(Get-TGFHubText '1 Eintrag')}else{((Get-TGFHubText '{0} Einträge') -f $display.Count)};$u.ListTitle.Text=if($s.Own){(Get-TGFHubText 'Meine Einträge')}else{$kindLabels[$s.Kind]+' · '+(Get-TGFHubText ([string]$u.Period.SelectedItem.Content))+$(if($s.Kind -eq 'dns'){(Get-TGFHubText ' · p95 in ms, kleiner ist besser')}else{''})}
    $u.Status.Text=if($display.Count){(Get-TGFHubText 'Eintrag auswählen. Freiwillige Angaben sind nicht unabhängig geprüft.')}else{(Get-TGFHubText 'Keine Einträge gefunden.')}
    if($r.Skipped -gt 0){
     $u.Status.Text=if($s.Own){Get-TGFHubText 'Lokale Daten sind unvollständig. Einige Löschbelege sind nicht lesbar und bleiben erhalten.'}else{(Get-TGFHubText '{0} ungültige Einträge wurden übersprungen. Die Originalränge bleiben erhalten.') -f $r.Skipped}
    }
   }elseif($action -in 'Compare','Local'){
    if($action -eq 'Local'){
     $s.Row=$r.LocalRow;$u.Heading.Text=$s.Row.profileName
     $u.Detail.Text=Get-TGFHubText 'Lokale Datei'
     $u.SelectionInfo.Text=Get-TGFHubText 'Dieses Profil ist nur lokal geöffnet. Es wurde nichts veröffentlicht.'
    }
    $s.Ticket=$r;$s.TicketRow=[string]$s.Row.Id;$u.Result.Text=[string]$r.Message;$u.Result.ScrollToHome();$u.Status.Text=if($r.CanOpen){(Get-TGFHubText 'Lokale Prüfung abgeschlossen. Profil kann geöffnet oder gespeichert werden.')}else{(Get-TGFHubText 'Vergleichsergebnis und Hinweise prüfen.')}
   }elseif($action -eq 'Preview'){
    if(!$r.Stamp){throw (Get-TGFHubText 'Vorschau enthält keine Prüfkennung.')}
    $s.ShareTicket=$r;$u.Result.Text=[string]$r.Message;$u.Result.ScrollToHome();$u.Status.Text=(Get-TGFHubText 'Datenvorschau prüfen. Erst „Veröffentlichen“ öffnet die Bestätigung.')
   }else{
    $u.Result.Text=[string]$r.Message;$u.Status.Text=if($action -eq 'Remove'){(Get-TGFHubText 'Löschanfrage abgeschlossen. Liste bei Bedarf neu laden.')}elseif($action -eq 'Submit'){(Get-TGFHubText 'Veröffentlichung abgeschlossen. Liste bei Bedarf neu laden.')}else{(Get-TGFHubText 'Aktion abgeschlossen.')}
    if($action -eq 'Remove'){$s.Changing=$true;try{$s.Row=$null;$u.Rows.ItemsSource=$null}finally{$s.Changing=$false};$u.Heading.Text=(Get-TGFHubText 'Eintrag entfernt');$u.Detail.Text=(Get-TGFHubText 'Für den aktuellen Stand die eigenen Einträge erneut laden.');$u.SelectionInfo.Text='';$u.Count.Text=(Get-TGFHubText 'Liste neu laden');$u.Intro.Visibility='Visible';$u.IntroTitle.Text=(Get-TGFHubText 'Freigabe zurückgenommen');$u.IntroText.Text=(Get-TGFHubText 'Meine Einträge zeigt deine übrigen Freigaben.')}
   }
  }catch{
   $s.Ticket=$null;$s.ShareTicket=$null
   $u.Result.Text=if($s.CancelRequested){(Get-TGFHubText 'Abruf wurde abgebrochen oder das Zeitlimit erreicht.')}else{(Get-TGFHubText $_.Exception.Message)}
   $u.Status.Text=if($action -in 'Submit','Remove'){(Get-TGFHubText 'Ergebnis nicht bestätigt. Vor einer Wiederholung zuerst „Meine Einträge“ prüfen.')}else{(Get-TGFHubText 'Anfrage nicht abgeschlossen. Bitte Verbindung und Meldung prüfen.')}
  }finally{$s.Worker.Dispose();$s.Worker=$null;$s.Handle=$null;$s.Pending='';& $s.SetButtons}
 }.GetNewClosure())
 $s.Switch={
  param([string]$kind)
  if($s.Worker -or $s.Prompt){return}
  $s.Kind=$kind;$s.Own=$false;$s.Path='';$u.ProfilePath.Text=(Get-TGFHubText 'Noch keine Datei ausgewählt.')
  $s.Changing=$true;try{$u.ShareProfile.IsChecked=$false}finally{$s.Changing=$false}
  & $s.ResetShare;& $s.ClearRows;$u.ListTitle.Text=$kindLabels[$kind]+' · '+(Get-TGFHubText ([string]$u.Period.SelectedItem.Content))
  foreach($n in 'System','Cpu','Dns','Profiles'){$u[$n].Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#49366B')}
  $active=switch($kind){'cpu'{'Cpu'}'dns'{'Dns'}'profile'{'Profiles'}default{'System'}}
  $u[$active].Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#7146BC')
  $u.Status.Text=(Get-TGFHubText 'Bereich ausgewählt. Liste nur auf Klick laden.');& $s.SetButtons
 }.GetNewClosure()
 foreach($name in 'System','Cpu','Dns','Profiles'){
  $u[$name].Tag=switch($name){'Cpu'{'cpu'}'Dns'{'dns'}'Profiles'{'profile'}default{'system'}}
  $u[$name].Add_Click({& $s.Switch ([string]$this.Tag)}.GetNewClosure())
 }
 $u.Period.Add_SelectionChanged({if(!$s.Changing){$s.Own=$false;& $s.ResetShare;& $s.ClearRows;$u.ListTitle.Text=$kindLabels[$s.Kind]+' · '+(Get-TGFHubText ([string]$u.Period.SelectedItem.Content))}}.GetNewClosure())
 $u.Rows.Add_SelectionChanged({if(!$s.Changing){& $s.Select}}.GetNewClosure())
 foreach($n in 'Alias','ProfileName'){$u[$n].Add_TextChanged({if(!$s.Changing){& $s.ResetShare}}.GetNewClosure())}
 $u.ShareProfile.Add_Checked({if(!$s.Changing){& $s.ResetShare}}.GetNewClosure());$u.ShareProfile.Add_Unchecked({if(!$s.Changing){& $s.ResetShare}}.GetNewClosure())
 $u.ChooseFile.Add_Click({
  if($s.Worker -or $s.Prompt){return}
  $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter=(Get-TGFHubText 'TGF-Profil (*.json)|*.json');$dialog.Title=(Get-TGFHubText 'Lokales oder mitgeliefertes Profil auswählen');$dialog.CheckFileExists=$true
  $profiles=$profileDir;if(Test-Path -LiteralPath $profiles -PathType Container){$dialog.InitialDirectory=$profiles}
  if($dialog.ShowDialog($w) -ne $true){return}
  try{$f=Get-Item -LiteralPath $dialog.FileName -ErrorAction Stop;if($f.PSIsContainer -or $f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Extension -ine '.json'){throw (Get-TGFHubText 'Bitte eine reguläre JSON-Datei bis 1 MiB auswählen.')};$full=[IO.Path]::GetFullPath($f.FullName);if($s.Path -cne $full){if($s.Row.LocalFile){& $s.ResetRow;$u.Result.Text=''};$s.Path=$full;$u.ProfilePath.Text=$full;& $s.ResetShare;$u.Status.Text=(Get-TGFHubText 'Profil ausgewählt. Bitte Datenvorschau erstellen.')}}catch{$u.Status.Text=$_.Exception.Message}
 }.GetNewClosure())
 $u.Local.Add_Click({& $s.Run 'Local'}.GetNewClosure())
 $u.Load.Add_Click({& $s.Run 'List'}.GetNewClosure());$u.Own.Add_Click({& $s.Run 'Own'}.GetNewClosure())
 $u.Compare.Add_Click({& $s.Run 'Compare'}.GetNewClosure());$u.ProfileReview.Add_Click({& $s.Run 'Compare'}.GetNewClosure())
 $u.Open.Add_Click({& $s.Run 'Open'}.GetNewClosure());$u.Share.Add_Click({& $s.Run 'Preview'}.GetNewClosure())
 $u.Submit.Add_Click({& $s.Run 'Submit'}.GetNewClosure());$u.Remove.Add_Click({& $s.Run 'Remove'}.GetNewClosure())
 $u.Save.Add_Click({if(!$u.Save.IsEnabled -or !$s.Row -or !$s.Ticket){return};$dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter=Get-TGFHubText 'TGF-Profil (*.json)|*.json';$dialog.FileName=Get-TGFHubText 'TGF-Profil.json';$dialog.OverwritePrompt=$false;if($dialog.ShowDialog($w)){& $s.Run 'Save' $dialog.FileName}}.GetNewClosure())
 $u.Cancel.Add_Click({if($s.Worker -and $s.Pending -in 'List','Compare','Own' -and !$s.CancelRequested){$s.CancelRequested=$true;$u.Status.Text=(Get-TGFHubText 'Abruf wird abgebrochen …');try{$null=$s.Worker.BeginStop($null,$null)}catch{$u.Status.Text=(Get-TGFHubText 'Abbruch angefordert. Bitte warten.')};& $s.SetButtons}}.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs)if($s.Worker){$eventArgs.Cancel=$true;$u.Status.Text=if($s.Pending -in 'Submit','Remove'){(Get-TGFHubText 'Die laufende Anfrage erst abwarten. Bei unklarem Ergebnis „Meine Einträge“ prüfen.')}else{(Get-TGFHubText 'Bitte den laufenden Abruf abwarten oder abbrechen.')}}}.GetNewClosure())
 & $s.Switch $s.Kind
 if($SelfTest){
  try{
   if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English -and $u.ListTitle.Text -match 'Gesamt|Woche|Monat'){throw 'Untranslated leaderboard period'}
   if($s.Worker -or $s.Rows.Count -or $s.Ticket -or $s.ShareTicket -or $u.Submit.IsEnabled -or $u.Open.IsEnabled -or $u.ShareProfile.IsChecked){throw 'Ungültiger Anfangszustand.'}
   $rows=@(
    [pscustomobject]@{Source=[pscustomobject]@{Id='A';Alias='A';ProfileShared=$false};Heading='A';ScoreText='';HardwareText=''},
    [pscustomobject]@{Source=[pscustomobject]@{Id='B';Alias='B';ProfileShared=$true};Heading='B';ScoreText='';HardwareText=''}
   )
   $u.Rows.ItemsSource=$rows;$u.Rows.SelectedIndex=0
   if(!$u.Compare.IsEnabled -or $u.ProfileReview.IsEnabled -or $u.Open.IsEnabled -or $u.Save.IsEnabled){throw 'Nicht geteiltes Profil wurde freigegeben.'}
   $u.Rows.SelectedIndex=1
   if(!$u.ProfileReview.IsEnabled -or $u.Open.IsEnabled -or $u.Save.IsEnabled){throw 'Profilvorschau fehlt oder Prüfung wurde umgangen.'}
   $s.Ticket=[pscustomobject]@{Success=$true;Stamp='mock';CanOpen=$true};$s.TicketRow='B';& $s.SetButtons
   if(!$u.Open.IsEnabled -or !$u.Save.IsEnabled){throw 'Bestätigtes Profil nicht verfügbar.'}
   $u.Rows.SelectedIndex=0
   if($u.Open.IsEnabled -or $u.Save.IsEnabled -or $s.Ticket){throw 'Alte Profilprüfung blieb bei Auswahlwechsel gültig.'}
   & $s.ClearRows
   $u.Alias.Text='Test_User';$u.ProfileName.Text='Testprofil'
   $u.Profiles.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
   if($s.Kind -ne 'profile' -or $u.ProfileFilePanel.Visibility -ne 'Visible' -or $u.Share.Content -ne (Get-TGFHubText 'Profil teilen · Vorschau') -or $s.Worker){throw 'Profilbereich fehlerhaft.'}
   $u.Dns.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
   if($s.Kind -ne 'dns' -or $u.ShareProfile.Visibility -ne 'Collapsed' -or $s.Worker){throw 'DNS-Bereich fehlerhaft.'}
   $warning=('Testdaten '+('X'*500))
   $proof=Show-TGFHubConsent -Title 'Vorschau' -Message $warning -AcceptText 'Senden' -SelfTest
   if(!$proof.Success -or $proof.Displayed -cne $warning){throw 'Vorschau im Dialog unvollständig.'}
   return @{Success=$true;Kinds=4}
  }finally{$timer.Stop();$w.Close()}
 }
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
