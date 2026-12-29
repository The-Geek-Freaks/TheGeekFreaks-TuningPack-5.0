#Requires -Version 5.1
function ConvertFrom-TGFRenderBenchOutput {
    param([Parameter(Mandatory)][string]$Json,[ValidateSet('Hardware','WarpCheck')][string]$Mode='Hardware')
    $data = $Json | ConvertFrom-Json -ErrorAction Stop
    if ($Mode -eq 'WarpCheck') {
        if($data.Mode -cne 'warp-check' -or $data.Device -cne 'Microsoft WARP' -or $data.Width -ne 640 -or $data.Height -ne 360 -or $data.ColoredPixels -lt 100 -or $data.ColoredPixels -gt 230400 -or $data.FrameWidth -ne 320 -or $data.FrameHeight -ne 180 -or $data.PSObject.Properties.Name -contains 'FramesPerSecond' -or $data.PSObject.Properties.Name -contains 'Milliseconds') {throw 'Ungültiges WARP-Prüfergebnis'}
        try {$frame=[Convert]::FromBase64String($data.FrameBase64)}catch{throw 'Ungültiges Vorschaubild'}
        if($frame.Length -ne 320*180*4){throw 'Ungültige Bildgröße'}
        return $data
    }
    if($data.Mode -and $data.Mode -cne 'hardware'){throw 'Ein Softwaretest darf nicht als GPU-Ergebnis eingelesen werden.'}
    if (-not $data.GPUName -or $data.GPUName -match '(?i)Microsoft\s+Basic\s+(Display|Render)|Microsoft\s+Remote\s+Display|Microsoft\s+Hyper-V\s+Video|\bWARP\b|\bSoftware\s+Adapter\b' -or $data.Width -ne 1920 -or $data.Height -ne 1080 -or
        $data.ColoredPixels -lt 100 -or $data.ColoredPixels -gt ($data.Width * $data.Height) -or
        $data.Samples -ne 7 -or $data.FramesPerBatch -ne 16 -or $data.FrameWidth -ne 320 -or $data.FrameHeight -ne 180 -or $data.Milliseconds -le 0 -or $data.FramesPerSecond -le 0 -or
        [double]::IsNaN([double]$data.Milliseconds) -or [double]::IsInfinity([double]$data.Milliseconds) -or [double]::IsNaN([double]$data.FramesPerSecond) -or [double]::IsInfinity([double]$data.FramesPerSecond) -or
        [math]::Abs(([double]$data.Milliseconds * [double]$data.FramesPerSecond) - 1000) -gt 2) { throw 'Invalid GPU render benchmark result' }
    try { $frame = [Convert]::FromBase64String($data.FrameBase64) } catch { throw 'Invalid render preview encoding' }
    if ($frame.Length -ne 320 * 180 * 4) { throw 'Invalid render preview dimensions' }
    return $data
}

function Invoke-TGFRenderBench {
    param([hashtable]$CancelState,[ValidateSet('Hardware','WarpCheck')][string]$Mode='Hardware')
    if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
    $exe = Join-Path $PSScriptRoot 'TGF5.RenderBench.exe'
    $method=if($Mode -eq 'WarpCheck'){'Direct3D 11 WARP Software-Funktionstest'}else{'Direct3D 11 hardware raster'}
    if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { return @{ Success=$false; Error='Render benchmark executable missing'; Method=$method; Mode=$Mode } }
    $process = $null
    try {
        $info = [Diagnostics.ProcessStartInfo]::new()
        $info.FileName = $exe; $info.UseShellExecute = $false; $info.CreateNoWindow = $true
        if($Mode -eq 'WarpCheck'){$info.Arguments='--warp-check'}
        $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
        $info.StandardOutputEncoding = [Text.Encoding]::UTF8; $info.StandardErrorEncoding = [Text.Encoding]::UTF8
        $process = [Diagnostics.Process]::Start($info)
        $out = $process.StandardOutput.ReadToEndAsync(); $err = $process.StandardError.ReadToEndAsync()
        $timer = [Diagnostics.Stopwatch]::StartNew()
        while (-not $process.WaitForExit(50)) {
            if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
            if ($timer.Elapsed.TotalSeconds -gt $(if($Mode -eq 'WarpCheck'){45}else{15})) { throw 'Render benchmark timed out' }
        }
        if ($CancelState -and $CancelState.CancelRequested) { throw [OperationCanceledException]::new('Benchmark cancelled') }
        if ($process.ExitCode -ne 0) { throw "Render benchmark unavailable: $($err.Result.Trim())" }
        $data = ConvertFrom-TGFRenderBenchOutput -Json $out.Result -Mode $Mode
        if($Mode -eq 'WarpCheck'){return @{Success=$true;Mode=$Mode;Method=$method;Device=$data.Device;Resolution='640x360';ColoredPixels=[int]$data.ColoredPixels;FrameWidth=320;FrameHeight=180;FrameBase64=$data.FrameBase64;Error=$null}}
        return @{ Success=$true; GPUName=$data.GPUName; Milliseconds=[double]$data.Milliseconds; FramesPerSecond=[double]$data.FramesPerSecond; Width=[int]$data.Width; Height=[int]$data.Height; Resolution="$($data.Width)x$($data.Height)"; ColoredPixels=[int]$data.ColoredPixels; Samples=[int]$data.Samples; FramesPerBatch=[int]$data.FramesPerBatch; FrameWidth=[int]$data.FrameWidth; FrameHeight=[int]$data.FrameHeight; FrameBase64=$data.FrameBase64; Method='Direct3D 11 hardware raster'; Workload='Synthetic offscreen 480 cubes'; Error=$null }
    } catch [OperationCanceledException] { throw }
    catch { return @{ Success=$false; Error=$_.Exception.Message; Method=$method; Mode=$Mode } }
    finally {
        if ($process) { if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }; $process.Dispose() }
    }
}
