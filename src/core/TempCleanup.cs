// File identities, locked parent directories and handle-based deletion for the
// explicitly selected extended cleanup. Never use a caller-supplied root.
using System;
using System.IO;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace TGF {
 public static class TempCleanup {
  [StructLayout(LayoutKind.Sequential)] struct Info {
   public uint Attributes, CreatedLow, CreatedHigh, AccessLow, AccessHigh, ModifiedLow, ModifiedHigh;
   public uint Volume, SizeHigh, SizeLow, Links, IndexHigh, IndexLow;
  }
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)]
  static extern SafeFileHandle CreateFile(string path,uint access,uint sharing,IntPtr security,uint disposition,uint flags,IntPtr template);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool GetFileInformationByHandle(SafeFileHandle h,out Info info);
  [DllImport("kernel32.dll",SetLastError=true)]
  static extern bool SetFileInformationByHandle(SafeFileHandle h,int cls,ref byte data,uint size);

  public sealed class Result {
   public long Bytes, RemovedBytes;
   public int Files, Folders, Skipped, RemovedFiles, RemovedFolders, Retained;
   public string Fingerprint, Summary;
  }
  sealed class Item {
   internal string Path;
   internal Info Fields;
   internal bool Directory {get{return (Fields.Attributes&16)!=0;}}
   internal long Size {get{return Directory ? 0 : (long)Fields.SizeHigh<<32 | Fields.SizeLow;}}
   internal string Id {get{
    return String.Join("/",Fields.Volume,Fields.IndexHigh,Fields.IndexLow,Fields.CreatedHigh,Fields.CreatedLow,
      Fields.Attributes,Directory?0:Fields.ModifiedHigh,Directory?0:Fields.ModifiedLow,Size);
   }}
  }
  sealed class Lock:IDisposable {
   readonly List<SafeFileHandle> parents=new List<SafeFileHandle>();
   public SafeFileHandle Handle;
   public Item Entry;
   static SafeFileHandle Open(string path,bool directory,bool delete,out Info info){
    var f=CreateFile(path,delete?0x10080u:0x80u,directory?3u:0u,IntPtr.Zero,3,0x02200000,IntPtr.Zero);
    if(f.IsInvalid||!GetFileInformationByHandle(f,out info)||(info.Attributes&0x400)!=0||
       (((info.Attributes&16)!=0)!=directory)||(!directory&&(info.Links!=1||(info.Attributes&1)!=0))){
     f.Dispose();throw new IOException("Ziel ist belegt, verknüpft oder nicht eindeutig.");
    }
    return f;
   }
   public Lock(string path,bool directory,bool delete,bool chain){
    try{
     if(path.Length<4||path[1]!=':'||!String.Equals(Path.GetFullPath(path),path,StringComparison.OrdinalIgnoreCase))throw new IOException("Ungültiger lokaler Pfad.");
     Info i;
     if(chain){
      var stack=new Stack<string>();
      for(var p=Directory.GetParent(path);p!=null;p=p.Parent)stack.Push(p.FullName);
      while(stack.Count>0)parents.Add(Open(stack.Pop(),true,false,out i));
     }
     Handle=Open(path,directory,delete,out i);
     Entry=new Item{Path=path,Fields=i};
    }catch{Dispose();throw;}
   }
   public void Dispose(){if(Handle!=null)Handle.Dispose();foreach(var p in parents)p.Dispose();}
  }
  static bool Eligible(string path){
   var name=Path.GetFileName(path);
   return !String.IsNullOrEmpty(name) && !name.EndsWith(".") && !name.EndsWith(" ") &&
    !name.StartsWith("TGF5-Quarantaene-",StringComparison.OrdinalIgnoreCase) &&
    !name.Equals(".git",StringComparison.OrdinalIgnoreCase) && !name.Equals(".codex",StringComparison.OrdinalIgnoreCase);
  }
  static void Walk(string root,List<Item> items,Result r,int depth){
   if(depth>100){r.Skipped++;return;}
   string[] paths;
   try{paths=Directory.GetFileSystemEntries(root);}
   catch(IOException){r.Skipped++;return;}catch(UnauthorizedAccessException){r.Skipped++;return;}
   Array.Sort(paths,StringComparer.Ordinal);
   foreach(string path in paths){
    try{
     if(!Eligible(path)){r.Skipped++;continue;}
     bool dir=(File.GetAttributes(path)&FileAttributes.Directory)!=0;
     using(var f=new Lock(path,dir,true,false)){
      if(dir){
       int ignored=r.Skipped;
       Walk(path,items,r,depth+1);
       // A directory containing protected items cannot be removed as an empty directory.
       if(r.Skipped!=ignored){r.Skipped++;continue;}
       r.Folders++;
      }else{r.Files++;r.Bytes+=f.Entry.Size;}
      items.Add(f.Entry);
     }
    }catch(IOException){r.Skipped++;}catch(UnauthorizedAccessException){r.Skipped++;}
   }
  }
  public static Result Process(string scope,string approved){
   if(scope!="user"&&scope!="windows"&&scope!="both")throw new ArgumentException("Unbekannter Bereich.");
   var roots=new List<string>();
   if(scope!="windows")roots.Add(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Temp"));
   if(scope!="user")roots.Add(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"Temp"));
   var items=new List<Item>();var r=new Result();
   foreach(string path in roots){
    if(!Directory.Exists(path))throw new DirectoryNotFoundException(path);
    using(var f=new Lock(path,true,false,true))Walk(path,items,r,0);
   }
   var header=String.Join(", ",roots.ToArray());var display=new StringBuilder(header);
   using(var sha=SHA256.Create()){
    using(var cs=new CryptoStream(Stream.Null,sha,CryptoStreamMode.Write)){
     using(var bw=new BinaryWriter(cs,Encoding.UTF8,true)){
      bw.Write(header);
      foreach(Item item in items){bw.Write(item.Path);bw.Write(item.Id);}
     }
     cs.FlushFinalBlock();
     r.Fingerprint=BitConverter.ToString(sha.Hash).Replace("-","");
    }
   }
   display.AppendFormat("\r\n{0} Dateien, {1} Ordner, {2:N0} Bytes. Bei der Prüfung ausgelassen: {3}.\r\n",r.Files,r.Folders,r.Bytes,r.Skipped);
   int n=0;
   foreach(Item item in items){
    if(n++==50){display.AppendLine("Weitere Ziele sind in der Gesamtzahl enthalten.");break;}
    display.AppendLine(item.Path);
   }
   r.Summary=display.ToString();
   if(String.IsNullOrEmpty(approved))return r;
   if(!String.Equals(approved,r.Fingerprint,StringComparison.Ordinal))throw new IOException("Der Temp-Inhalt hat sich geändert. Bitte erneut prüfen.");
   foreach(Item item in items){
    try{
     using(var f=new Lock(item.Path,item.Directory,true,true)){
      if(!String.Equals(f.Entry.Id,item.Id,StringComparison.Ordinal)){r.Retained++;continue;}
      byte flag=1;
      if(!SetFileInformationByHandle(f.Handle,4,ref flag,1)){r.Retained++;continue;}
     }
     if(File.Exists(item.Path)||Directory.Exists(item.Path)){r.Retained++;continue;}
     if(item.Directory)r.RemovedFolders++;else{r.RemovedFiles++;r.RemovedBytes+=item.Size;}
    }catch(IOException){r.Retained++;}catch(UnauthorizedAccessException){r.Retained++;}
   }
   return r;
  }
 }
}
