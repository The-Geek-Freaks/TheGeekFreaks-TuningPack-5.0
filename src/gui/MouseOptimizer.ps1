#Requires -Version 5.1
function Get-TGFMouseDpiEstimate {
 param([double]$Counts,[double]$Centimeters)
 if([double]::IsNaN($Counts) -or [double]::IsInfinity($Counts) -or $Counts -le 0 -or [double]::IsNaN($Centimeters) -or [double]::IsInfinity($Centimeters) -or $Centimeters -lt 0.1 -or $Centimeters -gt 500){throw 'Invalid measurement.'}
 [math]::Round($Counts/($Centimeters/2.54),0)
}
function Save-TGFMouseLocalProfile {
 param([string]$Executable,[int]$Speed,[ValidateSet('Keep','Off')][string]$Acceleration)
 $file=Get-Item -LiteralPath $Executable -Force -ErrorAction Stop
 if($file.PSIsContainer -or $file.Extension -ine '.exe' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $Speed -lt 1 -or $Speed -gt 20){throw 'Invalid executable or profile.'}
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5\mouse-plugin\profiles';Test-TGFMousePluginPath $dir;[void][IO.Directory]::CreateDirectory($dir)
 $path=Join-Path $dir ('profile-'+[guid]::NewGuid().ToString('N')+'.json')
 $data=[ordered]@{Version=1;Executable=$file.FullName;Speed=$Speed;Acceleration=$Acceleration}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($data|ConvertTo-Json -Compress));$stream=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
 return $path
}
function Read-TGFMouseLocalProfile {
 param([string]$Path)
 Test-TGFMousePluginPath $Path
 $f=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 8192){throw 'Invalid profile.'}
 $p=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($p.Version -ne 1 -or $p.Speed -isnot [int] -or $p.Speed -lt 1 -or $p.Speed -gt 20 -or $p.Acceleration -cnotin 'Keep','Off' -or -not [IO.Path]::IsPathRooted([string]$p.Executable) -or [IO.Path]::GetExtension([string]$p.Executable) -ine '.exe'){throw 'Invalid profile.'}
 return $p
}
function Show-TGFMouseOptimizer {
 param($Owner,[ValidateSet('de','en')][string]$Language='de',[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $src=Split-Path -Parent $PSScriptRoot;$core=Join-Path $src 'core\TGFMousePlugin.ps1';$gui=Join-Path $PSScriptRoot 'MouseOptimizer.ps1';. $core
 $en=$Language -eq 'en'
 $w=[Windows.Window]::new();$w.Title=if($en){'TGF 5.0.1 · Mouse'}else{'TGF 5.0.1 · Maus'};$w.Width=760;$w.Height=580;$w.MinWidth=600;$w.MinHeight=400;$w.Background='#131218';$w.Foreground='White';$w.WindowStartupLocation='CenterScreen';if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
 $panel=[Windows.Controls.StackPanel]::new();$panel.Margin='22';$w.Content=$panel
 $head=[Windows.Controls.TextBlock]::new();$head.FontSize=22;$head.Text=if($en){'Mouse settings and profiles'}else{'Mauseinstellungen und Profile'};[void]$panel.Children.Add($head)
 $speed=[Windows.Controls.ComboBox]::new();$speed.Width=80;$speed.HorizontalAlignment='Left';$speed.Margin='0,12,0,4';$speed.ItemsSource=@(1..20);$speed.SelectedItem=10;[void]$panel.Children.Add($speed)
 $accel=[Windows.Controls.ComboBox]::new();$accel.Width=180;$accel.HorizontalAlignment='Left';$accel.DisplayMemberPath='Label';$accel.ItemsSource=@([pscustomobject]@{Id='Keep';Label=if($en){'Keep acceleration'}else{'Beschleunigung beibehalten'}},[pscustomobject]@{Id='Off';Label=if($en){'Acceleration off'}else{'Beschleunigung aus'}});$accel.SelectedIndex=0;[void]$panel.Children.Add($accel)
 $buttons=[Windows.Controls.WrapPanel]::new();$buttons.Margin='0,12,0,0';[void]$panel.Children.Add($buttons);$u=@{}
 foreach($entry in @(@('Preview','Preview','Vorschau'),@('Apply','Apply','Anwenden'),@('Undo','Undo','Zurücknehmen'),@('Save','Save app profile','App-Profil speichern'),@('Load','Load profile','Profil laden'))){$b=[Windows.Controls.Button]::new();$b.Content=if($en){$entry[1]}else{$entry[2]};$b.Margin='0,0,7,7';$b.Padding='12,7';[void]$buttons.Children.Add($b);$u[$entry[0]]=$b}
 $u.Apply.IsEnabled=$false
 $output=[Windows.Controls.TextBox]::new();$output.Height=190;$output.IsReadOnly=$true;$output.TextWrapping='Wrap';$output.VerticalScrollBarVisibility='Auto';$output.Margin='0,8,0,0';[void]$panel.Children.Add($output)
 $note=[Windows.Controls.TextBlock]::new();$note.TextWrapping='Wrap';$note.Margin='0,12,0,0';$note.Text=if($en){'Estimate only: move the mouse straight over the entered distance while this window is active. The measurement runs in a separate window.'}else{'Nur Schätzung: Maus im aktiven Fenster gerade über die eingegebene Strecke bewegen. Die Messung läuft in einem separaten Fenster.'};[void]$panel.Children.Add($note)
 $cal=[Windows.Controls.Button]::new();$cal.Content=if($en){'Open calibration'}else{'Kalibrierung öffnen'};$cal.HorizontalAlignment='Left';$cal.Margin='0,8,0,0';$cal.Padding='12,7';[void]$panel.Children.Add($cal)
 $state=@{Stamp=''}
 $preview={. $core;$r=Invoke-TGFMousePlugin -Mode Preview -Speed ([int]$speed.SelectedItem) -Acceleration $accel.SelectedItem.Id -Language $Language;$state.Stamp=$r.Stamp;$u.Apply.IsEnabled=$r.Success -and $r.CanApply;$output.Text=$r.Message}.GetNewClosure()
 $u.Preview.Add_Click({& $preview}.GetNewClosure())
 $speed.Add_SelectionChanged({$state.Stamp='';$u.Apply.IsEnabled=$false}.GetNewClosure());$accel.Add_SelectionChanged({$state.Stamp='';$u.Apply.IsEnabled=$false}.GetNewClosure())
 $u.Apply.Add_Click({if(-not $state.Stamp){return};$msg=if($en){'Apply the reviewed Windows pointer settings?'}else{'Die geprüften Windows-Zeigereinstellungen anwenden?'};if([Windows.MessageBox]::Show($w,$msg,'TGF Mouse','YesNo','Question','No') -ne 'Yes'){return};. $core;$r=Invoke-TGFMousePlugin -Mode Apply -Speed ([int]$speed.SelectedItem) -Acceleration $accel.SelectedItem.Id -Stamp $state.Stamp -Confirmed -Language $Language;$state.Stamp='';$u.Apply.IsEnabled=$false;$output.Text=$r.Message}.GetNewClosure())
 $u.Undo.Add_Click({$msg=if($en){'Restore the saved pointer settings?'}else{'Gesicherte Zeigereinstellungen wiederherstellen?'};if([Windows.MessageBox]::Show($w,$msg,'TGF Mouse','YesNo','Question','No') -ne 'Yes'){return};. $core;$r=Invoke-TGFMousePlugin -Mode Undo -Confirmed -Language $Language;$state.Stamp='';$u.Apply.IsEnabled=$false;$output.Text=$r.Message}.GetNewClosure())
 $u.Save.Add_Click({$d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='Executable (*.exe)|*.exe';if($d.ShowDialog($w)){try{. $core;. $gui;$path=Save-TGFMouseLocalProfile -Executable $d.FileName -Speed ([int]$speed.SelectedItem) -Acceleration $accel.SelectedItem.Id;$output.Text=if($en){'Profile saved: '+$path}else{'Profil gespeichert: '+$path}}catch{$output.Text=$_.Exception.Message}}}.GetNewClosure())
 $u.Load.Add_Click({$d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='TGF mouse profile (*.json)|*.json';if($d.ShowDialog($w)){try{. $core;. $gui;$p=Read-TGFMouseLocalProfile $d.FileName;$speed.SelectedItem=$p.Speed;$accel.SelectedIndex=if($p.Acceleration -eq 'Off'){1}else{0};& $preview;$prefix=if($en){'Loaded for review only: '}else{'Nur zur Vorschau geladen: '};$output.Text=$prefix+$p.Executable+[Environment]::NewLine+$output.Text}catch{$output.Text=$_.Exception.Message}}}.GetNewClosure())
 $cal.Add_Click({try{$path=Join-Path $src 'gui\MouseCalibration.ps1';$exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe';Start-Process -FilePath $exe -ArgumentList @('-STA','-NoProfile','-ExecutionPolicy','RemoteSigned','-File',('"'+$path+'"'),'-Language',$Language) -WindowStyle Hidden -ErrorAction Stop}catch{$output.Text=$_.Exception.Message}}.GetNewClosure())
 if($SelfTest){try{return @{Success=($speed.Items.Count -eq 20 -and -not $u.Apply.IsEnabled)}}finally{$w.Close()}}
 $null=$w.ShowDialog()
}
