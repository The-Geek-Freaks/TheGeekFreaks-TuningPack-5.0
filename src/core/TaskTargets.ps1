#Requires -Version 5.1
# Exactly one allowlisted scheduled task. No registration, task execution or wildcards.
$script:TGFTaskTargetFolder=Join-Path $env:LOCALAPPDATA 'TGF5\task-targets'
$script:TGFAllowedTasks=@(
 '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator',
 '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip',
 '\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask',
 '\Microsoft\Windows\Maps\MapsUpdateTask',
 '\Microsoft\Windows\Maps\MapsToastTask',
 '\Microsoft\Windows\Speech\SpeechModelDownloadTask',
 '\Microsoft\XblGameSave\XblGameSaveTask',
 '\Microsoft\Windows\Maintenance\WinSAT'
)
function Get-TGFTaskTargetPlan {
 param([string]$Command)
 if([string]::IsNullOrWhiteSpace($Command)){return $null}
 $match=[regex]::Match($Command.Trim(),"(?i)^schtasks(?:\.exe)?\s+/change\s+/tn\s+'(?<path>\\[^'*?]+)'\s+/disable(?:\s+2>\`$null)?$")
 if(-not $match.Success){$match=[regex]::Match($Command.Trim(),"(?i)^Disable-ScheduledTask\s+-TaskName\s+'(?<path>\\[^'*?]+)'(?:\s+-(?:EA|ErrorAction)\s+SilentlyContinue)?$")}
 if(-not $match.Success){return $null}
 $path=$match.Groups['path'].Value
 $matches=@($script:TGFAllowedTasks|Where-Object {$_ -ieq $path})
 if($matches.Count -ne 1){return $null}
 return [pscustomobject]@{Version=1;Path=$matches[0];Enabled=$false}
}
function Get-TGFTaskTargetParts {
 param($Plan)
 if($Plan.Version -ne 1 -or $Plan.Enabled -isnot [bool] -or $Plan.Enabled -ne $false -or $Plan.Path -cnotin $script:TGFAllowedTasks){throw 'Unbekannter Aufgabenplan.'}
 $i=$Plan.Path.LastIndexOf('\')
 if($i -le 0 -or $i -eq $Plan.Path.Length-1){throw 'Ungültiger Aufgabenpfad.'}
 return @{TaskPath=$Plan.Path.Substring(0,$i+1);TaskName=$Plan.Path.Substring($i+1)}
}
function Get-TGFTaskDefinitionHash {
 param([string]$Xml)
 if([string]::IsNullOrWhiteSpace($Xml) -or $Xml.Length -gt 1MB){throw 'Ungültige Aufgabendefinition.'}
 $doc=[Xml.XmlDocument]::new();$doc.PreserveWhitespace=$false
 $settings=[Xml.XmlReaderSettings]::new();$settings.DtdProcessing=[Xml.DtdProcessing]::Prohibit;$settings.XmlResolver=$null
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($Xml),$settings)
 try{$doc.Load($reader)}finally{$reader.Dispose()}
 $enabled=$doc.SelectSingleNode('/*[local-name()="Task"]/*[local-name()="Settings"]/*[local-name()="Enabled"]')
 if($enabled){[void]$enabled.ParentNode.RemoveChild($enabled)}
 $hash=[Security.Cryptography.SHA256]::Create()
 try{return [Convert]::ToBase64String($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($doc.OuterXml)))}finally{$hash.Dispose()}
}
# The COM API looks up only the exact path and returns language-independent errors.
function Get-TGFRegisteredTask {
 param([Parameter(Mandatory)]$Plan)
 $parts=Get-TGFTaskTargetParts $Plan
 $service=New-Object -ComObject 'Schedule.Service' -ErrorAction Stop
 $service.Connect()
 try {
  $folder=$service.GetFolder($parts.TaskPath.TrimEnd('\'))
  $task=$folder.GetTask($parts.TaskName)
 }catch{
  $err=$_.Exception
  while($err){
   if($err.HResult -in -2147024894,-2147024893){return $null}
   $err=$err.InnerException
  }
  throw
 }
 if(!$task -or $task.Path -ine $Plan.Path -or $task.Enabled -isnot [bool]){throw 'Status oder Pfad der Aufgabe nicht eindeutig.'}
 return $task
}
function Get-TGFTaskTargetState {
 param([Parameter(Mandatory)]$Plan)
 $task=Get-TGFRegisteredTask $Plan
 if(!$task){return $null}
 [pscustomobject]@{Enabled=[bool]$task.Enabled;Running=([int]$task.State -notin 1,3);DefinitionHash=(Get-TGFTaskDefinitionHash $task.Xml)}
}
function Test-TGFTaskTargetPlan {
 param([Parameter(Mandatory)]$Plan)
 $state=Get-TGFTaskTargetState $Plan
 return ($null -ne $state -and -not $state.Enabled -and -not $state.Running)
}
function Set-TGFTaskTargetState {
 param($Plan,[bool]$Enabled,[string]$ExpectedHash)
 $task=Get-TGFRegisteredTask $Plan
 if(!$task -or [int]$task.State -notin 1,3 -or (Get-TGFTaskDefinitionHash $task.Xml) -cne $ExpectedHash){throw 'Aufgabe nicht bereit oder inzwischen geändert.'}
 $task.Enabled=$Enabled
}
function Save-TGFTaskTargetSnapshot {
 param([string]$Path,$Record)
 [void][IO.Directory]::CreateDirectory($script:TGFTaskTargetFolder)
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Read-TGFTaskTargetSnapshot {
 param([string]$Path)
 $file=Get-Item -LiteralPath $Path -ErrorAction Stop
 if($file.Length -gt 65536 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Aufgabensicherung.'}
 Get-Content -LiteralPath $Path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
}
function Remove-TGFTaskTargetSnapshot {param([string]$Path) Remove-Item -LiteralPath $Path -ErrorAction Stop}
function Invoke-TGFTaskTargetChange {
 [CmdletBinding()]param([Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$Id,[Parameter(Mandatory)]$Plan,[switch]$Undo,[switch]$KeepSnapshot)
 Invoke-TGFSerialized {
  $null=Get-TGFTaskTargetParts $Plan
  $path=Join-Path $script:TGFTaskTargetFolder ($Id+'.json')
  $state=Get-TGFTaskTargetState $Plan
  if(-not $state){throw 'Aufgabe ist auf diesem PC nicht vorhanden.'}
  if($state.Running){throw 'Aufgabe läuft. Keine Änderung durchgeführt.'}
  $exists=Test-Path -LiteralPath $path -PathType Leaf
  if($Undo -and -not $exists){throw 'Keine ursprüngliche Aufgabenlage gesichert.'}
  if($exists){
   $record=Read-TGFTaskTargetSnapshot $path
   if($record.Version -ne 1 -or $record.Id -cne $Id -or $record.Path -cne $Plan.Path -or $record.Original -isnot [bool] -or -not $record.Original -or $record.DefinitionHash -cne $state.DefinitionHash){throw 'Sicherung passt nicht zur aktuellen Aufgabendefinition.'}
   if($state.Enabled){throw 'Aufgabenstatus wurde extern geändert oder eine frühere Änderung nicht bestätigt. Sicherung bleibt erhalten.'}
  }else{
   if(-not $state.Enabled){throw 'Aufgabe bereits deaktiviert. Kein Ausgangszustand gesichert.'}
   foreach($file in @(Get-ChildItem -LiteralPath $script:TGFTaskTargetFolder -Filter '*.json' -File -ErrorAction SilentlyContinue)){
    $other=Read-TGFTaskTargetSnapshot $file.FullName
    if($other.Version -ne 1 -or -not $other.Path){throw 'Vorhandene Aufgabensicherung ist ungültig.'}
    if($other.Path -ieq $Plan.Path){throw 'Aufgabe gehört bereits zu einer anderen Sicherung.'}
   }
   $record=@{Version=1;Id=$Id;Path=$Plan.Path;Original=$state.Enabled;DefinitionHash=$state.DefinitionHash}
   Save-TGFTaskTargetSnapshot $path $record
  }
  $current=Get-TGFTaskTargetState $Plan
  if(-not $current -or $current.Running -or $current.DefinitionHash -cne $record.DefinitionHash -or $current.Enabled -ne $state.Enabled){throw 'Aufgabe wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
  $target=if($Undo){[bool]$record.Original}else{$false}
  if($current.Enabled -ne $target){Set-TGFTaskTargetState $Plan $target $record.DefinitionHash}
  $after=Get-TGFTaskTargetState $Plan
  if(-not $after -or $after.Running -or $after.DefinitionHash -cne $record.DefinitionHash -or $after.Enabled -ne $target){throw 'Aufgabenstatus konnte nicht bestätigt werden. Sicherung bleibt erhalten.'}
  if($Undo -and -not $KeepSnapshot){Remove-TGFTaskTargetSnapshot $path}
  return @{Success=$true;Undo=[bool]$Undo;Changed=($current.Enabled -ne $target);Path=$Plan.Path;Message=if($current.Enabled -eq $target){'Gesicherter Zielzustand war bereits vorhanden.'}else{'Aufgabenstatus geändert und bestätigt.'}}
 }
}
