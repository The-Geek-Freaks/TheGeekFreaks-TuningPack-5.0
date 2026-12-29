#Requires -Version 5.1
# One shared selection policy for the visual editor and command-line plans.
function Test-TGFSetupTweak {
 param([Parameter(Mandatory)]$Tweak)
 if($Tweak.Quality.Blocked -or $Tweak.Risk.ToString() -eq 'Experimental' -or
    $Tweak.Recommendation.ToString() -eq 'NotRecommended' -or
    $Tweak.Category -match 'security|hardcore|defender|mitigation|firewall|kernel|bcd|underground' -or
    $Tweak.ApplyCommand -match '(?i)DisableAntiSpyware|DisableRealtimeMonitoring|EnableLUA|SmartScreen|DisableAntiVirus|DisableFirewall|DisableUAC|NoAutoUpdate|DisableWindowsUpdateAccess|DisableSecurity|DisableRestrictedAdmin|AlwaysInstallElevated|DisableBehaviorMonitoring|DisableIOAVProtection|DisableScriptScanning|DisableIntrusionPreventionSystem|DisableBlockAtFirstSeen|DisableTamperProtection|DisableLocalAdminMerge|DisableWDigest|DisableRemovableDriveScanning|DisableRoutinelyTakingAction|DisableArchiveScanning|DisableScanningNetworkFiles|ExcludeFromMRT|AllowInsecureGuestAuth|AllowUnencryptedTraffic|DisableSmbEncryption|fDenyTSConnections|DisableSecureBoot|DisableVbs|FeatureSettingsOverride|RunAsPPL|DisableDeviceGuard|DisableExceptionChainValidation|AllowRemoteRPC|VulnerableDriverBlocklist|DisableTaskMgr|DisableCMD|DisableRegistryTools|EnableUnsafeClientMailRules|DisablePasswordChange|AutoAdminLogon') {return $false}
 $plan=@(Get-TGFRegistryPlan $Tweak.ApplyCommand)
 if(!$plan.Count){return $false}
 foreach($entry in $plan){
    if(!$entry.Exists){return $false}
    if($entry.Path -match '(?i)\\(Services|SecurityProviders|Winlogon|Image File Execution Options|LSA|Run|RunOnce|FirewallPolicy|Security Center|BCD00000000|Defender|Windows Defender|SecureBoot|DeviceGuard|CodeIntegrity|WinRM|Terminal Server|Drivers32|Policies\\System)(\\|$)' -or
       $entry.Path -match '(?i)\\shell\\[^\\]+\\command$|\\(Classes|CLSID)\\|\\CurrentControlSet\\(Enum|Control\\Class)\\' -or
       $entry.Name -match '(?i)ExecutionPolicy|AllowInsecure|NoSecurity|Disable.*(Warning|Security|Audit|Restore)|AutoReboot|DevicePasswordLessBuildVersion|EnableLsa|DisableWindowsUpdate|DisableAutomaticUpdates'){return $false}
 }
 return $true
}

foreach($dependency in 'Planner','AppQueue','WindowsFeatures','AppxManager','UpdatePolicies','TuningAdvisor'){
    . (Join-Path $PSScriptRoot ($dependency+'.ps1'))
}
function Read-TGFSetupDocument {
    param([Parameter(Mandatory)][string]$Path)
    if($Path.StartsWith('\\') -or [IO.Path]::GetExtension($Path) -ine '.json'){throw 'Lokale JSON-Datei angeben.'}
    $file=Get-Item -LiteralPath $Path -ErrorAction Stop
    if($file.PSIsContainer -or $file.FullName -notmatch '^[A-Za-z]:\\[^:]+\.json$' -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 1MB){throw 'Reguläre lokale JSON-Datei bis 1 MiB erforderlich.'}
    $raw=[IO.File]::ReadAllBytes($file.FullName)
    if($raw.Length -gt 1MB){throw 'Plan zu groß.'}
    $digest=[Security.Cryptography.SHA256]::Create()
    try{$hash=[BitConverter]::ToString($digest.ComputeHash($raw)).Replace('-','')}finally{$digest.Dispose()}
    $text=[Text.UTF8Encoding]::new($false,$true).GetString($raw).TrimStart([char]0xfeff)
    [pscustomobject]@{Hash=$hash;Text=$text}
}
function ConvertFrom-TGFSetupDocument {
    param([string]$Text)
    if($Text.Length -gt 1MB){throw 'Plan zu groß.'}
    if(-not ('TGF.TerminalJson' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'TerminalJson.cs') -ErrorAction Stop}
    $null=[TGF.TerminalJson]::new($Text)
    $d=ConvertFrom-Json -InputObject $Text -ErrorAction Stop
    $fields=@('format','name','packages','tweaks','features','removeApps','updates')
    if($d -is [array] -or $d.format -cne 'tgf-setup-v1' -or $d.name -isnot [string] -or $d.name.Length -gt 120 -or [string]::IsNullOrWhiteSpace($d.name) -or $d.name -match '[\x00-\x1f]' -or
       @($d.PSObject.Properties.Name |Where-Object {$_ -cnotin $fields}).Count -or @($d.PSObject.Properties).Count -ne $fields.Count){throw 'Ungültiges Schema. Erwartet wird tgf-setup-v1 ohne zusätzliche Felder.'}
    $n=0
    foreach($field in 'packages','tweaks','features','removeApps'){
        if($d.$field -isnot [array] -or $d.$field.Count -gt 2000){throw "Ungültige Liste $field."}
        $seen=@{}
        foreach($id in $d.$field){
            if($id -isnot [string] -or $id -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9._+-]{0,148}\z' -or $seen.ContainsKey($id)){throw "Ungültige oder doppelte Kennung im Feld $field."}
            $seen[$id]=$true;$n++
        }
    }
    if ($null -ne $d.updates -and ($d.updates -isnot [string] -or $d.updates -cnotmatch '\A[A-Za-z0-9_-]{1,60}\z')) {throw 'Ungültige Update-Vorgabe.'}
    if(!$n -and !$d.updates){throw 'Der Plan ist leer.'}
    return $d
}
function New-TGFSetupRow {
    param([string]$Kind,[string]$Id,[string]$Status,[string]$Message)
    [pscustomobject]@{Kind=$Kind;Id=$Id;Status=$Status;Message=$Message}
}
function Get-TGFSetupReview {
    param($Document)
    $d=$Document
    $appIndex=Get-TGFQueueCatalog
    $features=@(Get-TGFFeatureChoices | ForEach-Object Id)
    $removable=@(Get-TGFAppxChoices | ForEach-Object Id)
    foreach($id in $d.features){if($id -notin $features){throw "Unbekannte Windows-Funktion $id"}}
    foreach($id in $d.removeApps){if($id -notin $removable){throw "Unbekannte AppX-Kennung $id"}}
    foreach($id in $d.packages){if(-not $appIndex.ContainsKey($id)){throw "Unbekannte App $id"}}
    if($d.updates -and $d.updates -notin @(Get-TGFUpdatePresetIds)){throw 'Unbekanntes Update-Profil.'}
    $rows=[Collections.Generic.List[object]]::new()
    $index=@{}
    $tweakRows=@{}
    if($d.tweaks.Count){
        $all=@(Get-TGFTweakCatalog)
        foreach($t in $all){$index[$t.Id]=$t}
        $keys=@{}
        $selection=@(foreach($id in $d.tweaks){
            if(!$index.ContainsKey($id) -or !(Test-TGFSetupTweak $index[$id])){throw "Kennung nicht für den Setup-Plan freigegeben. $id"}
            foreach($p in @(Get-TGFRegistryPlan $index[$id].ApplyCommand)){
                $key="$($p.Path)\$($p.Name)"
                if($keys[$key] -and $keys[$key] -ne $id){throw "Zielkonflikt zwischen $id und $($keys[$key])."}
                $keys[$key]=$id
            }
            $index[$id]
        })
        if ($d.updates -and @($keys.Keys|Where-Object {$_ -match '\\WindowsUpdate\\'}).Count){throw 'Update-Profil und eigene Windows-Update-Werte getrennt anwenden.'}
        $roles=@(Get-TGFAdvisorRoles)
        foreach($conflict in @(Get-TGFUseConflicts -TweakIds $d.tweaks -Roles $roles)){
            $rows.Add((New-TGFSetupRow 'Rolle' $conflict.Id 'Blocked' $conflict.Message))
        }
        $active=@(Get-TGFAppliedTweaks)+@(Get-TGFRecoveryIds)
        $owners=Get-TGFActiveTargets $all $active
        $compat=Get-TGFSystemCompatibility
        if(-not $compat.Success){throw 'Kompatibilität konnte nicht geprüft werden.'}
        foreach($r in @(Get-TGFPlanRows -TargetOwners $owners -Catalog $selection -Compatibility $compat -ActiveIds $active)){
            $tweakRows[$r.Id]=$r
        }
        foreach($id in $d.tweaks){
            $r=$tweakRows[$id]
            if(!$r){throw "Fehlender Prüfdatensatz $id"}
            $status=if($r.CanApply){'Planned'}elseif($r.State -eq 'Set' -or ($r.State -eq 'Active' -and (Test-TGFRegistryPlan @(Get-TGFRegistryPlan $r.Tweak.ApplyCommand)))){'Already'}else{'Blocked'}
            $rows.Add((New-TGFSetupRow 'Tweak' $id $status "$($r.Name) · $($r.Status)"))
        }
    }
    if($d.updates){
        $preview=Get-TGFUpdatePresetPreview -Id $d.updates
        $status=if($preview.Success){'Planned'}else{'Blocked'}
        $rows.Add((New-TGFSetupRow 'Updates' $d.updates $status $preview.Message))
    }
    if($d.features.Count){
        $fr=@(Get-TGFFeaturePreview -Ids $d.features)
        if($fr.Count -ne $d.features.Count){throw 'Unvollständige Prüfung der Windows-Features.'}
        foreach($r in $fr){
            $status=if(!$r.Ready){'Blocked'}elseif($r.State -eq 'Enabled'){'Already'}else{'Planned'}
            $rows.Add((New-TGFSetupRow 'Feature' $r.Id $status $r.Message))
        }
        if(@($fr | Where-Object State -ne 'Enabled').Count -and (Test-Path -LiteralPath $script:TGFFeatureJournal)){
            $rows.Add((New-TGFSetupRow 'Feature' 'Sicherung' 'Blocked' 'Vorherige Feature-Sicherung prüfen.'))
        }
    }
    if($d.packages.Count){
        $available=[bool](Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue)
        foreach($id in $d.packages){
            $source=if($appIndex[$id].Source -eq 'msstore'){'Microsoft Store'}else{'WinGet'}
            if($available){$rows.Add((New-TGFSetupRow 'App' $id 'Planned' "$($appIndex[$id].Name) · $source · Installation ohne automatische Rücknahme."))}
            else {$rows.Add((New-TGFSetupRow 'App' $id 'Blocked' 'WinGet fehlt.'))}
        }
    }
    if($d.removeApps.Count){
        $preview=Get-TGFAppxPreview -Ids $d.removeApps
        if(!$preview.Success){$rows.Add((New-TGFSetupRow 'AppX' 'Entfernung' 'Blocked' $preview.Message))}
        else {
            if($preview.Details.Count -ne $d.removeApps.Count){throw 'Unvollständige AppX-Prüfung.'}
            foreach($r in $preview.Details){
                $status=if($r.Packages.Count){'Planned'}else{'Already'}
                $rows.Add((New-TGFSetupRow 'AppX' $r.Id $status "$($r.Status) · Entfernen kann App-Daten löschen."))
            }
        }
    }
    [pscustomobject]@{Rows=$rows.ToArray();Index=$index;Apps=$appIndex}
}
function Invoke-TGFSetupPlan {
    [CmdletBinding()]param([string]$Path,[switch]$Apply,[string]$ExpectedHash,[hashtable]$Sync=@{},[switch]$Unattended)
    $ErrorActionPreference='Stop'
    $hash='';$rows=@();$success=$false;$message='';$restart=$false
    $held=$false;$lock=$null
    try {
        $raw=Read-TGFSetupDocument -Path $Path
        $hash=$raw.Hash
        if($Apply){
            if($ExpectedHash -notmatch '\A[A-Fa-f0-9]{64}\z' -or $hash -ne $ExpectedHash){throw 'Die Datei stimmt nicht mit der freigegebenen Vorschau überein.'}
            Assert-TGFWriteAccess
            $lock=[Threading.Mutex]::new($false,'Local\TGF5-SetupPlan')
            try{$held=$lock.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true}
            if(!$held){throw 'Es läuft bereits ein Setup.'}
        }
        $d=ConvertFrom-TGFSetupDocument $raw.Text
        $Sync.Message='Plan wird vollständig geprüft …'
        $review=Get-TGFSetupReview -Document $d
        $rows=@($review.Rows)
        if(!$rows.Count -or @($rows|Where-Object Status -eq 'Blocked').Count){throw 'Auswahl gesperrt. Konflikte und Voraussetzungen prüfen.'}
        if($Sync.CancelRequested){throw 'Abgebrochen.'}
        if(!$Apply){$message="Vorschau · $($d.name) · $($rows.Count) geprüfte Einträge."; $success=$true}
        else {
            $TGFChangeSession=[guid]::NewGuid().ToString('N')
            $featuresDone=$false;$removeDone=$false
            foreach($r in $rows){
                if($Sync.CancelRequested){throw 'Abbruch nach dem letzten abgeschlossenen Schritt.'}
                if($r.Status -eq 'Already'){continue}
                if($r.Status -ne 'Planned'){throw 'Ungültige Ausführungsstufe.'}
                $Sync.Message="Bearbeite $($r.Kind) · $($r.Id)"
                try {
                    switch($r.Kind) {
                        'Tweak' {
                            $result=Invoke-TGFApply -Tweak $review.Index[$r.Id]
                            if(!$result.Success){throw "Anwendung fehlgeschlagen. $($result.Error)"}
                            if($result.RequiresReboot){$restart=$true}
                        }
                        'Updates' {
                            $result=Invoke-TGFUpdatePreset -Id $r.Id
                            if(!$result.Success){throw $result.Message}
                        }
                        'Feature' {
                            if(!$featuresDone){
                                $result=Invoke-TGFFeatureSelection -Ids $d.features -Confirmed
                                if(!$result.Success){throw $result.Message}
                                if($result.RestartNeeded){$restart=$true}
                                $featuresDone=$true
                            }
                        }
                        'App' {
                            $queue=[hashtable]::Synchronized(@{CancelRequested=$false;Results=[Collections.Queue]::Synchronized([Collections.Queue]::new())})
                            Start-TGFAppQueue -Ids @($r.Id) -Action install -Scope default -Sync $queue -Unattended:$Unattended
                            if(!$queue.Results.Count){throw 'Paketstatus fehlt.'}
                            $status=$queue.Results.Dequeue().Status
                            if($status -ne 'Erfolgreich'){throw $status}
                        }
                        'AppX' {
                            if(!$removeDone){
                                $result=Invoke-TGFAppxSelection -Ids $d.removeApps -Confirmed
                                if(!$result.Success){throw $result.Message}
                                $removeDone=$true
                            }
                        }
                        default {throw 'Unbekannte Ausführungsart.'}
                    }
                    $r.Status='Done'
                    $r.Message=switch($r.Kind){
                        'Tweak' {'Einstellung geschrieben und zurückgelesen.'}
                        'App' {'WinGet meldet Erfolg. Installierte Version separat prüfen.'}
                        'Feature' {'Feature-Schritt abgeschlossen. Gegebenenfalls ist ein Neustart erforderlich.'}
                        'AppX' {'Entfernungsauftrag beendet. Die Sicherung enthält nur das Inventar.'}
                        'Updates' {'Profil gesetzt und zurückgelesen.'}
                    }
                } catch { $r.Status='Failed';$r.Message=$_.Exception.Message;throw }
            }
            $success=$true;$message=if($restart){'Abgeschlossen. Windows meldet einen ausstehenden Neustart.'}else{'Ausgewählte Schritte abgeschlossen.'}
        }
    } catch {
        $message=$_.Exception.Message
        if($Apply){foreach($r in $rows){if($r.Status -eq 'Planned'){$r.Status='Skipped'}}}
    } finally {if($held){$lock.ReleaseMutex()};if($lock){$lock.Dispose()}}
    [pscustomobject]@{Success=$success;Hash=$hash;Message=$message;Rows=@($rows);RestartNeeded=$restart;Mode=if($Apply){'Apply'}else{'Preview'}}
}
