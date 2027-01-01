#Requires -Version 5.1
# This bridge only reads local WinUtil selections and creates an editable TGF plan.
function Get-TGFWinUtilSignature {
 param([array]$Plan)
 $parts=@()
 foreach($r in $Plan){
  if(!$r.Path -or !$r.Name -or $r.Kind -notin 'DWord','String' -or $null -eq $r.Value){return $null}
  $parts+=('{0}|{1}|{2}|{3}' -f $r.Path.ToLowerInvariant(),$r.Name.ToLowerInvariant(),$r.Kind.ToLowerInvariant(),[string]$r.Value)
 }
 return ($parts|Sort-Object) -join ';'
}
function ConvertFrom-TGFWinUtilPlan {
 param([Parameter(Mandatory)][string]$Json,[Parameter(Mandatory)][array]$Catalog,[string[]]$PartialChoices=@())
 if($Json.Length -gt 4MB){throw 'Auswahl ist größer als 4 MiB.'}
 $data=ConvertFrom-Json -InputObject $Json -ErrorAction Stop
 $legacyApps=@()
 if($data -is [string]){$keys=@($data)}
 elseif($data -is [array]){$keys=@($data)}
 elseif($data -and $data -is [pscustomobject]){
  $keys=@()
  foreach($name in 'WPFInstall','WPFTweaks','WPFToggle','WPFFeature','WPFAppx'){
   if($null -ne $data.$name){if($data.$name -is [string]){$keys+=$data.$name}elseif($data.$name -is [array]){$keys+=@($data.$name)}else{throw "Ungültige Auswahlliste $name."}}
  }
  if($null -ne $data.Install){
   if($data.Install -isnot [array] -or $data.Install.Count -gt 10000){throw 'Ungültige Legacy-Installationsliste.'}
   foreach($entry in $data.Install){
    if($entry -is [string]){$keys+=$entry;continue}
    if($entry -isnot [pscustomobject] -or @($entry.PSObject.Properties.Name|Where-Object {$_ -notin 'winget','choco'}).Count -or
       ($null -ne $entry.winget -and $entry.winget -isnot [string]) -or ($null -ne $entry.choco -and $entry.choco -isnot [string])){throw 'Ungültiger Legacy-App-Eintrag.'}
    if($entry.winget){if($entry.winget -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9._+-]{0,148}\z'){throw 'Ungültige Legacy-Paketkennung.'};$legacyApps+=$entry.winget}
    elseif($entry.choco){if($entry.choco -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9._+-]{0,148}\z'){throw 'Ungültige Legacy-Paketkennung.'};$legacyApps+='choco:'+$entry.choco}
   }
  }
  $ignored=@($data.PSObject.Properties.Name|Where-Object {$_ -notin 'WPFInstall','WPFTweaks','WPFToggle','WPFFeature','WPFAppx','Install'})
  if($ignored.Count){throw 'Unbekannte Felder im WinUtil-Export. Nur Auswahlschlüssel sind zulässig.'}
 }else{throw 'WinUtil-Auswahl muss ein Schlüssel oder eine Liste sein.'}
 if((!$keys.Count -and !$legacyApps.Count) -or ($keys.Count+$legacyApps.Count) -gt 10000){throw 'Keine oder zu viele Auswahlschlüssel.'}
 foreach($key in $keys){if($key -isnot [string] -or $key.Length -gt 150 -or $key -cnotmatch '\A[A-Za-z0-9._+-]+\z'){throw 'Ungültiger Auswahlschlüssel.'}}
 $mapping=Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) 'config\winutil-import.json') -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($mapping.format -cne 'tgf-winutil-map-v1' -or $mapping.version -cne '26.12.13'){throw 'Unbekannte Zuordnungsversion.'}
 $entries=@{};foreach($e in $mapping.entries){if($entries.ContainsKey($e.key)){throw 'Doppelte Zuordnung.'};$entries[$e.key]=$e}
 $index=@{};foreach($t in $Catalog){$index[$t.Id]=$t}
 $featureIds=@(Get-TGFFeatureChoices|ForEach-Object Id)
 $appMap=Get-TGFImportedAppMap;$apps=Get-TGFQueueCatalog
 $packages=[Collections.Generic.List[string]]::new();$tweaks=[Collections.Generic.List[string]]::new();$features=[Collections.Generic.List[string]]::new();$removeApps=[Collections.Generic.List[string]]::new();$rows=[Collections.Generic.List[object]]::new()
 $seen=@{};$targets=@{};$choices=[Collections.Generic.List[object]]::new();$consumed=@{}
 foreach($key in $keys){
  if($seen.ContainsKey($key)) {continue};$seen[$key]=$true
  $status='Ungeprüft';$reason='Kein geprüfter TGF-Eintrag für diesen Schlüssel.';$resolved=''
  if($appMap.ContainsKey($key)){
   $id=$appMap[$key].id
   if($apps.ContainsKey($id)){if(!$packages.Contains($id)){$packages.Add($id)};$resolved=$id;$status='Vollständig';$reason='Bekannte Paketkennung. Installation bleibt eine separate Auswahl.'}
  }elseif($entries.ContainsKey($key)){
   $e=$entries[$key];$status=[string]$e.status;$reason=[string]$e.reason
   if($status -ceq 'Vollständig' -and $e.kind -ceq 'tweak'){
    $id=[string]$e.id;$t=$index[$id]
    if(-not $t -or -not (Test-TGFSetupTweak -Tweak $t)){$status='Ungeprüft';$reason='TGF-Kennung fehlt oder ist nicht mehr für den Plan freigegeben.'}
    else{
     $plan=@(Get-TGFRegistryPlan $t.ApplyCommand)
     $fp=Get-TGFWinUtilSignature $plan
     if(-not $fp -or $fp -cne $e.signature){$status='Ungeprüft';$reason='TGF-Zielwerte haben sich gegenüber der geprüften Zuordnung geändert.'}
     else{
      $collision=@($plan|ForEach-Object {"$($_.Path)\$($_.Name)"}|Where-Object {$targets.ContainsKey($_) -and $targets[$_] -ne $id})
      if($collision.Count){$status='Konflikt';$reason='Dasselbe Ziel ist bereits durch einen anderen ausgewählten Tweak belegt.'}
      else{foreach($p in $plan){$targets["$($p.Path)\$($p.Name)"]=$id};if(!$tweaks.Contains($id)){$tweaks.Add($id)};$resolved=$id}
     }
    }
   }elseif($status -ceq 'Vollständig' -and $e.kind -ceq 'feature'){
    $ids=@($e.ids)
    if(!$ids.Count -or @($ids|Where-Object {$_ -notin $featureIds}).Count){$status='Ungeprüft';$reason='Mindestens eine Funktion ist nicht mehr im TGF-Katalog.'}
    else{foreach($id in $ids){if(!$features.Contains($id)){$features.Add($id)}};$resolved=$ids -join ', '}
   }elseif($status -ceq 'Vollständig'){$status='Ungeprüft';$reason='Unbekannter Zuordnungstyp.'}
   if($status -cne 'Vollständig' -and $e.kind -ceq 'tweak'){
    $selected=@()
    foreach($part in @($e.partialCandidates)){
     $id=[string]$part.id;$t=$index[$id];$token=$key+'|'+$id
     if(-not $t -or -not (Test-TGFSetupTweak -Tweak $t)){continue}
     $plan=@(Get-TGFRegistryPlan $t.ApplyCommand)
     if(-not $plan.Count -or (Get-TGFWinUtilSignature $plan) -cne $part.signature -or -not $e.signature){continue}
     $sourceTargets=@(([string]$e.signature) -split ';')
     if(@((([string]$part.signature) -split ';')|Where-Object {$_ -cnotin $sourceTargets}).Count){continue}
     $label=if($t.NameDE){$t.NameDE}else{$t.Name}
     $choices.Add([pscustomobject]@{Token=$token;Key=$key;Id=$id;Name=$label;Label=("$key · $id · $label");Description=([string]$t.DescriptionDE);SourceReason=[string]$e.reason})
     if($token -cin $PartialChoices){
      $consumed[$token]=$true
      $collision=@($plan|ForEach-Object {"$($_.Path)\$($_.Name)"}|Where-Object {$targets.ContainsKey($_) -and $targets[$_] -ne $id})
      if($collision.Count){$status='Konflikt';$reason='Teilübernahme: ein Ziel ist bereits durch einen anderen TGF-Tweak belegt.'}
      else{
       foreach($p in $plan){$targets["$($p.Path)\$($p.Name)"]=$id}
       if(!$tweaks.Contains($id)){$tweaks.Add($id)}
       $selected+=$id
       if($status -cne 'Konflikt'){$status='Teilübernahme'}
      }
     }
    }
    if($selected.Count){
     $resolved=$selected -join ', '
     if($status -cne 'Konflikt'){$reason='Explizit ausgewählte identische Registry-Ziele. Übrige Schritte lassen sich separat als Windows-Ablauf prüfen. '+$e.reason}
    }elseif($e.partialCandidates.Count -and $status -cne 'Konflikt'){$reason+=' Teilziele sind optional auswählbar.'}
   }
   if($e.kind -ceq 'appx' -and $e.appxId){
    $id=[string]$e.appxId;$token=$key+'|APPX:'+$id
    $appx=@(Get-TGFAppxChoices|Where-Object {$_.Id -ceq $id})
    if($appx.Count -eq 1){
     $choices.Add([pscustomobject]@{Token=$token;Key=$key;Id=$id;Name=$appx[0].Name;Label=("$key · $id · ENTFERNEN");Description='App-Entfernung wird für das aktuelle Konto vorgemerkt. WinUtil entfernt teilweise für alle Benutzer und kann Zusatzaktionen enthalten. Bestand und Folgen vor Anwendung prüfen.';SourceReason=[string]$e.reason})
     if($token -cin $PartialChoices){
      $consumed[$token]=$true;if(!$removeApps.Contains($id)){$removeApps.Add($id)}
      $resolved=$id;$status='Teilübernahme';$reason='App-Entfernung für das aktuelle Konto vorgemerkt. WinUtil kann andere Konten und Zusatzaktionen betreffen. TGF prüft den Bestand vor Anwendung.'
     }else{$reason+=' Die Entfernung ist optional einzeln auswählbar.'}
    }
   }
   if($e.status -cne 'Vollständig'){
    if($status -ceq 'Ungeprüft'){$status='Einzelaktion'}
    $reason+=' In TGF: Windows-Setup → Windows-Aktionen. „Einzelaktion prüfen“ zeigt die verfügbaren Optionen und Einschränkungen.'
   }

  }
  if($resolved){$reason='TGF: '+$resolved+'. '+$reason}
  $rows.Add([pscustomobject]@{Id=$key;Status=$status;Reason=$reason;Mapped=$resolved})
 }
 foreach($id in @($legacyApps|Sort-Object -Unique)){
  if($id -notmatch '^choco:' -and $apps.ContainsKey($id)){
   $canonical=$apps[$id].Id;if(!$packages.Contains($canonical)){$packages.Add($canonical)}
   $rows.Add([pscustomobject]@{Id=('Legacy-App: '+$id);Status='Vollständig';Reason=('Bekannte WinGet-ID. TGF: '+$canonical+'. Chocolatey-Daten werden nicht ausgeführt.');Mapped=$canonical})
  }else{$rows.Add([pscustomobject]@{Id=('Legacy-App: '+$id);Status='Ungeprüft';Reason='Diese Paketkennung ist im aktuellen TGF-Katalog nicht bekannt.';Mapped=''})}
 }
 foreach($token in $PartialChoices){if(!$consumed.ContainsKey($token)){throw 'Ungültige oder nicht mehr freigegebene Teilzuordnung.'}}
 return @{Rows=$rows.ToArray();PartialOptions=$choices.ToArray();Plan=[ordered]@{format='tgf-setup-v1';name='WinUtil Import';packages=@($packages.ToArray());tweaks=@($tweaks.ToArray());features=@($features.ToArray());removeApps=@($removeApps.ToArray());updates=$null};SourceVersion='26.12.13'}
}

function Get-TGFWinUtilPreset {
 param([ValidateSet('Standard','Minimal','Advanced','AppxDefault')][string]$Name)
 $path=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\winutil-import.json'
 $mapping=Get-Content -LiteralPath $path -Raw -Encoding UTF8 |ConvertFrom-Json -ErrorAction Stop
 if($mapping.format -cne 'tgf-winutil-map-v1' -or $mapping.version -cne '26.12.13'){throw 'Unbekannte Zuordnungsversion.'}
 $keys=@($mapping.presets.$Name)
 if(-not $keys.Count -or @($keys|Where-Object {$_ -isnot [string] -or $_ -cnotmatch '\AWPF[A-Za-z0-9._+-]{1,140}\z'}).Count){throw 'Ungültiges Preset.'}
 return $keys
}
function Read-TGFWinUtilJsonFile {
 param([Parameter(Mandatory)][string]$Path)
 $file=Get-Item -LiteralPath $Path -ErrorAction Stop
 if($file.PSIsContainer -or $file.Length -gt 4MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige WinUtil-Datei.'}
 $reader=[IO.StreamReader]::new($file.FullName,[Text.UTF8Encoding]::new($false,$true),$true)
 try{$reader.ReadToEnd()}finally{$reader.Dispose()}
}
