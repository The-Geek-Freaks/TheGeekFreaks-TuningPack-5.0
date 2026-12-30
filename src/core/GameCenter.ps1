#Requires -Version 5.1
# Gaming inventory reads launcher metadata only. It never launches a game.
function Get-TGFGameInventory {
    param([string[]]$SteamLibraries, [string]$EpicManifestDirectory)
    $games=[Collections.Generic.List[object]]::new()
    if (-not $PSBoundParameters.ContainsKey('SteamLibraries')) {
        $SteamLibraries=@()
        foreach($key in @('HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam')) {
            $v=Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
            $path=if($v.SteamPath){$v.SteamPath}else{$v.InstallPath}
            if($path){$SteamLibraries+= $path}
        }
        foreach($path in @($SteamLibraries)) {
            $file=Join-Path $path 'steamapps\libraryfolders.vdf'
            if(Test-Path -LiteralPath $file){ foreach($line in Get-Content -LiteralPath $file -Encoding UTF8 -ErrorAction SilentlyContinue){ if($line -match '^\s*"path"\s*"([^"]+)"'){ $SteamLibraries+=($Matches[1] -replace '\\\\','\') } } }
        }
        $SteamLibraries=@($SteamLibraries | Select-Object -Unique)
    }
    foreach($library in $SteamLibraries) {
        $apps=Join-Path $library 'steamapps'; if(-not (Test-Path -LiteralPath $apps)){continue}
        foreach($manifest in @(Get-ChildItem -LiteralPath $apps -Filter 'appmanifest_*.acf' -File -ErrorAction SilentlyContinue | Select-Object -First 10000)) {
            $content=Get-Content -LiteralPath $manifest.FullName -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
            $id=if($content -match '"appid"\s*"(\d+)"'){$Matches[1]}else{$null}; $name=if($content -match '"name"\s*"([^"]+)"'){$Matches[1]}else{$null}; $dir=if($content -match '"installdir"\s*"([^"\\/]+)"'){$Matches[1]}else{$null}
            if($id -and $name -and $dir){ $games.Add([pscustomobject]@{ Id="steam:$id"; Name=$name; Source='Steam'; InstallPath=(Join-Path (Join-Path $apps 'common') $dir); ExePath=$null }) }
        }
    }
    if(-not $PSBoundParameters.ContainsKey('EpicManifestDirectory')) { $EpicManifestDirectory=Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests' }
    if($EpicManifestDirectory -and (Test-Path -LiteralPath $EpicManifestDirectory)) {
        foreach($file in @(Get-ChildItem -LiteralPath $EpicManifestDirectory -Filter '*.item' -File -ErrorAction SilentlyContinue | Select-Object -First 10000)) {
            try { $item=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json; if($item.DisplayName -and $item.InstallLocation -and $item.AppName){ $exe=if($item.LaunchExecutable){Join-Path $item.InstallLocation $item.LaunchExecutable}else{$null}; $games.Add([pscustomobject]@{Id="epic:$($item.AppName)"; Name=$item.DisplayName; Source='Epic'; InstallPath=$item.InstallLocation; ExePath=$exe})} } catch { Write-Warning "Epic-Metadaten nicht lesbar: $($file.Name)" }
        }
    }
    return @($games | Sort-Object Id -Unique | Sort-Object Name)
}
function Get-TGFGameFpsAdvice {
    param([ValidateRange(1,1000)][double]$RefreshHz, [ValidateRange(1,1000)][double]$SustainedFps)
    # Advice is deliberately a measurement prompt, not an automatic system change.
    $cap=[Math]::Floor([Math]::Min($RefreshHz,$SustainedFps))
    return @{ SuggestedCap=$cap; Explanation='Als Ausgangspunkt im Spiel oder Treiber testen. Framezeiten, VRR-Bereich, Latenz und Bildqualität bestimmen die passende Grenze.' }
}
function Get-TGFGameOverlayInventory {
    $checks=@(@{Name='Steam';Process='steam'},@{Name='Discord';Process='Discord'},@{Name='NVIDIA';Process='NVIDIA Overlay'},@{Name='Xbox Game Bar';Process='GameBar'},@{Name='RTSS';Process='RTSS'})
    foreach($check in $checks){[pscustomobject]@{Name=$check.Name;Running=[bool](Get-Process -Name $check.Process -ErrorAction SilentlyContinue);Note='Laufender Prozess; Overlay-Aktivierung im Spiel nicht geprüft.'}}
}
function Get-TGFGameProfileStore {
    param([string]$Path=(Join-Path $env:LOCALAPPDATA 'TGF5\game-profiles.json'))
    if(-not (Test-Path -LiteralPath $Path)){return @()}
    try { $loaded=Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json; foreach($profile in $loaded){$profile} } catch { throw "Spielprofile konnten nicht gelesen werden: $($_.Exception.Message)" }
}
function Save-TGFGameProfileStore {
    param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Profiles,[string]$Path=(Join-Path $env:LOCALAPPDATA 'TGF5\game-profiles.json'))
    $parent=Split-Path -Parent $Path; if(-not (Test-Path -LiteralPath $parent)){New-Item -ItemType Directory -Path $parent -Force | Out-Null}
    $temp="$Path.$([guid]::NewGuid().ToString('N')).tmp"
    try { ConvertTo-Json -InputObject @($Profiles) -Depth 6 | Set-Content -LiteralPath $temp -Encoding UTF8; if(Test-Path -LiteralPath $Path){[IO.File]::Replace($temp,$Path,[System.Management.Automation.Language.NullString]::Value)}else{[IO.File]::Move($temp,$Path)} } finally { if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force} }
}
function Start-TGFGameBoost {
    param([Parameter(Mandatory)][string]$ExePath,[Parameter(Mandatory)][int]$ProcessId,[string]$CancelEvent,[switch]$PriorityBoost,[switch]$PhysicalCores,[switch]$ReportStatus)
    if(-not $PriorityBoost -and -not $PhysicalCores){throw 'Mindestens eine Option auswählen.'}
    $process=Get-Process -Id $ProcessId -ErrorAction Stop
    try { if($process.SessionId -ne (Get-Process -Id $PID).SessionId -or -not [string]::Equals($process.MainModule.FileName,$ExePath,[StringComparison]::OrdinalIgnoreCase)){throw 'Der ausgewählte Prozess gehört nicht zur ausgewählten EXE.'} } finally {$process.Dispose()}
    $folder=Join-Path $env:LOCALAPPDATA 'TGF5\game-recovery'
    if(-not (Test-Path -LiteralPath $folder)){New-Item -ItemType Directory -Path $folder -Force | Out-Null}
    $record=Join-Path $folder "priority-$ProcessId.json"
    if(Test-Path -LiteralPath $record){throw 'Für diesen Prozess besteht bereits eine Wiederherstellungsdatei.'}
    $guardian=Join-Path $PSScriptRoot 'GameGuardian.ps1'
    $powershell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $arguments=@('-NoProfile','-NonInteractive','-File',('"'+$guardian+'"'),'-ParentId',$PID,'-GameId',$ProcessId,'-ExpectedPath',('"'+$ExePath+'"'),'-RecoveryFile',('"'+$record+'"'))
    if($PriorityBoost){$arguments+='-PriorityBoost'}; if($PhysicalCores){$arguments+='-PhysicalCores'}
    if($CancelEvent){$arguments+=@('-CancelEvent',('"'+$CancelEvent+'"'))}
    $statusFile=$null
    if($ReportStatus){$statusFile=Join-Path $folder ('status-'+[guid]::NewGuid().ToString('N')+'.txt'); $arguments+=@('-StatusFile',('"'+$statusFile+'"'))}
    $child=Start-Process -FilePath $powershell -ArgumentList $arguments -WindowStyle Hidden -PassThru -ErrorAction Stop
    return @{Started=$true; GuardianId=$child.Id; RecoveryFile=$record; StatusFile=$statusFile; Note='Der Helfer prüft die gewählten Optionen.'}
}
function Test-TGFGamePriorityIncrease {
    param([Parameter(Mandatory)][Diagnostics.ProcessPriorityClass]$Current)
    return ($Current -in @([Diagnostics.ProcessPriorityClass]::Idle,[Diagnostics.ProcessPriorityClass]::BelowNormal,[Diagnostics.ProcessPriorityClass]::Normal))
}
function Restore-TGFGameBoost {
    param([Parameter(Mandatory)][string]$RecoveryFile)
    $record=Get-Content -LiteralPath $RecoveryFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $guardian=Get-Process -Id $record.GuardianId -ErrorAction SilentlyContinue
    if($guardian -and $guardian.StartTime.ToUniversalTime().Ticks -eq $record.GuardianStartTicks){throw 'Der zuständige Helfer ist noch aktiv.'}
    $process=Get-Process -Id $record.Pid -ErrorAction SilentlyContinue
    if($process){ try { if($process.StartTime.ToUniversalTime().Ticks -eq $record.StartTicks -and [string]::Equals($process.MainModule.FileName,$record.Path,[StringComparison]::OrdinalIgnoreCase)) { Restore-TGFGameProcessSettings -Process $process -Record $record } } finally {$process.Dispose()} }
    Remove-Item -LiteralPath $RecoveryFile -ErrorAction Stop
}
function Get-TGFAdditionalGameInventory {
    # These are discoverable installed entries, not a complete account library.
    $games=[Collections.Generic.List[object]]::new()
    $ubisoft='HKLM:\SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs'
    foreach($key in @(Get-ChildItem -LiteralPath $ubisoft -ErrorAction SilentlyContinue)) {
        $props=Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
        if(-not $props.InstallDir){continue}
        $id=$key.PSChildName; $name=(Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\UPlay Install $id" -ErrorAction SilentlyContinue).DisplayName
        if(-not $name){$name="Ubisoft Spiel $id"}
        $games.Add([pscustomobject]@{Id="ubisoft:$id";Name=$name;Source='Ubisoft';InstallPath=$props.InstallDir;ExePath=$null})
    }
    foreach($base in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
        foreach($key in @(Get-ChildItem -LiteralPath $base -ErrorAction SilentlyContinue)) {
            $props=Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
            if(-not $props.DisplayName -or -not $props.InstallLocation -or $props.Publisher -notmatch 'Electronic Arts|EA Games') {continue}
            if(-not (Test-Path -LiteralPath (Join-Path $props.InstallLocation '__Installer\installerdata.xml'))){continue}
            $games.Add([pscustomobject]@{Id="ea:$($key.PSChildName)";Name=$props.DisplayName;Source='EA';InstallPath=$props.InstallLocation;ExePath=$null})
        }
    }
    if(Get-Command Get-AppxPackage -ErrorAction SilentlyContinue) {
        foreach($pkg in @(Get-AppxPackage -ErrorAction SilentlyContinue)) {
            if($pkg.InstallLocation -and (Test-Path -LiteralPath (Join-Path $pkg.InstallLocation 'MicrosoftGame.config'))) {
                $games.Add([pscustomobject]@{Id="xbox:$($pkg.PackageFamilyName)";Name=$pkg.Name;Source='Xbox / Microsoft Store';InstallPath=$pkg.InstallLocation;ExePath=$null})
            }
        }
    }
    return @($games | Sort-Object Id -Unique | Sort-Object Name)
}
function New-TGFGameGpuValue {
    param([AllowEmptyString()][string]$Current,[ValidateSet('PowerSaving','HighPerformance')][string]$Preference)
    $value=if($Preference -eq 'PowerSaving'){'1'}else{'2'}
    $matches=[regex]::Matches($Current,'(?i)(?:^|;)\s*GpuPreference\s*=\s*[^;]*')
    if($matches.Count -gt 1){throw 'Mehrdeutige GPU-Einstellung; Windows-Grafikeinstellungen verwenden.'}
    if($matches.Count -eq 1){return [regex]::Replace($Current,'(?i)(?<=^|;)\s*GpuPreference\s*=\s*[^;]*',"GpuPreference=$value",1)}
    if($Current -and -not $Current.EndsWith(';')){$Current+=';'}
    return "$Current`GpuPreference=$value;"
}
function Invoke-TGFGameGpuPreference {
    param([Parameter(Mandatory)][string]$ExePath,[ValidateSet('PowerSaving','HighPerformance')][string]$Preference='HighPerformance',[switch]$Undo)
    if([IO.Path]::GetExtension($ExePath) -ine '.exe' -or -not [IO.Path]::IsPathRooted($ExePath) -or -not (Test-Path -LiteralPath $ExePath -PathType Leaf)){throw 'Bitte eine vorhandene EXE-Datei auswählen.'}
    $path=[IO.Path]::GetFullPath($ExePath); $sha=[Security.Cryptography.SHA256]::Create(); try {$hash=([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($path.ToUpperInvariant())))).Replace('-','')} finally {$sha.Dispose()}
    . (Join-Path $PSScriptRoot 'RegistryChanges.ps1')
    $target=@{Path='HKCU:\Software\Microsoft\DirectX\UserGpuPreferences'; Name=$path; Exists=$true; Kind='String'; Value=''}
    $old=Read-TGFRegistryValue $target
    if($old.Exists -and $old.Kind -ne 'String'){throw 'Vorhandene GPU-Einstellung hat einen unerwarteten Typ.'}
    if(-not $Undo){$target.Value=New-TGFGameGpuValue -Current ([string]$old.Value) -Preference $Preference}
    $backup=Join-Path $env:LOCALAPPDATA 'TGF5\game-gpu-backups'
    if(-not (Test-Path -LiteralPath $backup)){if($Undo){throw 'Keine Sicherung vorhanden.'}; New-Item -ItemType Directory -Path $backup -Force | Out-Null}
    $previousConfig=$script:Config
    try {
        $script:Config=@{BackupPath=$backup}
        Invoke-TGFSerialized {
            if(Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "TGF5\app-gpu-fields\$hash.clixml")){throw 'Für diese EXE gibt es eine Sicherung in der Tweak-Prüfung. Zuerst dort zurücknehmen.'}
            if(!(Test-TGFRegistryEqual (Read-TGFRegistryValue $target) $old)){throw 'Die GPU-Auswahl wurde zwischenzeitlich geändert.'}
            Invoke-TGFRegistryChangeCore -Id "gamegpu-$hash" -Plan @($target) -Undo:$Undo
        }
    } finally { $script:Config=$previousConfig }
    return @{Success=$true; Path=$path; Preference=$Preference; Restored=[bool]$Undo}
}
function Get-TGFGameCompatibility {
    param([string]$InstallPath)
    $detected=[Collections.Generic.List[string]]::new()
    if($InstallPath -and (Test-Path -LiteralPath $InstallPath -PathType Container)) {
        foreach($marker in @(@{Name='Easy Anti-Cheat';Path='EasyAntiCheat'},@{Name='Easy Anti-Cheat';Path='EasyAntiCheat_EOS'},@{Name='BattlEye';Path='BattlEye'})) {
            if(Test-Path -LiteralPath (Join-Path $InstallPath $marker.Path)){if(-not $detected.Contains($marker.Name)){$detected.Add($marker.Name)}}
        }
    }
    return @{ Detected=@($detected.ToArray()); Note='Erkennung anhand bekannter Ordner ist unvollständig. Overlays und Prozesspriorität können je Spiel oder Schutzsoftware unterschiedlich funktionieren. Keine Garantie für Kompatibilität; Herstellerhinweise prüfen.' }
}
function Get-TGFGameSessionProcesses {
    param([Parameter(Mandatory)][string]$ExePath)
    $name=[IO.Path]::GetFileNameWithoutExtension($ExePath); $session=(Get-Process -Id $PID).SessionId
    foreach($p in @(Get-Process -Name $name -ErrorAction SilentlyContinue)) {
        try { if($p.SessionId -eq $session -and [string]::Equals($p.MainModule.FileName,$ExePath,[StringComparison]::OrdinalIgnoreCase)){[pscustomobject]@{Id=$p.Id;StartTicks=$p.StartTime.ToUniversalTime().Ticks;Key="$($p.Id):$($p.StartTime.ToUniversalTime().Ticks)"}} } catch { } finally { $p.Dispose() }
    }
}
function Get-TGFNewGameProcesses {
    param([array]$Current,[string[]]$Existing)
    return @($Current | Where-Object { $_.Key -notin $Existing })
}
function Get-TGFFrameBudget {
    param([Parameter(Mandatory)][double]$RefreshHz,[Parameter(Mandatory)][double]$TargetFps,[Parameter(Mandatory)][double]$SustainedFps,[switch]$VrrConfirmed,[double]$ReservePercent=3)
    foreach($value in @($RefreshHz,$TargetFps,$SustainedFps)) { if([double]::IsNaN($value) -or [double]::IsInfinity($value) -or $value -lt 1 -or $value -gt 1000){throw 'Hz und FPS müssen zwischen 1 und 1000 liegen.'} }
    if([double]::IsNaN($ReservePercent) -or [double]::IsInfinity($ReservePercent) -or $ReservePercent -lt 0.1 -or $ReservePercent -gt 25){throw 'VRR-Reserve muss zwischen 0,1 und 25 Prozent liegen.'}
    $vrrCap=$null
    if($VrrConfirmed){
        $vrrCeiling=[Math]::Floor($RefreshHz*(1-$ReservePercent/100))
        if($vrrCeiling -lt 1){throw 'Frequenz und Reserve ergeben kein gültiges FPS-Limit.'}
        $vrrCap=[Math]::Min($vrrCeiling,[Math]::Floor($SustainedFps))
    }
    $divisors=@(foreach($n in 1..4){[pscustomobject]@{Divisor=$n;Fps=[Math]::Round($RefreshHz/$n,3);FrameMs=[Math]::Round(1000*$n/$RefreshHz,3)}})
    $warnings=@()
    if($TargetFps -gt $SustainedFps){$warnings+='Das Ziel liegt über den angegebenen stabilen FPS; Einbrüche sind möglich.'}
    if($TargetFps -gt $RefreshHz){$warnings+='Das Ziel liegt über der Monitorfrequenz; zusätzliche Bilder werden nicht alle als eigene Bildwechsel sichtbar.'}
    $warnings+='Teiler sind rechnerische Ausgangspunkte für feste Bildwiederholraten. VRR, V-Sync, Eingabelatenz und die erreichbare Leistung im jeweiligen Spiel selbst prüfen.'
    return @{VrrCap=$vrrCap;VrrConfirmed=[bool]$VrrConfirmed;ReservePercent=$ReservePercent;RefreshHz=$RefreshHz;TargetFps=$TargetFps;FrameMs=1000/$TargetFps;RefreshMs=1000/$RefreshHz;Divisors=$divisors;Warnings=$warnings}
}
function Get-TGFGameDisplayChoices {
    param([Parameter(Mandatory)][array]$Snapshots)
    foreach($display in $Snapshots){if($display.Current -match '·\s*([0-9]+)\s*Hz'){$hz=[int]$Matches[1];if($hz -ge 1 -and $hz -le 1000){[pscustomobject]@{Label="$($display.SourceName) · $($display.Current)";Hz=$hz}}}}
}
function Get-TGFPhysicalCoreMask {
    param([Parameter(Mandatory)][array]$CpuSets,[Parameter(Mandatory)][uint64]$AllowedMask)
    if(-not $CpuSets.Count -or $AllowedMask -eq 0){throw 'CPU-Topologie oder Prozess-Affinität fehlt.'}
    $groups=@($CpuSets | Select-Object -ExpandProperty Group -Unique)
    if($groups.Count -ne 1 -or $groups[0] -ne 0){throw 'Mehrere Prozessorgruppen werden für diesen Tweak nicht unterstützt.'}
    [uint64]$known=0; [uint64]$chosen=0; $cores=@{}; $indices=@{}
    foreach($item in @($CpuSets | Sort-Object Logical)) {
        $i=[int]$item.Logical; if($i -lt 0 -or $i -gt 63 -or $indices.ContainsKey($i)){throw 'Ungültige CPU-Topologie.'};$indices[$i]=$true
        [uint64]$bit=[uint64]1 -shl $i; $known=$known -bor $bit
        if(($AllowedMask -band $bit) -ne 0 -and -not $cores.ContainsKey([string]$item.Core)){$cores[[string]$item.Core]=$true;$chosen=$chosen -bor $bit}
    }
    if(($AllowedMask -band (-bnot $known)) -ne 0 -or $chosen -eq 0){throw 'Prozess-Affinität und CPU-Topologie stimmen nicht überein.'}
    return $chosen
}
function Restore-TGFGameProcessSettings {
    param($Process,$Record)
    if(($null -eq $Record.PriorityBoost -or $Record.PriorityBoost) -and $Process.PriorityClass -eq [Diagnostics.ProcessPriorityClass]::AboveNormal) {
        $original=[Diagnostics.ProcessPriorityClass][Enum]::Parse([Diagnostics.ProcessPriorityClass],$Record.Priority)
        $Process.PriorityClass=$original; $Process.Refresh(); if($Process.PriorityClass -ne $original){throw 'Priorität konnte nicht bestätigt werden.'}
    }
    if($Record.PhysicalCores -and $Record.TargetAffinity -and $Record.OriginalAffinity) {
        [uint64]$target=[uint64]::Parse([string]$Record.TargetAffinity,[Globalization.CultureInfo]::InvariantCulture)
        [uint64]$originalMask=[uint64]::Parse([string]$Record.OriginalAffinity,[Globalization.CultureInfo]::InvariantCulture)
        $current=[BitConverter]::ToUInt64([BitConverter]::GetBytes($Process.ProcessorAffinity.ToInt64()),0)
        if($current -eq $target) {
            $Process.ProcessorAffinity=[IntPtr]::new([BitConverter]::ToInt64([BitConverter]::GetBytes($originalMask),0));$Process.Refresh()
            $check=[BitConverter]::ToUInt64([BitConverter]::GetBytes($Process.ProcessorAffinity.ToInt64()),0)
            if($check -ne $originalMask){throw 'Prozess-Affinität konnte nicht wiederhergestellt werden.'}
        }
    }
}
function Test-TGFGameCoreThreshold {
    param([Parameter(Mandatory)][uint64]$Mask)
    $count=0; for($i=0;$i -lt 64;$i++){if(($Mask -band ([uint64]1 -shl $i)) -ne 0){$count++}}
    return @{Allowed=($count -ge 8);Cores=$count;Minimum=8;Reason='Konservative TGF-Schwelle: mindestens acht verbleibende physische Kerne.'}
}
function Update-TGFGameWindowHealth {
    param([hashtable]$State,[bool]$WindowPresent,[bool]$Responding,[double]$ElapsedSeconds)
    if(-not $WindowPresent -or $Responding){$State.UnresponsiveSince=$null;return $false}
    if($null -eq $State.UnresponsiveSince){$State.UnresponsiveSince=$ElapsedSeconds;return $false}
    return (($ElapsedSeconds - [double]$State.UnresponsiveSince) -gt 12)
}
