#Requires -Version 5.1
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
. (Join-Path (Split-Path $PSScriptRoot -Parent) 'src\core\ChocolateyQueue.ps1')
$catalog=Get-TGFChocolateyCatalog;$manager=Get-TGFChocolateyManager;$major=Get-TGFChocolateyVersion $manager
$git=@($catalog.Values|Where-Object {$_.packages.Count -eq 1 -and $_.packages[0] -eq 'git'})[0]
$state=Get-TGFChocolateyPackageState -Manager $manager -Id 'git' -Major $major
'PASS read-only manager/version/catalog/inventory; no package action performed.'
