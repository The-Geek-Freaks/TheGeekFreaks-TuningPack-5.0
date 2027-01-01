#Requires -Version 5.1
# Only a newly created fixture tree is scanned.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
Add-Type -Path (Join-Path $root 'src\core\FileSurvey.cs')
$path=Join-Path ([IO.Path]::GetTempPath()) ('tgf-survey-'+[guid]::NewGuid().ToString('N'))
if(Test-Path -LiteralPath $path){throw 'Fixture collision'}
$null=New-Item -ItemType Directory -Path $path -ErrorAction Stop
$fixture=Join-Path $path 'Data'
$sub=Join-Path $fixture 'Daten ä'
$null=New-Item -ItemType Directory -Path $sub -Force
$first=Join-Path $fixture 'one.bin'
$second=Join-Path $sub 'zwei.dat'
$third=Join-Path $sub 'other.bin'
$empty=Join-Path $fixture 'empty'
$large=Join-Path $fixture 'large.bin'
$hard=Join-Path $fixture 'link.bin'
$junction=Join-Path $fixture 'Junction'
$knownFiles=@($first,$second,$third,$empty,$large,$hard)
function Get-Report($Scan){
    $task=$Scan.Start()
    if(-not $task.Wait(20000)){throw 'Scan timeout'}
    return $task.GetAwaiter().GetResult()
}
try{
    [IO.File]::WriteAllText($first,'aaaa')
    [IO.File]::WriteAllText($second,'aaaa')
    [IO.File]::WriteAllText($third,'bbbb')
    [IO.File]::WriteAllText($empty,'')
    [IO.File]::WriteAllText($large,'a longer value')
    $null=New-Item -ItemType HardLink -Path $hard -Target $first
    $null=New-Item -ItemType Junction -Path $junction -Target $path
    $r=Get-Report ([TGF.FileSurvey]::new($fixture,1))
    if($r.Files -ne 5 -or $r.Folders -ne 2 -or $r.HardLinks -ne 1 -or $r.Skipped -ne 1 -or $r.Limited){throw ('Unexpected counts '+($r|ConvertTo-Json -Compress -Depth 3))}
    if($r.Groups -ne 1 -or $r.ExtraBytes -ne 4 -or $r.Duplicates.Count -ne 2 -or $r.Duplicates.FullName -notcontains $second -or $r.Duplicates.FullName -contains $third){throw 'False duplicate or missed copy'}
    if($r.Duplicates[0].Digest -ne (Get-FileHash -LiteralPath $first -Algorithm SHA256).Hash -or $r.Hashed -ne 3 -or $r.HashedBytes -ne 12){throw 'Hash comparison failed'}
    if($r.Largest[0].FullName -ne $large -or $r.Bytes -ne 26 -or $r.Types.Count -ne 3 -or $r.Types[0].Bytes -ne 22){throw 'Bad size or extension totals'}
    $map=@([TGF.FileSurvey]::MapChildren($r,$fixture,''))
    $dir=@($map|Where-Object {$_.Path -eq $sub})
    if($dir.Count -ne 1 -or !$dir[0].IsFolder -or $dir[0].Bytes -ne 8 -or ($map|Measure-Object -Property Bytes -Sum).Sum -ne 26){throw 'Incorrect treemap totals or hardlink counted twice'}
    $filtered=@([TGF.FileSurvey]::MapChildren($r,$sub,'.dat'))
    if($filtered.Count -ne 1 -or $filtered[0].Path -ne $second -or $filtered[0].Bytes -ne 4){throw 'Treemap extension filter failed'}
    $noExtension=@([TGF.FileSurvey]::MapChildren($r,$fixture,'—'));if($noExtension.Count -ne 1 -or $noExtension[0].Path -ne $empty){throw 'Extensionless filter failed'}
    . (Join-Path $root 'src\gui\FileSurveyView.ps1')
    if(!(Show-TGFFileSurvey -SelfTest -SelfTestReport $r).Success){throw 'Treemap WPF self-test failed'}
    $export=ConvertTo-Json -InputObject (ConvertTo-TGFFileTypeSummary $r) -Depth 4
    if($export.Contains($fixture) -or $export.Contains('FullName') -or $export -notmatch 'tgf-filesurvey-types-v1'){throw 'Aggregate export leaked paths or wrong schema'}
    try{$null=[TGF.FileSurvey]::MapChildren($r,$path,'');throw 'Outside root accepted'}catch{if($_.Exception.Message -eq 'Outside root accepted'){throw}}
    $r=Get-Report ([TGF.FileSurvey]::new($fixture,5))
    if($r.Hashed -or $r.Groups -or $r.Files -ne 5){throw 'Minimum affected totals or ignored'}
    $r=Get-Report ([TGF.FileSurvey]::new($fixture,1,100,6))
    if(-not $r.Limited -or $r.Groups -or $r.HashedBytes){throw 'Hash budget ignored'}
    $r=Get-Report ([TGF.FileSurvey]::new($fixture,1,2,100))
    if(-not $r.Limited){throw 'Visit cap missing'}
    $scan=[TGF.FileSurvey]::new($fixture,1);$scan.Cancel()
    try{$null=Get-Report $scan;throw 'Accepted cancelled result'}catch{if($_.Exception.GetBaseException() -isnot [OperationCanceledException]){throw}}
    foreach($invalid in '\\localhost\C$\tmp','..\file',($first+':stream'),(Join-Path $junction 'Data\one.bin')){
        try{$null=[TGF.FileUsers]::CheckFile($invalid);throw 'Path accepted'}catch{if($_.Exception.Message -eq 'Path accepted'){throw}}
    }
    $handle=[IO.File]::Open($first,'Open','ReadWrite','None')
    try{
        $inUse=Get-Report ([TGF.FileSurvey]::new($fixture,1))
        if($inUse.Groups -or $inUse.Skipped -lt 2){throw 'Inaccessible file was compared'}
        $task=[TGF.FileUsers]::Query($first)
        if(-not $task.Wait(20000)){throw 'Lock query timeout'}
        $locks=$task.GetAwaiter().GetResult()
        if($locks.Users.Pid -notcontains $PID){throw 'Restart Manager did not report this process'}
    }finally{$handle.Dispose()}
    $clear=[TGF.FileUsers]::Query($first).GetAwaiter().GetResult()
    if(@($clear.Users|Where-Object Pid -eq $PID).Count){throw 'Phantom lock after release'}
    if([IO.File]::ReadAllText($first) -ne 'aaaa'){throw 'File changed'}
}finally{
    # Remove the link itself, never follow it. The fixture has a unique name and a fixed set of files.
    if(Test-Path -LiteralPath $junction){[IO.Directory]::Delete($junction,$false)}
    foreach($file in $knownFiles){if(Test-Path -LiteralPath $file){[IO.File]::Delete($file)}}
    foreach($folder in @($sub,$fixture,$path)){[IO.Directory]::Delete($folder,$false)}
}
'PASS SHA-256, same-size negatives, hard links, junction, concurrency, budgets, cancellation, holder PID and release'
