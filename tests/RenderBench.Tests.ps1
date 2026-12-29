# No GPU work. Validate parsing and cancellation.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\RenderBench.ps1')
$valid = @{ GPUName='Test GPU'; Milliseconds=2; FramesPerSecond=500; Width=1920; Height=1080; ColoredPixels=500; Samples=7; FramesPerBatch=16; FrameWidth=320; FrameHeight=180; FrameBase64=[Convert]::ToBase64String([byte[]]::new(320*180*4)) } | ConvertTo-Json -Compress
if ((ConvertFrom-TGFRenderBenchOutput $valid).GPUName -ne 'Test GPU') { throw 'Valid output rejected' }
foreach($name in 'Microsoft Basic Render Driver','Microsoft Basic Display Adapter','Microsoft WARP'){
 $bad=$valid.Replace('Test GPU',$name);$rejected=$false;try{$null=ConvertFrom-TGFRenderBenchOutput $bad}catch{$rejected=$true};if(!$rejected){throw "Software GPU accepted $name"}
}
$warp = @{Mode='warp-check';Device='Microsoft WARP';Width=640;Height=360;ColoredPixels=500;FrameWidth=320;FrameHeight=180;FrameBase64=[Convert]::ToBase64String([byte[]]::new(320*180*4))}|ConvertTo-Json -Compress
if((ConvertFrom-TGFRenderBenchOutput -Json $warp -Mode WarpCheck).Device -ne 'Microsoft WARP'){throw 'WARP output rejected'}
foreach($sample in @(@{Json=$warp;Mode='Hardware'},@{Json=$valid;Mode='WarpCheck'},@{Json=($warp|ConvertFrom-Json|Select-Object *,@{Name='FramesPerSecond';Expression={500}}|ConvertTo-Json -Compress);Mode='WarpCheck'})){
 $rejected=$false;try{$null=ConvertFrom-TGFRenderBenchOutput -Json $sample.Json -Mode $sample.Mode}catch{$rejected=$true}
 if(!$rejected){throw 'Cross-mode or scored WARP output accepted'}
}
foreach ($bad in @('{}', '{"GPUName":"Test GPU","Milliseconds":0,"FramesPerSecond":0,"Width":1920,"Height":1080,"ColoredPixels":0,"Samples":7}')) {
    try { ConvertFrom-TGFRenderBenchOutput $bad | Out-Null; throw 'Invalid result accepted' }
    catch { if ($_.Exception.Message -eq 'Invalid result accepted') { throw } }
}
try { Invoke-TGFRenderBench -CancelState @{ CancelRequested=$true }; throw 'Cancellation ignored' }
catch [OperationCanceledException] { }
try { Invoke-TGFRenderBench -Mode WarpCheck -CancelState @{ CancelRequested=$true }; throw 'WARP cancellation ignored' }
catch [OperationCanceledException] { }
. (Join-Path $PSScriptRoot '..\src\gui\RenderView.ps1')
if (-not (Show-TGFRenderView -SelfTest)) { throw 'Render view did not initialize' }
'PASS render output validation, pre-start cancellation and WPF view initialization'
