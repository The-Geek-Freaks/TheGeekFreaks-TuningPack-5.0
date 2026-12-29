# In-memory fixtures. Run with Windows PowerShell 5.1.
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/core/FrameTimes.ps1')
$csv = "//GameName=test.exe`nApplication,ProcessID,MsBetweenPresents,MsBetweenDisplayChange`ntest.exe,42,10,0`ntest.exe,42,20,20`ntest.exe,42,40,40`ntest.exe,42,60,60"
$r=Import-TGFFrameTimes -CsvText $csv
if (-not $r.Success -or $r.FrameCount -ne 4 -or [math]::Abs($r.AverageFps - (4000/130)) -gt .001 -or $r.MedianMs -ne 30 -or $r.P95Ms -ne 60 -or $r.OnePercentLowFps -ne (1000/60) -or $r.StallsOver33_3Ms -ne 2 -or $r.StallsOver50Ms -ne 1) { throw "Present metrics incorrect: $($r | Out-String)" }
$r=Import-TGFFrameTimes -CsvText $csv -Metric Display
if (-not $r.Success -or $r.FrameCount -ne 3 -or $r.Quality.UnavailableRows -ne 1) { throw 'Display zeros handling failed' }
$r=Import-TGFFrameTimes -CsvText "Application;ProcessID;MsBetweenPresents`na;1;10,5`na;1;20,5"
if (-not $r.Success -or $r.MedianMs -ne 15.5) { throw 'Decimal comma failed' }
$r=Import-TGFFrameTimes -CsvText "Application,ProcessID,MsBetweenPresents`na,1,10`nb,2,20"
if ($r.Success -or $r.Choices.Count -ne 2) { throw 'Multi-process selection failed' }
$r=Import-TGFFrameTimes -CsvText "Application,ProcessID,MsBetweenPresents`na,1,10`nb,2,20" -Process 'b [PID 2]'
if (-not $r.Success -or $r.FrameCount -ne 1 -or $r.AverageFps -ne 50) { throw 'Process filtering failed' }
$r=Import-TGFFrameTimes -CsvText "Application,MsBetweenPresents`na,NaN"
if ($r.Success -or $r.Quality.InvalidRows -ne 1) { throw 'Invalid value accepted' }
$r=Import-TGFFrameTimes -CsvText "Application,FrameTime`na,16" -Metric CPU
if (-not $r.Success -or $r.Column -ne 'FrameTime' -or $r.Metric -ne 'CPU') { throw 'CPU frame time classification failed' }
$r=Import-TGFFrameTimes -CsvText "Application,FrameTime`na,16" -Metric Present
if ($r.Success) { throw 'CPU frame time incorrectly treated as Present' }
$r=Import-TGFFrameTimes -CsvText "Application,ProcessID,SwapChainAddress,MsBetweenPresents`na,1,0x1,0`na,1,0x1,10`na,1,0x2,20"
if ($r.Success -or $r.Choices.Count -ne 2) { throw 'Swapchains must not be mixed' }
$r=Import-TGFFrameTimes -CsvText "Application,ProcessID,SwapChainAddress,MsBetweenPresents`na,1,0x1,0`na,1,0x1,10`na,1,0x1,N/A`na,1,0x2,20" -Process 'a [PID 1] [Swapchain 0x1]'
if (-not $r.Success -or $r.Quality.UnavailableRows -ne 2 -or $r.DurationSec -ne .01 -or $r.TimelineMs.Count -ne 1 -or $r.TimelineMs[0] -ne 10) { throw 'Unavailable intervals or timeline incorrect' }
$r=Import-TGFFrameTimes -CsvText "Application,FrameTime`na,16"
if (-not $r.Success -or $r.Metric -ne 'CPU') { throw 'Auto CPU selection failed' }
$r=Import-TGFFrameTimes -CsvText "Application,MsBetweenPresents`na,16`na,0"
if ($r.Success) { throw 'Unexpected zero accepted' }
$rows = @('FrameTime') + (@('10') * 1996) + @('35','40','50','75')
$r=Import-TGFFrameTimes -CsvText ($rows -join [Environment]::NewLine)
if(-not $r.Success -or $r.P999Ms -ne 40 -or $r.PointOnePercentLowFrames -ne 2 -or $r.PointOnePercentLowFps -ne 16 -or $r.SpikeCount -ne 1 -or $null -ne $r.RecurringSpikeIntervalMs){throw 'Tail metrics or grouping of adjacent slow frames incorrect'}
$rows = @('FrameTime') + ((@('10') * 195 + @('50')) * 6)
$r=Import-TGFFrameTimes -CsvText ($rows -join [Environment]::NewLine)
if(-not $r.Success -or $r.SpikeCount -ne 6 -or $r.RecurringSpikeIntervalMs -ne 2000){throw 'Recurring peaks not detected'}
$rows[9]='N/A'
$r=Import-TGFFrameTimes -CsvText ($rows -join [Environment]::NewLine)
if(-not $r.Success -or $null -ne $r.RecurringSpikeIntervalMs){throw 'Missing frames should disable periodicity estimate'}
$rows[9]='10';$rows[215]='60'
$r=Import-TGFFrameTimes -CsvText ($rows -join [Environment]::NewLine)
if(-not $r.Success -or $null -ne $r.RecurringSpikeIntervalMs){throw 'Irregular peaks marked as periodic'}
$r=Import-TGFFrameTimes -CsvText "Application,FrameTime`na,10`na,20`na,25`na,N/A`na,30`na,10" -BudgetFps 60
if(-not $r.Success -or $r.BudgetExceededFrames -ne 3 -or $r.BudgetExceededPercent -ne 60 -or $r.LongestBudgetRunFrames -ne 2 -or $r.LongestBudgetRunMs -ne 45){throw 'Budget count or missing-interval boundary incorrect'}
$r=Import-TGFFrameTimes -CsvText "FrameTime`n10`n20`n25" -BudgetFps 100
if($r.BudgetExceededFrames -ne 2 -or $r.BudgetMs -ne 10){throw 'Custom FPS boundary incorrect'}
$game="Frame index, Frame time (ms), DLSS Frame Generation (ms), FSR3 Frame Generation (ms), XeSS Frame Generation (ms), CPU memory (MB), GPU memory (MB)`n0, 10, 100, 200, 300, 0`n1, 20, 200, 300, 400, 0"
$r=Import-TGFFrameTimes -CsvText $game
if(-not $r.Success -or $r.Process -ne 'Cyberpunk2077.exe' -or $r.Metric -ne 'Game' -or $r.FrameCount -ne 2 -or [math]::Abs($r.AverageFps-66.6667) -gt .001 -or $r.SourceColumns.Count -ne 7){throw 'Game CSV parsing failed'}
if((Import-TGFFrameTimes -CsvText $game -Metric 'Display').Success){throw 'Generated-frame columns must not be mixed'}
if((Import-TGFFrameTimes -CsvText ($game.Replace('1, 20','3, 20'))).Success){throw 'Invalid game frame index accepted'}
$r=Import-TGFFrameTimes -CsvText "FrameTime`n19`n19`n19`n13`n98" -BudgetFps 60
if($r.LongestBudgetRunFrames -ne 3 -or $r.LongestBudgetRunMs -ne 98){throw 'Independent frame-count and duration maxima do not match'}
'Frame time regression tests passed'

$quoted=Import-TGFFrameTimes -CsvText ('"ProcessName","FrameTime"'+[Environment]::NewLine+'"capture, ""test""",12.5')
if(!$quoted.Success -or $quoted.Process -cne 'capture, "test"' -or $quoted.StatisticsEngine -ne 'Rust 5.0' -or $quoted.AverageFps -ne 80){throw 'Quoted CSV import mismatch'}
foreach($text in @("FrameTime,FrameTime`n1,2","FrameTime`n1,2",'FrameTime'+[Environment]::NewLine+'"1.0')){
 if((Import-TGFFrameTimes -CsvText $text).Success){throw 'Malformed CSV accepted'}
}
'PASS typed CSV and Rust frame statistics'
