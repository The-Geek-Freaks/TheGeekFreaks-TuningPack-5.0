#Requires -Version 5.1
function Show-TGFPointerSettings {
    param($Owner,[switch]$SelfTest)
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core'
    if(-not (Get-Command Read-TGFRegistryValue -ErrorAction SilentlyContinue)){ . (Join-Path $core 'RegistryChanges.ps1') }
    . (Join-Path $core 'PointerSettings.ps1')
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Tastatur und Maus" Width="760" Height="590" MinWidth="620" MinHeight="500" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.2    /    GAMING &amp; GERÄTE" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Tastatur und Maus" FontSize="25" FontWeight="Bold"/><TextBlock Text="Eine Einstellung auswählen und den gewünschten Wert prüfen." Foreground="#CDCBD8" Margin="0,4,0,14" TextWrapping="Wrap"/></StackPanel>
<Grid Grid.Row="1"><Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><ListBox x:Name="Items" DisplayMemberPath="Label" Background="#201F29" Foreground="White"/><Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="18" Margin="14,0,0,0"><StackPanel><TextBlock x:Name="Title" FontSize="19" FontWeight="SemiBold" TextWrapping="Wrap"/><TextBlock x:Name="Current" Margin="0,12,0,0" Foreground="#CDCBD8"/><TextBlock x:Name="Number" Margin="0,16,0,0" FontSize="20"/><Slider x:Name="Value" Margin="0,8,0,16" IsSnapToTickEnabled="True" TickFrequency="1"/><TextBlock Text="Die ursprünglichen Werte werden vor dem ersten Speichern gesichert. Eine Abmeldung oder ein Programmneustart kann erforderlich sein." TextWrapping="Wrap" Foreground="#CDCBD8"/><WrapPanel Margin="0,16,0,0"><Button x:Name="Save" Content="Speichern" Padding="12,8" Background="#7040BD" Foreground="White" Margin="0,0,8,0"/><Button x:Name="Undo" Content="Ursprung wiederherstellen" Padding="12,8"/></WrapPanel></StackPanel></Border></Grid><TextBlock x:Name="Status" Grid.Row="2" Text="Zum Ändern sind Administratorrechte erforderlich." Margin="0,12,0,0" TextWrapping="Wrap" Foreground="#CDCBD8"/></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml)); try{$window=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
    if($Owner){$window.Owner=$Owner};$window.MaxHeight=[Windows.SystemParameters]::WorkArea.Height
    $ui=@{};foreach($name in 'Items','Title','Current','Number','Value','Save','Undo','Status'){$ui[$name]=$window.FindName($name)}
    $english=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
    $items=@(Get-TGFPointerDefinitions)
    if($english){foreach($option in $items){$option.Label=[TgfLanguage]::Text([string]$option.Label)}}
    $ui.Items.ItemsSource=$items
    $ui.Items.Add_SelectionChanged({
        $item=$ui.Items.SelectedItem;if(-not $item){return}
        $ui.Title.Text=$item.Label;$ui.Value.Minimum=$item.Minimum;$ui.Value.Maximum=$item.Maximum
        try{$current=Get-TGFPointerCurrent $item.Id;$numeric=0;if($current.Exists -and [int]::TryParse([string]$current.Value,[ref]$numeric) -and $numeric -ge $item.Minimum -and $numeric -le $item.Maximum){$ui.Value.Value=$numeric;$ui.Current.Text="Aktuell: $numeric"}else{$ui.Value.Value=$item.Minimum;$ui.Current.Text='Aktueller Wert nicht verfügbar oder außerhalb des Bereichs.'}}catch{$ui.Current.Text="Lesefehler: $_"}
    }.GetNewClosure())
    $ui.Value.Add_ValueChanged({$ui.Number.Text="Neuer Wert: $([int]$ui.Value.Value)"}.GetNewClosure())
    foreach($kind in 'Save','Undo'){
        $button=$ui[$kind];$button.Tag=$kind
        $button.Add_Click({
            $item=$ui.Items.SelectedItem;if(-not $item){return};$undo=$this.Tag -eq 'Undo'
            $action=if($undo){'Ursprünglichen Wert wiederherstellen'}else{"Wert $([int]$ui.Value.Value) speichern"}
            if($english){$action=if($undo){'Restore the original value'}else{"Save the value $([int]$ui.Value.Value)"}}
            if([Windows.MessageBox]::Show("$($item.Label)`n$action?",$(if($english){'Review setting'}else{'Einstellung prüfen'}),'YesNo','Question','No') -ne 'Yes'){return}
            try{$result=Set-TGFPointerSetting -Id $item.Id -Value ([int]$ui.Value.Value) -Undo:$undo;$ui.Status.Text=$result.Message;$current=Get-TGFPointerCurrent $item.Id;$ui.Current.Text=if($current.Exists){"Aktuell gespeichert: $($current.Value)"}else{'Aktuell gespeichert: Windows-Standard'}}catch{$ui.Status.Text=$(if($english){'Error: '}else{'Fehler: '})+$_.Exception.Message}
        }.GetNewClosure())
    }
    if($SelfTest){try{if($items.Count -ne 8){throw 'Einstellungen fehlen'};$ui.Value.Minimum=0;$ui.Value.Maximum=31;$ui.Value.Value=12;if($ui.Number.Text -ne 'Neuer Wert: 12'){throw 'Schieberegler funktioniert nicht'};return @{Success=$true;Count=$items.Count}}finally{$window.Close()}}
    $ui.Items.SelectedIndex=0
    $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($window)}else{$window.ShowDialog()})
}
