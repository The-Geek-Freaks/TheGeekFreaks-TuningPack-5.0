#Requires -Version 5.1
# Fixed command arguments only; unknown localized or unsupported states fail closed.
$script:TGFTcpLabDir=Join-Path $env:LOCALAPPDATA 'TGF5\tcp-lab'
function Get-TGFTcpLabOptions {
 @(
  [pscustomobject]@{Key='AutoTuning';Name='Empfangsfenster';Argument='autotuninglevel';Label='^(Receive Window Auto-Tuning Level|Autom\. Abstimmungsgrad Empfangsfenster)$';Values=@('normal','restricted','highlyrestricted','experimental','disabled');Description='Normal ist ein sinnvoller Ausgangspunkt; restriktive oder experimentelle Werte können Durchsatz verschlechtern.'}
  [pscustomobject]@{Key='Ecn';Name='ECN';Argument='ecncapability';Label='^(ECN Capability|ECN-Funktion)$';Values=@('enabled','disabled');Description='Experiment: ECN benötigt passende Gegenstellen und kann je Netz unterschiedlich wirken.'}
  [pscustomobject]@{Key='Timestamps';Name='TCP-Zeitstempel';Argument='timestamps';Label='^(RFC 1323 Timestamps|RFC 1323-Zeitstempel)$';Values=@('allowed','enabled','disabled');Description='Experiment: Zeitstempel werden mit der Gegenstelle ausgehandelt und dienen auch der Messung und Sequenzprüfung.'}
  [pscustomobject]@{Key='Rss';Name='RSS global';Argument='rss';Label='^(Receive-Side Scaling State|Zustand der empfangsseitigen Skalierung)$';Values=@('enabled','disabled');Description='Verteilt Empfangsverarbeitung, sofern Adapter und Treiber dies unterstützen.'}
  [pscustomobject]@{Key='Rsc';Name='RSC global';Argument='rsc';Label='^(Receive Segment Coalescing State|Zustand der Empfangssegmentzusammenfügung)$';Values=@('enabled','disabled');Description='Fasst Empfangssegmente zusammen; CPU-Last und Latenz können sich abhängig vom Treiber ändern.'}
  [pscustomobject]@{Key='FastOpen';Name='TCP Fast Open · experimentell';Argument='fastopen';Label='^Fast Open$';Values=@('enabled','disabled');Description='Benötigt Unterstützung durch Gegenstelle und Netzwerk; kein pauschaler Gewinn.'}
  [pscustomobject]@{Key='FastOpenFallback';Name='Fast-Open-Fallback · experimentell';Argument='fastopenfallback';Label='^Fast Open[- ]Fallback$';Values=@('enabled','disabled');Description='Fallback beeinflusst die Reaktion auf Probleme mit Fast Open.'}
  [pscustomobject]@{Key='HyStart';Name='HyStart · experimentell';Argument='hystart';Label='^HyStart$';Values=@('enabled','disabled');Description='Einfluss auf den Start der Überlaststeuerung ist netzabhängig.'}
  [pscustomobject]@{Key='Prr';Name='Proportional Rate Reduction · experimentell';Argument='prr';Label='^(Proportional Rate Reduction|Proportionale Ratenreduzierung)$';Values=@('enabled','disabled');Description='Beeinflusst die Erholung nach Verlust; getrennt messen.'}
  [pscustomobject]@{Key='Pacing';Name='TCP-Pacing · experimentell';Argument='pacingprofile';Label='^(Pacing Profile|Schrittsteuerungsprofil)$';Values=@('off','initialwindow','slowstart','always');Description='Verteilt gesendete Pakete über die Zeit. Nur das erste Fenster, den langsamen Start oder jede Übertragung testen. Kann Lastspitzen glätten und auch Wartezeit erzeugen.'}
  [pscustomobject]@{Key='NonSack';Name='TCP ohne SACK · experimentell';Argument='nonsackrttresiliency';Label='^(Non Sack Rtt Resiliency|Nicht-SACK-RTT-Widerstandsfähigkeit)$';Values=@('disabled','enabled');Description='Betrifft Gegenstellen ohne selektive Empfangsbestätigungen. Bei üblichen SACK-Verbindungen ist kein Vorteil zu erwarten.'}
  [pscustomobject]@{Key='SynRetries';Name='TCP-Verbindungsversuche · experimentell';Argument='maxsynretransmissions';Label='^(Max SYN Retransmissions|Maximale SYN-Neuübertragungen)$';Values=@('2','3','4','5','6','7','8');Description='Weniger Versuche können Verbindungen bei Paketverlust zu früh abbrechen. Mehr Versuche verlängern die Wartezeit bei Ausfällen.'}
  [pscustomobject]@{Key='Uro';Name='UDP-Empfang · URO · experimentell';Argument='uro';Label='^(Receive Offload State|Empfangsabladestatus|Status der Empfangsverschiebung)$';Values=@('enabled','disabled');Description='Bündelt empfangene UDP-Pakete bei unterstütztem Treiber. CPU-Last und Schwankungen der Latenz getrennt vergleichen.'}
  [pscustomobject]@{Key='Uso';Name='UDP-Versand · USO · experimentell';Argument='uso';Label='^(Send Offload State|Sendeabladestatus)$';Values=@('enabled','disabled');Description='Überlässt dem Adapter das Segmentieren großer UDP-Sendungen. Benötigt Treiberunterstützung. Bei sehr kleinen Paketen ist kaum ein Effekt zu erwarten.'}
 )
}
function Get-TGFTcpLabSpec([string]$Key) {$s=@(Get-TGFTcpLabOptions|Where-Object {$_.Key -ceq $Key});if($s.Count -ne 1){throw 'Unbekannte TCP-Option.'};return $s[0]}
function ConvertFrom-TGFTcpLabGlobal([string[]]$Lines,[string]$Key) {
 $spec=Get-TGFTcpLabSpec $Key;$matches=@(foreach($line in $Lines){
  if($line -match '^\s*(?<label>[^:]+?)\s*:\s*(?<value>\S+)\s*$'){
   $label=$Matches.label.Trim();$value=$Matches.value
   # Some Windows 11 netsh builds emit UTF-8 which Windows PowerShell reads as OEM.
   if($label -inotmatch $spec.Label -and $label -match '[^\x00-\x7f]'){
    try{$label=[Text.UTF8Encoding]::new($false,$true).GetString([Console]::OutputEncoding.GetBytes($label))}catch [Text.DecoderFallbackException]{continue}
   }
   if($label -imatch $spec.Label){$value.ToLowerInvariant()}
  }
 })
 if($matches.Count -ne 1 -or $matches[0] -cnotin $spec.Values){throw 'Windows meldet diese Option nicht eindeutig. Sie ist hier nicht verfügbar oder die Ausgabe ist unbekannt.'}
 return [string]$matches[0]
}
function Get-TGFTcpLabState([string]$Key) {
 $exe=Join-Path ([Environment]::SystemDirectory) 'netsh.exe'
 $protocol=if($Key -cin 'Uro','Uso'){'udp'}else{'tcp'}
 $lines=@(& $exe interface $protocol show global 2>&1)
 if($LASTEXITCODE -ne 0){throw 'Globale Netzwerkwerte konnten nicht gelesen werden.'}
 ConvertFrom-TGFTcpLabGlobal -Lines $lines -Key $Key
}
function Set-TGFTcpLabState([string]$Key,[string]$Value) {
 $spec=Get-TGFTcpLabSpec $Key;if($Value -cnotin $spec.Values){throw 'Ungültiger Netzwerkwert.'}
 $exe=Join-Path ([Environment]::SystemDirectory) 'netsh.exe'
 $protocol=if($Key -cin 'Uro','Uso'){'udp'}else{'tcp'}
 $lines=@(& $exe interface $protocol set global ($spec.Argument+'='+$Value) 2>&1)
 if($LASTEXITCODE -ne 0){throw "Windows lehnte die Einstellung ab: $($lines -join ' ')"}
}
function Get-TGFTcpLabBackupPath([string]$Key) {$null=Get-TGFTcpLabSpec $Key;Join-Path $script:TGFTcpLabDir ($Key+'.json')}
function Read-TGFTcpLabBackup([string]$Key) {
 $path=Get-TGFTcpLabBackupPath $Key
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){return $null}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -gt 65536){throw 'Ungültige TCP-Sicherung.'}
 $b=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 $spec=Get-TGFTcpLabSpec $Key
 if($b.Version -ne 1 -or $b.Key -cne $Key -or $b.Before -cnotin $spec.Values -or $b.After -cnotin $spec.Values){throw 'TCP-Sicherung ist ungültig.'}
 return $b
}
function Save-TGFTcpLabBackup($Record) {
 $dir=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($script:TGFTcpLabDir));$p=$dir
 while($p){if($p.Exists -and ($p.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Sicherungsordner ist verknüpft.'};$p=$p.Parent}
 if(!$dir.Exists){$null=New-Item -ItemType Directory -Path $dir.FullName -Force -ErrorAction Stop}
 $p=$dir;while($p){$p.Refresh();if($p.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Sicherungsordner ist verknüpft.'};$p=$p.Parent}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open((Get-TGFTcpLabBackupPath $Record.Key),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Remove-TGFTcpLabBackup([string]$Key) {Remove-Item -LiteralPath (Get-TGFTcpLabBackupPath $Key) -ErrorAction Stop}
function Get-TGFTcpLabStamp($Key,$Value,$Current,$Backup) {
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 $json=ConvertTo-Json -InputObject @($sid,$Key,$Value,$Current,$Backup) -Depth 6 -Compress
 $sha=[Security.Cryptography.SHA256]::Create();try{[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($json))).Replace('-','')}finally{$sha.Dispose()}
}
function Assert-TGFTcpLabAdmin {
 $p=[Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
 if(!$p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Administratorrechte erforderlich.'}
}
function Invoke-TGFTcpLabOption {
 [CmdletBinding()]param([string]$Key,[string]$Value,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed,[string]$Stamp='')
 $r=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Stamp='';Message=''}
 try{
  $spec=Get-TGFTcpLabSpec $Key;if($Value -cnotin $spec.Values){throw 'Ungültige Auswahl.'}
  if($Action -ne 'Preview' -and !$Confirmed){throw 'Bestätigung erforderlich.'}
  $operation={
   $current=Get-TGFTcpLabState $Key;$backup=Read-TGFTcpLabBackup $Key;$r.HasBackup=[bool]$backup
   if($backup -and $backup.After -cne $Value){throw "Zum Zurücknehmen zuerst den gesicherten Zielwert »$($backup.After)« auswählen und die Vorschau prüfen."}
   $computed=Get-TGFTcpLabStamp $Key $Value $current $backup;$r.Stamp=$computed
   if($Action -ne 'Preview' -and (!$Stamp -or $Stamp -cne $computed)){throw 'Netzwerkzustand hat sich geändert. Erneut prüfen.'}
   if($Action -eq 'Preview'){
    $r.Success=$true;$r.CanApply=(!$backup -and $current -cne $Value)
    $change=if($backup){"Rücknahme von $current auf $($backup.Before)"}else{"$current → $Value"}
    $r.Message="$($spec.Name): $change. $($spec.Description) Global für diesen PC; Wirkungen bei neuen Verbindungen und Gegenstellen vergleichen. TGF sichert den angezeigten Ausgangswert."
    return
   }
   Assert-TGFTcpLabAdmin
   if($Action -eq 'Apply'){
    if($backup){throw 'Für diese Option liegt bereits eine Sicherung vor.'}
    if($current -ceq $Value){$r.Success=$true;$r.Message='Wert bereits gesetzt; keine Änderung.';return}
    Save-TGFTcpLabBackup @{Version=1;Key=$Key;Before=$current;After=$Value};$target=$Value
   }else{
    if(!$backup){throw 'Keine passende Sicherung vorhanden.'}
    if($current -cne $backup.After -and $current -cne $backup.Before){throw 'Wert extern geändert; Sicherung bleibt erhalten.'}
    $target=$backup.Before
   }
   if($current -cne $target){
    if((Get-TGFTcpLabState $Key) -cne $current){throw 'Wert vor der Änderung verändert; Sicherung bleibt erhalten.'}
    $r.Changed=$true;Set-TGFTcpLabState $Key $target
    if((Get-TGFTcpLabState $Key) -cne $target){throw 'Rücklesen nicht bestätigt; Sicherung bleibt erhalten.'}
   }
   if($Action -eq 'Undo'){Remove-TGFTcpLabBackup $Key;$r.HasBackup=$false}else{$r.HasBackup=$true}
   $r.Success=$true;$r.Message='Globaler Netzwerkwert zurückgelesen. Es wurde kein Reset oder Neustart ausgelöst.'
  }
  if($Action -eq 'Preview'){& $operation}else{
   $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;$mutex=[Threading.Mutex]::new($false,"Global\TGF5-$sid");$held=$false
   try{try{$held=$mutex.WaitOne([TimeSpan]::FromSeconds(30))}catch [Threading.AbandonedMutexException]{$held=$true};if(!$held){throw 'Eine andere TGF-Änderung läuft.'};& $operation}finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
  }
 }catch{$r.Success=$false;$r.Message=$_.Exception.Message}
 return $r
}
