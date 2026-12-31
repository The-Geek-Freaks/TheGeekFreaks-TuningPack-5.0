#Requires -Version 5.1
# Elevated one-shot for the DNS window. TGF5.exe checks the arguments and starts this file hidden.
# Exit codes: 0 done · 2 invalid call · 3 names did not resolve, previous setting active again · 4 failed, nothing kept
#             5 no saved setting · 6 incomplete restore · 7 stale preview, nothing changed
param([string]$Provider, [string]$PreviewId, [switch]$Undo)
$ErrorActionPreference = 'Stop'
try {
    if ($Undo.IsPresent -eq [bool]$Provider) { exit 2 }
    if (($Undo -and $PreviewId) -or ($Provider -and $PreviewId -cnotmatch '\A[0-9A-F]{64}\z')) { exit 2 }
    if ($Provider -and $Provider -cnotmatch '\A[A-Za-z][A-Za-z0-9]{1,39}\z') { exit 2 }
    . (Join-Path $PSScriptRoot 'DnsApply.ps1')
    if ($Undo) {
        $result = Restore-TGFDnsProviderServers
        if ($result.NoRecord) { exit 5 }
        exit 0
    }
    $result = Set-TGFDnsProviderServers -ProviderKey $Provider -PreviewId $PreviewId
    if ($result.Success) { exit 0 }
    if ($result.RolledBack) { exit 3 }
    exit 4
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    if ($_.Exception.Data -and $_.Exception.Data['TgfRestoreFailed']) { exit 6 }
    if ($_.Exception.Data -and $_.Exception.Data['TgfDrift']) { exit 7 }
    exit 4
}
