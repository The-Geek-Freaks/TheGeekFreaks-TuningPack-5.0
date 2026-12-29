using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Principal;
using Microsoft.Win32.SafeHandles;
namespace TGF {
 public sealed class ParityAclHandle : IDisposable {
  [StructLayout(LayoutKind.Sequential)] struct Info {
   public uint Attributes,CreationLow,CreationHigh,AccessLow,AccessHigh,WriteLow,WriteHigh,Volume,SizeHigh,SizeLow,Links,IndexHigh,IndexLow;
  }
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern SafeFileHandle CreateFile(string p,uint access,uint share,IntPtr security,uint disposition,uint flags,IntPtr template);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool GetFileInformationByHandle(SafeFileHandle h,out Info info);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool CreateDirectory(string p,IntPtr security);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool SetFileInformationByHandle(SafeFileHandle h,int kind,ref byte data,uint size);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool SetFileInformationByHandle(SafeFileHandle h,int kind,IntPtr data,uint size);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool GetFileSizeEx(SafeFileHandle h,out long size);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool SetFilePointerEx(SafeFileHandle h,long distance,out long position,uint method);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool ReadFile(SafeFileHandle h,byte[] buffer,uint length,out uint read,IntPtr overlapped);
  [DllImport("advapi32.dll")] static extern uint GetSecurityInfo(SafeFileHandle h,uint objectType,uint requested,out IntPtr owner,out IntPtr group,out IntPtr dacl,out IntPtr sacl,out IntPtr descriptor);
  [DllImport("advapi32.dll")] static extern uint SetSecurityInfo(SafeFileHandle h,uint objectType,uint requested,IntPtr owner,IntPtr group,IntPtr dacl,IntPtr sacl);
  [DllImport("advapi32.dll")] static extern uint GetSecurityDescriptorLength(IntPtr descriptor);
  [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr p);
  readonly List<SafeFileHandle> parents=new List<SafeFileHandle>();
  readonly SafeFileHandle target;
  readonly Info identity;
  readonly string fullPath;
  public string Identity {get{return identity.Volume.ToString("X8")+identity.IndexHigh.ToString("X8")+identity.IndexLow.ToString("X8")+identity.CreationHigh.ToString("X8")+identity.CreationLow.ToString("X8");}}
  public bool IsDirectory {get{return (identity.Attributes&16)!=0;}}
  static SafeFileHandle Open(string path,uint access){var h=CreateFile(path,access,1,IntPtr.Zero,3,0x02200000,IntPtr.Zero);if(h.IsInvalid){int e=Marshal.GetLastWin32Error();h.Dispose();throw new Win32Exception(e);}return h;}
  static Info Inspect(SafeFileHandle handle){Info i;if(!GetFileInformationByHandle(handle,out i))throw new Win32Exception(Marshal.GetLastWin32Error());if((i.Attributes&0x400)!=0)throw new IOException("Verknüpfter Pfad.");return i;}
  public ParityAclHandle(string path):this(path,false){}
  public ParityAclHandle(string path,bool allowDelete):this(path,allowDelete,false){}
  // Authenticode opens a second read handle without FILE_SHARE_DELETE.
  // Hold the path read-only until both signature and hash have been checked.
  public static ParityAclHandle ForSignature(string path){return new ParityAclHandle(path,false,true,true);}
  private ParityAclHandle(string path,bool allowDelete,bool inspectOnly,bool readData=false){
   string full=Path.GetFullPath(path);if(!String.Equals(full,path,StringComparison.OrdinalIgnoreCase)||full.StartsWith(@"\\")||full.Length<4||full[1]!=':')throw new IOException("Lokaler absoluter Pfad erforderlich.");
   fullPath=full;
   try {
    var dirs=new Stack<string>();string p=Path.GetDirectoryName(full);while(!String.IsNullOrEmpty(p)){dirs.Push(p);string next=Path.GetDirectoryName(p.TrimEnd('\\'));if(String.Equals(next,p,StringComparison.OrdinalIgnoreCase))break;p=next;}
    while(dirs.Count>0){var h=Open(dirs.Pop(),0x80);parents.Add(h);var i=Inspect(h);if((i.Attributes&16)==0)throw new IOException("Elternpfad ist kein Ordner.");}
    target=Open(full,inspectOnly ? (readData ? 0x81u : 0x80u) : 0x00060080u|(allowDelete?0x00010001u:0));identity=Inspect(target);if(!IsDirectory&&identity.Links!=1)throw new IOException("Datei mit mehreren Hardlinks.");
   }catch{Dispose();throw;}
  }
  public static void CreateEmpty(string path){string full=Path.GetFullPath(path);if(!String.Equals(full,path,StringComparison.OrdinalIgnoreCase))throw new IOException("Ungültiger Zielordner.");string parent=Path.GetDirectoryName(full);if(String.IsNullOrEmpty(parent))throw new IOException("Elternordner fehlt.");using(var locked=new ParityAclHandle(parent,false,true)){if(!locked.IsDirectory)throw new IOException("Elternpfad ist kein Ordner.");if(!CreateDirectory(full,IntPtr.Zero))throw new Win32Exception(Marshal.GetLastWin32Error());}}
  public void DeleteEmpty(){if(!IsDirectory)throw new IOException("Ziel ist kein Ordner.");byte flag=1;if(!SetFileInformationByHandle(target,4,ref flag,1))throw new Win32Exception(Marshal.GetLastWin32Error());}
  public string Hash(){
   if(IsDirectory)throw new IOException("Ein Ordner hat keinen Datei-Hash.");
   long size,pos;if(!GetFileSizeEx(target,out size))throw new Win32Exception(Marshal.GetLastWin32Error());
   if(size<0||size>1073741824)throw new IOException("Herstellerdatei ist zu groß.");
   if(!SetFilePointerEx(target,0,out pos,0))throw new Win32Exception(Marshal.GetLastWin32Error());
   using(var sha=System.Security.Cryptography.SHA256.Create()){
    byte[] buffer=new byte[65536];long total=0;uint count;
    do{if(!ReadFile(target,buffer,(uint)buffer.Length,out count,IntPtr.Zero))throw new Win32Exception(Marshal.GetLastWin32Error());if(count>0){sha.TransformBlock(buffer,0,(int)count,buffer,0);total+=count;}}while(count>0);
    sha.TransformFinalBlock(new byte[0],0,0);
    long after;if(total!=size||!GetFileSizeEx(target,out after)||after!=size)throw new IOException("Herstellerdatei wurde beim Lesen verändert.");
    return BitConverter.ToString(sha.Hash).Replace("-","");
   }
  }
  public void RenameSibling(string destination){
   if(IsDirectory)throw new IOException("Nur reguläre Dateien können gesichert werden.");
   RenameSiblingCore(destination);
  }
  public void RenameDirectorySibling(string destination){
   if(!IsDirectory)throw new IOException("Nur Ordner können gesichert werden.");
   RenameSiblingCore(destination);
  }
  void RenameSiblingCore(string destination){
   string next=Path.GetFullPath(destination);
   if(!String.Equals(next,destination,StringComparison.OrdinalIgnoreCase) || !String.Equals(Path.GetDirectoryName(next),Path.GetDirectoryName(fullPath),StringComparison.OrdinalIgnoreCase))throw new IOException("Ziel liegt außerhalb des ursprünglichen Ordners.");
   byte[] name=System.Text.Encoding.Unicode.GetBytes(next);if(name.Length==0||name.Length>32760)throw new IOException("Ungültiger Dateiname.");
   IntPtr p=Marshal.AllocHGlobal(22+name.Length);
   try{for(int i=0;i<20;i++)Marshal.WriteByte(p,i,0);Marshal.WriteInt32(p,16,name.Length);Marshal.Copy(name,0,IntPtr.Add(p,20),name.Length);Marshal.WriteInt16(p,20+name.Length,0);if(!SetFileInformationByHandle(target,3,p,(uint)(22+name.Length)))throw new Win32Exception(Marshal.GetLastWin32Error());}finally{Marshal.FreeHGlobal(p);}
  }
  public string Read(){IntPtr owner,group,dacl,sacl,descriptor;uint rc=GetSecurityInfo(target,1,4,out owner,out group,out dacl,out sacl,out descriptor);if(rc!=0)throw new Win32Exception((int)rc);try{uint n=GetSecurityDescriptorLength(descriptor);if(n==0||n>65536)throw new IOException("Ungültiger Sicherheitsdeskriptor.");var data=new byte[n];Marshal.Copy(descriptor,data,0,(int)n);var sd=new RawSecurityDescriptor(data,0);if(sd.DiscretionaryAcl==null)throw new IOException("Fehlende Zugriffsliste.");return sd.GetSddlForm(AccessControlSections.Access);}finally{LocalFree(descriptor);}}
  public string WithDeny(string original){return WithDeny(original,false);}
  public string WithDeny(string original,bool denyRead){return BuildDeny(original,IsDirectory,denyRead);}
  public static string BuildDeny(string original,bool directory,bool denyRead){if(directory&&denyRead)throw new IOException("Ein Ordner wird nicht lesegesperrt.");var sd=new CommonSecurityDescriptor(directory,false,original);if(sd.DiscretionaryAcl==null||!sd.IsDiscretionaryAclCanonical)throw new IOException("Zugriffsliste nicht kanonisch.");var world=new SecurityIdentifier(WellKnownSidType.WorldSid,null);sd.DiscretionaryAcl.AddAccess(AccessControlType.Deny,world,directory?2:(denyRead?7:6),InheritanceFlags.None,PropagationFlags.None);return sd.GetSddlForm(AccessControlSections.Access);}
  public static string Normalize(string s){return System.Text.RegularExpressions.Regex.Replace(s,@"^D:(P?)AI", "D:$1");}
  public void Change(string expected,string desired){if(Normalize(Read())!=Normalize(expected))throw new IOException("Berechtigungen wurden zwischenzeitlich geändert.");var sd=new RawSecurityDescriptor(desired);if(sd.DiscretionaryAcl==null)throw new IOException("Fehlende Zugriffsliste.");var bytes=new byte[sd.DiscretionaryAcl.BinaryLength];sd.DiscretionaryAcl.GetBinaryForm(bytes,0);var pinned=GCHandle.Alloc(bytes,GCHandleType.Pinned);try{uint rc=SetSecurityInfo(target,1,4,IntPtr.Zero,IntPtr.Zero,pinned.AddrOfPinnedObject(),IntPtr.Zero);if(rc!=0)throw new Win32Exception((int)rc);}finally{pinned.Free();}if(Normalize(Read())!=Normalize(desired))throw new IOException("Rücklesen der Berechtigungen abweichend. Sicherung bleibt erhalten.");}
  public void Dispose(){if(target!=null)target.Dispose();foreach(var h in parents)h.Dispose();}
 }
}
