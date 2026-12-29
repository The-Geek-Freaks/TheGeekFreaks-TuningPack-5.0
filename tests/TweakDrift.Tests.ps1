#Requires -Version 5.1
# Memory-only mocks. No real journal, registry or snapshot access.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\RegistryChanges.ps1')
. (Join-Path $PSScriptRoot '..\src\core\TweakDrift.ps1')
function V($name,$value,$exists=$true){@{Path='HKCU:\Example';Name=$name;Value=$value;Kind='DWord';Exists=$exists}}
$plan=@((V 'A' 1),(V 'B' 1))
$saved=@((V 'A' 0),(V 'B' 0))
foreach($test in @(
 @{State='Passend';Values=@((V 'A' 1),(V 'B' 1))}
 @{State='Ursprung';Values=@((V 'A' 0),(V 'B' 0))}
 @{State='Teilweise';Values=@((V 'A' 1),(V 'B' 0))}
 @{State='Anders';Values=@((V 'A' 1),(V 'B' 2))}
)){
 $actual=Compare-TGFDriftPlans -Plan $plan -Saved $saved -Actual $test.Values
 if($actual -ne $test.State){throw "Wrong status $actual"}
}
$missing=V 'A' $null $false
if(-not (Test-TGFDriftEqual $missing (V 'A' $null $false))){throw 'Missing values differ'}
$bad=@((V 'wrong' 0),(V 'B' 0));$rejected=$false
try{Compare-TGFDriftPlans -Plan $plan -Saved $bad -Actual $plan}catch{$rejected=$true}
if(-not $rejected){throw 'Unrelated snapshot accepted'}
$script:Config=@{JournalPath='C:\Fake\journal.jsonl';BackupPath='C:\Fake'}
function Get-TGFTweakCatalog {@([pscustomobject]@{Id='TGF-OK';NameDE='Test';ApplyCommand='static'},[pscustomobject]@{Id='TGF-MISSING';NameDE='Fehlt';ApplyCommand='static'},[pscustomobject]@{Id='TGF-NONREG';NameDE='Anleitung';ApplyCommand='manual'})}
function Get-TGFAppliedTweaks {@('TGF-OK','TGF-MISSING','TGF-NONREG','TGF-UNKNOWN')}
function Get-TGFRegistryPlan {param($Command) if($Command -eq 'static'){$plan}}
function Test-Path {param($LiteralPath,$PathType) $LiteralPath -like '*TGF-OK*'}
function Get-Item {param($LiteralPath,$ErrorAction) [pscustomobject]@{Attributes=[IO.FileAttributes]::Normal;Length=100}}
function Import-Clixml {param($LiteralPath,$ErrorAction) $saved}
function Read-TGFRegistryValue {param($Target) V $Target.Name 1}
$r=Get-TGFTweakDrift
if($r.Rows.Count -ne 4 -or @($r.Rows|Where-Object Status -eq 'Passend').Count -ne 1 -or @($r.Rows|Where-Object Status -eq 'Sicherung fehlt').Count -ne 1 -or @($r.Rows|Where-Object Status -eq 'Ungeprüft').Count -ne 2){throw 'Scan statuses incorrect'}
$json=ConvertTo-TGFDriftExport $r|ConvertTo-Json -Depth 5
if($json -match 'TGF-OK|HKCU|Example|Test' -or ($json|ConvertFrom-Json).Counts.Passend -ne 1){throw 'Export exposed detail'}
. (Join-Path $PSScriptRoot '..\src\gui\TweakDriftView.ps1')
if(-not (Show-TGFTweakDrift -SelfTest).Success){throw 'WPF self-test failed'}
'PASS target, original, partial, unexpected, missing backup, unknown, privacy export, WPF'