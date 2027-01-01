#Requires -Version 5.1
$script:TGFChocoMapHash='77a3753de6a4134126086b50a65e1c213ffca97b33b31a5aaad21bb7493f78cd'
$script:TGFChocoSource='https://community.chocolatey.org/api/v2/'
function Get-TGFChocoHash {param([string]$Path)
 $f=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read);$sha=[Security.Cryptography.SHA256]::Create()
 try{([BitConverter]::ToString($sha.ComputeHash($f))).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose();$f.Dispose()}
}
function Get-TGFChocolateyCatalog {
 $file=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\chocolatey-map.json'
 $item=Get-Item -LiteralPath $file -Force -ErrorAction Stop
 if($item.Length -gt 1MB -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-TGFChocoHash $file) -cne $script:TGFChocoMapHash){throw 'Chocolatey-Zuordnung beschädigt oder verändert / Chocolatey mapping changed or invalid.'}
 $data=[IO.File]::ReadAllText($file,[Text.Encoding]::UTF8)|ConvertFrom-Json -ErrorAction Stop
 if($data.format -cne 'tgf-chocolatey-map-v1' -or @($data.apps).Count -ne 222){throw 'Unbekannte Katalogversion / Unknown catalog version.'}
 $map=@{}
 foreach($app in $data.apps){
  if($app.winget -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_.+-]{1,127}$' -or $map.ContainsKey($app.winget) -or @($app.packages).Count -lt 1 -or @($app.packages).Count -gt 2){throw 'Ungültige Katalogkennung / Invalid catalog ID.'}
  foreach($id in $app.packages){if($id -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,99}$' -or $id -imatch '\.config$'){throw 'Ungültige Paketkennung / Invalid package ID.'}}
  $map[$app.winget]=$app
 }
 return $map
}
function Test-TGFChocolateySigner {param([string]$Subject)
 return $Subject -match '(?i)(?:^|,\s*)O\s*=\s*(?:"Chocolatey Software, Inc\.?"|Chocolatey Software, Inc\.?)(?:,|$)'
}
function Install-TGFSignedChocolatey {
 [CmdletBinding()]param([switch]$Confirmed)
 if(!$Confirmed){throw 'Bestätigung erforderlich / Confirm installation first.'}
 $user=[Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
 if(!$user.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Administratorrechte erforderlich / Administrator rights required.'}
 $destination=Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'chocolatey'
 if(Test-Path -LiteralPath $destination){
  $installed=Get-TGFChocolateyManager
  $null=Get-TGFChocolateyVersion $installed
  return @{Success=$true;Changed=$false}
 }
 if(Get-Command choco.exe -CommandType Application -ErrorAction SilentlyContinue){throw 'Abweichender Installationsort / Different installation path found.'}
 $url='https://github.com/chocolatey/choco/releases/download/2.8.0/chocolatey-2.8.0.0.msi'
 $sha='83b15fe36450086fac6a33858c3319be858962d1b2a9701150c3b72be1a4b0be'
 $folder=[IO.DirectoryInfo]::new([IO.Path]::GetTempPath())
 while($folder){if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked temporary folder.'};$folder=$folder.Parent}
 $path=Join-Path ([IO.Path]::GetTempPath()) ('TGF-Choco-'+[guid]::NewGuid().ToString('N')+'.msi')
 $req=[Net.HttpWebRequest]::Create($url)
 $req.UserAgent='TGF-Tuning-Pack/5.0.2';$req.Timeout=60000;$req.ReadWriteTimeout=60000
 $req.UseDefaultCredentials=$false;$req.MaximumAutomaticRedirections=3
 $res=$null;$created=$false
 try{
  $res=$req.GetResponse()
  if($res.StatusCode -ne [Net.HttpStatusCode]::OK -or $res.ResponseUri.Scheme -cne 'https' -or
     $res.ResponseUri.Host -cnotin 'github.com','release-assets.githubusercontent.com','objects.githubusercontent.com' -or $res.ContentLength -gt 40MB){throw 'Unexpected Chocolatey download.'}
  $body=$res.GetResponseStream()
  $output=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$created=$true
  try{
   $buffer=[byte[]]::new(65536)
   while(($count=$body.Read($buffer,0,$buffer.Length)) -gt 0){
    if(($output.Length+$count) -gt 40MB){throw 'Installer too large.'}
    $output.Write($buffer,0,$count)
   }
  }finally{$output.Dispose();$body.Dispose()}
  $lock=[IO.File]::OpenRead($path)
  try{
   if((Get-TGFChocoHash $path) -cne $sha){throw 'Prüfsumme stimmt nicht / MSI checksum mismatch.'}
   $signature=Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
   if($signature.Status -ne 'Valid' -or !(Test-TGFChocolateySigner $signature.SignerCertificate.Subject)){throw 'Ungültige MSI-Signatur / Invalid MSI signature.'}
   $proc=Start-Process -FilePath (Join-Path ([Environment]::SystemDirectory) 'msiexec.exe') -ArgumentList @('/i',('"'+$path+'"'),'/qn','/norestart') -PassThru -Wait -WindowStyle Hidden -ErrorAction Stop
   if($proc.ExitCode -notin 0,3010){throw ('Windows Installer · '+$proc.ExitCode)}
  }finally{$lock.Dispose()}
  $mgr=Get-TGFChocolateyManager
  $null=Get-TGFChocolateyVersion $mgr
  return @{Success=$true;Changed=$true;Reboot=($proc.ExitCode -eq 3010)}
 }finally{
  if($res){$res.Dispose()}
  if($created -and [IO.File]::Exists($path)){[IO.File]::Delete($path)}
 }
}
function Get-TGFChocolateyManager {
 $path=Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'chocolatey\choco.exe'
 $node=[IO.FileInfo]::new([IO.Path]::GetFullPath($path));if(!$node.Exists -or ($node.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Chocolatey fehlt oder ist verknüpft / Chocolatey is missing or linked.'}
 $dir=$node.Directory;while($dir){if($dir.Exists -and ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Chocolatey-Pfad ist verknüpft / Chocolatey path contains a link.'};$dir=$dir.Parent}
 $sig=Get-AuthenticodeSignature -LiteralPath $node.FullName -ErrorAction Stop
 if($sig.Status -ne 'Valid' -or !$sig.SignerCertificate -or -not (Test-TGFChocolateySigner $sig.SignerCertificate.Subject)){throw 'Chocolatey-Signatur nicht vertrauenswürdig / Chocolatey signature is not trusted.'}
 return @{Path=$node.FullName;Hash=(Get-TGFChocoHash $node.FullName)}
}
function Invoke-TGFChocolateyProcess {param($Manager,[string[]]$Arguments,[int]$TimeoutSeconds=45)
 if((Get-TGFChocoHash $Manager.Path) -cne $Manager.Hash){throw 'Chocolatey wurde geändert / Chocolatey binary changed.'}
 # Each argument is fixed or a catalog-validated identifier. No shell is involved.
 foreach($arg in $Arguments){if($arg -notmatch '^[-A-Za-z0-9._/:=]+$'){throw 'Ungültiges Argument / Invalid argument.'}}
 $info=[Diagnostics.ProcessStartInfo]::new();$info.FileName=$Manager.Path;$info.Arguments=($Arguments -join ' ');$info.UseShellExecute=$false;$info.CreateNoWindow=$true;$info.RedirectStandardOutput=$true;$info.RedirectStandardError=$true
 $p=[Diagnostics.Process]::new();$p.StartInfo=$info;$started=$false
 try{$started=$p.Start();if(!$started){throw 'Chocolatey konnte nicht gestartet werden / Chocolatey could not start.'};$out=$p.StandardOutput.ReadToEndAsync();$err=$p.StandardError.ReadToEndAsync()
  if(!$p.WaitForExit($TimeoutSeconds*1000)){try{$p.Kill()}catch{};throw 'Zeitlimit überschritten; Installationsprozess und Zustand prüfen / Timeout; inspect installer and state.'}
  $p.WaitForExit();$stdout=$out.Result;$stderr=$err.Result
  if($stdout.Length -gt 1048576 -or $stderr.Length -gt 1048576){throw 'Chocolatey-Ausgabe zu groß / Chocolatey output too large.'}
  return @{ExitCode=$p.ExitCode;Output=$stdout;Error=$stderr}
 }finally{if($started -and !$p.HasExited){try{$p.Kill()}catch{}};$p.Dispose()}
}
function Get-TGFChocolateyVersion {param($Manager)
 $r=Invoke-TGFChocolateyProcess $Manager @('--version')
 if($r.ExitCode -ne 0 -or $r.Output.Trim() -cnotmatch '^(\d+)\.(\d+)\.(\d+)(?:[-+][A-Za-z0-9.-]+)?$'){throw 'Chocolatey-Version nicht unterstützt / Unsupported Chocolatey version.'}
 $major=[int]$Matches[1];if($major -lt 1 -or $major -ge 3){throw 'Nur Chocolatey CLI 1.x und 2.x werden unterstützt / Only Chocolatey CLI 1.x and 2.x are supported.'}
 return $major
}
function Get-TGFChocolateyPackageState {param($Manager,[string]$Id,[int]$Major)
 if($Id -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,99}$' -or $Id -imatch '\.config$'){throw 'Ungültige Paketkennung / Invalid package ID.'}
 $args=@('list',$Id,'--exact','--limit-output','--no-progress');if($Major -eq 1){$args+='--local-only'}
 $r=Invoke-TGFChocolateyProcess $Manager $args
 if($r.ExitCode -ne 0){throw 'Installationsbestand nicht lesbar / Local package inventory failed.'}
 $found=@();foreach($line in ($r.Output -split "`r?`n")){
  if([string]::IsNullOrWhiteSpace($line)){continue}
  if($line -cnotmatch '^([A-Za-z0-9][A-Za-z0-9._-]{0,99})\|([A-Za-z0-9][A-Za-z0-9.+_-]{0,99})$'){throw 'Nicht eindeutige Chocolatey-Ausgabe / Unrecognized Chocolatey inventory output.'}
  if($Matches[1] -ine $Id){throw 'Unerwartete Paketkennung im Bestand / Unexpected package in inventory.'};$found+= $Matches[2]
 }
 if($found.Count -gt 1){throw 'Mehrere Paketversionen erkannt / Multiple package versions detected.'}
 return @{Installed=($found.Count -eq 1);Version=$(if($found.Count){$found[0]}else{''})}
}
function ConvertFrom-TGFChocolateySelection {param([string]$Json,[hashtable]$Catalog)
 if($Json.Length -gt 1MB){throw 'Datei zu groß / File too large.'};$data=$Json|ConvertFrom-Json -ErrorAction Stop
 if($data.format -cne 'tgf-chocolatey-selection-v1' -or $data.packages -isnot [array] -or $data.packages.Count -gt 500 -or @($data.PSObject.Properties.Name|Where-Object {$_ -cnotin @('format','packages')}).Count){throw 'Ungültige Auswahldatei / Invalid selection file.'}
 $seen=@{};foreach($id in $data.packages){if($id -isnot [string] -or !$Catalog.ContainsKey($id) -or $seen.ContainsKey($id)){throw 'Unbekannte oder doppelte Auswahl / Unknown or duplicate selection.'};$seen[$id]=$true;[string]$Catalog[$id].winget}
}
function ConvertTo-TGFChocolateySelection {param([string[]]$Ids,[hashtable]$Catalog)
 $seen=@{};foreach($id in $Ids){if(!$Catalog.ContainsKey($id) -or $seen.ContainsKey($id)){throw 'Unbekannte oder doppelte Auswahl / Unknown or duplicate selection.'};$seen[$id]=$true}
 return (@{format='tgf-chocolatey-selection-v1';packages=@($Ids)}|ConvertTo-Json -Depth 4)
}
function Get-TGFChocolateyPlan {param([string[]]$Ids,[ValidateSet('install','upgrade','uninstall')][string]$Action,[hashtable]$Catalog)
 if(!$Ids.Count -or $Ids.Count -gt 222){throw 'Auswahl leer oder zu groß / Selection empty or too large.'}
 $seen=@{};$rows=@();foreach($winget in $Ids){if(!$Catalog.ContainsKey($winget)){throw 'Unbekannte Auswahl / Unknown selection.'};$app=$Catalog[$winget]
  foreach($id in $app.packages){if(!$seen.ContainsKey($id)){$seen[$id]=$true;$rows+=[pscustomobject]@{Id=$id;App=$app.name;Winget=$app.winget;Action=$Action;Source=$script:TGFChocoSource}}}
 }
 return $rows
}
function Invoke-TGFChocolateyItem {param($Manager,[int]$Major,$Item,[hashtable]$Catalog,[switch]$Confirmed)
 try{
  if(!$Confirmed){throw 'Bestätigung erforderlich / Confirmation required.'}
  $trusted=Get-TGFChocolateyCatalog
  if($Item.Action -cnotin @('install','upgrade','uninstall') -or !$trusted.ContainsKey($Item.Winget) -or $Item.Id -cnotin @($trusted[$Item.Winget].packages)){throw 'Paket nicht im festen Plan / Package not in fixed plan.'}
  $currentManager=Get-TGFChocolateyManager
  if($currentManager.Path -cne $Manager.Path -or $currentManager.Hash -cne $Manager.Hash){throw 'Chocolatey-Programm wurde geändert / Chocolatey executable changed.'}
  $before=Get-TGFChocolateyPackageState $Manager $Item.Id $Major
  if($Item.Action -eq 'install' -and $before.Installed){return @{Success=$true;Changed=$false;Message='Bereits installiert / Already installed.'}}
  if($Item.Action -in @('upgrade','uninstall') -and !$before.Installed){return @{Success=$true;Changed=$false;Message='Nicht im Chocolatey-Bestand / Not in Chocolatey inventory.'}}
  $args=@($Item.Action,$Item.Id,'--yes','--no-progress','--limit-output','--execution-timeout=900')
  if($Item.Action -ne 'uninstall'){$args+=@(('--source='+$script:TGFChocoSource),'--require-checksums')}
  $r=Invoke-TGFChocolateyProcess $Manager $args 960
  if($r.ExitCode -notin @(0,3010)){throw ('Chocolatey Exit '+$r.ExitCode+': '+$r.Error)}
  $after=Get-TGFChocolateyPackageState $Manager $Item.Id $Major
  if(($Item.Action -eq 'uninstall' -and $after.Installed) -or ($Item.Action -ne 'uninstall' -and !$after.Installed)){throw 'Zielzustand im Chocolatey-Bestand nicht bestätigt / Target state not confirmed in Chocolatey inventory.'}
  $changed=if($Item.Action -eq 'upgrade'){$after.Version -cne $before.Version}else{$true}
  $msg=if($Item.Action -eq 'uninstall'){'Aus Chocolatey-Bestand entfernt; tatsächliche Deinstallation separat prüfen. / Removed from Chocolatey inventory; verify actual uninstall separately.'}else{('Chocolatey-Bestand: '+$after.Version+' / Chocolatey inventory: '+$after.Version)}
  if($r.ExitCode -eq 3010){$msg+=' Windows-Neustart angefordert; TGF startet nicht neu. / Windows restart requested; TGF will not restart.'}
  return @{Success=$true;Changed=$changed;Message=$msg;Before=$before;After=$after;RestartNeeded=($r.ExitCode -eq 3010)}
 }catch{return @{Success=$false;Changed=$null;Message=$_.Exception.Message}}
}
