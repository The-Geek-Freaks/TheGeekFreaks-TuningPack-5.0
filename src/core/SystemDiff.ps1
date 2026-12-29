#Requires -Version 5.1
# Snapshot contains only fixed categories, hashed display names and bounded values.
function Get-TGFSystemDiffKey {
 param([Parameter(Mandatory)][string]$Text)
 $normalized=$Text.Trim().ToLowerInvariant()
 $sha=[Security.Cryptography.SHA256]::Create()
 try {$hash=$sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($normalized))}
 finally {$sha.Dispose()}
 return ([BitConverter]::ToString($hash)).Replace('-','').Substring(0,20)
}
function ConvertTo-TGFSystemDiffItems {
 param([array]$Records,[string]$Prefix)
 $groups=[ordered]@{}
 foreach($record in $Records){
  if(-not $record.Name -or $null -eq $record.Value){continue}
  $key=if($Prefix -eq 'KB'){[string]$record.Name}else{"$Prefix-$(Get-TGFSystemDiffKey ([string]$record.Name))"}
  $value=[string]$record.Value
  if($key -notmatch '^(KB\d{4,10}|(?:DEV|SVC|START|PLAN)-[A-F0-9]{20}|TGF-[A-Z0-9-]{1,60}|BUILD)$' -or $value.Length -gt 120){throw 'Ungültiger Eintrag.'}
  if($Prefix -eq 'DEV' -and $value -notmatch '^\d+(?:\.\d+){1,7}$'){throw 'Unbekanntes Treiberversionsformat.'}
  if($Prefix -eq 'SVC' -and $value -notin 'Auto','Manual','Disabled','Boot','System','Unknown'){throw 'Unbekannter Dienststarttyp.'}
  if(-not $groups.Contains($key)){$groups[$key]=[Collections.Generic.List[string]]::new()}
  $groups[$key].Add($value)
 }
 foreach($key in $groups.Keys){
  $values=@($groups[$key] | Sort-Object)
  $combined=$values -join '|'
  if($combined.Length -gt 500){throw 'Zu viele gleichnamige Einträge.'}
  [pscustomobject]@{Key=$key;Value=$combined}
 }
}
function Get-TGFSystemDiffCategory {
 param([ValidateSet('Windows','Drivers','Power','Startup','Services','Hotfixes','Tweaks')][string]$Category)
 switch($Category){
  'Windows' {
   $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
   if(-not $os.BuildNumber -or -not $os.Version){throw 'Windows-Version nicht verfügbar.'}
   @([pscustomobject]@{Key='BUILD';Value=("$($os.BuildNumber) / $($os.Version)")})
  }
  'Drivers' {
   $rows=@(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object {$_.DeviceName -and $_.DriverVersion} |
    ForEach-Object {[pscustomobject]@{Name=[string]$_.DeviceName;Value=[string]$_.DriverVersion}})
   @(ConvertTo-TGFSystemDiffItems $rows 'DEV')
  }
  'Power' {
   $plans=@(Get-CimInstance -Namespace root/cimv2/power -ClassName Win32_PowerPlan -Filter 'IsActive=True' -ErrorAction Stop)
   if($plans.Count -ne 1 -or -not $plans[0].ElementName){throw 'Aktiver Energieplan nicht eindeutig.'}
   @(ConvertTo-TGFSystemDiffItems @([pscustomobject]@{Name=$plans[0].InstanceID;Value='Aktiv'}) 'PLAN')
  }
  'Startup' {
   $rows=@(Get-CimInstance Win32_StartupCommand -ErrorAction Stop | Where-Object Name |
      ForEach-Object {[pscustomobject]@{Name=[string]$_.Name;Value='Vorhanden'}})
   @(ConvertTo-TGFSystemDiffItems $rows 'START')
  }
  'Services' {
   $rows=@(Get-CimInstance Win32_Service -ErrorAction Stop | Where-Object {$_.Name -and $_.StartMode} |
      ForEach-Object {[pscustomobject]@{Name=[string]$_.Name;Value=[string]$_.StartMode}})
   @(ConvertTo-TGFSystemDiffItems $rows 'SVC')
  }
  'Hotfixes' {
   $rows=@(Get-HotFix -ErrorAction Stop|Where-Object {$_.HotFixID -match '^KB\d{4,10}$'}|
      ForEach-Object {[pscustomobject]@{Name=$_.HotFixID;Value='Installiert'}})
   @(ConvertTo-TGFSystemDiffItems $rows 'KB')
  }
  'Tweaks' {
   . (Join-Path $PSScriptRoot 'TweakEngine.ps1') -ReadOnly
   @((Get-TGFAppliedTweaks) | Where-Object {$_ -cmatch '^TGF-[A-Z0-9-]{1,60}$'} |
      ForEach-Object {[pscustomobject]@{Key=[string]$_;Value='Aktiv'}})
  }
 }
}
function New-TGFSystemDiffSnapshot {
 param([hashtable]$Sync=@{})
 $areas=[ordered]@{}
 foreach($name in 'Windows','Drivers','Power','Startup','Services','Hotfixes','Tweaks'){
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
  $Sync.Message="Lese $name ..."
  try{
   $items=@(Get-TGFSystemDiffCategory -Category $name)
   if($items.Count -gt 20000){throw 'Zu viele Einträge.'}
   $areas[$name]=@{Success=$true;Items=$items}
  }catch{ $areas[$name]=@{Success=$false;Items=@()} }
 }
 [pscustomobject]@{Schema='tgf-system-diff-v1';Created=(Get-Date).ToUniversalTime().ToString('o');Areas=$areas}
}
function Import-TGFSystemDiffSnapshot {
 param([Parameter(Mandatory)][string]$Json)
 if($Json.Length -gt 8MB){throw 'Momentaufnahme größer als 8 MiB.'}
 $d=$Json|ConvertFrom-Json -ErrorAction Stop
 if($d.Schema -cne 'tgf-system-diff-v1' -or -not $d.Areas){throw 'Unbekanntes Format.'}
 $areas=[ordered]@{};$allowed=@('Windows','Drivers','Power','Startup','Services','Hotfixes','Tweaks')
 if(@($d.Areas.PSObject.Properties.Name |Where-Object {$_ -cnotin $allowed}).Count){throw 'Unbekannter Bereich.'}
 foreach($name in $allowed){
  $area=$d.Areas.$name
  if(-not $area -or $area.Success -isnot [bool] -or $area.Items -isnot [array] -or $area.Items.Count -gt 20000 -or (-not $area.Success -and $area.Items.Count)){throw 'Ungültiger Bereich.'}
  $seen=@{};$items=@(foreach($row in $area.Items){
   if($row.Key -isnot [string] -or $row.Value -isnot [string] -or $row.Key.Length -gt 65 -or $row.Value.Length -gt 500 -or
     $row.Key -cnotmatch '^(KB\d{4,10}|(?:DEV|SVC|START|PLAN)-[A-F0-9]{20}|TGF-[A-Z0-9-]{1,60}|BUILD)$' -or
     $row.Value -notmatch '^[A-Za-z0-9 .,_:/|-]{1,500}$' -or $seen.ContainsKey($row.Key)){throw 'Ungültiger Eintrag.'}
   $valid=switch($name){
    'Windows' {$row.Key -ceq 'BUILD' -and $row.Value -match '^\d{4,6} / \d+(?:\.\d+){1,3}$'}
    'Drivers' {$row.Key -cmatch '^DEV-[A-F0-9]{20}$' -and $row.Value -match '^\d+(?:\.\d+){1,7}(?:\|\d+(?:\.\d+){1,7})*$'}
    'Power' {$row.Key -cmatch '^PLAN-[A-F0-9]{20}$' -and $row.Value -ceq 'Aktiv'}
    'Startup' {$row.Key -cmatch '^START-[A-F0-9]{20}$' -and $row.Value -match '^Vorhanden(?:\|Vorhanden)*$'}
    'Services' {$row.Key -cmatch '^SVC-[A-F0-9]{20}$' -and $row.Value -match '^(Auto|Manual|Disabled|Boot|System|Unknown)(\|(Auto|Manual|Disabled|Boot|System|Unknown))*$'}
    'Hotfixes' {$row.Key -cmatch '^KB\d{4,10}$' -and $row.Value -match '^Installiert(?:\|Installiert)*$'}
    'Tweaks' {$row.Key -cmatch '^TGF-[A-Z0-9-]{1,60}$' -and $row.Value -ceq 'Aktiv'}
   }
   if(-not $valid){throw 'Eintrag passt nicht zum Bereich.'}
   $seen[$row.Key]=$true
   [pscustomobject]@{Key=$row.Key;Value=$row.Value}
  })
  $areas[$name]=@{Success=$area.Success;Items=$items}
 }
 $date=[datetimeoffset]::MinValue
 if(-not [datetimeoffset]::TryParse([string]$d.Created,[ref]$date)){throw 'Ungültiger Zeitpunkt.'}
 [pscustomobject]@{Schema='tgf-system-diff-v1';Created=$date.ToUniversalTime().ToString('o');Areas=$areas}
}
function Compare-TGFSystemDiffSnapshot {
 param([Parameter(Mandatory)]$Before,[Parameter(Mandatory)]$After)
 $rows=[Collections.Generic.List[object]]::new()
 foreach($name in 'Windows','Drivers','Power','Startup','Services','Hotfixes','Tweaks'){
  $a=$Before.Areas[$name];$b=$After.Areas[$name]
  if(-not $a.Success -or -not $b.Success){
   $rows.Add([pscustomobject]@{Area=$name;Key='-';Change='Unbekannt';Before='Nicht verfügbar';After='Nicht verfügbar'})
   continue
  }
  $left=@{};$right=@{}
  foreach($item in $a.Items){$left[$item.Key]=$item.Value}
  foreach($item in $b.Items){$right[$item.Key]=$item.Value}
  foreach($key in @(@($left.Keys)+@($right.Keys)|Sort-Object -Unique)){
   if(-not $left.ContainsKey($key)){$change='Hinzugefügt'}
   elseif(-not $right.ContainsKey($key)){$change='Entfernt'}
   elseif($left[$key] -cne $right[$key]){$change='Geändert'}
   else{continue}
   $rows.Add([pscustomobject]@{Area=$name;Key=$key;Change=$change;Before=[string]$left[$key];After=[string]$right[$key]})
  }
 }
 $rows.ToArray()
}