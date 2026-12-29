#Requires -Version 5.1

<#
.SYNOPSIS
    Unified Journal Schema for all TGF operations
.DESCRIPTION
    Standardized journal entry format for Tweaks, NIC Tuning, Profiles, etc.
#>

class TGFJournalEntry {
    [datetime]$Timestamp
    [string]$Type  # Tweak, NIC, HardcoreNIC, SmartOpt, Profile, Bonding
    [string]$Id
    [string]$Action  # Apply, Undo
    [string]$User
    [string]$Build
    [hashtable]$StateBefore
    [hashtable]$StateAfter
    [bool]$Success
    [string]$ErrorMessage
    [hashtable]$Metadata  # Type-specific data
}

function New-TGFJournalEntry {
    <#
    .SYNOPSIS
        Create a standardized journal entry
    #>
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Tweak', 'NIC', 'HardcoreNIC', 'SmartOpt', 'Profile', 'Bonding')]
        [string]$Type,
        
        [Parameter(Mandatory)]
        [string]$Id,
        
        [Parameter(Mandatory)]
        [ValidateSet('Apply', 'Undo')]
        [string]$Action,
        
        [hashtable]$StateBefore = @{},
        [hashtable]$StateAfter = @{},
        [bool]$Success = $true,
        [string]$ErrorMessage = $null,
        [hashtable]$Metadata = @{}
    )
    
    return [PSCustomObject]@{
        Timestamp = Get-Date
        Type = $Type
        Id = $Id
        Action = $Action
        User = $env:USERNAME
        Build = (Get-CimInstance Win32_OperatingSystem).BuildNumber
        StateBefore = $StateBefore
        StateAfter = $StateAfter
        Success = $Success
        ErrorMessage = $ErrorMessage
        Metadata = $Metadata
    }
}

function Write-TGFUnifiedJournal {
    <#
    .SYNOPSIS
        Write unified journal entry to file
    #>
    param(
        [Parameter(Mandatory)]
        [PSCustomObject]$Entry
    )
    
    $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal-v51.jsonl"
    $journalDir = Split-Path $journalPath -Parent
    
    if (-not (Test-Path $journalDir)) {
        New-Item -Path $journalDir -ItemType Directory -Force | Out-Null
    }
    
    try {
        $json = $Entry | ConvertTo-Json -Compress
        Add-Content -Path $journalPath -Value $json -Encoding UTF8
    } catch {
        Write-Warning "Failed to write journal: $_"
    }
}

function Get-TGFJournalEntries {
    <#
    .SYNOPSIS
        Read journal entries with optional filtering
    #>
    param(
        [string]$Type,
        [string]$Id,
        [string]$Action,
        [int]$Last = 0
    )
    
    $journalPath = Join-Path $env:LOCALAPPDATA "TGF5\journal-v51.jsonl"
    if (-not (Test-Path $journalPath)) { return @() }
    
    $entries = Get-Content $journalPath | ForEach-Object {
        try { $_ | ConvertFrom-Json } catch { $null }
    } | Where-Object { $_ -ne $null }
    
    if ($Type) { $entries = $entries | Where-Object { $_.Type -eq $Type } }
    if ($Id) { $entries = $entries | Where-Object { $_.Id -eq $Id } }
    if ($Action) { $entries = $entries | Where-Object { $_.Action -eq $Action } }
    
    $entries = $entries | Sort-Object Timestamp -Descending
    
    if ($Last -gt 0) { $entries = $entries | Select-Object -First $Last }
    
    return $entries
}

# Export functions
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'New-TGFJournalEntry',
        'Write-TGFUnifiedJournal',
        'Get-TGFJournalEntries'
    )
}
