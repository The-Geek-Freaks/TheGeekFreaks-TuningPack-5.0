#Requires -Version 5.1
# Only synthetic inventories. Every OS read, write, and native repair command is stubbed.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src\core'
. (Join-Path $root 'ParityFeatures.ps1')
. (Join-Path $root 'AdapterRepair.ps1')
function Assert-TGFWriteAccess {}
function Test-TGFParityNoLink {param($Path)}
function Get-TGFAdapterRepairLast {param($Directory) $script:last}
function Get-TGFAdapterRepairInventory {
 [pscustomobject][ordered]@{
  Format='tgf-network-v1';Boot=$script:boot;Remote=$script:remote;VirtualCount=$script:virtual
  Adapters=@([pscustomobject][ordered]@{
   Device=$script:device;Name='Ethernet';Up=$true;Dhcp=$script:dhcp;Manual=$script:manual;CustomDns=$script:custom
   Gateways=$script:gateway;Addresses=@('192.0.2.2');Dns=@('192.0.2.3')
  })
 }
}
function Save-TGFAdapterRepairInventory {
 param($Directory,$Inventory)
 $script:saved=$Inventory
 if($script:blockSnapshot){throw 'Simulated inventory failure'}
 @{Path='C:\TGF-Fixture\adapter.json';Hash='2'*64}
}
function Write-TGFAdapterRepairFile {
 param($Path,$Data)
 if($Path -cne 'C:\TGF-Fixture\adapter.json.accepted'){throw 'Unexpected marker path'}
 $script:accepted=[Text.Encoding]::ASCII.GetString($Data)
}
function Invoke-TGFParityNative {param($Executable,$Arguments)
 if($Executable -cne 'netsh.exe' -or ($Arguments -join ' ') -cne 'winsock reset'){throw 'Unexpected native command'}
 $script:steps+='winsock';@{ExitCode=$script:wsExit}
}
function Invoke-TGFAdapterReinstallNative {$script:steps+='rebuild';@{Code=$script:nativeExit}}
function Reset-Fixture {
 $script:steps=@();$script:last=$null;$script:device='NIC-A';$script:boot='639342197863667259'
 $script:dhcp=$true;$script:remote=$false;$script:manual=$false;$script:virtual=0;$script:custom=$false
 $script:gateway=@('192.0.2.1');$script:wsExit=0;$script:nativeExit=0;$script:accepted=''
}
function Assert-Blocked($params) {
 $failed=$false
 try{$out=Invoke-TGFAdapterRepair @params;$failed=!$out.Success}catch{$failed=$true}
 if(!$failed -or $script:steps.Count){throw 'Unsafe or stale request was not blocked'}
}
# No Windows operations may run until the inventory has been saved.
Reset-Fixture
$basic='TCP/IP zurücksetzen';$both='Winsock und TCP/IP zurücksetzen'
$p=Invoke-TGFAdapterRepair -Action Preview -Option $basic
if(!$p.CanApply -or $p.Changed -or $p.PreviewToken.Length -ne 64 -or !$p.ImplicitToken){throw 'Incomplete plan'}
$attempt=@{Option=$basic;Action='Apply';PreviewToken=$p.PreviewToken;Confirmed=$true}
Assert-Blocked $attempt
$attempt.ImplicitApproval=$p.ImplicitToken
$attempt.Option=$both
Assert-Blocked $attempt
$attempt.Option=$basic
foreach($field in 'remote','virtual','manual','custom','dhcp','device'){
 Reset-Fixture
 $val=switch($field){'virtual'{1} 'dhcp'{$false} 'device'{'NIC-B'} default{$true}}
 Set-Variable -Name $field -Scope Script -Value $val
 Assert-Blocked $attempt
}
foreach($option in $basic,$both){
 Reset-Fixture
 $p=Invoke-TGFAdapterRepair -Action Preview -Option $option
 $script:last=@{Name='prior';Saved=$p.Snapshot;Accepted=$true}
 $script:last.Saved|Add-Member NoteProperty Option $option
 $pending=Invoke-TGFAdapterRepair -Action Preview -Option $option
 if($pending.CanApply -or !$pending.RestartPending -or $pending.Reconnected){throw 'Repeat allowed before restart'}
 $script:boot='639342397863667259'
 $result=Invoke-TGFAdapterRepair -Action Preview -Option $option
 if(!$result.Reconnected -or $result.RestartPending){throw 'Restart recovery missing'}
 $wrong=if($option -eq $both){$basic}else{$both}
 if((Invoke-TGFAdapterRepair -Action Preview -Option $wrong).Reconnected){throw 'Another mode claimed this result'}
 $script:gateway=@()
 if((Invoke-TGFAdapterRepair -Action Preview -Option $option).Reconnected){throw 'No gateway accepted'}
 $script:gateway=@('192.0.2.1');$script:device='NIC-B'
 if((Invoke-TGFAdapterRepair -Action Preview -Option $option).Reconnected){throw 'Wrong adapter accepted'}
 $script:device='NIC-A';$script:last.Accepted=$false
 if((Invoke-TGFAdapterRepair -Action Preview -Option $option).Reconnected){throw 'Unconfirmed command reported as completed'}
}
'PASS adapter recovery scope, mode, consent, stale inventory, reboot, interface and routing checks'

foreach($option in $basic,$both){
 Reset-Fixture
 $p=Invoke-TGFAdapterRepair -Action Preview -Option $option
 $argsForTest=@{Option=$option;Action='Apply';PreviewToken=$p.PreviewToken;Confirmed=$true;ImplicitApproval=$p.ImplicitToken}
 $script:blockSnapshot=$true
 Assert-Blocked $argsForTest
 $script:blockSnapshot=$false
 $ok=Invoke-TGFAdapterRepair @argsForTest
 $expected=if($option -eq $both){'winsock,rebuild'}else{'rebuild'}
 if(!$ok.Success -or !$ok.RestartPending -or ($script:steps -join ',') -cne $expected -or $script:accepted -cne ('2'*64) -or $script:saved.Option -cne $option){throw "Unconfirmed repair sequence: $($ok.Message)"}
}
Reset-Fixture
$script:wsExit=1
$bad=Invoke-TGFAdapterRepair @argsForTest
if($bad.Success -or ($script:steps -join ',') -cne 'winsock' -or $script:accepted){throw 'Adapter reset ran after Winsock failure'}
Reset-Fixture
$script:nativeExit=5
$bad=Invoke-TGFAdapterRepair @argsForTest
if($bad.Success -or $script:accepted){throw 'A failed repair left a success marker'}
'PASS stubbed inventory, Winsock, adapter reinstall, partial failure and restart-required result'

function Test-TGFIpResetReady { $script:defaultNsi }
function Invoke-TGFClassicResetNative {param($Path) $script:steps+=@('netsh');[pscustomobject]@{Code=1;Pending=$true}}
$script:defaultNsi=$true
foreach($option in $basic,$both){
 Reset-Fixture
 $p=Invoke-TGFAdapterRepair -Action Preview -Option $option -Classic
 if(!$p.CanApply -or $p.ImplicitToken -notlike 'classic-reset|*'){throw 'Classic confirmation missing'}
 $call=@{Option=$option;Action='Apply';PreviewToken=$p.PreviewToken;Confirmed=$true;ImplicitApproval=$p.ImplicitToken}
 Assert-Blocked $call
 $call.Classic=$true
 $script:defaultNsi=$false
 Assert-Blocked $call
 $script:defaultNsi=$true
 $r=Invoke-TGFAdapterRepair @call
 $seq=if($option -eq $both){'winsock,netsh'}else{'netsh'}
 if(!$r.Success -or !$r.RestartPending -or ($script:steps -join ',') -cne $seq -or !$script:saved.Classic){throw 'Wrong classic repair steps'}
 $script:last=[pscustomobject]@{Saved=$script:saved;Accepted=$true;Name='receipt'}
 $again=Invoke-TGFAdapterRepair -Action Preview -Option $option -Classic
 if(!$again.RestartPending -or $again.CanApply -or $again.Reconnected){throw 'Reboot skipped'}
 $script:boot='changed'
 if(!(Invoke-TGFAdapterRepair -Action Preview -Option $option -Classic).Reconnected){throw 'Missing post-restart verification'}
 $script:defaultNsi=$false
 if((Invoke-TGFAdapterRepair -Action Preview -Option $option -Classic).Reconnected){throw 'Changed permissions reported as recovered'}
 $script:defaultNsi=$true
 if((Invoke-TGFAdapterRepair -Action Preview -Option $option).Reconnected){throw 'Advanced repair claimed a classic reset'}
}
$sample=(("Resetting , OK!"+[Environment]::NewLine)*34)+'Restart the computer to complete this action.'
$german=((" wird zurückgesetzt... OK"+[Environment]::NewLine)*32)+'Starten Sie den Computer neu, um die Aktion abzuschließen.'
foreach($encoding in [Text.Encoding]::UTF8,[Text.Encoding]::GetEncoding(850)){
 $actual=ConvertFrom-TGFNetshBytes -Bytes $encoding.GetBytes($german) -OemCodePage 850
 if($actual -cne $german -or !(Test-TGFIpResetTranscript $actual 1 -KeyRemoved)){throw 'Windows console encoding mismatch'}
}
if(!(Test-TGFIpResetTranscript $german 1 -KeyRemoved)){throw 'German restart request unrecognized'}
if(Test-TGFIpResetTranscript ("Eintrag wird zurückgesetzt... OK"+[Environment]::NewLine+$german) 1 -KeyRemoved){throw 'Unexpected step count accepted'}
if(!(Test-TGFIpResetTranscript $sample 1 -KeyRemoved)){throw 'Complete restart request unrecognized'}
if((Test-TGFIpResetTranscript $sample 1) -or (Test-TGFIpResetTranscript $sample 5 -KeyRemoved)){throw 'Unverified key or exit accepted'}
foreach($text in 'Reset completed.',('Access denied.'+$sample),($sample -replace 'Restart.*',''),('Unknown line'+[Environment]::NewLine+$sample)){
 if(Test-TGFIpResetTranscript $text 1 -KeyRemoved){throw 'Invalid reset evidence accepted'}
}
if((Test-TGFIpResetDefault 'O:BAG:SYD:P(A;OICI;KA;;;WD)') -or (Test-TGFIpResetDefault '')){throw 'Wrong permissions accepted'}
'PASS classic reset consent, negative controls, transcript, reboot and permissions'
