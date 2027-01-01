#Requires -Version 5.1
# Microsoft optional features: https://learn.microsoft.com/en-us/powershell/module/dism/enable-windowsoptionalfeature
$script:TGFFeatures=[ordered]@{
 'NetFx3'=@{Name='.NET Framework 3.5';Requires=@()}
 'NetFx4-AdvSrvs'=@{Name='.NET Framework 4 erweiterte Dienste';Requires=@()}
 'Microsoft-Hyper-V-All'=@{Name='Hyper-V';Requires=@()}
 'HypervisorPlatform'=@{Name='Windows-Hypervisorplattform';Requires=@()}
 'Microsoft-Hyper-V-Tools-All'=@{Name='Hyper-V-Verwaltungstools';Requires=@()}
 'VirtualMachinePlatform'=@{Name='Plattform für virtuelle Computer';Requires=@()}
 'Microsoft-Windows-Subsystem-Linux'=@{Name='Windows Subsystem für Linux';Requires=@()}
 'Containers-DisposableClientVM'=@{Name='Windows Sandbox';Requires=@()}
 'ServicesForNFS-ClientOnly'=@{Name='NFS-Clientkomponenten';Requires=@()}
 'ClientForNFS-Infrastructure'=@{Name='Client für NFS';Requires=@('ServicesForNFS-ClientOnly')}
 'NFS-Administration'=@{Name='NFS-Verwaltungstools';Requires=@('ServicesForNFS-ClientOnly')}
 'MediaPlayback'=@{Name='Medienfunktionen';Requires=@()}
 'WindowsMediaPlayer'=@{Name='Windows Media Player (ältere Komponente)';Requires=@('MediaPlayback')}
 'LegacyComponents'=@{Name='Legacy-Komponenten';Requires=@()}
 'DirectPlay'=@{Name='DirectPlay';Requires=@('LegacyComponents')}
 'Printing-PrintToPDFServices-Features'=@{Name='Microsoft Print to PDF';Requires=@()}
}
$script:TGFFeatureJournal=Join-Path $env:LOCALAPPDATA 'TGF5\windows-features\pending.json'
function Get-TGFFeatureChoices {
 foreach($id in $script:TGFFeatures.Keys){[pscustomobject]@{Id=$id;Name=$script:TGFFeatures[$id].Name}}
}
function Assert-TGFFeatureIds {
 param([string[]]$Ids)
 if(-not $Ids.Count -or $Ids.Count -gt $script:TGFFeatures.Count){throw 'Mindestens eine bekannte Funktion auswählen.'}
 $seen=@{};foreach($id in $Ids){if(-not $script:TGFFeatures.Contains($id) -or $seen.ContainsKey($id)){throw 'Unbekannte oder doppelte Funktion.'};$seen[$id]=$true}
}
function Read-TGFFeatureState {
 param([string]$Id)
 $item=Get-WindowsOptionalFeature -Online -FeatureName $Id -ErrorAction Stop
 if(-not $item -or $item.FeatureName -ine $Id){throw "Status für $Id nicht verfügbar."}
 [string]$item.State
}
function Get-TGFOpenSSHStatus {
 foreach($name in 'OpenSSH.Client~~~~0.0.1.0','OpenSSH.Server~~~~0.0.1.0'){
  try{
   $capability=Get-WindowsCapability -Online -Name $name -ErrorAction Stop
   if($capability.Name -ine $name -or $null -eq $capability.State -or [string]::IsNullOrWhiteSpace([string]$capability.State)){throw 'Kein eindeutiger Komponentenstatus.'}
   $status=switch([string]$capability.State){'Installed'{'Installiert'} 'NotPresent'{'Nicht installiert'} default{[string]$capability.State}}
  }catch{$status='Nicht verfügbar oder nicht lesbar'}
  [pscustomobject]@{Name=$name.Split('~')[0];Status=$status}
 }
}
function Get-TGFWSLPackageVersion {
 try {
  $pkgs=@(Get-AppxPackage -Name 'MicrosoftCorporationII.WindowsSubsystemForLinux' -ErrorAction Stop)
  if(-not $pkgs.Count){return 'Kein Store-Paket für das aktuelle Konto erkannt.'}
  $versions=@($pkgs|ForEach-Object {[string]$_.Version}|Where-Object {$_}|Sort-Object -Unique)
  if(-not $versions.Count){return 'Paketversion nicht verfügbar.'}
  return 'WSL-Store-Paket für dieses Konto: '+($versions -join ', ')
 }catch{return 'WSL-Store-Paketversion nicht verfügbar.'}
}
function Resolve-TGFFeatureSelection {
 param([Parameter(Mandatory)][string[]]$Ids)
 Assert-TGFFeatureIds $Ids
 $seen=@{};$visiting=@{};$result=[Collections.Generic.List[string]]::new()
 $visit={param([string]$id)
  if($visiting.ContainsKey($id)){throw "Zyklische Feature-Abhängigkeit: $id."}
  if($seen.ContainsKey($id)){return}
  $visiting[$id]=$true
  $parents=@(Get-TGFFeatureParents -Id $id)+@($script:TGFFeatures[$id].Requires)|Sort-Object -Unique
  foreach($parent in $parents){
   if($script:TGFFeatures.Contains([string]$parent)){& $visit ([string]$parent)}
   else{
    $state=try{Read-TGFFeatureState ([string]$parent)}catch{'Unknown'}
    if($state -ne 'Enabled'){throw "Nicht freigegebene Elternfunktion $parent ist $state. In Windows-Features gesondert prüfen; keine automatische Aktivierung."}
   }
  }
  $visiting.Remove($id);$seen[$id]=$true;$result.Add($id)
 }
 foreach($id in $Ids){& $visit $id}
 return $result.ToArray()
}
function Get-TGFFeaturePreview {
 param([Parameter(Mandatory)][string[]]$Ids,[string]$Source='')
 Assert-TGFFeatureIds $Ids
 $rows=@(foreach($id in $Ids){
  try {
   $state=Read-TGFFeatureState $id
   $parentIds=@(@(Get-TGFFeatureParents -Id $id)+@($script:TGFFeatures[$id].Requires)|Sort-Object -Unique)
   $parents=@(foreach($parent in $parentIds){
    try {$s=Read-TGFFeatureState $parent;[pscustomobject]@{Id=$parent;State=$s}}
    catch {[pscustomobject]@{Id=$parent;State='Unknown'}}
   })
   $blocked=@($parents|Where-Object {$_.State -ne 'Enabled' -and $_.Id -notin $Ids})
   $invalid=@($parents|Where-Object {$_.State -notin 'Enabled','Disabled'})
   $ready=(($state -in 'Enabled','Disabled' -or ($id -eq 'NetFx3' -and $state -eq 'DisabledWithPayloadRemoved' -and $Source)) -and -not $blocked.Count -and -not $invalid.Count)
   $message=if($state -eq 'DisabledWithPayloadRemoved' -and $id -eq 'NetFx3' -and $Source -eq '[WindowsUpdate]'){'Windows Update ist als .NET-Quelle gewählt; Richtlinien und Netzwerk können den Download blockieren.'}elseif($state -eq 'DisabledWithPayloadRemoved' -and $id -eq 'NetFx3' -and $Source){'Lokale .NET-Quelle ausgewählt. Sie muss zur Windows-Version passen; keine Onlinequelle wird verwendet.'}elseif($state -eq 'DisabledWithPayloadRemoved'){'Komponenteninhalt fehlt. Eine passende .NET-Quelle kann ausgewählt werden.'}elseif($state -in 'EnablePending','DisablePending'){'Ausstehender Neustart. Keine weitere Änderung.'}elseif(-not $ready){'Elternfunktion fehlt oder ist nicht bereit: '+(($parents|ForEach-Object {$_.Id+' ('+$_.State+')'}) -join ', ')}elseif($state -eq 'Enabled'){'Bereits aktiviert.'}else{'Aktivierung geplant.'}
   if($id -eq 'Microsoft-Windows-Subsystem-Linux'){
    $vm=try{Read-TGFFeatureState 'VirtualMachinePlatform'}catch{'Unknown'}
    $message+=' '+(Get-TGFWSLPackageVersion)+' Für WSL 2 wird zusätzlich die Plattform für virtuelle Computer benötigt. Status: '+$vm+'. WSL 1 benötigt diese Plattform nicht zwingend.'
   }
   if($id -like '*NFS*'){$message+=' Gilt für den Windows-NFS-Client. Authentifizierung und Benutzerzuordnung bleiben unverändert.'}
   if($id -eq 'HypervisorPlatform'){$message+=' Anwendungen und Hardware müssen den Windows-Hypervisor unterstützen.'}
   if($id -eq 'Microsoft-Hyper-V-Tools-All'){$message+=' Verfügbarkeit und weitere erforderliche Komponenten hängen von Windows-Edition und Verwaltungsziel ab.'}
   [pscustomobject]@{Id=$id;Name=$script:TGFFeatures[$id].Name;State=$state;Dependencies=$parents;Ready=$ready;Message=$message}
  } catch {[pscustomobject]@{Id=$id;Name=$script:TGFFeatures[$id].Name;State='Unavailable';Dependencies=@();Ready=$false;Message=('Feature oder Elternfunktion nicht lesbar: '+$_.Exception.Message)}}
 })
 return $rows
}
function Write-TGFFeatureSnapshot {
 param($Record)
 $folder=Split-Path -Parent $script:TGFFeatureJournal
 $null=New-Item -ItemType Directory -Force -Path $folder -ErrorAction Stop
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Depth 6 -Compress))
 $s=[IO.File]::Open($script:TGFFeatureJournal,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Invoke-TGFFeatureSelection {
 [CmdletBinding()]param([Parameter(Mandatory)][string[]]$Ids,[switch]$Confirmed,[string]$OwnerKey='',[string]$OwnerOption='',[string]$Source='',[switch]$Continue,[switch]$UseWindowsUpdate,[string]$ExpectedImpact='',[switch]$Serialized)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 if(-not $Serialized){
  if(-not (Get-Command Invoke-TGFSerialized -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
  return Invoke-TGFSerialized {Invoke-TGFFeatureSelection -Ids $Ids -Confirmed -OwnerKey $OwnerKey -OwnerOption $OwnerOption -Source $Source -Continue:$Continue -UseWindowsUpdate:$UseWindowsUpdate -ExpectedImpact $ExpectedImpact -Serialized}
 }
 Assert-TGFFeatureIds $Ids
 if(-not $ExpectedImpact){throw 'Aktivierung erfordert eine aktuelle Vorschau der Feature-Auswirkungen.'}
 if($OwnerKey -and ($OwnerKey -cnotin 'WPFFeatureInstall','WPFFeaturenfs' -or [string]::IsNullOrWhiteSpace($OwnerOption))){throw 'Ungültige Kennung der Feature-Auswahl.'}
 if(!$OwnerKey -and $OwnerOption){throw 'Feature-Auswahl ohne Eigentümer.'}
 if($UseWindowsUpdate -and ($Source -or $Ids -notcontains 'NetFx3')){throw 'Windows Update als Quelle ist nur für NetFx3 und ohne lokale Quelle zulässig.'}
 $sourceToken=if($UseWindowsUpdate){'[WindowsUpdate]'}else{$Source}
 if(Test-Path -LiteralPath $script:TGFFeatureJournal){
  if(-not $Continue){throw 'Offene Sicherung zuerst überprüfen oder zurücknehmen.'}
  $record=Read-TGFFeatureSnapshot
  if($record.Phase -cne 'ApplyPending'){throw 'Diese Sicherung ist nicht zur Fortsetzung einer Aktivierung markiert.'}
  if(-not $ExpectedImpact){throw 'Fortsetzung erfordert eine aktuelle Vorschau der Feature-Auswirkungen.'}
  if($record.Selection -isnot [array] -or $record.Selection.Count -ne $Ids.Count -or @(Compare-Object @($record.Selection) @($Ids) -CaseSensitive).Count -or $record.OwnerKey -cne $OwnerKey -or $record.OwnerOption -cne $OwnerOption -or [string]$record.Source -cne $sourceToken){throw 'Fortsetzung passt nicht zur gesicherten Auswahl oder Quelle.'}
  if($record.Impact -isnot [array] -or -not $record.Impact.Count){throw 'Keine vollständige Auswirkungssicherung für die Fortsetzung vorhanden.'}
  $currentImpact=@(Get-TGFFeatureImpact -Ids $Ids)
  if($currentImpact.Count -ne $record.Impact.Count -or @(Compare-Object @($currentImpact) @($record.Impact.Id) -CaseSensitive).Count){throw 'Feature-Abhängigkeiten haben sich seit der Vorschau geändert.'}
  $impactById=@{};foreach($entry in $record.Impact){
   if($entry.Id -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,255}$' -or $impactById.ContainsKey([string]$entry.Id) -or $entry.Original -notin 'Enabled','Disabled','DisabledWithPayloadRemoved'){throw 'Auswirkungssicherung ungültig.'}
   $impactById[[string]$entry.Id]=[string]$entry.Original
  }
  foreach($entry in $record.Items){if(-not $impactById.ContainsKey([string]$entry.Id) -or $impactById[[string]$entry.Id] -cne [string]$entry.Original){throw 'Gesicherte Ausgangswerte stimmen nicht überein.'}}
  $currentStates=Get-TGFFeatureImpactStates -Record $record
  $currentRows=@(foreach($entry in $record.Impact){[pscustomobject]@{Id=$entry.Id;Original=$currentStates[[string]$entry.Id]}})
  if((Get-TGFFeatureImpactToken -Rows $currentRows) -cne $ExpectedImpact){throw 'Feature-Auswirkungen haben sich seit der Vorschau geändert.'}
  foreach($entry in $record.Impact){
   $now=$currentStates[[string]$entry.Id]
   if($entry.Original -ne 'Enabled' -and $now -eq 'Enabled' -and $entry.Id -notin @($record.OwnedSelected) -and $entry.Id -notin @($record.OwnedImplicit)){throw "Feature $($entry.Id) wurde nicht durch einen bestätigten eigenen DISM-Schritt aktiviert; Fortsetzung gestoppt."}
   if($now -notin 'Enabled','Disabled','DisabledWithPayloadRemoved'){throw 'Neustart oder fremde Änderung steht noch aus.'}
   if($entry.Original -eq 'Enabled' -and $now -ne 'Enabled'){throw 'Ein zuvor aktives Feature wurde zwischenzeitlich geändert.'}
  }
  if($Source){
   $folder=Get-Item -LiteralPath $Source -Force -ErrorAction Stop
   if(-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Gespeicherte .NET-Quelle ist nicht verfügbar.'}
   $drive=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($folder.FullName));if($drive.DriveType -notin 'Fixed','CDRom'){throw 'Gespeicherte .NET-Quelle ist nicht lokal.'}
  }
  $states=@(foreach($id in $Ids){[pscustomobject]@{Id=$id;State=(Read-TGFFeatureState $id)}})
  if(@($states|Where-Object State -in 'EnablePending','DisablePending').Count){throw 'Windows-Neustart steht noch aus.'}
  $details=[Collections.Generic.List[object]]::new();$processedIds=[Collections.Generic.List[string]]::new()
  $sourceRows=@{};foreach($row in $record.Impact){$sourceRows[[string]$row.Id]=[string]$row.Original}
  $explicitIds=@($record.Items.Id);$observedOwned=@($record.OwnedImplicit);$selectedOwned=@($record.OwnedSelected)
  foreach($entry in $record.Items){
   $state=Read-TGFFeatureState $entry.Id
   foreach($row in $record.Impact){
    if($row.Id -notin $record.Items.Id -and $row.Original -ne 'Enabled' -and (Read-TGFFeatureState $row.Id) -in 'Enabled','EnablePending' -and $row.Id -notin @($record.OwnedImplicit)){throw "Zwischenzeitlich fremd aktiviertes Feature $($row.Id); Fortsetzung gestoppt."}
   }
   if($state -eq 'Enabled'){if($entry.Id -notin @($record.OwnedSelected)){throw "Feature $($entry.Id) wurde nicht durch einen bestätigten TGF-Schritt aktiviert; Fortsetzung gestoppt."};$processedIds.Add([string]$entry.Id);continue}
   if($state -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Featurestatus ist für Fortsetzung nicht eindeutig.'}
   foreach($parent in @(Get-TGFFeatureParents -Id $entry.Id)){if((Read-TGFFeatureState $parent) -ne 'Enabled'){throw "Elternfunktion $parent ist nicht aktiv; Fortsetzung gestoppt."}}
   $arguments=@{Online=$true;FeatureName=$entry.Id;NoRestart=$true;ErrorAction='Stop'}
   if($entry.Id -eq 'NetFx3' -and $Source){$arguments.Source=$Source;$arguments.LimitAccess=$true}
   $beforeStep=Get-TGFFeatureImpactStates -Record $record
   foreach($row in $record.Impact){if($row.Id -notin $explicitIds -and $sourceRows[[string]$row.Id] -ne 'Enabled' -and $beforeStep[[string]$row.Id] -in 'Enabled','EnablePending' -and $row.Id -notin $observedOwned){throw "Zwischenzeitlich fremd aktiviertes Feature $($row.Id); Fortsetzung gestoppt."}}
   foreach($target in $record.Items){if($target.Id -notin $processedIds -and $beforeStep[[string]$target.Id] -ne $target.Original){throw "Ausgewähltes Feature $($target.Id) wurde zwischenzeitlich verändert; Fortsetzung gestoppt."}}
   try{$result=Enable-WindowsOptionalFeature @arguments;$after=Read-TGFFeatureState $entry.Id
    $observed=@(Get-TGFFeatureObservedImplicit -Record $record -Before $beforeStep)
   $selectedObserved=@(foreach($row in $record.Items){$afterState=Read-TGFFeatureState $row.Id;if($beforeStep[[string]$row.Id] -in 'Disabled','DisabledWithPayloadRemoved' -and $afterState -in 'Enabled','EnablePending'){[string]$row.Id}})

    Set-TGFFeatureSnapshotPhase -Phase ApplyPending -AddImplicit $observed -AddSelected $selectedObserved
    $record=Read-TGFFeatureSnapshot
    $observedOwned=@($record.OwnedImplicit);$selectedOwned=@($record.OwnedSelected)
   }
   catch{return @{Success=$false;Message=('Fortsetzung fehlgeschlagen; Sicherung bleibt erhalten. '+$_.Exception.Message);RestartNeeded=$false;Details=$details.ToArray()}}
   $details.Add([pscustomobject]@{Id=$entry.Id;State=$after})
   $processedIds.Add([string]$entry.Id)
   if($after -eq 'EnablePending' -or $result.RestartNeeded){return @{Success=$true;Message='Fortsetzung teilweise ausgeführt. Neustart erforderlich; danach erneut fortsetzen.';RestartNeeded=$true;Details=$details.ToArray()}}
   if($after -ne 'Enabled'){return @{Success=$false;Message='Fortsetzung nicht bestätigt; Sicherung bleibt erhalten.';RestartNeeded=$false;Details=$details.ToArray()}}
  }
  Set-TGFFeatureSnapshotPhase -Phase Applied
  return @{Success=$true;Message='Gesicherte Auswahl aktiviert. Sicherung bleibt für die Rücknahme erhalten.';RestartNeeded=$false;Details=$details.ToArray()}
 }
 if($Continue){throw 'Keine fortsetzbare Sicherung vorhanden.'}
 $rows=@(Get-TGFFeaturePreview -Ids $Ids -Source $sourceToken)
 if($Source){
  if($Ids -notcontains 'NetFx3'){throw 'Eine Quelle ist nur für .NET Framework 3.5 zulässig.'}
  $item=Get-Item -LiteralPath $Source -Force -ErrorAction Stop
  if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Bitte einen regulären lokalen sources\sxs-Ordner auswählen.'}
  $drive=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($item.FullName))
  if($drive.DriveType -notin 'Fixed','CDRom'){throw 'Die .NET-Quelle muss auf einem lokalen Datenträger liegen.'}
  $Source=$item.FullName
 }
 foreach($row in $rows){if($row.Id -eq 'NetFx3' -and $row.State -eq 'DisabledWithPayloadRemoved' -and $sourceToken){$row.Ready=$true;$row.Message=if($UseWindowsUpdate){'Windows Update ist als .NET-Quelle gewählt; Richtlinien und Netzwerk können den Download blockieren.'}else{'Lokale .NET-Quelle ausgewählt. Sie muss zur Windows-Version passen; keine Onlinequelle wird verwendet.'}}}
 if(@($rows|Where-Object {-not $_.Ready}).Count){throw 'Mindestens eine Funktion oder Abhängigkeit ist nicht bereit.'}
 $impact=@(Get-TGFFeatureImpactSnapshot -Ids $Ids)
 if($ExpectedImpact -and (Get-TGFFeatureImpactToken -Rows $impact) -cne $ExpectedImpact){throw 'Feature-Auswirkungen haben sich seit der Vorschau geändert. Bitte erneut prüfen.'}
 $changes=@($rows|Where-Object State -ne 'Enabled')
 if(-not $changes.Count){return @{Success=$true;Message='Alle ausgewählten Funktionen sind bereits aktiviert.';RestartNeeded=$false;Details=@()}}
 foreach($r in $rows){if((Read-TGFFeatureState $r.Id) -ne $r.State){throw 'Featurestatus wurde zwischenzeitlich geändert.'}}
 $record=@{Version=1;CreatedAt=(Get-Date).ToString('o');Phase='ApplyPending';OwnedImplicit=@();OwnedSelected=@();Items=@($changes|ForEach-Object {@{Id=$_.Id;Original=$_.State}});Selection=@($Ids);Source=$sourceToken;Impact=@($impact|ForEach-Object {@{Id=$_.Id;Original=$_.Original}})}
 if($OwnerKey){$record.OwnerKey=$OwnerKey;$record.OwnerOption=$OwnerOption;$record.Selection=@($Ids)}
 foreach($impactEntry in $impact){if((Read-TGFFeatureState $impactEntry.Id) -ne $impactEntry.Original){throw 'Auswirkungsbereich wurde zwischenzeitlich geändert.'}}
 Write-TGFFeatureSnapshot $record
 $details=[Collections.Generic.List[object]]::new();$restart=$false
 try{
  # Resolve real parent order without silently enabling an unselected feature.
  $remaining=@($changes);$ordered=[Collections.Generic.List[object]]::new()
  while($remaining.Count){
   $ready=@($remaining|Where-Object { $row=$_; @($row.Dependencies|Where-Object { $_.Id -in $remaining.Id }).Count -eq 0 })
   if(!$ready.Count){throw 'Feature-Abhängigkeiten sind zyklisch oder nicht eindeutig.'}
   foreach($row in $ready){$ordered.Add($row)}
   $remaining=@($remaining|Where-Object {$_.Id -notin $ready.Id})
  }
  $record=Read-TGFFeatureSnapshot
  $sourceRows=@{};foreach($row in $record.Impact){$sourceRows[[string]$row.Id]=[string]$row.Original}
  $explicitIds=@($record.Items.Id);$observedOwned=@($record.OwnedImplicit);$selectedOwned=@($record.OwnedSelected)
  foreach($entry in $ordered){
   $fresh=Read-TGFFeatureState $entry.Id
   if($fresh -in 'Enabled','EnablePending' -and $entry.Id -in $selectedOwned -and @($entry.Dependencies|Where-Object {$_.Id -in $details.Id}).Count){
    if($fresh -eq 'EnablePending'){$restart=$true}
    $details.Add([pscustomobject]@{Id=$entry.Id;State=$fresh})
    continue
   }
   if($fresh -ne $entry.State){throw "$($entry.Id): Zustand hat sich geändert."}
   foreach($dep in $entry.Dependencies){
    $parentState=Read-TGFFeatureState $dep.Id
    if($parentState -eq 'EnablePending'){$restart=$true;throw "$($entry.Id): Elternfunktion $($dep.Id) benötigt zuerst einen Neustart."}
    if($parentState -ne 'Enabled'){throw "$($entry.Id): Abhängigkeit $($dep.Id) nicht aktiv."}
   }
   $arguments=@{Online=$true;FeatureName=$entry.Id;NoRestart=$true;ErrorAction='Stop'}
   if($entry.Id -eq 'NetFx3' -and $Source){$arguments.Source=$Source;$arguments.LimitAccess=$true}
   $beforeStep=Get-TGFFeatureImpactStates -Record $record
   foreach($row in $record.Impact){if($row.Id -notin $explicitIds -and $sourceRows[[string]$row.Id] -ne 'Enabled' -and $beforeStep[[string]$row.Id] -in 'Enabled','EnablePending' -and $row.Id -notin $observedOwned){throw "Zwischenzeitlich fremd aktiviertes Feature $($row.Id); Fortsetzung gestoppt."}}
   foreach($target in $record.Items){$knownImplicit=$target.Id -in @($selectedOwned) -and $beforeStep[[string]$target.Id] -in 'Enabled','EnablePending';if($target.Id -notin @($details.Id) -and $beforeStep[[string]$target.Id] -ne $target.Original -and -not $knownImplicit){throw "Ausgewähltes Feature $($target.Id) wurde zwischenzeitlich verändert; Aktivierung gestoppt."}}
   $result=Enable-WindowsOptionalFeature @arguments
   $observed=@(Get-TGFFeatureObservedImplicit -Record $record -Before $beforeStep)
   $selectedObserved=@(foreach($row in $record.Items){$afterState=Read-TGFFeatureState $row.Id;if($beforeStep[[string]$row.Id] -in 'Disabled','DisabledWithPayloadRemoved' -and $afterState -in 'Enabled','EnablePending'){[string]$row.Id}})
   Set-TGFFeatureSnapshotPhase -Phase ApplyPending -AddImplicit $observed -AddSelected $selectedObserved
   $record=Read-TGFFeatureSnapshot
   $observedOwned=@($record.OwnedImplicit);$selectedOwned=@($record.OwnedSelected)
   $after=Read-TGFFeatureState $entry.Id
   if($after -notin 'Enabled','EnablePending'){throw "$($entry.Id): Aktivierung nicht bestätigt."}
   if($after -eq 'EnablePending' -or $result.RestartNeeded){$restart=$true}
   $details.Add([pscustomobject]@{Id=$entry.Id;State=$after})
  }
  if(-not $restart){Set-TGFFeatureSnapshotPhase -Phase Applied}
  return @{Success=$true;Message='Funktionen aktiviert. Die Sicherung bleibt zur Rücknahme erhalten.';RestartNeeded=$restart;Details=$details.ToArray()}
 }catch{
  $failure=$_.Exception.Message;$released=$false
  try{
   $same=$true
   foreach($item in $record.Impact){if((Read-TGFFeatureState $item.Id) -ne $item.Original){$same=$false;break}}
   if($same){
    $saved=Read-TGFFeatureSnapshot
    if($saved.CreatedAt -cne $record.CreatedAt -or $saved.OwnerKey -cne $record.OwnerKey -or $saved.OwnerOption -cne $record.OwnerOption -or @($saved.Items).Count -ne @($record.Items).Count){throw 'Sicherung hat sich geändert.'}
    if($record.OwnerKey -and ($saved.Selection -isnot [array] -or $saved.Selection.Count -ne $record.Selection.Count -or @(Compare-Object @($saved.Selection) @($record.Selection) -CaseSensitive).Count)){throw 'Sicherungsauswahl hat sich geändert.'}
    foreach($item in $record.Items){$match=@($saved.Items|Where-Object {$_.Id -ceq $item.Id -and $_.Original -ceq $item.Original});if($match.Count -ne 1){throw 'Sicherung hat sich geändert.'}}
    Remove-Item -LiteralPath $script:TGFFeatureJournal -ErrorAction Stop;$released=$true
   }
  }catch{}
  $note=if($released){'Keine Feature-Änderung festgestellt; die eigene Sicherung wurde freigegeben.'}else{'Sicherung bleibt erhalten.'}
  return @{Success=$false;Message=("Vorgang unvollständig. $note "+$failure);RestartNeeded=$restart;Details=$details.ToArray()}
 }
}
function Set-TGFFeatureSnapshotPhase {
 param([ValidateSet('ApplyPending','Applied','UndoPending')][string]$Phase,[string[]]$AddImplicit=@(),[string[]]$AddSelected=@())
 $file=$script:TGFFeatureJournal
 $item=Get-Item -LiteralPath $file -Force -ErrorAction Stop
 if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Feature-Sicherung ist eine Verknüpfung.'}
 $oldHash=(Get-FileHash -LiteralPath $file -Algorithm SHA256 -ErrorAction Stop).Hash
 $record=Read-TGFFeatureSnapshot
 if(-not $record.PSObject.Properties['Phase']){$record|Add-Member -NotePropertyName Phase -NotePropertyValue $Phase}else{$record.Phase=$Phase}
 $owned=@($record.OwnedImplicit)+@($AddImplicit)|Where-Object {$_}|Sort-Object -Unique
 if(-not $record.PSObject.Properties['OwnedImplicit']){$record|Add-Member -NotePropertyName OwnedImplicit -NotePropertyValue @($owned)}else{$record.OwnedImplicit=@($owned)}
 $selected=@($record.OwnedSelected)+@($AddSelected)|Where-Object {$_}|Sort-Object -Unique
 if(-not $record.PSObject.Properties['OwnedSelected']){$record|Add-Member -NotePropertyName OwnedSelected -NotePropertyValue @($selected)}else{$record.OwnedSelected=@($selected)}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Depth 10 -Compress))
 $temp=$file+'.'+[guid]::NewGuid().ToString('N')+'.tmp';$previous=$temp+'.previous'
 try{
  $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
  if((Get-FileHash -LiteralPath $file -Algorithm SHA256 -ErrorAction Stop).Hash -cne $oldHash){throw 'Feature-Sicherung wurde zwischenzeitlich geändert.'}
  [IO.File]::Replace($temp,$file,$previous)
  if((Get-FileHash -LiteralPath $previous -Algorithm SHA256 -ErrorAction Stop).Hash -cne $oldHash){throw "Vorherige Feature-Sicherung weicht ab: $previous"}
  Remove-Item -LiteralPath $previous -ErrorAction Stop
 }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -ErrorAction Stop}}
}
function Get-TGFFeatureObservedImplicit {
 param($Record,[hashtable]$Before)
 $post=Get-TGFFeatureImpactStates -Record $Record
 $observed=@(foreach($row in $Record.Impact){
  if($row.Id -in $Record.Items.Id -or $row.Original -eq 'Enabled'){continue}
  if(-not $Before.ContainsKey([string]$row.Id)){throw 'Vorheriger Featurestatus fehlt.'}
  $after=$post[[string]$row.Id]
  if($Before[[string]$row.Id] -in 'Disabled','DisabledWithPayloadRemoved' -and $after -in 'Enabled','EnablePending'){[string]$row.Id}
 })
 return $observed
}
function Get-TGFFeatureImpactStates {
 param($Record)
 # Take one consistent DISM inventory for a multi-component action. Never share it across writes.
 $wanted=@($Record.Impact|ForEach-Object {[string]$_.Id})
 $result=@{}
 if($wanted.Count -le 1){foreach($id in $wanted){$result[$id]=Read-TGFFeatureState $id};return $result}
 foreach($feature in @(Get-WindowsOptionalFeature -Online -ErrorAction Stop)){
  $id=[string]$feature.FeatureName
  if($id -notin $wanted){continue}
  # The DISM Disabled enum can have numeric value zero.
  if($result.ContainsKey($id) -or [string]::IsNullOrWhiteSpace([string]$feature.State)){throw "Ungültiger oder doppelter Featurestatus für $id."}
  $result[$id]=[string]$feature.State
 }
 if($result.Count -ne $wanted.Count){throw 'DISM-Auswirkungsbereich nicht vollständig.'}
 return $result
}
function Read-TGFFeatureSnapshot {
 $record=Get-Content -LiteralPath $script:TGFFeatureJournal -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($record.Version -ne 1 -or $record.Items -isnot [array] -or -not $record.Items.Count){throw 'Sicherung ungültig.'}
 Assert-TGFFeatureIds @($record.Items|ForEach-Object {[string]$_.Id})
 return $record
}
function Initialize-TGFFeatureParentApi {
 if(-not ('TGF.FeatureParents' -as [type])){
  Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
namespace TGF {
 public static class FeatureParents {
  [StructLayout(LayoutKind.Sequential, Pack=1)] struct Feature { public IntPtr Name; public int State; }
  [DllImport("DismApi.dll", CharSet=CharSet.Unicode)] static extern int DismInitialize(int level,string log,string scratch);
  [DllImport("DismApi.dll", CharSet=CharSet.Unicode)] static extern int DismOpenSession(string image,string windows,string drive,out uint session);
  [DllImport("DismApi.dll")] static extern int DismCloseSession(uint session);
  [DllImport("DismApi.dll")] static extern int DismShutdown();
  [DllImport("DismApi.dll", CharSet=CharSet.Unicode)] static extern int DismGetFeatures(uint session,string identifier,int kind,out IntPtr items,out uint count);
  [DllImport("DismApi.dll", CharSet=CharSet.Unicode)] static extern int DismGetFeatureParent(uint session,string name,string identifier,int kind,out IntPtr items,out uint count);
  [DllImport("DismApi.dll")] static extern int DismDelete(IntPtr items);
  static void Check(int hr,string op) { if(hr != 0) throw new InvalidOperationException(op+" (HRESULT 0x"+unchecked((uint)hr).ToString("X8")+")"); }
  static Feature[] Read(IntPtr ptr,uint count) { if(count>100000 || (count>0 && ptr==IntPtr.Zero)) throw new InvalidOperationException("Ungültige DISM-Featureliste."); var rows=new Feature[count]; int size=Marshal.SizeOf(typeof(Feature)); for(int i=0;i<rows.Length;i++) rows[i]=(Feature)Marshal.PtrToStructure(IntPtr.Add(ptr,i*size),typeof(Feature)); return rows; }
  public static string[] GetParents(string feature) {
   uint session=0; bool initialized=false,opened=false; IntPtr parents=IntPtr.Zero;
   try {
    Check(DismInitialize(0,null,null),"DISM-Initialisierung nicht möglich"); initialized=true;
    Check(DismOpenSession("DISM_{53BFAE52-B167-4E2F-A258-0A37B57FF845}",null,null,out session),"DISM-Sitzung nicht möglich"); opened=true;
    uint count; Check(DismGetFeatureParent(session,feature,null,0,out parents,out count),"Elternfunktion nicht lesbar: "+feature);
    var names=new List<string>(); foreach(var item in Read(parents,count)){string name=Marshal.PtrToStringUni(item.Name);if(String.IsNullOrEmpty(name))throw new InvalidOperationException("Elternfunktion ohne Namen.");names.Add(name);}
    return names.ToArray();
   } finally { if(parents!=IntPtr.Zero)DismDelete(parents);if(opened)DismCloseSession(session);if(initialized)DismShutdown(); }
  }
  public static string[] GetImpact(string[] roots) {
   var selected=new HashSet<string>(roots,StringComparer.OrdinalIgnoreCase); var changed=true;
   uint session=0; bool initialized=false,opened=false; IntPtr list=IntPtr.Zero;
   try {
    Check(DismInitialize(0,null,null),"DISM-Initialisierung nicht möglich");initialized=true;
    Check(DismOpenSession("DISM_{53BFAE52-B167-4E2F-A258-0A37B57FF845}",null,null,out session),"DISM-Sitzung nicht möglich");opened=true;
    uint count;Check(DismGetFeatures(session,null,0,out list,out count),"Featureliste nicht lesbar");var all=Read(list,count);
    var names=new HashSet<string>(StringComparer.OrdinalIgnoreCase);var parentsByChild=new Dictionary<string,string[]>(StringComparer.OrdinalIgnoreCase);
    foreach(var item in all){
     string child=Marshal.PtrToStringUni(item.Name);if(String.IsNullOrEmpty(child) || !names.Add(child))throw new InvalidOperationException("Featureliste ist nicht eindeutig.");
     IntPtr ptr=IntPtr.Zero;try{uint n;Check(DismGetFeatureParent(session,child,null,0,out ptr,out n),"Elternfunktion nicht lesbar: "+child);var parents=new List<string>();foreach(var parent in Read(ptr,n)){string name=Marshal.PtrToStringUni(parent.Name);if(String.IsNullOrEmpty(name))throw new InvalidOperationException("Elternfunktion ohne Namen.");parents.Add(name);}parentsByChild.Add(child,parents.ToArray());}finally{if(ptr!=IntPtr.Zero)DismDelete(ptr);}
    }
    foreach(string root in roots)if(!names.Contains(root))throw new InvalidOperationException("Feature nicht in DISM-Liste: "+root);
    while(changed){changed=false;foreach(var row in parentsByChild){if(selected.Contains(row.Key))continue;foreach(string parent in row.Value)if(selected.Contains(parent)){selected.Add(row.Key);changed=true;break;}}}
    return new List<string>(selected).ToArray();
   } finally {if(list!=IntPtr.Zero)DismDelete(list);if(opened)DismCloseSession(session);if(initialized)DismShutdown();}
  }
  public static string[] GetBlockers(string[] owned) {
   var set=new HashSet<string>(owned,StringComparer.OrdinalIgnoreCase); var blocked=new List<string>(); uint session=0; bool initialized=false,opened=false; IntPtr list=IntPtr.Zero;
   try {
    Check(DismInitialize(0,null,null),"DISM-Initialisierung nicht möglich"); initialized=true;
    Check(DismOpenSession("DISM_{53BFAE52-B167-4E2F-A258-0A37B57FF845}",null,null,out session),"DISM-Sitzung nicht möglich"); opened=true;
    uint count; Check(DismGetFeatures(session,null,0,out list,out count),"Featureliste nicht lesbar"); var all=Read(list,count);
    foreach(var item in all) {
     string child=Marshal.PtrToStringUni(item.Name); if(String.IsNullOrEmpty(child)) throw new InvalidOperationException("Feature ohne Namen.");
     if(set.Contains(child) || (item.State!=1 && item.State!=4 && item.State!=5 && item.State!=7)) continue;
     IntPtr parents=IntPtr.Zero; try { uint n; Check(DismGetFeatureParent(session,child,null,0,out parents,out n),"Elternfunktion nicht lesbar: "+child); foreach(var parent in Read(parents,n)) { string name=Marshal.PtrToStringUni(parent.Name); if(String.IsNullOrEmpty(name)) throw new InvalidOperationException("Elternfunktion ohne Namen."); if(set.Contains(name)){blocked.Add(child+" → "+name); break;} } } finally { if(parents!=IntPtr.Zero) DismDelete(parents); }
    }
    return blocked.ToArray();
   } finally { if(list!=IntPtr.Zero) DismDelete(list); if(opened) DismCloseSession(session); if(initialized) DismShutdown(); }
  }
 }
}
'@ -ErrorAction Stop
 }
}
function Get-TGFFeatureParents {
 param([string]$Id)
 Initialize-TGFFeatureParentApi
 return @([TGF.FeatureParents]::GetParents($Id))
}
function Get-TGFFeatureImpact {
 param([string[]]$Ids)
 Assert-TGFFeatureIds $Ids
 Initialize-TGFFeatureParentApi
 return @([TGF.FeatureParents]::GetImpact($Ids)|Sort-Object -Unique)
}
function Get-TGFFeatureImpactSnapshot {
 param([string[]]$Ids)
 $names=@(Get-TGFFeatureImpact -Ids $Ids)
 if(-not $names.Count -or @($Ids|Where-Object {$_ -notin $names}).Count){throw 'DISM-Auswirkungsbereich nicht vollständig.'}
 $states=Get-TGFFeatureImpactStates -Record @{Impact=@(foreach($name in $names){@{Id=$name}})}
 $seen=@{};$rows=@(foreach($name in $names){
  if($name -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,255}$' -or $seen.ContainsKey($name)){throw 'DISM-Featureliste enthält ungültige oder doppelte Einträge.'}
  $seen[$name]=$true;$state=$states[$name]
  if($state -notin 'Enabled','Disabled','DisabledWithPayloadRemoved'){throw "Feature $name befindet sich im unklaren oder ausstehenden Zustand $state."}
  [pscustomobject]@{Id=$name;Original=$state}
 })
 return $rows
}
function Get-TGFFeatureImpactToken {
 param([array]$Rows)
 $parts=@($Rows|Sort-Object Id|ForEach-Object {$_.Id+'='+$_.Original})
 $bytes=[Text.Encoding]::UTF8.GetBytes(($parts -join "`n"));$hash=[Security.Cryptography.SHA256]::Create()
 try{([BitConverter]::ToString($hash.ComputeHash($bytes))).Replace('-','')}finally{$hash.Dispose()}
}
function Get-TGFFeatureRecoveryPreview {
 [CmdletBinding()]param([string[]]$NfsSelection,[string[]]$OwnedSelection,[string]$OwnerKey='',[string]$OwnerOption='')
 $record=Read-TGFFeatureSnapshot
 if(-not $record.Impact){
  $result=Undo-TGFFeatureSelection -NfsSelection $NfsSelection -OwnedSelection $OwnedSelection -OwnerKey $OwnerKey -OwnerOption $OwnerOption -PreviewOnly
  return [pscustomobject]@{Rows=@();ImpactToken='';UndoInfo=$result.Message;NeedsImplicitApproval=[bool]$result.NeedsImplicitApproval;ImplicitToken=$result.ImplicitToken}
 }
 $selection=if($record.Selection){@($record.Selection)}else{@($record.Items.Id)}
 $rows=@(Get-TGFFeatureImpactSnapshot -Ids $selection)
 $token=Get-TGFFeatureImpactToken -Rows $rows
 $result=Undo-TGFFeatureSelection -NfsSelection $NfsSelection -OwnedSelection $OwnedSelection -OwnerKey $OwnerKey -OwnerOption $OwnerOption -ExpectedImpact $token -PreviewOnly
 return [pscustomobject]@{Rows=$rows;ImpactToken=$token;UndoInfo=$result.Message;NeedsImplicitApproval=[bool]$result.NeedsImplicitApproval;ImplicitToken=$result.ImplicitToken}
}
function Get-TGFFeatureImpactPreview {
 param([string[]]$Ids)
 @(Get-TGFFeatureImpactSnapshot -Ids $Ids|Where-Object {$_.Id -notin $Ids}|ForEach-Object {[pscustomobject]@{Id=$_.Id;State=$_.Original;Message='Kann durch Windows mitaktiviert werden; Ausgangszustand wird vorab gesichert.'}})
}
function Assert-TGFNoUnownedFeatureDependents {
 param([string[]]$OwnedIds)
 Initialize-TGFFeatureParentApi
 $blockers=@([TGF.FeatureParents]::GetBlockers($OwnedIds))
 if($blockers.Count){throw ('Aktive fremde Feature-Abhängigkeiten: '+($blockers -join ', ')+'. Sicherung bleibt erhalten.')}
}
function Undo-TGFFeatureSelection {
 [CmdletBinding()]param([switch]$Confirmed,[string[]]$NfsSelection,[string[]]$OwnedSelection,[string]$OwnerKey='',[string]$OwnerOption='',[switch]$Serialized,[switch]$ApproveImplicit,[string]$ExpectedImplicit='',[string]$ExpectedImpact='',[switch]$PreviewOnly)
 if(-not $Confirmed -and -not $PreviewOnly){throw 'Bestätigung erforderlich.'}
 if(-not $Serialized){
  if(-not (Get-Command Invoke-TGFSerialized -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
  return Invoke-TGFSerialized {Undo-TGFFeatureSelection -Confirmed:$Confirmed -NfsSelection $NfsSelection -OwnedSelection $OwnedSelection -OwnerKey $OwnerKey -OwnerOption $OwnerOption -ApproveImplicit:$ApproveImplicit -ExpectedImplicit $ExpectedImplicit -ExpectedImpact $ExpectedImpact -PreviewOnly:$PreviewOnly -Serialized}
 }
 $record=Read-TGFFeatureSnapshot
 $ids=@($record.Items|ForEach-Object {[string]$_.Id})
 $allowed=if($record.Impact -is [array]){@($ids)}else{@('NetFx3','Printing-PrintToPDFServices-Features')}
 if($record.OwnerKey -and -not $OwnedSelection){throw 'Diese Sicherung gehört zu einer bestimmten Auswahl unter Windows-Aktionen. Dort zurücknehmen.'}
 if($OwnedSelection){
  Assert-TGFFeatureIds $OwnedSelection
  if($OwnerKey -cnotin 'WPFFeatureInstall','WPFFeaturenfs' -or !$OwnerOption -or $record.OwnerKey -cne $OwnerKey -or $record.OwnerOption -cne $OwnerOption -or $record.Selection -isnot [array] -or $record.Selection.Count -ne $OwnedSelection.Count -or @(Compare-Object @($record.Selection) @($OwnedSelection) -CaseSensitive).Count){throw 'Sicherung gehört nicht zu dieser Auswahl.'}
  $allowed=@($OwnedSelection)
 }
 if($NfsSelection){
  Assert-TGFFeatureIds $NfsSelection
  $allowed=@($NfsSelection|Where-Object {$_ -in 'ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure','NFS-Administration'})
  if($allowed.Count -ne $NfsSelection.Count){throw 'Ungültige NFS-Auswahl.'}
 }
 $impact=@()
 if($record.Impact){
  if($record.Impact -isnot [array] -or $record.Impact.Count -gt 10000){throw 'Auswirkungssicherung ungültig.'}
  $currentImpact=@(Get-TGFFeatureImpact -Ids $(if($record.Selection){@($record.Selection)}else{@($ids)}))
  $seen=@{};foreach($item in $record.Impact){
   if($item.Id -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,255}$' -or $seen.ContainsKey([string]$item.Id) -or $item.Id -notin $currentImpact -or $item.Original -notin 'Enabled','Disabled','DisabledWithPayloadRemoved'){throw 'Auswirkungssicherung ungültig oder Windows-Abhängigkeiten verändert.'}
   $seen[[string]$item.Id]=$true
  }
  if($seen.Count -ne $currentImpact.Count){throw 'Auswirkungsbereich hat sich geändert. Sicherung bleibt erhalten.'}
  if(-not $ExpectedImpact){throw 'Rücknahme erfordert eine aktuelle Vorschau der Feature-Auswirkungen.'}
  $currentStates=Get-TGFFeatureImpactStates -Record $record
  $currentRows=@(foreach($row in $record.Impact){[pscustomobject]@{Id=$row.Id;Original=$currentStates[[string]$row.Id]}})
  if((Get-TGFFeatureImpactToken -Rows $currentRows) -cne $ExpectedImpact){throw 'Feature-Auswirkungen haben sich seit der Rücknahmevorschau geändert.'}
  foreach($entry in $record.Items){$matching=@($record.Impact|Where-Object {$_.Id -ceq $entry.Id -and $_.Original -ceq $entry.Original});if($matching.Count -ne 1){throw 'Gesicherte Ausgangswerte stimmen nicht überein.'}}
  $explicit=@($ids)
  foreach($entry in $record.Items){$now=$currentStates[[string]$entry.Id];if($now -eq 'Enabled' -and $entry.Id -notin @($record.OwnedSelected)){throw "Feature $($entry.Id) wurde nicht unmittelbar nach eigenem DISM-Schritt gesichert; Rücknahme gesperrt."}}
  $impact=@(foreach($item in $record.Impact){
   $now=$currentStates[[string]$item.Id]
   if($now -in 'EnablePending','DisablePending'){throw 'Neustart für eine betroffene Komponente erforderlich; Sicherung bleibt erhalten.'}
   if($item.Original -eq 'Enabled' -and $now -ne 'Enabled'){throw "Vorher aktive Komponente $($item.Id) wurde verändert. Sicherung bleibt erhalten."}
   if($item.Original -ne 'Enabled' -and $now -eq 'Enabled' -and $item.Id -notin $explicit){
    if($item.Id -notin @($record.OwnedImplicit)){throw "Komponente $($item.Id) wurde nicht unmittelbar nach einem eigenen DISM-Schritt als mitaktiviert gesichert. Rücknahme bleibt gesperrt."}
    [pscustomobject]@{Id=[string]$item.Id;Original=[string]$item.Original}
   }
  })
 }
 foreach($entry in $record.Items){
  if($entry.Id -notin $allowed){throw 'Diese Auswahl kann weitere Funktionen beeinflussen. Rücknahme bitte über Windows-Features prüfen.'}
  if($entry.Original -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Ungültiger Ausgangszustand.'}
  $now=Read-TGFFeatureState $entry.Id
  if($now -eq 'DisabledWithPayloadRemoved' -and $entry.Original -eq $now){continue}
  if($now -notin 'Enabled','Disabled'){throw 'Neustart oder fremde Änderung offen. Rücknahme gestoppt.'}
 }
 if($record.Impact){Assert-TGFNoUnownedFeatureDependents -OwnedIds @($ids+@($impact.Id))}elseif($OwnedSelection){Assert-TGFNoUnownedFeatureDependents -OwnedIds $ids}
 # For a parent, an enabled unowned child may depend on it. Refuse ambiguous removal.
 foreach($entry in $record.Items){
  foreach($child in $script:TGFFeatures.Keys){
   if($entry.Id -in $script:TGFFeatures[$child].Requires -and $child -notin @($ids+@($impact.Id))){
    try{$childState=Read-TGFFeatureState $child}catch{throw 'Abhängigkeiten konnten nicht geprüft werden.'}
    if($childState -ne 'Disabled' -and $childState -ne 'DisabledWithPayloadRemoved'){throw "Fremde Abhängigkeit $child ist aktiv."}
   }
  }
 }

 $implicitToken=if($impact.Count){Get-TGFFeatureImpactToken -Rows $impact}else{''}
 if($PreviewOnly){return @{Success=$true;NeedsImplicitApproval=($impact.Count -gt 0);ImplicitToken=$implicitToken;Message=if($impact.Count){'Mitaktivierte Komponenten: '+(($impact|ForEach-Object {$_.Id+' ('+$_.Original+' → Enabled)'}) -join ', ')}else{'Keine zusätzlich mitaktivierten Komponenten festgestellt.'};RestartNeeded=$false;Details=$impact}}
 if($impact.Count -and $ApproveImplicit -and (-not $ExpectedImplicit -or $ExpectedImplicit -cne $implicitToken)){throw 'Die Liste der mitaktivierten Komponenten hat sich seit der Bestätigung geändert. Bitte Rücknahme erneut prüfen.'}
 if($impact.Count -and -not $ApproveImplicit){
  $names=@($impact|ForEach-Object {$_.Id+' ('+$_.Original+' → Enabled)'})
  return @{Success=$false;NeedsImplicitApproval=$true;ImplicitToken=$implicitToken;Message=('Diese vor der Aktivierung deaktivierten Komponenten sind inzwischen aktiv. Nur nach Prüfung und gesonderter Bestätigung zurücknehmen: '+($names -join ', '));RestartNeeded=$false;Details=$impact}
 }
 if($record.Impact){Set-TGFFeatureSnapshotPhase -Phase UndoPending}
 # DISM can disable several members of the same Windows feature package in one call.
 # Only combine the separately approved Hyper-V children with their owned parent.
 if($impact.Count -and $OwnedSelection -and $OwnerOption -cin 'Microsoft-Hyper-V-All','Microsoft-Hyper-V-Tools-All','TGF-NicTeamWizard-HyperV'){
  $batch=@(@($impact.Id)+$ids|Where-Object {$currentStates[$_] -eq 'Enabled'}|Sort-Object -Unique)
  if($batch.Count -gt 1 -and !@($batch|Where-Object {$_ -cnotmatch '^Microsoft-Hyper-V(?:-[A-Za-z0-9-]+)?$'}).Count){
   $before=Get-TGFFeatureImpactStates -Record $record
   foreach($entry in $record.Impact){
    if($before[$entry.Id] -ne $currentStates[$entry.Id]){throw 'Status vor Rücknahme geändert. Erneut prüfen.'}
   }
   Assert-TGFNoUnownedFeatureDependents -OwnedIds $batch
   $disabled=Disable-WindowsOptionalFeature -Online -FeatureName ([string[]]$batch) -NoRestart -ErrorAction Stop
   $verified=Get-TGFFeatureImpactStates -Record $record
   foreach($id in $batch){
    if($verified[$id] -notin 'Disabled','DisablePending','DisabledWithPayloadRemoved'){throw "Rücknahme von $id nicht bestätigt. Sicherung bleibt erhalten."}
   }
   if($disabled.RestartNeeded -or @($batch|Where-Object {$verified[$_] -eq 'DisablePending'}).Count){
    return @{Success=$true;Message='Rücknahme ausstehend. Neustart erforderlich, Sicherung bleibt erhalten.';RestartNeeded=$true;Details=@(foreach($id in $batch){[pscustomobject]@{Id=$id;State=$verified[$id]}})}
   }
   $impact=@()
  }
 }
 if($impact.Count){
  $remaining=@($impact);$depth=[Collections.Generic.List[object]]::new()
  $parentMap=@{}
  foreach($child in $remaining){$parentMap[$child.Id]=@(Get-TGFFeatureParents -Id $child.Id)}
  while($remaining.Count){
   $leaves=@($remaining|Where-Object {$candidate=$_;@($remaining|Where-Object {$candidate.Id -in $parentMap[$_.Id]}).Count -eq 0})
   if(-not $leaves.Count){throw 'Implizite Feature-Abhängigkeiten sind zyklisch oder unklar.'}
   foreach($entry in $leaves){$depth.Add($entry)}
   $remaining=@($remaining|Where-Object {$_.Id -notin $leaves.Id})
  }
  foreach($entry in $depth){
   Assert-TGFNoUnownedFeatureDependents -OwnedIds @($ids+@($impact.Id))
   $r=Disable-WindowsOptionalFeature -Online -FeatureName $entry.Id -NoRestart -ErrorAction Stop
   $after=Read-TGFFeatureState $entry.Id
   if($after -eq 'DisablePending' -or $r.RestartNeeded){return @{Success=$true;Message='Implizite Komponente zurückgenommen. Neustart erforderlich; anschließend Rücknahme erneut fortsetzen.';RestartNeeded=$true;Details=@([pscustomobject]@{Id=$entry.Id;State=$after})}}
   if($after -notin 'Disabled','DisabledWithPayloadRemoved'){throw "Rücknahme von $($entry.Id) nicht bestätigt; Sicherung bleibt erhalten."}
  }
 }
 $restart=$false;$details=[Collections.Generic.List[object]]::new()
 $undoItems=if($OwnedSelection){@($record.Items|Sort-Object @{Expression={[array]::IndexOf($record.Selection,$_.Id)};Descending=$true})}else{@($record.Items|Sort-Object @{Expression={$script:TGFFeatures[$_.Id].Requires.Count};Descending=$true})}
 foreach($entry in $undoItems){
  if($record.Impact){
   $nowMap=Get-TGFFeatureImpactStates -Record $record
   $activeOwned=@(foreach($row in $record.Impact){$now=$nowMap[[string]$row.Id];if($row.Original -ne 'Enabled' -and $now -eq 'Enabled'){
    if($row.Id -in $ids){if($row.Id -notin @($record.OwnedSelected)){throw "Feature $($row.Id) ist nicht als eigene Änderung bestätigt."}}
    elseif($row.Id -notin @($record.OwnedImplicit)){throw "Feature $($row.Id) wurde zwischenzeitlich fremd aktiviert."}
    [string]$row.Id
   }})
   Assert-TGFNoUnownedFeatureDependents -OwnedIds $activeOwned
  }
  $state=Read-TGFFeatureState $entry.Id
  if($state -eq 'Enabled'){
   if(-not $record.Impact -and $OwnedSelection){Assert-TGFNoUnownedFeatureDependents -OwnedIds $ids}
   $result=Disable-WindowsOptionalFeature -Online -FeatureName $entry.Id -NoRestart -ErrorAction Stop
   $state=Read-TGFFeatureState $entry.Id
   if($state -notin 'Disabled','DisabledWithPayloadRemoved','DisablePending'){throw "Rücknahme von $($entry.Id) nicht bestätigt."}
   if($state -eq 'DisablePending' -or $result.RestartNeeded){$restart=$true;$details.Add([pscustomobject]@{Id=$entry.Id;State=$state});break}
  }
  $details.Add([pscustomobject]@{Id=$entry.Id;State=$state})
 }
 if(-not $restart -and $record.Impact){
  foreach($item in $record.Impact){
   $now=Read-TGFFeatureState $item.Id
   if($item.Original -eq 'Enabled' -and $now -ne 'Enabled'){throw 'Vorher aktives Feature nicht mehr aktiv; Sicherung bleibt erhalten.'}
   if($item.Original -ne 'Enabled' -and $now -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Nicht alle betroffenen Features zurückgesetzt; Sicherung bleibt erhalten.'}
   if($item.Original -eq 'Disabled' -and $now -ne 'Disabled'){throw 'Feature-Komponenteninhalt wurde verändert; Sicherung bleibt erhalten.'}
  }
 }
 if(-not $restart -and ($NfsSelection -or $OwnedSelection)){
  foreach($entry in $record.Items){
   $actual=Read-TGFFeatureState $entry.Id;if($entry.Original -eq 'DisabledWithPayloadRemoved'){if($actual -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Feature-Ausgangszustand nicht bestätigt. Sicherung bleibt erhalten.'}}elseif($actual -ne $entry.Original){throw 'Feature-Ausgangszustand nicht bestätigt. Sicherung bleibt erhalten.'}
  }
 }
 if(-not $restart){Remove-Item -LiteralPath $script:TGFFeatureJournal -ErrorAction Stop}
 return @{Success=$true;Message=if($restart){'Rücknahme ausstehend. Neustart erforderlich, Sicherung bleibt erhalten.'}else{'Eigene Feature-Änderungen zurückgenommen. Ein zuvor entfernter Komponenteninhalt kann lokal verbleiben.'};RestartNeeded=$restart;Details=$details.ToArray()}
}
function Complete-TGFFeatureRecovery {
 param([switch]$Confirmed,[switch]$Serialized)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 if(-not $Serialized){
  if(-not (Get-Command Invoke-TGFSerialized -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
  return Invoke-TGFSerialized {Complete-TGFFeatureRecovery -Confirmed -Serialized}
 }
 $record=Get-Content -LiteralPath $script:TGFFeatureJournal -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json
 if($record.Version -ne 1 -or $record.Items -isnot [array] -or -not $record.Items.Count){throw 'Sicherung ungültig.'}
 Assert-TGFFeatureIds @($record.Items|ForEach-Object {[string]$_.Id})
 if($record.Impact){
  if($record.Phase -cnotin 'Applied','UndoPending'){throw 'Aktivierung ist noch ausstehend; erst fortsetzen oder zurücknehmen.'}
  if($record.Impact -isnot [array] -or -not $record.Impact.Count){throw 'Auswirkungssicherung ungültig.'}
  foreach($entry in $record.Impact){
   $state=Read-TGFFeatureState $entry.Id
   if($entry.Original -notin 'Enabled','Disabled','DisabledWithPayloadRemoved'){throw 'Auswirkungssicherung ungültig.'}
   if($entry.Original -eq 'Enabled' -and $state -ne 'Enabled'){throw 'Vorher aktives Feature wurde verändert.'}
   if($entry.Original -eq 'Disabled' -and $state -ne 'Disabled'){throw 'Feature-Komponenteninhalt wurde verändert.'}
   if($entry.Original -eq 'DisabledWithPayloadRemoved' -and $state -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Nicht alle betroffenen Features sind zurückgesetzt.'}
  }
 }
 foreach($entry in $record.Items){
  if($entry.Original -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Ungültiger Ausgangszustand.'}
  $actual=Read-TGFFeatureState $entry.Id
  if($entry.Original -eq 'DisabledWithPayloadRemoved'){if($actual -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Nicht alle Ausgangszustände sind wiederhergestellt.'}}elseif($actual -ne $entry.Original){throw 'Nicht alle Ausgangszustände sind wiederhergestellt.'}
 }
 Remove-Item -LiteralPath $script:TGFFeatureJournal -ErrorAction Stop
 @{Success=$true;Message='Ausgangszustände bestätigt. Sicherung abgeschlossen.';RestartNeeded=$false}
}
