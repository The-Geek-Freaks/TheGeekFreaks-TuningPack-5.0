#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\NicTeamRecovery.ps1')
$linkLocal=[pscustomobject]@{PrefixOrigin='WellKnown';AddressFamily='IPv4';IPAddress='169.254.12.22'}
if(!(Test-TGFNicTeamAutomaticIP $linkLocal)){throw 'Automatic link-local IP not identified'}
$linkLocal.PrefixOrigin='Manual'
if(Test-TGFNicTeamAutomaticIP $linkLocal){throw 'Manual link-local IP accepted'}
$route=[pscustomobject]@{NextHop='::';Protocol='Local';DestinationPrefix='fe80::abcd/128'}
if(!(Test-TGFNicTeamAutomaticRoute $route)){throw 'Valid IPv6 local route missing'}
$route.NextHop='fe80::1'
if(Test-TGFNicTeamAutomaticRoute $route){throw 'Route with gateway accepted'}
$script:foreign=$false;$script:replace=$false
function Get-NetAdapter {param($Name,$ErrorAction) [pscustomobject]@{Name=$Name;InterfaceGuid=$(if($script:replace){'aaaaaaaa-bbbb-cccc-dddd-ffffffffffff'}else{'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'})}}
function Get-NetAdapterBinding {param($Name,[switch]$IncludeHidden,[switch]$AllBindings,$ErrorAction) [pscustomobject]@{ComponentID='ms_tcpip';Enabled=$true};if($script:foreign){[pscustomobject]@{ComponentID='other';Enabled=$true}}}
$members=@([pscustomobject]@{Name='A';Guid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'})
$a=@(Get-TGFNicTeamMemberState $members);if($a.Count -ne 1 -or $a[0].Bindings.Count -ne 1){throw 'member state'}
$hash=Get-TGFNicTeamHash $a;$script:foreign=$true;$b=@(Get-TGFNicTeamMemberState $members);if((Get-TGFNicTeamHash $b) -ceq $hash){throw 'binding drift missed'}
$script:replace=$true;$failed=$false;try{$null=Get-TGFNicTeamMemberState $members}catch{$failed=$true};if(!$failed){throw 'member replacement accepted'}
'PASS mocked member identity and binding drift'

. (Join-Path $PSScriptRoot '..\src\gui\NicTeamWizard.ps1')
foreach($language in 'de','en') {if(-not (Show-TGFNicTeamLifecycleWindow -SelfTest -Language $language).Success){throw 'Team UI initial state'}}
'PASS mocked team UI DE/EN'
