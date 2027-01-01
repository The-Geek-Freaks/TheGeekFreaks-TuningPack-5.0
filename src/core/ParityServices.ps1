#Requires -Version 5.1
# WinUtil 26.12.13 values. TGF owns its own snapshots and never executes upstream scripts.
$script:ParityServiceBase='https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/tweaks.json'
$script:ParityServiceTitles=[ordered]@{
 WPFTweaksServices=@{Title='Dienststarttypen anpassen';Description='Ändert die Starttypen von Offline-Dateien, Telemetrie, Karten, Speicherverwaltung und Internetfreigabe. Bereits laufende Dienste bleiben unverändert. Internetfreigabe und Offlinedateien können ausfallen.'}
 WPFTweaksLocation=@{Title='Standortzugriff';Description='Deaktiviert den Starttyp des Standortdienstes und setzt drei Standort-/Kartenwerte. Standortbasierte Anwendungen und die Gerätesuche können betroffen sein.'}
 WPFTweaksTelemetry=@{Title='Diagnose und Telemetrie';Description='Ändert zwei Dienststarttypen, Diagnose-, Spracheingabe- und Personalisierungswerte, PS7-Telemetrie sowie die automatische Defender-Probeneinreichung. Letztere ist eine sicherheitsrelevante Funktion und wird ausdrücklich geändert.'}
 WPFTweaksDisableSearchIndexing=@{Title='Windows-Suchindex';Description='Deaktiviert und stoppt die Windows-Suche. Suche und Outlook-Indizierung können langsamer werden oder ausfallen.'}
 WPFTweaksSvcHostSplitting=@{Title='Diensthost-Aufteilung';Description='Setzt den Schwellenwert auf den installierten RAM. Dienstprozesse können zusammengefasst werden. Windows-Neustart erforderlich. Bei großem RAM ist die DWORD-Grenze zu beachten.'}
}
function Get-TGFParityServices {
 foreach($key in $script:ParityServiceTitles.Keys){
  [pscustomobject]@{Key=$key;Title=$script:ParityServiceTitles[$key].Title;Description=$script:ParityServiceTitles[$key].Description;CanUndo=$true;Risk='Hoch';Options=$(if($key -eq 'WPFTweaksTelemetry'){@('Standard','Nur mein Konto')}else{@()})}
 }
}
function Get-TGFParitySvcUserSid { [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
function Assert-TGFParitySvcUnmanaged {
 $computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
 if($null -eq $computer.PartOfDomain -or $computer.PartOfDomain){throw 'Domänenstatus unbekannt oder verwaltet.'}
 $accounts='HKLM:\SOFTWARE\Microsoft\Provisioning\OMADM\Accounts'
 if((Test-Path -LiteralPath $accounts -ErrorAction Stop) -and @(Get-ChildItem -LiteralPath $accounts -ErrorAction Stop).Count){throw 'MDM-Verwaltung erkannt.'}
 $command=Join-Path $env:SystemRoot 'System32\dsregcmd.exe'
 $output=@(& $command /status 2>&1)
 if($LASTEXITCODE -ne 0){throw 'Geräteregistrierung nicht lesbar.'}
 foreach($name in 'AzureAdJoined','EnterpriseJoined','WorkplaceJoined'){
  $line=@($output|Where-Object {$_ -match ('^\s*'+$name+'\s*:\s*(YES|NO)\s*$')})
  if($line.Count -ne 1 -or $line[0] -notmatch ':\s*NO\s*$'){throw 'Cloud-Verwaltung erkannt oder nicht eindeutig lesbar.'}
 }
}
function Get-TGFParitySvcMemoryKB {
 $ram=@(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
 if(-not $ram.Count){throw 'RAM-Größe nicht verfügbar.'}
 [long]$bytes=0
 foreach($item in $ram){if($null -eq $item.Capacity -or [long]$item.Capacity -le 0){throw 'Ungültige RAM-Größe.'};$bytes += [long]$item.Capacity}
 $kb=[math]::Floor($bytes/1KB)
 if($kb -lt 1 -or $kb -gt [int]::MaxValue){throw 'RAM-Größe kann nicht als TGF-DWORD abgebildet werden.'}
 [int]$kb
}
function Get-TGFParitySvcDefinition {
 param([string]$Key,[int]$MemoryKB=0,[string]$Option='Standard')
 $sv=@();$rg=@();$defender=$false
 switch($Key){
  'WPFTweaksServices' {
   $sv=@(@{Name='CscService';StartupType='Disabled'},@{Name='DiagTrack';StartupType='Disabled'},@{Name='MapsBroker';StartupType='Manual'},@{Name='StorSvc';StartupType='Manual'},@{Name='SharedAccess';StartupType='Disabled'})
  }
  'WPFTweaksLocation' {
   $sv=@(@{Name='lfsvc';StartupType='Disabled'})
   $rg=@(
    @{Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location';Name='Value';Value='Deny';Kind='String';Exists=$true}
    @{Path='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Sensor\Overrides\{BFA794E4-F964-4FDB-90F6-51056BFE4B44}';Name='SensorPermissionState';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKLM:\SYSTEM\Maps';Name='AutoUpdateEnabled';Value=0;Kind='DWord';Exists=$true}
   )
  }
  'WPFTweaksTelemetry' {
   $sv=@(@{Name='DiagTrack';StartupType='Disabled'},@{Name='WerSvc';StartupType='Disabled'})
   $rg=@(
    @{Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo';Name='Enabled';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy';Name='TailoredExperiencesWithDiagnosticDataEnabled';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy';Name='HasAccepted';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\Input\TIPC';Name='Enabled';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\InputPersonalization';Name='RestrictImplicitInkCollection';Value=1;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\InputPersonalization';Name='RestrictImplicitTextCollection';Value=1;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore';Name='HarvestContacts';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\Personalization\Settings';Name='AcceptedPrivacyPolicy';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection';Name='AllowTelemetry';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced';Name='Start_TrackProgs';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\System';Name='PublishUserActivities';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\Siuf\Rules';Name='NumberOfSIUFInPeriod';Value=0;Kind='DWord';Exists=$true}
    @{Path='HKCU:\Software\Microsoft\Siuf\Rules';Name='PeriodInNanoSeconds';Value=$null;Kind='QWord';Exists=$false}
    @{Path='HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment';Name='POWERSHELL_TELEMETRY_OPTOUT';Value='1';Kind='String';Exists=$true}
   )
   $defender=$true
  }
  'WPFTweaksDisableSearchIndexing' { $sv=@(@{Name='WSearch';StartupType='Disabled';Stop=$true}) }
  'WPFTweaksSvcHostSplitting' {
   if($MemoryKB -lt 1){throw 'RAM-Wert fehlt.'}
   $rg=@(@{Path='HKLM:\SYSTEM\CurrentControlSet\Control';Name='SvcHostSplitThresholdInKB';Value=$MemoryKB;Kind='DWord';Exists=$true})
  }
  default {throw 'Unbekannte Dienstaktion.'}
 }
 if($Key -eq 'WPFTweaksTelemetry' -and $Option -ceq 'Nur mein Konto'){
  $rg=@($rg|Where-Object {$_.Path -like 'HKCU:\*' -and $_.Path -notmatch '(?i)\\Policies\\'})
  $sv=@();$defender=$false
 }
 return @{Services=$sv;Registry=$rg;Defender=$defender}
}
function Get-TGFParitySvcAnchor {
 param([string]$Key)
 if(-not $script:ParityServiceTitles.Contains($Key)){throw 'Ungültige Dienstaktion.'}
 Join-Path (Join-Path $env:LOCALAPPDATA 'TGF5\parity-services') ($Key+'.json')
}
function Get-TGFParitySvcStatus {
 param([string]$Name)
 if($Name -notin @('CscService','DiagTrack','MapsBroker','StorSvc','SharedAccess','lfsvc','WerSvc','WSearch')){throw 'Dienst nicht freigegeben.'}
 try{$r=Get-CimInstance Win32_Service -Filter "Name='$Name'" -ErrorAction Stop}
 catch {throw "Dienst $Name nicht lesbar."}
 if(-not $r){return $null}
 if($r.Name -ine $Name -or $r.StartMode -notin @('Auto','Manual','Disabled') -or $r.State -notin @('Running','Stopped')){throw "Dienst $Name hat einen nicht unterstützten Zustand."}
 return $r
}
function Get-TGFParitySvcDelayed {
 param([string]$Name)
 Read-TGFRegistryValue @{Path="HKLM:\SYSTEM\CurrentControlSet\Services\$Name";Name='DelayedAutoStart'}
}
function Save-TGFParitySvcAnchor {
 param([string]$Key,$Record)
 $path=Get-TGFParitySvcAnchor $Key
 $folder=Split-Path -Parent $path
 $null=New-Item -ItemType Directory -Force -Path $folder -ErrorAction Stop
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Depth 9 -Compress))
 $s=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Get-TGFParitySvcDefender {
 $item=Get-MpPreference -ErrorAction Stop
 if($null -eq $item.SubmitSamplesConsent){throw 'Defender-Einstellung nicht lesbar.'}
 $n=[int]$item.SubmitSamplesConsent
 if($n -notin 0,1,2,3){throw 'Defender-Ausgangswert unbekannt.'}
 return $n
}
function Set-TGFParitySvcDefender {
 param([int]$Value)
 if($Value -notin 0,1,2,3){throw 'Unzulässiger Defender-Wert.'}
 $null=Set-MpPreference -SubmitSamplesConsent $Value -ErrorAction Stop
 if((Get-TGFParitySvcDefender) -ne $Value){throw 'Defender-Wert konnte nicht zurückgelesen werden.'}
}
function Get-TGFParitySvcPreview {
 param([string]$Key,[string]$Option='Standard')
 if(-not $script:ParityServiceTitles.Contains($Key)){throw 'Unbekannte Aktion.'}
 $memory=if($Key -eq 'WPFTweaksSvcHostSplitting'){Get-TGFParitySvcMemoryKB}else{0}
 $definition=Get-TGFParitySvcDefinition -Key $Key -MemoryKB $memory -Option $Option
 $details=[Collections.Generic.List[string]]::new()
 foreach($entry in $definition.Services){
  $now=Get-TGFParitySvcStatus $entry.Name
  if(-not $now){$details.Add("$($entry.Name): fehlt, wird übersprungen");continue}
  $delay=Get-TGFParitySvcDelayed $entry.Name
  if($delay.Exists -and ($delay.Kind -ne 'DWord' -or [int]$delay.Value -notin 0,1)){throw "$($entry.Name): Verzögerungswert nicht eindeutig lesbar."}
  $delayed=if($delay.Exists -and [int]$delay.Value -eq 1){' (verzögerter Start)'}else{''}
  $details.Add("$($entry.Name): $($now.StartMode)$delayed / $($now.State) → $($entry.StartupType)")
 }
 foreach($entry in $definition.Registry){
  $before=Read-TGFRegistryValue $entry
  $details.Add("$($entry.Name): $(if($before.Exists){$before.Value}else{'nicht gesetzt'}) → $(if($entry.Exists){$entry.Value}else{'entfernen'})")
 }
 $original=$null
 if($definition.Defender){$original=Get-TGFParitySvcDefender;$details.Add("Defender-Proben: $original → 2")}
 return @{Definition=$definition;MemoryKB=$memory;DefenderOriginal=$original;Details=$details.ToArray()}
}
function Get-TGFParitySvcSnapshotPath {
 param([string]$Name)
 if($Name -notin @('CscService','DiagTrack','MapsBroker','StorSvc','SharedAccess','lfsvc','WerSvc','WSearch')){throw 'Unbekannter Dienst.'}
 Join-Path $env:LOCALAPPDATA "TGF5\service-state\$Name.json"
}
function Get-TGFParitySvcSaved {
 param([string]$Name)
 $path=Get-TGFParitySvcSnapshotPath $Name
 if(-not (Test-Path -LiteralPath $path)){return $null}
 $f=Get-Item -LiteralPath $path -ErrorAction Stop
 if($f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Dienstsicherung.'}
 return (Get-Content -LiteralPath $path -Encoding UTF8 -Raw -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop)
}
function Save-TGFParitySvcService {
 param([string]$Key,$Plan,$Before)
 $path=Get-TGFParitySvcSnapshotPath $Plan.Name
 if(Test-Path -LiteralPath $path){throw "$($Plan.Name): Eine TGF-Sicherung existiert bereits."}
 $delayed=Get-TGFParitySvcDelayed $Plan.Name
 if($delayed.Exists -and ($delayed.Kind -ne 'DWord' -or [int]$delayed.Value -notin 0,1)){throw 'Verzögerter Start ist nicht eindeutig.'}
 $record=@{Id=$Key;Name=$Plan.Name;AppliedType=$Plan.StartupType;StartMode=$Before.StartMode;Running=($Before.State -eq 'Running');DelayedPresent=[bool]$delayed.Exists;DelayedAutoStart=if($delayed.Exists){[int]$delayed.Value}else{0};ParityStartupOnly=$true}
 $null=New-Item -ItemType Directory -Force -Path (Split-Path -Parent $path) -ErrorAction Stop
 $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Get-TGFParitySvcDelayedTarget {
 param([string]$Name,$Saved,[switch]$Applied)
 $exists=[bool]$Saved.DelayedPresent
 $value=[int]$Saved.DelayedAutoStart
 # A delayed automatic service becomes Manual/Disabled with a known disabled delay.
 # Snapshot is flushed before this write so any interruption can be retried.
 if($Applied -and $Saved.StartMode -eq 'Auto' -and $exists -and $value -eq 1){$value=0}
 $target=@{Path="HKLM:\SYSTEM\CurrentControlSet\Services\$Name";Name='DelayedAutoStart';Exists=$exists}
 if($exists){$target.Kind='DWord';$target.Value=$value}
 return $target
}
function Test-TGFParitySvcDelayedAllowed {
 param([string]$Name,$Actual,$Saved)
 if($null -eq $Actual -or $Actual.Exists -isnot [bool] -or $Saved.DelayedPresent -isnot [bool]){return $false}
 $original=Get-TGFParitySvcDelayedTarget -Name $Name -Saved $Saved
 $applied=Get-TGFParitySvcDelayedTarget -Name $Name -Saved $Saved -Applied
 return ((Test-TGFRegistryEqual $Actual $original) -or (Test-TGFRegistryEqual $Actual $applied))
}
function Set-TGFParitySvcStartup {
 param([string]$Key,$Plan)
 $before=Get-TGFParitySvcStatus $Plan.Name
 if(-not $before){return 'Fehlt'}
 if($before.StartMode -eq $Plan.StartupType){return 'Bereits gesetzt'}
 if(Get-TGFParitySvcSaved $Plan.Name){throw "$($Plan.Name): vorhandene Sicherung schützt den Ausgangswert."}
 if(-not (Test-TGFServiceAccess -Name $Plan.Name -Running $false)){throw "$($Plan.Name): Schreib-/Rücknahmerechte fehlen."}
 Save-TGFParitySvcService -Key $Key -Plan $Plan -Before $before
 $again=Get-TGFParitySvcStatus $Plan.Name
 if(-not $again -or $again.StartMode -ne $before.StartMode){throw "$($Plan.Name): Starttyp zwischenzeitlich geändert."}
 $saved=Get-TGFParitySvcSaved $Plan.Name
 $delayedBefore=Get-TGFParitySvcDelayed $Plan.Name
 $delayedOriginal=Get-TGFParitySvcDelayedTarget -Name $Plan.Name -Saved $saved
 $delayedApplied=Get-TGFParitySvcDelayedTarget -Name $Plan.Name -Saved $saved -Applied
 if(-not (Test-TGFRegistryEqual $delayedBefore $delayedOriginal)){throw "$($Plan.Name): Verzögerungswert extern geändert."}
 if(-not (Test-TGFRegistryEqual $delayedOriginal $delayedApplied)){
  $null=Write-TGFRegistryValue -Target $delayedApplied -Expected $delayedBefore
  if(-not (Test-TGFRegistryEqual (Get-TGFParitySvcDelayed $Plan.Name) $delayedApplied)){throw "$($Plan.Name): Verzögerungswert konnte nicht bestätigt werden."}
 }
 $again=Get-TGFParitySvcStatus $Plan.Name
 if(-not $again -or $again.StartMode -ne $before.StartMode){throw "$($Plan.Name): Starttyp zwischenzeitlich geändert."}
 $null=Set-Service -Name $Plan.Name -StartupType $Plan.StartupType -ErrorAction Stop
 $after=Get-TGFParitySvcStatus $Plan.Name
 if(-not $after -or $after.StartMode -ne $Plan.StartupType){throw "$($Plan.Name): Starttyp konnte nicht bestätigt werden."}
 if(-not (Test-TGFRegistryEqual (Get-TGFParitySvcDelayed $Plan.Name) $delayedApplied)){throw "$($Plan.Name): Verzögerungswert extern geändert. Sicherung bleibt erhalten."}
 return 'Geändert'
}
function Undo-TGFParitySvcStartup {
 param([string]$Key,$Plan)
 $saved=Get-TGFParitySvcSaved $Plan.Name
 if(-not $saved){return}
 if($saved.Id -ne $Key -or $saved.Name -ine $Plan.Name -or $saved.AppliedType -ne $Plan.StartupType -or
    -not $saved.ParityStartupOnly -or $saved.StartMode -notin @('Auto','Manual','Disabled') -or
    $saved.DelayedPresent -isnot [bool] -or $saved.DelayedAutoStart -notin 0,1){throw "$($Plan.Name): Sicherung passt nicht."}
 $actual=Get-TGFParitySvcStatus $Plan.Name
 if(-not $actual -or $actual.StartMode -notin @($Plan.StartupType,$saved.StartMode)){throw "$($Plan.Name): Starttyp extern geändert. Sicherung bleibt erhalten."}
 $delayedBefore=Get-TGFParitySvcDelayed $Plan.Name
 if(-not (Test-TGFParitySvcDelayedAllowed -Name $Plan.Name -Actual $delayedBefore -Saved $saved)){throw "$($Plan.Name): Verzögerungswert extern geändert."}
 $original=if($saved.StartMode -eq 'Auto'){'Automatic'}else{[string]$saved.StartMode}
 if($actual.StartMode -ne $saved.StartMode){
  $again=Get-TGFParitySvcStatus $Plan.Name
  if(-not $again -or $again.StartMode -ne $Plan.StartupType){throw "$($Plan.Name): Starttyp änderte sich vor der Rücknahme."}
  $null=Set-Service -Name $Plan.Name -StartupType $original -ErrorAction Stop
 }
 $restored=Get-TGFParitySvcStatus $Plan.Name
 if(-not $restored -or $restored.StartMode -ne $saved.StartMode){throw "$($Plan.Name): Rücklesen fehlgeschlagen."}
 $delayedNow=Get-TGFParitySvcDelayed $Plan.Name
 if(-not (Test-TGFParitySvcDelayedAllowed -Name $Plan.Name -Actual $delayedNow -Saved $saved)){throw "$($Plan.Name): Verzögerungswert extern geändert. Sicherung bleibt erhalten."}
 $delayedOriginal=Get-TGFParitySvcDelayedTarget -Name $Plan.Name -Saved $saved
 if(-not (Test-TGFRegistryEqual $delayedNow $delayedOriginal)){
  $null=Write-TGFRegistryValue -Target $delayedOriginal -Expected $delayedNow
 }
 if(-not (Test-TGFRegistryEqual (Get-TGFParitySvcDelayed $Plan.Name) $delayedOriginal)){throw "$($Plan.Name): Verzögerter Start konnte nicht bestätigt werden."}
 $null=Remove-Item -LiteralPath (Get-TGFParitySvcSnapshotPath $Plan.Name) -ErrorAction Stop
}
function Test-TGFParitySvcRegistrySnapshot {
 param([string]$Key)
 Test-Path -LiteralPath (Join-Path $script:Config.BackupPath "$Key.clixml") -PathType Leaf
}
function Test-TGFParitySvcUndoPreflight {
 param([string]$Key,$Anchor,$Definition)
 foreach($plan in $Definition.Services){
  $saved=Get-TGFParitySvcSaved $plan.Name
  if(-not $saved){continue}
  if($saved.Id -ne $Key -or $saved.Name -ine $plan.Name -or $saved.AppliedType -ne $plan.StartupType -or
      $saved.StartMode -notin @('Auto','Manual','Disabled') -or $saved.Running -isnot [bool] -or
      $saved.DelayedPresent -isnot [bool] -or $saved.DelayedAutoStart -notin 0,1){throw "$($plan.Name): Dienstsicherung passt nicht."}
  if(-not $plan.Stop -and -not $saved.ParityStartupOnly){throw 'Dienstsicherung gehört nicht zu dieser Aktion.'}
  $now=Get-TGFParitySvcStatus $plan.Name
  if(-not $now -or $now.StartMode -notin @($plan.StartupType,$saved.StartMode)){throw "$($plan.Name): Starttyp extern geändert. Sicherung bleibt erhalten."}
  if($plan.Stop -and $now.State -ne 'Stopped' -and -not ($saved.Running -and $now.State -eq 'Running')){throw "$($plan.Name): Laufzustand extern geändert."}
  if(-not $plan.Stop){
   $delay=Get-TGFParitySvcDelayed $plan.Name
   if(-not (Test-TGFParitySvcDelayedAllowed -Name $plan.Name -Actual $delay -Saved $saved)){throw "$($plan.Name): Verzögerungswert extern geändert."}
  }
 }
 if($Definition.Registry.Count -and (Test-TGFParitySvcRegistrySnapshot $Key)){
  $file=Join-Path $script:Config.BackupPath "$Key.clixml"
  $saved=@(Import-Clixml -LiteralPath $file -ErrorAction Stop)
  if($saved.Count -ne $Definition.Registry.Count){throw 'Registry-Sicherung unvollständig.'}
  for($i=0;$i -lt $saved.Count;$i++){
   $target=$Definition.Registry[$i];$old=$saved[$i]
   if($old.Path -ine $target.Path -or $old.Name -ine $target.Name){throw 'Registry-Sicherungsziel stimmt nicht.'}
   $now=Read-TGFRegistryValue $target
   if(-not (Test-TGFRegistryEqual $now $target) -and -not (Test-TGFRegistryEqual $now $old)){throw "$($target.Name): externer Registry-Konflikt."}
  }
 }
 if($Definition.Defender){
  if($Anchor.DefenderOriginal -isnot [int] -and $Anchor.DefenderOriginal -isnot [long]){throw 'Defender-Sicherung ungültig.'}
  $old=[int]$Anchor.DefenderOriginal
  if($old -notin 0,1,2,3 -or (Get-TGFParitySvcDefender) -notin @($old,2)){throw 'Defender-Wert extern geändert. Sicherung bleibt erhalten.'}
 }
}
function Undo-TGFParitySvcChanges {
 param([string]$Key,$Anchor)
 $memory=if($Key -eq 'WPFTweaksSvcHostSplitting'){[int]$Anchor.MemoryKB}else{0}
 $option=if($Anchor.Option){[string]$Anchor.Option}else{'Standard'}
 $definition=Get-TGFParitySvcDefinition -Key $Key -MemoryKB $memory -Option $option
 Test-TGFParitySvcUndoPreflight -Key $Key -Anchor $Anchor -Definition $definition
 if($definition.Defender){
  if($Anchor.DefenderOriginal -isnot [int] -and $Anchor.DefenderOriginal -isnot [long]){throw 'Defender-Sicherung ungültig.'}
  $old=[int]$Anchor.DefenderOriginal
  if($old -notin 0,1,2,3){throw 'Defender-Sicherung ungültig.'}
  $current=Get-TGFParitySvcDefender
  if($current -notin @($old,2)){throw 'Defender-Wert extern geändert. Sicherung bleibt erhalten.'}
  if($current -ne $old){Set-TGFParitySvcDefender $old}
 }
 if($definition.Registry.Count -and (Test-TGFParitySvcRegistrySnapshot $Key)){
  $null=Invoke-TGFRegistryChangeCore -Id $Key -Plan $definition.Registry -Undo
 }
 for($i=$definition.Services.Count-1;$i -ge 0;$i--){
  $plan=$definition.Services[$i]
  if($plan.Stop){
   $saved=Get-TGFParitySvcSaved $plan.Name
   if($saved){if($saved.Id -ne $Key){throw 'Fremde Dienstsicherung bleibt erhalten.'};$null=Invoke-TGFServiceChangeCore -Id $Key -Plan $plan -Undo}
  }else{Undo-TGFParitySvcStartup -Key $Key -Plan $plan}
 }
 $null=Remove-Item -LiteralPath (Get-TGFParitySvcAnchor $Key) -ErrorAction Stop
}
function Invoke-TGFParityServices {
 [CmdletBinding()]param([string]$Key,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Option='',[switch]$Confirmed)
 $attempt=@{Touched=$false;Reverted=$false}
 try{
  if(-not $script:ParityServiceTitles.Contains($Key)){throw 'Unbekannte Aktion oder Option.'}
  if($Key -eq 'WPFTweaksTelemetry'){if(!$Option){$Option='Standard'};if($Option -cnotin 'Standard','Nur mein Konto'){throw 'Unbekannte Telemetrie-Variante.'}}
  elseif($Option){throw 'Unbekannte Aktion oder Option.'}else{$Option='Standard'}
  if($Action -eq 'Preview'){
   $view=Get-TGFParitySvcPreview $Key $Option
   $saved=Test-Path -LiteralPath (Get-TGFParitySvcAnchor $Key) -PathType Leaf
   $owned=$false
   if($saved){
    $item=Get-Item -LiteralPath (Get-TGFParitySvcAnchor $Key) -ErrorAction Stop
    if($item.Length -gt 1MB -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Sicherungsdatei.'}
    $anchor=Get-Content -LiteralPath (Get-TGFParitySvcAnchor $Key) -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
    $savedOption=if($anchor.Option){[string]$anchor.Option}else{'Standard'}
    $owned=($anchor.Version -eq 1 -and $anchor.Key -ceq $Key -and $anchor.UserSid -ceq (Get-TGFParitySvcUserSid) -and $savedOption -ceq $Option)
   }
   $blocked=@(foreach($row in $view.Definition.Registry){
    if($row.Path -notmatch '(?i)\\Policies\\'){continue}
    $current=Read-TGFRegistryValue $row
    if($current.Exists -and !(Test-TGFRegistryEqual $current $row)){$row.Name}
   })
   $scope=if($Key -eq 'WPFTweaksTelemetry' -and $Option -eq 'Nur mein Konto'){'Nur eigene HKCU-Präferenzen: Werbung, Personalisierung, Spracheingabe, Startverlauf und Feedback. Keine Dienste, Defender- oder Systemrichtlinien.'}else{''}
   $note=if($saved -and !$owned){'Eine andere Variante oder ein anderes Konto besitzt die Sicherung. Dort zurücknehmen.'}elseif($saved){'Vor der nächsten Änderung zuerst die vorhandene Sicherung zurücknehmen.'}elseif($blocked.Count){'Abweichende Richtlinie bleibt erhalten. Diese Aktion ist gesperrt: '+($blocked -join ', ')}else{''}
   return [pscustomobject]@{Success=$true;Message=(@($scope)+@($view.Details)+@($note) -join [Environment]::NewLine).Trim();Changed=$false;HasBackup=$owned;CanApply=(!$saved -and !$blocked.Count)}
  }
  if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
  Assert-TGFWriteAccess
  Assert-TGFParitySvcUnmanaged
  Invoke-TGFSerialized {
   $anchorPath=Get-TGFParitySvcAnchor $Key
   if($Action -eq 'Undo'){
    $f=Get-Item -LiteralPath $anchorPath -ErrorAction Stop
    if($f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Sicherungsdatei.'}
    $saved=Get-Content -LiteralPath $anchorPath -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
    $savedOption=if($saved.Option){[string]$saved.Option}else{'Standard'}
    if($saved.Version -ne 1 -or $saved.Key -cne $Key -or $saved.UserSid -ne (Get-TGFParitySvcUserSid) -or $savedOption -cne $Option){throw 'Sicherung passt nicht zu Aktion, Variante oder Benutzer.'}
    $attempt.Touched=$true
    Undo-TGFParitySvcChanges -Key $Key -Anchor $saved
    return [pscustomobject]@{Success=$true;Message='Gesicherte Einstellungen zurückgenommen und soweit möglich überprüft.';Changed=$true}
   }
   if(Test-Path -LiteralPath $anchorPath){throw 'Eine Sicherung existiert bereits. Zuerst zurücknehmen.'}
   $preview=Get-TGFParitySvcPreview $Key $Option
   $def=$preview.Definition
   foreach($entry in $def.Registry){
    $state=Read-TGFRegistryValue $entry
    if($state.Exists -and $entry.Path -match '(?i)\\Policies\\' -and -not (Test-TGFRegistryEqual $state $entry)){throw "$($entry.Name): Bestehende Richtlinie bleibt erhalten."}
   }
   foreach($entry in $def.Services){
    $state=Get-TGFParitySvcStatus $entry.Name
    if($state -and (Get-TGFParitySvcSaved $entry.Name)){throw "$($entry.Name): bestehende TGF-Sicherung verhindert Überschreiben."}
   }
   $anchor=@{Version=1;Key=$Key;Option=$Option;UserSid=(Get-TGFParitySvcUserSid);MemoryKB=[int]$preview.MemoryKB;DefenderOriginal=$preview.DefenderOriginal}
   Save-TGFParitySvcAnchor -Key $Key -Record $anchor
   $attempt.Touched=$true
   $changed=$false
   try{
    foreach($entry in $def.Services){
     if($entry.Stop){
      $service=Get-TGFParitySvcStatus $entry.Name
      if($service -and -not (Test-TGFServicePlan $entry)){$null=Invoke-TGFServiceChangeCore -Id $Key -Plan $entry;$changed=$true}
     }else{if((Set-TGFParitySvcStartup -Key $Key -Plan $entry) -eq 'Geändert'){$changed=$true}}
    }
    if($def.Registry.Count){
     $null=New-Item -ItemType Directory -Force -Path $script:Config.BackupPath -ErrorAction Stop
     if(-not (Test-TGFRegistryPlan $def.Registry)){$null=Invoke-TGFRegistryChangeCore -Id $Key -Plan $def.Registry;$changed=$true}
    }
    if($def.Defender){
     $current=Get-TGFParitySvcDefender
     if($current -ne $anchor.DefenderOriginal){throw 'Defender-Wert wurde zwischenzeitlich geändert.'}
     if($current -ne 2){Set-TGFParitySvcDefender 2;$changed=$true}
    }
   }catch{
    $reason=$_.Exception.Message
    try{Undo-TGFParitySvcChanges -Key $Key -Anchor ([pscustomobject]$anchor);$attempt.Reverted=$true}
    catch{throw "$reason Rücknahme unvollständig; Sicherung bleibt erhalten. $($_.Exception.Message)"}
    throw "$reason Änderungen zurückgenommen."
   }
   if(-not $changed){
    Undo-TGFParitySvcChanges -Key $Key -Anchor ([pscustomobject]$anchor)
    return [pscustomobject]@{Success=$true;Message='Alle verfügbaren Zielwerte waren bereits gesetzt. Keine Änderung.';Changed=$false}
   }
   return [pscustomobject]@{Success=$true;Message='Aktion durchgeführt und Zielwerte zurückgelesen. Sicherungen für Rücknahme aufbewahren. Nicht vorhandene Dienste wurden ausgelassen.';Changed=$true}
  }
 }catch{
  $message=$_.Exception.Message
  if($attempt.Touched -and -not $attempt.Reverted){$message+=' Der Vorgang kann teilweise Änderungen vorgenommen haben. Sicherungen und Istzustand prüfen.'}
  return [pscustomobject]@{Success=$false;Message=$message;Changed=[bool]($attempt.Touched -and -not $attempt.Reverted)}
 }
}
