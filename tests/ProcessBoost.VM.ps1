#Requires -Version 5.1
# Explicitly run only in the disposable Windows 10 TGF5-LAB guest as TGFTest.
param([switch]$RunInDisposableLab)
$ErrorActionPreference='Stop'
if(!$RunInDisposableLab){throw 'Explicit -RunInDisposableLab is required.'}
if([Environment]::UserName -cne 'TGFTest' -or [Net.Dns]::GetHostName() -ine 'TGF5-LAB'){throw 'Only TGFTest on TGF5-LAB is allowed.'}
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$principal=New-Object Security.Principal.WindowsPrincipal($identity)
if($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Run unelevated as TGFTest.'}
$computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
$os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
if($computer.Name -ine 'TGF5-LAB' -or (($computer.Manufacturer+' '+$computer.Model) -notmatch '(?i)virtual|vmware|kvm|qemu') -or $os.ProductType -ne 1 -or [int]$os.BuildNumber -lt 10240 -or [int]$os.BuildNumber -ge 22000){throw 'Disposable Windows 10 virtual guest required.'}
if($env:SystemRoot -ine 'C:\Windows'){throw 'Expected Windows 10 system root C:\Windows.'}
$notepad='C:\Windows\System32\notepad.exe'
if(!(Test-Path -LiteralPath $notepad -PathType Leaf)){throw 'Classic Notepad is unavailable.'}
. (Join-Path $PSScriptRoot '..\src\core\ProcessBoost.ps1')
$owned=$null;$session=$null;$start=0;$cleanupError=$null
try {
 $owned=Start-Process -FilePath $notepad -PassThru -ErrorAction Stop
 $start=$owned.StartTime.ToUniversalTime().Ticks
 if(!$owned.WaitForInputIdle(10000)){throw 'Notepad did not become ready.'}
 $owned.Refresh();if($owned.HasExited -or $owned.MainWindowHandle -eq [IntPtr]::Zero){throw 'Own Notepad window unavailable.'}
 $initial=[bool]$owned.PriorityBoostEnabled
 $session=New-TGFProcessBoostPreview -Id $owned.Id -Enabled (!$initial)
 if($session.Before -ne $initial -or $session.After -eq $initial){throw 'Preview mismatch.'}
 $null=Invoke-TGFProcessBoostApply $session -Confirmed
 $owned.Refresh();if([bool]$owned.PriorityBoostEnabled -eq $initial){throw 'Apply readback mismatch.'}
 $null=Undo-TGFProcessBoost $session
 $owned.Refresh();if([bool]$owned.PriorityBoostEnabled -ne $initial){throw 'Undo readback mismatch.'}
 $null=Invoke-TGFProcessBoostApply $session -Confirmed
 $null=Close-TGFProcessBoostSession $session;$session=$null
 $owned.Refresh();if([bool]$owned.PriorityBoostEnabled -ne $initial){throw 'Close restore mismatch.'}
} finally {
 if($session){try{Close-TGFProcessBoostSession $session|Out-Null}catch{$cleanupError='Restore could not be verified: '+$_.Exception.Message}}
 if($owned){
  try{$owned.Refresh();if(!$owned.HasExited -and $owned.StartTime.ToUniversalTime().Ticks -eq $start){if(!$owned.CloseMainWindow()){$cleanupError='Own Notepad did not accept close.'}elseif(!$owned.WaitForExit(5000)){$cleanupError='Own Notepad did not close in time.'}}}catch{$cleanupError='Own Notepad cleanup: '+$_.Exception.Message}finally{$owned.Dispose()}
 }
}
if($cleanupError){throw $cleanupError}
Write-Output 'PASS own Notepad: opposite state, readback, undo, close restoration and cleanup'
