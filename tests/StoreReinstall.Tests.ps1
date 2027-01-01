#Requires -Version 5.1
# Exercise the Store path with a mock package inventory. No installer is started on this machine.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src\core'
. (Join-Path $root 'ParityAppx.ps1')
. (Join-Path $root 'StoreReinstall.ps1')
function Assert-TGFWriteAccess {}
function Get-TGFRollbackText([string]$text){$text}
$apps=@(Get-TGFParityAppxDefinitions)
$entries=@($apps|Where-Object {$_.store -cmatch '\A[A-Z0-9]{12,16}\z'})
if($entries.Count -ne 31 -or @($entries.store|Sort-Object -Unique).Count -ne 31){throw 'Review the Store product list'}
$script:attempts=0
$script:present=$false
$script:local=$false
$script:code=0
$script:terms=$false
$script:write=$true
$script:receipt=$null
$script:marker=[pscustomobject]@{Name='Example.Other';Dependencies=@()}
function Read-TGFParityAppxUndo { $script:receipt }
function Get-TGFParityAppxUndoCheck { @{Available=$script:local} }
function Get-TGFParityRegistered {
 if($script:present){$script:package}
 $script:marker
}
function Invoke-TGFStoreInstaller {
 param([string]$Product,[switch]$AcceptSourceTerms)
 if($Product -cne $script:product){throw 'Unexpected product'}
 $script:attempts++
 $script:terms=$AcceptSourceTerms.IsPresent
 if($script:write){$script:present=$true}
 $script:code
}
foreach($entry in $entries){
 $key=$entry.key
 $script:product=$entry.store
 $script:package=[pscustomobject]@{Name=$entry.id;PublisherId=$entry.publisher;IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';Status='Ok';PackageFullName=($entry.id+'_1.0.0.0_x64__'+$entry.publisher);Version=[version]'1.0.0.0';Dependencies=@()}
 $script:present=$false
 $prev=$script:attempts
 if((Install-TGFParityStoreApp $key $product).Success -or (Install-TGFParityStoreApp $key '000000000000' -Confirmed).Success -or $script:attempts -ne $prev){throw 'Missing consent or wrong Store selection allowed'}
 $r=Install-TGFParityStoreApp $key $product -Confirmed
 if(!$r.Success -or !$r.Changed -or $script:terms -or $script:attempts -ne ($prev+1)){throw "Store verification failed $key $($r.Message)"}
 if((Install-TGFParityStoreApp $key $product -Confirmed).Success -or $script:attempts -ne ($prev+1)){throw 'Repeated a completed installation'}
}
$script:present=$false
$priorAttempts=$script:attempts
& {
 function Get-TGFInboxBundle {param($Entry) [pscustomobject]@{Digest=('A'*64);Identities='original';Package='exact'}}
 $bad=Install-TGFParityStoreApp $key $product -Confirmed -InboxHash ('B'*64)
 if($bad.Success -or $bad.Message -notlike '*geändert*'){throw 'Changed offline package accepted'}
}
if($script:attempts -ne $priorAttempts){throw 'Offline failure started a Store installation'}
$script:present=$false;$script:write=$false;$script:local=$true;$script:receipt=@{State='removed'}
$before=$script:attempts
if((Install-TGFParityStoreApp $key $product -Confirmed).Success -or $script:attempts -ne $before){throw 'Store installation replaced a local recovery'}
$script:receipt=$null;$script:local=$false
if((Install-TGFParityStoreApp $key $product -Confirmed -AcceptSourceTerms).Success -or !$script:terms){throw 'Exit status mistaken for verified installation'}
$script:code=-1
if((Install-TGFParityStoreApp $key $product -Confirmed).Success -or $script:terms){throw 'Installer failure ignored or consent retained'}
$script:code=0;$script:write=$true;$script:package.PublisherId='wrong'
if((Install-TGFParityStoreApp $key $product -Confirmed).Success){throw 'Wrong publisher accepted'}
'PASS 31 fixed Store products, explicit source consent, failure and publisher guards'
