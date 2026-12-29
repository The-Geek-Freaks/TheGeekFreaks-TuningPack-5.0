#Requires -Version 5.1
# Narrow adapter selection and exact-before/after readback; never use wildcard mutations.
function Get-TGFParityBindingSnapshot {
 param([ValidateSet('Aktiver Adapter','Alle Adapter')][string]$Scope)
 # Match Disable-NetAdapterBinding -Name * without -IncludeHidden. Tunnel and
 # kernel-debugger interfaces can silently drop unrelated bindings.
 $adapters=@(Get-NetAdapter -ErrorAction Stop)
 if($Scope -eq 'Aktiver Adapter'){
  $active=Get-TGFRequiredPhysicalAdapter
  if(-not $active){throw 'Kein aktiver physischer Standardadapter.'}
  $adapters=@($adapters|Where-Object {([guid]$_.InterfaceGuid) -eq ([guid]$active.InterfaceGuid)})
 }
 if(-not $adapters.Count){throw 'Kein Adapter gefunden.'}
 $bindings=@(Get-NetAdapterBinding -IncludeHidden -AllBindings -ErrorAction Stop)
 $result=@(foreach($a in $adapters){
  if(-not $a.Name -or -not $a.InterfaceGuid){throw 'Adapterkennung unvollständig.'}
  $rows=@($bindings|Where-Object {$_.Name -ceq $a.Name})
  $ip=@($rows|Where-Object {$_.ComponentID -ieq 'ms_tcpip6'})
  if($ip.Count -eq 0){continue}
  if($ip.Count -ne 1 -or $ip[0].Enabled -isnot [bool]){throw 'IPv6-Adapterbindung ist nicht eindeutig.'}
  $others=@(foreach($b in ($rows|Where-Object {$_.ComponentID -and $_.ComponentID -ine 'ms_tcpip6'}|Sort-Object ComponentID)){
   if($b.Enabled -isnot [bool]){throw 'Adapterbindung nicht lesbar.'}
   '{0}={1}' -f $b.ComponentID.ToLowerInvariant(),$b.Enabled
  })
  [pscustomobject]@{Name=[string]$a.Name;Guid=([guid]$a.InterfaceGuid).ToString('B');Enabled=[bool]$ip[0].Enabled;OtherBindings=$others}
 })
 if(-not $result.Count){throw 'Keine IPv6-Adapterbindung verfügbar.'}
 if(@($result.Guid|Select-Object -Unique).Count -ne $result.Count -or @($result.Name|Select-Object -Unique).Count -ne $result.Count){throw 'Adapter nicht eindeutig.'}
 return @($result|Sort-Object Guid)
}
function Test-TGFParityBindingEqual {
 param($A,$B,[switch]$IgnoreIPv6)
 if($A.Guid -ine $B.Guid -or $A.Name -cne $B.Name -or ($A.OtherBindings -join '|') -cne ($B.OtherBindings -join '|')){return $false}
 if(-not $IgnoreIPv6 -and $A.Enabled -ne $B.Enabled){return $false}
 return $true
}
function Get-TGFParityBindingObject {
 param($Row)
 $adapters=@(Get-NetAdapter -IncludeHidden -ErrorAction Stop|Where-Object {([guid]$_.InterfaceGuid) -eq ([guid]$Row.Guid) -and $_.Name -ceq $Row.Name})
 if($adapters.Count -ne 1){throw 'Adapteridentität hat sich geändert.'}
 $found=@(Get-NetAdapterBinding -IncludeHidden -AllBindings -ErrorAction Stop|Where-Object {$_.Name -ceq $Row.Name -and $_.ComponentID -ieq 'ms_tcpip6'})
 if($found.Count -ne 1){throw 'Adapterbindung nicht eindeutig.'}
 return $found[0]
}
function Get-TGFParityTeredoState {
 $records=@(Get-NetTeredoConfiguration -PolicyStore PersistentStore -ErrorAction Stop)
 if($records.Count -ne 1){throw 'Dauerhafte Teredo-Konfiguration ist nicht eindeutig.'}
 $r=$records[0];$kind=[string]$r.Type
 if($kind -notin 'Default','Disabled','Client','Enterpriseclient','Natawareclient'){throw 'Teredo-Modus nicht unterstützt.'}
 # Additional fields are compared; netsh only changes the type.
 $fields=[ordered]@{}
 foreach($field in 'ServerName','RefreshIntervalSeconds','ClientPort','ServerVirtualIP','DefaultQualified','ServerShunt'){
  $property=$r.PSObject.Properties[$field]
  if($field -eq 'RefreshIntervalSeconds' -and !$property){$property=$r.PSObject.Properties['RefreshInterval']}
  if($property){$fields[$field]=[string]$property.Value}
 }
 if(-not $fields.Contains('ServerName') -or -not $fields.Contains('RefreshIntervalSeconds') -or -not $fields.Contains('ClientPort')){throw 'Teredo-Konfiguration unvollständig.'}
 [pscustomobject]@{Type=$kind;Fields=[pscustomobject]$fields}
}
function Test-TGFParityTeredoOther {
 param($A,$B)
 foreach($name in 'ServerName','RefreshIntervalSeconds','ClientPort','ServerVirtualIP','DefaultQualified','ServerShunt'){
  $x=$A.Fields.PSObject.Properties[$name];$y=$B.Fields.PSObject.Properties[$name]
  if(($null -eq $x) -ne ($null -eq $y)){return $false}
  if($x -and [string]$x.Value -cne [string]$y.Value){return $false}
 }
 return $true
}
function Invoke-TGFParityNetshTeredo {
 param([ValidateSet('Disabled','Client','Enterpriseclient','Natawareclient','Default')][string]$Type)
 $exe=Join-Path ([Environment]::SystemDirectory) 'netsh.exe'
 $output=@(& $exe interface teredo set state ('type='+$Type.ToLowerInvariant()) 2>&1)
 if($LASTEXITCODE -ne 0){throw "netsh fehlgeschlagen: $LASTEXITCODE"}
}
function New-TGFParityNetworkPreview {
 param([string]$Key,[string]$Scope)
 $ipv6=Get-TGFParityIPv6State
 $payload=[ordered]@{Version=1;Key=$Key;Scope=$Scope;IPv6=[ordered]@{Exists=[bool]$ipv6.Exists;Value=[int]$ipv6.Value};Bindings=@();Teredo=$null}
 if($Key -eq 'WPFTweaksDisableIPv6'){$payload.Bindings=@(Get-TGFParityBindingSnapshot -Scope $Scope)}
 elseif($Key -eq 'WPFTweaksTeredo'){$payload.Teredo=Get-TGFParityTeredoState}
 else{throw 'Unbekannter Netzwerkmodus.'}
 $json=$payload|ConvertTo-Json -Depth 10 -Compress
 $token=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($json))
 $details=if($payload.Bindings.Count){($payload.Bindings|ForEach-Object {"$($_.Name) · IPv6 $($_.Enabled)"}) -join [Environment]::NewLine}else{"Teredo-Modus: $($payload.Teredo.Type)"}
 return @{Token=$token;Message="Reichweite: $Scope · IPv6-Komponentenwert $($ipv6.Value)"+[Environment]::NewLine+$details+[Environment]::NewLine+'Netzwerk- und VPN-Verbindungen können unterbrochen werden. Ein Neustart kann erforderlich sein.'}
}
function ConvertFrom-TGFParityNetworkToken {
 param([string]$Token,[string]$Key,[string]$Scope)
 if(-not $Token -or $Token.Length -gt 262144){throw 'Vorschau fehlt oder ist zu groß.'}
 try{$json=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Token));$p=$json|ConvertFrom-Json -ErrorAction Stop}catch{throw 'Vorschau ist ungültig.'}
 if($p.Version -ne 1 -or $p.Key -cne $Key -or $p.Scope -cne $Scope -or $p.IPv6.Exists -isnot [bool] -or $p.IPv6.Value -lt 0 -or $p.IPv6.Value -gt 255){throw 'Vorschau passt nicht zur Aktion.'}
 if($Key -eq 'WPFTweaksDisableIPv6'){
  if($p.Bindings -isnot [array] -or $p.Bindings.Count -lt 1 -or $p.Bindings.Count -gt 128){throw 'Adaptervorschau ungültig.'}
  $current=@(Get-TGFParityBindingSnapshot -Scope $Scope)
  if($current.Count -ne $p.Bindings.Count){throw 'Adapterliste hat sich geändert.'}
  for($i=0;$i -lt $current.Count;$i++){if(-not (Test-TGFParityBindingEqual $p.Bindings[$i] $current[$i])){throw 'Adapterbindung hat sich geändert.'}}
 }elseif($Key -eq 'WPFTweaksTeredo'){
  $current=Get-TGFParityTeredoState
  if($current.Type -ne $p.Teredo.Type -or -not (Test-TGFParityTeredoOther $current $p.Teredo)){throw 'Teredo-Konfiguration hat sich geändert.'}
 }else{throw 'Unbekannter Netzwerkmodus.'}
 $state=Get-TGFParityIPv6State
 if($state.Exists -ne $p.IPv6.Exists -or $state.Value -ne $p.IPv6.Value){throw 'IPv6-Komponentenwert hat sich geändert.'}
 return $p
}
function Set-TGFParityBindings {
 param([array]$Rows,[switch]$Undo)
 foreach($row in $Rows){
  $current=@(Get-TGFParityBindingSnapshot -Scope 'Alle Adapter'|Where-Object Guid -eq $row.Guid)
  if($current.Count -ne 1 -or -not (Test-TGFParityBindingEqual $row $current[0] -IgnoreIPv6)){throw 'Andere Adapterbindungen haben sich geändert. Sicherung bleibt erhalten.'}
  if(-not $Undo){
   if($current[0].Enabled -ne $row.Enabled){throw 'IPv6-Bindung hat sich geändert.'}
   if($row.Enabled){$object=Get-TGFParityBindingObject $row;Disable-NetAdapterBinding -InputObject $object -Confirm:$false -ErrorAction Stop}
   $expected=$false
  }else{
   if(-not $row.Enabled -and $current[0].Enabled){throw 'Eine fremde IPv6-Bindung wurde aktiviert.'}
   if($row.Enabled -and -not $current[0].Enabled){$object=Get-TGFParityBindingObject $row;Enable-NetAdapterBinding -InputObject $object -Confirm:$false -ErrorAction Stop}
   $expected=[bool]$row.Enabled
  }
  $after=@(Get-TGFParityBindingSnapshot -Scope 'Alle Adapter'|Where-Object Guid -eq $row.Guid)
  if($after.Count -ne 1 -or $after[0].Enabled -ne $expected -or -not (Test-TGFParityBindingEqual $row $after[0] -IgnoreIPv6)){throw 'Adapterrücklesen oder übrige Bindungen stimmen nicht. Sicherung bleibt erhalten.'}
 }
}