#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$path = Join-Path (Split-Path -Parent $PSScriptRoot) 'src\plugins\PluginManager.ps1'
$tokens = $null; $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw 'PluginManager parser errors' }
foreach ($name in @('Test-PluginSignature','Import-TGFPlugin')) {
    $fn = $ast.Find({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }, $true)
    Invoke-Expression $fn.Extent.Text
}
function Test-Path { param($LiteralPath, $PathType) return $true }
function Get-Content { param($LiteralPath, [switch]$Raw) return '{"id":"sample","name":"Sample","version":"1.0"}' }
function Get-ChildItem { param($LiteralPath, [switch]$File, [switch]$Recurse) return @([pscustomobject]@{Extension='.ps1';FullName='C:\mock\main.ps1'},[pscustomobject]@{Extension='.ps1';FullName='C:\mock\extra.ps1'}) }
function Get-AuthenticodeSignature { param($LiteralPath) return [pscustomobject]@{Status=$script:statuses[$LiteralPath]} }
$script:statuses = @{'C:\mock\main.ps1'='Valid';'C:\mock\extra.ps1'='Valid'}
$check = Test-PluginSignature 'C:\mock'; if (-not $check.Valid) { throw ($check | Out-String) }
$script:statuses['C:\mock\main.ps1']='NotSigned'
$script:statuses['C:\mock\extra.ps1']='HashMismatch'
if ((Test-PluginSignature 'C:\mock').Status -ne 'HashMismatch') { throw 'Tampered script incorrectly accepted alongside unsigned script' }
$script:statuses['C:\mock\extra.ps1']='Valid'
if ((Test-PluginSignature 'C:\mock').Status -ne 'NotSigned') { throw 'Unsigned script not detected' }
if ((Import-TGFPlugin -PluginId 'sample').Success) { throw 'Execution without explicit consent accepted' }
if ((Import-TGFPlugin -PluginId '../escape' -ConfirmExecution).Success) { throw 'Invalid plugin ID accepted' }
Write-Output 'PASS: signed, unsigned, tampered, explicit consent and invalid ID'