#Requires -Version 5.1
# Loaded by the setup editor and its isolated reader. Only reviewed metadata crosses the runspace boundary.
function Get-TGFConfiguratorCatalog {
 $src=Split-Path -Parent $PSScriptRoot
 $english=@{}
 foreach($file in (Get-ChildItem (Join-Path $src 'i18n') -File -Filter '*.en.json'|Sort-Object Name)){
  $part=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
  foreach($entry in $part.PSObject.Properties){$english[$entry.Name]=[string]$entry.Value}
 }
 function Get-TGFEditorEnglish([string]$Label){
  if($english.ContainsKey($Label)){return $english[$Label]}
  return $Label
 }
 $items=@(Get-TGFTweakCatalog)
 $tweaks=@(foreach($t in $items){
  $safe=Test-TGFSetupTweak -Tweak $t
  $plan=@(if($safe){Get-TGFRegistryPlan $t.ApplyCommand})
  $omission=if($safe){''}elseif($t.Quality.Blocked){'Im Katalog gesperrt: '+$t.Quality.Reason}elseif($t.ApplyCommand -match '^\s*Write-Host\b'){'Manuelle Anleitung, keine automatische Änderung.'}elseif($t.Risk.ToString() -eq 'Experimental' -or $t.Recommendation.ToString() -eq 'NotRecommended'){'Experimentell oder nicht empfohlen.'}elseif(-not @(Get-TGFRegistryPlan $t.ApplyCommand).Count){'Kein unterstützter Registryplan für die Setup-Auswahl.'}else{'Aus Sicherheits- oder Kompatibilitätsgründen nicht für die Setup-Auswahl freigegeben.'}
  $reasonEN=if($t.Quality.Reason -match '^Windows-Vorlage (.+)\. Eine Leistungssteigerung ist dadurch nicht belegt\.$'){
     "Windows template $($Matches[1]). This does not demonstrate a performance gain."
  }else{Get-TGFEditorEnglish $t.Quality.Reason}
  $undo=if($safe){'Die unterstützten Registry-Werte werden vor Anwendung gesichert und können aus dem Journal wiederhergestellt werden.'}else{'In diesem Editor nicht ausführbar. Rücknahme im TGF-Katalog prüfen.'}
  $targets=@($plan|ForEach-Object { "$($_.Path)\$($_.Name)".ToLowerInvariant() })
  $targetValues=@($plan|ForEach-Object { [ordered]@{target="$($_.Path)\$($_.Name)";value=[string]$_.Value;kind=$_.Kind} })
  [ordered]@{
   id=$t.Id;name=if($t.NameDE){$t.NameDE}else{$t.Name};description=if($t.Quality.Blocked){$t.Quality.Reason}elseif($t.DescriptionDE){$t.DescriptionDE}else{$t.Description}
   category=$t.Category;risk=$t.Risk.ToString();quality=$t.Quality.Label;reason=$t.Quality.Reason
   notes=$t.NotesDE;scope=@($t.Scope|Where-Object {$_});editions=@($t.Editions|Where-Object {$_})
   minBuild=$t.MinBuild;minWindows11Build=$t.MinWindows11Build;maxBuild=$t.MaxBuild;minRevision=$t.MinRevision
   revisionBuilds=@($t.RevisionBuilds|Where-Object {$_})
   omission=$omission;reboot=$t.RequiresReboot;source=$t.Quality.SourceUrl;selectable=[bool]$safe;targets=$targets;targetValues=$targetValues
   undo=$undo
   en=[ordered]@{
    name=$t.Name;description=if($t.Quality.Blocked){$reasonEN}else{$t.Description}
    quality=Get-TGFEditorEnglish $t.Quality.Label;reason=$reasonEN
    notes=if($t.Notes){$t.Notes}else{Get-TGFEditorEnglish $t.NotesDE}
    omission=if($t.Quality.Blocked){'Blocked in catalog. '+$reasonEN}else{Get-TGFEditorEnglish $omission}
    undo=Get-TGFEditorEnglish $undo
   }
  }
 })
 $apps=@((Get-TGFQueueCatalog).Values | Sort-Object Name | ForEach-Object { [ordered]@{id=$_.Id;name=$_.Name;group=$_.Group;source=$_.Source} })
 $features=@(Get-TGFFeatureChoices | ForEach-Object { [ordered]@{id=$_.Id;name=$_.Name;en=[ordered]@{name=Get-TGFEditorEnglish $_.Name}} })
 $appx=@(Get-TGFAppxChoices | ForEach-Object { [ordered]@{id=$_.Id;name=$_.Name;group=$_.Group;en=[ordered]@{name=Get-TGFEditorEnglish $_.Name;group=Get-TGFEditorEnglish $_.Group}} })
 $updates=@(Get-TGFUpdatePresetIds | ForEach-Object { [string]$_ })
 $profiles=@(foreach($file in Get-ChildItem (Join-Path $src 'profiles') -Filter '*.json' -File | Sort-Object Name){
  $p=Get-Content -LiteralPath $file.FullName -Encoding UTF8 -Raw|ConvertFrom-Json
  [ordered]@{id=$p.id;name=$p.nameDE;description=$p.descriptionDE;en=[ordered]@{name=$p.name;description=$p.description};guided=($p.guided -eq $true);tweaks=@($p.tweaks)}
 })
 $presetPath=Join-Path $src 'config\app-presets.json'
 $appPresets=@()
 if(Test-Path -LiteralPath $presetPath){
  $presetFile=Get-Content -LiteralPath $presetPath -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
  if($presetFile.schema -cne 'tgf-app-presets-v1' -or $presetFile.presets -isnot [array]){throw 'Ungültige App-Vorlagen.'}
  $seen=@{}
  $appPresets=@(foreach($p in $presetFile.presets){
   if($p.id -cnotmatch '^[A-Za-z0-9_]{1,60}$' -or $seen.ContainsKey([string]$p.id) -or $p.name -isnot [string] -or $p.packages -isnot [array]){throw 'Ungültige App-Vorlage.'}
   $seen[[string]$p.id]=$true
   [ordered]@{id=$p.id;name=$p.name;description=[string]$p.description;en=[ordered]@{name=Get-TGFEditorEnglish $p.name;description=Get-TGFEditorEnglish $p.description};packages=@($p.packages)}
  })
 }
 $data=[ordered]@{schema='tgf-editor-v1';appPresets=$appPresets;tweaks=$tweaks;apps=$apps;features=$features;appx=$appx;updates=$updates;profiles=$profiles}
 return $data
}
function Get-TGFEditorSection {
 param([string]$Category)
 switch -Regex ($Category){
  'privacy|telemetry|content_delivery' {return 'Privatsphäre'}
  '^(fps|gaming|overlays|directx)' {return 'Gaming und Aufnahme'}
  '^(gpu|nvidia|visual)' {return 'Grafik und Anzeige'}
  'cpu|power|process_priority' {return 'Prozessor und Energie'}
  'network|nic_|hosts_blocking' {return 'Netzwerk'}
  'audio|sound' {return 'Audio'}
  'mouse|input|usb|accessibility' {return 'Eingabe und Bedienhilfen'}
  'storage|explorer|file_system|search|cleanup' {return 'Dateien und Suche'}
  'taskbar|desktop|startmenu|context|notifications' {return 'Desktop und Taskleiste'}
  'latency|responsiveness|timer_resolution' {return 'Reaktionszeit'}
  'startup|bcd|tasks|services' {return 'Start und Dienste'}
  'memory|^ram' {return 'Arbeitsspeicher'}
  'appx|debloat|browser' {return 'Apps und Browser'}
  'security|firewall|defender|mitigations' {return 'Sicherheit'}
  'update|windows|win11|maintenance' {return 'Windows und Updates'}
  default {return 'Weitere Systemeinstellungen'}
 }
}
function New-TGFEditorIndex {
 param([Parameter(Mandatory)]$Catalog,[switch]$English)
 $index=@{}
 foreach($kind in 'profiles','tweaks','packages','appPresets','features','removeApps','updates'){
  $collection=switch($kind){'packages'{'apps'} 'removeApps'{'appx'} default{$kind}}
  $entries=[ordered]@{}
  foreach($raw in $Catalog[$collection]){
   $item=$raw
   if($kind -eq 'updates'){
    if($raw -notmatch '^WUFeature(30|90|365)$'){throw "Unknown update preset $raw"}
    $days=$Matches[1]
    $item=@{id=$raw;name="Funktionsupdates um $days Tage verschieben";en=@{name="Defer feature updates by $days days"}}
   }
   if(-not $item.id -or $entries.Contains($item.id)){throw "Invalid catalog ID in $kind"}
   $label=if($English -and $item.en.name){$item.en.name}else{$item.name}
   $text=if($English -and $item.en.description){$item.en.description}else{$item.description}
   $section=if($kind -eq 'tweaks'){Get-TGFEditorSection $item.category}
            elseif($kind -eq 'profiles' -and $item.guided){'Einsteigerprofil'}
            elseif($kind -eq 'profiles'){'Weitere Profile'}
            elseif($English -and $item.en.group){$item.en.group}
            else{$item.group}
   $search=@($item.id,$item.name,$item.en.name,$item.description,$item.en.description,$item.category,$section,
             ($item.packages -join ' '),($item.tweaks -join ' '),($item.targets -join ' ')) -join ' '
   $entries[$item.id]=[pscustomobject]@{
    Id=[string]$item.id;Kind=$kind;Title=[string]$label;Description=[string]$text;Group=[string]$section
    Search=$search;Data=$item;Risk=[string]$item.risk;Selected=$false;Allowed=$true;Tag='';Reason=''
   }
  }
  $index[$kind]=$entries
 }
 foreach($pair in @(@{Source='profiles';Field='tweaks'},@{Source='appPresets';Field='packages'})){
  foreach($row in $index[$pair.Source].Values){
   $ids=@($row.Data[$pair.Field])
   if(-not $ids.Count -or @($ids|Sort-Object -Unique).Count -ne $ids.Count){throw "Invalid preset $($row.Id)"}
   foreach($id in $ids){if(-not $index[$pair.Field].Contains($id)){throw "Unknown preset item $id"}}
  }
 }
 return $index
}
function Test-TGFEditorTarget {
 param([Parameter(Mandatory)]$Item,$Platform)
 if(-not $Platform -or -not $Platform.Build){return $true}
 $build=[int]$Platform.Build
 if($Item.minBuild -gt $build -or ($Item.maxBuild -and $Item.maxBuild -lt $build) -or
    ($build -ge 22000 -and $Item.minWindows11Build -gt $build)){return $false}
 if($Item.minRevision -and $build -in $Item.revisionBuilds -and $null -ne $Platform.Revision -and $Platform.Revision -lt $Item.minRevision){return $false}
 if($Item.editions.Count -and $Platform.Edition -notin $Item.editions){return $false}
 return [bool](-not $Item.scope.Count -or ($build -lt 22000 -and $Item.scope -contains 'W10') -or
    ($build -ge 22000 -and $Item.scope -contains 'W11') -or ($Platform.Edition -eq 'EnterpriseS' -and $Item.scope -contains 'LTSC'))
}
function New-TGFEditorSelection {
 return @{packages=@{};tweaks=@{};features=@{};removeApps=@{};updates=@{}}
}
function Get-TGFEditorIssues {
 param([Parameter(Mandatory)]$Index,[Parameter(Mandatory)]$Selection,$Platform,[switch]$English)
 $owners=@{}
 foreach($kind in 'packages','features','removeApps','updates','tweaks'){
  if($kind -eq 'updates' -and $Selection[$kind].Count -gt 1){if($English){'Pick just one update preset.'}else{'Nur eine Update-Vorgabe auswählen.'}}
  foreach($id in $Selection[$kind].Keys){
   $row=$Index[$kind][$id]
   if(-not $row -or $row.Id -cne $id){
    if($English){"Unknown ID · $id"}else{"Unbekannte Kennung · $id"}
    continue
   }
   if($kind -ne 'tweaks'){continue}
   if(-not $row.Data.selectable){
    if($English){"Unavailable in this editor · $id"}else{"Im Editor nicht verfügbar · $id"}
   }elseif(-not (Test-TGFEditorTarget $row.Data $Platform)){
    if($English){"Different Windows target · $id"}else{"Anderes Windows-Ziel · $id"}
   }
   foreach($target in $row.Data.targets){
    if($Selection.updates.Count -and $target -like '*\WindowsUpdate\*'){
     if($English){"Update preset conflicts with $id"}else{"Update-Vorgabe kollidiert mit $id"}
    }
    if($owners[$target] -and $owners[$target] -ne $id){
     if($English){"Same target · $id / $($owners[$target])"}else{"Gleiches Ziel · $id / $($owners[$target])"}
    }
    $owners[$target]=$id
   }
  }
 }
}
function Read-TGFEditorSelection {
 param([Parameter(Mandatory)][string]$Text,[Parameter(Mandatory)]$Index,$Platform,[switch]$English)
 if([Text.Encoding]::UTF8.GetByteCount($Text) -gt 1MB){throw 'Plan zu groß.'}
 $plan=ConvertFrom-TGFSetupDocument $Text
 $set=New-TGFEditorSelection
 foreach($kind in 'packages','tweaks','features','removeApps','updates'){
  foreach($id in $plan.$kind){
   if($null -ne $id){$set[$kind][$id]=$true}
  }
 }
 $errors=@(Get-TGFEditorIssues $Index $set $Platform -English:$English)
 if($errors.Count){throw $errors[0]}
 return @{Name=$plan.name;Selection=$set}
}
function ConvertTo-TGFEditorJson {
 param([string]$Name,[Parameter(Mandatory)]$Index,[Parameter(Mandatory)]$Selection,$Platform,[switch]$English)
 $plan=[ordered]@{format='tgf-setup-v1';name=$Name.Trim()}
 foreach($kind in 'packages','tweaks','features','removeApps'){
  $plan[$kind]=@($Selection[$kind].Keys|Sort-Object)
 }
 $plan.updates=if($Selection.updates.Count){@($Selection.updates.Keys)[0]}else{$null}
 $errors=@(Get-TGFEditorIssues $Index $Selection $Platform -English:$English)
 if($errors.Count){throw $errors[0]}
 $text=ConvertTo-Json -InputObject $plan -Depth 4
 $null=ConvertFrom-TGFSetupDocument $text
 return $text
}
function Save-TGFEditorDocument {
 param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][string]$Text)
 if($Path -notmatch '^[A-Za-z]:\\[^:]+\.json$'){throw 'Lokale JSON-Datei angeben.'}
 $bytes=[Text.UTF8Encoding]::new($false,$true).GetBytes($Text)
 if($bytes.Length -gt 1MB){throw 'Plan zu groß.'}
 $stream=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
 return $Path
}
