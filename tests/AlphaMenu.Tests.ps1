#Requires -Version 5.1
# Exercise the exact isolated scope used when the catalog opens a local selection.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$oldLocal=$env:LOCALAPPDATA
$dir=Join-Path ([IO.Path]::GetTempPath()) ('tgf-alpha-menu-'+[guid]::NewGuid().ToString('N'))
if(Test-Path $dir){throw 'Duplicate fixture'}
try{
    $env:LOCALAPPDATA=$dir
    . (Join-Path $root 'src\gui\StartCenter.ps1')
    $records=Get-Content (Join-Path $root 'src\config\alpha-5.0.3-profiles.json') -Raw -Encoding UTF8|ConvertFrom-Json
    $old=@($records|Where-Object id -eq 'Ultimate')
    if($old.Count -ne 1 -or $old[0].tweaks.Count -ne 394){throw 'Original Ultimate missing'}
    $current=Get-Content (Join-Path $root 'src\profiles\Ultimate.json') -Raw -Encoding UTF8|ConvertFrom-Json
    $index=@{};foreach($id in $current.tweaks){$index[$id]=$true}
    if(Get-Command Resolve-TGFImportPlan -ErrorAction SilentlyContinue){throw 'Unexpected global import'}
    $selection=Open-TGFLocalSelectionProfile -Json ($old[0]|ConvertTo-Json -Depth 4) -Index $index -PreferOriginal -SelfTest
    if(($selection.tweaks -join ',') -cne ($current.tweaks -join ',')){throw 'Menu copy differs from reviewed selection'}
    if(@(Get-ChildItem (Join-Path $dir 'TGF5\custom_profiles') -File).Count -ne 1){throw 'Copy not saved exactly once'}
    'PASS standalone alpha menu, 394 original entries, choice and saved copy'
}finally{
    $env:LOCALAPPDATA=$oldLocal
    if([IO.Directory]::Exists($dir) -and (Split-Path $dir -Parent).TrimEnd('\') -eq [IO.Path]::GetTempPath().TrimEnd('\') -and (Split-Path $dir -Leaf) -match '^tgf-alpha-menu-[a-f0-9]{32}$'){[IO.Directory]::Delete($dir,$true)}
}
