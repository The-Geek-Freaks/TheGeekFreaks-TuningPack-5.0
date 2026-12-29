#Requires -Version 5.1
# Generator only. The host never launches Windows Sandbox or changes its registry.
$script:SandboxIds=@('TGF-FPS-001','TGF-FPS-008','TGF-GAM-002','TGF-NOT-003','TGF-EXP-001-EXPLORER-SHELL')
function Get-TGFSandboxChoices { return $script:SandboxIds }
function New-TGFSandboxLab {
 param([Parameter(Mandatory)][string]$Destination,[Parameter(Mandatory)][string]$SourceRoot,[string[]]$Ids=@(),[switch]$AllEligible)
 if((-not $AllEligible -and -not $Ids.Count) -or @($Ids|Sort-Object -Unique).Count -ne $Ids.Count){throw 'Mindestens eine eindeutige Kennung auswählen.'}
 foreach($id in $Ids){if($id -cnotin $script:SandboxIds){throw 'Nicht unterstützte Kennung.'}}
 $source=Get-Item -LiteralPath $SourceRoot -ErrorAction Stop
 if(-not $source.PSIsContainer -or ($source.Attributes -band [IO.FileAttributes]::ReparsePoint) -or -not (Test-Path -LiteralPath (Join-Path $source.FullName 'src\core\TweakEngine.ps1'))){throw 'Vollständigen TGF-Programmordner auswählen.'}
 if(-not [IO.Path]::IsPathRooted($Destination)){throw 'Absoluten Zielordner wählen.'}
 $target=[IO.Path]::GetFullPath($Destination).TrimEnd('\')
 if(Test-Path -LiteralPath $target){throw 'Zielordner existiert bereits.'}
 $parent=Get-Item -LiteralPath ([IO.Path]::GetDirectoryName($target)) -ErrorAction Stop
 if(-not $parent.PSIsContainer -or ($parent.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Zielordner.'}
 if($target.StartsWith($source.FullName.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase) -or $source.FullName.StartsWith($target+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Quelle und Ziel müssen getrennt sein.'}
 [void][IO.Directory]::CreateDirectory($target)
 $reports=Join-Path $target 'Berichte';[void][IO.Directory]::CreateDirectory($reports)
 $guest=@'
# This script may execute only under the Windows Sandbox account with both mapped folders.
$ErrorActionPreference='Stop'
if($env:USERNAME -cne 'WDAGUtilityAccount' -or -not (Test-Path -LiteralPath 'C:\TGFQuelle\src\core\TweakEngine.ps1') -or -not (Test-Path -LiteralPath 'C:\TGFBerichte')) {throw 'Nur in der eingerichteten Windows Sandbox ausführbar.'}
$src='C:\TGFQuelle\src';$selected=@(__IDS__);$full=__ALL__
. (Join-Path $src 'core\TweakEngine.ps1')
. (Join-Path $src 'core\SetupPlan.ps1')
$catalog=@(Get-TGFTweakCatalog)
if($full){$selected=@(foreach($t in $catalog){$plan=@(Get-TGFRegistryPlan $t.ApplyCommand);if((Test-TGFSetupTweak -Tweak $t) -and $plan.Count -and -not @($plan|Where-Object {$_.Path -notlike 'HKCU:\*'}).Count){$t.Id}})}
$items=[Collections.Generic.List[object]]::new()
$os=Get-CimInstance Win32_OperatingSystem
$edition=(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name EditionID).EditionID
$file=Join-Path 'C:\TGFBerichte' ('TGF-Nachweis-'+[guid]::NewGuid().ToString('N')+'.json')
function Write-TGFSandboxEvidence {
 $report=@{format='tgf-vm-evidence-v1';build=[string]$os.BuildNumber;edition=[string]$edition;date=(Get-Date -Format 'yyyy-MM-dd');items=@($items.ToArray())}
 $temp=$file+'.tmp';$bytes=[Text.Encoding]::UTF8.GetBytes(($report|ConvertTo-Json -Depth 6))
 [IO.File]::WriteAllBytes($temp,$bytes)
 if([IO.File]::Exists($file)){
  $previous=$file+'.previous';[IO.File]::Replace($temp,$file,$previous)
  [IO.File]::Delete($previous)
 }else{[IO.File]::Move($temp,$file)}
}
Write-TGFSandboxEvidence
foreach($id in $selected){
 $result='failed';$stop=$false;$t=$null;$before=@()
 try {
  $found=@($catalog|Where-Object Id -CEQ $id);if($found.Count -ne 1){throw 'Nicht verfügbar'}
  $t=$found[0];$plan=@(Get-TGFRegistryPlan $t.ApplyCommand)
  if(-not (Test-TGFSetupTweak -Tweak $t) -or -not $plan.Count -or @($plan|Where-Object {$_.Path -notlike 'HKCU:\*'}).Count){throw 'Kein unterstützter HKCU-Plan'}
  if(-not $t.IsApplicable() -or (Test-TGFRegistryPlan $plan)){$result='skipped'}else{
   $before=@(foreach($p in $plan){Read-TGFRegistryValue $p})
   $apply=Invoke-TGFApply $t
   if(-not $apply.Success -or -not (Test-TGFRegistryPlan $plan)){throw 'Anwendung nicht bestätigt'}
   $undo=Invoke-TGFUndo $t
   if(-not $undo.Success -or -not (Test-TGFRegistryPlan $before)){throw 'Rücknahme nicht bestätigt'}
   $result='restored'
  }
 }catch{
  if($t -and $before.Count){try{if(-not (Test-TGFRegistryPlan $before)){$undo=Invoke-TGFUndo $t};if(-not (Test-TGFRegistryPlan $before)){$stop=$true}}catch{$stop=$true}}
 }
 if($t -and (Test-Path -LiteralPath (Join-Path $script:Config.BackupPath "$id.clixml"))){$result='failed';$stop=$true}
 $items.Add(@{id=$id;result=$result;method='registry-roundtrip'})
 Write-TGFSandboxEvidence
 if($stop){break}
}
'@
 $idsText=($Ids|ForEach-Object {"'$_'"}) -join ','
 [IO.File]::WriteAllText((Join-Path $target 'Pruefung.ps1'),$guest.Replace('__IDS__',$idsText).Replace('__ALL__',$(if($AllEligible){'$true'}else{'$false'})),[Text.UTF8Encoding]::new($true))
 $sourceXml=[Security.SecurityElement]::Escape($source.FullName);$reportXml=[Security.SecurityElement]::Escape($reports);$scriptXml=[Security.SecurityElement]::Escape($target)
 $wsb=@"
<Configuration><vGPU>Disable</vGPU><Networking>Disable</Networking><ClipboardRedirection>Disable</ClipboardRedirection><AudioInput>Disable</AudioInput><VideoInput>Disable</VideoInput><MappedFolders><MappedFolder><HostFolder>$sourceXml</HostFolder><SandboxFolder>C:\TGFQuelle</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder><MappedFolder><HostFolder>$scriptXml</HostFolder><SandboxFolder>C:\TGFSkript</SandboxFolder><ReadOnly>true</ReadOnly></MappedFolder><MappedFolder><HostFolder>$reportXml</HostFolder><SandboxFolder>C:\TGFBerichte</SandboxFolder><ReadOnly>false</ReadOnly></MappedFolder></MappedFolders><LogonCommand><Command>powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File C:\TGFSkript\Pruefung.ps1</Command></LogonCommand></Configuration>
"@
 $config=Join-Path $target 'TGF-Sandbox.wsb';[IO.File]::WriteAllText($config,$wsb,[Text.UTF8Encoding]::new($false))
 return @{Success=$true;Configuration=$config;Reports=$reports;Count=$Ids.Count}
}
