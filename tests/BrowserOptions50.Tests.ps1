#Requires -Version 5.1
# Parse only local catalog data. No registry access or Windows changes.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\RegistryChanges.ps1')
$dir=Join-Path $root 'src\catalog'
$catalog=Get-Content -LiteralPath (Join-Path $dir 'browser_options_50.json') -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
if($catalog.tweaks.Count -ne 9){throw 'Expected nine separate browser options'}
$expected=@{
 'TGF-50-BROWSER-BRAVE-NEWS'=@('BraveNewsDisabled',1,'BraveSoftware\Brave')
 'TGF-50-BROWSER-BRAVE-TALK'=@('BraveTalkDisabled',1,'BraveSoftware\Brave')
 'TGF-50-BROWSER-BRAVE-LEO'=@('BraveAIChatEnabled',0,'BraveSoftware\Brave')
 'TGF-50-BROWSER-BRAVE-REWARDS'=@('BraveRewardsDisabled',1,'BraveSoftware\Brave')
 'TGF-50-BROWSER-EDGE-RECOMMENDATIONS'=@('ShowRecommendationsEnabled',0,'Microsoft\Edge')
 'TGF-50-BROWSER-EDGE-INSIDER'=@('MicrosoftEdgeInsiderPromotionEnabled',0,'Microsoft\Edge')
 'TGF-50-BROWSER-EDGE-REWARDS'=@('ShowMicrosoftRewards',0,'Microsoft\Edge')
 'TGF-50-BROWSER-EDGE-FEEDBACK'=@('UserFeedbackAllowed',0,'Microsoft\Edge')
 'TGF-50-BROWSER-EDGE-PERSONALIZATION'=@('PersonalizationReportingEnabled',0,'Microsoft\Edge')
}
$targets=@{};$ids=@{}
foreach($file in @(Get-ChildItem -LiteralPath $dir -Filter '*.json' -File)){
 $data=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 foreach($entry in $data.tweaks){
  foreach($plan in @(Get-TGFRegistryPlan $entry.applyCommand)){
   $key=($plan.Path+'\'+$plan.Name).ToLowerInvariant()
   if(-not $targets.ContainsKey($key)){$targets[$key]=[Collections.Generic.List[string]]::new()}
   $targets[$key].Add([string]$entry.id)
  }
 }
}
foreach($entry in $catalog.tweaks){
 if(-not $expected.ContainsKey($entry.id) -or $ids.ContainsKey($entry.id)){throw "Unknown or duplicate ID $($entry.id)"}
 $ids[$entry.id]=$true
 $plan=@(Get-TGFRegistryPlan $entry.applyCommand)
 if($plan.Count -ne 1 -or $plan[0].Name -cne $expected[$entry.id][0] -or $plan[0].Value -ne $expected[$entry.id][1] -or
    -not $plan[0].Path.EndsWith($expected[$entry.id][2],[StringComparison]::OrdinalIgnoreCase) -or
    $plan[0].Kind -ne 'DWord' -or -not $plan[0].Path.StartsWith('HKLM:\')){throw "Wrong registry plan $($entry.id)"}
 $key=($plan[0].Path+'\'+$plan[0].Name).ToLowerInvariant()
 if($targets[$key].Count -ne 1){throw "Duplicate catalog target $($entry.id)"}
 if($entry.undoCommand -notmatch [regex]::Escape($entry.id) -or
    $entry.undoCommand -notmatch 'Invoke-TGFRegistryChange' -or $entry.undoCommand -notmatch 'Get-TGFRegistryPlan' -or $entry.undoCommand -notmatch '-Undo'){
    throw "Snapshot undo missing $($entry.id)"
 }
 if($entry.minBuild -lt 17763 -or $entry.scope -notcontains 'W11' -or $entry.scope -notcontains 'W10' -or
    $entry.beginnerSafe -ne $false -or -not $entry.descriptionDE -or $entry.notesDE -notmatch 'Maschinenweite Richtlinie' -or
    $entry.source -notmatch '^https://(support[.]brave[.]app|learn[.]microsoft[.]com)/'){throw "Missing applicability or source $($entry.id)"}
 foreach($command in @($entry.applyCommand,$entry.undoCommand,$entry.probeCommand)){
  $errors=$null
  $null=[Management.Automation.Language.Parser]::ParseInput($command,[ref]$null,[ref]$errors)
  if($errors.Count){throw "Invalid command $($entry.id)"}
 }
}
'PASS nine documented distinct machine policies, static registry plans, snapshot undo and no duplicate targets'
