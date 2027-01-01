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
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Entry)
    # The rollback engine only accepts individual tweak records. A separate
    # stream keeps summaries out of its active-ID and recovery calculations.
    if($Entry.Type -notin 'Tweak','NIC','HardcoreNIC','SmartOpt','Profile','Bonding','Plugin' -or
       $Entry.Id -isnot [string] -or $Entry.Id -cnotmatch '^[A-Za-z0-9._-]{1,128}$' -or
       $Entry.Success -isnot [bool] -or $Entry.Action -notin 'Apply','Undo','Probe'){
        throw 'Invalid activity record.'
    }
    $dir=Join-Path $env:LOCALAPPDATA 'TGF5'
    $file=Join-Path $dir 'activity-5.0.jsonl'
    foreach($p in $dir,$file){
        if((Test-Path -LiteralPath $p) -and ((Get-Item -LiteralPath $p -Force -ErrorAction Stop).Attributes -band [IO.FileAttributes]::ReparsePoint)){
            throw 'Linked activity path.'
        }
    }
    [void][IO.Directory]::CreateDirectory($dir)
    $line=$Entry|ConvertTo-Json -Compress -Depth 6
    Add-Content -LiteralPath $file -Value $line -Encoding UTF8 -ErrorAction Stop
}

function Write-TGFActivity {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Type,
        [Parameter(Mandatory)][string]$Id,
        [ValidateSet('Apply','Undo','Probe')][string]$Action='Apply',
        [Parameter(Mandatory)][bool]$Success,
        [int]$Count=0,
        [string]$Message='',
        [string]$SessionId=''
    )
    try {
        $summary=[ordered]@{
            Timestamp=[DateTimeOffset]::UtcNow.ToString('o')
            Type=$Type; Id=$Id; Action=$Action; Success=$Success
            Count=$Count; SessionId=$SessionId
            Message=$Message.Substring(0,[Math]::Min(512,$Message.Length))
        }
        Write-TGFUnifiedJournal -Entry $summary
    } catch { Write-Warning "Activity could not be recorded. $_" }
}

function Get-TGFJournalEntries {
    [CmdletBinding()]
    param([string]$Type,[string]$Id,[string]$Action,[int]$Last=0,[string]$Search='')
    $dir=Join-Path $env:LOCALAPPDATA 'TGF5'
    if(!(Test-Path -LiteralPath $dir -PathType Container)){return}
    if((Get-Item -LiteralPath $dir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked activity folder.'}
    $list=[Collections.Generic.List[object]]::new()
    foreach($name in 'journal-v51.jsonl','activity-5.0.jsonl'){
        $file=Join-Path $dir $name
        if(!(Test-Path -LiteralPath $file -PathType Leaf)){continue}
        if((Get-Item -LiteralPath $file -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked activity file.'}
        $index=0
        foreach($line in [IO.File]::ReadLines($file,[Text.Encoding]::UTF8)){
            $index++
            if([string]::IsNullOrWhiteSpace($line)){continue}
            try {
                $obj=ConvertFrom-Json -InputObject $line -ErrorAction Stop
                $key=if($obj.TweakId){$obj.TweakId}else{$obj.Id}
                $group=if($obj.Type){$obj.Type}elseif($key -eq 'HARDCORE-NIC-10GBE'){'HardcoreNIC'}else{'Tweak'}
                if (!$key -or $obj.Success -isnot [bool] -or !$obj.Timestamp -or $obj.Action -notin 'Apply','Undo','Probe'){throw 'Invalid entry'}
                $time=$obj.Timestamp
                if($time.PSObject.Properties['value']){$time=$time.value}
                $stamp=if($time -is [DateTime]){[DateTimeOffset]$time}
                       elseif($time -match '^/Date\((-?\d+)(?:[+-]\d{4})?\)/$'){[DateTimeOffset]::FromUnixTimeMilliseconds([long]$Matches[1])}
                       else{[DateTimeOffset]::Parse($time,[Globalization.CultureInfo]::InvariantCulture)}
                $info=if($obj.Message){$obj.Message}elseif($obj.ErrorMessage){$obj.ErrorMessage}else{''}
                $row=[pscustomobject]@{
                    Timestamp=$stamp.ToLocalTime().DateTime;Type=$group;Id=$key;TweakId=$key;Action=$obj.Action
                    Success=$obj.Success;Count=if($obj.PSObject.Properties['Count']){[int]$obj.Count}elseif($obj.Success){1}else{0}
                    Message=$info;SessionId=$obj.SessionId;Source=$name;Line=$index
                }
            }catch{
                $row=[pscustomobject]@{Timestamp=[datetime]::MinValue;Type='Invalid';Id="$name #$index";TweakId='';Action='';Success=$false;Count=0;Message='Invalid record';SessionId='';Source=$name;Line=$index}
            }
            if($Type -and $row.Type -ne $Type){continue}
            if($Id -and $row.Id -ne $Id){continue}
            if($Action -and $row.Action -ne $Action){continue}
            if($Search -and "$($row.Id) $($row.Message) $($row.SessionId)".IndexOf($Search,[StringComparison]::OrdinalIgnoreCase) -lt 0){continue}
            $list.Add($row)
        }
    }
    $sorted=$list|Sort-Object Timestamp,Line -Descending
    if($Last -gt 0){return $sorted|Select-Object -First $Last}
    return $sorted
}

# Export functions
if ($MyInvocation.MyCommand.ScriptBlock.Module) {
    Export-ModuleMember -Function @(
        'New-TGFJournalEntry',
        'Write-TGFUnifiedJournal',
        'Write-TGFActivity',
        'Get-TGFJournalEntries'
    )
}
