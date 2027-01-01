#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakEngine.ps1') -ReadOnly
. (Join-Path $PSScriptRoot '..\src\core\SetupPlan.ps1')
$items=@(Get-TGFTweakCatalog|Where-Object Id -like 'TGF-502-*')
if($items.Count -ne 34){throw 'Wrong policy count.'}
$known=@{}
foreach($item in $items){
 $plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
 if($plan.Count -ne 1 -or $plan[0].Kind -ine 'DWord' -or $plan[0].Value -notin 0,1,2 -or $item.BeginnerSafe -or $item.Quality.Blocked -or !(Test-TGFSetupTweak $item)){throw "Invalid target $($item.Id)"}
 $p=$plan[0];$key=$p.Path+'\'+$p.Name
 if($known[$key] -or $p.Name -in 'CopilotCDPPageContext','HistorySearchSettings','AutofillPredictionSettings','FindAndFillWithGeminiSettings'){throw "Old or duplicate policy $key"}
 $known[$key]=$true
 if($item.Id -like 'TGF-502-EDGE-*'){
  if($p.Path -ine 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -or $item.SourceUrl -notlike "https://learn.microsoft.com/en-us/deployedge/*/$($p.Name)"){throw $item.Id}
 }else{
  if($p.Path -ine 'HKLM:\SOFTWARE\Policies\Google\Chrome' -or $item.SourceUrl -cne "https://chromeenterprise.google/policies/?policy=$($p.Name)"){throw $item.Id}
 }
}
function Read-TGFRegistryValue {param($Target) @{Path=$Target.Path;Name=$Target.Name;Kind='DWord';Value=77;Exists=$true}}
function Write-TGFRegistryValue {throw 'Existing policy overwritten'}
function Get-TGFRecoveryIds {return @()}
$rows=@(Get-TGFPlanRows -Catalog $items -TargetOwners @{} -ActiveIds @() -Compatibility @{Success=$true} -Language 'en')
if(!$rows.Count -or @($rows|Where-Object {$_.State -ne 'Conflict'}).Count){throw "Existing policy was not marked as conflict: $($rows[0]|ConvertTo-Json -Compress)"}
'PASS 34 scoped browser controls, approved paths and local policy conflict reporting'
