$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TGFCommunityStats.ps1')
function Get-TGFOnlineBoard {param($Kind,$Period,$Limit,[ref]$Skipped) if($Kind -eq 'cpu'){throw 'offline'};if($Kind -eq 'dns'){return @([pscustomobject]@{score=20},[pscustomobject]@{score=10})};return @()}
$r=Get-TGFCommunityStatistics -Period all
if($r.Rows.Count -ne 4 -or $r.Rows[1].Success -or $r.Rows[2].Best -ne 10 -or $r.Rows[2].Average -ne 15 -or $r.Rows[0].Count -ne 0 -or $null -ne $r.Rows[0].Average){throw 'Aggregation failed'}
. (Join-Path $PSScriptRoot '..\src\gui\CommunityStatsView.ps1')
$r=Show-TGFCommunityStats -SelfTest;if(!$r.Success){throw 'Offline WPF selftest failed'}
'PASS mocked statistics, DNS ordering, empty/error, offline WPF'
