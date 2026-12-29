#Requires -Version 5.1
# In-memory test of the actual A/B/A controller. No powercfg or administrator access is used.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\Experiment.ps1')
. (Join-Path $root 'gui\ExperimentView.ps1')
if (-not (Show-TGFExperimentView -SelfTest).Success) { throw 'Trial window failed.' }
$script:guid='44444444-4444-4444-4444-444444444444'
$script:setting=5
$script:staged=$null
$script:writes=@()
$script:interrupt=$false
function Assert-TGFWriteAccess {}
function Invoke-TGFSerialized { param([scriptblock]$Operation) & $Operation }
function Get-TGFActivePowerGuid { $script:guid }
function Get-TGFTrialState {
    param($Setting)
    @{ Scheme=$script:guid; Value=if ($Setting -eq 'Maximum'){100}else{$script:setting}; OnAC=$true }
}
function Invoke-TGFPowerCfg {
    param($Arguments)
    if ($Arguments[0] -eq '/setacvalueindex') {
        if (-not $script:staged) { throw 'Write without backup' }
        $script:setting=[int]$Arguments[4]
        $script:writes+=$script:setting
    }
}
function Save-TGFTrialState { param($Trial) $script:staged=$Trial.Clone() }
function Test-Path { param($LiteralPath,$PathType) return ($null -ne $script:staged) }
function Get-Content { param($LiteralPath,$Encoding,[switch]$Raw,$ErrorAction) $script:staged | ConvertTo-Json }
function Remove-Item { param($LiteralPath,$ErrorAction) if ($LiteralPath -ne $script:TrialFile) { throw 'Wrong state path' }; $script:staged=$null }
function Test-CPUBenchmark {
    if ($script:interrupt -and $script:setting -eq 100) { throw [OperationCanceledException]::new('Test interruption') }
    @{Score=if ($script:setting -eq 100) { 120 } else { 100 }}
}
$sync=@{CancelRequested=$false}
$result=Start-TGFTrial -Setting Minimum -Target 100 -Expected 5 -Scheme $script:guid -Sync $sync
if (-not $result.Restored -or $result.Delta -ne 20 -or $result.B.Samples.Count -ne 3 -or $script:staged -or ($script:writes -join ',') -ne '100,5') { throw 'Invalid trial or restoration' }
$script:interrupt=$true
try { $null=Start-TGFTrial Minimum 100 5 $script:guid $sync; throw 'No cancellation' } catch [OperationCanceledException] {}
if ($script:setting -ne 5 -or $script:staged) { throw 'Cancellation leaked value' }
$script:staged=@{Setting='Minimum';Original=5;Target=100;Scheme=$script:guid;Version=1}
$script:setting=50
$blocked=$false
try { Restore-TGFTrial } catch { $blocked=$_.Exception.Message -like '*Externe*' }
if (-not $blocked -or $script:setting -ne 50 -or -not $script:staged) { throw 'External change overwritten' }
$script:setting=100
Restore-TGFTrial
if ($script:setting -ne 5 -or $script:staged) { throw 'Recovery failed' }
'PASS: CPU trial A/B/A, cancel, external-change guard, restart recovery and WPF'
