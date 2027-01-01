# Isolated regression test. Run with powershell.exe -File tests\Probe.Smart.Tests.ps1
$path = Join-Path (Split-Path $PSScriptRoot -Parent) 'src\core\SystemProbe.ps1'
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw $errors[0] }
$fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-TGFSmartOptimization' }, $true)
. ([scriptblock]::Create($fn.Extent.Text))
function Invoke-FullSystemProbe { @{} }
function Get-SmartTweakProfile { @{ Tweaks = @('good', 'bad', 'missing', 'unsafe','skip','risky'); Skip=@('skip') } }
function Get-TGFTweakCatalog {
    foreach ($id in @('good', 'bad', 'unsafe','skip','risky')) {
        $item = [pscustomobject]@{ Id = $id; Risk=$(if($id -eq 'risky'){'Experimental'}else{'Safe'}); Quality=@{Blocked=$false} }
        $item | Add-Member ScriptMethod IsApplicable { $true }
        $item
    }
}
function Get-TGFSystemCompatibility { @{ Success = $true } }
function Test-TGFTweakCompatibility { param($TweakId, $CompatibilityResult) @{ Safe = ($TweakId -ne 'unsafe') } }
function Invoke-TGFApply { param($Tweak, $DryRun) @{ Success = ($Tweak.Id -eq 'good'); Error = 'mock failure' } }
$result = Invoke-TGFSmartOptimization -ApprovedIds @('good','bad')
if ($result.Success -or $result.AppliedTweaks.Count -ne 1 -or $result.Errors.Count -ne 2 -or $result.SkippedTweaks.Count -ne 3) {
    throw 'Smart optimization did not report applied, failed, missing and incompatible tweaks correctly'
}
Write-Output 'PASS smart optimization outcomes'
$stale=Invoke-TGFSmartOptimization -ApprovedIds @('good')
if($stale.Success -or $stale.AppliedTweaks.Count -or ($stale.Errors -join ' ') -notmatch 'approved plan'){throw 'Changed approval was not blocked'}
$profileFn=$ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-SmartTweakProfile'},$true)
. ([scriptblock]::Create($profileFn.Extent.Text))
function Get-TGFProfileDefinition {param($Name) switch($Name){'SanfterBoost'{@{id='base';tweaks=@('base')}} 'EasyClips'{@{tweaks=@('creative')}} 'EasyLaptop'{@{tweaks=@('laptop')}} 'EasyFiles'{@{tweaks=@('files')}} default{throw 'Unexpected profile'}}}
$probe=@{FormFactor=@{HasBattery=$true};Software=@{IsGamer=$true;IsCreative=$true;IsStreamer=$true;IsDeveloper=$true};Network=@{Adapters=@(@{Name='10G';Speed='10 Gbps';Physical=$true;Type='Ethernet';InterfaceIndex=7;InterfaceGuid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'})}}
$p=Get-SmartTweakProfile $probe
if('creative' -notin $p.Tweaks -or 'laptop' -notin $p.Tweaks -or 'files' -notin $p.Tweaks -or 'TGF-FPS-001' -notin $p.Tweaks -or ($p.Reasons -join ' ') -notmatch 'network' -or 'TGF-FPS-005' -notin $p.Skip -or $p.NetworkAdvice.Count -ne 1 -or $p.NetworkAdvice[0].InterfaceIndex -ne 7){throw 'Hardware and software selection failed'}
$probe.Network.Adapters[0].Physical=$false
if(@((Get-SmartTweakProfile $probe).NetworkAdvice).Count){throw 'Virtual adapter received 10G recommendation'}
'PASS fixture-based profile selection'
$wizardPath=Join-Path (Split-Path $PSScriptRoot -Parent) 'src\core\SetupWizard.ps1'
$tokens=$null;$errors=$null;$wizardAst=[Management.Automation.Language.Parser]::ParseFile($wizardPath,[ref]$tokens,[ref]$errors)
if($errors.Count){throw $errors[0]}
$helper=$wizardAst.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-TGFSmartWizardPlan'},$true)
. ([scriptblock]::Create($helper.Extent.Text))
$script:mockPlan=@();$script:applyCalls=0;$script:asked=0
function Invoke-TGFSmartOptimization {param([switch]$DryRun,[string[]]$ApprovedIds,[scriptblock]$ProgressCallback)
 if($DryRun){return @{Success=($script:mockPlan.Count -gt 0);Plan=$script:mockPlan;Profile=@{Reasons=@('fixture')};Errors=@()}}
 $script:applyCalls++;return @{Success=$true;Plan=$ApprovedIds}
}
$ask={param($prompt) $script:asked++;return 'n'}
$r=Invoke-TGFSmartWizardPlan -Ask $ask
if($script:asked -or $script:applyCalls -or $r.Success){throw 'Empty plan requested confirmation or applied'}
$script:mockPlan=@('id-a','id-b');$r=Invoke-TGFSmartWizardPlan -Ask $ask
if(!$r.Cancelled -or $script:applyCalls -or $script:asked -ne 1){throw 'Rejected plan applied'}
$r=Invoke-TGFSmartWizardPlan -Ask {param($prompt) 'yes'}
if(!$r.Success -or $script:applyCalls -ne 1 -or ($r.Plan -join ',') -cne 'id-a,id-b'){throw 'Approved IDs were not forwarded exactly'}
$clips=Get-Content (Join-Path (Split-Path $PSScriptRoot -Parent) 'src\profiles\EasyClips.json') -Raw -Encoding UTF8|ConvertFrom-Json
if('TGF-GAM-002' -notin $clips.tweaks -or 'TGF-FPS-002' -in $clips.tweaks){throw 'Creator selection changes recording'}
'PASS empty, declined and approved CLI plans'
