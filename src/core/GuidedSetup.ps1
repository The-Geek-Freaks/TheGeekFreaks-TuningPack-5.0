#Requires -Version 5.1
# Only reviewed, user-scoped, reversible actions are eligible for the guided flow.
function Get-TGFGuideSettings {
    $src=Split-Path -Parent $PSScriptRoot
    $guide=Get-Content -LiteralPath (Join-Path $src 'config\guided.json') -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json
    if(!$guide.profiles.Count -or @($guide.profiles|Sort-Object -Unique).Count -ne $guide.profiles.Count){throw 'Die Profilliste ist beschädigt.'}
    return $guide
}
function Get-TGFGuideChoices {
    $guide=Get-TGFGuideSettings
    $src=Split-Path -Parent $PSScriptRoot
    foreach($code in $guide.profiles){
        if($code -cnotmatch '^Easy[A-Za-z]{2,40}$'){throw 'Ungültige Kennung in der Profilliste.'}
        $profile=Get-Content -LiteralPath (Join-Path $src "profiles\$code.json") -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json
        if($profile.id -cne $code -or $profile.guided -ne $true -or !$profile.tweaks.Count -or !$profile.goalDE){throw 'Ein Einsteigerprofil fehlt oder ist unvollständig.'}
        $profile
    }
}
function Get-TGFGuideHash {
    param([string]$Text)
    $sha=[Security.Cryptography.SHA256]::Create()
    try{[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text))).Replace('-','')}finally{$sha.Dispose()}
}
function Test-TGFGuideAction {
    param($Tweak,$Rule)
    if(!$Rule -or !$Tweak -or !$Rule.title -or !$Rule.hint -or $Tweak.Risk.ToString() -ne 'Safe' -or
       !$Tweak.BeginnerSafe -or $Tweak.RequiresReboot -or $Tweak.Recommendation.ToString() -ne 'Recommended' -or
       !(Test-TGFSetupTweak -Tweak $Tweak) -or (Get-TGFGuideHash $Tweak.ApplyCommand) -cne $Rule.commandHash){return $false}
    $plan=@(Get-TGFRegistryPlan $Tweak.ApplyCommand)
    if(!$plan.Count){return $false}
    foreach($p in $plan){
        if(!$p.Exists -or $p.Path -notlike 'HKCU:\*' -or $p.Kind -notin 'DWord','String' -or !$p.Name){return $false}
    }
    return $true
}
function Get-TGFGuideHistory {
    param([string]$JournalPath)
    if(!(Test-Path -LiteralPath $JournalPath -PathType Leaf)){return}
    ConvertFrom-TGFGuideHistory -Lines ([IO.File]::ReadLines($JournalPath))
}
function ConvertFrom-TGFGuideHistory {
    param([System.Collections.IEnumerable]$Lines)
    $active=@{};$order=[Collections.Generic.List[string]]::new()
    foreach($line in $Lines){
        if([string]::IsNullOrWhiteSpace($line)){continue}
        $item=ConvertFrom-Json -InputObject $line -ErrorAction Stop
        if(!$item.TweakId -or $item.Action -notin 'Apply','Undo','Probe' -or $item.Success -isnot [bool]){throw 'Das Änderungsprotokoll ist unvollständig.'}
        if(!$item.Success -or $item.Action -eq 'Probe'){continue}
        $active.Remove($item.TweakId)
        if($item.Action -eq 'Apply' -and [string]$item.SessionId -cmatch '^Guide\.(Easy[A-Za-z]{2,40})\.[a-f0-9]{32}$'){
            $active[$item.TweakId]=@{Session=$item.SessionId;Profile=$Matches[1];Id=$item.TweakId;Timestamp=$item.Timestamp}
            $order.Add($item.TweakId)
        }
    }
    $sessions=[ordered]@{}
    for($i=$order.Count-1;$i -ge 0;$i--){
        $entry=$active[$order[$i]]
        if(!$entry){continue}
        $active.Remove($entry.Id)
        $key=$entry.Session
        if(!$sessions.Contains($key)){$sessions[$key]=[pscustomobject]@{Session=$key;Profile=$entry.Profile;Timestamp=$entry.Timestamp;Ids=@()}}
        $sessions[$key].Ids+=@($entry.Id)
    }
    $sessions.Values
}
function Get-TGFGuideDigest {
    param([string]$Profile,[string]$Sid,[string]$UndoSession,[array]$Rows)
    if(!$Rows.Count){throw 'Wähle mindestens eine Einstellung aus.'}
    $map=[ordered]@{Profile=$Profile;User=$Sid;Undo=$UndoSession;Selection=@(foreach($row in $Rows){
        [ordered]@{Id=$row.Id;Fingerprint=$row.Fingerprint}
    })}
    Get-TGFGuideHash (ConvertTo-Json -InputObject $map -Depth 6 -Compress)
}
function Get-TGFGuideFingerprint {
    param($Tweak,[switch]$Undo)
    $plan=@(Get-TGFRegistryPlan $Tweak.ApplyCommand)
    $items=@(foreach($p in $plan){
        $v=Read-TGFRegistryValue $p
        if($v.Exists -and ($v.Kind -notin 'DWord','String' -or $null -ne $v.WireBytes)){throw 'Unerwarteter Datentyp. Diese Einstellung bleibt unverändert.'}
        [ordered]@{name=$p.Name;path=$p.Path;exists=$v.Exists;kind=$v.Kind;value=$v.Value}
    })
    $backup=''
    if($Undo){
        $file=Get-Item -LiteralPath (Join-Path $script:Config.BackupPath ($Tweak.Id+'.clixml')) -ErrorAction Stop
        if($file.Length -gt 1MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Sicherung nicht eindeutig.'}
        $backup=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash
    }
    Get-TGFGuideHash (ConvertTo-Json -InputObject ([ordered]@{cmd=$Tweak.ApplyCommand;values=$items;backup=$backup}) -Compress -Depth 6)
}
function Get-TGFGuidePreview {
    param([string]$Profile,[string]$UndoSession='')
    $ErrorActionPreference='Stop'
    $guide=Get-TGFGuideSettings
    if($Profile -cnotin $guide.profiles){throw 'Dieses Profil ist für den Assistenten nicht freigegeben.'}
    $p=Get-TGFProfileDefinition $Profile
    $ids=@($p.tweaks)
    if(!$p.guided -or $p.riskLevel -ne 'Safe' -or $p.requiresReboot -or !$ids.Count -or $ids.Count -gt 8 -or @($ids|Sort-Object -Unique).Count -ne $ids.Count){throw 'Ungültige Profilzusammenstellung.'}
    if($UndoSession){
        $old=@(Get-TGFGuideHistory $script:Config.JournalPath|Where-Object {$_.Session -ceq $UndoSession -and $_.Profile -ceq $Profile})
        if($old.Count -ne 1 -or @($old[0].Ids|Where-Object {$_ -cnotin $ids}).Count){throw 'Diese Änderung ist nicht mehr aktiv. Bitte neu prüfen.'}
        $ids=@($old[0].Ids)
    }
    $all=@(Get-TGFTweakCatalog)
    $index=@{};foreach($t in $all){$index[$t.Id]=$t}
    $targets=@{}
    foreach($id in $ids){
        $t=$index[$id]
        if($id -cne $t.Id -or !(Test-TGFGuideAction $t $guide.actions.$id)){throw "Geänderte oder nicht freigegebene Einstellung $id."}
        foreach($key in @(Get-TGFTweakTargets $t)){
            if($targets[$key]){throw 'Im Profil überschneiden sich zwei Änderungen.'}
            $targets[$key]=$id
        }
    }
    $active=@(Get-TGFAppliedTweaks)+@(Get-TGFRecoveryIds)
    $owners=Get-TGFActiveTargets $all $active
    $compat=Get-TGFSystemCompatibility
    if(!$compat.Success -and !$UndoSession){throw 'Windows konnte nicht zuverlässig geprüft werden. Keine Änderung.'}
    $conflicts=@{}
    if(!$UndoSession){foreach($c in @(Get-TGFUseConflicts -TweakIds $ids -Roles @(Get-TGFAdvisorRoles))){$conflicts[$c.Id]=$c.Message}}
    $review=@(Get-TGFPlanRows -Catalog @($ids|ForEach-Object {$index[$_]}) -Compatibility $compat -ActiveIds $active -TargetOwners $owners)
    if($review.Count -ne $ids.Count){throw 'Die Prüfung ist unvollständig.'}
    $rows=@(foreach($item in $review){
        $id=$item.Id;$rule=$guide.actions.$id;$fingerprint=''
        $ready=if($UndoSession){$item.CanUndo}else{$item.CanApply -and !$conflicts[$id]}
        $why=switch($item.State){
            'Set'{'Bereits so eingestellt'}
            'Active'{'Schon im TGF-Protokoll'}
            'OS'{'Auf deiner Windows-Version nicht verfügbar'}
            'Conflict'{'Konflikt mit einer anderen Einstellung'}
            'Missing'{'Sicherung fehlt'}
            'Ready'{'Bereit'}
            default{'Kann hier nicht sicher geändert werden'}
        }
        if($conflicts[$id]){$why=$conflicts[$id]}
        if($ready){
            try{
                $fingerprint=Get-TGFGuideFingerprint $item.Tweak -Undo:([bool]$UndoSession)
                if($UndoSession){$why='Gesicherter Ausgangswert vorhanden'}
            }catch{$ready=$false;$why='Ausgangswert oder Sicherung nicht eindeutig lesbar'}
        }
        [pscustomobject]@{Id=$id;Title=$rule.title;Hint=$rule.hint;Ready=[bool]$ready;Why=$why;Detail=$item.Detail;Fingerprint=$fingerprint;Tweak=$item.Tweak}
    })
    [pscustomobject]@{Profile=$Profile;Name=$p.nameDE;Sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;UndoSession=$UndoSession;Rows=$rows}
}
function Get-TGFGuideSelection {
    param($Preview,[string[]]$Ids)
    if(!$Ids.Count -or @($Ids|Sort-Object -Unique).Count -ne $Ids.Count){throw 'Ungültige Auswahl.'}
    $selected=@($Preview.Rows|Where-Object {$_.Id -cin $Ids})
    if($selected.Count -ne $Ids.Count -or @($selected|Where-Object {!$_.Ready}).Count){throw 'Auswahl nicht mehr verfügbar. Erneut prüfen.'}
    $selected
}
function Invoke-TGFGuideChange {
    [CmdletBinding()]param([string]$Profile,[string[]]$Ids,[string]$Sid,[string]$Hash,[string]$UndoSession='',[switch]$Confirmed)
    $ErrorActionPreference='Stop'
    if(!$Confirmed -or $Sid -cne [Security.Principal.WindowsIdentity]::GetCurrent().User.Value){throw 'Abgebrochen. Bestätigung oder Windows-Konto stimmt nicht.'}
    Assert-TGFWriteAccess
    Invoke-TGFSerialized {
        $current=Get-TGFGuidePreview $Profile $UndoSession
        $selection=@(Get-TGFGuideSelection $current $Ids)
        $digest=Get-TGFGuideDigest $Profile $Sid $UndoSession $selection
        if($Hash -cne $digest){throw 'Die Einstellungen haben sich geändert. Bitte eine neue Vorschau erstellen.'}
        $TGFChangeSession="Guide.$Profile.$([guid]::NewGuid().ToString('N'))"
        $done=0;$attempted=0;$cleanupPending=@()
        try{
            foreach($row in $selection){
                if((Get-TGFGuideFingerprint $row.Tweak -Undo:([bool]$UndoSession)) -cne $row.Fingerprint){throw 'Zwischenzeitliche Änderung erkannt.'}
                $attempted++
                $change=if($UndoSession){Invoke-TGFUndo $row.Tweak}else{Invoke-TGFApply $row.Tweak}
                if(!$change.Success){throw "$($row.Title) konnte nicht geändert werden. $($change.Error)"}
                if($change.CleanupPending){$cleanupPending+=@([string]$row.Id)}
                $done++
            }
            [pscustomobject]@{Success=$true;Code=$(if($cleanupPending.Count){8}else{0});Count=$done;Session=$TGFChangeSession;CleanupPending=@($cleanupPending)}
        }catch{
            $problem=$_.Exception.Message
            if(!$UndoSession){
                # Includes a successful write for which the journal or probe failed.
                $owned=@(Get-TGFRecoveryIds)
                for($i=$attempted-1;$i -ge 0;$i--){
                    $target=$selection[$i]
                    if($target.Id -notin $owned){continue}
                    try{$null=Invoke-TGFUndo $target.Tweak}catch{Write-Warning "Rücknahme für $($target.Id) nicht vollständig."}
                }
            }
            $left=@(Get-TGFRecoveryIds|Where-Object {$_ -in $Ids})
            [pscustomobject]@{Success=$false;Code=if($left.Count){6}else{5};Count=$done;Error=$problem}
        }
    }
}
