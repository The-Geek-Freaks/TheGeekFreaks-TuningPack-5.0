#Requires -Version 5.1
function Show-TGFNetworkProPlugin {
 [CmdletBinding()]param($Owner,[ValidateSet('de','en')][string]$Language='de',[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $en=$Language -ceq 'en'
 if(-not (Get-Command Invoke-TGFQoSPlugin -ErrorAction SilentlyContinue)){. (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\TGFQoSPlugin.ps1')}
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Network Pro" Width="760" Height="650" MinWidth="580" MinHeight="500" Background="#17151e" Foreground="#f8f6ff" WindowStartupLocation="CenterOwner" FontFamily="Segoe UI" FontSize="14">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock x:Name="TitleText" FontSize="24" FontWeight="Bold"/><TextBlock x:Name="Intro" TextWrapping="Wrap" Foreground="#d1c9da" Margin="0,6,0,14"/></StackPanel>
<StackPanel Grid.Row="1"><TextBlock x:Name="PathLabel"/><DockPanel Margin="0,6,0,12"><Button x:Name="Browse" DockPanel.Dock="Right" Margin="8,0,0,0" Padding="12,6"/><TextBox x:Name="Path" Background="#292633" Foreground="White" CaretBrush="White" Padding="8"/></DockPanel></StackPanel>
<StackPanel Grid.Row="2"><TextBlock x:Name="ProfileLabel"/><DockPanel Margin="0,6,0,8"><TextBox x:Name="Custom" DockPanel.Dock="Right" Width="90" Margin="8,0,0,0" Padding="8" Background="#292633" Foreground="White"/><ComboBox x:Name="Profile" Padding="6"/></DockPanel><TextBlock x:Name="Help" TextWrapping="Wrap" Foreground="#d1c9da" Margin="0,0,0,12"/></StackPanel>
<WrapPanel Grid.Row="3"><Button x:Name="Preview" Padding="14,8" Margin="0,0,8,8"/><Button x:Name="Apply" Padding="14,8" Margin="0,0,8,8"/><Button x:Name="Undo" Padding="14,8" Margin="0,0,8,8"/></WrapPanel>
<TextBox x:Name="Output" Grid.Row="4" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#25222d" Foreground="#f8f6ff" BorderThickness="0" Padding="12"/>
<TextBlock x:Name="Status" Grid.Row="5" Margin="0,12,0,0" TextWrapping="Wrap" Foreground="#f0c992"/></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$area=[Windows.SystemParameters]::WorkArea;$w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height;$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height)
 $u=@{};foreach($n in 'TitleText','Intro','PathLabel','Path','Browse','ProfileLabel','Profile','Custom','Help','Preview','Apply','Undo','Output','Status'){$u[$n]=$w.FindName($n)}
 $u.TitleText.Text='Network Pro · QoS';$u.Intro.Text=if($en){'Review a Windows QoS marking for one application. The application is never started.'}else{'Windows-QoS-Markierung für eine Anwendung prüfen. Die Anwendung wird nicht gestartet.'}
 $u.PathLabel.Text=if($en){'Full local EXE path (also for undo of a deleted file)'}else{'Vollständiger lokaler EXE-Pfad (auch zur Rücknahme einer gelöschten Datei)'}
 $u.Browse.Content=if($en){'Browse…'}else{'Auswählen…'};$u.ProfileLabel.Text=if($en){'DSCP profile'}else{'DSCP-Profil'}
 $profiles=@([pscustomobject]@{Name='Gaming';Value=34},[pscustomobject]@{Name=$(if($en){'Voice'}else{'Sprache'});Value=46},[pscustomobject]@{Name='Streaming';Value=34},[pscustomobject]@{Name='Standard';Value=0},[pscustomobject]@{Name=$(if($en){'Custom'}else{'Eigener Wert'});Value=-1})
 $u.Profile.DisplayMemberPath='Name';$u.Profile.ItemsSource=$profiles;$u.Custom.Text='34';$u.Profile.SelectedIndex=0;$u.Custom.IsEnabled=$false
 $u.Help.Text=if($en){'DSCP 0–63 marks outgoing traffic; routers may ignore or rewrite it. Values do not guarantee priority. Custom accepts whole numbers.'}else{'DSCP 0–63 markiert ausgehenden Verkehr; Router können die Markierung ignorieren oder ändern. Ein Wert garantiert keine Priorität. Eigener Wert: ganze Zahl.'}
 $u.Preview.Content=if($en){'Preview'}else{'Vorschau'};$u.Apply.Content=if($en){'Apply'}else{'Anwenden'};$u.Undo.Content=if($en){'Undo'}else{'Rücknahme'}
 $state=@{Stamp='';Path='';Dscp=-1;Backup=$false}
 $reset={$state.Stamp='';$state.Backup=$false;$u.Apply.IsEnabled=$false;$u.Undo.IsEnabled=$false;$u.Status.Text=if($en){'Review a fresh preview.'}else{'Bitte erneut Vorschau erstellen.'}}
 $u.Path.Add_TextChanged($reset);$u.Custom.Add_TextChanged($reset);$u.Profile.Add_SelectionChanged({$u.Custom.IsEnabled=($u.Profile.SelectedItem.Value -eq -1);& $reset})
 $u.Browse.Add_Click({$dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='Executable (*.exe)|*.exe';$dialog.CheckFileExists=$true;if($dialog.ShowDialog($w)){$u.Path.Text=$dialog.FileName}})
 $u.Preview.Add_Click({
  & $reset;$value=0;$selected=$u.Profile.SelectedItem
  if(!$selected){return};if($selected.Value -eq -1){if(![int]::TryParse($u.Custom.Text,[ref]$value) -or $value -lt 0 -or $value -gt 63){$u.Status.Text=if($en){'Enter a whole number from 0 to 63.'}else{'Ganze Zahl von 0 bis 63 eingeben.'};return}}else{$value=[int]$selected.Value}
  $path=$u.Path.Text.Trim();$result=Invoke-TGFQoSPlugin -Mode Preview -AppPath $path -Dscp $value -Language $Language
  $u.Output.Text=[string]$result.Message
  if(!$result.Success -or !$result.Stamp){$u.Status.Text=if($en){'Preview failed.'}else{'Vorschau fehlgeschlagen.'};return}
  $state.Stamp=[string]$result.Stamp;$state.Path=$path;$state.Dscp=$value;$state.Backup=[bool]$result.HasBackup
  if($null -ne $result.OriginalDscp){$u.Output.Text+=[Environment]::NewLine+$(if($en){'Saved rule DSCP: '}else{'DSCP der gesicherten Regel: '})+$result.OriginalDscp}
  $u.Apply.IsEnabled=!$state.Backup;$u.Undo.IsEnabled=$state.Backup;$u.Status.Text=if($en){'Preview ready. Confirm separately before changing.'}else{'Vorschau bereit. Änderung wird separat bestätigt.'}
 })
 $change={param($mode)
  if(!$state.Stamp){return};$question=if($en){'Proceed with this QoS change? Administrator rights are required.'}else{'Diese QoS-Änderung ausführen? Administratorrechte sind erforderlich.'}
  if([Windows.MessageBox]::Show($w,$question,'Network Pro','YesNo','Warning','No') -ne 'Yes'){return}
  $result=Invoke-TGFQoSPlugin -Mode $mode -AppPath $state.Path -Dscp $state.Dscp -Stamp $state.Stamp -Confirmed -Language $Language
  & $reset;$u.Output.Text=[string]$result.Message;$u.Status.Text=if($result.Success){if($en){'Operation confirmed. Preview again for the current state.'}else{'Vorgang bestätigt. Aktuellen Zustand erneut prüfen.'}}else{if($en){'Operation not confirmed. Inspect the message before retrying.'}else{'Vorgang nicht bestätigt. Meldung vor Wiederholung prüfen.'}}
 }
 $u.Apply.Add_Click({& $change 'Apply'});$u.Undo.Add_Click({& $change 'Undo'});& $reset
 if($SelfTest){try{if($u.Profile.Items.Count -ne 5 -or $u.Apply.IsEnabled -or $u.Undo.IsEnabled){throw 'Initial state failed'};return @{Success=$true}}finally{$w.Close()}}
 $null=$w.ShowDialog()
}
