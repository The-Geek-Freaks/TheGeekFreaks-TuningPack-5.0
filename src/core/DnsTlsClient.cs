using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Authentication;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Tasks;
namespace TGF {
 public static class DnsTlsClient {
  static byte[] Packet(string domain, int id) {
   using(var m=new MemoryStream()) { byte[] header={(byte)(id>>8),(byte)id,1,0,0,1,0,0,0,0,0,0};m.Write(header,0,12);
    foreach(var label in domain.Split('.')) { var b=Encoding.ASCII.GetBytes(label);if(b.Length==0||b.Length>63)throw new ArgumentException("domain");m.WriteByte((byte)b.Length);m.Write(b,0,b.Length); }
    m.WriteByte(0);m.WriteByte(0);m.WriteByte(1);m.WriteByte(0);m.WriteByte(1);return m.ToArray(); }
  }
  static void ReadFull(Stream stream,byte[] buffer,int length){int pos=0;while(pos<length){int n=stream.Read(buffer,pos,length-pos);if(n==0)throw new EndOfStreamException();pos+=n;}}
  public static string Query(string host,string ip,string domain,int timeoutMs,out double milliseconds){
   milliseconds=0;
   string pair=host+"|"+ip;
   string[] permitted={"dnsforge.de|176.9.93.198","clean.dnsforge.de|49.12.223.2","hard.dnsforge.de|49.12.222.213","blank.dnsforge.de|138.199.149.249","fdns1.dismail.de|116.203.32.217","dot.ffmuc.net|5.1.66.255","dns3.digitalcourage.de|5.9.164.112","dot.libredns.gr|116.202.176.26","dns.digitale-gesellschaft.ch|185.95.218.42","anycast.uncensoreddns.org|91.239.100.100","dns.google|8.8.8.8","one.one.one.one|1.1.1.1","dns.quad9.net|9.9.9.9"};
   if(Array.IndexOf(permitted,pair)<0 || Array.IndexOf(new[]{"example.com","example.net","example.org","cloudflare.com","wikipedia.org"},domain)<0 || timeoutMs<1 || timeoutMs>4000) return "Not permitted";
   var sw=Stopwatch.StartNew();var client=new TcpClient();
   try {
    var task=Task.Factory.StartNew(delegate {
     client.Connect(IPAddress.Parse(ip),853);
     using(var tls=new SslStream(client.GetStream(),false)){
      tls.AuthenticateAsClient(host); // OS certificate chain and hostname validation; never override.
      byte[] random=new byte[2];using(var rng=RandomNumberGenerator.Create())rng.GetBytes(random);int id=random[0]*256+random[1];
      byte[] q=Packet(domain,id);byte[] frame=new byte[q.Length+2];frame[0]=(byte)(q.Length>>8);frame[1]=(byte)q.Length;Buffer.BlockCopy(q,0,frame,2,q.Length);tls.Write(frame,0,frame.Length);tls.Flush();
      byte[] size=new byte[2];ReadFull(tls,size,2);int len=size[0]*256+size[1];if(len<12||len>4096)throw new InvalidDataException("Invalid DNS frame length");
      byte[] data=new byte[len];ReadFull(tls,data,len);
      Type probe=null;foreach(var a in AppDomain.CurrentDomain.GetAssemblies()){probe=a.GetType("TGF.DnsProbe",false);if(probe!=null)break;}
      if(probe==null)throw new InvalidOperationException("DNS response validator unavailable");
      return (string)probe.GetMethod("Check").Invoke(null,new object[]{data,id,domain,1});
     }
    });
    if(!task.Wait(timeoutMs)){client.Close();return "Timeout";}
    milliseconds=sw.Elapsed.TotalMilliseconds;return task.Result;
   }catch(AggregateException e){var x=e.GetBaseException();if(x is AuthenticationException)return "TLS authentication failed";if(x is SocketException)return "Connection failed";return "TLS/DNS error";}
   catch(Exception){return "TLS/DNS error";}finally{client.Close();}
  }
 }
}
