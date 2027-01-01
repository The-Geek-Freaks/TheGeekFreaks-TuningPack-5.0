$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\src\core\TGFMousePlugin.ps1"
$owned=Join-Path ([IO.Path]::GetTempPath()) ('tgf-mouse-test-'+[guid]::NewGuid().ToString('N'));[void][IO.Directory]::CreateDirectory($owned)
$script:TGFMousePluginJournal=Join-Path $owned 'pending.json'
function Invoke-TGFSerialized {param([scriptblock]$Operation) & $Operation}
$script:fake=[pscustomobject]@{Speed=12;Mouse=@(6,10,1)}
function Get-TGFMousePluginState {return [pscustomobject]@{Speed=$script:fake.Speed;Mouse=@($script:fake.Mouse)}}
function Set-TGFMousePluginState {param($State,$Expected) $script:fake=[pscustomobject]@{Speed=[int]$State.Speed;Mouse=@($State.Mouse)}}
try {
 $p=Invoke-TGFMousePlugin -Mode Preview -Speed 10 -Acceleration Off -Language en
 if(-not $p.Success -or -not $p.CanApply -or $p.State.Speed -ne 12){throw 'Preview failed'}
 $script:fake.Speed=13
 $stale=Invoke-TGFMousePlugin -Mode Apply -Speed 10 -Acceleration Off -Stamp $p.Stamp -Confirmed -Language en
 if($stale.Success -or (Test-Path -LiteralPath $script:TGFMousePluginJournal)){throw 'Stale preview accepted'}
 $script:fake.Speed=12
 $r=Invoke-TGFMousePlugin -Mode Apply -Speed 10 -Acceleration Off
 if($r.Success -or $script:fake.Speed -ne 12){throw 'Confirmation bypass'}
 $r=Invoke-TGFMousePlugin -Mode Apply -Speed 10 -Acceleration Off -Stamp $p.Stamp -Confirmed
 if(-not $r.Success -or $script:fake.Speed -ne 10 -or ($script:fake.Mouse -join ',') -ne '6,10,0'){throw "Apply failed: $($r.Message)"}
 $script:fake.Speed=11;$r=Invoke-TGFMousePlugin -Mode Undo -Confirmed
 if($r.Success -or -not (Test-Path -LiteralPath $script:TGFMousePluginJournal)){throw 'External conflict not blocked'}
 $script:fake.Speed=10;$r=Invoke-TGFMousePlugin -Mode Undo -Confirmed
 if(-not $r.Success -or $script:fake.Speed -ne 12 -or ($script:fake.Mouse -join ',') -ne '6,10,1'){throw "Undo failed: $($r.Message)"}
 'PASS mocked mouse preview, confirmation, apply, conflict and exact undo'
}finally{if((Split-Path $owned -Leaf) -match '^tgf-mouse-test-[0-9a-f]{32}$'){Remove-Item -LiteralPath $owned -Recurse -Force}}