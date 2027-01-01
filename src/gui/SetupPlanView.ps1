#Requires -Version 5.1
function Test-TGFSetupPlanViewPreview {
 param($Result,[bool]$Cancelled)
 return [bool]($Result -and $Result.Success -is [bool] -and $Result.Success -and -not $Cancelled -and
   $Result.Hash -is [string] -and $Result.Hash -match '^[A-Fa-f0-9]{64}$' -and
   $Result.Message -is [string] -and $null -ne $Result.Rows)
}
function Show-TGFSetupPlan {
 param($Owner,[switch]$SelfTest,[string]$PlanPath,[hashtable]$Outcome)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $src=Split-Path -Parent $PSScriptRoot
 $root=Split-Path -Parent $src
 $core=Join-Path $src 'core'
 $markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF · Setup-Plan" Width="1120" Height="780" MinWidth="820" MinHeight="560" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#49366D"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="13,8"/><Setter Property="Margin" Value="0,0,9,8"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/><Setter Property="TextWrapping" Value="Wrap"/></Style></Window.Resources>
<Grid Margin="24"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
<StackPanel><TextBlock Text="TGF 5.0.2    /    WINDOWS-SETUP" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Setup-Plan" FontSize="25" FontWeight="Bold" Margin="0,5,0,7"/><TextBlock Text="Plan im Konfigurator erstellen und hier prüfen. Die Vorschau führt keine Änderungen aus." Foreground="#C5C3D7" Margin="0,0,0,14"/></StackPanel>
<WrapPanel Grid.Row="1"><Button x:Name="Builder" Content="Konfigurator öffnen"/><Button x:Name="Open" Content="Plan öffnen"/><Button x:Name="Preview" Content="Vorschau" IsEnabled="False"/><Button x:Name="Apply" Content="Anwenden" IsEnabled="False" Background="#7446B8"/><Button x:Name="Cancel" Content="Nach Schritt abbrechen" IsEnabled="False"/><Button x:Name="Export" Content="Bericht speichern" IsEnabled="False"/></WrapPanel>
<Border Grid.Row="2" Background="#262432" CornerRadius="8" Padding="12" Margin="0,2,0,10"><TextBlock x:Name="PlanLabel" Text="Noch kein Setup-Plan ausgewählt." Foreground="#D9D2E9"/></Border>
<DataGrid Grid.Row="3" x:Name="Rows" AutoGenerateColumns="False" IsReadOnly="True" CanUserAddRows="False" HeadersVisibility="Column" Background="#201F29" Foreground="White" RowBackground="#262530" AlternatingRowBackground="#262530">
<DataGrid.Resources><Style x:Key="CellWrap" TargetType="TextBlock"><Setter Property="Foreground" Value="White"/><Setter Property="TextWrapping" Value="Wrap"/><Setter Property="Margin" Value="7,6"/></Style><Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="#332943"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="7"/></Style><Style TargetType="DataGridCell"><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="5"/></Style></DataGrid.Resources>
<DataGrid.Columns><DataGridTextColumn ElementStyle="{StaticResource CellWrap}" Header="Bereich" Binding="{Binding Kind}" Width="105"/><DataGridTextColumn ElementStyle="{StaticResource CellWrap}" Header="Kennung" Binding="{Binding Id}" Width="220"/><DataGridTextColumn ElementStyle="{StaticResource CellWrap}" Header="Status" Binding="{Binding Status}" Width="130"/><DataGridTextColumn ElementStyle="{StaticResource CellWrap}" Header="Einzelheiten" Binding="{Binding Message}" Width="*"/></DataGrid.Columns></DataGrid>
<TextBlock Grid.Row="4" x:Name="Status" Text="Bereit. Es wurde nichts angewendet." Margin="0,12,0,0" Foreground="#B9A4FF"/>
</Grid></Window>
'@
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($markup));try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()}
 if($Owner){$w.Owner=$Owner}else{$w.WindowStartupLocation='CenterScreen'}
 $area=[Windows.SystemParameters]::WorkArea
 $w.MinHeight=[Math]::Min($w.MinHeight,$area.Height);$w.MinWidth=[Math]::Min($w.MinWidth,$area.Width)
 $w.MaxHeight=$area.Height;$w.MaxWidth=$area.Width
 $ui=@{};foreach($n in 'Builder','Open','Preview','Apply','Cancel','Export','PlanLabel','Rows','Status'){$ui[$n]=$w.FindName($n);if(-not $ui[$n]){throw "Steuerelement $n fehlt."}}
 $state=@{Path=$null;Hash=$null;Report=$null;Worker=$null;Handle=$null;Sync=$null;Applying=$false}
 $timer=[Windows.Threading.DispatcherTimer]::new();$timer.Interval=[TimeSpan]::FromMilliseconds(150)
 $finish={
  $timer.Stop()
  if($state.Worker){$state.Worker.Dispose();$state.Worker=$null}
  $state.Handle=$null;$ui.Builder.IsEnabled=$true;$ui.Open.IsEnabled=$true;$ui.Preview.IsEnabled=[bool]$state.Path;$ui.Cancel.IsEnabled=$false
 }.GetNewClosure()
 $ui.Builder.Add_Click({
  if($state.Worker){return}
  try {
   . (Join-Path $PSScriptRoot 'ConfiguratorView.ps1')
   $selectedPath=Show-TGFConfigurator -Owner $w -ReturnPlan
   if(-not $selectedPath){return}
   $file=Get-Item -LiteralPath $selectedPath -ErrorAction Stop
   $state.Path=$file.FullName;$state.Hash=$null;$state.Report=$null;$ui.Rows.ItemsSource=$null
   $ui.Apply.IsEnabled=$ui.Export.IsEnabled=$false
   $ui.PlanLabel.Text="$($file.Name) · $($file.Length) Bytes"
   & $start $false
  }catch{$ui.Status.Text="Konfigurator konnte nicht geöffnet werden. $($_.Exception.Message)"}
 })
 $ui.Open.Add_Click({
  if($state.Worker){return}
  $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='TGF Setup-Plan (*.json)|*.json'
  if(-not $dialog.ShowDialog($w)){return}
  try {
   $file=Get-Item -LiteralPath $dialog.FileName -ErrorAction Stop
   if($file.PSIsContainer -or $file.Length -gt 1MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Bitte eine reguläre JSON-Datei bis 1 MiB auswählen.'}
   $state.Path=$file.FullName;$state.Hash=$null;$state.Report=$null;$ui.Rows.ItemsSource=$null
   $ui.PlanLabel.Text="Plan gewählt · $($file.Name) · $($file.Length) Bytes"
   $ui.Preview.IsEnabled=$true;$ui.Apply.IsEnabled=$false;$ui.Export.IsEnabled=$false
   $ui.Status.Text='Plan gewählt. Für die Ausführung zuerst die Vorschau starten.'
  }catch{$ui.Status.Text="Plan konnte nicht geöffnet werden. $($_.Exception.Message)"}
 }.GetNewClosure())
 $start={
  param([bool]$apply)
  if($state.Worker -or -not $state.Path){return}
  if($apply -and -not $state.Hash){$ui.Status.Text='Eine erfolgreiche Vorschau ist erforderlich.';return}
  $savedHash=$state.Hash
  $state.Report=$null;$ui.Rows.ItemsSource=$null;$ui.Export.IsEnabled=$false
  if(-not $apply){$state.Hash=$null}
  $state.Applying=$apply;$state.Sync=[hashtable]::Synchronized(@{CancelRequested=$false;Message='Starte …'})
  foreach($n in 'Builder','Open','Preview','Apply'){$ui[$n].IsEnabled=$false}
  $ui.Cancel.IsEnabled=$true
  try{
   $state.Worker=[PowerShell]::Create()
   $null=$state.Worker.AddScript({
    param($core,$path,$apply,$hash,$sync)
    $ErrorActionPreference='Stop'
    . (Join-Path $core 'TweakEngine.ps1') -ReadOnly:$(!$apply)
    . (Join-Path $core 'SetupPlan.ps1')
    if($apply){Invoke-TGFSetupPlan -Path $path -Apply -ExpectedHash $hash -Sync $sync}
    else{Invoke-TGFSetupPlan -Path $path -Sync $sync}
   }).AddArgument($core).AddArgument($state.Path).AddArgument($apply).AddArgument($savedHash).AddArgument($state.Sync)
   $state.Handle=$state.Worker.BeginInvoke();$timer.Start()
  }catch{$ui.Status.Text="Start fehlgeschlagen. $($_.Exception.Message)";$state.Hash=$null;& $finish}
 }.GetNewClosure()
 $ui.Preview.Add_Click({& $start $false}.GetNewClosure())
 $ui.Apply.Add_Click({
  if($state.Worker -or -not $state.Hash){return}
  $warning=$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Apply the reviewed plan? App installations and removals can be irreversible, and removals may delete data. Settings may require administrator rights and a restart. Execution proceeds step by step. Cancelling after a step does not stop a step already in progress.'}else{'Der geprüfte Plan wird angewendet. App-Installationen und App-Entfernungen können irreversibel sein und bei der Entfernung Daten löschen. Einstellungen benötigen gegebenenfalls Administratorrechte und einen Neustart. Die Ausführung erfolgt schrittweise. Nach Schritt abbrechen hält einen laufenden Einzelschritt nicht vorzeitig an. Fortfahren?'})
  if([Windows.MessageBox]::Show($w,$warning,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Apply setup plan'}else{'Setup-Plan anwenden'}),'YesNo','Warning','No') -ne 'Yes'){return}
  & $start $true
 }.GetNewClosure())
 $ui.Cancel.Add_Click({if($state.Worker){$state.Sync.CancelRequested=$true;$ui.Cancel.IsEnabled=$false;$ui.Status.Text='Abbruch nach dem laufenden Schritt angefordert.'}}.GetNewClosure())
 $timer.Add_Tick({
  if(-not $state.Worker){return}
  if($state.Sync.Message){$ui.Status.Text=[string]$state.Sync.Message}
  if(-not $state.Handle.IsCompleted){return}
  try{
   $output=@($state.Worker.EndInvoke($state.Handle))
   if($state.Worker.HadErrors){throw $state.Worker.Streams.Error[0]}
   $result=$output | Select-Object -Last 1
   if($null -eq $result -or $result.Success -isnot [bool] -or $result.Message -isnot [string] -or $null -eq $result.Rows){throw 'Ungültiges Ergebnis vom Setup-Plan.'}
   $state.Report=$result
   if($null -ne $Outcome -and $PlanPath -and $state.Path -ceq $PlanPath){
    $Outcome.Action=if($state.Applying){'Apply'}else{'Preview'}
    $Outcome.Success=[bool]$result.Success -and !$state.Sync.CancelRequested
    $Outcome.Detail=$result.Message
   }
   $english=('TgfLanguage' -as [type]) -and [TgfLanguage]::English
   $statusNames=if($english){
     @{Already='Already set';Planned='Planned';Blocked='Blocked';Done='Done';Failed='Failed';Skipped='Skipped'}
   }else{
     @{Already='Bereits gesetzt';Planned='Geplant';Blocked='Gesperrt';Done='Erledigt';Failed='Fehler';Skipped='Übersprungen'}
   }
   $ui.Rows.ItemsSource=@(foreach($row in $result.Rows){
     $label=if($statusNames.ContainsKey($row.Status)){$statusNames[$row.Status]}else{$row.Status}
     $message=if($english){[TgfLanguage]::Text([string]$row.Message)}else{$row.Message}
     $kind=if($english -and $row.Kind -eq 'Rolle'){'Role'}elseif(!$english -and $row.Kind -eq 'Feature'){'Funktion'}else{$row.Kind}
     [pscustomobject]@{Kind=$kind;Id=$row.Id;Status=$label;Message=$message}
   })
   $ui.Export.IsEnabled=$true
   if(-not $state.Applying -and (Test-TGFSetupPlanViewPreview -Result $result -Cancelled ([bool]$state.Sync.CancelRequested))){
    $state.Hash=$result.Hash;$ui.Apply.IsEnabled=$true
   }else{$state.Hash=$null;$ui.Apply.IsEnabled=$false}
   $ui.Status.Text=$result.Message
  }catch{
   $state.Hash=$null;$ui.Apply.IsEnabled=$false
   $ui.Status.Text="Setup-Plan fehlgeschlagen. $($_.Exception.Message)"
  }finally{& $finish}
 }.GetNewClosure())
 $ui.Export.Add_Click({
  if($state.Worker -or -not $state.Report){return}
  $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='TGF Setup-Bericht (*.json)|*.json';$dialog.FileName='TGF-Setup-Bericht.json'
  if($dialog.ShowDialog($w)){
   try{$state.Report|ConvertTo-Json -Depth 10 |Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop;$ui.Status.Text='Bericht gespeichert. Einträge können App- und Einstellungskonfigurationen enthalten.'}
   catch{$ui.Status.Text="Speichern fehlgeschlagen. $($_.Exception.Message)"}
  }
 }.GetNewClosure())
 $w.Add_Closing({param($sender,$eventArgs) if($state.Worker){$eventArgs.Cancel=$true;$ui.Status.Text='Laufenden Schritt abschließen lassen. Weitere Schritte können abgebrochen werden.'}}.GetNewClosure())
 if($SelfTest){
  try{
   if($ui.Preview.IsEnabled -or $ui.Apply.IsEnabled -or $ui.Cancel.IsEnabled -or $ui.Export.IsEnabled){throw 'Initialzustand falsch.'}
   if(-not $ui.Builder -or -not $ui.Open -or -not $ui.Rows){throw 'Bedienelement fehlt.'}
   return @{Success=$true}
  }finally{$timer.Stop();$w.Close()}
 }
 if($PlanPath){
  $file=Get-Item -LiteralPath $PlanPath -ErrorAction Stop
  if($file.PSIsContainer -or $file.Length -gt 1MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Extension -ine '.json'){throw 'Ungültige lokale Plandatei.'}
  $state.Path=$file.FullName
  if($null -ne $Outcome){$ui.Open.Visibility='Collapsed';$ui.Builder.Visibility='Collapsed'}
  $ui.PlanLabel.Text="Plan gewählt · $($file.Name) · $($file.Length) Bytes"
  $ui.Preview.IsEnabled=$true
  $w.Add_ContentRendered({if(!$state.InitialPreview){$state.InitialPreview=$true;& $start $false}}.GetNewClosure())
 }
 $null=$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
