#Requires -Version 5.1
# Generates a disposable local configuration. Sandbox is never launched.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\SandboxLab.ps1')
if((Get-TGFSandboxChoices).Count -ne 5){throw 'Allowlist changed'}
$bad=$false;try {New-TGFSandboxLab -Destination 'C:\mock' -SourceRoot 'C:\mock' -Ids @('TGF-UNKNOWN')}catch{$bad=$true}
if(-not $bad){throw 'Unknown tweak accepted'}
$text=Get-Content (Join-Path $PSScriptRoot '..\src\core\SandboxLab.ps1') -Raw
foreach($required in '<vGPU>Disable</vGPU>','<Networking>Disable</Networking>','<ClipboardRedirection>Disable</ClipboardRedirection>','WDAGUtilityAccount','registry-roundtrip','Invoke-TGFUndo') {if(-not $text.Contains($required)){throw "Missing $required"}}
if($text -match 'Start-Process.*Sandbox'){throw 'Unexpected host launch'}
$parent=Join-Path ([IO.Path]::GetTempPath()) ('TGF-SandboxTest-'+[guid]::NewGuid().ToString('N'))
$target=Join-Path $parent ('fixture-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($parent)
try {
 $source=Split-Path -Parent $PSScriptRoot
 $r=New-TGFSandboxLab -Destination $target -SourceRoot $source -AllEligible
 $wsb=[xml](Get-Content -LiteralPath $r.Configuration -Raw -Encoding UTF8)
 if($wsb.Configuration.vGPU -ne 'Disable' -or $wsb.Configuration.Networking -ne 'Disable' -or $wsb.Configuration.ClipboardRedirection -ne 'Disable' -or @($wsb.Configuration.MappedFolders.MappedFolder).Count -ne 3){throw 'Invalid WSB'}
 $guest=Get-Content -LiteralPath (Join-Path $target 'Pruefung.ps1') -Raw -Encoding UTF8
 $errors=$null;$null=[Management.Automation.Language.Parser]::ParseInput($guest,[ref]$null,[ref]$errors)
 if($errors.Count -or $guest -notmatch '\$full=\$true' -or $guest -notmatch 'Test-TGFSetupTweak' -or $guest -notmatch 'Write-TGFSandboxEvidence' -or $guest -notmatch 'if\(\$stop\)\{break\}'){throw 'Invalid guest script'}
} finally {
 if((Split-Path -Parent $target) -ne $parent -or [IO.Path]::GetFileName($target) -notmatch '^fixture-[0-9a-f]{32}$'){throw 'Unexpected cleanup target'}
 if(Test-Path -LiteralPath $target){Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction Stop}
 if((Test-Path -LiteralPath $parent) -and -not @(Get-ChildItem -LiteralPath $parent -Force).Count){Remove-Item -LiteralPath $parent -ErrorAction Stop}
}
. (Join-Path $PSScriptRoot '..\src\gui\SandboxLabView.ps1')
if(-not (Show-TGFSandboxLab -SelfTest).Success){throw 'WPF self-test failed'}
'PASS restricted choices, offline host, guard and WPF'
