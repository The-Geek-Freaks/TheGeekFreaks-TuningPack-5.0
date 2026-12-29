#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\Stability.ps1')
function MakeEvent($provider,$id,$code) {$e=[pscustomobject]@{ProviderName=$provider;Id=$id;TimeCreated=[datetime]'2026-01-01';Code=$code};$e|Add-Member ScriptMethod ToXml { '<Event><EventData><Data Name="BugcheckCode">'+$this.Code+'</Data></EventData></Event>' };$e}
$a=ConvertTo-TGFStabilityEvent (MakeEvent 'Microsoft-Windows-Kernel-Power' 41 0)
if($a.Meaning -notmatch 'nicht belegt'){throw 'Zero bugcheck incorrectly classified'}
$b=ConvertTo-TGFStabilityEvent (MakeEvent 'Microsoft-Windows-Kernel-Power' 41 123)
if($b.Meaning -notmatch 'Bugcheck-Code 0x0000007B'){throw 'Bugcheck missing'}
$c=ConvertTo-TGFStabilityEvent (MakeEvent 'Microsoft-Windows-WHEA-Logger' 19 0)
if($c.Meaning -notmatch 'korrigiert'){throw 'Corrected WHEA not identified'}
if(ConvertTo-TGFStabilityEvent (MakeEvent 'other' 41 0)){throw 'Unknown provider accepted'}
$event=[pscustomobject]@{Time=[datetime]::SpecifyKind([datetime]'2026-01-02T12:00:00',[DateTimeKind]::Utc);Id=41}
$lines=@('{"Success":true,"Action":"Apply","TweakId":"TGF-A","Timestamp":"2026-01-02T11:00:00Z"}','{"Success":true,"Action":"Apply","TweakId":"TGF-A","Timestamp":"2026-01-02T11:00:00Z"}','{"Success":true,"Action":"Apply","TweakId":"TGF-B","Timestamp":"2026-01-02T12:00:00Z"}','{"Success":true,"Action":"Apply","TweakId":"TGF-C","Timestamp":"2026-01-02T11:00:00"}','{')
$result=Compare-TGFStabilityJournal -Event $event -Lines $lines -Hours 6
if(-not $result.Success -or $result.Rows.Count -ne 1 -or $result.Rows[0].Id -ne 'TGF-A' -or $result.Warnings.Count -ne 2 -or $result.TimeLabel -notmatch 'Neustart'){throw 'Journal chronology or warnings incorrect'}
$stamp=ConvertTo-TGFJournalTime '/Date(1767351600000+0100)/';if($null -eq $stamp -or $stamp.ToUnixTimeMilliseconds() -ne 1767351600000){throw 'PS5 timestamp failed'}
$event.Time=[datetime]::SpecifyKind($event.Time,[DateTimeKind]::Unspecified)
if((Compare-TGFStabilityJournal -Event $event -Lines $lines).Success){throw 'Ambiguous event time accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\StabilityView.ps1')
if(-not (Show-TGFStability -SelfTest).Success){throw 'WPF failed'}
function Get-WinEvent {param([hashtable[]]$FilterHashtable,$MaxEvents,$ErrorAction)
    if($FilterHashtable.Count -ne 2 -or $MaxEvents -ne 500){throw 'Wrong bounds'}
    MakeEvent 'Microsoft-Windows-Kernel-Power' 41 0
    MakeEvent 'EventLog' 6008 0
}
$r=Get-TGFStabilityEvents
if(-not $r.Success -or $r.Rows.Count -ne 2 -or $r.Rows[1].Meaning -notmatch 'dasselbe Ereignis'){throw 'Missing double-report note'}
function Get-WinEvent {throw 'Access denied'}
if((Get-TGFStabilityEvents).Success){throw 'Reported a failed query as an empty result'}
'PASS event classification and WPF'
