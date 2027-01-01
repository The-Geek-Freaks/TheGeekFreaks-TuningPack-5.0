#Requires -Version 5.1
function Show-TGFCompanionTools {
 [CmdletBinding()]param($Owner,[ValidateSet('de','en')][string]$Language='de',[switch]$SelfTest,[string]$InitialId)
 if(!$PSBoundParameters.ContainsKey('Language') -and ('TgfLanguage' -as [type]) -and [TgfLanguage]::English){$Language='en'}
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $en=$Language -ceq 'en';$core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
 if(!(Get-Command Get-TGFCompanionDefinitions -ErrorAction SilentlyContinue)){. (Join-Path $core 'CompanionTools.ps1')}
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0 · Companion Tools" Width="830" Height="640" MinWidth="620" MinHeight="480" Background="#17151e" Foreground="#f6f2fa" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="22"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock x:Name="Title" FontSize="24" FontWeight="Bold"/><TextBlock x:Name="Intro" Foreground="#cec6da" TextWrapping="Wrap" Margin="0,6,0,14"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="220"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
<ListBox x:Name="Tools" DisplayMemberPath="Name" Background="#25222d" Foreground="White"/>
<StackPanel Grid.Column="1" Margin="18,0,0,0"><TextBlock x:Name="Selected" FontSize="19" FontWeight="Bold"/><TextBlock x:Name="Hint" TextWrapping="Wrap" Foreground="#d0cad9" Margin="0,8"/>
<TextBox x:Name="Path" Background="#292633" Foreground="White" CaretBrush="White" Padding="8"/>
<WrapPanel Margin="0,10,0,8"><Button x:Name="Browse" Padding="10,7" Margin="0,0,6,6"/><Button x:Name="Save" Padding="10,7" Margin="0,0,6,6"/><Button x:Name="Preview" Padding="10,7" Margin="0,0,6,6"/><Button x:Name="Launch" Padding="10,7" Margin="0,0,6,6"/><Button x:Name="Source" Padding="10,7" Margin="0,0,6,6"/></WrapPanel>
<TextBox x:Name="Output" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Height="180" Background="#25222d" Foreground="White" Padding="10"/></StackPanel></Grid>
<TextBlock x:Name="Status" Grid.Row="2" Margin="0,12,0,0" TextWrapping="Wrap" Foreground="#f0c992"/></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner};$area=[Windows.SystemParameters]::WorkArea;$w.MaxWidth=$area.Width;$w.MaxHeight=$area.Height;$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width);$w.MinHeight=[Math]::Min($w.MinHeight,$area.Height)
 $u=@{};foreach($n in 'Title','Intro','Tools','Selected','Hint','Path','Browse','Save','Preview','Launch','Source','Output','Status'){$u[$n]=$w.FindName($n)}
 $u.Title.Text=if($en){'Companion tools'}else{'Zusatzwerkzeuge'}
 $u.Intro.Text=if($en){'Select a tool and review its executable before starting it. No downloads run automatically.'}else{'Werkzeug wählen und Programmdatei vor dem Start prüfen. Downloads starten nicht automatisch.'}
 $u.Hint.Text=if($en){'Enter or select a local EXE. Publisher and signature are shown, not guaranteed.'}else{'Lokale EXE eingeben oder auswählen. Herausgeber und Signatur werden angezeigt, nicht garantiert.'}
 $u.Browse.Content=if($en){'Browse…'}else{'Auswählen…'};$u.Save.Content=if($en){'Remember path'}else{'Pfad merken'};$u.Preview.Content=if($en){'Review'}else{'Prüfen'};$u.Launch.Content=if($en){'Start'}else{'Starten'};$u.Source.Content=if($en){'Vendor page'}else{'Herstellerseite'}
 $u.Tools.ItemsSource=@(Get-TGFCompanionDefinitions);$state=@{Proof=$null}
 $reset={$state.Proof=$null;$u.Launch.IsEnabled=$false;$u.Status.Text=if($en){'Review the selected file.'}else{'Ausgewählte Datei prüfen.'}}
 $u.Path.Add_TextChanged($reset)
 $u.Tools.Add_SelectionChanged({
  $tool=$u.Tools.SelectedItem;if(!$tool){return};$u.Selected.Text=$tool.Name;$u.Path.Text=''
  try{$candidate=@(Get-TGFCompanionCandidates $tool|Where-Object {Test-Path -LiteralPath $_ -PathType Leaf}|Select-Object -First 1);if($candidate.Count){$u.Path.Text=$candidate[0]}}catch{$u.Status.Text=$_.Exception.Message}
  $u.Output.Text=if($tool.Risk){if($en){'This tool can change system settings. Review every action in the tool.'}else{'Dieses Werkzeug kann Systemeinstellungen ändern. Jede Aktion dort prüfen.'}}else{''}
  & $reset
 })
 $u.Browse.Add_Click({$dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='Executable (*.exe)|*.exe';$dialog.CheckFileExists=$true;if($dialog.ShowDialog($w)){$u.Path.Text=$dialog.FileName}})
 $u.Save.Add_Click({try{if(!$u.Tools.SelectedItem){return};$null=Get-TGFCompanionProof $u.Path.Text.Trim();Save-TGFCompanionPath -Id $u.Tools.SelectedItem.Id -Path $u.Path.Text.Trim();$u.Status.Text=if($en){'Path saved.'}else{'Pfad gespeichert.'}}catch{$u.Status.Text=$_.Exception.Message}})
 $u.Preview.Add_Click({
  & $reset;try{if(!$u.Tools.SelectedItem){return};$proof=Get-TGFCompanionProof $u.Path.Text.Trim();$state.Proof=$proof;$u.Output.Text=@($(if($en){'Path: '}else{'Pfad: '})+$proof.Path,$(if($en){'Product: '}else{'Produkt: '})+$proof.Product,('Version: '+$proof.Version),$(if($en){'Signature: '}else{'Signatur: '})+$proof.Signature,$(if($en){'Publisher: '}else{'Herausgeber: '})+$proof.Publisher,('SHA-256: '+$proof.Hash)) -join [Environment]::NewLine;$u.Launch.IsEnabled=$true;$u.Status.Text=if($en){'Review identity and signature; confirmation is required.'}else{'Identität und Signatur prüfen; Bestätigung ist erforderlich.'}}catch{$u.Output.Text=$_.Exception.Message}
 })
 $u.Launch.Add_Click({
  if(!$state.Proof){return}
  $text=if($en){'Start this exact file? It can make its own system changes.'}else{'Diese konkrete Datei starten? Sie kann eigene Systemänderungen ausführen.'}
  if([Windows.MessageBox]::Show($w,$text,'TGF 5.0','YesNo','Warning','No') -ne 'Yes'){return}
  try{Start-TGFCompanion $state.Proof;& $reset;$u.Status.Text=if($en){'Start requested.'}else{'Start angefordert.'}}catch{& $reset;$u.Status.Text=$_.Exception.Message}
 })
 $u.Source.Add_Click({$tool=$u.Tools.SelectedItem;if(!$tool){return};$question=if($en){'Open this external vendor page?'}else{'Diese externe Herstellerseite öffnen?'};if([Windows.MessageBox]::Show($w,($question+[Environment]::NewLine+$tool.Url),'TGF 5.0','YesNo','Question','No') -eq 'Yes'){Start-Process -FilePath $tool.Url -ErrorAction Stop}})
 & $reset
 if($SelfTest){try{if($u.Tools.Items.Count -ne 8 -or $u.Launch.IsEnabled){throw 'Initial state failed'};return @{Success=$true}}finally{$w.Close()}}
 $u.Tools.SelectedIndex=0
 if($InitialId){foreach($option in $u.Tools.Items){if($option.Id -ceq $InitialId){$u.Tools.SelectedItem=$option;break}}}
 if('TgfToolHost' -as [type]){[void][TgfToolHost]::Show($w)}else{[void]$w.ShowDialog()}
}
