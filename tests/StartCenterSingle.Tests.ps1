#Requires -Version 5.1
# Offline handler test: launcher and timer are in-memory mocks.
$ErrorActionPreference='Stop'
$path=Join-Path $PSScriptRoot '..\src\gui\StartCenter.ps1'
$source=Get-Content -LiteralPath $path -Raw -Encoding UTF8
$ast=[Management.Automation.Language.Parser]::ParseInput($source,[ref]$null,[ref]$null)
$routing=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-TGFEntryReviewId'},$true)
. ([scriptblock]::Create($routing.Extent.Text))
foreach($id in 'TGF-LAT-026','TGF-DRV-014','TGF-PWE-012','TGF-PWE-013'){
 if((Get-TGFEntryReviewId @{Id=$id}) -cne 'TGF-GPU-010-GPU-GRAPHICS'){throw "GPU alternative lost $id"}
}
if((Get-TGFEntryReviewId @{Id='TGF-OTHER-001'}) -or (Get-TGFEntryReviewId @{Id='TGF-OTHER-001 -x';Tweak=@{Quality=@{Blocked=$true}}})){throw 'Invalid review route'}
if((Get-TGFEntryReviewId @{Id='TGF-DX-003';Tweak=@{Quality=@{Blocked=$true}}}) -cne 'TGF-DX-003'){throw 'Blocked route changed'}
$assignment=$ast.Find({param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$startReview'},$true)
if(!$assignment){throw 'Shared review handler missing'}
$state=@{Pick=[ordered]@{'TGF-OTHER-001'=@{}};Undo=$true;Child=$null}
$view=@{Review=[pscustomobject]@{IsEnabled=$true};SingleApply=[pscustomobject]@{IsEnabled=$true};SingleUndo=[pscustomobject]@{IsEnabled=$true};Reload=[pscustomobject]@{IsEnabled=$true};Foot=[pscustomobject]@{Text=''}}
$childTimer=[pscustomobject]@{};$childTimer|Add-Member ScriptMethod Start {}
$launcher='C:\fixture\TGF5.exe';$inEnglish=$false;$script:argsSeen=$null
function Start-Process {param($FilePath,$ArgumentList,$WindowStyle,[switch]$PassThru,$ErrorAction) $script:argsSeen=$ArgumentList;[pscustomobject]@{HasExited=$false}}
. ([scriptblock]::Create($assignment.Extent.Text))
& $startReview @('TGF-ONE-001') $false $true
if($script:argsSeen -cne '-Selection TGF-ONE-001' -or $state.Pick.Count -ne 1 -or !$state.Pick.Contains('TGF-OTHER-001') -or !$state.Undo -or !$state.SingleReview){throw 'Single apply changed multi-selection or wrong route'}
$state.Child=$null;& $startReview @('TGF-ONE-001') $true $true
if($script:argsSeen -cne '-UndoSelection TGF-ONE-001' -or $state.Pick.Count -ne 1){throw 'Single undo route mismatch'}
$state.Child=$null;& $startReview @('TGF-ONE-001','TGF-TWO-002') $false $false
if($script:argsSeen -cne '-Selection TGF-ONE-001,TGF-TWO-002'){throw 'Multi selection route mismatch'}
$state.Child=$null;$script:argsSeen=$null;& $startReview @('TGF-X;bad') $false $true
if($script:argsSeen){throw 'Invalid identifier accepted'}
[xml]$xml=Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\src\gui\StartCenter.xaml') -Raw -Encoding UTF8
if(!$xml.SelectNodes('//*[@*[local-name()="Name"]="SingleApply"]').Count -or !$xml.SelectNodes('//*[@*[local-name()="Name"]="SingleUndo"]').Count){throw 'Single buttons missing'}
'PASS isolated single apply/undo routing, preserved selection, invalid ID and XAML'
