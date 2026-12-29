#Requires -Version 5.1
# In-memory mocks. No live system scans or persistent files.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\SystemDiff.ps1')
$first=@([pscustomobject]@{Name='Example Device';Value='1.2.3.4'},[pscustomobject]@{Name='Example Device';Value='2.3.4.5'})
$converted=@(ConvertTo-TGFSystemDiffItems -Records $first -Prefix DEV)
if($converted.Count -ne 1 -or $converted[0].Value -ne '1.2.3.4|2.3.4.5' -or $converted[0].Key -notmatch '^DEV-[A-F0-9]{20}$'){throw 'Grouping or hashing failed'}
if(($converted|ConvertTo-Json -Compress) -match 'Example'){throw 'Cleartext name leaked'}
$script:iteration=0
function Get-TGFSystemDiffCategory {param($Category)
 switch($Category) {
  'Windows' {@([pscustomobject]@{Key='BUILD';Value='26200 / 10.0.26200'})}
  'Drivers' {if($script:iteration -eq 1){throw 'Access denied'}; @([pscustomobject]@{Key='DEV-AAAAAAAAAAAAAAAAAAAA';Value='1.2.3.4'})}
  'Services' {if($script:iteration -eq 0){@([pscustomobject]@{Key='SVC-AAAAAAAAAAAAAAAAAAAA';Value='Auto'})}else{@([pscustomobject]@{Key='SVC-AAAAAAAAAAAAAAAAAAAA';Value='Manual'})}}
  'Power' {@([pscustomobject]@{Key='PLAN-AAAAAAAAAAAAAAAAAAAA';Value='Aktiv'})}
  'Startup' {@()}
  'Hotfixes' {@([pscustomobject]@{Key='KB123456';Value='Installiert'})}
  'Tweaks' {@([pscustomobject]@{Key='TGF-TEST-1';Value='Aktiv'})}
 }
}
$a=New-TGFSystemDiffSnapshot
$script:iteration=1;$b=New-TGFSystemDiffSnapshot
if($a.Areas.Drivers.Success -ne $true -or $b.Areas.Drivers.Success -ne $false){throw 'Access error not recorded'}
$aa=Import-TGFSystemDiffSnapshot ($a|ConvertTo-Json -Depth 9 -Compress)
$bb=Import-TGFSystemDiffSnapshot ($b|ConvertTo-Json -Depth 9 -Compress)
$diff=@(Compare-TGFSystemDiffSnapshot $aa $bb)
if(@($diff|Where-Object {$_.Area -eq 'Drivers' -and $_.Change -eq 'Unbekannt'}).Count -ne 1 -or
   @($diff|Where-Object {$_.Area -eq 'Drivers' -and $_.Change -eq 'Entfernt'}).Count -ne 0 -or
   @($diff|Where-Object {$_.Area -eq 'Services' -and $_.Change -eq 'Geändert'}).Count -ne 1){throw 'Incorrect comparison'}
$json=$a|ConvertTo-Json -Depth 9 -Compress
foreach($bad in @($json.Replace('1.2.3.4','C:\Users\Alice'),$json.Replace('DEV-AAAAAAAAAAAAAAAAAAAA','device-serial'),$json.Replace('Auto','MySecret'))){
 $failed=$false;try {Import-TGFSystemDiffSnapshot $bad}catch{$failed=$true}
 if(-not $failed){throw 'Invalid or identifying input accepted'}
}
$cancelled=$false;try {New-TGFSystemDiffSnapshot -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true}
if(-not $cancelled){throw 'Cancellation failed'}
. (Join-Path $root 'gui\SystemDiffView.ps1')
if(-not (Show-TGFSystemDiff -SelfTest).Success){throw 'WPF failed'}
'PASS hashed grouping, category failure, comparison, import validation, cancellation and WPF'
