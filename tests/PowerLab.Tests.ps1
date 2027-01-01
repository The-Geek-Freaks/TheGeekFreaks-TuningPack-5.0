#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\PowerLab.ps1')
$script:original='11111111-1111-1111-1111-111111111111';$script:ac='22222222-2222-2222-2222-222222222222';$script:dc='33333333-3333-3333-3333-333333333333';$script:active=$script:original;$script:saved=$null;$script:backupExists=$false;$script:journal=@();$script:hib='full';$script:appDisabled=$false
function Test-TGFPowerLabAdmin {$true}
function Test-Path {param($LiteralPath,$PathType) if($PathType -eq 'Leaf'){return $true};return $script:backupExists}
function New-Item {param($ItemType,$Path,[switch]$Force) }
function Get-CimInstance {param($ClassName,$ErrorAction) [pscustomobject]@{Name='Mock battery'}}
function Get-TGFPowerLabPlans {@(@{Guid=$script:original},@{Guid=$script:ac},@{Guid=$script:dc})}
function Get-TGFPowerLabActiveScheme {$script:active}
function Write-TGFPowerLabSession {param($Session,[switch]$Create) $script:backupExists=$true;$script:saved=$Session.Clone();$script:journal+=('save:'+ $Session.Intended)}
function Invoke-TGFPowerLabCommand {param([string[]]$Arguments) $script:journal+=($Arguments -join ' '); if($Arguments[0] -eq '/setactive'){$script:active=$Arguments[1]};if($Arguments[0] -eq '/hibernate'){$script:hib=$Arguments[2]};if($Arguments[0] -eq '/powerthrottling'){$script:appDisabled=$Arguments[1] -eq 'disable'};return @{Success=$true;Output='OK'}}
function Remove-Item {param($LiteralPath,$ErrorAction) $script:backupExists=$false}
$session=Start-TGFPowerLabPlanSession -AcGuid $script:ac -DcGuid $script:dc
$step=Update-TGFPowerLabPlanSession -Session $session -LineStatus Online
if(-not $step.Changed -or $script:active -ne $script:ac -or ($script:journal[-3..-1] -join ',') -ne "save:$script:ac,/setactive $script:ac,save:$script:ac"){throw 'AC switch or pre-write/verified backup failed'}
$step=Update-TGFPowerLabPlanSession -Session $session -LineStatus Offline
if($script:active -ne $script:dc){throw 'DC switch failed'}
Stop-TGFPowerLabPlanSession -Session $session | Out-Null
if($script:active -ne $script:original -or $script:backupExists){throw 'Plan restore failed'}
$idleSession=Start-TGFPowerLabPlanSession $script:ac $script:dc Idle 2
if((Resolve-TGFPowerLabChoice $idleSession Unknown 119.99) -ne 'Online' -or
   (Resolve-TGFPowerLabChoice $idleSession Online 120) -ne 'Offline' -or
   (Resolve-TGFPowerLabChoice $session Unknown 1000)){throw 'Unexpected idle or power decision'}
$null=Update-TGFPowerLabPlanSession $idleSession Online
$null=Update-TGFPowerLabPlanSession $idleSession Offline
$script:active=$script:ac
try{$null=Update-TGFPowerLabPlanSession $idleSession Offline;throw 'Previous plan hijacked'}catch{if($_.Exception.Message -notlike '*extern*'){throw}}
try{$null=Stop-TGFPowerLabPlanSession $idleSession;throw 'Previous plan overwritten'}catch{if($_.Exception.Message -notlike '*extern*'){throw}}
if($script:active -ne $script:ac -or -not $script:backupExists){throw 'Lost an external plan or backup'}
$script:active=$script:dc
$null=Stop-TGFPowerLabPlanSession $idleSession
$session=Start-TGFPowerLabPlanSession -AcGuid $script:ac -DcGuid $script:dc
$script:active='44444444-4444-4444-4444-444444444444'
try {Stop-TGFPowerLabPlanSession -Session $session; throw 'External change overwritten'} catch {if($_.Exception.Message -eq 'External change overwritten'){throw}}
if(-not $script:backupExists){throw 'Recovery was discarded after conflict'}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) if($LiteralPath -like '*plan-session.json') {return ($script:saved | ConvertTo-Json)}; $script:backupJson}
$script:active=$script:original
$script:backupExists=$false
$session=Start-TGFPowerLabPlanSession -AcGuid $script:ac -DcGuid $script:dc
Update-TGFPowerLabPlanSession -Session $session -LineStatus Online | Out-Null
Stop-TGFPowerLabPlanSession | Out-Null
if($script:active -ne $script:original -or $script:backupExists){throw 'Interrupted session recovery failed'}
$script:backupExists=$false
function Get-TGFPowerLabHibernate {@{Known=$true;Enabled=1;Type=$script:hib;SizePercent=0}}
function Set-Content {param($LiteralPath,$Encoding,[Parameter(ValueFromPipeline)]$Value) process {$script:backupJson=$Value;$script:backupExists=$true}}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) if($LiteralPath -like '*plan-session.json') {return ($script:saved | ConvertTo-Json)}; $script:backupJson}
$h=Set-TGFPowerLabHibernateType -Type reduced
if(-not $h.Success -or $script:hib -ne 'reduced'){throw 'Hibernate change failed'}
Restore-TGFPowerLabHibernate | Out-Null
if($script:hib -ne 'full' -or $script:backupExists){throw 'Hibernate restore failed'}
function Get-TGFPowerLabHibernate {@{Known=$false;Type=$null}}
try {Set-TGFPowerLabHibernateType -Type reduced;throw 'Unknown state changed'} catch {if($_.Exception.Message -eq 'Unknown state changed'){throw}}
function Get-TGFPowerLabThrottleList {if($script:appDisabled){'C:\Fake\tool.exe'}else{'No exceptions'}}
$a=Set-TGFPowerLabAppExemption -Program 'C:\Fake\tool.exe'
if(-not $a.Success -or -not $script:appDisabled){throw 'App exemption failed'}
Restore-TGFPowerLabAppExemption -Program 'C:\Fake\tool.exe' | Out-Null
if($script:appDisabled -or $script:backupExists){throw 'App restore failed'}
. (Join-Path $PSScriptRoot '..\src\gui\PowerLab.ps1')
if(-not (Show-TGFPowerLab -SelfTest).Success){throw 'PowerLab WPF markup failed'}
'PASS mocked AC/DC switch, recovery, conflict handling, hibernate, app exemption and WPF'
