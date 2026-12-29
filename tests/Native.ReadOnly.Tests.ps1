#Requires -Version 5.1
# No system writes. The mutable cases run only in the isolated lab.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\RegistryChanges.ps1')
. (Join-Path $PSScriptRoot '..\src\core\TweakDrift.ps1')
Initialize-TGFNative
$m=[TGF.NativeEngine]::Sample()
if($m.Length -ne 10 -or $m[1] -lt $m[0] -or $m[3] -lt $m[4] -or $m[5] -eq 0){throw 'Metric layout mismatch'}
$k=Read-TGFRegistryValue @{Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion';Name='CurrentBuildNumber'}
if(!$k.Exists -or $k.Kind -ne 'String' -or $k.Value -ne [Microsoft.Win32.Registry]::GetValue('HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion','CurrentBuildNumber','')){throw 'Native Windows read mismatch'}
foreach($s in @(
 @{Exists=$true;Kind='MultiString';Value=[string[]]@('eins','zwei')},
 @{Exists=$true;Kind='MultiString';Value=[string[]]@()},
 @{Exists=$true;Kind='Binary';Value=[byte[]](3,1,4,1,5)},
 @{Exists=$true;Kind='ExpandString';Value='%windir%\test'},
 @{Exists=$true;Kind='QWord';Value=[long]99999999999}
)){
 $snapshot=[Management.Automation.PSSerializer]::Deserialize([Management.Automation.PSSerializer]::Serialize($s,5))
 if(!(Test-TGFRegistryEqual $s $snapshot) -or !(Test-TGFDriftEqual $snapshot $s)){throw "CLIXML $($s.Kind) mismatch"}
}
if(Test-TGFRegistryEqual @{Exists=$true;Kind='MultiString';Value=[string[]]@('a','b')} @{Exists=$true;Kind='MultiString';Value=[string[]]@('b','a')}){throw 'Array order ignored'}
if(Test-TGFRegistryEqual @{Exists=$true;Kind='MultiString';Value=[string[]]@()} @{Exists=$true;Kind='MultiString';Value=$null}){throw 'Empty array treated as missing'}
foreach($bad in 'HKU:\.DEFAULT\Control Panel\Keyboard','HKU:\a','HKLM:\a\..\b','HKCU:\','HKCU:\\x'){
 $rejected=$false;try{$null=[TGF.NativeEngine]::Read($bad,'z')}catch{$rejected=$true}
 if(!$rejected){throw 'Invalid native hive accepted'}
}
'PASS Rust ABI, Windows reads, strict paths and original CLIXML types'
