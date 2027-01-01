#Requires -Version 5.1
function Show-TGFChocolateyQueue {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\ChocolateyQueue.ps1';. $core
 $communitySource=$script:TGFChocoSource
 $en=('TgfLanguage' -as [type]) -and [TgfLanguage]::English
 $t=if($en){@{Title='Chocolatey package queue';Intro='Only the fixed Chocolatey Community mapping is used. Scripts and dependencies may run. Review package names and licenses before confirming. An existing, trusted Chocolatey installation is required.';Search='Search';Import='Import selection';Export='Export selection';Preview='Review queue';Inventory='Check local versions';Run='Run confirmed queue';Cancel='Cancel after current';Status='Select apps, choose an action and review the queue.';Confirm='Confirm package queue';Question='Run the following Chocolatey packages from the fixed community source? Package scripts and dependencies may run. You are responsible for reviewing licenses. TGF requires package checksums. Uninstall may leave installed software behind.';Empty='Select one or more apps.';Ready='Queue ready; nothing has run.';Stop='Cancellation requested; current package continues.';Done='Queue finished.';Failed='Queue stopped after an error; review the last result.';Cancelled='Queue cancelled after the current package.';Busy='A package is running…';Install='Install';Upgrade='Upgrade';Remove='Remove';Invalid='Select a valid queue first.'}}else{@{Title='Chocolatey-Paketwarteschlange';Intro='Nur die feste Chocolatey-Community-Zuordnung wird verwendet. Paketskripte und Abhängigkeiten können ausgeführt werden. Paketnamen und Lizenzen vor der Bestätigung prüfen. Eine vorhandene vertrauenswürdige Chocolatey-Installation ist erforderlich.';Search='Suche';Import='Auswahl importieren';Export='Auswahl exportieren';Preview='Warteschlange prüfen';Inventory='Lokale Versionen prüfen';Run='Bestätigte Warteschlange starten';Cancel='Nach aktuellem Paket abbrechen';Status='Apps auswählen, Aktion wählen und Warteschlange prüfen.';Confirm='Paketwarteschlange bestätigen';Question='Folgende Chocolatey-Pakete aus der festen Community-Quelle ausführen? Paketskripte und Abhängigkeiten können laufen. Lizenzen müssen selbst geprüft werden. TGF verlangt Paketprüfsummen. Eine Entfernung kann Software zurücklassen.';Empty='Eine oder mehrere Apps auswählen.';Ready='Warteschlange bereit; es wurde nichts ausgeführt.';Stop='Abbruch vorgemerkt; aktuelles Paket läuft zu Ende.';Done='Warteschlange beendet.';Failed='Warteschlange nach einem Fehler gestoppt; letztes Ergebnis prüfen.';Cancelled='Warteschlange nach aktuellem Paket abgebrochen.';Busy='Ein Paket wird bearbeitet …';Install='Installieren';Upgrade='Aktualisieren';Remove='Entfernen';Invalid='Zuerst eine gültige Warteschlange auswählen.'}}
 $xaml=@"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Width="1050" Height="750" MinWidth="780" MinHeight="560" Background="#131218" Foreground="White" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner"><Window.Resources><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/><Setter Property="TextWrapping" Value="Wrap"/></Style><Style TargetType="Button"><Setter Property="Padding" Value="10,7"/><Setter Property="Margin" Value="0,0,8,8"/><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/></Style></Window.Resources><Grid Margin="20"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock x:Name="Heading" FontWeight="Bold" FontSize="25"/><TextBlock x:Name="Intro" Margin="0,8,0,12" Foreground="#CDCBD8"/></StackPanel><WrapPanel Grid.Row="1"><TextBlock x:Name="SearchLabel" VerticalAlignment="Center" Margin="0,0,8,8"/><TextBox x:Name="Search" Width="180" Padding="6" Margin="0,0,10,8"/><ComboBox x:Name="Action" Width="150" Margin="0,0,8,8"/><Button x:Name="Import"/><Button x:Name="Export"/></WrapPanel><Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><ListBox x:Name="List" SelectionMode="Extended" Background="#201F29" Foreground="White" DisplayMemberPath="name"/><TextBox Grid.Column="1" x:Name="Details" Margin="12,0,0,0" Background="#262530" Foreground="White" Padding="12" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"/></Grid><WrapPanel Grid.Row="3" Margin="0,12,0,0"><Button x:Name="Preview"/><Button x:Name="Inventory"/><Button x:Name="InstallCli"/><Button x:Name="Run" IsEnabled="False"/><Button x:Name="Cancel" IsEnabled="False"/></WrapPanel><TextBlock Grid.Row="4" x:Name="Status" Foreground="#BDA8FF"/></Grid></Window>
"@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'};$w.Title=$t.Title
 $area=[Windows.SystemParameters]::WorkArea;$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height
 $u=@{};foreach($n in 'Heading','Intro','SearchLabel','Search','Action','Import','Export','List','Details','Preview','InstallCli','Inventory','Run','Cancel','Status'){$u[$n]=$w.FindName($n)}
 $u.Heading.Text=$t.Title;$u.Intro.Text=$t.Intro;$u.SearchLabel.Text=$t.Search;$u.Status.Text=$t.Status
 foreach($n in 'Import','Export','Preview','Inventory','Run','Cancel'){$u[$n].Content=$t[$n]}
 $u.Action.ItemsSource=@($t.Install,$t.Upgrade,$t.Remove);$u.Action.SelectedIndex=0
 $catalog=Get-TGFChocolateyCatalog;$choices=@($catalog.Values|Sort-Object name,winget)
 if($SelfTest){try{return @{Success=($choices.Count -eq 222 -and !$u.Run.IsEnabled -and !$u.Cancel.IsEnabled)}}finally{$w.Close()}}
 $state=@{Plan=@();Selected=@{};Ticket='';Worker=$null;Handle=$null;Index=0;Cancel=$false;Failed=$false;Mode='';Lines=[Collections.Generic.List[string]]::new()}
 $action={@('install','upgrade','uninstall')[$u.Action.SelectedIndex]}.GetNewClosure()
 $invalidate={$state.Plan=@();$state.Ticket='';$u.Run.IsEnabled=$false}.GetNewClosure()
 $filter={$q=$u.Search.Text.Trim();$u.List.ItemsSource=@($choices|Where-Object {!$q -or ($_.name+' '+$_.winget+' '+($_.packages -join ' ')).IndexOf($q,[StringComparison]::OrdinalIgnoreCase) -ge 0});foreach($entry in $u.List.Items){if($state.Selected.ContainsKey($entry.winget)){$null=$u.List.SelectedItems.Add($entry)}}}.GetNewClosure()
 $state.Filtering=$false
 $updateFilter={$state.Filtering=$true;try{& $filter}finally{$state.Filtering=$false}}.GetNewClosure()
 $u.List.Add_SelectionChanged({param($sender,$event) if($state.Filtering){return};foreach($x in $event.RemovedItems){$state.Selected.Remove($x.winget)};foreach($x in $event.AddedItems){$state.Selected[$x.winget]=$true};& $invalidate}.GetNewClosure())
 $u.Search.Add_TextChanged({& $updateFilter}.GetNewClosure());$u.Action.Add_SelectionChanged({& $invalidate}.GetNewClosure())
 $u.Preview.Add_Click({try{$ids=@($state.Selected.Keys|Sort-Object);$state.Plan=@(Get-TGFChocolateyPlan -Ids $ids -Action (& $action) -Catalog $catalog);$state.Ticket=($ids -join '|')+'|'+(& $action);$u.Details.Text=(@($state.Plan|ForEach-Object {"$($_.App) · $($_.Id)"}) -join [Environment]::NewLine)+[Environment]::NewLine+$communitySource;$u.Run.IsEnabled=$true;$u.Status.Text=$t.Ready}catch{& $invalidate;$u.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $u.Export.Add_Click({try{$ids=@($state.Selected.Keys|Sort-Object);if(!$ids.Count){throw $t.Empty};$json=ConvertTo-TGFChocolateySelection -Ids $ids -Catalog $catalog;$d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON (*.json)|*.json';$d.FileName='TGF-Chocolatey.json';if($d.ShowDialog($w)) {[IO.File]::WriteAllText($d.FileName,$json,[Text.UTF8Encoding]::new($false))}}catch{$u.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $u.Import.Add_Click({try{$d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='JSON (*.json)|*.json';if(!$d.ShowDialog($w)){return};$f=Get-Item -LiteralPath $d.FileName -Force -ErrorAction Stop;if($f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid file.'};$ids=@(ConvertFrom-TGFChocolateySelection -Json ([IO.File]::ReadAllText($f.FullName)) -Catalog $catalog);$state.Selected=@{};foreach($id in $ids){$state.Selected[$id]=$true};& $invalidate;& $updateFilter}catch{$u.Status.Text=$_.Exception.Message}}.GetNewClosure())
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $next={
  if($state.Cancel -or $state.Index -ge $state.Plan.Count){$timer.Stop();$state.Worker=$null;$state.Handle=$null;$u.Run.IsEnabled=$false;$u.Cancel.IsEnabled=$false;foreach($n in 'InstallCli','List','Search','Action','Preview','Inventory','Import','Export'){$u[$n].IsEnabled=$true};$u.Status.Text=if($state.Failed){$t.Failed}elseif($state.Cancel){$t.Cancelled}else{$t.Done};return}
  $item=$state.Plan[$state.Index];$state.Worker=[PowerShell]::Create()
  $null=$state.Worker.AddScript('param($core,$item,$mode) $ErrorActionPreference="Stop"; . $core; $catalog=Get-TGFChocolateyCatalog; $manager=Get-TGFChocolateyManager; $major=Get-TGFChocolateyVersion $manager; if($mode -eq "inventory"){$s=Get-TGFChocolateyPackageState $manager $item.Id $major; @{Success=$true;Message=$(if($s.Installed){$s.Version}else{"not installed"})}}else{Invoke-TGFChocolateyItem -Manager $manager -Major $major -Item $item -Catalog $catalog -Confirmed}').AddArgument($core).AddArgument($item).AddArgument($state.Mode)
  $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
 }.GetNewClosure()
 $timer.Add_Tick({if(!$state.Worker -or !$state.Handle.IsCompleted){return};$timer.Stop()
 if($state.Mode -eq 'setup'){
  try{
   $out=@($state.Worker.EndInvoke($state.Handle))
   if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   if(!$out[-1].Success){throw 'Chocolatey CLI'}
   $u.Status.Text=if($en){'Chocolatey CLI verified.'}else{'Chocolatey CLI geprüft.'}
   if($out[-1].Reboot){$u.Status.Text+=if($en){' Windows requested a restart.'}else{' Windows meldet einen ausstehenden Neustart.'}}
  }catch{$u.Status.Text=$_.Exception.Message}finally{
   $state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null
   foreach($n in 'InstallCli','List','Search','Action','Preview','Inventory','Import','Export'){$u[$n].IsEnabled=$true}
  }
  return
 }
 $item=$state.Plan[$state.Index];try{$output=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors -or !$output.Count){throw (($state.Worker.Streams.Error|ForEach-Object ToString) -join '; ')};$r=$output[-1];$state.Lines.Add(($item.Id+' · '+$r.Message));if(!$r.Success){$state.Cancel=$true;$state.Failed=$true}}catch{$state.Lines.Add(($item.Id+' · '+$_.Exception.Message));$state.Cancel=$true;$state.Failed=$true}finally{$state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null};$state.Index++;$u.Details.Text=$state.Lines -join [Environment]::NewLine;& $next}.GetNewClosure())
 $start={param($mode)
  $ids=@($state.Selected.Keys|Sort-Object);if(!$state.Plan.Count -or $state.Ticket -cne (($ids -join '|')+'|'+(& $action))){$u.Status.Text=$t.Invalid;return}
  if($mode -eq 'run'){$list=($state.Plan|ForEach-Object {$_.Id}) -join ', ';if([Windows.MessageBox]::Show($w,$t.Question+"`n`n"+(& $action)+"`n"+$communitySource+"`n"+$list,$t.Confirm,'YesNo','Warning','No') -ne 'Yes'){return}}
  $state.Mode=$mode;$state.Index=0;$state.Cancel=$false;$state.Failed=$false;$state.Lines.Clear();foreach($n in 'InstallCli','List','Search','Action','Preview','Inventory','Import','Export','Run'){$u[$n].IsEnabled=$false};$u.Cancel.IsEnabled=$true;$u.Status.Text=$t.Busy;& $next
 }.GetNewClosure()
 $u.InstallCli.Content=if($en){'Set up Chocolatey'}else{'Chocolatey einrichten'}
 $u.InstallCli.Add_Click({
  if($state.Worker){return}
  $notice=if($en){'Install Chocolatey CLI 2.8.0 for this computer? TGF downloads the official Windows installer from GitHub and verifies its checksum and publisher signature. This step installs no extra apps.'}else{'Chocolatey CLI 2.8.0 für diesen Computer installieren? TGF lädt das offizielle Windows-Installationspaket von GitHub und prüft Prüfsumme und Herausgebersignatur. Dieser Schritt installiert keine zusätzlichen Apps.'}
  if([Windows.MessageBox]::Show($w,$notice,$t.Title,'YesNo','Question','No') -ne 'Yes'){return}
  & $invalidate
  foreach($n in 'InstallCli','List','Search','Action','Preview','Inventory','Import','Export','Run'){$u[$n].IsEnabled=$false}
  $u.Status.Text=$t.Busy
  $state.Mode='setup';$state.Worker=[PowerShell]::Create()
  try{
   $null=$state.Worker.AddScript('param($core) $ErrorActionPreference="Stop"; . $core; Install-TGFSignedChocolatey -Confirmed').AddArgument($core)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{
   $state.Worker.Dispose();$state.Worker=$null;$state.Handle=$null
   foreach($n in 'InstallCli','List','Search','Action','Preview','Inventory','Import','Export'){$u[$n].IsEnabled=$true}
   $u.Status.Text=$_.Exception.Message
  }
 }.GetNewClosure())
 $u.Run.Add_Click({& $start 'run'}.GetNewClosure());$u.Inventory.Add_Click({& $start 'inventory'}.GetNewClosure());$u.Cancel.Add_Click({$state.Cancel=$true;$u.Cancel.IsEnabled=$false;$u.Status.Text=$t.Stop}.GetNewClosure())
 $w.Add_Closing({param($sender,$event) if($state.Worker){$event.Cancel=$true;$state.Cancel=$true;$u.Status.Text=$t.Stop}}.GetNewClosure())
 & $updateFilter;$null=if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()}
}
