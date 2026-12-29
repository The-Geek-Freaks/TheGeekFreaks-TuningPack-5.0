#Requires -Version 5.1
# Read-only Windows performance counters. No ETW session is started or stopped.
function ConvertTo-TGFDpcReading {
 param([Parameter(Mandatory)]$Row,[int]$Sample)
 $name=[string]$Row.Name
 if($name -in @('_Total','_Gesamt','Gesamt')){$name='_Total'}
 elseif($name -cnotmatch '^\d+(,\d+)?$'){return}
 $values=@{}
 foreach($prop in 'DPCsQueuedPersec','InterruptsPersec','PercentDPCTime','PercentInterruptTime'){
  $property=$Row.PSObject.Properties[$prop]
  if(!$property -or $null -eq $property.Value){throw "Windows-Zähler $prop fehlt."}
  try{$value=[double]$property.Value}catch{throw "Windows-Zähler $prop ist ungültig."}
  if([double]::IsNaN($value) -or [double]::IsInfinity($value) -or $value -lt 0){throw "Windows-Zähler $prop ist ungültig."}
  if($prop -in 'PercentDPCTime','PercentInterruptTime' -and $value -gt 100){throw "Windows-Zähler $prop liegt außerhalb des Bereichs."}
  $values[$prop]=$value
 }
 [pscustomobject]@{Sample=$Sample;Processor=$name;DpcsPerSecond=$values.DPCsQueuedPersec;InterruptsPerSecond=$values.InterruptsPersec;DpcPercent=$values.PercentDPCTime;InterruptPercent=$values.PercentInterruptTime}
}
function Get-TGFDpcCounterReading {
 param([ValidateSet('Win32_PerfFormattedData_Counters_ProcessorInformation','Win32_PerfFormattedData_PerfOS_Processor')][string]$ClassName='Win32_PerfFormattedData_Counters_ProcessorInformation',[ValidateRange(1,30)][int]$TimeoutSeconds=10)
 $rows=@(Get-CimInstance -ClassName $ClassName -OperationTimeoutSec $TimeoutSeconds -ErrorAction Stop)
 if(!$rows.Count){throw 'Windows lieferte keine Prozessorzähler.'}
 return $rows
}
function Start-TGFDpcCounterCheck {
 [CmdletBinding()]param([ValidateRange(3,30)][int]$Seconds=10,[hashtable]$Sync=@{})
 $Sync.Message='Windows-Leistungszähler werden vorbereitet …';$Sync.Done=0;$Sync.Total=$Seconds
 if($Sync.CancelRequested){throw [OperationCanceledException]::new('Messung abgebrochen.')}
 # Prime the provider. A cold Windows guest may initialize WMI more slowly.
 # Each CIM operation requests a bounded server-side timeout. No parallel queries.
 $class=$null
 foreach($candidate in 'Win32_PerfFormattedData_Counters_ProcessorInformation','Win32_PerfFormattedData_PerfOS_Processor'){
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Messung abgebrochen.')}
  try{
   $prime=@(Get-TGFDpcCounterReading -ClassName $candidate -TimeoutSeconds 20)
   $validated=@(foreach($row in $prime){ConvertTo-TGFDpcReading -Row $row -Sample 0})
   if(@($validated|Where-Object Processor -eq '_Total').Count -ne 1 -or !@($validated|Where-Object Processor -ne '_Total').Count){throw 'Gesamt- oder Prozessorzähler fehlen.'}
   $class=$candidate;break
  }catch{
   if($Sync.CancelRequested){throw [OperationCanceledException]::new('Messung abgebrochen.')}
   $Sync.Message='Erster Zählersatz nicht verfügbar. Windows-Ersatzzähler werden geprüft …'
  }
 }
 if(!$class){throw 'Windows-Leistungszähler sind nach dem Aufwärmen nicht verfügbar oder haben das Zeitlimit erreicht. Bitte Windows-Setup abschließen und die Messung erneut starten.'}
 $samples=[Collections.Generic.List[object]]::new()
 for($i=1;$i -le $Seconds;$i++){
  for($tick=0;$tick -lt 10;$tick++){
   if($Sync.CancelRequested){throw [OperationCanceledException]::new('Messung abgebrochen.')}
   Start-Sleep -Milliseconds 100
  }
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Messung abgebrochen.')}
  try{$rows=@(Get-TGFDpcCounterReading -ClassName $class -TimeoutSeconds 10)}catch{throw 'Windows-Zähler während der Messung nicht erreichbar oder Zeitlimit erreicht. Keine vollständige Messung erstellt.'}
  $accepted=@(foreach($row in $rows){ConvertTo-TGFDpcReading -Row $row -Sample $i})
  if(!@($accepted|Where-Object Processor -eq '_Total').Count -or !@($accepted|Where-Object Processor -ne '_Total').Count){throw 'Gesamt- oder Prozessorzähler fehlen. Keine Teildaten als vollständige Messung.'}
  foreach($entry in $accepted){$samples.Add($entry)}
  $Sync.Done=$i;$Sync.Message="Messung $i von $Seconds Sekunden …"
 }
 $totals=@($samples|Where-Object Processor -eq '_Total')
 if($totals.Count -ne $Seconds){throw 'Gesamtzähler nicht eindeutig.'}
 $peaks=@(foreach($group in ($samples|Where-Object Processor -ne '_Total'|Group-Object Processor)){
  if($group.Count -ne $Seconds){throw 'Prozessorzähler während der Messung verändert.'}
  [pscustomobject]@{Processor=$group.Name;Samples=$group.Count;DpcsPerSecondMax=($group.Group|Measure-Object DpcsPerSecond -Maximum).Maximum;InterruptsPerSecondMax=($group.Group|Measure-Object InterruptsPerSecond -Maximum).Maximum;DpcPercentMax=($group.Group|Measure-Object DpcPercent -Maximum).Maximum;InterruptPercentMax=($group.Group|Measure-Object InterruptPercent -Maximum).Maximum}
 })
 $Sync.Message='Messung abgeschlossen.'
 $legacy=$class -eq 'Win32_PerfFormattedData_PerfOS_Processor'
 [pscustomobject]@{Success=$true;Schema='tgf-dpc-counters-v1';CreatedUtc=[DateTime]::UtcNow.ToString('o');Seconds=$Seconds;Method=if($legacy){'Windows Processor legacy performance counters'}else{'Windows Processor Information performance counters'};CounterClass=$class;Totals=$totals;Processors=$peaks;Samples=$samples.ToArray();Note=('Raten und CPU-Zeitanteile, keine einzelnen DPC-/ISR-Dauern, keine Treiberzuordnung und kein Latenzwert. Hohe Raten allein belegen keine Ursache.'+$(if($legacy){' Ersatzzähler können auf Systemen mit mehreren Prozessorgruppen unvollständig sein.'}else{''}))}
}
function Get-TGFDpcWprLocation {
 $paths=@((Join-Path $env:SystemRoot 'System32\wprui.exe'),(Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Windows Performance Toolkit\wprui.exe'))
 foreach($path in $paths){if(Test-Path -LiteralPath $path -PathType Leaf){return $path}}
 return $null
}
function Open-TGFDpcWpr {
 param([switch]$Confirmed)
 if(!$Confirmed){throw 'Bestätigung erforderlich.'}
 $path=Get-TGFDpcWprLocation
 if(!$path){throw 'Windows Performance Recorder ist nicht installiert.'}
 Start-Process -FilePath $path -ErrorAction Stop
 [pscustomobject]@{Success=$true;Message='Windows Performance Recorder geöffnet. Aufnahme und Speicherung erfolgen dort getrennt.'}
}

# Import only individual events. Aggregated WPA rows cannot establish per-event p95.
function ConvertFrom-TGFDpcEventCsv {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Csv,[ValidateSet('CommaDot','SemicolonComma')][string]$Format='CommaDot',[hashtable]$Sync=@{})
 if($Sync.CancelRequested){throw [OperationCanceledException]::new('Import abgebrochen.')}
 if($Csv.Length -gt 16MB -or [string]::IsNullOrWhiteSpace($Csv)){throw 'CSV ist leer oder größer als 16 MiB.'}
 $delimiter=if($Format -eq 'CommaDot'){','}else{';'}
 $lines=@($Csv -split '\r?\n'|Where-Object {$_ -ne ''})
 if($lines.Count -lt 2 -or $lines.Count -gt 50001){throw 'Einzelereignisse fehlen oder die Datei enthält mehr als 50.000 Zeilen.'}
 $header=@($lines[0] | ConvertFrom-Csv -Delimiter $delimiter -Header @('H1','H2','H3','H4','H5','H6','H7','H8','H9','H10'))
 # Parse the actual header as a CSV record to handle quoted column names.
 $headerValues=@(if($header.Count){$header[0].PSObject.Properties.Value|Where-Object {$null -ne $_}})
 if($headerValues.Count -ne 5 -or @($headerValues|Sort-Object -Unique).Count -ne 5){throw 'Genau fünf eindeutige Spalten erforderlich.'}
 $aliases=@{
  'Type'='Type';'Event Type'='Type';'DPC/ISR Type'='Type';'DPC/ISR'='Type'
  'Module'='Module';'Function'='Function';'Count'='Count'
  'Duration (us)'='DurationUs';'Duration(us)'='DurationUs';'Duration (µs)'='DurationUs'
  'Actual Duration (ms)'='ActualMs';'Inclusive Duration (ms)'='InclusiveMs'
 }
 $mapped=@(foreach($name in $headerValues){$n=([string]$name).Trim().TrimStart([char]0xfeff);if(!$aliases.ContainsKey($n)){throw "Nicht unterstützte Spalte: $n"};$aliases[$n]})
 if(@($mapped|Sort-Object -Unique).Count -ne 5 -or @('Type','Module','Function','Count'|Where-Object {$_ -notin $mapped}).Count -or @($mapped|Where-Object {$_ -in 'DurationUs','ActualMs','InclusiveMs'}).Count -ne 1){throw 'Typ, Modul, Funktion, Count und genau eine Dauerspalte erforderlich.'}
 $rows=@($Csv | ConvertFrom-Csv -Delimiter $delimiter -ErrorAction Stop)
 if($rows.Count -ne ($lines.Count-1)){throw 'Mehrzeilige oder beschädigte CSV wird nicht unterstützt.'}
 $rawNames=@($rows[0].PSObject.Properties.Name)
 if($rawNames.Count -ne 5){throw 'Mehrdeutige Spalten.'}
 $columns=@{};for($i=0;$i -lt 5;$i++){$columns[$mapped[$i]]=$rawNames[$i]}
 $basis=@($mapped|Where-Object {$_ -in 'DurationUs','ActualMs','InclusiveMs'})[0]
 $events=[Collections.Generic.List[object]]::new()
 foreach($row in $rows){
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Import abgebrochen.')}
  $type=[string]$row.($columns.Type);$module=[string]$row.($columns.Module);$function=[string]$row.($columns.Function);$count=[string]$row.($columns.Count);$duration=[string]$row.($columns[$basis])
  $type=$type.Trim().ToUpperInvariant();$module=$module.Trim();$function=$function.Trim();$duration=$duration.Trim();$count=$count.Trim()
  if($type -cnotin 'DPC','ISR' -or $module -notmatch '^[A-Za-z0-9_.+ -]{1,200}$' -or [string]::IsNullOrWhiteSpace($function) -or $function.Length -gt 256 -or $function -match '[\x00-\x1f]' -or $count -cne '1'){throw 'Nur Einzelereignisse mit eindeutigem Typ, Modul, Funktion und Count=1 sind zulässig.'}
  $pattern=if($Format -eq 'CommaDot'){'^\d+(?:\.\d{1,6})?$'}else{'^\d+(?:,\d{1,6})?$'}
  if($duration -cnotmatch $pattern){throw 'Dauer ist nicht eindeutig. Bitte das passende CSV-Zahlenformat wählen. Tausendertrennzeichen sind nicht zulässig.'}
  $parsed=[double]::Parse($duration.Replace(',','.'),[Globalization.NumberStyles]::AllowDecimalPoint,[Globalization.CultureInfo]::InvariantCulture)
  $milliseconds=if($basis -eq 'DurationUs'){$parsed/1000}else{$parsed}
  if([double]::IsNaN($milliseconds) -or [double]::IsInfinity($milliseconds) -or $milliseconds -lt 0 -or $milliseconds -gt 3600000){throw 'Dauer außerhalb des zulässigen Bereichs.'}
  $events.Add([pscustomobject]@{Type=$type;Module=$module;Function=$function;DurationMs=$milliseconds})
 }
 $groups=@(@(foreach($g in ($events|Group-Object Type,Module)){
  $values=@($g.Group.DurationMs|Sort-Object);$idx=[Math]::Max(0,[int][Math]::Ceiling($values.Count*.95)-1)
  [pscustomobject]@{Type=$g.Group[0].Type;Module=$g.Group[0].Module;Count=$values.Count;TotalMs=[Math]::Round(($values|Measure-Object -Sum).Sum,6);PeakMs=[Math]::Round($values[-1],6);P95Ms=[Math]::Round($values[$idx],6)}
 })|Sort-Object -Property @{Expression='TotalMs';Descending=$true},Module)
 [pscustomobject]@{Success=$true;Schema='tgf-dpc-events-v1';CreatedUtc=[DateTime]::UtcNow.ToString('o');Format=$Format;DurationBasis=$basis;EventCount=$events.Count;Groups=$groups;Events=$events.ToArray();Note='Importierte Einzelereignisse, nicht unabhängig als ETW authentifiziert. p95 ist nearest-rank je Typ und Modul. Aggregate können bei verschachtelten Aufrufen überlappen; die Quelle bestimmt den Zeitbereich.'}
}
