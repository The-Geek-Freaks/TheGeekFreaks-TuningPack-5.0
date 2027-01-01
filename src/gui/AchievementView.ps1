#Requires -Version 5.1
function New-TGFComparisonShareCard {
 param($Comparison,[ValidateSet('de','en')][string]$Language='de')
 if(!$Comparison -or $Comparison.Success -isnot [bool] -or !$Comparison.Success -or !(Get-Command Test-TGFCompleteBenchmark -ErrorAction SilentlyContinue) -or !(Test-TGFCompleteBenchmark $Comparison.Before) -or !(Test-TGFCompleteBenchmark $Comparison.After)){throw 'Kein geprüfter vollständiger Benchmarkvergleich.'}
 if(!$Comparison.Before.ComparisonConfig -or !$Comparison.After.ComparisonConfig){throw 'Vergleichskonfiguration fehlt.'}
 foreach($key in 'MachineKey','VolumeKey','CPU','GPU','RAM','OSBuild','Architecture','LogicalProcessors','CpuWorkers','TestVolume','Runs','Warmup','SkipGPU','Method','Scoring'){
  $left=$Comparison.Before.ComparisonConfig.$key;$right=$Comparison.After.ComparisonConfig.$key
  if($null -eq $left -or $null -eq $right -or [string]$left -cne [string]$right){throw 'Benchmarkkonfiguration stimmt nicht überein.'}
 }
 $before=[double]$Comparison.Before.TotalScore;$after=[double]$Comparison.After.TotalScore;$change=[double]$Comparison.PercentChange.Total
 if([double]::IsNaN($before) -or [double]::IsInfinity($before) -or [double]::IsNaN($after) -or [double]::IsInfinity($after) -or [double]::IsNaN($change) -or [double]::IsInfinity($change)){throw 'Ungültige Vergleichswerte.'}
 if($before -le 0 -or [Math]::Abs($change-[Math]::Round((($after-$before)/$before)*100,1)) -gt 0.001){throw 'Vergleichsänderung stimmt nicht mit den Messwerten überein.'}
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $panel=[Windows.Controls.Border]::new();$panel.Width=960;$panel.Height=540;$panel.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#131218');$panel.Padding='48'
 $stack=[Windows.Controls.StackPanel]::new();$panel.Child=$stack
 $head=[Windows.Controls.TextBlock]::new();$head.Text='THE GEEK FREAKS  /  TGF 5.0.2';$head.Foreground=[Windows.Media.Brushes]::IndianRed;$head.FontSize=22;$head.FontWeight='Bold';[void]$stack.Children.Add($head)
 $title=[Windows.Controls.TextBlock]::new();$title.Text=if($Language -eq 'en'){'BENCHMARK COMPARISON'}else{'BENCHMARKVERGLEICH'};$title.Foreground=[Windows.Media.Brushes]::White;$title.FontSize=40;$title.Margin='0,40,0,0';[void]$stack.Children.Add($title)
 $scores=[Windows.Controls.TextBlock]::new();$scores.Text=('{0:N1}  →  {1:N1}   ·   {2:+0.00;-0.00;0.00}%' -f $before,$after,$change);$scores.Foreground=[Windows.Media.Brushes]::White;$scores.FontSize=48;$scores.Margin='0,38,0,0';[void]$stack.Children.Add($scores)
 $note=[Windows.Controls.TextBlock]::new();$note.Text=if($Language -eq 'en'){'Before and after · Comparison is not proof of causation.'}else{'Vorher und nachher · Der Vergleich belegt keine Ursache.'};$note.Foreground=[Windows.Media.Brushes]::LightGray;$note.FontSize=18;$note.Margin='0,35,0,0';[void]$stack.Children.Add($note)
 $panel.Measure([Windows.Size]::new(960,540));$panel.Arrange([Windows.Rect]::new(0,0,960,540));$panel.UpdateLayout()
 $bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new(960,540,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($panel);return $bitmap
}
function Show-TGFAchievementView {
 param($Owner,[object[]]$JournalEntries=@(),[object[]]$BenchmarkResults=@(),[object[]]$Events=@(),$Comparison,[ValidateSet('de','en')][string]$Language='de',[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $items=@(Get-TGFAchievementProgress -JournalEntries $JournalEntries -BenchmarkResults $BenchmarkResults -Events $Events -Language $Language)
 $w=[Windows.Window]::new();$w.Title=if($Language -eq 'en'){'Achievements'}else{'Auszeichnungen'};$w.Width=650;$w.Height=520;$w.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#131218');$w.Foreground=[Windows.Media.Brushes]::White;if($Owner){$w.Owner=$Owner;$w.WindowStartupLocation='CenterOwner'}
 $root=[Windows.Controls.DockPanel]::new();$root.Margin='22';$w.Content=$root
 $earned=0;foreach($item in $items){if($item.Unlocked){$earned+=$item.Points}}
 $summary=[Windows.Controls.TextBlock]::new();$summary.Foreground=[Windows.Media.Brushes]::White;$summary.Margin='0,0,0,12';$summary.Text=if($Language -eq 'en'){"Verified points: $earned"}else{"Belegte Punkte: $earned"};[Windows.Controls.DockPanel]::SetDock($summary,'Top');[void]$root.Children.Add($summary)
 $export=[Windows.Controls.Button]::new();$export.Content=if($Language -eq 'en'){'Export comparison as PNG'}else{'Vergleich als PNG exportieren'};$export.Padding='12,8';$export.IsEnabled=[bool]($Comparison -and $Comparison.Success);[Windows.Automation.AutomationProperties]::SetAutomationId($export,'AchievementExport');[Windows.Controls.DockPanel]::SetDock($export,'Bottom');[void]$root.Children.Add($export)
 $list=[Windows.Controls.ListBox]::new();[Windows.Automation.AutomationProperties]::SetAutomationId($list,'AchievementList');foreach($item in $items){[void]$list.Items.Add(('{0} · {1}/{2} · {3} P' -f $item.Name,[Math]::Min($item.Progress,$item.Goal),$item.Goal,$item.Points))};[void]$root.Children.Add($list)
 $export.Add_Click({try{$bitmap=New-TGFComparisonShareCard -Comparison $Comparison -Language $Language;$d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='PNG (*.png)|*.png';$d.FileName='TGF5-Vergleich.png';if($d.ShowDialog($w)){$stream=[IO.File]::Open($d.FileName,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap));$encoder.Save($stream)}finally{$stream.Dispose()}}}catch{[Windows.MessageBox]::Show($w,$_.Exception.Message,$w.Title,'OK','Error')|Out-Null}})
 if($SelfTest){try{return @{Success=($items.Count -eq 6 -and $list.Items.Count -eq 6);Count=$items.Count}}finally{$w.Close()}}
 $null=$w.ShowDialog()
}
