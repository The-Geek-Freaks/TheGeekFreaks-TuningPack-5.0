#Requires -Version 5.1
# Simulated Microsoft.WinGet.Client objects, no host inventory or external calls.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AppInventory.ps1')
$catalog=@{
 'Vendor.App'=[pscustomobject]@{Id='Vendor.App';Name='A';Source='winget'}
 'Vendor.Missing'=[pscustomobject]@{Id='Vendor.Missing';Name='B';Source='winget'}
 'Vendor.Duplicate'=[pscustomobject]@{Id='Vendor.Duplicate';Name='D';Source='winget'}
 'Vendor.NoSource'=[pscustomobject]@{Id='Vendor.NoSource';Name='E';Source='winget'}
 '9NT1R1C2HH7J'=[pscustomobject]@{Id='9NT1R1C2HH7J';Name='Store';Source='msstore'}
}
$sample=@(
 [pscustomobject]@{Id='Vendor.App';Source='winget';InstalledVersion='1.2.3';IsUpdateAvailable=$true}
 [pscustomobject]@{Id='Vendor.Duplicate';Source='winget';InstalledVersion='1.0';IsUpdateAvailable=$false}
 [pscustomobject]@{Id='Vendor.Duplicate';Source='winget';InstalledVersion='2.0';IsUpdateAvailable=$false}
 [pscustomobject]@{Id='Vendor.NoSource';Source=$null;InstalledVersion='1.0';IsUpdateAvailable=$false}
 [pscustomobject]@{Id='9NT1R1C2HH7J';Source='winget';InstalledVersion='1.0';IsUpdateAvailable=$false}
 [pscustomobject]@{Id='Unlisted.App';Source='winget';InstalledVersion='1.0';IsUpdateAvailable=$true}
)
$r=ConvertTo-TGFAppInventory -Packages $sample -Catalog $catalog
if($r['Vendor.App'].Status -ne 'Update verfügbar' -or $r['Vendor.App'].Version -ne '1.2.3' -or -not $r['Vendor.App'].Installed){throw 'Installed update not classified'}
if($r['Vendor.Missing'].Status -ne 'Nicht erkannt' -or $r['Vendor.Missing'].Installed){throw 'Not-found incorrectly classified'}
foreach($id in 'Vendor.Duplicate','Vendor.NoSource','9NT1R1C2HH7J'){if($r[$id].Status -ne 'Unbekannt' -or $r[$id].Installed){throw "Ambiguous or wrong source accepted $id"}}
$sample=@([pscustomobject]@{Id='Vendor.App';Source='winget';InstalledVersion='1.2.3';IsUpdateAvailable=$null})
$r=ConvertTo-TGFAppInventory $sample $catalog
if($r['Vendor.App'].Status -ne 'Update unbekannt' -or -not $r['Vendor.App'].Installed){throw 'Unknown update status lost'}
if(-not (Test-TGFAppQueueRemoval -Ids @('Vendor.App') -Inventory $r -Catalog $catalog)){throw 'Known install refused'}
foreach($id in 'Vendor.Missing','9NT1R1C2HH7J'){
 $rejected=$false;try {Test-TGFAppQueueRemoval -Ids @($id) -Inventory $r -Catalog $catalog}catch{$rejected=$true}
 if(-not $rejected){throw "Unverified removal accepted $id"}
}
$rejected=$false;try {Test-TGFAppQueueRemoval -Ids @('Vendor.App') -Inventory $r -Catalog $catalog -Scope machine}catch{$rejected=$true}
if(-not $rejected){throw 'Removal scope accepted'}
. (Join-Path $PSScriptRoot '..\src\core\AppQueue.ps1')
foreach($id in '7zip.7zip','9NT1R1C2HH7J'){
 $c=Get-TGFQueueCatalog;$args=@(Get-TGFQueueArguments -Id $id -Action uninstall -Scope default -Catalog $c)
 $expected=if($id -eq '7zip.7zip'){'winget'}else{'msstore'}
 if(($args -join ' ') -ne "uninstall --id $id --exact --source $expected"){throw 'Wrong uninstaller source'}
}
'PASS structured inventory, source and duplicates, unknown statuses, removal guard and exact arguments'

$good='{"Sources":[{"SourceDetails":{"Name":"winget"},"Packages":[{"PackageIdentifier":"Vendor.App","Version":"1.2.3"},{"PackageIdentifier":"Unknown.X","Version":"9.0"}]}]}'
$x=ConvertFrom-TGFWinGetExport -Json $good -ExpectedSource winget
if(-not $x.Verified -or $x.Packages.Count -ne 2 -or $x.Packages[0].Source -ne 'winget' -or $x.Packages[0].InstalledVersion -ne '1.2.3' -or $null -ne $x.Packages[0].IsUpdateAvailable){throw 'Structured WinGet export parsed incorrectly'}
$x=ConvertFrom-TGFWinGetExport -Json $good -ExpectedSource msstore
if($x.Verified -or $x.Packages.Count){throw 'Wrong source accepted'}
foreach($bad in @(
 '{"Sources":[{"SourceDetails":{"Name":"winget"},"Packages":[{"PackageIdentifier":"Vendor.App --force"}]}]}',
 '{"Sources":[{"SourceDetails":{"Name":"winget"},"Packages":[{"PackageIdentifier":"Vendor.App","Version":{}}]}]}',
 '{"Sources":[{"SourceDetails":{"Name":"winget"},"Packages":[]},{"SourceDetails":{"Name":"winget"},"Packages":[]}]}'
)){
 $reject=$false;try {ConvertFrom-TGFWinGetExport $bad winget}catch{$reject=$true}
 if(-not $reject){throw 'Invalid export accepted'}
}
function Invoke-TGFWinGetExport {param($Source)
 if($Source -eq 'winget'){return (ConvertFrom-TGFWinGetExport -Json $good -ExpectedSource winget)}
 throw 'Simulated msstore failure'
}
$fast=Get-TGFAppInventoryFast -Catalog $catalog
if(-not $fast.Sources.winget -or $fast.Sources.msstore -or
   $fast.Items['Vendor.App'].Status -ne 'Update unbekannt' -or
   $fast.Items['Vendor.Missing'].Status -ne 'Nicht erkannt' -or
   $fast.Items['9NT1R1C2HH7J'].Status -ne 'Unbekannt'){throw 'Per-source fallback status incorrect'}
function Invoke-TGFWinGetExport {param($Source) throw 'TGF-SCRATCH-RETAINED: simulated cleanup failure'}
$reject=$false;try {Get-TGFAppInventoryFast -Catalog $catalog}catch{$reject=$_.Exception.Message -like 'TGF-SCRATCH-RETAINED:*'}
if(-not $reject){throw 'Cleanup failure was swallowed'}
'PASS structured WinGet export, provenance, source failure, unknown update and cleanup error'

$unversioned=ConvertTo-TGFAppInventory -Packages @([pscustomobject]@{Id='Vendor.App';Source='winget';InstalledVersion='Unknown';IsUpdateAvailable=$false}) -Catalog $catalog
if(-not $unversioned['Vendor.App'].Installed -or $unversioned['Vendor.App'].Status -ne 'Version unbekannt' -or $unversioned['Vendor.App'].Version -ne 'Unbekannt'){throw 'Unknown installed version misclassified'}
$reject=$false;try {Test-TGFAppQueueRemoval -Ids @('Vendor.App') -Inventory $unversioned -Catalog $catalog}catch{$reject=$true}
if(-not $reject){throw 'Unknown version accepted for uninstall'}
'PASS unknown installed version and uninstall guard'
