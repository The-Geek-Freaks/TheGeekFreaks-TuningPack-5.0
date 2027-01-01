#Requires -Version 5.1
param([string]$AlphaDir)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$prior=$env:LOCALAPPDATA
$fixture=Join-Path ([IO.Path]::GetTempPath()) ('TGF-Import-'+[guid]::NewGuid().ToString('N'))
if(Test-Path -LiteralPath $fixture){ throw 'Fixture already exists' }
[void][IO.Directory]::CreateDirectory($fixture)
try {
    $env:LOCALAPPDATA=$fixture
    . (Join-Path $root 'src\core\TweakEngine.ps1') -ReadOnly
    . (Join-Path $root 'src\core\ProfileManager.ps1')
    . (Join-Path $root 'src\gui\ProfileMigration.ps1')
    . (Join-Path $root 'src\gui\StartCenter.ps1')
    # All fixtures share one immutable catalog. Avoid parsing every JSON file
    # again for each preview, validation and save within this isolated test.
    $script:migrationCatalog=@(Get-TGFTweakCatalog)
    function Get-TGFTweakCatalog { $script:migrationCatalog }
    $index=@{}
    foreach($item in $script:migrationCatalog){$index[$item.Id]=$item}
    $script:applyCalls=0
    function Invoke-TGFProfileFromData { $script:applyCalls++; throw 'Unexpected Apply' }
    $json='{"name":"Alpha","tweaks":["TGF-FPS-009"]}'
    $a=Import-TGFProfile -JsonString $json -Preview
    if(!$a.Success -or $a.Plan.Ambiguous.Count -ne 1 -or $a.Plan.Items[0].Options.Count -ne 2){ throw "Mapping lost. $($a.Error)" }
    $id='TGF-FPS-009-FPS-GAMING'
    $choice=@{'TGF-FPS-009'=$id}
    foreach($bad in @{}, @{'TGF-FPS-009'='skip'}, @{'TGF-FPS-009'='TGF-VIS-014'}, @{other=$id}){
        if((Import-TGFProfile -JsonString $json -MigrationChoices $bad).Success){throw 'Invalid choice accepted'}
    }
    foreach($bad in $json,'{"name":"Test","tweaks":["unknown"]}','{"name":"Test","tweaks":["TGF-FPS-009","TGF-FPS-009"]}'){
        if((Import-TGFProfile -JsonString $bad).Success){ throw 'Invalid or ambiguous import' }
    }
    if((Import-TGFProfile -JsonString $json -Apply -MigrationChoices $choice).Success){throw 'Unsafe Apply'}
    if(@(Get-ChildItem -LiteralPath $script:CustomProfilesPath).Count){throw 'Preview or rejected import created a file'}
    $opened=Open-TGFLocalSelectionProfile -Json $json -Index $index -SelfTest
    if($opened.tweaks.Count -ne 1 -or $opened.tweaks[0] -cne $id){throw 'Main tool import lost the selected target'}
    $rejected=$false
    try { $null=Read-TGFSelectionProfile -Json $json -Index $index } catch { $rejected=$true }
    if(!$rejected){throw 'Ambiguous online import accepted'}
    foreach($en in $false,$true){
        $options=Show-TGFProfileMigration -Plan $a.Plan -SelfTest -English:$en
        if($options.MigrationChoices['TGF-FPS-009'] -cne $id){throw 'Wrong target in UI'}
        $b=Import-TGFProfile -JsonString $json @options
        if(!$b.Success -or $b.Applied){throw "Save failed. $($b.Error)"}
        $saved=Get-Content -LiteralPath $b.ImportedPath -Raw -Encoding UTF8|ConvertFrom-Json
        if($saved.tweaks -isnot [array] -or $saved.tweaks.Count -ne 1 -or $saved.tweaks[0] -cne $id){throw 'Wrong saved ID'}
    }
    $profiles=@(Get-ChildItem -LiteralPath $script:ProfilesPath -Filter '*.json')
    foreach($file in $profiles){
        $preview=Import-TGFProfile -Path $file.FullName -Preview
        if(!$preview.Success -or $preview.Plan.NeedsReview){throw "Current preset rejected $($file.Name) $($preview.Error)"}
    }
    $migrated=0
    $archive=Get-Content (Join-Path $root 'src\config\alpha-5.0.3-profiles.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    if(@($archive.id|Sort-Object -Unique).Count -ne 8){throw 'Missing original presets'}
    foreach($old in $archive){
        $json=ConvertTo-Json -InputObject $old -Depth 4 -Compress
        $plan=Import-TGFProfile -JsonString $json -Preview
        if(!$plan.Success -or $plan.Plan.Preset.id -cne $old.id -or $plan.Plan.Items.Count -ne $old.tweaks.Count){throw "Original alpha selection changed $($old.id)"}
        if($AlphaDir){
            $source=Get-Content (Join-Path $AlphaDir ($old.id+'.json')) -Raw -Encoding UTF8|ConvertFrom-Json
            if(($old.tweaks -join ',') -cne ($source.tweaks -join ',')){throw 'Bundled list differs from original'}
        }
    }
    if($AlphaDir){
        $sources=@(Get-ChildItem -LiteralPath $AlphaDir -Filter '*.json')
        if($sources.Count -ne 8){throw 'Expected all eight original profiles'}
        foreach($file in $sources){
            $raw=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
            $a=Import-TGFProfile -JsonString $raw -Preview
            if(!$a.Success -or !$a.Plan.NeedsReview -or $a.Plan.Preset.id -cne $file.BaseName){throw "Alpha not identified $file $($a.Error)"}
            $opts=Show-TGFProfileMigration -Plan $a.Plan -English:([bool]($migrated%2)) -SelfTest
            $b=Import-TGFProfile -JsonString $raw @opts
            if(!$b.Success -or $b.Applied -or !$opts.UseCurrentPreset){throw "Migration failed $file $($b.Error)"}
            $saved=Get-Content -LiteralPath $b.ImportedPath -Raw -Encoding UTF8|ConvertFrom-Json
            if(($saved.tweaks -join ',') -cne ($a.Plan.Preset.tweaks -join ',') -or $saved.id -eq $file.BaseName){throw 'Preset mismatch'}
            $copy=$raw|ConvertFrom-Json
            $copy.tweaks=@($id)
            if((Import-TGFProfile -JsonString ($copy|ConvertTo-Json -Depth 10) -UseCurrentPreset).Success){throw 'Invalid preset fingerprint accepted'}
            $migrated++
        }
    }
    if($script:applyCalls -ne 0){throw 'Side effects during migration'}
    "PASS import DE/EN, current=$($profiles.Count), original alpha=$migrated, apply=$script:applyCalls"
} finally {
    $env:LOCALAPPDATA=$prior
    if($fixture -eq (Join-Path ([IO.Path]::GetTempPath()) (Split-Path $fixture -Leaf)) -and (Split-Path $fixture -Leaf) -match '^TGF-Import-[a-f0-9]{32}$'){
        Remove-Item -LiteralPath $fixture -Recurse -Force
    }
}
