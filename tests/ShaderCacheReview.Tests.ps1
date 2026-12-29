#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ShaderCacheReview.ps1')
$script:mockItems=@([pscustomobject]@{Name='folder\cache.bin';Length=5;ModifiedUtc=12345678;Hash=('A'*64)})
$script:mockBackup=$null;$script:source=$true;$script:saved=$false;$script:conflict=$false;$script:fail=$false
function Get-TGFShaderFiles {return $script:mockItems}
function Get-TGFShaderBackup {return $script:mockBackup}
function Save-TGFShaderBackup {param($Record) if($script:mockBackup){throw 'duplicate'};$script:mockBackup=$Record}
function Remove-TGFShaderBackup {$script:mockBackup=$null}
function Initialize-TGFShaderQuarantine {param($Record)}
function Invoke-TGFShaderMoves {param($Record,[switch]$Undo)
 if($Undo){if($script:conflict){throw 'Zieldatei existiert bereits.'};if($script:saved){$script:saved=$false;$script:source=$true};return 1}
 $script:source=$false;$script:saved=$true;if($script:fail){throw 'Simulierter Teilfehler'};return 1
}
$id='TGF-DX-006'
$p=Invoke-TGFShaderCacheReview -Id $id -Action Preview
if(-not $p.Success -or -not $p.CanApply -or -not $p.Stamp){throw ('Preview failed '+($p|Out-String))}
$r=Invoke-TGFShaderCacheReview -Id $id -Action Apply -Confirmed -Stamp 'stale';if($r.Success -or $script:mockBackup){throw 'Stale stamp accepted'}
$r=Invoke-TGFShaderCacheReview -Id $id -Action Apply -Confirmed -Stamp $p.Stamp;if(-not $r.Success -or -not $r.HasBackup -or -not $script:saved){throw 'Apply failed'}
$p=Invoke-TGFShaderCacheReview -Id $id -Action Preview;if($p.CanApply -or -not $p.HasBackup){throw 'Repeat allowed'}
$script:conflict=$true;$r=Invoke-TGFShaderCacheReview -Id $id -Action Undo -Confirmed -Stamp $p.Stamp;if($r.Success -or -not $script:mockBackup){throw 'Conflict erased backup'}
$script:conflict=$false;$p=Invoke-TGFShaderCacheReview -Id $id -Action Preview;$r=Invoke-TGFShaderCacheReview -Id $id -Action Undo -Confirmed -Stamp $p.Stamp;if(-not $r.Success -or $script:mockBackup -or -not $script:source){throw 'Undo failed'}
$p=Invoke-TGFShaderCacheReview -Id $id -Action Preview;$script:fail=$true;$r=Invoke-TGFShaderCacheReview -Id $id -Action Apply -Confirmed -Stamp $p.Stamp
if($r.Success -or -not $r.HasBackup -or -not $script:saved){throw 'Partial backup lost'}
$script:fail=$false;$p=Invoke-TGFShaderCacheReview -Id $id -Action Preview;$r=Invoke-TGFShaderCacheReview -Id $id -Action Undo -Confirmed -Stamp $p.Stamp;if(-not $r.Success -or -not $script:source){throw 'Partial recovery failed'}
'PASS mock quarantine, stale stamp, repeated apply, conflict and partial recovery'
