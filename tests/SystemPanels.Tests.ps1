#Requires -Version 5.1
# No Windows panels are opened. Pure catalog, mocked availability and launcher.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\SystemPanels.ps1')
$items=@(Get-TGFSystemPanelCatalog)
if($items.Count -ne 30 -or @($items.Id|Select-Object -Unique).Count -ne 30){throw 'Catalog incomplete or duplicate'}
foreach($id in 'Computer','Control','Mouse','Network','Power','Printer','Programs','Region','Security','Sound','Properties','DateTime','Firewall','Restore'){
 if(@($items|Where-Object Id -eq $id).Count -ne 1){throw "Missing WinUtil target $id"}
}
if(@(Find-TGFSystemPanels -Query 'VPN' -Category 'Netzwerk').Count -ne 1 -or @(Find-TGFSystemPanels -Query 'VPN' -Category 'Gaming').Count){throw 'Search or category failed'}
if(@(Find-TGFSystemPanels -Query 'nicht-vorhanden').Count){throw 'Unexpected search result'}
function Get-TGFPanelBuild {22000}
function Test-TGFPanelRegistration {$true}
function Test-Path {param($LiteralPath,$PathType) return $true}
$old=Get-TGFPanelAvailability ($items|Where-Object Id -eq 'Graphics')
if(-not $old.Available){throw 'Valid OS rejected'}
function Get-TGFPanelBuild {17763}
$old=Get-TGFPanelAvailability ($items|Where-Object Id -eq 'Graphics')
if($old.Available){throw 'Unsupported build accepted'}
function Test-TGFPanelRegistration {$false}
$old=Get-TGFPanelAvailability ($items|Where-Object Id -eq 'Updates')
if($old.Available){throw 'Missing registration ignored'}
function Get-TGFPanelAvailability {param($Panel) @{Available=$true;Status='Mock'}}
$script:startCount=0;$script:lastFile='';$script:lastArgs=@()
function Start-Process {param($FilePath,$ArgumentList,$ErrorAction) $script:startCount++;$script:lastFile=$FilePath;$script:lastArgs=@($ArgumentList)}
$rejected=$false;try {Open-TGFSystemPanel -Id 'Unknown' -Confirmed}catch{$rejected=$true}
if(-not $rejected -or $script:startCount){throw 'Unknown target accepted'}
$rejected=$false;try {Open-TGFSystemPanel -Id 'Gaming' -Confirmed}catch{$rejected=$true}
if(-not $rejected -or $script:startCount){throw 'Partial ID accepted'}
$rejected=$false;try {Open-TGFSystemPanel -Id 'Mouse'}catch{$rejected=$true}
if(-not $rejected -or $script:startCount){throw 'Unexpected launch without user action'}
$r=Open-TGFSystemPanel -Id 'Mouse' -Confirmed
if(-not $r.Success -or $script:startCount -ne 1 -or $script:lastFile -notmatch 'control\.exe$' -or $script:lastArgs[0] -notmatch 'main\.cpl$'){throw 'CPL dispatch failed'}
$r=Open-TGFSystemPanel -Id 'GameMode' -Confirmed
if(-not $r.Success -or $script:lastFile -notmatch 'explorer\.exe$' -or $script:lastArgs[0] -cne 'ms-settings:gaming-gamemode'){throw 'URI dispatch failed'}
. (Join-Path $PSScriptRoot '..\src\gui\SystemPanelsView.ps1')
if(-not (Show-TGFSystemPanels -SelfTest).Success){throw 'WPF self-test failed'}
'PASS 14 WinUtil targets, 16 Windows pages, filters, build checks, exact ID and mocked dispatch, WPF'