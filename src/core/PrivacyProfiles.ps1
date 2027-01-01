#Requires -Version 5.1
function ConvertFrom-TGFPrivacyProfile {
 param([Parameter(Mandatory)][string]$Text)
 if($Text.Length -gt 1048576){throw 'Profile exceeds 1 MiB.'}
 $rows=@();$seen=@{}
 foreach($line in ($Text -split "`r?`n")){
  $line=$line.Trim();if(!$line -or $line.StartsWith('#')){continue}
  if($line -cnotmatch '^([A-Z][0-9]{3})[;\t]([+-])(?:[;\t].*)?$'){throw 'Invalid profile line.'}
  $id=$Matches[1];$value=$Matches[2];if($seen.ContainsKey($id)){throw "Duplicate setting: $id"};$seen[$id]=$true
  $rows += [pscustomobject]@{Id=$id;State=$value;Tweak='';Selectable=$false;Reason='No verified equivalent in the TGF catalog.'}
 }
 return $rows
}
function ConvertFrom-TGFPrivacyPcfg {
 param([Parameter(Mandatory)][string]$Text)
 if($Text.Length -gt 1048576){throw 'Profile exceeds 1 MiB.'}
 $settings=[Xml.XmlReaderSettings]::new();$settings.DtdProcessing=[Xml.DtdProcessing]::Prohibit;$settings.XmlResolver=$null;$settings.MaxCharactersInDocument=1048576
 $reader=[Xml.XmlReader]::Create([IO.StringReader]::new($Text),$settings)
 try{$doc=[Xml.XmlDocument]::new();$doc.XmlResolver=$null;$doc.Load($reader)}finally{$reader.Dispose()}
 $root=$doc.DocumentElement
 if($root.LocalName -cne 'CustomProfile' -or $root.NamespaceURI -or $root.GetAttribute('ApplicationMode') -cnotin 'AddOnly','ReplaceAll'){throw 'Invalid PCFG profile or mode.'}
 $guid=[guid]::Empty;if(![guid]::TryParse($root.GetAttribute('Id'),[ref]$guid) -or $root.GetAttribute('IsDefault') -cnotin 'true','false' -or $root.GetAttribute('IsTemporary') -cne 'false'){throw 'Invalid PCFG profile metadata.'}
 $names=@($root.SelectNodes('./Name'));if($names.Count -ne 1 -or $names[0].InnerText.Length -gt 64 -or [string]::IsNullOrWhiteSpace($names[0].InnerText)){throw 'Invalid PCFG name.'}
 $notes=@($root.SelectNodes('./Note'));if($notes.Count -gt 1 -or ($notes.Count -eq 1 -and $notes[0].InnerText.Length -gt 1000)){throw 'Invalid PCFG note.'}
 $containers=@($root.SelectNodes('./Settings'));if($containers.Count -ne 1){throw 'Expected exactly one Settings element.'}
 $seen=@{};$rows=@()
 foreach($node in @($containers[0].ChildNodes)){
  if($node.NodeType -in [Xml.XmlNodeType]::Whitespace,[Xml.XmlNodeType]::Comment){continue}
  if($node.NodeType -ne [Xml.XmlNodeType]::Element -or $node.LocalName -cne 'Setting' -or $node.NamespaceURI -or $node.HasChildNodes){throw 'Invalid PCFG setting.'}
  $id=$node.GetAttribute('Name');$v=$node.GetAttribute('Value')
  if($id -cnotmatch '^[A-Z][0-9]{3}$' -or $v -cnotin 'true','false' -or $seen.ContainsKey($id)){throw 'Invalid or duplicate PCFG setting.'}
  $seen[$id]=$true;$rows += [pscustomobject]@{Id=$id;State=if($v -ceq 'true'){'+'}else{'-'};Tweak='';Selectable=$false;Reason='No verified equivalent in the TGF catalog.'}
 }
 return [pscustomobject]@{Mode=$root.GetAttribute('ApplicationMode');Name=[string]$root.SelectSingleNode('./Name').InnerText;Rows=$rows}
}
function Read-TGFPrivacyProfile {
 param([Parameter(Mandatory)][string]$Path)
 if($Path.StartsWith('\\') -or [IO.Path]::GetExtension($Path) -inotIn '.cfg','.pcfg'){throw 'Choose a local CFG or PCFG file.'}
 $f=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 1048576 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid profile file.'}
 $bytes=[IO.File]::ReadAllBytes($f.FullName);$text=[Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xfeff)
 if($f.Extension -ieq '.pcfg'){return ConvertFrom-TGFPrivacyPcfg $text}
 return [pscustomobject]@{Mode='CFG';Name='';Rows=@(ConvertFrom-TGFPrivacyProfile $text)}
}
function Get-TGFPrivacyMap {
 $file=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\privacy-map.json'
 $data=Get-Content -LiteralPath $file -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 $map=@{};foreach($p in $data.PSObject.Properties){if($p.Name -cnotmatch '^P\d{3}$' -or $p.Value.tweak -cnotmatch '^TGF-50-APP-[A-Z]+$'){throw 'Invalid privacy map.'};$map[$p.Name]=$p.Value};return $map
}
function Get-TGFPrivacyRows {
 param([object[]]$Rows,[object[]]$Catalog)
 $map=Get-TGFPrivacyMap
 foreach($r in $Rows){
  $item=$map[$r.Id];$tweak=@(if($item){$Catalog|Where-Object {$_.Id -ceq $item.tweak}})
  $ok=($r.State -ceq '+' -and $tweak.Count -eq 1 -and (Test-TGFSetupTweak -Tweak $tweak[0]))
  [pscustomobject]@{Id=$r.Id;State=$r.State;Tweak=if($item){$item.tweak}else{''};Selectable=[bool]$ok;Reason=if($ok){$item.reason}elseif($r.State -ceq '-'){ 'Off does not mean original state; no change proposed.'}else{'Unknown, unavailable or unsupported; no change proposed.'}}
 }
}
function ConvertTo-TGFPrivacyPlan {
 param([object[]]$Rows,[string[]]$Ids)
 $allowed=@{};foreach($r in $Rows){if($r.Selectable){$allowed[$r.Id]=$r.Tweak}}
 $tweaks=@();foreach($id in $Ids){if(!$allowed.ContainsKey($id)){throw 'Invalid selection.'};$tweaks+=$allowed[$id]}
 if(!$tweaks.Count){throw 'Select at least one proposed equivalent.'}
 return [ordered]@{format='tgf-setup-v1';name='Privacy profile';packages=@();tweaks=@($tweaks|Sort-Object -Unique);features=@();removeApps=@();updates=$null}
}
function ConvertTo-TGFPrivacyCfg {
 param([object[]]$Rows,[string[]]$Ids)
 $allowed=@{};foreach($r in $Rows){if($r.Selectable -and $r.State -ceq '+'){$allowed[$r.Id]=$true}}
 $lines=@('# TGF privacy profile: selected proposed equivalents')
 foreach($id in $Ids){if(!$allowed.ContainsKey($id)){throw 'Invalid selection.'};$lines+=($id+"`t+")}
 return ($lines -join "`r`n")+"`r`n"
}
function Get-TGFPrivacyComparison {
 param([string]$Id,[object[]]$Catalog)
 $map=Get-TGFPrivacyMap;if(!$map.ContainsKey($Id)){throw 'Unknown mapping.'}
 $t=@($Catalog|Where-Object {$_.Id -ceq $map[$Id].tweak});if($t.Count -ne 1 -or !(Test-TGFSetupTweak $t[0])){throw 'TGF target unavailable.'}
 $plan=@(Get-TGFRegistryPlan $t[0].ApplyCommand);if($plan.Count -ne 1 -or $plan[0].Path -notmatch '^HKLM:\\Software\\Policies\\Microsoft\\Windows\\AppPrivacy$'){throw 'Unsupported comparison target.'}
 $name=$plan[0].Name;$path='Software\Policies\Microsoft\Windows\AppPrivacy'
 $machine=Read-TGFPrivacyRegistryValue -Hive 'LocalMachine' -Path $path -Name $name
 $user=Read-TGFPrivacyRegistryValue -Hive 'CurrentUser' -Path $path -Name $name
 return [pscustomobject]@{Id=$Id;Tweak=$t[0].Id;Name=$name;Machine=$machine;User=$user;Note='Raw values only; effective permissions and policy precedence are not established.'}
}
function Read-TGFPrivacyRegistryValue {
 param([ValidateSet('LocalMachine','CurrentUser')][string]$Hive,[string]$Path,[string]$Name)
 $base=if($Hive -eq 'LocalMachine'){[Microsoft.Win32.Registry]::LocalMachine}else{[Microsoft.Win32.Registry]::CurrentUser}
 try{$key=$base.OpenSubKey($Path,$false);if(!$key){return [pscustomobject]@{State='Missing';Value=$null}};try{if($Name -notin @($key.GetValueNames())){return [pscustomobject]@{State='Missing';Value=$null}};return [pscustomobject]@{State='Present';Value=$key.GetValue($Name,$null,[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)}}finally{$key.Dispose()}}catch{return [pscustomobject]@{State='Error';Value=$null}}
}
