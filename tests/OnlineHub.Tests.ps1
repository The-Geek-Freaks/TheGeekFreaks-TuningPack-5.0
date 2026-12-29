#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\OnlineHub.ps1')
$realSecret=${function:New-TGFOnlineSecret};$secretA=& $realSecret;$secretB=& $realSecret
if($secretA -cnotmatch '^[0-9a-f]{64}$' -or $secretA -ceq $secretB){throw 'Random token generator invalid'}
if((Get-TGFOnlineSha256Hex 'abc') -cne 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'){throw 'SHA-256 incorrect'}
function Get-TGFTweakCatalog { $script:catalogReads++;@([pscustomobject]@{Id='TGF-OK-001';Quality=@{Blocked=$false}},[pscustomobject]@{Id='TGF-NO-001';Quality=@{Blocked=$true}}) }
function New-TGFOnlineSecret { 'b'*64 }
function Save-TGFOnlineToken {param($Id,$Token,$Payload) if($script:storageFailure){throw 'storage fail'};$script:saved=@{id=$Id;token=$Token;kind=$Payload.kind;alias=$Payload.alias}}
function Read-TGFOnlineToken {param($Id) if($Id -cne $script:saved.id){throw 'missing'};return $script:saved}
function Get-TGFOnlineTokenPath {param($Id) 'C:\mock\token'}
function Remove-Item {param($LiteralPath,$ErrorAction) $script:deleted=$true}
function Invoke-TGFOnlineTransport {
 param($Method,$Path,$Body)
 $script:requests++;$script:lastBody=$Body
 if($script:networkFailure){throw 'network fail'}
 switch -Wildcard ($Path) {
  '/share' {if(!$script:saved){throw 'Token not persisted before POST'};if($Body.deleteHash -cne (Get-TGFOnlineSha256Hex ('b'*64)) -or $Body.Contains('deleteToken')){throw 'Wrong deletion contract'};return [pscustomobject]@{ok=$true;id=(Get-TGFOnlineSha256Hex ('tgf5-id:'+$Body.deleteHash)).Substring(0,32)}}
  '/remove' {return [pscustomobject]@{ok=$true}}
  '/boards/*' {return [pscustomobject]@{ok=$true;rows=@($script:row | Select-Object *);}}
 }
 throw 'Unexpected request'
}
function MustFail([scriptblock]$Block){$failed=$false;try{& $Block}catch{$failed=$true};if(!$failed){throw 'Expected rejection'}}
$script:requests=0
$script:catalogReads=0
$p=New-TGFOnlinePayload -Kind profile -Alias 'Alex' -Score 0 -ProfileName 'Gaming' -ShareProfile -TweakIds @('TGF-OK-001') -CpuClass 'AMD' -GpuClass 'NVIDIA' -WindowsBuild '26100' -Runs 3
if($p.tweakIds.Count -ne 1 -or !$p.profileShared){throw 'Payload failed'}
MustFail { New-TGFOnlinePayload -Kind profile -Alias 'Alex' -Score 0 -WindowsBuild 26100 }
MustFail { New-TGFOnlinePayload -Kind profile -Alias 'Alex' -Score 0 -ProfileName 'Gaming' -ShareProfile -TweakIds @('TGF-NO-001') -WindowsBuild 26100 }
MustFail { New-TGFOnlinePayload -Kind profile -Alias 'Alex' -Score 0 -ProfileName 'Gaming' -ShareProfile -TweakIds @('TGF-OK-001','TGF-OK-001') -WindowsBuild 26100 }
MustFail { New-TGFOnlinePayload -Kind dns -Alias 'Alex' -Score 60001 -WindowsBuild 26100 }
MustFail { New-TGFOnlinePayload -Kind profile -Alias 'https://a' -Score 0 -ProfileName 'Gaming' -ShareProfile -TweakIds @('TGF-OK-001') -WindowsBuild 26100 }
MustFail { Send-TGFOnlineEntry -Payload $p }
MustFail { $bad=$p | Select-Object *; $bad.alias=@('Alex'); Send-TGFOnlineEntry -Payload $bad -Confirmed }
if($script:requests){throw 'Unconfirmed call reached network'}
$script:storageFailure=$true;MustFail {Send-TGFOnlineEntry -Payload $p -Confirmed};if($script:requests){throw 'POST after storage failure'};$script:storageFailure=$false
$script:networkFailure=$true;MustFail {Send-TGFOnlineEntry -Payload $p -Confirmed};if(!$script:saved -or $script:requests -ne 1){throw 'Uncertain send did not preserve token'};$script:networkFailure=$false
$result=Send-TGFOnlineEntry -Payload $p -Confirmed
if(!$result.Success -or $result.PSObject.Properties.Name -contains 'deleteToken' -or $script:saved.token -cne ('b'*64) -or $script:saved.id -cne $result.Id){throw 'Token result incorrect'}
$r=[ordered]@{id=('c'*32);kind=$p.kind;alias=$p.alias;date='2026-12-28T10:00:00Z';rank=1;score=$p.score;profileName=$p.profileName;profileShared=$true;tweakIds=@($p.tweakIds);cpuClass=$p.cpuClass;gpuClass=$p.gpuClass;windowsBuild=$p.windowsBuild;runs=$p.runs;provider=$p.provider}
$script:row=[pscustomobject]$r
$beforeReads=$script:catalogReads
$rows=@(Get-TGFOnlineBoard -Kind profile -Period week -Limit 5)
if($script:catalogReads -ne $beforeReads+1 -or $rows.Count -ne 1 -or $rows[0].ProfileUnavailable -or (ConvertTo-TGFOnlineProfile $rows[0]).tweaks[0] -cne 'TGF-OK-001'){throw 'Board/profile conversion failed'}
$script:row.tweakIds=@('TGF-NO-001');$rows=@(Get-TGFOnlineBoard -Kind profile -Period week -Limit 5);if(!$rows[0].ProfileUnavailable){throw 'Blocked profile not marked'};MustFail {ConvertTo-TGFOnlineProfile $rows[0]}
$script:row.tweakIds=@('TGF-UNKNOWN-001');$rows=@(Get-TGFOnlineBoard -Kind profile -Period week -Limit 5);if(!$rows[0].ProfileUnavailable){throw 'Unknown profile not marked'};MustFail {ConvertTo-TGFOnlineProfile $rows[0]}
$script:row=@($script:row,($r | ForEach-Object {[pscustomobject]$_}))
$beforeReads=$script:catalogReads;$rows=@(Get-TGFOnlineBoard -Kind profile -Period week -Limit 5);if($rows.Count -ne 2 -or $script:catalogReads -ne $beforeReads+1 -or !$rows[0].ProfileUnavailable -or $rows[1].ProfileUnavailable){throw 'Mixed list or catalog cache failed'}
$script:row=$script:row[0]
$script:row.tweakIds=@('TGF-OK-001')
$script:row.date='not-a-date';MustFail {Get-TGFOnlineBoard -Kind profile -Period week -Limit 5};$script:row.date='2026-12-28T10:00:00Z'
MustFail {Remove-TGFOnlineEntry -Id $result.Id}
$removed=Remove-TGFOnlineEntry -Id $result.Id -Confirmed
if(!$removed.Success -or !$script:deleted -or $script:lastBody.deleteToken -cne ('b'*64)){throw 'Remove failed'}
'PASS payload, guarded transport, blocked IDs, board, profile and removal (all mocked)'
