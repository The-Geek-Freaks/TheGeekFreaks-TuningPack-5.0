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
 param([Parameter(Mandatory)][string[]]$Ids)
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
   $ready=($state -in 'Enabled','Disabled' -and -not $blocked.Count -and -not $invalid.Count)
   $message=if($state -eq 'DisabledWithPayloadRemoved'){'Komponenteninhalt fehlt. Quelle in Windows bereitstellen; automatische Aktivierung ist hier gesperrt.'}elseif($state -in 'EnablePending','DisablePending'){'Ausstehender Neustart. Keine weitere Änderung.'}elseif(-not $ready){'Elternfunktion fehlt oder ist nicht bereit: '+(($parents|ForEach-Object {$_.Id+' ('+$_.State+')'}) -join ', ')}elseif($state -eq 'Enabled'){'Bereits aktiviert.'}else{'Aktivierung geplant.'}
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
 [CmdletBinding()]param([Parameter(Mandatory)][string[]]$Ids,[switch]$Confirmed,[string]$OwnerKey='',[string]$OwnerOption='')
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 Assert-TGFFeatureIds $Ids
 if($OwnerKey -and ($OwnerKey -cnotin 'WPFFeatureInstall','WPFFeaturenfs' -or [string]::IsNullOrWhiteSpace($OwnerOption))){throw 'Ungültige Kennung der Feature-Auswahl.'}
 if(!$OwnerKey -and $OwnerOption){throw 'Feature-Auswahl ohne Eigentümer.'}
 if(Test-Path -LiteralPath $script:TGFFeatureJournal){throw 'Offene Sicherung zuerst überprüfen oder zurücknehmen.'}
 $rows=@(Get-TGFFeaturePreview -Ids $Ids)
 if(@($rows|Where-Object {-not $_.Ready}).Count){throw 'Mindestens eine Funktion oder Abhängigkeit ist nicht bereit.'}
 $changes=@($rows|Where-Object State -ne 'Enabled')
 if(-not $changes.Count){return @{Success=$true;Message='Alle ausgewählten Funktionen sind bereits aktiviert.';RestartNeeded=$false;Details=@()}}
 foreach($r in $rows){if((Read-TGFFeatureState $r.Id) -ne $r.State){throw 'Featurestatus wurde zwischenzeitlich geändert.'}}
 $record=@{Version=1;CreatedAt=(Get-Date).ToString('o');Items=@($changes|ForEach-Object {@{Id=$_.Id;Original=$_.State}})}
 if($OwnerKey){$record.OwnerKey=$OwnerKey;$record.OwnerOption=$OwnerOption;$record.Selection=@($Ids)}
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
  foreach($entry in $ordered){
   $fresh=Read-TGFFeatureState $entry.Id
   if($fresh -in 'Enabled','EnablePending' -and @($entry.Dependencies|Where-Object {$_.Id -in $details.Id}).Count){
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
   $result=Enable-WindowsOptionalFeature -Online -FeatureName $entry.Id -NoRestart -ErrorAction Stop
   $after=Read-TGFFeatureState $entry.Id
   if($after -notin 'Enabled','EnablePending'){throw "$($entry.Id): Aktivierung nicht bestätigt."}
   if($after -eq 'EnablePending' -or $result.RestartNeeded){$restart=$true}
   $details.Add([pscustomobject]@{Id=$entry.Id;State=$after})
  }
  return @{Success=$true;Message='Funktionen aktiviert. Die Sicherung bleibt zur Rücknahme erhalten.';RestartNeeded=$restart;Details=$details.ToArray()}
 }catch{
  $failure=$_.Exception.Message;$released=$false
  try{
   $same=$true
   foreach($item in $record.Items){if((Read-TGFFeatureState $item.Id) -ne $item.Original){$same=$false;break}}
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
function Assert-TGFNoUnownedFeatureDependents {
 param([string[]]$OwnedIds)
 Initialize-TGFFeatureParentApi
 $blockers=@([TGF.FeatureParents]::GetBlockers($OwnedIds))
 if($blockers.Count){throw ('Aktive fremde Feature-Abhängigkeiten: '+($blockers -join ', ')+'. Sicherung bleibt erhalten.')}
}
function Undo-TGFFeatureSelection {
 [CmdletBinding()]param([switch]$Confirmed,[string[]]$NfsSelection,[string[]]$OwnedSelection,[string]$OwnerKey='',[string]$OwnerOption='')
 if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
 $record=Read-TGFFeatureSnapshot
 $ids=@($record.Items|ForEach-Object {[string]$_.Id})
 $allowed=@('NetFx3','Printing-PrintToPDFServices-Features')
 if($record.OwnerKey -and -not $OwnedSelection){throw 'Diese Sicherung gehört zu einer bestimmten WinUtil-Auswahl. Dort zurücknehmen.'}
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
 foreach($entry in $record.Items){
  if($entry.Id -notin $allowed){throw 'Diese Auswahl kann weitere Funktionen beeinflussen. Rücknahme bitte über Windows-Features prüfen.'}
  if($entry.Original -notin 'Disabled','DisabledWithPayloadRemoved'){throw 'Ungültiger Ausgangszustand.'}
  $now=Read-TGFFeatureState $entry.Id
  if($now -notin 'Enabled','Disabled'){throw 'Neustart oder fremde Änderung offen. Rücknahme gestoppt.'}
 }
 if($OwnedSelection){Assert-TGFNoUnownedFeatureDependents -OwnedIds $ids}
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
 $undoItems=if($OwnedSelection){@($record.Items|Sort-Object @{Expression={[array]::IndexOf($record.Selection,$_.Id)};Descending=$true})}else{@($record.Items|Sort-Object @{Expression={$script:TGFFeatures[$_.Id].Requires.Count};Descending=$true})}
 foreach($entry in $undoItems){
  $state=Read-TGFFeatureState $entry.Id
  if($state -eq 'Enabled'){
   if($OwnedSelection){Assert-TGFNoUnownedFeatureDependents -OwnedIds $ids}
   $result=Disable-WindowsOptionalFeature -Online -FeatureName $entry.Id -NoRestart -ErrorAction Stop
   $state=Read-TGFFeatureState $entry.Id
   if($state -notin 'Disabled','DisabledWithPayloadRemoved','DisablePending'){throw "Rücknahme von $($entry.Id) nicht bestätigt."}
   if($state -eq 'DisablePending' -or $result.RestartNeeded){$restart=$true}
  }
  $details.Add([pscustomobject]@{Id=$entry.Id;State=$state})
 }
 if(-not $restart -and ($NfsSelection -or $OwnedSelection)){
  foreach($entry in $record.Items){
   if((Read-TGFFeatureState $entry.Id) -ne $entry.Original){throw 'Feature-Ausgangszustand nicht bestätigt. Sicherung bleibt erhalten.'}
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
