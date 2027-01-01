using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace TGF {
    // Fixed HTTP/2 DNS providers and wire queries. No credentials, redirect, cookies or TLS overrides.
    public sealed class Quad9WireResult {
        public string Payload { get; set; }
        public double Milliseconds { get; set; }
        public bool Http2 { get; set; }
    }
    public static class DohWinHttp {
        const uint EnableHttpProtocol=133, HttpProtocolUsed=134, DisableFeature=63, AutoLogonPolicy=77;
        const uint Http2=1, DisableCookiesRedirectsAuthentication=7, AutoLogonHigh=2, Secure=0x00800000;
        [DllImport("winhttp.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr WinHttpOpen(string agent,uint access,string proxy,string bypass,uint flags);
        [DllImport("winhttp.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr WinHttpConnect(IntPtr session,string host,ushort port,uint reserved);
        [DllImport("winhttp.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern IntPtr WinHttpOpenRequest(IntPtr connection,string verb,string path,string version,string referer,IntPtr accept,uint flags);
        [DllImport("winhttp.dll", SetLastError=true)] static extern bool WinHttpSetOption(IntPtr handle,uint option,ref uint value,uint length);
        [DllImport("winhttp.dll", SetLastError=true)] static extern bool WinHttpQueryOption(IntPtr handle,uint option,ref uint value,ref uint length);
        [DllImport("winhttp.dll", SetLastError=true)] static extern bool WinHttpSetTimeouts(IntPtr handle,int resolve,int connect,int send,int receive);
        [DllImport("winhttp.dll", CharSet=CharSet.Unicode, SetLastError=true)] static extern bool WinHttpSendRequest(IntPtr request,string headers,uint headersLength,IntPtr optional,uint optionalLength,uint totalLength,IntPtr context);
        [DllImport("winhttp.dll", SetLastError=true)] static extern bool WinHttpReceiveResponse(IntPtr request,IntPtr reserved);
        [DllImport("winhttp.dll", EntryPoint="WinHttpQueryHeaders", CharSet=CharSet.Unicode, SetLastError=true)] static extern bool QueryNumber(IntPtr request,uint level,string name,ref uint value,ref uint length,IntPtr index);
        [DllImport("winhttp.dll", EntryPoint="WinHttpQueryHeaders", CharSet=CharSet.Unicode, SetLastError=true)] static extern bool QueryText(IntPtr request,uint level,string name,StringBuilder value,ref uint length,IntPtr index);
        [DllImport("winhttp.dll", SetLastError=true)] static extern bool WinHttpQueryDataAvailable(IntPtr request,out uint available);
        [DllImport("winhttp.dll", SetLastError=true)] static extern bool WinHttpReadData(IntPtr request,byte[] buffer,uint requested,out uint read);
        [DllImport("winhttp.dll", SetLastError=true)] static extern bool WinHttpCloseHandle(IntPtr handle);
        static void Check(bool ok,string operation) { if(!ok) throw new Win32Exception(Marshal.GetLastWin32Error(),operation+" fehlgeschlagen"); }
        static byte[] Packet(string domain) {
            using(var m=new MemoryStream()) {
                byte[] head={0,0,1,0,0,1,0,0,0,0,0,0};m.Write(head,0,head.Length);
                foreach(string label in domain.Split('.')) {byte[] b=Encoding.ASCII.GetBytes(label);m.WriteByte((byte)b.Length);m.Write(b,0,b.Length);}
                byte[] end={0,0,1,0,1};m.Write(end,0,end.Length);return m.ToArray();
            }
        }
        static void ValidateQuery(string query) {
            if(String.IsNullOrEmpty(query) || query.Length>512) throw new ArgumentException("Ungültige DNS-Anfrage.");
            foreach(char c in query) if(!((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_')) throw new ArgumentException("Ungültige Base64url-DNS-Anfrage.");
            string b64=query.Replace('-','+').Replace('_','/');b64=b64.PadRight((b64.Length+3)/4*4,'=');
            byte[] data=Convert.FromBase64String(b64);
            foreach(string domain in new[]{"example.com","example.net","example.org","cloudflare.com","wikipedia.org"}) {
                byte[] expected=Packet(domain);if(data.Length!=expected.Length) continue;
                bool same=true;for(int i=0;i<data.Length;i++) if(data[i]!=expected[i]) {same=false;break;}
                if(same) return;
            }
            throw new ArgumentException("Nur feste DNS-Testnamen sind zulässig.");
        }
        static readonly SemaphoreSlim Busy=new SemaphoreSlim(1,1);
        static void SetRemaining(IntPtr handle,Stopwatch watch) {
            long left=4000-watch.ElapsedMilliseconds;
            if(left<=0) throw new TimeoutException("DoH-Zeitlimit überschritten.");
            int ms=(int)Math.Min(left,3500);
            Check(WinHttpSetTimeouts(handle,ms,ms,ms,ms),"WinHTTP-Zeitlimits setzen");
        }
        private static string Endpoint(string id) {
            switch(id) {
                case "Quad9": return "dns.quad9.net";
                case "DigitaleGesellschaft": return "dns.digitale-gesellschaft.ch";
                case "DismailOne": return "fdns1.dismail.de";
                case "DismailTwo": return "fdns2.dismail.de";
                case "UncensoredAny": return "anycast.uncensoreddns.org";
                case "UncensoredUni": return "unicast.uncensoreddns.org";
                default: throw new ArgumentException("Unknown HTTP/2 resolver.");
            }
        }
        public static Task<Quad9WireResult> Start(string query) { return Start(query,"Quad9"); }
        public static Task<Quad9WireResult> Start(string query, string provider) {
            Endpoint(provider);
            ValidateQuery(query);
            if(!Busy.Wait(0)) throw new InvalidOperationException("Vorherige HTTP/2-Anfrage wird noch beendet.");
            Task<Quad9WireResult> task;
            try {
                task=Task.Run(() => { try { return Query(query,provider); } finally { Busy.Release(); } });
            } catch { Busy.Release(); throw; }
            task.ContinueWith(t => { var ignored=t.Exception; },TaskContinuationOptions.OnlyOnFaulted);
            return task;
        }
        public static Quad9WireResult Query(string query) { return Query(query,"Quad9"); }
        private static Quad9WireResult Query(string query,string provider) {
            ValidateQuery(query);
            IntPtr session=IntPtr.Zero,connection=IntPtr.Zero,request=IntPtr.Zero;
            var watch=Stopwatch.StartNew();
            try {
                session=WinHttpOpen("TGF5 DoH",0,null,null,0);if(session==IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(),"WinHttpOpen");
                uint enabled=Http2;Check(WinHttpSetOption(session,EnableHttpProtocol,ref enabled,4),"HTTP/2 aktivieren");
                SetRemaining(session,watch);
                connection=WinHttpConnect(session,Endpoint(provider),443,0);if(connection==IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(),"WinHttpConnect");
                request=WinHttpOpenRequest(connection,"GET","/dns-query?dns="+query,null,null,IntPtr.Zero,Secure);if(request==IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(),"WinHttpOpenRequest");
                uint disabled=DisableCookiesRedirectsAuthentication;Check(WinHttpSetOption(request,DisableFeature,ref disabled,4),"Cookies, Redirects und Authentisierung ausschalten");
                uint autologon=AutoLogonHigh;Check(WinHttpSetOption(request,AutoLogonPolicy,ref autologon,4),"AutoLogon ausschalten");
                SetRemaining(request,watch);Check(WinHttpSendRequest(request,"Accept: application/dns-message\r\n",unchecked((uint)-1),IntPtr.Zero,0,0,IntPtr.Zero),"DoH-Anfrage senden");
                SetRemaining(request,watch);Check(WinHttpReceiveResponse(request,IntPtr.Zero),"DoH-Antwort empfangen");
                uint protocol=0,len=4;Check(WinHttpQueryOption(request,HttpProtocolUsed,ref protocol,ref len),"HTTP-Protokoll lesen");
                if((protocol & Http2)==0) throw new InvalidDataException("HTTP/2 wurde nicht ausgehandelt.");
                uint status=0;len=4;Check(QueryNumber(request,0x20000013,null,ref status,ref len,IntPtr.Zero),"HTTP-Status lesen");
                if(status!=200) throw new InvalidDataException("HTTP-Status "+status);
                var content=new StringBuilder(256);len=512;Check(QueryText(request,1,null,content,ref len,IntPtr.Zero),"Inhaltstyp lesen");
                if(!String.Equals(content.ToString().Split(';')[0].Trim(),"application/dns-message",StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException("Unerwarteter DoH-Inhaltstyp.");
                using(var data=new MemoryStream()) {
                    while(true) {
                        SetRemaining(request,watch);uint available;Check(WinHttpQueryDataAvailable(request,out available),"DoH-Datenmenge lesen");
                        if(available==0) break;
                        if(available>4096-data.Length) throw new InvalidDataException("DoH-Antwort überschreitet 4096 Bytes.");
                        byte[] buffer=new byte[available];uint read;SetRemaining(request,watch);Check(WinHttpReadData(request,buffer,available,out read),"DoH-Daten lesen");
                        if(read==0 || read>available) throw new InvalidDataException("Unvollständige DoH-Antwort.");
                        data.Write(buffer,0,(int)read);
                    }
                    watch.Stop();return new Quad9WireResult{Payload=Convert.ToBase64String(data.ToArray()),Milliseconds=watch.Elapsed.TotalMilliseconds,Http2=true};
                }
            } finally {
                if(request!=IntPtr.Zero) WinHttpCloseHandle(request);
                if(connection!=IntPtr.Zero) WinHttpCloseHandle(connection);
                if(session!=IntPtr.Zero) WinHttpCloseHandle(session);
            }
        }
    }
}