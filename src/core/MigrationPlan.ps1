#Requires -Version 5.1
function ConvertFrom-TGFMigrationSource {
 param([Parameter(Mandatory)][string]$Json,[switch]$Target)
 if($Json.Length -gt 4MB){throw 'Datei ist größer als 4 MiB.'}
 $d=ConvertFrom-Json -InputObject $Json -ErrorAction Stop
 $ids=@();$unknown=@();$keys=@()
 if ($null -eq $d){throw 'Leere Quelle.'}
 if($d.Sources -is [array]) {
  foreach($source in $d.Sources){
   if($source.Packages -isnot [array]){throw 'Ungültiges WinGet-Inventar.'}
   foreach($p in $source.Packages){
    if($p.PackageIdentifier -isnot [string] -or $p.PackageIdentifier -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9.+_-]{0,127}\z'){throw 'Ungültige Paketkennung.'}
    $provider=[string]$source.SourceDetails.Name
    if($provider -eq 'msstore'){
        . (Join-Path $PSScriptRoot 'AppQueue.ps1')
        if($script:TGFStorePackages.Contains($p.PackageIdentifier)){$ids+=$p.PackageIdentifier}else{$unknown+=$p.PackageIdentifier}
    } elseif(($provider -and $provider -ne 'winget') -or $p.PackageIdentifier -in @('9NT1R1C2HH7J','9NKSQGP7F2NH')){
        $unknown+=$p.PackageIdentifier
    } else { $ids+=$p.PackageIdentifier }
   }
  }
 } elseif(-not $Target -and ($d -is [array] -or $d -is [string])) {
   $keys=@($d)
 } elseif(-not $Target -and ($d.PSObject.Properties.Name -contains 'Install' -or $d.PSObject.Properties.Name -contains 'WPFInstall')) {
   foreach($p in @($d.Install)){
    if ($null -eq $p){continue}
    if($p -is [string]){$keys+=$p}
    elseif($p.winget -is [string]) {
       . (Join-Path $PSScriptRoot 'AppQueue.ps1')
       $raw=[string]$p.winget
       if($raw -cmatch '\Amsstore:([A-Z0-9]{12})\z') {
          $storeId=$Matches[1]
          if($script:TGFStorePackages.Contains($storeId)){$ids+=$storeId}else{$unknown+=$raw}
       } elseif($raw -cmatch '\A[A-Za-z0-9][A-Za-z0-9.+_-]{0,127}\z' -and -not $script:TGFStorePackages.Contains($raw)) {$ids+=$raw}
       else {$unknown+=$raw}
    }
   }
   foreach($property in 'WPFInstall','WPFTweaks','WPFToggle','WPFFeature','WPFAppx'){
    foreach($entry in @($d.$property)){if($null -ne $entry){$keys+=$entry}}
   }
 } else {throw 'Unterstützt werden WinGet-Exporte und WinUtil-Auswahlen.'}
 if($keys.Count -gt 10000 -or $ids.Count -gt 10000){throw 'Zu viele Einträge.'}
 if($keys.Count) {
    . (Join-Path $PSScriptRoot 'AppQueue.ps1')
    $map=Get-TGFImportedAppMap
    foreach($key in $keys){
      if($key -isnot [string] -or $key.Length -gt 256 -or $key -match '[\x00-\x1f]'){throw 'Ungültiger Auswahlschlüssel.'}
      if($map.ContainsKey($key)){$ids+=$map[$key].id}else{$unknown+=$key}
    }
 }
 return @{Packages=@($ids|Sort-Object -Unique);Unknown=@($unknown|Sort-Object -Unique)}
}
function Get-TGFMigrationCatalog {
 . (Join-Path $PSScriptRoot 'AppQueue.ps1')
 return @((Get-TGFQueueCatalog).Keys | Sort-Object -Unique)
}
function Compare-TGFMigration {
 param($Source,$Target,[string[]]$Known)
 foreach($id in $Source.Packages){[pscustomobject]@{Id=$id;Status=if($id -in $Target.Packages){'Vorhanden'}elseif($id -in $Target.Unknown){'Unbekannt'}elseif($id -in $Known){'Fehlt'}else{'Unbekannt'}}}
 foreach($id in $Source.Unknown){[pscustomobject]@{Id=$id;Status='Unbekannt'}}
}
function Get-TGFMigrationTweakClassification {
 param([Parameter(Mandatory)]$Tweak)
 $command=[string]$Tweak.ApplyCommand;$category=[string]$Tweak.Category
 if($category -match '(?i)gpu|nvidia|amd|intel|hardware|usb|nic|network|driver|mouse|audio|display|monitor|power|cpu|battery|device' -or $command -match '(?i)\\(Enum|ControlSet|NVIDIA|AMD|Intel|MMDevices|Multimedia|Interfaces)\\|powercfg|Get-Pnp|Display|MouseFix'){
  return @{Class='Hardwaregebunden';Reason='Gerät, Treiber, Energie oder Schnittstelle kann am Ziel abweichen.'}
 }
 $plan=@(Get-TGFRegistryPlan $command)
 if(-not $plan.Count -or @($plan|Where-Object {$_.Path -notmatch '^HKCU:\\'}).Count){return @{Class='Systemgebunden';Reason='Kein vollständig erkannter Benutzer-Registryplan oder systemweite Änderung.'}}
 if($Tweak.Quality.Blocked -or [string]$Tweak.Risk -ne 'Safe' -or $Tweak.PolicyTemplate -or $Tweak.MinRevision -or @($Tweak.Editions|Where-Object {$_}).Count -or $Tweak.MaxBuild -gt 0){return @{Class='Systemgebunden';Reason='Richtlinie, erhöhtes Risiko oder eingeschränkte Windows-Version bzw. Edition.'}}
 foreach($target in $plan){
  if($target.Path -notmatch '^HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\Advanced$' -or $target.Name -notin @('HideFileExt','Hidden','ShowSuperHidden','LaunchTo','NavPaneExpandToCurrentFolder','NavPaneShowAllFolders','SeparateProcess')){
   return @{Class='Systemgebunden';Reason='Benutzerwert ist nicht in der konservativen Liste portabler Explorer-Optionen.'}
  }
 }
 return @{Class='Portabel';Reason='Bekannte Explorer-Benutzeroption. Zielversion und gewünschtes Verhalten trotzdem prüfen.'}
}
function Get-TGFMigrationProfileAssessment {
 param($Profile,[array]$Catalog)
 $index=@{};foreach($tweak in $Catalog){$index[$tweak.Id]=$tweak}
 foreach($id in $Profile.tweaks){
  if(-not $index.ContainsKey($id)){[pscustomobject]@{Id=$id;Status='Systemgebunden';Reason='Kennung im Zielkatalog nicht vorhanden.'};continue}
  $result=Get-TGFMigrationTweakClassification $index[$id]
  [pscustomobject]@{Id=$id;Status=$result.Class;Reason=$result.Reason}
 }
}
function ConvertFrom-TGFMigrationProfile {
 param([string]$Json,[string[]]$Known)
 $d=$Json|ConvertFrom-Json -ErrorAction Stop
 if($d -is [array] -or $d.formatVersion -ne 2 -or $d.name -isnot [string] -or $d.name.Length -gt 120 -or [string]::IsNullOrWhiteSpace($d.name) -or $d.tweaks -isnot [array] -or $d.tweaks.Count -eq 0 -or $d.tweaks.Count -gt 2000){throw 'Ungültiges TGF-Profil.'}
 $seen=@{};foreach($id in $d.tweaks){if($id -isnot [string] -or $id -notin $Known -or $seen.ContainsKey($id)){throw 'Unbekannte oder doppelte Tweak-ID.'};$seen[$id]=$true}
 return @{formatVersion=2;name=$d.name;tweaks=@($d.tweaks)}
}
function New-TGFMigrationManifest {
 param($Source,$Target,$Profile)
 @{format='tgf-migration-v1';sourcePackages=@($Source.Packages);unknown=@($Source.Unknown);targetPackages=@($Target.Packages);profile=$Profile}
}
function Import-TGFMigrationManifest {
 param([string]$Json,[string[]]$KnownTweaks)
 if($Json.Length -gt 4MB){throw 'Datei ist zu groß.'};$d=$Json|ConvertFrom-Json -ErrorAction Stop
 if($d.format -cne 'tgf-migration-v1' -or $d.sourcePackages -isnot [array] -or $d.targetPackages -isnot [array] -or $d.unknown -isnot [array] -or @($d.sourcePackages).Count -gt 10000 -or @($d.targetPackages).Count -gt 10000 -or @($d.unknown).Count -gt 10000){throw 'Ungültiges Manifest.'}
 foreach($id in @($d.sourcePackages)+@($d.targetPackages)){if($id -isnot [string] -or $id -notmatch '^[A-Za-z0-9][A-Za-z0-9.+_-]{0,127}$'){throw 'Ungültige Paketkennung.'}}
 foreach($id in $d.unknown){if($id -isnot [string] -or $id.Length -gt 256){throw 'Ungültige Auswahl.'}}
 $profile=if($d.profile){ConvertFrom-TGFMigrationProfile ($d.profile|ConvertTo-Json -Depth 6) $KnownTweaks}else{$null}
 New-TGFMigrationManifest @{Packages=@($d.sourcePackages);Unknown=@($d.unknown)} @{Packages=@($d.targetPackages)} $profile
}

# The 16 exact matches already go into setup plans. All other known keys can
# be reviewed individually. An import can only select a row, never run it.
function Get-TGFMigrationDestinations {
    $map=Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'config\winutil-import.json') -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json
    $targets=@{}
    foreach($item in $map.entries){
        if($item.status -ceq 'Vollständig'){continue}
        if($item.key -cnotmatch '\AWPF[A-Za-z0-9._+-]{1,140}\z' -or $targets.ContainsKey($item.key)){throw 'Ungültige WinUtil-Zuordnung.'}
        $targets[$item.key]=[pscustomobject]@{Kind='WinUtil';Id=$item.key;Title=$item.name}
    }
    return $targets
}
