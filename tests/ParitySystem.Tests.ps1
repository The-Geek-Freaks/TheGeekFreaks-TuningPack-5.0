#Requires -Version 5.1
# Memory-only mocks. No system settings, network, tasks, files or games are changed.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\ParitySystem.ps1')
$items=@(Get-TGFParitySystem)
if($items.Count -ne 11 -or @($items.Key|Select-Object -Unique).Count -ne 11){throw 'Incomplete feature list'}
foreach($key in 'WPFTweaksHiber','WPFTweaksReservedStorage','WPFTweaksRestorePoint','WPFTweaksDiskCleanup','WPFTweaksDeleteTempFiles','WPFTweaksIPv46','WPFTweaksDisableIPv6','WPFTweaksTeredo','WPFchangedns','WPFAddUltPerf','WPFRemoveUltPerf'){
 if(@($items|Where-Object Key -eq $key).Count -ne 1){throw "Missing $key"}
}
$bad=$false;try {Invoke-TGFParitySystem -Key WPFTweaksHiber -Action Apply}catch{$bad=$true}
if(-not $bad){throw 'Missing confirmation accepted'}
$bad=$false;try {Invoke-TGFParitySystem -Key NotKnown -Action Preview}catch{$bad=$true}
if(-not $bad){throw 'Unknown key accepted'}
foreach($test in @(@{Key='WPFTweaksIPv46';Expected=0x60},@{Key='WPFTweaksDisableIPv6';Expected=0xff},@{Key='WPFTweaksTeredo';Expected=0x41})){
 $p=@(Get-TGFParityComponentPlan -Key $test.Key -Original 0x40)
 if($p.Count -ne 1 -or $p[0].Value -ne $test.Expected -or $p[0].Name -ne 'DisabledComponents'){throw "Bit preservation failed $($test.Key)"}
}
$script:Config=@{BackupPath='C:\Fake'}
$script:mask=0x40;$script:saved=$null
function Assert-TGFWriteAccess {}
function Read-TGFRegistryValue {param($Target) @{Path=$Target.Path;Name=$Target.Name;Kind='DWord';Value=$script:mask;Exists=$true}}
function Test-TGFRegistryPlan {param($Plan) $script:mask -eq $Plan[0].Value}
function Invoke-TGFRegistryChange {param($Id,$Plan,[switch]$Undo)
 if($Undo){$script:mask=$script:saved.Value;$script:saved=$null}
 else{$script:saved=@{Path=$Plan[0].Path;Name=$Plan[0].Name;Exists=$true;Kind='DWord';Value=$script:mask};$script:mask=$Plan[0].Value}
}
function Import-Clixml {param($LiteralPath,$ErrorAction) $script:saved}
$r=Invoke-TGFParitySystem -Key WPFTweaksIPv46 -Action Apply -Confirmed
if(-not $r.Success -or $script:mask -ne 0x60 -or -not $script:saved){throw 'IPv4 preference failed'}
$r=Invoke-TGFParitySystem -Key WPFTweaksIPv46 -Action Undo -Confirmed
if(-not $r.Success -or $script:mask -ne 0x40 -or $script:saved){throw 'IPv4 restore failed'}
$r=Invoke-TGFParitySystem -Key WPFTweaksTeredo -Action Apply -Confirmed
$script:mask=0x23;$bad=$false
try{Invoke-TGFParitySystem -Key WPFTweaksTeredo -Action Undo -Confirmed}catch{$bad=$true}
if(-not $bad -or -not $script:saved -or $script:mask -ne 0x23){throw 'Foreign IPv6 change overwritten'}
$script:reserved='Enabled';$script:stored=$null
function Test-Path {param($LiteralPath,$PathType) [bool]$script:stored}
function Get-WindowsReservedStorageState {[CmdletBinding()]param() [pscustomobject]@{ReservedStorageState=$script:reserved}}
function Set-WindowsReservedStorageState {[CmdletBinding()]param([ValidateSet('Enabled','Disabled')]$State) $script:reserved=$State}
function Write-TGFParitySnapshot {param($Key,$Data) $script:stored=[pscustomobject]$Data}
function Read-TGFParitySnapshot {param($Key) $script:stored}
function Remove-TGFParitySystemSnapshot {param($Key) $script:stored=$null}
$r=Invoke-TGFParitySystem -Key WPFTweaksReservedStorage -Action Apply -Confirmed
if(-not $r.Success -or $script:reserved -ne 'Disabled' -or -not $script:stored){throw 'Reserved storage application failed'}
$r=Invoke-TGFParitySystem -Key WPFTweaksReservedStorage -Action Undo -Confirmed
if(-not $r.Success -or $script:reserved -ne 'Enabled' -or $script:stored){throw 'Reserved storage recovery failed'}
function Assert-TGFParityTempRoot {'C:\Temp'}
function Get-TGFParityTempList {
 [pscustomobject]@{Name='one.tmp';Length=3;ModifiedUtc=[datetime]::UtcNow.AddDays(-10).ToFileTimeUtc();Hash=('A'*64)}
}
$preview=Invoke-TGFParitySystem -Key WPFTweaksDeleteTempFiles -Action Preview
if(-not $preview.PreviewToken -or $preview.Message -notmatch 'one.tmp'){throw 'Exact preview missing'}
$data=ConvertFrom-TGFParityTempToken $preview.PreviewToken
if($data.Items.Count -ne 1 -or $data.Items[0].Name -ne 'one.tmp'){throw 'Preview token lost file'}
$forged=@{Version=1;Root='C:\Temp';Items=@(@{Name='..\escape.tmp';Length=1;ModifiedUtc=[datetime]::UtcNow.AddDays(-10).ToFileTimeUtc();Hash=('A'*64)})}|ConvertTo-Json -Compress -Depth 5
$bad=$false;try{ConvertFrom-TGFParityTempToken ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($forged)))}catch{$bad=$true}
if(-not $bad){throw 'Traversal accepted'}
$script:seen=$null
function Invoke-TGFParityTempCleanup {param($PreviewToken) $script:seen=$PreviewToken;@{Moved=1;Message='Fixture'}}
$r=Invoke-TGFParitySystem -Key WPFTweaksDeleteTempFiles -Action Apply -PreviewToken $preview.PreviewToken -Confirmed
if(-not $r.Success -or -not $r.Changed -or $script:seen -ne $preview.PreviewToken){throw 'Confirmed token not preserved'}
$bad=$false;try{Invoke-TGFParitySystem -Key WPFTweaksDeleteTempFiles -Action Apply -Confirmed}catch{$bad=$true}
if(-not $bad){throw 'No-preview cleanup accepted'}
$script:stored=$null
$script:dnsSource=@{IPv4='Manual';IPv6='Manual'}
$script:dnsServers=@{IPv4=@('192.0.2.10','192.0.2.11');IPv6=@('2001:db8::10','2001:db8::11')}
$script:dnsGuid=[guid]'5a206809-b5d0-44ab-adcc-336ba71699fd'
function Get-TGFParityDnsAdapter {[pscustomobject]@{Name='Fixture';Status='Up';ifIndex=5;InterfaceGuid=$script:dnsGuid}}
function Get-TGFParityDnsState {param($Index,$Family='IPv4') @{Guid=$script:dnsGuid.ToString('B');Index=5;Family=$Family;Source=$script:dnsSource[$Family];Servers=@($script:dnsServers[$Family])}}
function Get-TGFParityDnsFamilies {param($Index,$Option) @('IPv4','IPv6')}
function Get-DnsClientServerAddress {param($InterfaceIndex,$AddressFamily,$ErrorAction) [pscustomobject]@{AddressFamily=$AddressFamily}}
function Set-DnsClientServerAddress {param($InputObject,$ServerAddresses,[switch]$ResetServerAddresses,$ErrorAction)
 $family=$InputObject.AddressFamily
 if($ResetServerAddresses){$script:dnsSource[$family]='Automatic';$script:dnsServers[$family]=@()}
 else {$script:dnsSource[$family]='Manual';$script:dnsServers[$family]=@($ServerAddresses)}
}
function Get-NetAdapter {param($ErrorAction) [pscustomobject]@{ifIndex=5;InterfaceGuid=$script:dnsGuid}}
$r=Invoke-TGFParitySystem -Key WPFchangedns -Action Apply -Option Google -Confirmed
if(-not $r.Success -or ($script:dnsServers.IPv4 -join ',') -ne '8.8.8.8,8.8.4.4' -or ($script:dnsServers.IPv6 -join ',') -ne '2001:4860:4860::8888,2001:4860:4860::8844' -or -not $script:stored){throw 'Mock dual-stack DNS apply failed'}
$script:dnsServers.IPv6=@('2001:db8::12');$bad=$false
try{Invoke-TGFParitySystem -Key WPFchangedns -Action Undo -Confirmed}catch{$bad=$true}
if(-not $bad -or ($script:dnsServers.IPv6 -join ',') -ne '2001:db8::12' -or -not $script:stored){throw 'DNS foreign change overwritten'}
$script:dnsServers.IPv6=@('2001:4860:4860::8888','2001:4860:4860::8844')
$r=Invoke-TGFParitySystem -Key WPFchangedns -Action Undo -Confirmed
if(-not $r.Success -or ($script:dnsServers.IPv4 -join ',') -ne '192.0.2.10,192.0.2.11' -or ($script:dnsServers.IPv6 -join ',') -ne '2001:db8::10,2001:db8::11' -or $script:stored){throw 'Mock dual-stack DNS restore failed'}
$r=Invoke-TGFParitySystem -Key WPFchangedns -Action Apply -Option DHCP -Confirmed
if(-not $r.Success -or $script:dnsSource.IPv4 -ne 'Automatic' -or $script:dnsSource.IPv6 -ne 'Automatic'){throw 'DHCP DNS apply failed'}
$r=Invoke-TGFParitySystem -Key WPFchangedns -Action Undo -Confirmed
if(-not $r.Success -or $script:dnsSource.IPv4 -ne 'Manual' -or $script:dnsSource.IPv6 -ne 'Manual'){throw 'DHCP DNS undo failed'}
foreach($id in 'Google','Cloudflare','Cloudflare_Malware','Cloudflare_Malware_Adult','Open_DNS','Quad9','AdGuard_Ads_Trackers','AdGuard_Ads_Trackers_Malware_Adult'){
 $p=Get-TGFParityDnsProvider $id
 if(@($p.IPv4).Count -ne 2 -or @($p.IPv6).Count -ne 2){throw "DNS provider incomplete $id"}
}$want=@('Default','DHCP','Fastest','Google','Cloudflare','Cloudflare_Malware','Cloudflare_Malware_Adult','Open_DNS','Quad9','AdGuard_Ads_Trackers','AdGuard_Ads_Trackers_Malware_Adult')
$available=@(($items|Where-Object Key -eq 'WPFchangedns').Options)
if($available.Count -ne $want.Count -or @($want|Where-Object {$_ -notin $available}).Count){throw 'WinUtil DNS options incomplete'}
$expanded=@{Source='Manual';Servers=@('2001:4860:4860:0:0:0:0:8888')}
if(-not (Test-TGFParityDnsStateMatch $expanded 'Manual' @('2001:4860:4860::8888'))){throw 'Equivalent IPv6 forms differ'}
$script:bench=0
function Invoke-TGFParityDnsBenchmark {
 $script:bench++
 [pscustomobject]@{Success=$true;ContextChanged=$false;Summary='Fixture';Results=@(
  [pscustomobject]@{ProviderKey='Google';Server='Google DNS';Role='Hauptserver';Eligible=$true;MedianMs=5;P95Ms=7}
  [pscustomobject]@{ProviderKey='Google';Server='Google DNS';Role='Ersatzserver';Eligible=$true;MedianMs=6;P95Ms=8}
  [pscustomobject]@{ProviderKey='Cloudflare';Server='Cloudflare';Role='Hauptserver';Eligible=$true;MedianMs=9;P95Ms=10}
  [pscustomobject]@{ProviderKey='Cloudflare';Server='Cloudflare';Role='Ersatzserver';Eligible=$true;MedianMs=9;P95Ms=11}
 )}
}
$p=Invoke-TGFParitySystem -Key WPFchangedns -Action Preview -Option Fastest
if(-not $p.Success -or $script:bench){throw 'Preview must not start DNS queries'}
$bad=$false;try {Invoke-TGFParitySystem -Key WPFchangedns -Action Apply -Option Fastest}catch{$bad=$true}
if(-not $bad -or $script:bench){throw 'Unconfirmed action started DNS queries'}
$r=Invoke-TGFParitySystem -Key WPFchangedns -Action Apply -Option Fastest -Confirmed
if(-not $r.Success -or $script:bench -ne 1 -or ($script:dnsServers.IPv4 -join ',') -ne '8.8.8.8,8.8.4.4'){throw 'Confirmed fastest result not used'}
$null=Invoke-TGFParitySystem -Key WPFchangedns -Action Undo -Confirmed
& {
 function Invoke-TGFParityDnsBenchmark {
  $results=@(
   [pscustomobject]@{ProviderKey='Google';Role='Hauptserver';Eligible=$true;MedianMs=1;P95Ms=2}
   [pscustomobject]@{ProviderKey='Google';Role='Ersatzserver';Eligible=$true;MedianMs=49;P95Ms=54}
   [pscustomobject]@{ProviderKey='Cloudflare';Role='Hauptserver';Eligible=$true;MedianMs=9;P95Ms=10}
   [pscustomobject]@{ProviderKey='Cloudflare';Role='Ersatzserver';Eligible=$true;MedianMs=9;P95Ms=11}
  )
  [pscustomobject]@{Success=$true;ContextChanged=$false;Summary='Fixture';Results=$results}
 }
 if((Get-TGFParityFastestProvider) -cne 'Cloudflare'){throw 'Ignored a slow backup server'}
}
& {
 function Get-TGFParityFastestProvider {throw 'Keine vollständige Messung.'}
 $blocked=Invoke-TGFParitySystem -Key WPFchangedns -Action Apply -Option Fastest -Confirmed
 if($blocked.Success -or $blocked.Changed -or $blocked.HasBackup -or $blocked.Message -notmatch 'DNS unverändert'){throw 'Failed DNS measurement was treated as a configuration change'}
}
$script:currentPlan='11111111-1111-1111-1111-111111111111'
$script:createdPlan='11111111-1111-1111-1111-111111111111'
$script:previousPlan='22222222-2222-2222-2222-222222222222'
$script:planList=@($script:createdPlan,$script:previousPlan,'33333333-3333-3333-3333-333333333333')
$script:planDeleted=$null;$script:planRecordRemoved=$false
function Get-TGFUltimateStatePath {'C:\Fake\ultimate-plan.json'}
$script:createdHash='A'*64;$script:observedHash='A'*64
function Get-TGFUltimateState {[pscustomobject]@{CreatedGuid=$script:createdPlan;PreviousGuid=$script:previousPlan;CreatedHash=$script:createdHash}}
function Get-TGFUltimatePlanHash {param($Guid) $script:observedHash}
function Get-TGFActivePowerGuid {$script:currentPlan}
function Undo-TGFUltimatePlan {$script:currentPlan=$script:previousPlan}
function Invoke-TGFPowerCfg {param([string[]]$Arguments)
 if($Arguments[0] -eq '/list'){return $script:planList}
 if($Arguments[0] -eq '/delete'){
  if($script:currentPlan -ne $script:previousPlan){throw 'Deleted before switching'}
  $script:planDeleted=$Arguments[1];$script:planList=@($script:planList|Where-Object {$_ -ne $Arguments[1]});return
 }
 throw 'Unexpected command'
}
function Get-Item {param($LiteralPath,$ErrorAction) [pscustomobject]@{Length=100;Attributes=[IO.FileAttributes]::Normal}}
function Remove-Item {param($LiteralPath,$ErrorAction) if($LiteralPath -ne 'C:\Fake\ultimate-plan.json'){throw 'Unexpected file deletion'};$script:planRecordRemoved=$true}
$script:createdHash=$null;$bad=$false
try{Remove-TGFParityUltimatePlan}catch{$bad=$_.Exception.Message -match 'älteren TGF-Plan'}
if(!$bad -or $script:planDeleted -or $script:planRecordRemoved -or $script:currentPlan -ne $script:createdPlan){throw 'Legacy plan deleted or active plan changed without proof'}
$script:createdHash='A'*64;$script:observedHash='B'*64;$bad=$false
try{Remove-TGFParityUltimatePlan}catch{$bad=$_.Exception.Message -match 'seit seiner Erstellung geändert'}
if(!$bad -or $script:planDeleted -or $script:planRecordRemoved -or $script:currentPlan -ne $script:createdPlan){throw 'Externally modified plan not protected'}
$script:observedHash='A'*64
$r=Remove-TGFParityUltimatePlan
if(-not $r.Success -or $script:planDeleted -ne $script:createdPlan -or -not $script:planRecordRemoved -or $script:planList.Count -ne 2){throw 'Owned plan removal failed'}
$script:currentPlan='33333333-3333-3333-3333-333333333333';$script:planDeleted=$null;$bad=$false
try{Remove-TGFParityUltimatePlan}catch{$bad=$true}
if(-not $bad -or $script:planDeleted){throw 'Foreign active plan not protected'}
# Global default reset uses in-memory powercfg and metadata fixtures only.
$script:stored=$null;$script:powerA='11111111-1111-1111-1111-111111111111';$script:powerB='22222222-2222-2222-2222-222222222222';$script:powerC='33333333-3333-3333-3333-333333333333'
function Invoke-TGFPowerCfg {param([string[]]$Arguments)
 if($Arguments[0] -eq '/qh'){return @("Power Scheme GUID: $($Arguments[1]) (Test)",'Power Setting GUID: aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','Current AC Power Setting Index: 0x00000001')}
 throw 'Unexpected command'
}
$h1=Get-TGFParityPowerQueryHash $script:powerA
$h2=Get-TGFParityPowerQueryHash $script:powerB
if($h1 -cne $h2 -or $h1 -cnotmatch '^[A-F0-9]{64}$'){throw 'Scheme GUID was not normalized'}
$script:plans=@($script:powerA,$script:powerB);$script:currentPlan=$script:powerB;$script:exportCount=0;$script:resetCount=0;$script:imports=@();$script:post=$null
$script:originalHashes=@{};$script:originalHashes[$script:powerA]='A'*64;$script:originalHashes[$script:powerB]='B'*64
$script:queryHashes=@{};$script:queryHashes[$script:powerA]='A'*64;$script:queryHashes[$script:powerB]='B'*64;$script:queryHashes[$script:powerC]='C'*64
$script:changeDefault=$false;$script:failBOnce=$false
function Get-TGFParityPowerPlans {@($script:plans|Sort-Object|ForEach-Object {[pscustomobject]@{Guid=$_;Label="Plan $_"}})}
function Get-TGFActivePowerGuid {$script:currentPlan}
function Get-TGFParityPowerQueryHash {param($Guid) if(-not $script:queryHashes.ContainsKey($Guid)){throw 'Unknown mock scheme'};$script:queryHashes[$Guid]}
function Save-TGFParityPowerExports {param($Data) $script:exportCount++;@{Directory='C:\Fake\power-reset-0123456789abcdef0123456789abcdef';Items=@($Data.Guids|ForEach-Object {[pscustomobject]@{Guid=$_;Hash=('F'*64);QueryHash=$script:queryHashes[$_]}})}}
function Test-TGFParityPowerExports {param($Record) $Record.Directory}
function Save-TGFParityPowerPostState {param($Directory,$State) $script:post=$State}
function Get-Content {param($LiteralPath,[switch]$Raw,$Encoding,$ErrorAction) $script:post|ConvertTo-Json -Compress -Depth 7}
function Invoke-TGFPowerCfg {param([string[]]$Arguments)
 switch($Arguments[0]){
  '/restoredefaultschemes' {
   $script:resetCount++;$script:plans=@($script:powerA,$script:powerC);$script:currentPlan=$script:powerA
   if($script:changeDefault){$script:queryHashes[$script:powerA]='D'*64}
  }
  '/import' {
   $source=[IO.Path]::GetFileNameWithoutExtension($Arguments[1]);$target=$Arguments[2]
   if($script:failBOnce -and $source -eq $script:powerB){$script:failBOnce=$false;throw 'Simulated interrupted import'}
   if($target -in $script:plans){throw 'Attempt to overwrite foreign GUID'}
   $script:imports+= $target;$script:plans+= $target;$script:queryHashes[$target]=$script:originalHashes[$source]
  }
  '/setactive' {$script:currentPlan=$Arguments[1]}
  default {throw 'Unexpected powercfg operation'}
 }
}
$p=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Preview -Option 'Alle Windows-Pläne zurücksetzen'
if(-not $p.PreviewToken -or $script:exportCount -or $script:resetCount -or $p.Message -notmatch 'ALLE'){throw 'Reset preview failed'}
$p2=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Preview -Option 'Alle Windows-Pläne zurücksetzen'
if($p.PreviewToken -cne $p2.PreviewToken){throw 'Identical energy previews produced different tokens'}
$bad=$false;try {Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Apply -Option 'Alle Windows-Pläne zurücksetzen' -PreviewToken $p.PreviewToken}catch{$bad=$true}
if(-not $bad -or $script:exportCount -or $script:resetCount){throw 'Unconfirmed global reset ran'}
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Apply -Option 'Alle Windows-Pläne zurücksetzen' -PreviewToken $p.PreviewToken -Confirmed
if(-not $r.Success -or $script:exportCount -ne 1 -or $script:resetCount -ne 1 -or -not $script:stored -or -not $script:post){throw 'Confirmed reset did not export and record'}
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Undo -Option 'Alle Windows-Pläne zurücksetzen' -Confirmed
if(-not $r.Success -or -not $r.Changed -or $script:imports.Count -ne 1 -or $script:imports[0] -ne $script:powerB -or $script:currentPlan -ne $script:powerB -or $script:stored){throw 'Identical default collision or active scheme failed'}
# A changed original GUID is imported as a separate deterministic copy. A mid-import failure may be retried.
$script:stored=$null;$script:plans=@($script:powerA,$script:powerB);$script:currentPlan=$script:powerB;$script:queryHashes[$script:powerA]='A'*64;$script:queryHashes[$script:powerB]='B'*64;$script:imports=@();$script:post=$null;$script:changeDefault=$true
$p=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Preview -Option 'Alle Windows-Pläne zurücksetzen'
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Apply -Option 'Alle Windows-Pläne zurücksetzen' -PreviewToken $p.PreviewToken -Confirmed
$script:failBOnce=$true;$bad=$false
try{Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Undo -Option 'Alle Windows-Pläne zurücksetzen' -Confirmed}catch{$bad=$true}
if(-not $bad -or $script:imports.Count -ne 1 -or -not $script:stored){throw 'Partial import not preserved'}
$copy=$script:imports[0]
if($copy -in @($script:powerA,$script:powerB,$script:powerC) -or $script:queryHashes[$script:powerA] -cne ('D'*64)){throw 'Foreign default overwritten'}
$script:queryHashes[$script:powerA]='E'*64;$bad=$false
try{Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Undo -Option 'Alle Windows-Pläne zurücksetzen' -Confirmed}catch{$bad=$true}
if(-not $bad -or $script:imports.Count -ne 1 -or -not $script:stored){throw 'External active-plan edit was not protected'}
$script:queryHashes[$script:powerA]='D'*64
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Undo -Option 'Alle Windows-Pläne zurücksetzen' -Confirmed
if(-not $r.Success -or $script:imports.Count -ne 2 -or $script:imports[1] -ne $script:powerB -or $script:currentPlan -ne $script:powerB -or $script:stored){throw 'Retry after partial import failed'}
# If the original active GUID was changed by reset, activate the imported copy, never the changed original.
$script:stored=$null;$script:plans=@($script:powerA,$script:powerB);$script:currentPlan=$script:powerA;$script:queryHashes[$script:powerA]='A'*64;$script:queryHashes[$script:powerB]='B'*64;$script:imports=@();$script:post=$null;$script:changeDefault=$true
$p=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Preview -Option 'Alle Windows-Pläne zurücksetzen'
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Apply -Option 'Alle Windows-Pläne zurücksetzen' -PreviewToken $p.PreviewToken -Confirmed
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Undo -Option 'Alle Windows-Pläne zurücksetzen' -Confirmed
if(-not $r.Success -or $script:currentPlan -eq $script:powerA -or $script:currentPlan -notin $script:imports -or $script:queryHashes[$script:currentPlan] -cne ('A'*64) -or $script:queryHashes[$script:powerA] -cne ('D'*64)){throw 'Original active scheme copy not safely activated'}
# A legacy backup lacks semantic data. Import missing plans, preserve the current active plan and report incomplete.
$script:stored=$null;$script:plans=@($script:powerA,$script:powerB);$script:currentPlan=$script:powerB;$script:queryHashes[$script:powerA]='A'*64;$script:queryHashes[$script:powerB]='B'*64;$script:imports=@();$script:post=$null;$script:changeDefault=$true
$p=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Preview -Option 'Alle Windows-Pläne zurücksetzen'
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Apply -Option 'Alle Windows-Pläne zurücksetzen' -PreviewToken $p.PreviewToken -Confirmed
foreach($entry in $script:stored.Items){$entry.PSObject.Properties.Remove('QueryHash')}
$script:post.Version=1
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Undo -Option 'Alle Windows-Pläne zurücksetzen' -Confirmed
if($r.Success -or $script:currentPlan -ne $script:powerA -or -not $script:stored -or $r.Message -notmatch 'unbestätigt'){throw 'Legacy backup was not conservative'}
$legacyImports=$script:imports.Count
$r=Invoke-TGFParitySystem -Key WPFRemoveUltPerf -Action Undo -Option 'Alle Windows-Pläne zurücksetzen' -Confirmed
if($r.Success -or $script:imports.Count -ne $legacyImports -or $script:currentPlan -ne $script:powerA -or -not $script:stored){throw 'Legacy retry created a duplicate or changed active scheme'}
Initialize-TGFParityAtomicMove
if(-not ('TGFParity.TempMove' -as [type])){throw 'Atomic move native code did not compile'}
'PASS 11 system actions, explicit consent, IPv6 bit preservation and foreign-change guard, mocked storage restoration, temp preview/token/traversal, native code compile'
