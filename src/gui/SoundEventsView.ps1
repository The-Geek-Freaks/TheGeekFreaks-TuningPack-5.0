#Requires -Version 5.1
function Show-TGFSoundEvents {
 param($Owner,[switch]$SelfTest)
 $english=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
 Add-Type -AssemblyName PresentationFramework
 . (Join-Path (Split-Path -Parent $PSScriptRoot) 'core\SoundEvents.ps1')
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.1 · Ereignisklänge" Width="760" Height="550" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner"><Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.1    /    STUDIO" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Ereignisklänge" FontSize="26" FontWeight="Bold"/><TextBlock Text="Einzelne Windows-Klänge auswählen. Vor jeder Änderung wird der Originalwert gesichert." Foreground="#C5C4D8" TextWrapping="Wrap" Margin="0,6,0,14"/></StackPanel><ListView x:Name="Events" Grid.Row="1" Background="#201F29" Foreground="White"><ListView.Resources><Style TargetType="GridViewColumnHeader"><Setter Property="Background" Value="#2C2938"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="7,8"/></Style></ListView.Resources><ListView.View><GridView><GridViewColumn Header="Ereignis" Width="310" DisplayMemberBinding="{Binding Name}"/><GridViewColumn Header="Status" Width="230" DisplayMemberBinding="{Binding Status}"/></GridView></ListView.View></ListView><WrapPanel Grid.Row="2" Margin="0,14,0,0"><Button x:Name="Mute" Content="Stummschalten" Padding="14,8" Margin="0,0,8,0"/><Button x:Name="Undo" Content="Wiederherstellen" Padding="14,8"/></WrapPanel><TextBlock x:Name="Status" Grid.Row="3" Text="Nur zugewiesene Ereignisse können geändert werden." Foreground="#B9A4FF" Margin="0,12,0,0" TextWrapping="Wrap"/></Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()};if($Owner){$w.Owner=$Owner};$w.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
 $list=$w.FindName('Events');$status=$w.FindName('Status');$mute=$w.FindName('Mute');$undo=$w.FindName('Undo')
 if($SelfTest){try{return @{Success=($null -ne $list -and $null -ne $mute -and $null -ne $undo)}}finally{$w.Close()}}
 $mute.IsEnabled=$false;$undo.IsEnabled=$false
 $list.Add_SelectionChanged({
  $item=$list.SelectedItem
  $mute.IsEnabled=($item -and $item.Available -and -not $item.BackedUp -and $item.Status -eq 'Ton zugewiesen')
  $undo.IsEnabled=($item -and $item.Available -and $item.BackedUp)
 }.GetNewClosure())
 $refresh={try{$list.ItemsSource=@(Get-TGFSoundRows)}catch{$status.Text=$_.Exception.Message}}.GetNewClosure()
 $mute.Add_Click({$row=$list.SelectedItem;if(-not $row){$status.Text='Bitte ein Ereignis auswählen.';return};if([Windows.MessageBox]::Show($(if($english){"Mute $($row.Name)?"}else{"$($row.Name) stummschalten?"}),$(if($english){'Event sound'}else{'Ereignisklang'}),'YesNo','Question','No') -ne 'Yes'){return};try{$r=Invoke-TGFSoundChange -Id $row.Id;$status.Text=$r.Message;& $refresh}catch{$status.Text=$_.Exception.Message}}.GetNewClosure())
 $undo.Add_Click({$row=$list.SelectedItem;if(-not $row){$status.Text='Bitte ein Ereignis auswählen.';return};if([Windows.MessageBox]::Show($(if($english){"Restore the saved sound for $($row.Name)?"}else{"Gesicherten Klang für $($row.Name) wiederherstellen?"}),$(if($english){'Event sound'}else{'Ereignisklang'}),'YesNo','Question','No') -ne 'Yes'){return};try{$r=Invoke-TGFSoundChange -Id $row.Id -Restore;$status.Text=$r.Message;& $refresh}catch{$status.Text=$_.Exception.Message}}.GetNewClosure())
 & $refresh;$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
