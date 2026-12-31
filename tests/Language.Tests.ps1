#Requires -Version 5.1
# No setting writes. Exercise the compiled application class, not a translation stub.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
$asm=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
[TgfLanguage]::Attach()
$modules=Get-Content (Join-Path $root 'src\modules.json') -Raw -Encoding utf8|ConvertFrom-Json
$strings=Get-Content (Join-Path $root 'src\i18n\modules.en.json') -Encoding utf8 -Raw|ConvertFrom-Json

$files=@(Get-ChildItem (Join-Path $root 'src\i18n') -File -Filter '*.en.json')
if($files.Count -lt 6){throw 'Missing language packs'}
$owners=@{}
foreach($file in $files){
 $dict=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json
 foreach($k in $dict.PSObject.Properties){
  if($owners.ContainsKey($k.Name)){throw "Duplicate UI key '$($k.Name)' in $($owners[$k.Name]) and $($file.Name)"}
  $owners[$k.Name]=$file.Name
  if(!$k.Name.Trim() -or $k.Value -isnot [string] -or !$k.Value.Trim()){throw "Empty key or translation in $($file.Name)"}
  $l=@([regex]::Matches($k.Name,'\{[0-5]\}')|ForEach-Object {$_.Value}|Sort-Object)
  $r=@([regex]::Matches($k.Value,'\{[0-5]\}')|ForEach-Object {$_.Value}|Sort-Object)
  if(($l -join ',') -cne ($r -join ',')){ throw "Placeholder mismatch: $($k.Name)" }
 }
}

$code=[TgfLanguage]::Code
try{
 [TgfLanguage]::Override('de')
 if([TgfLanguage]::Text('Einfach starten') -cne 'Einfach starten'){throw 'German fallback'}
 [TgfLanguage]::Override('en')
 . (Join-Path $root 'src\gui\DnsBenchmarkView.ps1')
 if ((ConvertTo-TGFDnsEnglish 'Vorschlag für Ungefiltert: Cloudflare') -cne 'Suggestion for Unfiltered: Cloudflare') {throw 'Partially translated DNS suggestion'}
 if ((ConvertTo-TGFDnsEnglish 'Keine Empfehlung für Ungefiltert:') -cne 'No recommendation for Unfiltered:') {throw 'Partially translated DNS fallback'}
 foreach($file in $files){
  $map=Get-Content $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json
  foreach($label in $map.PSObject.Properties){
   if([TgfLanguage]::Text($label.Name) -cne $label.Value){throw "Unreachable dictionary key in $($file.Name) / $($label.Name)"}
  }
 }
 $samples=@(
  @('17 ausgewählt · 29 angezeigt','17 selected · 29 displayed'),
  @('TestGPU · 1280x720 · Median aus 3 Messungen mit je 20 Bildern. Synthetische Szene, kein Spiele-FPS.','TestGPU · 1280x720 · Median of 3 runs with 20 frames each. Synthetic scene, not game FPS.'),
  @('15 Dateien · 1.234,56 MiB in der angezeigten Auswahl','15 files · 1.234,56 MiB in the current selection'),
  @('DoH · A · 6 von 8 mit Adresse · 1 ohne Adresse · 1 Timeouts · 0 private Antworten · Windows-Kontrolle 4/6 Namen','DoH · A · 6 of 8 with addresses · 1 without addresses · 1 timeouts · 0 private answers · Windows check 4/6 names'),
  @('C:\Temp\Vorschau.json','C:\Temp\Vorschau.json'),
  @('sample {0}: 2 → 3 ms','sample {0}: 2 → 3 ms')
 )
 foreach($sample in $samples){$got=[TgfLanguage]::Text($sample[0]);if($got -cne $sample[1]){throw "Rendered text mismatch $got"}}
 foreach($item in $modules){
  if(!$item.keywordsEN){throw "Missing search words for $($item.id)"}
  foreach($label in @($item.title,$item.description,$item.group)){
   $actual=[TgfLanguage]::Text($label)
   if(!$strings.$label -or $actual -cne $strings.$label){throw "Expected '$($strings.$label)', found '$actual' for $($item.id)"}
  }
 }
 if([TgfLanguage]::Text('TGF-DO-NOT-CHANGE-001') -cne 'TGF-DO-NOT-CHANGE-001'){throw 'IDs changed'}
 . (Join-Path $root 'src\core\AppQueue.ps1')
 foreach($exitCode in @(0,-1978335215,-1978335162,-1978335146,-1978335135,-1978334960,-1978334972,-2145844746,-1978335107,-1978335137,-1978335167,-2145844844,-1978335212,1602,1618,1603,1234567)){
  $message=Get-TGFQueueExitStatus $exitCode
  if([TgfLanguage]::Text($message) -ceq $message){throw "Untranslated WinGet status for $exitCode"}
 }
 $uncertain='WinGet meldet Code 0. Bestand konnte nicht bestätigt werden. Vor einer Wiederholung Bestand lesen.'
 if([TgfLanguage]::Text($uncertain) -notlike 'WinGet returned code 0.*before retrying.'){throw 'Unconfirmed installation text missing'}
 $w=New-Object Windows.Window
 $w.Content=New-Object Windows.Controls.StackPanel
 $w.WindowStyle='None';$w.Width=480;$w.Height=300;$w.ShowActivated=$false;$w.Opacity=0;$w.ShowInTaskbar=$false
 $heading=New-Object Windows.Controls.TextBlock;$heading.Text='Einfach starten';$heading.Name='Probe'
 $button=New-Object Windows.Controls.Button;$button.Content='Abbrechen';$button.Tag='Abbrechen'
 $edit=New-Object Windows.Controls.TextBox;$edit.Text='Abbrechen'
 $rich=New-Object Windows.Controls.TextBlock
 $run1=New-Object Windows.Documents.Run;$run1.Text='Abbrechen';$null=$rich.Inlines.Add($run1)
 $run2=New-Object Windows.Documents.Run;$run2.Text=' / ';$null=$rich.Inlines.Add($run2)
 $run3=New-Object Windows.Documents.Run;$run3.Text='Aktuelles Konto';$null=$rich.Inlines.Add($run3)
 $combo=New-Object Windows.Controls.ComboBox
 $sel=New-Object Windows.Controls.ComboBoxItem;$sel.Content='Aktuelles Konto';$sel.Tag='current'
 $null=$combo.Items.Add($sel);$combo.SelectedIndex=0
 foreach($entry in $heading,$button,$edit,$combo,$rich){$null=$w.Content.Children.Add($entry)}
 $w.Show()
 $loop=[Windows.Threading.DispatcherFrame]::new()
 $timeout=[Windows.Threading.DispatcherTimer]::new()
 $timeout.Interval=[TimeSpan]::FromMilliseconds(720)
 $timeout.Add_Tick({$timeout.Stop();$loop.Continue=$false})
 $timeout.Start()
 [Windows.Threading.Dispatcher]::PushFrame($loop)
 function Get-LanguageVisualTexts($parent){
   if($parent -is [Windows.Controls.TextBlock]){$parent.Text}
   for($j=0;$j -lt [Windows.Media.VisualTreeHelper]::GetChildrenCount($parent);$j++){Get-LanguageVisualTexts ([Windows.Media.VisualTreeHelper]::GetChild($parent,$j))}
 }
 $visual=@(Get-LanguageVisualTexts $w)
 if($run1.Text -cne 'Cancel' -or $run3.Text -cne 'Current account' -or $rich.Inlines.Count -ne 3){throw 'Formatted inline translation or structure lost'}
 if($heading.Text -cne $strings.'Einfach starten'  -or 'Cancel' -notin $visual -or 'Current account' -notin $visual){throw "Rendered text missing: $visual"}
 if($button.Content -cne 'Abbrechen' -or $button.Tag -cne 'Abbrechen' -or $edit.Text -cne 'Abbrechen' -or $combo.SelectedItem.Tag -cne 'current' -or $combo.SelectedItem.Content -cne 'Aktuelles Konto'){throw 'UI value changed'}
 $heading.Text='Fehler: Demo'
 if($heading.Text -cne 'Error: Demo'){throw "Dynamic text not translated: $($heading.Text)"}
 $w.Close()
 "PASS language switch, $($modules.Count) module descriptors, live WPF, selection keys, editing, dynamic status"
}finally{if($w -and $w.IsVisible){$w.Close()};[TgfLanguage]::Override($code)}
