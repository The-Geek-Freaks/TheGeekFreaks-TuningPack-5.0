#Requires -Version 5.1
function Initialize-TGFDirectDisk {
    if ('TGFDirectDisk' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
public static class TGFDirectDisk {
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    static extern bool GetDiskFreeSpace(string root, out uint sectors, out uint bytes, out uint free, out uint total);
    const int Block=4096;
    const FileOptions Direct=(FileOptions)0x20000000;
    public static string Run(string directory, int depth, int sizeMiB) {
        if(depth!=1 && depth!=32) throw new ArgumentOutOfRangeException("depth");
        if(sizeMiB<1 || sizeMiB>256) throw new ArgumentOutOfRangeException("sizeMiB");
        string dir=Path.GetFullPath(directory);
        var di=new DirectoryInfo(dir);
        if(!di.Exists || (di.Attributes & FileAttributes.ReparsePoint)!=0) throw new IOException("Ungültiger Zielordner");
        uint sectors,bytes,free,total;
        if(!GetDiskFreeSpace(Path.GetPathRoot(dir),out sectors,out bytes,out free,out total)) throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        if(bytes==0 || bytes>Block || Block%bytes!=0) throw new IOException("Nicht unterstützte Sektorgröße");
        string file=Path.Combine(dir,"TGF-Direct-"+Guid.NewGuid().ToString("N")+".tmp");
        bool owned=false;
        byte[][] data=new byte[depth][]; GCHandle[] pins=new GCHandle[depth]; int[] offsets=new int[depth];
        try {
            for(int i=0;i<depth;i++) { data[i]=new byte[Block*2]; pins[i]=GCHandle.Alloc(data[i],GCHandleType.Pinned); long address=pins[i].AddrOfPinnedObject().ToInt64(); offsets[i]=(int)((Block-address%Block)%Block); }
            using(var init=new FileStream(file,FileMode.CreateNew,FileAccess.Write,FileShare.ReadWrite,Block,FileOptions.Asynchronous|Direct)) {
                owned=true;
                for(int i=0;i<sizeMiB*256;i++) init.Write(data[0],offsets[0],Block);
                init.Flush(true);
            }
            var random=new Random(42); var handles=new FileStream[depth]; var tasks=new Task[depth];
            try {
                for(int i=0;i<depth;i++) handles[i]=new FileStream(file,FileMode.Open,FileAccess.ReadWrite,FileShare.ReadWrite,Block,FileOptions.Asynchronous|Direct);
                // 64 unscored operations; each measured pass has 128 reads and 128 writes.
                double[] samples=new double[4]; double seconds=0;
                for(int pass=-1;pass<4;pass++) {
                    int batches=(pass<0 ? 64 : 256)/depth;
                    var watch=Stopwatch.StartNew();
                    for(int batch=0;batch<batches;batch++) {
                        bool read=(batch%2==0);
                        for(int i=0;i<depth;i++) {
                            handles[i].Position=(long)random.Next(sizeMiB*256)*Block;
                            tasks[i]=read ? (Task)handles[i].ReadAsync(data[i],offsets[i],Block) : handles[i].WriteAsync(data[i],offsets[i],Block);
                        }
                        Task.WaitAll(tasks);
                        if(read) foreach(var task in tasks) if(((Task<int>)task).Result!=Block) throw new IOException("Unvollständiger Lesevorgang");
                    }
                    watch.Stop();
                    if(pass>=0) { if(watch.Elapsed.TotalSeconds<=0) throw new IOException("Zeitmessung fehlgeschlagen"); seconds+=watch.Elapsed.TotalSeconds; samples[pass]=256/watch.Elapsed.TotalSeconds; }
                }
                double minimum=samples[0],maximum=samples[0]; foreach(double sample in samples) {minimum=Math.Min(minimum,sample);maximum=Math.Max(maximum,sample);}
                return String.Format(System.Globalization.CultureInfo.InvariantCulture,"{{\"QueueDepth\":{0},\"SizeMiB\":{1},\"SectorBytes\":{2},\"Operations\":1024,\"Reads\":512,\"Writes\":512,\"WarmupOperations\":64,\"Passes\":4,\"IOPS\":{3:F1},\"MinimumIOPS\":{4:F1},\"MaximumIOPS\":{5:F1},\"Seconds\":{6:F4} }}",depth,sizeMiB,bytes,1024/seconds,minimum,maximum,seconds);
            } finally { foreach(var handle in handles) if(handle!=null) handle.Dispose(); }
        } finally {
            foreach(var pin in pins) if(pin.IsAllocated) pin.Free();
            if(owned && File.Exists(file)) File.Delete(file);
        }
    }
}
'@ -ErrorAction Stop
}
function Invoke-TGFDirectDisk {
    [CmdletBinding()]param([Parameter(Mandatory)][string]$Directory,[ValidateSet(1,32)][int]$QueueDepth=1,[ValidateRange(1,256)][int]$SizeMiB=32)
    Initialize-TGFDirectDisk
    $result=[TGFDirectDisk]::Run($Directory,$QueueDepth,$SizeMiB)|ConvertFrom-Json -ErrorAction Stop
    $result | Add-Member -NotePropertyName Method -NotePropertyValue 'Ungepuffertes 4-KiB-I/O, 64 Aufwärmzugriffe und vier Durchgänge mit je 128 Lese- und 128 Schreibzugriffen. Handles werden wiederverwendet. Windows-Overhead bleibt enthalten.'
    return $result
}
