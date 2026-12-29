#Requires -Version 5.1
# Recommendations never infer numeric values: only exact driver-advertised choices are offered.
$script:TGFAdapterAdvisorDir=Join-Path $env:LOCALAPPDATA 'TGF5\adapter-advisor'
function Get-TGFAdapterProfiles {
 @(
  [pscustomobject]@{Id='balanced';Name='Ausgewogen';Description='RSS bevorzugen; Energie- und Offload-Einstellungen sonst beibehalten.';Targets=@(@{Key='*RSS';Choice='on'})}
  [pscustomobject]@{Id='latency';Name='Niedrige Latenz · Test';Description='Interruptmoderation versuchsweise ausschalten; höhere CPU-Last möglich.';Targets=@(@{Key='*InterruptModeration';Choice='off'})}
  [pscustomobject]@{Id='throughput';Name='Durchsatz';Description='RSS und Large Send Offload bevorzugen; Wirkung hängt von CPU, Treiber und Verkehr ab.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*LsoV2IPv4';Choice='on'},@{Key='*LsoV2IPv6';Choice='on'})}
  [pscustomobject]@{Id='energy';Name='Energie sparen';Description='Energy Efficient Ethernet nur mit unterstütztem Linkpartner prüfen; kann Latenz verändern.';Targets=@(@{Key='*EEE';Choice='on'})}
  [pscustomobject]@{Id='diagnostic';Name='Verbindung prüfen';Description='Fehler und Linkgeschwindigkeit untersuchen, ohne Eigenschaften zu verstellen.';Targets=@()}
  [pscustomobject]@{Id='intel';Name='Intel Ethernet';Description='Interruptmoderation und Offloads entsprechend gemeldeten Intel-Treiberoptionen vergleichen.';Targets=@(@{Key='*InterruptModeration';Choice='off'},@{Key='*RSS';Choice='on'})}
  [pscustomobject]@{Id='realtek';Name='Realtek Ethernet';Description='EEE und Interruptmoderation nur bei vorhandener, eindeutig gemeldeter Treiberoption prüfen.';Targets=@(@{Key='*EEE';Choice='off'},@{Key='*InterruptModeration';Choice='off'})}
  [pscustomobject]@{Id='rsc-on';Name='RSC · Durchsatz testen';Description='RSC fasst TCP-Empfang zusammen. Einzelnen Wert einschalten und CPU-Last, Durchsatz und Latenz vergleichen.';Targets=@(@{Key='*RscIPv4';Choice='on'},@{Key='*RscIPv6';Choice='on'})}
  [pscustomobject]@{Id='rsc-off';Name='RSC · Latenztest';Description='RSC für einen Vergleich ausschalten. Dies kann CPU-Last erhöhen und Durchsatz senken.';Targets=@(@{Key='*RscIPv4';Choice='off'},@{Key='*RscIPv6';Choice='off'})}
  [pscustomobject]@{Id='lso-off';Name='LSO · Vergleichstest';Description='LSO testweise ausschalten. Für TCP-Durchsatz kann dies die CPU-Last erhöhen.';Targets=@(@{Key='*LsoV2IPv4';Choice='off'},@{Key='*LsoV2IPv6';Choice='off'})}
  [pscustomobject]@{Id='interrupt-on';Name='Interruptmoderation aktiv';Description='Moderation kann CPU-Last reduzieren und Verzögerung verändern. Mit unveränderter Last vergleichen.';Targets=@(@{Key='*InterruptModeration';Choice='on'})}
  [pscustomobject]@{Id='eee-off';Name='EEE · Vergleichstest';Description='EEE einzeln vergleichen. Energieverbrauch und Linkpartner beachten.';Targets=@(@{Key='*EEE';Choice='off'})}
  [pscustomobject]@{Id='intel1';Name='Intel I210 · 1G';Description='Für den per PCI-ID erkannten I210: RSS und TCP-Offload einzeln prüfen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*LsoV2IPv4';Choice='on'})}
  [pscustomobject]@{Id='intel25';Name='Intel I225 / I226 · 2,5G';Description='Für identifizierte I225/I226: RSS und Interruptmoderation zunächst eingeschaltet vergleichen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*InterruptModeration';Choice='on'})}
  [pscustomobject]@{Id='intel10';Name='Intel 82599 · 10G';Description='Für identifizierten 82599: RSS und LSO einzeln bei geeigneter Gegenstelle testen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*LsoV2IPv4';Choice='on'},@{Key='*LsoV2IPv6';Choice='on'})}
  [pscustomobject]@{Id='realtek1';Name='Realtek RTL8168 · 1G';Description='Für die erkannte RTL8168-Familie RSS bei Unterstützung einzeln prüfen.';Targets=@(@{Key='*RSS';Choice='on'})}
  [pscustomobject]@{Id='realtek25';Name='Realtek RTL8125 · 2,5G';Description='Für erkannten RTL8125 RSS und EEE jeweils einzeln messen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*EEE';Choice='on'})}
  [pscustomobject]@{Id='realtek5';Name='Realtek RTL8126 · PCIe 5G';Description='Für die erkannte RTL8126-Familie RSS und LSO bei Unterstützung einzeln vergleichen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*LsoV2IPv4';Choice='on'})}
  [pscustomobject]@{Id='realtekusb1';Name='Realtek RTL8153 · USB 1G';Description='Für erkannten USB-Adapter RSS bei Unterstützung prüfen. USB-Port und Linkpartner beeinflussen den Durchsatz.';Targets=@(@{Key='*RSS';Choice='on'})}
  [pscustomobject]@{Id='realtekusb25';Name='Realtek RTL8156 · USB 2,5G';Description='Für erkannten USB-Adapter RSS und EEE einzeln bei Unterstützung vergleichen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*EEE';Choice='on'})}
  [pscustomobject]@{Id='realtekusb5';Name='Realtek RTL8157 · USB 5G';Description='Für erkannten USB-Adapter RSS bei Unterstützung prüfen. Die Kennung kann revisionsabhängig sein.';Targets=@(@{Key='*RSS';Choice='on'})}
  [pscustomobject]@{Id='marvell';Name='Marvell / Aquantia Ethernet';Description='Anhand der PCI-Herstellerkennung: RSS und LSO anhand der Treiberwerte einzeln vergleichen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*LsoV2IPv4';Choice='on'})}
  [pscustomobject]@{Id='broadcom';Name='Broadcom Ethernet';Description='Anhand der PCI-Herstellerkennung: RSS und LSO anhand der Treiberwerte einzeln vergleichen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*LsoV2IPv4';Choice='on'})}
  [pscustomobject]@{Id='mellanox';Name='NVIDIA / Mellanox Ethernet';Description='Anhand der PCI-Herstellerkennung: RSS und LSO anhand der Treiberwerte einzeln vergleichen.';Targets=@(@{Key='*RSS';Choice='on'},@{Key='*LsoV2IPv4';Choice='on'})}
  [pscustomobject]@{Id='wlan';Name='WLAN · Analyse';Description='Funkverbindung und Zähler prüfen. Keine Funk- oder Treiberwerte werden vorgeschlagen.';Targets=@()}
 )
}
function Get-TGFAdapterFamily([string]$Description,[string]$PnpId) {
 $id=$PnpId.ToUpperInvariant()
 if($id -match '^PCI\\VEN_8086&DEV_15F[23](?:&|$)'){return 'Intel I225'}
 if($id -match '^PCI\\VEN_8086&DEV_125[BCD](?:&|$)'){return 'Intel I226'}
 if($id -match '^PCI\\VEN_8086&DEV_1533(?:&|$)'){return 'Intel I210'}
 if($id -match '^PCI\\VEN_8086&DEV_10FB(?:&|$)'){return 'Intel 82599'}
 if($id -match '^PCI\\VEN_10EC&DEV_8125(?:&|$)'){return 'Realtek RTL8125 (PCIe)'}
 if($id -match '^PCI\\VEN_10EC&DEV_8126(?:&|$)'){return 'Realtek RTL8126 (PCIe)'}
 if($id -match '^PCI\\VEN_10EC&DEV_8168(?:&|$)'){return 'Realtek RTL8168 (PCIe)'}
 if($id -match '^USB\\VID_0BDA&PID_8153(?:&|$)'){return 'Realtek RTL8153 (USB)'}
 if($id -match '^USB\\VID_0BDA&PID_8156(?:&|$)'){return 'Realtek RTL8156 (USB)'}
 if($id -match '^USB\\VID_0BDA&PID_8157(?:&|$)'){return 'Realtek RTL8157 (USB)'}
 if($id -match '^PCI\\VEN_8086&'){return 'Intel PCIe · Familie nicht eindeutig'}
 if($id -match '^PCI\\VEN_10EC&'){return 'Realtek PCIe · Familie nicht eindeutig'}
 if($id -match '^USB\\VID_0BDA&'){return 'Realtek USB · Familie nicht eindeutig'}
 if($id -match '^PCI\\VEN_(1D6A|11AB)&'){return 'Marvell / Aquantia PCIe · Familie nicht eindeutig'}
 if($id -match '^PCI\\VEN_14E4&'){return 'Broadcom PCIe · Familie nicht eindeutig'}
 if($id -match '^PCI\\VEN_15B3&'){return 'NVIDIA / Mellanox PCIe · Familie nicht eindeutig'}
 return 'Nicht eindeutig erkannt'
}
function Test-TGFAdapterProfileMatch {
 param([string]$Profile,[string]$Family,[bool]$Wireless)
 if($Wireless){return $Profile -eq 'wlan'}
 switch($Profile){
  'wlan' {return $false}
  'intel' {return $Family -like 'Intel *'}
  'realtek' {return $Family -like 'Realtek *'}
  'intel1' {return $Family -ceq 'Intel I210'}
  'intel25' {return $Family -in 'Intel I225','Intel I226'}
  'intel10' {return $Family -ceq 'Intel 82599'}
  'realtek1' {return $Family -ceq 'Realtek RTL8168 (PCIe)'}
  'realtek25' {return $Family -ceq 'Realtek RTL8125 (PCIe)'}
  'realtek5' {return $Family -ceq 'Realtek RTL8126 (PCIe)'}
  'realtekusb1' {return $Family -ceq 'Realtek RTL8153 (USB)'}
  'realtekusb25' {return $Family -ceq 'Realtek RTL8156 (USB)'}
  'realtekusb5' {return $Family -ceq 'Realtek RTL8157 (USB)'}
  'marvell' {return $Family -like 'Marvell / Aquantia *'}
  'broadcom' {return $Family -like 'Broadcom *'}
  'mellanox' {return $Family -like 'NVIDIA / Mellanox *'}
  default {return $true}
 }
}
function ConvertTo-TGFAdapterChoices($Property) {
 $labels=@($Property.ValidDisplayValues);$values=@($Property.ValidRegistryValues)
 if(!$labels.Count -or $labels.Count -ne $values.Count){return @()}
 for($i=0;$i -lt $labels.Count;$i++){
  if($null -eq $labels[$i] -or $null -eq $values[$i]){continue}
  [pscustomobject]@{Label=[string]$labels[$i];Value=[string]$values[$i]}
 }
}
function Get-TGFAdapterProposal($Properties,[string]$ProfileId) {
 $profile=@(Get-TGFAdapterProfiles|Where-Object Id -ceq $ProfileId)
 if($profile.Count -ne 1){throw 'Unbekanntes Adapterprofil.'}
 foreach($target in $profile[0].Targets){
  $found=@($Properties|Where-Object {$_.RegistryKeyword -ieq $target.Key})
  if($found.Count -ne 1){continue}
  $p=$found[0];$choices=@(ConvertTo-TGFAdapterChoices $p)
  $pattern=if($target.Choice -eq 'on'){'^(enabled|enable|aktiviert|an)$'}else{'^(disabled|disable|deaktiviert|aus)$'}
  $selected=@($choices|Where-Object {$_.Label.Trim() -imatch $pattern})
  if($selected.Count -ne 1 -or @($p.RegistryValue).Count -ne 1 -or @($choices|Where-Object {$_.Value -ceq $selected[0].Value}).Count -ne 1){continue}
  # A rollback also requires a unique advertised value for the current state.
  $before=[string]@($p.RegistryValue)[0]
  if([string]::IsNullOrWhiteSpace($before) -or [string]::IsNullOrWhiteSpace($selected[0].Value) -or @($choices|Where-Object {$_.Value -ceq $before}).Count -ne 1){continue}
  [pscustomobject]@{Keyword=[string]$p.RegistryKeyword;Name=[string]$p.DisplayName;Current=$before;CurrentLabel=[string]$p.DisplayValue;Proposed=$selected[0].Value;ProposedLabel=$selected[0].Label;Profile=$profile[0].Id;Risk=$profile[0].Description}
 }
}
function Get-TGFAdapterAdvisorData {
 param([Parameter(Mandatory)][ValidateRange(1,2147483647)][int]$InterfaceIndex,[string]$Profile='balanced')
 $ad=@(Get-NetAdapter -InterfaceIndex $InterfaceIndex -ErrorAction Stop)
 if($ad.Count -ne 1){throw 'Adapter nicht eindeutig.'};$a=$ad[0]
 $guid=[guid]::Empty;if(![guid]::TryParse([string]$a.InterfaceGuid,[ref]$guid)){throw 'Adapter-GUID fehlt.'}
 $p=@(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction Stop | Where-Object { $_.Name -ceq $a.Name })
 $stats=$null;try{$stats=Get-NetAdapterStatistics -Name $a.Name -ErrorAction Stop}catch{}
 $pnp=[string]$a.PnPDeviceID
 $family=Get-TGFAdapterFamily ([string]$a.InterfaceDescription) $pnp
 $virtual=($a.HardwareInterface -ne $true -or ($a.InterfaceDescription+' '+$a.Name) -match '(?i)virtual|vpn|tunnel|wireguard|tailscale|hyper-v|vmware')
 $wireless=([string]$a.NdisPhysicalMedium -match '(?i)wireless|802\.11|native802_11' -or ($a.InterfaceDescription+' '+$a.Name) -match '(?i)wi-?fi|wireless|802\.11|wlan')
 $kind=if($wireless){'WLAN'}elseif($pnp -match '^USB\\'){'USB-Ethernet'}elseif($pnp -match '^PCI\\'){'PCIe-Ethernet'}else{'Unbekannt'}
 $advice=[Collections.Generic.List[string]]::new()
 if($virtual){$advice.Add('Virtueller Adapter oder VPN: keine Profiländerung anbieten.')}
 if([string]$a.Status -ne 'Up'){$advice.Add('Verbindung ist nicht aktiv. Erst Kabel, Funk oder Gegenstelle prüfen.')}
 if($wireless){$advice.Add('WLAN: Signal, Frequenzband und Verbindungspartner prüfen. Ethernet-Treiberprofile werden nicht angeboten; keine Kanal- oder Funkänderung.')}
 if($stats -and (($stats.ReceivedPacketErrors -gt 0) -or ($stats.OutboundPacketErrors -gt 0))){$advice.Add('Fehlerzähler sind seit Adapterstart ungleich null; Verlauf, Kabel und Gegenstelle prüfen. Ein einmaliger Zählerstand beweist keinen aktuellen Fehler.')}
 $advice.Add('Eine hohe ausgehandelte Linkrate ist kein gemessener Durchsatz. Nur vergleichbare Messungen belegen eine Änderung.')
 $advice.Add('Energiesparfunktionen können Strom und Latenz beeinflussen; die Wirkung hängt auch vom Linkpartner und Treiber ab.')
 $compatible=Test-TGFAdapterProfileMatch -Profile $Profile -Family $family -Wireless ([bool]$wireless)
 if(-not $compatible){$advice.Add('Das gewählte Profil passt nicht zur erkannten PCI-/USB-Kennung oder zum Funkadapter.')}
 $advice.Add('Quellen: https://www.intel.com/content/www/us/en/support/articles/000005593/ethernet-products.html · https://learn.microsoft.com/windows-server/networking/technologies/network-subsystem/net-sub-choose-nic')
 $allProfiles=@(Get-TGFAdapterProfiles)
 $profileInfo=@($allProfiles|Where-Object Id -ceq $Profile)
 $suggested=if($virtual -or $a.Status -ne 'Up'){'diagnostic'}elseif($wireless){'wlan'}else{
  $matching=@($allProfiles|Where-Object {$_.Id -match '^(intel[0-9]+|realtek(usb)?[0-9]+|marvell|broadcom|mellanox)$' -and (Test-TGFAdapterProfileMatch $_.Id $family $false)})
  if($matching.Count -eq 1){$matching[0].Id}elseif($family -like 'Intel *'){'intel'}elseif($family -like 'Realtek *'){'realtek'}else{'balanced'}
 }
 $suggestedName=($allProfiles|Where-Object Id -ceq $suggested).Name
 if($suggested -ne $Profile){$advice.Insert(0,"Passendes Prüfprofil für diese Verbindung: $suggestedName. Wähle es oben und starte die Analyse erneut.")}

 if($profileInfo.Count -ne 1){throw 'Unbekanntes Adapterprofil.'}
 $advice.Add($profileInfo[0].Description)
 $proposal=@(if(!$virtual -and !$wireless -and $compatible){Get-TGFAdapterProposal $p $Profile})
 if($proposal.Count){
  $different=@($proposal|Where-Object {$_.Current -cne $_.Proposed})
  if(!$different.Count){$advice.Insert(0,'Die angebotenen Treiberwerte entsprechen bereits diesem Profil. Es ist keine Änderung nötig.')}
  else{foreach($item in $different){$advice.Add("Testoption · $($item.Name) von $($item.CurrentLabel) auf $($item.ProposedLabel)")}}
 }
 if($compatible -and !$virtual -and !$wireless -and $profileInfo[0].Targets.Count -gt 0 -and !$proposal.Count){$advice.Add('Für dieses Profil hat der Treiber keine eindeutig auswertbaren Ein/Aus-Werte gemeldet. Keine Änderung verfügbar.')}
 return [pscustomobject]@{Success=$true;Index=$InterfaceIndex;Guid=$guid.ToString();Name=[string]$a.Name;Description=[string]$a.InterfaceDescription;Driver=[string]$a.DriverVersion;Family=$family;Bus=$kind;Status=[string]$a.Status;LinkSpeed=[string]$a.LinkSpeed;Virtual=[bool]$virtual;RxErrors=if($stats){$stats.ReceivedPacketErrors}else{$null};TxErrors=if($stats){$stats.OutboundPacketErrors}else{$null};Properties=$p;Recommendations=$advice.ToArray();Proposals=$proposal;Profile=$Profile;SuggestedProfile=$suggested}
}
function Get-TGFAdapterAdvisorHash([string]$Text) {
 $sha=[Security.Cryptography.SHA256]::Create();try{[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text))).Replace('-','')}finally{$sha.Dispose()}
}
function Get-TGFAdapterAdvisorBackupPath([string]$Guid,[string]$Keyword) {
 Join-Path $script:TGFAdapterAdvisorDir ((Get-TGFAdapterAdvisorHash ($Guid.ToUpperInvariant()+'|'+$Keyword.ToUpperInvariant()))+'.json')
}
function Read-TGFAdapterAdvisorBackup([string]$Guid,[string]$Keyword) {
 $path=Get-TGFAdapterAdvisorBackupPath $Guid $Keyword
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){return $null}
 $f=Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if(($f.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $f.Length -gt 65536){throw 'Ungültige Adaptersicherung.'}
 $b=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json -ErrorAction Stop
 if($b.Version -ne 1 -or $b.Guid -ine $Guid -or $b.Keyword -ine $Keyword -or $b.Before -isnot [string] -or $b.After -isnot [string] -or $b.Profile -notin @((Get-TGFAdapterProfiles).Id)){throw 'Ungültige Adaptersicherung.'}
 return $b
}
function Save-TGFAdapterAdvisorBackup($Record) {
 $dir=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($script:TGFAdapterAdvisorDir));$p=$dir
 while($p){if($p.Exists -and ($p.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Sicherungsordner ist verknüpft.'};$p=$p.Parent}
 if(!$dir.Exists){$null=New-Item -ItemType Directory -Path $dir.FullName -Force -ErrorAction Stop}
 $p=$dir;while($p){$p.Refresh();if($p.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Sicherungsordner ist verknüpft.'};$p=$p.Parent}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Record|ConvertTo-Json -Compress))
 $s=[IO.File]::Open((Get-TGFAdapterAdvisorBackupPath $Record.Guid $Record.Keyword),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Remove-TGFAdapterAdvisorBackup([string]$Guid,[string]$Keyword) {Remove-Item -LiteralPath (Get-TGFAdapterAdvisorBackupPath $Guid $Keyword) -ErrorAction Stop}
function Set-TGFAdapterAdvisorProperty($Property,[string]$Value) {Set-NetAdapterAdvancedProperty -InputObject $Property -RegistryValue $Value -NoRestart -ErrorAction Stop}
function Assert-TGFAdapterAdvisorAdmin {
 $principal=[Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
 if(!$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Administratorrechte erforderlich.'}
}
function Invoke-TGFAdapterAdvisor {
 [CmdletBinding()]param([int]$InterfaceIndex,[string]$Profile,[string]$Keyword,[ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Stamp='',[switch]$Confirmed)
 $r=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Stamp='';Message=''}
 try{
  if($Action -ne 'Preview' -and !$Confirmed){throw 'Bestätigung erforderlich.'}
  $operation={
   $data=Get-TGFAdapterAdvisorData -InterfaceIndex $InterfaceIndex -Profile $Profile
   if($data.Virtual){throw 'Virtuelle Adapter werden nicht verändert.'}
   $proposal=@($data.Proposals|Where-Object {$_.Keyword -ceq $Keyword})
   if($proposal.Count -ne 1){throw 'Diese Treiberoption wird nicht eindeutig für das Profil angeboten.'}
   $p=$proposal[0];$property=@($data.Properties|Where-Object {$_.RegistryKeyword -ceq $Keyword})
   if($property.Count -ne 1){throw 'Treiberoption ist nicht eindeutig.'}
   $backup=Read-TGFAdapterAdvisorBackup $data.Guid $Keyword;$r.HasBackup=[bool]$backup
   if($backup -and ($backup.Profile -cne $Profile -or $backup.After -cne $p.Proposed)){
    $savedProfile=Get-TGFAdapterProfiles|Where-Object Id -ceq $backup.Profile
    throw "Eine andere Variante ist gesichert. Wähle zur Rücknahme das Profil »$($savedProfile.Name)«."
   }
   $json=ConvertTo-Json -InputObject @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value,$data.Guid,$data.Driver,$Profile,$Keyword,$p.Current,$p.Proposed,$backup) -Depth 7 -Compress
   $calculated=Get-TGFAdapterAdvisorHash $json;$r.Stamp=$calculated
   if($Action -ne 'Preview' -and (!$Stamp -or $Stamp -cne $calculated)){throw 'Adapter oder Eigenschaft hat sich geändert. Erneut prüfen.'}
   if($Action -eq 'Preview'){
    $r.Success=$true;$r.CanApply=(!$backup -and $p.Current -cne $p.Proposed)
    $targetText=if($backup){
     $original=@(ConvertTo-TGFAdapterChoices $property[0]|Where-Object {$_.Value -ceq $backup.Before})
     if($original.Count -ne 1){throw 'Der gesicherte Treiberwert steht nicht mehr eindeutig zur Verfügung.'}
     "Rücknahme auf $($original[0].Label)"
    }else{"$($p.CurrentLabel) → $($p.ProposedLabel)"}
    $r.Message="$($data.Name) · $($data.Family) · $($p.Name): $targetText. $($p.Risk) Kein automatischer Neustart; Wirkung erst später möglich."
    return
   }
   Assert-TGFAdapterAdvisorAdmin
   if($Action -eq 'Apply'){
    if($backup -or $p.Current -ceq $p.Proposed){throw 'Änderung nicht verfügbar.'}
    Save-TGFAdapterAdvisorBackup @{Version=1;Guid=$data.Guid;Keyword=$Keyword;Profile=$Profile;Before=$p.Current;After=$p.Proposed}
    $target=$p.Proposed
   }else{
    if(!$backup){throw 'Keine passende Sicherung vorhanden.'}
    if($p.Current -cne $backup.After -and $p.Current -cne $backup.Before){throw 'Eigenschaft extern geändert; Sicherung bleibt erhalten.'}
    $target=$backup.Before
   }
   if($p.Current -cne $target){
    $fresh=Get-TGFAdapterAdvisorData -InterfaceIndex $InterfaceIndex -Profile $Profile
    $freshProps=@($fresh.Properties|Where-Object {$_.RegistryKeyword -ceq $Keyword})
    if($fresh.Guid -cne $data.Guid -or $fresh.Driver -cne $data.Driver -or $freshProps.Count -ne 1 -or @($freshProps[0].RegistryValue).Count -ne 1 -or [string]@($freshProps[0].RegistryValue)[0] -cne $p.Current){throw 'Adapter oder Eigenschaft änderte sich vor dem Schreiben; Sicherung bleibt erhalten.'}
    Set-TGFAdapterAdvisorProperty $freshProps[0] $target;$r.Changed=$true
    $check=Get-TGFAdapterAdvisorData -InterfaceIndex $InterfaceIndex -Profile $Profile
    if($check.Guid -cne $data.Guid){throw 'Adapter gewechselt; Sicherung bleibt erhalten.'}
    $after=@($check.Properties|Where-Object {$_.RegistryKeyword -ceq $Keyword})
    if($after.Count -ne 1 -or @($after[0].RegistryValue).Count -ne 1 -or [string]@($after[0].RegistryValue)[0] -cne $target){throw 'Rücklesen fehlgeschlagen; Sicherung bleibt erhalten.'}
   }
   if($Action -eq 'Undo'){Remove-TGFAdapterAdvisorBackup $data.Guid $Keyword;$r.HasBackup=$false}else{$r.HasBackup=$true}
   $r.Success=$true;$r.Message='Treibereinstellung zurückgelesen; der Adapter wurde nicht neu gestartet. Ob und wann sie wirkt, bestimmt der Treiber.'
  }
  if($Action -eq 'Preview'){& $operation}else{
   $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value;$mutex=[Threading.Mutex]::new($false,"Global\TGF5-$sid");$held=$false
   try{try{$held=$mutex.WaitOne([TimeSpan]::FromSeconds(30))}catch [Threading.AbandonedMutexException]{$held=$true};if(!$held){throw 'Eine andere TGF-Änderung läuft.'};& $operation}finally{if($held){$mutex.ReleaseMutex()};$mutex.Dispose()}
  }
 }catch{$r.Success=$false;$r.Message=$_.Exception.Message}
 return $r
}
