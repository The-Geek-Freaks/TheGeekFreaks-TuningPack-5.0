#Requires -Version 5.1
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\AudioMixer.ps1')
$script:audio=@{ A=[pscustomobject]@{Id='A';Name='A';Flow='Ausgabe';Volume=0.25;Muted=$false}; B=[pscustomobject]@{Id='B';Name='B';Flow='Eingabe';Volume=0.5;Muted=$true} }
$script:writes=0
function Get-TGFAudioEndpoints { @($script:audio.Values | ForEach-Object { $_.PSObject.Copy() }) }
function Set-TGFAudioEndpoint { param($Id,$Volume,$Muted) $script:writes++;$script:audio[$Id].Volume=$Volume;$script:audio[$Id].Muted=$Muted }
$profile=Get-TGFAudioSnapshot 'test';$profile.Endpoints[0].Volume=0.75
$before=Set-TGFAudioSnapshot $profile
if($script:writes -ne 2){throw 'Profil nicht angewendet'}
$null=Set-TGFAudioSnapshot $before
if($script:audio.A.Volume -ne 0.25 -or $script:audio.B.Volume -ne 0.5 -or -not $script:audio.B.Muted){throw 'Ursprung nicht wiederhergestellt'}
$before=Get-TGFAudioSnapshot 'test';$before.Endpoints[0].Id='missing';$script:writes=0
try{$null=Set-TGFAudioSnapshot $before;throw 'missing device accepted'}catch{if($_.Exception.Message -eq 'missing device accepted'){throw}}
if($script:writes){throw 'Schreibzugriff trotz fehlendem Gerät'}
$script:sessions=@([pscustomobject]@{DeviceId='D';InstanceId='I';Process='player';Volume=0.4;Muted=$false})
function Get-TGFAudioSessions { $script:sessions }
function Set-TGFAudioSession { param($DeviceId,$InstanceId,$Volume,$Muted) $script:writes++;$script:sessions[0].Volume=$Volume;$script:sessions[0].Muted=$Muted }
$script:writes=0;$app=Get-TGFAppAudioSnapshot -Name 'test' -InstanceIds @('I');$app.Sessions[0].Volume=0.7
$old=Set-TGFAppAudioSnapshot $app;if($script:sessions[0].Volume -ne 0.7){throw 'App-Pegel nicht angewendet'}
$null=Set-TGFAppAudioSnapshot $old;if($script:sessions[0].Volume -ne 0.4){throw 'App-Pegel nicht rückgängig'}
$app.Sessions[0].InstanceId='missing';$script:writes=0
try{$null=Set-TGFAppAudioSnapshot $app;throw 'missing session accepted'}catch{if($_.Exception.Message -eq 'missing session accepted'){throw}}
if($script:writes){throw 'Sitzungsänderung trotz fehlender ID'}
. (Join-Path $PSScriptRoot '..\src\gui\AudioMixer.ps1')
if(-not (Show-TGFAudioMixer -SelfTest).Success){throw 'GUI fehlgeschlagen'}
'PASS Audioprofile und fehlende Geräte'

$source=Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\src\gui\AudioMixer.ps1') -Raw
if ($source -match 'Set-Content[^;\r\n]*-NoClobber' -or
    -not (Get-Command Out-File).Parameters.ContainsKey('NoClobber') -or
    [regex]::Matches($source,'Out-File -LiteralPath \$\w+ -Encoding UTF8 -NoClobber').Count -ne 2) {throw 'Device and session backup writes require working overwrite protection'}
