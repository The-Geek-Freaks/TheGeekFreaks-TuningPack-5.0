#Requires -Version 5.1
# A workflow contains local keys and choices only. Never accept a command,
# executable path, URL, preview token or completion state from a saved workflow.
# TGF selections contain no code, approvals or completed steps.
function New-TGFLocalWorkflow {
 [CmdletBinding()]param([ValidateSet('LocalAI','FileWork','QuietDesktop')][string]$Preset,[switch]$English)
 $list=switch($Preset){
  'LocalAI' {
   $name=if($English){'Limit AI features'}else{'KI einschränken'}
   foreach($choice in 'notepad','paint-cocreator','paint-fill','paint-image','edge-local-ai','fabric'){
    [pscustomobject]@{key='WPFTweaksWindowsAI';option=$choice}
   }
  }
  'FileWork' {
   $name=if($English){'Files and windows'}else{'Dateien und Fenster'}
   foreach($key in 'WPFToggleShowExt','WPFToggleHiddenFiles','WPFToggleWindowSnapping'){
    [pscustomobject]@{key=$key;option='Ein'}
   }
  }
  'QuietDesktop' {
   $name=if($English){'Quiet desktop'}else{'Ruhiger Desktop'}
   foreach($key in 'WPFToggleTaskbarSearch','WPFToggleTaskView','WPFToggleStartMenuRecommendations','WPFToggleBingSearch'){
    [pscustomobject]@{key=$key;option='Aus'}
   }
  }
 }
 [pscustomobject][ordered]@{format='tgf-windows-workflow-v1';name=$name;setup=$null;actions=@($list)}
}
function ConvertFrom-TGFActionWorkflow {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Text,[array]$Actions,[array]$Catalog)
 if($Text.Length -gt 1MB -or [string]::IsNullOrWhiteSpace($Text)){throw 'Invalid workflow length.'}
 if(!('TGF.TerminalJson' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'TerminalJson.cs') -ErrorAction Stop}
 if($Text.TrimStart().StartsWith('{')){$null=[TGF.TerminalJson]::new($Text)}
 $d=ConvertFrom-Json -InputObject $Text -ErrorAction Stop
 if(!$Actions){$Actions=@(Get-TGFParityCatalog)}
 $options=@{};foreach($action in $Actions){$options[$action.Key]=$action}
 $items=[Collections.Generic.List[object]]::new()
 $setup=$null;$name='Windows'
 if($d -is [pscustomobject] -and $d.format -ceq 'tgf-windows-workflow-v1'){
  if(@($d.PSObject.Properties).Count -ne 4 -or @($d.PSObject.Properties.Name|Where-Object {$_ -cnotin 'format','name','setup','actions'}).Count -or
      $d.name -isnot [string] -or $d.name.Length -gt 120 -or [string]::IsNullOrWhiteSpace($d.name) -or $d.name -match '[\p{Cc}\p{Cf}]' -or
      $d.actions -isnot [array] -or $d.actions.Count -gt ($options.Count+5)){throw 'Invalid TGF workflow.'}
  $name=$d.name
  if($null -ne $d.setup){$setup=ConvertFrom-TGFSetupDocument ($d.setup|ConvertTo-Json -Depth 6 -Compress)}
  foreach($step in $d.actions){
   if($step -isnot [pscustomobject] -or @($step.PSObject.Properties).Count -ne 2 -or
      @($step.PSObject.Properties.Name|Where-Object {$_ -cnotin 'key','option'}).Count -or
      $step.key -isnot [string] -or $step.option -isnot [string]){throw 'Invalid workflow step.'}
   $items.Add($step)
  }
 }elseif($d -is [pscustomobject] -and $d.format -ceq 'tgf-setup-v1'){
  $setup=ConvertFrom-TGFSetupDocument $Text
  $name=$setup.name
 }else{
  if(!$Catalog){$Catalog=@(Get-TGFTweakCatalog)}
  $converted=ConvertFrom-TGFWinUtilPlan -Json $Text -Catalog $Catalog
  $plan=$converted.Plan
  if($plan.packages.Count+$plan.tweaks.Count+$plan.features.Count+$plan.removeApps.Count -gt 0 -or $plan.updates){
   $plan.name='Windows'
   $setup=ConvertFrom-TGFSetupDocument ($plan|ConvertTo-Json -Compress -Depth 6)
  }
  $unknown=@()
  foreach($row in $converted.Rows){
   if($options.ContainsKey($row.Id)){
    $items.Add([pscustomobject]@{key=$row.Id;option=''})
   }elseif($row.Status -cne 'Vollständig'){$unknown+=$row.Id}
  }
  if($unknown.Count){throw ('Unknown or conflicting entries · '+($unknown -join ', '))}
 }
 if(!$items.Count -and !$setup){throw 'Empty workflow.'}
 $seen=@{}
 $ai=@($items|Where-Object key -ceq 'WPFTweaksWindowsAI')
 foreach($step in $items){
  $scope=$step.key
  if($scope -ceq 'WPFTweaksWindowsAI' -and $ai.Count -gt 1){
   if($step.option -cnotin 'notepad','paint-cocreator','paint-fill','paint-image','edge-local-ai','fabric'){throw 'Only independent AI controls can share an action.'}
   $scope+='/'+$step.option
  }
  if(!$options.ContainsKey($step.key) -or $step.key -cne $options[$step.key].Key -or $seen.ContainsKey($scope) -or
    ($step.option -and $step.option -cnotin @($options[$step.key].Options))){throw 'Unknown, duplicate or invalid action.'}
  $seen[$scope]=$true
 }
 return [pscustomobject][ordered]@{format='tgf-windows-workflow-v1';name=$name;setup=$setup;actions=@($items.ToArray())}
}
function Read-TGFActionWorkflow {
 param([Parameter(Mandatory)][string]$Path,[array]$Actions,[array]$Catalog)
 if($Path -cnotmatch '\A[A-Za-z]:\\[^:]+\.json\z'){throw 'Choose a local JSON file.'}
 $f=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid workflow file.'}
 $text=[Text.UTF8Encoding]::new($false,$true).GetString([IO.File]::ReadAllBytes($f.FullName)).TrimStart([char]0xfeff)
 ConvertFrom-TGFActionWorkflow -Text $text -Actions $Actions -Catalog $Catalog
}
function ConvertTo-TGFActionWorkflow {
 param([Parameter(Mandatory)]$Workflow,[array]$Actions)
 $json=ConvertTo-Json -InputObject $Workflow -Depth 8
 $null=ConvertFrom-TGFActionWorkflow -Text $json -Actions $Actions
 return $json
}
function Write-TGFWorkflowFile {
 param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][string]$Json)
 if($Path -cnotmatch '\A[A-Za-z]:\\[^:]+\.json\z'){throw 'Choose a local JSON file.'}
 $folder=Get-Item -LiteralPath (Split-Path -Parent $Path) -Force -ErrorAction Stop
 while($folder){if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked destination.'};$folder=$folder.Parent}
 $bytes=[Text.UTF8Encoding]::new($false).GetBytes($Json)
 if($bytes.Length -gt 1MB){throw 'Workflow is too large.'}
 $f=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
}
function Get-TGFWorkflowRows {
 param($Workflow,[array]$Actions)
 if(!$Workflow){return}
 if($Workflow.setup){
  [pscustomobject]@{Key='Setup';Step=0;Title='Setup';Option='';State='Ready'}
 }
 $names=@{};foreach($entry in $Actions){$names[$entry.Key]=$entry.Title}
 $n=0
 foreach($step in $Workflow.actions){
  $n++
  if(!$names[$step.key]){throw 'Unknown action.'}
  [pscustomobject]@{Key=$step.key;Step=$n;Title=$names[$step.key];Option=$step.option;State='Ready'}
 }
}
