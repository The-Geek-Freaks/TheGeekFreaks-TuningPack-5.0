#Requires -Version 5.1
# Legacy programs are never dispatched here. Only the known replacements can write.
function Get-TGFReviewEntries {
 if(!$script:TGFReviewRows){
  if(!(Get-Command Get-TGFTweakCatalog -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'TweakEngine.ps1') -ReadOnly}
  . (Join-Path $PSScriptRoot 'TimerReview.ps1')
  . (Join-Path $PSScriptRoot 'GraphicsPreferences.ps1')
  $rows=@(foreach($t in Get-TGFTweakCatalog){
   if(!$t.Quality.Blocked){continue}
   $id=$t.Id
   $title=$t.NameDE
   $group='Hardware'
   $reason=$t.Quality.Reason
   $route='Info';$options=@()
   $description='Die Ausführung der alten Befehlsfolge bleibt gesperrt.'
   switch($id){
    { $script:TGFTimerReviewIds.ContainsKey($_) } {
     $group='Startparameter';$route='Timer'
     $ids=@($script:TGFTimerReviewIds[$id])
     $title='Windows-Timer · '+($ids -join ' + ')
     $description='Prüft die vorhandene Startkonfiguration. TGF erzwingt keinen Debug-Timer. Bei einer Rücksetzung musst du den PC anschließend selbst neu starten.'
     if($ids.Count -eq 1){$options=@('Bestehende lokale Vorgabe entfernen')}
     else{
      $route='TimerPair'
      $description+=' Die frühere Kombination ist in zwei einzeln prüfbare Parameter aufgeteilt.'
      $options=@('Nur useplatformtick zurücksetzen','Nur disabledynamictick zurücksetzen')
     }
     break
    }
    { $script:TGFGraphicsMap.Contains($_) } {
     $group='Grafik';$route='Graphics';$spec=$script:TGFGraphicsMap[$id];$title=$spec.Label
     $description='Experimentell. TGF ändert nur das einzelne Feld '+$spec.Field+' und erhält die anderen Einstellungen. Die Registry-Zuordnung ist nicht von Microsoft zugesichert. Prüfe die Wirkung in den Grafikeinstellungen und im Spiel.'
     $options=@($spec.Label);break
    }
    { $_ -in 'TGF-UIR-012','TGF-VIS-002-VISUAL-EFFECTS','TGF-VIS-001-VISUAL-UI' } {
     $group='Desktop';$route='Visual'
     $title=switch($id){
      'TGF-UIR-012' {'Auswahlausblendung abschalten'}
      'TGF-VIS-002-VISUAL-EFFECTS' {'Menü- und Auswahlausblendung abschalten'}
      default {'Sechs Desktop-Effekte abschalten'}
     }
     $description=if($id -eq 'TGF-VIS-001-VISUAL-UI'){'Menüanimation, Menü- und Auswahlausblendung, QuickInfo-, Auswahlfeld- und Listenanimation werden einzeln gesteuert. Weitere visuelle Effekte bleiben erhalten.'}else{'Verwendet die Windows-Schnittstelle für einzelne Optionen. Menüs können stattdessen gleiten. Andere Desktop-Optionen bleiben erhalten.'}
     $options=@('Einzelne Windows-Effekte ändern');break
    }
    {$_ -in 'TGF-EXE-018','TGF-FPS-081'} {
     $group='Taskleiste';$route='Feeds';$title='Windows 10 · Neuigkeiten und Interessen'
     $description='Blendet den Feed per Windows-Richtlinie für alle Konten aus. Bestehende Vorgaben bleiben erhalten. Abmeldung kann erforderlich sein.'
     $options=@('News-Feed geräteweit deaktivieren');break
    }
    {$_ -in 'TGF-FPS-082','TGF-VIS-012-VISUAL-UI','TGF-W11-004-WIN11-SPECIFIC','TGF-W11-003-WINDOWS11-EXTENDED'} {
     $group='Taskleiste';$route='Widgets';$title='Windows 11 · Widgets'
     $description='Die dokumentierte Geräterichtlinie deaktiviert Widgets für alle Konten. Apps bleiben installiert. Eine Abmeldung kann erforderlich sein.'
     $options=@('Widgets per Richtlinie deaktivieren');break
    }
    {$_ -in 'TGF-FPS-089','TGF-LAB-010','TGF-MEM-004-MEMORY-RAM','TGF-RSP-004'} {
     $group='Multimedia';$route='Reserve';$title='MMCSS · CPU-Reserve wählen'
     $description='Lege die garantierte Reserve für Aufgaben niedriger Priorität fest. Kleine Werte können Hintergrundarbeiten ausbremsen. Für die Rücknahme dieselbe Variante wählen. Keine FPS-Zusage.'
     $options=@(1..9|ForEach-Object {"$($_*10) % Reserve"});break
    }
    {$_ -in 'TGF-AUD-001-AUDIO-LATENCY','TGF-AUD-002-AUDIO-LATENCY','TGF-GAM-009','TGF-GPU-004-GPU-GRAPHICS','TGF-NET-010','TGF-USR-010'} {
     $group='Multimedia';$route='Task'
     $task=switch($id){'TGF-AUD-001-AUDIO-LATENCY'{'Audio'} 'TGF-AUD-002-AUDIO-LATENCY'{'Pro Audio'} default{'Games'}}
     $title="MMCSS · $task"
     $description='Nur Threads, die sich für diese Windows-Aufgabe registrieren, werden berücksichtigt. Hohe Priorität kann andere Aufgaben beeinträchtigen. Die übrigen Teile des Altbefehls entfallen.'
     $options=@("Aufgabe $task · Kategorie High")
     if($task -eq 'Pro Audio'){$options+='Pro Audio · Background Only auf False'}
     break
    }
    'TGF-INTL-005' {
     $group='Energie';$route='Power';$title='Power Throttling für Hintergrundarbeit'
     $description='Schaltet die Windows-Drosselung für Hintergrundarbeit auf unverwalteten Geräten aus. Das kann Verbrauch und Wärmeentwicklung erhöhen. Thermische Schutzfunktionen bleiben unverändert.'
     $options=@('Power Throttling geräteweit ausschalten');break
    }
    {$_ -in 'TGF-FPSE-034','TGF-FPSE-035'} {
     $group='Dienste';$route='Service';$title=if($id -eq 'TGF-FPSE-034'){'Diagnosediensthost'}else{'Diagnosesystemhost'}
     $description='Ändert nur bei bereits beendetem Dienst den manuellen Starttyp. Windows kann Probleme dann schlechter diagnostizieren. Keine erzwungene Beendigung.'
     $options=@('Automatisches Anfordern des Dienstes verhindern');break
    }
    'TGF-BCD-008' {$group='Wiederherstellung';$title='Windows-Wiederherstellung prüfen';$description='Liest die registrierte Windows-Wiederherstellungsumgebung mit REAgentC. Die Startreparatur wird nicht abgeschaltet.';break}
    'TGF-BIOS-013' {$title='ACPI-Temperaturzonen';$description='Zeigt nur die von der Firmware gemeldeten Zonen. Diese Werte dürfen nicht als CPU-Kerntemperatur interpretiert werden.';break}
    {$_ -in 'TGF-FPS-092','TGF-FPS-094','TGF-KRN-012','TGF-KRN-014','TGF-LATE-013','TGF-LATE-014'} {
     $group='Multimedia';$route='GamesPriority';$title='MMCSS · Aufgabenpriorität für Games'
     $description='Die alten Felder für GPU und E/A bleiben ungenutzt. Als Alternative kannst du die relative Priorität der bei Games registrierten Threads ändern. Alle sechs Altkennungen verwenden denselben Schalter. Kein Einfluss auf die GPU-Auswahl oder garantierte FPS.'
     $options=@(1..8|ForEach-Object {"Aufgabenpriorität $_"});break
    }
    {$_ -in 'TGF-BIOS-005','TGF-NV-001-NVIDIA-AMD','TGF-NV-016','TGF-AMD-013'} {
     $title='Resizable BAR · Grafikadapter prüfen'
     $description='Ermittelt Adapter und Treiber. Prüfe Resizable BAR im Treiber des jeweiligen Herstellers und im UEFI. Ein pauschaler Registry-Pfad identifiziert die Grafikkarte nicht.';break
    }
    'TGF-DX-001' {
     $group='Grafik';$route='Flip';$title='Fensterspiele · Flip-Modell'
     $description='Windows 11 kann kompatible DX10/11-Fensterspiele auf das Flip-Modell umstellen. Gleiche Option wie TGF-DX-003. Kein Erzwingen von DirectFlip oder Treiberfunktionen.'
     $options=@('Optimierungen für Fensterspiele aktivieren');break
    }
    'TGF-DX-002' {$group='Grafik';$title='WARP · Grafikadapter prüfen';$description='Der alte Schlüssel ist kein verlässlicher Schalter für Software-Rendering. Einen getrennten WARP-Funktionstest findest du unter 3D-Rendering.';break}
    'TGF-DX-006' {
     $group='Grafik';$route='Shader';$title='Direct3D-Shadercache'
     $description='Verschiebt bis zu 50 geschlossene Cachedateien mit höchstens 8 MiB je Datei in eine lokale Quarantäne. Windows baut den Cache bei Bedarf neu auf. Die erste Nutzung kann langsamer sein. Bei Namenskonflikten bleiben beide Versionen erhalten.'
     $options=@('Cachedateien in Quarantäne verschieben');break
    }
    'TGF-PWE-014' {
     $group='Energie';$route='Cooling';$title='Systemkühlung im Energieplan'
     $description='Windows-Richtlinie für Lüfter und Leistungsbegrenzung. Der thermische Schutz von CPU und GPU bleibt erhalten. Die Umsetzung hängt von Firmware und Hardware ab.'
     $options=@('Netzbetrieb · Aktiv','Netzbetrieb · Passiv','Akkubetrieb · Aktiv','Akkubetrieb · Passiv');break
    }
    'TGF-GPU-010-GPU-GRAPHICS' {
     $group='Grafik';$route='AppGraphics';$title='GPU-Auswahl je Anwendung'
     $description='Wähle die lokale EXE-Datei aus. TGF ändert nur ihre Windows-Grafikpräferenz. Es startet keine Anwendung. Ob die Vorgabe wirkt, hängt von den verfügbaren Grafikadaptern ab.'
     $options=@('Hochleistung','Energiesparen');break
    }
    default {$group='Grafik';$description='Die alte DirectX-Vorgabe ist nicht belegt. Prüfe die angezeigten Grafiktreiber. Der Shader-Cache wird nicht verändert.'}
   }
   [pscustomobject]@{Id=$id;Title=$title;Original=$t.NameDE;Group=$group;Reason=$reason;Description=$description;Options=[string[]]$options;Route=$route;CanUndo=($options.Count -gt 0);Status=$(if($options.Count){'Einzelaktion'}else{'Diagnose'})}
  })
  $script:TGFReviewRows=$rows
 }
 $script:TGFReviewRows
}

function Get-TGFReviewStamp {
 param($Entry,$Option,$State)
 $values=@($Entry.Id,$Entry.Route,$Option,[Security.Principal.WindowsIdentity]::GetCurrent().User.Value,$State)
 $hash=[Security.Cryptography.SHA256]::Create()
 try{[BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $values -Compress -Depth 7)))).Replace('-','')}
 finally{$hash.Dispose()}
}

function Get-TGFReviewDiagnosis {
 param($Entry)
 if($Entry.Group -eq 'Multimedia'){
  $base='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games'
  $v=Get-ItemProperty -LiteralPath $base -ErrorAction Stop
  return "Aktuelle Aufgabe Games · Kategorie $($v.'Scheduling Category') · GPU Priority $($v.'GPU Priority') · SFIO Priority $($v.'SFIO Priority'). Die letzten beiden Werte haben laut Microsoft keine Wirkung."
 }
 if($Entry.Id -eq 'TGF-BCD-008'){
  $exe=Join-Path ([Environment]::SystemDirectory) 'reagentc.exe'
  $text=& $exe /info 2>&1
  if($LASTEXITCODE){throw 'Windows-Wiederherstellungsumgebung konnte nicht abgefragt werden.'}
  return ($text -join [Environment]::NewLine).Trim()
 }
 if($Entry.Id -eq 'TGF-BIOS-013'){
  $zones=@(Get-CimInstance -Namespace root/wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue)
  $lines=@(foreach($z in $zones){if($z.CurrentTemperature -gt 0 -and $z.CurrentTemperature -lt 5000){'{0} · {1:N1} °C' -f $z.InstanceName,($z.CurrentTemperature/10-273.15)}})
  if(!$lines.Count){return 'Keine lesbare ACPI-Temperaturzone gemeldet. Eine Kerntemperatur wird daraus nicht abgeleitet. Prüfe CPU- und GPU-Temperatur mit dem Werkzeug des Hardwareherstellers; Firmware und Sensorunterstützung bestimmen die Verfügbarkeit.'}
  return (($lines -join [Environment]::NewLine)+[Environment]::NewLine+'ACPI-Zonen sind keine bestätigten CPU-Kerntemperaturen. Für Kerntemperaturen das Werkzeug des Hardwareherstellers verwenden.')
 }
 $gpu=@(Get-CimInstance Win32_VideoController -ErrorAction Stop)
 if(!$gpu.Count){return 'Keine Grafikadapter gemeldet. Prüfe Geräte-Manager und den installierten Grafiktreiber; ein bestimmter Betriebszustand ist damit nicht nachgewiesen.'}
 $list=(@(foreach($g in $gpu){"$($g.Name) · Treiber $($g.DriverVersion) · $($g.Status)"}) -join [Environment]::NewLine)
 $next=if($Entry.Id -in 'TGF-BIOS-005','TGF-NV-001-NVIDIA-AMD','TGF-NV-016','TGF-AMD-013'){
  'Resizable-BAR-Status wird hier nicht erkannt. Prüfe den Status im Treiberwerkzeug des Herstellers und die Voraussetzungen in dessen UEFI-Dokumentation.'
 }elseif($Entry.Id -eq 'TGF-DX-002'){
  'Die Adapterliste bestätigt keinen WARP-Modus. Für einen getrennten Software-Funktionstest im Werkzeug 3D-Rendering ausdrücklich WARP wählen; das Ergebnis ist kein GPU-Leistungswert.'
 }else{'Die Adapterliste bestätigt die alte DirectX-Vorgabe nicht. Prüfe Anwendung und Grafiktreiber; der Shader-Cache wurde nicht verändert.'}
 return ($list+[Environment]::NewLine+$next)
}

function Get-TGFReviewTarget {
 param($Entry,[string]$Option)
 $mm='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
 $target=@{Kind='DWord';Exists=$true;Value=0}
 switch($Entry.Route){
  'Task' {
   $family=switch($Entry.Id){'TGF-AUD-001-AUDIO-LATENCY' {'Audio'} 'TGF-AUD-002-AUDIO-LATENCY' {'Pro Audio'} default {'Games'}}
   $target.Path=$mm+'\Tasks\'+$family
   $target.Kind='String'
   if($Option -ceq 'Pro Audio · Background Only auf False'){
    $target.Name='Background Only';$target.Value='False';$key='PROAUDIO-FOCUS'
   }else{
    $target.Name='Scheduling Category';$target.Value='High';$key='CATEGORY-'+$family.Replace(' ','')
   }
  }
  'GamesPriority' {
   if($Option -cnotmatch '^Aufgabenpriorität ([1-8])$'){throw 'Ungültige Priorität.'}
   $target.Path=$mm+'\Tasks\Games';$target.Name='Priority';$target.Value=[int]$Matches[1];$key="GAMES-PRIORITY-$($target.Value)"
  }
  'Reserve' {
   if($Option -cnotmatch '^([1-9]0) % Reserve$'){throw 'Ungültige CPU-Reserve.'}
   $target.Name='SystemResponsiveness';$target.Path=$mm;$target.Value=[int]$Matches[1];$key="RESERVE-$($target.Value)"
  }
  'Feeds' {
   $target.Name='EnableFeeds';$target.Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds';$key='FEEDS'
  }
  'Power' {
   $target.Name='PowerThrottlingOff';$target.Value=1;$key='POWER'
   $target.Path='HKLM:\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling'
  }
  default {throw 'Keine Registry-Einzelaktion für diese Auswahl.'}
 }
 [pscustomobject]@{Target=$target;BackupId="TGF-REVIEW-$key"}
}
function Test-TGFReviewEnvironment {
 param($Entry)
 . (Join-Path $PSScriptRoot 'UpdatePolicies.ps1')
 $d=Get-TGFUpdateDeviceStatus
 if(!$d.Known -or $d.Cloud -or $d.Domain -or $d.Mdm){throw 'Verwalteter PC oder Geräteverwaltung nicht eindeutig bestimmbar.'}
 if($Entry.Route -eq 'Feeds' -and (!$d.Supported -or $d.Build -lt 19043 -or $d.Build -ge 22000)){throw 'Diese Variante ist für Windows 10 Pro oder Enterprise ab 21H1 vorgesehen. Für Windows 11 nutze die Widgets-Variante.'}
 if($Entry.Route -eq 'Power' -and (!$d.Supported -or $d.Build -lt 19044)){throw 'Diese Richtlinie erfordert eine unterstützte Edition ab Windows 10 21H2.'}
}
function Get-TGFReviewValue {
 param($Entry,$Option)
 $plan=Get-TGFReviewTarget $Entry $Option
 $path=Join-Path $script:Config.BackupPath ($plan.BackupId+'.clixml')
 $saved=Test-Path -LiteralPath $path -PathType Leaf
 $t=$plan.Target
 $actual=Read-TGFRegistryValue $t
 $category=''
 if($Entry.Route -eq 'GamesPriority'){
  $scheduling=Read-TGFRegistryValue @{Path=$t.Path;Name='Scheduling Category'}
  $category=[string]$scheduling.Value
  if(!$saved -and (!$actual.Exists -or !$scheduling.Exists -or $scheduling.Kind -ne 'String' -or $category -notin 'Medium','Low')){
   throw 'Die Games-Kategorie fehlt oder ist auf High gesetzt. Windows behandelt ihre Priorität in High immer als 2. Die Änderung bleibt aus.'
  }
 }
 $value=if($actual.Exists){[string]$actual.Value}else{'Windows-Standard'}
 $label="$($t.Name) · $value → $($t.Value)"
 $reason=''
 if($saved){$reason='Sicherung vorhanden. Vor der Rücknahme prüft TGF auf fremde Änderungen.'}
 elseif($actual.Exists -and $actual.Kind -ne $t.Kind){$reason='Unerwarteter Datentyp. Der Wert bleibt unverändert.'}
 elseif($Entry.Route -in 'Power','Feeds' -and $actual.Exists){$reason='Bereits vorhandene Richtlinie bleibt erhalten.'}
 elseif($Entry.Route -in 'Reserve','Task' -and !(Test-Path -LiteralPath $t.Path -PathType Container)){$reason='Die Multimedia-Aufgabe fehlt.'}
 elseif(Test-TGFRegistryEqual $actual $t){$reason='Der Zielwert ist bereits gesetzt.'}
 if($Entry.Route -eq 'GamesPriority' -and !$saved){
  $other=@(Get-ChildItem -LiteralPath $script:Config.BackupPath -Filter 'TGF-REVIEW-GAMES-PRIORITY-*.clixml' -File -ErrorAction SilentlyContinue)
  if($other.Count){$reason='Zuerst die gesicherte Priorität '+($other[0].BaseName.Split('-')[-1])+' zurücknehmen.'}
 }
 if($Entry.Route -eq 'Reserve' -and !$saved){
  $other=@(Get-ChildItem -LiteralPath $script:Config.BackupPath -Filter 'TGF-REVIEW-RESERVE-*.clixml' -File -ErrorAction SilentlyContinue)
  if($other.Count){$reason='Andere Reserve gesichert. Für die Rücknahme zuerst '+($other[0].BaseName.Split('-')[-1])+' % wählen.'}
 }
 if(!$reason){$reason='Die Änderung gilt systemweit. Melde dich anschließend neu an oder starte Windows neu.';$can=$true}else{$can=$false}
 $stamp=Get-TGFReviewStamp $Entry $Option @($t.Path,$t.Name,$t.Kind,$t.Value,$actual.Exists,$actual.Kind,$value,$can,$saved,$category)
 [pscustomobject]@{Success=$true;Changed=$false;Message="$label. $reason";CanApply=$can;HasBackup=$saved;Stamp=$stamp;Plan=$plan}
}
function Get-TGFReviewService {
 param($Entry,$Option)
 $name=if($Entry.Id -ceq 'TGF-FPSE-034'){'WdiServiceHost'}else{'WdiSystemHost'}
 $plan=[pscustomobject]@{Name=$name;StartupType='Disabled'}
 $live=Read-TGFServiceRecord $plan
 $file=Join-Path $env:LOCALAPPDATA "TGF5\service-state\$name.json"
 $owner="TGF-REVIEW-$name"
 $saved=Read-TGFServiceSnapshot $file
 if($saved -and ($saved.Id -cne $owner -or $saved.Name -cne $name -or $saved.StartMode -cne 'Manual' -or $saved.Running -ne $false -or $saved.AppliedType -cne 'Disabled')){throw 'Fremde oder ungültige Dienstsicherung. Keine Änderung.'}
 if($saved -and $live.StartMode -notin 'Disabled','Manual'){throw 'Fremder Starttyp erkannt. Die Dienstsicherung bleibt erhalten.'}
 $state="$name · $($live.State) · $($live.StartMode)"
 $can=$false
 if($saved){$message='TGF hat den manuellen Starttyp gesichert.'}
 elseif($live.State -ne 'Stopped' -or $live.StartMode -ne 'Manual'){$message='Nur bereits beendete Dienste mit manuellem Starttyp sind wählbar.'}
 elseif(!(Test-TGFServiceAccess -Name $name -Running $false)){$message='Der Dienst erlaubt keine sichere Konfigurationsänderung.'}
 else{$can=$true;$message='Der manuelle Start wird deaktiviert. Die Windows-Problembehandlung kann eingeschränkt sein.'}
 $stamp=Get-TGFReviewStamp $Entry $Option @($state,$can,[bool]$saved)
 [pscustomobject]@{Success=$true;Changed=$false;Message="$state. $message";CanApply=$can;HasBackup=[bool]$saved;Stamp=$stamp;Plan=$plan;File=$file;BackupId=$owner;Record=$live}
}
function Set-TGFReviewService {
 param($Preview,[bool]$Undo)
 $plan=$Preview.Plan
 $name=$plan.Name
 $current=Read-TGFServiceRecord $plan
 if($current.State -ne 'Stopped' -or $current.StartMode -ne $Preview.Record.StartMode){throw 'Dienstzustand geändert. Der Dienst bleibt unberührt.'}
 if($Undo -and $current.StartMode -notin 'Disabled','Manual'){throw 'Fremder Starttyp erkannt. Die Dienstsicherung bleibt erhalten.'}
 if(!$Undo){
  if($current.StartMode -ne 'Manual'){throw 'Manueller Starttyp erforderlich.'}
  $null=New-TGFServiceSnapshot $plan $Preview.BackupId $current $Preview.File
  $current=Read-TGFServiceRecord $plan
  if($current.State -ne 'Stopped' -or $current.StartMode -ne 'Manual'){throw 'Zustand nach der Sicherung geändert. Dienst nicht umgestellt.'}
 }
 $wanted=if($Undo){'Manual'}else{'Disabled'}
 $changed=$current.StartMode -ne $wanted
 if($changed){Set-Service -Name $name -StartupType $wanted -ErrorAction Stop}
 $after=Read-TGFServiceRecord $plan
 if($after.StartMode -ne $wanted){throw 'Starttyp nicht bestätigt. Die Sicherung bleibt erhalten.'}
 if($Undo){Clear-TGFServiceSnapshot $Preview.File}
 return $changed
}
function Invoke-TGFReviewAction {
 [CmdletBinding()]param([string]$Id,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Option='',[string]$Path='',[string]$Stamp='',[switch]$Confirmed)
 $ErrorActionPreference='Stop'
 $attempt=@{Touched=$false}
 try{
  $entry=Get-TGFReviewEntries |Where-Object Id -ceq $Id
  if(!$entry){throw 'Unbekannte Kennung für die Tweak-Prüfung.'}
  if($Path -and $entry.Route -ne 'AppGraphics'){throw 'Diese Variante akzeptiert keine Datei.'}
  if(!$Option -and $entry.Options.Count){$Option=$entry.Options[0]}
  if($Option -and $Option -cnotin $entry.Options){throw 'Die Option passt nicht zur Kennung.'}
  if($Action -ne 'Preview'){
   if(!$entry.CanUndo -or !$Confirmed -or !$Stamp){throw 'Freigegebene Einzelaktion, Vorschau und Bestätigung erforderlich.'}
   Assert-TGFWriteAccess
  }
  $params=@{Id=$Id;Action=$Action;Confirmed=$Confirmed;Stamp=$Stamp}
  switch($entry.Route){
   'Graphics' {. (Join-Path $PSScriptRoot 'GraphicsPreferences.ps1');return Invoke-TGFGraphicsPreference @params}
   'Flip' {
    . (Join-Path $PSScriptRoot 'GraphicsPreferences.ps1')
    $p=Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action Preview
    $token=Get-TGFReviewStamp $entry $Option $p.Stamp
    if($Action -eq 'Preview'){$p.Stamp=$token;return $p}
    if(!$p.Success -or $Stamp -cne $token){throw 'Grafikstatus geändert. Erneut prüfen.'}
    return Invoke-TGFGraphicsPreference -Id TGF-DX-003 -Action $Action -Stamp $p.Stamp -Confirmed
   }
   'Shader' {. (Join-Path $PSScriptRoot 'ShaderCacheReview.ps1');return Invoke-TGFShaderCacheReview @params}
   'AppGraphics' {. (Join-Path $PSScriptRoot 'AppGraphicsReview.ps1');return Invoke-TGFAppGraphicsReview @params -Path $Path -Option $Option}
   'Cooling' {. (Join-Path $PSScriptRoot 'CoolingReview.ps1');return Invoke-TGFCoolingReview @params -Option $Option}
   'Visual' {. (Join-Path $PSScriptRoot 'VisualPreferences.ps1');return Invoke-TGFVisualPreference @params}
   'Timer' {. (Join-Path $PSScriptRoot 'TimerReview.ps1');return Invoke-TGFTimerReview @params}
   'TimerPair' {
    . (Join-Path $PSScriptRoot 'TimerReview.ps1')
    $single=if($Option -ceq $entry.Options[0]){'TGF-BCD-002'}else{'TGF-BCD-001'}
    $preview=Invoke-TGFTimerReview -Id $single -Action Preview
    $token=Get-TGFReviewStamp $entry $Option $preview.Stamp
    if($Action -eq 'Preview'){$preview.Stamp=$token;return $preview}
    if(!$preview.Success -or $Stamp -cne $token){throw 'Für diese Timer-Auswahl ist eine neue Vorschau erforderlich.'}
    return Invoke-TGFTimerReview -Id $single -Action $Action -Stamp $preview.Stamp -Confirmed
   }
   'Widgets' {
    . (Join-Path $PSScriptRoot 'WinUtilActions.ps1')
    $prior=Invoke-TGFWinUtilAction WPFTweaksWidget -Option policy
    $token=Get-TGFReviewStamp $entry $Option $prior.Stamp
    if($Action -eq 'Preview'){
     $prior.Stamp=$token
     return $prior
    }
    if(!$prior.Success -or $Stamp -cne $token){throw 'Für diese Auswahl ist eine neue Vorschau erforderlich.'}
    return Invoke-TGFWinUtilAction WPFTweaksWidget -Option policy -Stamp $prior.Stamp -Action $Action -Confirmed
   }
   'Info' {
    $message=Get-TGFReviewDiagnosis $entry
    return [pscustomobject]@{Success=$true;Changed=$false;CanApply=$false;HasBackup=$false;Stamp=(Get-TGFReviewStamp $entry $Option $message);Message=$message}
   }
  }
  Test-TGFReviewEnvironment $entry
  Invoke-TGFSerialized {
   $isService=$entry.Route -eq 'Service'
   $view=if($isService){Get-TGFReviewService $entry $Option}else{Get-TGFReviewValue $entry $Option}
   if($Action -eq 'Preview'){return $view|Select-Object Success,Changed,Message,CanApply,HasBackup,Stamp}
   $undo=$Action -eq 'Undo'
   if($Stamp -cne $view.Stamp){throw 'Zustand oder Auswahl geändert. Aktualisiere die Vorschau.'}
   if(($undo -and !$view.HasBackup) -or (!$undo -and !$view.CanApply)){throw 'Diese Aktion ist für den aktuellen Zustand nicht verfügbar.'}
   $attempt.Touched=$true
   $changed=$true
   if($isService){$changed=Set-TGFReviewService $view $undo}
   else{
    $null=New-Item -ItemType Directory -Path $script:Config.BackupPath -Force -ErrorAction Stop
    Invoke-TGFRegistryChangeCore -Id $view.Plan.BackupId -Plan @($view.Plan.Target) -Undo:$undo
   }
   $text=if($undo){'Ausgangszustand wiederhergestellt und geprüft.'}else{'Einzelaktion angewendet und zurückgelesen. Für eine Rücknahme prüfe diese Variante erneut.'}
   if(!$changed){$text='Der ursprüngliche Starttyp war bereits eingestellt. Nur die eigene Sicherung wurde freigegeben.'}
   [pscustomobject]@{Success=$true;Changed=$changed;Message=$text;CanApply=$false;HasBackup=(!$undo);Stamp=''}
  }
 }catch{
  [pscustomobject]@{Success=$false;Changed=$attempt.Touched;Message=$_.Exception.Message;CanApply=$false;HasBackup=$false;Stamp=''}
 }
}
