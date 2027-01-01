#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TweakFacts.ps1')
$json='{"format":"tgf-vm-evidence-v1","build":"26100","edition":"EnterpriseSEval","date":"2026-12-28","items":[{"id":"TGF-A","result":"restored","method":"registry-roundtrip"}]}'
$r=Import-TGFTweakEvidence -Json $json -KnownIds @('TGF-A')
if($r.Items['TGF-A'] -ne 'restored'){throw 'Nachweis nicht gelesen'}
$service=Import-TGFTweakEvidence -Json ($json.Replace('registry-roundtrip','service-roundtrip').Replace('restored','failed')) -KnownIds @('TGF-A')
$difference=Compare-TGFVMEvidence -Id 'TGF-A' -First $r -Second $service
if(-not $difference.Different -or $difference.First -ne 'restored' -or $difference.Second -ne 'failed' -or $difference.SecondMethod -ne 'service-roundtrip'){throw 'Vergleich inkorrekt'}
$missing=Compare-TGFVMEvidence -Id 'TGF-B' -First $r -Second $null
if($missing.First -ne 'missing' -or $missing.Second -ne 'missing' -or $missing.Different){throw 'Fehlenden Nachweis falsch eingeordnet'}
if((Get-TGFEvidenceFilter 'TGF-A' $r) -ne 'restored' -or (Get-TGFEvidenceFilter 'TGF-B' $r) -ne 'missing'){throw 'Nachweisfilter fehlgeschlagen'}
$modern=$json.Replace('v1','v2').Replace('"edition"','"revision":"4349","edition"').Replace('"method"','"reason":"readback","method"')
$verified=Import-TGFTweakEvidence $modern @('TGF-A')
$dated=$modern.Replace('v2','v3').Replace('"method"','"testedOn":"2027-01-01","method"')
$mixed=Import-TGFTweakEvidence $dated @('TGF-A')
if((Get-TGFProofDescription 'TGF-A' $mixed) -notlike '*2027-01-01*' -or $mixed.Date -ne '2026-12-28'){throw 'Individual test date lost'}
try{$null=Import-TGFTweakEvidence $dated.Replace('2027-01-01','2027-01-99') @('TGF-A');throw 'Invalid date accepted'}catch{if($_.Exception.Message -eq 'Invalid date accepted'){throw}}
if($verified.Label -notmatch '26100.4349' -or (Get-TGFProofDescription 'TGF-A' $verified) -notmatch 'zurückgesetzt'){throw 'Full build or status lost'}
foreach($invalid in @($modern.Replace('readback','already'),$modern.Replace('registry-roundtrip','preview'),$modern.Replace('readback','ignored'))){
 $bad=$false;try{$null=Import-TGFTweakEvidence $invalid @('TGF-A')}catch{$bad=$true};if(!$bad){throw 'Contradictory status accepted'}
}
$mix='{"format":"tgf-vm-evidence-v4","build":"26100","revision":"4349","edition":"Professional","date":"2026-12-28","items":[{"id":"TGF-A","result":"restored","method":"registry-roundtrip","reason":"readback","testedOn":"2027-01-01","testedRevision":"9711"},{"id":"TGF-B","result":"skipped","method":"preview","reason":"already"}]}'
$history=Import-TGFTweakEvidence $mix @('TGF-A','TGF-B')
if((Get-TGFProofDescription 'TGF-A' $history) -notlike '*26100.9711*2027-01-01' -or
   (Get-TGFProofDescription 'TGF-B' $history) -notlike '*26100.4349*2026-12-28'){throw 'Mixed-revision evidence lost its test build'}
foreach($wrong in @($mix.Replace('9711','97x1'),$mix.Replace(',"testedOn":"2027-01-01"',''),$mix.Replace('evidence-v4','evidence-v3'))){
 $bad=$false;try{$null=Import-TGFTweakEvidence $wrong @('TGF-A','TGF-B')}catch{$bad=$true};if(!$bad){throw 'Invalid revision evidence accepted'}
}
$src=Join-Path $PSScriptRoot '..\src'
$evidenceFile=Join-Path $src 'config\vm-evidence.json'
if(Test-Path -LiteralPath $evidenceFile){
 & {
  . (Join-Path $src 'core\TweakEngine.ps1') -ReadOnly
  . (Join-Path $src 'core\SetupPlan.ps1')
  $all=@(Get-TGFTweakCatalog)
  $proof=Import-TGFTweakEvidence -Json ([IO.File]::ReadAllText($evidenceFile)) -KnownIds $all.Id
  foreach($t in $all){
   if($proof.Items[$t.Id] -ne 'restored'){continue}
   $plan=@(Get-TGFRegistryPlan $t.ApplyCommand)
   if(!(Test-TGFSetupTweak $t) -or !$plan.Count -or @($plan|Where-Object Path -notlike 'HKCU:\*').Count){throw "Unexpected restored record $($t.Id)"}
  }
  foreach($file in Get-ChildItem (Join-Path $src 'config') -Filter 'vm-evidence-*.json' -File){
   $machine=Import-TGFTweakEvidence -Json ([IO.File]::ReadAllText($file.FullName)) -KnownIds $all.Id
   if($machine.Items.Count -ne $all.Count){throw "Incomplete coverage $($file.Name)"}
   foreach($t in $all){
    if($machine.Items[$t.Id] -ne 'restored'){continue}
    $supported=switch($machine.Methods[$t.Id]){
     'registry-roundtrip' {@(Get-TGFRegistryPlan $t.ApplyCommand).Count -gt 0}
     'registry-seeded' {(Test-TGFSetupTweak $t) -and @(Get-TGFRegistryPlan $t.ApplyCommand).Count -gt 0}
     'memory-roundtrip' {[bool](Get-TGFMemoryTargetPlan $t.Id $t.ApplyCommand)}
     'memory-seeded' {[bool](Get-TGFMemoryTargetPlan $t.Id $t.ApplyCommand)}
     'service-roundtrip' {[bool](Get-TGFServicePlan $t.ApplyCommand)}
     'task-roundtrip' {[bool](Get-TGFTaskTargetPlan $t.ApplyCommand)}
     'power-roundtrip' {[bool](Get-TGFPowerTargetPlan $t.ApplyCommand)}
     'scheme-roundtrip' {$t.ApplyCommand -eq 'Set-TGFUltimatePlan'}
     'mouse-roundtrip' {$t.ApplyCommand -eq 'Set-TGFMouseFix'}
     default {$false}
    }
    if(!$supported -or $t.Quality.Blocked){throw "Evidence mismatch $($file.Name) $($t.Id)"}
   }
  }
  $idx=New-TGFTweakTargetIndex $all
  $facts=Get-TGFTweakFacts -Catalog $all -Id 'TGF-NEW-SCROLL' -Evidence $proof -TargetIndex $idx
  if($facts.Nachweis -notmatch '26100' -or $facts.Nachweis -notmatch 'zurückgesetzt'){throw 'Bundled VM proof unavailable'}
 }
}
function Get-TGFRegistryPlan {param($Command) if($Command -eq 'shared'){@{Path='HKCU:\Test';Name='A'}}}
$index=New-TGFTweakTargetIndex @([pscustomobject]@{Id='TGF-A';ApplyCommand='shared'},[pscustomobject]@{Id='TGF-B';ApplyCommand='shared'})
if($index['hkcu:\test\a'].Count -ne 2){throw 'Konfliktindex unvollständig'}
foreach($bad in @($json.Replace('TGF-A','TGF-X'),$json.Replace('restored','success'),$json.Replace('registry-roundtrip','unknown'),$json.Replace('2026-12-28','2026-02-31'),$json.Replace('}]','},{"id":"TGF-A","result":"failed","method":"registry-roundtrip"}]'))){
 $rejected=$false;try{$null=Import-TGFTweakEvidence -Json $bad -KnownIds @('TGF-A')}catch{$rejected=$true};if(-not $rejected){throw 'Ungültiger Nachweis akzeptiert'}
}
. (Join-Path $PSScriptRoot '..\src\gui\TweakFactsView.ps1')
$rendered=Format-TGFTweakDetails ([pscustomobject]@{Id='TGF-A';Name='Demo';Nachweis='legacy'}) $verified $service
if($rendered -notmatch '26100.4349' -or $rendered -notmatch 'TGF-A' -or $rendered -notmatch 'fehlgeschlagen' -or $rendered -match 'legacy'){throw 'Formatted VM comparison failed'}
if(-not (Show-TGFTweakFacts -SelfTest).Success){throw 'WPF fehlgeschlagen'}
'PASS Nachweisvalidierung und WPF ohne Änderungen'
