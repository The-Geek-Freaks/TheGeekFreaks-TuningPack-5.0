#Requires -Version 5.1
# Online results are suggestions. Rebuild selections from local IDs, never from downloaded commands.
if(!(Get-Command Get-TGFTweakCatalog -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'TweakEngine.ps1') -ReadOnly}
if(!(Get-Command Get-TGFOnlineBoard -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'OnlineHub.ps1')}
. (Join-Path $PSScriptRoot 'CommunityLab.ps1')
function Get-TGFHubWorkflowText {
 param([string]$Text)
 if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){return [TgfLanguage]::Text($Text)}
 return $Text
}
function Get-TGFHubStamp {
 param($Record)
 $hash=[Security.Cryptography.SHA256]::Create()
 try{
  $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Record -Depth 8 -Compress))
  return [BitConverter]::ToString($hash.ComputeHash($bytes)).Replace('-','')
 }finally{$hash.Dispose()}
}
function Read-TGFHubFile {
 param([string]$Path,[int]$Max=1048576)
 if($Path -notmatch '\A[A-Za-z]:\\[^:]+\.json\z'){throw (Get-TGFHubWorkflowText 'Wähle eine lokale JSON-Datei aus.')}
 $file=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($file.PSIsContainer -or $file.Length -gt $Max -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw (Get-TGFHubWorkflowText 'Ungültige, verknüpfte oder zu große Datei.')}
 try{
  $raw=[IO.File]::ReadAllText($file.FullName,[Text.UTF8Encoding]::new($false,$true))
  if(!$raw.TrimStart().StartsWith('{')){throw 'JSON'}
  return ($raw|ConvertFrom-Json -ErrorAction Stop)
 }catch{throw (Get-TGFHubWorkflowText 'Lokale Profildatei ist kein gültiges UTF-8-JSON.')}
}
function Read-TGFHubProfileFile {
 param([string]$Path)
 $doc=Read-TGFHubFile $Path
 if($doc -is [array] -or $doc.tweaks -isnot [array] -or @($doc.tweaks|Where-Object {$_ -isnot [string]}).Count){
  throw (Get-TGFHubWorkflowText 'Diese Datei enthält keine gültige Liste von Tweak-IDs.')
 }
 # Validate IDs against this installation. Ignore file-supplied commands, scores and paths.
 $name='TGF'
 foreach($candidate in $doc.name,$doc.id){
  if($candidate -is [string] -and $candidate -cmatch '\A[\p{L}\p{N}][\p{L}\p{M}\p{N} _-]{0,59}\z' -and $candidate -ceq $candidate.Trim()){$name=$candidate;break}
 }
 $payload=New-TGFOnlinePayload -Kind profile -Alias 'Local' -Score 0 -ProfileName $name -ShareProfile -TweakIds $doc.tweaks -WindowsBuild (Get-TGFHubBuild)
 $identity=(Get-TGFHubStamp @('local-profile',$payload.profileName,$payload.tweakIds)).Substring(0,32).ToLowerInvariant()
 $payload|Add-Member -NotePropertyName id -NotePropertyValue $identity
 $payload|Add-Member -NotePropertyName LocalFile -NotePropertyValue $true
 return $payload
}
function Get-TGFHubBuild {
 return [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber
}
function Get-TGFHubMeasurement {
 param([string]$Kind)
 $folder=Join-Path $env:LOCALAPPDATA 'TGF5\benchmarks'
 if($Kind -eq 'dns'){
  $file=Join-Path $folder 'dns_latest.json'
  if(!(Test-Path -LiteralPath $file -PathType Leaf)){throw (Get-TGFHubWorkflowText 'DNS-Benchmark starten. Für eine Empfehlung benötigst du mindestens zehn A-Abfragen pro Server über IPv4 und ein eindeutiges Ergebnis.')}
  $d=Read-TGFHubFile $file 4096
  Assert-TGFOnlineFields $d @('kind','score','provider','runs','created')
  if($d.kind -cne 'dns' -or $d.provider -cnotmatch '^[A-Za-z0-9_-]{1,40}$' -or $d.runs -lt 10 -or $d.runs -gt 40){throw (Get-TGFHubWorkflowText 'Kein gültiges DNS-Ergebnis vorhanden.')}
  Assert-TGFOnlineNumber $d.score 0 60000
  return @{Score=$d.score;Provider=$d.provider;Runs=$d.runs;WindowsBuild=(Get-TGFHubBuild);CpuClass='';GpuClass='';Ids=@();When=$d.created}
 }
 $files=@(Get-ChildItem -LiteralPath $folder -File -Filter 'benchmark_*.json' -ErrorAction SilentlyContinue|Sort-Object LastWriteTimeUtc -Descending)
 if(!$files.Count){throw (Get-TGFHubWorkflowText 'Führe zuerst einen Systembenchmark durch.')}
 $d=Read-TGFHubFile $files[0].FullName 8MB
 $cfg=$d.ComparisonConfig
 if($d.SchemaVersion -ne 5 -or $cfg.Method -cne 'tgf-benchmark-v5-aligned7-sleep300' -or $cfg.Runs -notin 1,3,5){throw (Get-TGFHubWorkflowText 'Das letzte Ergebnis ist mit dieser Liste nicht vergleichbar.')}
 if($Kind -eq 'system'){
  if($d.Incomplete -or $cfg.SkipGPU -or $d.Details.GPU.Available -ne $true -or !$cfg.GPU -or $cfg.GPU -match '(?i)Microsoft Basic|WARP|software (adapter|renderer)'){throw (Get-TGFHubWorkflowText 'Die Systemliste verlangt alle fünf Messungen mit Hardware-GPU. Für CPU-Ergebnisse wähle die CPU-Liste.')}
  $score=0.0
  foreach($n in 'CPU','GPU','RAM','Disk','Latency'){Assert-TGFOnlineNumber $d.Scores.$n 0.01 1000;$score+=[double]$d.Scores.$n}
  if([Math]::Abs($score-[double]$d.TotalScore) -gt 0.011){throw (Get-TGFHubWorkflowText 'Gesamtergebnis stimmt nicht mit den Messungen überein.')}
  $score=[Math]::Round($score,2)
 }elseif($Kind -eq 'cpu'){
  Assert-TGFOnlineNumber $d.Scores.CPU 0.01 1000
  $score=$d.Scores.CPU
 }else{throw (Get-TGFHubWorkflowText 'Kein Messbereich ausgewählt.')}
 $ids=@()
 if($d.Type -ceq 'After'){$ids=@($d.AppliedTweaks|Where-Object {$_})}
 return @{Score=$score;Provider='';Runs=$cfg.Runs;WindowsBuild=[string]$cfg.OSBuild;CpuClass=(Get-TGFCommunityClass $cfg.CPU CPU);GpuClass=(Get-TGFCommunityClass $cfg.GPU GPU);Ids=$ids;When=$d.Timestamp}
}
function Save-TGFHubProfile {
 param($Profile,[string]$Path)
 if($Path -notmatch '\A[A-Za-z]:\\[^:]+\.json\z'){throw (Get-TGFHubWorkflowText 'Wähle einen lokalen Dateinamen mit der Endung .json.')}
 $file=[IO.Path]::GetFullPath($Path)
 if(Test-Path -LiteralPath $file){throw (Get-TGFHubWorkflowText 'Datei existiert bereits. Bitte einen anderen Namen wählen.')}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Profile|ConvertTo-Json -Depth 4))
 $stream=[IO.File]::Open($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
}
function Open-TGFHubProfile {
 param($Profile)
 $folder=Join-Path $env:LOCALAPPDATA 'TGF5\profile-inbox'
 $null=[IO.Directory]::CreateDirectory($folder)
 if((Get-Item -LiteralPath $folder -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw (Get-TGFHubWorkflowText 'Profilordner darf nicht verknüpft sein.')}
 $id=[guid]::NewGuid().ToString('N')
 $file=Join-Path $folder ($id+'.json')
 Save-TGFHubProfile $Profile $file
 $exe=Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'TGF5.exe'
 Start-Process -FilePath $exe -ArgumentList @('-SharedProfile',$id) -WindowStyle Hidden -ErrorAction Stop
}
function Invoke-TGFHubWorkflow {
 [CmdletBinding()]param([ValidateSet('List','Local','Compare','Save','Open','Preview','Submit','Own','Remove')][string]$Action,
  [ValidateSet('system','cpu','dns','profile')][string]$Kind,[ValidateSet('week','month','all')][string]$Period='all',
  $Row,[string]$Path,[string]$Alias,[string]$ProfileName,[switch]$ShareProfile,[string]$Stamp,[switch]$Confirmed)
 $ErrorActionPreference='Stop'
 $outcome=[pscustomobject]@{Success=$false;Message='';Rows=@();Stamp='';CanOpen=$false;Id='';Skipped=0;LocalRow=$null}
 try{
  if($Action -in 'Submit','Open','Remove' -and !$Confirmed){throw (Get-TGFHubWorkflowText 'Bitte zuerst die Aktion bestätigen.')}
  if($Action -eq 'Local'){
   if($Kind -cne 'profile'){throw (Get-TGFHubWorkflowText 'Eintrag passt nicht zur Liste.')}
   $Row=Read-TGFHubProfileFile $Path
   $outcome.LocalRow=$Row
   $Action='Compare'
  }
  switch($Action){
   'List' {
    $skipped=0
    $outcome.Rows=@(Get-TGFOnlineBoard -Kind $Kind -Period $Period -Limit 100 -Skipped ([ref]$skipped))
    $outcome.Skipped=$skipped
    $outcome.Message=if(!$outcome.Rows.Count){(Get-TGFHubWorkflowText 'Noch keine Einträge in diesem Zeitraum.')}else{(Get-TGFHubWorkflowText 'Freiwillig geteilte, nicht unabhängig geprüfte Angaben. Nur ausdrücklich freigegebene Profile lassen sich öffnen.')}
   }
   'Own' {
    $outcome.Rows=@(Get-TGFOnlineOwnEntries)
    $outcome.Skipped=@($outcome.Rows|Where-Object Unreadable).Count
    $outcome.Message=Get-TGFHubWorkflowText 'Auf diesem Windows-Konto gespeicherte Freigaben.'
   }
   'Remove' {
    if($Row.Unreadable){throw (Get-TGFHubWorkflowText 'Das Löschrecht für diesen Eintrag ist auf diesem PC nicht lesbar. Die Datei bleibt erhalten.')}
    if(!$Row.Id -or $Row.Kind -cne $Kind){throw (Get-TGFHubWorkflowText 'Keine eigene Freigabe ausgewählt.')}
    $r=Remove-TGFOnlineEntry -Id $Row.Id -Confirmed
    $outcome.Message=Get-TGFHubWorkflowText $r.Message
   }
   {$_ -in 'Compare','Open','Save'} {
    if(!$Row -or $Row.kind -cne $Kind -or !(Test-TGFOnlineId $Row.id)){throw (Get-TGFHubWorkflowText 'Eintrag passt nicht zur Liste.')}
    $lines=@()
    if($Row.LocalFile){$lines+=Get-TGFHubWorkflowText 'Nur lokal geprüft. Es wurden keine Daten gesendet.'}
    if($Kind -ne 'profile'){
     try{
      $my=Get-TGFHubMeasurement $Kind
      $unit=if($Kind -eq 'dns'){(Get-TGFHubWorkflowText 'ms · p95, weniger ist besser')}else{(Get-TGFHubWorkflowText 'Punkte')}
      $lines+=((Get-TGFHubWorkflowText 'Eigener Wert {0} · Rangliste {1} · {2}') -f $my.Score,$Row.Score,$unit)
      if($my.WindowsBuild -ne $Row.windowsBuild -or $my.CpuClass -ne $Row.cpuClass -or $my.GpuClass -ne $Row.gpuClass){$lines+=(Get-TGFHubWorkflowText 'Windows-Build oder Hardwareklasse weicht ab. Die Werte sind nur bedingt vergleichbar.')}
     }catch{$lines+=(Get-TGFHubWorkflowText 'Eigener Vergleich fehlt. ')+$_.Exception.Message}
    }
    if($Row.ProfileUnavailable){
     if($Action -ne 'Compare'){throw (Get-TGFHubWorkflowText 'Dieses Profil enthält unbekannte oder gesperrte Einstellungen.')}
     $lines+=(Get-TGFHubWorkflowText 'Dieses Profil enthält unbekannte oder gesperrte Einstellungen. Der Messwert bleibt vergleichbar.')
    }elseif($Row.profileShared -eq $true){
     $profile=ConvertTo-TGFOnlineProfile $Row
     $outcome.Stamp=Get-TGFHubStamp @($Row.Id,$Kind,$profile.name,$profile.tweaks)
     if($Action -eq 'Compare'){
      $catalog=@{};foreach($t in Get-TGFTweakCatalog){$catalog[$t.Id]=$t}
      $compat=Get-TGFSystemCompatibility
      if(!$compat.Success){throw (Get-TGFHubWorkflowText 'Lokale Kompatibilitätsprüfung fehlgeschlagen.')}
      $active=@(Get-TGFAppliedTweaks)
      $lines+=((Get-TGFHubWorkflowText 'Profil {0} · {1} Einstellungen. Im Katalog einzeln prüfen.') -f $profile.name,$profile.tweaks.Count)
      foreach($id in $profile.tweaks){
       $t=$catalog[$id]
       $label=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English -and $t.Name){$t.Name}elseif($t.NameDE){$t.NameDE}else{$t.Name}
       $check=Test-TGFTweakCompatibility -TweakId $id -CompatibilityResult $compat
       $state=if(!$t.IsApplicable() -or !$check.Safe){(Get-TGFHubWorkflowText 'Nicht geeignet')}elseif($id -in $active){(Get-TGFHubWorkflowText 'Im Journal aktiv')}else{((Get-TGFHubWorkflowText 'Risiko {0}') -f $t.Risk)}
       $lines+="$id · $label · $state"
      }
      $outcome.CanOpen=$true
     }else{
      if(!$Stamp -or $Stamp -cne $outcome.Stamp){throw (Get-TGFHubWorkflowText 'Die Profilvorschau ist nicht mehr aktuell.')}
      if($Action -eq 'Save'){Save-TGFHubProfile $profile $Path;$lines=@((Get-TGFHubWorkflowText 'TGF-Profil lokal gespeichert. Keine Einstellung geändert.'))}
      else{Open-TGFHubProfile $profile;$lines=@((Get-TGFHubWorkflowText 'Der Katalog prüft das Profil. Es wird nichts automatisch angewendet.'))}
     }
    }elseif($Action -eq 'Compare'){$lines+=(Get-TGFHubWorkflowText 'Es wurde kein Profil freigegeben.')}else{throw (Get-TGFHubWorkflowText 'Dieser Eintrag enthält kein freigegebenes Profil.')}
    $outcome.Message=$lines -join [Environment]::NewLine
   }
   {$_ -in 'Preview','Submit'} {
    if($Alias -cnotmatch '\A[a-zA-Z0-9_-]{2,24}\z' -or $Alias -notmatch '[a-zA-Z0-9]'){throw (Get-TGFHubWorkflowText 'Gib ein Pseudonym mit 2 bis 24 Zeichen ein.')}
    if($Kind -eq 'profile'){
     if(!$ShareProfile){throw (Get-TGFHubWorkflowText 'Profilfreigabe fehlt.')}
     $d=Read-TGFHubFile $Path
     if($d -is [array] -or $d.tweaks -isnot [array] -or @($d.tweaks|Where-Object {$_ -isnot [string]}).Count){throw (Get-TGFHubWorkflowText 'Wähle ein TGF-Profil mit einer Liste von Kennungen.')}
     $my=@{Score=0;Runs=1;WindowsBuild=Get-TGFHubBuild;CpuClass='';GpuClass='';Ids=$d.tweaks;Provider='';When=''}
    }else{$my=Get-TGFHubMeasurement $Kind}
    $selected=@()
    if($ShareProfile){
     if($Kind -eq 'dns'){throw (Get-TGFHubWorkflowText 'DNS-Messungen enthalten kein Tweak-Profil.')}
     $selected=@($my.Ids)
     if(!$selected.Count){throw (Get-TGFHubWorkflowText 'Keine aktiven Tweak-IDs in der Messung. Führe eine Nachher-Messung mit angewendeter Auswahl aus oder teile ein Profil separat.')}
    }else{$ProfileName=''}
    $payload=New-TGFOnlinePayload -Kind $Kind -Alias $Alias -Score $my.Score -ProfileName $ProfileName -TweakIds $selected -ShareProfile:$ShareProfile -CpuClass $my.CpuClass -GpuClass $my.GpuClass -WindowsBuild $my.WindowsBuild -Runs $my.Runs -Provider $my.Provider
    $outcome.Stamp=Get-TGFHubStamp @($Kind,$my.When,$payload)
    if($Action -eq 'Submit'){
     if(!$Stamp -or $Stamp -cne $outcome.Stamp){throw (Get-TGFHubWorkflowText 'Angaben oder Messergebnis geändert. Bitte neu prüfen.')}
     $r=Send-TGFOnlineEntry -Payload $payload -Confirmed
     $outcome.Message=Get-TGFHubWorkflowText $r.Message;$outcome.Id=$r.Id
    }else{
     $outcome.Message=(Get-TGFHubWorkflowText 'Öffentlich auf thegeekfreaks.de mit UTC-Zeit und den unten gezeigten Daten. Verwende ein Pseudonym. Webserver und Vermittlungsdienste können deine IP-Adresse protokollieren. Das Löschrecht bleibt auf diesem Windows-Konto. Ohne diese lokale Datei ist eine Löschung nur durch den Betreiber möglich.')+[Environment]::NewLine+($payload|ConvertTo-Json -Depth 5)
    }
   }
   default {throw (Get-TGFHubWorkflowText 'Unbekannte Aktion.')}
  }
  $outcome.Success=$true
 }catch{
  $message=$_.Exception.Message
  if($message -like 'Ungültiges Feld: *'){$outcome.Message=(Get-TGFHubWorkflowText 'Ungültiges Feld: {0}') -f $message.Substring('Ungültiges Feld: '.Length)}
  else{$outcome.Message=Get-TGFHubWorkflowText $message}
 }
 return $outcome
}
