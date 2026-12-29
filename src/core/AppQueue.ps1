#Requires -Version 5.1
. (Join-Path $PSScriptRoot 'AppInstaller.ps1')
. (Join-Path $PSScriptRoot 'AppInventory.ps1')
. (Join-Path $PSScriptRoot 'ParitySoftware.ps1')
# Official WinUtil 26.12.13 Microsoft Store entries. No arbitrary store IDs.
$script:TGFStorePackages=[ordered]@{
 '9NT1R1C2HH7J'='WPFInstallchatgpt'
 '9NKSQGP7F2NH'='WPFInstallwhatsapp'
}
# Confirmed absent from the Microsoft community manifest repository on 2026-12-28.
# Retain the historical identifier for imported lists and uninstall inventory.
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
 param([string]$Id,[ValidateSet('install','upgrade','uninstall')][string]$Action,[ValidateSet('default','user','machine')][string]$Scope,[hashtable]$Catalog,[string]$Location,[string]$Version)
 if($Id -notmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z' -or -not $Catalog.ContainsKey($Id)){throw 'Ungültige Paket-ID.'}
 if($Catalog[$Id].Id -ine $Id -or $Catalog[$Id].Id -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z'){throw 'Katalog und Auswahl unterscheiden sich.'}
 $source=if($null -eq $Catalog[$Id].Source){'winget'}else{[string]$Catalog[$Id].Source}
 $isStore=$script:TGFStorePackages.Contains($Id)
 if(($isStore -and $source -cne 'msstore') -or (-not $isStore -and $source -cne 'winget')){throw 'Paketquelle ist nicht zulässig.'}
 if($isStore -and $Scope -ne 'default'){throw 'Microsoft Store unterstützt in TGF nur den Standardbereich. Benutzer/Computer-Bereich nicht erzwingen.'}
 $arguments=@($Action,'--id',$Catalog[$Id].Id,'--exact','--source',$source)
 if($Action -eq 'uninstall' -and $Scope -ne 'default'){throw 'Entfernen unterstützt nur den Standardbereich.'}
 if($Scope -ne 'default'){$arguments+=@('--scope',$Scope)}
 if($Version){
  if($Action -ne 'install' -or $source -ne 'winget' -or $Version -cnotmatch '\A[0-9][A-Za-z0-9.+_-]{0,63}\z'){throw 'Ungültige oder nicht unterstützte Paketversion.'}
  $arguments+=@('--version',$Version)
 }
 if($Location){
  if($Action -eq 'uninstall' -or $source -ne 'winget'){throw 'Installationsort wird nur für Community-Paketinstallationen unterstützt.'}
  if($Location -match '["\x00-\x1f]' -or -not [IO.Path]::IsPathRooted($Location)){throw 'Ungültiger Installationsort.'}
  $folder=Get-Item -LiteralPath $Location -Force -ErrorAction Stop
  if(-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Bitte einen vorhandenen regulären Ordner auswählen.'}
  $resolved=$folder.FullName.TrimEnd('\');if($resolved -match '^[A-Za-z]:$'){$resolved+='\.'}
  $arguments+=@('--location',('"'+$resolved+'"'))
 }
 return $arguments
}
function ConvertFrom-TGFWinGetVersions {
 param([string]$Text)
 $lines=@($Text -split '[\r\n]');$found=$false;$result=@();$header=$false
 foreach($line in $lines){
  $trim=$line.Trim()
  if(!$header){if($trim -match '^Version\s*$'){$header=$true};continue}
  if(!$found){if($trim -match '^-{3,}\s*$'){$found=$true};continue}
  if(!$trim){continue}
  if($trim -cnotmatch '\A[0-9][A-Za-z0-9.+_-]{0,63}\z'){throw 'Versionsliste enthält nicht auswertbare Zeilen.'}
  if($trim -notin $result){$result+=$trim}
 }
 if(!$found -or !$result.Count){throw 'Keine eindeutige Versionsliste erhalten. WinGet-Quelle und Paket prüfen.'}
 return $result
}
function Get-TGFWinGetVersions {
 param([string]$Id,[hashtable]$Catalog)
 $null=Get-TGFQueueArguments -Id $Id -Action install -Scope default -Catalog $Catalog
 if($Catalog[$Id].Source -ne 'winget'){throw 'Versionsprüfung ist nur für Community-Pakete verfügbar.'}
 $info=[Diagnostics.ProcessStartInfo]::new();$info.FileName=Get-TGFParityWinGet;$info.Arguments="show --versions --id $Id --source winget --exact";$info.UseShellExecute=$false;$info.CreateNoWindow=$true;$info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
 $process=[Diagnostics.Process]::new();$process.StartInfo=$info;$started=$false
 try{
  if(-not $process.Start()){throw 'WinGet konnte nicht gestartet werden.'};$started=$true
  $out=$process.StandardOutput.ReadToEndAsync();$err=$process.StandardError.ReadToEndAsync()
  if(-not $process.WaitForExit(30000)){throw 'Versionsprüfung hat das Zeitlimit überschritten.'}
  if($process.ExitCode -ne 0){throw "Versionsprüfung fehlgeschlagen ($($process.ExitCode)). Quelle und Paket prüfen."}
  return @(ConvertFrom-TGFWinGetVersions $out.Result)
 } finally {if($started -and -not $process.HasExited){$process.Kill();$process.WaitForExit()};$process.Dispose()}
}
function Get-TGFQueueExitStatus {
 param([int]$Code)
 switch($Code){
  0 {'Erfolgreich'}
  -1978335215 {'Die Prüfsumme des Downloads stimmt nicht mit dem WinGet-Katalog überein. Installation blockiert. Warte auf eine korrigierte Quelle.'}
  -1978335162 {'Die Quelle erfordert eine Bestätigung. Beim Microsoft Store kann dabei die zweibuchstabige Region an Microsoft übertragen werden. App einzeln starten und Bedingungen selbst prüfen.'}
  -1978335146 {'Starte TGF für diese App im normalen Benutzerkonto ohne Administratorrechte.'}
  -1978335135 {'Bereits installiert. Für eine neuere Fassung die Aktion Aktualisieren verwenden.'}
  -1978334960 {'Das Paket akzeptiert diesen Administratorkontext nicht. In einem normalen Benutzerfenster und bei Bedarf mit anderem Installationsbereich prüfen.'}
  -1978334972 {'Eine Paketabhängigkeit fehlt. WinGet-Details und benötigte Laufzeiten prüfen.'}
  -2145844746 {'Der Downloadserver meldet HTTP 502. Paketquelle später erneut prüfen.'}
  -1978335107 {'Administratorbereich benötigt. Bereich „Computer“ auswählen und die betroffene App erneut starten.'}
  -1978335137 {'Installationsort erforderlich. Betroffene App einzeln auswählen und einen Ordner festlegen.'}
  -1978335167 {'Paketbedingungen müssen in WinGet geprüft und ausdrücklich bestätigt werden.'}
  -2145844844 {'Download fehlgeschlagen (HTTP 404). Die Paketquelle verweist auf eine nicht verfügbare Datei. Später Quelle und Version prüfen; keine automatische Wiederholung.'}
  -1978335212 {'Paket in der ausgewählten Quelle nicht gefunden. Kennung und Quelle prüfen.'}
  1602 {'Installation vom Benutzer abgebrochen.'}
  1618 {'Eine andere Installation läuft bereits. Danach erneut versuchen.'}
  1603 {'Der Installer meldet einen schwerwiegenden Fehler.'}
  default {"Fehler ($Code). Details im WinGet-Fenster prüfen."}
 }
}
function Get-TGFTorPortableEvidence {
 # Evidence is deliberately limited to the documented default folder. Presence does not prove authenticity.
 $desktop=[Environment]::GetFolderPath('DesktopDirectory')
 if([string]::IsNullOrWhiteSpace($desktop)){return $null}
 $folder=Join-Path $desktop 'Tor Browser'
 $browser=Join-Path $folder 'Browser\firefox.exe'
 try{
  foreach($path in $folder,(Join-Path $folder 'Browser'),(Join-Path $folder 'Browser\TorBrowser'),$browser){
   $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
   if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){return $null}
   if($path -eq $browser -and ($item.PSIsContainer -or $item.Length -le 0)){return $null}
   if($path -ne $browser -and !$item.PSIsContainer){return $null}
  }
  $meta=$item.VersionInfo
  if($meta.ProductName -cne 'Tor Browser' -or [string]::IsNullOrWhiteSpace($meta.ProductVersion)){return $null}
  # Recent builds use a .lnk next to Browser instead of the old launcher EXE.
  # Do not resolve or run shortcuts from the user's desktop.
  return [pscustomobject]@{Path=$folder;Version=[string]$meta.ProductVersion;Evidence='Dateien im dokumentierten Standardordner vorhanden. Echtheit und Funktion nicht geprüft.'}
 }catch{return $null}
}
function Test-TGFQueueInstalled {
 param([string]$Command,[string]$Id,[string]$Source)
 if($Id -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z' -or $Source -cnotin 'winget','msstore'){throw 'Ungültige Inventaranfrage.'}
 $info=[Diagnostics.ProcessStartInfo]::new()
 $info.FileName=$Command
 $info.Arguments="list --id $Id --exact --source $Source --disable-interactivity"
 $info.UseShellExecute=$false;$info.CreateNoWindow=$true
 $info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
 $proc=[Diagnostics.Process]::new();$proc.StartInfo=$info
 try{
  if(!$proc.Start()){return $false}
  $out=$proc.StandardOutput.ReadToEndAsync();$err=$proc.StandardError.ReadToEndAsync()
  if(!$proc.WaitForExit(30000)){if(!$proc.HasExited){$proc.Kill()};return $false}
  return $proc.ExitCode -eq 0 -and $out.Result -match ('(?i)(^|\s)'+[regex]::Escape($Id)+'(\s|$)')
 }finally{$proc.Dispose()}
}
function Get-TGFQueueOrder {
 param([string[]]$Ids,[string]$Action)
 # Do not add a package implicitly. Keep unrelated items in their original order.
 if($Action -ne 'install'){return $Ids}
 $runtime='Microsoft.VCRedist.2015+.x86'
 $app=[array]::IndexOf($Ids,'Guru3D.Afterburner')
 $vc=[array]::IndexOf($Ids,$runtime)
 if($app -lt 0 -or $vc -le $app){return $Ids}
 for($i=0;$i -lt $Ids.Count;$i++){
  if($i -eq $app){$runtime}
  if($i -ne $vc){$Ids[$i]}
 }
}
function Start-TGFAppQueue {
 param([string[]]$Ids,[ValidateSet('install','upgrade','uninstall')][string]$Action,[ValidateSet('default','user','machine')][string]$Scope,[hashtable]$Sync,[switch]$Unattended,[hashtable]$Inventory,[hashtable]$Locations=@{},[hashtable]$Versions=@{})
 $catalog=Get-TGFQueueCatalog
 if(!$Ids.Count -or $Ids.Count -gt 500 -or @($Ids|Sort-Object -Unique).Count -ne $Ids.Count){throw 'Ungültige Auswahl.'}
 if($Versions.Count -and ($Ids.Count -ne 1 -or $Versions.Count -ne 1)){throw 'Eine gewählte Version gilt nur für einen einzelnen Installationsauftrag.'}
 foreach($id in $Ids){$null=Get-TGFQueueArguments $id $Action $Scope $catalog -Location $Locations[$id] -Version $Versions[$id]}
 foreach($id in $Locations.Keys){if($id -notin $Ids){throw 'Installationsort gehört nicht zur Auswahl.'}}
 foreach($id in $Versions.Keys){if($id -notin $Ids){throw 'Version gehört nicht zur Auswahl.'}}
 if($Action -eq 'uninstall'){
  if($Unattended){throw 'Unbeaufsichtigte Deinstallation wird nicht unterstützt.'}
  if(-not $Inventory){throw 'Zuerst ein eindeutiges Inventar erfassen.'}
  $null=Test-TGFAppQueueRemoval -Ids $Ids -Inventory $Inventory -Catalog $catalog -Scope $Scope
 }
 $Ids=@(Get-TGFQueueOrder -Ids $Ids -Action $Action)
 $command=Get-TGFParityWinGet
 $Sync.Total=$Ids.Count;$Sync.Current=0;$failed=0;$uncertain=0;$already=0
 foreach($id in $Ids){
  if($Sync.CancelRequested){break}
  $Sync.Name=$catalog[$id].Name
  $Sync.PackageStarted=[datetime]::UtcNow
  $arguments=Get-TGFQueueArguments $id $Action $Scope $catalog -Location $Locations[$id] -Version $Versions[$id]
  if($Unattended){$arguments+=@('--disable-interactivity','--silent');if($Action -eq 'install'){$arguments+='--no-upgrade'}}
  $code=$null;$verified=$false;$process=$null;$portable=$null
  try{
   # Only wait for WinGet. A browser or tray app launched by an installer can outlive it.
   $process=Start-Process -FilePath $command -ArgumentList $arguments -PassThru -ErrorAction Stop
   $process.WaitForExit()
   $code=$process.ExitCode
   if($Action -eq 'install' -and $code -in 0,-1978335135){
    $reason=''
    try{$verified=Test-TGFQueueInstalled $command $id $catalog[$id].Source}catch{$reason=' '+$_.Exception.Message}
    if(!$verified){
     $uncertain++
     $status="WinGet meldet Code $code. Bestand konnte nicht bestätigt werden. Vor einer Wiederholung Bestand lesen.$reason"
     if($id -eq 'TorProject.TorBrowser'){
      $portable=Get-TGFTorPortableEvidence
      if($portable){
       $status=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"WinGet returned code $code. Portable files found in $($portable.Path). Browser build $($portable.Version). No WinGet inventory match. Authenticity and operation are unverified."}
               else{"WinGet meldet Code $code. Dateien im Standardordner gefunden: $($portable.Path). Browser-Build $($portable.Version). Kein WinGet-Inventarnachweis. Echtheit und Funktion nicht geprüft."}
      }
      else{$status+=' Tor Browser kann portabel im Desktop- oder Downloads-Ordner liegen. Zielordner und ggf. Desktop-Verknüpfung manuell prüfen.'}
     }
    }elseif($code -eq -1978335135){$already++;$status='Bereits installiert · Bestand bestätigt'}
    else{$status='Installiert · Bestand bestätigt'}
   }elseif($code -eq 0){$status='Erfolgreich'}
   else{$failed++;$status=if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){"Error ($code) · $([TgfLanguage]::Text((Get-TGFQueueExitStatus $code)))"}else{"Fehler ($code) · $(Get-TGFQueueExitStatus $code)"}}
  }catch{$failed++;$status="WinGet-Aufruf fehlgeschlagen. Vor Wiederholung Bestand prüfen. $($_.Exception.Message)"}
  finally{if($process){$process.Dispose()}}
  if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){$status=[TgfLanguage]::Text($status)}
  $Sync.Current++
  $Sync.Results.Enqueue([pscustomobject]@{Id=$id;Name=$catalog[$id].Name;Action=$Action;Status=$status;ExitCode=$code;InventoryConfirmed=$verified;PortableFilesFound=[bool]$portable})
 }
 $summary="$($Sync.Current - $failed - $uncertain - $already) erfolgreich · $already vorhanden · $uncertain ungeklärt · $failed mit Fehler · $($Sync.Total - $Sync.Current) ausstehend."
 $Sync.Message=if($Sync.CancelRequested){"Gestoppt. $summary"}else{"Warteschlange beendet. $summary"}
 if(('TgfLanguage' -as [type]) -and [TgfLanguage]::English){
  $summary="$($Sync.Current - $failed - $uncertain - $already) successful · $already already installed · $uncertain unconfirmed · $failed failed · $($Sync.Total - $Sync.Current) pending."
  $Sync.Message=if($Sync.CancelRequested){"Stopped. $summary"}else{"Queue finished. $summary"}
 }
}
