#Requires -Version 5.1
$ErrorActionPreference='Stop'
$path=Join-Path $PSScriptRoot '..\src\gui\RgbSession.ps1'
$tokens=$null;$errors=$null;[void][Management.Automation.Language.Parser]::ParseFile($path,[ref]$tokens,[ref]$errors);if($errors.Count){throw $errors[0]}
foreach($language in 'de','en'){$r=& $path -SelfTest -Language $language;if(!$r.Success -or $r.Language -ne $language){throw 'SelfTest failed'}}
'PASS RGB self-test DE/EN; no devices accessed'
