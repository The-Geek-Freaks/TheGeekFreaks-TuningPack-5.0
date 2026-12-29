#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\InputLab.ps1')
. (Join-Path $root 'src\core\MouseFix.ps1')
$empty=Get-TGFInputIntervals @()
if($empty.Count -ne 0 -or $null -ne $empty.Hertz) { throw 'Empty interval input must stay unknown' }
$measurement=Get-TGFInputIntervals @(1,1,1,1)
if($measurement.Count -ne 4 -or $measurement.Hertz -ne 1000 -or $measurement.Median -ne 1) { throw 'Rate calculation failed' }
$one=Get-TGFInputCurvePoints 100
$two=Get-TGFInputCurvePoints 125
if(@($one).Count -ne 5 -or $one[4].X -ne 3355392 -or $two[4].X -ne 4194304 -or $one[4].Y -ne 14680064) { throw 'Original curve points differ' }
try { $null=Get-TGFInputCurvePoints 110; throw 'Unsupported curve accepted' } catch { if($_.Exception.Message -eq 'Unsupported curve accepted') { throw } }
$devices=@(
    [pscustomobject]@{Id='root'; Parent=$null; Name='USB Host Controller'; Class='USB'; Status='OK'},
    [pscustomobject]@{Id='hub'; Parent='root'; Name='Hub'; Class='USB'; Status='OK'},
    [pscustomobject]@{Id='cam'; Parent='hub'; Name='Camera'; Class='Camera'; Status='OK'},
    [pscustomobject]@{Id='mic'; Parent='hub'; Name='Microphone'; Class='AudioEndpoint'; Status='OK'}
)
$shared=@(Get-TGFInputSharedControllers $devices)
if($shared.Count -ne 1 -or $shared[0].Devices.Count -ne 2) { throw 'Shared controller association failed' }
if(@(Get-TGFInputSharedControllers @($devices | Where-Object Id -ne 'root')).Count -ne 0) { throw 'Missing ancestor must not imply a shared controller' }
. (Join-Path $root 'src\gui\InputLab.ps1')
$view=Show-TGFInputLab -SelfTest
if($view.Controls.Count -ne 12 -or -not $view.Window) { throw 'InputLab WPF markup failed' }
$view.Window.Show()
$view.Window.Close()
'PASS: interval statistics, original curves, unsupported scale, controller grouping and WPF lifecycle'
