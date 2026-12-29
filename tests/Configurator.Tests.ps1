#Requires -Version 5.1
# Builder and catalog checks only. This does not start games, applications or system actions.
param([string]$HtmlPath)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$builder=Join-Path $root 'scripts\BuildConfigurator.ps1'
$template=Get-Content (Join-Path $root 'scripts\Configurator.html') -Raw -Encoding UTF8
if(([regex]::Matches($template,'__TGF_CATALOG_JSON__')).Count -ne 1){throw 'Catalog marker'}
if($template -match 'https?://[^" ]+\.(js|css)' -or $template -match '(?i)\beval\(' -or $template -match 'innerHTML'){throw 'Remote scripts or unsafe insertion'}
foreach($id in 'onlySelected','resetFilters','transferText','showText','copyText','loadText','available','search','count','selectedCount','export','file','clear','picked','messages','rows','tabs'){
 if($template -notmatch ('id="'+[regex]::Escape($id)+'"')){throw "Missing control $id"}
}
if($template -notmatch 'Inhalt prüfen und auswählen' -or $template -notmatch 'conflictsFor\(next,state.updates\)' -or $template -notmatch 'Geführtes Einsteigerprofil' -or $template -notmatch 'appPresets'){throw 'Preset preview or conflict guard missing'}
if($template -notmatch 'tgf-setup-v1' -or $template -notmatch 'navigator\.clipboard' -or $template -notmatch 'applyPlan\(JSON\.parse\(raw\)\)'){throw 'Text transfer contract missing'}
. (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $root 'src\core\SetupPlan.ps1')
if(-not $HtmlPath){$HtmlPath=Join-Path $root 'config-builder.html'}
$html=[IO.File]::ReadAllText($HtmlPath,[Text.UTF8Encoding]::new($false,$true))
$m=[regex]::Match($html,'(?s)<script type="application/json" id="catalog">(.*?)</script>')
if(-not $m.Success){throw 'Embedded catalog missing'}
$data=$m.Groups[1].Value|ConvertFrom-Json
$actual=@(Get-TGFTweakCatalog)
if($data.tweaks.Count -ne $actual.Count){throw 'Catalog count mismatch'}
$map=@{};foreach($t in $actual){$map[$t.Id]=$t}
foreach($entry in $data.tweaks){
 if(-not $map.ContainsKey($entry.id)){throw 'Unknown tweak'}
 $t=$map[$entry.id]
 if($entry.targets -isnot [array]){throw 'Target list must remain an array, even for one value'}
 if($entry.selectable -ne [bool](Test-TGFSetupTweak -Tweak $t)){throw "Policy mismatch $($entry.id)"}
 if($entry.PSObject.Properties.Name -contains 'ApplyCommand' -or $entry.PSObject.Properties.Name -contains 'UndoCommand'){throw 'Raw commands leaked'}
}
$apps=Get-TGFQueueCatalog
if($data.apps.Count -ne $apps.Count -or @($data.apps|Where-Object source -eq 'msstore').Count -ne 2){throw 'Package catalog mismatch'}
foreach($a in $data.apps){if(!$apps.ContainsKey($a.id) -or $a.source -cne $apps[$a.id].Source){throw "Wrong package source $($a.id)"}}
if(@($data.apps).Count -lt 50 -or @($data.features).Count -lt 1 -or @($data.appx).Count -lt 1 -or @($data.updates).Count -lt 1){throw 'Components missing'}
'PASS catalog parity, shared eligibility, no commands, all components, offline template'
