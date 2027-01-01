#Requires -Version 5.1
function Test-TGFOnboardingAutoStart {
 param([bool]$MarkerExists,[bool]$SkipModeSelection,[bool]$BeginnerMode)
 return (-not $MarkerExists -and -not $SkipModeSelection -and -not $BeginnerMode)
}
function Get-TGFOnboardingSteps {
 param([ValidateSet('de','en')][string]$Language='de')
 if($Language -eq 'en'){@(
  @{Title='Welcome';Message='This optional tour introduces the main tools. Nothing is changed by the tour.'},
  @{Title='Review tweaks';Message='Open the Tweaks tab. Inspect compatibility, backups and risks before applying individual settings.'},
  @{Title='Apps';Message='Open the Apps tab. Review selected apps and installers before confirming an installation.'},
  @{Title='Network';Message='Open the NIC tab to inspect adapters and connection settings. Measurements and changes require separate action.'},
  @{Title='Benchmarks';Message='Open the Benchmarks tab to compare compatible before and after results. The tour starts no measurements.'},
  @{Title='Recovery';Message='Open the Tweaks tab and review saved changes before restoring supported settings.'}
 )}else{@(
  @{Title='Willkommen';Message='Diese freiwillige Tour zeigt die wichtigsten Werkzeuge. Sie ändert keine Einstellungen.'},
  @{Title='Tweaks prüfen';Message='Öffne den Reiter Tweaks. Prüfe Kompatibilität, Sicherung und Risiken vor dem Anwenden einzelner Einstellungen.'},
  @{Title='Apps';Message='Öffne den Reiter Apps. Prüfe ausgewählte Apps und Installer vor der Bestätigung einer Installation.'},
  @{Title='Netzwerk';Message='Öffne den Reiter NIC, um Adapter und Verbindung zu prüfen. Messungen und Änderungen erfordern eine eigene Aktion.'},
  @{Title='Benchmarks';Message='Öffne den Reiter Benchmarks für passende Vorher- und Nachher-Vergleiche. Die Tour startet keine Messung.'},
  @{Title='Rücknahme';Message='Öffne den Reiter Tweaks und prüfe gesicherte Änderungen, bevor du unterstützte Einstellungen zurücknimmst.'}
 )}
}
function Show-TGFOnboardingTour {
 param([hashtable]$Controls,[ValidateSet('de','en')][string]$Language='de',$Owner,[switch]$SelfTest)
 $steps=@(Get-TGFOnboardingSteps -Language $Language)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $xml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0" Width="680" Height="470" MinWidth="480" MinHeight="360" Background="#131218" Foreground="#F4F6FF" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#30242D"/><Setter Property="Foreground" Value="#FFF8FA"/><Setter Property="BorderBrush" Value="#A95458"/><Setter Property="Padding" Value="16,9"/><Setter Property="Margin" Value="4,0"/><Setter Property="MinWidth" Value="100"/><Setter Property="FontWeight" Value="SemiBold"/></Style></Window.Resources>
<Grid Margin="28"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="THE GEEK FREAKS  /  TGF 5.0" Foreground="#FF7777" FontSize="11" FontWeight="Bold"/><TextBlock x:Name="Step" AutomationProperties.AutomationId="TourStep" Foreground="#D0B8BE" Margin="0,8,0,0" FontSize="13"/></StackPanel>
<Border Grid.Row="1" Background="#211B22" BorderBrush="#51363B" BorderThickness="1" CornerRadius="12" Padding="24" Margin="0,18,0,18"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel><TextBlock x:Name="Heading" AutomationProperties.AutomationId="TourHeading" FontSize="25" FontWeight="Bold" TextWrapping="Wrap"/><TextBlock x:Name="Description" AutomationProperties.AutomationId="TourDescription" FontSize="16" Foreground="#DCCDD0" Margin="0,14,0,0" TextWrapping="Wrap"/></StackPanel></ScrollViewer></Border>
<DockPanel Grid.Row="2"><Button x:Name="Skip" AutomationProperties.AutomationId="TourSkip" DockPanel.Dock="Left"/><StackPanel Orientation="Horizontal" HorizontalAlignment="Right"><Button x:Name="Back" AutomationProperties.AutomationId="TourBack"/><Button x:Name="Next" AutomationProperties.AutomationId="TourNext" Background="#A83136"/></StackPanel></DockPanel></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$window=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$window.Owner=$Owner}else{$window.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea;$window.MaxHeight=$area.Height;$window.MaxWidth=$area.Width;$window.MinHeight=[Math]::Min($window.MinHeight,$area.Height);$window.MinWidth=[Math]::Min($window.MinWidth,$area.Width)
 $ui=@{};foreach($n in 'Step','Heading','Description','Skip','Back','Next'){$ui[$n]=$window.FindName($n)}
 $state=@{Index=0;Completed=$false;Skipped=$true}
 $render={
  $i=$state.Index;$ui.Step.Text=if($Language -eq 'en'){"STEP $($i+1) OF $($steps.Count)"}else{"SCHRITT $($i+1) VON $($steps.Count)"}
  $ui.Heading.Text=$steps[$i].Title;$ui.Description.Text=$steps[$i].Message
  $ui.Back.Content=if($Language -eq 'en'){'Back'}else{'Zurück'};$ui.Back.IsEnabled=$i -gt 0
  $ui.Skip.Content=if($Language -eq 'en'){'Skip'}else{'Überspringen'}
  $ui.Next.Content=if($i -eq $steps.Count-1){if($Language -eq 'en'){'Finish'}else{'Fertig'}}elseif($Language -eq 'en'){'Next'}else{'Weiter'}
 }.GetNewClosure()
 $ui.Back.Add_Click({if($state.Index -gt 0){$state.Index--;& $render}}.GetNewClosure())
 $ui.Next.Add_Click({if($state.Index -lt $steps.Count-1){$state.Index++;& $render}else{$state.Completed=$true;$state.Skipped=$false;if(-not $SelfTest){$window.Close()}}}.GetNewClosure())
 $ui.Skip.Add_Click({$state.Completed=$false;$state.Skipped=$true;if(-not $SelfTest){$window.Close()}}.GetNewClosure())
 & $render
 if($SelfTest){
  try{
   if($steps.Count -ne 6 -or $ui.Back.IsEnabled -or !$ui.Next -or !$ui.Skip){throw 'Tour initial state invalid'}
   $ui.Next.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent));if($state.Index -ne 1 -or !$ui.Back.IsEnabled){throw 'Tour next failed'}
   $ui.Back.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent));if($state.Index -ne 0){throw 'Tour back failed'}
   $ui.Skip.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent));if(!$state.Skipped -or $state.Completed){throw 'Tour skip failed'}
   foreach($n in 1..6){$ui.Next.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))}
   if(!$state.Completed -or $state.Skipped -or $state.Index -ne 5){throw 'Tour finish failed'}
   return @{Success=$true;Completed=$true;Skipped=$false;Steps=$steps.Count}
  }finally{$window.Close()}
 }
 $null=$window.ShowDialog()
 return @{Completed=[bool]$state.Completed;Skipped=[bool]$state.Skipped}
}
