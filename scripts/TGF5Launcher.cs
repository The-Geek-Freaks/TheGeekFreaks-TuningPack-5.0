using System.Linq;
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Principal;
using System.Text.RegularExpressions;

[assembly: AssemblyTitle("TheGeekFreaks Tuning Pack")]
[assembly: AssemblyProduct("TGF Tuning Pack 5.0.2")]
[assembly: AssemblyVersion("5.0.2.0")]
[assembly: AssemblyFileVersion("5.0.2.0")]

internal static class Launcher
{
    // A clean Windows client defaults to Restricted when no scope has a policy.
    // Respect explicit process, account, computer and Group Policy settings.
    static void ConfigureLocalScriptHost()
    {
        if (!String.IsNullOrEmpty(Environment.GetEnvironmentVariable("PSExecutionPolicyPreference"))) return;
        using (var ps = System.Management.Automation.PowerShell.Create())
        {
            var policies = ps.AddCommand("Microsoft.PowerShell.Security\\Get-ExecutionPolicy")
                             .AddParameter("List").Invoke();
            if (ps.HadErrors || policies.Count != 5) return;
            foreach (var policy in policies)
            {
                var value = policy.Properties["ExecutionPolicy"];
                if (value == null || !String.Equals(Convert.ToString(value.Value), "Undefined", StringComparison.OrdinalIgnoreCase)) return;
            }
        }
        Environment.SetEnvironmentVariable("PSExecutionPolicyPreference", "RemoteSigned", EnvironmentVariableTarget.Process);
    }

    static ulong? Known(ulong value) { return value==UInt64.MaxValue ? (ulong?)null : value; }

    static int PrintNativeStatus(string root)
    {
        TGF.NativeEngine.Initialize(Path.Combine(root,"src","core"));
        var m=TGF.NativeEngine.Sample();
        var report=new {
            format="tgf-native-v1", version=TGF.NativeEngine.Version,
            engine="Rust", architecture="x64", sha256=TGF.NativeEngine.Fingerprint,
            logicalProcessors=Known(m[8]), uptimeMilliseconds=m[5], batteryPercent=Known(m[9]),
            physicalBytes=Known(m[3]), availableBytes=Known(m[4]), systemDiskFreeBytes=Known(m[6]),
            systemDiskTotalBytes=Known(m[7]),
            cpuTicks100ns=new { idle=m[0],kernelIncludingIdle=m[1],user=m[2] }
        };
        Console.WriteLine(new System.Web.Script.Serialization.JavaScriptSerializer().Serialize(report));
        return 0;
    }

    [STAThread]
    static int Main(string[] args)
    {
        try
        {
            string root = AppDomain.CurrentDomain.BaseDirectory;
            string file = Path.Combine(root, "src", "launcher.ps1");
            if (!File.Exists(file))
                throw new FileNotFoundException("Bitte das komplette ZIP entpacken. Es fehlt " + file);

            if(args.Length==5 && args[0]=="-FromHome" && args[1]=="-Mode" && args[2]=="GUI" && args[3]=="-Language" && (args[4]=="de"||args[4]=="en")){
                Environment.SetEnvironmentVariable("TGF5_CLASSIC_HANDOVER","1",EnvironmentVariableTarget.Process);
                args=args.Skip(1).ToArray();
            }
            int forwarded;
            if(AppUpdate.Redirect(args,out forwarded))return forwarded;
            if(AppUpdate.Candidate || AppUpdate.Requested)args=new string[0];
            if(Array.Exists(args,a=>a.Equals("-NativeStatus",StringComparison.OrdinalIgnoreCase))) {
                if(args.Length!=1) throw new ArgumentException("NativeStatus darf nicht mit anderen Aktionen kombiniert werden.");
                return PrintNativeStatus(root);
            }
            // The embedded PowerShell host otherwise inherits the legacy compiler's TLS defaults.
            // Keep certificate checks and let the Windows policy choose supported protocols.
            AppContext.SetSwitch("Switch.System.Net.DontEnableSchUseStrongCrypto", false);
            AppContext.SetSwitch("Switch.System.Net.DontEnableSystemDefaultTlsVersions", false);
            System.Net.ServicePointManager.SecurityProtocol = System.Net.SecurityProtocolType.SystemDefault;
            ConfigureLocalScriptHost();
            if(args.Length==2 && args[0].Equals("-Language",StringComparison.OrdinalIgnoreCase)){
                TgfLanguage.Select(args[1].ToLowerInvariant());
                args=new string[0];
            }
            TgfLanguage.Attach();
            if (args.Length == 0 || (args.Length == 1 && args[0].Equals("-SelfTest", StringComparison.OrdinalIgnoreCase)))
                return AppShell.Run(root, args.Length > 0);
            // On test machines, probe embedded tools. Include admin tools when already elevated.
            if(args.Length==1 && args[0].Equals("-HostTest",StringComparison.OrdinalIgnoreCase)) return AppShell.HostTest(root);
            if(args.Length==1 && (args[0].Equals("-BeginnerMode",StringComparison.OrdinalIgnoreCase) ||
                args[0].Equals("-Guide",StringComparison.OrdinalIgnoreCase))) return AppShell.OpenById(root,"Guided");
            if(args[0].Equals("-Hub",StringComparison.OrdinalIgnoreCase)){
                if(args.Length!=2 || !Regex.IsMatch(args[1],@"\A(system|cpu|dns|profile)\z"))return 2;
                return AppShell.OpenById(root,"Online",args[1]);
            }
            if(args[0].Equals("-SharedProfile",StringComparison.OrdinalIgnoreCase)){
                if(args.Length!=2 || !Regex.IsMatch(args[1],@"\A[a-f0-9]{32}\z"))return 2;
                return AppShell.OpenById(root,"Katalog",args[1]);
            }
            bool review=args[0].Equals("-ReviewTweak",StringComparison.OrdinalIgnoreCase);
            if(review || args[0].Equals("-WinUtilAction",StringComparison.OrdinalIgnoreCase)){
                if(args.Length!=2 || !Regex.IsMatch(args[1],review ? @"\ATGF-[A-Z0-9-]{1,100}\z" : @"\AWPF[A-Za-z0-9._+-]{1,140}\z"))return 2;
                if(!new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator)){
                    using(var child=Process.Start(new ProcessStartInfo(Path.Combine(root,"TGF5.exe"),(review?"-ReviewTweak ":"-WinUtilAction ")+args[1]){
                        UseShellExecute=true,Verb="runas",WorkingDirectory=root,WindowStyle=ProcessWindowStyle.Hidden
                    })){if(child==null)return 1;child.WaitForExit();return child.ExitCode;}
                }
                return AppShell.OpenById(root,review?"ReviewLab":"WinUtil",args[1]);
            }
            if(args[0].Equals("-OpenPlan",StringComparison.OrdinalIgnoreCase)){
                if(args.Length!=2)throw new ArgumentException("Plandatei angeben.");
                string planPath=Path.GetFullPath(args[1]);
                if(!Regex.IsMatch(planPath,@"\A[A-Za-z]:\\[^:]+\.json\z",RegexOptions.IgnoreCase) ||
                  planPath.IndexOfAny(new[]{'"','\r','\n'})>=0 || !File.Exists(planPath) ||
                  (File.GetAttributes(planPath)&FileAttributes.ReparsePoint)!=0 || new FileInfo(planPath).Length>1048576)
                    throw new ArgumentException("Bitte eine lokale JSON-Datei bis 1 MiB wählen.");
                if(!new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator)){
                    using(var child=Process.Start(new ProcessStartInfo(Path.Combine(root,"TGF5.exe"),"-OpenPlan \""+planPath+"\""){
                        UseShellExecute=true,Verb="runas",WorkingDirectory=root,WindowStyle=ProcessWindowStyle.Hidden
                    })){if(child==null)throw new IOException("Vorschau nicht gestartet.");child.WaitForExit();return child.ExitCode;}
                }
                return AppShell.OpenById(root,"Setup",planPath);
            }
            if(args[0].Equals("-GuideCommit",StringComparison.OrdinalIgnoreCase)){
                if((args.Length!=5 && args.Length!=6) || !Regex.IsMatch(args[1],@"\AEasy[A-Za-z]{2,40}\z") ||
                   !Regex.IsMatch(args[2],@"\ATGF-[A-Za-z0-9_-]{1,120}(,TGF-[A-Za-z0-9_-]{1,120}){0,7}\z") ||
                   !Regex.IsMatch(args[3],@"\AS-[0-9-]{3,170}\z") || !Regex.IsMatch(args[4],@"\A[0-9A-F]{64}\z") ||
                   (args.Length==6 && !Regex.IsMatch(args[5],@"\AGuide\.Easy[A-Za-z]{2,40}\.[a-f0-9]{32}\z"))) return 2;
                if(!new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator))return 7;
                if(WindowsIdentity.GetCurrent().User.Value!=args[3])return 7;
                var worker=Path.Combine(root,@"src\core\GuideWorker.ps1");
                var start=new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe")){
                    Arguments="-NoLogo -NoProfile -NonInteractive -STA -File \""+worker+"\" -Preset "+args[1]+" -Selection "+args[2]+" -Account "+args[3]+" -Digest "+args[4]+(args.Length==6?" -Previous "+args[5]:""),
                    UseShellExecute=false,CreateNoWindow=true,WorkingDirectory=root};
                using(var child=Process.Start(start)){if(child==null)return 3;child.WaitForExit();return child.ExitCode;}
            }
            bool dnsUndo=args.Length==1 && args[0].Equals("-DnsUndo",StringComparison.OrdinalIgnoreCase);
            if(dnsUndo || args[0].Equals("-DnsApply",StringComparison.OrdinalIgnoreCase)){
                // One-shot of the DNS window: set one catalog provider on the adapter or restore the saved setting.
                // The worker checks the key again and reports through its exit code.
                if(!dnsUndo && (args.Length!=3 || !Regex.IsMatch(args[2],@"\A[0-9A-F]{64}\z") || !Regex.IsMatch(args[1],@"\A[A-Za-z][A-Za-z0-9]{1,39}\z")))return 2;
                if(!new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator)){
                    using(var child=Process.Start(new ProcessStartInfo(Path.Combine(root,"TGF5.exe"),dnsUndo?"-DnsUndo":"-DnsApply "+args[1]+" "+args[2]){
                        UseShellExecute=true,Verb="runas",WorkingDirectory=root,WindowStyle=ProcessWindowStyle.Hidden
                    })){if(child==null)return 4;child.WaitForExit();return child.ExitCode;}
                }
                var dnsStart=new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe")){
                    Arguments="-NoLogo -NoProfile -NonInteractive -File \""+Path.Combine(root,@"src\core\DnsApplyWorker.ps1")+"\" "+(dnsUndo?"-Undo":"-Provider "+args[1]+" -PreviewId "+args[2]),
                    UseShellExecute=false,CreateNoWindow=true,WorkingDirectory=root};
                using(var child=Process.Start(dnsStart)){if(child==null)return 4;child.WaitForExit();return child.ExitCode;}
            }
            if ((args.Length==2 || args.Length==4) && args[0].Equals("-Tool",StringComparison.OrdinalIgnoreCase)) {
                // -At carries the place of the start window, so an elevated tool appears where the overview was.
                if(args.Length==4 && (!args[2].Equals("-At",StringComparison.OrdinalIgnoreCase) ||
                    !Regex.IsMatch(args[3],@"\A-?\d{1,6},-?\d{1,6},\d{2,6},\d{2,6},[01]\z")))return 2;
                return AppShell.OpenById(root,args[1],null,args.Length==4?args[3]:null);
            }
            if (args[0].Equals("-PlanPath",StringComparison.OrdinalIgnoreCase)) {
                if(args.Length<2)throw new ArgumentException("Plandatei fehlt.");
                bool apply=args.Length==5 && args[2].Equals("-ApplyPlan",StringComparison.OrdinalIgnoreCase) &&
                    args[3].Equals("-ExpectedHash",StringComparison.OrdinalIgnoreCase) && Regex.IsMatch(args[4],@"\A[0-9a-fA-F]{64}\z");
                if(!apply && args.Length!=2)throw new ArgumentException("Erwartet: -PlanPath datei.json [-ApplyPlan -ExpectedHash SHA256]");
                var plan=Path.GetFullPath(args[1]);
                if(!Regex.IsMatch(plan,@"\A[A-Za-z]:\\[^:]+\.json\z",RegexOptions.IgnoreCase) || plan.IndexOfAny(new[]{'"','\r','\n'})>=0 || !File.Exists(plan))
                    throw new ArgumentException("Lokale JSON-Datei fehlt.");
                if(apply&&!new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator))
                    throw new InvalidOperationException("Anwendung benötigt eine bereits erhöhte Konsole.");
                var runner=new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe")) {
                    Arguments="-NoLogo -NoProfile -NonInteractive -STA -File \""+file+"\" -PlanPath \""+plan+"\""+(apply?" -ApplyPlan -ExpectedHash "+args[4]:""),
                    UseShellExecute=false, WorkingDirectory=root
                };
                using (var child=Process.Start(runner)) {
                    if(child==null)throw new IOException("Setup konnte nicht gestartet werden.");
                    child.WaitForExit();return child.ExitCode;
                }
            }
            if(Array.Exists(args,v=>Regex.IsMatch(v,@"^-(PlanPath|ApplyPlan|ExpectedHash)$",RegexOptions.IgnoreCase)))
                throw new ArgumentException("PlanPath muss zuerst angegeben werden.");
            bool preview = false;
            foreach (string value in args)
            {
                // All supported switches, language codes and bundled profile IDs are single tokens.
                if (!Regex.IsMatch(value, @"\A[A-Za-z0-9_.,:-]+\z"))
                    throw new ArgumentException("Ungueltiger Parameter. Beispiel: TGF5.exe -Preview -Profile GamingLight");
                if (Regex.IsMatch(value, @"^-(Preview|DryRun|CheckCatalog|Json|Profile|Inspect|SelfTest|Diagnostics|DnsBenchmark|NetworkTest|Benchmark|Compare)$", RegexOptions.IgnoreCase))
                    preview = true;
            }
            if (args.Length>0 && !args.Any(v=>v.Equals("-Language",StringComparison.OrdinalIgnoreCase))
                && !preview && args.Any(v=>v.Equals("-Mode",StringComparison.OrdinalIgnoreCase)))
                args=args.Concat(new string[]{"-Language",TgfLanguage.Code}).ToArray();
            var user = new WindowsPrincipal(WindowsIdentity.GetCurrent());
            bool elevate = !preview && !user.IsInRole(WindowsBuiltInRole.Administrator);
            var info = new ProcessStartInfo {
                FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
                Arguments = "-NoLogo -NoProfile -STA -File \"" + file + "\" " + String.Join(" ", args),
                WorkingDirectory = root,
                UseShellExecute = elevate
            };
            if (elevate) info.Verb = "runas";
            if (args.Length == 0 || Array.Exists(args, v => Regex.IsMatch(v, @"^-(Inspect|Selection|UndoSelection)$", RegexOptions.IgnoreCase))) {
                info.WindowStyle = ProcessWindowStyle.Hidden;
                info.CreateNoWindow = !elevate;
            }
            using (var child = Process.Start(info)) {
                if (child == null) throw new InvalidOperationException("PowerShell konnte nicht gestartet werden.");
                child.WaitForExit();
                return child.ExitCode;
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine(ex.ToString());
            if (args.Length == 0 || (args.Length > 0 && Regex.IsMatch(args[0],@"^-(Tool|BeginnerMode|Guide|Hub|SharedProfile|OpenPlan|WinUtilAction|ReviewTweak)$",RegexOptions.IgnoreCase)))
                System.Windows.MessageBox.Show(ex.Message, "TGF Tuning Pack 5.0.2");
            return 1;
        }
        finally { AppUpdate.LeaveSession(); }
    }
}
