#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\DefenderStatus.ps1')
function Get-MpComputerStatus { param($ErrorAction) [pscustomobject]@{AMRunningMode='Passive';RealTimeProtectionEnabled=$false;AntivirusSignatureVersion='1.2.3'} }
function Get-CimInstance { param($Namespace,$ClassName,$ErrorAction) [pscustomobject]@{displayName='Example AV';productState=123} }
$r=Get-TGFDefenderStatus
if($r.Defender.AMRunningMode -ne 'Passive' -or $r.Defender.RealTimeProtectionEnabled -ne $false -or $r.Providers[0].Name -ne 'Example AV' -or $r.Providers[0].ProductState -ne 123){throw 'status mapping'}
function Get-MpComputerStatus { param($ErrorAction) throw 'not available' }
function Get-CimInstance { param($Namespace,$ClassName,$ErrorAction) throw 'provider unavailable' }
$r=Get-TGFDefenderStatus
if($null -ne $r.Defender -or !$r.DefenderError -or !$r.ProvidersError){throw 'unavailable must remain unknown'}
$script:n=0
function Get-TGFDefenderProcessReading { $script:n++; if($script:n -eq 1){[pscustomobject]@{Name='MsMpEng';Id=1;StartTicks=1;CpuSeconds=2;WorkingSet=1MB}}else{[pscustomobject]@{Name='MsMpEng';Id=1;StartTicks=1;CpuSeconds=2;WorkingSet=2MB};[pscustomobject]@{Name='NisSrv';Id=2;StartTicks=1;CpuSeconds=1;WorkingSet=1MB}} }
function Start-Sleep {param($Seconds) [Threading.Thread]::Sleep(10)}
$r=Get-TGFDefenderProcessSample -Seconds 1
if($r.Processes.Count -ne 1 -or $r.Processes[0].CpuPercent -ne 0 -or $r.Processes[0].WorkingSetMiB -ne 2){throw 'process matching or sample'}
. (Join-Path $PSScriptRoot '..\src\gui\DefenderStatusView.ps1')
if(!(Show-TGFDefenderStatus -SelfTest).Success){throw 'WPF self-test'}
Add-Type -TypeDefinition 'public static class TgfLanguage { public static bool English = true; }'
$proof=Show-TGFDefenderStatus -SelfTest
if(!$proof.Success -or $proof.Language -ne 'en' -or $proof.CheckLabel -cne 'Check status'){throw 'English WPF language'}
[TgfLanguage]::English=$false
$proof=Show-TGFDefenderStatus -SelfTest
if($proof.Language -ne 'de' -or $proof.CheckLabel -cne 'Status prüfen'){throw 'German WPF language'}
$root=Split-Path $PSScriptRoot -Parent
$modules=Get-Content (Join-Path $root 'src\modules.json') -Raw -Encoding UTF8|ConvertFrom-Json
$index=-1;for($i=0;$i -lt $modules.Count;$i++){if($modules[$i].id -eq 'DefenderStatus'){$index=$i}}
if($index -lt 1 -or $modules[$index-1].id -ne 'Services' -or $modules[$index].admin -ne $false -or $modules[$index].script -ne 'DefenderStatusView'){throw 'Defender registration'}
$dict=Get-Content (Join-Path $root 'src\i18n\modules.en.json') -Raw -Encoding UTF8|ConvertFrom-Json
if(!$dict.($modules[$index].title) -or !$dict.($modules[$index].description)){throw 'Module translation missing'}
foreach($english in @($false,$true)){[TgfLanguage]::English=$english;$result=& (Join-Path $root 'src\gui\OpenModule.ps1') -Tool DefenderStatus -SelfTest;if($result -ne 'TGF_OK_DefenderStatus'){throw 'Module dispatcher self-test'}}
'PASS DefenderStatus mocked status, process sample, DE/EN WPF and module dispatcher'
