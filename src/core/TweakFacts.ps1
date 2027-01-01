#Requires -Version 5.1
if(-not (Get-Command Get-TGFRegistryPlan -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
if(-not (Get-Command Get-TGFServicePlan -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'ServiceChanges.ps1')}
if(-not (Get-Command Get-TGFMemoryTargetPlan -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'MemoryTargets.ps1')}
$script:TGFProofReasons=@{
 'Blocked'='Ausführung durch Katalogprüfung gesperrt'
 'Manual'='Manueller Schritt'
 'NotApplicable'='Für dieses Windows nicht freigegeben'
 'already'='Ziel bereits erreicht'
 'protected-or-device'='Schutzfunktion oder fehlendes Gerät'
 'protected-service'='Systemdienst von Änderungen ausgenommen'
 'protected-command'='Sicherheits- oder Systembefehl von Änderungen ausgenommen'
 'missing-service'='Dienst fehlt'
 'service-readonly'='Rechte für Änderung und Rücknahme fehlen'
 'has-dependents'='Andere laufende Dienste hängen davon ab'
 'transitional'='Dienst im Zustandswechsel'
 'missing-task'='Aufgabe fehlt'
 'running-task'='Aufgabe läuft'
 'unsupported-power'='Einstellung oder Energiealias fehlt'
 'load-risk'='Last- oder Stabilitätsrisiko'
 'app-present'='App gefunden, Entfernung nicht getestet'
 'app-absent'='App im Testkonto nicht vorhanden'
 'no-device'='Benötigte Hardware nicht verfügbar'
 'task-preview'='Nur Aufgaben-Vorschau'
 'preview-only'='Nur Vorschau, keine verifizierbare Rücknahme'
 'readback'='Ziel und Rücknahme geprüft'
 'error'='Fehler im Prüflauf'
 'unavailable'='Im Gast nicht anwendbar'
}
$script:TGFProofMethods=@{'memory-roundtrip'='Windows-Speicheroption';'memory-seeded'='Speicheroption mit Testvorgabe';'registry-seeded'='Registry mit Testvorgabe';'registry-roundtrip'='Registry-Werte';'service-roundtrip'='Dienstzustand';'power-roundtrip'='Energiewerte';'task-roundtrip'='Aufgabenstatus';'mouse-roundtrip'='Mauswerte';'scheme-roundtrip'='Aktiver Energieplan';'preview'='Vorschau'}
function Import-TGFTweakEvidence {
 param([string]$Json,[string[]]$KnownIds)
 if($Json.Length -gt 1MB){throw 'Nachweisdatei zu groß.'}
 $d=$Json|ConvertFrom-Json -ErrorAction Stop
 $perRevision=$d.format -ceq 'tgf-vm-evidence-v4'
 $perItemDate=$perRevision -or $d.format -ceq 'tgf-vm-evidence-v3'
 $v2=$perItemDate -or $d.format -ceq 'tgf-vm-evidence-v2'
 $fields=@('format','build','edition','date','items')
 $columns=@('id','result','method')
 if($v2){$fields+='revision';$columns+='reason'}
 if($perItemDate){$columns+='testedOn'}
 if($perRevision){$columns+='testedRevision'}
 if(!$d -or $d -is [array] -or @($d.PSObject.Properties.Name|Where-Object {$_ -cnotin $fields}).Count -or
   (!$v2 -and $d.format -cne 'tgf-vm-evidence-v1') -or ($v2 -and ($d.revision -isnot [string] -or $d.revision -notmatch '^\d{1,7}$')) -or
   $d.build -isnot [string] -or $d.build -notmatch '^\d{4,6}$' -or $d.edition -isnot [string] -or $d.edition -notmatch '^[A-Za-z0-9_-]{1,60}$' -or $d.date -isnot [string] -or $d.date -notmatch '^\d{4}-\d{2}-\d{2}$' -or $d.items -isnot [array] -or $d.items.Count -gt 5000){throw 'Ungültiges Nachweisformat.'}
 $date=[datetime]::MinValue
 if(-not [datetime]::TryParseExact($d.date,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$date)){throw 'Ungültiges Datum.'}
 $known=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
 foreach($id in $KnownIds){[void]$known.Add($id)}
 $items=@{};$methods=@{};$reasons=@{};$dates=@{};$revisions=@{}
 foreach($item in $d.items){
  if($item.id -isnot [string] -or !$known.Contains($item.id) -or $items.ContainsKey($item.id) -or
    $item.result -isnot [string] -or $item.result -cnotin 'restored','failed','skipped' -or
    $item.method -isnot [string] -or $item.method -cnotin $script:TGFProofMethods.Keys -or
    ($item.method -ceq 'preview' -and (!$v2 -or $item.result -ne 'skipped')) -or
    ($item.method -cin 'registry-seeded','memory-roundtrip','memory-seeded' -and (!$perRevision -or $item.result -ne 'restored' -or !$item.testedOn)) -or
    @($item.PSObject.Properties.Name|Where-Object {$_ -cnotin $columns}).Count){throw 'Ungültiger oder doppelter Nachweis.'}
  if($v2){
   if($item.reason -isnot [string] -or $item.reason -cnotin $script:TGFProofReasons.Keys -or
      (($item.result -ceq 'restored') -ne ($item.reason -ceq 'readback')) -or
      (($item.result -ceq 'failed') -ne ($item.reason -ceq 'error'))){throw 'Nachweis und Prüfgrund stimmen nicht überein.'}
   $reasons[$item.id]=$item.reason
  }
  if($perItemDate -and $item.PSObject.Properties['testedOn']){
   $stamp=[datetime]::MinValue
   if($item.testedOn -isnot [string] -or -not [datetime]::TryParseExact($item.testedOn,'yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$stamp)){throw 'Ungültiges Prüfdatum.'}
   $dates[$item.id]=$item.testedOn
  }
  if($perRevision -and $item.PSObject.Properties['testedRevision']){
   if(!$dates.ContainsKey($item.id) -or $item.testedRevision -isnot [string] -or $item.testedRevision -cnotmatch '\A[0-9]{1,7}\z'){throw 'Ungültige Prüfversion.'}
   $revisions[$item.id]=$item.testedRevision
  }
  $items[$item.id]=$item.result;$methods[$item.id]=$item.method
 }
 $system=if([int]$d.build -ge 22000){'Windows 11'}elseif([int]$d.build -ge 10240){'Windows 10'}else{'Windows'}
 $ed=switch($d.edition){'Professional'{'Pro'} 'EnterpriseSEval'{'LTSC Eval'} default{$d.edition}}
 $build=if($v2){"$($d.build).$($d.revision)"}else{$d.build}
 if($revisions.Count){$build=$d.build}
 return @{Build=$d.build;Revision=$d.revision;Revisions=$revisions;Edition=$d.edition;Date=$d.date;Dates=$dates;Items=$items;Methods=$methods;Reasons=$reasons;Label="$system $ed · $build"}
}
function Get-TGFProofDescription {
 param([string]$Id,$Evidence)
 if(!$Evidence -or !$Evidence.Items.ContainsKey($Id)){return 'Kein Nachweis'}
 $kind=$script:TGFProofMethods[$Evidence.Methods[$Id]]
 $status=switch($Evidence.Items[$Id]){
  'restored'{"$kind geprüft und zurückgesetzt"}
  'failed'{"$kind · Prüfung fehlgeschlagen"}
  'skipped'{if($Evidence.Reasons[$Id]){$script:TGFProofReasons[$Evidence.Reasons[$Id]]}else{'Prüfung übersprungen'}}
 }
 $tested=if($Evidence.Dates -and $Evidence.Dates.ContainsKey($Id)){$Evidence.Dates[$Id]}else{$Evidence.Date}
 $label=$Evidence.Label
 if($Evidence.Revisions -and $Evidence.Revisions.Count){
  $revision=if($Evidence.Revisions.ContainsKey($Id)){$Evidence.Revisions[$Id]}else{$Evidence.Revision}
  $label+=".$revision"
 }
 "$label · $status · $tested"
}
function Get-TGFTweakFacts {
 param([array]$Catalog,[string]$Id,$Evidence,$TargetIndex)
 $item=@($Catalog|Where-Object Id -eq $Id)
 if($item.Count -ne 1){throw 'Kennung nicht eindeutig.'}
 $item=$item[0];$plan=@(Get-TGFRegistryPlan $item.ApplyCommand)
 $memory=Get-TGFMemoryTargetPlan $item.Id $item.ApplyCommand
 $method=if($item.Id -like 'TGF-BIOS-*'){'Hardware Doctor · BIOS / UEFI'}elseif($memory){'Speichersicherung'}elseif($plan.Count){'Registry-Sicherung'}elseif(Get-TGFServicePlan $item.ApplyCommand){'Dienst-Sicherung'}elseif((Get-Command Get-TGFTaskTargetPlan -ErrorAction SilentlyContinue) -and (Get-TGFTaskTargetPlan $item.ApplyCommand)){'Aufgabensicherung'}elseif((Get-Command Get-TGFPowerTargetPlan -ErrorAction SilentlyContinue) -and (Get-TGFPowerTargetPlan $item.ApplyCommand)){'Energiesicherung'}elseif($item.ApplyCommand -match '^\s*Write-Host\b'){'Anleitung'}else{'Sonstige Aktion'}
 $matches=if($TargetIndex){@(@(foreach($a in $plan){$key=("$($a.Path)\$($a.Name)").ToLowerInvariant();foreach($other in @($TargetIndex[$key])){if($other -ne $Id){$other}}})|Sort-Object -Unique)}else{@(@(foreach($other in $Catalog){if($other.Id -eq $Id){continue};foreach($a in $plan){foreach($b in @(Get-TGFRegistryPlan $other.ApplyCommand)){if($a.Path -ieq $b.Path -and $a.Name -ieq $b.Name){$other.Id;break}}}})|Sort-Object -Unique)}
 if($memory){$matches=@($script:TGFMemoryAliases[$memory.Name]|Where-Object {$_ -cne $Id})}
 $proof=Get-TGFProofDescription $Id $Evidence
 if($Evidence -and $Evidence.Items.ContainsKey($Id)){$proof+=' · Herkunft ungeprüft. Keine Leistungsmessung.'}
 [pscustomobject]@{Id=$item.Id;Name=$item.NameDE;Beschreibung=$item.DescriptionDE;Prüfung=$item.Quality.Label;Hinweis=$item.Quality.Reason;Gesperrt=[bool]$item.Quality.Blocked;Anwendung=if($memory){$memory.Name+' → '+$(if($memory.Enabled){'Ein'}else{'Aus'})}elseif($plan.Count){@($plan|ForEach-Object { if($_.Exists){"$($_.Name) → $($_.Value)"}else{"$($_.Name) entfernen"} }) -join ' · '}else{'Keine statischen Zielwerte'};Kategorie=$item.Category;Risiko=[string]$item.Risk;Build=if($item.MinWindows11Build){"Windows 10 ≥ $($item.MinBuild) · Windows 11 ≥ $($item.MinWindows11Build)"}elseif($item.MaxBuild){"$($item.MinBuild) – $($item.MaxBuild)"}elseif($item.MinBuild){"Ab $($item.MinBuild)"}else{'Je nach Windows-Version'};Revision=$item.MinRevision;Edition=($item.Editions -join ', ');Sicherung=$method;Konflikte=$matches;Aliases=@($item.Quality.Siblings);Quelle=$item.Quality.SourceUrl;Nachweis=$proof}
}
function New-TGFTweakTargetIndex {
 param([array]$Catalog)
 $index=@{}
 foreach($item in $Catalog){foreach($target in @(Get-TGFRegistryPlan $item.ApplyCommand)){
  $key=("$($target.Path)\$($target.Name)").ToLowerInvariant()
  if(-not $index.ContainsKey($key)){$index[$key]=[Collections.Generic.List[string]]::new()}
  if(-not $index[$key].Contains($item.Id)){$index[$key].Add($item.Id)}
 }}
 return $index
}
function Get-TGFEvidenceFilter {
 param([string]$Id,$Evidence)
 if(-not $Evidence -or -not $Evidence.Items.ContainsKey($Id)){return 'missing'}
 return [string]$Evidence.Items[$Id]
}

function Compare-TGFVMEvidence {
 param([string]$Id,$First,$Second)
 $a=Get-TGFEvidenceFilter $Id $First;$b=Get-TGFEvidenceFilter $Id $Second
 [pscustomobject]@{First=$a;Second=$b;Different=($a -cne $b -or ($First -and $Second -and $First.Reasons[$Id] -cne $Second.Reasons[$Id]));FirstMethod=if($First){$First.Methods[$Id]};SecondMethod=if($Second){$Second.Methods[$Id]}}
}
