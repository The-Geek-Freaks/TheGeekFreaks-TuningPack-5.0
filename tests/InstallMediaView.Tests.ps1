#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\gui\InstallMediaView.ps1')
$result=Show-TGFInstallMedia -SelfTest
if(-not $result.Success){throw 'WPF-Selbsttest fehlgeschlagen'}
'PASS Installationsmedium-Dialog startet ohne Aktion'
