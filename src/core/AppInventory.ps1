#Requires -Version 5.1
# Accept structured Microsoft.WinGet.Client data only. No shell-text parsing.
function ConvertTo-TGFAppInventory {
 param([Parameter(Mandatory)][AllowEmptyCollection()][array]$Packages,[Parameter(Mandatory)][hashtable]$Catalog)
 if($Packages.Count -gt 10000){throw 'Inventar ist zu groß.'}
 $groups=@{}
 foreach($p in $Packages){
  if($null -eq $p -or $p.Id -isnot [string] -or $p.Id -notmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z'){continue}
  if(-not $Catalog.ContainsKey($p.Id)){continue}
  $id=$Catalog[$p.Id].Id;$source=[string]$p.Source
  $expected=[string]$Catalog[$id].Source
  if(-not $expected){$expected='winget'}
  if(-not $groups.ContainsKey($id)){$groups[$id]=[Collections.Generic.List[object]]::new()}
  $version=if($p.InstalledVersion -is [string] -and $p.InstalledVersion.Length -le 80 -and $p.InstalledVersion -match '^[A-Za-z0-9._+ -]+$' -and $p.InstalledVersion -notin @('Unknown','Unbekannt','N/A')){$p.InstalledVersion}else{$null}
  $groups[$id].Add([pscustomobject]@{Id=$id;Source=$source;ExpectedSource=$expected;Version=$version;Update=$p.IsUpdateAvailable})
 }
 $result=@{}
 foreach($id in $Catalog.Keys){
  $items=@(if($groups.ContainsKey($id)){$groups[$id]})
  $matching=@($items|Where-Object {$_.Source -ieq $_.ExpectedSource})
  if($items.Count -eq 0){$status='Nicht erkannt';$version='Unbekannt';$source=$Catalog[$id].Source;$installed=$false}
  elseif($matching.Count -ne 1 -or $items.Count -ne 1){$status='Unbekannt';$version='Unbekannt';$source=$Catalog[$id].Source;$installed=$false}
  elseif(-not $matching[0].Version){$status='Version unbekannt';$version='Unbekannt';$source=$matching[0].ExpectedSource;$installed=$true}
  else{
   $p=$matching[0];$installed=$true;$version=$p.Version;$source=$p.ExpectedSource
   $status=if($p.Update -isnot [bool]){'Update unbekannt'}elseif($p.Update){'Update verfügbar'}else{'Installiert'}
  }
  $result[$id]=[pscustomobject]@{Id=$id;Name=$Catalog[$id].Name;Source=$source;Version=$version;Status=$status;Installed=$installed}
 }
 return $result
}
function Get-TGFAppInventory {
 param([hashtable]$Catalog)
 # The caller must obtain explicit consent for source agreement behavior.
 $module=Get-Module -ListAvailable -Name Microsoft.WinGet.Client -ErrorAction SilentlyContinue|Select-Object -First 1
 if(-not $module){throw 'Microsoft.WinGet.Client ist nicht installiert. Inventar unbekannt.'}
 Import-Module $module.Path -ErrorAction Stop
 $cmd=Get-Command Get-WinGetPackage -Module Microsoft.WinGet.Client -ErrorAction Stop
 if(-not $cmd){throw 'Get-WinGetPackage nicht verfügbar.'}
 $packages=@(Get-WinGetPackage -ErrorAction Stop)
 return ConvertTo-TGFAppInventory -Packages $packages -Catalog $Catalog
}
function ConvertFrom-TGFWinGetExport {
 param([Parameter(Mandatory)][string]$Json,[ValidateSet('winget','msstore')][string]$ExpectedSource)
 if($Json.Length -gt 4MB){throw 'WinGet-Inventar ist größer als 4 MiB.'}
 $d=$Json|ConvertFrom-Json -ErrorAction Stop
 if($null -eq $d -or $d.Sources -isnot [array] -or $d.Sources.Count -gt 20){throw 'Unbekanntes WinGet-Exportformat.'}
 $sources=@($d.Sources|Where-Object {$_.SourceDetails.Name -ieq $ExpectedSource})
 if($sources.Count -gt 1){throw 'Mehrdeutige WinGet-Quelle.'}
 if(-not $sources.Count){return @{Verified=$false;Packages=@()}}
 if($sources[0].Packages -isnot [array] -or $sources[0].Packages.Count -gt 10000){throw 'Ungültige Paketliste im WinGet-Export.'}
 $items=@(foreach($p in $sources[0].Packages){
  if($p.PackageIdentifier -isnot [string] -or $p.PackageIdentifier -notmatch '\A[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}\z'){throw 'Ungültige Paket-ID im WinGet-Export.'}
  if($null -ne $p.Version -and ($p.Version -isnot [string] -or $p.Version.Length -gt 80)){throw 'Ungültige Paketversion im WinGet-Export.'}
  [pscustomobject]@{Id=$p.PackageIdentifier;Source=$ExpectedSource;InstalledVersion=$p.Version;IsUpdateAvailable=$null}
 })
 return @{Verified=$true;Packages=$items}
}
function Invoke-TGFWinGetExport {
 param([ValidateSet('winget','msstore')][string]$Source)
 $command=Get-Command winget.exe -CommandType Application -ErrorAction Stop |Select-Object -First 1
 $base=[IO.Path]::GetFullPath([IO.Path]::GetTempPath())
 $dir=Join-Path $base ('TGF-Inventory-'+[guid]::NewGuid().ToString('N'))
 $file=Join-Path $dir 'inventory.json';$owned=$false;$process=$null;$started=$false
 try{
  $null=New-Item -ItemType Directory -Path $dir -ErrorAction Stop
  $owned=$true
  $folder=Get-Item -LiteralPath $dir -ErrorAction Stop
  if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Inventarordner ist nicht zulässig.'}
  $info=[Diagnostics.ProcessStartInfo]::new()
  $info.FileName=$command.Source
  $info.Arguments='export --output "'+$file+'" --source '+$Source+' --include-versions --disable-interactivity'
  $info.UseShellExecute=$false;$info.CreateNoWindow=$true
  $process=[Diagnostics.Process]::new();$process.StartInfo=$info
  if(-not $process.Start()){throw 'WinGet konnte nicht gestartet werden.'};$started=$true
  if(-not $process.WaitForExit(20000)){
   $process.Kill();$process.WaitForExit()
   throw "WinGet-Zeitlimit für $Source überschritten."
  }
  $process.WaitForExit()
  if($process.ExitCode -ne 0){throw "WinGet-Export $Source mit Code $($process.ExitCode) fehlgeschlagen."}
  $item=Get-Item -LiteralPath $file -ErrorAction Stop
  if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 4MB){throw 'Ungültige WinGet-Ausgabedatei.'}
  return ConvertFrom-TGFWinGetExport -Json ([IO.File]::ReadAllText($item.FullName)) -ExpectedSource $Source
 }finally{
  if($process){if($started -and -not $process.HasExited){$process.Kill();$process.WaitForExit()};$process.Dispose()}
  if($owned){
   try {
    $folder=Get-Item -LiteralPath $dir -ErrorAction Stop
    if(-not $folder.PSIsContainer -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Inventarordner ist kein reguläres Verzeichnis.'}
    if(Test-Path -LiteralPath $file){$item=Get-Item -LiteralPath $file -ErrorAction Stop;if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Inventardatei ist kein reguläres Objekt.'};Remove-Item -LiteralPath $file -ErrorAction Stop}
    if(@(Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop).Count){throw 'Inventarordner enthält unerwartete Dateien.'}
    Remove-Item -LiteralPath $dir -ErrorAction Stop
   }catch{throw "TGF-SCRATCH-RETAINED: $dir · $($_.Exception.Message)"}
  }
 }
}
function Get-TGFAppInventoryFast {
 param([hashtable]$Catalog)
 $records=@();$sources=@{}
 foreach($source in 'winget','msstore'){
  try{
   $r=Invoke-TGFWinGetExport -Source $source
   $sources[$source]=[bool]$r.Verified
   if($r.Verified){$records+=@($r.Packages)}
  }catch{if($_.Exception.Message -like 'TGF-SCRATCH-RETAINED:*'){throw};$sources[$source]=$false}
 }
 if(-not $sources.winget -and -not $sources.msstore){throw 'Kein vollständiger WinGet-Export verfügbar. Status unbekannt; Quellenbedingungen oder WinGet prüfen.'}
 $items=ConvertTo-TGFAppInventory -Packages $records -Catalog $Catalog
 foreach($id in $Catalog.Keys){
  $source=if($Catalog[$id].Source){[string]$Catalog[$id].Source}else{'winget'}
  if(-not $sources[$source] -and -not $items[$id].Installed){$items[$id].Status='Unbekannt'}
 }
 return @{Items=$items;Sources=$sources;Method='WinGet export --include-versions';UpdateStatus='Nicht enthalten';Note='Die strukturierte Zuordnung ist nicht vollständig. Update-Informationen sind im Export nicht enthalten.'}
}
function Test-TGFAppQueueRemoval {
 param([string[]]$Ids,[hashtable]$Inventory,[hashtable]$Catalog,[string]$Scope='default')
 if(-not $Ids.Count -or -not $Inventory -or -not $Catalog){throw 'Zuerst ein aktuelles WinGet-Inventar erfassen und Apps auswählen.'}
 if($Scope -ne 'default'){throw 'Entfernen unterstützt nur den Standardbereich. WinGet wählt den zugehörigen Uninstaller.'}
 foreach($id in $Ids){
  if(-not $Catalog.ContainsKey($id) -or -not $Inventory.ContainsKey($id) -or -not $Inventory[$id].Installed -or
      $Inventory[$id].Source -ine $Catalog[$id].Source -or $Inventory[$id].Version -eq 'Unbekannt'){
   throw "Installationsstatus oder Quelle nicht eindeutig: $id"
  }
 }
 return $true
}