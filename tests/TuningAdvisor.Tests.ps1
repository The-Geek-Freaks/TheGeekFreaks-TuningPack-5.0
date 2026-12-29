#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TuningAdvisor.ps1')
$rows=@(Get-TGFUseConflicts -TweakIds @('TGF-GAM-012','TGF-FPS-024','TGF-TMR-012') -Roles @('Streaming','Bluetooth','VM'))
if($rows.Count -ne 3){throw 'Konflikte fehlen'}
if(@(Get-TGFUseConflicts -TweakIds @('TGF-GAM-012') -Roles @('Gaming')).Count){throw 'Falscher Konflikt'}
$ids=@(ConvertFrom-TGFAdvisorPlan '{"format":"tgf-setup-v1","tweaks":["TGF-FPS-002"]}')
if($ids.Count -ne 1 -or $ids[0] -ne 'TGF-FPS-002'){throw 'Planimport fehlgeschlagen'}
$failed=$false;try{ConvertFrom-TGFAdvisorPlan '{"format":"tgf-setup-v1","tweaks":["cmd;evil"]}'}catch{$failed=$true}
if(-not $failed){throw 'Ungültige Kennung akzeptiert'}
$fixture=@{CPU='AMD Ryzen Threadripper';GPU='NVIDIA GeForce';Storage='NVMe';Network='Wireless';Notebook=$true;Hybrid=$false;RamGB=8}
$advice=@(Get-TGFAdvisorRecommendations -Roles @('Gaming','Streaming') -Hardware $fixture)
foreach($text in 'Threadripper','NVIDIA','NVMe','WLAN','Notebook','RAM','Gaming und Streaming'){if(-not @($advice|Where-Object Message -match $text).Count){throw "Hardwarehinweis fehlt: $text"}}
$hybrid=@(Get-TGFAdvisorRecommendations -Hardware @{CPU='Intel Core';GPU='Intel';Hybrid=$true})
if(-not @($hybrid|Where-Object Message -match 'Effizienzklassen').Count){throw 'Hybrid-Hinweis fehlt'}
$empty=@(Get-TGFAdvisorRecommendations -Hardware @{CPU='Unbekannt';GPU='Unbekannt'})
if(@($empty|Where-Object Message -match 'Intel|Threadripper|X3D').Count){throw 'Hardware wurde geraten'}
. (Join-Path $PSScriptRoot '..\src\gui\TuningAdvisorView.ps1')
if(-not (Show-TGFTuningAdvisor -SelfTest).Success){throw 'WPF-Selbsttest fehlgeschlagen'}
'PASS Konfliktregeln, Planprüfung und WPF ohne Änderungen'
