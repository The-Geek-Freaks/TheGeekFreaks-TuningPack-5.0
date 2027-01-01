#Requires -Version 5.1
# Only statically parse one or more powercfg writes followed by setactive.
. (Join-Path $PSScriptRoot 'PowerExtras.ps1')
$script:TGFPowerTargetFolder=Join-Path $env:LOCALAPPDATA 'TGF5\power-targets'
function Get-TGFPowerTargetPlan {
 param([string]$Command)
 if($Command -notmatch '^\s*(?i:powercfg(?:\.exe)?\s)'){return $null}
 $parts=@($Command -split ';'|ForEach-Object {$_.Trim()}|Where-Object {$_})
 # /change and /x use minutes; PowerRead/Write*ValueIndex use seconds.
 # Map only Microsoft's four documented inactivity settings, never execute text.
 if($parts.Count -and $parts[0] -match '^(?i:powercfg(?:\.exe)?\s+[-/](?:change|x)\s)'){
  $map=@{
   monitor=@('7516b95f-f776-4464-8c53-06167f40cc99','3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e')
   disk=@('0012ee47-9041-4b5d-9b77-535fba8b1442','6738e2c4-e8a5-4a42-b16a-e040e769756e')
   standby=@('238c9fa8-0aad-41ed-83f4-97be242c8f20','29f6c1db-86da-48c5-9fdb-f2b67b1f44da')
   hibernate=@('238c9fa8-0aad-41ed-83f4-97be242c8f20','9d7815a6-7ee4-497e-8888-515a05f02364')
  }
  $items=[Collections.Generic.List[object]]::new();$seen=@{}
  foreach($line in $parts){
   if($line -notmatch '^(?i:powercfg(?:\.exe)?\s+[-/](?:change|x)\s+[-/]?(?<setting>monitor|disk|standby|hibernate)-timeout-(?<mode>ac|dc)\s+(?<value>\d{1,10}))$'){return $null}
   $name=$Matches.setting.ToLowerInvariant();$mode=$Matches.mode.ToUpperInvariant();$minutes=[uint64]$Matches.value
   if($minutes -gt [math]::Floor([uint32]::MaxValue / 60)){return $null}
   $key="$name|$mode";if($seen.ContainsKey($key)){return $null};$seen[$key]=$true
   $items.Add([pscustomobject]@{Mode=$mode;Group=$map[$name][0];Guid=$map[$name][1];Wanted=[uint32]($minutes*60)})
  }
  return [pscustomobject]@{Version=1;Targets=$items.ToArray()}
 }
 if($parts.Count -lt 2 -or $parts[-1] -notmatch '^(?i:powercfg(?:\.exe)?\s+[-/]setactive\s+scheme_current)$'){return $null}
 $items=[Collections.Generic.List[object]]::new();$seen=@{}
 foreach($line in $parts[0..($parts.Count-2)]){
  if($line -notmatch '^(?i:powercfg(?:\.exe)?\s+[-/]set(?<mode>ac|dc)valueindex\s+scheme_current\s+(?<group>[a-z0-9_-]+)\s+(?<setting>[a-z0-9_-]+)\s+(?<value>\d{1,10}))$'){return $null}
  $mode=$Matches.mode.ToUpperInvariant();$group=$Matches.group.ToUpperInvariant();$setting=$Matches.setting.ToUpperInvariant();$v=[uint64]$Matches.value
  if($v -gt [uint32]::MaxValue){return $null}
  $key="$mode|$group|$setting";if($seen.ContainsKey($key)){return $null};$seen[$key]=$true
  $items.Add([pscustomobject]@{Mode=$mode;Group=$group;Guid=$setting;Wanted=[uint32]$v})
 }
 [pscustomobject]@{Version=1;Targets=$items.ToArray()}
}
function ConvertFrom-TGFPowerTargetAliases {
 param([string[]]$Lines)
 $map=@{};$previous=$null
 foreach($line in $lines){
  # Windows lists hidden settings and aliases on two adjacent lines in /qh.
  if($previous -and $line -match '^\s*GUID[ -]Alias\s*:\s*([a-zA-Z0-9_-]+)\s*$'){
   $line="$previous $($Matches[1])"
  }
  $previous=$null
  if($line -match '^\s*[^:]+:\s*([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})(?:\s|$)'){$previous=$Matches[1]}
  if([string]$line -match '(?i)^\s*([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\s+(?:\(\s*)?([a-z0-9_-]+)(?:\s*\))?\s*$'){
   $name=$Matches[2].ToUpperInvariant();$guid=([guid]$Matches[1]).ToString()
   if($map.ContainsKey($name) -and $map[$name] -ne $guid){throw "Mehrdeutiger Energiealias $name."};$map[$name]=$guid
  }
 }
 if(-not $map.Count){throw 'Windows hat keine Energiealiase geliefert.'}
 return $map
}
function Invoke-TGFPowerTargetAliasQuery {
 $exe=Join-Path $env:SystemRoot 'System32\powercfg.exe'
 $lines=@(& $exe /aliases 2>&1)
 if($LASTEXITCODE -ne 0){throw 'Windows-Energiealiase sind nicht verfügbar.'}
 $all=@(& $exe /qh 2>&1)
 if($LASTEXITCODE -eq 0){return $lines+$all}
 return $lines
}
function Get-TGFPowerTargetAliases {
 if($script:TGFPowerTargetAliasCache){return $script:TGFPowerTargetAliasCache.Clone()}
 $lines=@(Invoke-TGFPowerTargetAliasQuery)
 $map=ConvertFrom-TGFPowerTargetAliases $lines
 $script:TGFPowerTargetAliasCache=$map.Clone()
 return $map
}
function Resolve-TGFPowerTarget {
 param([string]$Token,[hashtable]$Aliases)
 $guid=[guid]::Empty
 if([guid]::TryParse($Token,[ref]$guid)){return $guid.ToString()}
 if(-not $Aliases.ContainsKey($Token.ToUpperInvariant())){throw "Energiealias $Token ist auf diesem Windows nicht verfügbar."}
 return [string]$Aliases[$Token.ToUpperInvariant()]
}
function Get-TGFPowerTargetState {
 param([Parameter(Mandatory)]$Plan)
 if($Plan.Version -ne 1 -or -not @($Plan.Targets).Count){throw 'Ungültiger Energieplan.'}
 $aliases=Get-TGFPowerTargetAliases
 $scheme=Get-TGFPowerExtraPlan;$seen=@{}
 Initialize-TGFPowerExtraNative
 $targets=@(foreach($row in $Plan.Targets){
  if($row.Mode -notin 'AC','DC' -or $null -eq $row.Wanted){throw 'Ungültiges Energieziel.'}
  $group=Resolve-TGFPowerTarget $row.Group $aliases;$id=Resolve-TGFPowerTarget $row.Guid $aliases
  $key="$($row.Mode)|$group|$id";if($seen.ContainsKey($key)){throw 'Doppelte Energieoption nach Auflösung.'};$seen[$key]=$true
  $value=[TGF.PowerExtraNative]::Read([guid]$scheme,[guid]$group,[guid]$id,($row.Mode -eq 'AC'))
  [pscustomobject]@{Mode=$row.Mode;Group=$group;Guid=$id;Value=[uint32]$value;Wanted=[uint32]$row.Wanted}
 })
 if((Get-TGFPowerExtraPlan) -ne $scheme){throw 'Energieplan während des Lesens gewechselt.'}
 [pscustomobject]@{Scheme=$scheme;Targets=$targets}
}
function Test-TGFPowerTargetPlan {
 param([Parameter(Mandatory)]$Plan)
 $state=Get-TGFPowerTargetState $Plan
 return (@($state.Targets|Where-Object {$_.Value -ne $_.Wanted}).Count -eq 0)
}
function Set-TGFPowerTargetValues {
 param([string]$Scheme,[array]$Targets,[string]$Field)
 Initialize-TGFPowerExtraNative
 foreach($row in $Targets){
  if((Get-TGFPowerExtraPlan) -ne $Scheme){throw 'Energieplan gewechselt. Weitere Änderungen gestoppt.'}
  [TGF.PowerExtraNative]::Write([guid]$Scheme,[guid]$row.Group,[guid]$row.Guid,($row.Mode -eq 'AC'),[uint32]$row.$Field)
 }
 if((Get-TGFPowerExtraPlan) -ne $Scheme){throw 'Energieplan gewechselt. Aktivierung gestoppt.'}
 [TGF.PowerExtraNative]::Activate([guid]$Scheme)
}
function Save-TGFPowerTargetSnapshot {
 param([string]$Path,$Record)
 [void][IO.Directory]::CreateDirectory($script:TGFPowerTargetFolder)
 $raw=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Depth 6 -Compress))
 $s=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($raw,0,$raw.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Read-TGFPowerTargetSnapshot {
 param([string]$Path)
 $file=Get-Item -LiteralPath $Path -ErrorAction Stop
 if($file.Length -gt 1MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Energiesicherung.'}
 Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
}
function Remove-TGFPowerTargetSnapshot {param([string]$Path) Remove-Item -LiteralPath $Path -ErrorAction Stop}
function Restore-TGFCatalogPowerTarget {
 param([Parameter(Mandatory)][string]$Id)
 $t=@(Get-TGFTweakCatalog | Where-Object { $_.Id -ceq $Id })
 if($t.Count -ne 1 -or !(Get-TGFPowerTargetPlan $t[0].ApplyCommand)){throw 'Invalid power target.'}
 Invoke-TGFUndo -Tweak $t[0]
}
function Invoke-TGFPowerTargetChange {
 [CmdletBinding()]param([Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Id,[Parameter(Mandatory)]$Plan,[switch]$Undo,[switch]$KeepSnapshot)
 Invoke-TGFSerialized {
  $path=Join-Path $script:TGFPowerTargetFolder ($Id+'.json')
  $now=Get-TGFPowerTargetState $Plan
  $exists=Test-Path -LiteralPath $path -PathType Leaf
  if($Undo -and -not $exists){throw 'Keine ursprünglichen Energiewerte gesichert.'}
  if($exists){
   $record=Read-TGFPowerTargetSnapshot $path
   if($record.Version -ne 1 -or $record.Id -cne $Id -or $record.Scheme -cne $now.Scheme -or @($record.Targets).Count -ne @($now.Targets).Count){throw 'Sicherung passt nicht zum aktiven Energieplan.'}
   for($i=0;$i -lt $now.Targets.Count;$i++){
    $a=$record.Targets[$i];$b=$now.Targets[$i]
    # Earlier 5.0 builds could retain a snapshot after Windows rejected
    # PERFCHECK=0. Only Undo may recover it, and only for this exact target.
    $legacy=$Undo -and $Id -ceq 'TGF-LAT-022' -and $b.Guid -eq '4d2b0152-7d5c-498b-88e2-34345392a2c5' -and
        $b.Mode -eq 'AC' -and $null -ne $a.Wanted -and [uint32]$a.Wanted -eq 0 -and $b.Wanted -eq 100 -and
        [uint32]$a.Value -ge 1 -and [uint32]$a.Value -le 5000
    if($a.Mode -ne $b.Mode -or $a.Group -ne $b.Group -or $a.Guid -ne $b.Guid -or (!$legacy -and [uint32]$a.Wanted -ne $b.Wanted) -or $null -eq $a.Value){throw 'Sicherungsziel stimmt nicht mit dem Auftrag überein.'}
    if($legacy -and $b.Value -ne [uint32]$a.Value -and $b.Value -ne 0){throw 'Energiewert wurde extern geändert. Sicherung bleibt erhalten.'}
    if($legacy){$b.Wanted=0}
    if($b.Value -ne [uint32]$a.Value -and $b.Value -ne $b.Wanted){throw 'Energiewert wurde extern geändert. Sicherung bleibt erhalten.'}
   }
  }else{
   foreach($file in @(Get-ChildItem -LiteralPath $script:TGFPowerTargetFolder -Filter '*.json' -File -ErrorAction SilentlyContinue)){
    if($file.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfte Energiesicherung.'}
    $other=Read-TGFPowerTargetSnapshot $file.FullName
    if($other.Version -ne 1 -or -not $other.Scheme -or -not @($other.Targets).Count){throw 'Vorhandene Energiesicherung ist ungültig.'}
    if($other.Scheme -ne $now.Scheme){continue}
    foreach($a in $other.Targets){foreach($b in $now.Targets){if($a.Mode -eq $b.Mode -and $a.Group -eq $b.Group -and $a.Guid -eq $b.Guid){throw 'Energieziel gehört bereits zu einer anderen Sicherung.'}}}
   }
   $record=@{Version=1;Id=$Id;Scheme=$now.Scheme;Targets=$now.Targets}
   Save-TGFPowerTargetSnapshot $path $record
  }
  $field=if($Undo){'Value'}else{'Wanted'}
  $before=$now.Targets
  try{
   $check=Get-TGFPowerTargetState $Plan
   if($check.Scheme -ne $now.Scheme){throw 'Energieplan gewechselt.'}
   for($i=0;$i -lt $before.Count;$i++){if($check.Targets[$i].Value -ne $before[$i].Value){throw 'Energiewert wurde während der Prüfung geändert.'}}
   Set-TGFPowerTargetValues -Scheme $now.Scheme -Targets $record.Targets -Field $field
   $after=Get-TGFPowerTargetState $Plan
   if($after.Scheme -ne $record.Scheme){throw 'Energieplan beim Rücklesen gewechselt.'}
   for($i=0;$i -lt $after.Targets.Count;$i++){if($after.Targets[$i].Value -ne [uint32]$record.Targets[$i].$field){throw 'Rücklesen der Energiewerte fehlgeschlagen.'}}
  }catch{
   $errorText=$_.Exception.Message
   try{
    $current=Get-TGFPowerTargetState $Plan
    if($current.Scheme -eq $now.Scheme){
     $safe=$true
     for($i=0;$i -lt $current.Targets.Count;$i++){if($current.Targets[$i].Value -ne $before[$i].Value -and $current.Targets[$i].Value -ne [uint32]$record.Targets[$i].$field){$safe=$false}}
     if($safe){Set-TGFPowerTargetValues -Scheme $now.Scheme -Targets $before -Field Value;$check=Get-TGFPowerTargetState $Plan;for($i=0;$i -lt $before.Count;$i++){if($check.Targets[$i].Value -ne $before[$i].Value){throw 'Rücksetzung nicht bestätigt.'}}}
    }
   }catch{Write-Warning 'Rücksetzung konnte nicht bestätigt werden. Sicherung bleibt erhalten.'}
   throw "$errorText Sicherung bleibt erhalten."
  }
  if($Undo -and -not $KeepSnapshot){Remove-TGFPowerTargetSnapshot $path}
  return @{Success=$true;Scheme=$now.Scheme;Undo=[bool]$Undo}
 }
}
