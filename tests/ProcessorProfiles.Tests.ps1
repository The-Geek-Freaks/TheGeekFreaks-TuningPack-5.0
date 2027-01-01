#Requires -Version 5.1
# Mock only the hardware boundary. No power plans, CPU load or filesystem changes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\Experiment.ps1')
$script:scheme='44444444-4444-4444-4444-444444444444'
$script:original=@{Minimum=5;Maximum=100;Boost=2;Unparked=100;ParkingLimit=100;Preference=33}
$script:mock=$script:original.Clone()
$script:pending=$null;$script:supply='AC';$script:mode='AC';$script:writes=@();$script:failure='';$script:calls=0
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized {param([scriptblock]$Operation) & $Operation}
function Get-TGFPowerExtraPlan {$script:scheme}
function Activate-TGFPowerExtraPlan {param($Plan) Confirm-TGFPowerExtraPlan $Plan}
function Get-TGFProcessorSupply {$script:supply}
function Get-TGFProcessorValue {param($Scheme,$Mode,$Key) if($Mode -ne $script:mode){throw 'Wrong AC/DC path'};$script:mock[$Key]}
function Set-TGFProcessorValue {
    param($Scheme,$Mode,$Key,$Value)
    if(-not $script:pending -or $Scheme -ne $script:scheme -or $Mode -ne $script:mode){throw 'Unprotected or misdirected write'}
    if($script:failure -eq 'partial' -and $Key -eq 'Boost'){$script:failure='';throw 'Write interrupted'}
    $script:mock[$Key]=$Value
    $script:writes+=$Key
    if($script:mock.Minimum -gt $script:mock.Maximum){throw 'Bounds crossed'}
}
function Save-TGFTrialState {param($Trial) if($script:pending){throw 'Recovery overwritten'};$script:pending=$Trial|ConvertTo-Json -Depth 6}
function Test-Path {param($LiteralPath,$PathType) $LiteralPath -eq $script:TrialFile -and $null -ne $script:pending}
function Get-Content {param($LiteralPath,$Encoding,[switch]$Raw,$ErrorAction) if($LiteralPath -ne $script:TrialFile){throw 'Wrong path'};$script:pending}
function Remove-Item {param($LiteralPath,$ErrorAction) if($LiteralPath -ne $script:TrialFile){throw 'Wrong recovery'};$script:pending=$null}
function Test-CPUBenchmark {
    param($Duration,$Workers,$CancelState)
    $script:calls++
    if($CancelState.Phase -eq 'B'){
        switch($script:failure){
            'cancel' {$CancelState.CancelRequested=$true}
            'external' {$script:mock.Boost=1}
            'supply' {$script:supply='DC'}
            'invalid' {return @{Score=[double]::NaN;SingleThread=22;MultiThread=33}}
        }
    }
    $score=if($Duration -eq 1){7}elseif($CancelState.Phase -eq 'B'){120}else{100}
    return @{Score=$score;SingleThread=$score/2;MultiThread=$score*3}
}
function Assert-Clean {
    if($script:pending){throw 'Recovery left pending'}
    foreach($k in $script:original.Keys){if($script:mock[$k] -ne $script:original[$k]){throw "Not restored: $k"}}
}
function Expect-Failure([scriptblock]$Action,[string]$Reason){
    try{& $Action | Out-Null}catch{if($_.Exception.Message -like $Reason){return};throw}
    throw "Accepted unexpected operation $Reason"
}
foreach($supply in 'AC','DC'){
    $script:mode=$supply
    foreach($name in $script:ProcessorPresets.Keys){
        $script:calls=0
        $record=New-TGFProcessorRecord (Get-TGFProcessorSnapshot $supply) $name
        $r=Invoke-TGFProcessorProfile $record @{} 5
        if($r.Delta -ne 20 -or $r.B.Median -ne 120 -or $r.B.Samples.Count -ne 5 -or $r.SingleThread.A.Min -ne 50 -or
           $r.MultiThread.B.Max -ne 360 -or $script:calls -ne 18 -or -not $r.Restored -or $r.Drift -ne 0){throw 'Wrong trial or included warmup'}
        Assert-Clean
        $record.Kind='Apply'
        $kept=Invoke-TGFProcessorProfile $record
        if(-not $kept.Applied -or -not $script:pending -or $script:calls -ne 18){throw 'Apply did not keep state'}
        Expect-Failure {Invoke-TGFProcessorProfile $record} '*Sicherung*'
        Restore-TGFTrial
        Assert-Clean
    }
}
$script:mode=$script:supply='AC'
$record=New-TGFProcessorRecord (Get-TGFProcessorSnapshot) Quiet
foreach($fail in 'partial','cancel','supply','invalid'){
    $script:failure=$fail
    $reason=@{partial='Write interrupted';cancel='*Abgebrochen*';supply='*Akkubetrieb*';invalid='*CPU-Messung*'}[$fail]
    Expect-Failure {Invoke-TGFProcessorProfile $record} $reason
    $script:supply='AC'
    Assert-Clean
}
$script:failure='external'
Expect-Failure {Invoke-TGFProcessorProfile $record} '*Externe*'
if(-not $script:pending -or $script:mock.Boost -ne 1 -or $script:mock.Preference -ne 33 -or $script:mock.Maximum -ne 100){throw 'Wrong conflict handling'}
$script:mock.Boost=0;Restore-TGFTrial;Assert-Clean
$script:failure=''
$record.Target.Unparked=112
Expect-Failure {Invoke-TGFProcessorProfile $record} '*Ungültiger*'
Assert-Clean
$script:mock.ParkingLimit=50;$script:mock.Unparked=25
Expect-Failure {New-TGFProcessorRecord (Get-TGFProcessorSnapshot) Responsive} '*Parkgrenze*'
$script:mock=$script:original.Clone()
$script:mock.Minimum=95
$r=New-TGFProcessorRecord (Get-TGFProcessorSnapshot) Quiet
$null=Invoke-TGFProcessorProfile $r
if($script:mock.Minimum -ne 95 -or $script:mock.Maximum -ne 100){throw 'Wrong restoration order'}
$script:mock.Minimum=5
$custom=@{Minimum=10;Maximum=95;Boost=1;Unparked=50;Preference=25}
$manual=New-TGFProcessorRecord (Get-TGFProcessorSnapshot) Custom $custom
$script:mock.Minimum=15
Expect-Failure {Invoke-TGFProcessorProfile $manual} '*zwischenzeitlich*'
$script:mock.Minimum=5
$null=Invoke-TGFProcessorProfile $manual
Assert-Clean
$flat=@{Min=100;Median=100;Max=100}
if((Compare-TGFTrialPhases $flat @{Min=110;Median=120;Max=132} $flat).Interpretation -notlike '*Streuung*'){throw 'Spread mistaken for gain'}
if((Compare-TGFTrialPhases $flat @{Min=101;Median=101;Max=101} $flat).Interpretation -notlike '*2 %*'){throw 'Tiny change oversold'}
if((Compare-TGFTrialPhases $flat @{Min=120;Median=120;Max=120} @{Min=110;Median=110;Max=110}).Interpretation -notlike '*weichen*'){throw 'Baseline drift ignored'}
'PASS 6 processor presets on AC/DC, custom values, verified restoration, warmups, single/multi, cancellation, partial failure, conflicts and drift'
