#Requires -Version 5.1
# Loaded local accounts only; no profile files or imported commands are opened.
$script:TGFAccountOptions=[ordered]@{
 Extensions=@{Name='HideFileExt';Value=0;DE='Dateiendungen anzeigen';EN='Show file extensions'}
 Checkboxes=@{Name='AutoCheckSelect';Value=1;DE='Kontrollkästchen für Dateien anzeigen';EN='Show file selection check boxes'}
 Types=@{Name='ShowTypeOverlay';Value=1;DE='Dateitypsymbole auf Vorschaubildern anzeigen';EN='Show file type icons on thumbnails'}
 Navigation=@{Name='NavPaneExpandToCurrentFolder';Value=1;DE='Navigationsbereich zum aktuellen Ordner erweitern';EN='Expand navigation pane to current folder'}
}
$script:TGFAccountSubkey='Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$script:TGFAccountJournalRoot=Join-Path $env:ProgramData 'TGF5\account-profiles'
$script:TGFAccountAcl='D:P(A;OICI;FA;;;BA)(A;OICI;FA;;;SY)'
function Get-TGFAccountProfiles {
 $accounts=@(Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True' -ErrorAction Stop)
 $profiles=@(Get-CimInstance Win32_UserProfile -Filter 'Loaded=True AND Special=False' -ErrorAction Stop)
 foreach($p in $profiles){
  $sid=[string]$p.SID
  if($sid -cnotmatch '^S-1-5-21-(?:[0-9]+-){3}[0-9]+$'){continue}
  $matches=@($accounts|Where-Object {$_.SID -ceq $sid})
  if($matches.Count -ne 1){continue}
  $root=[Microsoft.Win32.Registry]::Users.OpenSubKey($sid,$false)
  if(!$root){continue};$root.Dispose()
  [pscustomobject]@{Sid=$sid;Name=[string]$matches[0].Name;Domain=[string]$matches[0].Domain}
 }
}
function Get-TGFAccountOption {param([string]$Id)
 if(!$script:TGFAccountOptions.Contains($Id)){throw 'Unbekannte Option / Unknown option.'}
 return $script:TGFAccountOptions[$Id]
}
function Assert-TGFAccountProfile {param([string]$Sid)
 if($Sid -cnotmatch '^S-1-5-21-(?:[0-9]+-){3}[0-9]+$'){throw 'Ungültige lokale SID / Invalid local SID.'}
 $p=@(Get-TGFAccountProfiles|Where-Object {$_.Sid -ceq $Sid})
 if($p.Count -ne 1){throw 'Konto nicht lokal, nicht geladen oder nicht eindeutig / Account is not local, loaded and unambiguous.'}
 return $p[0]
}
function Get-TGFAccountPolicyEntries {param([string]$Sid,[string]$Id)
 $option=Get-TGFAccountOption $Id
 foreach($pair in @([pscustomobject]@{Root=[Microsoft.Win32.Registry]::LocalMachine;Path='SOFTWARE\Policies\Microsoft\Windows\Explorer'},[pscustomobject]@{Root=[Microsoft.Win32.Registry]::Users;Path=($Sid+'\Software\Policies\Microsoft\Windows\Explorer')},[pscustomobject]@{Root=[Microsoft.Win32.Registry]::LocalMachine;Path='SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'},[pscustomobject]@{Root=[Microsoft.Win32.Registry]::Users;Path=($Sid+'\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer')})){
  $key=$pair.Root.OpenSubKey($pair.Path,$false)
  if($key){try{foreach($name in @('NoFolderOptions','ClassicShell',$option.Name)){
   if($name -in @($key.GetValueNames())){[pscustomobject]@{Name=$name;Kind=$key.GetValueKind($name).ToString();Value=$key.GetValue($name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)}}
  }}finally{$key.Dispose()}}
 }
}
function Test-TGFAccountPolicyEntries {param([array]$Entries,[string]$Id)
 $option=Get-TGFAccountOption $Id
 foreach($entry in $Entries){
  if($entry.Name -ieq $option.Name){return $false}
  if($entry.Name -iin @('NoFolderOptions','ClassicShell') -and ($entry.Kind -ne 'DWord' -or $entry.Value -isnot [int] -or $entry.Value -ne 0)){return $false}
 }
 return $true
}
function Assert-TGFAccountPolicies {param([string]$Sid,[string]$Id)
 if(-not (Test-TGFAccountPolicyEntries -Entries @(Get-TGFAccountPolicyEntries -Sid $Sid -Id $Id) -Id $Id)){throw 'Eine relevante Explorer-Richtlinie ist aktiv oder unklar; Änderung gesperrt / A relevant Explorer policy is active or unclear; changes blocked.'}
}
function Open-TGFAccountRoot {param([string]$Sid)
 return [Microsoft.Win32.Registry]::Users.OpenSubKey($Sid,$false)
}
function Get-TGFAccountValue {param([string]$Sid,[string]$Id)
 $option=Get-TGFAccountOption $Id
 $root=Open-TGFAccountRoot $Sid
 if(!$root){throw 'Profil nicht geladen / Profile not loaded.'}
 try{$parent=$root.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Explorer',$false);if(!$parent){throw 'Explorer-Stammschlüssel fehlt / Explorer parent key missing.'};$parent.Dispose();$key=$root.OpenSubKey($script:TGFAccountSubkey,$false);if(!$key){return @{Exists=$false;Kind='';Value=$null}}
  try{if($option.Name -notin @($key.GetValueNames())){return @{Exists=$false;Kind='';Value=$null}}
   $kind=$key.GetValueKind($option.Name).ToString()
   if($kind -ne 'DWord'){throw 'Werttyp nicht unterstützt; nichts geändert / Unsupported value type; no change.'}
   return @{Exists=$true;Kind='DWord';Value=[int]$key.GetValue($option.Name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)}
  }finally{$key.Dispose()}
 }finally{$root.Dispose()}
}
function Set-TGFAccountValue {param([string]$Sid,[string]$Id,$State)
 $o=Get-TGFAccountOption $Id;$root=Open-TGFAccountRoot $Sid
 if(!$root){throw 'Profil nicht geladen / Profile not loaded.'}
 try{$parent=$root.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Explorer',$true);if(!$parent){throw 'Explorer-Stammschlüssel nicht beschreibbar / Explorer parent key not writable.'}
  try{$k=$parent.OpenSubKey('Advanced',$true);if(!$k -and $State.Exists){$k=$parent.CreateSubKey('Advanced')};if(!$k -and !$State.Exists){return};if(!$k){throw 'Explorer-Schlüssel nicht beschreibbar / Explorer key not writable.'}
  try{if($State.Exists){$k.SetValue($o.Name,[int]$State.Value,[Microsoft.Win32.RegistryValueKind]::DWord)}else{$k.DeleteValue($o.Name,$false)};$k.Flush()}finally{$k.Dispose()}
  }finally{$parent.Dispose()}
 }finally{$root.Dispose()}
}
function Test-TGFAccountEqual {param($A,$B)
 return ([bool]$A.Exists -eq [bool]$B.Exists -and (-not $A.Exists -or ([string]$A.Kind -ceq [string]$B.Kind -and [int]$A.Value -eq [int]$B.Value)))
}
function Get-TGFAccountJournalPath {param([string]$Sid,[string]$Id)
 if($Sid -cnotmatch '^S-1-5-21-(?:[0-9]+-){3}[0-9]+$'){throw 'Ungültige SID / Invalid SID.'};$null=Get-TGFAccountOption $Id
 return (Join-Path $script:TGFAccountJournalRoot ($Sid+'-'+$Id+'.json'))
}
function Assert-TGFAccountJournalDirectory {param([switch]$Create)
 $path=[IO.Path]::GetFullPath($script:TGFAccountJournalRoot);$node=[IO.DirectoryInfo]::new($path)
 while($node){if($node.Exists -and ($node.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Verknüpfter Sicherungspfad gesperrt / Linked journal path blocked.'};$node=$node.Parent}
 if(-not [IO.Directory]::Exists($path)){
  if(!$Create){return $false}
  $acl=[Security.AccessControl.DirectorySecurity]::new();$acl.SetSecurityDescriptorSddlForm($script:TGFAccountAcl)
  $null=[IO.Directory]::CreateDirectory($path,$acl)
 }
 $node=[IO.DirectoryInfo]::new($path)
 if($node.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Sicherungsordner / Linked journal folder.'}
 $actual=$node.GetAccessControl([Security.AccessControl.AccessControlSections]::Access).GetSecurityDescriptorSddlForm([Security.AccessControl.AccessControlSections]::Access)
 $expected=[Security.AccessControl.DirectorySecurity]::new();$expected.SetSecurityDescriptorSddlForm($script:TGFAccountAcl)
 if($actual -cne $expected.GetSecurityDescriptorSddlForm([Security.AccessControl.AccessControlSections]::Access)){throw 'Sicherungsordner hat unerwartete Berechtigungen / Unexpected journal folder permissions.'}
 return $true
}
function Read-TGFAccountJournal {param([string]$Sid,[string]$Id)
 if(-not (Assert-TGFAccountJournalDirectory)){return $null}
 $path=Get-TGFAccountJournalPath $Sid $Id
 if(-not [IO.File]::Exists($path)){return $null}
 $file=[IO.FileInfo]::new($path)
 if(($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -gt 16384){throw 'Ungültige Sicherung / Invalid journal.'}
 $r=Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 $o=Get-TGFAccountOption $Id
 if($r.Version -ne 1 -or $r.Sid -cne $Sid -or $r.Id -cne $Id -or $r.Original.Exists -isnot [bool] -or ($r.Original.Exists -and ($r.Original.Kind -cne 'DWord' -or $r.Original.Value -isnot [int])) -or (!$r.Original.Exists -and ($r.Original.Kind -cne '' -or $null -ne $r.Original.Value)) -or $r.Applied.Exists -ne $true -or $r.Applied.Kind -cne 'DWord' -or $r.Applied.Value -ne $o.Value){throw 'Ungültiger Sicherungsinhalt / Invalid journal contents.'}
 return $r
}
function Write-TGFAccountJournal {param($Record)
 $null=Assert-TGFAccountJournalDirectory -Create
 $path=Get-TGFAccountJournalPath $Record.Sid $Record.Id
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress -Depth 5))
 $stream=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
}
function Remove-TGFAccountJournal {param([string]$Sid,[string]$Id)
 $null=Assert-TGFAccountJournalDirectory;$path=Get-TGFAccountJournalPath $Sid $Id
 [IO.File]::Delete($path)
}
function Get-TGFAccountStamp {param($Sid,$Id,$State,$Journal)
 $s=[ordered]@{Sid=$Sid;Id=$Id;Exists=[bool]$State.Exists;Kind=[string]$State.Kind;Value=$State.Value;Journal=if($Journal){$Journal|ConvertTo-Json -Depth 5 -Compress}else{''}}|ConvertTo-Json -Compress
 $sha=[Security.Cryptography.SHA256]::Create();try{[Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($s)))}finally{$sha.Dispose()}
}
function Invoke-TGFAccountProfile {
 [CmdletBinding()]param([string]$Sid,[string]$Id,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed,[string]$Stamp)
 $mutex=[Threading.Mutex]::new($false,'Global\TGF5-AccountProfiles');$held=$false;$writeAttempted=$false
 try{
  try{$held=$mutex.WaitOne([TimeSpan]::FromSeconds(10))}catch [Threading.AbandonedMutexException]{$held=$true};if(!$held){throw 'Andere Kontoaktion läuft / Another account action is running.'}
  $profile=Assert-TGFAccountProfile $Sid;Assert-TGFAccountPolicies -Sid $Sid -Id $Id;$option=Get-TGFAccountOption $Id
  $current=Get-TGFAccountValue $Sid $Id;$journal=Read-TGFAccountJournal $Sid $Id;$token=Get-TGFAccountStamp $Sid $Id $current $journal
  $target=@{Exists=$true;Kind='DWord';Value=[int]$option.Value}
  $canApply=(!$journal -and !(Test-TGFAccountEqual $current $target));$canUndo=($null -ne $journal -and ((Test-TGFAccountEqual $current $journal.Applied) -or (Test-TGFAccountEqual $current $journal.Original)))
  if($Action -eq 'Preview'){return @{Success=$true;Changed=$false;Profile=$profile;Current=$current;Target=$target;HasBackup=($null -ne $journal);CanApply=$canApply;CanUndo=$canUndo;Stamp=$token;Message='Vorschau gelesen / Preview read.'}}
  if(!$Confirmed -or !$Stamp -or $Stamp -cne $token){throw 'Bestätigung oder aktuelle Vorschau fehlt / Confirmation or current preview missing.'}
  if($Action -eq 'Apply'){
   if(!$canApply){throw 'Bereits passend oder Sicherung vorhanden / Already matching or journal exists.'}
   $record=[ordered]@{Version=1;Sid=$Sid;Id=$Id;Original=$current;Applied=$target}
   Write-TGFAccountJournal $record
   $again=Get-TGFAccountValue $Sid $Id;if(!(Test-TGFAccountEqual $current $again)){throw 'Wert zwischenzeitlich geändert; Sicherung bleibt / Value changed; journal retained.'}
   $writeAttempted=$true;Set-TGFAccountValue $Sid $Id $target
   if(!(Test-TGFAccountEqual (Get-TGFAccountValue $Sid $Id) $target)){throw 'Rücklesen fehlgeschlagen; Sicherung bleibt / Readback failed; journal retained.'}
   return @{Success=$true;Changed=$true;Message='Wert geschrieben und rückgelesen / Value written and read back.'}
  }
  if(!$canUndo){throw 'Keine passende Sicherung oder fremde Änderung / No matching journal or external change.'}
  $again=Get-TGFAccountValue $Sid $Id;if(!(Test-TGFAccountEqual $current $again)){throw 'Wert zwischenzeitlich geändert; Sicherung bleibt / Value changed; journal retained.'}
  $needsWrite=!(Test-TGFAccountEqual $current $journal.Original)
  if($needsWrite){$writeAttempted=$true;Set-TGFAccountValue $Sid $Id $journal.Original}
  if(!(Test-TGFAccountEqual (Get-TGFAccountValue $Sid $Id) $journal.Original)){throw 'Rücknahme nicht bestätigt; Sicherung bleibt / Undo not verified; journal retained.'}
  Remove-TGFAccountJournal $Sid $Id
  return @{Success=$true;Changed=$needsWrite;Message='Ursprungswert rückgelesen; ein neu angelegter leerer Explorer-Schlüssel bleibt erhalten. / Original value verified; a newly created empty Explorer key is retained.'}
 }catch{return @{Success=$false;Changed=$(if($writeAttempted){$null}else{$false});Message=$_.Exception.Message}}
 finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
