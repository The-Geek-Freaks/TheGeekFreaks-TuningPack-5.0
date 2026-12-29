#Requires -Version 5.1
# All inputs are hand-built in memory. Never launch a game, apply an option or access a real profile.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
$engine=Join-Path $root 'core\GameTrials.ps1'
$view=Join-Path $root 'gui\GameTrialsView.ps1'
foreach ($file in $engine,$view) {
    $source=Get-Content $file -Encoding UTF8 -Raw
    if($source -match 'Start-Process|Process\]::Start|Invoke-Expression|Start-TGFGameBoost|Start-TGFGameTrial\b|Invoke-TGFGameTrialPhase'){throw 'Offline game reports must not start another application'}
}
. $engine
foreach($id in $script:TGFGameSwitches.Keys){
    $json='{"name":"'+$id+'","type":"bool","value":true,"default_value":false}'
    $match=Get-TGFGameSettingMatch $json $id
    if($match.Value -cne 'true' -or $json.Substring($match.Index,$match.Length) -cne 'true'){throw 'Unexpected setting offset'}
    $rejected=$false
    try { $null=Get-TGFGameSettingMatch ($json+$json) $id }catch{$rejected=$true}
    if(-not $rejected){throw 'Ambiguous property was accepted'}
}
function New-TestRun([string]$name,[int]$fps,[bool]$reflections){
    [pscustomobject]@{Run=$name;Fps=$fps;OneLow=67;TailLow=45;P99Ms=13;AboveBudgetPct=10;Frames=5900;BudgetFps=60;DurationSec=65;Settings=[pscustomobject]@{rayTracedReflections=$reflections;renderWidth=1920;renderHeight=1080}}
}
$a=New-TestRun 'A' 80 $true
$b=New-TestRun 'B' 91 $false
$c=New-TestRun 'C' 82 $true
$result=Compare-TGFGameBenchmarks $a $b $c
if($result.Metrics[0].DeltaPct -ne 12.35 -or $result.Metrics[0].Baseline -ne 81 -or $result.Metrics[0].Signal -ne 'Besser' -or $result.Metrics[2].Signal -ne 'Offen'){throw 'Unexpected offline comparison'}
$b.Settings.rayTracedReflections=$true
if ((Compare-TGFGameBenchmarks $a $b $c).Metrics[0].Signal -ne 'Offen'){throw 'Claimed a benefit without an identified graphics change'}
$b.Settings.rayTracedReflections=$false
$c.Fps=100
if ((Compare-TGFGameBenchmarks $a $b $c).Metrics[0].Signal -ne 'Offen'){throw 'Excessive baseline drift accepted'}
$c.Fps=82
foreach($case in @('order','duplicate','target','resolution','missing','length')){
    $x=New-TestRun 'B' 91 $false
    switch ($case) {
        'order' {$x.Run='D'} 'duplicate' {$x.Run='A'} 'target' {$x.BudgetFps=120}
        'resolution' {$x.Settings.renderWidth=2560} 'missing' {$x.Settings.PSObject.Properties.Remove('renderHeight')}
        'length' {$x.DurationSec=12}
    }
    $rejected=$false
    try {$null=Compare-TGFGameBenchmarks $a $x $c} catch {$rejected=$true}
    if(-not $rejected){throw "Mismatched reports accepted $case"}
}
. $view
if(-not (Show-TGFGameTrials -SelfTest).Success){throw 'WPF self-test failed'}
'PASS offline comparison, drift, target, settings isolation, no game launcher, WPF'
