#Requires -Version 5.1
# DirectXUserGlobalSettings is a compound REG_SZ. Modify one recognized field only.
$script:TGFGraphicsMap=[ordered]@{
 'TGF-DX-003'=@{Field='SwapEffectUpgradeEnable';Value='1';MinBuild=22621;Label='Fensterspiel-Optimierung einschalten'}
 'TGF-GPU-012'=@{Field='SwapEffectUpgradeEnable';Value='1';MinBuild=22621;Label='Fensterspiel-Optimierung einschalten (früher falsch als Shader-Cache bezeichnet)'}
 'TGF-GAM-006'=@{Field='VRROptimizeEnable';Value='1';MinBuild=22000;Label='Windows-VRR-Option einschalten'}
 'TGF-PWR-VRR-001'=@{Field='VRROptimizeEnable';Value='1';MinBuild=22000;Label='Windows-VRR-Option einschalten'}
 'TGF-GPU-005-GPU-EXTENDED'=@{Field='VRROptimizeEnable';Value='0';MinBuild=22000;Label='Windows-VRR-Option ausschalten'}
}
$script:TGFGraphicsTarget=@{Path='HKCU:\SOFTWARE\Microsoft\DirectX\UserGpuPreferences';Name='DirectXUserGlobalSettings'}
$script:TGFGraphicsBackup=Join-Path $env:LOCALAPPDATA 'TGF5\graphics-fields'
function Get-TGFGraphicsBuild {
 $value=(Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name CurrentBuildNumber -ErrorAction Stop).CurrentBuildNumber
 $n=0;if(-not [int]::TryParse([string]$value,[ref]$n)){throw 'Windows-Build unbekannt.'}
 return $n
}
function ConvertFrom-TGFGraphicsValue {
 param([AllowEmptyString()][string]$Raw)
 if($Raw.Length -gt 65536 -or $Raw -match '[\x00-\x08\x0b\x0c\x0e-\x1f]'){throw 'Grafikeinstellung ist zu groß oder enthält Steuerzeichen.'}
 $fields=@{};$segments=[Collections.Generic.List[object]]::new()
 foreach($m in [regex]::Matches($Raw,'[^;]*;|[^;]+$')){
  $token=$m.Value;$valuePart=if($token.EndsWith(';')){$token.Substring(0,$token.Length-1)}else{$token}
  if([string]::IsNullOrWhiteSpace($valuePart)){continue}
  $part=[regex]::Match($valuePart,'^\s*(?<key>[A-Za-z][A-Za-z0-9_.-]*)\s*=\s*(?<value>.*?)\s*$',[Text.RegularExpressions.RegexOptions]::Singleline)
  if(-not $part.Success){throw 'Nicht unterstütztes Segment in der Grafikeinstellung. Windows-Einstellungen verwenden.'}
  $key=$part.Groups['key'].Value
  if($key -iin @('SwapEffectUpgradeEnable','VRROptimizeEnable')){
   if($fields.ContainsKey($key)){throw 'Mehrdeutige doppelte Grafikeinstellung.'}
   $v=$part.Groups['value']
   if($v.Value -cnotin @('0','1')){throw 'Nicht unterstützter Wert einer Grafikeinstellung.'}
   $fields[$key]=[pscustomobject]@{Value=$v.Value;Start=$m.Index+$v.Index;Length=$v.Length;SegmentStart=$m.Index;SegmentLength=$m.Length}
  }
 }
 return @{Fields=$fields}
}
function Set-TGFGraphicsField {
 param([AllowEmptyString()][string]$Raw,[string]$Field,[string]$Value)
 if($Field -notin @('SwapEffectUpgradeEnable','VRROptimizeEnable') -or $Value -cnotin @('0','1')){throw 'Unbekanntes Grafikfeld.'}
 $parsed=ConvertFrom-TGFGraphicsValue $Raw
 if($parsed.Fields.ContainsKey($Field)){
  $old=$parsed.Fields[$Field]
  return $Raw.Remove($old.Start,$old.Length).Insert($old.Start,$Value)
 }
 $separator=if($Raw -and $Raw -notmatch ';\s*$'){';'}else{''}
 return ($Raw+$separator+$Field+'='+$Value+';')
}
function Remove-TGFGraphicsField {
 param([AllowEmptyString()][string]$Raw,[string]$Field)
 $parsed=ConvertFrom-TGFGraphicsValue $Raw
 if(-not $parsed.Fields.ContainsKey($Field)){return $Raw}
 $target=$parsed.Fields[$Field]
 return $Raw.Remove($target.SegmentStart,$target.SegmentLength)
}
function Get-TGFGraphicsBackupPath {
 param([string]$Field)
 if($Field -notin @('SwapEffectUpgradeEnable','VRROptimizeEnable')){throw 'Unbekanntes Grafikfeld.'}
 Join-Path $script:TGFGraphicsBackup ($Field+'.clixml')
}
function Read-TGFGraphicsBackup {
 param([string]$Field)
 $path=Get-TGFGraphicsBackupPath $Field
 if(-not (Test-Path -LiteralPath $path -PathType Leaf)){return $null}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($f.PSIsContainer -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -gt 1MB){throw 'Grafiksicherung ist ungültig.'}
 $record=Import-Clixml -LiteralPath $path -ErrorAction Stop
 if($record.Version -ne 1 -or $record.Field -cne $Field -or $record.OwnerId -notin $script:TGFGraphicsMap.Keys -or
    $script:TGFGraphicsMap[$record.OwnerId].Field -cne $Field -or $record.Applied -cnotin @('0','1') -or $script:TGFGraphicsMap[$record.OwnerId].Value -cne $record.Applied -or
    $record.OriginalExists -isnot [bool] -or $record.OriginalRaw -isnot [string] -or $record.AppliedRaw -isnot [string] -or
    $record.OriginalRaw.Length -gt 65536 -or $record.AppliedRaw.Length -gt 65536){throw 'Grafiksicherung ist unvollständig.'}
 if(-not $record.OriginalExists -and $record.OriginalRaw -ne ''){throw 'Grafiksicherung widerspricht sich.'}
 if((Set-TGFGraphicsField -Raw $record.OriginalRaw -Field $Field -Value $record.Applied) -cne $record.AppliedRaw){throw 'Grafiksicherung passt nicht zur Änderung.'}
 return $record
}
function Get-TGFGraphicsStamp {
 param([string]$Id,$State,$Backup)
 $value=[ordered]@{Id=$Id;Exists=[bool]$State.Exists;Kind=[string]$State.Kind;Value=[string]$State.Value;Backup=if($Backup){[ordered]@{Owner=$Backup.OwnerId;Field=$Backup.Field;Applied=$Backup.Applied;OriginalExists=$Backup.OriginalExists;OriginalRaw=$Backup.OriginalRaw;AppliedRaw=$Backup.AppliedRaw}}else{$null}}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($value|ConvertTo-Json -Depth 6 -Compress))
 $sha=[Security.Cryptography.SHA256]::Create()
 try{return [Convert]::ToBase64String($sha.ComputeHash($bytes))}finally{$sha.Dispose()}
}
function Get-TGFGraphicsState {
 $state=Read-TGFRegistryValue $script:TGFGraphicsTarget
 if($state.Exists -isnot [bool]){throw 'Grafikstatus unbekannt.'}
 if($state.Exists -and ($state.Kind -ne 'String' -or $state.Value -isnot [string] -or $null -ne $state.WireBytes)){throw 'Grafikeinstellung hat einen nicht unterstützten Typ oder eine ungewöhnliche Kodierung.'}
 if(-not $state.Exists){$state.Value='';$state.Kind=''}
 $null=ConvertFrom-TGFGraphicsValue $state.Value
 return $state
}
function Save-TGFGraphicsBackup {
 param($Record)
 $dir=$script:TGFGraphicsBackup
 $probe=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($dir))
 while($probe){if($probe.Exists -and ($probe.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Sicherungsordner ist verknüpft.'};$probe=$probe.Parent}
 if(-not (Test-Path -LiteralPath $dir -PathType Container)){$null=New-Item -Path $dir -ItemType Directory -Force -ErrorAction Stop}
 $probe=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($dir))
 while($probe){if($probe.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Sicherungsordner ist verknüpft.'};$probe=$probe.Parent}
 $path=Get-TGFGraphicsBackupPath $Record.Field
 $Record | Export-Clixml -LiteralPath $path -Depth 5 -NoClobber -ErrorAction Stop
}
function Remove-TGFGraphicsBackup {
 param([string]$Field)
 Remove-Item -LiteralPath (Get-TGFGraphicsBackupPath $Field) -ErrorAction Stop
}
function Get-TGFGraphicsConflict {
 # General TGF snapshot ownership also covers the entire compound registry value.
 if(-not $script:Config.BackupPath -or -not (Test-Path -LiteralPath $script:Config.BackupPath -PathType Container)){return $false}
 foreach($file in @(Get-ChildItem -LiteralPath $script:Config.BackupPath -Filter '*.clixml' -File -ErrorAction Stop)){
  if(($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 1MB){throw 'Andere TGF-Sicherung kann nicht sicher geprüft werden.'}
  foreach($target in @(Import-Clixml -LiteralPath $file.FullName -ErrorAction Stop)){
   if($target.Path -ieq $script:TGFGraphicsTarget.Path -and $target.Name -ieq $script:TGFGraphicsTarget.Name){return $true}
  }
 }
 return $false
}
function Invoke-TGFGraphicsPreference {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Id,[Parameter(Mandatory)][ValidateSet('Preview','Apply','Undo')][string]$Action,[switch]$Confirmed,[string]$Stamp='')
 $result=[pscustomobject]@{Success=$false;Changed=$false;Message='';CanApply=$false;HasBackup=$false;Stamp=''}
 try{
  if(-not $script:TGFGraphicsMap.Contains($Id)){throw 'Unbekannte Grafikoption.'}
  $spec=$script:TGFGraphicsMap[$Id]
  if((Get-TGFGraphicsBuild) -lt $spec.MinBuild){throw "Diese Option ist für Windows 11 ab Build $($spec.MinBuild) vorgesehen."}
  if($Action -ne 'Preview' -and -not $Confirmed){throw 'Bestätigung erforderlich.'}
  $operation={
   $state=Get-TGFGraphicsState
   $backup=Read-TGFGraphicsBackup $spec.Field
   $result.HasBackup=[bool]$backup
   $computedStamp=Get-TGFGraphicsStamp -Id $Id -State $state -Backup $backup
   $result.Stamp=$computedStamp
   if($Action -ne 'Preview' -and (!$Stamp -or $Stamp -cne $computedStamp)){throw 'Grafikstatus hat sich seit der Vorschau geändert. Erneut prüfen.'}
   $parsed=ConvertFrom-TGFGraphicsValue $state.Value
   $current=if($parsed.Fields.ContainsKey($spec.Field)){$parsed.Fields[$spec.Field].Value}else{$null}
   if($backup -and $backup.Applied -cne $spec.Value){throw 'Dieses Feld hat eine Sicherung für die entgegengesetzte Einstellung. Zuerst diese rückgängig machen.'}
   if($Action -eq 'Preview'){
    $result.CanApply=(-not $backup -and $current -cne $spec.Value -and -not (Get-TGFGraphicsConflict))
    $result.Success=$true
    $result.Message="$($spec.Label). Aktuell: $(if($null -eq $current){'nicht gesetzt'}else{$current}). $(if($backup){'Sicherung vorhanden.'}elseif(-not $result.CanApply -and $current -cne $spec.Value){'Eine andere TGF-Sicherung belegt den Gesamtwert.'}else{'Windows- und Treiberverhalten kann abweichen; kein Leistungsgewinn zugesichert.'})"
    return
   }
   Assert-TGFWriteAccess
   if($Action -eq 'Apply'){
    if($backup){throw 'Für dieses Feld besteht bereits eine Sicherung.'}
    if(Get-TGFGraphicsConflict){throw 'Eine andere TGF-Sicherung belegt den Gesamtwert.'}
    if($current -ceq $spec.Value){$result.Success=$true;$result.Message='Wert ist bereits gesetzt.';return}
    $next=Set-TGFGraphicsField -Raw $state.Value -Field $spec.Field -Value $spec.Value
    $record=@{Version=1;OwnerId=$Id;Field=$spec.Field;Applied=$spec.Value;OriginalExists=[bool]$state.Exists;OriginalRaw=[string]$state.Value;AppliedRaw=$next}
    Save-TGFGraphicsBackup $record
    $target=@{Path=$script:TGFGraphicsTarget.Path;Name=$script:TGFGraphicsTarget.Name;Exists=$true;Kind='String';Value=$next}
    Write-TGFRegistryValue -Target $target -Expected $state
    $after=Get-TGFGraphicsState
    if(-not (Test-TGFRegistryEqual $after $target)){throw 'Änderung nicht zurückgelesen. Sicherung bleibt erhalten.'}
    $result.Success=$true;$result.Changed=$true;$result.HasBackup=$true;$result.CanApply=$false;$result.Message='Grafikfeld geändert und zurückgelesen. Sicherung liegt vor.'
   }else{
    if(-not $backup){throw 'Für dieses Feld liegt keine Sicherung vor.'}
    if(Get-TGFGraphicsConflict){throw 'Eine andere TGF-Sicherung belegt den Gesamtwert. Zuerst diesen Konflikt lösen.'}
    $original=ConvertFrom-TGFGraphicsValue $backup.OriginalRaw
    $hadOriginal=$original.Fields.ContainsKey($spec.Field)
    $originalValue=if($hadOriginal){$original.Fields[$spec.Field].Value}else{$null}
    if($null -eq $current -and -not $hadOriginal){$nextState=$state}
    elseif($hadOriginal -and $current -ceq $originalValue){$nextState=$state}
    elseif($current -cne $backup.Applied){throw 'Dieses Grafikfeld wurde anderweitig geändert. Sicherung bleibt erhalten.'}
    elseif($state.Value -ceq $backup.AppliedRaw){
     $nextState=@{Path=$script:TGFGraphicsTarget.Path;Name=$script:TGFGraphicsTarget.Name;Exists=[bool]$backup.OriginalExists;Kind=if($backup.OriginalExists){'String'}else{''};Value=$backup.OriginalRaw}
    }else{
     $merged=if($hadOriginal){Set-TGFGraphicsField -Raw $state.Value -Field $spec.Field -Value $originalValue}else{Remove-TGFGraphicsField -Raw $state.Value -Field $spec.Field}
     $nextState=@{Path=$script:TGFGraphicsTarget.Path;Name=$script:TGFGraphicsTarget.Name;Exists=$true;Kind='String';Value=$merged}
    }
    if(-not (Test-TGFRegistryEqual $state $nextState)){
     Write-TGFRegistryValue -Target $nextState -Expected $state
     $check=Read-TGFRegistryValue $script:TGFGraphicsTarget
     if(-not (Test-TGFRegistryEqual $check $nextState)){throw 'Rücknahme nicht bestätigt. Sicherung bleibt erhalten.'}
     $result.Changed=$true
    }
    Remove-TGFGraphicsBackup $spec.Field
    $result.Success=$true;$result.HasBackup=$false;$result.Message='Ursprüngliches Feld wiederhergestellt. Andere Felder blieben erhalten.'
   }
  }
  if($Action -eq 'Preview'){& $operation}else{Invoke-TGFSerialized $operation}
 }catch{$result.Success=$false;$result.Message=$_.Exception.Message}
 return $result
}