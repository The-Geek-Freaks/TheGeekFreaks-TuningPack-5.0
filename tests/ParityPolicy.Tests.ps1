#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ParityPolicy.ps1')
$script:launch=0
$script:rule=$false
function Get-BitLockerVolume {param($MountPoint,$ErrorAction) [pscustomobject]@{MountPoint=$MountPoint;VolumeStatus='FullyDecrypted';EncryptionPercentage=0;ProtectionStatus='Off'}}
function Start-Process {param($FilePath,$ArgumentList,$ErrorAction) if($ArgumentList -ne '/name Microsoft.BitLockerDriveEncryption'){throw 'Wrong panel'};$script:launch++}
function Assert-TGFWriteAccess {}
function Test-TGFAdobeRule {param($Target) $script:rule}
function Get-Item {param($LiteralPath,$ErrorAction) [pscustomobject]@{FullName=$LiteralPath;Attributes=[IO.FileAttributes]::Normal}}
function Get-AuthenticodeSignature {param($LiteralPath) [pscustomobject]@{Status='Valid';SignerCertificate=@{Subject='CN=Acrobat, O=Adobe Inc., C=US'}}}
function New-NetFirewallRule {param($PolicyStore,$Name,$DisplayName,$Group,$Direction,$Action,$Profile,$Enabled,$Program)
 if($Direction -ne 'Outbound' -or $Action -ne 'Block' -or $Program -notlike '*Acrobat.exe' -or $Name -ne 'TGF5-Acrobat64-Out'){throw 'Wrong firewall target'}
 $script:rule=$true
}
function Remove-NetFirewallRule {param($PolicyStore,$Name,[switch]$Confirm) if($Name -ne 'TGF5-Acrobat64-Out'){throw 'Unknown rule'};$script:rule=$false}
foreach($entry in Get-TGFParityPolicy){
 $o=if($entry.Options.Count){$entry.Options[0]}else{''}
 if((Invoke-TGFParityPolicy -Key $entry.Key -Option $o -Action Apply).Success){throw 'Unconfirmed mutation'}
}
$r=Invoke-TGFParityPolicy WPFTweaksDisableBitLocker Preview
if(!$r.Success -or $r.Message -notlike '*FullyDecrypted*' -or $script:launch){throw 'Volume preview'}
$r=Invoke-TGFParityPolicy WPFTweaksDisableBitLocker Apply -Confirmed
if(!$r.Success -or $r.Changed -or $script:launch -ne 1){throw 'Volume management'}
$k='WPFTweaksBlockAdobeNet'
if((Invoke-TGFParityPolicy $k Apply 'unexpected' -Confirmed).Success -or $script:rule){throw 'Unexpected application accepted'}
$r=Invoke-TGFParityPolicy $k Apply 'Acrobat 64-Bit' -Confirmed
if(!$r.Success -or !$script:rule){throw "Missing firewall action $($r.Message)"}
$r=Invoke-TGFParityPolicy $k Undo 'Acrobat 64-Bit' -Confirmed
if(!$r.Success -or $script:rule){throw 'Rule undo'}
'PASS selected application rule, BitLocker status, consent, postconditions and unknown application'
