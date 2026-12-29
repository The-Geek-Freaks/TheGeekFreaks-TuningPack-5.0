# Read-only in-memory tests, no journal or machine changes.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\SessionRollback.ps1')
function E($id,$action,$session,$success=$true) {
    @{ TweakId=$id; Action=$action; SessionId=$session; Success=$success; Timestamp='2026-01-01T00:00:00Z' } | ConvertTo-Json -Compress
}
$lines=@((E 'old' 'Apply' 'A'), (E 'one' 'Apply' 'B'), (E 'two' 'Apply' 'B'), (E 'one' 'Apply' 'B'), (E 'ignored' 'Apply' 'B' $false))
$r=ConvertFrom-TGFSessionJournal $lines
if (-not $r.Success -or $r.SessionId -ne 'B' -or ($r.Ids -join ',') -ne 'one,two' -or $r.Count -ne 2) { throw 'Latest batch or reverse order failed' }
$r=ConvertFrom-TGFSessionJournal ($lines + @((E 'one' 'Undo' $null), (E 'two' 'Undo' $null)))
if (-not $r.Success -or $r.SessionId -ne 'B' -or $r.Count -ne 0) { throw 'Undone batch fell back to old batch' }
$r=ConvertFrom-TGFSessionJournal ($lines + @((E 'one' 'Apply' $null)))
if (($r.Ids -join ',') -ne 'two') { throw 'Later non-session apply was incorrectly included' }
$r=ConvertFrom-TGFSessionJournal ($lines + @('{'))
if ($r.Success -or $r.Count -ne 0 -or -not $r.Error) { throw 'Corrupt final entry should fail closed' }
$r=ConvertFrom-TGFSessionJournal @((E 'a' 'Apply' 'A'), (E 'b' 'Apply' 'B'), (E 'c' 'Apply' 'A'))
if ($r.SessionId -ne 'A' -or ($r.Ids -join ',') -ne 'c,a') { throw 'Interleaved batches failed' }
'PASS latest session, reverse order, interleaving, undo, repeat and corrupt tail'
