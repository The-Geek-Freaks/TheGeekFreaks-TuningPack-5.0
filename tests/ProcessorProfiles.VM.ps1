#Requires -Version 5.1
param([switch]$ConfirmDisposable,[switch]$MeasureAll)
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
$src=Join-Path $PSScriptRoot '..\src'
. (Join-Path $src 'core\TweakEngine.ps1')
. (Join-Path $src 'core\BenchmarkEngine.ps1')
. (Join-Path $src 'core\Experiment.ps1')
Assert-TGFWriteAccess
if(Test-Path -LiteralPath $script:TrialFile){throw 'Existing recovery record'}
$original=Get-TGFPowerExtraPlan
$copy=[guid]::NewGuid().ToString()
$testCount=0;$applied=0
$null=Invoke-TGFPowerCfg @('/duplicatescheme',$original,$copy)
try{
    $null=Invoke-TGFPowerCfg @('/setactive',$copy)
    if((Get-TGFPowerExtraPlan) -ne $copy){throw 'Test copy is not active'}
    $ac=Get-TGFProcessorSnapshot AC
    $dc=Get-TGFProcessorSnapshot DC
    if($ac.Supply -ne 'AC'){throw 'Needs a powered test VM'}
    function Confirm-BothModes {
        foreach($baseline in $ac,$dc){
            $actual=Get-TGFProcessorSnapshot $baseline.Mode
            foreach($key in $baseline.Data.Keys){if($actual.Data[$key] -ne $baseline.Data[$key]){throw "$key not restored for $($baseline.Mode)"}}
        }
        if(Test-Path -LiteralPath $script:TrialFile){throw 'Recovery still pending'}
    }
    foreach($preset in $script:ProcessorPresets.Keys){
        foreach($s in $ac,$dc){
            $r=New-TGFProcessorRecord -Snapshot $s -Preset $preset -Kind Apply
            $p=Invoke-TGFProcessorProfile $r
            if(-not $p.Applied){throw 'Apply failed'}
            Confirm-TGFProcessorSnapshot $r -TestValue
            $other=if($s.Mode -eq 'AC'){$dc}else{$ac}
            $now=Get-TGFProcessorSnapshot $other.Mode
            foreach($k in $other.Data.Keys){if($other.Data[$k] -ne $now.Data[$k]){throw 'Wrong power supply changed'}}
            Restore-TGFTrial
            Confirm-BothModes
            $applied++
        }
    }
    foreach($preset in $script:ProcessorPresets.Keys){
        if(-not $MeasureAll -and $preset -ne 'Quiet'){continue}
        $r=New-TGFProcessorRecord $ac $preset
        $result=Invoke-TGFProcessorProfile $r @{} 3
        if(-not $result.Restored -or $result.SingleThread.A.Samples.Count -ne 3 -or $result.MultiThread.Control.Samples.Count -ne 3){throw 'Incomplete result'}
        Confirm-BothModes
        $dest=Join-Path $env:TEMP "TGF-$copy-$preset.json"
        $result | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $dest -Encoding UTF8
        Write-Output "TRIAL $preset A=$($result.A.Median) B=$($result.B.Median) A2=$($result.Control.Median) Delta=$($result.Delta) Drift=$($result.Drift) Spread=$($result.Spread) Restored=$($result.Restored) $dest"
        $testCount++
    }
}finally{
    if((Get-TGFPowerExtraPlan) -eq $copy -and (Test-Path -LiteralPath $script:TrialFile)){Restore-TGFTrial}
    if((Get-TGFPowerExtraPlan) -eq $copy){$null=Invoke-TGFPowerCfg @('/setactive',$original)}
    if((Get-TGFPowerExtraPlan) -eq $original){$null=Invoke-TGFPowerCfg @('/delete',$copy)}
}
if((Get-TGFPowerExtraPlan) -ne $original -or (Invoke-TGFPowerCfg @('/list')) -match [regex]::Escape($copy)){throw 'Original plan or copy cleanup failed'}
"PASS $applied real processor profile changes and undo, $testCount CPU A/B/A trials, active scheme restored"
