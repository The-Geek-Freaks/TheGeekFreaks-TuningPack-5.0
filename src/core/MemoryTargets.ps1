#Requires -Version 5.1
# One receipt per machine setting, shared by the catalog aliases of that setting.
$script:TGFMemoryTargetFolder=Join-Path $env:LOCALAPPDATA 'TGF5\memory-targets'
$script:TGFMemoryAliases=@{
    MemoryCompression=@('TGF-HCS-009','TGF-LATE-010','TGF-MEM-007-MEMORY-HARDCORE','TGF-MEM-001-MEMORY-RAM','TGF-RAM-001')
    PageCombining=@('TGF-LATE-011','TGF-MEM-010-MEMORY-HARDCORE','TGF-RAM-002')
    ApplicationPreLaunch=@('TGF-RAM-003')
}
function Get-TGFMemoryTargetPlan {
    param([string]$Id,[string]$Command)
    if($Command -cnotmatch '\A(Enable|Disable)-MMAgent -(MemoryCompression|PageCombining|ApplicationPreLaunch)(?: -(?:EA|ErrorAction) SilentlyContinue)?\z'){return}
    $name=$Matches[2]
    $wanted=($name -ceq 'ApplicationPreLaunch')
    if(($Matches[1] -ceq 'Enable') -ne $wanted -or $Id -cnotin $script:TGFMemoryAliases[$name]){return}
    [pscustomobject]@{Id=$Id;Name=$name;Enabled=$wanted}
}
function Get-TGFMemoryTargetPath {
    param([ValidateSet('MemoryCompression','PageCombining','ApplicationPreLaunch')][string]$Name)
    Join-Path $script:TGFMemoryTargetFolder ($Name+'.json')
}
function Get-TGFMemoryState {
    $module=Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\Modules\MMAgent\MMAgent.psd1'
    if(!(Test-Path -LiteralPath $module -PathType Leaf)){throw (Get-TGFRollbackText 'Die Windows-Speicherverwaltung ist hier nicht verfügbar.')}
    Import-Module $module -Scope Local -ErrorAction Stop
    $state=MMAgent\Get-MMAgent -ErrorAction Stop
    foreach($name in $script:TGFMemoryAliases.Keys){
        if($state.$name -isnot [bool]){throw (Get-TGFRollbackText 'Windows meldet keinen eindeutigen Speicherstatus.')}
    }
    $state
}
function Wait-TGFMemoryTarget {
    param([string]$Name,[bool]$Enabled)
    # The Windows 10 provider may expose the previous state for several seconds.
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $seen=$false
    for($i=0;$i -lt 40 -and $clock.Elapsed.TotalSeconds -lt 20;$i++){
        $match=((Get-TGFMemoryState).$Name -eq $Enabled)
        if($match -and $seen){return}
        $seen=$match
        Start-Sleep -Milliseconds 500
    }
    throw (Get-TGFRollbackText 'Windows bestätigt die Speicheroption nicht. Sicherung bleibt erhalten.')
}
function Set-TGFMemoryTarget {
    param([ValidateSet('MemoryCompression','PageCombining','ApplicationPreLaunch')][string]$Name,[bool]$Enabled)
    Assert-TGFWriteAccess
    Import-Module (Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\Modules\MMAgent\MMAgent.psd1') -Scope Local -ErrorAction Stop
    $options=@{$Name=$true;ErrorAction='Stop'}
    if($Enabled){MMAgent\Enable-MMAgent @options}else{MMAgent\Disable-MMAgent @options}
}
function Read-TGFMemoryTargetSnapshot {
    param([string]$Name)
    $path=Get-TGFMemoryTargetPath $Name
    if(!(Test-Path -LiteralPath $path)){return}
    $file=Get-Item -LiteralPath $path -ErrorAction Stop
    $bad=Get-TGFRollbackText 'Die Sicherung der Speicheroption ist ungültig.'
    if($file.Length -gt 4096 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw $bad}
    $saved=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    if(!$saved -or $saved -is [array] -or $saved.Version -ne 1 -or $saved.Name -isnot [string] -or
       $saved.Name -cne $Name -or $saved.Id -isnot [string] -or $saved.Id -cnotin $script:TGFMemoryAliases[$Name] -or
       $saved.Original -isnot [bool] -or $saved.Original -eq ($Name -ceq 'ApplicationPreLaunch')){throw $bad}
    $saved
}
function Invoke-TGFMemoryTargetChange {
    [CmdletBinding()]param([Parameter(Mandatory)]$Plan,[switch]$Undo,[switch]$KeepSnapshot)
    Assert-TGFWriteAccess
    Invoke-TGFSerialized {
        $name=$Plan.Name
        if($name -isnot [string] -or $name -cnotin $script:TGFMemoryAliases.Keys -or
           $Plan.Id -isnot [string] -or $Plan.Id -cnotin $script:TGFMemoryAliases[$name] -or
           $Plan.Enabled -isnot [bool] -or $Plan.Enabled -ne ($name -ceq 'ApplicationPreLaunch')){throw 'Invalid MMAgent target'}
        $file=Get-TGFMemoryTargetPath $name
        $saved=Read-TGFMemoryTargetSnapshot $name
        $current=(Get-TGFMemoryState).$name
        if($Undo){
            if(!$saved -or $saved.Id -cne $Plan.Id){throw (Get-TGFRollbackText 'Keine passende Sicherung für diese Speicheroption.')}
            $target=$saved.Original
        }else{
            if($saved){throw ((Get-TGFRollbackText 'Zuerst die vorhandene Speicheränderung zurücknehmen.')+' '+$saved.Id)}
            $target=$Plan.Enabled
            if($current -eq $target){throw (Get-TGFRollbackText 'Speicheroption bereits gesetzt.')}
            [void][IO.Directory]::CreateDirectory($script:TGFMemoryTargetFolder)
            $record=@{Version=1;Id=$Plan.Id;Name=$name;Original=$current}
            $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress))
            $stream=[IO.File]::Open($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        }
        if((Get-TGFMemoryState).$name -ne $current){throw (Get-TGFRollbackText 'Die Speicheroption wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.')}
        if($current -ne $target){$null=Set-TGFMemoryTarget $name $target}
        Wait-TGFMemoryTarget $name $target
        if($Undo -and !$KeepSnapshot){Remove-Item -LiteralPath $file -ErrorAction Stop}
        @{Success=$true;Changed=($current -ne $target);Name=$name;Enabled=$target}
    }
}
