#Requires -Version 5.1
param([string]$Destination=(Join-Path (Split-Path -Parent $PSScriptRoot) 'config-builder.html'))
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'src\core\SetupPlan.ps1')
. (Join-Path $root 'src\core\AppQueue.ps1')
. (Join-Path $root 'src\core\WindowsFeatures.ps1')
. (Join-Path $root 'src\core\AppxManager.ps1')
. (Join-Path $root 'src\core\UpdatePolicies.ps1')
$items=@(Get-TGFTweakCatalog)
$tweaks=@(foreach($t in $items){
 $safe=Test-TGFSetupTweak -Tweak $t
 $plan=@(if($safe){Get-TGFRegistryPlan $t.ApplyCommand})
 $omission=if($safe){''}elseif($t.Quality.Blocked){'Im Katalog gesperrt: '+$t.Quality.Reason}elseif($t.ApplyCommand -match '^\s*Write-Host\b'){'Manuelle Anleitung, keine automatische Änderung.'}elseif($t.Risk.ToString() -eq 'Experimental' -or $t.Recommendation.ToString() -eq 'NotRecommended'){'Experimentell oder nicht empfohlen.'}elseif(-not @(Get-TGFRegistryPlan $t.ApplyCommand).Count){'Kein unterstützter Registryplan für die Setup-Auswahl.'}else{'Aus Sicherheits- oder Kompatibilitätsgründen nicht für die Setup-Auswahl freigegeben.'}
 $targets=@($plan|ForEach-Object { "$($_.Path)\$($_.Name)".ToLowerInvariant() })
 $targetValues=@($plan|ForEach-Object { [ordered]@{target="$($_.Path)\$($_.Name)";value=[string]$_.Value;kind=$_.Kind} })
 [ordered]@{
  id=$t.Id;name=if($t.NameDE){$t.NameDE}else{$t.Name};description=if($t.Quality.Blocked){$t.Quality.Reason}elseif($t.DescriptionDE){$t.DescriptionDE}else{$t.Description}
  category=$t.Category;risk=$t.Risk.ToString();quality=$t.Quality.Label;reason=$t.Quality.Reason
  notes=$t.NotesDE;scope=@($t.Scope);editions=@($t.Editions);minBuild=$t.MinBuild;maxBuild=$t.MaxBuild;minRevision=$t.MinRevision;revisionBuilds=@($t.RevisionBuilds)
  omission=$omission;reboot=$t.RequiresReboot;source=$t.Quality.SourceUrl;selectable=[bool]$safe;targets=$targets;targetValues=$targetValues
  undo=if($safe){'Die unterstützten Registry-Werte werden vor Anwendung gesichert und können aus dem Journal wiederhergestellt werden.'}else{'In diesem Editor nicht ausführbar. Rücknahme im TGF-Katalog prüfen.'}
 }
})
$apps=@((Get-TGFQueueCatalog).Values | Sort-Object Name | ForEach-Object { [ordered]@{id=$_.Id;name=$_.Name;group=$_.Group;source=$_.Source} })
$features=@(Get-TGFFeatureChoices | ForEach-Object { [ordered]@{id=$_.Id;name=$_.Name} })
$appx=@(Get-TGFAppxChoices | ForEach-Object { [ordered]@{id=$_.Id;name=$_.Name;group=$_.Group} })
$updates=@(Get-TGFUpdatePresetIds | ForEach-Object { [string]$_ })
$profiles=@(foreach($file in Get-ChildItem (Join-Path $root 'src\profiles') -Filter '*.json' -File | Sort-Object Name){
 $p=Get-Content -LiteralPath $file.FullName -Encoding UTF8 -Raw|ConvertFrom-Json
 [ordered]@{id=$p.id;name=$p.nameDE;description=$p.descriptionDE;guided=($p.guided -eq $true);tweaks=@($p.tweaks)}
})
$presetPath=Join-Path $root 'src\config\app-presets.json'
$appPresets=@()
if(Test-Path -LiteralPath $presetPath){
 $presetFile=Get-Content -LiteralPath $presetPath -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($presetFile.schema -cne 'tgf-app-presets-v1' -or $presetFile.presets -isnot [array]){throw 'Ungültige App-Vorlagen.'}
 $catalog=Get-TGFQueueCatalog;$seen=@{}
 $appPresets=@(foreach($p in $presetFile.presets){
  if($p.id -cnotmatch '^[A-Za-z0-9_]{1,60}$' -or $seen.ContainsKey([string]$p.id) -or $p.name -isnot [string] -or $p.packages -isnot [array]){throw 'Ungültige App-Vorlage.'}
  $seen[[string]$p.id]=$true
  [ordered]@{id=$p.id;name=$p.name;description=[string]$p.description;packages=@($p.packages)}
 })
}
$data=[ordered]@{schema='tgf-editor-v1';appPresets=$appPresets;tweaks=$tweaks;apps=$apps;features=$features;appx=$appx;updates=$updates;profiles=$profiles}
$json=ConvertTo-Json -InputObject $data -Depth 12 -Compress
$json=$json.Replace('<','\u003c').Replace('>','\u003e').Replace('&','\u0026')
$template=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Configurator.html'),[Text.UTF8Encoding]::new($false,$true))
if(([regex]::Matches($template,'__TGF_CATALOG_JSON__')).Count -ne 1){throw 'Template marker fehlt oder ist doppelt.'}
$output=$template.Replace('__TGF_CATALOG_JSON__',$json)
[IO.File]::WriteAllText([IO.Path]::GetFullPath($Destination),$output,[Text.UTF8Encoding]::new($false))
[pscustomobject]@{Path=$Destination;Tweaks=$tweaks.Count;Selectable=@($tweaks|Where-Object selectable).Count;Apps=$apps.Count;Features=$features.Count;OptionalApps=$appx.Count;UpdatePresets=$updates.Count;Profiles=$profiles.Count}
