#Requires -Version 5.1
# All service, registry and catalog observations below are mocks. No services are controlled.
$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '..\src'
. (Join-Path $root 'core\ServiceOverview.ps1')
$baseline=Get-TGFServiceBaseline
if($baseline.services.Count -ne 8 -or ($baseline.services|Where-Object name -eq 'WSearch').startType -ne 'Disabled'){throw 'Reference mismatch'}
$mockState=@{Available=$true;Missing=$false;StartMode='Manual';State='Stopped';ActiveDependents=@();UnclearDependents=0;DependentNames=@();RequiredNames=@();MissingRequired=@();UnclearRequired=0}
$valid=[pscustomobject]@{Id='TGF-EXE-023';Quality=@{Blocked=$false};ApplyCommand="Stop-Service -Name 'WSearch' -Force -EA SilentlyContinue; Set-Service -Name 'WSearch' -StartupType Disabled -EA SilentlyContinue"}
$extra=[pscustomobject]@{Id='TGF-DEB-001';Quality=@{Blocked=$false};ApplyCommand="Stop-Service -Name 'DiagTrack'; Set-Service -Name 'DiagTrack' -StartupType Disabled"}
$catalog=@($valid,$extra)
if((Get-TGFServiceCandidate -Name WSearch -Target Disabled -State $mockState -Catalog $catalog) -ne 'TGF-EXE-023'){throw 'Matching stopped search service not eligible'}
foreach($type in 'Active','Pending','Missing','Unclear','Running','AlreadySet','Blocked','WrongTarget','WrongId','WrongCommand'){
 $state=$mockState.Clone();$choice=$valid.PSObject.Copy();$id='WSearch';$target='Disabled'
 switch($type){
  'Active' {$state.ActiveDependents=@('Example')}
  'Pending' {$state.UnclearDependents=1}
  'Missing' {$state.MissingRequired=@('Example')}
  'Unclear' {$state.UnclearRequired=1}
  'Running' {$state.State='Running'}
  'AlreadySet' {$state.StartMode='Disabled'}
  'Blocked' {$choice.Quality=@{Blocked=$true}}
  'WrongTarget' {$target='Manual'}
  'WrongId' {$choice.Id='TGF-FAKE'}
  'WrongCommand' {$choice.ApplyCommand="Stop-Service -Name WSearch; Set-Service -Name WSearch -StartupType Manual"}
 }
 if(Get-TGFServiceCandidate -Name $id -Target $target -State $state -Catalog @($choice)){throw "Unsafe candidate accepted $type"}
}
if(Get-TGFServiceCandidate -Name 'DiagTrack' -Target 'Disabled' -State $mockState -Catalog $catalog){throw 'Telemetry export should be unavailable'}
& {
 function Get-Service {param($Name,$ErrorAction)
  if($Name -eq 'MissingSvc'){Write-Error -Message 'missing' -ErrorId 'NoServiceFoundForGivenName' -ErrorAction Stop}
  if($Name -eq 'WSearch'){return [pscustomobject]@{Status='Stopped';DependentServices=@([pscustomobject]@{Name='Dependent';Status='Running'})}}
  return [pscustomobject]@{Name=$Name;Status='Running'}
 }
 function Get-CimInstance {param($ClassName,$Filter,$ErrorAction) [pscustomobject]@{Name='WSearch';StartMode='Manual'}}
 function Get-ItemProperty {param($LiteralPath,$ErrorAction) [pscustomobject]@{DependOnService=@('RpcSs','MissingSvc')}}
 $actual=Get-TGFServiceOverviewState -Name WSearch
 if(-not $actual.Available -or $actual.MissingRequired -notcontains 'MissingSvc' -or
    $actual.ActiveDependents -notcontains 'Dependent' -or $actual.UnclearRequired -ne 0){throw 'Dependency collection failed'}
}
$script:state=$mockState
function Get-TGFServiceOverviewState {param($Name)
 if($Name -eq 'WSearch'){return $script:state}
 if($Name -eq 'StorSvc'){return @{Available=$false;Missing=$false;Error='Nicht lesbar'}}
 if($Name -eq 'SharedAccess'){return @{Available=$false;Missing=$true}}
 return @{Available=$true;Missing=$false;StartMode='Auto';State='Running';ActiveDependents=@('X');UnclearDependents=0;DependentNames=@('X');RequiredNames=@();MissingRequired=@();UnclearRequired=0}
}
$rows=@(Get-TGFServiceComparison -Baseline $baseline -Catalog $catalog)
if($rows.Count -ne 8 -or @($rows|Where-Object CanExport).Count -ne 1 -or
   ($rows|Where-Object Name -eq 'StorSvc').Difference -ne 'Unbekannt' -or
   ($rows|Where-Object Name -eq 'SharedAccess').Difference -ne 'Fehlt'){throw 'Read-only service comparison failed'}
$row=$rows|Where-Object Name -eq 'WSearch';$row.Select=$true
$profile=New-TGFServiceProfile -Rows $rows -Catalog $catalog
if($profile.formatVersion -ne 2 -or $profile.tweaks.Count -ne 1 -or $profile.tweaks[0] -ne 'TGF-EXE-023'){throw 'Wrong portable TGF selection'}
. (Join-Path $root 'gui\StartCenter.ps1')
$imported=Read-TGFSelectionProfile -Json ($profile|ConvertTo-Json -Depth 4 -Compress) -Index @{'TGF-EXE-023'=$valid}
if($imported.tweaks.Count -ne 1 -or $imported.tweaks[0] -ne 'TGF-EXE-023'){throw 'Profile is incompatible with TGF import'}

$script:state=$mockState.Clone();$script:state.State='Running'
$blocked=$false;try {New-TGFServiceProfile -Rows $rows -Catalog $catalog}catch{$blocked=$true}
if(-not $blocked){throw 'Stale service state accepted for export'}
$cancelled=$false;try {Get-TGFServiceComparison -Baseline $baseline -Catalog $catalog -Sync @{CancelRequested=$true}}catch [OperationCanceledException]{$cancelled=$true}
if(-not $cancelled){throw 'Cancellation failed'}
. (Join-Path $root 'gui\ServiceOverviewView.ps1')
if(-not (Show-TGFServiceOverview -SelfTest).Success){throw 'WPF failed'}
'PASS official baseline, simulated services and dependencies, guarded profile export, stale-state rejection, cancellation and WPF'
