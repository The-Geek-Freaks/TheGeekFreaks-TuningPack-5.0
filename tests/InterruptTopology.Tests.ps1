$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
. (Join-Path $root 'src\core\AdvancedTools.ps1')
function Get-CimInstance { param($ClassName) if($ClassName -eq 'Win32_Processor'){return [pscustomobject]@{Name='Fake AMD 9999';Manufacturer='Fake'}}; if($ClassName -eq 'Win32_PnPEntity'){return [pscustomobject]@{Name='Fake GPU';DeviceID='PCI\VEN_1234\ABC';Status='OK'}}; throw 'Unexpected CIM query' }
function Get-TGFWindowsCpuSets { @([pscustomobject]@{Group=0;Logical=0;Core=0;Numa=0;Efficiency=0},[pscustomobject]@{Group=0;Logical=2;Core=0;Numa=0;Efficiency=0},[pscustomobject]@{Group=0;Logical=4;Core=1;Numa=0;Efficiency=1},[pscustomobject]@{Group=1;Logical=0;Core=0;Numa=1;Efficiency=0}) }
function Get-ItemProperty { param($LiteralPath) if($LiteralPath -like '*MessageSignaledInterruptProperties'){return [pscustomobject]@{MSISupported=1}};return [pscustomobject]@{} }
$t=Get-TGFCPUTopology
if($t.Error -or $t.LogicalProcessors -ne 4 -or $t.PhysicalCores -ne 3 -or $t.ProcessorGroups.Count -ne 2 -or $null -ne $t.IsHybrid -or $t.CCDs.Count -ne 0){throw 'CPU topology incorrect'}
$m=Get-TGFAffinityMask -Threads @(2,4)
if($m.Hex -ne '0x14'){throw "Wrong mask $($m.Hex)"}
try { Get-TGFAffinityMask -Threads @(1) | Out-Null; throw 'Missing invalid processor rejection' } catch { if($_.Exception.Message -eq 'Missing invalid processor rejection'){throw} }
$d=@(Get-TGFMSIXStatus)[0]
if($d.MSIRequested -ne 'MSI angefordert' -or $null -ne $d.MSIEnabled -or $null -ne $d.MSIXSupported){throw 'MSI request conflated with active interrupt'}
if((Set-TGFDeviceMSI -DeviceID 'PCI\VEN_1234\ABC').Success){throw 'Unexpected MSI change'}
if((Set-TGFDeviceInterruptAffinity -DeviceID 'PCI\VEN_1234\ABC' -AffinityMask '0x1').Success){throw 'Unexpected affinity change'}
'InterruptTopology: mock checks passed'
$script:Config=@{BackupPath=(Join-Path $PSScriptRoot 'synthetic')}
$script:backup=$false
$script:writes=0
function Get-TGFWindowsCpuSets { @([pscustomobject]@{Group=0;Logical=0;Core=0;Numa=0;Efficiency=0},[pscustomobject]@{Group=0;Logical=2;Core=1;Numa=0;Efficiency=0}) }
function Get-PnpDevice { param($InstanceId) [pscustomobject]@{InstanceId=$InstanceId;Status='OK';FriendlyName='Mock PCI'} }
function Test-Path { param($LiteralPath) return $script:backup }
function Read-TGFRegistryValue { param($Target) [pscustomobject]@{Path=$Target.Path;Name=$Target.Name;Exists=$false;Kind='';Value=$null} }
function Assert-TGFWriteAccess { }
function Invoke-TGFRegistryChange { param($Id,$Plan,[switch]$Undo) $script:writes++;$script:backup=!$Undo }
$p=Invoke-TGFIndividualInterruptAffinity -DeviceID 'PCI\VEN_1234\ABC' -Threads @(0,2)
if(!$p.Success -or $p.Stamp.Length -ne 64 -or $script:writes){throw "Preview failed: $($p.Message)"}
$r=Invoke-TGFIndividualInterruptAffinity -DeviceID 'PCI\VEN_1234\ABC' -Threads @(0,2) -Action Apply -Stamp 'wrong' -Confirmed
if($r.Success -or $script:writes){throw 'Stale preview accepted'}
$r=Invoke-TGFIndividualInterruptAffinity -DeviceID 'PCI\VEN_1234\ABC' -Threads @(0,2) -Action Apply -Stamp $p.Stamp -Confirmed
if(!$r.Success -or $script:writes -ne 1){throw "Apply failed: $($r.Message)"}
$p=Invoke-TGFIndividualInterruptAffinity -DeviceID 'PCI\VEN_1234\ABC' -Threads @(0,2)
$r=Invoke-TGFIndividualInterruptAffinity -DeviceID 'PCI\VEN_1234\ABC' -Threads @(0,2) -Action Undo -Stamp $p.Stamp -Confirmed
if(!$r.Success -or $script:writes -ne 2){throw "Undo failed: $($r.Message)"}
'Individual affinity: mock checks passed'
$script:bits=[uint32]6
$script:kind='UInt32'
function Get-PnpDeviceProperty { param($InstanceId,$KeyName) [pscustomobject]@{Type=$script:kind;Data=$script:bits} }
$c=Get-TGFPCIInterruptCapability -DeviceID 'PCI\VEN_1234\ABC'
if(!$c.Known -or !$c.MSI -or !$c.MSIX -or $c.Line){throw 'Capability bit decoding failed'}
$script:bits=[uint32]8
if((Get-TGFPCIInterruptCapability -DeviceID 'PCI\VEN_1234\ABC').Known){throw 'Unknown flags accepted'}
$script:bits=[uint32]6;$script:kind='String'
if((Get-TGFPCIInterruptCapability -DeviceID 'PCI\VEN_1234\ABC').Known){throw 'Invalid property type accepted'}
$script:kind='UInt32';$script:backup=$false;$script:writes=0
function Read-TGFRegistryValue { param($Target) [pscustomobject]@{Path=$Target.Path;Name=$Target.Name;Exists=$true;Kind='DWord';Value=0} }
$noop=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $false
if(!$noop.Success -or $noop.CanApply -or $noop.HasBackup){throw 'Identical MSI state was offered as a change'}
$unchanged=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $false -Action Apply -Stamp $noop.Stamp -Confirmed
if(!$unchanged.Success -or $unchanged.Changed -or $script:writes){throw 'Identical MSI request generated a write'}
$p=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $true
if(!$p.Success -or !$p.CanApply -or $script:writes){throw "MSI preview failed: $($p.Message)"}
$r=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $true -Action Apply -Stamp 'wrong' -Confirmed
if($r.Success -or $script:writes){throw 'Stale MSI preview accepted'}
$r=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $true -Action Apply -Stamp $p.Stamp -Confirmed
if(!$r.Success -or $script:writes -ne 1){throw "MSI apply failed: $($r.Message)"}
$script:bits=[uint32]1
$p=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $true
$r=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $true -Action Undo -Stamp $p.Stamp -Confirmed
if(!$r.Success -or $script:writes -ne 2){throw "MSI undo failed: $($r.Message)"}
$p=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $true
$r=Invoke-TGFIndividualDeviceMSI -DeviceID 'PCI\VEN_1234\ABC' -Enable $true -Action Apply -Stamp $p.Stamp -Confirmed
if($r.Success -or $script:writes -ne 2){throw 'MSI enabled without hardware capability'}
'MSI capability and individual action: mock checks passed'
