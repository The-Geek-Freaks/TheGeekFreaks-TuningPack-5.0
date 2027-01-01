#Requires -Version 5.1
. (Join-Path $PSScriptRoot '..\core\TGFHyperVSetup.ps1')
function Show-TGFNicTeamWizard {
 param($Owner,[switch]$SelfTest,[string]$Language='')
 Add-Type -AssemblyName PresentationFramework
 $xaml = '<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Title="TGF 5.0.2 · Hyper-V / LBFO / SET" Width="760" Height="560" Background="#0D111B" Foreground="#F4F6FF" WindowStartupLocation="CenterOwner"><Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><ScrollViewer VerticalScrollBarVisibility="Auto"><TextBlock Name="Details" TextWrapping="Wrap"/></ScrollViewer><WrapPanel Grid.Row="1"><Button Name="Scan" Margin="0,8,8,0" Padding="12,8"/><Button Name="Install" Margin="0,8,8,0" Padding="12,8" IsEnabled="False"/><Button Name="Undo" Margin="0,8,0,0" Padding="12,8" IsEnabled="False"/></WrapPanel></Grid></Window>'
 $reader=New-Object System.Xml.XmlNodeReader ([xml]$xaml);$w=[Windows.Markup.XamlReader]::Load($reader)
 if($Owner){$w.Owner=$Owner}
 $en=if($Language){$Language -eq 'en'}else{(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)}
 $scan=$w.FindName('Scan');$install=$w.FindName('Install');$undo=$w.FindName('Undo');$details=$w.FindName('Details')
 $teamButton=[Windows.Controls.Button]::new();$teamButton.Padding='12,8';$teamButton.Margin='8,8,0,0';$teamButton.Content=if($en){'Server teams'}else{'Server-Teams'};[void]$scan.Parent.Children.Add($teamButton)
 $teamView=${function:Show-TGFNicTeamLifecycleWindow}
 $teamButton.Add_Click({& $teamView -Owner $w -Language $(if($en){'en'}else{'de'})}.GetNewClosure())
 $scan.Content=if($en){'Check requirements'}else{'Voraussetzungen prüfen'};$install.Content=if($en){'Install Hyper-V'}else{'Hyper-V installieren'};$undo.Content=if($en){'Undo installation'}else{'Installation zurücknehmen'}
 $details.Text=if($en){'Check this PC first. No network team will be created.'}else{'Zuerst diesen PC prüfen. Es wird kein Netzwerkteam erstellt.'}
 $state=@{Preview=$null;Worker=$null;Handle=$null;Action='';File=(Join-Path $PSScriptRoot '..\core\TGFHyperVSetup.ps1')}
 $timer=[Windows.Threading.DispatcherTimer]::new()
 $timer.Interval=[TimeSpan]::FromMilliseconds(250)
 $run={
    param($Action,[bool]$ApproveImplicit=$false)
    if($state.Worker){return}
    $teamButton.IsEnabled=$false;$scan.IsEnabled=$false;$install.IsEnabled=$false;$undo.IsEnabled=$false
    $state.Action=$Action
    $details.Text=if($en){'Windows is processing the request. This may take a few minutes.'}else{'Windows bearbeitet die Anfrage. Das kann einige Minuten dauern.'}
    try{
       $state.Worker=[PowerShell]::Create()
       $null=$state.Worker.AddScript({
            param($file,$action,$previous,$implicit)
            $ErrorActionPreference='Stop'
            . $file
            if($action -eq 'Preview'){return Get-TGFHyperVSetupPreview}
            $result=Invoke-TGFHyperVSetup -Action $action -Stamp $previous.Stamp -Confirmed -ApproveImplicit:$implicit -ExpectedImplicit $previous.Recovery.ImplicitToken
            . (Join-Path (Split-Path -Parent $file) 'JournalSchema.ps1')
            Write-TGFActivity -Type Bonding -Id HyperV -Action $action -Success ([bool]$result.Success) -Count @($result.Details).Count -Message $result.Message
            return $result
       }).AddArgument($state.File).AddArgument($Action).AddArgument($state.Preview).AddArgument($ApproveImplicit)
       $state.Handle=$state.Worker.BeginInvoke()
       $timer.Start()
    }catch{
       if($state.Worker){$state.Worker.Dispose();$state.Worker=$null}
       $details.Text=$_.Exception.Message
       $teamButton.IsEnabled=$true;$scan.IsEnabled=$true
    }
 }
 $timer.Add_Tick({
    if(!$state.Handle -or !$state.Handle.IsCompleted){return}
    $timer.Stop()
    $state.Preview=$null
    try{
       $output=@($state.Worker.EndInvoke($state.Handle))
       if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
       if(!$output.Count){throw 'Windows did not return a result.'}
       $p=$output[-1]
       if($state.Action -eq 'Preview'){
          $state.Preview=$p
          $lines=@(
            "$($p.Edition) · Windows $($p.Build) · Hyper-V $($p.State)"
            if($en){"Supported edition = $($p.Supported) · Virtualization checks = $($p.HardwareReady)"}else{"Unterstützte Edition = $($p.Supported) · Virtualisierungsprüfung = $($p.HardwareReady)"}
            ''
            if($en){'Physical adapters'}else{'Physische Adapter'}
            foreach($adapter in $p.Adapters){"$($adapter.Name) · $($adapter.Status) · $($adapter.Description)"}
            ''
            if($en){'Components checked and their current states'}else{'Geprüfte Komponenten und ihre aktuellen Zustände'}
            foreach($feature in $p.Impact){"$($feature.Id) · $($feature.Original)"}
            if($p.Recovery.UndoInfo){$p.Recovery.UndoInfo}
            if(!$p.HasBackup -and !$p.CanInstall){
              if($en){'Installation unavailable. Check the edition, firmware, pending reboot and existing Windows feature backup.'}else{'Installation nicht verfügbar. Prüfe Edition, Firmware, ausstehende Neustarts und bestehende Sicherungen von Windows-Funktionen.'}
            }
            ''
            if($en){'Manage Hyper-V here. On Windows Server, choose Server teams to review LBFO or SET with dedicated adapters.'}else{'Hier verwaltest du Hyper-V. Unter Server-Teams prüfst du LBFO oder SET auf Windows Server mit eigenen Adaptern.'}
          )
          $details.Text=$lines -join [Environment]::NewLine
          $install.IsEnabled=$p.CanInstall;$undo.IsEnabled=$p.HasBackup
       }else{
          $message=if(!$en -or !$p.Success){$p.Message}elseif($state.Action -eq 'Apply'){'Windows accepted the Hyper-V installation. Check the feature status again.'}else{'Windows accepted the restore operation. Check the feature status again.'}
          if($p.RestartNeeded){$message+=[Environment]::NewLine+$(if($en){'Restart Windows manually before continuing.'}else{'Starte Windows manuell neu, bevor du fortfährst.'})}
          $details.Text=$message
       }
    }catch{$details.Text=$_.Exception.Message}
    finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;$teamButton.IsEnabled=$true;$scan.IsEnabled=$true}
 })
 $w.Add_Closing({param($sender,$eventArgs)if($state.Worker){$eventArgs.Cancel=$true}})
 $scan.Add_Click({& $run 'Preview'})
 $install.Add_Click({
    if(!$state.Preview.CanInstall){return}
    $question=if($en){'Enable Hyper-V and required components? This can affect virtualization software. Restart Windows manually when requested.'}else{'Hyper-V mit den benötigten Komponenten aktivieren? Das kann andere Virtualisierungssoftware beeinflussen. Bei Bedarf Windows manuell neu starten.'}
    if([Windows.MessageBox]::Show($w,$question,'Hyper-V','YesNo','Warning','No') -eq 'Yes'){& $run 'Apply'}
 })
 $undo.Add_Click({
    $p=$state.Preview
    if(!$p.HasBackup){return}
    $q=if($en){'Undo the installation recorded by this wizard?'}else{'Die von diesem Assistenten gesicherte Installation zurücknehmen?'}
    if([Windows.MessageBox]::Show($w,$q,'Hyper-V','YesNo','Warning','No') -ne 'Yes'){return}
    $implicit=[bool]$p.Recovery.NeedsImplicitApproval
    if($implicit){
       $question=if($en){'Additional components will also be disabled. Review and confirm separately.'}else{'Weitere Komponenten werden deaktiviert. Liste prüfen und separat bestätigen.'}
       if(!$p.Recovery.UndoInfo -or !$p.Recovery.ImplicitToken){return}
       if([Windows.MessageBox]::Show($w,($question+[Environment]::NewLine+$p.Recovery.UndoInfo),'Hyper-V','YesNo','Warning','No') -ne 'Yes'){return}
    }
    & $run 'Undo' $implicit
 })
 if($SelfTest){try{return @{Success=($scan.IsEnabled -and !$install.IsEnabled -and !$undo.IsEnabled -and $details.Text.Length -gt 0)}}finally{$w.Close()}}
 if('TgfToolHost' -as [type]){[void][TgfToolHost]::Show($w)}else{[void]$w.ShowDialog()}
}

function Show-TGFNicTeamLifecycleWindow {
 param($Owner,[string]$Language='',[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $en=if($Language){$Language -eq 'en'}else{(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)}
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\EmbeddedTeaming.ps1'
 $ml={param($de,$english) if($en){return $english};return $de}.GetNewClosure()
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="870" Height="685" MinWidth="630" MinHeight="460" Background="#15141B" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources>
 <Style TargetType="Button"><Setter Property="Background" Value="#342F43"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,9"/><Setter Property="Margin" Value="0,6,9,0"/><Setter Property="BorderBrush" Value="#534B63"/><Setter Property="FontWeight" Value="SemiBold"/><Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#18151D"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value=".53"/></Trigger></Style.Triggers></Style>
 <Style TargetType="Label"><Setter Property="Foreground" Value="#D2C6EF"/><Setter Property="Padding" Value="0,8,0,6"/></Style>
 <Style TargetType="ComboBox"><Setter Property="Padding" Value="7,6"/><Setter Property="Margin" Value="0,0,9,4"/></Style>
</Window.Resources>
<Grid Margin="22"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="WINDOWS SERVER    /    LBFO + SET" FontSize="12" Foreground="#FF9B5B" FontWeight="Bold"/>
<TextBlock x:Name="Title" FontSize="24" FontWeight="Bold" Margin="0,4,0,5"/>
<TextBlock x:Name="Info" TextWrapping="Wrap" Foreground="#C9C4D5" Margin="0,0,0,8"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<StackPanel><Label x:Name="NameLabel"/><TextBox x:Name="Team" Margin="0,0,9,4" Text="TGF-Team" Padding="8,7"/></StackPanel>
<StackPanel Grid.Column="1"><Label x:Name="TypeLabel"/><ComboBox x:Name="Kind"/></StackPanel>
<StackPanel Grid.Column="2"><Label x:Name="BalanceLabel"/><ComboBox x:Name="Balance"/></StackPanel></Grid>
<DockPanel Grid.Row="2" Margin="0,10">
<Button x:Name="Refresh" DockPanel.Dock="Bottom" HorizontalAlignment="Left"/>
<Label x:Name="PortLabel" DockPanel.Dock="Top"/>
<ListBox x:Name="Ports" SelectionMode="Multiple" Background="#211E2B" BorderBrush="#4B455D" DisplayMemberPath="Label" Foreground="#F3F4FC">
<ListBox.ItemContainerStyle><Style TargetType="ListBoxItem"><Setter Property="Padding" Value="10,8"/><Style.Triggers><Trigger Property="IsSelected" Value="True"><Setter Property="Foreground" Value="#14121B"/></Trigger><Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#14121B"/></Trigger></Style.Triggers></Style></ListBox.ItemContainerStyle>
</ListBox></DockPanel>
<TextBox Grid.Row="3" x:Name="Result" Height="107" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#211E2B" Foreground="#F7F1FF" Padding="12" BorderBrush="#4B455D"/>
<WrapPanel Grid.Row="4"><Button x:Name="Preview"/><Button x:Name="Apply" Background="#6536DE" IsEnabled="False"/><Button x:Name="Undo" IsEnabled="False"/></WrapPanel>
</Grid>
</Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$win=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner -and $Owner.IsVisible){$win.Owner=$Owner}
 $win.MaxWidth=[Windows.SystemParameters]::WorkArea.Width;$win.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $u=@{};foreach($n in 'Title','Info','NameLabel','TypeLabel','BalanceLabel','PortLabel','Team','Kind','Balance','Refresh','Ports','Preview','Apply','Undo','Result'){$u[$n]=$win.FindName($n)}
 $u.Title.Text=& $ml 'Netzwerkadapter bündeln' 'Team network adapters'
 $win.Title='TGF 5.0.2 · '+$u.Title.Text
 $u.Info.Text=& $ml 'Nutze nur freie physische Ports ohne DHCP und eigene IP-, Routen- oder DNS-Einträge. Halte einen getrennten Verwaltungszugang offen. SET erstellt einen externen Switch für VMs ohne Verwaltungsanschluss.' 'Use spare physical adapters with DHCP disabled and no configured addresses, routes or DNS. Keep an independent management connection. SET creates an external VM switch without a management port.'
 $u.NameLabel.Content=& $ml 'Name · TGF-…' 'Name · TGF-…'
 $u.TypeLabel.Content=& $ml 'Typ und Modus' 'Type and mode'
 $u.BalanceLabel.Content=& $ml 'Lastverteilung' 'Load balancing'
 $u.PortLabel.Content=& $ml 'Zwei bis acht Adapter auswählen' 'Select two to eight adapters'
 $u.Refresh.Content=& $ml 'Adapter neu laden' 'Reload adapters'
 $u.Preview.Content=& $ml 'Vorschau' 'Preview';$u.Apply.Content=& $ml 'Verbund erstellen' 'Create team'
 $u.Undo.Content=& $ml 'Eigenen Verbund entfernen' 'Remove owned team'
 $u.Kind.ItemsSource=@('LBFO · SwitchIndependent','LBFO · LACP','LBFO · Static','SET · Hyper-V')
 $state=@{Stamp='';Worker=$null;Handle=$null;Action='';Params=$null}
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(180)
 $clear={$state.Stamp='';$state.Params=$null;$u.Apply.IsEnabled=$false;$u.Undo.IsEnabled=$false}.GetNewClosure()
 $u.Kind.Add_SelectionChanged({
  $u.Balance.ItemsSource=if($u.Kind.SelectedIndex -eq 3){@('Dynamic','HyperVPort')}else{@('Dynamic','HyperVPort','IPAddresses','MacAddresses','TransportPorts')}
  $u.Balance.SelectedIndex=0;& $clear
 }.GetNewClosure())
 $u.Balance.Add_SelectionChanged($clear);$u.Team.Add_TextChanged($clear);$u.Ports.Add_SelectionChanged($clear)
 $u.Kind.SelectedIndex=0
 $setBusy={param($active)foreach($n in 'Preview','Refresh','Team','Kind','Balance','Ports'){$u[$n].IsEnabled=!$active}}.GetNewClosure()
 $run={param($action)
  if($state.Worker){return}
  $set=$u.Kind.SelectedIndex -eq 3
  $params=@{Name=$u.Team.Text.Trim();Members=@($u.Ports.SelectedItems|ForEach-Object Name);Algorithm=[string]$u.Balance.SelectedItem;Action=$action}
  if(!$set){$params.Mode=@('SwitchIndependent','LACP','Static')[$u.Kind.SelectedIndex]}
  if($action -in 'Apply','Undo'){
   if(!$state.Stamp){return}
   $question=if($action -eq 'Apply'){& $ml 'Diesen Verbund erstellen? Die Verbindung kann abbrechen.' 'Create this team? Connectivity may be interrupted.'}else{& $ml 'Geprüften TGF-Verbund entfernen oder den offenen Beleg abschließen?' 'Remove this verified TGF team or close its recovery receipt?'}
   $details=$params.Name+' · '+$u.Kind.SelectedItem+' · '+$params.Algorithm
   if($action -eq 'Apply'){$details+=[Environment]::NewLine+($params.Members -join ', ')}
   if([Windows.MessageBox]::Show($win,$question+[Environment]::NewLine+$details+[Environment]::NewLine+$u.Result.Text,$win.Title,'YesNo','Warning','No') -ne 'Yes'){return}
   $params.Stamp=$state.Stamp;$params.Confirmed=$true
  }
  & $clear;& $setBusy $true
  $state.Action=$action
  $u.Result.Text=& $ml 'Windows prüft die Adapter. Bitte warten …' 'Windows is checking adapters. Please wait…'
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript({
    param($path,$set,$params)
    $ErrorActionPreference='Stop'
    if($params.Action -ceq 'Load'){
     if([int](Get-CimInstance Win32_OperatingSystem).ProductType -notin 2,3){throw 'LBFO ist nur auf Windows Server unterstützt.'}
     return @(Get-NetAdapter -Physical -ErrorAction Stop|Sort-Object Name|ForEach-Object {
      [pscustomobject]@{Name=$_.Name;Label=($_.Name+'   ·   '+$_.Status+'   ·   '+$_.LinkSpeed+'   ·   '+$_.InterfaceDescription)}
     })
    }
    . $path
    if($set){Invoke-TGFSetLifecycle @params}else{Invoke-TGFNicTeamLifecycle @params}
   }).AddArgument($core).AddArgument($set).AddArgument($params)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{if($state.Worker){$state.Worker.Dispose()};$state.Worker=$null;& $setBusy $false;$u.Result.Text=$_.Exception.Message}
 }.GetNewClosure()
 $tr={param([string]$v)if($en -and ('TgfLanguage' -as [type])){return [TgfLanguage]::Text($v)};return $v}.GetNewClosure()
 $timer.Add_Tick({
  if(!$state.Worker -or !$state.Handle.IsCompleted){return}
  $timer.Stop()
  try{
   $items=@($state.Worker.EndInvoke($state.Handle))
   if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   if($state.Action -eq 'Load'){
    $u.Ports.ItemsSource=$items
    $u.Result.Text=& $ml 'Adapter und Modus wählen, dann Vorschau prüfen. Für die Rücknahme genügen der vorhandene Teamname und der Typ.' 'Choose ports and a mode, then review. For removal, select the existing team name and type.'
   }else{
    if($items.Count -ne 1 -or $items[0].Success -isnot [bool]){throw 'Unbekannter Teamstatus.'}
    $r=$items[0];$u.Result.Text=& $tr $r.Message
    if($state.Action -eq 'Preview' -and $r.Success){
     $state.Stamp=$r.Stamp
     $u.Apply.IsEnabled=[bool]$r.CanApply;$u.Undo.IsEnabled=[bool]$r.HasBackup
    }
   }
  }catch{$u.Result.Text=& $tr $_.Exception.GetBaseException().Message}
  finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null;& $setBusy $false}
 }.GetNewClosure())
 $u.Refresh.Add_Click({& $run 'Load'}.GetNewClosure());$u.Preview.Add_Click({& $run 'Preview'}.GetNewClosure())
 $u.Apply.Add_Click({& $run 'Apply'}.GetNewClosure());$u.Undo.Add_Click({& $run 'Undo'}.GetNewClosure())
 $win.Add_Closing({param($sender,$event)if($state.Worker){$event.Cancel=$true}}.GetNewClosure())
 if($SelfTest){try{
  if($u.Balance.Items.Count -ne 5 -or $u.Apply.IsEnabled -or $u.Undo.IsEnabled){throw 'Invalid team initial state.'}
  $u.Kind.SelectedIndex=3
  if($u.Balance.Items.Count -ne 2 -or $u.Apply.IsEnabled -or $u.Undo.IsEnabled){throw 'Invalid SET mode.'}
  return @{Success=$true}
 }finally{$timer.Stop();$win.Close()}}
 $win.Add_ContentRendered({& $run 'Load'}.GetNewClosure())
 $null=if('TgfToolHost' -as [type]){[TgfToolHost]::Show($win)}else{$win.ShowDialog()}
}
