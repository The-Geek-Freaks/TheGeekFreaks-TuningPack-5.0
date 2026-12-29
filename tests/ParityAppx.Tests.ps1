#Requires -Version 5.1
# In-memory mocks only. Never invoke actual AppX or Windows commands.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ParityAppx.ps1')
$defs=@(Get-TGFParityAppx)
if($defs.Count -ne 34 -or @($defs|Where-Object {$_.Options.Count -ne 3 -or $_.CanUndo -or $_.Risk -ne 'Hoch'}).Count){throw 'Expected 34 guarded actions'}
$script:writes=0;$script:saves=0;$script:scope=''
$script:target=[pscustomobject]@{Name='Microsoft.BingNews';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.BingNews_1.2.3.4_x64__8wekyb3d8bbwe';Version=[version]'1.2.3.4';Dependencies=@()}
$script:registered=@($script:target)
$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.BingNews';PackageName='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Version=[version]'1.2.3.4'})
function Get-TGFParityRegistered {param($Scope) $script:scope=$Scope;return $script:registered}
function Get-TGFParityProvisioned {return $script:provisioned}
function Assert-TGFWriteAccess {}
function Save-TGFParityAppxReceipt {param($Plan) $script:saves++;if(!$Plan.Targets.Count){throw 'Empty save'};return 'memory.json'}
function Remove-AppxPackage {param($Package,[switch]$AllUsers,$ErrorAction) $script:writes++;$script:removedAll=[bool]$AllUsers;$script:registered=@()}
function Remove-AppxProvisionedPackage {param([switch]$Online,$PackageName,$ErrorAction) $script:writes++;$script:provisioned=@()}
$key='WPFAppxMicrosoft_BingNews'
$absent=Invoke-TGFParityAppx -Key 'WPFAppxMicrosoft_ZuneVideo' -Option 'Aktuelles Konto' -Action Preview
if(!$absent.Success -or $absent.CanApply -ne $false){throw 'Absent package offered for removal'}
$script:target.IsBundle=$true
$script:target.PackageFullName='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe'
if(!(Invoke-TGFParityAppx -Key $key -Action Preview -Option 'Aktuelles Konto').Success){throw 'Bundle identity'}
$script:target.IsBundle=$false
$script:target.PackageFullName='Microsoft.BingNews_1.2.3.4_x64__8wekyb3d8bbwe'
$r=Invoke-TGFParityAppx -Key $key -Action Preview -Option 'Aktuelles Konto'
if(!$r.Success -or $r.Changed -or $script:writes -or $r.Message -notmatch 'keine Sicherung der App-Daten'){throw 'Preview'}
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Aktuelles Konto'
if($r.Success -or $script:writes -or $script:saves){throw 'Confirmation gate'}
$r=Invoke-TGFParityAppx -Key 'WPFAppxUnknown' -Action Apply -Confirmed
if($r.Success -or $script:writes){throw 'Unknown key'}
foreach($opt in 'Aktuelles Konto','Alle Konten','Bereitstellung'){
 $script:registered=@($script:target);$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.BingNews';PackageName='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Version=[version]'1.2.3.4'});$script:removedAll=$false
 $r=Invoke-TGFParityAppx -Key $key -Action Apply -Option $opt -Confirmed
 if(!$r.Success -or !$r.Changed -or $r.Message -notmatch 'Inventar gesichert'){throw "Guarded operation $opt failed $($r.Message)"}
 if($opt -eq 'Alle Konten' -and !$script:removedAll){throw 'All-users flag missing'}
}
$writes=$script:writes
$script:registered=@($script:target);$script:target.PublisherId='foreign'
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Alle Konten' -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'Foreign publisher accepted'}
$script:target.PublisherId='8wekyb3d8bbwe'
foreach($signature in 'Developer','None',''){
 $script:target.SignatureKind=$signature
 $r=Invoke-TGFParityAppx -Key $key -Action Apply -Confirmed
 if($r.Success -or $script:writes -ne $writes){throw "Invalid signature $signature"}
}
$script:target.SignatureKind='Store';$script:target.NonRemovable=$true
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'NonRemovable accepted'}
$script:target.NonRemovable=$false
$script:registered=@($script:target,[pscustomobject]@{Name='Dependent';Dependencies=@([pscustomobject]@{PackageFullName=$script:target.PackageFullName})})
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'Dependency accepted'}
$script:registered=@($script:target)
$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.BingNews';PackageName='Microsoft.BingNews_2.0.0.0_neutral_~_8wekyb3d8bbwe';Version=[version]'2.0.0.0'})
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Bereitstellung' -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'Unverified provisioned version accepted'}
$r=Invoke-TGFParityAppx -Key $key -Action Undo -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'False undo'}
'PASS 34 descriptors, confirmation, mock 3 scopes, readback, publisher, signature, NonRemovable, dependencies and version'

# Every allowlisted key resolves to its exact mock package identity without writes.
foreach($entry in @(Get-TGFParityAppxDefinitions)){
 $fake=[pscustomobject]@{Name=$entry.id;PublisherId=$entry.publisher;IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName=($entry.id+'_1.2.3.4_x64__'+$entry.publisher);Version=[version]'1.2.3.4';Dependencies=@()}
 $script:registered=@($fake)
 $before=$script:writes
 $preview=Invoke-TGFParityAppx -Key $entry.key -Action Preview -Option 'Aktuelles Konto'
 if(!$preview.Success -or $preview.Changed -or $script:writes -ne $before -or $preview.Message -notmatch [regex]::Escape($fake.PackageFullName)){throw "Per-key preview failed $($entry.key)"}
}
# Changed=true on an attempted mutation with ambiguous failure, keeping the receipt.
$script:registered=@($script:target)
function Remove-AppxPackage {param($Package,[switch]$AllUsers,$ErrorAction) throw 'Simulated error after mutation may have occurred'}
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Aktuelles Konto' -Confirmed
if($r.Success -or !$r.Changed -or $r.Message -notmatch 'teilweise verändert' -or $r.Message -notmatch 'memory.json'){throw 'Ambiguous mutation incorrectly claimed no change'}
'PASS all 34 exact identity previews and ambiguous mutation reporting'
