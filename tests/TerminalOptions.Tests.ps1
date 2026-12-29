#Requires -Version 5.1
# Memory-only. No terminal process and no access to the user's settings.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\src\core\TerminalOptions.ps1')
Initialize-TGFEditor
$mock=@'
﻿{
  // Preserve profile-specific options and comments
  "profiles": {"list":[{"commandline":"C:\\a\\a.exe --arg \"a,b\"","copyOnSelect":true,},],},
  "other": [1.01,2e-6,null,{}],
  "showResizeOverlay" : /* before */ true, // keep
  "tabWidthMode": "titleLength",
}
'@
$script:doc=$mock
$script:records=@{}
function Read-TGFTerminalFile {param($Definition) $script:doc}
function Save-TGFPreferenceFile {param($Definition,$Before,$After)
 if($Before -cne $script:doc){throw 'Concurrent modification'}
 $script:doc=$After
}
function Read-TGFPreferenceBackup {param($Definition) $script:records[$Definition.Backup]}
function Save-TGFPreferenceBackup {param($Definition,$Record)
 if($script:records.ContainsKey($Definition.Backup)){throw 'Backup collision'}
 $script:records[$Definition.Backup]=$Record
}
function Remove-TGFPreferenceBackup {param($Definition) $script:records.Remove($Definition.Backup)}
if($script:TerminalOptions.Count -ne 21){throw 'Option count'}
foreach($id in $script:TerminalOptions.Keys){
 $definition=Get-TGFTerminalDefinition 'Stable' $id
 $init=Get-TGFPreferenceValue $definition $script:doc
 if($id -eq 'copyOnSelect' -and $init -ne '@missing'){throw 'Nested key selected'}
 $change=$definition.Choices.Keys|Where-Object {$_ -cne $init}|Select-Object -First 1
 $r=Set-TGFTerminalPreference Stable $id $init $change
 if(-not $r.Success -or $doc -ceq $mock -or $script:records.Count -ne 1){throw "No change $id"}
 $r=Set-TGFTerminalPreference Stable $id $change -Undo
 if(-not $r.Success -or $doc -cne $mock -or $script:records.Count){throw "Destructive restore $id"}
}
$null=Set-TGFTerminalPreference Preview tabWidthMode '"titleLength"' '"compact"'
$script:doc=$doc.Replace('"compact"','"equal"')
$rejected=$false;try{$null=Set-TGFTerminalPreference Preview tabWidthMode '"equal"' -Undo}catch{$rejected=$true}
if(-not $rejected -or $records.Count -ne 1){throw 'Changed value overwritten'}
$script:doc=$doc.Replace('"equal"','"compact"').Replace('keep','foreign edit')
$null=Set-TGFTerminalPreference Preview tabWidthMode '"compact"' -Undo
if($doc -cne $mock.Replace('keep','foreign edit')){throw 'Unrelated changes overwritten'}
foreach($bad in '{"a":1,"a":2}','{"a":1,"\u0061":2}','{"a":null} false','{"a":{','{"a":[5,,]}','{ /*','{"a":+2}','{"a":"\u006z"}'){
 $rejected=$false;try{$null=[TGF.TerminalJson]::new($bad)}catch{$rejected=$true}
 if(!$rejected){throw 'Malformed JSON accepted'}
}
$rejected=$false
try{$null=Get-TGFTerminalDefinition Stable startupActions}catch{$rejected=$true}
if(-not $rejected){throw 'Command option accepted'}
. (Join-Path $PSScriptRoot '..\src\gui\TerminalOptionsView.ps1')
if(-not (Show-TGFTerminalOptions -SelfTest).Success){throw 'UI failed'}
'PASS 21 terminal round trips, comments, escaped duplicates, conflict handling and UI'
