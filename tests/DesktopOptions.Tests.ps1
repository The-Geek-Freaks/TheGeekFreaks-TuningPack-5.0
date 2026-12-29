#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\DesktopOptions.ps1')
if($script:DesktopOptions.Count -ne 16){throw 'Missing options'}
if(@($script:DesktopOptions.Values.Get | Select-Object -Unique).Count -ne 16){throw 'Duplicate actions'}
foreach($id in $script:DesktopOptions.Keys){if($script:DesktopOptions[$id].Set -ne $script:DesktopOptions[$id].Get+1){throw "Unexpected action $id"}}
$expected=@{MouseVanish=0x1020;MouseSonar=0x101C;ClickLock=0x101E;KeyboardCues=0x100A;DropShadow=0x1024;MenuAnimation=0x1002;TooltipAnimation=0x1016;SelectionFade=0x1014;ComboAnimation=0x1004;CursorShadow=0x101A;ClientAnimation=0x1042;SmoothLists=0x1006;HotTracking=0x100E;GradientCaptions=0x1008;MenuFade=0x1012;TooltipFade=0x1018}
foreach($key in $expected.Keys){if($script:DesktopOptions[$key].Get -ne $expected[$key]){throw "Incorrect SPI mapping $key"}}
$script:fake=$true;$script:writes=0
function Get-TGFDesktopOption {param($Id) $script:fake}
function Set-TGFDesktopNative {param($Id,$Value) $script:writes++;$script:fake=$Value}
function Test-Path {param($LiteralPath) $true}
$failed=$false;try {Set-TGFDesktopOption -Id MouseSonar -Value $false -Expected $true}catch{$failed=$true}
if(-not $failed -or $script:writes){throw 'Existing backup did not block write'}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) '{"Version":1,"Id":"MouseSonar","Original":false,"Applied":true}'}
$script:removed=$false
function Remove-Item {param($LiteralPath,$ErrorAction) $script:removed=$true}
$r=Undo-TGFDesktopOption -Id MouseSonar
if(-not $r.Success -or $script:fake -or -not $script:removed -or $script:writes -ne 1){throw 'Mock restoration failed'}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) '{"Version":1,"Id":"Other","Original":false,"Applied":true}'}
$script:writes=0;$failed=$false;try{Undo-TGFDesktopOption -Id MouseSonar}catch{$failed=$true}
if(-not $failed -or $script:writes){throw 'Invalid backup accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\DesktopOptionsView.ps1')
if(-not (Show-TGFDesktopOptions -SelfTest).Success){throw 'WPF self-test failed'}
'PASS SPI descriptors, guarded mock restore, invalid backup, WPF'