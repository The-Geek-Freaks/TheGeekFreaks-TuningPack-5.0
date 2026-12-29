#Requires -Version 5.1
# Derive only the latest explicit batch from successful journal actions.
function ConvertFrom-TGFSessionJournal {
    param([string[]]$Lines)
    $result = @{ Success=$false; SessionId=$null; Ids=@(); Timestamp=$null; Count=0; Error=$null }
    $entries = [Collections.Generic.List[object]]::new()
    $lineNumber = 0
    foreach ($line in $Lines) {
        $lineNumber++
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try { $item = $line | ConvertFrom-Json -ErrorAction Stop }
        catch { $result.Error="Journal line $lineNumber is invalid; session cannot be determined."; return $result }
        if ($null -eq $item -or $item.Success -isnot [bool] -or $item.Action -isnot [string] -or
            $item.TweakId -isnot [string] -or [string]::IsNullOrWhiteSpace($item.TweakId)) {
            $result.Error="Journal line $lineNumber has incomplete action data; session cannot be determined."
            return $result
        }
        if (($null -ne $item.SessionId -and $item.SessionId -isnot [string]) -or $item.Action -notin @('Apply','Undo','Probe')) {
            $result.Error="Journal line $lineNumber has an unsupported action or session identifier."; return $result
        }
        $entries.Add($item)
    }
    $last = $null
    foreach ($item in $entries) {
        if ($item.Success -and $item.Action -eq 'Apply' -and -not [string]::IsNullOrWhiteSpace([string]$item.SessionId)) { $last=$item }
    }
    if (-not $last) { $result.Success=$true; return $result }
    $result.SessionId = [string]$last.SessionId
    $result.Timestamp = $last.Timestamp
    $state = @{}
    foreach ($item in $entries) {
        if (-not $item.Success) { continue }
        if ($item.Action -eq 'Apply') { $state[$item.TweakId] = [string]$item.SessionId }
        elseif ($item.Action -eq 'Undo') { $state.Remove($item.TweakId) }
    }
    $seen = @{}
    for ($i=$entries.Count-1; $i -ge 0; $i--) {
        $item=$entries[$i]
        if (-not $item.Success -or $item.Action -ne 'Apply' -or [string]$item.SessionId -ne $result.SessionId) { continue }
        $id=[string]$item.TweakId
        if (-not $seen.ContainsKey($id) -and $state.ContainsKey($id) -and $state[$id] -eq $result.SessionId) {
            $result.Ids += $id; $seen[$id]=$true
        }
    }
    $result.Count=$result.Ids.Count
    $result.Success=$true
    return $result
}

function Get-TGFLastSession {
    param([Parameter(Mandatory)][string]$JournalPath)
    if (-not (Test-Path -LiteralPath $JournalPath -PathType Leaf)) {
        return @{ Success=$true; SessionId=$null; Ids=@(); Timestamp=$null; Count=0; Error=$null }
    }
    try { return ConvertFrom-TGFSessionJournal -Lines @(Get-Content -LiteralPath $JournalPath -Encoding UTF8 -ErrorAction Stop) }
    catch { return @{ Success=$false; SessionId=$null; Ids=@(); Timestamp=$null; Count=0; Error=$_.Exception.Message } }
}
