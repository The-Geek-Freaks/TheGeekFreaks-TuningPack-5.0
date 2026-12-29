#Requires -Version 5.1
# Windows Update policies. Existing policies and managed devices are not overwritten.
. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')
if(-not $script:Config){$script:Config=@{BackupPath=(Join-Path $env:LOCALAPPDATA 'TGF5\backups')}}
elseif(-not $script:Config.BackupPath){throw 'TGF-Sicherungspfad fehlt.'}
$script:TGFUpdatePolicyKey='HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$script:TGFUpdatePresets=[ordered]@{
 WUFeature30=@{Days=30;Label='Funktionsupdates um 30 Tage zurückstellen'}
 WUFeature90=@{Days=90;Label='Funktionsupdates um 90 Tage zurückstellen'}
 WUFeature365=@{Days=365;Label='Funktionsupdates um 365 Tage zurückstellen'}
}
function Get-TGFUpdatePresetIds { @($script:TGFUpdatePresets.Keys) }
function Get-TGFActiveHoursPlan {
 param([int]$Start,[int]$End)
 if($Start -lt 0 -or $Start -gt 23 -or $End -lt 0 -or $End -gt 23){throw 'Stunden müssen zwischen 0 und 23 liegen.'}
 $duration=($End-$Start+24)%24
 if($duration -lt 1 -or $duration -gt 18){throw 'Die Nutzungszeit muss zwischen 1 und 18 Stunden liegen.'}
 @(
  @{Path=$script:TGFUpdatePolicyKey;Name='SetActiveHours';Value=1;Kind='DWord';Exists=$true}
  @{Path=$script:TGFUpdatePolicyKey;Name='ActiveHoursStart';Value=$Start;Kind='DWord';Exists=$true}
  @{Path=$script:TGFUpdatePolicyKey;Name='ActiveHoursEnd';Value=$End;Kind='DWord';Exists=$true}
 )
}
function Get-TGFActiveHoursPreview {
 param([int]$Start,[int]$End)
 try{
  $plan=@(Get-TGFActiveHoursPlan $Start $End)
  $d=Get-TGFUpdateDeviceStatus
  if(-not $d.Known -or -not $d.Supported -or $d.Domain -or $d.Cloud -or $d.Mdm){throw 'Verwaltung oder Edition nicht eindeutig unterstützt.'}
  foreach($path in @($script:TGFUpdatePolicyKey,'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Update','HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU')){
   foreach($name in 'SetActiveHours','ActiveHoursStart','ActiveHoursEnd','SetActiveHoursStart','SetActiveHoursEnd','SetActiveHoursMaxRange','NoAutoRebootWithLoggedOnUsers','AlwaysAutoRebootAtScheduledTime'){
    if((Read-TGFRegistryValue @{Path=$path;Name=$name}).Exists){throw 'Eine bestehende Nutzungszeit- oder Neustartrichtlinie wurde erkannt.'}
   }
  }
  if(Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'WUActiveHours.clixml')){throw 'Eigene Sicherung vorhanden. Zuerst zurücknehmen.'}
  if(Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'WUActiveHours-target.json')){throw 'Eine Nutzungszeit-Sitzung ist noch offen.'}
  [pscustomobject]@{Success=$true;Start=$Start;End=$End;Plan=$plan;Message='Windows versucht automatische Neustarts außerhalb der Nutzungszeit. Andere Richtlinien können Vorrang haben.'}
 }catch{[pscustomobject]@{Success=$false;Message=$_.Exception.Message}}
}
function Save-TGFActiveHoursTarget {
 param([int]$Start,[int]$End)
 $path=Join-Path $script:Config.BackupPath 'WUActiveHours-target.json'
 $bytes=[Text.Encoding]::UTF8.GetBytes((@{Version=1;Start=$Start;End=$End}|ConvertTo-Json -Compress))
 $stream=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
}
function Get-TGFActiveHoursTarget {
 $path=Join-Path $script:Config.BackupPath 'WUActiveHours-target.json'
 $f=Get-Item -LiteralPath $path -ErrorAction Stop
 if($f.Length -gt 4096 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiges Nutzungszeit-Protokoll.'}
 $r=Get-Content -LiteralPath $path -Encoding UTF8 -Raw -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($r.Version -ne 1 -or ($r.Start -isnot [int] -and $r.Start -isnot [long]) -or ($r.End -isnot [int] -and $r.End -isnot [long]) -or @($r.PSObject.Properties.Name|Where-Object {$_ -notin 'Version','Start','End'}).Count){throw 'Ungültiges Nutzungszeit-Protokoll.'}
 $null=Get-TGFActiveHoursPlan $r.Start $r.End
 return $r
}
function Remove-TGFActiveHoursTarget {
 Remove-Item -LiteralPath (Join-Path $script:Config.BackupPath 'WUActiveHours-target.json') -ErrorAction Stop
}
function Set-TGFActiveHours {
 param([int]$Start,[int]$End)
 try{
  if(-not (Test-TGFUpdateAdmin)){throw 'Administratorrechte erforderlich.'}
  Invoke-TGFSerialized {
   $p=Get-TGFActiveHoursPreview $Start $End;if(-not $p.Success){throw $p.Message}
   $null=New-Item -ItemType Directory -Force -Path $script:Config.BackupPath -ErrorAction Stop
   Save-TGFActiveHoursTarget $Start $End
   $target=Get-TGFActiveHoursTarget
   if($target.Start -ne $Start -or $target.End -ne $End){throw 'Nutzungszeit-Protokoll nicht bestätigt.'}
   try{Invoke-TGFRegistryChangeCore -Id WUActiveHours -Plan $p.Plan}
   catch{
    # When no snapshot was created, the core has not attempted any write.
    if(!(Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'WUActiveHours.clixml') -ErrorAction Stop)){
     Remove-TGFActiveHoursTarget
    }
    throw
   }
   [pscustomobject]@{Success=$true;Message='Nutzungszeit gesichert, gesetzt und zurückgelesen.'}
  }
 }catch{[pscustomobject]@{Success=$false;Message=$_.Exception.Message}}
}
function Undo-TGFActiveHours {
 try{
  if(-not (Test-TGFUpdateAdmin)){throw 'Administratorrechte erforderlich.'}
  Invoke-TGFSerialized {
   $d=Get-TGFUpdateDeviceStatus
   if(-not $d.Known -or $d.Domain -or $d.Cloud -or $d.Mdm){throw 'Verwaltungsstatus geändert oder unklar.'}
   $target=Get-TGFActiveHoursTarget
   $plan=@(Get-TGFActiveHoursPlan $target.Start $target.End)
   Invoke-TGFRegistryChangeCore -Id WUActiveHours -Plan $plan -Undo
   Remove-TGFActiveHoursTarget
   [pscustomobject]@{Success=$true;Message='Ursprüngliche Nutzungszeit wiederhergestellt.'}
  }
 }catch{[pscustomobject]@{Success=$false;Message=$_.Exception.Message}}
}
function Test-TGFUpdateAdmin {
 ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Get-TGFUpdateDeviceStatus {
 try{
  $computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
  $v=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
  $edition=[string]$v.EditionID;$build=0
  if(-not [int]::TryParse([string]$v.CurrentBuildNumber,[ref]$build) -or $null -eq $computer.PartOfDomain){throw 'Windows-Status unvollständig.'}
  $accounts='HKLM:\SOFTWARE\Microsoft\Provisioning\OMADM\Accounts'
  $mdm=$false
  if(Test-Path -LiteralPath $accounts -ErrorAction Stop){$mdm=@(Get-ChildItem -LiteralPath $accounts -ErrorAction Stop).Count -gt 0}
  $ds=Join-Path $env:SystemRoot 'System32\dsregcmd.exe'
  $output=@(& $ds /status 2>&1)
  if($LASTEXITCODE -ne 0){throw 'Geräteregistrierung nicht lesbar.'}
  $join=@{}
  foreach($name in 'AzureAdJoined','EnterpriseJoined','WorkplaceJoined') {
   $line=@($output|Where-Object {$_ -match ('^\s*'+$name+'\s*:\s*(YES|NO)\s*$')})
   if($line.Count -ne 1){throw 'Cloud-Anmeldestatus nicht eindeutig.'}
   $join[$name]=($line[0] -match ':\s*YES\s*$')
  }
  $cloud=$join.AzureAdJoined -or $join.EnterpriseJoined -or $join.WorkplaceJoined
  $supported=($build -ge 14393 -and $edition -match '^(Professional|Enterprise|Education|IoTEnterprise)')
  [pscustomobject]@{Known=$true;Build=$build;Edition=$edition;Domain=[bool]$computer.PartOfDomain;Cloud=$cloud;Mdm=$mdm;Supported=$supported;Error=$null}
 }catch{[pscustomobject]@{Known=$false;Build=$null;Edition=$null;Domain=$null;Cloud=$null;Mdm=$null;Supported=$false;Error=$_.Exception.Message}}
}
function Get-TGFUpdateRegistryPlan {
 param([ValidateSet('WUFeature30','WUFeature90','WUFeature365')][string]$Id)
 $days=$script:TGFUpdatePresets[$Id].Days
 @(
 @{Path=$script:TGFUpdatePolicyKey;Name='DeferFeatureUpdates';Value=1;Kind='DWord';Exists=$true}
 @{Path=$script:TGFUpdatePolicyKey;Name='DeferFeatureUpdatesPeriodInDays';Value=$days;Kind='DWord';Exists=$true}
 )
}
function Get-TGFDriverUpdatePreview {
 try{
  $d=Get-TGFUpdateDeviceStatus
  if(-not $d.Known -or -not $d.Supported -or $d.Domain -or $d.Cloud -or $d.Mdm){throw 'Verwaltung oder Edition nicht eindeutig unterstützt.'}
  $plan=@(@{Path=$script:TGFUpdatePolicyKey;Name='ExcludeWUDriversInQualityUpdate';Value=1;Kind='DWord';Exists=$true})
  if((Read-TGFRegistryValue $plan[0]).Exists -or (Read-TGFRegistryValue @{Path='HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Update';Name='ExcludeWUDriversInQualityUpdate'}).Exists){throw 'Eine Treiber-Update-Richtlinie ist bereits gesetzt.'}
  if(Test-Path -LiteralPath (Join-Path $script:Config.BackupPath 'WUDriversExclude.clixml')){throw 'Sicherung vorhanden. Zuerst zurücknehmen.'}
  [pscustomobject]@{Success=$true;Plan=$plan;Message='Windows Update soll keine Treiber mit Qualitätsupdates anbieten. Andere Treiberwege bleiben möglich.'}
 }catch{[pscustomobject]@{Success=$false;Message=$_.Exception.Message}}
}
function Set-TGFDriverUpdateExclusion {
 try{
  if(-not (Test-TGFUpdateAdmin)){throw 'Administratorrechte erforderlich.'}
  Invoke-TGFSerialized {
   $p=Get-TGFDriverUpdatePreview;if(-not $p.Success){throw $p.Message}
   $null=New-Item -ItemType Directory -Force -Path $script:Config.BackupPath -ErrorAction Stop
   Invoke-TGFRegistryChangeCore -Id WUDriversExclude -Plan $p.Plan
   [pscustomobject]@{Success=$true;Message='Treiber-Richtlinie gesichert und gesetzt.'}
  }
 }catch{[pscustomobject]@{Success=$false;Message=$_.Exception.Message}}
}
function Undo-TGFDriverUpdateExclusion {
 try{
  if(-not (Test-TGFUpdateAdmin)){throw 'Administratorrechte erforderlich.'}
  Invoke-TGFSerialized {
   $d=Get-TGFUpdateDeviceStatus;if(-not $d.Known -or $d.Domain -or $d.Cloud -or $d.Mdm){throw 'Verwaltungsstatus geändert oder unklar.'}
   $plan=@(@{Path=$script:TGFUpdatePolicyKey;Name='ExcludeWUDriversInQualityUpdate';Value=1;Kind='DWord';Exists=$true})
   Invoke-TGFRegistryChangeCore -Id WUDriversExclude -Plan $plan -Undo
   [pscustomobject]@{Success=$true;Message='Treiber-Richtlinie wiederhergestellt.'}
  }
 }catch{[pscustomobject]@{Success=$false;Message=$_.Exception.Message}}
}
function Get-TGFUpdatePolicyOverview {
 $items=@()
 foreach($path in @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate','HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU','HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings','HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Update')){
  try {
   if(-not (Test-Path -LiteralPath $path -ErrorAction Stop)){continue}
   $key=Get-Item -LiteralPath $path -ErrorAction Stop
   foreach($name in $key.GetValueNames()){
    if($name -notmatch '^(DeferFeatureUpdates|DeferFeatureUpdatesPeriodInDays|TargetReleaseVersion|TargetReleaseVersionInfo|ProductVersion|PauseFeatureUpdatesStartTime|DeferQualityUpdates|DeferQualityUpdatesPeriodInDays|PauseQualityUpdatesStartTime|NoAutoUpdate|AUOptions|ActiveHoursStart|ActiveHoursEnd|SetActiveHours|SetActiveHoursStart|SetActiveHoursEnd|AllowAutoUpdate|UpdateServiceUrl)$'){continue}
    $v=$key.GetValue($name,$null,'DoNotExpandEnvironmentNames')
    $display=if($name -eq 'UpdateServiceUrl'){'Konfiguriert · Adresse ausgeblendet'}elseif($null -eq $v){'Unbekannt'}else{[string]$v}
    $items+=[pscustomobject]@{Name=$name;Value=$display;Source=if($path -match 'PolicyManager'){'PolicyManager / mögliche MDM-Richtlinie'}elseif($path -match 'Policies'){'Richtlinien-Registry'}else{'Windows-Update-Benutzereinstellung'};Detail='Gespeicherter Wert. Wirksame Richtlinie und Herkunft können abweichen.'}
   }
  }catch{ $items+=[pscustomobject]@{Name='Lesefehler';Value='Unbekannt';Source=$path;Detail='Registrierungswerte konnten nicht vollständig gelesen werden.'} }
 }
 $items
}
function Get-TGFUpdatePresetPreview {
 [CmdletBinding()]param([string]$Id)
 if(-not $script:TGFUpdatePresets.Contains($Id)){return [pscustomobject]@{Success=$false;Message='Unbekanntes Profil.'}}
 try{
  $d=Get-TGFUpdateDeviceStatus
  if(-not $d.Known){throw 'Geräteverwaltung oder Windows-Version nicht eindeutig lesbar.'}
  if(-not $d.Supported){throw 'Profil nur für unterstützte Pro-, Enterprise- oder Education-Editionen ab Windows 10.'}
  if($d.Domain -or $d.Cloud -or $d.Mdm){throw 'Verwaltetes oder registriertes Gerät. Profiländerung gesperrt.'}
  foreach($path in @($script:TGFUpdatePolicyKey,'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Update')) {
   foreach($name in 'TargetReleaseVersion','TargetReleaseVersionInfo','ProductVersion','PauseFeatureUpdatesStartTime','DeferFeatureUpdates','DeferFeatureUpdatesPeriodInDays','BranchReadinessLevel') {
    $observed=Read-TGFRegistryValue @{Path=$path;Name=$name}
    if($observed.Exists){throw 'Bestehende oder verwaltete Funktionsupdate-Richtlinie erkannt. Keine Änderung.'}
   }
  }
  $plan=@(Get-TGFUpdateRegistryPlan $Id)
  $old=@(foreach($entry in $plan){Read-TGFRegistryValue $entry})
  if(@($old|Where-Object Exists).Count){throw 'Für diese Einstellungen existieren bereits Richtlinienwerte. Bestehende Werte bleiben erhalten.'}
  $backupPath=Join-Path $script:Config.BackupPath "$Id.clixml"
  if(Test-Path -LiteralPath $backupPath){throw 'Sicherung für dieses Profil vorhanden. Zuerst zurücknehmen.'}
  [pscustomobject]@{Success=$true;Id=$Id;Label=$script:TGFUpdatePresets[$Id].Label;Message='Funktionsupdates werden später angeboten. Richtlinien für Qualitäts- und Sicherheitsupdates werden dabei nicht verändert. Wirkung hängt von Windows Update und dem Verwaltungskanal ab.';Days=$script:TGFUpdatePresets[$Id].Days;Build=$d.Build;Edition=$d.Edition;Plan=$plan;Before=$old}
 }catch{[pscustomobject]@{Success=$false;Id=$Id;Message=$_.Exception.Message}}
}
function Invoke-TGFUpdatePreset {
 [CmdletBinding()]param([string]$Id)
 try{
  if(-not (Test-TGFUpdateAdmin)){throw 'Administratorrechte erforderlich.'}
  Invoke-TGFSerialized {
   $preview=Get-TGFUpdatePresetPreview -Id $Id
   if(-not $preview.Success){throw $preview.Message}
   $null=New-Item -ItemType Directory -Force -Path $script:Config.BackupPath -ErrorAction Stop
   $null=Invoke-TGFRegistryChangeCore -Id $Id -Plan $preview.Plan
   [pscustomobject]@{Success=$true;Id=$Id;Message='Richtlinienwerte gesichert, gesetzt und zurückgelesen. Windows Update kann die Richtlinie später anwenden.';Details=$preview}
  }
 }catch{[pscustomobject]@{Success=$false;Id=$Id;Message=$_.Exception.Message}}
}
function Undo-TGFUpdatePreset {
 [CmdletBinding()]param([string]$Id)
 try{
  if(-not $script:TGFUpdatePresets.Contains($Id)){throw 'Unbekanntes Profil.'}
  if(-not (Test-TGFUpdateAdmin)){throw 'Administratorrechte erforderlich.'}
  Invoke-TGFSerialized {
   $d=Get-TGFUpdateDeviceStatus
   if(-not $d.Known -or $d.Domain -or $d.Cloud -or $d.Mdm){throw 'Verwaltungsstatus geändert oder unklar. Sicherung bleibt erhalten.'}
   $plan=@(Get-TGFUpdateRegistryPlan $Id)
   $null=Invoke-TGFRegistryChangeCore -Id $Id -Plan $plan -Undo
   [pscustomobject]@{Success=$true;Id=$Id;Message='Gesicherte Ursprungswerte wiederhergestellt und zurückgelesen.'}
  }
 }catch{[pscustomobject]@{Success=$false;Id=$Id;Message=$_.Exception.Message}}
}
