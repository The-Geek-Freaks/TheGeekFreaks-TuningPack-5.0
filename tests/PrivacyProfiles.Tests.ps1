$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\PrivacyProfiles.ps1')
$r=@(ConvertFrom-TGFPrivacyProfile "# test`nP123;+`nP124;-`n")
if($r.Count -ne 2 -or $r[0].Selectable -or $r[1].State -ne '-'){throw 'Parse failed'}
try{ConvertFrom-TGFPrivacyProfile "P123;+`nP123;-"|Out-Null;throw 'duplicate accepted'}catch{if($_.Exception.Message -eq 'duplicate accepted'){throw}}
. (Join-Path $PSScriptRoot '..\src\gui\PrivacyProfilesView.ps1')
if(!(Show-TGFPrivacyProfiles -SelfTest).Success){throw 'WPF failed'}
'PASS read-only CFG parser and offline WPF'
function Test-TGFSetupTweak {param($Tweak) return $true}
$catalog=@([pscustomobject]@{Id='TGF-50-APP-MIC'})
$rows=@(Get-TGFPrivacyRows -Rows @(ConvertFrom-TGFPrivacyProfile "P113;+`nP112;-`nP999;+`n") -Catalog $catalog)
if(!$rows[0].Selectable -or $rows[0].Tweak -ne 'TGF-50-APP-MIC' -or $rows[1].Selectable -or $rows[2].Selectable){throw 'Mapping or direction failed'}
$doc=ConvertTo-TGFPrivacyPlan -Rows $rows -Ids @('P113')
if($doc.format -ne 'tgf-setup-v1' -or @($doc.tweaks).Count -ne 1 -or $doc.tweaks[0] -ne 'TGF-50-APP-MIC'){throw 'Plan failed'}
$cfg=ConvertTo-TGFPrivacyCfg -Rows $rows -Ids @('P113')
if(@(ConvertFrom-TGFPrivacyProfile $cfg).Count -ne 1){throw 'CFG roundtrip failed'}
try{ConvertTo-TGFPrivacyPlan -Rows $rows -Ids @('P999')|Out-Null;throw 'Unknown accepted'}catch{if($_.Exception.Message -eq 'Unknown accepted'){throw}}
'PASS proposed mapping, direction, validated plan and CFG roundtrip'
$xml='<?xml version="1.0" encoding="utf-8"?><CustomProfile Id="a3f8b2c1-4d5e-6f7a-8b9c-0d1e2f3a4b5c" IsDefault="false" IsTemporary="false" ApplicationMode="ReplaceAll"><Name>Test</Name><Note>test</Note><CreatedDate>2026-03-15T10:30:00Z</CreatedDate><ModifiedDate>2026-04-01T14:22:00Z</ModifiedDate><Settings><Setting Name="P113" Value="true"/><Setting Name="P112" Value="false"/><Setting Name="S012" Value="false"/></Settings></CustomProfile>'
$x=ConvertFrom-TGFPrivacyPcfg $xml
if($x.Mode -ne 'ReplaceAll' -or $x.Rows.Count -ne 3 -or $x.Rows[1].State -ne '-'){throw 'PCFG format failed'}
foreach($bad in @($xml.Replace('Value="true"','Value="maybe"'),$xml.Replace('<Settings>','<!DOCTYPE x [<!ENTITY x SYSTEM "file:///x">]><Settings>'),$xml.Replace('Name="P112"','Name="P113"'))){$rejected=$false;try{ConvertFrom-TGFPrivacyPcfg $bad|Out-Null}catch{$rejected=$true};if(!$rejected){throw 'Invalid PCFG accepted'}}
function Get-TGFRegistryPlan {param($Command) [pscustomobject]@{Path='HKLM:\Software\Policies\Microsoft\Windows\AppPrivacy';Name='LetAppsAccessMicrophone'}}
function Read-TGFPrivacyRegistryValue {param($Hive,$Path,$Name) if($Hive -eq 'LocalMachine'){[pscustomobject]@{State='Missing';Value=$null}}else{[pscustomobject]@{State='Error';Value=$null}}}
$compare=Get-TGFPrivacyComparison -Id P113 -Catalog @([pscustomobject]@{Id='TGF-50-APP-MIC';ApplyCommand='mock'})
if($compare.Machine.State -ne 'Missing' -or $compare.User.State -ne 'Error'){throw 'Comparison collapsed missing and error'}
'PASS PCFG modes, direction, duplicate/entity rejection and comparison states'
$fixture=Join-Path $env:TEMP ('tgf-privacy-'+[guid]::NewGuid().ToString('N')+'.pcfg')
try{[IO.File]::WriteAllText($fixture,$xml,[Text.UTF8Encoding]::new($false));$loaded=Read-TGFPrivacyProfile $fixture;if($loaded.Mode -ne 'ReplaceAll' -or $loaded.Rows.Count -ne 3){throw 'PCFG file import failed'}}finally{[IO.File]::Delete($fixture)}
'PASS PCFG file import'
