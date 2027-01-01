using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Windows.Forms;

[assembly: AssemblyTitle("TheGeekFreaks Tuning Pack 5.0.2")]
[assembly: AssemblyProduct("TGF Tuning Pack 5.0.2")]
[assembly: AssemblyVersion("5.0.2.0")]
[assembly: AssemblyFileVersion("5.0.2.0")]

// A file in the target folder differs from this package: another issue of the pack is already there.
internal sealed class OtherIssueException : IOException
{
    public OtherIssueException(string message) : base(message) { }
}

internal static class Portable
{
    const string Folder = "TGF-Tuning-Pack-5.0.2";

    // Offers to rename the folder of the other issue, so this one can be unpacked next to the EXE. Nothing is deleted.
    static bool MoveOtherIssueAside(string root)
    {
        string aside = root + "-alt-" + DateTime.Now.ToString("yyyyMMdd-HHmmss");
        var answer = MessageBox.Show(
            "Neben dieser EXE liegt bereits eine andere Ausgabe des Tuning Packs:\n" + root + "\n\n" +
            "Diese Ausgabe entpacken und den bisherigen Ordner unter diesem Namen behalten?\n" + aside + "\n\n" +
            "Einstellungen, Sicherungen und eigene Profile liegen im Benutzerprofil und bleiben erhalten.\n\n" +
            "Install this build and keep the previous folder under the name shown above?",
            "TGF Tuning Pack", MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
        if (answer != DialogResult.Yes) return false;
        try { Directory.Move(root, aside); }
        catch (IOException ex) { throw new IOException("Der bisherige Programmordner ließ sich nicht umbenennen. Bitte das Tuning Pack schließen und die EXE erneut starten. " + ex.Message); }
        catch (UnauthorizedAccessException ex) { throw new IOException("Der bisherige Programmordner ließ sich nicht umbenennen. Bitte das Tuning Pack schließen und die EXE erneut starten. " + ex.Message); }
        return true;
    }

    static void CheckDirectory(string path)
    {
        if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
            throw new IOException("Verknüpfter Zielordner. Bitte die EXE in einem neuen Ordner starten.");
    }

    static bool ExtractOrVerify(string root, bool checkOnly = false)
    {
        string prefix = root + Path.DirectorySeparatorChar;
        bool complete = true;
        if (!checkOnly) Directory.CreateDirectory(root);
        CheckDirectory(root);
        using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("TGF5.zip"))
        using (var zip = new ZipArchive(stream, ZipArchiveMode.Read))
        using (var sha = SHA256.Create())
        {
            foreach (var entry in zip.Entries)
            {
                if (!entry.FullName.StartsWith(Folder + "/", StringComparison.Ordinal))
                    throw new InvalidDataException("Unerwartete Paketstruktur.");
                string relative = entry.FullName.Substring(Folder.Length + 1);
                string target = Path.GetFullPath(Path.Combine(root, relative));
                if (!target.StartsWith(prefix, StringComparison.OrdinalIgnoreCase) || relative.Contains(":"))
                    throw new InvalidDataException("Ungültiger Paketpfad.");
                string directory = root;
                foreach (string part in relative.Replace('\\','/').Split('/'))
                {
                    if (String.IsNullOrEmpty(part) || part == "." || part == "..")
                        throw new InvalidDataException("Ungültiger Eintrag.");
                    directory = Path.Combine(directory, part);
                    if (String.Equals(directory, target, StringComparison.OrdinalIgnoreCase)) break;
                    if (checkOnly && !Directory.Exists(directory)) break;
                    if (!checkOnly) Directory.CreateDirectory(directory);
                    CheckDirectory(directory);
                }
                if (!File.Exists(target))
                {
                    if (checkOnly) { complete = false; continue; }
                    using (var input = entry.Open())
                    using (var file = new FileStream(target, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                        input.CopyTo(file);
                }
                if ((File.GetAttributes(target) & FileAttributes.ReparsePoint) != 0)
                    throw new IOException("Verknüpfte Datei im Zielordner.");
                using (var input = entry.Open())
                using (var file = File.OpenRead(target))
                {
                    if (file.Length != entry.Length || !Equals(Convert.ToBase64String(sha.ComputeHash(input)), Convert.ToBase64String(sha.ComputeHash(file))))
                        throw new OtherIssueException("Die Datei " + relative + " weicht ab. Die vorhandene Datei bleibt erhalten. Bitte die EXE in einem neuen Ordner starten.");
                }
            }
        }
        return complete;
    }

    [STAThread]
    static int Main(string[] args)
    {
        bool test = args.Length == 1 && args[0].Equals("-SelfTest", StringComparison.OrdinalIgnoreCase);
        bool guide = args.Length == 1 && (args[0].Equals("-Guide", StringComparison.OrdinalIgnoreCase)
            || args[0].Equals("-BeginnerMode", StringComparison.OrdinalIgnoreCase));
        try
        {
            if (args.Length != 0 && !test && !guide) throw new ArgumentException("Für Befehlszeilenoptionen TGF5.exe im Programmordner verwenden.");
            string root = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, Folder);
            // Inspect the entire existing build before adding any missing files. Declining an
            // update must leave even a partially extracted older folder exactly as it was.
            bool ready = false;
            if (Directory.Exists(root))
            {
                try { ready = ExtractOrVerify(root, true); }
                catch (OtherIssueException)
                {
                    if (test) return 1;
                    if (!MoveOtherIssueAside(root)) return 0;
                }
            }
            if (!ready) ExtractOrVerify(root);
            var info = new ProcessStartInfo {
                FileName = Path.Combine(root, "TGF5.exe"),
                Arguments = test ? "-SelfTest" : guide ? "-Guide" : "",
                WorkingDirectory = root,
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using (var child = Process.Start(info)) {
                if (child == null) throw new IOException("Programmstart fehlgeschlagen.");
                child.WaitForExit();
                return child.ExitCode;
            }
        }
        catch (Exception ex)
        {
            if (!test) MessageBox.Show(ex.Message, "TGF Tuning Pack", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
