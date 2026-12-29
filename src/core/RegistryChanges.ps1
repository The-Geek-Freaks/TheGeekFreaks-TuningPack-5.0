#Requires -Version 5.1
# Only static, fully understood value writes use this path. Never evaluate text to infer a target.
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

function Invoke-TGFRegistryChangeCore {
    param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Id, [array]$Plan, [switch]$Undo, [switch]$KeepSnapshot)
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
    $exists = Test-Path -LiteralPath $file
    if ($exists) {
        $saved = @(Import-Clixml -LiteralPath $file -ErrorAction Stop)
        $saved=@(ConvertTo-TGFRegistrySnapshot -Id $Id -Plan $Plan -Saved $saved)
        if ($saved.Count -ne $Plan.Count) { throw "Invalid snapshot for $Id" }
        for ($i = 0; $i -lt $Plan.Count; $i++) {
            if ($saved[$i].Path -ne $Plan[$i].Path -or $saved[$i].Name -ne $Plan[$i].Name) {
                throw "Snapshot target mismatch for $Id"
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
    if ($Undo -and -not $KeepSnapshot) { Remove-Item -LiteralPath $file -ErrorAction Stop }
}

function Invoke-TGFRegistryChange {
    param([ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Id, [array]$Plan, [switch]$Undo, [switch]$KeepSnapshot)
    Invoke-TGFSerialized { Invoke-TGFRegistryChangeCore -Id $Id -Plan $Plan -Undo:$Undo -KeepSnapshot:$KeepSnapshot }
}