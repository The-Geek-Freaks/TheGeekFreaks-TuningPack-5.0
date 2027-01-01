#Requires -Version 5.1
function Show-TGFPrivacyProfiles {
 param($Owner,[switch]$SelfTest)
 Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
 $en=(('TgfLanguage' -as [type]) -and [TgfLanguage]::English)
 $w=[Windows.Window]::new();$w.Title=if($en){'Privacy profiles'}else{'Datenschutzprofile'};$w.Width=967;$w.Height=580;$w.MinWidth=600;$w.MinHeight=420;if($Owner){$w.Owner=$Owner};$w.Background='#17161F';$w.Foreground='White'
 $grid=[Windows.Controls.Grid]::new();$grid.Margin='18';$w.Content=$grid
 foreach($height in 'Auto','Auto','*','Auto'){$row=[Windows.Controls.RowDefinition]::new();$row.Height=[Windows.GridLengthConverter]::new().ConvertFromString($height);$grid.RowDefinitions.Add($row)}
 $heading=[Windows.Controls.TextBlock]::new();$heading.FontSize=22;$heading.Text=$w.Title;$null=$grid.Children.Add($heading)
 $open=[Windows.Controls.Button]::new();$open.Content=if($en){'Open CFG / PCFG'}else{'CFG / PCFG öffnen'};$open.HorizontalAlignment='Left';$open.Margin='0,10,0,10';$open.Padding='12,7';[Windows.Controls.Grid]::SetRow($open,1);$null=$grid.Children.Add($open)
 $bar=[Windows.Controls.WrapPanel]::new();$bar.Orientation='Horizontal';[Windows.Controls.Grid]::SetRow($bar,1);$grid.Children.Remove($open);$null=$grid.Children.Add($bar);$null=$bar.Children.Add($open)
 $plan=[Windows.Controls.Button]::new();$plan.Content=if($en){'Save plan and review'}else{'Plan speichern und prüfen'};$plan.Margin='8,10,0,10';$null=$bar.Children.Add($plan)
 $export=[Windows.Controls.Button]::new();$export.Content=if($en){'Export selected CFG'}else{'Auswahl als CFG'};$export.Margin='8,10,0,10';$null=$bar.Children.Add($export)
 $compare=[Windows.Controls.Button]::new();$compare.Content=if($en){'Compare values'}else{'Werte vergleichen'};$compare.Margin='8,10,0,10';$null=$bar.Children.Add($compare)
 $filter=[Windows.Controls.TextBox]::new();$filter.Width=115;$filter.Margin='8,10,0,10';$filter.ToolTip=if($en){'Filter by ID or name'}else{'Nach ID oder Name filtern'};$null=$bar.Children.Add($filter)
 $list=[Windows.Controls.ListBox]::new();$list.SelectionMode='Multiple';$list.Background='#262533';$list.Foreground='White';[Windows.Controls.Grid]::SetRow($list,2);$null=$grid.Children.Add($list)
 $status=[Windows.Controls.TextBlock]::new();$status.TextWrapping='Wrap';$status.Margin='0,10,0,0';$status.Text=if($en){'Import is read-only. Proposed equivalents require review; no settings are changed here.'}else{'Der Import liest nur. Vorgeschlagene Entsprechungen müssen geprüft werden; hier werden keine Einstellungen geändert.'};[Windows.Controls.Grid]::SetRow($status,3);$null=$grid.Children.Add($status)
 $src=Split-Path -Parent $PSScriptRoot;$exe=Join-Path (Split-Path -Parent $src) 'TGF5.exe';$core=Join-Path $src 'core';$state=@{Rows=@();Catalog=@();Selected=@{};Rendering=$false}
 $summary=[Windows.Controls.TextBlock]::new();$summary.Foreground='#CCC6DE';$summary.Margin='12,12,0,10';$null=$bar.Children.Add($summary)
 $reset=[Windows.Controls.Button]::new();$reset.Content=if($en){'Clear'}else{'Leeren'};$reset.Margin='8,10,0,10';$null=$bar.Children.Add($reset)
 foreach($b in $open,$plan,$export,$compare,$reset){$b.Padding='9,7';$b.FontWeight='SemiBold'}
 $list.SetValue([Windows.Controls.ScrollViewer]::HorizontalScrollBarVisibilityProperty,[Windows.Controls.ScrollBarVisibility]::Disabled)
 if(!$SelfTest){$state.Catalog=@(Get-TGFTweakCatalog)}
 $refresh={
  $count=$state.Selected.Count
  $summary.Text=if($en){"$count selected"}else{"$count gewählt"}
  $valid=@($state.Rows|Where-Object {$state.Selected.ContainsKey($_.Id) -and $_.Selectable}).Count -eq $count
  $plan.IsEnabled=$count -gt 0 -and $valid
  $export.IsEnabled=$plan.IsEnabled
  $compare.IsEnabled=$list.SelectedItems.Count -eq 1 -and $count -eq 1
 }.GetNewClosure()
 $list.Add_SelectionChanged({param($source,$event)
  if($state.Rendering){return}
  foreach($v in $event.AddedItems){$state.Selected[$v.Tag]=$true}
  foreach($v in $event.RemovedItems){$state.Selected.Remove($v.Tag)}
  & $refresh
 }.GetNewClosure())
 $render={
  $state.Rendering=$true
  try{
  $list.Items.Clear();$term=$filter.Text.Trim()
  foreach($r in $state.Rows){
   $match=@($state.Catalog|Where-Object {$_.Id -ceq $r.Tweak});$label=if($match.Count){if($en){$match[0].Name}else{$match[0].NameDE}}else{if($en){'Unmapped'}else{'Nicht zugeordnet'}}
   if($term -and ("$($r.Id) $($r.Tweak) $label").IndexOf($term,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
   $item=[Windows.Controls.ListBoxItem]::new();$item.Tag=$r.Id
   $why=if($en){$r.Reason}elseif($r.Selectable){'Vorgeschlagene geräteweite App-Berechtigung; Wirkung kann von O&O abweichen.'}elseif($r.State -eq '-'){ 'Aus ist kein gesicherter Originalzustand; keine Änderung vorgeschlagen.'}else{'Unbekannt oder nicht verfügbar; keine Änderung vorgeschlagen.'}
$copy=[Windows.Controls.TextBlock]::new();$copy.TextWrapping='Wrap';$copy.Margin='6,4';$copy.Text="$($r.Id) · $($r.State) · $label · $($r.Tweak)"+[Environment]::NewLine+$why;$item.Content=$copy;[void]$list.Items.Add($item);if($state.Selected.ContainsKey($r.Id)){$list.SelectedItems.Add($item)}
  }
  }finally{$state.Rendering=$false;& $refresh}
 }.GetNewClosure()
 $reset.Add_Click({$state.Selected.Clear();$list.UnselectAll();& $refresh}.GetNewClosure());& $refresh
 $filter.Add_TextChanged({& $render}.GetNewClosure())
 $open.Add_Click({$d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='O&O configuration (*.cfg;*.pcfg)|*.cfg;*.pcfg';if($d.ShowDialog($w)){try{$doc=Read-TGFPrivacyProfile $d.FileName;$state.Rows=@(Get-TGFPrivacyRows -Rows @($doc.Rows) -Catalog $state.Catalog);$state.Selected.Clear();$filter.Clear();& $render;$status.Text=if($en){"Source mode: $($doc.Mode). Select proposed equivalents; off, unknown and unlisted settings are never applied. ReplaceAll is not reproduced."}else{"Quellmodus: $($doc.Mode). Nur ausgewählte Vorschläge übernehmen; Aus, unbekannte und nicht gelistete Einträge bleiben unverändert. ReplaceAll wird nicht nachgebildet."}}catch{$status.Text=$_.Exception.Message}}}.GetNewClosure())
 $plan.Add_Click({try{$ids=@($state.Selected.Keys|Sort-Object);$doc=ConvertTo-TGFPrivacyPlan -Rows $state.Rows -Ids $ids;$d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='TGF setup (*.json)|*.json';$d.FileName='TGF-Privacy.json';if($d.ShowDialog($w)){$doc|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $d.FileName -Encoding UTF8; Start-Process -FilePath $exe -ArgumentList @('-OpenPlan',('"'+$d.FileName+'"')) -ErrorAction Stop}}catch{$status.Text=$_.Exception.Message}}.GetNewClosure())
 $export.Add_Click({try{$ids=@($state.Selected.Keys|Sort-Object);$cfg=ConvertTo-TGFPrivacyCfg -Rows $state.Rows -Ids $ids;$d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='O&O configuration (*.cfg)|*.cfg';$d.FileName='TGF-Privacy.cfg';if($d.ShowDialog($w)){[IO.File]::WriteAllText($d.FileName,$cfg,[Text.UTF8Encoding]::new($false))}}catch{$status.Text=$_.Exception.Message}}.GetNewClosure())
 $compare.Add_Click({try{if($list.SelectedItems.Count -ne 1){throw 'Select one mapped entry.'};$r=Get-TGFPrivacyComparison -Id $list.SelectedItem.Tag -Catalog $state.Catalog;$note=if($en){'The result distinguishes missing values and read errors. It cannot establish the effective policy.'}else{'Fehlende Werte und Lesefehler werden getrennt angezeigt. Die effektive Richtlinie lässt sich daraus nicht ableiten.'};$labels=if($en){@{Present="Present";Missing="Not set";Error="Read error"}}else{@{Present="Vorhanden";Missing="Nicht gesetzt";Error="Lesefehler"}};$status.Text="$($r.Tweak) · $($r.Name)`n$(if($en){'Device'}else{'Gerät'}) HKLM: $($labels[$r.Machine.State]) $($r.Machine.Value)   |   $(if($en){'User'}else{'Benutzer'}) HKCU: $($labels[$r.User.State]) $($r.User.Value)`n$note"}catch{$status.Text=$_.Exception.Message}}.GetNewClosure())
 if($SelfTest){
  try{
   $state.Rows=@([pscustomobject]@{Id='P113';State='+';Tweak='TGF-50-APP-MIC';Selectable=$true;Reason='Test'},[pscustomobject]@{Id='P112';State='-';Tweak='TGF-50-APP-CAMERA';Selectable=$false;Reason='Test'})
   & $render
   $list.SelectedItems.Add($list.Items[0])|Out-Null
   $filter.Text='P112'
   if(!$plan.IsEnabled -or $state.Selected.Count -ne 1 -or $list.Items.Count -ne 1){throw 'Filter lost the selection.'}
   $list.SelectedItems.Add($list.Items[0])|Out-Null
   if($plan.IsEnabled -or $state.Selected.Count -ne 2){throw 'Unsupported item in plan.'}
   $filter.Clear()
   if($list.SelectedItems.Count -ne 2){throw 'Restore filtered selection.'}
   $reset.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
   return @{Success=(!$state.Selected.Count -and !$plan.IsEnabled)}
  }finally{$w.Close()}
 }
 [void]$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
