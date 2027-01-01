#Requires -Version 5.1
function ConvertTo-TGFStabilityEvent {
 param($Event)
 $provider=[string]$Event.ProviderName; $id=[int]$Event.Id; $meaning=$null
 if ($provider -eq 'Microsoft-Windows-Kernel-Power' -and $id -eq 41) {
  $code=$null
  try { $xml=[xml]$Event.ToXml(); $node=@($xml.Event.EventData.Data|Where-Object Name -eq 'BugcheckCode'); if($node.Count -eq 1){$parsed=[uint32]0;if([uint32]::TryParse([string]$node[0].'#text',[ref]$parsed)){$code=$parsed}} } catch {}
  $meaning=if($null -ne $code -and $code -ne 0){('Unerwarteter Neustart mit Bugcheck-Code 0x{0:X8}.' -f $code)}else{'Unerwarteter Neustart. Ursache und Bluescreen sind nicht belegt.'}
 } elseif ($provider -eq 'EventLog' -and $id -eq 6008) { $meaning='Windows meldet ein vorheriges unerwartetes Herunterfahren. Kann dasselbe Ereignis wie Kernel-Power 41 betreffen.' }
 elseif ($provider -eq 'Microsoft-Windows-WER-SystemErrorReporting' -and $id -eq 1001) { $meaning='Windows meldet einen Systemfehlerbericht. Details im Zuverlässigkeitsverlauf prüfen.' }
 elseif ($provider -eq 'Microsoft-Windows-WHEA-Logger' -and $id -in @(17,19)) { $meaning='Windows meldet ein korrigiertes Hardwareereignis. Häufigkeit und Gerät separat prüfen.' }
 elseif ($provider -eq 'Microsoft-Windows-WHEA-Logger' -and $id -in @(1,18,20,47)) { $meaning='Windows meldet ein Hardwareereignis. Die Ursache ist anhand dieser Übersicht offen.' }
 elseif ($provider -in @('Display','nvlddmkm','amdwddmg') -and $id -in @(4101,14,13)) { $meaning='Grafiktreiberereignis. Ein ursächlicher Zusammenhang ist nicht belegt.' }
 if ($meaning) { [pscustomobject]@{Time=$Event.TimeCreated;Provider=$provider;Id=$id;Meaning=$meaning} }
}
function Get-TGFStabilityEvents {
 param([ValidateRange(1,30)][int]$Days=7)
 try {
  $start=(Get-Date).AddDays(-$Days)
  $filters=@(
    @{LogName='System';StartTime=$start;Id=41,6008,1001,4101,14,13}
    @{LogName='System';StartTime=$start;ProviderName='Microsoft-Windows-WHEA-Logger';Id=1,17,18,19,20,47}
  )
  $events=@(Get-WinEvent -FilterHashtable $filters -MaxEvents 500 -ErrorAction Stop)
  @{Success=$true;Rows=@($events|ForEach-Object {ConvertTo-TGFStabilityEvent $_});Truncated=($events.Count -eq 500)}
 } catch [System.Exception] {
  if($_.FullyQualifiedErrorId -match '^NoMatchingEventsFound') {return @{Success=$true;Rows=@();Truncated=$false}}
  return @{Success=$false;Rows=@();Error='Windows-Ereignisprotokoll konnte nicht gelesen werden.'}
 }
}
function ConvertTo-TGFJournalTime {
 param($Value)
 if($Value -and $Value.PSObject.Properties['value']){$Value=$Value.value}
 if($Value -is [datetime]) {if($Value.Kind -eq [DateTimeKind]::Unspecified){return $null};return [datetimeoffset]$Value}
 if($Value -isnot [string]){return $null}
 if($Value -match '^/Date\((-?\d+)(?:[+-]\d{4})?\)/$') {try{return [DateTimeOffset]::FromUnixTimeMilliseconds([long]$Matches[1])}catch{return $null}}
 if($Value -notmatch '(Z|[+-]\d{2}:\d{2})$'){return $null}
 $result=[datetimeoffset]::MinValue
 if([datetimeoffset]::TryParse($Value,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$result)){return $result}
 return $null
}
function Compare-TGFStabilityJournal {
 param([Parameter(Mandatory)]$Event,[string[]]$Lines,[ValidateRange(1,720)][int]$Hours=24)
 $result=@{Success=$false;EventTime=$Event.Time;TimeLabel=if($Event.Id -in 41,6008){'Protokollzeit nach Neustart; Absturzzeit unbekannt'}else{'Ereigniszeit'};Rows=@();Warnings=@();Note='Zeitliche Nähe belegt keine Ursache. Ein Neustart kann später als die eigentliche Störung protokolliert sein.'}
 if($Event.Time -isnot [datetime] -or $Event.Time.Kind -eq [DateTimeKind]::Unspecified){$result.Warnings+= 'Ereigniszeit ohne Zeitzone. Kein Abgleich möglich.';return $result}
 $end=[datetimeoffset]$Event.Time;$start=$end.AddHours(-$Hours);$seen=@{};$duplicate=0;$bad=0
 foreach($line in $Lines){
  if([string]::IsNullOrWhiteSpace($line)){continue}
  try{$entry=$line|ConvertFrom-Json -ErrorAction Stop}catch{$bad++;continue}
  if($entry.Success -isnot [bool] -or $entry.Action -isnot [string] -or $entry.TweakId -isnot [string] -or [string]::IsNullOrWhiteSpace($entry.TweakId)){$bad++;continue}
  $stamp=ConvertTo-TGFJournalTime $entry.Timestamp
  if($null -eq $stamp){$bad++;continue}
  if(-not $entry.Success -or $entry.Action -ne 'Apply' -or $stamp -lt $start -or $stamp -ge $end){continue}
  $key=('{0}|{1}|{2}' -f $entry.TweakId,$stamp.UtcTicks,$entry.Action)
  if($seen.ContainsKey($key)){$duplicate++;continue};$seen[$key]=$true
  $result.Rows+= [pscustomobject]@{Time=$stamp.LocalDateTime;Id=$entry.TweakId;Session=[string]$entry.SessionId}
 }
 if($bad){$result.Warnings+="$bad Journalzeilen sind ungültig oder zeitlich nicht eindeutig. Der Abgleich kann unvollständig sein."}
 if($duplicate){$result.Warnings+="$duplicate doppelte Journalzeilen wurden zusammengefasst."}
 if(-not @($Lines|Where-Object {-not [string]::IsNullOrWhiteSpace($_)}).Count){$result.Warnings+='Journal leer. Frühere Änderungen können fehlen.'}
 $result.Rows=@($result.Rows|Sort-Object Time -Descending);$result.Success=$true;return $result
}
