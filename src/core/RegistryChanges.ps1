#Requires -Version 5.1
# Only static, fully understood value writes use this path. Never evaluate text to infer a target.
function Get-TGFRollbackText {
 param([string]$Text)
 if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){return [TgfLanguage]::Text($Text)}
 return $Text
}

function Get-TGFRollbackCleanupLine {
 param([string]$Id,$Result)
 if(!$Result -or !$Result.CleanupPending){return}
 $message=if($Result.Warning){[string]$Result.Warning}else{Get-TGFRollbackText 'Rücknahme bestätigt, aber Sicherung konnte nicht entfernt werden. Sicherung vor erneutem Versuch prüfen.'}
 return ($Id+' · '+$message)
}

function Invoke-TGFSerialized {
    param([scriptblock]$Operation)
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $mutex = [Threading.Mutex]::new($false, "Global\TGF5-$sid")
    $held = $false
    try {
        try { $held = $mutex.WaitOne([TimeSpan]::FromSeconds(30)) }
        catch [Threading.AbandonedMutexException] { $held = $true }
        if (-not $held) { throw 'Another TGF operation is still running.' }
        & $Operation
    } finally { if ($held) { $mutex.ReleaseMutex() }; $mutex.Dispose() }
}

function Get-TGFRegistryPlan {
    param([string]$Command)
    if ($Command -notmatch '^(Set-ItemProperty|New-ItemProperty|Remove-ItemProperty|New-Item) ') { return }
    $values = @()
    $created = @()
    foreach ($line in ($Command -split ';\s*')) {
        if ($line -match "^New-Item -Path '(HK(?:CU|LM):\\[^'*?]+)' -Force(?: -(?:EA|ErrorAction) SilentlyContinue)?(?: \| Out-Null)?$") {
            $created += $Matches[1]
            continue
        }
        if ($line -match "^Remove-ItemProperty -Path '(HK(?:CU|LM):\\[^'*?\[\]]+)' -Name '([^'*?\[\]]+)' -Force(?: -(?:EA|ErrorAction) SilentlyContinue)?$") {
            $values += @{ Path=$Matches[1]; Name=$Matches[2]; Exists=$false }
            continue
        }
        if ($line -match "^New-ItemProperty -Path '(HK(?:CU|LM):\\[^'*?\[\]]+)' -Name '([^'*?\[\]]+)' -Value ([0-9]+) -PropertyType DWord -Force(?: -(?:EA|ErrorAction) SilentlyContinue)?(?: \| Out-Null)?$") {
            if ([double]$Matches[3] -gt [int]::MaxValue) { return }
            $values += @{ Path=$Matches[1]; Name=$Matches[2]; Value=[int]$Matches[3]; Kind='DWord'; Exists=$true }
            continue
        }
        if ($line -notmatch "^Set-ItemProperty -Path '(HK(?:CU|LM):\\[^'*?]+)' -Name '([^'*?]+)' -Value ('[^']*'|[0-9]+)(?: -Type (DWord|String))? -Force(?: -(?:EA|ErrorAction) SilentlyContinue)?$") { return }
        $path, $name, $value, $kind = $Matches[1], $Matches[2], $Matches[3], $Matches[4]
        if ($name -eq '(Default)') { $name = '' }
        if ($value.StartsWith("'")) {
            if ($kind -eq 'DWord') { return }
            $value = $value.Substring(1, $value.Length - 2)
            $kind = 'String'
        } else {
            if ($kind -ne 'DWord' -or [double]$value -gt [int]::MaxValue) { return }
            $value = [int]$value
        }
        $values += @{ Path = $path; Name = $name; Value = $value; Kind = $kind; Exists = $true }
    }
    foreach ($key in $created) { if ($key -notin $values.Path) { return } }
    if($values.Count -lt 2){return $values}
    # Old catalog entries sometimes repeat an identical target. Compare once,
    # before the first write, and do not mistake our first write for user drift.
    $byKey=@{};$unique=@()
    foreach($v in $values){
        $key=$v.Path+[char]0+$v.Name
        if($byKey.ContainsKey($key)){
            if(!(Test-TGFRegistryEqual $v $byKey[$key])){throw "Widersprüchliche Registry-Zielwerte für $($v.Name)."}
        }else{$byKey[$key]=$v;$unique+=$v}
    }
    return $unique
}

function Get-TGFRegistryHive {
    param([string]$Path)
    if ($Path.StartsWith('HKCU:\', [StringComparison]::OrdinalIgnoreCase)) { return [Microsoft.Win32.Registry]::CurrentUser }
    if ($Path.StartsWith('HKLM:\', [StringComparison]::OrdinalIgnoreCase)) { return [Microsoft.Win32.Registry]::LocalMachine }
    throw "Unsupported registry path: $Path"
}

function Initialize-TGFNative {
    if($script:TGFNativeReady){return}
    if(-not ('TGF.NativeEngine' -as [type])){
        Add-Type -Path @((Join-Path $PSScriptRoot 'NativeStamp.cs'), (Join-Path $PSScriptRoot 'NativeBridge.cs'), (Join-Path $PSScriptRoot 'FrameReader.cs')) -ErrorAction Stop
    }
    [TGF.NativeEngine]::Initialize($PSScriptRoot)
    $script:TGFNativeReady=$true
}
function Resolve-TGFNativeRegistryPath {
    param([string]$Path)
    if($Path -ieq 'HKU:\.DEFAULT\Control Panel\Keyboard'){return $Path}
    # The isolated registry fixture supplies nested HKCU test roots for both hives.
    $root=(Get-TGFRegistryHive $Path).Name
    if($root -match '^HKEY_CURRENT_USER(\\.*)?$'){$prefix='HKCU:'+$Matches[1]}
    elseif($root -eq 'HKEY_LOCAL_MACHINE'){$prefix='HKLM:'}
    else{throw 'Unerwarteter Registrierungsschlüssel.'}
    return ($prefix+$Path.Substring(5))
}
function Read-TGFRegistryValue {
    param($Target)
    Initialize-TGFNative
    $state=[TGF.NativeEngine]::Read((Resolve-TGFNativeRegistryPath $Target.Path),[string]$Target.Name)
    $state.Path=$Target.Path
    return $state
}
function ConvertTo-TGFNativeValue {
    param($State)
    if($State.Exists -isnot [bool]){throw 'Fehlende Zustandsangabe.'}
    if(!$State.Exists){return $null}
    if($null -eq $State.Value){throw 'Gesicherter Registry-Wert fehlt.'}
    switch([string]$State.Kind){
        'Binary' {return ,([byte[]]$State.Value)}
        'MultiString' {return ,([string[]]$State.Value)}
        'DWord' {return [int]$State.Value}
        'QWord' {return [long]$State.Value}
        'String' {return [string]$State.Value}
        'ExpandString' {return [string]$State.Value}
        default {throw 'Typ wird für die Rücknahme nicht unterstützt.'}
    }
}
function Write-TGFRegistryValue {
    param($Target,$Expected)
    Initialize-TGFNative
    if($null -eq $Expected){$Expected=Read-TGFRegistryValue $Target}
    if($Target.Path -ine $Expected.Path -or $Target.Name -ine $Expected.Name){throw 'Abweichendes Sicherungsziel.'}
    $before=ConvertTo-TGFNativeValue $Expected
    $after=ConvertTo-TGFNativeValue $Target
    [TGF.NativeEngine]::Apply((Resolve-TGFNativeRegistryPath $Target.Path),[string]$Target.Name,
        $Expected.Exists,[string]$Expected.Kind,$before,([byte[]]$Expected.WireBytes),$Target.Exists,[string]$Target.Kind,$after)
}

function Test-TGFRegistryEqual {
    param($Actual,$Target)
    if($null -eq $Actual -or $null -eq $Target -or $Actual.Exists -isnot [bool] -or $Target.Exists -isnot [bool] -or $Actual.Exists -ne $Target.Exists){return $false}
    if(-not $Target.Exists){return $true}
    if($Actual.Kind -ne $Target.Kind){return $false}
    if($Actual.Kind -eq 'MultiString'){
        # Windows PowerShell restores string[] from CLIXML as ArrayList.
        if($Actual.Value -isnot [Collections.IList] -or $Target.Value -isnot [Collections.IList]){return $false}
        return [Collections.StructuralComparisons]::StructuralEqualityComparer.Equals([string[]]$Actual.Value,[string[]]$Target.Value)
    }
    return [Collections.StructuralComparisons]::StructuralEqualityComparer.Equals($Actual.Value,$Target.Value)
}
function Test-TGFRegistryPlan {
    param([array]$Plan)
    foreach ($target in $Plan) {
        if (-not (Test-TGFRegistryEqual (Read-TGFRegistryValue $target) $target)) {return $false}
    }
    return ($Plan.Count -gt 0)
}
function ConvertTo-TGFRegistrySnapshot {
    param([string]$Id,[array]$Plan,[array]$Saved)
    if($Saved.Count -gt $Plan.Count){
        $seen=@{};$original=@()
        foreach($row in $Saved){
            $key=$row.Path+[char]0+$row.Name
            if($seen.ContainsKey($key)){
                if(!(Test-TGFRegistryEqual $row $seen[$key])){return $Saved}
            }else{$seen[$key]=$row;$original+=$row}
        }
        if($original.Count -eq $Plan.Count){return $original}
    }
    return $Saved
}

# User-selected values vary between applies, so their most recent verified
# TGF target is recorded separately from the immutable original snapshot.
function Get-TGFUserRegistryTargetPath {
 param([string]$Id)
 $dir=Join-Path $script:Config.BackupPath 'user-targets'
 if(Test-Path -LiteralPath $dir){$d=Get-Item -LiteralPath $dir -Force -ErrorAction Stop;if(!$d.PSIsContainer -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw (Get-TGFRollbackText 'Ungültiger Zielwertordner.')}}
 return (Join-Path $dir ($Id+'.clixml'))
}
function Read-TGFUserRegistryTarget {
 param([string]$Id,[array]$Plan)
 $path=Get-TGFUserRegistryTargetPath $Id
 if(!(Test-Path -LiteralPath $path)){return $null}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 65536 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw (Get-TGFRollbackText 'Ungültige Zielwertsicherung.')}
 $rows=@(Import-Clixml -LiteralPath $path -ErrorAction Stop)
 if($rows.Count -ne $Plan.Count){throw (Get-TGFRollbackText 'Zielwertsicherung unvollständig.')}
 for($i=0;$i -lt $rows.Count;$i++){
  if($rows[$i].Path -ine $Plan[$i].Path -or $rows[$i].Name -ine $Plan[$i].Name -or $rows[$i].Exists -isnot [bool] -or ($rows[$i].Exists -and ($rows[$i].Kind -cnotin @('String','DWord') -or $null -eq $rows[$i].Value))){throw (Get-TGFRollbackText 'Zielwertsicherung passt nicht zur Einstellung.')}
 }
 return ,$rows
}
function Write-TGFUserRegistryTarget {
 param([string]$Id,[array]$Plan,[array]$Previous)
 $path=Get-TGFUserRegistryTargetPath $Id;$dir=Split-Path -Parent $path
 [void][IO.Directory]::CreateDirectory($dir);$null=Get-TGFUserRegistryTargetPath $Id
 $observed=Read-TGFUserRegistryTarget -Id $Id -Plan $Plan
 if(($null -eq $Previous) -ne ($null -eq $observed)){throw (Get-TGFRollbackText 'Zielwertsicherung wurde zwischenzeitlich geändert.')}
 if($null -ne $Previous){for($i=0;$i -lt $Plan.Count;$i++){if(!(Test-TGFRegistryEqual $observed[$i] $Previous[$i])){throw (Get-TGFRollbackText 'Zielwertsicherung wurde zwischenzeitlich geändert.')}}}
 $tmp=Join-Path $dir ($Id+'.'+[guid]::NewGuid().ToString('N')+'.tmp');$created=$false
 try{
  $Plan | Export-Clixml -LiteralPath $tmp -Depth 5 -NoClobber -ErrorAction Stop
  $created=$true
  $latest=Read-TGFUserRegistryTarget -Id $Id -Plan $Plan
  if(($null -eq $Previous) -ne ($null -eq $latest)){throw (Get-TGFRollbackText 'Zielwertsicherung wurde zwischenzeitlich geändert.')}
  if($null -ne $Previous){for($i=0;$i -lt $Plan.Count;$i++){if(!(Test-TGFRegistryEqual $latest[$i] $Previous[$i])){throw (Get-TGFRollbackText 'Zielwertsicherung wurde zwischenzeitlich geändert.')}}}
  if($null -eq $Previous){[IO.File]::Move($tmp,$path)}else{[IO.File]::Replace($tmp,$path,[System.Management.Automation.Language.NullString]::Value)}
 }finally{if($created -and [IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
}
function Remove-TGFUserRegistryTarget {
 param([string]$Id)
 $path=Get-TGFUserRegistryTargetPath $Id
 if(Test-Path -LiteralPath $path){Remove-Item -LiteralPath $path -ErrorAction Stop}
}
function Invoke-TGFRegistryChangeCore {
    param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Id, [array]$Plan, [switch]$Undo, [switch]$KeepSnapshot, [array]$ExpectedBefore)
    if (-not $Plan.Count) { throw 'Empty registry change' }
    $file = Join-Path $script:Config.BackupPath "$Id.clixml"
    if (-not $Undo) {
        foreach ($other in @(Get-ChildItem -LiteralPath $script:Config.BackupPath -Filter '*.clixml' -File -ErrorAction Stop)) {
            if ($other.Name -ieq "$Id.clixml") { continue }
            if ($other.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Registry snapshot is a link' }
            $otherTargets = @(Import-Clixml -LiteralPath $other.FullName -ErrorAction Stop)
            foreach ($target in $Plan) {
                foreach ($oldTarget in $otherTargets) {
                    if ($target.Path -ieq $oldTarget.Path -and $target.Name -ieq $oldTarget.Name) {
                        throw "Registry target already has a snapshot owned by $($other.BaseName)"
                    }
                }
            }
        }
    }
    $before = @(foreach ($target in $Plan) { Read-TGFRegistryValue $target })
    # New browser policies are opt-in. Never replace an existing, possibly managed rule.
    if (!$Undo -and $Id -match '^TGF-502-(CHROME|EDGE)-' -and @($before|Where-Object Exists).Count) {
        throw 'Browser-Richtlinie bereits vorhanden / Existing browser policy. No changes.'
    }
    if ($null -ne $ExpectedBefore) {
        if ($ExpectedBefore.Count -ne $before.Count) { throw 'Preview does not match the target count.' }
        for ($i=0;$i -lt $before.Count;$i++) {
            if ($before[$i].Path -ine $ExpectedBefore[$i].Path -or $before[$i].Name -ine $ExpectedBefore[$i].Name -or
                !(Test-TGFRegistryEqual $before[$i] $ExpectedBefore[$i])) { throw 'Value changed after preview.' }
        }
    }
    $exists = Test-Path -LiteralPath $file
    $userTarget = if($Id -like 'TGF-USER-*'){Read-TGFUserRegistryTarget -Id $Id -Plan $Plan}else{$null}
    if(!$exists -and $userTarget){throw (Get-TGFRollbackText 'Zielwertsicherung ohne Ursprungssicherung. Keine Änderung.')}
    if ($exists) {
        $saved = @(Import-Clixml -LiteralPath $file -ErrorAction Stop)
        $saved=@(ConvertTo-TGFRegistrySnapshot -Id $Id -Plan $Plan -Saved $saved)
        if ($saved.Count -ne $Plan.Count) { throw "Invalid snapshot for $Id" }
        for ($i = 0; $i -lt $Plan.Count; $i++) {
            if ($saved[$i].Path -ne $Plan[$i].Path -or $saved[$i].Name -ne $Plan[$i].Name) {
                throw "Snapshot target mismatch for $Id"
            }
            if ($Id -like 'TGF-USER-*' -and -not (Test-TGFRegistryEqual $before[$i] $saved[$i])) {
                if ($Undo -and !$userTarget) { throw (Get-TGFRollbackText 'Rücknahme gesperrt: Der zuletzt von TGF gesetzte Wert ist nicht belegt. Aktueller Wert und Sicherung bleiben erhalten. Du kannst einen Wert bewusst anwenden, um einen neuen TGF-Zielnachweis anzulegen; die ursprüngliche Sicherung bleibt erhalten.') }
                if ($userTarget -and -not (Test-TGFRegistryEqual $before[$i] $userTarget[$i])) { throw (Get-TGFRollbackText 'Konflikt: Der aktuelle Wert wurde nach der TGF-Änderung verändert. Nichts überschrieben; Sicherung bleibt erhalten.') }
            }
            if ($Undo -and $Id -notlike 'TGF-USER-*' -and
                -not (Test-TGFRegistryEqual $before[$i] $Plan[$i]) -and
                -not (Test-TGFRegistryEqual $before[$i] $saved[$i])) {
                throw "Konflikt bei $Id. Ein aktueller Wert weicht von Ziel und Ursprung ab. Nichts überschrieben. Sicherung bleibt erhalten."
            }
        }
    } elseif ($Undo) {
        throw "No original registry values saved for $Id"
    } else {
        if(@($before|Where-Object {$null -ne $_.WireBytes}).Count){
            throw 'Eine vorhandene Zeichenfolge ist ungewöhnlich codiert. Ohne passende Altsicherung bleibt sie unverändert.'
        }
        # Save once, before the first write. Re-applying must not replace the original.
        $before | Export-Clixml -LiteralPath $file -Depth 5 -NoClobber -ErrorAction Stop
    }
    $changes = $Plan
    if ($Undo) { $changes = $saved }
    try {
        for ($i=0;$i -lt $changes.Count;$i++) { Write-TGFRegistryValue $changes[$i] $before[$i] }
        if (-not (Test-TGFRegistryPlan $changes)) { throw "Registry readback failed for $Id" }
        if (!$Undo -and $Id -like 'TGF-USER-*') { Write-TGFUserRegistryTarget -Id $Id -Plan $Plan -Previous $userTarget }
    } catch {
        $failure = $_
        # Restore only this attempt's values. Never overwrite an intervening edit.
        for($j=[Math]::Min($i,$before.Count-1);$j -ge 0;$j--){
            try {
                $observed=Read-TGFRegistryValue $before[$j]
                if(Test-TGFRegistryEqual $observed $before[$j]){continue}
                if(!(Test-TGFRegistryEqual $observed $changes[$j])){throw 'External change'}
                Write-TGFRegistryValue $before[$j] $observed
            } catch { Write-Warning "Rollback failed for $Id. Snapshot: $file" }
        }
        throw $failure
    }
    if ($Undo -and -not $KeepSnapshot) {
        try {
            if($Id -like 'TGF-USER-*'){Remove-TGFUserRegistryTarget -Id $Id}
            Remove-Item -LiteralPath $file -ErrorAction Stop
        } catch { throw (Get-TGFRollbackText 'Wert wiederhergestellt, aber Sicherung konnte nicht vollständig entfernt werden. Vor erneutem Versuch den Zustand prüfen.') }
    }
}

function Invoke-TGFRegistryChange {
    param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Id, [array]$Plan, [switch]$Undo, [switch]$KeepSnapshot)
    Invoke-TGFSerialized { Invoke-TGFRegistryChangeCore -Id $Id -Plan $Plan -Undo:$Undo -KeepSnapshot:$KeepSnapshot }
}