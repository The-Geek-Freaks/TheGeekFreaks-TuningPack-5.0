#Requires -Version 5.1
$ErrorActionPreference='Stop';$root=Split-Path $PSScriptRoot -Parent
foreach($file in 'src\core\ChocolateyQueue.ps1','src\gui\ChocolateyQueueView.ps1'){$tok=$null;$err=$null;[void][Management.Automation.Language.Parser]::ParseFile((Join-Path $root $file),[ref]$tok,[ref]$err);if($err.Count){throw $err[0]}}
. (Join-Path $root 'src\core\ChocolateyQueue.ps1')
if(!(Test-TGFChocolateySigner 'CN="Chocolatey Software, Inc.", O="Chocolatey Software, Inc.", L=Topeka') -or !(Test-TGFChocolateySigner 'O=Chocolatey Software, Inc., C=US') -or (Test-TGFChocolateySigner 'O=Other Company, C=US')){throw 'signer parsing'}
$cat=Get-TGFChocolateyCatalog
if($cat.Count -ne 222){throw 'catalog count'}
$github=@($cat.Values|Where-Object {$_.packages -contains 'github-desktop'});if($github.Count -ne 1 -or 'git' -notin $github[0].packages){throw 'GitHub Desktop mapping'}
$git=@($cat.Values|Where-Object {$_.packages.Count -eq 1 -and $_.packages[0] -eq 'git'})[0]
$plan=@(Get-TGFChocolateyPlan -Ids @($git.winget,$github[0].winget) -Action install -Catalog $cat)
if($plan.Count -ne 2 -or @($plan|Where-Object Id -eq git).Count -ne 1){throw 'deduplication'}
$json=ConvertTo-TGFChocolateySelection -Ids @($git.winget,$github[0].winget) -Catalog $cat
$read=@(ConvertFrom-TGFChocolateySelection -Json $json -Catalog $cat);if($read.Count -ne 2){throw 'selection roundtrip'}
try{$null=ConvertFrom-TGFChocolateySelection -Json '{"format":"tgf-chocolatey-selection-v1","packages":["bad"]}' -Catalog $cat;throw 'accepted injection'}catch{if($_.Exception.Message -eq 'accepted injection'){throw}}
$script:states=@{};$script:requests=@();$script:exit=0;$script:mockOutput='';$script:fakeTimeout=0
function Invoke-TGFChocolateyProcess {param($Manager,[string[]]$Arguments,[int]$TimeoutSeconds=45)
 $script:requests+=,@($Arguments)
 if($Arguments[0] -eq 'list'){$id=$Arguments[1];$v=$script:states[$id];return @{ExitCode=0;Output=$(if($v){$id+'|'+$v}else{''});Error=''}}
 if($Arguments[0] -eq '--version'){return @{ExitCode=0;Output='2.4.0';Error=''}}
 if($script:exit -eq 0){if($Arguments[0] -eq 'uninstall'){$script:states.Remove($Arguments[1])}else{$script:states[$Arguments[1]]='1.0.0'}}
 return @{ExitCode=$script:exit;Output='';Error='fixture error'}
}
function Get-TGFChocolateyManager {return @{Path='fixture';Hash='x'}}
$manager=@{Path='fixture';Hash='x'};if((Get-TGFChocolateyVersion $manager) -ne 2){throw 'version'}
$script:requests=@()
$item=$plan|Where-Object Id -eq git|Select-Object -First 1
$r=Invoke-TGFChocolateyItem -Manager $manager -Major 2 -Item $item -Catalog $cat
if($r.Success -or $script:requests.Count){throw 'confirmation omitted'}
$r=Invoke-TGFChocolateyItem -Manager $manager -Major 2 -Item $item -Catalog $cat -Confirmed
if(!$r.Success -or !$r.Changed -or $script:states.git -ne '1.0.0'){throw 'mock install'}
$run=@($script:requests|Where-Object {$_[0] -eq 'install'})[-1]
if('--require-checksums' -notin $run -or '--source=https://community.chocolatey.org/api/v2/' -notin $run -or '--yes' -notin $run){throw ('fixed arguments missing '+($run -join ' '))}
$item.Action='upgrade';$r=Invoke-TGFChocolateyItem -Manager $manager -Major 2 -Item $item -Catalog $cat -Confirmed
if(!$r.Success -or $r.Changed){throw 'unchanged upgrade'}
$item.Action='uninstall';$r=Invoke-TGFChocolateyItem -Manager $manager -Major 2 -Item $item -Catalog $cat -Confirmed
if(!$r.Success -or $script:states.ContainsKey('git')){throw 'mock uninstall'}
$item.Id='arbitrary';$r=Invoke-TGFChocolateyItem -Manager $manager -Major 2 -Item $item -Catalog $cat -Confirmed
if($r.Success){throw 'unmapped package accepted'}
. (Join-Path $root 'src\gui\ChocolateyQueueView.ps1');$ui=Show-TGFChocolateyQueue -SelfTest;if(!$ui.Success){throw 'WPF selftest'}
'PASS fixed catalog, dual package, deduplication, selection, confirmation, mocked actions and WPF'
$oldHash=$script:TGFChocoMapHash;$script:TGFChocoMapHash=('0'*64)
try{$null=Get-TGFChocolateyCatalog;throw 'tampered map accepted'}catch{if($_.Exception.Message -eq 'tampered map accepted'){throw}}finally{$script:TGFChocoMapHash=$oldHash}
function Invoke-TGFChocolateyProcess {param($Manager,[string[]]$Arguments,[int]$TimeoutSeconds=45) return @{ExitCode=0;Output="git|1.0`nother|2.0";Error=''}}
try{$null=Get-TGFChocolateyPackageState -Manager $manager -Id git -Major 2;throw 'unexpected inventory accepted'}catch{if($_.Exception.Message -eq 'unexpected inventory accepted'){throw}}
$script:requests=@()
function Get-TGFChocolateyManager {return @{Path='fixture';Hash='changed'}}
$item.Id='git';$item.Action='install'
$r=Invoke-TGFChocolateyItem -Manager $manager -Major 2 -Item $item -Catalog $cat -Confirmed
if($r.Success){throw 'changed binary accepted'}
'PASS altered catalog, mismatched inventory and changed manager blocked'
