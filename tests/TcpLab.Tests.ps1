#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TcpLab.ps1')
$de=@('Autom. Abstimmungsgrad Empfangsfenster : normal','ECN-Funktion : disabled','RFC 1323-Zeitstempel : allowed','Zustand der empfangsseitigen Skalierung : enabled','Zustand der Empfangssegmentzusammenfügung : enabled')
$en=@('Receive Window Auto-Tuning Level : restricted','ECN Capability : enabled','RFC 1323 Timestamps : disabled','Receive-Side Scaling State : enabled','Receive Segment Coalescing State : enabled')
if((ConvertFrom-TGFTcpLabGlobal $de Timestamps) -cne 'allowed' -or (ConvertFrom-TGFTcpLabGlobal $en AutoTuning) -cne 'restricted'){throw 'Localized parser failed'}
$mojibake=[Console]::OutputEncoding.GetString([Text.Encoding]::UTF8.GetBytes($de[-1]))
if((ConvertFrom-TGFTcpLabGlobal @($mojibake) Rsc) -cne 'enabled'){throw 'UTF8/OEM RSC failed'}
foreach($pair in @(@('Pacing','Schrittsteuerungsprofil : slowstart','slowstart'),@('NonSack','Nicht-SACK-RTT-Widerstandsfähigkeit : disabled','disabled'),@('SynRetries','Max SYN Retransmissions : 4','4'),@('Uro','Status der Empfangsverschiebung : disabled','disabled'),@('Uso','Sendeabladestatus : enabled','enabled'))){
 if((ConvertFrom-TGFTcpLabGlobal @($pair[1]) $pair[0]) -cne $pair[2]){throw "Localized parser failed $($pair[0])"}
}
foreach($bad in @(@('ECN-Funktion : disabled','ECN-Funktion : enabled'),@('ECN-Funktion : unknown'),@('Other : disabled'))){
 $failed=$false;try{$null=ConvertFrom-TGFTcpLabGlobal $bad Ecn}catch{$failed=$true};if(!$failed){throw 'Ambiguous value accepted'}
}
$script:value='normal';$script:backup=$null;$script:writes=0
function Get-TGFTcpLabState([string]$Key) {$script:value}
function Set-TGFTcpLabState([string]$Key,[string]$Value) {$script:writes++;$script:value=$Value}
function Read-TGFTcpLabBackup([string]$Key) {$script:backup}
function Save-TGFTcpLabBackup($Record) {$script:backup=$Record}
function Remove-TGFTcpLabBackup([string]$Key) {$script:backup=$null}
function Assert-TGFTcpLabAdmin {}
$params=@{Key='AutoTuning';Value='restricted'}
$p=Invoke-TGFTcpLabOption @params
if(!$p.Success -or !$p.CanApply -or !$p.Stamp){throw "Preview failed: $($p.Message)"}
$a=Invoke-TGFTcpLabOption @params -Action Apply -Confirmed -Stamp $p.Stamp
if(!$a.Success -or !$a.Changed -or $script:value -cne 'restricted' -or !$script:backup){throw "Apply failed: $($a.Message)"}
$p=Invoke-TGFTcpLabOption @params
if(!$p.HasBackup -or $p.CanApply){throw 'Backup not shown'}
$script:value='experimental'
$a=Invoke-TGFTcpLabOption @params -Action Undo -Confirmed -Stamp $p.Stamp
if($a.Success -or $script:writes -ne 1 -or !$script:backup){throw 'Stale stamp accepted'}
$p=Invoke-TGFTcpLabOption @params
$a=Invoke-TGFTcpLabOption @params -Action Undo -Confirmed -Stamp $p.Stamp
if($a.Success -or $script:writes -ne 1 -or !$script:backup){throw 'External state overwritten'}
$script:value='restricted';$p=Invoke-TGFTcpLabOption @params
$a=Invoke-TGFTcpLabOption @params -Action Undo -Confirmed -Stamp $p.Stamp
if(!$a.Success -or $script:value -cne 'normal' -or $script:backup){throw "Undo failed: $($a.Message)"}
$noop=Invoke-TGFTcpLabOption -Key AutoTuning -Value normal
if(!$noop.Success -or $noop.CanApply){throw 'No-op incorrectly offered'}
'PASS TcpLab: DE/EN parser, unknown/duplicate, preview, apply, conflict, undo and no-op (mocks)'
