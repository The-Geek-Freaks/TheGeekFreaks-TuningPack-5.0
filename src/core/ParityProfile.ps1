#Requires -Version 5.1
# CTT PowerShell 7 profile, pinned upstream bytes with explicitly documented local startup guards.
$script:CTTCommit='daa7ba227573de2a97739f15762f2ec231817925'
$script:CTTOriginalSha='E249C4F838B72FCAEA0742C1922B6542567B42AFCF11A9462D7BBC0F163E1ADE'
$script:CTTPatchedSha='0718427F3A5BA4320B15092C273CBCF53A556F387CC3118D85C195AAC158DC02'
$script:CTTLocalSha='CF756F875A29D40DF5006995CA35069F5F442726AC81D8C1C1FA8014700A0EE6'
$script:CTTLicenseSha='8D353E5A8BC69B891E948BD02AFC9C05C0AFF00C69279CA32F7B654B387792D6'
$script:CTTLocalSnippet=@'

# TGF local prompt: fixed code, no external process or remote source.
$script:TGFCTTTheme=@{PathColor='Cyan';PromptColor='Green';ShowTime=$false}
function ConvertFrom-TGFCTTThemeJson {
 [CmdletBinding()]param([Parameter(Mandatory)][string]$Json)
 if($Json.Length -gt 4096){throw 'Farbschema ist größer als 4 KiB.'}
 $d=$Json|Microsoft.PowerShell.Utility\ConvertFrom-Json -ErrorAction Stop
 $colors=@('Black','DarkBlue','DarkGreen','DarkCyan','DarkRed','DarkMagenta','DarkYellow','Gray','DarkGray','Blue','Green','Cyan','Red','Magenta','Yellow','White')
 if($null -eq $d -or $d -is [array] -or $d.Schema -cne 'tgf-ctt-theme-v1' -or
    $d.PathColor -isnot [string] -or $d.PathColor -cnotin $colors -or
    $d.PromptColor -isnot [string] -or $d.PromptColor -cnotin $colors -or $d.ShowTime -isnot [bool] -or
    @($d.PSObject.Properties.Name |Where-Object {$_ -cnotin @('Schema','PathColor','PromptColor','ShowTime')}).Count){throw 'Ungültiges Farbschema.'}
 return @{PathColor=$d.PathColor;PromptColor=$d.PromptColor;ShowTime=$d.ShowTime}
}
function Set-TGFCTTLocalPrompt {
 [CmdletBinding()]param(
  [ValidateSet('Black','DarkBlue','DarkGreen','DarkCyan','DarkRed','DarkMagenta','DarkYellow','Gray','DarkGray','Blue','Green','Cyan','Red','Magenta','Yellow','White')][string]$PathColor='Cyan',
  [ValidateSet('Black','DarkBlue','DarkGreen','DarkCyan','DarkRed','DarkMagenta','DarkYellow','Gray','DarkGray','Blue','Green','Cyan','Red','Magenta','Yellow','White')][string]$PromptColor='Green',
  [switch]$ShowTime
 )
 $script:TGFCTTTheme=@{PathColor=$PathColor;PromptColor=$PromptColor;ShowTime=[bool]$ShowTime}
}
function New-TGFCTTThemeFile {
 [CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]param()
 $folder=Microsoft.PowerShell.Management\Get-Item -LiteralPath $script:ProfileRoot -Force -ErrorAction Stop
 if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfter Profilordner wird nicht beschrieben.'}
 $path=Join-Path $script:ProfileRoot 'TGF-CTT-Theme.json'
 if(-not $PSCmdlet.ShouldProcess($path,'Neues TGF-Farbschema speichern')){return}
 $data=[ordered]@{Schema='tgf-ctt-theme-v1';PathColor=$script:TGFCTTTheme.PathColor;PromptColor=$script:TGFCTTTheme.PromptColor;ShowTime=[bool]$script:TGFCTTTheme.ShowTime}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($data|Microsoft.PowerShell.Utility\ConvertTo-Json -Compress))
 $s=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
 Microsoft.PowerShell.Utility\Write-Host "Neues Farbschema gespeichert: $path"
}
try {
 $path=Join-Path $script:ProfileRoot 'TGF-CTT-Theme.json'
 $file=Microsoft.PowerShell.Management\Get-Item -LiteralPath $path -Force -ErrorAction Stop
 if($file.PSIsContainer -or $file.Length -gt 4096 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültige Farbschema-Datei.'}
 $json=[IO.File]::ReadAllText($file.FullName,[Text.UTF8Encoding]::new($false,$true))
 $script:TGFCTTTheme=ConvertFrom-TGFCTTThemeJson -Json $json
}catch{
 # Missing, linked or invalid configuration keeps the fixed default colors.
}
function global:prompt {
 if($script:TGFCTTTheme.ShowTime){Microsoft.PowerShell.Utility\Write-Host ("["+[DateTime]::Now.ToString('HH:mm:ss')+"] ") -NoNewline -ForegroundColor $script:TGFCTTTheme.PromptColor}
 Microsoft.PowerShell.Utility\Write-Host $ExecutionContext.SessionState.Path.CurrentLocation.Path -NoNewline -ForegroundColor $script:TGFCTTTheme.PathColor
 Microsoft.PowerShell.Utility\Write-Host ' > ' -NoNewline -ForegroundColor $script:TGFCTTTheme.PromptColor
 return ' '
}

'@
function Get-TGFCTTBytesHash {
 param([byte[]]$Bytes)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{return ([BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-','')}finally{$sha.Dispose()}
}
function Test-TGFCTTNoLink {
 param([string]$Path)
 $part=[IO.Path]::GetFullPath($Path)
 while($part){
  if(Test-Path -LiteralPath $part){$item=Get-Item -LiteralPath $part -Force -ErrorAction Stop;if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfte Profil- oder Sicherungspfade werden nicht überschrieben.'}}
  $parent=Split-Path -Parent $part;if(-not $parent -or $parent -eq $part){break};$part=$parent
 }
}
function Get-TGFCTTPayload {
 param([ValidateSet('CTT Offline (PowerShell 7)','CTT Lokal (PowerShell 7)')][string]$Option='CTT Offline (PowerShell 7)')
 $path=Join-Path (Split-Path -Parent $PSScriptRoot) 'config\ctt-profile.json'
 Test-TGFCTTNoLink $path
 $f=Get-Item -LiteralPath $path -ErrorAction Stop
 if($f.Length -gt 128KB -or $f.PSIsContainer){throw 'Ungültige gebündelte CTT-Quelle.'}
 $d=Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop |ConvertFrom-Json -ErrorAction Stop
 if($d.schema -cne 'tgf-ctt-profile-v1' -or $d.commit -cne $script:CTTCommit -or
    $d.sha256 -cne $script:CTTOriginalSha -or $d.patchedSha256 -cne $script:CTTPatchedSha -or
    $d.licenseSha256 -cne $script:CTTLicenseSha -or $d.profileBase64 -isnot [string] -or $d.license -isnot [string]){throw 'CTT-Manifest stimmt nicht mit dem festen Release überein.'}
 $bytes=[Convert]::FromBase64String($d.profileBase64)
 if($bytes.Length -gt 64KB -or (Get-TGFCTTBytesHash $bytes) -cne $script:CTTOriginalSha -or
    (Get-TGFCTTBytesHash ([Text.UTF8Encoding]::new($false).GetBytes($d.license))) -cne $script:CTTLicenseSha){throw 'CTT-Quelltext oder Lizenz hat einen abweichenden Hash.'}
 $raw=[Text.UTF8Encoding]::new($false,$true).GetString($bytes)
 $guard='if ($isInteractiveShell -and (Get-Module PSReadLine)) { try { $cttOpt=Get-Command Set-PSReadLineOption -ErrorAction Stop; $cttKey=Get-Command Set-PSReadLineKeyHandler -ErrorAction Stop; $cttSig=Get-AuthenticodeSignature -LiteralPath $cttOpt.ImplementingType.Assembly.Location -ErrorAction Stop; if ($cttOpt.CommandType -eq "Cmdlet" -and $cttKey.CommandType -eq "Cmdlet" -and $cttOpt.Source -eq "PSReadLine" -and $cttKey.Source -eq "PSReadLine" -and $cttOpt.ImplementingType.Assembly.Location -eq $cttKey.ImplementingType.Assembly.Location -and $cttSig.Status -eq "Valid" -and $cttSig.SignerCertificate.Subject -match "(?i)(^|,\s*)O=Microsoft Corporation(,|$)") { Initialize-PSReadLine } } catch {} }'
 $changes=[ordered]@{
  '(?m)^\s{4}\. \$script:CustomProfile(?=\r?$)'='# TGF offline: automatic startup action omitted.'
  '(?m)^Initialize-OptionalModule(?=\r?$)'='# TGF offline: automatic startup action omitted.'
  '(?m)^Initialize-PSReadLine(?=\r?$)'=$guard
  '(?m)^Initialize-PromptTool(?=\r?$)'='# TGF offline: automatic startup action omitted.'
  '(?m)^Invoke-ScheduledProfileUpdate(?=\r?$)'='# TGF offline: automatic startup action omitted.'
 }
 foreach($entry in $changes.GetEnumerator()){
  $r=[regex]::new($entry.Key)
  if($r.Matches($raw).Count -ne 1){throw 'CTT-Anpassung passt nicht zum geprüften Quellstand.'}
  $raw=$r.Replace($raw,[string]$entry.Value,1)
 }
 $result=[Text.UTF8Encoding]::new($false).GetBytes($raw)
 if((Get-TGFCTTBytesHash $result) -cne $script:CTTPatchedSha){throw 'CTT-Zieldatei hat einen unerwarteten Hash.'}
 if($Option -ceq 'CTT Lokal (PowerShell 7)'){
  $tail=[Text.Encoding]::UTF8.GetBytes(([string][char]10)+($script:CTTLocalSnippet -replace "\r\n","\n")+([string][char]10))
  $joined=[byte[]]::new($result.Length+$tail.Length)
  [Array]::Copy($result,0,$joined,0,$result.Length)
  [Array]::Copy($tail,0,$joined,$result.Length,$tail.Length)
  if((Get-TGFCTTBytesHash $joined) -cne $script:CTTLocalSha){throw 'Lokaler CTT-Prompt hat einen unerwarteten Hash.'}
  return ,$joined
 }
 return ,$result
}
function Get-TGFCTTPaths {
 $documents=[Environment]::GetFolderPath('MyDocuments')
 if(-not $documents){throw 'Dokumentenordner ist nicht verfügbar.'}
 if(-not $script:Config.BackupPath){throw 'TGF-Sicherungspfad ist nicht verfügbar.'}
 [pscustomobject]@{
  Profile=(Join-Path (Join-Path $documents 'PowerShell') 'Microsoft.PowerShell_profile.ps1')
  Snapshot=(Join-Path $script:Config.BackupPath 'TGF-CTT-PROFILE-pwsh7.json')
 }
}
function Get-TGFCTTRegisteredPowerShell7 {
 try{$packages=@(Get-AppxPackage -Name 'Microsoft.PowerShell' -ErrorAction Stop)}catch{return}
 $appsRoot=[IO.Path]::GetFullPath((Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'WindowsApps')).TrimEnd('\')+'\'
 foreach($pkg in $packages){
  if($pkg.Name -cne 'Microsoft.PowerShell' -or $pkg.PublisherId -cne '8wekyb3d8bbwe' -or $pkg.SignatureKind -notin 'Store','System' -or [string]$pkg.Status -ne 'Ok' -or $pkg.IsFramework -or $pkg.IsResourcePackage -or -not $pkg.InstallLocation){continue}
  try{
   $dir=[IO.Path]::GetFullPath([string]$pkg.InstallLocation).TrimEnd('\')
   if(-not $dir.StartsWith($appsRoot,[StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Parent $dir) -ine $appsRoot.TrimEnd('\')){continue}
   $folder=Get-Item -LiteralPath $dir -Force -ErrorAction Stop
   if($folder.Attributes -band [IO.FileAttributes]::ReparsePoint){continue}
   $path=Join-Path $dir 'pwsh.exe';$file=Get-Item -LiteralPath $path -Force -ErrorAction Stop
   if($file.PSIsContainer -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $file.VersionInfo.ProductName -cne 'PowerShell' -or $file.VersionInfo.ProductMajorPart -lt 7){continue}
   $sig=Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
   if($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match '(?i)(^|,\s*)O=Microsoft Corporation(,|$)'){return $path}
  }catch{continue}
 }
}
function Test-TGFCTTPowerShell7 {
 $candidates=@(Get-Command pwsh.exe -CommandType Application -All -ErrorAction SilentlyContinue | ForEach-Object {$_.Source})
 if($env:ProgramFiles){$candidates+=Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'}
 foreach($candidate in @($candidates|Where-Object {$_}|Select-Object -Unique)){
  if(-not (Test-Path -LiteralPath $candidate -PathType Leaf)){continue}
  try{
   $sig=Get-AuthenticodeSignature -FilePath $candidate -ErrorAction Stop
   if($sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match '(?i)(^|,\s*)O=Microsoft Corporation(,|$)'){return}
  }catch{continue}
 }
 if(Get-TGFCTTRegisteredPowerShell7){return}
 throw 'PowerShell 7 ist nicht verfügbar oder eine gültige Microsoft-Signatur fehlt. Das Profil wurde nicht installiert.'
}
function Get-TGFCTTUserSid { [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
function Initialize-TGFCTTNative {
 if('TGF.CttProfileFile' -as [type]){return}
 Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace TGF { public static class CttProfileFile {
 [StructLayout(LayoutKind.Sequential)] struct Tag {public uint Attributes;public uint ReparseTag;}
 [StructLayout(LayoutKind.Sequential)] struct Disposition {public byte DeleteFile;}
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true,EntryPoint="CreateFileW",ExactSpelling=true)]
 static extern SafeFileHandle CreateFile(string p,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
 [DllImport("kernel32.dll",SetLastError=true)] static extern bool GetFileInformationByHandleEx(SafeFileHandle h,int c,out Tag data,uint n);
 [DllImport("kernel32.dll",SetLastError=true)] static extern bool SetFileInformationByHandle(SafeFileHandle h,int c,ref Disposition data,uint n);
 public static FileStream Open(string path,bool create) {
  SafeFileHandle h=CreateFile(path,0xC0010000u,0,IntPtr.Zero,create?1u:3u,0x00200080u,IntPtr.Zero);
  if(h.IsInvalid){int e=Marshal.GetLastWin32Error();h.Dispose();throw new System.ComponentModel.Win32Exception(e);}
  try{
   Tag t;if(!GetFileInformationByHandleEx(h,9,out t,8))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
   if((t.Attributes & 0x410u)!=0)throw new IOException("Profil ist ein Verzeichnis oder ein verknüpfter Pfad.");
   return new FileStream(h,FileAccess.ReadWrite);
  }catch{h.Dispose();throw;}
 }
 public static void MarkDelete(FileStream f) {
  Disposition d=new Disposition{DeleteFile=1};
  if(!SetFileInformationByHandle(f.SafeFileHandle,4,ref d,1))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
 }
} }
'@ -ErrorAction Stop
}
function Open-TGFCTTFile {
 param([string]$Path,[bool]$Create)
 Initialize-TGFCTTNative
 return [TGF.CttProfileFile]::Open($Path,$Create)
}
function Remove-TGFCTTOpenFile {
 param($Stream)
 [TGF.CttProfileFile]::MarkDelete($Stream)
}
function Read-TGFCTTStream {
 param($Stream,[long]$MaxBytes=8MB)
 if($Stream.Length -gt $MaxBytes){throw 'Datei überschreitet die zulässige Größe.'}
 $bytes=New-Object byte[] ([int]$Stream.Length)
 $Stream.Position=0;$offset=0
 while($offset -lt $bytes.Length){$n=$Stream.Read($bytes,$offset,$bytes.Length-$offset);if($n -le 0){throw 'Profildatei unvollständig lesbar.'};$offset+=$n}
 return ,$bytes
}
function Write-TGFCTTStream {
 param($Stream,[byte[]]$Bytes)
 $Stream.Position=0;$Stream.SetLength(0)
 $Stream.Write($Bytes,0,$Bytes.Length);$Stream.Flush($true)
 if((Get-TGFCTTBytesHash (Read-TGFCTTStream $Stream)) -cne (Get-TGFCTTBytesHash $Bytes)){throw 'Profildatei konnte nicht vollständig zurückgelesen werden.'}
}
function Get-TGFCTTSnapshot {
 param([string]$Path,[string]$Target,[string]$ExpectedHash)
 Test-TGFCTTNoLink $Path
 $f=Get-Item -LiteralPath $Path -Force -ErrorAction Stop
 if($f.PSIsContainer -or $f.Length -gt 12MB){throw 'Profilsicherung ist ungültig oder zu groß.'}
 $stream=Open-TGFCTTFile -Path $Path -Create $false
 try {
  $raw=[Text.UTF8Encoding]::new($false,$true).GetString((Read-TGFCTTStream -Stream $stream -MaxBytes 12MB))
  $d=$raw|ConvertFrom-Json -ErrorAction Stop
  if($d.Version -ne 1 -or $d.UserSid -cne (Get-TGFCTTUserSid) -or $d.Target -cne $Target -or
     $d.OriginalExists -isnot [bool] -or $d.Original -isnot [string] -or
     $d.AppliedHash -cnotin @($script:CTTPatchedSha,$script:CTTLocalSha) -or $d.OriginalHash -cnotmatch '^[A-F0-9]{64}$'){throw 'Profilsicherung passt nicht zu diesem Benutzer oder Ziel.'}
  if($ExpectedHash -cnotin @($script:CTTPatchedSha,$script:CTTLocalSha) -or $d.AppliedHash -cne $ExpectedHash){throw 'Sicherung gehört zu einer anderen CTT-Variante. Bitte dieselbe Option auswählen.'}
  $original=[Convert]::FromBase64String($d.Original)
  if($original.Length -gt 8MB -or (Get-TGFCTTBytesHash $original) -cne $d.OriginalHash -or (-not $d.OriginalExists -and $original.Length)){throw 'Profilsicherung ist beschädigt.'}
  return @{Data=$d;Raw=$raw;Original=$original;Stream=$stream}
 }catch{$stream.Dispose();throw}
}
function Save-TGFCTTSnapshot {
 param([string]$Path,$Snapshot)
 Test-TGFCTTNoLink $Path
 $folder=Split-Path -Parent $Path
 $null=New-Item -ItemType Directory -Force -Path $folder -ErrorAction Stop
 Test-TGFCTTNoLink $Path
 $bytes=[Text.Encoding]::UTF8.GetBytes(($Snapshot|ConvertTo-Json -Compress))
 $s=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$s.Write($bytes,0,$bytes.Length);$s.Flush($true)}finally{$s.Dispose()}
}
function Remove-TGFCTTSnapshot {
 param($Snapshot)
 if(-not $Snapshot.Stream){throw 'Sicherung nicht gesperrt.'}
 $bytes=Read-TGFCTTStream -Stream $Snapshot.Stream -MaxBytes 12MB
 $expected=[Text.Encoding]::UTF8.GetBytes([string]$Snapshot.Raw)
 if((Get-TGFCTTBytesHash $bytes) -cne (Get-TGFCTTBytesHash $expected)){throw 'Sicherung wurde zwischenzeitlich geändert und bleibt erhalten.'}
 Remove-TGFCTTOpenFile $Snapshot.Stream
}
function Invoke-TGFParityProfile {
 [CmdletBinding()]param([ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[string]$Key,[string]$Option,[switch]$Confirmed)
 $attempt=@{Touched=$false;Reverted=$false}
 try {
  if($Key -cnotin @('WPFWinUtilInstallPSProfile','WPFWinUtilUninstallPSProfile') -or $Option -cnotin @('CTT Offline (PowerShell 7)','CTT Lokal (PowerShell 7)')){throw 'Unbekannte Aktion oder Profiloption.'}
  $expectedHash=if($Option -ceq 'CTT Lokal (PowerShell 7)'){$script:CTTLocalSha}else{$script:CTTPatchedSha}
  $payload=$null
  if($Key -eq 'WPFWinUtilInstallPSProfile' -and $Action -ne 'Undo'){$payload=Get-TGFCTTPayload -Option $Option}
  $paths=Get-TGFCTTPaths
  Test-TGFCTTNoLink $paths.Profile;Test-TGFCTTNoLink $paths.Snapshot
  if($Action -eq 'Preview'){
   $available=Test-Path -LiteralPath $paths.Profile -PathType Leaf
   $backup=Test-Path -LiteralPath $paths.Snapshot -PathType Leaf
   $hash='Nicht vorhanden'
   if($available){
    $stream=Open-TGFCTTFile -Path $paths.Profile -Create $false
    try{$hash=Get-TGFCTTBytesHash (Read-TGFCTTStream $stream)}finally{$stream.Dispose()}
   }
   $install=$Key -ceq 'WPFWinUtilInstallPSProfile'
   $can=$false
   if(!$install){
    $can=$false
    if($backup){
     try {
      $snapshot=Get-TGFCTTSnapshot -Path $paths.Snapshot -Target $paths.Profile -ExpectedHash $expectedHash
      try{
       if($available -and ($hash -ceq $snapshot.Data.AppliedHash -or ($snapshot.Data.OriginalExists -and $hash -ceq $snapshot.Data.OriginalHash))){$can=$true;$state='Profil und Sicherung passen zusammen. TGF prüft vor der Rücknahme erneut.'}
       elseif(-not $available -and -not $snapshot.Data.OriginalExists){$can=$true;$state='Der ursprüngliche Zustand ist bereits vorhanden; die Sicherung kann freigegeben werden.'}
       else{$state='Das Profil wurde entfernt oder zwischenzeitlich geändert. Sicherung und aktueller Zustand bleiben erhalten.'}
      }
      finally{if($snapshot.Stream){$snapshot.Stream.Dispose()}}
     }catch{$state='Die Sicherung passt nicht zur gewählten CTT-Variante oder ist nicht lesbar.'}
    }else{$state='Keine eigene Sicherung vorhanden. Fremde Profile bleiben erhalten.'}
   }elseif($backup){$state='Eine Sicherung existiert bereits. Nimm die Installation zuerst zurück.'}
   elseif($hash -ceq $expectedHash){$state='Das gewählte Profil ist bereits installiert.'}
   else{
    try{Test-TGFCTTPowerShell7;$can=$true;$state='TGF sichert das vorhandene Profil vor dem Ersetzen bytegenau.'}
    catch{$state=$_.Exception.Message}
   }
   $message="$state PowerShell-7-Konsolenprofil: $($paths.Profile). SHA-256: $hash."
   if($install){
    $message+=" CTT-Stand $($script:CTTCommit.Substring(0,12)). Automatische Updates, benutzerdefinierte Erweiterungen und externe Prompt-Tools sind aus. Die manuellen Befehle Update-Profile, winutil und winutildev können ungeprüfte Dateien laden. winutil und winutildev können diese auch ausführen."
   }
   if($Option -ceq 'CTT Lokal (PowerShell 7)' -and $install){$message+=' Die lokale Variante ergänzt einen farbigen Prompt ohne Netzwerk oder Fremdprozess. Ein optionales JSON-Farbschema wird nur als begrenzte Daten gelesen. Set-TGFCTTLocalPrompt passt Farben pro Sitzung an; New-TGFCTTThemeFile legt ein neues Schema ohne Überschreiben an.'}
   return [pscustomobject]@{Success=$true;CanApply=[bool]$can;HasBackup=[bool]$backup;Changed=$false;Message=$message}
  }
  if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
  Assert-TGFWriteAccess
  Invoke-TGFSerialized {
   if($Action -eq 'Undo' -or $Key -eq 'WPFWinUtilUninstallPSProfile'){
    if(-not (Test-Path -LiteralPath $paths.Snapshot -PathType Leaf)){throw 'Keine TGF-CTT-Sicherung vorhanden. Fremde Profile bleiben erhalten.'}
    $snapshot=Get-TGFCTTSnapshot -Path $paths.Snapshot -Target $paths.Profile -ExpectedHash $expectedHash
    try {
    if(-not (Test-Path -LiteralPath $paths.Profile -PathType Leaf)){
     if($snapshot.Data.OriginalExists){throw 'Profil wurde entfernt. Sicherung bleibt erhalten.'}
     Remove-TGFCTTSnapshot -Snapshot $snapshot
     return [pscustomobject]@{Success=$true;Changed=$false;Message='Ausgangszustand bereits vorhanden. Eigene Sicherung freigegeben.'}
    }
    Test-TGFCTTNoLink $paths.Profile
    $stream=Open-TGFCTTFile -Path $paths.Profile -Create $false
    try{
     $current=Read-TGFCTTStream $stream
     $currentHash=Get-TGFCTTBytesHash $current
     if($snapshot.Data.OriginalExists -and $currentHash -ceq $snapshot.Data.OriginalHash){}
     elseif($currentHash -cne $snapshot.Data.AppliedHash){throw 'Profil wurde zwischenzeitlich geändert. Sicherung und aktuelles Profil bleiben erhalten.'}
     elseif($snapshot.Data.OriginalExists){
      $attempt.Touched=$true
      try{Write-TGFCTTStream -Stream $stream -Bytes $snapshot.Original}
      catch{
       $failure=$_.Exception.Message
       try{Write-TGFCTTStream -Stream $stream -Bytes $current;$attempt.Reverted=$true}
       catch{throw "$failure. Rückfall auf CTT-Inhalt fehlgeschlagen. Originalsicherung bleibt erhalten."}
       throw "$failure. CTT-Inhalt wiederhergestellt; Originalsicherung bleibt für erneute Rücknahme erhalten."
      }
     }
     else{$attempt.Touched=$true;Remove-TGFCTTOpenFile $stream}
    }finally{$stream.Dispose()}
    if($snapshot.Data.OriginalExists){
     $check=Open-TGFCTTFile -Path $paths.Profile -Create $false
     try{if((Get-TGFCTTBytesHash (Read-TGFCTTStream $check)) -cne $snapshot.Data.OriginalHash){throw 'Ursprüngliches Profil ist nicht mehr bestätigt.'}}finally{$check.Dispose()}
    }elseif(Test-Path -LiteralPath $paths.Profile){throw 'Profilpfad wurde erneut angelegt. Sicherung bleibt erhalten.'}
    Remove-TGFCTTSnapshot -Snapshot $snapshot
    return [pscustomobject]@{Success=$true;Changed=[bool]$attempt.Touched;Message='Ursprüngliches PowerShell-Profil wiederhergestellt und eigene Sicherung freigegeben.'}
    } finally {if($snapshot.Stream){$snapshot.Stream.Dispose()}}
   }
   Test-TGFCTTPowerShell7
   if(Test-Path -LiteralPath $paths.Snapshot){throw 'Eine TGF-CTT-Sicherung existiert bereits. Zuerst zurücknehmen.'}
   $folder=Split-Path -Parent $paths.Profile
   Test-TGFCTTNoLink $folder
   if(-not (Test-Path -LiteralPath $folder)){$null=New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop}
   Test-TGFCTTNoLink $paths.Profile
   $existed=Test-Path -LiteralPath $paths.Profile -PathType Leaf
   $stream=Open-TGFCTTFile -Path $paths.Profile -Create (-not $existed)
   if(-not $existed){$attempt.Touched=$true}
   $snapshotWritten=$false
   try{
    $original=Read-TGFCTTStream $stream
    if(-not $existed -and $original.Length){throw 'Neu angelegte Profildatei ist unerwartet gefüllt.'}
    if($existed -and (Get-TGFCTTBytesHash $original) -ceq $expectedHash){
     return [pscustomobject]@{Success=$true;Changed=$false;Message='Der geprüfte CTT-Stand ist bereits vorhanden. Ohne eigene Sicherung wird nichts geändert.'}
    }
    $snapshot=[ordered]@{Version=1;UserSid=(Get-TGFCTTUserSid);Target=$paths.Profile;OriginalExists=[bool]$existed;Original=[Convert]::ToBase64String($original);OriginalHash=(Get-TGFCTTBytesHash $original);AppliedHash=$expectedHash}
    Save-TGFCTTSnapshot -Path $paths.Snapshot -Snapshot $snapshot
    $snapshotWritten=$true;$attempt.Touched=$true
    Write-TGFCTTStream -Stream $stream -Bytes $payload
   }catch{
    $problem=$_.Exception.Message
    try{
     if($snapshotWritten){
      if($existed){Write-TGFCTTStream -Stream $stream -Bytes $original}else{Remove-TGFCTTOpenFile $stream}
      $attempt.Reverted=$true
     }elseif(-not $existed -and $stream.Length -eq 0){Remove-TGFCTTOpenFile $stream;$attempt.Reverted=$true}
    }catch{throw "$problem. Automatische Rücknahme unvollständig; Sicherung bleibt erhalten. $($_.Exception.Message)"}
    if($attempt.Reverted){throw "$problem. Vorherigen Zustand wiederhergestellt; eine vorhandene Sicherung bleibt bis zur Prüfung erhalten."}
    throw "$problem. Profil blieb unverändert; eine unvollständige Sicherung kann bestehen bleiben."
   }finally{$stream.Dispose()}
   $message='Gepinntes CTT-Profil mit TGF-Startschutz installiert und bytegenau bestätigt. Vorheriges Profil ist gesichert und wird nicht automatisch geladen. Für PSReadLine gilt die Signaturprüfung; externe Prompt-Tools und Aktualisierung sind manuell. Die manuellen Upstream-Befehle können ungeprüfte Dateien laden oder ausführen.'
   if($Option -ceq 'CTT Lokal (PowerShell 7)'){$message+=' Der integrierte lokale Farb-Prompt ist aktiv. Ein vom Benutzer erstelltes Farbschema bleibt auch nach der Rücknahme erhalten.'}
   return [pscustomobject]@{Success=$true;Changed=$true;Message=$message}
  }
 }catch{
  $message=$_.Exception.Message
  if($attempt.Touched -and -not $attempt.Reverted){$message+=' Der Profilzustand kann teilweise geändert sein. Die Sicherung bleibt erhalten.'}
  return [pscustomobject]@{Success=$false;Changed=[bool]($attempt.Touched -and -not $attempt.Reverted);Message=$message}
 }
}
