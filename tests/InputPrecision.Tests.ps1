#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\InputPrecision.ps1')
if($script:InputPrecisionOptions.Count -ne 8){throw 'Missing options'}
if($script:InputPrecisionOptions.HoverWidth.Mode -ne 'ui' -or $script:InputPrecisionOptions.ClickLockTime.Mode -ne 'pointer' -or $script:InputPrecisionOptions.FocusWidth.Mode -ne 'value'){throw 'SPI parameter mode incorrect'}
$script:fake=[uint32]5;$script:writes=0;$script:saved=$null
function Get-TGFInputPrecisionValue {param($Id) $script:fake}
function Set-TGFInputPrecisionNative {param($Id,$Value) $script:writes++;$script:fake=$Value}
function Test-Path {param($LiteralPath) return [bool]$script:saved}
function Write-TGFInputPrecisionBackup {param($Path,$Record) $script:saved=$Record|ConvertTo-Json -Compress}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:saved}
function Remove-Item {param($LiteralPath,$ErrorAction) $script:saved=$null}
$r=Set-TGFInputPrecisionValue -Id HoverWidth -Value 10 -Expected 5
if(-not $r.Success -or $script:fake -ne 10 -or -not $script:saved){throw 'Mock application failed'}
$r=Undo-TGFInputPrecisionValue -Id HoverWidth
if(-not $r.Success -or $script:fake -ne 5 -or $script:saved){throw 'Mock restore failed'}
$r=Set-TGFInputPrecisionValue -Id HoverWidth -Value 10 -Expected 5
$script:fake=7;$writes=$script:writes;$rejected=$false
try{Undo-TGFInputPrecisionValue -Id HoverWidth}catch{$rejected=$true}
if(-not $rejected -or $script:writes -ne $writes -or -not $script:saved){throw 'External change overwritten'}
$script:saved=$null;$script:fake=5;$rejected=$false
try{Set-TGFInputPrecisionValue -Id HoverWidth -Value 101 -Expected 5}catch{$rejected=$true}
if(-not $rejected -or $script:saved){throw 'Out of range accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\InputPrecisionView.ps1')
if(-not (Show-TGFInputPrecision -SelfTest).Success){throw 'WPF self-test failed'}
'PASS SPI modes, mock application and restore, external conflict, bounds, WPF'