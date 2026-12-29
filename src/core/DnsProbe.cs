using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Text;

namespace TGF {
    // One ordinary recursive query. Only time the send/receive interval.
    // RFC 1035 section 4 and RFC 3596. No writes to the Windows DNS settings or cache.
    public static class DnsProbe {
        static int U16(byte[] data,int pos) {
            if(pos<0 || pos+2>data.Length) throw new InvalidDataException();
            return data[pos]*256+data[pos+1];
        }
        static string ReadName(byte[] data,ref int pos) {
            var name=new StringBuilder();
            int p=pos, after=-1, hops=0;
            while(p<data.Length && ++hops<=128) {
                int n=data[p++];
                if(n==0){pos=after<0?p:after;return name.ToString();}
                if((n&192)==192) {
                    if(p>=data.Length) break;
                    int target=((n&63)<<8)+data[p++];
                    if(target<12 || target>=p-2) break;
                    if(after<0) after=p;
                    p=target;
                } else {
                    if(n>63 || p+n>data.Length) break;
                    if(name.Length>0) name.Append('.');
                    name.Append(Encoding.ASCII.GetString(data,p,n));
                    if(name.Length>253) break;
                    p+=n;
                }
            }
            throw new InvalidDataException();
        }
        static byte[] Packet(string domain,int kind,byte[] id) {
            if(kind!=1 && kind!=28) throw new ArgumentOutOfRangeException("kind");
            using(var s=new MemoryStream()) {
                var header=new byte[]{id[0],id[1],1,0,0,1,0,0,0,0,0,0};
                s.Write(header,0,12);
                foreach(var label in domain.Split('.')) {
                    var bytes=Encoding.ASCII.GetBytes(label);
                    if(bytes.Length==0 || bytes.Length>63) throw new ArgumentException("domain");
                    s.WriteByte((byte)bytes.Length);
                    s.Write(bytes,0,bytes.Length);
                }
                s.WriteByte(0);s.WriteByte(0);s.WriteByte((byte)kind);s.WriteByte(0);s.WriteByte(1);
                return s.ToArray();
            }
        }
        // Public control names returning non-public addresses can indicate split DNS,
        // filtering or interception; this is a warning, not proof of manipulation.
        static bool IsNonPublic(IPAddress ip) {
            var b=ip.GetAddressBytes();
            if(ip.AddressFamily==AddressFamily.InterNetwork) {
                return b[0]==10 || b[0]==127 || (b[0]==172 && b[1]>=16 && b[1]<=31) ||
                    (b[0]==192 && b[1]==168) || (b[0]==169 && b[1]==254) ||
                    (b[0]==100 && b[1]>=64 && b[1]<=127) || b[0]>=224;
            }
            return ip.IsIPv6LinkLocal || ip.IsIPv6SiteLocal || ip.IsIPv6Multicast || (b[0]&0xfe)==0xfc;
        }
        public static string Check(byte[] data,int id,string domain,int kind) {
            try {
                if(data==null || data.Length<12 || U16(data,0)!=id || (data[2]&0xf8)!=0x80 || U16(data,4)!=1) return "Invalid";
                if((data[2]&2)!=0) return "Truncated";
                int p=12;
                if(!String.Equals(ReadName(data,ref p),domain,StringComparison.OrdinalIgnoreCase) || U16(data,p)!=kind || U16(data,p+2)!=1) return "Mismatch";
                p+=4;
                int code=data[3]&15;
                if(code!=0) return code==2?"SERVFAIL":code==3?"NXDOMAIN":code==5?"REFUSED":"RCODE "+code;
                var aliases=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
                var addresses=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                var nonPublic=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                for(int i=0;i<U16(data,6);i++) {
                    string owner=ReadName(data,ref p);
                    int type=U16(data,p), cls=U16(data,p+2), size=U16(data,p+8);
                    p+=10;
                    if(p+size>data.Length) return "Invalid";
                    if(cls==1 && type==kind && size==(kind==1?4:16)) {
                        var raw=new byte[size];Array.Copy(data,p,raw,0,size);
                        var ip=new IPAddress(raw);
                        if(ip.Equals(IPAddress.Any) || ip.Equals(IPAddress.IPv6Any) || IPAddress.IsLoopback(ip) || IsNonPublic(ip)) nonPublic.Add(owner); else addresses.Add(owner);
                    }
                    if(cls==1 && type==5) {
                        int q=p;
                        aliases[owner]=ReadName(data,ref q);
                        if(q!=p+size) return "Invalid";
                    }
                    p+=size;
                }
                string node=domain;
                for(int i=0;i<=aliases.Count;i++) {
                    if(nonPublic.Contains(node)) return "PrivateAddress";
                    if(addresses.Contains(node)) return "OK";
                    if(!aliases.TryGetValue(node,out node)) break;
                }
                return "NoData";
            } catch(InvalidDataException) { return "Invalid"; }
        }
        public static string Query(string server,string domain,int kind,int timeout,out double ms) {
            ms=0;
            var id=Guid.NewGuid().ToByteArray();
            var message=Packet(domain,kind,id);
            try {
                var address=IPAddress.Parse(server);
                using(var udp=new UdpClient(address.AddressFamily)) {
                    udp.Connect(address,53);
                    udp.Client.ReceiveTimeout=timeout;
                    udp.Client.SendTimeout=timeout;
                    IPEndPoint source=null;
                    var watch=Stopwatch.StartNew();
                    udp.Send(message,message.Length);
                    var reply=udp.Receive(ref source);
                    watch.Stop();
                    ms=watch.Elapsed.TotalMilliseconds;
                    return Check(reply,U16(id,0),domain,kind);
                }
            } catch(SocketException ex){return ex.SocketErrorCode.ToString();}
        }
    }
}
