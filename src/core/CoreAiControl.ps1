#Requires -Version 5.1
# Only the Disabled flag of the exact Windows CoreAI system package is supported.
$script:TGFCoreAiReceipt=Join-Path $env:LOCALAPPDATA 'TGF5\coreai\disabled.json'
function Get-TGFCoreAiState {
 $os=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
 $build=0;if(![int]::TryParse([string]$os.CurrentBuildNumber,[ref]$build) -or $build -lt 22000){throw 'Windows 11 ist für diese CoreAI-Option erforderlich.'}
 $items=@(Get-AppxPackage -Name 'MicrosoftWindows.Client.CoreAI' -ErrorAction Stop|Where-Object {$_.Name -ceq 'MicrosoftWindows.Client.CoreAI' -and -not $_.IsResourcePackage -and -not $_.IsFramework})
 if($items.Count -ne 1){throw 'CoreAI ist für dieses Konto nicht eindeutig vorhanden.'}
 $a=$items[0]
 if($a.PublisherId -cne 'cw5n1h2txyewy' -or [string]$a.SignatureKind -cne 'System' -or [string]$a.PackageFullName -cnotmatch '^MicrosoftWindows\.Client\.CoreAI_[0-9]+(?:\.[0-9]+){3}_(x64|arm64|neutral)_[A-Za-z0-9.~-]*_cw5n1h2txyewy$'){throw 'CoreAI-Identität oder Windows-Systemsignatur nicht bestätigt.'}
 $pmType=[Windows.Management.Deployment.PackageManager,Windows.Management.Deployment,ContentType=WindowsRuntime]
 $manager=[Activator]::CreateInstance($pmType)
 $package=$manager.FindPackageForUser('',[string]$a.PackageFullName)
 if(!$package -or [string]$package.Id.FullName -cne [string]$a.PackageFullName){throw 'WinRT-Paketidentität ist nicht eindeutig.'}
 $status=$package.Status
 foreach($flag in 'DataOffline','DependencyIssue','DeploymentInProgress','IsPartiallyStaged','LicenseIssue','Modified','PackageOffline','Servicing','Tampered'){
  if($null -eq $status.$flag -or $status.$flag -isnot [bool] -or $status.$flag){throw "CoreAI-Fremdstatus $flag ist aktiv oder unbekannt. Keine Änderung."}
 }
 if($status.Disabled -isnot [bool]){throw 'CoreAI-Disabled-Status nicht lesbar.'}
 return [pscustomobject]@{FullName=[string]$a.PackageFullName;Disabled=[bool]$status.Disabled;Build=$build}
}
function Set-TGFCoreAiDisabled {
 param([string]$FullName,[bool]$Disabled)
 if($FullName -cnotmatch '^MicrosoftWindows\.Client\.CoreAI_[0-9]+(?:\.[0-9]+){3}_(x64|arm64|neutral)_[A-Za-z0-9.~-]*_cw5n1h2txyewy$'){throw 'Nicht unterstützte Paketkennung.'}
 $pmType=[Windows.Management.Deployment.PackageManager,Windows.Management.Deployment,ContentType=WindowsRuntime]
 $enumType=[Windows.Management.Deployment.PackageStatus,Windows.Management.Deployment,ContentType=WindowsRuntime]
 $manager=[Activator]::CreateInstance($pmType);$flag=[Enum]::ToObject($enumType,8)
 if($Disabled){$manager.SetPackageStatus($FullName,$flag)}else{$manager.ClearPackageStatus($FullName,$flag)}
}
function Get-TGFCoreAiSid { [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
function Get-TGFCoreAiReceipt {
 if(!(Test-Path -LiteralPath $script:TGFCoreAiReceipt -PathType Leaf)){return $null}
 $f=Get-Item -LiteralPath $script:TGFCoreAiReceipt -Force -ErrorAction Stop
 if($f.Length -gt 65536 -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger CoreAI-Beleg.'}
 $text=[IO.File]::ReadAllText($script:TGFCoreAiReceipt,[Text.Encoding]::UTF8);$r=$text|ConvertFrom-Json -ErrorAction Stop
 if($r.Original -isnot [bool] -or $r.Applied -isnot [bool] -or $r.Version -ne 1 -or $r.Sid -cne (Get-TGFCoreAiSid) -or $r.Original -ne $false -or $r.Applied -ne $true -or $r.FullName -cnotmatch '^MicrosoftWindows\.Client\.CoreAI_[0-9]+(?:\.[0-9]+){3}_(x64|arm64|neutral)_[A-Za-z0-9.~-]*_cw5n1h2txyewy$'){throw 'CoreAI-Beleg passt nicht zum Konto oder Paket.'}
 return [pscustomobject]@{Record=$r;Text=$text}
}
function Save-TGFCoreAiReceipt($State) {
 $dir=[IO.DirectoryInfo]::new([IO.Path]::GetFullPath((Split-Path -Parent $script:TGFCoreAiReceipt)));$probe=$dir
 while($probe){if($probe.Exists -and ($probe.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'CoreAI-Sicherungsordner ist verknüpft.'};$probe=$probe.Parent}
 if(!$dir.Exists){$null=New-Item -ItemType Directory -Force -Path $dir.FullName -ErrorAction Stop}
 $probe=$dir;while($probe){$probe.Refresh();if($probe.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'CoreAI-Sicherungsordner ist verknüpft.'};$probe=$probe.Parent}
 $record=[ordered]@{Version=1;Sid=(Get-TGFCoreAiSid);FullName=$State.FullName;Original=$false;Applied=$true}
 $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Compress))
 $file=[IO.File]::Open($script:TGFCoreAiReceipt,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
 try{$file.Write($bytes,0,$bytes.Length);$file.Flush($true)}finally{$file.Dispose()}
}
function Lock-TGFCoreAiReceipt([string]$Expected) {
 Initialize-TGFCoreAiReceiptApi
 $handle=[TGF.CoreAiReceipt]::Open($script:TGFCoreAiReceipt)
 try{$stream=[IO.FileStream]::new($handle,[IO.FileAccess]::ReadWrite)}catch{$handle.Dispose();throw}
 try{$reader=[IO.StreamReader]::new($stream,[Text.Encoding]::UTF8,$true,1024,$true);try{$text=$reader.ReadToEnd()}finally{$reader.Dispose()};if($text -cne $Expected){throw 'CoreAI-Beleg geändert; bleibt erhalten.'};return $stream}catch{$stream.Dispose();throw}
}
function Initialize-TGFCoreAiReceiptApi {
 if(-not ('TGF.CoreAiReceipt' -as [type])){
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
namespace TGF { public static class CoreAiReceipt {
 [StructLayout(LayoutKind.Sequential)] struct Disposition { [MarshalAs(UnmanagedType.U1)] public bool Delete; }
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern SafeFileHandle CreateFile(string path,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
 [DllImport("kernel32.dll", SetLastError=true)] static extern bool SetFileInformationByHandle(SafeFileHandle h,int cls,ref Disposition info,int size);
 public static SafeFileHandle Open(string path) { var h=CreateFile(path,0xC0010000,0,IntPtr.Zero,3,0x00200000,IntPtr.Zero);if(h.IsInvalid){int e=Marshal.GetLastWin32Error();h.Dispose();throw new System.ComponentModel.Win32Exception(e);}return h; }
 public static void Delete(SafeFileHandle h) { var d=new Disposition{Delete=true};if(!SetFileInformationByHandle(h,4,ref d,Marshal.SizeOf(typeof(Disposition))))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error()); }
} }
'@ -ErrorAction Stop
 }
}
function Remove-TGFCoreAiLockedReceipt($Stream) {
 Initialize-TGFCoreAiReceiptApi
 [TGF.CoreAiReceipt]::Delete($Stream.SafeFileHandle)
}
function Invoke-TGFCoreAiControl {
 param([ValidateSet('Preview','Apply','Undo')][string]$Action,[switch]$Confirmed)
 $r=[pscustomobject]@{Success=$false;Changed=$false;CanApply=$false;HasBackup=$false;Message=''}
 try{
  if($Action -ne 'Preview' -and !$Confirmed){throw 'Bestätigung erforderlich.'}
  $operation={
   $state=Get-TGFCoreAiState;$receipt=Get-TGFCoreAiReceipt;$r.HasBackup=[bool]$receipt
   if($receipt -and $receipt.Record.FullName -cne $state.FullName){throw 'CoreAI-Paketversion geändert; Sicherung bleibt erhalten.'}
   if($Action -eq 'Preview'){
    $r.Success=$true;$r.CanApply=(!$receipt -and !$state.Disabled)
    $r.Message="Windows-Build $($state.Build) · CoreAI $($state.FullName) · Disabled=$($state.Disabled). Windows kann diesen Statusvorgang für das geschützte Paket ablehnen. Der Status kann paketweit wirken und abhängige Windows-KI-Funktionen beeinträchtigen; welche Funktionen betroffen sind, ist nicht geprüft. Das Paket wird nicht entfernt. $(if($receipt){'Eigener Beleg vorhanden.'}elseif($state.Disabled){'Bereits deaktiviert; kein eigener Beleg.'}else{'Vor dem Deaktivieren wird der aktuelle Status gesichert.'})"
    return
   }
   Assert-TGFWriteAccess
   if($Action -eq 'Apply'){
    if($receipt -or $state.Disabled){throw 'Bereits deaktiviert oder eigener Beleg vorhanden; nichts geändert.'}
    Save-TGFCoreAiReceipt $state;$receipt=Get-TGFCoreAiReceipt
    $fresh=Get-TGFCoreAiState;if($fresh.FullName -cne $state.FullName -or $fresh.Disabled){throw 'Paket oder Status vor dem Schreiben geändert; Beleg bleibt erhalten.'}
    $r.Changed=$true
    try{Set-TGFCoreAiDisabled -FullName $state.FullName -Disabled $true}
    catch{
     $failure=$_.Exception.GetBaseException()
     $actual=Get-TGFCoreAiState
     if($actual.FullName -cne $state.FullName -or $actual.Disabled){throw}
     $r.HasBackup=$true
     $r|Add-Member -NotePropertyName OriginConfirmed -NotePropertyValue $true
     $r.Message='Windows hat den CoreAI-Status abgelehnt. Das Paket ist unverändert. Prüfe den Beleg mit „Zurücknehmen“. Unter „Windows-Abläufe“ kannst du mit „KI einschränken“ sechs Funktionen getrennt steuern.'+[Environment]::NewLine+('0x{0:X8} · ' -f $failure.HResult)+$failure.Message
     return
    }
    $after=Get-TGFCoreAiState;if($after.FullName -cne $state.FullName -or !$after.Disabled){throw 'Windows hat Deaktivierung nicht bestätigt; Beleg bleibt erhalten.'}
    $r.Success=$true;$r.HasBackup=$true;$r.Message='CoreAI-Disabled-Status wurde zurückgelesen. Auswirkungen auf einzelne Funktionen sind nicht geprüft.'
   }else{
    if(!$receipt){throw 'Kein eigener CoreAI-Beleg vorhanden.'}
    $lock=Lock-TGFCoreAiReceipt $receipt.Text
    try{
     if($state.Disabled){
      $fresh=Get-TGFCoreAiState;if($fresh.FullName -cne $state.FullName -or !$fresh.Disabled){throw 'Paket oder Status vor Rücknahme geändert; Beleg bleibt erhalten.'}
      $r.Changed=$true;Set-TGFCoreAiDisabled -FullName $state.FullName -Disabled $false
      $after=Get-TGFCoreAiState;if($after.FullName -cne $state.FullName -or $after.Disabled){throw 'Windows hat Rücknahme nicht bestätigt; Beleg bleibt erhalten.'}
     }
     Remove-TGFCoreAiLockedReceipt $lock
    }finally{$lock.Dispose()}
    $r.Success=$true;$r.HasBackup=$false;$r.Message='Ursprünglicher CoreAI-Disabled-Status wiederhergestellt und zurückgelesen.'
   }
  }
  if($Action -eq 'Preview'){& $operation}else{Invoke-TGFSerialized $operation}
 }catch{$r.Success=$false;$r.Message='CoreAI nicht bestätigt: '+$_.Exception.Message}
 return $r
}
