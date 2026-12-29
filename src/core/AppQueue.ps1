#Requires -Version 5.1
. (Join-Path $PSScriptRoot 'AppInstaller.ps1')
. (Join-Path $PSScriptRoot 'AppInventory.ps1')
. (Join-Path $PSScriptRoot 'ParitySoftware.ps1')
# Official WinUtil 26.12.13 Microsoft Store entries. No arbitrary store IDs.
$script:TGFStorePackages=[ordered]@{
 '9NT1R1C2HH7J'='WPFInstallchatgpt'
 '9NKSQGP7F2NH'='WPFInstallwhatsapp'
}
function Get-TGFImportedAppMap {
 $file=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\app-mapping.json'
 $entries=(Get-Content -LiteralPath $file -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop).apps
 $map=@{}
 foreach($app in $entries){
  if ($app.key -isnot [string] -or $app.key -cnotmatch '\AWPFInstall[A-Za-z0-9._+-]{1,100}\z' -or
      $app.id -isnot [string] -or $app.id -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z' -or
      $app.name -isnot [string] -or $app.group -isnot [string] -or $map.ContainsKey($app.key)){throw 'Ungültige Katalogzuordnung.'}
  $source=if($null -eq $app.source){'winget'}else{[string]$app.source}
  $isStore=$script:TGFStorePackages.Contains($app.id)
  if($source -cnotin @('winget','msstore') -or
     ($isStore -and ($source -cne 'msstore' -or $script:TGFStorePackages[$app.id] -cne $app.key)) -or
     (-not $isStore -and $source -ceq 'msstore')){throw 'Ungültige Store-Zuordnung.'}
  $map[$app.key]=$app
 }
 foreach($id in $script:TGFStorePackages.Keys){
  $key=$script:TGFStorePackages[$id]
  if(-not $map.ContainsKey($key) -or $map[$key].id -cne $id -or $map[$key].source -cne 'msstore'){throw 'Store-Zuordnung unvollständig.'}
 }
 return $map
}
function Get-TGFQueueCatalog {
 $result=@{}; $catalog=Get-TGFAppCatalog
 foreach($group in $catalog.Keys){foreach($app in $catalog[$group]){
  $id=[string]$app.WinGet
  if($id -match '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z' -and -not $result.ContainsKey($id)){$result[$id]=[pscustomobject]@{Id=$id;Name=[string]$app.Name;Group=[string]$group;Source='winget'}}
 }}
 foreach($app in (Get-TGFImportedAppMap).Values){
  if($script:TGFStorePackages.Contains($app.id) -and $result.ContainsKey($app.id)){throw 'Store-ID kollidiert mit bestehendem Katalog.'}
  if(-not $result.ContainsKey($app.id)){$result[$app.id]=[pscustomobject]@{Id=$app.id;Name=$app.name;Group=$app.group;Source=if($app.source){$app.source}else{'winget'}}}
 }
 return $result
}
function ConvertFrom-TGFAppPresets {
 param([Parameter(Mandatory)][string]$Json,[Parameter(Mandatory)][hashtable]$Catalog)
 if($Json.Length -gt 1MB){throw 'App-Profildatei ist größer als 1 MiB.'}
 $data=$Json|ConvertFrom-Json -ErrorAction Stop
 if($data -is [array] -or $data.schema -cne 'tgf-app-presets-v1' -or
    $data.presets -isnot [array] -or $data.presets.Count -lt 1 -or $data.presets.Count -gt 50 -or
    @($data.PSObject.Properties.Name |Where-Object {$_ -cnotin @('schema','presets')}).Count){throw 'Ungültiges App-Profilformat.'}
 $seen=@{};$result=@()
 foreach($preset in $data.presets){
  if($preset.id -isnot [string] -or $preset.id -cnotmatch '\A[A-Za-z][A-Za-z0-9_]{0,40}\z' -or $seen.ContainsKey($preset.id) -or
     $preset.name -isnot [string] -or [string]::IsNullOrWhiteSpace($preset.name) -or $preset.name.Length -gt 80 -or
     $preset.description -isnot [string] -or $preset.description.Length -gt 400 -or
     $preset.name -match '[\x00-\x1f]' -or $preset.description -match '[\x00-\x1f]' -or
     $preset.packages -isnot [array] -or $preset.packages.Count -lt 1 -or $preset.packages.Count -gt 100 -or
     @($preset.PSObject.Properties.Name|Where-Object {$_ -cnotin @('id','name','description','packages')}).Count){throw 'Ungültiges App-Profil.'}
  $seen[$preset.id]=$true;$used=@{};$packages=@()
  foreach($id in $preset.packages){
   if($id -isnot [string] -or -not $Catalog.ContainsKey($id) -or $used.ContainsKey($id)){throw "Unbekanntes oder doppeltes Paket in $($preset.id)."}
   $null=Get-TGFQueueArguments -Id $id -Action install -Scope default -Catalog $Catalog
   $used[$id]=$true;$packages+=$Catalog[$id].Id
  }
  $result+=[pscustomobject]@{Id=$preset.id;Name=$preset.name;Description=$preset.description;Packages=$packages}
 }
 return $result
}
function Get-TGFAppPresets {
 param([Parameter(Mandatory)][hashtable]$Catalog)
 $path=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\app-presets.json'
 $file=Get-Item -LiteralPath $path -ErrorAction Stop
 if($file.Length -gt 1MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige App-Profildatei.'}
 return @(ConvertFrom-TGFAppPresets -Json ([IO.File]::ReadAllText($file.FullName)) -Catalog $Catalog)
}
function Get-TGFAppPresetPreview {
 param([Parameter(Mandatory)]$Preset,[Parameter(Mandatory)][hashtable]$Catalog,[hashtable]$Inventory,[switch]$SkipInstalled)
 if(-not $Preset.Packages -or $Preset.Packages.Count -gt 100){throw 'App-Profil ist leer oder zu groß.'}
 $seen=@{}
 foreach($id in $Preset.Packages){
  if($id -isnot [string] -or -not $Catalog.ContainsKey($id) -or $seen.ContainsKey($id)){throw 'App-Profil enthält unbekannte oder doppelte Kennungen.'}
  $null=Get-TGFQueueArguments -Id $id -Action install -Scope default -Catalog $Catalog
  $seen[$id]=$true
  $app=$Catalog[$id];$state=if($Inventory -and $Inventory.ContainsKey($id)){$Inventory[$id]}else{$null}
  $recognized=[bool]($state -and $state.Installed -is [bool] -and $state.Installed -and $state.Source -ieq $app.Source)
  $status=if($recognized){'Installiert erkannt'}elseif($state -and $state.Status -eq 'Nicht erkannt'){'Nicht erkannt'}else{'Unbekannt'}
  [pscustomobject]@{Id=$app.Id;Name=$app.Name;Source=$app.Source;Status=$status;Included=(-not ($SkipInstalled -and $recognized))}
 }
}
function Merge-TGFAppPresetSelection {
 param([AllowEmptyCollection()][string[]]$Selection=@(),[Parameter(Mandatory)][array]$Rows,[ValidateSet('Add','Replace')][string]$Mode,[Parameter(Mandatory)][hashtable]$Catalog)
 if($Rows.Count -gt 100 -or $Selection.Count -gt 500){throw 'Auswahl ist zu groß.'}
 $selected=@{}
 if($Mode -eq 'Add'){
  foreach($id in $Selection){
   if(-not $Catalog.ContainsKey($id)){throw 'Unbekannte vorhandene Auswahl.'}
   $selected[$Catalog[$id].Id]=$true
  }
 }
 $seen=@{}
 foreach($row in $Rows){
  if($row.Id -isnot [string] -or -not $Catalog.ContainsKey($row.Id) -or $row.Included -isnot [bool] -or $seen.ContainsKey($row.Id)){throw 'Ungültige Profilvorschau.'}
  $seen[$row.Id]=$true
  if($row.Included){$selected[$Catalog[$row.Id].Id]=$true}
 }
 if($selected.Count -gt 500){throw 'Auswahl darf höchstens 500 Pakete enthalten.'}
 return @($selected.Keys|Sort-Object)
}
function ConvertFrom-TGFAppQueueJson {
 param([Parameter(Mandatory)][string]$Json,[Parameter(Mandatory)][hashtable]$Catalog)
 if($Json.Length -gt 1MB){throw 'Datei ist größer als 1 MiB.'}
 $obj=$Json|ConvertFrom-Json -ErrorAction Stop
 if($obj -is [array] -or $obj.format -cne 'tgf-apps-v1' -or $obj.packages -isnot [array] -or $obj.packages.Count -lt 1 -or $obj.packages.Count -gt 500 -or @($obj.PSObject.Properties.Name |Where-Object {$_ -notin 'format','packages'}).Count){throw 'Ungültiges Paketlistenformat.'}
 $ids=@();$used=@{}
 foreach($id in $obj.packages){
  if($id -isnot [string] -or $id -notmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z' -or -not $Catalog.ContainsKey($id) -or $used.ContainsKey($id)){throw "Unbekannte oder doppelte Paket-ID: $id"}
  $used[$id]=$true;$ids+= $Catalog[$id].Id
 }
 return $ids
}
function Get-TGFQueueArguments {
 param([string]$Id,[ValidateSet('install','upgrade','uninstall')][string]$Action,[ValidateSet('default','user','machine')][string]$Scope,[hashtable]$Catalog)
 if($Id -notmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z' -or -not $Catalog.ContainsKey($Id)){throw 'Ungültige Paket-ID.'}
 if($Catalog[$Id].Id -ine $Id -or $Catalog[$Id].Id -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z'){throw 'Katalog und Auswahl unterscheiden sich.'}
 $source=if($null -eq $Catalog[$Id].Source){'winget'}else{[string]$Catalog[$Id].Source}
 $isStore=$script:TGFStorePackages.Contains($Id)
 if(($isStore -and $source -cne 'msstore') -or (-not $isStore -and $source -cne 'winget')){throw 'Paketquelle ist nicht zulässig.'}
 if($isStore -and $Scope -ne 'default'){throw 'Microsoft Store unterstützt in TGF nur den Standardbereich. Benutzer/Computer-Bereich nicht erzwingen.'}
 $arguments=@($Action,'--id',$Catalog[$Id].Id,'--exact','--source',$source)
 if($Action -eq 'uninstall' -and $Scope -ne 'default'){throw 'Entfernen unterstützt nur den Standardbereich.'}
 if($Scope -ne 'default'){$arguments+=@('--scope',$Scope)}
 return $arguments
}
function Start-TGFAppQueue {
 param([string[]]$Ids,[ValidateSet('install','upgrade','uninstall')][string]$Action,[ValidateSet('default','user','machine')][string]$Scope,[hashtable]$Sync,[switch]$Unattended,[hashtable]$Inventory)
 $catalog=Get-TGFQueueCatalog
 if(!$Ids.Count -or $Ids.Count -gt 500 -or @($Ids|Sort-Object -Unique).Count -ne $Ids.Count){throw 'Ungültige Auswahl.'}
 foreach($id in $Ids){$null=Get-TGFQueueArguments $id $Action $Scope $catalog}
 if($Action -eq 'uninstall'){
  if($Unattended){throw 'Unbeaufsichtigte Deinstallation wird nicht unterstützt.'}
  if(-not $Inventory){throw 'Zuerst ein eindeutiges Inventar erfassen.'}
  $null=Test-TGFAppQueueRemoval -Ids $Ids -Inventory $Inventory -Catalog $catalog -Scope $Scope
 }
 $command=Get-TGFParityWinGet
 $Sync.Total=$Ids.Count;$Sync.Current=0;$failed=0
 foreach($id in $Ids){
  if($Sync.CancelRequested){break}
  $Sync.Name=$catalog[$id].Name
  $arguments=Get-TGFQueueArguments $id $Action $Scope $catalog
  if($Unattended){$arguments+=@('--disable-interactivity','--silent');if($Action -eq 'install'){$arguments+='--no-upgrade'}}
  try{
   # WinGet presents its own license and installer dialogs, no auto-accept flags.
   $process=Start-Process -FilePath $command -ArgumentList $arguments -PassThru -Wait -ErrorAction Stop
   $code=$process.ExitCode
   $status=if($code -eq 0){'Erfolgreich'}elseif($code -eq 1602){'Fehler (1602): Installation vom Benutzer abgebrochen.'}elseif($code -eq 1618){'Fehler (1618): Eine andere Installation läuft bereits.'}elseif($code -eq 1603){'Fehler (1603): Der Installer meldet einen schwerwiegenden Fehler.'}else{"Fehler ($code)"}
   $process.Dispose()
  }catch{$status="Start fehlgeschlagen: $($_.Exception.Message)"}
  if($status -ne 'Erfolgreich'){$failed++}
  $Sync.Current++
  $Sync.Results.Enqueue([pscustomobject]@{Id=$id;Name=$catalog[$id].Name;Action=$Action;Status=$status})
 }
 $summary="$($Sync.Current - $failed) erfolgreich · $failed mit Fehler · $($Sync.Total - $Sync.Current) ausstehend."
 $Sync.Message=if($Sync.CancelRequested){"Gestoppt. $summary"}else{"Warteschlange beendet. $summary"}
}
