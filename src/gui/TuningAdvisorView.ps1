#Requires -Version 5.1
function Show-TGFTuningAdvisor {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework
 $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\TuningAdvisor.ps1'
 . $core
 $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF · Nutzungsberater" Width="950" Height="700" MinWidth="760" MinHeight="520" Background="#131218" Foreground="White" FontFamily="Segoe UI" WindowStartupLocation="CenterOwner">
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    OPTIMIERUNG" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Nutzungsberater" FontSize="26" FontWeight="Bold"/><TextBlock Text="Nutzung auswählen, vorhandenen Plan prüfen und Hinweise lesen. Es werden keine Tweaks angewendet." Foreground="#C5C4D8" TextWrapping="Wrap" Margin="0,6,0,12"/></StackPanel>
<WrapPanel Grid.Row="1"><CheckBox x:Name="Gaming" Content="Gaming"/><CheckBox x:Name="Streaming" Content="Streaming"/><CheckBox x:Name="Studio" Content="Studio"/><CheckBox x:Name="Remote" Content="Remote"/><CheckBox x:Name="VM" Content="VM / WSL"/><CheckBox x:Name="Bluetooth" Content="Bluetooth"/><CheckBox x:Name="VR" Content="VR"/><CheckBox x:Name="AntiCheat" Content="Anti-Cheat"/></WrapPanel>
<TextBox x:Name="Output" Grid.Row="2" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#262530" Foreground="White" Padding="12" Margin="0,12,0,8"/>
<WrapPanel Grid.Row="3"><Button x:Name="Advice" Content="Hinweise anzeigen"/><Button x:Name="Hardware" Content="Hardware lesen"/><Button x:Name="Processes" Content="Laufende Apps prüfen"/><Button x:Name="Import" Content="Plan prüfen"/><Button x:Name="Save" Content="Auswahl speichern"/></WrapPanel>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in @('Output','Advice','Hardware','Processes','Import','Save')+$script:TGFAdvisorRoles){$ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Fehlendes Element $n"}}
 foreach($role in $script:TGFAdvisorRoles){$ui[$role].Foreground=[Windows.Media.Brushes]::White;$ui[$role].Margin='0,0,14,8'}
 foreach($name in 'Advice','Hardware','Processes','Import','Save'){$ui[$name].Padding='12,8';$ui[$name].Margin='0,0,8,8';$ui[$name].Background=[Windows.Media.Brushes]::DarkSlateBlue;$ui[$name].Foreground=[Windows.Media.Brushes]::White}
 if($SelfTest){try{return @{Success=($null -ne $ui.Output -and -not $ui.Gaming.IsChecked)}}finally{$w.Close()}}
 $roles=$script:TGFAdvisorRoles
 try{foreach($role in @(Get-TGFAdvisorRoles)){$ui[$role].IsChecked=$true}}catch{$ui.Output.Text=$_.Exception.Message}
 $selected={@($roles|Where-Object {$ui[$_].IsChecked})}.GetNewClosure()
 $context=@{Hardware=$null}
 $ui.Advice.Add_Click({. $core;$ui.Output.Text=(@(Get-TGFAdvisorRecommendations -Roles (& $selected) -Hardware $context.Hardware|ForEach-Object {"$($_.Id) · $($_.Message)"}) -join [Environment]::NewLine)}.GetNewClosure())
 $ui.Processes.Add_Click({. $core;$detected=@(Get-TGFAdvisorRunningRoles);foreach($role in $detected){$ui[$role].IsChecked=$true};$ui.Output.Text=if($detected.Count){'Mögliche Nutzung erkannt: '+($detected -join ', ')+'. Bitte Auswahl prüfen. Prozessnamen werden nicht gespeichert.'}else{'Keine der unterstützten Anwendungen erkannt. Andere Programme können fehlen.'}}.GetNewClosure())
 $ui.Save.Add_Click({try{. $core;Save-TGFAdvisorRoles -Roles (& $selected);$ui.Output.Text='Auswahl lokal gespeichert.'}catch{$ui.Output.Text=$_.Exception.Message}}.GetNewClosure())
 $ui.Import.Add_Click({$d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='TGF-Plan (*.json)|*.json';if($d.ShowDialog($w)){try{. $core;$f=Get-Item -LiteralPath $d.FileName;if($f.Length -gt 1MB){throw 'Datei zu groß.'};$ids=@(ConvertFrom-TGFAdvisorPlan -Json ([IO.File]::ReadAllText($f.FullName)));$r=@(Get-TGFUseConflicts -TweakIds $ids -Roles (& $selected));$ui.Output.Text=if($r.Count){($r|ForEach-Object {"$($_.Id) · $($_.Message)"}) -join [Environment]::NewLine}else{'Keine bekannten Konflikte in den geprüften Regeln. Weitere Konflikte sind möglich.'}}catch{$ui.Output.Text=$_.Exception.Message}}}.GetNewClosure())
 $state=@{Worker=$null;Handle=$null};$timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[timespan]::FromMilliseconds(150)
 $ui.Hardware.Add_Click({if($state.Worker){return};$ui.Hardware.IsEnabled=$false;$ui.Output.Text='Hardware wird gelesen …';$state.Worker=[PowerShell]::Create();$null=$state.Worker.AddScript('param($core) . $core; Get-TGFAdvisorHardware').AddArgument($core);$state.Handle=$state.Worker.BeginInvoke();$timer.Start()}.GetNewClosure())
 $timer.Add_Tick({if(-not $state.Worker -or -not $state.Handle.IsCompleted){return};$timer.Stop();try{$rows=@($state.Worker.EndInvoke($state.Handle));if($state.Worker.HadErrors){throw 'Abfrage fehlgeschlagen'};. $core;$context.Hardware=ConvertTo-TGFAdvisorContext -Rows $rows;$ui.Output.Text=(($rows|ForEach-Object {"$($_.Id) · $($_.Message)"})+@('','Gerätehinweise',@(Get-TGFAdvisorRecommendations -Roles (& $selected) -Hardware $context.Hardware|ForEach-Object {"$($_.Id) · $($_.Message)"})) -join [Environment]::NewLine)}catch{$ui.Output.Text=$_.Exception.Message}finally{$state.Worker.Dispose();$state.Worker=$null;$ui.Hardware.IsEnabled=$true}}.GetNewClosure())
 $w.Add_Closed({$timer.Stop();if($state.Worker){$state.Worker.Stop();$state.Worker.Dispose()}}.GetNewClosure());$null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
