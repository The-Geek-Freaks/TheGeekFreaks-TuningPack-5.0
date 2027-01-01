#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\TweakEngine.ps1') -ReadOnly
foreach($m in 'SetupPlan','WinUtilActions','WinUtilImport','ActionWorkflow'){. (Join-Path $root "core\$m.ps1")}
$catalog=@(Get-TGFTweakCatalog)
$actions=@(Get-TGFParityCatalog)
$map=Get-Content (Join-Path $root 'config\winutil-import.json') -Raw -Encoding UTF8|ConvertFrom-Json
$setup=0;$review=0
foreach($entry in $map.entries){
 $inputJson=ConvertTo-Json -InputObject @([string]$entry.key) -Compress
 $flow=ConvertFrom-TGFActionWorkflow $inputJson $actions $catalog
 if($entry.status -ceq 'Vollständig'){
  if(!$flow.setup -or $flow.actions.Count){throw ('Setup mapping missing '+$entry.key)}
  $setup++
 }else{
  if($flow.actions.Count -ne 1 -or $flow.actions[0].key -cne $entry.key -or $flow.setup){throw ('Local action lost '+$entry.key)}
  $review++
 }
}
if($setup -ne 16 -or $review -ne 120){throw 'Wrong workflow coverage'}
foreach($p in 'Standard','Advanced','Minimal','AppxDefault'){
 $source=@(Get-TGFWinUtilPreset $p)
 $json=ConvertTo-Json -InputObject $source -Compress
 $flow=ConvertFrom-TGFActionWorkflow $json $actions $catalog
 $round=ConvertFrom-TGFActionWorkflow (ConvertTo-TGFActionWorkflow $flow $actions) $actions $catalog
 $expected=@($map.entries|Where-Object {$_.key -cin $source -and $_.status -cne 'Vollständig'})
 if($round.actions.Count -ne $expected.Count -or (Compare-Object @($round.actions.key) @($expected.key) -CaseSensitive)){throw "Lost choice $p"}
 if($round.actions.Count -lt $source.Count -and !$round.setup){throw "Missing setup $p"}
 "PASS $p · $($round.actions.Count) individual actions, setup=$([bool]$round.setup)"
}
$apps=Get-TGFImportedAppMap
$allApps=ConvertFrom-TGFActionWorkflow (ConvertTo-Json -InputObject @($apps.Keys) -Compress) $actions $catalog
$expectedApps=@($apps.Values|ForEach-Object Id|Sort-Object -Unique)
if($apps.Count -ne 241 -or $allApps.actions.Count -or !$allApps.setup -or (Compare-Object @($allApps.setup.packages) $expectedApps -CaseSensitive)){throw 'Package lost during transfer'}
$allKeys=ConvertFrom-TGFActionWorkflow (ConvertTo-Json -InputObject @($actions.Key) -Compress) $actions $catalog
if($allKeys.actions.Count -ne 120 -or (Compare-Object @($allKeys.actions.key) @($actions.Key) -CaseSensitive)){throw 'Action list incomplete'}
'PASS 241 imported package keys and a 120-action workflow'
$choice=$actions|Where-Object Key -CEQ 'WPFToggleNumLock'
$valid=[pscustomobject]@{format='tgf-windows-workflow-v1';name='New';setup=$null;actions=@([pscustomobject]@{key=$choice.Key;option=$choice.Options[1]})}
$raw=ConvertTo-TGFActionWorkflow $valid $actions
if((ConvertFrom-TGFActionWorkflow $raw $actions).actions[0].option -cne $choice.Options[1]){throw 'Option lost'}
foreach($bad in @($raw.Replace($choice.Options[1],'untrusted.exe'),$raw.Replace('"setup":','"confirm":true,"setup":'),$raw.Replace('"setup":','"setup":null,"setup":'),'["WPFUnknown"]')){
 $denied=$false;try{$null=ConvertFrom-TGFActionWorkflow $bad $actions $catalog}catch{$denied=$true}
 if(!$denied){throw ('Invalid data accepted '+$bad)}
}
foreach($preset in 'LocalAI','FileWork','QuietDesktop'){
 $doc=New-TGFLocalWorkflow $preset
 $round=ConvertFrom-TGFActionWorkflow (ConvertTo-TGFActionWorkflow $doc $actions) $actions
 if($round.actions.Count -ne $doc.actions.Count -or ($round.actions.option -join ',') -cne ($doc.actions.option -join ',')){throw "Lost preset steps $preset"}
 if($preset -ceq 'LocalAI'){
  if($round.actions.Count -ne 6 -or @($round.actions.option|Sort-Object -Unique).Count -ne 6){throw 'Missing individual AI controls'}
  foreach($badOption in 'notepad','coreai-off','copilot-allusers',''){
   $round.actions[1].option=$badOption
   $rejected=$false
   try{$null=ConvertTo-TGFActionWorkflow $round $actions}catch{$rejected=$true}
   if(!$rejected){throw 'Unrelated or duplicate AI controls accepted'}
  }
 }
}
. (Join-Path $root 'gui\ActionWorkflowView.ps1')
if(!(Show-TGFActionWorkflow -SelfTest).Success){throw 'WPF failed'}
'PASS 136 single imports, native profiles, options, rejects and offline WPF'
