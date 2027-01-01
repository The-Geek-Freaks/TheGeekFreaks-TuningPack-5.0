#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AppxManager.ps1')
$script:items=@([pscustomobject]@{Name='Microsoft.BingNews';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.BingNews_1_x64__8wekyb3d8bbwe';Dependencies=@()})
function Get-TGFAppxInventory {$script:items}
$r=Get-TGFAppxPreview -Ids @('Microsoft.BingNews');if(-not $r.Success -or $r.Details[0].Status -ne 'Installiert'){throw 'Installed preview failed'}
$r=Get-TGFAppxPreview -Ids @('Microsoft.BingWeather');if(-not $r.Success -or $r.Details[0].Status -ne 'Nicht installiert'){throw 'Missing preview failed'}
$r=Get-TGFAppxPreview -Ids @('Microsoft.WindowsStore');if($r.Success){throw 'Critical package accepted'}
$script:items[0].IsFramework=$true;$r=Get-TGFAppxPreview -Ids @('Microsoft.BingNews');if($r.Success){throw 'Framework accepted'};$script:items[0].IsFramework=$false
$script:items+= [pscustomobject]@{Name='Other';Dependencies=@([pscustomobject]@{PackageFullName=$script:items[0].PackageFullName})}
$r=Get-TGFAppxPreview -Ids @('Microsoft.BingNews');if($r.Success){throw 'Dependency accepted'}
$script:items=@([pscustomobject]@{Name='Microsoft.BingNews';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.BingNews_1_x64__8wekyb3d8bbwe';Dependencies=@()})
$script:items+= [pscustomobject]@{Name='Microsoft.BingNews';IsResourcePackage=$true;PackageFullName='Microsoft.BingNews_resource';Dependencies=@()}
$r=Get-TGFAppxPreview -Ids @('Microsoft.BingNews');if(-not $r.Success -or $r.Details[0].Packages.Count -ne 1){throw 'Resource handling failed'}
$script:items+= [pscustomobject]@{Name='Microsoft.BingNews';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';IsBundle=$true;PackageFullName='Microsoft.BingNews_bundle';Dependencies=@()}
$r=Get-TGFAppxPreview -Ids @('Microsoft.BingNews');if(-not $r.Success -or $r.Details[0].Packages.Count -ne 1 -or $r.Details[0].Packages[0] -ne 'Microsoft.BingNews_bundle'){throw 'Bundle selection failed'}
$script:items+= [pscustomobject]@{Name='Dependent';Dependencies=@([pscustomobject]@{PackageFullName='Microsoft.BingNews_1_x64__8wekyb3d8bbwe'})}
$r=Get-TGFAppxPreview -Ids @('Microsoft.BingNews');if($r.Success){throw 'Bundle child dependency ignored'}
$script:items=@($script:items|Where-Object Name -ne 'Dependent')
$script:saved=$null;$script:removed=@()
function Save-TGFAppxInventory {param($Packages) $script:saved=@($Packages);'memory.json'}
function Remove-AppxPackage {param($Package,$ErrorAction) $script:removed+= $Package}
$stale=Invoke-TGFAppxSelection -Ids @('Microsoft.BingNews') -Confirmed
if($stale.Success -or $stale.Message -notlike '*weiterhin*'){throw 'Silent removal failure reported success'}
$script:removed=@()
function Remove-AppxPackage {param($Package,$ErrorAction)
 $script:removed+= $Package
 $script:items=@([pscustomobject]@{Name='Other';PackageFullName='Other_1'})
}
$r=Invoke-TGFAppxSelection -Ids @('Microsoft.BingNews') -Confirmed
if(-not $r.Success -or $script:saved.Count -ne 1 -or $script:removed.Count -ne 1 -or $script:removed[0] -ne $script:saved[0]){throw 'Mock apply or backup failed'}
$r=Invoke-TGFAppxSelection -Ids @('Microsoft.BingNews');if($r.Success){throw 'Unconfirmed accepted'}
$r=Invoke-TGFAppxSelection -Ids @() -Confirmed;if(-not $r.Success){throw 'Empty selection failed'}
$script:items=@([pscustomobject]@{Name='Microsoft.BingNews';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.BingNews_1_x64__8wekyb3d8bbwe';InstallLocation='C:\mock';Dependencies=@()})
$script:registrations=0
function Get-TGFAppxRegistrationPath {param($Package) 'C:\mock\AppxManifest.xml'}
function Add-AppxPackage {param($Register,[switch]$DisableDevelopmentMode,$ErrorAction) $script:registrations++}
$r=Invoke-TGFAppxRegistration -Id 'Microsoft.BingNews';if($r.Success -or $script:registrations){throw 'Registration without confirmation'}
$r=Invoke-TGFAppxRegistration -Id 'Microsoft.BingNews' -Confirmed;if(-not $r.Success -or $script:registrations -ne 1 -or $r.Backup -ne 'memory.json'){throw 'Mock registration failed'}
$r=Invoke-TGFAppxRegistration -Id 'Microsoft.WindowsStore' -Confirmed;if($r.Success -or $script:registrations -ne 1){throw 'Critical registration allowed'}
$script:items[0].PublisherId='foreign';$r=Invoke-TGFAppxRegistration -Id 'Microsoft.BingNews' -Confirmed;if($r.Success -or $script:registrations -ne 1){throw 'Foreign publisher accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\AppxManagerView.ps1')
if(-not (Show-TGFAppxManager -SelfTest).Success){throw 'WPF failed'}
'PASS optional choices, dependency, framework, confirmation, empty selection and WPF'

# Publisher and package identity checks use simulated data only.
$added=@('Clipchamp.Clipchamp','MSTeams','MicrosoftCorporationII.QuickAssist','Microsoft.Copilot','Microsoft.XboxSpeechToTextOverlay')
foreach($id in $added){if(@(Get-TGFAppxChoices|Where-Object Id -eq $id).Count -ne 1){throw "Missing optional app $id"}}
if((Get-TGFAppxExpectedPublisher 'Clipchamp.Clipchamp') -cne 'yxz26nhyzhsrt' -or (Get-TGFAppxExpectedPublisher 'MSTeams') -cne '8wekyb3d8bbwe'){throw 'Publisher mapping wrong'}
$script:items=@([pscustomobject]@{Name='Clipchamp.Clipchamp';PublisherId='yxz26nhyzhsrt';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Clipchamp.Clipchamp_1_neutral__yxz26nhyzhsrt';Dependencies=@()})
$r=Get-TGFAppxPreview -Ids @('Clipchamp.Clipchamp');if(!$r.Success -or $r.Details[0].Status -ne 'Installiert'){throw 'Valid Clipchamp rejected'}
$script:items[0].PublisherId='8wekyb3d8bbwe';if((Get-TGFAppxPreview -Ids @('Clipchamp.Clipchamp')).Success){throw 'Wrong Clipchamp publisher accepted'}
$script:items[0].PublisherId='yxz26nhyzhsrt'
foreach($signature in @('None','Developer','System','')){$script:items[0].SignatureKind=$signature;if((Get-TGFAppxPreview -Ids @('Clipchamp.Clipchamp')).Success){throw "Invalid signature accepted $signature"}}
$script:items[0].SignatureKind='Store';$script:items[0].NonRemovable=$true;if((Get-TGFAppxPreview -Ids @('Clipchamp.Clipchamp')).Success){throw 'NonRemovable accepted'}
$script:items[0].NonRemovable=$false
$script:items+=[pscustomobject]@{Name='Dependent';Dependencies=@([pscustomobject]@{PackageFullName=$script:items[0].PackageFullName})}
if((Get-TGFAppxPreview -Ids @('Clipchamp.Clipchamp')).Success){throw 'Clipchamp dependency ignored'}
foreach($id in 'Microsoft.BingSearch','Microsoft.StartExperiencesApp','Microsoft.XboxIdentityProvider','Microsoft.Xbox.TCUI','Microsoft.Windows.CrossDevice'){if((Get-TGFAppxPreview -Ids @($id)).Success){throw "System-sensitive package accepted $id"}}
'PASS optional package-specific publishers, signature, NonRemovable and dependencies'
$extra=@('Microsoft.3DBuilder','Microsoft.MSPaint','Microsoft.Print3D','Microsoft.WindowsMaps','Microsoft.BingSports','Microsoft.Office.OneNote')
foreach($id in $extra){
 if(@(Get-TGFAppxChoices|Where-Object {$_.Id -ceq $id}).Count -ne 1 -or (Get-TGFAppxExpectedPublisher $id) -cne '8wekyb3d8bbwe'){throw "Missing or wrong publisher $id"}
 $script:items=@([pscustomobject]@{Name=$id;PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName=($id+'_1.0.0.0_x64__8wekyb3d8bbwe');Dependencies=@()})
 if(!(Get-TGFAppxPreview -Ids @($id)).Success){throw "Valid extra app rejected $id"}
 $script:items[0].PublisherId='foreign';if((Get-TGFAppxPreview -Ids @($id)).Success){throw "Foreign publisher accepted $id"}
}
$script:main=[pscustomobject]@{Name='Microsoft.WindowsMaps';PublisherId='8wekyb3d8bbwe';IsFramework=$false;IsResourcePackage=$false;IsBundle=$false;NonRemovable=$false;SignatureKind='Store';PackageFullName='Microsoft.WindowsMaps_1.0.0.0_x64__8wekyb3d8bbwe';InstallLocation='C:\mock';Dependencies=@()}
$script:items=@([pscustomobject]@{Name='Other';PackageFullName='Other_1';Dependencies=@()});$script:recorded=@($script:main.PackageFullName);$script:local=@($script:main);$script:registrations=0
function Get-TGFAppxRecordedPackages {param($Id) $script:recorded}
function Get-TGFAppxLocalOriginalInventory {param($Id) $script:local}
function Add-AppxPackage {param($Register,[switch]$DisableDevelopmentMode,$ErrorAction) $script:registrations++;$script:items+= $script:main}
$c=Get-TGFAppxRegistrationCandidate 'Microsoft.WindowsMaps'
if($c.Origin -ne 'recorded' -or $c.Package -cne $script:main.PackageFullName){throw 'Recorded local original not recognized'}
$r=Invoke-TGFAppxRegistration -Id Microsoft.WindowsMaps -Confirmed
if(!$r.Success -or $script:registrations -ne 1){throw 'Recorded original registration failed'}
$script:items=@([pscustomobject]@{Name='Other';PackageFullName='Other_1';Dependencies=@()});$script:recorded=@('Microsoft.WindowsMaps_0.0.0.0_x64__8wekyb3d8bbwe')
try{$null=Get-TGFAppxRegistrationCandidate Microsoft.WindowsMaps;throw 'Unrecorded package was accepted'}catch{if($_.Exception.Message -eq 'Unrecorded package was accepted'){throw}}
$script:recorded=@($script:main.PackageFullName);$script:main.PublisherId='foreign'
try{$null=Get-TGFAppxRegistrationCandidate Microsoft.WindowsMaps;throw 'Foreign publisher was accepted'}catch{if($_.Exception.Message -eq 'Foreign publisher was accepted'){throw}}
$script:main.PublisherId='8wekyb3d8bbwe';$script:local=@($script:main,$script:main)
try{$null=Get-TGFAppxRegistrationCandidate Microsoft.WindowsMaps;throw 'Ambiguous package was accepted'}catch{if($_.Exception.Message -eq 'Ambiguous package was accepted'){throw}}
'PASS six exact optional packages and recorded local restoration candidates'
