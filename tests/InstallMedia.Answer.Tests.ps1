#Requires -Version 5.1
# Memory-only validation. No ISO operations or Windows setup.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'src\core\InstallMedia.ps1')
$opts=@{Enabled=$true;Language='de-DE';InputLocale='0407:00000407';UserLocale='de-DE';TimeZone='W. Europe Standard Time';SelectEdition=$true}
$text=New-TGFMediaAnswer $opts
[xml]$xml=$text
$ns=[Xml.XmlNamespaceManager]::new($xml.NameTable)
$ns.AddNamespace('u','urn:schemas-microsoft-com:unattend')
if(@($xml.SelectNodes('//u:settings',$ns)).Count -ne 2){throw 'Wrong passes'}
if($xml.SelectSingleNode('//u:settings[@pass="windowsPE"]//u:SetupUILanguage/u:UILanguage',$ns).InnerText -ne 'de-DE'){throw 'Setup language'}
if($xml.SelectSingleNode('//u:settings[@pass="oobeSystem"]//u:TimeZone',$ns).InnerText -ne 'W. Europe Standard Time'){throw 'Timezone'}
if($xml.SelectSingleNode('//u:ImageInstall/u:OSImage/u:InstallFrom/u:MetaData/u:Value',$ns).InnerText -ne '1'){throw 'Exported index'}
if($xml.SelectSingleNode('//u:OSImage/u:WillShowUI',$ns).InnerText -ne 'Always'){throw 'Installation UI must stay available'}
if($text -match '(?i)DiskConfiguration|InstallTo|Password|ProductKey|AutoLogon|UserAccounts|AcceptEula|Bypass|RunSynchronous|FirstLogonCommands|SetupComplete'){throw 'Forbidden setup content'}
$edition=[pscustomobject]@{Architecture=9;EditionId='Professional';Languages=@('de-DE')}
$boot=[pscustomobject]@{Architecture=9;Languages=@('de-DE')}
Assert-TGFMediaAnswerCompatibility -Edition $edition -Boot $boot -Options $opts
$edition.EditionId='Core'
$failed=$false;try{Assert-TGFMediaAnswerCompatibility -Edition $edition -Boot $boot -Options $opts}catch{$failed=$true}
if(-not $failed){throw 'Home edition accepted for Pro selection'}
$edition.EditionId='Professional';$boot.Languages=@('en-US')
$failed=$false;try{Assert-TGFMediaAnswerCompatibility -Edition $edition -Boot $boot -Options $opts}catch{$failed=$true}
if(-not $failed){throw 'Unsupported setup language accepted'}
$boot.Languages=@('de-DE');$boot.Architecture=12
$failed=$false;try{Assert-TGFMediaAnswerCompatibility -Edition $edition -Boot $boot -Options $opts}catch{$failed=$true}
if(-not $failed){throw 'Unsupported architecture accepted'}
$opts.SelectEdition=$false
if((New-TGFMediaAnswer $opts) -match 'ImageInstall'){throw 'Optional edition was added'}
foreach($bad in @(
 @{Enabled=$false;Language='de-DE';InputLocale='0407:00000407';UserLocale='de-DE';TimeZone='UTC';SelectEdition=$false}
 @{Enabled=$true;Language='de-DE</UILanguage><evil>';InputLocale='0407:00000407';UserLocale='de-DE';TimeZone='UTC';SelectEdition=$false}
 @{Enabled=$true;Language='de-DE';InputLocale='1';UserLocale='de-DE';TimeZone='UTC';SelectEdition=$false}
 @{Enabled=$true;Language='de-DE';InputLocale='0407:00000407';UserLocale='de-DE';TimeZone='UTC';SelectEdition=$false;Command='evil'}
)){
 $failed=$false;try{$null=New-TGFMediaAnswer $bad}catch{$failed=$true}
 if(-not $failed){throw 'Invalid answer accepted'}
}
. (Join-Path $root 'src\gui\InstallMediaView.ps1')
if(-not (Show-TGFInstallMedia -SelfTest).Success){throw 'WPF self-test failed'}
'PASS optional answer XML, edit validation, no credentials or disk settings, WPF'