#Requires -Version 5.1
function ConvertFrom-TGFStartupEvent {
    param([Parameter(Mandatory)]$Event)
    $xml=[xml]$Event.ToXml();$data=@{}
    foreach($part in $xml.Event.EventData.Data){$data[[string]$part.Name]=[string]$part.'#text'}
    function Read-TGFEventTime([string]$field) {
        $ms=[uint32]0
        if([uint32]::TryParse([string]$data[$field],[ref]$ms)){return [long]$ms}
        return $null
    }
    $types=@{101='Autostart';102='Treiber';103='Dienst';104='Systemkern';105='Prefetch (Vordergrund)';106='Prefetch (Hintergrund)'
             107='Computerrichtlinie';108='Benutzerrichtlinie';109='Gerät';110='Sitzungsverwaltung'}
    $id=[int]$Event.Id
    if($id -eq 100){
        $started=[DateTimeOffset]::MinValue
        $time=if([DateTimeOffset]::TryParse($data.BootStartTime,[ref]$started)){$started.LocalDateTime}else{$Event.TimeCreated}
        [pscustomobject]@{
            EventId=100;Time=$time;Type='Systemstart';Name='Windows'
            DurationMs=Read-TGFEventTime 'BootTime';MainPathMs=Read-TGFEventTime 'MainPathBootTime'
            ExplorerMs=Read-TGFEventTime 'BootExplorerInitTime';ImpactMs=$null
            PostBootMs=Read-TGFEventTime 'BootPostBootTime';StartupApps=Read-TGFEventTime 'BootNumStartupApps'
            AfterInstall=$data.BootIsRebootAfterInstall -in '1','true'
            Detail='Windows Diagnostics-Performance, Ereignis 100. Explorer-Initialisierung beim Systemstart.'
        }
    }elseif($types.ContainsKey($id)){
        $name=if($data.FriendlyName){$data.FriendlyName}else{$data.Name}
        [pscustomobject]@{
            EventId=$id;Time=$Event.TimeCreated;Type=$types[$id];Name=$name
            DurationMs=Read-TGFEventTime 'TotalTime';ImpactMs=Read-TGFEventTime 'DegradationTime'
            ExplorerMs=$null;MainPathMs=$null;PostBootMs=$null;StartupApps=$null;AfterInstall=$false
            Detail="Windows Diagnostics-Performance · $id"
        }
    }
}
function Get-TGFStartupStatistics {
    param([object[]]$Events=@(),[int]$Window=5,[Nullable[datetime]]$Since=$null)
    if($Window -notin 3,5,10){throw 'Ungültiges Messfenster.'}
    $boots=@($Events|Where-Object {$_.EventId -eq 100 -and $_.DurationMs -gt 0 -and $_.Time -and -not $_.AfterInstall}|Sort-Object Time -Descending)
    $delays=@($Events|Where-Object {$_.EventId -ge 101 -and $_.EventId -le 110 -and $_.ImpactMs -gt 0}|Sort-Object ImpactMs -Descending)
    function Get-TGFStartupMedian([object[]]$Rows,[string]$Field='DurationMs'){
        $values=@($Rows|Where-Object {$null -ne $_.$Field}|ForEach-Object {[double]$_.$Field}|Sort-Object)
        $n=$values.Count
        if(-not $n){return $null}
        $middle=[int][Math]::Floor($n/2.0)
        if($n%2){return $values[$middle]}
        return ($values[$middle-1]+$values[$middle])/2.0
    }
    $stats=[ordered]@{
        Count=$boots.Count;Window=$Window;AfterInstall=@($Events|Where-Object {$_.EventId -eq 100 -and $_.AfterInstall}).Count
        MedianMs=Get-TGFStartupMedian $boots;P95Ms=$null;MainMedianMs=Get-TGFStartupMedian $boots 'MainPathMs'
        PostMedianMs=Get-TGFStartupMedian $boots 'PostBootMs';ExplorerMedianMs=Get-TGFStartupMedian $boots 'ExplorerMs'
        Worst=($delays|Select-Object -First 1);DelayCount=$delays.Count
        Since=$Since;BeforeCount=0;AfterCount=0;BeforeMedianMs=$null;AfterMedianMs=$null;DeltaMs=$null;DeltaPercent=$null
    }
    if($boots.Count){
        $rank=[int][math]::Ceiling(0.95*$boots.Count)-1
        $stats.P95Ms=($boots|Sort-Object DurationMs|Select-Object -Index $rank).DurationMs
    }
    if($null -ne $Since){
        $old=@($boots|Where-Object {$_.Time -lt $Since}|Select-Object -First $Window)
        $new=@($boots|Where-Object {$_.Time -ge $Since}|Select-Object -First $Window)
    }else{
        $new=@($boots|Select-Object -First $Window)
        $old=@($boots|Select-Object -Skip $Window -First $Window)
    }
    $stats.BeforeCount=$old.Count;$stats.AfterCount=$new.Count
    if($old.Count -eq $Window -and $new.Count -eq $Window){
        $stats.BeforeMedianMs=Get-TGFStartupMedian $old
        $stats.AfterMedianMs=Get-TGFStartupMedian $new
        $stats.DeltaMs=$stats.AfterMedianMs-$stats.BeforeMedianMs
        $stats.DeltaPercent=[math]::Round(100.0*$stats.DeltaMs/$stats.BeforeMedianMs,2)
    }
    return [pscustomobject]$stats
}
function Get-TGFStartupReport {
    [CmdletBinding()]param([ValidateRange(1,100)][int]$MaxEvents=30)
    $result=@{Entries=@();Events=@();Warnings=@()}
    try {
        $result.Entries=@(Get-CimInstance Win32_StartupCommand -ErrorAction Stop | ForEach-Object {
            [pscustomobject]@{Name=[string]$_.Name;Command=[string]$_.Command;Location=[string]$_.Location;User=[string]$_.User}
        } | Sort-Object Name)
    } catch { $result.Warnings+= "Autostart nicht lesbar: $($_.Exception.Message)" }
    # Delay reports can be much more frequent than boots. Keep independent limits.
    foreach($idSet in @(@{Ids=100;Max=$MaxEvents},@{Ids=101..110;Max=$MaxEvents*4})){
        try {
            $result.Events+=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Diagnostics-Performance/Operational';Id=$idSet.Ids} -MaxEvents $idSet.Max -ErrorAction Stop | ForEach-Object {ConvertFrom-TGFStartupEvent $_})
        } catch {
            if($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*'){$result.Warnings+="Startzeitdaten nicht verfügbar: $($_.Exception.Message)"}
        }
    }
    $result.Events=@($result.Events|Sort-Object Time -Descending)
    $result.Stats=Get-TGFStartupStatistics -Events $result.Events
    return $result
}
function Get-TGFStartupMarkerPath {Join-Path $env:LOCALAPPDATA 'TGF5\boot-window.utc'}
function Get-TGFStartupMarker {
    $file=Get-TGFStartupMarkerPath
    if(-not (Test-Path -LiteralPath $file -PathType Leaf)){return $null}
    $text=[IO.File]::ReadAllText($file)
    return [DateTimeOffset]::ParseExact($text,'o',[Globalization.CultureInfo]::InvariantCulture).LocalDateTime
}
function Set-TGFStartupMarker {
    $file=Get-TGFStartupMarkerPath
    $null=[IO.Directory]::CreateDirectory((Split-Path -Parent $file))
    [IO.File]::WriteAllText($file,[DateTimeOffset]::UtcNow.ToString('o'),[Text.Encoding]::ASCII)
    return Get-TGFStartupMarker
}
function Get-TGFStartupExecutable {
    param([Parameter(Mandatory)][string]$Command)
    # Accept only a bare, absolute executable with no arguments, shell expansion or redirects.
    $text=$Command.Trim()
    if($text -match '^"([^"]+\.exe)"$'){$text=$Matches[1]}
    if(-not [IO.Path]::IsPathRooted($text) -or [IO.Path]::GetExtension($text) -ine '.exe' -or $text.IndexOfAny([char[]]'%*?<>|') -ge 0){return $null}
    $file=Get-Item -LiteralPath $text -ErrorAction SilentlyContinue
    if(-not $file -or $file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){return $null}
    return $file.FullName
}

function Set-TGFDelayedStartup {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Name,[Parameter(Mandatory)][string]$Command,[ValidateRange(10,600)][int]$DelaySeconds=30)
    if($Name -notmatch '^[\w .()-]{1,100}$'){throw 'Ungültiger Autostartname.'}
    $path=Get-TGFStartupExecutable $Command
    if(-not $path){throw 'Nur direkte EXE-Einträge ohne Argumente werden unterstützt.'}
    $run='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    $key=Get-Item -LiteralPath $run -ErrorAction Stop
    if($key.GetValue($Name,$null,'DoNotExpandEnvironmentNames') -cne $Command -or $key.GetValueKind($Name).ToString() -ne 'String'){throw 'Autostarteintrag hat sich geändert oder ist kein REG_SZ.'}
    $dir=Join-Path $env:LOCALAPPDATA 'TGF5\startup-backups';$task='TGF5 Delayed '+[guid]::NewGuid().ToString('N');$backup=Join-Path $dir ($task+'.json')
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent();$user=$identity.Name
    $data=@{Name=$Name;Command=$Command;Executable=$path;Task=$task;User=$user;DelaySeconds=$DelaySeconds;State='Prepared'}
    New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop |Out-Null
    $stream=[IO.File]::Open($backup,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$writer=[IO.StreamWriter]::new($stream,[Text.UTF8Encoding]::new($true));try{$writer.Write(($data|ConvertTo-Json -Compress))}finally{$writer.Dispose()}}finally{$stream.Dispose()}
    $created=$false
    try {
        $action=New-ScheduledTaskAction -Execute $path
        $trigger=New-ScheduledTaskTrigger -AtLogOn -User $user
        $trigger.Delay=[Xml.XmlConvert]::ToString([TimeSpan]::FromSeconds($DelaySeconds))
        $principal=New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
        $null=Register-ScheduledTask -TaskName $task -Action $action -Trigger $trigger -Principal $principal -Description 'TGF 5.0: vom Benutzer bestätigter verzögerter Autostart' -ErrorAction Stop
        $created=$true
        $current=Get-Item -LiteralPath $run -ErrorAction Stop
        if($current.GetValue($Name,$null,'DoNotExpandEnvironmentNames') -cne $Command){throw 'Eintrag wurde zwischenzeitlich geändert.'}
        Remove-ItemProperty -LiteralPath $run -Name $Name -ErrorAction Stop
        return @{Success=$true;Task=$task;Backup=$backup;Message='Verzögerter Autostart eingerichtet. Sicherung für Rücknahme aufbewahren.'}
    } catch {
        if($created){try{Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction Stop}catch{throw "Aufgabe konnte nicht bereinigt werden. Sicherung: $backup"}}
        throw "Einrichtung fehlgeschlagen. Sicherung bleibt erhalten: $backup. $($_.Exception.Message)"
    }
}
function Undo-TGFDelayedStartup {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Backup)
    $dir=[IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'TGF5\startup-backups'))
    $file=Get-Item -LiteralPath $Backup -ErrorAction Stop
    if($file.DirectoryName -ine $dir -or $file.BaseName -notmatch '^TGF5 Delayed [a-f0-9]{32}$' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Sicherung.'}
    $data=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
    if($data.Name -notmatch '^[\w .()-]{1,100}$' -or $data.Task -ne $file.BaseName -or $data.User -ne [Security.Principal.WindowsIdentity]::GetCurrent().Name -or
       $data.Command.Trim().Trim('"') -ine $data.Executable -or [IO.Path]::GetExtension($data.Executable) -ine '.exe'){throw 'Sicherung passt nicht zu diesem Konto.'}
    $installed=Get-TGFStartupExecutable $data.Command
    $run='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run';$key=Get-Item -LiteralPath $run -ErrorAction Stop
    $current=$key.GetValue($data.Name,$null,'DoNotExpandEnvironmentNames')
    if($null -ne $current -and $current -cne $data.Command){throw 'Der ursprüngliche Name wird inzwischen anders verwendet.'}
    $task=Get-ScheduledTask -TaskPath '\' -TaskName $data.Task -ErrorAction SilentlyContinue
    if($task -and (@($task.Actions).Count -ne 1 -or $task.Actions[0].Execute -ine $data.Executable -or $task.Actions[0].Arguments)){throw 'Die Aufgabe wurde verändert. Sicherung bleibt erhalten.'}
    if (-not $installed) {
        if ($task) { Unregister-ScheduledTask -TaskPath '\' -TaskName $data.Task -Confirm:$false -ErrorAction Stop }
        return @{ Success=$false;Message='Programm nicht mehr vorhanden. Die zugehörige Verzögerung ist entfernt, die Sicherung bleibt erhalten.' }
    }
    if ($installed -ine $data.Executable) { throw 'Programm stimmt nicht mit Sicherung überein.' }
    if($null -eq $current){New-ItemProperty -LiteralPath $run -Name $data.Name -Value $data.Command -PropertyType String -ErrorAction Stop|Out-Null}
    if($task){Unregister-ScheduledTask -TaskPath '\' -TaskName $data.Task -Confirm:$false -ErrorAction Stop}
    Remove-Item -LiteralPath $file.FullName -ErrorAction Stop
    return @{Success=$true;Message='Ursprünglicher Autostart wiederhergestellt.'}
}
