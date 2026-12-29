using System;
using System.Collections;
using System.ComponentModel;
using System.IO;
using System.Net;
using System.Threading;
using System.Threading.Tasks;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using Microsoft.Win32;

namespace TGF {
    // Same bridge for the WPF entry point and the PowerShell 5.1 process.
    public static class NativeEngine {
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern IntPtr LoadLibraryEx(string path, IntPtr reserved, uint flags);
        [DllImport("kernel32.dll", CharSet=CharSet.Ansi, ExactSpelling=true, SetLastError=true)]
        static extern IntPtr GetProcAddress(IntPtr library,string symbol);
        [DllImport("kernel32.dll")] static extern bool FreeLibrary(IntPtr library);

        [UnmanagedFunctionPointer(CallingConvention.Winapi)]
        delegate uint ApiVersion();
        [UnmanagedFunctionPointer(CallingConvention.Winapi)]
        delegate uint Metrics([Out, MarshalAs(UnmanagedType.LPArray,SizeConst=10)] ulong[] values,uint count);
        [UnmanagedFunctionPointer(CallingConvention.Winapi, CharSet=CharSet.Unicode)]
        delegate uint ReadValue(string path,uint pathSize,string name,uint nameSize,
            [Out,MarshalAs(UnmanagedType.LPArray,SizeParamIndex=5)] byte[] data,uint capacity,out uint kind,out uint count);
        [UnmanagedFunctionPointer(CallingConvention.Winapi, CharSet=CharSet.Unicode)]
        delegate uint WriteValue(string path,uint pathSize,string name,uint nameSize,
            uint oldType,[In] byte[] before,uint beforeSize,uint newType,[In] byte[] after,uint afterSize);

        const uint Missing=UInt32.MaxValue;
        const uint Abi=0x00050001;
        static readonly UnicodeEncoding Utf16=new UnicodeEncoding(false,false,true);
        static readonly object Gate=new object();
        static volatile string loaded;
        [UnmanagedFunctionPointer(CallingConvention.Winapi)]
        delegate uint FrameSeries([In] double[] samples,uint n,
            [Out,MarshalAs(UnmanagedType.LPArray,SizeConst=104)] double[] result,uint count);
        [UnmanagedFunctionPointer(CallingConvention.Winapi)]
        delegate uint DnsSb(uint index, uint timeout,
            [Out, MarshalAs(UnmanagedType.LPArray, SizeConst=4096)] byte[] data,uint capacity,out uint count);
        static DnsSb dnsSb;
        static readonly SemaphoreSlim dnsGate=new SemaphoreSlim(1,1);
        static FrameSeries frames;
        static Metrics sample;
        static ReadValue read;
        static WriteValue write;
        public static string Version { get { return loaded==null ? "offline" : "5.0"; } }
        public static string Fingerprint { get { return NativeStamp.Sha256; } }

        static T Bind<T>(IntPtr dll,string name) where T:class {
            IntPtr address=GetProcAddress(dll,name);
            if(address==IntPtr.Zero) throw new EntryPointNotFoundException(name);
            return (T)(object)Marshal.GetDelegateForFunctionPointer(address,typeof(T));
        }

        public static void Initialize(string folder) {
            if(!Environment.Is64BitProcess) throw new PlatformNotSupportedException("TGF benötigt einen 64-Bit-Prozess.");
            string path=Path.GetFullPath(Path.Combine(folder,"TGF5.Native.dll"));
            lock(Gate) {
                if(loaded!=null) {
                    if(!String.Equals(loaded,path,StringComparison.OrdinalIgnoreCase)) throw new InvalidOperationException("Nativer Kern schon aus anderem Ordner geladen.");
                    return;
                }
                if((File.GetAttributes(path)&FileAttributes.ReparsePoint)!=0) throw new InvalidDataException("Verknüpfte Kerndatei.");
                using(var file=new FileStream(path,FileMode.Open,FileAccess.Read,FileShare.Read))
                using(var sha=SHA256.Create()) {
                    if(BitConverter.ToString(sha.ComputeHash(file)).Replace("-","")!=NativeStamp.Sha256)
                        throw new InvalidDataException("TGF5.Native.dll stimmt nicht mit dem Build überein.");
                    IntPtr module=LoadLibraryEx(path,IntPtr.Zero,0x800); // Dependencies from System32 only.
                    if(module==IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
                    try {
                        if(Bind<ApiVersion>(module,"tgf_abi")()!=Abi) throw new InvalidDataException("Inkompatible Version des Rust-Kerns.");
                        dnsSb=Bind<DnsSb>(module,"tgf_dns_sb");
                        frames=Bind<FrameSeries>(module,"tgf_frame_series");
                        sample=Bind<Metrics>(module,"tgf_metrics");
                        read=Bind<ReadValue>(module,"tgf_read");
                        write=Bind<WriteValue>(module,"tgf_apply");
                        loaded=path; // Keep module loaded while any worker may use its delegates.
                    } catch { FreeLibrary(module); throw; }
                }
            }
        }
        static void Check(uint error) {
            if(error==1306) throw new IOException("Der Registry-Wert hat sich zwischenzeitlich geändert. Sicherung prüfen.");
            if(error!=0) throw new Win32Exception((int)error);
        }
        static void RequireLoaded() {
            if(loaded==null) throw new InvalidOperationException("Nativer Kern fehlt.");
        }
        public static Task<byte[]> QueryDnsSb(string name, int timeoutMs) {
            RequireLoaded();
            string[] domains={"example.com","example.net","example.org","cloudflare.com","wikipedia.org"};
            int index=Array.IndexOf(domains,name);
            if(index<0 || timeoutMs<500 || timeoutMs>10000) throw new ArgumentOutOfRangeException();
            return Task.Factory.StartNew(delegate {
                if(!dnsGate.Wait(0)) throw new InvalidOperationException("DNS.SB busy");
                try {
                    var uri=new Uri("https://doh.dns.sb/dns-query");
                    var proxy=WebRequest.DefaultWebProxy;
                    if(proxy!=null && !proxy.IsBypassed(uri) && proxy.GetProxy(uri)!=uri)
                        throw new InvalidOperationException("DNS.SB requires a direct TLS connection");
                    byte[] data=new byte[4096]; uint count;
                    Check(dnsSb((uint)index,(uint)timeoutMs,data,(uint)data.Length,out count));
                    if(count<12 || count>data.Length) throw new InvalidDataException("Invalid DNS.SB response size");
                    Array.Resize(ref data,(int)count);
                    return data;
                } finally { dnsGate.Release(); }
            },CancellationToken.None,TaskCreationOptions.DenyChildAttach,TaskScheduler.Default);
        }
        public static double[] AnalyzeFrames(double[] samples) {
            RequireLoaded();
            if(samples==null || samples.Length==0 || samples.Length>500000) throw new ArgumentOutOfRangeException("samples");
            var data=new double[104];
            Check(frames(samples,(uint)samples.Length,data,104));
            return data;
        }
        public static ulong[] Sample() {
            RequireLoaded();
            var data=new ulong[10];
            Check(sample(data,10));
            return data;
        }

        static object Decode(uint type,byte[] buffer) {
            switch(type) {
                case 4: return BitConverter.ToInt32(buffer,0);
                case 11:return BitConverter.ToInt64(buffer,0);
                case 3: return buffer;
                case 1: case 2:
                    var text=Utf16.GetString(buffer).TrimEnd('\0');
                    if(text.IndexOf('\0')>=0) throw new InvalidDataException("Nicht eindeutiger Registry-Text.");
                    return text;
                case 7:
                    var multi=Utf16.GetString(buffer).TrimEnd('\0');
                    return multi.Length==0?new string[0]:multi.Split('\0');
                default:throw new InvalidDataException("Unbekannter Registry-Typ.");
            }
        }
        static byte[] Encode(uint type,object v) {
            if(type==Missing) return new byte[0];
            if(v==null) throw new InvalidDataException("Wert fehlt.");
            switch(type){
                case 4: return BitConverter.GetBytes(Convert.ToInt32(v));
                case 11:return BitConverter.GetBytes(Convert.ToInt64(v));
                case 3: return (byte[])v;
                case 1: case 2:
                    string text=(string)v;
                    if(text.IndexOf('\0')>=0) throw new InvalidDataException("Nullzeichen im Text.");
                    return Utf16.GetBytes(text+"\0");
                case 7:
                    var parts=(string[])v;
                    foreach(string part in parts) if(part==null || part.IndexOf('\0')>=0) throw new InvalidDataException("Ungültige Mehrfachzeichenfolge.");
                    return Utf16.GetBytes(String.Join("\0",parts)+"\0\0");
                default:throw new InvalidDataException("Unbekannter Registry-Typ.");
            }
        }
        public static Hashtable Read(string path,string name) {
            RequireLoaded();
            var output=new Hashtable(StringComparer.OrdinalIgnoreCase);
            output["Path"]=path;output["Name"]=name;
            byte[] data=new byte[512];
            for(int retry=0;retry<4;retry++){
                uint type,size;
                uint e=read(path,(uint)path.Length,name,(uint)name.Length,data,(uint)data.Length,out type,out size);
                if(e==234 && size>data.Length && size<=1048576){data=new byte[size];continue;}
                Check(e);
                output["Exists"]=type!=Missing;
                if(type!=Missing) {
                    Array.Resize(ref data,(int)size);
                    output["Kind"]=((RegistryValueKind)type).ToString();
                    object decoded=Decode(type,data);
                    output["Value"]=decoded;
                    if(type==1 || type==2 || type==7) {
                        var canonical=Encode(type,decoded);
                        if(!StructuralComparisons.StructuralEqualityComparer.Equals(data,canonical))
                            output["WireBytes"]=data;
                    }
                }
                return output;
            }
            throw new IOException("Registry-Wert ändert sich während des Lesens.");
        }
        static uint TypeOf(bool exists,string kind) {
            if(!exists)return Missing;
            RegistryValueKind value;
            if(!Enum.TryParse<RegistryValueKind>(kind,true,out value) || (int)value<=0)
                throw new InvalidDataException("Ungültiger Registry-Typ.");
            return (uint)value;
        }
        public static void Apply(string path,string name,bool oldExists,string oldKind,object oldValue,byte[] oldWire,
            bool exists,string kind,object value) {
            RequireLoaded();
            uint previous=TypeOf(oldExists,oldKind),next=TypeOf(exists,kind);
            byte[] a=oldWire??Encode(previous,oldValue),b=Encode(next,value);
            Check(write(path,(uint)path.Length,name,(uint)name.Length,previous,a,(uint)a.Length,next,b,(uint)b.Length));
        }
    }
}
