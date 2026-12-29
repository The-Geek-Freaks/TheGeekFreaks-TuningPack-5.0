#Requires -Version 5.1
# All package actions are mocked. No real process runs.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AppQueue.ps1')
$c=Get-TGFQueueCatalog
if(-not $c.ContainsKey('7zip.7zip')){throw 'Existing catalog missing 7zip'}
$one=@(ConvertFrom-TGFAppQueueJson -Json '{"format":"tgf-apps-v1","packages":["7zip.7zip"]}' -Catalog $c)
if($one.Count -ne 1 -or $one[0] -ne '7zip.7zip'){throw 'Known import failed'}
foreach($json in @('{"format":"tgf-apps-v1","packages":["Unknown.Bad"]}','{"format":"tgf-apps-v1","packages":["7zip.7zip","7zip.7zip"]}','{"format":"tgf-apps-v1","packages":["7zip.7zip"],"command":"malicious"}','{"format":"x","packages":["7zip.7zip"]}')){
 $failed=$false;try{$null=ConvertFrom-TGFAppQueueJson -Json $json -Catalog $c}catch{$failed=$true}
 if(!$failed){throw 'Invalid import accepted'}
}
$argsList=@(Get-TGFQueueArguments -Id '7zip.7zip' -Action install -Scope machine -Catalog $c)
if(($argsList -join ' ') -ne 'install --id 7zip.7zip --exact --source winget --scope machine'){throw 'Wrong arguments'}
if(($argsList -join ' ') -match 'accept|override|force'){throw 'Unexpected flags'}
$versions=@(ConvertFrom-TGFWinGetVersions "Found 7-Zip`r`nVersion`r`n-------`r`n24.09`r`n23.01-beta`r`n")
if($versions.Count -ne 2 -or $versions[0] -ne '24.09' -or $versions[1] -ne '23.01-beta'){throw 'Version parsing failed'}
$argsList=@(Get-TGFQueueArguments -Id '7zip.7zip' -Action install -Scope machine -Catalog $c -Version $versions[1])
if(($argsList -join ' ') -ne 'install --id 7zip.7zip --exact --source winget --scope machine --version 23.01-beta'){throw 'Version arguments failed'}
foreach($bad in @('1.0 --force','1.0;cmd','--override','1.0"')){$blocked=$false;try{$null=Get-TGFQueueArguments -Id '7zip.7zip' -Action install -Scope default -Catalog $c -Version $bad}catch{$blocked=$true};if(-not $blocked){throw 'Unsafe version accepted'}}
foreach($action in 'upgrade','uninstall'){$blocked=$false;try{$null=Get-TGFQueueArguments -Id '7zip.7zip' -Action $action -Scope default -Catalog $c -Version '1.0'}catch{$blocked=$true};if(-not $blocked){throw 'Version accepted for wrong action'}}
$blocked=$false;try{$null=Get-TGFQueueArguments -Id '9NT1R1C2HH7J' -Action install -Scope default -Catalog $c -Version '1.0'}catch{$blocked=$true};if(-not $blocked){throw 'Store version accepted'}
$blocked=$false;try{$null=ConvertFrom-TGFWinGetVersions "Version`n-------`n1.2 --force"}catch{$blocked=$true};if(-not $blocked){throw 'Invalid version row accepted'}
$script:invocations=0
function Get-TGFParityWinGet {'C:\Mock\winget.exe'}
function Start-Process {
 param($FilePath,$ArgumentList,[switch]$PassThru,[switch]$Wait,$ErrorAction)
 $script:invocations++
 $script:lastArgs=@($ArgumentList)
 $p=[pscustomobject]@{ExitCode=if($script:invocations -eq 1){0}else{10}}
 $p|Add-Member ScriptMethod WaitForExit {}
 $p|Add-Member ScriptMethod Dispose {}
 return $p
}
$sync=[hashtable]::Synchronized(@{CancelRequested=$false;Results=[Collections.Queue]::Synchronized([Collections.Queue]::new())})
$ids=@($c.Keys|Where-Object {$c[$_].Source -eq 'winget'}|Sort-Object|Select-Object -First 2)
Start-TGFAppQueue -Ids $ids -Action upgrade -Scope user -Sync $sync
$first=$sync.Results.Dequeue();$second=$sync.Results.Dequeue()
if($first.Status -ne 'Erfolgreich' -or $second.Status -notlike 'Fehler (10)*' -or $sync.Current -ne 2){throw 'Queue results incorrect'}
$syncArgs=[hashtable]::Synchronized(@{CancelRequested=$false;Results=[Collections.Queue]::Synchronized([Collections.Queue]::new())})
Start-TGFAppQueue -Ids @($ids[0]) -Action upgrade -Scope default -Sync $syncArgs -Unattended
if($script:lastArgs -contains '--no-upgrade'){throw 'Upgrade received install-only flag'}
Start-TGFAppQueue -Ids @($ids[0]) -Action install -Scope default -Sync $syncArgs -Unattended
if($script:lastArgs -notcontains '--no-upgrade'){throw 'Unattended install missing no-upgrade'}
& {
 $script:queueCode=0
 function Start-Process {
  param($FilePath,$ArgumentList,[switch]$PassThru,$ErrorAction)
  $p=[pscustomobject]@{ExitCode=$script:queueCode}
  $p|Add-Member ScriptMethod WaitForExit {}
  $p|Add-Member ScriptMethod Dispose {}
  return $p
 }
 function Test-TGFQueueInstalled {param($Command,$Id,$Source) return $script:queueFound}
 foreach($case in @(@(0,$true,'Installiert'),@(0,$false,'WinGet meldet'),@(-1978335135,$true,'Bereits installiert'),@(-1978335135,$false,'WinGet meldet'),@(-2145844746,$false,'Fehler'))){
  $script:queueCode=$case[0];$script:queueFound=$case[1]
  $s=@{Results=[Collections.Queue]::new()}
  Start-TGFAppQueue -Ids @('7zip.7zip') -Action install -Scope default -Sync $s
  $item=$s.Results.Dequeue()
  if($item.Status -notlike ($case[2]+'*') -or $item.ExitCode -ne $case[0] -or $item.InventoryConfirmed -ne $case[1]){throw "Queue evidence mismatch $($item.Status)"}
 }
 function Get-TGFTorPortableEvidence { [pscustomobject]@{Path='C:\Mock\Tor Browser';Version='16.0.4'} }
 $script:queueCode=0;$script:queueFound=$false;$s=@{Results=[Collections.Queue]::new()}
 Start-TGFAppQueue -Ids @('TorProject.TorBrowser') -Action install -Scope default -Sync $s
 $item=$s.Results.Dequeue()
 if($item.InventoryConfirmed -or !$item.PortableFilesFound -or $item.Status -notmatch 'Dateien im Standardordner gefunden' -or $item.Status -notmatch 'Echtheit und Funktion nicht geprüft'){throw 'Portable evidence incorrectly claimed as verified installation'}
 foreach($errorCode in -1978335215,-2145844844,-2145844746,-1978335167,-1978335162){if([string]::IsNullOrWhiteSpace((Get-TGFQueueExitStatus $errorCode))){throw 'Missing actionable error'}}
}
$script:invocations=2
$sync.CancelRequested=$true
Start-TGFAppQueue -Ids $ids -Action install -Scope default -Sync $sync
if($script:invocations -ne 2){throw 'Cancellation failed'}
. (Join-Path $PSScriptRoot '..\src\gui\AppQueueView.ps1')
if(-not (Show-TGFAppQueue -SelfTest).Success){throw 'WPF failed'}
'PASS catalog, imports, argument allowlist, result and cancellation, WPF'

foreach($id in '9NT1R1C2HH7J','9NKSQGP7F2NH') {
 if(-not $c.ContainsKey($id) -or $c[$id].Source -cne 'msstore'){throw 'Verified Store entry missing'}
 foreach($action in 'install','upgrade'){
  $argsList=@(Get-TGFQueueArguments -Id $id -Action $action -Scope default -Catalog $c)
  if(($argsList -join ' ') -ne "$action --id $id --exact --source msstore"){throw 'Store source wrong'}
 }
 foreach($scope in 'user','machine'){
  $failed=$false;try {Get-TGFQueueArguments -Id $id -Action install -Scope $scope -Catalog $c}catch{$failed=$true}
  if(-not $failed){throw 'Store scope not rejected'}
 }
}
$storeList=@(ConvertFrom-TGFAppQueueJson -Json '{"format":"tgf-apps-v1","packages":["9NT1R1C2HH7J","9NKSQGP7F2NH"]}' -Catalog $c)
if($storeList.Count -ne 2){throw 'Store IDs missing in queue import'}
$failed=$false;try {ConvertFrom-TGFAppQueueJson -Json '{"format":"tgf-apps-v1","packages":["9FAKE0000000"]}' -Catalog $c}catch{$failed=$true};if(-not $failed){throw 'Unlisted Store ID accepted'}
$fake=@{'FAKE.ID'=[pscustomobject]@{Id='FAKE.ID';Source='msstore'}}
$failed=$false;try {Get-TGFQueueArguments -Id 'FAKE.ID' -Action install -Scope default -Catalog $fake}catch{$failed=$true};if(-not $failed){throw 'Unlisted Store source accepted'}
$fake=@{'9NT1R1C2HH7J'=[pscustomobject]@{Id='9NT1R1C2HH7J';Source='winget'}}
$failed=$false;try {Get-TGFQueueArguments -Id '9NT1R1C2HH7J' -Action install -Scope default -Catalog $fake}catch{$failed=$true};if(-not $failed){throw 'Store ID mapped to community source'}
'PASS verified Store IDs, source, scope, queue import and unknown rejection'

if(-not $c.ContainsKey('Tonec.InternetDownloadManager')){throw 'Historical ID must remain importable'}
foreach($action in 'install','upgrade'){$argsList=@(Get-TGFQueueArguments -Id 'Tonec.InternetDownloadManager' -Action $action -Scope default -Catalog $c);if(($argsList -join ' ') -ne "$action --id Tonec.InternetDownloadManager --exact --source winget"){throw 'Historical ID not passed to WinGet'}}
$legacy=@(ConvertFrom-TGFAppQueueJson -Json '{"format":"tgf-apps-v1","packages":["Tonec.InternetDownloadManager"]}' -Catalog $c)
if($legacy.Count -ne 1 -or $legacy[0] -ne 'Tonec.InternetDownloadManager'){throw 'Legacy import lost'}
$uninstall=@(Get-TGFQueueArguments -Id 'Tonec.InternetDownloadManager' -Action uninstall -Scope default -Catalog $c)
if(($uninstall -join ' ') -ne 'uninstall --id Tonec.InternetDownloadManager --exact --source winget'){throw 'Legacy uninstall mapping changed'}
foreach($case in @(@(-1978335107,'Computer'),@(-1978335137,'Installationsort'),@(-1978335167,'Paketbedingungen'),@(-2145844844,'404'),@(-1978335212,'nicht gefunden'))){if((Get-TGFQueueExitStatus $case[0]) -notlike "*$($case[1])*"){throw "Wrong WinGet code $($case[0])"}}
$location=@(Get-TGFQueueArguments -Id '7zip.7zip' -Action install -Scope machine -Catalog $c -Location $env:TEMP)
if($location[-2] -ne '--location' -or $location[-1] -ne ('"'+(Get-Item -LiteralPath $env:TEMP).FullName.TrimEnd('\')+'"')){throw 'Wrong location quoting'}
foreach($bad in @('relative\path','C:\path" --source msstore')){$blocked=$false;try{$null=Get-TGFQueueArguments -Id '7zip.7zip' -Action install -Scope default -Catalog $c -Location $bad}catch{$blocked=$true};if(-not $blocked){throw 'Unsafe location accepted'}}

& {
 function Get-Content {param($LiteralPath,$Encoding,[switch]$Raw,$ErrorAction)
   '{"apps":[{"key":"WPFInstallchatgpt","id":"9NT1R1C2HH7J","name":"ChatGPT Desktop","group":"Development","source":"msstore"}]}'
 }
 $rejected=$false;try {Get-TGFImportedAppMap}catch{$rejected=$true}
 if(-not $rejected){throw 'Missing official Store mapping accepted'}
}
'PASS missing Store ID fails closed'

$sync=[hashtable]::Synchronized(@{CancelRequested=$false;Results=[Collections.Queue]::Synchronized([Collections.Queue]::new())})
$prior=$script:invocations
$rejected=$false;try {Start-TGFAppQueue -Ids @('7zip.7zip') -Action uninstall -Scope default -Sync $sync}catch{$rejected=$true}
if(-not $rejected -or $script:invocations -ne $prior){throw 'Uninstall without inventory must fail before process start'}
$inventory=ConvertTo-TGFAppInventory -Packages @([pscustomobject]@{Id='7zip.7zip';Source='winget';InstalledVersion='24.01';IsUpdateAvailable=$false}) -Catalog $c
Start-TGFAppQueue -Ids @('7zip.7zip') -Action uninstall -Scope default -Sync $sync -Inventory $inventory
if($script:invocations -ne $prior+1 -or ($script:lastArgs -join ' ') -ne 'uninstall --id 7zip.7zip --exact --source winget'){throw 'Confirmed uninstall command mismatch'}
$prior=$script:invocations
$rejected=$false;try {Start-TGFAppQueue -Ids @('7zip.7zip') -Action uninstall -Scope default -Sync $sync -Inventory $inventory -Unattended}catch{$rejected=$true}
if(-not $rejected -or $script:invocations -ne $prior){throw 'Unattended uninstall accepted'}
'PASS confirmed exact uninstall and missing inventory guard'

$view=[IO.File]::ReadAllText((Resolve-Path (Join-Path $PSScriptRoot '..\src\gui\AppQueueView.ps1')))
if($view -match 'Add_ContentRendered|AutoStarted' -or $view -notmatch 'Bestand lesen' -or $view -notmatch 'kann Paketquellen kontaktieren'){throw 'Inventory must require an explicit click with source-contact notice'}
'PASS explicit offline inventory trigger and source notice'

$presets=@(Get-TGFAppPresets -Catalog $c)
if($presets.Count -ne 7 -or @($presets.Id|Sort-Object -Unique).Count -ne 7){throw 'Seven unique curated profiles required'}
$base=$presets|Where-Object Id -eq 'Base'
if($base.Packages -notcontains '7zip.7zip'){throw 'Base profile missing 7zip'}
$inventory=@{
 '7zip.7zip'=[pscustomobject]@{Installed=$true;Source='winget';Status='Installiert';Version='24.01'}
 'voidtools.Everything'=[pscustomobject]@{Installed=$true;Source='other';Status='Installiert';Version='1.0'}
}
$rows=@(Get-TGFAppPresetPreview -Preset $base -Catalog $c -Inventory $inventory -SkipInstalled)
if($rows.Count -ne $base.Packages.Count -or @($rows|Where-Object {$_.Id -eq '7zip.7zip' -and -not $_.Included}).Count -ne 1 -or
   @($rows|Where-Object {$_.Id -eq 'voidtools.Everything' -and $_.Status -eq 'Unbekannt' -and $_.Included}).Count -ne 1){throw 'Skip installed or source uncertainty incorrect'}
$noInventory=@(Get-TGFAppPresetPreview -Preset $base -Catalog $c -SkipInstalled)
if(@($noInventory|Where-Object {-not $_.Included -or $_.Status -ne 'Unbekannt'}).Count){throw 'Missing inventory treated as absent'}
$added=@(Merge-TGFAppPresetSelection -Selection @('Mozilla.Firefox') -Rows $rows -Mode Add -Catalog $c)
$replaced=@(Merge-TGFAppPresetSelection -Selection @('Mozilla.Firefox') -Rows $rows -Mode Replace -Catalog $c)
if($added -notcontains 'Mozilla.Firefox' -or $added -contains '7zip.7zip' -or $replaced -contains 'Mozilla.Firefox' -or
   $replaced -notcontains 'voidtools.Everything'){throw 'Add or replace selection incorrect'}
foreach($bad in @(
 '{"schema":"tgf-app-presets-v1","presets":[{"id":"x","name":"x","description":"x","packages":["Unknown.Bad"]}]}',
 '{"schema":"tgf-app-presets-v1","presets":[{"id":"x","name":"x","description":"x","packages":["7zip.7zip","7zip.7zip"]}]}',
 '{"schema":"tgf-app-presets-v1","presets":[{"id":"x","name":"x","description":"x","packages":["7zip.7zip"],"command":"remove"}]}',
 '{"schema":"other","presets":[]}'
)){
 $rejected=$false;try {ConvertFrom-TGFAppPresets -Json $bad -Catalog $c}catch{$rejected=$true}
 if(-not $rejected){throw 'Invalid profile accepted'}
}
$rejected=$false
try {Merge-TGFAppPresetSelection -Selection @() -Rows @([pscustomobject]@{Id='Unknown.Bad';Included=$true}) -Mode Replace -Catalog $c}catch{$rejected=$true}
if(-not $rejected){throw 'Unknown merged ID accepted'}
'PASS curated profiles, schema validation, selection add/replace and inventory-dependent skip'
$runOrder=@('7zip.7zip','Guru3D.Afterburner','Mozilla.Firefox','Microsoft.VCRedist.2015+.x86')
$ordered=@(Get-TGFQueueOrder -Ids $runOrder -Action install)
if(($ordered -join ',') -cne '7zip.7zip,Microsoft.VCRedist.2015+.x86,Guru3D.Afterburner,Mozilla.Firefox'){throw 'Visual C++ runtime must precede Afterburner when selected'}
if(@(Get-TGFQueueOrder -Ids @('Guru3D.Afterburner') -Action install).Count -ne 1){throw 'Unrequested dependency added'}
foreach($a in 'upgrade','uninstall'){if((@(Get-TGFQueueOrder -Ids $runOrder -Action $a) -join ',') -cne ($runOrder -join ',')){throw 'Non-install order changed'}}
'PASS selected runtime before Afterburner without changing the selection'
