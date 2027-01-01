#Requires -Version 5.1
# Test view gates and markup with in-memory fixtures, no setup execution.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
$path=Join-Path $root 'gui\SetupPlanView.ps1'
. $path
$hash='a'*64
$good=[pscustomobject]@{Success=$true;Hash=$hash;Message='OK';Rows=@()}
if(-not (Test-TGFSetupPlanViewPreview $good $false)){throw 'Valid preview refused'}
if(Test-TGFSetupPlanViewPreview $good $true){throw 'Cancelled preview accepted'}
foreach($r in @(
 [pscustomobject]@{Success=$false;Hash=$hash;Message='Error';Rows=@()},
 [pscustomobject]@{Success=$true;Hash='abc';Message='OK';Rows=@()},
 [pscustomobject]@{Success=$true;Hash=$hash;Message='OK';Rows=$null},
 [pscustomobject]@{Success='true';Hash=$hash;Message='OK';Rows=@()},
 [pscustomobject]@{Success=$true;Hash=$hash;Message=$null;Rows=@()}
)){
 if(Test-TGFSetupPlanViewPreview $r $false){throw 'Invalid preview accepted'}
}
if(-not (Show-TGFSetupPlan -SelfTest).Success){throw 'WPF failed'}
$source=[IO.File]::ReadAllText((Resolve-Path $path))
if($source -notmatch 'ExpectedHash \$hash' -or $source -notmatch 'Invoke-TGFSetupPlan -Path \$path -Sync \$sync' -or
   $source -notmatch 'Show-TGFConfigurator -Owner \$w -ReturnPlan' -or $source -match 'config-builder[.]html|Start-Process' -or $source -notmatch 'Daten löschen' -or
   $source -notmatch 'Nach Schritt abbrechen' -or $source -notmatch '-ReadOnly:\$\(!\$apply\)' -or
   $source -notmatch 'MessageBox' -or $source -notmatch '\$file.Length -gt 1MB'){throw 'Missing UI protection or workflow'}
'PASS preview gate, cancellation, hash binding, fixed configurator and WPF'
