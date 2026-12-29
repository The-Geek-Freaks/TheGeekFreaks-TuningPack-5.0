#Requires -Version 5.1
function Get-TGFParityPolicy {
 [pscustomobject]@{Key='WPFTweaksDisableWarningForUnsignedRdp';Title='RDP-Warndialog auswählen';Description='Ändert die Dialogversion oder setzt eine früher gespeicherte Erstbestätigung zurück. RDP-Dateien können lokale Ressourcen freigeben. TGF bestätigt keine Verbindung für dich.';CanUndo=$true;Risk='Hoch';Options=@('Aktuelle Warnung','Klassischer Dialog','Erstwarnung wieder anzeigen')}
 [pscustomobject]@{Key='WPFTweaksDisableBitLocker';Title='BitLocker am Systemlaufwerk prüfen';Description='Liest Verschlüsselung, Schutzstatus und Typen der Schlüsselschutzvorrichtungen. Zeigt keine Schlüssel an und ändert die Verschlüsselung nicht.';CanUndo=$false;Risk='Niedrig';Options=@()}
 [pscustomobject]@{Key='WPFTweaksBlockAdobeNet';Title='Adobe-Netzzugriff';Description='Sperrt ausgehende Verbindungen einer signierten Acrobat- oder Reader-Datei per Firewall. Alternativ sperrt der Statistikfilter 595 geprüfte Adressen aus der Referenzliste in der hosts-Datei. Online-Dienste können ausfallen.';CanUndo=$true;Risk='Hoch';Options=@('Acrobat 64-Bit','Acrobat 32-Bit','Reader 32-Bit','Adobe-Statistik per hosts')}
}
function Get-TGFAdobeTarget {
 param([string]$Option)
 $root=[Environment]::GetFolderPath('ProgramFilesX86')
 switch -Exact ($Option){
  'Acrobat 64-Bit' {$root=[Environment]::GetFolderPath('ProgramFiles');$path='Adobe\Acrobat DC\Acrobat\Acrobat.exe';$suffix='Acrobat64'}
  'Acrobat 32-Bit' {$path='Adobe\Acrobat DC\Acrobat\Acrobat.exe';$suffix='Acrobat32'}
  'Reader 32-Bit' {$path='Adobe\Acrobat Reader DC\Reader\AcroRd32.exe';$suffix='Reader32'}
  default {throw 'Bitte ein bekanntes Programm auswählen.'}
 }
 [pscustomobject]@{Path=Join-Path $root $path;Name="TGF5-$suffix-Out";Group='TGF 5.0 Adobe'}
}
function Test-TGFAdobeRule {
 param($Target)
 $rules=@(Get-NetFirewallRule -PolicyStore PersistentStore -ErrorAction Stop | Where-Object Name -ceq $Target.Name)
 if(!$rules.Count){return $false}
 if($rules.Count -ne 1 -or $rules[0].Group -cne $Target.Group -or $rules[0].Direction -ne 'Outbound' -or
    $rules[0].Enabled -ne 'True' -or $rules[0].Action -ne 'Block'){throw 'Namenskonflikt oder nachträglich veränderte Regel.'}
 $apps=@($rules[0]|Get-NetFirewallApplicationFilter -ErrorAction Stop)
 if($apps.Count -ne 1 -or [Environment]::ExpandEnvironmentVariables([string]$apps[0].Program) -ine $Target.Path){throw 'Programmpfad der Regel wurde geändert.'}
 return $true
}
function Invoke-TGFParityPolicy {
 [CmdletBinding()]param([string]$Key,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Option='',[switch]$Confirmed,[string]$PreviewToken='')
 $ErrorActionPreference='Stop'
 $changed=$false
 try{
  $def=Get-TGFParityPolicy |Where-Object Key -ceq $Key
  if(!$def -or ($def.Options.Count -and $Option -cnotin $def.Options) -or (!$def.Options.Count -and $Option)){throw 'Ungültige Richtlinienauswahl.'}
  if($Action -ne 'Preview'){
   if(!$Confirmed){throw 'Bestätigung erforderlich.'}
   Assert-TGFWriteAccess
  }
  switch($Key){
   'WPFTweaksDisableBitLocker' {
    if($Action -eq 'Undo'){throw 'Keine TGF-Änderung vorhanden.'}
    $drive=[IO.Path]::GetPathRoot([Environment]::SystemDirectory).TrimEnd('\')
    $volume=Get-BitLockerVolume -MountPoint $drive -ErrorAction Stop
    if(!$volume -or $null -eq $volume.VolumeStatus){throw 'Status des Systemlaufwerks nicht verfügbar.'}
    $types=@($volume.KeyProtector|ForEach-Object {$_.KeyProtectorType}|Where-Object {$_}|Sort-Object -Unique)
    $message="$drive · $($volume.VolumeStatus) · $($volume.EncryptionPercentage) % verschlüsselt · Schutzstatus $($volume.ProtectionStatus)"
    if($types.Count){$message+=" · Schutztypen: $($types -join ', ')"}
    $message+=' · Die Ausführung öffnet die Windows-Verwaltung.'
    if($Action -eq 'Apply'){
     Start-Process -FilePath (Join-Path ([Environment]::SystemDirectory) 'control.exe') -ArgumentList '/name Microsoft.BitLockerDriveEncryption' -ErrorAction Stop
     $message+=' · Windows-Verwaltung angefordert.'
    }
   }
   'WPFTweaksBlockAdobeNet' {
    if($Option -ceq 'Adobe-Statistik per hosts'){
     . (Join-Path $PSScriptRoot 'ParityHosts.ps1')
     return Invoke-TGFAnalyticsFilter -Action $Action -Confirmed:$Confirmed -PreviewToken $PreviewToken
    }
    $target=Get-TGFAdobeTarget $Option
    $exists=Test-TGFAdobeRule $target
    if(!$exists -and $Action -ne 'Undo'){
     if(!(Test-Path -LiteralPath $target.Path -PathType Leaf)){
      if($Action -eq 'Preview'){return [pscustomobject]@{Success=$true;Changed=$false;CanApply=$false;Message=("Das ausgewählte Programm wurde unter $($target.Path) nicht gefunden. Prüfe Installation und gewählte Variante; es wird kein anderes Programm ersatzweise gesperrt.")}}
      throw 'Das ausgewählte Programm ist nicht vorhanden. Keine Regel erstellt.'
     }
     $file=Get-Item -LiteralPath $target.Path -ErrorAction Stop
     $sig=Get-AuthenticodeSignature -LiteralPath $file.FullName
     if($file.Attributes -band [IO.FileAttributes]::ReparsePoint -or $sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(?i)(^|, )O=Adobe (Inc\.|Systems Incorporated)(,|$)'){throw 'Adobe-Signatur konnte nicht bestätigt werden.'}
    }
    $message="$($target.Path) · Ausgehende TGF-Sperre vorhanden: $exists"
    if($Action -eq 'Apply' -and !$exists){
     $null=New-NetFirewallRule -PolicyStore PersistentStore -Name $target.Name -DisplayName $target.Name -Group $target.Group -Direction Outbound -Action Block -Profile Any -Enabled True -Program $target.Path
     $changed=$true
     if(!(Test-TGFAdobeRule $target)){throw 'Regel wurde nicht zurückgelesen.'}
     $message='Ausgehende Sperrregel gespeichert und geprüft. Zentrale Vorgaben können Vorrang haben.'
    }elseif($Action -eq 'Undo'){
     if(!$exists){throw 'Keine passende TGF-Regel vorhanden.'}
     Remove-NetFirewallRule -PolicyStore PersistentStore -Name $target.Name -Confirm:$false
     $changed=$true
     if(Test-TGFAdobeRule $target){throw 'Regel noch vorhanden.'}
     $message='TGF-Regel entfernt und kontrolliert.'
    }
   }
   'WPFTweaksDisableWarningForUnsignedRdp' {
    $plan=@(@{Path='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services\Client';Name='RedirectionWarningDialogVersion';Exists=($Option -ceq 'Klassischer Dialog');Kind='DWord';Value=1})
    $id='TGF-PARITY-RdpWarning'
    if($Option -ceq 'Erstwarnung wieder anzeigen'){
     $plan=@(@{Path='HKCU:\SOFTWARE\Microsoft\Terminal Server Client';Name='RdpLaunchConsentAccepted';Exists=$false;Kind='DWord';Value=0})
     $id='TGF-PARITY-RdpFirstRun'
    }
    $file=Join-Path $script:Config.BackupPath "$id.clixml"
    $state=Read-TGFRegistryValue $plan[0]
    $message="Windows-Wert $($plan[0].Name) · $(if($state.Exists){$state.Value}else{'Windows-Standard'}) → $Option. Eine aktuelle Warnung bietet mehr Informationen."
    if($Action -ne 'Preview'){
     . (Join-Path $PSScriptRoot 'UpdatePolicies.ps1')
     $d=Get-TGFUpdateDeviceStatus
     if(!$d.Known -or $d.Cloud -or $d.Domain -or $d.Mdm){throw 'Verwaltetes Gerät oder unklarer Verwaltungsstatus.'}
     if($Action -eq 'Apply' -and (Test-Path -LiteralPath $file)){throw 'Vorhandene TGF-Änderung zuerst zurücknehmen.'}
     if($Action -eq 'Undo' -or !(Test-TGFRegistryEqual $state $plan[0])){
      Invoke-TGFRegistryChange -Plan $plan -Id $id -Undo:($Action -eq 'Undo')
      $changed=$true
      $message='RDP-Richtlinie geändert und zurückgelesen. Gilt für neue Verbindungen auf unterstützten Builds.'
     }
    }
   }
  }
  [pscustomobject]@{Success=$true;Changed=$changed;Message=$message}
 }catch{[pscustomobject]@{Success=$false;Changed=$changed;Message=$_.Exception.Message}}
}
