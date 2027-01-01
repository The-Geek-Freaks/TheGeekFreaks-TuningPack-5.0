using System;
using System.Diagnostics;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Principal;
using Microsoft.Win32.SafeHandles;
namespace TGF {
 public sealed class ProcessBoostHandle : IDisposable {
  const uint QUERY=0x1000, SET=0x0200, SYNCHRONIZE=0x00100000, TOKEN_QUERY=8;
  [DllImport("kernel32.dll", SetLastError=true)] static extern SafeProcessHandle OpenProcess(uint a,bool i,int p);
  [DllImport("advapi32.dll", SetLastError=true)] static extern bool OpenProcessToken(SafeHandle p,uint a,out SafeAccessTokenHandle t);
  [DllImport("advapi32.dll", SetLastError=true)] static extern bool GetTokenInformation(SafeHandle t,int c,out int d,int n,out int r);
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool IsProcessCritical(SafeHandle p,out bool c);
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool GetProcessPriorityBoost(SafeHandle p,out bool d);
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool SetProcessPriorityBoost(SafeHandle p,bool d);
  [DllImport("kernel32.dll", SetLastError=true)] static extern uint GetPriorityClass(SafeHandle h);
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool GetProcessTimes(SafeHandle h,out long c,out long e,out long k,out long u);
  [DllImport("kernel32.dll", SetLastError=true)] static extern uint WaitForSingleObject(SafeHandle h,uint t);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint p);
  SafeProcessHandle handle; public int Id {get;private set;} public long Started {get;private set;}
  static bool Elevated(SafeHandle token){int x,n;if(!GetTokenInformation(token,20,out x,4,out n))throw new Win32Exception(Marshal.GetLastWin32Error());return x!=0;}
  static bool AllowedName(string n){switch(n.ToLowerInvariant()){case "notepad":case "mspaint":case "wordpad":case "winword":case "excel":case "powerpnt":case "firefox":case "chrome":case "msedge":case "code":return true;default:return false;}}
  public static ProcessBoostHandle Open(int id){
   if(id<=0 || id==Process.GetCurrentProcess().Id)throw new InvalidOperationException("Target is not an allowed application.");
   using(var me=WindowsIdentity.GetCurrent()){
    using(var current=Process.GetCurrentProcess()){
     SafeAccessTokenHandle self; if(!OpenProcessToken(current.SafeHandle,TOKEN_QUERY,out self))throw new Win32Exception(Marshal.GetLastWin32Error());
     using(self){if(Elevated(self))throw new InvalidOperationException("Run this tool without administrator elevation.");}
     using(var p=Process.GetProcessById(id)){
      if(!AllowedName(p.ProcessName) || p.SessionId!=current.SessionId || p.MainWindowHandle==IntPtr.Zero || !IsWindowVisible(p.MainWindowHandle))throw new InvalidOperationException("Target is not an eligible visible application.");
      uint windowPid;GetWindowThreadProcessId(p.MainWindowHandle,out windowPid);if(windowPid!=(uint)id)throw new InvalidOperationException("Window identity changed.");
      var h=OpenProcess(QUERY|SET|SYNCHRONIZE,false,id);if(h.IsInvalid){int err=Marshal.GetLastWin32Error();h.Dispose();throw new Win32Exception(err);}
      try{
       if(WaitForSingleObject(h,0)!=258)throw new InvalidOperationException("Process exited.");
       bool critical;if(!IsProcessCritical(h,out critical)||critical)throw new InvalidOperationException("Critical process or unsupported check.");
       SafeAccessTokenHandle token;if(!OpenProcessToken(h,TOKEN_QUERY,out token))throw new Win32Exception(Marshal.GetLastWin32Error());
       using(token){if(Elevated(token))throw new InvalidOperationException("Elevated applications are excluded.");using(var identity=new WindowsIdentity(token.DangerousGetHandle()))if(!identity.User.Equals(me.User))throw new InvalidOperationException("Different account.");}
       if(p.PriorityClass!=ProcessPriorityClass.Normal)throw new InvalidOperationException("Only normal-priority applications are supported.");
       long start=p.StartTime.ToUniversalTime().Ticks; long created,ended,kernel,user;if(!GetProcessTimes(h,out created,out ended,out kernel,out user) || DateTime.FromFileTimeUtc(created).Ticks!=start)throw new InvalidOperationException("Process identity changed.");
       return new ProcessBoostHandle{handle=h,Id=id,Started=start};
      }catch{h.Dispose();throw;}
     }
    }
   }
  }
  public void ValidateApply(){
   if(WaitForSingleObject(handle,0)!=258)throw new InvalidOperationException("Process exited.");
   if(GetPriorityClass(handle)!=0x20)throw new InvalidOperationException("Only normal-priority applications are supported.");
   using(var p=Process.GetProcessById(Id)){
    if(p.StartTime.ToUniversalTime().Ticks!=Started || !AllowedName(p.ProcessName) || p.MainWindowHandle==IntPtr.Zero || !IsWindowVisible(p.MainWindowHandle))throw new InvalidOperationException("The selected application is no longer eligible.");
    uint owner;GetWindowThreadProcessId(p.MainWindowHandle,out owner);if(owner!=(uint)Id)throw new InvalidOperationException("Window identity changed.");
   }
   SafeAccessTokenHandle token;if(!OpenProcessToken(handle,TOKEN_QUERY,out token))throw new Win32Exception(Marshal.GetLastWin32Error());
   using(token){if(Elevated(token))throw new InvalidOperationException("Elevated applications are excluded.");using(var identity=new WindowsIdentity(token.DangerousGetHandle()))using(var me=WindowsIdentity.GetCurrent())if(!identity.User.Equals(me.User))throw new InvalidOperationException("Different account.");}
  }
  public bool Exited { get {return WaitForSingleObject(handle,0)==0;} }
  public bool Read(){if(WaitForSingleObject(handle,0)!=258)throw new InvalidOperationException("Process exited.");bool disabled;if(!GetProcessPriorityBoost(handle,out disabled))throw new Win32Exception(Marshal.GetLastWin32Error());return !disabled;}
  public void Write(bool enabled){if(WaitForSingleObject(handle,0)!=258)throw new InvalidOperationException("Process exited.");if(!SetProcessPriorityBoost(handle,!enabled))throw new Win32Exception(Marshal.GetLastWin32Error());}
  public void Dispose(){if(handle!=null){handle.Dispose();handle=null;}}
 }
}
