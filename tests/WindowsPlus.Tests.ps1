#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\WindowsPlus.ps1')
$tips=@(Get-TGFWindowsPlusTips)
if($tips.Count -lt 25){throw 'Windows tips missing'}
foreach($name in 'Akkubericht','SleepStudy','WLAN-Bericht','Treiber sichern','Aufweckursache') {if(-not ($tips | Where-Object Name -eq $name)){throw "Missing $name"}}
try {Invoke-TGFWindowsPlusAction -Action 'anything';throw 'Unknown action accepted'} catch {if($_.Exception.Message -eq 'Unknown action accepted'){throw}}
. (Join-Path $root 'src\core\RegistryChanges.ps1')
$catalog=Get-Content (Join-Path $root 'src\catalog\windows_plus.json') -Raw -Encoding UTF8|ConvertFrom-Json
foreach($item in $catalog.tweaks){if(@(Get-TGFRegistryPlan $item.applyCommand).Count -ne 1){throw "Not reversible $($item.id)"}}
. (Join-Path $root 'src\gui\WindowsPlus.ps1')
$result=Show-TGFWindowsPlus -SelfTest
if(-not $result.Success -or $result.Tips -ne $tips.Count){throw 'WPF self-test failed'}
'PASS Windows tips, fixed actions, registry plans and WPF search'
