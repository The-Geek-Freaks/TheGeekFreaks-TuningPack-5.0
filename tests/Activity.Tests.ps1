#Requires -Version 5.1
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$original=$env:LOCALAPPDATA
$dir=Join-Path ([IO.Path]::GetTempPath()) ('tgf-activity-'+[guid]::NewGuid().ToString('N'))
if(Test-Path $dir){throw 'Duplicate fixture'}
try{
    $env:LOCALAPPDATA=$dir
    . (Join-Path $root 'src\gui\ActivityView.ps1')
    foreach($lang in 'de','en'){
        if(!(Show-TGFActivity -Language $lang -SelfTest).Success){throw "WPF $lang"}
    }
    Write-TGFActivity -Type SmartOpt -Id 'Smart' -Success $true -Count 3 -SessionId 'demo'
    Write-TGFActivity -Type Profile -Id 'TestProfile' -Success $false -Count 1
    Write-TGFActivity -Type NIC -Id 'Adapter' -Action Undo -Success $true
    $log=Join-Path $dir 'TGF5\journal-v51.jsonl'
    if(Test-Path $log){throw 'Summary event altered active tweak state'}
    $legacy=@{Timestamp=Get-Date;TweakId='TGF-ONE';Action='Apply';Success=$true}
    @((ConvertTo-Json $legacy -Compress),'{malformed')|Set-Content -LiteralPath $log -Encoding UTF8
    $all=@(Get-TGFJournalEntries)
    if($all.Count -ne 5 -or @($all | Where-Object Type -eq Invalid).Count -ne 1){throw 'Lost or malformed records'}
    if((Get-TGFJournalEntries -Type Tweak).Id -cne 'TGF-ONE'){throw 'Legacy mapping'}
    if((Get-TGFJournalEntries -Search demo).Count -ne 3){throw 'Session lookup'}
    if((Get-TGFJournalEntries -Action Undo).Type -ne 'NIC'){throw 'Wrong undo filter'}
    if(@(Get-TGFJournalEntries -Last 2).Count -ne 2){throw 'Last limit'}
    if((Get-TGFJournalEntries -Type Profile).Success){throw 'Failure counted as success'}
    'PASS merged history, type, session, undo, invalid row and WPF filters'
}finally{
    $env:LOCALAPPDATA=$original
    if([IO.Directory]::Exists($dir) -and (Split-Path $dir -Parent).TrimEnd('\') -eq [IO.Path]::GetTempPath().TrimEnd('\') -and (Split-Path $dir -Leaf) -match '^tgf-activity-[a-f0-9]{32}$'){[IO.Directory]::Delete($dir,$true)}
}
