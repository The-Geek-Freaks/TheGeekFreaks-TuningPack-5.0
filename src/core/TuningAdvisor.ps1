#Requires -Version 5.1
$script:TGFAdvisorRoles=@('Gaming','Streaming','Studio','Remote','VM','Bluetooth','VR','AntiCheat')
$script:TGFAdvisorRolePath=Join-Path $env:LOCALAPPDATA 'TGF5\advisor-roles.json'
function Get-TGFUseConflicts {
 param([string[]]$TweakIds=@(),[string[]]$Roles=@())
 $rules=@(
  @{Ids=@('TGF-50-APP-CAMERA','TGF-50-APP-MIC');Roles=@('Studio','Streaming','Remote','Gaming');Message='Beschränkter Kamera- oder Mikrofonzugriff kann Anrufe und Aufnahmen verhindern.'},
  @{Ids=@('TGF-50-APP-SPACE','TGF-50-APP-MOTION','TGF-50-APP-GAZE');Roles=@('VR');Message='Die App-Richtlinie kann Raum-, Bewegungs- oder Blickdaten für VR sperren.'},
  @{Ids=@('TGF-50-APP-CAPTURE','TGF-50-APP-BORDER');Roles=@('Streaming','Remote','Studio');Message='Die Aufnahme kann einen sichtbaren Rahmen erhalten oder von Windows abgelehnt werden.'},
  @{Ids=@('TGF-50-APP-TRUSTED','TGF-50-APP-RADIOS');Roles=@('Bluetooth','VR');Message='Prüfe, ob die Zubehör-App auf das Gerät oder die Funksteuerung angewiesen ist.'},
  @{Ids=@('TGF-50-APP-BACKGROUND','TGF-50-APP-MESSAGES','TGF-50-APP-MAIL');Roles=@('Remote');Message='Nachrichten oder E-Mails können in betroffenen Apps verspätet eintreffen oder fehlen.'},
  @{Ids=@('TGF-FPS-002','TGF-GAM-001','TGF-GAM-012','TGF-GPU-011','TGF-OVL-009','TGF-PWR-GAMEDVR-001','TGF-PWR-GAMEBAR-001');Roles=@('Streaming');Message='Die Windows-Spielaufnahme oder Game Bar kann für Clips und Streaming fehlen.'},
  @{Ids=@('TGF-HCS-002','TGF-KERN-003','TGF-LATE-008','TGF-MIT-002','TGF-TMR-012');Roles=@('VM');Message='Eine Abschaltung des Hypervisors kann WSL, Sandbox oder virtuelle Maschinen beeinträchtigen.'},
  @{Ids=@('TGF-FPS-024','TGF-KHV-003','TGF-LEG-021','TGF-SVC-007-SERVICES-ADVANCED');Roles=@('Bluetooth','Studio','VR');Message='Bluetooth-Geräte und drahtlose Audiogeräte können ausfallen.'},
  @{Ids=@('TGF-AUD-007-AUDIO-EXTENDED','TGF-AUD-010-AUDIO-LATENCY');Roles=@('Studio','Streaming');Message='Die Audio-Dienstwiederherstellung kann für laufende Produktionen wichtig sein.'}
 )
 foreach($rule in $rules){foreach($id in $rule.Ids){if($id -in $TweakIds -and @($Roles|Where-Object {$_ -in $rule.Roles}).Count){[pscustomobject]@{Id=$id;Message=$rule.Message}}}}
}
function ConvertFrom-TGFAdvisorPlan {
 param([Parameter(Mandatory)][string]$Json)
 if($Json.Length -gt 1MB){throw 'Plan ist größer als 1 MiB.'}
 $d=$Json|ConvertFrom-Json -ErrorAction Stop
 if($d.format -cne 'tgf-setup-v1'){throw 'Unbekanntes Planformat.'}
 $ids=@()
 foreach($field in 'tweaks','tweakIds'){foreach($id in @($d.$field)){if($null -eq $id){continue};if($id -isnot [string] -or $id -notmatch '^[A-Za-z0-9_-]{1,100}$'){throw 'Ungültige Kennung.'};$ids+=$id}}
 @($ids|Sort-Object -Unique)
}
function Get-TGFAdvisorHardware {
 $rows=[Collections.Generic.List[object]]::new()
 foreach($item in @(@{Class='Win32_Processor';Label='CPU'},@{Class='Win32_VideoController';Label='GPU'},@{Class='Win32_ComputerSystem';Label='System'},@{Class='Win32_DiskDrive';Label='Datenträger'},@{Class='Win32_NetworkAdapter';Label='Netzwerk'})){
  try {
   $values=@(Get-CimInstance -ClassName $item.Class -ErrorAction Stop|Where-Object {$_ -and ($item.Class -ne 'Win32_NetworkAdapter' -or $_.PhysicalAdapter)}|Select-Object -First 8)
   $value=if($values.Count){($values|ForEach-Object {if($_.Name){$_.Name}elseif($_.Model){$_.Model}}|Where-Object {$_}) -join ', '}else{'Unbekannt'}
   $rows.Add([pscustomobject]@{Id=$item.Label;Message=$value})
  }catch{$rows.Add([pscustomobject]@{Id=$item.Label;Message='Abfrage nicht verfügbar'})}
 }
 try{$battery=@(Get-CimInstance Win32_Battery -ErrorAction Stop);if($battery.Count){$rows.Add([pscustomobject]@{Id='Notebook';Message='Akku vorhanden'})}}catch{}
 try{$computer=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop;if($computer.TotalPhysicalMemory -gt 0){$rows.Add([pscustomobject]@{Id='RAM';Message=[math]::Round($computer.TotalPhysicalMemory/1GB,1)})}}catch{}
 try{
  . (Join-Path $PSScriptRoot 'HardwareDoctor.ps1')
  $sets=@(Get-TGFWindowsCpuSets)
  $classes=@($sets|Select-Object -ExpandProperty Efficiency -Unique)
  if($classes.Count -gt 1){$rows.Add([pscustomobject]@{Id='Hybrid';Message='Unterschiedliche Effizienzklassen'})}
 }catch{}
 return $rows.ToArray()
}
function Get-TGFAdvisorRecommendations {
 param([string[]]$Roles,$Hardware)
 $out=[Collections.Generic.List[object]]::new()
 $out.Add([pscustomobject]@{Id='Stabilität';Message='Stabilitätscheck und Änderungswächter zeigen Ereignisse und gesicherte Abweichungen.'})
 if('Gaming' -in $Roles){$out.Add([pscustomobject]@{Id='TGF-FPS-001';Message='Windows-Spielmodus prüfen. Nutzen und Kompatibilität hängen vom Spiel ab.'})}
 if('Streaming' -in $Roles){$out.Add([pscustomobject]@{Id='Studio Doctor';Message='OBS-Protokoll sowie Aufnahme und Encoder prüfen, bevor Funktionen abgeschaltet werden.'})}
 if('Studio' -in $Roles){$out.Add([pscustomobject]@{Id='Audioprofile';Message='Audiogeräte und Sitzung sichern. Treiberpuffer in der Audioanwendung prüfen.'})}
 if('Remote' -in $Roles){$out.Add([pscustomobject]@{Id='Netzwerklabor';Message='Vor Adapteränderungen Remote-Zugang und Wiederherstellung vorbereiten.'})}
 if('VM' -in $Roles){$out.Add([pscustomobject]@{Id='TGF-DEV-007';Message='Virtual Machine Platform nur bei Bedarf prüfen. VBS und Hypervisor nicht pauschal deaktivieren.'})}
 if('Bluetooth' -in $Roles -or 'VR' -in $Roles){$out.Add([pscustomobject]@{Id='USB & Maus';Message='Gerätezuordnung prüfen. Ein Dienststopp kann Funkgeräte oder VR beeinträchtigen.'})}
 if('AntiCheat' -in $Roles){$out.Add([pscustomobject]@{Id='Gaming-Center';Message='Spiel- und Anti-Cheat-Kompatibilität vor Prozessoptionen prüfen.'})}
 if($Hardware){
  $cpu=[string]$Hardware.CPU;$gpu=[string]$Hardware.GPU
  if($cpu -match '(?i)Threadripper|EPYC'){$out.Add([pscustomobject]@{Id='Hardware Doctor';Message='Threadripper/EPYC: NUMA-Knoten und zugelassene Prozessoren prüfen. Eine pauschale Kernbindung kann Leistung verschlechtern.'})}
  if($cpu -match '(?i)Ryzen.*X3D'){$out.Add([pscustomobject]@{Id='TGF-FPS-001';Message='Ryzen X3D: Spielmodus und installierten Chipsatztreiber prüfen. Modellname allein belegt keine Cache-Zuordnung.'})}
  if($cpu -match '(?i)Intel' -and $Hardware.Hybrid -eq $true){$out.Add([pscustomobject]@{Id='Hardware Doctor';Message='Unterschiedliche CPU-Effizienzklassen gemeldet. Die Zuordnung zu P- und E-Kernen ist damit allein nicht bewiesen.'})}
  if($gpu -match '(?i)NVIDIA|GeForce|Quadro'){$out.Add([pscustomobject]@{Id='Gaming-Center';Message='NVIDIA erkannt. Reflex im unterstützten Spiel und Limiter einzeln prüfen.'})}
  if($gpu -match '(?i)AMD|Radeon'){$out.Add([pscustomobject]@{Id='Displays & Grafik';Message='AMD-Grafik erkannt. VRR-Unterstützung und spielbezogene Treiberoptionen prüfen.'})}
  if($gpu -match '(?i)Intel'){$out.Add([pscustomobject]@{Id='Displays & Grafik';Message='Intel-Grafik erkannt. Aktiven Adapter pro Spiel und Treiber prüfen.'})}
  if($Hardware.Notebook -eq $true){$out.Add([pscustomobject]@{Id='Energie im Detail';Message='Notebook erkannt. Netz- und Akkubetrieb getrennt betrachten; Temperatur und Leistungsgrenzen beeinflussen Ergebnisse.'})}
  if($Hardware.Storage -match '(?i)NVMe'){$out.Add([pscustomobject]@{Id='Hardware Doctor';Message='NVMe gemeldet. Temperatur und verfügbare Zuverlässigkeitszähler beachten.'})}
  if($Hardware.Storage -match '(?i)SATA'){$out.Add([pscustomobject]@{Id='Hardware Doctor';Message='SATA gemeldet. Laufwerkszustand und freien Platz separat prüfen.'})}
  if($Hardware.Network -match '(?i)Wi-Fi|Wireless|WLAN'){$out.Add([pscustomobject]@{Id='Netzwerklabor';Message='WLAN erkannt. Funkqualität und Messort prüfen, bevor Adapterwerte geändert werden.'})}
  if($Hardware.Network -match '(?i)Ethernet|LAN'){$out.Add([pscustomobject]@{Id='Netzwerklabor';Message='Ethernet erkannt. Verbindungsgeschwindigkeit und Fehlerzähler lesend prüfen.'})}
  if($Hardware.RamGB -is [valuetype] -and $Hardware.RamGB -gt 0 -and $Hardware.RamGB -lt 16){$out.Add([pscustomobject]@{Id='Gaming-Check';Message='Weniger als 16 GiB RAM gemeldet. Freien Speicher vor großen Spielen oder parallelem Streaming prüfen.'})}
 }
 if('Streaming' -in $Roles -and 'Gaming' -in $Roles){$out.Add([pscustomobject]@{Id='Studio Doctor';Message='Gaming und Streaming teilen sich Ressourcen. Aufnahme, GPU-Auslastung und Encoder gemeinsam betrachten.'})}
 return $out.ToArray()
}
function Get-TGFAdvisorRunningRoles {
 $roles=[Collections.Generic.List[string]]::new()
 try{$names=@(Get-Process -ErrorAction Stop|Select-Object -ExpandProperty ProcessName -Unique)}catch{return @()}
 if($names -match '^(obs64|obs32)$'){$roles.Add('Streaming')}
 if($names -match '^(wsl|wslhost|vmwp|vmmemWSL)$'){$roles.Add('VM')}
 if($names -match '^(mstsc|msrdc)$'){$roles.Add('Remote')}
 if($names -match '^(Cubase|Nuendo|REAPER|Ableton Live.*)$'){$roles.Add('Studio')}
 return $roles.ToArray()
}
function ConvertTo-TGFAdvisorContext {
 param([array]$Rows,[bool]$Hybrid=$false,[bool]$Notebook=$false,[double]$RamGB=0)
 $ctx=@{CPU='';GPU='';Storage='';Network='';Hybrid=$Hybrid;Notebook=$Notebook;RamGB=$RamGB}
 foreach($row in $Rows){switch($row.Id){'CPU'{$ctx.CPU=$row.Message} 'GPU'{$ctx.GPU=$row.Message} 'Datenträger'{$ctx.Storage=$row.Message} 'Netzwerk'{$ctx.Network=$row.Message} 'Notebook'{$ctx.Notebook=$true} 'Hybrid'{$ctx.Hybrid=$true} 'RAM'{$ctx.RamGB=[double]$row.Message}}}
 return $ctx
}
function Save-TGFAdvisorRoles {
 param([string[]]$Roles)
 if(@($Roles|Where-Object {$_ -notin $script:TGFAdvisorRoles}).Count){throw 'Unbekannte Rolle.'}
 $dir=Split-Path -Parent $script:TGFAdvisorRolePath
 [void][IO.Directory]::CreateDirectory($dir)
 $temp=$script:TGFAdvisorRolePath+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
 try {
  @{Version=1;Roles=@($Roles|Select-Object -Unique)}|ConvertTo-Json -Compress|Set-Content -LiteralPath $temp -Encoding UTF8 -ErrorAction Stop
  if(Test-Path -LiteralPath $script:TGFAdvisorRolePath){$backup=$temp+'.old';[IO.File]::Replace($temp,$script:TGFAdvisorRolePath,$backup);[IO.File]::Delete($backup)}
  else{[IO.File]::Move($temp,$script:TGFAdvisorRolePath)}
 }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -ErrorAction Stop}}
}
function Get-TGFAdvisorRoles {
 if(-not (Test-Path -LiteralPath $script:TGFAdvisorRolePath)){return @()}
 $item=Get-Item -LiteralPath $script:TGFAdvisorRolePath -ErrorAction Stop
 if($item.Length -gt 65536 -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Rollendatei.'}
 $d=Get-Content -LiteralPath $item.FullName -Encoding UTF8 -Raw|ConvertFrom-Json -ErrorAction Stop
 if($d.Version -ne 1 -or $d.Roles -isnot [array] -or @($d.Roles|Where-Object {$_ -notin $script:TGFAdvisorRoles}).Count){throw 'Ungültige Rollenauswahl.'}
 @($d.Roles|Select-Object -Unique)
}
