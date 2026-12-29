#Requires -Version 5.1
# WinUtil 26.12.13 folder views, implemented with same-parent rename and no .reg files.
$script:ParityFoldersRoot='HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell'
$script:ParityFoldersMarkerName='TGF5-FolderViews-State'
function Get-TGFParityFoldersUserSid { [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
function Initialize-TGFParityFoldersNative {
 if('TGF.ParityFoldersNative' -as [type]){return}
 Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace TGF {
 public static class ParityFoldersNative {
  [DllImport("advapi32.dll",CharSet=CharSet.Unicode,ExactSpelling=true,EntryPoint="RegRenameKey")] static extern int RenameKey(IntPtr key,string oldName,string newName);
  [DllImport("advapi32.dll",CharSet=CharSet.Unicode,ExactSpelling=true,EntryPoint="RegCreateKeyExW")] static extern int CreateKey(IntPtr key,string sub,int reserved,string cls,int options,int rights,IntPtr security,out IntPtr result,out int disposition);
  [DllImport("advapi32.dll")] static extern int RegCloseKey(IntPtr h);
  public static void Rename(IntPtr h,string oldName,string newName){int n=RenameKey(h,oldName,newName);if(n!=0)throw new System.ComponentModel.Win32Exception(n);}
  public static void CreateNew(IntPtr h,string name){
   IntPtr p;int disposition;int n=CreateKey(h,name,0,null,0,0x2001F,IntPtr.Zero,out p,out disposition);
   if(n!=0)throw new System.ComponentModel.Win32Exception(n);
   try{if(disposition!=1)throw new InvalidOperationException("Registry-Ziel existiert bereits.");}finally{RegCloseKey(p);}
  }
 }
}
'@ -ErrorAction Stop
}
function Test-TGFParityFoldersChildName {
 param([string]$Name)
 return $Name -cmatch '^(Bags|BagMRU|TGF5-FolderViews-(Original|Current)-(Bags|BagMRU)-[a-f0-9]{32})$'
}
function Get-TGFParityFoldersParent {
 $root='Software\Classes\Local Settings\Software\Microsoft\Windows\Shell'
 $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($root,$true)
 if(-not $key){throw 'Explorer-Shell-Schlüssel fehlt oder ist nicht beschreibbar.'}
 return $key
}
function Test-TGFParityFoldersChild {
 param([string]$Name)
 if(-not (Test-TGFParityFoldersChildName $Name)){throw 'Ungültiger Registry-Zweig.'}
 $parent=Get-TGFParityFoldersParent
 try {
  $child=$parent.OpenSubKey($Name,$false)
  if($child){$child.Dispose();return $true}
  return $false
 }finally{$parent.Dispose()}
}
function Rename-TGFParityFoldersChild {
 param([string]$From,[string]$To)
 if(-not (Test-TGFParityFoldersChildName $From) -or -not (Test-TGFParityFoldersChildName $To) -or $From -eq $To){throw 'Ungültiger Zweigaustausch.'}
 if(-not (Test-TGFParityFoldersChild $From) -or (Test-TGFParityFoldersChild $To)){throw "Zweigkonflikt $From → $To. Nichts überschrieben."}
 Initialize-TGFParityFoldersNative
 $parent=Get-TGFParityFoldersParent
 try {[TGF.ParityFoldersNative]::Rename($parent.Handle.DangerousGetHandle(),$From,$To)}finally{$parent.Dispose()}
 if((Test-TGFParityFoldersChild $From) -or -not (Test-TGFParityFoldersChild $To)){throw 'Umbenennung konnte nicht bestätigt werden.'}
}
function New-TGFParityFoldersGeneric {
 if(Test-TGFParityFoldersChild 'Bags'){throw 'Ein anderer Prozess hat bereits einen Bags-Zweig angelegt.'}
 Initialize-TGFParityFoldersNative
 $parent=Get-TGFParityFoldersParent
 try{[TGF.ParityFoldersNative]::CreateNew($parent.Handle.DangerousGetHandle(),'Bags')}finally{$parent.Dispose()}
 # A newly created chain is checked at every level; no existing folder view is overwritten.
 $root=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags',$true)
 if(-not $root){throw 'Der neue Bags-Zweig konnte nicht geöffnet werden.'}
 try {
  [TGF.ParityFoldersNative]::CreateNew($root.Handle.DangerousGetHandle(),'AllFolders')
  $all=$root.OpenSubKey('AllFolders',$true)
  try {
   if(-not $all){throw 'AllFolders konnte nicht geöffnet werden.'}
   [TGF.ParityFoldersNative]::CreateNew($all.Handle.DangerousGetHandle(),'Shell')
  }finally{if($all){$all.Dispose()}}
 }finally{$root.Dispose()}
 $target=@{Path=($script:ParityFoldersRoot+'\Bags\AllFolders\Shell');Name='FolderType';Kind='String';Value='NotSpecified';Exists=$true}
 $old=Read-TGFRegistryValue $target
 if($old.Exists){throw 'Die generische Ordnereinstellung wurde zwischenzeitlich angelegt.'}
 $null=Write-TGFRegistryValue -Target $target -Expected $old
 if(-not (Test-TGFRegistryEqual (Read-TGFRegistryValue $target) $target)){throw 'Generische Ansicht konnte nicht zurückgelesen werden.'}
}
function Get-TGFParityFoldersMarkerTarget {
 @{Path=$script:ParityFoldersRoot;Name=$script:ParityFoldersMarkerName}
}
function Get-TGFParityFoldersMarker {
 $state=Read-TGFRegistryValue (Get-TGFParityFoldersMarkerTarget)
 if(-not $state.Exists){return @{Exists=$false;State=$state;Data=$null}}
 if($state.Kind -ne 'String' -or $state.Value -isnot [string] -or $state.Value.Length -gt 4096){throw 'Ungültige Zustandsmarke. Nichts überschrieben.'}
 $d=$state.Value|ConvertFrom-Json -ErrorAction Stop
 if($d.Version -ne 1 -or $d.Token -cnotmatch '^[a-f0-9]{32}$' -or $d.UserSid -ne (Get-TGFParityFoldersUserSid) -or
    $d.HadBags -isnot [bool] -or $d.HadBagMRU -isnot [bool] -or
    $d.BagsState -cnotin @('Pending','Moved','Restoring','Restored') -or
    $d.BagMRUState -cnotin @('Pending','Moved','Restoring','Restored') -or
    $d.Phase -cnotin @('Applying','Active','Undoing')){throw 'Ungültiger oder fremder Zustand. Nichts überschrieben.'}
 return @{Exists=$true;State=$state;Data=$d}
}
function Set-TGFParityFoldersMarker {
 param($Before,$Data,[switch]$Remove)
 $target=Get-TGFParityFoldersMarkerTarget
 $target.Exists=-not $Remove
 if(-not $Remove){$target.Kind='String';$target.Value=$Data|ConvertTo-Json -Compress}
 $null=Write-TGFRegistryValue -Target $target -Expected $Before.State
 $current=Get-TGFParityFoldersMarker
 if($Remove -and $current.Exists){throw 'Zustandsmarke konnte nicht entfernt werden.'}
 if(-not $Remove -and (-not $current.Exists -or $current.State.Value -cne $target.Value)){throw 'Zustandsmarke konnte nicht bestätigt werden.'}
 return $current
}
function Get-TGFParityFoldersNames {
 param($Data,[ValidateSet('Bags','BagMRU')][string]$Name)
 if($Data.Token -cnotmatch '^[a-f0-9]{32}$'){throw 'Ungültiger Sicherungscode.'}
 return @{Live=$Name;Original="TGF5-FolderViews-Original-$Name-$($Data.Token)";Current="TGF5-FolderViews-Current-$Name-$($Data.Token)"}
}
function Set-TGFParityFoldersField {
 param($Marker,[ValidateSet('BagsState','BagMRUState','Phase')][string]$Field,[string]$Value)
 $Marker.Data.$Field=$Value
 return Set-TGFParityFoldersMarker -Before $Marker -Data $Marker.Data
}
function Undo-TGFParityFoldersTree {
 param($Marker,[ValidateSet('Bags','BagMRU')][string]$Name)
 $n=Get-TGFParityFoldersNames -Data $Marker.Data -Name $Name
 $field=$Name+'State';$hadName='Had'+$Name
 $state=[string]$Marker.Data.$field
 $had=[bool]$Marker.Data.$hadName
 if($state -eq 'Restored'){return $Marker}
 if($state -eq 'Pending'){
  if($had -and (Test-TGFParityFoldersChild $n.Original)){$Marker=Set-TGFParityFoldersField $Marker $field 'Moved';$state='Moved'}
  elseif($had -and (Test-TGFParityFoldersChild $n.Live)) {return Set-TGFParityFoldersField $Marker $field 'Restored'}
  elseif($had){throw "$Name : ursprünglicher Zweig nicht eindeutig auffindbar. Sicherung bleibt erhalten."}
  else {$Marker=Set-TGFParityFoldersField $Marker $field 'Moved';$state='Moved'}
 }
 if($state -eq 'Moved'){$Marker=Set-TGFParityFoldersField $Marker $field 'Restoring';$state='Restoring'}
 if($state -eq 'Restoring'){
  $saved=Test-TGFParityFoldersChild $n.Original
  $live=Test-TGFParityFoldersChild $n.Live
  $current=Test-TGFParityFoldersChild $n.Current
  if($had -and -not $saved){throw "$Name : Wiederherstellung ist mehrdeutig. Die vorhandenen Zweige bleiben erhalten."}
  if($live -and -not $current){
   Rename-TGFParityFoldersChild -From $n.Live -To $n.Current
   $live=$false;$current=$true
  }elseif($live -and $current){throw "$Name : neues Ziel existiert bereits. Nichts überschrieben."}
  if($had){
   if($live -or -not $saved){throw "$Name : Sicherungszustand hat sich geändert."}
   Rename-TGFParityFoldersChild -From $n.Original -To $n.Live
  }
  $Marker=Set-TGFParityFoldersField $Marker $field 'Restored'
 }
 return $Marker
}
function Invoke-TGFParityFolders {
 [CmdletBinding()]param([ValidateSet('Preview','Apply','Undo')][string]$Action='Preview',[switch]$Confirmed)
 $attempt=@{Touched=$false}
 try {
  if($Action -eq 'Preview'){
   $m=Get-TGFParityFoldersMarker
   $bags=Test-TGFParityFoldersChild 'Bags';$mru=Test-TGFParityFoldersChild 'BagMRU'
   return [pscustomobject]@{Success=$true;Changed=$false;Message="Bags vorhanden: $bags · BagMRU vorhanden: $mru · TGF-Sicherung: $($m.Exists). Originale werden umbenannt. Beim Undo bleiben neu entstandene Ansichten in separaten Zweigen erhalten."}
  }
  if(-not $Confirmed){throw 'Bestätigung erforderlich.'}
  Assert-TGFWriteAccess
  Invoke-TGFSerialized {
   $marker=Get-TGFParityFoldersMarker
   if($Action -eq 'Apply'){
    if($marker.Exists){throw 'Eine TGF-Sicherung besteht bereits. Zuerst zurücknehmen.'}
    $d=[pscustomobject]@{Version=1;Token=[guid]::NewGuid().ToString('N');UserSid=(Get-TGFParityFoldersUserSid);HadBags=[bool](Test-TGFParityFoldersChild 'Bags');HadBagMRU=[bool](Test-TGFParityFoldersChild 'BagMRU');BagsState='Pending';BagMRUState='Pending';Phase='Applying'}
    foreach($name in 'Bags','BagMRU'){
     $names=Get-TGFParityFoldersNames $d $name
     if((Test-TGFParityFoldersChild $names.Original) -or (Test-TGFParityFoldersChild $names.Current)){throw 'Sicherungsziel existiert bereits.'}
    }
    $attempt.Touched=$true
    $marker=Set-TGFParityFoldersMarker -Before $marker -Data $d
    foreach($name in 'Bags','BagMRU'){
     $names=Get-TGFParityFoldersNames $marker.Data $name;$had='Had'+$name
     if($marker.Data.$had){Rename-TGFParityFoldersChild -From $name -To $names.Original}
     elseif(Test-TGFParityFoldersChild $name){throw "$name wurde zwischenzeitlich angelegt. Sicherung bleibt für die Rücknahme erhalten."}
     $marker=Set-TGFParityFoldersField $marker ($name+'State') 'Moved'
    }
    New-TGFParityFoldersGeneric
    $marker=Set-TGFParityFoldersField $marker 'Phase' 'Active'
    return [pscustomobject]@{Success=$true;Changed=$true;Message='Generische Ansicht gesetzt und zurückgelesen. Originale bleiben als TGF-Zweige gesichert. Ab- und Anmeldung oder Explorer-Neustart kann erforderlich sein.'}
   }
   if(-not $marker.Exists){throw 'Keine TGF-Sicherung vorhanden.'}
   $attempt.Touched=$true
   if($marker.Data.Phase -ne 'Undoing'){$marker=Set-TGFParityFoldersField $marker 'Phase' 'Undoing'}
   foreach($name in 'Bags','BagMRU'){$marker=Undo-TGFParityFoldersTree -Marker $marker -Name $name}
   $token=$marker.Data.Token
   $retained=@()
   foreach($name in 'Bags','BagMRU'){
    $names=Get-TGFParityFoldersNames $marker.Data $name
    if(Test-TGFParityFoldersChild $names.Original){throw 'Ursprünglicher Sicherungszweig besteht noch. Zustandsmarke bleibt erhalten.'}
    $hadName='Had'+$name
    if($marker.Data.$hadName -and -not (Test-TGFParityFoldersChild $names.Live)){throw "$name : wiederhergestellter Zweig fehlt. Zustandsmarke bleibt erhalten."}
    if(Test-TGFParityFoldersChild $names.Current){$retained+=$names.Current}
   }
   $null=Set-TGFParityFoldersMarker -Before $marker -Remove
   $where=if($retained.Count){'Neuere Ansichten sind als '+($retained -join ', ')+' unter '+$script:ParityFoldersRoot+' erhalten.'}else{'Keine neueren Ansichten gefunden.'}
   return [pscustomobject]@{Success=$true;Changed=$true;Message="Originalzustand wiederhergestellt. $where Ab- und Anmeldung oder Explorer-Neustart kann erforderlich sein."}
  }
 }catch{
  $suffix=if($attempt.Touched){' Eine TGF-Zustandsmarke bzw. vorhandene Zweige bleiben erhalten. Undo kann erneut geprüft werden.'}else{''}
  return [pscustomobject]@{Success=$false;Changed=[bool]$attempt.Touched;Message=($_.Exception.Message+$suffix)}
 }
}