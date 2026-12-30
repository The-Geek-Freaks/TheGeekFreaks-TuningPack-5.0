#Requires -Version 5.1
# Exact user-selected operation; no imported code or commands.
$script:ParitySystemDefs=[ordered]@{
 WPFTweaksHiber=@{Title='Ruhezustand abschalten';Description='Sichert den bekannten Ruhezustand und schaltet ihn ab. Schnellstart und Hibernate sind betroffen.';CanUndo=$true;Options=@()}
 WPFTweaksReservedStorage=@{Title='Reservierten Speicher abschalten';Description='Ändert reservierten Windows-Update-Speicher. Ein laufender Wartungsvorgang kann die Änderung verhindern.';CanUndo=$true;Options=@()}
 WPFTweaksRestorePoint=@{Title='Wiederherstellungspunkt erstellen';Description='Prüft, ob ein neuer Wiederherstellungspunkt erscheint. Die zweite Option aktiviert zuvor den Computerschutz auf dem Systemlaufwerk und kann dafür Speicherplatz beanspruchen.';CanUndo=$false;Options=@('Nur Punkt erstellen','Computerschutz aktivieren und Punkt erstellen')}
 WPFTweaksDiskCleanup=@{Title='Datenträgerbereinigung';Description='Öffnet die Windows-Bereinigung oder bereinigt nach Bestätigung automatisch. ResetBase verhindert die Deinstallation der aktuell installierten Windows-Updates dauerhaft.';CanUndo=$false;Options=@('Windows-Dialog','Datenträgerbereinigung automatisch','Komponentenspeicher bereinigen','Bereinigung mit ResetBase')}
 WPFTweaksDeleteTempFiles=@{Title='Temporäre Dateien bereinigen';Description='Die Quarantäne ist rücknehmbar. Die anderen Optionen löschen in den gewählten Ordnern endgültig, auch neuere Dateien und Unterordner. Geöffnete Dateien, Verknüpfungen und TGF-Quarantäne bleiben erhalten.';CanUndo=$true;Options=@('Quarantäne','Benutzer-Temp endgültig leeren','Windows-Temp endgültig leeren','Beide Temp-Ordner endgültig leeren')}
 WPFTweaksIPv46=@{Title='IPv4 bevorzugen';Description='Setzt das IPv4-Präferenz-Bit im IPv6-Parameter. Andere Bits bleiben erhalten. Neustart kann erforderlich sein.';CanUndo=$true;Options=@()}
 WPFTweaksDisableIPv6=@{Title='IPv6-Komponenten abschalten';Description='Ändert IPv6-Komponentenbits und optional Bindungen der sichtbaren Adapter. Versteckte Tunneladapter bleiben erhalten. VPN und Netzwerk können ausfallen. Ein Neustart kann erforderlich sein.';CanUndo=$true;Options=@('Komponenten','Aktiver Adapter','Alle Adapter')}
 WPFTweaksTeredo=@{Title='Teredo abschalten';Description='Setzt das Teredo-Komponentenbit und optional den netsh-Modus. Netzwerkfunktionen können beeinträchtigt werden.';CanUndo=$true;Options=@('Komponenten','Komponenten und netsh')}
 WPFchangedns=@{Title='DNS konfigurieren';Description='Ändert DNS des aktiven physischen Standardadapters. IPv6 wird bei vorhandener IPv6-Standardroute mitgeändert. Fastest misst öffentliche DNS-Dienste erst nach Bestätigung. Filteranbieter können Inhalte sperren.';CanUndo=$true;Options=@('Default','DHCP','Fastest','Google','Cloudflare','Cloudflare_Malware','Cloudflare_Malware_Adult','Open_DNS','Quad9','AdGuard_Ads_Trackers','AdGuard_Ads_Trackers_Malware_Adult')}
 WPFAddUltPerf=@{Title='Ultimate Performance aktivieren';Description='Legt bei Bedarf einen neuen Windows-Energieplan an und sichert den vorher aktiven Plan.';CanUndo=$true;Options=@()}
 WPFRemoveUltPerf=@{Title='Energiepläne zurücknehmen';Description='TGF-Ultimate gezielt entfernen oder optional alle Windows-Pläne nach Export zurücksetzen. Rücknahme gilt nur für den Export beim Gesamtrücksetzen und kann wegen GUID-Konflikten unvollständig sein.';CanUndo=$true;Options=@('Nur TGF-Ultimate','Alle Windows-Pläne zurücksetzen')}
}
$script:ParityDir=Join-Path $env:LOCALAPPDATA 'TGF5\parity-system'
function Get-TGFParitySystem {
 foreach($key in $script:ParitySystemDefs.Keys){
  $d=$script:ParitySystemDefs[$key]
  [pscustomobject]@{Key=$key;Title=$d.Title;Description=$d.Description;CanUndo=[bool]$d.CanUndo;Risk='Hoch';Options=@($d.Options)}
 }
}
function Get-TGFParityFile {
 param([string]$Key)
 if(-not $script:ParitySystemDefs.Contains($Key)){throw 'Unbekannte Aktion.'}
 Join-Path $script:ParityDir ($Key+'.json')
}
function Write-TGFParitySnapshot {
 param([string]$Key,$Data)
 $path=Get-TGFParityFile $Key
 $null=New-Item -ItemType Directory -Path $script:ParityDir -Force -ErrorAction Stop
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Data|ConvertTo-Json -Depth 8 -Compress))
 $s=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Read-TGFParitySnapshot {
 param([string]$Key)
 $path=Get-TGFParityFile $Key
 $file=Get-Item -LiteralPath $path -ErrorAction Stop
 if($file.Length -gt 1MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Sicherung ungültig.'}
 $record=Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($record.Version -ne 1 -or $record.Key -cne $Key){throw 'Sicherung passt nicht zur Aktion.'}
 return $record
}
function Remove-TGFParitySystemSnapshot {
 param([string]$Key)
 Remove-Item -LiteralPath (Get-TGFParityFile $Key) -ErrorAction Stop
}
function Get-TGFParityComponentPlan {
 param([string]$Key,[int]$Original)
 if($Original -lt 0 -or $Original -gt 255){throw 'IPv6-Komponentenwert ist nicht eindeutig unterstützt.'}
 $bit=switch($Key){'WPFTweaksIPv46'{0x20} 'WPFTweaksDisableIPv6'{0xff} 'WPFTweaksTeredo'{0x01} default{throw 'Unbekannte IPv6-Aktion.'}}
 return @(@{Path='HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters';Name='DisabledComponents';Kind='DWord';Value=($Original -bor $bit);Exists=$true})
}
function Get-TGFParityIPv6State {
 $probe=@{Path='HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters';Name='DisabledComponents'}
 $before=Read-TGFRegistryValue $probe
 if($before.Exists -and ($before.Kind -ne 'DWord' -or [long]$before.Value -lt 0 -or [long]$before.Value -gt 255)){throw 'IPv6-Wert ist nicht eindeutig unterstützt.'}
 $value=if($before.Exists){[int]$before.Value}else{0}
 return @{Value=$value;Exists=$before.Exists}
}
function Get-TGFParityDnsAdapter {
 $adapter=Get-TGFRequiredPhysicalAdapter
 if(-not $adapter -or $adapter.Status -ne 'Up'){throw 'Kein aktiver physischer Standardadapter.'}
 return $adapter
}
function Get-TGFParityDnsState {
 param([int]$Index,[ValidateSet('IPv4','IPv6')][string]$Family='IPv4')
 $adapter=Get-NetAdapter -InterfaceIndex $Index -ErrorAction Stop
 $guid=([guid]$adapter.InterfaceGuid).ToString('B')
 $branch=if($Family -eq 'IPv4'){'Tcpip'}else{'Tcpip6'}
 $key="HKLM:\SYSTEM\CurrentControlSet\Services\$branch\Parameters\Interfaces\$guid"
 $props=Get-ItemProperty -LiteralPath $key -ErrorAction Stop
 $source=if([string]::IsNullOrWhiteSpace([string]$props.NameServer)){'Automatic'}else{'Manual'}
 $servers=@((Get-DnsClientServerAddress -InterfaceIndex $Index -AddressFamily $Family -ErrorAction Stop).ServerAddresses)
 return @{Guid=$guid;Index=$Index;Family=$Family;Source=$source;Servers=$servers}
}
function Get-TGFParityDnsProvider {
 param([string]$Option)
 $map=@{
  Google=@{Name='Google DNS';IPv4=@('8.8.8.8','8.8.4.4');IPv6=@('2001:4860:4860::8888','2001:4860:4860::8844')}
  Cloudflare=@{Name='Cloudflare';IPv4=@('1.1.1.1','1.0.0.1');IPv6=@('2606:4700:4700::1111','2606:4700:4700::1001')}
  Cloudflare_Malware=@{Name='Cloudflare (Malware Block)';IPv4=@('1.1.1.2','1.0.0.2');IPv6=@('2606:4700:4700::1112','2606:4700:4700::1002')}
  Cloudflare_Malware_Adult=@{Name='Cloudflare (Family)';IPv4=@('1.1.1.3','1.0.0.3');IPv6=@('2606:4700:4700::1113','2606:4700:4700::1003')}
  Open_DNS=@{Name='OpenDNS';IPv4=@('208.67.222.222','208.67.220.220');IPv6=@('2620:119:35::35','2620:119:53::53')}
  Quad9=@{Name='Quad9';IPv4=@('9.9.9.9','149.112.112.112');IPv6=@('2620:fe::fe','2620:fe::9')}
  AdGuard_Ads_Trackers=@{Name='AdGuard DNS';IPv4=@('94.140.14.14','94.140.15.15');IPv6=@('2a10:50c0::ad1:ff','2a10:50c0::ad2:ff')}
  AdGuard_Ads_Trackers_Malware_Adult=@{Name='AdGuard Family';IPv4=@('94.140.14.15','94.140.15.16');IPv6=@('2a10:50c0::bad1:ff','2a10:50c0::bad2:ff')}
 }
 if(-not $map.ContainsKey($Option)){throw 'Unbekannter DNS-Anbieter.'}
 return $map[$Option]
}
function Invoke-TGFParityDnsBenchmark {
 . (Join-Path $PSScriptRoot 'DnsBenchmark.ps1')
 Start-TGFDnsBenchmark -Count 5 -Record A
}
function Get-TGFParityFastestProvider {
 # Preview never invokes this function. Only confirmed Apply may send DNS queries.
 $report=Invoke-TGFParityDnsBenchmark
 if(-not $report.Success -or $report.ContextChanged){throw 'DNS-Benchmark nicht vollständig. Bitte Anbieter selbst auswählen.'}
 if($report.Summary -match 'gemeinsamer Cache|DNS-Umleitung'){throw 'Ähnliche Antworten deuten möglicherweise auf Cache oder Umleitung. Keinen Sieger automatisch auswählen.'}
 # Fastest must not silently introduce blocking filters. Filter providers require explicit selection.
 $eligible=@(foreach($name in 'Google','Cloudflare'){
  $p=Get-TGFParityDnsProvider $name
  $primary=@($report.Results|Where-Object {$_.Server -ceq $p.Name -and $_.Role -eq 'Hauptserver' -and $_.Eligible})
  $secondary=@($report.Results|Where-Object {$_.Server -ceq $p.Name -and $_.Role -eq 'Ersatzserver' -and $_.Eligible})
  if($primary.Count -eq 1 -and $secondary.Count -eq 1){[pscustomobject]@{Option=$name;MedianMs=$primary[0].MedianMs;P95Ms=$primary[0].P95Ms}}
} )
 $eligible=@($eligible|Sort-Object MedianMs,P95Ms)
 if(-not $eligible.Count){throw 'Kein vollständiger ungefilterter DNS-Anbieter. Bitte Anbieter selbst auswählen.'}
 return $eligible[0].Option
}
function Test-TGFParityDnsStateMatch {
 param($Actual,[string]$Source,[string[]]$Servers)
 if($Actual.Source -ne $Source){return $false}
 if($Source -eq 'Manual'){
  $current=@($Actual.Servers);$expected=@($Servers)
  if($current.Count -ne $expected.Count){return $false}
  for($i=0;$i -lt $current.Count;$i++){
   $a=$null;$b=$null
   if(-not [Net.IPAddress]::TryParse([string]$current[$i],[ref]$a) -or -not [Net.IPAddress]::TryParse([string]$expected[$i],[ref]$b) -or -not $a.Equals($b)){return $false}
  }
 }
 return $true
}
function Get-TGFParityDnsFamilies {
 param([int]$Index,[string]$Option)
 $v6=Get-NetIPInterface -InterfaceIndex $Index -AddressFamily IPv6 -ErrorAction Stop
 if(-not $v6){throw 'IPv6-Schnittstellenstatus ist nicht lesbar.'}
 $routes=@(Get-NetRoute -InterfaceIndex $Index -AddressFamily IPv6 -DestinationPrefix '::/0' -ErrorAction SilentlyContinue)
 if($Option -in 'Default','DHCP' -or $routes.Count){return @('IPv4','IPv6')}
 return @('IPv4')
}
function Remove-TGFParityUltimatePlan {
 $path=Get-TGFUltimateStatePath
 $file=Get-Item -LiteralPath $path -ErrorAction Stop
 if($file.Length -gt 16384 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Energieplansicherung ungültig.'}
 $state=Get-TGFUltimateState
 $rx='^(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$'
 if(-not $state -or $state.CreatedGuid -notmatch $rx -or $state.PreviousGuid -notmatch $rx -or $state.CreatedGuid -ieq $state.PreviousGuid){throw 'TGF-Plansicherung ist unvollständig.'}
 if($state.CreatedHash -cnotmatch '^[A-F0-9]{64}$'){throw 'Für diesen älteren TGF-Plan fehlt der ursprüngliche Prüfwert. Kein Plan wird gelöscht. Den zuvor aktiven Plan über Windows-Energieoptionen auswählen und den TGF-Plan dort nach eigener Prüfung verwalten.'}
 if((Get-TGFUltimatePlanHash -Guid $state.CreatedGuid) -cne $state.CreatedHash){throw 'Der TGF-Energieplan wurde seit seiner Erstellung geändert. Kein Plan wird gelöscht. Einstellungen in Windows-Energieoptionen prüfen und bei Bedarf selbst sichern.'}
 $active=Get-TGFActivePowerGuid
 if($active -notin @($state.CreatedGuid,$state.PreviousGuid)){throw 'Ein anderer Energieplan ist aktiv. Keine Änderung.'}
 $before=(Invoke-TGFPowerCfg @('/list') |Out-String)
 $guids=@([regex]::Matches($before,'(?i)(?<![a-f0-9-])[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}(?![a-f0-9-])')|ForEach-Object {$_.Value.ToLowerInvariant()})
 if($guids -notcontains $state.CreatedGuid.ToLowerInvariant() -or $guids -notcontains $state.PreviousGuid.ToLowerInvariant()){throw 'Gesicherte Energiepläne sind nicht eindeutig vorhanden.'}
 if($active -eq $state.CreatedGuid){Undo-TGFUltimatePlan}
 if((Get-TGFActivePowerGuid) -ne $state.PreviousGuid){throw 'Rückwechsel nicht bestätigt. Kein Plan gelöscht.'}
 if((Get-TGFUltimatePlanHash -Guid $state.CreatedGuid) -cne $state.CreatedHash){throw 'Der TGF-Energieplan wurde zwischenzeitlich geändert. Kein Plan wird gelöscht.'}
 $null=Invoke-TGFPowerCfg @('/delete',[string]$state.CreatedGuid)
 $after=(Invoke-TGFPowerCfg @('/list') |Out-String)
 $remaining=@([regex]::Matches($after,'(?i)(?<![a-f0-9-])[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}(?![a-f0-9-])')|ForEach-Object {$_.Value.ToLowerInvariant()})
 if($remaining -contains $state.CreatedGuid.ToLowerInvariant() -or $remaining -notcontains $state.PreviousGuid.ToLowerInvariant() -or (Get-TGFActivePowerGuid) -ne $state.PreviousGuid){throw 'Planlöschung nicht bestätigt. Sicherung bleibt erhalten.'}
 Remove-Item -LiteralPath $path -ErrorAction Stop
 return @{Success=$true;Message='Vorheriger Plan aktiv; ausschließlich der gesicherte TGF-Plan wurde gelöscht.'}
}
function Get-TGFParityReservedState {
 $result=Get-WindowsReservedStorageState -ErrorAction Stop
 $state=[string]$result.ReservedStorageState
 if($state -notin 'Enabled','Disabled'){throw 'Reservierter Speicherstatus ist unbekannt.'}
 return $state
}
function Invoke-TGFParityPower {
 param([string[]]$Arguments)
 $result=Invoke-TGFPowerLabCommand $Arguments
 if(-not $result.Success){throw "powercfg meldet einen Fehler: $($result.Output)"}
 return $result
}
function Assert-TGFParityTempRoot {
 $root=[IO.Path]::GetFullPath($env:TEMP).TrimEnd('\')
 if(-not [IO.Path]::IsPathRooted($root) -or $root.StartsWith('\\')){throw 'Lokaler Tempordner erforderlich.'}
 $dir=[IO.DirectoryInfo]::new($root)
 if(-not $dir.Exists){throw 'Tempordner fehlt.'}
 while($dir){if($dir.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Tempordner.'};$dir=$dir.Parent}
 return $root
}
function Get-TGFParityTempList {
 $root=Assert-TGFParityTempRoot
 $entries=[Collections.Generic.List[object]]::new()
 foreach($item in @(Get-ChildItem -LiteralPath $root -File -Filter '*.tmp' -Force -ErrorAction Stop |Sort-Object LastWriteTimeUtc)){
  if($entries.Count -ge 20){break}
  if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 1MB -or $item.LastWriteTimeUtc -gt [datetime]::UtcNow.AddDays(-7)){continue}
  try{
   $stream=[IO.File]::Open($item.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
   try{
    if($stream.Length -ne $item.Length){continue}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$hash=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$sha.Dispose()}
   }finally{$stream.Dispose()}
   $after=Get-Item -LiteralPath $item.FullName -Force -ErrorAction Stop
   if($after.Length -ne $item.Length -or $after.LastWriteTimeUtc -ne $item.LastWriteTimeUtc -or ($after.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
   $entries.Add([pscustomobject]@{Name=$item.Name;Length=[long]$item.Length;ModifiedUtc=[long]$item.LastWriteTimeUtc.ToFileTimeUtc();Hash=$hash})
  }catch{continue}
 }
 return $entries.ToArray()
}
function Get-TGFParityTempPreview {
 $items=@(Get-TGFParityTempList)
 if(-not $items.Count){return @{Items=@();PreviewToken='';Message='Keine geschlossenen .tmp-Dateien älter als sieben Tage in der obersten Temp-Ebene gefunden.'}}
 $data=[ordered]@{Version=1;Root=(Assert-TGFParityTempRoot);Items=$items}
 $token=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($data|ConvertTo-Json -Depth 6 -Compress)))
 $lines=@($items|ForEach-Object {"$($_.Name) · $($_.Length) Bytes · $([datetime]::FromFileTimeUtc($_.ModifiedUtc).ToLocalTime())"})
 return @{Items=$items;PreviewToken=$token;Message=("Quarantäne-Vorschau · $($items.Count) Dateien" + [Environment]::NewLine + ($lines -join [Environment]::NewLine) + [Environment]::NewLine + 'Maximal 20 Dateien, jeweils bis 1 MiB. Es wird nichts endgültig gelöscht.')}
}
function ConvertFrom-TGFParityTempToken {
 param([Parameter(Mandatory)][string]$Token)
 if($Token.Length -gt 32768){throw 'Vorschau zu groß.'}
 try{$json=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Token));$data=$json|ConvertFrom-Json -ErrorAction Stop}catch{throw 'Vorschau ungültig.'}
 $root=Assert-TGFParityTempRoot
 if($data.Version -ne 1 -or $data.Root -ine $root -or $data.Items -isnot [array] -or $data.Items.Count -lt 1 -or $data.Items.Count -gt 20){throw 'Vorschau stimmt nicht mit dem Tempordner überein.'}
 $seen=@{}
 foreach($item in $data.Items){
  if($item.Name -isnot [string] -or $item.Name -cnotmatch '^[^\\/:*?"<>|]{1,180}\.tmp$' -or $item.Name -in '.','..' -or $seen.ContainsKey($item.Name) -or $item.Length -lt 0 -or $item.Length -gt 1MB -or $item.Hash -cnotmatch '^[A-F0-9]{64}$' -or $item.ModifiedUtc -le 0){throw 'Ungültiger Vorschau-Eintrag.'}
  if([datetime]::FromFileTimeUtc([long]$item.ModifiedUtc) -gt [datetime]::UtcNow.AddDays(-7)){throw 'Datei ist nicht alt genug.'}
  $seen[$item.Name]=$true
 }
 return $data
}
function Initialize-TGFParityAtomicMove {
 if('TGFParity.TempMove' -as [type]){return}
 Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using Microsoft.Win32.SafeHandles;
namespace TGFParity {
 public static class TempMove {
  [StructLayout(LayoutKind.Sequential)] struct FT {public uint Low,High;}
  [StructLayout(LayoutKind.Sequential)] struct Info {public uint Attributes;public FT Create,Access,Write;public uint Serial,SizeHigh,SizeLow,Links,IndexHigh,IndexLow;}
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern SafeFileHandle CreateFileW(string path,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool GetFileInformationByHandle(SafeFileHandle h,out Info info);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool SetFileInformationByHandle(SafeFileHandle h,int kind,IntPtr data,uint size);
  public static void Move(string source,string destination,long size,long time,string hash) {
   using(var h=CreateFileW(source,0x80010000,0,IntPtr.Zero,3,0x00200000,IntPtr.Zero)){
    if(h.IsInvalid)throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
    Info i;if(!GetFileInformationByHandle(h,out i))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
    long ft=unchecked((long)(((ulong)i.Write.High<<32)|i.Write.Low));
    if((i.Attributes&0x410)!=0 || i.Links!=1 || ft!=time || (((long)i.SizeHigh<<32)|i.SizeLow)!=size)throw new IOException("Datei ist verändert, verknüpft oder hat weitere Verzeichniseinträge.");
    using(var fs=new FileStream(h,FileAccess.Read))using(var sha=SHA256.Create()){
     if(!String.Equals(BitConverter.ToString(sha.ComputeHash(fs)).Replace("-",""),hash,StringComparison.Ordinal))throw new IOException("Dateiinhalt hat sich geändert.");
     byte[] name=Encoding.Unicode.GetBytes(destination);
     int offset=IntPtr.Size==8?20:12;IntPtr p=Marshal.AllocHGlobal(offset+name.Length+2);
     try{
      for(int z=0;z<offset;z++)Marshal.WriteByte(p,z,0);
      Marshal.WriteInt32(p,IntPtr.Size==8?16:8,name.Length);
      Marshal.Copy(name,0,IntPtr.Add(p,offset),name.Length);
      Marshal.WriteInt16(p,offset+name.Length,0);
      if(!SetFileInformationByHandle(h,3,p,(uint)(offset+name.Length+2)))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
     }finally{Marshal.FreeHGlobal(p);}
    }
   }
  }
 }
}
"@
}
function Move-TGFParityTempFile {
 param([string]$Source,[string]$Destination,$Entry)
 Initialize-TGFParityAtomicMove
 [TGFParity.TempMove]::Move($Source,$Destination,[long]$Entry.Length,[long]$Entry.ModifiedUtc,[string]$Entry.Hash)
}
function Invoke-TGFParityTempCleanup {
 param([Parameter(Mandatory)][string]$PreviewToken)
 $data=ConvertFrom-TGFParityTempToken $PreviewToken
 $key='WPFTweaksDeleteTempFiles';$backup=Get-TGFParityFile $key
 if(Test-Path -LiteralPath $backup){throw 'Vorherige Quarantäne zuerst zurücknehmen.'}
 $root=Assert-TGFParityTempRoot
 $quarantine=Join-Path $root ('TGF5-Quarantaene-'+[guid]::NewGuid().ToString('N'))
 $null=New-Item -ItemType Directory -Path $quarantine -ErrorAction Stop
 $q=Get-Item -LiteralPath $quarantine -Force -ErrorAction Stop
 if($q.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Ungültiger Quarantäneordner.'}
 try {Write-TGFParitySnapshot $key @{Version=1;Key=$key;Root=$root;Quarantine=$quarantine;Items=@($data.Items)}}
 catch {[IO.Directory]::Delete($quarantine,$false);throw}
 $moved=0;$skipped=0;$why=@()
 foreach($entry in $data.Items){
  try{
   $null=Assert-TGFParityTempRoot
   $q=Get-Item -LiteralPath $quarantine -Force -ErrorAction Stop
   if($q.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Quarantäneordner wurde verknüpft.'}
   Move-TGFParityTempFile -Source (Join-Path $root $entry.Name) -Destination (Join-Path $quarantine $entry.Name) -Entry $entry
   if(![IO.File]::Exists((Join-Path $quarantine $entry.Name))){throw 'Zielname nicht bestätigt.'}
   $moved++
  }catch{$skipped++;$why+=$_.Exception.Message}
 }
 if(!$moved){
  if(![IO.Directory]::GetFileSystemEntries($quarantine).Length){
   [IO.Directory]::Delete($quarantine,$false)
   Remove-TGFParitySystemSnapshot $key
  }
  throw "Keine der ausgewählten Dateien konnte verschoben werden. $($why[0])"
 }
 return @{Moved=$moved;Skipped=$skipped;Message="$moved Dateien in Quarantäne verschoben, $skipped geänderte oder belegte Dateien übersprungen. Über Rücknahme wiederherstellen. $($why|Select-Object -First 1)"}
}
function Undo-TGFParityTempCleanup {
 $key='WPFTweaksDeleteTempFiles';$record=Read-TGFParitySnapshot $key
 $root=Assert-TGFParityTempRoot
 if($record.Root -ine $root -or [IO.Path]::GetDirectoryName([string]$record.Quarantine) -ine $root -or [IO.Path]::GetFileName([string]$record.Quarantine) -cnotmatch '^TGF5-Quarantaene-[a-f0-9]{32}$'){throw 'Quarantänepfad ungültig.'}
 $data=ConvertFrom-TGFParityTempToken ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes((@{Version=1;Root=$root;Items=@($record.Items)}|ConvertTo-Json -Depth 6 -Compress))))
 $q=Get-Item -LiteralPath $record.Quarantine -Force -ErrorAction Stop
 if($q.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Quarantäneordner ist verknüpft.'}
 $restored=0
 foreach($entry in $data.Items){
  $from=Join-Path $record.Quarantine $entry.Name;$to=Join-Path $root $entry.Name
  if(-not (Test-Path -LiteralPath $from -PathType Leaf)){
   if(-not (Test-Path -LiteralPath $to -PathType Leaf)){throw 'Datei weder im Tempordner noch in der Quarantäne vorhanden.'}
   continue
  }
  if(Test-Path -LiteralPath $to){throw 'Dateiname im Tempordner ist belegt. Sicherung bleibt erhalten.'}
  Move-TGFParityTempFile -Source $from -Destination $to -Entry $entry
  $restored++
 }
 [IO.Directory]::Delete([string]$record.Quarantine,$false)
 Remove-TGFParitySystemSnapshot $key
 return @{Restored=$restored;Message="$restored Dateien aus der Quarantäne zurückgestellt."}
}
function Set-TGFParityTeredoType {
 param([ValidateSet('Default','Disabled','Client','Enterpriseclient','Natawareclient')][string]$Type)
 Invoke-TGFParityNetshTeredo -Type $Type
}
# Explicit optional WinUtil default reset. Export cannot prove all metadata round-trips.
function Get-TGFParityPowerPlans {
 $output=(Invoke-TGFPowerCfg @('/list')|Out-String)
 $rows=@(foreach($line in ($output -split '[\r\n]+')){
  $m=[regex]::Match($line,'(?i)(?<![a-f0-9-])[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}(?![a-f0-9-])')
  if($m.Success){[pscustomobject]@{Guid=$m.Value.ToLowerInvariant();Label=$line.Trim()}}
 })
 if(-not $rows.Count -or $rows.Count -gt 128 -or @($rows.Guid|Select-Object -Unique).Count -ne $rows.Count){throw 'Energieplanliste nicht eindeutig.'}
 return @($rows|Sort-Object Guid)
}
function Get-TGFParityPowerFileHash {
 param([Parameter(Mandatory)][string]$Path)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{
  $stream=[IO.File]::Open($Path,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
  try{return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose()}
 }finally{$sha.Dispose()}
}
function Get-TGFParityPowerQueryHash {
 param([Parameter(Mandatory)][string]$Guid)
 if($Guid -notmatch '^(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$'){throw 'Ungültige Energieplan-GUID.'}
 $lines=@(Invoke-TGFPowerCfg @('/qh',$Guid))
 if(-not $lines.Count){throw 'Energieplaneinstellungen nicht lesbar.'}
 $text=($lines|ForEach-Object {[string]$_}) -join [Environment]::NewLine
 if($text -notmatch [regex]::Escape($Guid)){throw 'Energieplanabfrage passt nicht zur GUID.'}
 $text=[regex]::Replace($text,[regex]::Escape($Guid),'{TGF-SCHEME}',[Text.RegularExpressions.RegexOptions]::IgnoreCase)
 $normal=@($text -split '[\r\n]+'|ForEach-Object {$_.Trim()}|Where-Object {$_}) -join [Environment]::NewLine
 $sha=[Security.Cryptography.SHA256]::Create()
 try{return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($normal))).Replace('-','')}finally{$sha.Dispose()}
}
function Get-TGFParityPowerCopyGuid {
 param([string]$Directory,[string]$Guid,[string]$FileHash)
 $seed=('TGF-PARITY-RESTORE-v1|'+$Directory.ToLowerInvariant()+'|'+$Guid.ToLowerInvariant()+'|'+$FileHash)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{$bytes=$sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($seed))}finally{$sha.Dispose()}
 $id=[byte[]]::new(16);[array]::Copy($bytes,$id,16)
 return ([guid]::new($id)).ToString('D').ToLowerInvariant()
}
function New-TGFParityPowerResetPreview {
 $plans=@(Get-TGFParityPowerPlans);$active=(Get-TGFActivePowerGuid).ToLowerInvariant()
 if($active -notin $plans.Guid){throw 'Aktiver Energieplan fehlt in der Liste.'}
 $data=[ordered]@{Version=1;Key='WPFRemoveUltPerf';Mode='Defaults';Active=$active;Guids=@($plans.Guid)}
 $token=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($data|ConvertTo-Json -Compress -Depth 5)))
 $lines=@($plans|ForEach-Object {$_.Label})
 return @{Token=$token;Message=("ACHTUNG: Windows setzt ALLE Energiepläne zurück und entfernt benutzerdefinierte Pläne. Zuvor wird jeder Plan exportiert. Die automatische Wiederherstellung ist möglicherweise unvollständig."+[Environment]::NewLine+($lines -join [Environment]::NewLine))}
}
function ConvertFrom-TGFParityPowerResetToken {
 param([string]$Token)
 if(-not $Token -or $Token.Length -gt 65536){throw 'Energieplanvorschau fehlt.'}
 try{$d=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Token))|ConvertFrom-Json -ErrorAction Stop}catch{throw 'Energieplanvorschau ungültig.'}
 if($d.Version -ne 1 -or $d.Key -cne 'WPFRemoveUltPerf' -or $d.Mode -cne 'Defaults' -or $d.Guids -isnot [array] -or $d.Guids.Count -lt 1 -or $d.Guids.Count -gt 128){throw 'Energieplanvorschau ungültig.'}
 $rx='^(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$'
 if($d.Active -notmatch $rx -or @($d.Guids|Where-Object {$_ -notmatch $rx}).Count -or @($d.Guids|Select-Object -Unique).Count -ne $d.Guids.Count){throw 'Energieplanvorschau ungültig.'}
 $current=@(Get-TGFParityPowerPlans)
 if(($current.Guid -join ',') -cne (@($d.Guids) -join ',') -or (Get-TGFActivePowerGuid) -ine $d.Active){throw 'Energiepläne haben sich seit der Vorschau geändert.'}
 return $d
}
function Save-TGFParityPowerExports {
 param($Data)
 $base=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($script:ParityDir))
 $probe=$base
 while($probe){if($probe.Exists -and ($probe.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Verknüpfter Sicherungsordner.'};$probe=$probe.Parent}
 $dir=Join-Path $script:ParityDir ('power-reset-'+[guid]::NewGuid().ToString('N'))
 if(-not (Test-Path -LiteralPath $script:ParityDir -PathType Container)){$null=New-Item -ItemType Directory -Path $script:ParityDir -Force -ErrorAction Stop}
 if(Test-Path -LiteralPath $dir){throw 'Sicherungsordner ist bereits vorhanden.'}
 $null=New-Item -ItemType Directory -Path $dir -ErrorAction Stop
 $probe=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath($dir))
 while($probe){if($probe.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Sicherungsordner.'};$probe=$probe.Parent}
 try{
  $out=@(foreach($guid in $Data.Guids){
   $path=Join-Path $dir ($guid+'.pow')
   $query=Get-TGFParityPowerQueryHash -Guid $guid
   $null=Invoke-TGFPowerCfg @('/export',$path,[string]$guid)
   $file=Get-Item -LiteralPath $path -ErrorAction Stop
   if($file.Length -le 0 -or $file.Length -gt 20MB -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Plansicherung.'}
   $hash=Get-TGFParityPowerFileHash -Path $path
   if((Get-TGFParityPowerQueryHash -Guid $guid) -cne $query){throw 'Energieplan wurde während des Exports geändert.'}
   [pscustomobject]@{Guid=[string]$guid;Hash=$hash;QueryHash=$query}
  })
  return @{Directory=$dir;Items=$out}
 }catch{throw ("Export unvollständig. Sicherungsordner bleibt: $dir. "+$_.Exception.Message)}
}
function Test-TGFParityPowerExports {
 param($Record)
 $dir=[IO.Path]::GetFullPath([string]$Record.Directory)
 if([IO.Path]::GetDirectoryName($dir) -ine [IO.Path]::GetFullPath($script:ParityDir) -or [IO.Path]::GetFileName($dir) -cnotmatch '^power-reset-[a-f0-9]{32}$'){throw 'Ungültiger Sicherungsordner.'}
 $di=Get-Item -LiteralPath $dir -Force -ErrorAction Stop
 if(-not $di.PSIsContainer -or ($di.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Sicherungsordner.'}
 $probe=[IO.DirectoryInfo]::new($dir)
 while($probe){if($probe.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Sicherungsordner.'};$probe=$probe.Parent}
 foreach($entry in $Record.Items){
  if($entry.Guid -notmatch '^(?i)[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$' -or $entry.Hash -cnotmatch '^[A-F0-9]{64}$'){throw 'Ungültige Plansicherung.'}
  $file=Get-Item -LiteralPath (Join-Path $dir ($entry.Guid+'.pow')) -Force -ErrorAction Stop
  if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.Length -le 0 -or $file.Length -gt 20MB -or (Get-TGFParityPowerFileHash -Path $file.FullName) -cne $entry.Hash){throw 'Plansicherung verändert oder nicht lesbar.'}
  if($entry.QueryHash -and $entry.QueryHash -cnotmatch '^[A-F0-9]{64}$'){throw 'Ungültiger Prüfwert.'}
 }
 return $dir
}
function Save-TGFParityPowerPostState {
 param([string]$Directory,$State)
 $path=Join-Path $Directory 'post.json'
 $bytes=[Text.Encoding]::UTF8.GetBytes(($State|ConvertTo-Json -Depth 5 -Compress))
 $s=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Start-TGFParityPowerDefaults {
 param([string]$PreviewToken)
 if(Test-Path -LiteralPath (Get-TGFParityFile 'WPFRemoveUltPerf')){throw 'Vorhandene Energieplansicherung zuerst prüfen.'}
 $data=ConvertFrom-TGFParityPowerResetToken $PreviewToken
 $backup=Save-TGFParityPowerExports $data
 $record=@{Version=1;Key='WPFRemoveUltPerf';Mode='Defaults';Active=$data.Active;Directory=$backup.Directory;Items=@($backup.Items)}
 try{Write-TGFParitySnapshot 'WPFRemoveUltPerf' $record}
 catch{throw ("Sicherung konnte nicht registriert werden. Exportdateien bleiben in $($backup.Directory). "+$_.Exception.Message)}
 try{
  $null=Test-TGFParityPowerExports $record
  $null=ConvertFrom-TGFParityPowerResetToken $PreviewToken
  foreach($entry in $record.Items){if((Get-TGFParityPowerQueryHash -Guid $entry.Guid) -cne $entry.QueryHash){throw 'Ein Energieplan wurde nach dem Export geändert.'}}
  $null=Invoke-TGFPowerCfg @('/restoredefaultschemes')
  $plans=@(Get-TGFParityPowerPlans);$active=(Get-TGFActivePowerGuid).ToLowerInvariant()
  if($active -notin $plans.Guid){throw 'Windows-Standardpläne nicht bestätigt.'}
  $after=@(foreach($plan in $plans){[pscustomobject]@{Guid=$plan.Guid;QueryHash=(Get-TGFParityPowerQueryHash -Guid $plan.Guid)}})
  Save-TGFParityPowerPostState -Directory $backup.Directory -State @{Version=2;Active=$active;Guids=@($plans.Guid);Plans=$after}
 }catch{throw ("Der Reset wurde nicht vollständig bestätigt. Exportierte Pläne und Sicherung bleiben in $($backup.Directory). "+$_.Exception.Message)}
 return @{Success=$true;Message="Windows-Standardpläne wiederhergestellt. Alle bisherigen Pläne wurden nach $($backup.Directory) exportiert. Die automatische Rücknahme kann bei GUID-Kollisionen unvollständig sein.";Changed=$true}
}
function Undo-TGFParityPowerDefaults {
 $record=Read-TGFParitySnapshot 'WPFRemoveUltPerf'
 if($record.Mode -cne 'Defaults' -or $record.Items -isnot [array] -or $record.Items.Count -lt 1 -or $record.Items.Count -gt 128 -or @($record.Items.Guid|Select-Object -Unique).Count -ne $record.Items.Count){throw 'Energieplansicherung ungültig.'}
 $dir=Test-TGFParityPowerExports $record
 $postPath=Join-Path $dir 'post.json'
 $postFile=Get-Item -LiteralPath $postPath -Force -ErrorAction Stop
 if($postFile.PSIsContainer -or ($postFile.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $postFile.Length -gt 65536){throw 'Ergebnisdatei des Resets ungültig.'}
 $post=Get-Content -LiteralPath $postPath -Raw -Encoding UTF8 -ErrorAction Stop|ConvertFrom-Json -ErrorAction Stop
 if($post.Version -notin 1,2 -or $post.Guids -isnot [array] -or $post.Active -notin $post.Guids){throw 'Ergebnis des Resets nicht vollständig gesichert. Manuelle Wiederherstellung der .pow-Dateien erforderlich.'}
 $originalActive=$record.Active.ToLowerInvariant()
 if($originalActive -notin @($record.Items.Guid)){throw 'Ursprünglicher aktiver Plan fehlt in der Sicherung.'}
 $activeEntry=@($record.Items|Where-Object {$_.Guid -ieq $originalActive})
 if($activeEntry.Count -ne 1){throw 'Ursprünglicher Energieplan ist nicht eindeutig.'}
 $possibleCopy=Get-TGFParityPowerCopyGuid -Directory $dir -Guid $originalActive -FileHash $activeEntry[0].Hash
 $currentActive=(Get-TGFActivePowerGuid).ToLowerInvariant()
 if($currentActive -notin @($post.Active.ToLowerInvariant(),$originalActive,$possibleCopy)){throw 'Aktiver Energieplan wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
 if($post.Version -eq 2 -and $currentActive -eq $post.Active.ToLowerInvariant()){
  $initial=@($post.Plans|Where-Object {$_.Guid -ieq $post.Active})
  if($initial.Count -ne 1 -or $initial[0].QueryHash -cnotmatch '^[A-F0-9]{64}$' -or (Get-TGFParityPowerQueryHash -Guid $post.Active) -cne $initial[0].QueryHash){throw 'Aktiver Energieplan wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
 }elseif($currentActive -ne $post.Active.ToLowerInvariant()){
  if($activeEntry[0].QueryHash -cnotmatch '^[A-F0-9]{64}$' -or (Get-TGFParityPowerQueryHash -Guid $currentActive) -cne $activeEntry[0].QueryHash){throw 'Aktiver wiederhergestellter Plan wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
 }
 $imported=0;$matched=0;$copied=0;$unverified=0;$activeTarget=$null
 foreach($entry in $record.Items){
  $current=@(Get-TGFParityPowerPlans)
  $target=[string]$entry.Guid
  $hasHash=([string]$entry.QueryHash -cmatch '^[A-F0-9]{64}$')
  $existing=($target -in $current.Guid)
  if($existing -and -not $hasHash){
   $unverified++
   if($entry.Guid -ieq $originalActive){$activeTarget=$target}
   continue
  }
  if($existing -and $hasHash -and (Get-TGFParityPowerQueryHash -Guid $target) -ceq $entry.QueryHash){
   $matched++
  }else{
   if($existing){
    $target=Get-TGFParityPowerCopyGuid -Directory $dir -Guid $entry.Guid -FileHash $entry.Hash
    if($target -ieq $entry.Guid){throw 'Sicherungskopie hat dieselbe GUID.'}
   }
   $current=@(Get-TGFParityPowerPlans)
   if($target -in $current.Guid){
    if(-not $hasHash -or (Get-TGFParityPowerQueryHash -Guid $target) -cne $entry.QueryHash){throw 'GUID der Sicherungskopie ist bereits anders belegt. Sicherung bleibt erhalten.'}
   }else{
    $null=Invoke-TGFPowerCfg @('/import',(Join-Path $dir ($entry.Guid+'.pow')),$target)
    $check=@(Get-TGFParityPowerPlans)
    if($target -notin $check.Guid){throw 'Import nicht bestätigt. Sicherung bleibt erhalten.'}
    $imported++
    if($hasHash -and (Get-TGFParityPowerQueryHash -Guid $target) -cne $entry.QueryHash){throw 'Importierter Energieplan stimmt in der Abfrage nicht überein. Sicherung bleibt erhalten.'}
   }
   if($existing){$copied++}
   if(-not $hasHash){$unverified++}
  }
  if($entry.Guid -ieq $originalActive){$activeTarget=$target}
 }
 if(-not $activeTarget){throw 'Aktiver Ursprungsplan wurde nicht zugeordnet.'}
 $canActivate=($unverified -eq 0 -and ($post.Version -eq 2 -or $currentActive -eq $activeTarget))
 if($canActivate -and (Get-TGFActivePowerGuid) -ine $activeTarget){
  if((Get-TGFActivePowerGuid) -ine $currentActive){throw 'Aktiver Energieplan wurde zwischenzeitlich geändert.'}
  $null=Invoke-TGFPowerCfg @('/setactive',$activeTarget)
  if((Get-TGFActivePowerGuid) -ine $activeTarget){throw 'Ursprünglicher aktiver Plan nicht bestätigt.'}
 }
 if($unverified -or -not $canActivate){return @{Success=$false;Message="$imported Pläne importiert, $matched verglichen. Eine ältere Sicherung enthält keine vollständigen Prüfdaten; aktiver Plan oder Inhalte bleiben unbestätigt. Exportdateien bleiben in $dir.";Changed=($imported -gt 0)}}
 Remove-TGFParitySystemSnapshot 'WPFRemoveUltPerf'
 return @{Success=$true;Message="$matched unveränderte Pläne erkannt, $imported Pläne importiert, darunter $copied Kopien bei abweichenden GUIDs. Ursprünglicher aktiver Plan ist zugeordnet. Exportdateien bleiben in $dir.";Changed=($imported -gt 0 -or $currentActive -ne $activeTarget)}
}
function Invoke-TGFParitySystem {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Key,[Parameter(Mandatory)][ValidateSet('Preview','Apply','Undo')][string]$Action,[string]$Option='',[switch]$Confirmed,[string]$PreviewToken='')
 if(-not $script:ParitySystemDefs.Contains($Key)){throw 'Unbekannte Aktion.'}
 if($Action -ne 'Preview' -and -not $Confirmed){throw 'Bestätigung erforderlich.'}
 $d=$script:ParitySystemDefs[$Key]
 if(-not $Option -and $Key -in 'WPFTweaksDisableIPv6','WPFTweaksTeredo'){$Option='Komponenten'}
 if(!$Option -and $Key -in 'WPFTweaksDeleteTempFiles','WPFTweaksDiskCleanup'){$Option=$d.Options[0]}
 if(-not $Option -and $Key -eq 'WPFRemoveUltPerf'){$Option='Nur TGF-Ultimate'}
 if($d.Options.Count -and $Action -ne 'Undo' -and $Option -notin $d.Options){throw 'Ungültige Auswahl.'}
 if(-not $d.Options.Count -and $Option){throw 'Für diese Aktion gibt es keine Auswahl.'}
 if($Action -eq 'Undo' -and -not $d.CanUndo){throw 'Diese Aktion hat keine automatische Rücknahme.'}
 if($Key -eq 'WPFTweaksDeleteTempFiles' -and $Option -cne 'Quarantäne'){
  . (Join-Path $PSScriptRoot 'ParityMaintenance.ps1')
  return Invoke-TGFTempSweep -Action $Action -Option $Option -PreviewToken $PreviewToken -Confirmed:$Confirmed
 }
 if($Key -eq 'WPFTweaksDiskCleanup' -and $Option -cne 'Windows-Dialog'){
  . (Join-Path $PSScriptRoot 'ParityMaintenance.ps1')
  return Invoke-TGFComponentCleanup -Action $Action -Option $Option -Confirmed:$Confirmed
 }
 if($Action -eq 'Undo' -and $Key -eq 'WPFRemoveUltPerf' -and $Option -cne 'Alle Windows-Pläne zurücksetzen'){throw 'Nur die globale Rücksetzung besitzt eine Plansicherung.'}
 $changed=$false;$message=''
 if($Action -eq 'Preview'){
  switch($Key){
   {$_ -in 'WPFTweaksDisableIPv6','WPFTweaksTeredo'} {
    if($Option -ne 'Komponenten'){
     . (Join-Path $PSScriptRoot 'AdvancedTools.ps1');. (Join-Path $PSScriptRoot 'ParityNetwork.ps1')
     $preview=New-TGFParityNetworkPreview -Key $Key -Scope $Option
     return [pscustomobject]@{Success=$true;Message=$preview.Message;Changed=$false;PreviewToken=$preview.Token}
    }
    $s=Get-TGFParityIPv6State;$message="Aktueller IPv6-Komponentenwert: $($s.Value). $($d.Description)"
   }
   'WPFTweaksIPv46' {$s=Get-TGFParityIPv6State;$message="Aktueller IPv6-Komponentenwert: $($s.Value). $($d.Description)"}
   'WPFTweaksHiber' {. (Join-Path $PSScriptRoot 'PowerLab.ps1');$s=Get-TGFPowerLabHibernate
    if(!$s.Known -and ($null -eq $s.Enabled -or $s.Enabled -ne 0)){return [pscustomobject]@{Success=$false;Changed=$false;Message='Typ oder Größe der Ruhezustandsdatei sind nicht eindeutig rücksicherbar.'}}
    $message="Ruhezustand: $($s.Enabled), Typ: $($s.Type), Standardgröße: $($s.SizePercent). $($d.Description)"}
   'WPFTweaksReservedStorage' {$message="Aktueller Zustand: $(Get-TGFParityReservedState). $($d.Description)"}
   'WPFchangedns' {
    . (Join-Path $PSScriptRoot 'AdvancedTools.ps1');. (Join-Path $PSScriptRoot 'NetworkLab.ps1')
    $a=Get-TGFParityDnsAdapter;$s=Get-TGFParityDnsState $a.ifIndex
    $extra=if($Option -eq 'Fastest'){'Nach Bestätigung misst TGF Google und Cloudflare. Ähnliche Antworten oder unvollständige Reihen verhindern eine automatische Auswahl.'}elseif($Option -in 'Default','DHCP'){'Windows setzt IPv4 und IPv6 auf automatische DNS-Quelle zurück.'}else{"Anbieter-Auswahl: $Option."}
    $hasSaved=Test-Path -LiteralPath (Get-TGFParityFile $Key) -PathType Leaf
    $message="Adapter $($a.Name) · Quelle $($s.Source) · IPv4-DNS $($s.Servers -join ', '). $extra $($d.Description)"
    if($hasSaved){$message+=' Eine DNS-Sicherung ist vorhanden. Vor der nächsten Änderung zuerst zurücknehmen.'}
    return [pscustomobject]@{Success=$true;Message=$message;Changed=$false;CanApply=(!$hasSaved);HasBackup=[bool]$hasSaved}
   }
   'WPFRemoveUltPerf' {
    if($Option -eq 'Alle Windows-Pläne zurücksetzen'){
     $preview=New-TGFParityPowerResetPreview
     return [pscustomobject]@{Success=$true;Message=$preview.Message;Changed=$false;PreviewToken=$preview.Token}
    }
    $currentPlan=Get-TGFActivePowerGuid;$planState=Get-TGFUltimateState
    if(!$planState -or $planState.CreatedHash -cnotmatch '^[A-F0-9]{64}$'){
     return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$false;Changed=$false;Message="Aktiver Energieplan: $currentPlan. Für den älteren TGF-Plan fehlt der ursprüngliche Prüfwert. Kein Plan wird gelöscht. Den zuvor aktiven Plan über Windows-Energieoptionen auswählen und den TGF-Plan dort nach eigener Prüfung verwalten."}
    }
    if((Get-TGFUltimatePlanHash -Guid $planState.CreatedGuid) -cne $planState.CreatedHash){return [pscustomobject]@{Success=$true;CanApply=$false;HasBackup=$false;Changed=$false;Message='Der TGF-Energieplan wurde seit seiner Erstellung geändert. Kein Plan wird gelöscht. Einstellungen in Windows-Energieoptionen prüfen und bei Bedarf selbst sichern.'}}
    $message="Aktiver Energieplan: $currentPlan. TGF-Plan stimmt mit dem gespeicherten Prüfwert überein. $($d.Description)"
   }
   'WPFAddUltPerf' {$message="Aktiver Energieplan: $(Get-TGFActivePowerGuid). $($d.Description)"}
   'WPFTweaksDeleteTempFiles' {
    $preview=Get-TGFParityTempPreview
    return [pscustomobject]@{Success=$true;Message=$preview.Message;Changed=$false;PreviewToken=$preview.PreviewToken}
   }
   default {$message=$d.Description}
  }
  return [pscustomobject]@{Success=$true;Message=$message;Changed=$false}
 }
 Assert-TGFWriteAccess
 switch($Key){
  {$_ -in 'WPFTweaksIPv46','WPFTweaksDisableIPv6','WPFTweaksTeredo'} {
   $id='TGF-PARITY-'+$Key
   if($Action -eq 'Apply'){
    $state=Get-TGFParityIPv6State;$plan=@(Get-TGFParityComponentPlan $Key $state.Value)
    $extended=($Key -in 'WPFTweaksDisableIPv6','WPFTweaksTeredo' -and $Option -ne 'Komponenten')
    $record=$null
    if($extended){
     . (Join-Path $PSScriptRoot 'AdvancedTools.ps1');. (Join-Path $PSScriptRoot 'ParityNetwork.ps1')
     if(Test-Path -LiteralPath (Get-TGFParityFile $Key)){throw 'Vorhandene Netzwerksicherung zuerst zurücknehmen.'}
     $record=ConvertFrom-TGFParityNetworkToken -Token $PreviewToken -Key $Key -Scope $Option
     if($record.IPv6.Exists -ne $state.Exists -or $record.IPv6.Value -ne $state.Value){throw 'IPv6-Komponentenwert hat sich geändert.'}
     Write-TGFParitySnapshot $Key @{Version=1;Key=$Key;Scope=$Option;IPv6=$record.IPv6;Bindings=@($record.Bindings);Teredo=$record.Teredo}
    }
    if(-not ($state.Exists -and $state.Value -eq $plan[0].Value)){
     Invoke-TGFRegistryChange -Id $id -Plan $plan
     if(-not (Test-TGFRegistryPlan $plan)){throw 'IPv6-Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
     $changed=$true
    }elseif(-not $extended){return [pscustomobject]@{Success=$true;Message='Das Komponentenbit ist bereits gesetzt.';Changed=$false}}
    if($extended){
     if($Key -eq 'WPFTweaksDisableIPv6'){Set-TGFParityBindings -Rows @($record.Bindings);$changed=$true}
     else {
      $now=Get-TGFParityTeredoState
      if($now.Type -ne $record.Teredo.Type -or -not (Test-TGFParityTeredoOther $now $record.Teredo)){throw 'Teredo wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
      if($now.Type -ne 'Disabled'){Set-TGFParityTeredoType -Type Disabled;$changed=$true}
      $after=Get-TGFParityTeredoState
      if($after.Type -ne 'Disabled' -or -not (Test-TGFParityTeredoOther $after $record.Teredo)){throw 'Teredo-Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
     }
    }
    $message='IPv6-Komponentenwert und gewählte Reichweite geprüft. Ein Neustart kann erforderlich sein.'
   }else{
    $networkPath=Get-TGFParityFile $Key
    $hasExtended=($Key -in 'WPFTweaksDisableIPv6','WPFTweaksTeredo' -and (Test-Path -LiteralPath $networkPath))
    if($hasExtended){
     . (Join-Path $PSScriptRoot 'AdvancedTools.ps1');. (Join-Path $PSScriptRoot 'ParityNetwork.ps1')
     $record=Read-TGFParitySnapshot $Key
     if($record.IPv6.Exists -isnot [bool] -or $record.IPv6.Value -lt 0 -or $record.IPv6.Value -gt 255){throw 'Netzwerksicherung ungültig.'}
     if($Key -eq 'WPFTweaksDisableIPv6'){
      if($record.Scope -notin 'Aktiver Adapter','Alle Adapter' -or $record.Bindings -isnot [array] -or $record.Bindings.Count -lt 1 -or $record.Bindings.Count -gt 128){throw 'Adapter-Sicherung ungültig.'}
      foreach($row in $record.Bindings){$guid=[guid]::Empty;if(-not [guid]::TryParse([string]$row.Guid,[ref]$guid) -or $row.Enabled -isnot [bool] -or $row.Name -isnot [string] -or -not $row.Name){throw 'Adapter-Sicherung ungültig.'}}
     }else{
      if($record.Scope -ne 'Komponenten und netsh' -or $record.Teredo.Type -notin 'Default','Disabled','Client','Enterpriseclient','Natawareclient'){throw 'Teredo-Sicherung ungültig.'}
     }
     $old=[int]$record.IPv6.Value
     $plan=@(Get-TGFParityComponentPlan $Key $old)
     $current=Get-TGFParityIPv6State
     $isOriginal=($current.Exists -eq $record.IPv6.Exists -and $current.Value -eq $old)
     $isApplied=($current.Exists -and $current.Value -eq $plan[0].Value)
     $file=Join-Path $script:Config.BackupPath ($id+'.clixml')
     $hasRegistry=Test-Path -LiteralPath $file -PathType Leaf
     if(-not $isOriginal -and (-not $isApplied -or -not $hasRegistry)){throw 'IPv6-Komponentenwert geändert oder Sicherung fehlt.'}
     if($Key -eq 'WPFTweaksDisableIPv6'){Set-TGFParityBindings -Rows @($record.Bindings) -Undo}
     else {
      $now=Get-TGFParityTeredoState
      if(-not (Test-TGFParityTeredoOther $now $record.Teredo) -or $now.Type -notin @('Disabled',$record.Teredo.Type)){throw 'Teredo-Konfiguration wurde geändert. Sicherung bleibt erhalten.'}
      if($now.Type -ne $record.Teredo.Type){Set-TGFParityTeredoType -Type $record.Teredo.Type}
      $after=Get-TGFParityTeredoState
      if($after.Type -ne $record.Teredo.Type -or -not (Test-TGFParityTeredoOther $after $record.Teredo)){throw 'Teredo-Rücknahme nicht bestätigt.'}
     }
     if($hasRegistry){Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo}
     Remove-TGFParitySystemSnapshot $Key
     return [pscustomobject]@{Success=$true;Message='Gesicherte Netzwerkzustände zurückgenommen. Ein Neustart kann erforderlich sein.';Changed=$true}
    }
    $file=Join-Path $script:Config.BackupPath ($id+'.clixml')
    $saved=@(Import-Clixml -LiteralPath $file -ErrorAction Stop)
    if($saved.Count -ne 1 -or $saved[0].Path -ine 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters' -or $saved[0].Name -ine 'DisabledComponents' -or $saved[0].Exists -isnot [bool] -or ($saved[0].Exists -and $saved[0].Kind -ne 'DWord')){throw 'Sicherung ungültig.'}
    $old=if($saved[0].Exists){[int]$saved[0].Value}else{0}
    $plan=@(Get-TGFParityComponentPlan $Key $old)
    if(-not (Test-TGFRegistryPlan $plan)){throw 'IPv6-Wert wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
    Invoke-TGFRegistryChange -Id $id -Plan $plan -Undo
    $message='Ursprünglicher IPv6-Komponentenwert wiederhergestellt. Ein Neustart kann erforderlich sein.';$changed=$true
   }
  }
  'WPFTweaksReservedStorage' {
   $path=Get-TGFParityFile $Key
   if($Action -eq 'Apply'){
    if(Test-Path -LiteralPath $path){throw 'Vorhandene Sicherung zuerst zurücknehmen.'}
    $before=Get-TGFParityReservedState
    if($before -eq 'Disabled'){return [pscustomobject]@{Success=$true;Message='Reservierter Speicher ist bereits deaktiviert.';Changed=$false}}
    Write-TGFParitySnapshot $Key @{Version=1;Key=$Key;Before=$before;Applied='Disabled'}
    if((Get-TGFParityReservedState) -ne $before){throw 'Zustand geändert. Sicherung bleibt erhalten.'}
    $null=Set-WindowsReservedStorageState -State Disabled -ErrorAction Stop
    if((Get-TGFParityReservedState) -ne 'Disabled'){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
    $message='Reservierter Speicher deaktiviert und zurückgelesen.';$changed=$true
   }else{
    $record=Read-TGFParitySnapshot $Key
    if($record.Before -ne 'Enabled' -or $record.Applied -ne 'Disabled'){throw 'Sicherung ungültig.'}
    $current=Get-TGFParityReservedState
    if($current -notin @($record.Before,$record.Applied)){throw 'Zustand geändert. Sicherung bleibt erhalten.'}
    if($current -ne $record.Before){$null=Set-WindowsReservedStorageState -State Enabled -ErrorAction Stop}
    if((Get-TGFParityReservedState) -ne $record.Before){throw 'Rücklesen fehlgeschlagen.'}
    Remove-TGFParitySystemSnapshot $Key;$message='Ursprünglicher Speicherstatus wiederhergestellt.';$changed=($current -ne $record.Before)
   }
  }
  'WPFTweaksHiber' {
   . (Join-Path $PSScriptRoot 'PowerLab.ps1')
   $path=Get-TGFParityFile $Key
   if($Action -eq 'Apply'){
    if(Test-Path -LiteralPath $path){throw 'Vorhandene Sicherung zuerst zurücknehmen.'}
    $before=Get-TGFPowerLabHibernate
    if($null -ne $before.Enabled -and $before.Enabled -eq 0){return [pscustomobject]@{Success=$true;Message='Ruhezustand ist bereits ausgeschaltet.';Changed=$false}}
    if(-not $before.Known){throw 'Ruhezustandstyp oder Dateigröße sind nicht eindeutig rücksicherbar.'}
    Write-TGFParitySnapshot $Key @{Version=1;Key=$Key;Before=$before.Type;Size=$before.SizePercent;Applied=0}
    $null=Invoke-TGFParityPower @('/hibernate','off')
    $after=Get-TGFPowerLabHibernate
    if($after.Enabled -ne 0){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
    $message='Ruhezustand ausgeschaltet und zurückgelesen.';$changed=$true
   }else{
    $record=Read-TGFParitySnapshot $Key
    if($record.Before -notin @('full','reduced') -or $record.Size -ne 0 -or $record.Applied -ne 0){throw 'Sicherung ungültig.'}
    $current=Get-TGFPowerLabHibernate
    if($current.Enabled -ne 0){throw 'Ruhezustand wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
    $null=Invoke-TGFParityPower @('/hibernate','on')
    $null=Invoke-TGFParityPower @('/hibernate','/type',$record.Before)
    $after=Get-TGFPowerLabHibernate
    if(-not $after.Known -or $after.Type -ne $record.Before){throw 'Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
    Remove-TGFParitySystemSnapshot $Key;$message='Ursprünglicher Ruhezustand wiederhergestellt.';$changed=$true
   }
  }
  'WPFTweaksRestorePoint' {
   . (Join-Path $PSScriptRoot 'WindowsMaintenance.ps1')
   $protection=$Option -eq 'Computerschutz aktivieren und Punkt erstellen'
   try{
    if($protection){
     $drive=[IO.Path]::GetPathRoot([Environment]::SystemDirectory)
     $null=Enable-ComputerRestore -Drive $drive -ErrorAction Stop
    }
    $r=New-TGFUserRestorePoint -Confirmed
    return [pscustomobject]@{Success=[bool]$r.Success;Message=$r.Message;Changed=($protection -or $r.Success)}
   }catch{
    return [pscustomobject]@{Success=$false;Changed=$protection;Message="Kein neuer Punkt bestätigt. Prüfe Computerschutz, Richtlinien und die 24-Stunden-Grenze. $($_.Exception.Message)"}
   }
  }
  'WPFTweaksDiskCleanup' {
   $path=Join-Path ([Environment]::SystemDirectory) 'cleanmgr.exe'
   if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw 'Windows-Datenträgerbereinigung fehlt.'}
   Start-Process -FilePath $path -ErrorAction Stop
   $message='Windows-Datenträgerbereinigung geöffnet. Dateien erst dort auswählen.';$changed=$false
  }
  'WPFTweaksDeleteTempFiles' {
   if($Action -eq 'Undo'){$r=Undo-TGFParityTempCleanup;$message=$r.Message;$changed=($r.Restored -gt 0)}
   else {if(-not $PreviewToken){throw 'Zuerst die Dateivorschau prüfen.'};$r=Invoke-TGFParityTempCleanup -PreviewToken $PreviewToken;$message=$r.Message;$changed=($r.Moved -gt 0)}
  }
  'WPFAddUltPerf' {
   if($Action -eq 'Undo'){if(-not (Test-TGFUltimatePlan)){throw 'Aktiver Energieplan wurde zwischenzeitlich geändert.'};Undo-TGFUltimatePlan;$message='Vorheriger Energieplan wiederhergestellt.'}
   else {Set-TGFUltimatePlan;if(-not (Test-TGFUltimatePlan)){throw 'Energieplan nicht bestätigt.'};$message='Ultimate Performance ist aktiv.'}
   $changed=$true
  }
  'WPFRemoveUltPerf' {
   if($Action -eq 'Undo'){$r=Undo-TGFParityPowerDefaults}
   elseif($Option -eq 'Alle Windows-Pläne zurücksetzen'){$r=Start-TGFParityPowerDefaults -PreviewToken $PreviewToken}
   else {$r=Remove-TGFParityUltimatePlan;$r.Changed=[bool]$r.Success}
   return [pscustomobject]@{Success=[bool]$r.Success;Message=$r.Message;Changed=[bool]$r.Changed}
  }
  'WPFchangedns' {
   . (Join-Path $PSScriptRoot 'AdvancedTools.ps1');. (Join-Path $PSScriptRoot 'NetworkLab.ps1')
   $path=Get-TGFParityFile $Key
   if($Action -eq 'Apply'){
    if(Test-Path -LiteralPath $path){throw 'Vorherige DNS-Sicherung zuerst zurücknehmen.'}
    $adapter=Get-TGFParityDnsAdapter
    try{$chosen=if($Option -eq 'Fastest'){Get-TGFParityFastestProvider}else{$Option}}
    catch{return [pscustomobject]@{Success=$false;Message=('DNS unverändert. '+$_.Exception.Message);Changed=$false;HasBackup=$false}}
    $automatic=$chosen -in 'Default','DHCP'
    $provider=if(-not $automatic){Get-TGFParityDnsProvider $chosen}else{$null}
    $families=@(Get-TGFParityDnsFamilies -Index $adapter.ifIndex -Option $chosen)
    $original=@(foreach($family in $families){
     $current=Get-TGFParityDnsState -Index $adapter.ifIndex -Family $family
     if($current.Guid -ine ([guid]$adapter.InterfaceGuid).ToString('B')){throw 'Adapter hat sich geändert.'}
     [pscustomobject]@{Family=$family;BeforeSource=$current.Source;BeforeServers=@($current.Servers);AppliedSource=if($automatic){'Automatic'}else{'Manual'};AppliedServers=if($automatic){@()}else{@($provider[$family])}}
    })
    $needs=@($original|Where-Object {-not (Test-TGFParityDnsStateMatch -Actual (Get-TGFParityDnsState -Index $adapter.ifIndex -Family $_.Family) -Source $_.AppliedSource -Servers $_.AppliedServers)})
    if(-not $needs.Count){return [pscustomobject]@{Success=$true;Message='Ausgewählter DNS-Zustand ist bereits gesetzt.';Changed=$false}}
    Write-TGFParitySnapshot $Key @{Version=1;Key=$Key;Guid=([guid]$adapter.InterfaceGuid).ToString('B');Families=$original}
    foreach($entry in $original){
     $now=Get-TGFParityDnsState -Index $adapter.ifIndex -Family $entry.Family
     if($now.Guid -ine ([guid]$adapter.InterfaceGuid).ToString('B') -or -not (Test-TGFParityDnsStateMatch $now $entry.BeforeSource $entry.BeforeServers)){throw 'Adapter oder DNS hat sich geändert. Sicherung bleibt erhalten.'}
    }
    foreach($entry in $needs){
     $active=Get-TGFParityDnsAdapter
     if(([guid]$active.InterfaceGuid) -ne ([guid]$adapter.InterfaceGuid)){throw 'Aktiver Adapter hat sich geändert. Sicherung bleibt erhalten.'}
     $current=Get-TGFParityDnsState -Index $adapter.ifIndex -Family $entry.Family
     if(-not (Test-TGFParityDnsStateMatch $current $entry.BeforeSource $entry.BeforeServers)){throw 'DNS wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
     $input=Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily $entry.Family -ErrorAction Stop
     if($entry.AppliedSource -eq 'Automatic'){Set-DnsClientServerAddress -InputObject $input -ResetServerAddresses -ErrorAction Stop}
     else {Set-DnsClientServerAddress -InputObject $input -ServerAddresses @($entry.AppliedServers) -ErrorAction Stop}
     $after=Get-TGFParityDnsState -Index $adapter.ifIndex -Family $entry.Family
     if(-not (Test-TGFParityDnsStateMatch $after $entry.AppliedSource $entry.AppliedServers)){throw 'DNS-Rücklesen fehlgeschlagen. Sicherung bleibt erhalten.'}
    }
    $message="$chosen gesetzt und zurückgelesen. Adressfamilien: $($families -join ', '). Andere Adapter bleiben unverändert.";$changed=$true
   }else{
    $record=Read-TGFParitySnapshot $Key
    $matches=@(Get-NetAdapter -ErrorAction Stop|Where-Object {([guid]$_.InterfaceGuid) -eq ([guid]$record.Guid)})
    if($matches.Count -ne 1){throw 'Gesicherter Adapter nicht eindeutig verfügbar.'}
    $adapter=$matches[0]
    $entries=if($record.Families){@($record.Families)}elseif($record.BeforeSource -in 'Automatic','Manual' -and @($record.Applied).Count -eq 2){
     @([pscustomobject]@{Family='IPv4';BeforeSource=$record.BeforeSource;BeforeServers=@($record.BeforeServers);AppliedSource='Manual';AppliedServers=@($record.Applied)})
    }else{throw 'DNS-Sicherung ungültig.'}
    $seen=@{}
    foreach($entry in $entries){
     if($entry.Family -notin 'IPv4','IPv6' -or $seen.ContainsKey([string]$entry.Family) -or $entry.BeforeSource -notin 'Automatic','Manual' -or $entry.AppliedSource -notin 'Automatic','Manual'){throw 'DNS-Sicherung ungültig.'}
     $seen[[string]$entry.Family]=$true
     if($entry.BeforeSource -eq 'Manual' -and -not @($entry.BeforeServers).Count){throw 'Gesicherte Server fehlen.'}
     if($entry.AppliedSource -eq 'Manual' -and -not @($entry.AppliedServers).Count){throw 'Gesetzte Server fehlen.'}
     $now=Get-TGFParityDnsState -Index $adapter.ifIndex -Family $entry.Family
     $isBefore=Test-TGFParityDnsStateMatch $now $entry.BeforeSource @($entry.BeforeServers)
     $isApplied=Test-TGFParityDnsStateMatch $now $entry.AppliedSource @($entry.AppliedServers)
     if(-not $isBefore -and -not $isApplied){throw 'DNS wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
    }
    foreach($entry in $entries){
     $now=Get-TGFParityDnsState -Index $adapter.ifIndex -Family $entry.Family
     if(Test-TGFParityDnsStateMatch $now $entry.BeforeSource @($entry.BeforeServers)){continue}
     if(-not (Test-TGFParityDnsStateMatch $now $entry.AppliedSource @($entry.AppliedServers))){throw 'DNS wurde zwischenzeitlich geändert. Sicherung bleibt erhalten.'}
     $input=Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily $entry.Family -ErrorAction Stop
     if($entry.BeforeSource -eq 'Automatic'){Set-DnsClientServerAddress -InputObject $input -ResetServerAddresses -ErrorAction Stop}
     else {Set-DnsClientServerAddress -InputObject $input -ServerAddresses @($entry.BeforeServers) -ErrorAction Stop}
     $after=Get-TGFParityDnsState -Index $adapter.ifIndex -Family $entry.Family
     if(-not (Test-TGFParityDnsStateMatch $after $entry.BeforeSource @($entry.BeforeServers))){throw 'DNS-Rücknahme nicht bestätigt.'}
    }
    Remove-TGFParitySystemSnapshot $Key;$message='Ursprüngliche DNS-Quellen wiederhergestellt.';$changed=$true
   }  }
 }
 return [pscustomobject]@{Success=$true;Message=$message;Changed=$changed}
}
