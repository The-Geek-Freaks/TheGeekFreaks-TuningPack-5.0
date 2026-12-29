#Requires -Version 5.1
function Get-TGFInputDevices {
    [CmdletBinding()] param()
    if (-not ('TGF.InputLab.DeviceTree' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;
namespace TGF.InputLab {
 public static class DeviceTree {
  [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)] static extern int CM_Locate_DevNodeW(out uint node,string id,uint flags);
  [DllImport("cfgmgr32.dll")] static extern int CM_Get_Parent(out uint parent,uint node,uint flags);
  [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)] static extern int CM_Get_Device_IDW(uint node,StringBuilder id,int length,uint flags);
  [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)] static extern int CM_Get_DevNode_Registry_PropertyW(uint node,uint property,out uint type,[Out] byte[] buffer,ref uint length,uint flags);
  [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)] static extern int CM_Get_Device_Interface_List_SizeW(out uint length,ref Guid guid,string id,uint flags);
  [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)] static extern int CM_Get_Device_Interface_ListW(ref Guid guid,string id,[Out] char[] buffer,uint length,uint flags);
  [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern SafeFileHandle CreateFileW(string path,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool DeviceIoControl(SafeFileHandle h,uint control,byte[] input,uint inSize,[Out] byte[] output,uint outSize,out uint returned,IntPtr overlapped);
  public static string Parent(string id) { uint n,p; if(CM_Locate_DevNodeW(out n,id,1)!=0 || CM_Get_Parent(out p,n,0)!=0) return null; var s=new StringBuilder(4096); return CM_Get_Device_IDW(p,s,s.Capacity,0)==0?s.ToString():null; }
  static byte[] Property(uint node,uint property) { uint type,len=4096; byte[] b=new byte[len]; return CM_Get_DevNode_Registry_PropertyW(node,property,out type,b,ref len,0)==0 && len<=b.Length ? b : null; }
  static byte[] Ioctl(SafeFileHandle h,uint code,uint port,int length) { byte[] input=new byte[length],output=new byte[length]; Array.Copy(BitConverter.GetBytes(port),input,4); if(code==0x22045c) { Array.Copy(BitConverter.GetBytes(16),0,input,4,4); Array.Copy(BitConverter.GetBytes(7),0,input,8,4); } uint got; uint minimum=code==0x220420?8u:code==0x220448?35u:16u; return DeviceIoControl(h,code,input,(uint)input.Length,output,(uint)output.Length,out got,IntPtr.Zero) && got>=minimum ? output : null; }
  public static string Speed(string id) {
   uint node,parent; if(CM_Locate_DevNodeW(out node,id,0)!=0 || CM_Get_Parent(out parent,node,0)!=0) return null;
   var address=Property(node,0x1d); var driver=Property(node,0x0a); if(address==null||driver==null) return null; uint port=BitConverter.ToUInt32(address,0); if(port==0||port>255) return null;
   string driverName=Encoding.Unicode.GetString(driver).TrimEnd('\0'); if(String.IsNullOrWhiteSpace(driverName)) return null;
   var parentId=new StringBuilder(4096); if(CM_Get_Device_IDW(parent,parentId,parentId.Capacity,0)!=0) return null;
   Guid hub=new Guid("f18a0e88-c30c-11d0-8815-00a0c906bed8"); uint count;
   if(CM_Get_Device_Interface_List_SizeW(out count,ref hub,parentId.ToString(),0)!=0 || count<2 || count>32768) return null;
   char[] paths=new char[count]; if(CM_Get_Device_Interface_ListW(ref hub,parentId.ToString(),paths,count,0)!=0) return null;
   foreach(string path in new string(paths).Split(new[]{'\0'},StringSplitOptions.RemoveEmptyEntries)) using(var handle=CreateFileW(path,0,3,IntPtr.Zero,3,0,IntPtr.Zero)) {
    if(handle.IsInvalid) continue; var key=Ioctl(handle,0x220420,port,4096); if(key==null) continue;
    string actual=Encoding.Unicode.GetString(key,8,key.Length-8).TrimEnd('\0'); if(!String.Equals(actual,driverName,StringComparison.OrdinalIgnoreCase)) continue;
    var info=Ioctl(handle,0x220448,port,4096); if(info==null || BitConverter.ToUInt32(info,31)!=1) continue;
    var v2=Ioctl(handle,0x22045c,port,16); if(v2!=null) { uint flags=BitConverter.ToUInt32(v2,12); if((flags&4)!=0) return "SuperSpeedPlus oder höher (aktuell)"; if((flags&1)!=0) return "SuperSpeed (aktuell)"; }
    switch(info[23]) {case 0:return "Low Speed (aktuell)"; case 1:return "Full Speed (aktuell)"; case 2:return "High Speed (aktuell)"; case 3:return "SuperSpeed (aktuell)"; default:return null;}
   } return null;
  }
 }
}
'@
    }
    $all = @(Get-PnpDevice -ErrorAction Stop)
    $byId=@{}; foreach($device in $all) { $byId[$device.InstanceId]=$device }
    $included=@{}; foreach($device in $all) {
        if ($device.InstanceId -notmatch '^(USB|USBSTOR|HID)\\' -and $device.Class -notin @('USB','Camera','AudioEndpoint','Image','MEDIA')) { continue }
        $id=$device.InstanceId
        while($id -and $byId.ContainsKey($id) -and -not $included.ContainsKey($id)) { $included[$id]=$true; $id=[TGF.InputLab.DeviceTree]::Parent($id) }
    }
    $rows = foreach ($device in $all) {
        if (-not $included.ContainsKey($device.InstanceId)) { continue }
        $parent = [TGF.InputLab.DeviceTree]::Parent($device.InstanceId)
        $speed=if($device.Status -eq 'OK' -and $device.InstanceId -like 'USB\*') {[TGF.InputLab.DeviceTree]::Speed($device.InstanceId)} else {$null}
        [pscustomobject]@{ Id=$device.InstanceId; Name=if ($device.FriendlyName) {$device.FriendlyName} else {$device.InstanceId}; Class=$device.Class; Status=$device.Status; Parent=$parent; Speed=if($speed){$speed}else{'Nicht ermittelt'}; Present=($device.Status -eq 'OK') }
    }
    return @($rows)
}
function Get-TGFInputIntervals {
    param([double[]]$Milliseconds)
    $samples=@($Milliseconds | Where-Object { $_ -gt 0 } | Sort-Object)
    if (-not $samples.Count) { return [pscustomobject]@{Count=0; Hertz=$null; Median=$null; P95=$null} }
    $sum=($samples | Measure-Object -Sum).Sum
    [pscustomobject]@{Count=$samples.Count; Hertz=[math]::Round(1000*$samples.Count/$sum,1); Median=[math]::Round($samples[[int][math]::Floor(($samples.Count-1)*0.5)],3); P95=[math]::Round($samples[[int][math]::Floor(($samples.Count-1)*0.95)],3)}
}
function Get-TGFInputDeviceEvents {
    [CmdletBinding()] param([int]$Days=14)
    try {
        $events=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Kernel-PnP/Configuration'; Id=410,420; StartTime=(Get-Date).AddDays(-$Days)} -MaxEvents 500 -ErrorAction Stop)
        foreach($event in $events) {
            [xml]$xml=$event.ToXml(); $id=($xml.Event.EventData.Data | Where-Object Name -eq 'DeviceInstanceId').'#text'
            if($id -match '^(USB|USBSTOR|HID)\\') { [pscustomobject]@{Time=$event.TimeCreated; Id=$id; Action=if($event.Id -eq 410){'Gestartet'}else{'Geräteknoten entfernt'}; EventId=$event.Id} }
        }
    } catch [System.Exception] {
        if($_.FullyQualifiedErrorId -notmatch 'NoMatchingEventsFound') { throw }
    }
}
function Get-TGFInputSharedControllers {
    param([object[]]$Devices)
    $lookup=@{}; foreach($d in $Devices) { $lookup[$d.Id]=$d }
    $groups=@{}
    foreach($d in $Devices) {
        if($d.Status -ne 'OK' -or ($d.Class -notin @('Camera','Image','MEDIA','AudioEndpoint') -and $d.Name -notmatch '(?i)capture|webcam|microphone|mikrofon')) { continue }
        $id=$d.Parent; $visited=@{}
        while($id -and $lookup.ContainsKey($id) -and -not $visited.ContainsKey($id)) {
            $visited[$id]=$true; $parent=$lookup[$id]
            if($parent.Name -match '(?i)(host.?controller|hostcontroller)') { if(-not $groups.ContainsKey($id)) {$groups[$id]=@{Controller=$parent.Name;Devices=[collections.generic.list[string]]::new()}}; $groups[$id].Devices.Add($d.Name); break }
            $id=$parent.Parent
        }
    }
    foreach($group in $groups.Values) { if($group.Devices.Count -gt 1) { [pscustomobject]@{Controller=$group.Controller; Devices=@($group.Devices)} } }
}
function Get-TGFInputCurvePoints {
    param([int]$Scale)
    $plan=@(Get-TGFMousePlan $Scale)
    $x=@($plan | Where-Object Name -eq 'SmoothMouseXCurve')[0].Value
    $y=@($plan | Where-Object Name -eq 'SmoothMouseYCurve')[0].Value
    foreach ($i in 0..4) { [pscustomobject]@{X=[BitConverter]::ToInt64([byte[]]$x,$i*8); Y=[BitConverter]::ToInt64([byte[]]$y,$i*8)} }
}
