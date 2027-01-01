#Requires -Version 5.1
# In-memory mocks only. Never invoke actual AppX or Windows commands.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\ParityAppx.ps1')
$realUndoCheck=${function:Get-TGFParityAppxUndoCheck}
$realProvisionCheck=${function:Get-TGFParityProvisionUndoCheck}
$defs=@(Get-TGFParityAppx)
if($defs.Count -ne 34 -or @($defs|Where-Object {$_.Options.Count -ne 3 -or -not $_.CanUndo -or $_.Risk -ne 'Hoch'}).Count){throw 'Expected 34 guarded actions'}
$script:writes=0;$script:saves=0;$script:scope=''
$script:target=[pscustomobject]@{Name='Microsoft.BingNews';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.BingNews_1.2.3.4_x64__8wekyb3d8bbwe';Version=[version]'1.2.3.4';Dependencies=@()}
$script:registered=@($script:target)
$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.BingNews';PackageName='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Version=[version]'1.2.3.4'})
function Get-TGFParityRegistered {param($Scope) return $script:registered}
function Get-TGFParityProvisioned {return $script:provisioned}
function Assert-TGFWriteAccess {}
$script:undoRecord=$null
$script:provUndo=$null;$script:payloadValid=$true
function Read-TGFParityProvisionReceipt {param($Entry) if($script:provUndo.Key -ceq $Entry.key){return $script:provUndo};return $null}
function Write-TGFParityProvisionReceipt {param($Entry,$Record,[switch]$Update) $script:provUndo=[pscustomobject]@{};foreach($k in $Record.Keys){$script:provUndo|Add-Member NoteProperty $k $Record[$k]}}
function Remove-TGFParityProvisionReceipt {param($Entry) $script:provUndo=$null}
function Test-TGFParityProvisionPayload {param($Package) return [bool]$script:payloadValid}
function Invoke-TGFParityProvisionNative {param($Family) $script:nativeCalls++;if($script:nativeFail){throw 'simulated timeout'}; $script:provisioned=@([pscustomobject]@{DisplayName=$script:target.Name;PackageName=$script:provUndo.Package;Version=$script:target.Version})}
function Get-TGFParityAppxOwner {'S-1-5-21-123'}
function Read-TGFParityAppxUndo {param($Entry) if($script:undoRecord.Key -ceq $Entry.key){return $script:undoRecord};return $null}
function Write-TGFParityAppxUndo {param($Entry,$Record,[switch]$Commit) $script:undoRecord=[pscustomobject]@{};foreach($k in $Record.Keys){$script:undoRecord|Add-Member NoteProperty $k $Record[$k]}}
function Remove-TGFParityAppxUndo {param($Entry) $script:undoRecord=$null}
function Get-TGFParityAppxUndoCheck {param($Entry,$Record) return @{Available=($null -ne $Record -and $Record.State -eq 'removed' -and [bool]$script:staged);Reason='Kein bestätigter eigener Entfernungsbeleg vorhanden.'}}
function Add-AppxPackage {param([switch]$RegisterByFamilyName,$MainPackage,$ErrorAction) if($MainPackage -cne $script:target.PackageFullName){throw 'Bad family'};$script:registered=@($script:target)}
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
 $script:undoRecord=$null;$script:provUndo=$null;$script:registered=@($script:target);$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.BingNews';PackageName='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Version=[version]'1.2.3.4'});$script:removedAll=$false
 $r=Invoke-TGFParityAppx -Key $key -Action Apply -Option $opt -Confirmed
 if(!$r.Success -or !$r.Changed -or $r.Message -notmatch 'Inventar gesichert'){throw "Guarded operation $opt failed $($r.Message)"}
 if($opt -eq 'Alle Konten' -and !$script:removedAll){throw 'All-users flag missing'}
}
$writes=$script:writes
$script:registered=@($script:target);$script:target.PublisherId='foreign'
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Alle Konten' -Confirmed
if($r.Success -or $script:writes -ne $writes -or $r.Message -notmatch 'Herausgeber-ID'){throw 'Foreign publisher accepted or reason missing'}
$script:target.PublisherId='8wekyb3d8bbwe'
foreach($signature in 'Developer','None',''){
 $script:target.SignatureKind=$signature
 $r=Invoke-TGFParityAppx -Key $key -Action Apply -Confirmed
 if($r.Success -or $script:writes -ne $writes -or $r.Message -notmatch 'Signaturtyp'){throw "Invalid signature $signature"}
}
$script:target.SignatureKind='Store';$script:target.NonRemovable=$true
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Confirmed
if($r.Success -or $script:writes -ne $writes -or $r.Message -notmatch 'nicht entfernbar'){throw 'NonRemovable accepted or reason missing'}
$script:target.NonRemovable=$false
$script:target.PackageFullName='Microsoft.BingNews_wrong'
$r=Invoke-TGFParityAppx -Key $key -Action Preview
if($r.Success -or $r.Message -notmatch 'Paketname'){throw 'Invalid package identity accepted or reason missing'}
$script:target.PackageFullName='Microsoft.BingNews_1.2.3.4_x64__8wekyb3d8bbwe'
$script:registered=@($script:target,[pscustomobject]@{Name='Dependent';Dependencies=@([pscustomobject]@{PackageFullName=$script:target.PackageFullName})})
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'Dependency accepted'}
$script:registered=@($script:target)
$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.BingNews';PackageName='Microsoft.BingNews_2.0.0.0_neutral_~_8wekyb3d8bbwe';Version=[version]'2.0.0.0'})
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Bereitstellung' -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'Unverified provisioned version accepted'}
$script:undoRecord=$null;$r=Invoke-TGFParityAppx -Key $key -Action Undo -Confirmed
if($r.Success -or $script:writes -ne $writes){throw 'False undo'}
'PASS 34 descriptors, confirmation, mock 3 scopes, readback, publisher, signature, NonRemovable, dependencies and version'

# Every allowlisted key resolves to its exact mock package identity without writes.
foreach($entry in @(Get-TGFParityAppxDefinitions)){
 $fake=[pscustomobject]@{Name=$entry.id;PublisherId=$entry.publisher;IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName=($entry.id+'_1.2.3.4_x64__'+$entry.publisher);Version=[version]'1.2.3.4';Dependencies=@()}
 $script:undoRecord=$null;$script:provUndo=$null;$script:registered=@($fake)
 $before=$script:writes
 $preview=Invoke-TGFParityAppx -Key $entry.key -Action Preview -Option 'Aktuelles Konto'
 if(!$preview.Success -or $preview.Changed -or $script:writes -ne $before -or $preview.Message -notmatch [regex]::Escape($fake.PackageFullName)){throw "Per-key preview failed $($entry.key)"}
}
# Changed=true on an attempted mutation with ambiguous failure, keeping the receipt.
$script:undoRecord=$null;$script:registered=@($script:target)
function Remove-AppxPackage {param($Package,[switch]$AllUsers,$ErrorAction) throw 'Simulated error after mutation may have occurred'}
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Aktuelles Konto' -Confirmed
if($r.Success -or !$r.Changed -or $r.Message -notmatch 'teilweise verändert' -or $r.Message -notmatch 'memory.json'){throw 'Ambiguous mutation incorrectly claimed no change'}
'PASS all 34 exact identity previews and ambiguous mutation reporting'

# Captured VM package identities. Preview and dependency tests use synthetic copies only.
$cross=[pscustomobject]@{Name='MicrosoftWindows.CrossDevice';PublisherId='cw5n1h2txyewy';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='MicrosoftWindows.CrossDevice_0.26102.73.0_x64__cw5n1h2txyewy';Version=[version]'0.26102.73.0';Dependencies=@()}
$script:registered=@($cross);$script:provisioned=@()
foreach($scope in 'Aktuelles Konto','Alle Konten'){$r=Invoke-TGFParityAppx -Key 'WPFAppxMicrosoft_WindowsCrossDevice' -Action Preview -Option $scope;if(-not $r.Success -or -not $r.CanApply){throw "CrossDevice VM identity rejected: $scope $($r.Message)"}}
$cross.PublisherId='8wekyb3d8bbwe';$r=Invoke-TGFParityAppx -Key 'WPFAppxMicrosoft_WindowsCrossDevice' -Action Preview;if($r.Success){throw 'Unverified CrossDevice publisher accepted'};$cross.PublisherId='cw5n1h2txyewy'
$cross.SignatureKind='None';$r=Invoke-TGFParityAppx -Key 'WPFAppxMicrosoft_WindowsCrossDevice' -Action Preview;if($r.Success){throw 'Unsigned CrossDevice accepted'};$cross.SignatureKind='Store'
$office=[pscustomobject]@{Name='Microsoft.MicrosoftOfficeHub';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.MicrosoftOfficeHub_18.1903.1152.0_x64__8wekyb3d8bbwe';Version=[version]'18.1903.1152.0';Dependencies=@()}
$script:registered=@($office,$office);$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.MicrosoftOfficeHub';PackageName='Microsoft.MicrosoftOfficeHub_18.1903.1152.0_neutral_~_8wekyb3d8bbwe';Version='18.1903.1152.0'})
foreach($scope in 'Aktuelles Konto','Alle Konten','Bereitstellung'){$r=Invoke-TGFParityAppx -Key 'WPFAppxMicrosoft_MicrosoftOfficeHub' -Action Preview -Option $scope;if(-not $r.Success -or ($scope -ne 'Bereitstellung' -and -not $r.CanApply) -or ($scope -eq 'Bereitstellung' -and -not $r.CanApply) -or $r.Message -notmatch '1 Paket'){throw "OfficeHub VM identity rejected: $scope $($r.Message)"}}
$bundle=[pscustomobject]@{Name=$office.Name;PublisherId=$office.PublisherId;IsFramework=$false;IsResourcePackage=$false;IsBundle=$true;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.MicrosoftOfficeHub_18.1903.1152.0_neutral_~_8wekyb3d8bbwe';Version=[version]'18.1903.1152.0';Dependencies=@()}
$entry=@(Get-TGFParityAppxDefinitions|Where-Object key -eq 'WPFAppxMicrosoft_MicrosoftOfficeHub')[0]
$chosen=@(Test-TGFParityRegistered -Entry $entry -All @($office,$bundle,$bundle))
if($chosen.Count -ne 1 -or $chosen[0].PackageFullName -cne $bundle.PackageFullName){throw 'Bundle duplication or preference failed'}
'PASS exact VM CrossDevice and OfficeHub identities, publisher/signature guards and duplicate bundles'

$devOffice=$bundle.PSObject.Copy()
$devOffice.SignatureKind='Developer'
$devOffice|Add-Member -NotePropertyName IsDevelopmentMode -NotePropertyValue $false
$devOffice|Add-Member -NotePropertyName Status -NotePropertyValue 'Ok'
$oldPayload=$script:payloadValid
try{
 $script:payloadValid=$true
 if(@(Test-TGFParityRegistered $entry @($devOffice)).Count -ne 1){throw 'Missing signed Microsoft 365 bundle'}
 foreach($failure in 'missing payload','bad status','development mode'){
  $script:payloadValid=$failure -ne 'missing payload'
  $devOffice.Status=if($failure -eq 'bad status'){'Modified'}else{'Ok'}
  $devOffice.IsDevelopmentMode=$failure -eq 'development mode'
  $refused=$false
  try{$null=Test-TGFParityRegistered $entry @($devOffice)}catch{$refused=$true}
  if(!$refused){throw "Incorrect Microsoft 365 acceptance $failure"}
 }
}finally{$script:payloadValid=$oldPayload}

# Only observed Microsoft identities can use a trusted Developer signature,
# and only when Windows explicitly reports a non-development installation.
foreach($id in 'Microsoft.OutlookForWindows','MSTeams','MicrosoftCorporationII.QuickAssist','Microsoft.Windows.DevHome'){
 $entry=@(Get-TGFParityAppxDefinitions|Where-Object id -ceq $id)[0]
 $fake=[pscustomobject]@{Name=$id;PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Developer';IsDevelopmentMode=$false;PackageFullName=($id+'_1.0.0.0_x64__8wekyb3d8bbwe');Version=[version]'1.0.0.0';Dependencies=@()}
 $accepted=@(Test-TGFParityRegistered -Entry $entry -All @($fake));if($accepted.Count -ne 1){throw "Trusted Microsoft package not accepted: $id"}
 $fake.IsDevelopmentMode=$true;try{$null=Test-TGFParityRegistered -Entry $entry -All @($fake);throw 'Accepted development mode'}catch{if($_.Exception.Message -eq 'Accepted development mode'){throw}}
 $fake.IsDevelopmentMode=$false;$fake.PublisherId='foreign';try{$null=Test-TGFParityRegistered -Entry $entry -All @($fake);throw 'Accepted other publisher'}catch{if($_.Exception.Message -eq 'Accepted other publisher'){throw}}
}
$other=@(Get-TGFParityAppxDefinitions|Where-Object id -ceq 'Microsoft.BingNews')[0]
$fake.Name=$other.id;$fake.PublisherId=$other.publisher;$fake.PackageFullName=$other.id+'_1.0.0.0_x64__'+$other.publisher
try{$null=Test-TGFParityRegistered -Entry $other -All @($fake);throw 'Accepted non-allowlisted Developer'}catch{if($_.Exception.Message -eq 'Accepted non-allowlisted Developer'){throw}}
'PASS four constrained trusted Developer identities, development mode and publisher guards'

$entry=@(Get-TGFParityAppxDefinitions|Where-Object id -ceq 'Microsoft.Windows.DevHome')[0]
$main=[pscustomobject]@{Name=$entry.id;PublisherId=$entry.publisher;IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Developer';IsDevelopmentMode=$false;PackageFullName=($entry.id+'_0.1700.597.0_x64__'+$entry.publisher);Version=[version]'0.1700.597.0';Dependencies=@()}
$bundle=[pscustomobject]@{Name=$entry.id;PublisherId=$entry.publisher;IsFramework=$false;IsResourcePackage=$false;IsBundle=$true;NonRemovable=$false;SignatureKind='Developer';IsDevelopmentMode=$false;PackageFullName=($entry.id+'_0.1701.597.0_neutral_~_'+$entry.publisher);Version=[version]'0.1701.597.0';Dependencies=@()}
$selected=@(Test-TGFParityRegistered -Entry $entry -All @($main,$bundle))
if($selected.Count -ne 1 -or $selected[0].PackageFullName -cne $bundle.PackageFullName){throw 'Developer bundle selection failed'}
$bundle.PSObject.Properties.Remove('IsDevelopmentMode')
try{$null=Test-TGFParityRegistered -Entry $entry -All @($main,$bundle);throw 'Missing development state accepted'}catch{if($_.Exception.Message -eq 'Missing development state accepted'){throw}}
'PASS Developer bundle preference and missing metadata rejection'

$script:provUndo=$null;$undo=Invoke-TGFParityAppx -Key 'WPFAppxMicrosoft_OutlookForWindows' -Action Undo -Option 'Alle Konten' -Confirmed
if($undo.Success -or $undo.Changed -or $undo.Message -notmatch 'https://apps.microsoft.com/detail/9NRX63209R7B' -or $undo.Message -notmatch 'App-Daten'){throw 'Store recovery guidance incorrect'}
'PASS explicit store recovery guidance without claimed undo'

$entry=@(Get-TGFParityAppxDefinitions|Where-Object id -ceq 'Microsoft.BingNews')[0]
$system=[pscustomobject]@{Name=$entry.id;PublisherId=$entry.publisher;IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='System';PackageFullName=($entry.id+'_1.0.0.0_x64__'+$entry.publisher);Version=[version]'1.0.0.0';Dependencies=@()}
try{$null=Test-TGFParityRegistered -Entry $entry -All @($system);throw 'System-signed package accepted'}catch{if($_.Exception.Message -eq 'System-signed package accepted'){throw}}
'PASS system-signed packages stay protected'

# Full removal and confirmed resume are in-memory; no app or filesystem calls.
$script:undoRecord=$null;$script:staged=$true;$script:registered=@($script:target)
function Remove-AppxPackage {param($Package,[switch]$AllUsers,$ErrorAction) $script:writes++;$script:registered=@()}
$r=Invoke-TGFParityAppx -Key $key -Action Apply -Option 'Aktuelles Konto' -Confirmed
if(!$r.Success -or $script:undoRecord.State -cne 'removed'){throw 'Confirmed removal did not commit receipt'}
function Get-TGFParityRegistered {param($Scope) if($script:registered.Count){return $script:registered};return @([pscustomobject]@{Name='Other';IsResourcePackage=$false})}
$preview=Invoke-TGFParityAppx -Key $key -Action Preview -Option 'Aktuelles Konto'
if(!$preview.HasBackup -or !$preview.PreviewToken){throw 'Undo preview missing receipt or token'}
$bad=Invoke-TGFParityAppx -Key $key -Action Undo -Confirmed -PreviewToken 'bad'
if($bad.Success -or $bad.Changed){throw 'Undo accepted stale token'}
$ok=Invoke-TGFParityAppx -Key $key -Action Undo -Confirmed -PreviewToken $preview.PreviewToken
if(!$ok.Success -or !$ok.Changed -or $script:undoRecord -or $script:registered.Count -ne 1){throw "Undo failed: $($ok.Message)"}
'PASS guarded undo preview, token and identity readback'

# Exercise the real validation separately from the mocked workflow.
$entry=@(Get-TGFParityAppxDefinitions|Where-Object id -ceq 'Microsoft.BingNews')[0]
$record=[pscustomobject]@{State='removed';Package=$script:target.PackageFullName}
$script:scopeData=@{ 'Aktuelles Konto'=@();'Alle Konten'=@($script:target) }
function Get-TGFParityRegistered {param($Scope) return @($script:scopeData[$Scope])}
$proof=& $realUndoCheck -Entry $entry -Record $record
if(!$proof.Available){throw "Original identity rejected: $($proof.Reason)"}
$foreign=$script:target.PSObject.Copy();$foreign.PackageFullName='Microsoft.BingNews_2.0.0.0_x64__8wekyb3d8bbwe';$foreign.Version=[version]'2.0.0.0'
$script:scopeData['Alle Konten']=@($script:target,$foreign)
if((& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Other version accepted'}
$script:scopeData['Alle Konten']=@($script:target);$script:scopeData['Aktuelles Konto']=@($foreign)
if((& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Existing install ignored'}
$script:scopeData['Aktuelles Konto']=@();$record.State='pending'
if((& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Pending receipt accepted'}
'PASS real undo validation of original version, foreign version, existing install and incomplete receipt'
$bundle=$script:target.PSObject.Copy()
$bundle.IsBundle=$true
$bundle.Version=[version]'2025.331.2057.0'
$bundle.PackageFullName='Microsoft.BingNews_2025.331.2057.0_neutral_~_8wekyb3d8bbwe'
$script:scopeData['Alle Konten']=@($bundle,$script:target)
$record=[pscustomobject]@{State='removed';Version=2;Package=$bundle.PackageFullName;Identities=(Get-TGFParityAppxIdentities $entry @($script:target,$bundle))}
if(!(& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Unchanged main and bundle rejected'}
foreach($set in @(@($bundle,$foreign),@($bundle),@($bundle,$script:target,$foreign))){
 $script:scopeData['Alle Konten']=$set
 if((& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Changed bundle inventory accepted'}
}
& {
 $oldInventory=$script:scopeData['Alle Konten'];$oldProv=$script:provisioned;$savedPayload=$script:payloadValid
 try{
  $next=$bundle.PSObject.Copy()
  $next.PackageFullName='Microsoft.BingNews_2026.1.1.0_neutral_~_8wekyb3d8bbwe'
  $next.Version=[version]'2026.1.1.0'
  $side=@($bundle,$script:target,$next,$foreign)|ForEach-Object {
   $pkg=$_.PSObject.Copy()
   $pkg|Add-Member -NotePropertyName Status -NotePropertyValue 'Ok' -Force
   $pkg|Add-Member -NotePropertyName IsDevelopmentMode -NotePropertyValue $false -Force
   $pkg
  }
  $script:scopeData['Alle Konten']=$side
  $script:provisioned=@([pscustomobject]@{DisplayName=$entry.id;PackageName=$record.Package})
  $script:payloadValid=$true
  if(!(& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Original provisioned bundle rejected with a second signed version'}
  $script:payloadValid=$false
  if((& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Accepted missing payload'}
  $script:payloadValid=$true
  $side[0].Status='Modified'
  if((& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Accepted damaged package'}
  $side[0].Status='Ok'
  $script:provisioned[0].PackageName=$next.PackageFullName
  if((& $realUndoCheck -Entry $entry -Record $record).Available){throw 'Accepted another provisioned bundle'}
 }finally{
  $script:scopeData['Alle Konten']=$oldInventory;$script:provisioned=$oldProv;$script:payloadValid=$savedPayload
 }
}
'PASS exact main and bundle identities despite different versions, missing, changed and extra packages rejected'

$record=[pscustomobject]@{State='removed';Version=1;Package=$script:target.PackageFullName};$script:scopeData['Aktuelles Konto']=@($script:target);$script:scopeData['Alle Konten']=@($script:target)
$already=& $realUndoCheck -Entry $entry -Record $record
if(!$already.Available -or !$already.AlreadyRegistered){throw 'Exact already-restored package cannot complete receipt'}
$script:target.SignatureKind='None'
try{$null=& $realUndoCheck -Entry $entry -Record $record;throw 'Untrusted existing package accepted'}catch{if($_.Exception.Message -eq 'Untrusted existing package accepted'){throw}}
$script:target.SignatureKind='Store'
'PASS exact restored identity completion and untrusted package guard'

# Retry after OS registration succeeded but local receipt cleanup failed.
$script:undoRecord=[pscustomobject]@{Version=1;Key=$key;Sid='S-1-5-21-123';Package=$script:target.PackageFullName;State='removed'}
$script:scopeData['Aktuelles Konto']=@($script:target);$script:scopeData['Alle Konten']=@($script:target)
function Get-TGFParityAppxUndoCheck {param($Entry,$Record) return @{Available=$true;AlreadyRegistered=$true;Reason='Ursprüngliches Paket ist bereits registriert.'}}
function Add-AppxPackage {throw 'Already restored package was registered twice'}
$preview=Invoke-TGFParityAppx -Key $key -Action Preview
$result=Invoke-TGFParityAppx -Key $key -Action Undo -Confirmed -PreviewToken $preview.PreviewToken
if(!$result.Success -or !$result.Changed -or $script:undoRecord -or $result.Message -notmatch 'unverändert registriert'){throw 'Receipt-only completion failed'}
'PASS receipt-only resume avoids duplicate OS registration'

# Provisioning operations below are mocks only: no AppX or Windows APIs are called.
$script:undoRecord=$null;$script:provUndo=$null;$script:payloadValid=$true;$script:nativeCalls=0;$script:nativeFail=$false
$script:registered=@($script:target);$script:provisioned=@([pscustomobject]@{DisplayName='Microsoft.BingNews';PackageName='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Version=$script:target.Version})
function Get-TGFParityRegistered {param($Scope) return @($script:registered)}
function Get-TGFParityProvisionUndoCheck {param($Entry,$Record) & $realProvisionCheck -Entry $Entry -Record $Record}
$removed=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Apply -Confirmed
if(!$removed.Success -or $script:provUndo.State -cne 'removed' -or $script:provUndo.Package -cne 'Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe' -or $script:provUndo.Registered -cne $script:target.PackageFullName -or $script:provisioned.Count){throw "Provision removal receipt failed: $($removed.Message)"}
$preview=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
if(!$preview.HasBackup -or !$preview.PreviewToken -or $preview.Message -notmatch 'Opt-outs'){throw "Missing reprovision disclosure: $($preview.Message)"}
$bad=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken 'wrong'
if($bad.Success -or $script:nativeCalls){throw 'Stale token accepted'}
$script:provisioned=@([pscustomobject]@{DisplayName=$script:target.Name;PackageName=$script:provUndo.Package;Version=$script:target.Version})
$bad=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $preview.PreviewToken -ImplicitApproval $preview.ImplicitToken
if($bad.Success -or $script:nativeCalls){throw 'Already provisioned package accepted'}
$script:provisioned=@();$restored=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $preview.PreviewToken -ImplicitApproval $preview.ImplicitToken
if(!$restored.Success -or !$restored.Changed -or $script:nativeCalls -ne 1 -or $script:provUndo){throw "Reprovision failed: $($restored.Message)"}
'PASS separate reprovision receipt, consent token, already provisioned rejection and readback'

# Fault and conflict cases for guarded provisioning.
$script:provUndo=[pscustomobject]@{Format='tgf-appx-provision-v1';Key=$key;Sid='S-1-5-21-123';Family='Microsoft.BingNews_8wekyb3d8bbwe';Package=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='removed'}
$script:provisioned=@();$script:payloadValid=$true;$script:nativeCalls=0;$script:nativeFail=$true
$p=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
$noConsent=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $p.PreviewToken
if($noConsent.Success -or $script:nativeCalls){throw 'Missing separate consent accepted'}
$fail=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $p.PreviewToken -ImplicitApproval $p.ImplicitToken
if($fail.Success -or !$fail.Changed -or $script:provUndo.State -cne 'restoring' -or $script:nativeCalls -ne 1){throw 'Ambiguous timeout not retained'}
$again=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $p.PreviewToken -ImplicitApproval $p.ImplicitToken
if($again.Success -or $script:nativeCalls -ne 1){throw 'Uncertain provisioning repeated'}
$script:provisioned=@([pscustomobject]@{DisplayName=$script:target.Name;PackageName=$script:target.PackageFullName;Version=$script:target.Version})
$done=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
if(!$done.HasBackup -or $done.Message -notmatch 'bereits bestätigt'){throw 'Confirmed interrupted state not offered for receipt completion'}
$finished=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $done.PreviewToken -ImplicitApproval $done.ImplicitToken
if(!$finished.Success -or $script:provUndo -or $script:nativeCalls -ne 1){throw 'Receipt completion repeated provisioning'}
$script:provUndo=[pscustomobject]@{Format='tgf-appx-provision-v1';Key=$key;Sid='S-1-5-21-123';Family='Microsoft.BingNews_8wekyb3d8bbwe';Package=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='removed'}
$script:provisioned=@();$script:payloadValid=$false
$p=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
if($p.HasBackup){throw 'Non-system payload accepted'}
'PASS separate consent, ambiguous failure, no duplicate call, receipt completion and location guard'

$script:payloadValid=$true;$script:provisioned=@();$script:registered=@($script:target)
$record=[pscustomobject]@{State='removed';Package=$script:target.PackageFullName;Identities=$script:target.PackageFullName}
$foreign=$script:target.PSObject.Copy();$foreign.PackageFullName='Microsoft.BingNews_2.0.0.0_x64__8wekyb3d8bbwe';$foreign.Version=[version]'2.0.0.0'
$script:registered=@($script:target,$foreign)
if((& $realProvisionCheck -Entry $entry -Record $record).Available){throw 'Additional version accepted for reprovision'}
$script:registered=@($script:target);$script:target.PublisherId='foreign'
try{$null=& $realProvisionCheck -Entry $entry -Record $record;throw 'Foreign publisher accepted for reprovision'}catch{if($_.Exception.Message -eq 'Foreign publisher accepted for reprovision'){throw}}
$script:target.PublisherId='8wekyb3d8bbwe';$record.State='pending'
if((& $realProvisionCheck -Entry $entry -Record $record).Available){throw 'Pending reprovision receipt accepted'}
'PASS reprovision rejects extra version, foreign publisher and pending receipt'

# A foreign provisioning can appear after the restoring receipt is written.
$script:target.SignatureKind='Store';$script:registered=@($script:target);$script:payloadValid=$true;$script:provisioned=@();$script:nativeCalls=0;$script:nativeFail=$false
$script:provUndo=[pscustomobject]@{Format='tgf-appx-provision-v2';Key=$key;Sid='S-1-5-21-123';Family='Microsoft.BingNews_8wekyb3d8bbwe';Package='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Registered=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='removed'}
function Write-TGFParityProvisionReceipt {param($Entry,$Record,[switch]$Update)
 if($Update -and $Record.State -ceq 'removed' -and ($script:provUndo.State -cne 'restoring' -or $script:provUndo.Registered -cne $Record.Registered)){throw 'receipt conflict'}
 $script:provUndo=[pscustomobject]@{};foreach($k in $Record.Keys){$script:provUndo|Add-Member NoteProperty $k $Record[$k]}
 if($Record.State -ceq 'restoring'){$script:provisioned=@([pscustomobject]@{DisplayName=$script:target.Name;PackageName=$Record.Package;Version=$script:target.Version})}
}
$preview=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
$result=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $preview.PreviewToken -ImplicitApproval $preview.ImplicitToken
if($result.Success -or $result.Changed -or $script:nativeCalls -or $script:provUndo.State -cne 'removed' -or $result.Message -notmatch 'Beleg zurückgesetzt'){throw "Pre-call race failed: $($result.Message)"}
# If a foreign actor changes the receipt itself, the rollback must not overwrite it.
$script:provisioned=@();$script:tamper=$true
function Write-TGFParityProvisionReceipt {param($Entry,$Record,[switch]$Update)
 if($Update -and $Record.State -ceq 'removed'){if($script:provUndo.Registered -cne $Record.Registered){throw 'receipt conflict'}}
 $script:provUndo=[pscustomobject]@{};foreach($k in $Record.Keys){$script:provUndo|Add-Member NoteProperty $k $Record[$k]}
 if($Record.State -ceq 'restoring'){$script:provUndo.Registered='foreign';$script:provisioned=@([pscustomobject]@{DisplayName=$script:target.Name;PackageName=$Record.Package;Version=$script:target.Version})}
}
$preview=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
$result=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $preview.PreviewToken -ImplicitApproval $preview.ImplicitToken
if($result.Success -or $result.Changed -or $script:nativeCalls -or $script:provUndo.Registered -cne 'foreign' -or $result.Message -notmatch 'nicht sicher zurückgesetzt'){throw "Receipt conflict overwritten: $($result.Message)"}
'PASS pre-call race resets only unchanged receipt; changed receipt stays protected'

# Provisioned and registered identity names differ, but version must match exactly.
$script:provUndo=$null;$script:provisioned=@([pscustomobject]@{DisplayName=$script:target.Name;PackageName='Microsoft.BingNews_2.0.0.0_neutral_~_8wekyb3d8bbwe';Version=[version]'2.0.0.0'});$script:registered=@($script:target)
$before=$script:writes;$mismatch=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
if($mismatch.Success -or $mismatch.Changed -or $script:writes -ne $before){throw 'Mismatched provisioned version accepted'}
'PASS distinct provisioned and registered identities require exact version'

# Pending removal can be abandoned only with exact original readback; no OS registration.
$script:target.PublisherId='8wekyb3d8bbwe';$script:target.SignatureKind='Store';$script:registered=@($script:target);$script:provisioned=@();$script:payloadValid=$true
function Get-TGFParityAppxUndoCheck {param($Entry,$Record) & $realUndoCheck -Entry $Entry -Record $Record}
function Get-TGFParityProvisionUndoCheck {param($Entry,$Record) & $realProvisionCheck -Entry $Entry -Record $Record}
function Add-AppxPackage {throw 'Unexpected registration'}
$script:undoRecord=[pscustomobject]@{Version=2;Key=$key;Sid='S-1-5-21-123';Family='Microsoft.BingNews_8wekyb3d8bbwe';Package=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='pending'}
$before=$script:writes;$p=Invoke-TGFParityAppx -Key $key -Option 'Aktuelles Konto' -Action Preview
if(!$p.HasBackup -or $p.Message -notmatch 'Entfernung nicht bestätigt'){throw 'Pending current-user recovery unavailable'}
$x=Invoke-TGFParityAppx -Key $key -Option 'Aktuelles Konto' -Action Undo -Confirmed -PreviewToken $p.PreviewToken
if(!$x.Success -or $script:undoRecord -or $script:writes -ne $before -or $x.Message -notmatch 'nur eigener Beleg'){throw 'Pending current-user receipt was not safely closed'}
$script:undoRecord=[pscustomobject]@{Version=2;Key=$key;Sid='S-1-5-21-123';Package=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='pending'}
$script:registered=@([pscustomobject]@{Name='Other';IsResourcePackage=$false})
$p=Invoke-TGFParityAppx -Key $key -Option 'Aktuelles Konto' -Action Preview
if($p.HasBackup){throw 'Ambiguous absent current-user package offered for recovery'}
$script:registered=@($script:target);$script:provisioned=@([pscustomobject]@{DisplayName=$script:target.Name;PackageName='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Version=$script:target.Version})
$script:provUndo=[pscustomobject]@{Format='tgf-appx-provision-v2';Key=$key;Sid='S-1-5-21-123';Family='Microsoft.BingNews_8wekyb3d8bbwe';Package=$script:provisioned[0].PackageName;Registered=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='pending'}
$before=$script:nativeCalls;$p=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
if(!$p.HasBackup -or $p.Message -notmatch 'Entfernung nicht bestätigt'){throw 'Pending provision recovery unavailable'}
$x=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Undo -Confirmed -PreviewToken $p.PreviewToken -ImplicitApproval $p.ImplicitToken
if(!$x.Success -or $script:provUndo -or $script:nativeCalls -ne $before -or $x.Message -notmatch 'nur eigener Beleg'){throw 'Pending provision receipt was not safely closed'}
$script:provUndo=[pscustomobject]@{Format='tgf-appx-provision-v2';Key=$key;Sid='S-1-5-21-123';Family='Microsoft.BingNews_8wekyb3d8bbwe';Package=$script:provisioned[0].PackageName;Registered=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='pending'}
$script:provisioned=@();$p=Invoke-TGFParityAppx -Key $key -Option 'Bereitstellung' -Action Preview
if($p.HasBackup){throw 'Ambiguous absent provisioning offered for recovery'}
'PASS pending receipt close only for exact unchanged current-user and provisioned state'

# Pending receipts must reject extra versions, tampered signatures and changed provisioning.
$entry=@(Get-TGFParityAppxDefinitions|Where-Object id -ceq 'Microsoft.BingNews')[0]
$script:target.SignatureKind='Store';$foreign=$script:target.PSObject.Copy();$foreign.PackageFullName='Microsoft.BingNews_2.0.0.0_x64__8wekyb3d8bbwe';$foreign.Version=[version]'2.0.0.0'
$old=[pscustomobject]@{Version=1;State='pending';Package=$script:target.PackageFullName}
$script:registered=@($script:target,$foreign)
if((& $realUndoCheck -Entry $entry -Record $old).Available){throw 'Legacy receipt ignored extra version'}
$script:registered=@($script:target);$script:target.SignatureKind='None'
try{$null=& $realUndoCheck -Entry $entry -Record $old;throw 'Unsigned pending target accepted'}catch{if($_.Exception.Message -eq 'Unsigned pending target accepted'){throw}}
$script:target.SignatureKind='Store'
$record=[pscustomobject]@{State='pending';Package='Microsoft.BingNews_1.2.3.4_neutral_~_8wekyb3d8bbwe';Registered=$script:target.PackageFullName;Identities=$script:target.PackageFullName}
$script:provisioned=@([pscustomobject]@{DisplayName=$entry.id;PackageName='Microsoft.BingNews_2.0.0.0_neutral_~_8wekyb3d8bbwe';Version=[version]'2.0.0.0'})
if((& $realProvisionCheck -Entry $entry -Record $record).Available){throw 'Changed provision identity accepted'}
'PASS pending recovery rejects extra version, unsigned package and changed provisioning'

# A receipt changed after the first read must not be deleted.
$script:registered=@($script:target);$script:undoRecord=[pscustomobject]@{Version=2;Key=$key;Sid='S-1-5-21-123';Package=$script:target.PackageFullName;Identities=$script:target.PackageFullName;State='pending'}
$script:receiptReads=0
function Read-TGFParityAppxUndo {param($Entry) $script:receiptReads++;if($script:receiptReads -eq 2){$script:undoRecord=[pscustomobject]@{Version=2;Key=$key;Sid='S-1-5-21-123';Package='Microsoft.BingNews_2.0.0.0_x64__8wekyb3d8bbwe';Identities='Microsoft.BingNews_2.0.0.0_x64__8wekyb3d8bbwe';State='pending'}};return $script:undoRecord}
$oldToken='S-1-5-21-123|'+$script:target.PackageFullName+'||'+$script:target.PackageFullName+'|pending|True|True|False|Aktuelles Konto'
$result=Invoke-TGFParityAppx -Key $key -Option 'Aktuelles Konto' -Action Undo -Confirmed -PreviewToken $oldToken
if($result.Success -or $result.Changed -or !$script:undoRecord -or $result.Message -notmatch 'Beleg wurde verändert'){throw "Changed receipt not preserved: $($result.Message)"}
'PASS changed pending receipt is not deleted'
