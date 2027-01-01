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
$direct=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Test-TGFDirectSingleRow'},$true)
if(-not $direct){throw 'Direct safety gate missing'}
. ([scriptblock]::Create($direct.Extent.Text))
$safe=[pscustomobject]@{Id='TGF-ONE-001';Kind='Registry';Risk='Safe';CanApply=$true;CanUndo=$false;Tweak=[pscustomobject]@{BeginnerSafe=$true;Quality=[pscustomobject]@{Blocked=$false}}}
if(-not (Test-TGFDirectSingleRow $safe)){throw 'Safe reversible row refused'}
foreach($field in 'Blocked','Risk','Kind','BeginnerSafe'){
 $bad=[pscustomobject]@{Id=$safe.Id;Kind='Registry';Risk='Safe';CanApply=$true;CanUndo=$false;Tweak=[pscustomobject]@{BeginnerSafe=$true;Quality=[pscustomobject]@{Blocked=$false}}}
 switch($field){'Blocked'{$bad.Tweak.Quality.Blocked=$true} 'Risk'{$bad.Risk='Fast'} 'Kind'{$bad.Kind='Service'} 'BeginnerSafe'{$bad.Tweak.BeginnerSafe=$false}}
 if(Test-TGFDirectSingleRow $bad){throw "Unsafe direct row accepted: $field"}
}
$handler=$ast.Find({param($n) $n -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $n.Member.Value -eq 'AddHandler' -and $n.Extent.Text -match 'DirectAction'},$true)
if(-not $handler){throw 'Direct routed handler missing'}
$block=$handler.Find({param($n) $n -is [Management.Automation.Language.ScriptBlockExpressionAst]},$true)
if(-not $block){throw 'Direct event body missing'}
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
$grid=[Windows.Controls.DataGrid]::new();$box=[Windows.Controls.CheckBox]::new();$box.Tag='DirectAction';$box.DataContext=$safe;$box.IsChecked=$true
$mode=[Windows.Controls.CheckBox]::new();$mode.IsChecked=$true
$view=@{Entries=$grid;DirectMode=$mode;Profiles=[pscustomobject]@{IsEnabled=$true};Search=[pscustomobject]@{IsEnabled=$true};Toggle=[pscustomobject]@{IsEnabled=$true};ChooseProfile=[pscustomobject]@{IsEnabled=$true};Clear=[pscustomobject]@{IsEnabled=$true}}
$state=@{Worker=$null;Child=$null;DirectPending=$false;Pick=[ordered]@{'TGF-OTHER-001'=@{}};Undo=$true};$script:directRoute=$null
$startReview={param($selection,$undo,$single) $script:directRoute=@($selection,$undo,$single);$state.Child=[pscustomobject]@{}}
$eventArgs=[pscustomobject]@{OriginalSource=$box;Handled=$false}
& $block.ScriptBlock.GetScriptBlock() $grid $eventArgs
if(-not $eventArgs.Handled -or $box.IsChecked -or -not $state.DirectPending -or $script:directRoute[0][0] -cne 'TGF-ONE-001' -or $state.Pick.Count -ne 1){throw 'Direct switch did not restore display and route one action'}
$script:directRoute=$null;& $block.ScriptBlock.GetScriptBlock() $grid $eventArgs
if($null -ne $script:directRoute){throw 'Concurrent direct action accepted'}
$state.Child=$null;$mode.IsChecked=$false;$eventArgs.Handled=$false;$script:directRoute=$null
& $block.ScriptBlock.GetScriptBlock() $grid $eventArgs
if($null -ne $script:directRoute){throw 'Direct action ran while mode was disabled'}
$mode.IsChecked=$true;$safe.CanApply=$false;$safe.CanUndo=$true;$box.IsChecked=$false
& $block.ScriptBlock.GetScriptBlock() $grid $eventArgs
if($script:directRoute[1] -ne $true -or -not $box.IsChecked -or $state.Pick.Count -ne 1){throw 'Direct undo did not route correctly or preserve batch'}
if($source -notmatch 'if\(\$state.DirectPending\).*\$state.PreserveDirect=\$true;Start-TGFScan' -or $source -notmatch 'if\(\$state.PreserveDirect\).*\$state.Pick.Keys'){throw 'Direct completion does not rescan and reconcile batch selection'}
if(-not $xml.SelectNodes('//*[@*[local-name()="Name"]="DirectMode"]').Count -or $xml.OuterXml -notmatch 'DirectAction'){throw 'Direct mode controls missing'}
'PASS isolated single apply/undo routing, preserved selection, invalid ID and XAML'
