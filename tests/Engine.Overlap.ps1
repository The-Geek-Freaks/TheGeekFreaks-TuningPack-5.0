# No host registry or files are changed.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\RegistryChanges.ps1')
$script:Config = @{ BackupPath = 'C:\mock-tgf' }
$script:items = @{}
$script:value = @{ Path='HKCU:\Software\TGFMock'; Name='test'; Exists=$true; Value=0; Kind='DWord' }
function Get-ChildItem { param($LiteralPath,$Filter,[switch]$File,$ErrorAction) foreach ($key in $script:items.Keys) { [pscustomobject]@{ Name="$key.clixml"; BaseName=$key; FullName=$key } } }
function Test-Path { param($LiteralPath) $script:items.ContainsKey([IO.Path]::GetFileNameWithoutExtension($LiteralPath)) }
function Export-Clixml { param($LiteralPath,$Depth,[switch]$NoClobber,[Parameter(ValueFromPipeline)]$InputObject) process { $script:items[[IO.Path]::GetFileNameWithoutExtension($LiteralPath)] = $InputObject.Clone() } }
function Import-Clixml { param($LiteralPath,$ErrorAction) $script:items[[IO.Path]::GetFileNameWithoutExtension($LiteralPath)] }
function Read-TGFRegistryValue { $script:value.Clone() }
function Write-TGFRegistryValue { param($Target) $script:value = $Target.Clone() }
$target = @{ Path='HKCU:\Software\TGFMock'; Name='test'; Exists=$true; Value=1; Kind='DWord' }
Invoke-TGFRegistryChange -Id first -Plan @($target)
try { Invoke-TGFRegistryChange -Id second -Plan @($target); throw 'overlap accepted' }
catch { if ($_.Exception.Message -eq 'overlap accepted') { throw } }
if ($script:value.Value -ne 1 -or $script:items.Count -ne 1) { throw 'Conflict changed state' }
'PASS: separate applications cannot own the same registry target'

$script:value.Value=42
$rejected=$false
try{Invoke-TGFRegistryChange -Id first -Plan @($target) -Undo -KeepSnapshot}catch{$rejected=$_.Exception.Message -like 'Konflikt*'}
if(-not $rejected -or $script:value.Value -ne 42 -or $script:items.Count -ne 1){throw 'External change overwritten by undo'}
$pair=@($target.Clone(),$target.Clone())
if(@(ConvertTo-TGFRegistrySnapshot 'TGF-CTX-009' @($target) $pair).Count -ne 1){throw 'Legacy duplicate pair not normalized'}
$pair[1].Value=3
if(@(ConvertTo-TGFRegistrySnapshot 'TGF-CTX-009' @($target) $pair).Count -ne 2){throw 'Divergent snapshots silently merged'}
'PASS external changes preserved and legacy double entries validated'

$remove=@(Get-TGFRegistryPlan "Remove-ItemProperty -Path 'HKCU:\Software\TGFMock' -Name 'test' -Force -EA SilentlyContinue")
if($remove.Count -ne 1 -or $remove[0].Exists){throw 'Static removal not recognized'}
if(Get-TGFRegistryPlan "Remove-ItemProperty -Path 'HKCU:\Software\TGFMock' -Name '*' -Force"){throw 'Wildcard removal accepted'}
if(Get-TGFRegistryPlan "New-ItemProperty -Path 'HKCU:\Software\TGFMock' -Name 'test' -Value 2 -PropertyType DWord -Force; Write-Host extra"){throw 'Partial command accepted'}
$script:items.Clear()
$script:value=@{Path='HKCU:\Software\TGFMock';Name='test';Exists=$true;Kind='ExpandString';Value='%ProgramFiles%\Demo.exe'}
$original=$script:value.Clone()
function Remove-Item {param($LiteralPath,$ErrorAction) $script:items.Remove([IO.Path]::GetFileNameWithoutExtension($LiteralPath))}
Invoke-TGFRegistryChange 'startup' $remove
if($script:value.Exists -or !$script:items.Count){throw 'Removal not backed up'}
Invoke-TGFRegistryChange 'startup' $remove -Undo
if(!(Test-TGFRegistryEqual $script:value $original) -or $script:items.Count){throw 'Original startup type or value was lost'}
'PASS removal preserves original value and data type'

$command="Set-ItemProperty -Path 'HKCU:\Software\TGFMock' -Name 'test' -Value 3 -Type DWord -Force"
$sample=@(Get-TGFRegistryPlan "$command; $command")
if($sample.Count -ne 1){throw 'Duplicate write still present'}
$bad=$false;try{$null=Get-TGFRegistryPlan ($command+'; '+$command.Replace('Value 3','Value 4'))}catch{$bad=$true}
if(!$bad){throw 'Contradictory duplicate silently accepted'}
$legacy=@($original.Clone(),$original.Clone(),$original.Clone(),$original.Clone())
if(@(ConvertTo-TGFRegistrySnapshot 'legacy' $sample $legacy).Count -ne 1){throw 'Legacy repeated write not recognized'}
$legacy[2].Value='conflict'
if(@(ConvertTo-TGFRegistrySnapshot 'legacy' $sample $legacy).Count -ne 4){throw 'Different historical values merged'}
'PASS duplicate targets and legacy snapshots'
