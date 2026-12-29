#Requires -Version 5.1
# Only simulate an invented service. Production OS access methods are replaced before use.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\core\ServiceChanges.ps1')
$script:record = @{ State='Running'; StartMode='Auto'; AcceptStop=$true }
$script:backup = $null
$script:reject = $false
$script:allowed = $false
function Test-TGFServiceAccess {param($Name,$Running) $script:allowed}
function Read-TGFServiceRecord { $script:record }
function Read-TGFServiceSnapshot { $script:backup }
function Clear-TGFServiceSnapshot { $script:backup = $null }
function New-TGFServiceSnapshot {
    param($Plan,$Id,$service,$path)
    $script:backup = @{ Id=$Id; AppliedType=$Plan.StartupType; Name=$Plan.Name; Original=$service.Clone() }
    return $script:backup
}
function Set-TGFServiceTarget {
    param($Plan,$service)
    $service.State = 'Stopped'
    if ($script:reject) { throw 'Simulated failure' }
    $service.StartMode = $Plan.StartupType
}
function Restore-TGFServiceSnapshot { param($Plan,$saved) $script:record = $saved.Original.Clone() }
$commands = (Get-Content (Join-Path $PSScriptRoot '..\src\catalog\services_complete.json') -Raw -Encoding UTF8 | ConvertFrom-Json).tweaks
$sample = $commands | ForEach-Object { Get-TGFServicePlan $_.applyCommand } | Where-Object { $_ } | Select-Object -First 1
if (-not $sample -or -not $sample.StartupType) { throw 'No supported sample' }
$sample.Name = 'TGFTestService'
$denied=$false
try{$null=Invoke-TGFServiceChange 'owner' $sample}catch{$denied=$_.Exception.Message -like '*Wiederherstellung*'}
if(!$denied -or $script:backup -or $record.State -ne 'Running'){throw 'Service modified without recovery rights'}
$script:allowed=$true
if(Test-TGFServiceStopSupported @{Name='TabletInputService';State='Running';AcceptStop=$true}){throw 'Protected running input host allowed'}
if(!(Test-TGFServiceStopSupported @{Name='TGFTest';State='Stopped';AcceptStop=$false})){throw 'Stopped service incorrectly blocked'}
$script:record.AcceptStop=$false
$denied=$false
try{$null=Invoke-TGFServiceChange 'owner' $sample}catch{$denied=$_.Exception.Message -like '*keinen Stopp*'}
if(!$denied -or $script:backup -or $script:record.State -ne 'Running'){throw 'Service modified although it cannot be stopped'}
$script:record.AcceptStop=$true
if (Get-TGFServicePlan ($commands[0].applyCommand + '; Write-Host extra')) { throw 'Trailing expressions must be rejected' }
$null = Invoke-TGFServiceChange 'owner' $sample
$null = Invoke-TGFServiceChange 'owner' $sample
if (-not (Test-TGFServicePlan $sample)) { throw 'Expected target state' }
try { $null = Invoke-TGFServiceChange 'other' $sample -Undo; throw 'Wrong owner accepted' } catch { if ($_ -notmatch 'Another tweak') { throw } }
$savedMode=$record.StartMode
$record.StartMode=if($sample.StartupType -eq 'Disabled'){'Manual'}else{'Disabled'}
$denied=$false;try{$null=Invoke-TGFServiceChange 'owner' $sample -Undo}catch{$denied=$_.Exception.Message -like '*zwischenzeitlich*'}
if(!$denied -or !$script:backup){throw 'External service state overwritten'}
$record.StartMode=$savedMode
$null = Invoke-TGFServiceChange 'owner' $sample -Undo
if ($script:backup -or $script:record.StartMode -ne 'Auto' -or $script:record.State -ne 'Running') { throw 'Restore failed' }
$script:reject = $true
try { $null = Invoke-TGFServiceChange 'owner' $sample; throw 'Failure hidden' } catch { if ($_ -notmatch 'Simulated failure') { throw } }
if ($script:backup -or $script:record.State -ne 'Running') { throw 'Partial write not recovered' }
'PASS: service parser, repeated apply, wrong owner, restore and interrupted change'

$script:attempts=0
function Start-Sleep {param($Milliseconds) $script:attempts++}
function Read-TGFServiceRecord {if($script:attempts -lt 2){return @{State='Start Pending';StartMode='Manual'}};return @{State='Stopped';StartMode='Manual'}}
if((Read-TGFStableService $sample).State -ne 'Stopped' -or $script:attempts -ne 2){throw 'Transient service state not re-checked'}
function Read-TGFServiceRecord {@{State='Stop Pending';StartMode='Manual'}}
$script:attempts=0;$blocked=$false
try{$null=Read-TGFStableService $sample}catch{$blocked=$true}
if(!$blocked -or $script:attempts -ne 6){throw 'Unbounded or ignored pending service'}
'PASS bounded pending service retry'
