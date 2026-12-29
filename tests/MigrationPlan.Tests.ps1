#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\MigrationPlan.ps1')
$source=ConvertFrom-TGFMigrationSource '{"Sources":[{"Packages":[{"PackageIdentifier":"7zip.7zip"},{"PackageIdentifier":"Unknown.App"}]}]}'
$target=ConvertFrom-TGFMigrationSource '{"Sources":[{"Packages":[{"PackageIdentifier":"Other.App"}]}]}' -Target
$rows=@(Compare-TGFMigration $source $target @('7zip.7zip'))
if(@($rows|Where-Object Status -eq 'Fehlt').Count -ne 1 -or @($rows|Where-Object Status -eq 'Unbekannt').Count -ne 1){throw 'Comparison failed'}
$profile=ConvertFrom-TGFMigrationProfile '{"formatVersion":2,"name":"Test","tweaks":["TGF-OK"]}' @('TGF-OK')
$json=New-TGFMigrationManifest $source $target $profile|ConvertTo-Json -Depth 10
$restored=Import-TGFMigrationManifest $json @('TGF-OK')
if($restored.sourcePackages.Count -ne 2 -or $restored.profile.tweaks[0] -ne 'TGF-OK'){throw 'Roundtrip failed'}
$failed=$false;try {ConvertFrom-TGFMigrationProfile '{"formatVersion":2,"name":"x","tweaks":["UNKNOWN"]}' @('TGF-OK')}catch{$failed=$true};if(-not $failed){throw 'Unknown tweak accepted'}
$winutil=ConvertFrom-TGFMigrationSource '["WPFTweaksTelemetry","WPFInstallfoo"]'
if($winutil.Unknown.Count -ne 2 -or $winutil.Packages.Count -ne 0){throw 'WinUtil selections incorrectly translated'}
. (Join-Path $PSScriptRoot '..\src\gui\MigrationPlanView.ps1')
if(-not (Show-TGFMigrationPlan -SelfTest).Success){throw 'WPF failed'}
'PASS offline migration inventory, unknowns, profile, manifest and WPF'

$r=ConvertFrom-TGFMigrationSource '["WPFInstall7zip","WPFInstall7zip","WPFTweaksActivity","WPFInstallNotKnown","WPFInstallnotepadplusplus"]'
if($r.Packages -notcontains '7zip.7zip' -or $r.Unknown -notcontains 'WPFTweaksActivity' -or $r.Unknown -notcontains 'WPFInstallNotKnown'){throw 'Known apps or unknown actions incorrectly mapped'}
$r=ConvertFrom-TGFMigrationSource '"WPFInstall7zip"'
if($r.Packages.Count -ne 1 -or $r.Packages[0] -ne '7zip.7zip'){throw 'Single-key import failed'}
$known=Get-TGFMigrationCatalog
if($known.Count -lt 240 -or $known -notcontains 'Notepad++.Notepad++'){throw 'Incomplete app catalog'}
$diff=@(Compare-TGFMigration $r $target $known)
. (Join-Path $PSScriptRoot '..\src\core\AppQueue.ps1')
$list=ConvertFrom-TGFAppQueueJson -Json (@{format='tgf-apps-v1';packages=@($diff|Where-Object Status -eq 'Fehlt'|ForEach-Object Id)}|ConvertTo-Json) -Catalog (Get-TGFQueueCatalog)
if($list -ne '7zip.7zip'){throw 'Migration-to-queue import mismatch'}
'PASS WinUtil-to-TGF app ID mapping and handoff, unknown commands never imported'
. (Join-Path $PSScriptRoot '..\src\core\RegistryChanges.ps1')
$t=@{Id='A';Category='explorer';Risk='Safe';Quality=@{Blocked=$false};ApplyCommand="Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' -Name 'HideFileExt' -Value 0 -Type DWord -Force"}
if((Get-TGFMigrationTweakClassification $t).Class -ne 'Portabel'){throw 'Portable Explorer option lost'}
$t.Id='B';$t.Category='gpu';if((Get-TGFMigrationTweakClassification $t).Class -ne 'Hardwaregebunden'){throw 'GPU incorrectly portable'}
$t.Category='explorer';$t.ApplyCommand=$t.ApplyCommand.Replace('HKCU:','HKLM:');if((Get-TGFMigrationTweakClassification $t).Class -ne 'Systemgebunden'){throw 'HKLM incorrectly portable'}
$t.ApplyCommand=$t.ApplyCommand.Replace('HKLM:','HKCU:');$t.Risk='Experimental';if((Get-TGFMigrationTweakClassification $t).Class -ne 'Systemgebunden'){throw 'Experimental entry incorrectly portable'}
$missing=@(Get-TGFMigrationProfileAssessment @{tweaks=@('NOT-FOUND')} @());if($missing[0].Status -ne 'Systemgebunden'){throw 'Missing tweak incorrectly portable'}
'PASS conservative profile portability checks'

$keys=ConvertFrom-TGFMigrationSource '["WPFInstallchatgpt","WPFInstallwhatsapp"]'
if($keys.Packages -notcontains '9NT1R1C2HH7J' -or $keys.Packages -notcontains '9NKSQGP7F2NH' -or $keys.Unknown.Count){throw 'Store keys not mapped'}
$store=ConvertFrom-TGFMigrationSource '{"Sources":[{"SourceDetails":{"Name":"msstore"},"Packages":[{"PackageIdentifier":"9NT1R1C2HH7J"},{"PackageIdentifier":"9NKSQGP7F2NH"},{"PackageIdentifier":"9UNKNOWN0000"}]}]}'
if($store.Packages.Count -ne 2 -or $store.Unknown -notcontains '9UNKNOWN0000'){throw 'Store source allowlist failed'}
$other=ConvertFrom-TGFMigrationSource '{"Sources":[{"SourceDetails":{"Name":"winget"},"Packages":[{"PackageIdentifier":"9NT1R1C2HH7J"}]}]}' -Target
if($other.Packages.Count -ne 0 -or $other.Unknown -notcontains '9NT1R1C2HH7J'){throw 'Community source misidentified as Store'}
$cmp=@(Compare-TGFMigration $store $other @('9NT1R1C2HH7J','9NKSQGP7F2NH'))
if(@($cmp|Where-Object {$_.Id -eq '9NT1R1C2HH7J' -and $_.Status -eq 'Unbekannt'}).Count -ne 1){throw 'Unknown target source misreported as missing'}
$obj=ConvertFrom-TGFMigrationSource '{"Install":[{"winget":"msstore:9NT1R1C2HH7J"},{"winget":"msstore:9UNKNOWN0000"}]}'
if($obj.Packages -notcontains '9NT1R1C2HH7J' -or $obj.Unknown -notcontains 'msstore:9UNKNOWN0000'){throw 'Store prefix conversion failed'}
$manifest=New-TGFMigrationManifest $obj $other $profile
$round=Import-TGFMigrationManifest ($manifest|ConvertTo-Json -Depth 10) @('TGF-OK')
if($round.sourcePackages -notcontains '9NT1R1C2HH7J' -or $round.unknown -notcontains 'msstore:9UNKNOWN0000'){throw 'Store migration roundtrip failed'}
'PASS WinUtil Store keys, WinGet source provenance, target uncertainty and migration roundtrip'

$destinations=Get-TGFMigrationDestinations
if($destinations.Count -ne 120 -or $destinations.WPFTweaksServices.Id -cne 'WPFTweaksServices' -or $destinations.WPFPanelMouse.Id -cne 'WPFPanelMouse' -or $destinations.WPFTweaksRestorePoint.Id -cne 'WPFTweaksRestorePoint' -or $destinations.ContainsKey('WPFUnknown')){throw 'Wrong WinUtil destinations'}
$mapping=(Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\src\config\winutil-import.json') -Encoding UTF8 -Raw|ConvertFrom-Json).entries
foreach($key in $destinations.Keys){if($key -cnotin $mapping.key){throw "Unknown destination key $key"}}
"PASS checked $($destinations.Count) explicit destinations for imported settings"
