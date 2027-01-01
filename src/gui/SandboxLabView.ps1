#Requires -Version 5.1
function Show-TGFSandboxLab {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\SandboxLab.ps1')
 $xml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Sandbox-Labor" Width="850" Height="590" MinWidth="720" MinHeight="480" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner"><Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.2    /    OPTIMIERUNG" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Registry-Rücknahme prüfen" FontSize="25" FontWeight="Bold" Margin="0,6,0,8"/><TextBlock Text="Ausgewählte Einstellungen in einer Windows Sandbox anwenden und zurücknehmen. TGF erstellt die Dateien. Die Sandbox wird erst beim späteren Öffnen der WSB-Datei gestartet." TextWrapping="Wrap" Foreground="#C5C4D8" Margin="0,0,0,12"/></StackPanel><ListBox x:Name="Items" Grid.Row="1" SelectionMode="Extended" Background="#262530" Foreground="White"/><Button x:Name="Export" Grid.Row="2" Content="Sandbox-Dateien erstellen" HorizontalAlignment="Left" Padding="14,8" Margin="0,12,0,0"/><TextBlock x:Name="Status" Grid.Row="3" Text="Eine oder mehrere Kennungen auswählen." Foreground="#B9A4FF" TextWrapping="Wrap" Margin="0,12,0,0"/></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $list=$w.FindName('Items');$button=$w.FindName('Export');$status=$w.FindName('Status')
 $all=[Windows.Controls.CheckBox]::new();$all.Content='Alle geeigneten HKCU-Einstellungen im Gast prüfen';$all.Foreground=[Windows.Media.Brushes]::White;$all.Margin='0,0,0,6'
 $hostPanel=[Windows.Controls.StackPanel]::new();[Windows.Controls.Grid]::SetRow($hostPanel,2)
 $grid=$button.Parent;$grid.Children.Remove($button);[void]$hostPanel.Children.Add($all);[void]$hostPanel.Children.Add($button);[void]$grid.Children.Add($hostPanel)
 foreach($id in Get-TGFSandboxChoices){[void]$list.Items.Add($id)}
 if($SelfTest){try{return @{Success=($list.Items.Count -eq 5 -and $null -ne $button)}}finally{$w.Close()}}
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\SandboxLab.ps1'
 $sourceRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
 $button.Add_Click({
  $ids=@($list.SelectedItems|ForEach-Object {[string]$_});if(-not $all.IsChecked -and -not $ids.Count){$status.Text='Bitte Kennungen auswählen.';return}
  Add-Type -AssemblyName System.Windows.Forms
  $dialog=New-Object Windows.Forms.FolderBrowserDialog
  try{
   $dialog.Description='Übergeordneten Ordner auswählen. TGF erstellt einen neuen Unterordner.'
   if($dialog.ShowDialog() -ne 'OK'){return}
   $target=Join-Path $dialog.SelectedPath ('TGF-Sandbox-'+[guid]::NewGuid().ToString('N'))
   . $core
   $r=New-TGFSandboxLab -Destination $target -SourceRoot $sourceRoot -Ids $ids -AllEligible:([bool]$all.IsChecked)
   $status.Text="Dateien erstellt: $($r.Configuration). Sandbox separat starten."
  }catch{$status.Text=$_.Exception.Message}finally{$dialog.Dispose()}
 }.GetNewClosure())
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
