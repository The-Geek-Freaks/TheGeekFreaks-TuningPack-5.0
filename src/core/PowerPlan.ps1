#Requires -Version 5.1
# The state file records the previous scheme and the scheme created by this feature.
function Get-TGFPowerRollbackText {
 param([string]$Text)
 if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){return [TgfLanguage]::Text($Text)}
 return $Text
}
function Get-TGFPowerGuidFromOutput {
    param($Output)
    $text = ($Output | Out-String)
    $match = [regex]::Match($text, '(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}')
    if (-not $match.Success) { throw 'powercfg did not return a power scheme GUID.' }
    return $match.Value.ToLowerInvariant()
}
function Read-TGFPowerSchemeLines {
    param([ValidatePattern('\A(?i:[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\z')][string]$Guid)
    # Query in a fresh process without sharing the caller's console code page.
    # A cached Windows PowerShell code page otherwise changes the fingerprint.
    $info=[Diagnostics.ProcessStartInfo]::new()
    $info.FileName=Join-Path ([Environment]::SystemDirectory) 'powercfg.exe'
    $info.Arguments='/qh '+$Guid
    $info.UseShellExecute=$false
    $info.CreateNoWindow=$true
    $info.RedirectStandardOutput=$true
    $info.RedirectStandardError=$true
    $process=[Diagnostics.Process]::new()
    $process.StartInfo=$info
    $stream=[IO.MemoryStream]::new()
    try {
        if(!$process.Start()){throw 'Could not start powercfg.'}
        $errors=$process.StandardError.ReadToEndAsync()
        $process.StandardOutput.BaseStream.CopyTo($stream)
        $process.WaitForExit()
        if($process.ExitCode -ne 0 -or $errors.Result.Trim()){throw 'Windows could not read all power settings.'}
        $bytes=$stream.ToArray()
        try{$text=[Text.UTF8Encoding]::new($false,$true).GetString($bytes)}
        catch [Text.DecoderFallbackException]{$text=[Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage).GetString($bytes)}
        return $text -split '\r?\n'
    } finally { $stream.Dispose();$process.Dispose() }
}
function Invoke-TGFPowerCfg {
    param([string[]]$Arguments)
    if($Arguments.Count -eq 2 -and $Arguments[0] -eq '/qh'){return Read-TGFPowerSchemeLines $Arguments[1]}
    $output = & powercfg.exe @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "powercfg $($Arguments[0]) failed with exit code $LASTEXITCODE" }
    return $output
}
function Get-TGFUltimateStatePath { Join-Path $env:LOCALAPPDATA 'TGF5\ultimate-plan.json' }
function Get-TGFUltimateState {
    $path = Get-TGFUltimateStatePath
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    return Get-Content -LiteralPath $path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
}
function Get-TGFActivePowerGuid { Get-TGFPowerGuidFromOutput (Invoke-TGFPowerCfg @('/getactivescheme')) }
function Get-TGFUltimatePlanHash {
    param([Parameter(Mandatory)][string]$Guid)
    if($Guid -notmatch '^(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$'){throw 'Ungültige Energieplan-GUID.'}
    $lines=@(Invoke-TGFPowerCfg @('/qh',$Guid))
    $text=($lines|ForEach-Object {[string]$_}) -join [Environment]::NewLine
    if(!$lines.Count -or $text -notmatch [regex]::Escape($Guid)){throw 'Energieplanabfrage passt nicht zur GUID.'}
    $text=[regex]::Replace($text,[regex]::Escape($Guid),'{TGF-SCHEME}',[Text.RegularExpressions.RegexOptions]::IgnoreCase)
    $normal=@($text -split '[\r\n]+'|ForEach-Object {$_.Trim()}|Where-Object {$_}) -join [Environment]::NewLine
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($normal))).Replace('-','')}finally{$sha.Dispose()}
}
function Test-TGFUltimateOwner {
    param([string]$Id)
    if($Id -cnotmatch '^[A-Za-z0-9_-]+$' -or !(Get-Command Get-TGFTweakCatalog -ErrorAction SilentlyContinue)){return $false}
    $match=@(Get-TGFTweakCatalog|Where-Object {$_.Id -ceq $Id -and $_.ApplyCommand -ceq 'Set-TGFUltimatePlan' -and $_.UndoCommand -ceq 'Undo-TGFUltimatePlan'})
    return ($match.Count -eq 1)
}
function Get-TGFUltimateRecoveryId {
    $path=Get-TGFUltimateStatePath
    if(!(Test-Path -LiteralPath $path -PathType Leaf)){return}
    $state=Get-TGFUltimateState
    if(!$state){throw (Get-TGFPowerRollbackText 'Ungültige offene Energieplansicherung.')}
    if($null -eq $state.PSObject.Properties['RecoveryPending']){return}
    if($state.RecoveryPending -isnot [bool]){throw (Get-TGFPowerRollbackText 'Ungültige offene Energieplansicherung.')}
    if(!$state.RecoveryPending){return}
    $pattern='\A(?i:[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\z'
    if(!(Test-TGFUltimateOwner $state.OwnerId) -or $state.PreviousGuid -cnotmatch $pattern -or $state.CreatedGuid -cnotmatch $pattern){throw (Get-TGFPowerRollbackText 'Ungültige offene Energieplansicherung.')}
    return [string]$state.OwnerId
}
function Test-TGFUltimatePlan {
    $state = Get-TGFUltimateState
    if (-not $state -or -not $state.CreatedGuid) { return $false }
    return (Get-TGFActivePowerGuid) -eq $state.CreatedGuid
}
function Set-TGFUltimatePlan {
    param([ValidatePattern('^$|^[A-Za-z0-9_-]+$')][string]$OwnerId='')
    if($OwnerId -and !(Test-TGFUltimateOwner $OwnerId)){throw (Get-TGFPowerRollbackText 'Ungültige Energieplan-Besitzerkennung.')}
    $path = Get-TGFUltimateStatePath
    $state = Get-TGFUltimateState
    if ($state) {
        if (-not $state.CreatedGuid -or -not $state.PreviousGuid) { throw 'Ultimate power plan state is incomplete.' }
        $active = Get-TGFActivePowerGuid
        if($state.OwnerId -and (!(Test-TGFUltimateOwner $state.OwnerId) -or $state.RecoveryPending -isnot [bool])){throw (Get-TGFPowerRollbackText 'Ungültige offene Energieplansicherung.')}
        if($state.RecoveryPending -eq $true -and $active -ne $state.CreatedGuid){throw (Get-TGFPowerRollbackText 'Die offene Rücknahme zuerst abschließen. Der aktuelle Plan bleibt unverändert.')}
        if([string]$state.CreatedHash -cnotmatch '\A[A-F0-9]{64}\z' -or (Get-TGFUltimatePlanHash -Guid ([string]$state.CreatedGuid)) -cne $state.CreatedHash){throw (Get-TGFPowerRollbackText 'Der TGF-Energieplan wurde verändert oder sein Prüfwert fehlt. Keine Änderung; Sicherung bleibt erhalten.')}
        $transfer=$false
        if($OwnerId -and $state.OwnerId -and $state.OwnerId -cne $OwnerId){
            if($state.RecoveryPending -or $active -ne $state.PreviousGuid -or
               [string]$state.PreviousHash -cnotmatch '\A[A-F0-9]{64}\z' -or
               (Get-TGFUltimatePlanHash -Guid ([string]$state.PreviousGuid)) -cne $state.PreviousHash){throw (Get-TGFPowerRollbackText 'Der Energieplan gehört zu einer anderen offenen TGF-Sicherung. Zuerst diese prüfen.')}
            $transfer=$true
        }
        if ($active -eq $state.CreatedGuid) { return }
        $previousHash = Get-TGFUltimatePlanHash -Guid $active
        $state.PreviousGuid = $active
        $state | Add-Member -NotePropertyName PreviousHash -NotePropertyValue $previousHash -Force
        if($transfer){$state | Add-Member -NotePropertyName OwnerId -NotePropertyValue $OwnerId -Force}
        if($OwnerId -and $state.OwnerId -ceq $OwnerId){$state | Add-Member -NotePropertyName RecoveryPending -NotePropertyValue $true -Force}
        $state | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop
        Invoke-TGFPowerCfg @('/setactive', [string]$state.CreatedGuid) | Out-Null
        if (-not (Test-TGFUltimatePlan)) { throw 'Ultimate power plan activation could not be verified.' }
        return
    }
    $previous = Get-TGFActivePowerGuid
    $previousHash = Get-TGFUltimatePlanHash -Guid $previous
    $guid = Get-TGFPowerGuidFromOutput (Invoke-TGFPowerCfg @('/duplicatescheme', 'e9a42b02-d5df-448d-aa00-03f14749eb61'))
    if ($guid -eq $previous) { throw 'powercfg returned the previously active GUID; activation stopped.' }
    $directory = Split-Path -Parent $path
    if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory -Force -ErrorAction Stop | Out-Null }
    $record=@{PreviousGuid=$previous;PreviousHash=$previousHash;CreatedGuid=$guid}
    if($OwnerId){$record.OwnerId=$OwnerId;$record.RecoveryPending=$true}
    try {$record | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop}
    catch {throw ((Get-TGFPowerRollbackText 'TGF-Plan {0} wurde erstellt, aber der Sicherungsbeleg konnte nicht vollständig gespeichert werden. Kein Plan wurde gelöscht; die Windows-Energieoptionen prüfen.') -f $guid)}
    try{$record.CreatedHash=Get-TGFUltimatePlanHash -Guid $guid}
    catch{throw "TGF-Plan $guid wurde erstellt; Prüfwert fehlt. Plan bleibt erhalten und ist über Windows-Energieoptionen prüfbar. $($_.Exception.Message)"}
    try {$record | ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop}
    catch {throw ((Get-TGFPowerRollbackText 'TGF-Plan {0} wurde erstellt, aber der Sicherungsbeleg konnte nicht vollständig gespeichert werden. Kein Plan wurde gelöscht; die Windows-Energieoptionen prüfen.') -f $guid)}
    Invoke-TGFPowerCfg @('/setactive', $guid) | Out-Null
    if (-not (Test-TGFUltimatePlan)) { throw 'Ultimate power plan activation could not be verified.' }
}
function Undo-TGFUltimatePlan {
    param([ValidatePattern('^$|^[A-Za-z0-9_-]+$')][string]$OwnerId='')
    if($OwnerId -and !(Test-TGFUltimateOwner $OwnerId)){throw (Get-TGFPowerRollbackText 'Ungültige Energieplan-Besitzerkennung.')}
    $state = Get-TGFUltimateState
    if (-not $state) { throw 'No saved previous power plan exists.' }
    if (-not $state.PreviousGuid -or -not $state.CreatedGuid) { throw 'Ultimate power plan state is incomplete.' }
    if($OwnerId -and $state.OwnerId -and $state.OwnerId -cne $OwnerId){throw (Get-TGFPowerRollbackText 'Der Energieplan gehört zu einer anderen offenen TGF-Sicherung. Zuerst diese prüfen.') }
    $active=Get-TGFActivePowerGuid
    if($active -ne $state.CreatedGuid -and $active -ne $state.PreviousGuid){throw (Get-TGFPowerRollbackText 'Ein anderer Energieplan ist aktiv. Keine Änderung; Sicherung bleibt erhalten.')}
    if([string]$state.PreviousHash -cnotmatch '\A[A-F0-9]{64}\z'){throw (Get-TGFPowerRollbackText 'Vorheriger Energieplan ist nicht mit einem Prüfwert gesichert. Keine automatische Rücknahme.')}
    if((Get-TGFUltimatePlanHash -Guid ([string]$state.PreviousGuid)) -cne $state.PreviousHash){throw (Get-TGFPowerRollbackText 'Der vorherige Energieplan wurde verändert. Keine Änderung; Sicherung bleibt erhalten.')}
    if($active -eq $state.PreviousGuid){
        if($state.RecoveryPending -eq $true){$state.RecoveryPending=$false;$state | ConvertTo-Json | Set-Content -LiteralPath (Get-TGFUltimateStatePath) -Encoding UTF8 -ErrorAction Stop}
        return
    }
    if([string]$state.CreatedHash -cnotmatch '\A[A-F0-9]{64}\z' -or (Get-TGFUltimatePlanHash -Guid ([string]$state.CreatedGuid)) -cne $state.CreatedHash){throw (Get-TGFPowerRollbackText 'Der TGF-Energieplan wurde verändert oder sein Prüfwert fehlt. Keine Änderung; Sicherung bleibt erhalten.')}
    # Check again immediately before switching; other Windows processes do not use our mutex.
    if((Get-TGFActivePowerGuid) -ne $state.CreatedGuid){throw (Get-TGFPowerRollbackText 'Der aktive Energieplan hat sich geändert. Keine Änderung; Sicherung bleibt erhalten.')}
    Invoke-TGFPowerCfg @('/setactive', [string]$state.PreviousGuid) | Out-Null
    if ((Get-TGFActivePowerGuid) -ne $state.PreviousGuid) { throw 'Previous power plan activation could not be verified.' }
    if($state.RecoveryPending -eq $true){$state.RecoveryPending=$false;$state | ConvertTo-Json | Set-Content -LiteralPath (Get-TGFUltimateStatePath) -Encoding UTF8 -ErrorAction Stop}
    # Retain the created scheme and state, allowing repeated use without creating duplicates.
}
