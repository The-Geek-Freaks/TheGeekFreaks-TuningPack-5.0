#Requires -Version 5.1
# Alternative to the undocumented legacy driver value: the Windows power setting.
function Get-TGFCoolingSpec([string]$Option) {
 switch -CaseSensitive ($Option) {
  'Netzbetrieb · Aktiv'  {$mode='AC';$wanted=1}
  'Netzbetrieb · Passiv' {$mode='AC';$wanted=0}
  'Akkubetrieb · Aktiv'  {$mode='DC';$wanted=1}
  'Akkubetrieb · Passiv' {$mode='DC';$wanted=0}
  default {throw 'Unbekannte Kühlungsoption.'}
 }
 [pscustomobject]@{Mode=$mode;Wanted=[uint32]$wanted;BackupId="TGF-REVIEW-COOLING-$mode";Plan=@{Version=1;Targets=@([pscustomobject]@{Mode=$mode;Group='54533251-82be-4824-96c1-47b60b740d00';Guid='94d3a615-a899-4ac5-ae2b-e4d8f634367f';Wanted=[uint32]$wanted})}}
}
function Get-TGFCoolingBackup($Spec) {
 $path=Join-Path $script:TGFPowerTargetFolder ($Spec.BackupId+'.json')
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){return $null}
 $b=Read-TGFPowerTargetSnapshot $path
 if($b.Version -ne 1 -or $b.Id -cne $Spec.BackupId -or @($b.Targets).Count -ne 1){throw 'Kühlungssicherung ist ungültig.'}
 $t=$b.Targets[0]
 if($t.Mode -cne $Spec.Mode -or $t.Group -ine $Spec.Plan.Targets[0].Group -or $t.Guid -ine $Spec.Plan.Targets[0].Guid -or $null -eq $t.Value -or [string]$t.Value -notin '0','1' -or [string]$t.Wanted -notin '0','1'){throw 'Kühlungssicherung enthält unerwartete Werte.'}
 return $b
}
function Get-TGFCoolingStamp($Option,$State,$Backup) {
 $identity=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 $json=ConvertTo-Json -InputObject @($identity,$Option,$State,$Backup) -Depth 9 -Compress
 $sha=[Security.Cryptography.SHA256]::Create()
 try{[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($json))).Replace('-','')}finally{$sha.Dispose()}
}
function Invoke-TGFCoolingReview {
 [CmdletBinding()]param([string]$Id,[string]$Option,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed,[string]$Stamp='')
 $result=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Stamp='';Message=''}
 try{
  if($Id -cne 'TGF-PWE-014'){throw 'Unbekannte Kennung.'}
  if($Action -ne 'Preview' -and !$Confirmed){throw 'Bestätigung erforderlich.'}
  if(!(Get-Command Get-TGFPowerTargetState -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'PowerTargets.ps1')}
  $spec=Get-TGFCoolingSpec $Option
  $operation={
   $state=Get-TGFPowerTargetState $spec.Plan
   if(@($state.Targets).Count -ne 1 -or [string]$state.Targets[0].Value -notin '0','1'){throw 'Kühlungsrichtlinie ist auf diesem Gerät nicht lesbar oder nicht unterstützt.'}
   $backup=Get-TGFCoolingBackup $spec;$result.HasBackup=[bool]$backup
   if($backup -and [string]$backup.Targets[0].Wanted -cne [string]$spec.Wanted){throw 'Andere Variante gesichert. Für die Rücknahme dieselbe Variante wählen.'}
   if($backup -and $backup.Scheme -cne $state.Scheme){throw 'Die Sicherung gehört zu einem anderen Energieplan. Diesen zuerst aktivieren.'}
   $current=[uint32]$state.Targets[0].Value
   $computed=Get-TGFCoolingStamp $Option $state $backup;$result.Stamp=$computed
   if($Action -ne 'Preview' -and (!$Stamp -or $Stamp -cne $computed)){throw 'Energiezustand geändert. Vorschau erneut prüfen.'}
   if($Action -eq 'Preview'){
    $result.Success=$true;$result.CanApply=(!$backup -and $current -ne $spec.Wanted)
    $label=if($current -eq 1){'Aktiv'}else{'Passiv'}
    $result.Message="Windows-Alternative im aktiven Energieplan $($state.Scheme): $($spec.Mode) aktuell $label. Aktiv bevorzugt Lüftung, Passiv zuerst reduzierte Leistung. Geräte und Firmware können die Vorgabe anders umsetzen; keine Lüfterkurve. $(if($backup){'Sicherung vorhanden.'}else{'Die Einstellung gilt für alle Nutzer dieses Plans.'})"
    return
   }
   Assert-TGFWriteAccess
   if($Action -eq 'Apply' -and !$result.CanApply -and ($backup -or $current -eq $spec.Wanted)){throw 'Änderung nicht verfügbar.'}
   if($Action -eq 'Undo' -and !$backup){throw 'Keine Kühlungssicherung vorhanden.'}
   $result.Changed=$true
   $null=Invoke-TGFPowerTargetChange -Id $spec.BackupId -Plan $spec.Plan -Undo:($Action -eq 'Undo')
   $result.Success=$true;$result.HasBackup=($Action -eq 'Apply');$result.Message='Energieplanwert geändert und zurückgelesen. Thermischer Geräteschutz bleibt bestehen.'
  }
  if($Action -eq 'Preview'){& $operation}else{Invoke-TGFSerialized $operation}
 }catch{$result.Success=$false;$result.Message=$_.Exception.Message}
 return $result
}
