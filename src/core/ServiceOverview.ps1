#Requires -Version 5.1
# Baseline is informational. This module never starts, stops or changes services.
. (Join-Path $PSScriptRoot 'ServiceChanges.ps1')
function Get-TGFServiceBaseline {
 $path=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\service-baseline.json'
 $f=Get-Item -LiteralPath $path -ErrorAction Stop
 if($f.Length -gt 1MB -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Referenzdatei.'}
 $d=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($d.schema -cne 'tgf-service-baseline-v1' -or $d.services -isnot [array] -or $d.services.Count -ne 8 -or
    $d.source -cne 'https://github.com/ChrisTitusTech/winutil/blob/26.12.13/config/tweaks.json'){throw 'Die Dienstereferenz ist ungültig.'}
 $expected=@{lfsvc='Disabled';CscService='Disabled';DiagTrack='Disabled';MapsBroker='Manual';StorSvc='Manual';SharedAccess='Disabled';WerSvc='Disabled';WSearch='Disabled'}
 $seen=@{}
 foreach($s in $d.services){
  if($s.name -isnot [string] -or -not $expected.ContainsKey($s.name) -or $seen.ContainsKey($s.name) -or
     $s.startType -cne $expected[$s.name] -or $s.purpose -isnot [string] -or $s.purpose.Length -gt 120 -or
     $s.keys -isnot [array] -or -not $s.keys.Count -or @($s.keys|Where-Object {$_ -cnotmatch '^WPFTweaks[A-Za-z0-9]{1,100}$'}).Count){throw 'Ungültiger Referenzeintrag.'}
  $seen[$s.name]=$true
 }
 return $d
}
function Get-TGFServiceOverviewState {
 param([Parameter(Mandatory)][string]$Name)
 if($Name -notmatch '^[A-Za-z0-9_.-]{1,80}$'){throw 'Ungültiger Dienstname.'}
 try{$svc=Get-Service -Name $Name -ErrorAction Stop}
 catch{
  if($_.FullyQualifiedErrorId -match '^NoServiceFoundForGivenName'){return @{Available=$false;Missing=$true;Error=$null}}
  return @{Available=$false;Missing=$false;Error='Dienststatus nicht lesbar.'}
 }
 try {
  $info=Get-CimInstance Win32_Service -Filter "Name='$Name'" -ErrorAction Stop
  if(-not $info -or $info.Name -ine $Name -or $info.StartMode -notin @('Auto','Manual','Disabled','Boot','System')){throw 'Starttyp nicht verfügbar.'}
  $dependents=@($svc.DependentServices)
  $active=@($dependents | Where-Object { [string]$_.Status -eq 'Running' } | ForEach-Object Name)
  $pending=@($dependents | Where-Object { [string]$_.Status -notin @('Running','Stopped') }).Count
  $properties=Get-ItemProperty -LiteralPath ("HKLM:\SYSTEM\CurrentControlSet\Services\"+$Name) -ErrorAction Stop
  $raw=$properties.PSObject.Properties['DependOnService']
  $requirements=if($raw){@($raw.Value)}else{@()}
  $missing=@();$unclear=0
  foreach($required in $requirements){
   if($required -notmatch '^[A-Za-z0-9_.-]{1,80}$'){$unclear++;continue}
   try{$prerequisite=Get-Service -Name $required -ErrorAction Stop;if($prerequisite -is [IDisposable]){$prerequisite.Dispose()}}
   catch{if($_.FullyQualifiedErrorId -match '^NoServiceFoundForGivenName'){$missing+=$required}else{$unclear++}}
  }
  return @{
   Available=$true;Missing=$false;StartMode=[string]$info.StartMode;State=[string]$svc.Status
   ActiveDependents=$active;UnclearDependents=$pending;MissingRequired=$missing;UnclearRequired=$unclear
   DependentNames=@($dependents | ForEach-Object Name);RequiredNames=@($requirements)
   Error=$null
  }
 }catch{return @{Available=$false;Missing=$false;Error='Starttyp oder Abhängigkeiten nicht vollständig lesbar.'}}
 finally {if($svc -is [IDisposable]){$svc.Dispose()}}
}
function Get-TGFServiceCandidate {
 param([string]$Name,[string]$Target,$State,[array]$Catalog)
 # Only WSearch, already stopped, is eligible. WinUtil only changes startup type.
 # TGF also sends Stop-Service, so running or dependent states are never equivalent.
 if($Name -ne 'WSearch' -or $Target -ne 'Disabled' -or -not $State.Available -or
    $State.State -ne 'Stopped' -or $State.StartMode -eq 'Disabled' -or
    @($State.ActiveDependents).Count -ne 0 -or $State.UnclearDependents -ne 0 -or
    @($State.MissingRequired).Count -ne 0 -or $State.UnclearRequired -ne 0){return $null}
 $candidate=@($Catalog|Where-Object {$_.Id -eq 'TGF-EXE-023'})
 if($candidate.Count -ne 1 -or $candidate[0].Quality.Blocked){return $null}
 $plan=Get-TGFServicePlan ([string]$candidate[0].ApplyCommand)
 if(-not $plan -or $plan.Name -ine 'WSearch' -or $plan.StartupType -ne $Target){return $null}
 return $candidate[0].Id
}
function Get-TGFServiceComparison {
 param([Parameter(Mandatory)]$Baseline,[array]$Catalog,[hashtable]$Sync=@{})
 foreach($item in $Baseline.services){
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
  $Sync.Message="Lese Dienst $($item.name) ..."
  $state=Get-TGFServiceOverviewState -Name $item.name
  $match=if($state.Available){if($state.StartMode -eq $item.startType -or ($state.StartMode -eq 'Auto' -and $item.startType -eq 'Automatic')){'Identisch'}else{'Abweichung'}}elseif($state.Missing){'Fehlt'}else{'Unbekannt'}
  $candidate=if($match -eq 'Abweichung'){Get-TGFServiceCandidate -Name $item.name -Target $item.startType -State $state -Catalog $Catalog}else{$null}
  $detail=if($state.Available){
   $dep=if($state.DependentNames.Count){$state.DependentNames -join ', '}else{'keine gemeldet'}
   $required=if($state.RequiredNames.Count){$state.RequiredNames -join ', '}else{'keine gemeldet'}
   $missing=if($state.MissingRequired.Count){$state.MissingRequired -join ', '}else{'keine'}
   $text="Abhängige Dienste: $dep. Voraussetzungen: $required. Fehlende Voraussetzungen: $missing. Ungeklärt: $($state.UnclearRequired)."
   if($item.name -eq 'WSearch'){$text+=' Eine spätere Deaktivierung beeinträchtigt die Windows- und Outlook-Indizierung.'}
   $text
  }elseif($state.Missing){'Auf diesem Windows nicht vorhanden.'}else{$state.Error}
  [pscustomobject]@{
   Select=$false;Name=$item.name;Purpose=$item.purpose;Actual=if($state.Available){$state.StartMode}else{'–'}
   Reference=$item.startType;State=if($state.Available){$state.State}else{'–'}
   Difference=$match;Dependents=if($state.Available){"$(@($state.ActiveDependents).Count) aktiv · $($state.UnclearDependents) unbekannt"}else{'Unbekannt'}
   Candidate=$candidate;CanExport=[bool]$candidate;Detail=$detail
  }
 }
}
function New-TGFServiceProfile {
 param([Parameter(Mandatory)][array]$Rows,[array]$Catalog)
 $chosen=@($Rows|Where-Object {$_.Select})
 if($chosen.Count -ne 1 -or $chosen[0].Name -ne 'WSearch' -or $chosen[0].Candidate -ne 'TGF-EXE-023'){throw 'Bitte den passenden Suchdienst einzeln auswählen.'}
 $state=Get-TGFServiceOverviewState -Name 'WSearch'
 $candidate=Get-TGFServiceCandidate -Name 'WSearch' -Target 'Disabled' -State $state -Catalog $Catalog
 if($candidate -ne 'TGF-EXE-023'){throw 'Der Dienstzustand hat sich geändert oder ist nicht mehr eindeutig. Erneut lesen.'}
 return [ordered]@{formatVersion=2;name='Dienstprüfung - Windows-Suche';tweaks=@($candidate)}
}