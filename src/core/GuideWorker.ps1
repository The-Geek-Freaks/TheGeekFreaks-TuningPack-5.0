#Requires -Version 5.1
# The desktop passes only a profile, IDs, account SID, digest and optional journal session.
param(
    [Parameter(Mandatory)][ValidatePattern('^Easy[A-Za-z]{2,40}$')][string]$Preset,
    [Parameter(Mandatory)][ValidatePattern('^TGF-[A-Za-z0-9_-]+(,TGF-[A-Za-z0-9_-]+){0,7}$')][string]$Selection,
    [Parameter(Mandatory)][ValidatePattern('^S-[0-9-]+$')][string]$Account,
    [Parameter(Mandatory)][ValidatePattern('^[0-9A-F]{64}$')][string]$Digest,
    [ValidatePattern('^Guide\.Easy[A-Za-z]{2,40}\.[a-f0-9]{32}$')][string]$Previous
)
$ErrorActionPreference='Stop'
try {
    if([Security.Principal.WindowsIdentity]::GetCurrent().User.Value -cne $Account){exit 7}
    . (Join-Path $PSScriptRoot 'TweakEngine.ps1')
    . (Join-Path $PSScriptRoot 'SetupPlan.ps1')
    . (Join-Path $PSScriptRoot 'GuidedSetup.ps1')
    $result=Invoke-TGFGuideChange -Profile $Preset -Ids ($Selection -split ',') -Sid $Account -Hash $Digest -UndoSession $Previous -Confirmed
    if($null -eq $result.Code){throw 'Kein Ergebnis vom Assistenten.'}
    exit ([int]$result.Code)
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 3
}
