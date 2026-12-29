#Requires -Version 5.1
# Dedicated child process. The selected game process itself is never launched.
param([int]$ParentId, [int]$GameId, [string]$ExpectedPath, [string]$RecoveryFile, [string]$CancelEvent, [switch]$PriorityBoost, [switch]$PhysicalCores, [string]$StatusFile)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'GameCenter.ps1')
$game=$null; $record=$null; $owned=$false; $cancel=$null; $statusOwned=$false; $coreBlockReason=$null
function Write-GameGuardianStatus([string]$Message) {
    if($statusOwned){[IO.File]::WriteAllText($StatusFile,$Message,[Text.UTF8Encoding]::new($false))}
}
try {
    if($StatusFile){$status=[IO.File]::Open($StatusFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::Read);$status.Dispose();$statusOwned=$true}
    if($CancelEvent){$cancel=[Threading.EventWaitHandle]::OpenExisting($CancelEvent)}
    $parent=Get-Process -Id $ParentId -ErrorAction Stop
    $game=Get-Process -Id $GameId -ErrorAction Stop
    if($game.SessionId -ne $parent.SessionId -or -not [string]::Equals($game.MainModule.FileName,$ExpectedPath,[StringComparison]::OrdinalIgnoreCase)) {throw 'Process path or session mismatch'}
    if(-not $PriorityBoost -and -not $PhysicalCores){throw 'Keine Option ausgewählt.'}
    $record=@{PriorityBoost=[bool]$PriorityBoost;PhysicalCores=[bool]$PhysicalCores;Pid=$GameId;StartTicks=$game.StartTime.ToUniversalTime().Ticks;Path=$ExpectedPath;Priority=[string]$game.PriorityClass;GuardianId=$PID;GuardianStartTicks=(Get-Process -Id $PID).StartTime.ToUniversalTime().Ticks}
    if($record.PriorityBoost -and -not (Test-TGFGamePriorityIncrease -Current $game.PriorityClass)) {
        $record.PriorityBoost=$false
        Write-GameGuardianStatus 'Priorität bereits AboveNormal, High oder Realtime. Kein Prioritätsboost nötig.'
    }
    if(-not $record.PriorityBoost -and -not $PhysicalCores){return}
    if($PhysicalCores){
        if(-not [Environment]::Is64BitProcess){throw '64-Bit-PowerShell ist für die Affinität erforderlich.'}
        . (Join-Path $PSScriptRoot 'HardwareDoctor.ps1')
        [uint64]$current=[BitConverter]::ToUInt64([BitConverter]::GetBytes($game.ProcessorAffinity.ToInt64()),0)
        [uint64]$desired=Get-TGFPhysicalCoreMask -CpuSets @(Get-TGFWindowsCpuSets) -AllowedMask $current
        $threshold=Test-TGFGameCoreThreshold -Mask $desired
        if(-not $threshold.Allowed){$record.PhysicalCores=$false;$coreBlockReason="Kernmodus verweigert: $($threshold.Cores) Kerne. $($threshold.Reason)";Write-GameGuardianStatus $coreBlockReason}
        $record.OriginalAffinity=$current.ToString([Globalization.CultureInfo]::InvariantCulture)
        $record.TargetAffinity=$desired.ToString([Globalization.CultureInfo]::InvariantCulture)
    }
    if(-not $record.PriorityBoost -and -not $record.PhysicalCores){return}
    # Refuse to overwrite an existing recovery record.
    $json=$record | ConvertTo-Json -Compress
    $file=[IO.File]::Open($RecoveryFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None); $owned=$true
    try { $writer=[IO.StreamWriter]::new($file,[Text.UTF8Encoding]::new($false)); try {$writer.Write($json);$writer.Flush();$file.Flush($true)} finally {$writer.Dispose()} } finally {$file.Dispose()}
    $parent.Refresh(); if($parent.HasExited -or ($cancel -and $cancel.WaitOne(0))){return}
    if($record.PriorityBoost){
        $game.Refresh()
        if([string]$game.PriorityClass -cne $record.Priority -or -not (Test-TGFGamePriorityIncrease -Current $game.PriorityClass)) {
            $record.PriorityBoost=$false
            $record | ConvertTo-Json -Compress | Set-Content -LiteralPath $RecoveryFile -Encoding UTF8 -ErrorAction Stop
            Write-GameGuardianStatus 'Priorität wurde zwischenzeitlich geändert. Kein Prioritätsboost angewendet.'
        } else {
            $game.PriorityClass=[Diagnostics.ProcessPriorityClass]::AboveNormal
            if($coreBlockReason){Write-GameGuardianStatus ("Priorität erhöht. "+$coreBlockReason)}else{Write-GameGuardianStatus 'Priorität auf AboveNormal erhöht; Rücknahme ist vorbereitet.'}
        }
    }
    if($record.PhysicalCores){
        Write-GameGuardianStatus 'Kernmodus wartet auf ein vorhandenes, reagierendes Spielfenster (höchstens 120 Sekunden).'
        $windowWait=[Diagnostics.Stopwatch]::StartNew()
        while($true){
            if($cancel -and $cancel.WaitOne(0)){return}
            $parent.Refresh();$game.Refresh();if($parent.HasExited -or $game.HasExited){return}
            if($game.MainWindowHandle -ne [IntPtr]::Zero -and $game.Responding){break}
            if($windowWait.Elapsed.TotalSeconds -ge 120){throw 'Kein reagierendes Spielfenster innerhalb von 120 Sekunden. Kernmodus wurde nicht angewendet.'}
            Start-Sleep -Seconds 1
        }
        [uint64]$expected=[uint64]::Parse($record.OriginalAffinity,[Globalization.CultureInfo]::InvariantCulture)
        [uint64]$actual=[BitConverter]::ToUInt64([BitConverter]::GetBytes($game.ProcessorAffinity.ToInt64()),0)
        if($actual -ne $expected){throw 'Prozess-Affinität wurde zwischenzeitlich geändert.'}
        $game.ProcessorAffinity=[IntPtr]::new([BitConverter]::ToInt64([BitConverter]::GetBytes([uint64]$desired),0))
        $game.Refresh(); if([BitConverter]::ToUInt64([BitConverter]::GetBytes($game.ProcessorAffinity.ToInt64()),0) -ne $desired){throw 'Prozess-Affinität konnte nicht bestätigt werden.'}
        if(-not $record.PriorityBoost -and $PriorityBoost){Write-GameGuardianStatus 'Prioritätsboost nicht nötig oder zwischenzeitlich geändert. Affinität auf physische Kerne begrenzt.'}
        elseif(-not $PriorityBoost){Write-GameGuardianStatus 'Affinität auf physische Kerne begrenzt; Rücknahme ist vorbereitet.'}
    }
    if(-not $record.PriorityBoost -and -not $record.PhysicalCores){return}
    $health=@{UnresponsiveSince=$null};$clock=[Diagnostics.Stopwatch]::StartNew()
    while($true) {
        if($cancel){if($cancel.WaitOne(1000)){break}}else{Start-Sleep -Seconds 1}
        $game.Refresh(); $parent.Refresh(); if($game.HasExited -or $parent.HasExited){break}
        if($record.PhysicalCores -and (Update-TGFGameWindowHealth -State $health -WindowPresent ($game.MainWindowHandle -ne [IntPtr]::Zero) -Responding $game.Responding -ElapsedSeconds $clock.Elapsed.TotalSeconds)) {
            [uint64]$currentMask=[BitConverter]::ToUInt64([BitConverter]::GetBytes($game.ProcessorAffinity.ToInt64()),0)
            if($currentMask -eq [uint64]$record.TargetAffinity){
                $affinityOnly=@{PriorityBoost=$false;PhysicalCores=$true;OriginalAffinity=$record.OriginalAffinity;TargetAffinity=$record.TargetAffinity}
                Restore-TGFGameProcessSettings -Process $game -Record $affinityOnly
                $reason='Kernmodus zurückgenommen: Spielfenster länger als 12 Sekunden ohne Reaktion.'
            } else {$reason='Kernmodus beendet: Spielfenster ohne Reaktion; eine zwischenzeitlich geänderte Affinität wurde beibehalten.'}
            $record.PhysicalCores=$false
            $record | ConvertTo-Json -Compress | Set-Content -LiteralPath $RecoveryFile -Encoding UTF8 -ErrorAction Stop
            Write-GameGuardianStatus $reason
            if(-not $record.PriorityBoost){break}
        }
    }
} catch { Write-GameGuardianStatus ('Spieloption konnte nicht angewendet werden: '+$_.Exception.Message); Write-Warning $_.Exception.Message }
finally {
    if($owned -and $record -and $game) {
        try { $game.Refresh(); if(-not $game.HasExited -and $game.StartTime.ToUniversalTime().Ticks -eq $record.StartTicks -and [string]::Equals($game.MainModule.FileName,$record.Path,[StringComparison]::OrdinalIgnoreCase)) { Restore-TGFGameProcessSettings -Process $game -Record $record }; Remove-Item -LiteralPath $RecoveryFile -ErrorAction Stop } catch { Write-Warning "Wiederherstellung offen: $RecoveryFile" }
    }
    if($cancel){$cancel.Dispose()}; if($game){$game.Dispose()}; if($parent){$parent.Dispose()}
}
