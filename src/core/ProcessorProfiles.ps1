#Requires -Version 5.1
# Only numeric settings from this local table can be changed. Saved data cannot supply a command or a GUID for a setting.
. (Join-Path $PSScriptRoot 'PowerExtras.ps1')
$script:ProcessorFields=[ordered]@{
    Minimum=@{Label='CPU-Minimum (%)';Guid='893dee8e-2bef-41e0-89c6-b55d0929964c';Max=100}
    Maximum=@{Label='CPU-Maximum (%)';Guid='bc5038f7-23e0-4960-96da-33abaf5935ec';Max=100}
    Boost=@{Label='Boost (0–6)';Guid='be337238-0d82-4146-a960-4f3749d470c7';Max=6}
    Unparked=@{Label='Aktive Kerne mind. (%)';Guid='0cc5b647-c1df-4637-891a-dec35c318583';Max=100}
    Preference=@{Label='Energiesparpräferenz (%)';Guid='36687f9e-e3a5-4dbf-b1dc-15eb381c6863';Max=100}
}
$script:ProcessorPresets=[ordered]@{
    Quiet=@{Label='Leise arbeiten';Minimum=5;Maximum=85;Boost=0;Unparked=25;Preference=75}
    Mobile=@{Label='Lange Akkulaufzeit';Minimum=5;Maximum=75;Boost=0;Unparked=10;Preference=90}
    Mixed=@{Label='Alltag und Büro';Minimum=5;Maximum=100;Boost=1;Unparked=25;Preference=50}
    Capture=@{Label='Aufnahme und Schnitt';Minimum=25;Maximum=100;Boost=1;Unparked=50;Preference=35}
    Responsive=@{Label='Kurze Lastspitzen';Minimum=25;Maximum=100;Boost=2;Unparked=100;Preference=15}
    Sustained=@{Label='Anhaltende CPU-Last';Minimum=50;Maximum=100;Boost=2;Unparked=100;Preference=10}
}
function Get-TGFProcessorSupply {
    Add-Type -AssemblyName System.Windows.Forms
    switch([string][Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus){
        'Online' { return 'AC' }
        'Offline' { return 'DC' }
        default { return 'Unknown' }
    }
}
function Get-TGFProcessorValue {
    param([string]$Scheme,[string]$Mode,[string]$Key)
    $id=if($Key -eq 'ParkingLimit'){'ea062031-0e34-4ff1-9b6d-eb1059334028'}else{$script:ProcessorFields[$Key].Guid}
    if(-not $id){throw 'Unbekannte CPU-Option.'}
    [int][TGF.PowerExtraNative]::Read([guid]$Scheme,[guid]$script:TrialGroup,[guid]$id,($Mode -eq 'AC'))
}
function Set-TGFProcessorValue {
    param([string]$Scheme,[string]$Mode,[string]$Key,[int]$Value)
    Assert-TGFWriteAccess
    $field=$script:ProcessorFields[$Key]
    if(-not $field -or $Mode -notin 'AC','DC' -or $Value -lt 0 -or $Value -gt $field.Max){throw 'Ungültiger CPU-Wert.'}
    Confirm-TGFPowerExtraPlan $Scheme
    [TGF.PowerExtraNative]::Write([guid]$Scheme,[guid]$script:TrialGroup,[guid]$field.Guid,($Mode -eq 'AC'),[uint32]$Value)
}
function Get-TGFProcessorSnapshot {
    param([ValidateSet('AC','DC')][string]$Mode='AC')
    $scheme=Get-TGFPowerExtraPlan
    $data=[ordered]@{}
    foreach($key in @($script:ProcessorFields.Keys)+'ParkingLimit'){
        $data[$key]=Get-TGFProcessorValue $scheme $Mode $key
        $cap=if($key -eq 'Boost'){6}else{100}
        if($null -eq $data[$key] -or $data[$key] -lt 0 -or $data[$key] -gt $cap){throw 'Windows meldet einen unbekannten CPU-Wert.'}
    }
    if($data.Minimum -gt $data.Maximum -or $data.Unparked -gt $data.ParkingLimit){throw 'Die Grenzen des Energieplans widersprechen sich.'}
    Confirm-TGFPowerExtraPlan $scheme
    return @{Scheme=$scheme;Mode=$Mode;Data=$data;Supply=Get-TGFProcessorSupply}
}
function Assert-TGFProcessorRecord {
    param($Record)
    if($Record.Version -ne 2 -or $Record.Mode -notin 'AC','DC' -or $Record.Kind -notin 'Trial','Apply' -or
       $Record.Scheme -notmatch '^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$' -or
       ($Record.Preset -ne 'Custom' -and -not $script:ProcessorPresets.Contains([string]$Record.Preset))){
        throw 'Ungültige CPU-Profilsicherung.'
    }
    $changed=$false
    foreach($key in $script:ProcessorFields.Keys){
        $a=$Record.Original.$key;$b=$Record.Target.$key
        foreach($v in @($a,$b)){
            if(($v -isnot [int] -and $v -isnot [long]) -or $v -lt 0 -or $v -gt $script:ProcessorFields[$key].Max){
                throw 'Ungültiger CPU-Wert.'
            }
        }
        if($Record.Preset -ne 'Custom' -and $b -ne $script:ProcessorPresets[$Record.Preset][$key]){throw 'CPU-Profil stimmt nicht mit der Vorlage überein.'}
        if($a -ne $b){$changed=$true}
    }
    if($Record.Target.Minimum -gt $Record.Target.Maximum -or $Record.Original.Minimum -gt $Record.Original.Maximum){
        throw 'Minimum und Maximum widersprechen sich.'
    }
    if(-not $changed){throw 'Diese Werte sind bereits eingestellt.'}
}
function New-TGFProcessorRecord {
    param([Parameter(Mandatory)]$Snapshot,[string]$Preset,[hashtable]$Custom,
          [ValidateSet('Trial','Apply')][string]$Kind='Trial')
    $values=if($Preset -eq 'Custom'){$Custom}else{$script:ProcessorPresets[$Preset]}
    if(-not $values){throw 'Ungültiges CPU-Profil.'}
    $original=[ordered]@{};$target=[ordered]@{}
    foreach($key in $script:ProcessorFields.Keys){
        $original[$key]=$Snapshot.Data[$key]
        $target[$key]=$values[$key]
    }
    $record=@{Version=2;Scheme=$Snapshot.Scheme;Preset=$Preset;Mode=$Snapshot.Mode;Original=$original;Target=$target;Kind=$Kind}
    Assert-TGFProcessorRecord $record
    if($target.Unparked -gt $Snapshot.Data.ParkingLimit){throw 'Das Kernminimum liegt über der Parkgrenze des Energieplans.'}
    return $record
}
function Confirm-TGFProcessorSnapshot {
    param($Record,[switch]$TestValue,[switch]$RequireSupply)
    $now=Get-TGFProcessorSnapshot $Record.Mode
    $wanted=if($TestValue){$Record.Target}else{$Record.Original}
    if($now.Scheme -ne $Record.Scheme){throw 'Energieplan gewechselt. Keine weiteren Änderungen.'}
    if($RequireSupply -and $now.Supply -ne $Record.Mode){throw 'Netz- oder Akkubetrieb hat sich geändert.'}
    foreach($key in $script:ProcessorFields.Keys){
        if($now.Data[$key] -ne $wanted.$key){throw 'CPU-Werte wurden zwischenzeitlich geändert.'}
    }
}
function Set-TGFProcessorRecord {
    param([Parameter(Mandatory)]$Record,[switch]$Restore)
    Assert-TGFWriteAccess
    Assert-TGFProcessorRecord $Record
    $scheme=$Record.Scheme;$mode=$Record.Mode
    $now=Get-TGFProcessorSnapshot $mode
    if($now.Scheme -ne $scheme){throw 'Energieplan wurde gewechselt. Zur Rücknahme zuerst den ursprünglichen Plan auswählen.'}
    $from=$Record.Original;$to=$Record.Target
    if($Restore){$from=$Record.Target;$to=$Record.Original}
    elseif($Record.Kind -eq 'Trial' -and $now.Supply -ne $mode){throw 'Netz- oder Akkubetrieb hat sich geändert.'}

    # On a partial write only reverse values still owned by this profile. Preserve all third-party edits.
    $conflicts=@()
    foreach($key in $script:ProcessorFields.Keys){
        if($now.Data[$key] -ne $from.$key -and (-not $Restore -or $now.Data[$key] -ne $to.$key)){$conflicts+=$key}
    }
    if(-not $Restore -and $conflicts.Count){throw 'CPU-Werte wurden zwischenzeitlich geändert.'}
    if($to.Unparked -gt $now.Data.ParkingLimit -and $from.Unparked -ne $to.Unparked){
        if(-not $Restore){throw 'Das Kernminimum liegt über der Parkgrenze des Energieplans.'}
        $conflicts+='Unparked'
    }
    # Raise the ceiling first if a higher minimum would cross it. In the other direction lower the floor first.
    $order=if($to.Minimum -gt $now.Data.Maximum){'Maximum','Minimum'}else{'Minimum','Maximum'}
    foreach($key in @($order)+'Boost'+'Unparked'+'Preference'){
        if($key -in $conflicts -or $from.$key -eq $to.$key){continue}
        Confirm-TGFPowerExtraPlan $scheme
        $live=Get-TGFProcessorValue $scheme $mode $key
        if($Restore -and $live -eq $to.$key){continue}
        $blocked=$live -ne $from.$key -or
            ($key -eq 'Minimum' -and $to.Minimum -gt (Get-TGFProcessorValue $scheme $mode Maximum)) -or
            ($key -eq 'Maximum' -and $to.Maximum -lt (Get-TGFProcessorValue $scheme $mode Minimum)) -or
            ($key -eq 'Unparked' -and $to.Unparked -gt (Get-TGFProcessorValue $scheme $mode ParkingLimit))
        if($blocked){
            if($Restore){$conflicts+=$key;continue}
            throw 'CPU-Werte wurden zwischenzeitlich geändert.'
        }
        Set-TGFProcessorValue $scheme $mode $key $to.$key
        if((Get-TGFProcessorValue $scheme $mode $key) -ne $to.$key){throw 'CPU-Profil konnte nicht bestätigt werden.'}
    }
    Activate-TGFPowerExtraPlan $scheme
    if($conflicts.Count){throw ('Externe Änderung. Sicherung bleibt erhalten. '+($conflicts -join ', '))}
    Confirm-TGFProcessorSnapshot $Record -TestValue:(-not $Restore)
}
function Measure-TGFProcessorPhase {
    param([ValidateSet('A','B','A2')][string]$Phase,$Sync,$Record,[ValidateSet(3,5,7)][int]$Count,[int]$Workers)
    $sets=@{Score=@();SingleThread=@();MultiThread=@()}
    for($i=0;$i -le $Count;$i++){
        if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
        $Sync.Phase=$Phase;$Sync.Index=$i
        Confirm-TGFProcessorSnapshot $Record -TestValue:($Phase -eq 'B') -RequireSupply
        $seconds=if($i -eq 0){1}else{2}
        $sample=Test-CPUBenchmark -Duration $seconds -Workers $Workers -CancelState $Sync
        if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
        Confirm-TGFProcessorSnapshot $Record -TestValue:($Phase -eq 'B') -RequireSupply
        foreach($key in 'Score','SingleThread','MultiThread'){
            $point=[double]$sample[$key]
            if($point -le 0 -or [double]::IsInfinity($point) -or [double]::IsNaN($point)){throw 'Keine gültige CPU-Messung.'}
            if($i){$sets[$key]+=$point}
        }
    }
    $result=@{}
    foreach($key in $sets.Keys){
        $sorted=@($sets[$key]|Sort-Object)
        $result[$key]=@{Median=$sorted[($Count-1)/2];Min=$sorted[0];Max=$sorted[-1];Samples=$sets[$key]}
    }
    return $result
}
function Invoke-TGFProcessorProfile {
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Record,[hashtable]$Sync=@{},[ValidateSet(3,5,7)][int]$Count=3)
    Assert-TGFWriteAccess
    Invoke-TGFSerialized {
        if(Test-Path -LiteralPath $script:TrialFile){throw 'Zuerst die offene Testsicherung wiederherstellen.'}
        if(Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'TGF5\powerlab\plan-session.json')){throw 'Zuerst die Energieplansitzung beenden.'}
        Assert-TGFProcessorRecord $Record
        $test=$Record.Kind -eq 'Trial'
        $workers=[Math]::Min(4,[Environment]::ProcessorCount)
        Confirm-TGFProcessorSnapshot $Record -RequireSupply:$test
        if($test){$before=Measure-TGFProcessorPhase A $Sync $Record $Count $workers}
        if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
        Save-TGFTrialState $Record
        $keep=$false
        try{
            Set-TGFProcessorRecord $Record
            if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
            if(-not $test){$keep=$true;return @{Applied=$true;Trial=$Record;Restored=$false}}
            $during=Measure-TGFProcessorPhase B $Sync $Record $Count $workers
        }finally{
            if(-not $keep){$Sync.Phase='Undo';Restore-TGFTrial;$Sync.Restored=$true}
        }
        $after=Measure-TGFProcessorPhase A2 $Sync $Record $Count $workers
        $response=Compare-TGFTrialPhases $before.Score $during.Score $after.Score
        foreach($key in 'SingleThread','MultiThread'){$response[$key]=Compare-TGFTrialPhases $before[$key] $during[$key] $after[$key]}
        $response.Trial=$Record
        $response.Restored=$true
        $response.SamplesPerPhase=$Count
        $response.Workers=$workers
        $response.SecondsPerStage=2
        $response.WarmupSecondsPerStage=1
        $response.CompletedUtc=[datetime]::UtcNow.ToString('o')
        $response.Schema='TGF-CPU-ABA/2'
        return $response
    }
}
