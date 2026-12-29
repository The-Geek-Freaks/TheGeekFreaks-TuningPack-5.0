#Requires -Version 5.1
# Per-executable UserGpuPreferences uses an undocumented Windows representation.
$script:TGFAppGpuKey='HKCU:\SOFTWARE\Microsoft\DirectX\UserGpuPreferences'
$script:TGFAppGpuDir=Join-Path $env:LOCALAPPDATA 'TGF5\app-gpu-fields'
function Get-TGFAppGpuHash([string]$Text) {
 $h=[Security.Cryptography.SHA256]::Create()
 try { [BitConverter]::ToString($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text))).Replace('-','') } finally { $h.Dispose() }
}
function Get-TGFAppGpuPath([string]$Path) {
 if($Path -notmatch '^[A-Za-z]:\\[^\x00-\x1f*?"<>|]+\.exe$' -or $Path -match '(^|\\)\.{1,2}(\\|$)') {throw 'Ein vollständiger lokaler EXE-Pfad ist erforderlich.'}
 $full=[IO.Path]::GetFullPath($Path)
 if($full -ine $Path){throw 'Der EXE-Pfad muss bereits vollständig und eindeutig sein.'}
 return $full
}
function Get-TGFAppGpuFileExists([string]$Path) { Test-Path -LiteralPath $Path -PathType Leaf }
function Get-TGFAppGpuBuild {
 $v=(Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber
 $n=0;if(![int]::TryParse([string]$v,[ref]$n)){throw 'Windows-Build unbekannt.'};$n
}
function Get-TGFAppGpuParts([AllowEmptyString()][string]$Raw) {
 if($Raw.Length -gt 65536 -or $Raw -match '[\x00-\x08\x0b\x0c\x0e-\x1f]'){throw 'Grafikwert ist ungültig.'}
 $found=$null
 foreach($m in [regex]::Matches($Raw,'[^;]*;|[^;]+$')){
  $s=$m.Value.TrimEnd(';');if([string]::IsNullOrWhiteSpace($s)){continue}
  $p=[regex]::Match($s,'^\s*(?<key>[A-Za-z][A-Za-z0-9_.-]*)\s*=\s*(?<value>.*?)\s*$',[Text.RegularExpressions.RegexOptions]::Singleline)
  if(!$p.Success){throw 'Unbekanntes Grafiksegment; keine Änderung.'}
  if($p.Groups['key'].Value -ieq 'GpuPreference'){
   if($null -ne $found -or $p.Groups['value'].Value -cnotin @('0','1','2')){throw 'Mehrdeutige oder nicht unterstützte GPU-Präferenz.'}
   $v=$p.Groups['value'];$found=[pscustomobject]@{Value=$v.Value;Start=$m.Index+$v.Index;Length=$v.Length;SegmentStart=$m.Index;SegmentLength=$m.Length}
  }
 }
 return $found
}
function Set-TGFAppGpuField([AllowEmptyString()][string]$Raw,[string]$Value) {
 $p=Get-TGFAppGpuParts $Raw
 if($null -ne $p){return $Raw.Remove($p.Start,$p.Length).Insert($p.Start,$Value)}
 $separator=if($Raw -and $Raw -notmatch ';\s*$'){';'}else{''}
 return $Raw+$separator+'GpuPreference='+$Value+';'
}
function Get-TGFAppGpuBackupPath([string]$Path) { Join-Path $script:TGFAppGpuDir ((Get-TGFAppGpuHash $Path.ToUpperInvariant())+'.clixml') }
function Read-TGFAppGpuBackup([string]$Path) {
 $file=Get-TGFAppGpuBackupPath $Path
 if(!(Test-Path -LiteralPath $file -PathType Leaf)){return $null}
 $f=Get-Item -LiteralPath $file -Force -ErrorAction Stop
 if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -gt 1MB){throw 'Ungültige Sicherung.'}
 $b=Import-Clixml -LiteralPath $file -ErrorAction Stop
 if($b.Version -ne 1 -or $b.Path -ine $Path -or $b.Applied -cnotin @('1','2') -or $b.OriginalExists -isnot [bool] -or $b.OriginalRaw -isnot [string] -or $b.AppliedRaw -isnot [string] -or (!$b.OriginalExists -and $b.OriginalRaw -cne '') -or (Set-TGFAppGpuField $b.OriginalRaw $b.Applied) -cne $b.AppliedRaw){throw 'Sicherung passt nicht zur Anwendung.'}
 return $b
}
function Save-TGFAppGpuBackup($Record) {
 $dir=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($script:TGFAppGpuDir));$p=$dir
 while($p){if($p.Exists -and ($p.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Sicherungsordner ist verknüpft.'};$p=$p.Parent}
 if(!$dir.Exists){$null=New-Item -ItemType Directory -Path $dir.FullName -Force -ErrorAction Stop}
 $p=$dir;while($p){$p.Refresh();if($p.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Sicherungsordner ist verknüpft.'};$p=$p.Parent}
 $Record | Export-Clixml -LiteralPath (Get-TGFAppGpuBackupPath $Record.Path) -NoClobber -Depth 5 -ErrorAction Stop
}
function Remove-TGFAppGpuBackup([string]$Path) { Remove-Item -LiteralPath (Get-TGFAppGpuBackupPath $Path) -ErrorAction Stop }
function Test-TGFAppGpuConflict([string]$Path) {
 $game=Join-Path $env:LOCALAPPDATA ('TGF5\game-gpu-backups\gamegpu-'+(Get-TGFAppGpuHash $Path.ToUpperInvariant())+'.clixml')
 if(Test-Path -LiteralPath $game){return $true}
 if(!$script:Config.BackupPath -or !(Test-Path -LiteralPath $script:Config.BackupPath -PathType Container)){return $false}
 foreach($f in @(Get-ChildItem -LiteralPath $script:Config.BackupPath -Filter '*.clixml' -File -ErrorAction Stop)){
  if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -gt 1MB){throw 'Andere TGF-Sicherung nicht prüfbar.'}
  foreach($v in @(Import-Clixml -LiteralPath $f.FullName -ErrorAction Stop)){if($v.Path -ieq $script:TGFAppGpuKey -and $v.Name -ieq $Path){return $true}}
 }
 return $false
}
function Invoke-TGFAppGraphicsReview {
 [CmdletBinding()]param([string]$Id,[string]$Path,[ValidateSet('Hochleistung','Energiesparen')][string]$Option,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed,[string]$Stamp='')
 $result=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Stamp='';Message=''}
 try {
  if($Id -cne 'TGF-GPU-010-GPU-GRAPHICS'){throw 'Unbekannte Kennung.'}
  $Path=Get-TGFAppGpuPath $Path
  if((Get-TGFAppGpuBuild) -lt 17134){throw 'Windows 10 ab Version 1803 ist erforderlich.'}
  if($Action -ne 'Preview' -and !$Confirmed){throw 'Bestätigung erforderlich.'}
  $desired=if($Option -ceq 'Hochleistung'){'2'}elseif($Option -ceq 'Energiesparen'){'1'}else{throw 'Option erforderlich.'}
  $operation={
   $target=@{Path=$script:TGFAppGpuKey;Name=$Path};$state=Read-TGFRegistryValue $target
   if($state.Exists -isnot [bool] -or ($state.Exists -and ($state.Kind -ne 'String' -or $state.Value -isnot [string] -or $null -ne $state.WireBytes))){throw 'Nicht unterstützter Registry-Typ oder Kodierung.'}
   $raw=if($state.Exists){[string]$state.Value}else{''};$part=Get-TGFAppGpuParts $raw
   $backup=Read-TGFAppGpuBackup $Path;$result.HasBackup=[bool]$backup
   if($backup -and $backup.Applied -cne $desired){throw 'Andere Variante gesichert. Für die Rücknahme dieselbe Variante wählen.'}
   $available=Get-TGFAppGpuFileExists $Path;$conflict=Test-TGFAppGpuConflict $Path
   $identity=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
   $data=@($identity,$Id,$Path.ToUpperInvariant(),$Option,$state.Exists,$state.Kind,$raw,$available,$conflict,$backup)
   $computed=Get-TGFAppGpuHash (ConvertTo-Json -InputObject $data -Depth 8 -Compress);$result.Stamp=$computed
   if($Action -ne 'Preview' -and (!$Stamp -or $Stamp -cne $computed)){throw 'Zustand geändert. Vorschau erneut prüfen.'}
   $current=if($null -ne $part){$part.Value}else{$null}
   if($Action -eq 'Preview'){
    $result.Success=$true;$result.CanApply=(!$backup -and !$conflict -and $available -and $current -cne $desired)
    $result.Message="EXE: $Path · GPU-Präferenz: $(if($null -eq $current){'nicht gesetzt'}else{$current}) → $desired. $(if($backup){'Sicherung vorhanden.'}elseif($conflict){'Andere TGF-Sicherung belegt den Wert.'}elseif(!$available){'EXE nicht gefunden.'}else{'Windows und Treiber entscheiden über die tatsächliche GPU; laufende Programme müssen gegebenenfalls neu gestartet werden.'})"
    return
   }
   Assert-TGFWriteAccess
   if($conflict){throw 'Eine andere TGF-Sicherung belegt diesen Wert.'}
   if($Action -eq 'Apply'){
    if($backup -or !$available -or $current -ceq $desired){throw 'Änderung nicht verfügbar.'}
    $next=Set-TGFAppGpuField $raw $desired
    Save-TGFAppGpuBackup @{Version=1;Path=$Path;OriginalExists=[bool]$state.Exists;OriginalRaw=$raw;Applied=$desired;AppliedRaw=$next}
    $to=@{Path=$script:TGFAppGpuKey;Name=$Path;Exists=$true;Kind='String';Value=$next}
   }else{
    if(!$backup){throw 'Keine passende Sicherung vorhanden.'}
    $original=Get-TGFAppGpuParts $backup.OriginalRaw
    if(($null -eq $part -and $null -eq $original) -or ($null -ne $part -and $null -ne $original -and $part.Value -ceq $original.Value)){$to=$state}
    elseif($null -eq $part -or $part.Value -cne $backup.Applied){throw 'GPU-Präferenz wurde extern geändert; Sicherung bleibt erhalten.'}
    elseif($raw -ceq $backup.AppliedRaw){$to=@{Path=$script:TGFAppGpuKey;Name=$Path;Exists=[bool]$backup.OriginalExists;Kind=if($backup.OriginalExists){'String'}else{''};Value=$backup.OriginalRaw}}
    else {
     $merged=if($null -ne $original){Set-TGFAppGpuField $raw $original.Value}else{$raw.Remove($part.SegmentStart,$part.SegmentLength)}
     $to=@{Path=$script:TGFAppGpuKey;Name=$Path;Exists=$true;Kind='String';Value=$merged}
    }
   }
   if(!(Test-TGFRegistryEqual $state $to)){
    Write-TGFRegistryValue -Target $to -Expected $state;$result.Changed=$true
    $after=Read-TGFRegistryValue $target;if(!(Test-TGFRegistryEqual $after $to)){throw 'Rücklesen fehlgeschlagen; Sicherung bleibt erhalten.'}
   }
   if($Action -eq 'Undo'){Remove-TGFAppGpuBackup $Path;$result.HasBackup=$false}else{$result.HasBackup=$true}
   $result.Success=$true;$result.Message='GPU-Präferenz überprüft und zurückgelesen. Andere Felder bleiben erhalten.'
  }
  if($Action -eq 'Preview'){& $operation}else{Invoke-TGFSerialized $operation}
 }catch{$result.Success=$false;$result.Message=$_.Exception.Message}
 return $result
}
