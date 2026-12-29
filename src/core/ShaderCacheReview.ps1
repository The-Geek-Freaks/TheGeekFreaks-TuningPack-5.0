#Requires -Version 5.1
# Only D3DSCache under the current account. File moves use the existing handle-based parity helper.
. (Join-Path $PSScriptRoot 'ParitySystem.ps1')
$script:TGFShaderRoot=Join-Path $env:LOCALAPPDATA 'D3DSCache'
$script:TGFShaderParent=Join-Path $env:LOCALAPPDATA 'TGF5'
$script:TGFShaderRecord=Join-Path $script:TGFShaderParent 'shader-quarantine.json'
function Assert-TGFShaderDirectory {
 param([string]$Path)
 $d=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($Path))
 if(-not $d.Exists -or $d.FullName.StartsWith('\\')){throw 'Lokaler Ordner nicht verfügbar.'}
 while($d){if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Ordner wird nicht unterstützt.'};$d=$d.Parent}
}
function Get-TGFShaderFiles {
 if(-not (Test-Path -LiteralPath $script:TGFShaderRoot -PathType Container)){return @()}
 Assert-TGFShaderDirectory $script:TGFShaderRoot
 $root=[IO.Path]::GetFullPath($script:TGFShaderRoot).TrimEnd('\')
 $queue=[Collections.Generic.Queue[string]]::new();$queue.Enqueue($root)
 $items=[Collections.Generic.List[object]]::new();$dirs=0
 while($queue.Count -and $items.Count -lt 50){
  $dir=$queue.Dequeue();Assert-TGFShaderDirectory $dir;$dirs++;if($dirs -gt 500){throw 'Zu viele Ordner im Cache.'}
  foreach($item in @(Get-ChildItem -LiteralPath $dir -Force -ErrorAction Stop|Sort-Object Name)){
   if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
   $rel=$item.FullName.Substring($root.Length+1)
   if($rel.Length -gt 180 -or @($rel -split '\\'|Where-Object {$_ -notmatch '^[^\\/:*?"<>|]{1,120}$' -or $_ -in '.', '..'}).Count){continue}
   if($item.PSIsContainer){if(@($rel -split '\\').Count -le 6){$queue.Enqueue($item.FullName)};continue}
   if($item.Length -gt 8MB -or $items.Count -ge 50){continue}
   try {
    $stream=[IO.File]::Open($item.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
    try {$sha=[Security.Cryptography.SHA256]::Create();try{$hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$sha.Dispose()}}finally{$stream.Dispose()}
    $again=Get-Item -LiteralPath $item.FullName -Force -ErrorAction Stop
    if($again.Length -ne $item.Length -or $again.LastWriteTimeUtc -ne $item.LastWriteTimeUtc -or ($again.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
    $items.Add([pscustomobject]@{Name=$rel;Length=[long]$item.Length;ModifiedUtc=[long]$item.LastWriteTimeUtc.ToFileTimeUtc();Hash=$hash})
   }catch{continue}
  }
 }
 return $items.ToArray()
}
function Get-TGFShaderBackup {
 if(-not (Test-Path -LiteralPath $script:TGFShaderRecord -PathType Leaf)){return $null}
 $f=Get-Item -LiteralPath $script:TGFShaderRecord -Force -ErrorAction Stop
 if($f.Length -gt 65536 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Quarantänesicherung.'}
 $record=Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($record.Version -ne 1 -or $record.Id -cne 'TGF-DX-006' -or $record.Token -cnotmatch '^[a-f0-9]{32}$' -or $record.Items -isnot [array] -or $record.Items.Count -lt 1 -or $record.Items.Count -gt 50){throw 'Ungültige Quarantänesicherung.'}
 $seen=@{};foreach($e in $record.Items){if($e.Name -isnot [string] -or $e.Name.Length -gt 180 -or @($e.Name -split '\\'|Where-Object {$_ -notmatch '^[^\\/:*?"<>|]{1,120}$' -or $_ -in '.', '..'}).Count -or $seen.ContainsKey($e.Name) -or $e.Length -lt 0 -or $e.Length -gt 8MB -or $e.Hash -cnotmatch '^[A-F0-9]{64}$' -or $e.ModifiedUtc -le 0){throw 'Ungültiger Sicherungseintrag.'};$seen[$e.Name]=$true}
 return $record
}
function Save-TGFShaderBackup {
 param($Record)
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Depth 6 -Compress))
 $f=[IO.File]::Open($script:TGFShaderRecord,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
}
function Remove-TGFShaderBackup { [IO.File]::Delete($script:TGFShaderRecord) }
function Get-TGFShaderStamp {
 param([array]$Items,$Backup)
 $data=@{Items=$Items;Backup=$Backup}|ConvertTo-Json -Depth 6 -Compress
 $sha=[Security.Cryptography.SHA256]::Create();try{return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($data))).Replace('-','')}finally{$sha.Dispose()}
}
function Get-TGFShaderState {
 $backup=Get-TGFShaderBackup
 $items=@(if(-not $backup){Get-TGFShaderFiles})
 return @{Items=$items;Backup=$backup;Stamp=(Get-TGFShaderStamp $items $backup)}
}
function Test-TGFShaderOriginal {
 param([string]$Path,$Entry)
 Assert-TGFShaderDirectory (Split-Path -Parent $Path)
 $f=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -ne $Entry.Length -or $f.LastWriteTimeUtc.ToFileTimeUtc() -ne $Entry.ModifiedUtc){return $false}
 $stream=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
 try{$sha=[Security.Cryptography.SHA256]::Create();try{$hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$sha.Dispose()}}finally{$stream.Dispose()}
 return $hash -ceq $Entry.Hash
}
function Initialize-TGFShaderQuarantine {
 param($Record)
 Assert-TGFShaderDirectory ([IO.Path]::GetDirectoryName($script:TGFShaderParent))
 [void][IO.Directory]::CreateDirectory($script:TGFShaderParent);Assert-TGFShaderDirectory $script:TGFShaderParent
 $q=Join-Path $script:TGFShaderParent ('shader-'+$Record.Token)
 if(Test-Path -LiteralPath $q){throw 'Quarantäneziel existiert bereits.'}
 [void][IO.Directory]::CreateDirectory($q);Assert-TGFShaderDirectory $q
}
function Initialize-TGFShaderSubdirectory {
 param([string]$Base,[string]$Relative)
 Assert-TGFShaderDirectory $Base
 $dir=$Base;$parts=@($Relative -split '\\');for($i=0;$i -lt $parts.Count-1;$i++){
  Assert-TGFShaderDirectory $dir;$dir=Join-Path $dir $parts[$i]
  if(-not (Test-Path -LiteralPath $dir)){[void][IO.Directory]::CreateDirectory($dir)}
  Assert-TGFShaderDirectory $dir
 }
 return $dir
}
function Invoke-TGFShaderMoves {
 param($Record,[switch]$Undo)
 $root=[IO.Path]::GetFullPath($script:TGFShaderRoot).TrimEnd('\');$q=Join-Path $script:TGFShaderParent ('shader-'+$Record.Token)
 Assert-TGFShaderDirectory $root;Assert-TGFShaderDirectory $q
 $moved=0
 foreach($e in $Record.Items){
  $original=Join-Path $root $e.Name;$saved=Join-Path $q $e.Name
  $from=if($Undo){$saved}else{$original};$to=if($Undo){$original}else{$saved}
  if($Undo -and -not (Test-Path -LiteralPath $from -PathType Leaf)){
   if((Test-Path -LiteralPath $to -PathType Leaf) -and (Test-TGFShaderOriginal $to $e)){continue};throw 'Datei fehlt oder wurde im Cache verändert. Sicherung bleibt erhalten.'
  }
  if(Test-Path -LiteralPath $to){throw 'Zieldatei existiert bereits. Sicherung bleibt erhalten.'}
  $base=if($Undo){$root}else{$q};$parent=Initialize-TGFShaderSubdirectory $base $e.Name
  Assert-TGFShaderDirectory (Split-Path -Parent $from);Assert-TGFShaderDirectory $parent
  Move-TGFParityTempFile -Source $from -Destination $to -Entry $e
  $moved++
 }
 return $moved
}
function Invoke-TGFShaderCacheReview {
 [CmdletBinding()]param([string]$Id,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed,[string]$Stamp)
 $r=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Stamp='';Message=''}
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-ShaderCache');$held=$false
 try {
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true};if(-not $held){throw 'Eine Cache-Aktion läuft bereits.'}
  if($Id -cne 'TGF-DX-006'){throw 'Unbekannte Aktion.'}
  $state=Get-TGFShaderState;$r.Stamp=$state.Stamp;$r.HasBackup=[bool]$state.Backup;$r.CanApply=(-not $r.HasBackup -and $state.Items.Count -gt 0)
  if($Action -eq 'Preview'){$r.Success=$true;$r.Message=if($r.HasBackup){'Quarantäne vorhanden. Rücknahme prüft Namenskonflikte.'}elseif($r.CanApply){"$($state.Items.Count) Dateien für Quarantäne. Maximal 50 Dateien bis 8 MiB je Datei. Windows kann Cache später neu aufbauen."}else{'Keine geeigneten Cachedateien verfügbar.'};return $r}
  if(-not $Confirmed -or -not $Stamp -or $Stamp -cne $r.Stamp){throw 'Bestätigung fehlt oder Cache hat sich geändert. Erneut prüfen.'}
  if($Action -eq 'Apply'){
   if(-not $r.CanApply){throw 'Keine geeigneten Dateien oder Sicherung bereits vorhanden.'}
   $record=@{Version=1;Id=$Id;Token=[guid]::NewGuid().ToString('N');Items=@($state.Items)}
   Initialize-TGFShaderQuarantine $record
   Save-TGFShaderBackup $record;$r.HasBackup=$true
   $r.Changed=$true;$count=Invoke-TGFShaderMoves $record
   $r.Success=$true;$r.Message="$count Dateien in Quarantäne. Windows kann Cache später neu aufbauen."
  }else{
   if(-not $state.Backup){throw 'Keine Quarantänesicherung vorhanden.'}
   $r.Changed=$true;$count=Invoke-TGFShaderMoves $state.Backup -Undo
   # Empty subdirectories are retained to avoid deleting unowned filesystem entries.
   Remove-TGFShaderBackup;$r.HasBackup=$false;$r.Success=$true;$r.Message="$count Dateien zurückgestellt. Leere Quarantäneordner bleiben bestehen."
  }
 }catch{$r.Message=$_.Exception.Message+' Falls eine Sicherung besteht, bleibt sie erhalten.'}
 finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
 return $r
}
