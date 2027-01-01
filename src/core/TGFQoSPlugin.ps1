#Requires -Version 5.1
function Get-TGFQoSDigest {
 param([string]$Text)
 $sha=[Security.Cryptography.SHA256]::Create();try{([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)))).Replace('-','')}finally{$sha.Dispose()}
}
function Get-TGFQoSRuleFingerprint {
 param($Rule)
 $values=@(foreach($p in @($Rule.CimInstanceProperties|Sort-Object Name)){
  if($p.Name -notin @('InstanceID','PolicyStoreSource','PolicyStoreSourceType')){[pscustomobject]@{Name=$p.Name;Value=$p.Value}}
 })
 if(!$values.Count){throw 'QoS rule properties could not be verified.'}
 Get-TGFQoSDigest (ConvertTo-Json -InputObject $values -Compress -Depth 8)
}
function Invoke-TGFQoSPlugin {
 [CmdletBinding()]param([ValidateSet('Status','Preview','Apply','Undo')][string]$Mode='Status',[string]$AppPath='',[ValidateRange(0,63)][int]$Dscp=34,[string]$Stamp='',[switch]$Confirmed,[ValidateSet('de','en')][string]$Language='de')
 $changed=$false
 try {
  if($AppPath -notmatch '^[A-Za-z]:\\[^*?<>|"\r\n]+\.exe$' -or [IO.Path]::GetFullPath($AppPath) -ine $AppPath){throw 'Select a full local EXE path.'}
  if($Mode -eq 'Apply'){$exe=Get-Item -LiteralPath $AppPath -Force -ErrorAction Stop;if($exe.PSIsContainer -or ($exe.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'EXE must be a regular file.'}}
  foreach($cmd in 'Get-NetQosPolicy','New-NetQosPolicy','Remove-NetQosPolicy'){if(!(Get-Command $cmd -ErrorAction SilentlyContinue)){throw 'Windows QoS cmdlets are unavailable.'}}
  $key=(Get-TGFQoSDigest $AppPath.ToUpperInvariant()).Substring(0,24)
  $name='TGF5-App-'+$key
  $dir=Join-Path $env:LOCALAPPDATA 'TGF5\qos';$file=Join-Path $dir ($key+'.json')
  $saved=$null
  if(Test-Path -LiteralPath $file){$f=Get-Item -LiteralPath $file -Force -ErrorAction Stop;if($f.Attributes -band [IO.FileAttributes]::ReparsePoint -or $f.Length -gt 8192){throw 'Invalid QoS receipt.'};$saved=Get-Content -LiteralPath $file -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop;if($saved.Name -cne $name -or $saved.Path -ine $AppPath -or ($saved.Dscp -isnot [int] -and $saved.Dscp -isnot [long]) -or $saved.Dscp -lt 0 -or $saved.Dscp -gt 63 -or ($saved.Phase -ne 'Pending' -and $saved.Fingerprint -cnotmatch '^[A-F0-9]{64}$')){throw 'QoS receipt does not match the selection.'}}
  $rules=@(Get-NetQosPolicy -ErrorAction Stop | Where-Object { $_.Name -ceq $name })
  if($rules.Count -gt 1){throw 'QoS rule name is ambiguous.'}
  $fingerprint=if($rules.Count){Get-TGFQoSRuleFingerprint $rules[0]}else{'absent'}
  $owned=($saved -and $saved.Phase -ne 'Pending' -and $rules.Count -eq 1 -and $fingerprint -ceq $saved.Fingerprint)
  if($saved -and $saved.Phase -eq 'Pending'){throw "Pending QoS journal for $name; inspect the rule and journal before retrying. No rule was removed."}
  $token=Get-TGFQoSDigest ($name+'|'+$AppPath.ToUpperInvariant()+'|'+$Dscp+'|'+$fingerprint+'|'+[bool]$saved)
  $msg=if($Language -eq 'en'){"Application: $AppPath`nDSCP: $Dscp. Outbound traffic only; network devices may ignore or rewrite markings. Existing owned rule: $owned."}else{"Anwendung: $AppPath`nDSCP: $Dscp. Nur ausgehender Verkehr; Netzwerkgeräte können Markierungen ignorieren oder ändern. Eigene Regel vorhanden: $owned."}
  if($Mode -in 'Status','Preview'){return [pscustomobject]@{Success=$true;Changed=$false;Message=$msg;Stamp=$token;HasBackup=[bool]$owned;OriginalDscp=$(if($saved){[int]$saved.Dscp}else{$null})}}
  if(!$Confirmed -or !$Stamp -or $Stamp -cne $token){throw 'Confirmation missing or preview changed.'}
  if(Get-Command Assert-TGFWriteAccess -ErrorAction SilentlyContinue){Assert-TGFWriteAccess}else{throw 'Administrative write guard unavailable.'}
  if($Mode -eq 'Apply'){
   if($saved -or $rules.Count){throw 'A rule or receipt already exists; nothing overwritten.'}
   [void][IO.Directory]::CreateDirectory($dir);$di=Get-Item -LiteralPath $dir -Force;if($di.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked QoS receipt directory.'}
   $pending=@{Name=$name;Path=$AppPath;Dscp=$Dscp;Phase='Pending'}|ConvertTo-Json -Compress
   $stream=[IO.File]::Open($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$bytes=[Text.Encoding]::UTF8.GetBytes($pending);$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
   $changed=$true
   $null=New-NetQosPolicy -Name $name -AppPathNameMatchCondition $AppPath -DSCPAction $Dscp -ErrorAction Stop
   $new=@(Get-NetQosPolicy -ErrorAction Stop | Where-Object { $_.Name -ceq $name })
   if($new.Count -ne 1 -or $new[0].AppPathNameMatchCondition -ine $AppPath -or $new[0].DSCPAction -ne $Dscp){throw 'QoS creation not confirmed; inspect Windows QoS rules.'}
   $receipt=@{Name=$name;Path=$AppPath;Dscp=$Dscp;Phase='Ready';Fingerprint=(Get-TGFQoSRuleFingerprint $new[0])}|ConvertTo-Json -Compress
   $tmp=Join-Path $dir ($key+'.'+[guid]::NewGuid().ToString('N')+'.part')
   try{$stream=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);try{$bytes=[Text.Encoding]::UTF8.GetBytes($receipt);$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()};$backup=$tmp+'.bak';[IO.File]::Replace($tmp,$file,$backup);[IO.File]::Delete($backup)}finally{if([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
   return [pscustomobject]@{Success=$true;Changed=$true;Message=$msg;Stamp='';HasBackup=$true}
  }
  if(!$owned){throw 'Own unchanged QoS rule and matching receipt required; nothing removed.'}
  $changed=$true
  Remove-NetQosPolicy -Name $name -Confirm:$false -ErrorAction Stop
  if(@(Get-NetQosPolicy -ErrorAction Stop | Where-Object { $_.Name -ceq $name }).Count){throw 'QoS removal not confirmed; receipt retained.'}
  [IO.File]::Delete($file)
  return [pscustomobject]@{Success=$true;Changed=$true;Message=$msg;Stamp='';HasBackup=$false}
 }catch{return [pscustomobject]@{Success=$false;Changed=$changed;Message=$(if($Language -eq 'de'){'QoS-Vorgang nicht bestätigt: '+$_.Exception.Message+' Regel: '+$name}else{$_.Exception.Message+' Rule: '+$name});Stamp='';HasBackup=$false}}
}
