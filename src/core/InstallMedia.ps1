#Requires -Version 5.1
# Offline image servicing uses a private, newly created workspace and never the running OS.
$script:TGFMediaApps=@('Microsoft.BingNews','Microsoft.BingWeather','Microsoft.GetHelp','Microsoft.Getstarted','Microsoft.MicrosoftSolitaireCollection','Microsoft.People','Microsoft.WindowsFeedbackHub','Microsoft.YourPhone','Microsoft.ZuneMusic','Microsoft.ZuneVideo','Microsoft.OutlookForWindows','Microsoft.MicrosoftOfficeHub','Microsoft.Windows.DevHome','Microsoft.Todos','Microsoft.PowerAutomateDesktop','Microsoft.MicrosoftStickyNotes','Microsoft.WindowsSoundRecorder','Microsoft.WindowsAlarms','Microsoft.GamingApp')
function Get-TGFMediaApps { return $script:TGFMediaApps }
function Set-TGFMediaDriverEvidence {
 param([array]$Rows,[array]$Inventory)
 foreach($row in $Rows){
  $matches=@($Inventory|Where-Object {$_.OriginalFileName -and [IO.Path]::GetFileName([string]$_.OriginalFileName) -ieq $row.Name})
  if($matches.Count){$row.Status='INF-Name im Abbild gelistet'}else{$row.Status='DISM akzeptiert · nicht eindeutig zuordenbar'}
 }
}
function Test-TGFMediaBundle {
 param([string]$BundleZip,[string]$SourceRoot)
 $file=Assert-TGFMediaPlainPath $BundleZip $false
 if($file.Extension -ine '.zip' -or $file.Length -gt 100MB){throw 'TGF-Bundle muss ein ZIP bis 100 MiB sein.'}
 Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
 $sourceRootItem=Assert-TGFMediaPlainPath $SourceRoot $true
 $root=[IO.Path]::GetFullPath($sourceRootItem.FullName).TrimEnd('\')+'\'
 $required=@('TGF5.exe','src/launcher.ps1','src/core/TweakEngine.ps1','src/core/SetupPlan.ps1','src/gui/SetupPlanView.ps1','src/modules.json','src/core/TGF5.Native.dll','src/gui/Shell.xaml','src/core/Configurator.ps1','src/gui/ConfiguratorView.ps1')
 $seen=@{};$count=0
 $zip=[IO.Compression.ZipFile]::OpenRead($file.FullName)
 try{
  foreach($entry in $zip.Entries){
   if($entry.FullName -notmatch '^TGF-Tuning-Pack-5\.0\.2/(?<relative>[A-Za-z0-9._/ -]+)$'){throw 'Unbekannter Paketpfad.'}
   $relative=$Matches.relative
   if($relative -match '(^|/)([. ]+|[^/]*[. ]|)(/|$)' -or $seen.ContainsKey($relative)){throw 'Ungültiger oder doppelter Paketeintrag.'}
   $seen[$relative]=$true;$count++
   $local=[IO.Path]::GetFullPath((Join-Path $root ($relative.Replace('/','\'))))
   if($entry.Length -gt 100MB -or -not $local.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)){throw 'Ungültiges Paket.'}
   $parent=[IO.Path]::GetDirectoryName($local)
   while($parent.StartsWith($root,[StringComparison]::OrdinalIgnoreCase)){
    if([IO.File]::GetAttributes($parent) -band [IO.FileAttributes]::ReparsePoint){throw 'TGF-Quellordner enthält eine Verknüpfung.'}
    $parent=[IO.Path]::GetDirectoryName($parent)
   }
   $source=Assert-TGFMediaPlainPath $local $false
   if($entry.Length -ne $source.Length){throw "Paketgröße stimmt nicht überein: $relative"}
   $bytes=$entry.Open()
   try{$entryHash=(Get-FileHash -InputStream $bytes -Algorithm SHA256).Hash}finally{$bytes.Dispose()}
   if($entryHash -cne (Get-FileHash -LiteralPath $source.FullName -Algorithm SHA256).Hash){throw "Paketdatei weicht von dieser TGF-Version ab: $relative"}
  }
 }finally{$zip.Dispose()}
 foreach($name in $required){if(-not $seen.ContainsKey($name)){throw "TGF-Paket unvollständig: $name"}}
 foreach($folder in 'src/core','src/catalog','src/config','src/gui','src/profiles','src/i18n'){
  foreach($item in Get-ChildItem -LiteralPath (Join-Path $SourceRoot $folder) -File -ErrorAction Stop){
   if($item.Extension -notin '.ps1','.json','.xaml','.cs' -or $item.Name -in 'MainWindow.Profile.ps1','MainWindow.Hardcore.ps1','MainWindow.Handlers.ps1','MainWindow.Tools.ps1'){continue}
   if(-not $seen.ContainsKey(($folder+'/'+$item.Name))){throw "TGF-Paket unvollständig: $folder/$($item.Name)"}
  }
 }
 if($count -lt 200){throw 'TGF-Paket ist unvollständig.'}
 return @{Success=$true;Count=$count;Hash=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash}
}
function Get-TGFMediaOscdimg {
 $cmd=Get-Command oscdimg.exe -CommandType Application -ErrorAction SilentlyContinue|Select-Object -First 1
 if($cmd){return $cmd.Source}
 $path=Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe'
 if(Test-Path -LiteralPath $path -PathType Leaf){return $path}
 throw 'Windows ADK Deployment Tools mit oscdimg.exe für den ISO-Bau erforderlich. Editionen können trotzdem eingelesen werden.'
}
function Assert-TGFMediaPlainPath {
 param([string]$Path,[bool]$Directory)
 $item=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($item.PSIsContainer -ne $Directory -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige oder verknüpfte Eingabe.'}
 return $item
}
function Test-TGFMediaPlanJson {
 param([Parameter(Mandatory)][string]$Json)
 if($Json.Length -gt 1MB){throw 'Plan größer als 1 MiB.'}
 $data=ConvertFrom-Json -InputObject $Json -ErrorAction Stop
 if($data -is [array] -or $data.format -cnotin 'tgf-migration-v1','tgf-setup-v1'){throw 'Nur ein TGF-Umzugs- oder Setup-Plan kann mitgegeben werden.'}
 if($data.format -ceq 'tgf-setup-v1'){
  if(-not (Get-Command ConvertFrom-TGFSetupDocument -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'SetupPlan.ps1')}
  $null=ConvertFrom-TGFSetupDocument -Text $Json
 }
 if($data.format -ceq 'tgf-migration-v1'){
  foreach($field in 'sourcePackages','targetPackages','unknown'){
   $property=$data.PSObject.Properties[$field]
   if(-not $property -or $property.Value -isnot [array] -or @($property.Value).Count -gt 10000){throw 'Umzugsplan ist unvollständig.'}
   foreach($id in @($property.Value)){if($id -isnot [string] -or $id.Length -gt 256){throw 'Ungültiger Umzugsplan.'}}
  }
 }
 return [string]$data.format
}
function New-TGFMediaAnswer {
 param([Parameter(Mandatory)][hashtable]$Options)
 $allowed=@('Enabled','Language','InputLocale','UserLocale','TimeZone','SelectEdition')
 foreach($key in $Options.Keys){if($key -notin $allowed){throw "Unbekannte Antwortoption: $key"}}
 if($Options.Enabled -isnot [bool] -or -not $Options.Enabled){throw 'Antwortdatei wurde nicht ausdrücklich ausgewählt.'}
 if($Options.Language -cnotin @('de-DE','en-US','en-GB','fr-FR')){throw 'Nicht unterstützte Sprache.'}
 if($Options.InputLocale -cnotin @('0407:00000407','0807:00000807','0409:00000409','0809:00000809','040c:0000040c')){throw 'Nicht unterstützte Tastatur.'}
 if($Options.UserLocale -cnotin @('de-DE','de-AT','de-CH','en-US','en-GB','fr-FR')){throw 'Nicht unterstützte Region.'}
 if($Options.TimeZone -cnotin @('W. Europe Standard Time','GMT Standard Time','Eastern Standard Time','Pacific Standard Time','UTC')){throw 'Nicht unterstützte Zeitzone.'}
 if($Options.SelectEdition -isnot [bool]){throw 'Editionsauswahl ist ungültig.'}
 $edition=if($Options.SelectEdition){'<component name="Microsoft-Windows-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS"><ImageInstall><OSImage><InstallFrom><MetaData wcm:action="add"><Key>/IMAGE/INDEX</Key><Value>1</Value></MetaData></InstallFrom><WillShowUI>Always</WillShowUI></OSImage></ImageInstall></component>'}else{''}
 $template=@"
<?xml version="1.0" encoding="utf-8"?>
<unattend xmlns="urn:schemas-microsoft-com:unattend" xmlns:wcm="http://schemas.microsoft.com/WMIConfig/2002/State">
 <settings pass="windowsPE">
  <component name="Microsoft-Windows-International-Core-WinPE" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
   <InputLocale>INPUT_VALUE</InputLocale><SetupUILanguage><UILanguage>LANG_VALUE</UILanguage></SetupUILanguage><SystemLocale>LANG_VALUE</SystemLocale><UILanguage>LANG_VALUE</UILanguage><UserLocale>USER_VALUE</UserLocale>
  </component>
  EDITION_VALUE
 </settings>
 <settings pass="oobeSystem">
  <component name="Microsoft-Windows-International-Core" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS">
   <InputLocale>INPUT_VALUE</InputLocale><SystemLocale>LANG_VALUE</SystemLocale><UILanguage>LANG_VALUE</UILanguage><UserLocale>USER_VALUE</UserLocale>
  </component>
  <component name="Microsoft-Windows-Shell-Setup" processorArchitecture="amd64" publicKeyToken="31bf3856ad364e35" language="neutral" versionScope="nonSxS"><TimeZone>ZONE_VALUE</TimeZone></component>
 </settings>
</unattend>
"@
 $xml=$template.Replace('INPUT_VALUE',$Options.InputLocale).Replace('LANG_VALUE',$Options.Language).Replace('USER_VALUE',$Options.UserLocale).Replace('ZONE_VALUE',$Options.TimeZone).Replace('EDITION_VALUE',$edition)
 $parsed=[xml]$xml
 if($parsed.DocumentElement.LocalName -ne 'unattend'){throw 'Antwortdatei ungültig.'}
 return $xml
}
function Assert-TGFMediaAnswerCompatibility {
 param([Parameter(Mandatory)]$Edition,[Parameter(Mandatory)]$Boot,[Parameter(Mandatory)][hashtable]$Options)
 $null=New-TGFMediaAnswer -Options $Options
 foreach($image in $Edition,$Boot){
  if([string]$image.Architecture -notin @('9','amd64','x64')){throw 'Antwortdatei benötigt ein nachweislich AMD64/x64-kompatibles Installations- und Bootabbild.'}
  if(@($image.Languages | Where-Object {([string]$_).Trim() -ieq $Options.Language}).Count -eq 0){throw "Die gewählte Sprache $($Options.Language) ist im Boot- oder Installationsabbild nicht nachgewiesen."}
 }
 if($Options.SelectEdition -and $Edition.EditionId -cne 'Professional'){throw 'Für diese Auswahl muss die gewählte Edition Professional sein.'}
}
function Get-TGFMediaPreflight {
 param([string]$IsoPath,[string]$OutputPath,[int]$Index=1,[string]$DriverPath,[string[]]$RemoveApps=@(),[string]$PlanPath,[hashtable]$AnswerSettings,[switch]$ExportHostDrivers,[string]$BundleZip)
 $errors=@()
 try {
  if(-not [IO.Path]::IsPathRooted($IsoPath) -or $IsoPath.StartsWith('\\')){throw 'Eine lokale Quelldatei mit absolutem Pfad auswählen.'}
  $iso=Assert-TGFMediaPlainPath $IsoPath $false
  if($iso.Extension -ine '.iso'){throw 'Eine ISO-Datei auswählen.'}
  if($Index -lt 1 -or $Index -gt 100){throw 'Ungültiger Editionsindex.'}
  if($OutputPath -notmatch '^[A-Za-z]:\\[^:]+$' -or [IO.Path]::GetExtension($OutputPath) -ine '.iso'){throw 'Einen absoluten Ausgabepfad für eine ISO-Datei wählen.'}
  $output=[IO.Path]::GetFullPath($OutputPath)
  if(Test-Path -LiteralPath $output){throw 'Die Ausgabedatei existiert bereits.'}
  $parent=Assert-TGFMediaPlainPath ([IO.Path]::GetDirectoryName($output)) $true
  if(-not $parent.PSDrive -or $parent.PSDrive.Free -lt ($iso.Length*4 + 10GB)){throw 'Mindestens die vierfache ISO-Größe plus 10 GiB freien Speicher bereitstellen.'}
  if($DriverPath){$null=Assert-TGFMediaPlainPath $DriverPath $true}
  if($DriverPath -and $ExportHostDrivers){throw 'Treiberordner oder Hostexport auswählen.'}
  if($PlanPath){$plan=Assert-TGFMediaPlainPath $PlanPath $false;if($plan.Length -gt 1MB){throw 'Plan größer als 1 MiB.'};$null=Test-TGFMediaPlanJson -Json (Get-Content -LiteralPath $plan.FullName -Raw -Encoding UTF8 -ErrorAction Stop)}
  foreach($app in $RemoveApps){if($app -cnotin $script:TGFMediaApps){throw "Nicht unterstütztes App-Paket: $app"}}
  if($AnswerSettings){$null=New-TGFMediaAnswer -Options $AnswerSettings}
  if($BundleZip){
   if(-not $PlanPath -or (Test-TGFMediaPlanJson -Json (Get-Content -LiteralPath $PlanPath -Raw -Encoding UTF8)) -cne 'tgf-setup-v1'){throw 'Für den TGF-Einstieg einen gültigen Setup-Plan auswählen.'}
   $null=Test-TGFMediaBundle -BundleZip $BundleZip -SourceRoot (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
  }
  $null=Get-TGFMediaOscdimg
 }catch{$errors+= $_.Exception.Message}
 [pscustomobject]@{Success=($errors.Count -eq 0);Errors=$errors;Warnings=@('Das Ergebnis benötigt eine separate Installationsprüfung. Nur das ausgewählte Abbild wird verändert.')}
}
function Get-TGFMediaImageFile {
 param([string]$Root)
 # Build the candidate paths without a PowerShell drive lookup. Test-Path
 # below is the single check against the just-mounted volume.
 $wim=[IO.Path]::Combine($Root,'sources\install.wim')
 $esd=[IO.Path]::Combine($Root,'sources\install.esd')
 $present=@(@($wim,$esd)|Where-Object {Test-Path -LiteralPath $_ -PathType Leaf})
 if($present.Count -ne 1){throw 'Genau eine install.wim oder install.esd erforderlich. Split-WIM ist nicht unterstützt.'}
 return $present[0]
}
function Get-TGFMediaEditions {
 param([string]$IsoPath)
 $file=Assert-TGFMediaPlainPath $IsoPath $false
 if($file.Extension -ine '.iso'){throw 'Eine ISO-Datei auswählen.'}
 if((Get-DiskImage -ImagePath $file.FullName -ErrorAction Stop).Attached){throw 'Die ISO ist bereits eingebunden.'}
 $attached=$false
 try {
  Mount-DiskImage -ImagePath $file.FullName -Access ReadOnly -ErrorAction Stop|Out-Null;$attached=$true
  $vol=@(Get-DiskImage -ImagePath $file.FullName|Get-Volume|Where-Object DriveLetter)
  if($vol.Count -ne 1){throw 'ISO-Laufwerk nicht eindeutig.'}
  $image=Get-TGFMediaImageFile ($vol[0].DriveLetter+':\')
  @(Get-WindowsImage -ImagePath $image -ErrorAction Stop|ForEach-Object {[pscustomobject]@{Index=[int]$_.ImageIndex;Name=$_.ImageName;Description=$_.ImageDescription}})
 }finally{if($attached){Dismount-DiskImage -ImagePath $file.FullName -ErrorAction Stop|Out-Null}}
}
# Delete only files this invocation put in its private copy, after all mounts have closed.
function Clear-TGFMediaCopy {
 param([string]$Workspace,[string]$OutputPath,[hashtable]$Created)
 $root=[IO.Path]::GetFullPath($Workspace)
 if($root -ine $Workspace -or [IO.Path]::GetDirectoryName($root) -ine [IO.Path]::GetDirectoryName($OutputPath) -or
    [IO.Path]::GetFileName($root) -notmatch '^TGF-ISO-[0-9a-f]{32}$' -or
    -not [IO.File]::Exists($OutputPath)){throw 'Ungültiger Arbeitsordner oder fehlende ISO.'}
 $pending=[Collections.Generic.Queue[string]]::new()
 $pending.Enqueue($root)
 $folders=[Collections.Generic.Stack[string]]::new()
 $files=[Collections.Generic.List[string]]::new()
 while($pending.Count){
  $dir=$pending.Dequeue()
  if([IO.File]::GetAttributes($dir) -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Arbeitsordner.'}
  $folders.Push($dir)
  foreach($path in [IO.Directory]::EnumerateFileSystemEntries($dir)){
   $attributes=[IO.File]::GetAttributes($path)
   if(-not $Created.ContainsKey($path) -or ($attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unerwarteter Inhalt im Arbeitsordner.'}
   if($attributes -band [IO.FileAttributes]::Directory){$pending.Enqueue($path)}else{$files.Add($path)}
  }
 }
 foreach($path in $files){[IO.File]::Delete($path)}
 while($folders.Count){[IO.Directory]::Delete($folders.Pop(),$false)}
}
function Add-TGFMediaBundle {
 param([Parameter(Mandatory)][string]$BundleZip,[Parameter(Mandatory)][string]$SourceRoot,[Parameter(Mandatory)][string]$Mount,[Parameter(Mandatory)][string]$PlanPath,[hashtable]$Sync=@{})

   $proof=Test-TGFMediaBundle -BundleZip $BundleZip -SourceRoot $sourceRoot
   foreach($sub in 'ProgramData','ProgramData\TGF5'){
    $component=Join-Path $mount $sub
    if((Test-Path -LiteralPath $component) -and ((Get-Item -LiteralPath $component -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Verknüpftes Ziel im Offlineabbild.'}
   }
   $setup=Join-Path $mount 'ProgramData\TGF5\Setup';if(Test-Path -LiteralPath $setup){throw 'TGF-Setupordner im Abbild existiert bereits.'};$null=New-Item -Path $setup -ItemType Directory -Force -ErrorAction Stop;$folder=Join-Path $setup 'TGF';if(Test-Path -LiteralPath $folder){throw 'TGF-Ordner auf dem Medium existiert bereits.'}
   $null=New-Item -Path $folder -ItemType Directory -ErrorAction Stop
   $zip=[IO.Compression.ZipFile]::OpenRead((Get-Item -LiteralPath $BundleZip).FullName)
   try{foreach($entry in $zip.Entries){
    if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
    $relative=$entry.FullName.Substring('TGF-Tuning-Pack-5.0.2/'.Length).Replace('/','\')
    $dest=[IO.Path]::GetFullPath((Join-Path $folder $relative))
    if(-not $dest.StartsWith($folder+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Ungültiger Paketpfad.'}
    $dir=[IO.Path]::GetDirectoryName($dest)
    $chain=[Collections.Generic.Stack[string]]::new();$cursor=$dir
    while($cursor -ine $folder -and -not (Test-Path -LiteralPath $cursor)){$chain.Push($cursor);$cursor=[IO.Path]::GetDirectoryName($cursor)}
    while($chain.Count){$new=$chain.Pop();[void][IO.Directory]::CreateDirectory($new)}
    $input=$entry.Open();$outputFile=[IO.File]::Open($dest,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$input.CopyTo($outputFile)}finally{$outputFile.Dispose();$input.Dispose()}
    $local=[IO.Path]::GetFullPath((Join-Path $sourceRoot $relative))
    if((Get-FileHash -LiteralPath $dest).Hash -cne (Get-FileHash -LiteralPath $local).Hash){throw 'TGF-Paket änderte sich beim Kopieren.'}
   }}finally{$zip.Dispose()}
   if((Get-FileHash -LiteralPath $BundleZip -Algorithm SHA256).Hash -cne $proof.Hash){throw 'TGF-Paket wurde während des Kopierens geändert.'}
   $sourcePlan=Assert-TGFMediaPlainPath $PlanPath $false
   if($sourcePlan.Length -gt 1MB){throw 'Plan größer als 1 MiB.'}
   $planBytes=[IO.File]::ReadAllBytes($sourcePlan.FullName)
   if($planBytes.Length -gt 1MB -or (Test-TGFMediaPlanJson -Json ([Text.UTF8Encoding]::new($false,$true).GetString($planBytes).TrimStart([char]0xfeff))) -cne 'tgf-setup-v1'){throw 'Ungültiger Setup-Plan.'}
   $planCopy=Join-Path $setup 'TGF-Plan.json';$planFile=[IO.File]::Open($planCopy,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$planFile.Write($planBytes,0,$planBytes.Length);$planFile.Flush($true)}finally{$planFile.Dispose()}
     $proof.PlanHash=(Get-FileHash -LiteralPath $planCopy -Algorithm SHA256).Hash
   $launcher=Join-Path $setup 'TGF-Plan-oeffnen.cmd'
   $body='@echo off'+[Environment]::NewLine+'"%~dp0TGF\TGF5.exe" -OpenPlan "%~dp0TGF-Plan.json"'+[Environment]::NewLine
   [IO.File]::WriteAllText($launcher,$body,[Text.Encoding]::ASCII)
   $guide=Join-Path $setup 'TGF-Plan-Anleitung.txt'
   [IO.File]::WriteAllText($guide,'Nach Abschluss der Windows-Installation den Ordner C:\ProgramData\TGF5\Setup öffnen und TGF-Plan-oeffnen.cmd starten. Der Plan öffnet sich zur Prüfung. Es wird nichts automatisch angewendet. Programm und Plan liegen zusammen im Setupordner.',[Text.UTF8Encoding]::new($true))
 return $proof
}
function Start-TGFMediaBuild {
 param([string]$IsoPath,[string]$OutputPath,[int]$Index=1,[string]$DriverPath,[string[]]$RemoveApps=@(),[string]$PlanPath,[hashtable]$AnswerSettings,[switch]$ExportHostDrivers,[string]$BundleZip,[hashtable]$Sync=@{})
 $check=Get-TGFMediaPreflight -IsoPath $IsoPath -OutputPath $OutputPath -Index $Index -DriverPath $DriverPath -RemoveApps $RemoveApps -PlanPath $PlanPath -AnswerSettings $AnswerSettings -ExportHostDrivers:$ExportHostDrivers -BundleZip $BundleZip
 if(-not $check.Success){throw ($check.Errors -join ' ')}
 $fullIso=(Get-Item -LiteralPath $IsoPath).FullName;$output=[IO.Path]::GetFullPath($OutputPath)
 $parent=[IO.Path]::GetDirectoryName($output);$work=Join-Path $parent ('TGF-ISO-'+[guid]::NewGuid().ToString('N'))
 $media=Join-Path $work 'media';$mount=Join-Path $work 'mount';$attached=$false;$mounted=$false;$completed=$false
 $created=@{};$created[$media]=$true;$created[$mount]=$true
 $driverResults=[Collections.Generic.List[object]]::new();$appResults=[Collections.Generic.List[object]]::new()
 if((Get-DiskImage -ImagePath $fullIso -ErrorAction Stop).Attached){throw 'Die ISO ist bereits eingebunden.'}
 try {
  $null=New-Item -Path $work -ItemType Directory -ErrorAction Stop
  $null=New-Item -Path $media,$mount -ItemType Directory -ErrorAction Stop
  if($ExportHostDrivers){
   $Sync.Message='Host-Treiber in eigenen Arbeitsordner exportieren'
   $DriverPath=Join-Path $work 'hostdrivers';$null=New-Item -Path $DriverPath -ItemType Directory -ErrorAction Stop;$created[$DriverPath]=$true
   $exported=@(Export-WindowsDriver -Online -Destination $DriverPath -ErrorAction Stop)
   foreach($entry in @(Get-ChildItem -LiteralPath $DriverPath -Recurse -Force -ErrorAction Stop)){
    if($entry.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Treiberexport enthält Verknüpfungen.'};$created[$entry.FullName]=$true
   }
   if(-not @($exported).Count){throw 'Host-Treiberexport lieferte keine Treiber.'}
  }
  $Sync.Progress=5;$Sync.Message='ISO schreibgeschützt einbinden'
  Mount-DiskImage -ImagePath $fullIso -Access ReadOnly -ErrorAction Stop|Out-Null;$attached=$true
  $vol=@(Get-DiskImage -ImagePath $fullIso|Get-Volume|Where-Object DriveLetter)
  if($vol.Count -ne 1){throw 'ISO-Laufwerk nicht eindeutig.'}
  $source=$vol[0].DriveLetter+':\';$null=Get-TGFMediaImageFile $source
  foreach($required in 'sources\boot.wim','boot\etfsboot.com','efi\microsoft\boot\efisys.bin'){if(-not (Test-Path -LiteralPath (Join-Path $source $required) -PathType Leaf)){throw "Windows-Startdatei fehlt: $required"}}
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
  $Sync.Progress=10;$Sync.Message='Installationsdateien kopieren'
  $items=@(Get-ChildItem -LiteralPath $source -Force -Recurse -ErrorAction Stop)
  if(@($items|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Das Medium enthält Verknüpfungen.'}
  foreach($item in $items){
   if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
   $relative=$item.FullName.Substring($source.Length);$dest=Join-Path $media $relative;$created[$dest]=$true
   if($item.PSIsContainer){$null=New-Item -Path $dest -ItemType Directory -Force -ErrorAction Stop}else{[IO.File]::Copy($item.FullName,$dest,$false);(Get-Item -LiteralPath $dest).IsReadOnly=$false}
  }
  Dismount-DiskImage -ImagePath $fullIso -ErrorAction Stop|Out-Null;$attached=$false
  $image=Get-TGFMediaImageFile $media
  $available=@(Get-WindowsImage -ImagePath $image -ErrorAction Stop|Where-Object ImageIndex -eq $Index)
  if($available.Count -ne 1){throw 'Edition nicht gefunden.'}
  $editionInfo=Get-WindowsImage -ImagePath $image -Index $Index -ErrorAction Stop
  if(-not $editionInfo -or $editionInfo.ImageIndex -ne $Index){throw 'Editionsdaten konnten nicht bestätigt werden.'}
  if(($BundleZip -or $ExportHostDrivers) -and [string]$editionInfo.Architecture -notin @('9','amd64','x64')){throw 'TGF-Bundle und Hosttreiber benötigen ein nachweislich x64-kompatibles Abbild.'}
  if($AnswerSettings){
   $bootInfo=Get-WindowsImage -ImagePath (Join-Path $media 'sources\boot.wim') -Index 2 -ErrorAction Stop
   Assert-TGFMediaAnswerCompatibility -Edition $editionInfo -Boot $bootInfo -Options $AnswerSettings
   $answer=New-TGFMediaAnswer -Options $AnswerSettings
   $answerPath=Join-Path $media 'Autounattend.xml'
   if(Test-Path -LiteralPath $answerPath){throw 'Die Quell-ISO enthält bereits eine Antwortdatei. Sie wird nicht überschrieben.'}
   $f=[IO.File]::Open($answerPath,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$bytes=[Text.UTF8Encoding]::new($false).GetBytes($answer);$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
   $created[$answerPath]=$true
  }
  # Export only the selected edition into a new WIM for both WIM and ESD sources.
  $wim=Join-Path $work 'selected.wim'
  Export-WindowsImage -SourceImagePath $image -SourceIndex $Index -DestinationImagePath $wim -CompressionType Max -CheckIntegrity -ErrorAction Stop|Out-Null
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
  Remove-Item -LiteralPath $image -Force -ErrorAction Stop
  $newImage=Join-Path $media 'sources\install.wim';$created.Remove($image);$created[$newImage]=$true
  [IO.File]::Move($wim,$newImage);$image=$newImage;$Index=1
  $Sync.Progress=40;$Sync.Message='Abbild einbinden'
  Mount-WindowsImage -ImagePath $image -Index $Index -Path $mount -ErrorAction Stop|Out-Null;$mounted=$true
  if($DriverPath){
   $drivers=@(Get-ChildItem -LiteralPath $DriverPath -Recurse -Force -ErrorAction Stop)
   if(@($drivers|Where-Object {$_.Attributes -band [IO.FileAttributes]::ReparsePoint}).Count){throw 'Treiberordner enthält Verknüpfungen.'}
   $infs=@($drivers|Where-Object {-not $_.PSIsContainer -and $_.Extension -eq '.inf'})
   if(-not $infs.Count){throw 'Kein INF-Treiber im gewählten Ordner.'}
   foreach($driver in $infs){
    if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
    try { $added=@(Add-WindowsDriver -Path $mount -Driver $driver.FullName -ErrorAction Stop);$driverResults.Add([pscustomobject]@{Name=$driver.Name;Status='DISM akzeptiert';Details=$added.Count}) }
    catch { $driverResults.Add([pscustomobject]@{Name=$driver.Name;Status='Fehler';Details=$_.Exception.Message});throw "Treiber $($driver.Name) fehlgeschlagen: $($_.Exception.Message)" }
   }
   $installed=@(Get-WindowsDriver -Path $mount -ErrorAction Stop)
   Set-TGFMediaDriverEvidence -Rows $driverResults.ToArray() -Inventory $installed
  }
  if($RemoveApps.Count){
   $packages=@(Get-AppxProvisionedPackage -Path $mount -ErrorAction Stop)
   foreach($name in $RemoveApps){
    $found=@($packages|Where-Object DisplayName -ceq $name)
    if(-not $found.Count){$appResults.Add([pscustomobject]@{Name=$name;Status='Nicht vorhanden';Count=0});continue}
    foreach($app in $found){if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')};Remove-AppxProvisionedPackage -Path $mount -PackageName $app.PackageName -ErrorAction Stop|Out-Null}
    $remaining=@(Get-AppxProvisionedPackage -Path $mount -ErrorAction Stop|Where-Object DisplayName -ceq $name)
    if($remaining.Count){throw "App-Paket $name nach Entfernung weiterhin vorhanden."}
    $appResults.Add([pscustomobject]@{Name=$name;Status='Entfernung bestätigt';Count=$found.Count})
   }
  }
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
  if($BundleZip){$proof=Add-TGFMediaBundle -BundleZip $BundleZip -SourceRoot (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) -Mount $mount -PlanPath $PlanPath -Sync $Sync}
  $Sync.Progress=75;$Sync.Message='Abbild speichern'
  Dismount-WindowsImage -Path $mount -Save -CheckIntegrity -ErrorAction Stop|Out-Null;$mounted=$false
  if($PlanPath){
   $sourcePlan=Assert-TGFMediaPlainPath $PlanPath $false
   if($sourcePlan.Length -gt 1MB){throw 'Plan größer als 1 MiB.'}
   $planBytes=[IO.File]::ReadAllBytes($sourcePlan.FullName)
   if($planBytes.Length -gt 1MB){throw 'Plan größer als 1 MiB.'}
   $text=[Text.UTF8Encoding]::new($false,$true).GetString($planBytes).TrimStart([char]0xfeff)
   $null=Test-TGFMediaPlanJson -Json $text
   $created[(Join-Path $media 'TGF-Plan.json')]=$true
   $planFile=[IO.File]::Open((Join-Path $media 'TGF-Plan.json'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
   try{$planFile.Write($planBytes,0,$planBytes.Length);$planFile.Flush($true)}finally{$planFile.Dispose()}
   if($BundleZip -and (Get-FileHash -LiteralPath (Join-Path $media 'TGF-Plan.json') -Algorithm SHA256).Hash -cne $proof.PlanHash){throw 'Der Plan wurde während der Medienerstellung geändert.'}
  }
  $bios=Join-Path $media 'boot\etfsboot.com';$uefi=Join-Path $media 'efi\microsoft\boot\efisys.bin'
  if(-not (Test-Path -LiteralPath $bios) -or -not (Test-Path -LiteralPath $uefi)){throw 'BIOS- oder UEFI-Startdatei fehlt.'}
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
  $Sync.Progress=90;$Sync.Message='ISO erstellen'
  $tool=Get-TGFMediaOscdimg
  $temporaryIso=Join-Path $work 'result.iso'
  $order=Join-Path $work 'boot-order.txt';$created[$order]=$true
  $bootFiles=@('boot\bcd','boot\boot.sdi','boot\bootfix.bin','boot\bootsect.exe','boot\etfsboot.com','boot\memtest.efi','sources\boot.wim')|Where-Object {Test-Path -LiteralPath (Join-Path $media $_) -PathType Leaf}
  [IO.File]::WriteAllText($order,(($bootFiles -join [Environment]::NewLine)+[Environment]::NewLine),[Text.Encoding]::ASCII)
  $args=@('-m','-o','-u1','-udfver102',('-yo"'+$order+'"'),('-bootdata:2#p0,e,b"'+$bios+'"#pEF,e,b"'+$uefi+'"'),('"'+$media+'"'),('"'+$temporaryIso+'"'))
  $process=Start-Process -FilePath $tool -ArgumentList $args -Wait -PassThru -NoNewWindow -ErrorAction Stop
  if($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $temporaryIso -PathType Leaf) -or (Get-Item -LiteralPath $temporaryIso).Length -lt 1MB){throw 'ISO-Erstellung fehlgeschlagen. Die Arbeitskopie bleibt zur Prüfung erhalten.'}
  if($Sync.CancelRequested){throw [OperationCanceledException]::new('Abgebrochen')}
  $hash=(Get-FileHash -LiteralPath $temporaryIso -Algorithm SHA256 -ErrorAction Stop).Hash
  [IO.File]::Move($temporaryIso,$output)
  $completed=$true;$Sync.Progress=100;$Sync.Message='ISO erstellt'
  $result=[pscustomobject]@{Success=$true;Path=$output;Sha256=$hash;Workspace=$work;Edition=[pscustomobject]@{Name=$editionInfo.ImageName;Index=$editionInfo.ImageIndex;Architecture=$editionInfo.Architecture;Version=$editionInfo.Version};Drivers=$driverResults.ToArray();Apps=$appResults.ToArray();Bundle=if($BundleZip){$proof.Count}else{0};Note='Die ISO wurde erstellt. Ein passender INF-Dateiname beweist weder Version noch Treiberkompatibilität. Boot und Installation sind gesondert zu prüfen.'}
 }catch{
  $failure=$_.Exception.Message
  if($driverResults.Count -or $appResults.Count){$failure+=' Bearbeitet · Treiber '+$driverResults.Count+' · App-Auswahlen '+$appResults.Count+'. Das Abbild wird bei offenem Mount verworfen.'}
 }finally{
  $cleanupErrors=[Collections.Generic.List[string]]::new()
  # A failed mount can still have registered this task's exact mount path.
  if(-not $mounted -and (Test-Path -LiteralPath $mount -PathType Container)){
   try{$mounted=@(Get-WindowsImage -Mounted -ErrorAction Stop|Where-Object Path -ieq $mount).Count -gt 0}
   catch{$cleanupErrors.Add('Mountstatus unklar.')}
  }
  if($mounted){try{Dismount-WindowsImage -Path $mount -Discard -ErrorAction Stop|Out-Null;$mounted=$false}catch{$cleanupErrors.Add('Eigener WIM-Mount konnte nicht getrennt werden.')}}
  if($attached){try{Dismount-DiskImage -ImagePath $fullIso -ErrorAction Stop|Out-Null;$attached=$false}catch{$cleanupErrors.Add('Eigene Quell-ISO konnte nicht getrennt werden.')}}
  if($cleanupErrors.Count){$failure=($failure+' '+($cleanupErrors -join ' ')).Trim()}
 }
 if($failure){throw ("$failure Arbeitsordner: $work. Eigener WIM-Mount: $mount. Quell-ISO: $fullIso.")}
 if($completed){
  try{Clear-TGFMediaCopy -Workspace $work -OutputPath $output -Created $created;$result.Workspace=$null}
  catch{$result.Note+=" Arbeitskopie bleibt in $work. $($_.Exception.Message)"}
 }
 return $result
}
