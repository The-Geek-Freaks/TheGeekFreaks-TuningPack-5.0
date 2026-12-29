#Requires -Version 5.1
$script:TGFAppxChoices=@(
 @{Id='Microsoft.BingNews';Name='Microsoft News';Group='Nachrichten';StoreId='9WZDNCRFHVFW'}
 @{Id='Microsoft.BingWeather';Name='Microsoft Wetter';Group='Nachrichten';StoreId='9WZDNCRFJ3Q2'}
 @{Id='Microsoft.MicrosoftSolitaireCollection';Name='Solitaire Collection';Group='Spiele'}
 @{Id='Microsoft.Microsoft3DViewer';Name='3D Viewer';Group='Kreativität'}
 @{Id='Microsoft.XboxGamingOverlay';Name='Xbox Game Bar';Group='Spiele';StoreId='9NZKPSTSNW4P'}
 @{Id='Microsoft.WindowsFeedbackHub';Name='Feedback Hub';Group='Windows';StoreId='9NBLGGH4R32N'}
 @{Id='Microsoft.GetHelp';Name='Hilfe';Group='Windows';StoreId='9PKDZBMV1H3T'}
 @{Id='Microsoft.OutlookForWindows';Name='Outlook';Group='Produktivität';StoreId='9NRX63209R7B'}
 @{Id='Microsoft.MicrosoftOfficeHub';Name='Microsoft 365';Group='Produktivität';StoreId='9WZDNCRD29V9'}
 @{Id='Microsoft.ZuneMusic';Name='Media Player';Group='Medien';StoreId='9WZDNCRFJ3PT'}
 @{Id='Microsoft.Windows.DevHome';Name='Dev Home';Group='Entwicklung';StoreId='9N8MHTPHNGVV'}
 @{Id='Microsoft.Todos';Name='To Do';Group='Produktivität';StoreId='9NBLGGH5R558'}
 @{Id='Microsoft.PowerAutomateDesktop';Name='Power Automate';Group='Entwicklung';StoreId='9NFTCH6J7FHV'}
 @{Id='Microsoft.YourPhone';Name='Smartphone-Link';Group='Windows';StoreId='9NMPJ99VJBWV'}
 @{Id='Microsoft.MicrosoftStickyNotes';Name='Kurznotizen';Group='Produktivität';StoreId='9NBLGGH4QGHW'}
 @{Id='Microsoft.WindowsSoundRecorder';Name='Audiorecorder';Group='Medien';StoreId='9WZDNCRFHWKN'}
 @{Id='Microsoft.WindowsAlarms';Name='Uhr';Group='Produktivität';StoreId='9WZDNCRFJ3PR'}
 @{Id='Microsoft.Paint';Name='Paint';Group='Kreativität';StoreId='9PCFS5B6T72H'}
 @{Id='Microsoft.WindowsNotepad';Name='Editor';Group='Produktivität';StoreId='9MSMLRH6LZF3'}
 @{Id='Microsoft.ScreenSketch';Name='Snipping Tool';Group='Kreativität';StoreId='9MZ95KL8MR0L'}
 @{Id='Microsoft.WindowsCalculator';Name='Rechner';Group='Produktivität';StoreId='9WZDNCRFHVN5'}
 @{Id='Microsoft.WindowsCamera';Name='Kamera';Group='Kreativität';StoreId='9WZDNCRFJBBG'}
 @{Id='Microsoft.Windows.Photos';Name='Fotos';Group='Medien';StoreId='9WZDNCRFJBH4'}
 @{Id='Microsoft.GamingApp';Name='Xbox';Group='Spiele';StoreId='9MV0B5HZVK9Z'}
 @{Id='Microsoft.ZuneVideo';Name='Filme und TV';Group='Medien';StoreId='9WZDNCRFJ3P2'}
 @{Id='Clipchamp.Clipchamp';Name='Clipchamp';Group='Kreativität';StoreId='9P1J8S7CCWWT';PublisherId='yxz26nhyzhsrt'}
 @{Id='MSTeams';Name='Microsoft Teams';Group='Kommunikation';StoreId='XP8BT8DW290MPQ'}
 @{Id='MicrosoftCorporationII.QuickAssist';Name='Remotehilfe';Group='Windows';StoreId='9P7BP5VNWKX5'}
 @{Id='Microsoft.Copilot';Name='Microsoft Copilot';Group='Produktivität';StoreId='9NHT9RB2F4HD'}
 @{Id='Microsoft.XboxSpeechToTextOverlay';Name='Xbox Sprachausgabe';Group='Spiele'}

)
function Get-TGFAppxChoices { foreach($choice in $script:TGFAppxChoices){[pscustomobject]$choice} }
function Get-TGFAppxExpectedPublisher {
 param([Parameter(Mandatory)][string]$Id)
 $choice=@(Get-TGFAppxChoices|Where-Object {$_.Id -ceq $Id})
 if($choice.Count -ne 1){throw 'Paket ist nicht zugelassen.'}
 if($choice[0].PublisherId){return [string]$choice[0].PublisherId}
 return '8wekyb3d8bbwe'
}
function Get-TGFAppxInventory { @(Get-AppxPackage -PackageTypeFilter Main,Bundle,Framework,Resource -ErrorAction Stop) }
function Get-TGFAppxPreview {
 [CmdletBinding()]param([string[]]$Ids)
 try {
  if(@($Ids).Count -gt 50 -or @($Ids|Sort-Object -Unique).Count -ne @($Ids).Count){throw 'Auswahl enthält doppelte oder zu viele Kennungen.'}
  $known=@(Get-TGFAppxChoices|ForEach-Object Id);foreach($id in $Ids){if($id -notin $known){throw "Nicht unterstütztes Paket: $id"}}
  if(-not @($Ids).Count){return @{Success=$true;Message='Keine Pakete ausgewählt.';Details=@()}}
  $all=@(Get-TGFAppxInventory);if(-not $all.Count){throw 'Paketinventar leer oder nicht verfügbar.'}
  $details=@(foreach($id in $Ids){
   $same=@($all|Where-Object Name -eq $id);$found=@($same|Where-Object {-not $_.IsResourcePackage});$bundles=@($found|Where-Object {$_.IsBundle});if($bundles.Count){$found=$bundles}
   if($found.Count -eq 0){[pscustomobject]@{Id=$id;Status='Nicht installiert';Packages=@()};continue}
   foreach($p in $found){
    if($p.PublisherId -cne (Get-TGFAppxExpectedPublisher $id) -or $p.IsFramework -or $p.IsResourcePackage -or $p.NonRemovable -or [string]$p.SignatureKind -notin @('Store','System') -or -not $p.PackageFullName -or $null -eq $p.PSObject.Properties['Dependencies']){throw "Paketprüfung fehlgeschlagen: $id"}
    foreach($other in $all){if($other.Name -ne $id -and @($other.Dependencies|Where-Object {$_.PackageFullName -in @($same|ForEach-Object PackageFullName)}).Count){throw "Ein anderes Paket hängt von $id ab."}}
   }
   [pscustomobject]@{Id=$id;Status='Installiert';Packages=@($found|ForEach-Object PackageFullName)}
  })
  return @{Success=$true;Message='Vorschau bereit. App-Daten können bei Entfernung verloren gehen. Wiederherstellung hängt vom Microsoft Store ab.';Details=$details}
 }catch{return @{Success=$false;Message=$_.Exception.Message;Details=@()}}
}
function Save-TGFAppxInventory {
 param([string[]]$Packages)
 $dir=Join-Path $env:LOCALAPPDATA 'TGF5\appx-inventory';[void][IO.Directory]::CreateDirectory($dir)
 $path=Join-Path $dir ('Appx-'+[guid]::NewGuid().ToString('N')+'.json')
 $bytes=[Text.Encoding]::UTF8.GetBytes((@{Version=1;Captured=(Get-Date).ToString('o');Packages=$Packages}|ConvertTo-Json -Depth 4))
 $f=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$f.Write($bytes,0,$bytes.Length);$f.Flush($true)}finally{$f.Dispose()}
 return $path
}
function Get-TGFAppxRegistrationPath {
 param($Package)
 $root=[IO.Path]::GetFullPath((Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WindowsApps')).TrimEnd('\')
 $dir=[IO.Path]::GetFullPath([string]$Package.InstallLocation).TrimEnd('\')
 if(-not $dir.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetDirectoryName($dir) -ine $root -or [IO.Path]::GetFileName($dir) -cne $Package.PackageFullName){throw 'Paketpfad ist nicht eindeutig im WindowsApps-Verzeichnis.'}
 foreach($path in @($root,$dir,(Join-Path $dir 'AppxManifest.xml'))){$item=Get-Item -LiteralPath $path -Force -ErrorAction Stop;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfungen im Paketpfad werden nicht unterstützt.'}}
 $manifest=Join-Path $dir 'AppxManifest.xml'
 if((Get-Item -LiteralPath $manifest -Force).Length -gt 2MB){throw 'Manifestdatei ist zu groß.'}
 $settings=[Xml.XmlReaderSettings]::new();$settings.DtdProcessing=[Xml.DtdProcessing]::Prohibit;$settings.XmlResolver=$null
 $reader=[Xml.XmlReader]::Create($manifest,$settings)
 try {$doc=[Xml.XmlDocument]::new();$doc.XmlResolver=$null;$doc.Load($reader)}finally{$reader.Dispose()}
 $identity=$doc.DocumentElement.SelectSingleNode("*[local-name()='Identity']")
 if(-not $identity -or $identity.GetAttribute('Name') -cne $Package.Name -or $identity.GetAttribute('Publisher') -cne $Package.Publisher -or $identity.GetAttribute('Version') -cne [string]$Package.Version){throw 'Manifestidentität stimmt nicht mit dem registrierten Paket überein.'}
 return $manifest
}
function Get-TGFAppxRegistrationCandidate {
 param([string]$Id)
 if($Id -notin @(Get-TGFAppxChoices|ForEach-Object Id)){throw 'Paket ist nicht zugelassen.'}
 $found=@(Get-TGFAppxInventory |Where-Object {$_.Name -eq $Id -and -not $_.IsBundle -and -not $_.IsResourcePackage})
 if($found.Count -ne 1){throw 'Kein eindeutig installiertes Hauptpaket gefunden. Store-Seite verwenden.'}
 $p=$found[0]
 if($p.PublisherId -cne (Get-TGFAppxExpectedPublisher $Id) -or $p.IsFramework -or $p.NonRemovable -or [string]$p.SignatureKind -notin @('Store','System') -or -not $p.PackageFullName){throw 'Paketidentität ist nicht ausreichend bestätigt.'}
 $manifest=Get-TGFAppxRegistrationPath $p
 return @{Id=$Id;Package=$p.PackageFullName;Manifest=$manifest}
}
function Invoke-TGFAppxRegistration {
 [CmdletBinding()]param([string]$Id,[switch]$Confirmed)
 if(-not $Confirmed){return @{Success=$false;Message='Bestätigung erforderlich.'}}
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-AppxManager');$held=$false
 try {
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true};if(-not $held){throw 'Eine andere App-Verwaltung läuft.'}
  $candidate=Get-TGFAppxRegistrationCandidate $Id
  $backup=Save-TGFAppxInventory @($candidate.Package)
  $current=Get-TGFAppxRegistrationCandidate $Id
  if($current.Package -cne $candidate.Package -or $current.Manifest -cne $candidate.Manifest){throw 'Paket hat sich zwischenzeitlich geändert.'}
  Add-AppxPackage -Register $candidate.Manifest -DisableDevelopmentMode -ErrorAction Stop
  $after=@(Get-TGFAppxInventory|Where-Object {$_.Name -eq $Id -and $_.PackageFullName -ceq $candidate.Package -and -not $_.IsFramework})
  if($after.Count -ne 1){throw 'Registrierung im Inventar nicht bestätigt.'}
  return @{Success=$true;Message='Lokale Registrierung im Paketinventar bestätigt. App-Start ist nicht geprüft.';Backup=$backup;Package=$candidate.Package}
 }catch{return @{Success=$false;Message=($_.Exception.Message+' Store-Seite kann alternativ geöffnet werden.');Backup=$backup}}
 finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
function Invoke-TGFAppxSelection {
 [CmdletBinding()]param([string[]]$Ids,[switch]$Confirmed)
 if(-not $Confirmed){return @{Success=$false;Message='Bestätigung erforderlich.';Details=@()}}
 $mutex=[Threading.Mutex]::new($false,'Local\TGF5-AppxManager');$held=$false
 try {
  try{$held=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true};if(-not $held){throw 'Eine andere App-Verwaltung läuft.'}
  $preview=Get-TGFAppxPreview -Ids $Ids;if(-not $preview.Success){return $preview}
  $packages=@($preview.Details|ForEach-Object {$_.Packages});if(-not $packages.Count){return @{Success=$true;Message='Nichts zu entfernen.';Details=$preview.Details}}
  $path=Save-TGFAppxInventory $packages
  $check=Get-TGFAppxPreview -Ids $Ids;if(-not $check.Success){throw $check.Message}
  $now=@($check.Details|ForEach-Object {$_.Packages}|Sort-Object);$old=@($packages|Sort-Object)
  if(Compare-Object $old $now){throw 'Paketinventar hat sich geändert. Erneut prüfen.'}
  $removed=@()
  foreach($package in $packages){
   try {Remove-AppxPackage -Package $package -ErrorAction Stop;$removed+= $package}
   catch {throw "Entfernung abgebrochen nach $($removed.Count) von $($packages.Count) Paketen. Sicherung: $path. $($_.Exception.Message)"}
  }
  $after=@(Get-TGFAppxInventory)
  if(!$after.Count){throw 'Bestand nach Entfernung nicht lesbar. Bitte den App-Bestand prüfen.'}
  $left=@($after|Where-Object {$_.Name -in $Ids -and !$_.IsResourcePackage})
  if($left.Count){throw 'Ausgewählte App weiterhin im aktuellen Konto vorhanden. Bitte den App-Bestand prüfen.'}
  return @{Success=$true;Message='Entfernung im Paketbestand bestätigt. Inventarsicherung vorhanden. App-Daten und Store-Verfügbarkeit sind nicht garantiert.';Details=$check.Details;Backup=$path}
 }catch{return @{Success=$false;Message=$_.Exception.Message;Details=@();Backup=$path}}
 finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
