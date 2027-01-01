#Requires -Version 5.1
# Run only in a dedicated, disposable TGF Windows guest. No real session or user plan is reused.
param([switch]$ConfirmDisposable)
$ErrorActionPreference='Stop'
if(-not $ConfirmDisposable -or $env:COMPUTERNAME -ne 'TGF5-LAB' -or $env:USERNAME -ne 'TGFTest'){throw 'Disposable TGF VM required'}
. (Join-Path $PSScriptRoot '..\src\core\PowerLab.ps1')
if(-not (Test-TGFPowerLabAdmin) -or (Test-Path -LiteralPath $script:TGFPowerLabSessionPath)){throw 'Requires elevated guest and clean session'}
Initialize-TGFPowerSession
$before=Get-TGFPowerLabActiveScheme
function Get-RequestCount {
    $q=Invoke-TGFPowerLabCommand @('/requests')
    if(-not $q.Success){throw $q.Output}
    return [regex]::Matches($q.Output,'TGF 5\.0\.1 - Awake').Count
}
if((Get-RequestCount) -ne 0){throw 'Another TGF request is active'}
$hold=Start-TGFPowerRequest -Minutes 1 -Display
try{
    $both=Get-RequestCount
    if(-not $hold.Active -or -not $hold.DisplayRequested -or $both -ne 2){throw "Display+system requests $both"}
}finally{$hold.Dispose();$hold.Dispose()}
if((Get-RequestCount) -ne 0){throw 'Power request not cleared after stop'}
$brief=[TGF.PowerSession]::new(4,$false)
try{
    $one=Get-RequestCount
    if(-not $brief.Active -or $brief.DisplayRequested -or $one -ne 1){throw "System requests $one"}
    Start-Sleep -Seconds 5
    if($brief.Active -or $brief.RemainingSeconds -ne 0 -or (Get-RequestCount) -ne 0){throw 'Expiry failed'}
}finally{$brief.Dispose()}
if((Get-TGFPowerLabActiveScheme) -ne $before){throw 'Power request changed the plan'}
$test=[guid]::NewGuid().ToString()
$copy=Invoke-TGFPowerLabCommand @('/duplicatescheme',$before,$test)
if(-not $copy.Success){throw $copy.Output}
try {
    $session=Start-TGFPowerLabPlanSession $before $test Idle 1
    try {
        $elapsed=[TGF.PowerSession]::IdleSeconds()
        if($elapsed -lt 0){throw 'Negative last input time'}
        foreach($seconds in 60,0,120) {
            $inputState=Resolve-TGFPowerLabChoice $session Unknown $seconds
            $result=Update-TGFPowerLabPlanSession $session $inputState
            $expected=if($seconds -ge 60){$test}else{$before}
            if(-not $result.Changed -or (Get-TGFPowerLabActiveScheme) -ne $expected){throw 'Idle change was not verified'}
        }
    }finally{$null=Stop-TGFPowerLabPlanSession $session}
    if((Get-TGFPowerLabActiveScheme) -ne $before -or (Test-Path -LiteralPath $script:TGFPowerLabSessionPath)){throw 'Plan session not restored'}
}finally{
    if((Get-TGFPowerLabActiveScheme) -eq $before){
        $removed=Invoke-TGFPowerLabCommand @('/delete',$test)
        if(-not $removed.Success -or $test -in @(Get-TGFPowerLabPlans | ForEach-Object {$_.Guid})){throw 'Test copy still exists'}
    }
}
'PASS powercfg system=1 display+system=2 stop=0 timeout=0, real idle counter, simulated idle thresholds, 3 real plan changes, restored'
