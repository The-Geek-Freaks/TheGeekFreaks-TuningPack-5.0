#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
. (Join-Path $root 'src\core\Experiment.ps1')
. (Join-Path $root 'src\core\TrialReports.ps1')
$path=Join-Path $env:TEMP ('TGF-Read-'+[guid]::NewGuid().ToString('N')+'.json')
function Write-Case($data){
    [IO.File]::WriteAllText($path,($data|ConvertTo-Json -Depth 10),[Text.UTF8Encoding]::new($false))
}
function Assert-InvalidCase($data){
    Write-Case $data
    try{$null=Read-TGFTrialReport $path}catch{return}
    throw 'Invalid CPU input was accepted'
}
function New-TestSeries {
    @{A=@{Samples=@(102,98,100);Median=5};B=@{Samples=@(119,121,120)};Control=@{Samples=@(102,100,98)};Delta=-900;Interpretation='Untrusted text'}
}
try{
    $guid=[guid]::NewGuid().ToString()
    $data=New-TestSeries
    $data.Trial=@{Version=1;Setting='Maximum';Scheme=$guid;Original=100;Target=80}
    $data.Restored=$true
    Write-Case $data
    $legacy=Read-TGFTrialReport $path
    if($legacy.Score.Delta -ne 20 -or $legacy.Score.A.Median -ne 100 -or $legacy.Preset -ne 'Maximum' -or $legacy.Workers){throw 'Legacy import failed'}
    $snapshot=@{Scheme=$guid;Mode='AC';Data=@{Minimum=5;Maximum=100;Boost=2;Unparked=10;Preference=50;ParkingLimit=100}}
    $data.Trial=New-TGFProcessorRecord $snapshot Quiet
    $data.SingleThread=New-TestSeries
    $data.MultiThread=New-TestSeries
    $data.MultiThread.B.Samples=@(81.0,80.0,79.8)
    $data.Schema='TGF-CPU-ABA/2'
    $data.Workers=4
    $data.SamplesPerPhase=3
    $data.SecondsPerStage=2
    $data.WarmupSecondsPerStage=1
    $data.CompletedUtc=[datetime]::UtcNow.ToString('o')
    Write-Case $data
    $fresh=Read-TGFTrialReport $path
    if($fresh.Score.Delta -ne 20 -or $fresh.SingleThread.Delta -ne 20 -or $fresh.MultiThread.Delta -ne -20 -or
       $fresh.MultiThread.B.Min -ne 79.8 -or $fresh.Preset -ne 'Quiet' -or $fresh.Score.Interpretation -eq 'Untrusted text'){throw 'CPU recalculation failed'}
    . (Join-Path $root 'src\gui\TrialReportsView.ps1')
    Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
    $null=[Reflection.Assembly]::LoadFrom((Join-Path $root 'TGF5.exe'))
    [TgfLanguage]::Attach()
    foreach($code in 'en','de'){
        [TgfLanguage]::Override($code)
        $label=Show-TGFTrialComparison -Paths @($path) -SelfTest
        if($label -cne @{'de'='CPU-Messreihen im Vergleich';'en'='CPU trial comparison'}[$code]){throw 'Wrong language in trial window'}
    }
    foreach($bad in -1,0,'100',$null,@(99,98)){
        $data.B.Samples=@(119,$bad,120)
        Assert-InvalidCase $data
    }
    $data.B.Samples=@(119,121,120)
    foreach($key in 'CompletedUtc','Schema','Workers','SamplesPerPhase','Restored','MultiThread','Trial'){
        $copy=$data.Clone()
        $copy[$key]='false'
        Assert-InvalidCase $copy
    }
    $data.Trial.Target.Boost=6
    Assert-InvalidCase $data
    [IO.File]::WriteAllText($path,' '*65537)
    try{$null=Read-TGFTrialReport $path;throw 'Accepted oversized report'}catch{if($_.Exception.Message -ne 'Ungültige Dateigröße.'){throw}}
}finally{if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path}}
'PASS CPU reports, legacy exports, recomputed scores and invalid input'
