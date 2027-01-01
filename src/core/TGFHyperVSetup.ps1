#Requires -Version 5.1
# Uses the Windows Features transaction and retains its ownership checks.
. (Join-Path $PSScriptRoot 'WindowsFeatures.ps1')
$script:TGFHyperVId='Microsoft-Hyper-V-All'
$script:TGFHyperVMarker=Join-Path $env:LOCALAPPDATA 'TGF5\windows-features\nic-hyperv-owner.json'
function Get-TGFHyperVPlatform {
 $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
 $pc=Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
 $cpu=@(Get-CimInstance Win32_Processor -ErrorAction Stop)
 $edition=[string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop).EditionID
 if(-not $cpu.Count -or -not $edition -or [int]$os.ProductType -ne 1 -or $os.OSArchitecture -notmatch '64'){throw 'Windows-Client, Edition oder 64-Bit-Architektur nicht eindeutig.'}
 $supported=$edition -in @('Professional','ProfessionalN','ProfessionalWorkstation','ProfessionalWorkstationN','Enterprise','EnterpriseN','EnterpriseS','EnterpriseSEval','EnterpriseEval','Education','EducationN')
 $ready=($pc.HypervisorPresent -eq $true -or @($cpu|Where-Object {$_.VirtualizationFirmwareEnabled -ne $true -or $_.SecondLevelAddressTranslationExtensions -ne $true -or $_.VMMonitorModeExtensions -ne $true}).Count -eq 0)
 $adapters=@(Get-NetAdapter -ErrorAction Stop|Where-Object {$_.HardwareInterface -eq $true}|ForEach-Object {[pscustomobject]@{Name=[string]$_.Name;Status=[string]$_.Status;Description=[string]$_.InterfaceDescription}})
 return @{Edition=$edition;Build=[string]$os.BuildNumber;Supported=$supported;HardwareReady=$ready;Adapters=$adapters}
}
function Save-TGFHyperVMarker {
 $path=$script:TGFHyperVMarker;$dir=[IO.DirectoryInfo]::new((Split-Path -Parent $path));$d=$dir
 while($d){if($d.Exists -and ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Verknüpfter Sicherungsordner.'};$d=$d.Parent}
 [void][IO.Directory]::CreateDirectory($dir.FullName)
 $bytes=[Text.Encoding]::UTF8.GetBytes((@{Version=1;Feature=$script:TGFHyperVId;Owner='NicTeamWizard'}|ConvertTo-Json -Compress))
 $f=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
}
function Test-TGFHyperVMarker {
 if(-not (Test-Path -LiteralPath $script:TGFHyperVMarker -PathType Leaf)){return $false}
 $f=Get-Item -LiteralPath $script:TGFHyperVMarker -Force -ErrorAction Stop
 if($f.Length -gt 4096 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Assistentenbeleg.'}
 $m=Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($m.Version -ne 1 -or $m.Feature -cne $script:TGFHyperVId -or $m.Owner -cne 'NicTeamWizard'){throw 'Assistentenbeleg passt nicht.'};return $true
}
function Remove-TGFHyperVMarker { [IO.File]::Delete($script:TGFHyperVMarker) }
function Get-TGFHyperVSetupPreview {
 $info=Get-TGFHyperVPlatform
 $rows=@(Get-TGFFeaturePreview -Ids @($script:TGFHyperVId))
 if($rows.Count -ne 1){throw 'Hyper-V-Status nicht eindeutig.'}
 $own=Test-TGFHyperVMarker;$open=Test-Path -LiteralPath $script:TGFFeatureJournal
 $impact=@();$stamp='';$recovery=$null
 if($own -and $open){
  $recovery=Get-TGFFeatureRecoveryPreview -OwnedSelection @($script:TGFHyperVId) -OwnerKey 'WPFFeatureInstall' -OwnerOption 'TGF-NicTeamWizard-HyperV'
  $stamp=[string]$recovery.ImpactToken
  $impact=@($recovery.Rows)
 }elseif(-not $open -and -not $own -and $info.Supported -and $info.HardwareReady -and $rows[0].Ready -and $rows[0].State -eq 'Disabled'){
  $impact=@(Get-TGFFeatureImpactSnapshot -Ids @($script:TGFHyperVId));$stamp=Get-TGFFeatureImpactToken -Rows $impact
 }
 return [pscustomobject]@{Edition=$info.Edition;Build=$info.Build;Supported=$info.Supported;HardwareReady=$info.HardwareReady;Adapters=$info.Adapters;State=$rows[0].State;CanInstall=([bool]$stamp -and -not $open -and -not $own);HasBackup=($own -and $open);Stamp=$stamp;Impact=$impact;Recovery=$recovery;Message='Hyper-V verändert keine Adapter automatisch durch diesen Assistenten. SET ist nur SwitchIndependent; Team-Erstellung erfordert eine getrennte Prüfung. Neustart erfolgt nie automatisch.'}
}
function Invoke-TGFHyperVSetup {
 [CmdletBinding()]param([ValidateSet('Apply','Undo')][string]$Action,[string]$Stamp,[switch]$Confirmed,[switch]$ApproveImplicit,[string]$ExpectedImplicit,[switch]$Serialized)
 if(-not $Confirmed){throw 'Ausdrückliche Bestätigung erforderlich.'}
 if(-not $Serialized -and -not (Get-Command Invoke-TGFSerialized -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'RegistryChanges.ps1')}
 if(-not $Serialized){return Invoke-TGFSerialized {Invoke-TGFHyperVSetup -Action $Action -Stamp $Stamp -Confirmed -ApproveImplicit:$ApproveImplicit -ExpectedImplicit $ExpectedImplicit -Serialized}}
 $preview=Get-TGFHyperVSetupPreview
 if(-not $Stamp -or $Stamp -cne $preview.Stamp){throw 'Vorschau veraltet. Erneut prüfen.'}
 if($Action -eq 'Apply'){
  if(-not $preview.CanInstall){throw 'Hyper-V ist nicht eindeutig installierbar.'}
  Save-TGFHyperVMarker
  try{$result=Invoke-TGFFeatureSelection -Ids @($script:TGFHyperVId) -Confirmed -OwnerKey 'WPFFeatureInstall' -OwnerOption 'TGF-NicTeamWizard-HyperV' -ExpectedImpact $Stamp -Serialized;if(-not (Test-Path -LiteralPath $script:TGFFeatureJournal)){Remove-TGFHyperVMarker};return $result}
  catch {if(-not (Test-Path -LiteralPath $script:TGFFeatureJournal)){Remove-TGFHyperVMarker};throw}
 }
 if(-not $preview.HasBackup){throw 'Kein eigener Assistentenbeleg.'}
 $r=Undo-TGFFeatureSelection -OwnedSelection @($script:TGFHyperVId) -OwnerKey 'WPFFeatureInstall' -OwnerOption 'TGF-NicTeamWizard-HyperV' -Confirmed -ApproveImplicit:$ApproveImplicit -ExpectedImplicit $ExpectedImplicit -ExpectedImpact $Stamp -Serialized
 if($r.Success -and -not (Test-Path -LiteralPath $script:TGFFeatureJournal)){Remove-TGFHyperVMarker}
 return $r
}
