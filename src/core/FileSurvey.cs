// Read-only operations on the selected local path. No deletes, process termination or network traversal.
using System;
using System.IO;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Win32.SafeHandles;

namespace TGF
{
    internal static class LocalResource
    {
        internal const uint Skip = 0x400 | 0x1000 | 0x40000 | 0x400000; // reparse, offline, recall on open/data
        internal static string Check(string path, bool folder)
        {
            if (String.IsNullOrWhiteSpace(path) || path.Length < 3 || path[1] != ':' ||
                path[2] != '\\' || path.IndexOf(':', 2) >= 0)
                throw new ArgumentException("Local drive path required.");
            string full = Path.GetFullPath(path);
            DriveType drive = new DriveInfo(Path.GetPathRoot(full)).DriveType;
            if (drive != DriveType.Fixed && drive != DriveType.Removable)
                throw new ArgumentException("Select a local fixed or removable drive.");
            // Check ancestors from the root before reading any children of a junction or cloud placeholder.
            string current = Path.GetPathRoot(full);
            string[] parts = full.Substring(current.Length).Split(new char[] {'\\'}, StringSplitOptions.RemoveEmptyEntries);
            for (int i = 0; i <= parts.Length; ++i)
            {
                if (i > 0) current = Path.Combine(current, parts[i - 1]);
                FileAttributes a = File.GetAttributes(current);
                if (((uint)a & Skip) != 0 || ((a & FileAttributes.Directory) != 0) != (i < parts.Length || folder))
                    throw new IOException("Unsupported local path, link or placeholder.");
            }
            return current;
        }
    }

    public sealed class FileSurvey
    {
        [StructLayout(LayoutKind.Sequential)]
        private struct Info
        {
            public uint Attributes, CreatedLow, CreatedHigh, AccessLow, AccessHigh, ModifiedLow, ModifiedHigh;
            public uint Volume, SizeHigh, SizeLow, Links, IndexHigh, IndexLow;
            public long Length { get { return ((long)SizeHigh << 32) | SizeLow; } }
            public long Stamp { get { return ((long)ModifiedHigh << 32) | ModifiedLow; } }
            public ulong Id { get { return ((ulong)IndexHigh << 32) | IndexLow; } }
        }
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern SafeFileHandle CreateFile(string path, uint access, uint sharing, IntPtr security, uint disposition, uint flags, IntPtr template);
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetFileInformationByHandle(SafeFileHandle file, out Info info);

        public sealed class Item
        {
            public string FullName { get; internal set; }
            public long Bytes { get; internal set; }
            public string Size { get { return SizeText(Bytes); } }
            public string Digest { get; internal set; }
            public int Group { get; internal set; }
            public int Copies { get; internal set; }
            internal ulong Id;
            internal long Stamp;
            internal uint Volume;
        }
        public sealed class FileType
        {
            public string Extension { get; internal set; }
            public int Count { get; internal set; }
            public long Bytes { get; internal set; }
            public string Size { get { return SizeText(Bytes); } }
            public double Percent { get; internal set; }
        }
        public sealed class Report
        {
            public int Files { get; internal set; }
            public int Folders { get; internal set; }
            public int Skipped { get; internal set; }
            public int HardLinks { get; internal set; }
            public int Hashed { get; internal set; }
            public long HashedBytes { get; internal set; }
            public int Groups { get; internal set; }
            public long Bytes { get; internal set; }
            public long ExtraBytes { get; internal set; }
            public bool Limited { get; internal set; }
            public long Milliseconds { get; internal set; }
            public long MinimumBytes { get; internal set; }
            public Item[] Largest { get; internal set; }
            public Item[] Duplicates { get; internal set; }
            public FileType[] Types { get; internal set; }
            public string Root { get; internal set; }
            public Item[] MapFiles { get; internal set; }
        }
        public sealed class MapEntry
        {
            public string Name { get; internal set; }
            public string Path { get; internal set; }
            public long Bytes { get; internal set; }
            public bool IsFolder { get; internal set; }
            public string Size { get { return SizeText(Bytes); } }
        }
        public static MapEntry[] MapChildren(Report report, string directory, string extension)
        {
            if (report == null || report.MapFiles == null || String.IsNullOrEmpty(report.Root)) throw new ArgumentException("No scan report.");
            string root = report.Root.TrimEnd('\\') + "\\";
            string folder = Path.GetFullPath(directory).TrimEnd('\\') + "\\";
            if (!folder.StartsWith(root, StringComparison.OrdinalIgnoreCase)) throw new ArgumentException("Folder outside scanned root.");
            if (!String.IsNullOrEmpty(extension) && extension != "—" && (extension.Length > 255 || extension[0] != '.' || extension.IndexOfAny(new char[]{'\\','/',':'}) >= 0)) throw new ArgumentException("Invalid extension.");
            var groups = new Dictionary<string, MapEntry>(StringComparer.OrdinalIgnoreCase);
            foreach (Item item in report.MapFiles)
            {
                if (!item.FullName.StartsWith(folder, StringComparison.OrdinalIgnoreCase)) continue;
                string ext = Path.GetExtension(item.FullName);
                if (!String.IsNullOrEmpty(extension) && !String.Equals(extension == "—" ? "" : extension, ext, StringComparison.OrdinalIgnoreCase)) continue;
                string relative = item.FullName.Substring(folder.Length);
                int slash = relative.IndexOf('\\');
                string name = slash < 0 ? relative : relative.Substring(0, slash);
                if (name.Length == 0) continue;
                string full = Path.Combine(directory, name);
                MapEntry entry;
                if (!groups.TryGetValue(full, out entry)) { entry = new MapEntry { Name=name, Path=full, IsFolder=slash>=0 }; groups.Add(full, entry); }
                entry.Bytes = checked(entry.Bytes + item.Bytes);
            }
            return groups.Values.OrderByDescending(x => x.Bytes).ThenBy(x => x.Name, StringComparer.OrdinalIgnoreCase).ToArray();
        }
        public static string SizeText(long bytes)
        {
            if (bytes >= 1073741824) return (bytes / 1073741824.0).ToString("N2") + " GiB";
            if (bytes >= 1048576) return (bytes / 1048576.0).ToString("N2") + " MiB";
            if (bytes >= 1024) return (bytes / 1024.0).ToString("N1") + " KiB";
            return bytes.ToString("N0") + " B";
        }

        private readonly string root;
        private readonly long minimum;
        private readonly long budget;
        private readonly int limit;
        private int started;
        private volatile int visited, computed;
        private volatile bool cancelled;
        public int Visited { get { return visited; } }
        public int Computed { get { return computed; } }
        public void Cancel() { cancelled = true; }
        private void CheckCancel() { if (cancelled) throw new OperationCanceledException(); }

        public FileSurvey(string folder, long minimumBytes) : this(folder, minimumBytes, 100000, 20L * 1024 * 1024 * 1024) { }
        public FileSurvey(string folder, long minimumBytes, int visitLimit, long hashBudget)
        {
            if (minimumBytes < 1 || visitLimit < 1 || visitLimit > 100000 || hashBudget < 1 || hashBudget > 20L * 1024 * 1024 * 1024)
                throw new ArgumentOutOfRangeException();
            root = folder; minimum = minimumBytes; limit = visitLimit; budget = hashBudget;
        }
        public Task<Report> Start()
        {
            if (Interlocked.Exchange(ref started, 1) != 0) throw new InvalidOperationException("Scan already started.");
            return Task.Factory.StartNew<Report>(Scan, CancellationToken.None, TaskCreationOptions.LongRunning, TaskScheduler.Default);
        }
        private static bool Recoverable(Exception e)
        {
            return e is IOException || e is UnauthorizedAccessException || e is System.Security.SecurityException ||
                e is ArgumentException || e is NotSupportedException;
        }
        private static bool ReadInfo(SafeFileHandle h, out Info info)
        {
            info = new Info();
            return !h.IsInvalid && GetFileInformationByHandle(h, out info) &&
                (info.Attributes & (LocalResource.Skip | 0x10)) == 0 && info.Length >= 0;
        }
        private static bool Match(SafeFileHandle h, Item file)
        {
            Info i;
            return ReadInfo(h, out i) && i.Id == file.Id && i.Volume == file.Volume &&
                i.Stamp == file.Stamp && i.Length == file.Bytes;
        }
        private string Hash(Item file, byte[] buffer)
        {
            LocalResource.Check(file.FullName, false);
            using (SafeFileHandle h = CreateFile(file.FullName, 0x80000000, 1, IntPtr.Zero, 3, 0x08200000, IntPtr.Zero))
            {
                if (!Match(h, file)) return null;
                using (FileStream stream = new FileStream(h, FileAccess.Read, buffer.Length, false))
                using (SHA256 hash = SHA256.Create())
                {
                    long length = 0;
                    while (length < file.Bytes)
                    {
                        CheckCancel();
                        int n = stream.Read(buffer, 0, (int)Math.Min(buffer.Length, file.Bytes - length));
                        if (n <= 0) return null;
                        hash.TransformBlock(buffer, 0, n, buffer, 0);
                        length += n;
                    }
                    hash.TransformFinalBlock(buffer, 0, 0);
                    if (!Match(h, file)) return null;
                    return BitConverter.ToString(hash.Hash).Replace("-", "");
                }
            }
        }
        private Report Scan()
        {
            Stopwatch clock = Stopwatch.StartNew();
            CheckCancel();
            string selected = LocalResource.Check(root, true);
            Report report = new Report { MinimumBytes = minimum };
            List<Item> files = new List<Item>();
            HashSet<Tuple<uint, ulong>> references = new HashSet<Tuple<uint, ulong>>();
            Stack<string> pending = new Stack<string>();
            pending.Push(selected);
            while (pending.Count > 0 && !report.Limited)
            {
                CheckCancel();
                string path = pending.Pop();
                try
                {
                    LocalResource.Check(path, true);
                    report.Folders++;
                    foreach (string entry in Directory.EnumerateFileSystemEntries(path))
                    {
                        CheckCancel();
                        if (visited >= limit) { report.Limited = true; break; }
                        visited++;
                        try
                        {
                            FileAttributes attrs = File.GetAttributes(entry);
                            if (((uint)attrs & LocalResource.Skip) != 0) { report.Skipped++; continue; }
                            if ((attrs & FileAttributes.Directory) != 0) { pending.Push(entry); continue; }
                            Info info;
                            using (SafeFileHandle h = CreateFile(entry, 0, 7, IntPtr.Zero, 3, 0x00200000, IntPtr.Zero))
                            {
                                if (!ReadInfo(h, out info) || info.Id == 0) { report.Skipped++; continue; }
                            }
                            if (!references.Add(Tuple.Create(info.Volume, info.Id))) { report.HardLinks++; continue; }
                            files.Add(new Item { FullName = entry, Bytes = info.Length, Volume = info.Volume, Stamp = info.Stamp, Id = info.Id });
                            report.Bytes = checked(report.Bytes + info.Length);
                        }
                        catch (Exception ex) { if (!Recoverable(ex)) throw; report.Skipped++; }
                    }
                }
                catch (Exception ex)
                {
                    if (path == selected || !Recoverable(ex)) throw;
                    report.Skipped++;
                }
            }
            report.Files = files.Count;
            report.Root = selected;
            report.MapFiles = files.ToArray();
            report.Largest = files.OrderByDescending(x => x.Bytes).ThenBy(x => x.FullName, StringComparer.OrdinalIgnoreCase).Take(200).ToArray();
            report.Types = files.GroupBy(x => Path.GetExtension(x.FullName).ToLowerInvariant())
                .Select(g => new FileType { Extension = String.IsNullOrEmpty(g.Key) ? "—" : g.Key, Count = g.Count(), Bytes = g.Sum(f => f.Bytes) })
                .OrderByDescending(x => x.Bytes).ToArray();
            foreach (FileType type in report.Types)
                type.Percent = report.Bytes > 0 ? Math.Round(100.0 * type.Bytes / report.Bytes, 2) : 0;
            byte[] buffer = new byte[128 * 1024];
            long reserved = 0;
            var buckets = files.Where(x => x.Bytes >= minimum).GroupBy(x => x.Bytes)
                .Where(g => g.Count() > 1).OrderByDescending(g => g.Key);
            foreach (var group in buckets)
            {
                CheckCancel();
                if (group.Key > (budget - reserved) / 2) { report.Limited = true; continue; }
                foreach (Item file in group)
                {
                    CheckCancel();
                    if (file.Bytes > budget - reserved) { report.Limited = true; break; }
                    reserved += file.Bytes;
                    try { file.Digest = Hash(file, buffer); }
                    catch (Exception ex) { if (!Recoverable(ex)) throw; }
                    if (file.Digest == null) { report.Skipped++; continue; }
                    report.HashedBytes += file.Bytes;
                    computed++;
                }
            }
            report.Hashed = computed;
            List<Item> matches = new List<Item>();
            foreach (var group in files.Where(x => x.Digest != null).GroupBy(x => new { x.Bytes, x.Digest })
                                      .Where(g => g.Count() > 1).OrderByDescending(g => g.Key.Bytes * (g.Count() - 1L)))
            {
                CheckCancel();
                // Do not suggest a changed, removed or newly linked file based on stale metadata.
                List<Item> live = new List<Item>();
                foreach (Item file in group)
                {
                    CheckCancel();
                    try
                    {
                        LocalResource.Check(file.FullName, false);
                        using (SafeFileHandle h = CreateFile(file.FullName, 0, 7, IntPtr.Zero, 3, 0x00200000, IntPtr.Zero))
                        {
                            if (Match(h, file)) { live.Add(file); continue; }
                        }
                    }
                    catch (Exception ex) { if (!Recoverable(ex)) throw; }
                    report.Skipped++;
                }
                if (live.Count < 2) continue;
                report.Groups++;
                report.ExtraBytes += group.Key.Bytes * (live.Count - 1L);
                foreach (Item item in live) { item.Group = report.Groups; item.Copies = live.Count; matches.Add(item); }
            }
            CheckCancel();
            report.Duplicates = matches.ToArray();
            report.Milliseconds = clock.ElapsedMilliseconds;
            return report;
        }
    }

    public static class FileUsers
    {
        [StructLayout(LayoutKind.Sequential)]
        private struct ProcessId { public uint Pid; public System.Runtime.InteropServices.ComTypes.FILETIME Started; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct ProcessInfo
        {
            public ProcessId Process;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string Name;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 64)] public string Service;
            public uint Type, Status, Session;
            [MarshalAs(UnmanagedType.Bool)] public bool Restartable;
        }
        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
        private static extern int RmStartSession(out uint session, int flags, System.Text.StringBuilder key);
        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
        private static extern int RmRegisterResources(uint session, uint count, string[] paths, uint apps, IntPtr appList, uint services, IntPtr serviceNames);
        [DllImport("rstrtmgr.dll", CharSet = CharSet.Unicode)]
        private static extern int RmGetList(uint session, out uint needed, ref uint actual, [In, Out] ProcessInfo[] list, ref uint reasons);
        [DllImport("rstrtmgr.dll")]
        private static extern int RmEndSession(uint session);
        public sealed class Holder
        {
            public uint Pid { get; internal set; }
            public string Name { get; internal set; }
            public string Service { get; internal set; }
        }
        public sealed class Result
        {
            public Holder[] Users { get; internal set; }
            public uint RebootReasons { get; internal set; }
        }

        public static string CheckFile(string file) { return LocalResource.Check(file, false); }
        public static Task<Result> Query(string file)
        {
            return Task.Factory.StartNew<Result>(() => Inspect(file), CancellationToken.None, TaskCreationOptions.LongRunning, TaskScheduler.Default);
        }
        private static Result Inspect(string file)
        {
            string full = CheckFile(file);
            uint session;
            int err = RmStartSession(out session, 0, new System.Text.StringBuilder(33));
            if (err != 0) throw new Win32Exception(err);
            try
            {
                err = RmRegisterResources(session, 1, new[] {full}, 0, IntPtr.Zero, 0, IntPtr.Zero);
                if (err != 0) throw new Win32Exception(err);
                uint needed, count = 0, reasons = 0;
                ProcessInfo[] list = null;
                for (int attempt = 0; attempt < 5; attempt++)
                {
                    err = RmGetList(session, out needed, ref count, list, ref reasons);
                    if (err == 0)
                    {
                        List<Holder> users = new List<Holder>();
                        for (int i = 0; i < count; ++i)
                            users.Add(new Holder { Pid = list[i].Process.Pid, Name = list[i].Name, Service = list[i].Service });
                        return new Result { Users = users.ToArray(), RebootReasons = reasons };
                    }
                    if (err != 234 || needed == 0 || needed > 4096) throw new Win32Exception(err);
                    count = needed;
                    list = new ProcessInfo[count];
                }
                throw new Win32Exception(err);
            }
            finally { RmEndSession(session); }
        }
    }
}
