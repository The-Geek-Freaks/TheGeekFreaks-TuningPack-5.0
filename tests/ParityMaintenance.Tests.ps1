#Requires -Version 5.1
# Parser, in-memory hosts plans and mocked process calls only.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src\core'
. (Join-Path $root 'ParityHosts.ps1')
. (Join-Path $root 'ParityMaintenance.ps1')
Add-Type -Path (Join-Path $root 'TempCleanup.cs') -ErrorAction Stop
$domains=@(Get-TGFAnalyticsDomains)
if($domains.Count -ne 595 -or ($domains|Where-Object {$_ -notlike '*.adobestats.io'})){throw 'Invalid domain list'}
$original=[Text.Encoding]::ASCII.GetBytes(('127.0.0.1 localhost '+$domains[0]+' # own'))
$p=Get-TGFAnalyticsPlan $original $domains
if($p.Active -or $p.Count -ne 594 -or $p.Digest -ne (Get-TGFHostsDigest $original)){throw 'Existing entry not preserved'}
$with=[byte[]]($original+$p.Append)
$q=Get-TGFAnalyticsPlan $with $domains
if(!$q.Active -or (Get-TGFHostsDigest $q.Before) -ne $p.Digest){throw 'Restore plan'}
foreach($wrong in @([byte[]]($with+65),[byte[]](64,0),[byte[]](42,0,43))){
 $failed=$false;try{$null=Get-TGFAnalyticsPlan $wrong $domains}catch{$failed=$true}
 if(!$failed){throw 'Foreign edit or UTF16 accepted'}
}
$empty=Get-TGFAnalyticsPlan ([byte[]]@()) $domains
if($empty.Count -ne 595){throw 'Empty input'}
$steps=@(Get-TGFComponentSteps 'Bereinigung mit ResetBase')
if($steps.Count -ne 2 -or $steps[0].Arguments -notmatch 'VERYLOWDISK' -or $steps[1].Arguments -notmatch 'StartComponentCleanup /ResetBase /NoRestart'){throw 'Full sequence'}
$script:starts=0
function Test-Path {param($LiteralPath,$PathType) $true}
function Assert-TGFWriteAccess {}
function Start-TGFComponentStep {param($Step) $script:starts++;$script:exit}
$script:exit=0
$preview=Invoke-TGFComponentCleanup -Action Preview -Option 'Bereinigung mit ResetBase'
if(!$preview.Success -or $preview.Changed -or $script:starts){throw 'Preview mutated'}
$stopped=$false;try{$null=Invoke-TGFComponentCleanup -Action Apply -Option 'Bereinigung mit ResetBase'}catch{$stopped=$true}
if(!$stopped -or $script:starts){throw 'Missing consent'}
$script:exit=5
$r=Invoke-TGFComponentCleanup -Action Apply -Option 'Bereinigung mit ResetBase' -Confirmed
if($r.Success -or $script:starts -ne 1){throw 'Cleanup did not stop'}
$script:exit=0
$r=Invoke-TGFComponentCleanup -Action Apply -Option 'Bereinigung mit ResetBase' -Confirmed
if(!$r.Success -or $script:starts -ne 3){throw 'Cleanup did not complete'}
$stopped=$false;try{$null=Invoke-TGFTempSweep -Action Apply -Option 'Beide Temp-Ordner endgültig leeren' -Confirmed}catch{$stopped=$true}
if(!$stopped){throw 'Missing temp preview token'}
'PASS disk cleanup, consent, stop on failure, temp boundary, hosts allowlist, rollback and conflict'
