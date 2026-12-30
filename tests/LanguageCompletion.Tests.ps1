#Requires -Version 5.1
# Offline display-formatting checks. No system operations, game runs, or installations.
param([string]$LauncherPath='')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase,System.Web.Extensions
if(-not $LauncherPath){$LauncherPath=Join-Path $root 'TGF5.exe'}
$null=[Reflection.Assembly]::LoadFrom($LauncherPath)
. (Join-Path $root 'src\gui\DpcTraceView.ps1')
$old=[TgfLanguage]::Code
try {
 [TgfLanguage]::Override('en')
 $name='C:\Temp\{literal}'
 $question=([TgfLanguage]::Text('Profil {0} anwenden?')) -f $name
 if($question -cne 'Apply profile C:\Temp\{literal}?'){throw 'Audio profile name or question changed'}
 $audioSource=[IO.File]::ReadAllText((Join-Path $root 'src\gui\AudioMixer.ps1'))
 if(-not $audioSource.Contains("((& `$translate 'Profil {0} anwenden?') -f `$profile.Name)")){throw 'Audio confirmation must translate the template before formatting'}
 $count=([TgfLanguage]::Text('Windows meldet {0} Pakete für dieses Konto. Auswahl prüfen zeigt den genauen Status.')) -f 42
 if($count -notlike 'Windows reports 42 packages*'){throw 'AppX inventory summary not translated'}
 $report=[pscustomobject]@{EventCount=9;DurationBasis='DurationUs'}
 $en=Format-TGFDpcSummary -Report $report -Mode import -English
 $de=Format-TGFDpcSummary -Report $report -Mode import
 if($en -notlike 'Imported: 9 individual events*Duration in µs*' -or $de -notlike 'Importiert: 9 Einzelereignisse*Dauer in µs*'){throw 'DPC import summary incorrect'}
 $report=[pscustomobject]@{Totals=@([pscustomobject]@{DpcsPerSecond=12;InterruptsPerSecond=34});Seconds=5;CounterClass='Win32_PerfFormattedData_PerfOS_Processor'}
 $en=Format-TGFDpcSummary -Report $report -Mode counters -English
 if($en -notlike '*12 DPC/s*34 interrupts/s*5 seconds*' -or $en -notlike '*fallback counters*incomplete*'){throw 'DPC fallback caveat missing'}
 foreach($line in 'Ausgangsmessungen weichen ab. Keine belastbare Aussage.','Im CPU-Test schneller. Vor einer dauerhaften Änderung wiederholen.','Im CPU-Test langsamer. Ausgangswert beibehalten.','Messbereiche überlappen. Kein eindeutiger Vorteil.'){
  if([TgfLanguage]::Text($line) -ceq $line){throw "Trial interpretation untranslated: $line"}
 }
 [TgfLanguage]::Override('de')
 if([TgfLanguage]::Text('Profil {0} anwenden?') -cne 'Profil {0} anwenden?'){throw 'German text changed'}
 $w=[Windows.Window]::new();$w.Title='Einfach starten';$w.ShowInTaskbar=$false;$w.ShowActivated=$false;$w.Opacity=0;$w.Width=480;$w.Height=300
 $panel=[Windows.Controls.StackPanel]::new();$w.Content=$panel
 $heading=[Windows.Controls.TextBlock]::new();$heading.Name='Probe';$heading.Text='Einfach starten';$heading.ToolTip='Abbrechen'
 $dynamic=[Windows.Controls.TextBlock]::new();$dynamic.Name='Dynamic';$dynamic.Text='Abbrechen'
 $bound=[Windows.Controls.TextBlock]::new();$source=[pscustomobject]@{Value='Abbrechen'};$binding=[Windows.Data.Binding]::new('Value');$binding.Source=$source;$null=$bound.SetBinding([Windows.Controls.TextBlock]::TextProperty,$binding)
 $edit=[Windows.Controls.TextBox]::new();$edit.Text='Abbrechen'
 $button=[Windows.Controls.Button]::new();$button.Content='Abbrechen';$button.Tag='Abbrechen'
 $rich=[Windows.Controls.TextBlock]::new();$run=[Windows.Documents.Run]::new();$run.Text='Abbrechen';$null=$rich.Inlines.Add($run);$null=$rich.Inlines.Add([Windows.Documents.Run]::new(' / '));$null=$rich.Inlines.Add([Windows.Documents.Run]::new('Aktuelles Konto'))
 foreach($item in $heading,$dynamic,$bound,$edit,$button,$rich){$null=$panel.Children.Add($item)}
 $w.Show();[TgfLanguage]::Attach()
 [TgfLanguage]::Override('en');[TgfLanguage]::Refresh()
 if($w.Title -cne 'Getting started' -or $heading.Text -cne 'Getting started' -or $run.Text -cne 'Cancel' -or $heading.ToolTip -cne 'Cancel'){throw 'Initial English rendering failed'}
 if($bound.Text -cne 'Abbrechen' -or $edit.Text -cne 'Abbrechen' -or $button.Content -cne 'Abbrechen' -or $button.Tag -cne 'Abbrechen'){throw 'Binding, user input, or selection value changed'}
 $dynamic.Text='Fehler: Demo'
 if($dynamic.Text -cne 'Error: Demo'){throw 'Dynamic English text not rendered'}
 [TgfLanguage]::Override('de');[TgfLanguage]::Refresh()
 if($w.Title -cne 'Einfach starten' -or $heading.Text -cne 'Einfach starten' -or $run.Text -cne 'Abbrechen' -or $heading.ToolTip -cne 'Abbrechen' -or $dynamic.Text -cne 'Fehler: Demo'){throw 'German restoration failed'}
 if($bound.Text -cne 'Abbrechen' -or $edit.Text -cne 'Abbrechen' -or $button.Content -cne 'Abbrechen' -or $button.Tag -cne 'Abbrechen'){throw 'User or bound value changed during restoration'}
 [TgfLanguage]::Override('en');[TgfLanguage]::Refresh();$heading.Text='External value {0}'
 [TgfLanguage]::Override('de');[TgfLanguage]::Refresh()
 if($heading.Text -cne 'External value {0}'){throw 'Intervening text change was overwritten'}
 $w.Close();$w=$null
 foreach($file in 'DpcTraceView.ps1','AudioMixer.ps1','AppxManagerView.ps1','ExperimentView.ps1'){
  $tokens=$null;$errors=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root "src\gui\$file"),[ref]$tokens,[ref]$errors)
  if($errors.Count){throw "Parser error: $file"}
 }
 'PASS DPC summaries and fallback caveat, audio profile value, AppX count, trial interpretations, DE fallback and parsers'
}finally{if($w -and $w.IsVisible){$w.Close()};[TgfLanguage]::Override($old)}
