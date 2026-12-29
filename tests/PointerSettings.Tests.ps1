#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\PointerSettings.ps1')
$script:current=@{};$script:backup=@{}
function Assert-TGFWriteAccess {}
function Read-TGFRegistryValue { param($Target) $key=$Target.Name; if($script:current.ContainsKey($key)){return @{Path=$Target.Path;Name=$key;Value=$script:current[$key];Exists=$true}};return @{Path=$Target.Path;Name=$key;Exists=$false} }
function Invoke-TGFRegistryChange { param($Id,$Plan,[switch]$Undo) $name=$Plan[0].Name;if($Undo){if(-not $script:backup.ContainsKey($Id)){throw 'Keine Sicherung'};$script:current[$name]=$script:backup[$Id];$script:backup.Remove($Id)}else{if(-not $script:backup.ContainsKey($Id)){$script:backup[$Id]=$script:current[$name]};$script:current[$name]=$Plan[0].Value} }
foreach($item in Get-TGFPointerDefinitions){$script:current[$item.Name]=if($item.Kind -eq 'String'){'2'}else{[int]0};$before=$script:current[$item.Name];$null=Set-TGFPointerSetting $item.Id $item.Maximum;$null=Set-TGFPointerSetting $item.Id $item.Minimum;$null=Set-TGFPointerSetting $item.Id $item.Minimum -Undo;if($script:current[$item.Name] -cne $before){throw "Ursprung nicht erhalten: $($item.Id)"}}
try{$null=Get-TGFPointerTarget -Id 'TGF-USER-KEYSPEED' -Value 32;throw 'Invalid accepted'}catch{if($_.Exception.Message -eq 'Invalid accepted'){throw}}
. (Join-Path $root 'src\gui\PointerSettings.ps1')
$result=Show-TGFPointerSettings -SelfTest
if(-not $result.Success -or $result.Count -ne 8){throw 'UI self-test failed'}
'PASS eight settings, repeat/undo, bounds, WPF'
