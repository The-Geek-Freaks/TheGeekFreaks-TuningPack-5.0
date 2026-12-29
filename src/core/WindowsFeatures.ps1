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
function Get-TGFFeaturePreview {
 param([Parameter(Mandatory)][string[]]$Ids)
 Assert-TGFFeatureIds $Ids
 $rows=@(foreach($id in $Ids){
  try {
   $state=Read-TGFFeatureState $id
   $parents=@(foreach($parent in $script:TGFFeatures[$id].Requires){
    try {$s=Read-TGFFeatureState $parent;[pscustomobject]@{Id=$parent;State=$s}}
    catch {[pscustomobject]@{Id=$parent;State='Unknown'}}
   })
   $blocked=@($parents|Where-Object {$_.State -ne 'Enabled' -and $_.Id -notin $Ids})
   $invalid=@($parents|Where-Object {$_.State -notin 'Enabled','Disabled'})
   $ready=($state -in 'Enabled','Disabled' -and -not $blocked.Count -and -not $invalid.Count)
   $message=if($state -eq 'DisabledWithPayloadRemoved'){'Komponenteninhalt fehlt. Quelle in Windows bereitstellen; automatische Aktivierung ist hier gesperrt.'}elseif($state -in 'EnablePending','DisablePending'){'Ausstehender Neustart. Keine weitere Änderung.'}elseif(-not $ready){'Abhängigkeit oder Zustand nicht bereit.'}elseif($state -eq 'Enabled'){'Bereits aktiviert.'}else{'Aktivierung geplant.'}
   if($id -eq 'Microsoft-Windows-Subsystem-Linux'){
    $vm=try{Read-TGFFeatureState 'VirtualMachinePlatform'}catch{'Unknown'}
    $message+=' '+(Get-TGFWSLPackageVersion)+' Für WSL 2 wird zusätzlich die Plattform für virtuelle Computer benötigt. Status: '+$vm+'. WSL 1 benötigt diese Plattform nicht zwingend.'
   }
   if($id -like '*NFS*'){$message+=' Gilt für den Windows-NFS-Client. Authentifizierung und Benutzerzuordnung bleiben unverändert.'}
   if($id -eq 'HypervisorPlatform'){$message+=' Anwendungen und Hardware müssen den Windows-Hypervisor unterstützen.'}
   if($id -eq 'Microsoft-Hyper-V-Tools-All'){$message+=' Verfügbarkeit und weitere erforderliche Komponenten hängen von Windows-Edition und Verwaltungsziel ab.'}
   [pscustomobject]@{Id=$id;Name=$script:TGFFeatures[$id].Name;State=$state;Dependencies=$parents;Ready=$ready;Message=$message}
  } catch {[pscustomobject]@{Id=$id;Name=$script:TGFFeatures[$id].Name;State='Unavailable';Dependencies=@();Ready=$false;Message='Feature in dieser Edition nicht verfügbar oder Status nicht lesbar.'}}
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
 [CmdletBinding()]param([Parameter(Mandatory)][string[]]$Ids,[switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 Assert-TGFFeatureIds $Ids
 if(Test-Path -LiteralPath $script:TGFFeatureJournal){throw 'Offene Sicherung zuerst überprüfen oder zurücknehmen.'}
 $rows=@(Get-TGFFeaturePreview -Ids $Ids)
 if(@($rows|Where-Object {-not $_.Ready}).Count){throw 'Mindestens eine Funktion oder Abhängigkeit ist nicht bereit.'}
 $changes=@($rows|Where-Object State -ne 'Enabled')
 if(-not $changes.Count){return @{Success=$true;Message='Alle ausgewählten Funktionen sind bereits aktiviert.';RestartNeeded=$false;Details=@()}}
 foreach($r in $rows){if((Read-TGFFeatureState $r.Id) -ne $r.State){throw 'Featurestatus wurde zwischenzeitlich geändert.'}}
 $record=@{Version=1;CreatedAt=(Get-Date).ToString('o');Items=@($changes|ForEach-Object {@{Id=$_.Id;Original=$_.State}})}
 Write-TGFFeatureSnapshot $record
 $details=[Collections.Generic.List[object]]::new();$restart=$false
 try{
  # Explicit dependency order. Do not silently enable parent features.
  $ordered=@($changes|Sort-Object @{Expression={$script:TGFFeatures[$_.Id].Requires.Count}})
  foreach($entry in $ordered){
   $fresh=Read-TGFFeatureState $entry.Id
   if($fresh -in 'Enabled','EnablePending' -and @($script:TGFFeatures[$entry.Id].Requires|Where-Object {$_ -in $details.Id}).Count){
    if($fresh -eq 'EnablePending'){$restart=$true}
    $details.Add([pscustomobject]@{Id=$entry.Id;State=$fresh})
    continue
   }
   if($fresh -ne $entry.State){throw "$($entry.Id): Zustand hat sich geändert."}
   foreach($dep in $script:TGFFeatures[$entry.Id].Requires){if((Read-TGFFeatureState $dep) -notin 'Enabled','EnablePending'){throw "$($entry.Id): Abhängigkeit $dep nicht aktiv."}}
   $result=Enable-WindowsOptionalFeature -Online -FeatureName $entry.Id -NoRestart -ErrorAction Stop
   $after=Read-TGFFeatureState $entry.Id
   if($after -notin 'Enabled','EnablePending'){throw "$($entry.Id): Aktivierung nicht bestätigt."}
   if($after -eq 'EnablePending' -or $result.RestartNeeded){$restart=$true}
   $details.Add([pscustomobject]@{Id=$entry.Id;State=$after})
  }
  return @{Success=$true;Message='Funktionen aktiviert. Die Sicherung bleibt zur Rücknahme erhalten.';RestartNeeded=$restart;Details=$details.ToArray()}
 }catch{
  return @{Success=$false;Message=("Vorgang unvollständig. Sicherung bleibt erhalten. "+$_.Exception.Message);RestartNeeded=$restart;Details=$details.ToArray()}
 }
}
function Read-TGFFeatureSnapshot {
 $record=Get-Content -LiteralPath $script:TGFFeatureJournal -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($record.Version -ne 1 -or $record.Items -isnot [array] -or -not $record.Items.Count){throw 'Sicherung ungültig.'}
 Assert-TGFFeatureIds @($record.Items|ForEach-Object {[string]$_.Id})
 return $record
}
function Undo-TGFFeatureSelection {
 [CmdletBinding()]param([switch]$Confirmed,[string[]]$NfsSelection)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 $record=Read-TGFFeatureSnapshot
 $ids=@($record.Items|ForEach-Object {[string]$_.Id})
 $allowed=@('NetFx3','Printing-PrintToPDFServices-Features')
 if($NfsSelection){
  Assert-TGFFeatureIds $NfsSelection
  $allowed=@($NfsSelection|Where-Object {$_ -in 'ServicesForNFS-ClientOnly','ClientForNFS-Infrastructure','NFS-Administration'})
  if($allowed.Count -ne $NfsSelection.Count){throw 'Ungültige NFS-Auswahl.'}
 }
 foreach($entry in $record.Items){
  if($entry.Id -notin $allowed){throw 'Diese Auswahl kann weitere Funktionen beeinflussen. Rücknahme bitte über Windows-Features prüfen.'}
  if($entry.Original -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Ungültiger Ausgangszustand.'}
  $now=Read-TGFFeatureState $entry.Id
  if($now -notin 'Enabled','Disabled'){throw 'Neustart oder fremde Änderung offen. Rücknahme gestoppt.'}
 }
 # For a parent, an enabled unowned child may depend on it. Refuse ambiguous removal.
 foreach($entry in $record.Items){
  foreach($child in $script:TGFFeatures.Keys){
   if($entry.Id -in $script:TGFFeatures[$child].Requires -and $child -notin $ids){
    try{$childState=Read-TGFFeatureState $child}catch{throw 'Abhängigkeiten konnten nicht geprüft werden.'}
    if($childState -ne 'Disabled' -and $childState -ne 'DisabledWithPayloadRemoved'){throw "Fremde Abhängigkeit $child ist aktiv."}
   }
  }
 }
 $restart=$false;$details=[Collections.Generic.List[object]]::new()
 foreach($entry in @($record.Items|Sort-Object @{Expression={$script:TGFFeatures[$_.Id].Requires.Count};Descending=$true})){
  $state=Read-TGFFeatureState $entry.Id
  if($state -eq 'Enabled'){
   $result=Disable-WindowsOptionalFeature -Online -FeatureName $entry.Id -NoRestart -ErrorAction Stop
   $state=Read-TGFFeatureState $entry.Id
   if($state -notin 'Disabled','DisabledWithPayloadRemoved','DisablePending'){throw "Rücknahme von $($entry.Id) nicht bestätigt."}
   if($state -eq 'DisablePending' -or $result.RestartNeeded){$restart=$true}
  }
  $details.Add([pscustomobject]@{Id=$entry.Id;State=$state})
 }
 if(-not $restart -and $NfsSelection){
  foreach($entry in $record.Items){
   if((Read-TGFFeatureState $entry.Id) -ne $entry.Original){throw 'NFS-Ausgangszustand nicht bestätigt. Sicherung bleibt erhalten.'}
  }
 }
 if(-not $restart){Remove-Item -LiteralPath $script:TGFFeatureJournal -ErrorAction Stop}
 return @{Success=$true;Message=if($restart){'Rücknahme ausstehend. Neustart erforderlich, Sicherung bleibt erhalten.'}else{'Eigene Feature-Änderungen zurückgenommen.'};RestartNeeded=$restart;Details=$details.ToArray()}
}
function Complete-TGFFeatureRecovery {
 param([switch]$Confirmed)
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 $record=Get-Content -LiteralPath $script:TGFFeatureJournal -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json
 if($record.Version -ne 1 -or $record.Items -isnot [array] -or -not $record.Items.Count){throw 'Sicherung ungültig.'}
 Assert-TGFFeatureIds @($record.Items|ForEach-Object {[string]$_.Id})
 foreach($entry in $record.Items){
  if($entry.Original -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Ungültiger Ausgangszustand.'}
  if((Read-TGFFeatureState $entry.Id) -ne $entry.Original){throw 'Nicht alle Ausgangszustände sind wiederhergestellt.'}
 }
 Remove-Item -LiteralPath $script:TGFFeatureJournal -ErrorAction Stop
 @{Success=$true;Message='Ausgangszustände bestätigt. Sicherung abgeschlossen.';RestartNeeded=$false}
}
