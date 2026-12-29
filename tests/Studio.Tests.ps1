#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\StudioDoctor.ps1')
$r=Get-TGFObsLogAnalysis -Text "Output: Number of lagged frames due to rendering lag/stalls: 7 (1.2%)`nOutput: Number of skipped frames due to encoding lag: 8 (2.5%)`nOutput: Number of dropped frames due to insufficient bandwidth/connection stalls: 9 (3.0%)"
if($r.Rendering[0].Count -ne 7 -or $r.Encoding[0].Percent -ne 2.5 -or $r.Network[0].Count -ne 9){throw 'OBS counts incorrect'}
$example=Get-TGFObsLogAnalysis -Text ("Video stopped, number of skipped frames due to encoding lag: 37/400 (9,25%)`nNumber of skipped frames due to encoding lag: 0/400 (0%)`nNumber of lagged frames due to rendering lag/stalls: 2 (0.5%)`nNumber of skipped frames due to encoding lag: 8/7 (110%)")
$display=Format-TGFObsAnalysis $example
if($example.Encoding.Count -ne 2 -or $example.Encoding[0].Total -ne 400 -or $example.Encoding[0].Count -ne 37 -or $example.Encoding[0].Percent -ne 9.25 -or $example.Invalid -ne 1 -or $display -notmatch '37 von 400' -or $display -notmatch 'fehlt' -or $display -notmatch 'Encoder-Auslastung'){throw 'OBS numerator/denominator, decimal comma or guidance failed'}
$ref=[double[]](0,0,1,-1,0.5,-0.5,0.2,-0.1);$record=[double[]](@(0)*80+$ref+@(0)*10)
$delay=Get-TGFStudioLoopbackDelay -Reference $ref -Recorded $record -SampleRate 8000 -MaxDelayMs 20
if($delay.DelaySamples -ne 80 -or [math]::Abs($delay.DelayMs-10) -gt .001){throw 'Loopback correlation incorrect'}
$scene=Get-TGFObsSceneSummary -Json '{"sources":[{"id":"dshow_input","settings":{"video_device_id":"one"}},{"id":"dshow_input","settings":{"video_device_id":"one"}},{"id":"game_capture"},{"id":"game_capture"}]}'
if($scene.TotalSources -ne 4 -or $scene.DuplicateDeviceGroups -ne 1 -or $scene.Warnings.Count -ne 2){throw 'Scene warnings incorrect'}
$settings=Get-TGFObsConfiguration -Text "[Output]`nMode=Simple`n[SimpleOutput]`nStreamEncoder=x264`nStreamKey=secret"
if((Get-TGFObsEncoderGuidance -Configuration $settings -GpuNames @('NVIDIA GPU')) -notmatch 'NVENC' -or ($settings|ConvertTo-Json -Depth 4) -match 'secret'){throw 'Encoder recommendation or whitelist incorrect'}
& {
    $script:fixture=''
    function Get-Item { param($LiteralPath) @{Length=$script:fixture.Length} }
    function Get-Content { param($LiteralPath,$Encoding,$TotalCount) ($script:fixture -split "`n")[0] }
    function Import-Csv { param($LiteralPath,$Encoding,$Delimiter) $script:fixture | ConvertFrom-Csv -Delimiter $Delimiter }
    $script:fixture="Module,Duration (us)`ndriver.sys,12.5`ndriver.sys,7.5"
    $a=@(Import-TGFStudioTraceCsv 'mock')
    if($a.Count -ne 1 -or $a[0].Count -ne 2 -or $a[0].TotalUs -ne 20 -or $a[0].MaxUs -ne 12.5){throw 'Comma CSV incorrect'}
    $script:fixture="Module;Duration (ms)`ndriver.sys;1,25`ndriver.sys;0,5"
    $a=@(Import-TGFStudioTraceCsv 'mock')
    if($a[0].TotalUs -ne 1750 -or $a[0].MaxUs -ne 1250){throw 'Semicolon CSV incorrect'}
    foreach($unit in @('us','µs','μs','ms','s')){
        $script:fixture="Module;Duration ($unit)`ndriver.sys;1"
        $a=@(Import-TGFStudioTraceCsv 'mock');$expected=switch($unit){'ms'{1000};'s'{1000000};default{1}}
        if($a[0].TotalUs -ne $expected){throw "Unit $unit incorrect"}
    }
    foreach($invalid in @('NaN','Infinity','-1','abc','1e309','1,2.3','')){
        $script:fixture="Module;Duration (ms)`ndriver.sys;$invalid"
        $rejected=$false;try{$null=Import-TGFStudioTraceCsv 'mock'}catch{$rejected=$true};if(-not $rejected){throw "Accepted $invalid"}
    }
    $script:fixture="Module;Duration (ms);Duration (us)`ndriver.sys;1;2"
    $rejected=$false;try{$null=Import-TGFStudioTraceCsv 'mock'}catch{$rejected=$true};if(-not $rejected){throw 'Accepted ambiguous units'}
}
. (Join-Path $PSScriptRoot '..\src\gui\StudioDoctor.ps1')
if(-not (Show-TGFStudioDoctor -SelfTest).Success){throw 'Studio UI failed'}
'PASS OBS, loopback and WPF'
