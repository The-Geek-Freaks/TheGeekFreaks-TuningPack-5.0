#Requires -Version 5.1
function Show-TGFCommunityLab {
    param($Owner,[switch]$SelfTest)
    if([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA'){throw 'Community-Vergleich benötigt einen STA-Thread.'}
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
    $core=Join-Path (Split-Path -Parent $PSScriptRoot) 'core\CommunityLab.ps1'; . $core
    $catalog=Join-Path (Split-Path -Parent $PSScriptRoot) 'catalog'
    $xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="TGF 5.0.2 · Community-Vergleich" Width="1000" Height="760" MinWidth="800" MinHeight="600" Background="#131218" Foreground="#F6F5FB" FontFamily="Segoe UI" FontSize="14" WindowStartupLocation="CenterOwner"><Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#392551"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,8"/><Setter Property="Margin" Value="0,0,8,0"/></Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#F6F5FB"/></Style></Window.Resources><Grid Margin="24,18"><Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions><StackPanel><TextBlock Text="TGF 5.0.2    /    MESSEN" FontSize="11" Foreground="#FF893E" FontWeight="ExtraBold" Margin="0,0,0,3"/><TextBlock Text="Community-Vergleich" FontSize="25" FontWeight="Bold"/><TextBlock Text="Freiwillig teilen und lokale Berichte vergleichen · keine Netzwerkübertragung" Foreground="#CDCBD8" Margin="0,3,0,12"/></StackPanel><WrapPanel Grid.Row="1" Margin="0,0,0,12"><Button x:Name="Choose" Content="Benchmark auswählen"/><CheckBox x:Name="Tweaks" Content="Bekannte Tweak-IDs teilen" Foreground="White" VerticalAlignment="Center" Margin="4,0,14,0"/><Button x:Name="Preview" Content="Vorschau erstellen"/><Button x:Name="Pair" Content="Vorher/Nachher auswählen"/><Button x:Name="Save" Content="Vorschau speichern"/><Button x:Name="Import" Content="Community-Berichte öffnen"/></WrapPanel><Grid Grid.Row="2"><Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition/></Grid.ColumnDefinitions><Border Background="#262530" CornerRadius="8" Padding="14" Margin="0,0,6,0"><DockPanel><TextBlock DockPanel.Dock="Top" Text="TEILVORSCHAU" Foreground="#B9A4FF" FontWeight="Bold" Margin="0,0,0,8"/><TextBox x:Name="PreviewText" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#201F29" Foreground="White" BorderThickness="0" Text="Noch keine Vorschau erstellt."/></DockPanel></Border><Border Grid.Column="1" Background="#262530" CornerRadius="8" Padding="14" Margin="6,0,0,0"><DockPanel><TextBlock DockPanel.Dock="Top" Text="VERGLEICHSGRUPPEN" Foreground="#52E2A3" FontWeight="Bold" Margin="0,0,0,8"/><TextBox x:Name="Results" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#201F29" Foreground="White" BorderThickness="0" Text="Noch keine Community-Berichte geladen."/></DockPanel></Border></Grid><TextBlock Grid.Row="3" x:Name="Status" Margin="0,12,0,0" TextWrapping="Wrap" Foreground="#CDCBD8" Text="Selbst gemeldete Daten sind ungeprüft. Grobe Hardwareklassen können unterschiedliche Geräte zusammenfassen."/></Grid></Window>
'@
    $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($xaml)); try{$w=[Windows.Markup.XamlReader]::Load($reader)}finally{$reader.Dispose()};if($Owner){$w.Owner=$Owner}
    $ui=@{};foreach($n in 'Choose','Tweaks','Preview','Pair','Save','Import','PreviewText','Results','Status'){$ui[$n]=$w.FindName($n)}
    $state=@{ Benchmark=$null; Json=$null; Pair=$null }
    $bar=$ui.Import.Parent
    $add=[Windows.Controls.Button]::new();$add.Content='In Bibliothek importieren';$add.Padding='14,8';$add.Margin='0,0,8,0';[void]$bar.Children.Add($add)
    $show=[Windows.Controls.Button]::new();$show.Content='Bibliothek ansehen';$show.Padding='14,8';$show.Margin='0,0,8,0';[void]$bar.Children.Add($show)
    $exportLibrary=[Windows.Controls.Button]::new();$exportLibrary.Content='Bibliothek exportieren';$exportLibrary.Padding='14,8';$exportLibrary.Margin='0,0,8,0';[void]$bar.Children.Add($exportLibrary)
    $viewLibrary={
        try {
            . $core
            $records=@(Read-TGFCommunityLibrary)
            $known=@();foreach($f in @(Get-ChildItem -LiteralPath $catalog -Filter '*.json' -File)){try{$d=Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8|ConvertFrom-Json;$known+=@($d.tweaks|ForEach-Object {$_.id})}catch{}}
            $effects=@(Get-TGFCommunitySingleEffects -Records $records -KnownTweakIds $known)
            $parts=@("$($records.Count) gespeicherte Berichte · $($effects.Count) Gruppen mit genau einer neu angegebenen Änderung.","Freiwillige Selbstangaben, ungeprüfte Herkunft. Keine Aussage über Ursache oder allgemeine Wirkung.")
            foreach($e in $effects){
                $parts+=[Environment]::NewLine + "$($e.Key) · $($e.Count) Paare"
                foreach($metric in 'CPU','GPU','Disk','RAM','Latency'){$v=$e.Stats[$metric];$parts+="$metric · Median Δ $($v.Median), Bereich $($v.Min) bis $($v.Max) Punkte"}
                $parts+="Serien: $($e.SeriesIds -join ', ')"
            }
            $ui.Results.Text=$parts -join [Environment]::NewLine
            $ui.Status.Text='Bibliothek lokal gelesen. Einzelne Paare können weitere unbekannte Änderungen enthalten.'
        }catch{$ui.Status.Text=$_.Exception.Message}
    }.GetNewClosure()
    $add.Add_Click({
        . $core
        $dialog=[Microsoft.Win32.OpenFileDialog]::new();$dialog.Filter='JSON-Dateien (*.json)|*.json';$dialog.Multiselect=$true
        if(-not $dialog.ShowDialog($w)){return}
        try{
            if($dialog.FileNames.Count -gt 1000){throw 'Höchstens 1000 Dateien auswählen.'}
            $texts=@();$total=0
            foreach($path in $dialog.FileNames){
                $file=Get-Item -LiteralPath $path -ErrorAction Stop;$total+=$file.Length
                if($file.Length -gt 8MB -or $total -gt 8MB){throw 'Import ist größer als 8 MiB.'}
                $raw=[IO.File]::ReadAllText($file.FullName,[Text.UTF8Encoding]::new($false,$true))
                $data=$raw|ConvertFrom-Json -ErrorAction Stop
                if($data.format -ceq 'tgf-community-library-v1'){
                    if($data.records -isnot [array] -or @($data.PSObject.Properties.Name|Where-Object {$_ -notin 'format','records'}).Count){throw 'Ungültiges Bibliotheksformat.'}
                    $texts+=@($data.records|ForEach-Object {ConvertTo-Json -InputObject $_ -Depth 8 -Compress})
                }else{$texts+=$raw}
            }
            if([Windows.MessageBox]::Show($w,$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Add $($texts.Count) reports to the local community library? Nothing will be uploaded."}else{"$($texts.Count) Berichte lokal zur Community-Bibliothek hinzufügen? Es wird nichts übertragen."}),$(if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){'Local library'}else{'Lokale Bibliothek'}),'YesNo','Question','No') -ne 'Yes'){return}
            $result=Save-TGFCommunityLibrary -JsonTexts $texts
            & $viewLibrary
            $ui.Status.Text="$($result.Added) neu · $($result.Duplicates) Duplikate · lokal gespeichert"
        }catch{$ui.Status.Text="Import fehlgeschlagen: $($_.Exception.Message)"}
    }.GetNewClosure())
    $show.Add_Click({& $viewLibrary}.GetNewClosure())
    $exportLibrary.Add_Click({
        . $core
        try{
            $records=@(Read-TGFCommunityLibrary);if(-not $records.Count){throw 'Die Bibliothek ist leer.'}
            $dialog=[Microsoft.Win32.SaveFileDialog]::new();$dialog.Filter='JSON-Dateien (*.json)|*.json';$dialog.FileName='TGF-Community-Bibliothek.json'
            if($dialog.ShowDialog($w)){
                $libraryPath=[IO.Path]::GetFullPath((Get-TGFCommunityLibraryPath))
                if([string]::Equals([IO.Path]::GetFullPath($dialog.FileName),$libraryPath,[StringComparison]::OrdinalIgnoreCase)){throw 'Bitte eine andere Exportdatei wählen.'}
                [ordered]@{format='tgf-community-library-v1';records=$records}|ConvertTo-Json -Depth 10|Set-Content -LiteralPath $dialog.FileName -Encoding UTF8 -ErrorAction Stop
                $ui.Status.Text='Bibliothek exportiert. Die Datei enthält freiwillig freigegebene Daten und Serienkennungen.'
            }
        }catch{$ui.Status.Text=$_.Exception.Message}
    }.GetNewClosure())

    $ui.Choose.Add_Click({$dialog=New-Object Microsoft.Win32.OpenFileDialog;$dialog.Filter='JSON-Dateien (*.json)|*.json';if($dialog.ShowDialog($w)){try{$file=Get-Item -LiteralPath $dialog.FileName;if($file.Length -gt 2MB){throw 'Datei ist zu groß.'};$state.Benchmark=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop;$state.Json=$null;$state.Pair=$null;$ui.PreviewText.Text='Benchmark geladen. Vorschau erstellen.';$ui.Status.Text='Bitte Vorschau vor dem Speichern prüfen.'}catch{$ui.Status.Text=$_.Exception.Message}}}.GetNewClosure())
    $ui.Tweaks.Add_Click({$state.Json=$null;$state.Pair=$null;$ui.PreviewText.Text='Auswahl geändert. Vorschau erneut erstellen.'}.GetNewClosure())
    $ui.Preview.Add_Click({. $core; $state.Pair=$null; try{if(-not $state.Benchmark){throw 'Zuerst einen Benchmark auswählen.'};$known=@();if($ui.Tweaks.IsChecked){foreach($file in @(Get-ChildItem -LiteralPath $catalog -Filter '*.json' -File)){try{$data=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json;$known+=@($data.tweaks | ForEach-Object {$_.id})}catch{}}};$report=ConvertTo-TGFCommunityReport -Benchmark $state.Benchmark -IncludeTweaks:([bool]$ui.Tweaks.IsChecked) -KnownTweakIds $known;$state.Json=$report | ConvertTo-Json -Depth 8;$ui.PreviewText.Text=$state.Json;$ui.Status.Text='Vorschau prüfen. Erst Speichern schreibt eine neue Datei.'}catch{$state.Json=$null;$state.Pair=$null;$ui.Status.Text=$_.Exception.Message}}.GetNewClosure())
    $ui.Pair.Add_Click({
        . $core
        try {
            $loaded=@(); foreach($label in @('Vorher','Nachher')) { $dialog=New-Object Microsoft.Win32.OpenFileDialog; $dialog.Title="$label-Benchmark auswählen"; $dialog.Filter='JSON-Dateien (*.json)|*.json'; if(-not $dialog.ShowDialog($w)){return}; $file=Get-Item -LiteralPath $dialog.FileName; if($file.Length -gt 2MB){throw 'Benchmark-Datei ist zu groß.'}; $loaded+= Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop }
            $known=@(); if($ui.Tweaks.IsChecked){foreach($file in @(Get-ChildItem -LiteralPath $catalog -Filter '*.json' -File)){try{$data=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json;$known+=@($data.tweaks | ForEach-Object {$_.id})}catch{}}}
            $pair=@(New-TGFCommunityPair -Before $loaded[0] -After $loaded[1] -IncludeTweaks:([bool]$ui.Tweaks.IsChecked) -KnownTweakIds $known)
            $state.Json=$null; $state.Pair=@(($pair[0] | ConvertTo-Json -Depth 8),($pair[1] | ConvertTo-Json -Depth 8)); $ui.PreviewText.Text="VORHER`n$($state.Pair[0])`n`nNACHHER`n$($state.Pair[1])"; $ui.Status.Text='Paarvorschau prüfen. Speichern fragt beide Dateinamen ab.'
        }catch{$state.Pair=$null;$state.Json=$null;$ui.Status.Text=$_.Exception.Message}
    }.GetNewClosure())
    $ui.Save.Add_Click({if($state.Pair){$paths=@();foreach($label in @('vorher','nachher')){$d=New-Object Microsoft.Win32.SaveFileDialog;$d.Filter='JSON-Dateien (*.json)|*.json';$d.FileName="tgf-community-$label.json";if(-not $d.ShowDialog($w)){return};$paths+=$d.FileName};if([string]::Equals($paths[0],$paths[1],[StringComparison]::OrdinalIgnoreCase)){$ui.Status.Text='Bitte zwei unterschiedliche Dateien wählen.';return};try{[IO.File]::WriteAllText($paths[0],$state.Pair[0],[Text.UTF8Encoding]::new($true));[IO.File]::WriteAllText($paths[1],$state.Pair[1],[Text.UTF8Encoding]::new($true));$ui.Status.Text='Beide Berichte lokal gespeichert.'}catch{$ui.Status.Text="Speichern fehlgeschlagen. Prüfe beide Zieldateien: $($_.Exception.Message)"};return};if(-not $state.Json){$ui.Status.Text='Bitte zuerst eine Vorschau erstellen.';return};$dialog=New-Object Microsoft.Win32.SaveFileDialog;$dialog.Filter='JSON-Dateien (*.json)|*.json';$dialog.FileName='tgf-community.json';if($dialog.ShowDialog($w)){try{[IO.File]::WriteAllText($dialog.FileName,$state.Json,[Text.UTF8Encoding]::new($true));$ui.Status.Text='Vorschau lokal gespeichert.'}catch{$ui.Status.Text=$_.Exception.Message}}}.GetNewClosure())
    $ui.Import.Add_Click({. $core;$dialog=New-Object Microsoft.Win32.OpenFileDialog;$dialog.Filter='JSON-Dateien (*.json)|*.json';$dialog.Multiselect=$true;if($dialog.ShowDialog($w)){try{if($dialog.FileNames.Count -gt 1000){throw 'Höchstens 1000 Dateien auswählen.'};$texts=@();$total=0;foreach($path in $dialog.FileNames){$file=Get-Item -LiteralPath $path;$total+=$file.Length;if($file.Length -gt 256KB -or $total -gt 8MB){throw 'Import ist zu groß (höchstens 256 KiB pro Datei, 8 MiB gesamt).'};$texts+= [IO.File]::ReadAllText($path,[Text.UTF8Encoding]::new($false,$true))};$r=Import-TGFCommunityReports -JsonTexts $texts;$parts=@("Akzeptiert: $($r.Accepted) · Duplikate: $($r.Duplicates) · Abgelehnt: $($r.Rejected)", $r.Warning);foreach($g in $r.Cohorts){$parts+="`n$($g.Key)`nAnzahl: $($g.Count) · Median CPU $($g.Medians.CPU), GPU $($g.Medians.GPU), Disk $($g.Medians.Disk), RAM $($g.Medians.RAM), Latenz $($g.Medians.Latency)"};$pairs=@(Get-TGFCommunityPairEffects -Records $r.Records);$parts+="`nVergleichbare Vorher/Nachher-Paare: $($pairs.Count)";foreach($pair in $pairs){$parts+="CPU $($pair.Delta.CPU), GPU $($pair.Delta.GPU), Disk $($pair.Delta.Disk), RAM $($pair.Delta.RAM), Latenz $($pair.Delta.Latency) · ungeprüfte Paarung"};$known=@();foreach($catalogFile in @(Get-ChildItem -LiteralPath $catalog -Filter '*.json' -File)){try{$catalogData=Get-Content -LiteralPath $catalogFile.FullName -Raw -Encoding UTF8 | ConvertFrom-Json;$known+=@($catalogData.tweaks | ForEach-Object {$_.id})}catch{}};$effects=@(Get-TGFCommunityTweakEffects -Records $r.Records -KnownTweakIds $known); foreach($effect in $effects){$parts+="`nTweak $($effect.Key) · $($effect.Count) Paare · Median Δ CPU $($effect.MedianDelta.CPU), GPU $($effect.MedianDelta.GPU), Disk $($effect.MedianDelta.Disk), RAM $($effect.MedianDelta.RAM), Latenz $($effect.MedianDelta.Latency). Mehrere Änderungen: $($effect.MultipleChanges). Zusammenhang, kein Kausalbeweis."}; $ui.Results.Text=$parts -join "`n";$ui.Status.Text='Import abgeschlossen. Angaben sind nicht unabhängig geprüft.'}catch{$ui.Status.Text=$_.Exception.Message}}}.GetNewClosure())
    if($SelfTest){try{if(-not $ui.PreviewText -or -not $ui.Results){throw 'Community-Selbsttest fehlgeschlagen.'};return @{Success=$true}}finally{$w.Close()}}
    [void]$(if('TgfToolHost' -as [type]){[TgfToolHost]::Show($w)}else{$w.ShowDialog()})
}
