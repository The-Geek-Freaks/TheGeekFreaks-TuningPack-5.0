using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

// Both launchers use the same embedded fingerprint. Never run a helper chosen
// by release text, a settings file or an unverified active-version pointer.
internal static class AppUpdate
{
    internal static readonly string UserDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"TGF5");
    internal static readonly string Version = typeof(Launcher).Assembly.GetName().Version.ToString(3);
    static string Settings { get { return Path.Combine(UserDir,"settings.json"); } }
    internal static bool Candidate, Requested, Fallback;
    static FileStream lease;

    internal sealed class Target {
        public string path {get;set;}
        public string version {get;set;}
    }
    internal sealed class Offer {
        public string current {get;set;}
        public string version {get;set;}
        public string id {get;set;}
        public string commit {get;set;}
        public string de {get;set;}
        public string en {get;set;}
        public bool available {get;set;}
        public long size {get;set;}
        public string asset {get;set;}
    }
    internal sealed class Reply {
        public string code {get;set;}
        public string phase {get;set;}
        public long received {get;set;}
        public long total {get;set;}
        public Offer offer {get;set;}
        public Target target {get;set;}
    }

    static Dictionary<string,object> ReadSettings()
    {
        if(!File.Exists(Settings))return new Dictionary<string,object>();
        var info=new FileInfo(Settings);
        if((info.Attributes&FileAttributes.ReparsePoint)!=0 || info.Length>1048576)throw new IOException();
        var values=new JavaScriptSerializer().Deserialize<Dictionary<string,object>>(File.ReadAllText(Settings));
        if(values==null)throw new InvalidDataException();
        return values;
    }
    internal static bool Enabled {
        get {
            try {
                object value;
                return !ReadSettings().TryGetValue("autoCheckUpdates",out value) || (value is bool && (bool)value);
            } catch(Exception) { return false; }
        }
        set {
            var values=ReadSettings();
            values["autoCheckUpdates"]=value;
            string temp=Path.Combine(UserDir,Guid.NewGuid().ToString("N")+".prefs");
            try {
                File.WriteAllText(temp,new JavaScriptSerializer().Serialize(values),new UTF8Encoding(false));
                if(File.Exists(Settings))File.Replace(temp,Settings,null); else File.Move(temp,Settings);
            } finally { if(File.Exists(temp))File.Delete(temp); }
        }
    }

    // Every normal launcher, including the parent of an elevated tool, holds
    // a shared handle. Only the updater opens it exclusively, after confirmation.
    internal static void JoinSession()
    {
        if(lease!=null)return;
        if((Directory.CreateDirectory(UserDir).Attributes&FileAttributes.ReparsePoint)!=0)throw new IOException("TGF5 folder is a link.");
        string file=Path.Combine(UserDir,"session-5.lock");
        if(File.Exists(file) && (File.GetAttributes(file)&FileAttributes.ReparsePoint)!=0)throw new IOException("Invalid session file.");
        for(int i=0;;i++) {
            try { lease=new FileStream(file,FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.ReadWrite); return; }
            catch(IOException) { if(i>=49)throw; Thread.Sleep(100); }
        }
    }
    internal static void LeaveSession() { if(lease!=null)lease.Dispose(); lease=null; }

    internal static Reply Invoke(string command, CancellationToken token, IProgress<Reply> progress)
    {
        if(!Regex.IsMatch(command,@"\A(?:auto|check|resolve|(?:apply|later) [a-f0-9]{64})\z"))
            throw new InvalidDataException();
        string helper=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,@"src\core\TGF5.Update.exe");
        var info=new FileInfo(helper);
        if(!info.Exists || info.Length>32*1024*1024 || (info.Attributes&FileAttributes.ReparsePoint)!=0)
            return new Reply { code="helper" };
        using(var file=File.OpenRead(helper))
        using(var sha=SHA256.Create()) {
            if(BitConverter.ToString(sha.ComputeHash(file)).Replace("-","")!=TGF.UpdateStamp.Sha256)
                return new Reply { code="helper" };
            token.ThrowIfCancellationRequested();
            using(var child=Process.Start(new ProcessStartInfo(helper,command) {
                UseShellExecute=false, CreateNoWindow=true, WorkingDirectory=info.DirectoryName,
                RedirectStandardInput=true, RedirectStandardOutput=true, StandardOutputEncoding=Encoding.UTF8
            })) {
                if(child==null)throw new IOException();
                using(token.Register(delegate {try {child.StandardInput.Close();} catch(IOException){} catch(InvalidOperationException){} })) {
                    var json=new JavaScriptSerializer {MaxJsonLength=16384};
                    string line;
                    Reply final=null;
                    while((line=child.StandardOutput.ReadLine())!=null) {
                        var r=json.Deserialize<Reply>(line);
                        if(r==null||final!=null)throw new InvalidDataException();
                        if(r.code=="progress") { if(progress!=null)progress.Report(r); }
                        else final=r;
                    }
                    child.WaitForExit();
                    if(final==null || (final.code=="ok")!=(child.ExitCode==0))throw new InvalidDataException();
                    return final;
                }
            }
        }
    }

    internal static bool Redirect(string[] args, out int exitCode)
    {
        exitCode=0;
        Candidate=args.Length==1 && args[0]=="-update-child";
        Requested=args.Length==1 && String.Equals(args[0],"-AppUpdate",StringComparison.OrdinalIgnoreCase);
        if(Candidate)return false;
        JoinSession();
        if(new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator))return false;
        string folder=Path.Combine(UserDir,@"updates-v1\windows-amd64");
        if(!File.Exists(Path.Combine(folder,"active.json")) || args.Any(s=>s.IndexOfAny(new[]{'"','\r','\n'})>=0||s.EndsWith(@"\")))return false;
        if(args.Length>0 && Regex.IsMatch(args[0],@"^-(SelfTest|HostTest|NativeStatus)$",RegexOptions.IgnoreCase))return false;
        try {
            var r=Invoke("resolve",CancellationToken.None,null);
            if(r.code!="ok"){Fallback=true;return false;}
            if(r.target==null)return false;
            string path=Path.GetFullPath(r.target.path);
            Version v;
            if(!System.Version.TryParse(r.target.version,out v)||v<=new System.Version(Version)||
               !Regex.IsMatch(path,@"\A"+Regex.Escape(folder)+@"\\slot-[a-f0-9]{24}\\files\\TGF-Tuning-Pack-"+Regex.Escape(v.ToString())+@"\\TGF5\.exe\z",RegexOptions.IgnoreCase))
                throw new InvalidDataException();
            string forwarded=String.Join(" ",args.Select(s=>"\""+s+"\"").ToArray());
            using(var app=Process.Start(new ProcessStartInfo(path,forwarded){
                WorkingDirectory=Path.GetDirectoryName(path),UseShellExecute=false,CreateNoWindow=true})) {
                if(app==null)throw new IOException();
                LeaveSession();
                app.WaitForExit();
                exitCode=app.ExitCode;
                return true;
            }
        } catch(Exception) { Fallback=true;JoinSession();return false; }
    }

    internal static bool ConfirmStart()
    {
        if(!Console.IsInputRedirected || !Console.IsOutputRedirected)return false;
        Console.WriteLine("TGF_READY "+Version);
        Console.Out.Flush();
        if(Console.ReadLine()!="ACTIVATE")return false;
        Console.WriteLine("TGF_ACTIVE "+Version);
        Console.Out.Flush();
        JoinSession();
        return true;
    }
}

internal sealed partial class AppShell
{
    bool checkingRelease;
    readonly CancellationTokenSource updateLifetime=new CancellationTokenSource();

    void InitializeUpdates()
    {
        Find<Button>("AppUpdates").Click+=delegate { CheckRelease(false); };
        home.Closed+=delegate { updateLifetime.Cancel(); };
    }

    int ShowHome()
    {
        bool started=!AppUpdate.Candidate;
        if(!started)home.IsEnabled=false;
        EventHandler onShown=null;
        onShown=delegate {
            home.ContentRendered-=onShown;
            if(!started) {
                try { started=AppUpdate.ConfirmStart(); } catch(Exception) { started=false; }
                if(!started){home.Close();return;}
                home.IsEnabled=true;
                Find<TextBlock>("Status").Text=L("Update abgeschlossen · ","Update installed · ")+AppUpdate.Version;
                return;
            }
            if(AppUpdate.Fallback) Find<TextBlock>("Status").Text=L("Aktualisierung nicht lesbar. Die lokale Version läuft.","Update verification failed. Running the local version.");
            if(AppUpdate.Requested)CheckRelease(false);
            else if(AppUpdate.Enabled && !IsElevated())CheckRelease(true);
        };
        home.ContentRendered+=onShown;
        home.ShowDialog();
        return started?0:1;
    }

    string UpdateMessage(string code)
    {
        switch(code){
            case "network":return L("GitHub ist gerade nicht erreichbar. Deine Version läuft weiter.","GitHub is unavailable. You can keep using this version.");
            case "proof":return L("Signatur oder Release-Daten stimmen nicht. Nichts installiert.","The signature or release data did not match. Nothing installed.");
            case "package":return L("Das Paket war unvollständig oder verändert. Der bisherige Stand bleibt aktiv.","The package was incomplete or altered. Your current build remains active.");
            case "busy":return L("Schließe weitere TGF-Fenster und starte das Pack ohne Administratorrechte.","Close other TGF windows and run the pack without administrator rights.");
            case "changed":return L("Die Veröffentlichung hat sich geändert. Bitte erneut prüfen.","The release has changed. Check again.");
            case "cancelled":return L("Abgebrochen. Die bisherige Version bleibt aktiv.","Cancelled. The current version remains active.");
            case "start":return L("Der Neustart ist fehlgeschlagen. Die bisherige Version bleibt aktiv.","Restart failed. The current version remains active.");
            case "helper":return L("Der Update-Helfer fehlt oder wurde verändert. Bitte das vollständige Paket verwenden.","Update helper missing or altered. Use the complete package.");
            default:return L("Die Aktualisierung konnte nicht abgeschlossen werden. Bitte Speicherplatz und Schreibrechte prüfen.","Could not complete the update. Check free space and write permissions.");
        }
    }

    async void CheckRelease(bool automatic)
    {
        if(checkingRelease||busy||waitingChild||Top!=null||disposed)return;
        checkingRelease=true;
        var link=Find<Button>("AppUpdates");
        var status=Find<TextBlock>("Status");
        link.IsEnabled=false;
        if(!automatic)status.Text=L("Suche nach stabilen Versionen…","Checking stable releases…");
        try {
            var result=await Task.Run(()=>AppUpdate.Invoke(automatic?"auto":"check",updateLifetime.Token,null));
            if(disposed||!home.IsVisible)return;
            if(result.code!="ok"||result.offer==null){
                if(!automatic)status.Text=UpdateMessage(result.code);
                return;
            }
            var offer=result.offer;
            if(!offer.available) {
                if(!automatic)status.Text=L("Keine neuere stabile Version · ","No newer stable release · ")+AppUpdate.Version;
                return;
            }
            link.Content="↑ "+offer.version;
            if(!busy&&!waitingChild&&Top==null&&(!automatic||home.IsActive))ShowUpdate(offer);
        } catch(Exception) {
            if(!automatic&&!disposed)status.Text=UpdateMessage("helper");
        } finally { checkingRelease=false; if(!disposed)link.IsEnabled=!singleTool&&Top==null; }
    }

    void ShowUpdate(AppUpdate.Offer o)
    {
        if(!Regex.IsMatch(o.id??"", @"\A[a-f0-9]{64}\z")||o.current!=AppUpdate.Version||o.size<=0)throw new InvalidDataException();
        var dialog=new Window {Owner=home, Title=L("Programm aktualisieren","Update Tuning Pack"), Width=560,
            SizeToContent=SizeToContent.Height, MaxHeight=Math.Min(640,SystemParameters.WorkArea.Height),
            MaxWidth=SystemParameters.WorkArea.Width, WindowStartupLocation=WindowStartupLocation.CenterOwner,
            Background=Color("#15141B"), Foreground=Color("#FCFAFF"), ShowInTaskbar=false, ResizeMode=ResizeMode.NoResize};
        var stack=new StackPanel {Margin=new Thickness(26)};
        dialog.Content=new ScrollViewer {Content=stack,VerticalScrollBarVisibility=ScrollBarVisibility.Auto};
        stack.Children.Add(Label("TGF TUNING PACK   /   "+AppUpdate.Version,12,"#FF944B",true));
        var title=Label(L("Version ","Version ")+o.version+L(" ist verfügbar"," is available"),25,"#F7F5FF",true);
        title.Margin=new Thickness(0,6,0,14);
        stack.Children.Add(title);
        stack.Children.Add(Label(TgfLanguage.English?o.en:o.de,15,"#EBE8F7",false));
        var detail=Label("Windows x64   ·   "+(o.size/1048576.0).ToString("0.0")+" MiB   ·   "+L("Release-Signatur geprüft","Release signature verified")+"\n"+
             L("Nach der Prüfung startet TGF neu. Profile, Messungen und Sicherungen bleiben erhalten.","TGF restarts after verification. Profiles, results and backups stay in place."),13,"#CDCBD8",false);
        detail.Margin=new Thickness(0,14,0,16);
        stack.Children.Add(detail);
        var progress=new ProgressBar { Height=6, Maximum=100, Visibility=Visibility.Collapsed, Foreground=Color("#9B72FF") };
        AutomationProperties.SetName(progress,L("Updatefortschritt","Update progress"));
        stack.Children.Add(progress);
        var status=Label("",13,"#E1D2FF",false);
        status.Margin=new Thickness(0,7,0,13);
        AutomationProperties.SetLiveSetting(status,AutomationLiveSetting.Polite);
        stack.Children.Add(status);
        var row=new WrapPanel();
        var run=new Button { Content=L("Jetzt aktualisieren","Update now"), Padding=new Thickness(18,10,18,10), Foreground=Brushes.White, Background=Color("#6B35FF"), IsDefault=true, Margin=new Thickness(0,0,10,5) };
        var later=new Button { Content=L("Später","Later"), Padding=new Thickness(18,10,18,10), Background=Color("#342F43"), Foreground=Brushes.White,Margin=new Thickness(0,0,0,5) };
        AutomationProperties.SetAutomationId(run,"InstallUpdate");
        AutomationProperties.SetAutomationId(later,"DeferUpdate");
        row.Children.Add(run);row.Children.Add(later);stack.Children.Add(row);
        if(IsElevated()){run.IsEnabled=false;status.Text=UpdateMessage("busy");}
        CancellationTokenSource pending=null;
        bool activating=false,done=false;
        dialog.Closing+=delegate(object sender,System.ComponentModel.CancelEventArgs e){
            if(pending!=null){e.Cancel=true;if(!activating)pending.Cancel();}
        };
        later.Click+=async delegate {
            if(pending!=null){if(!activating)pending.Cancel();return;}
            later.IsEnabled=run.IsEnabled=false;
            try {
                var response=await Task.Run(()=>AppUpdate.Invoke("later "+o.id,CancellationToken.None,null));
                if(response.code!="ok")throw new IOException();
                Find<TextBlock>("Status").Text=L("Erinnerung für 24 Stunden pausiert.","Reminder paused for 24 hours.");
            } catch(Exception) {Find<TextBlock>("Status").Text=UpdateMessage("storage");}
            dialog.Close();
        };
        run.Click+=async delegate {
            if(pending!=null||busy||waitingChild||Top!=null||IsElevated())return;
            run.IsEnabled=false;
            later.Content=L("Abbrechen","Cancel");
            progress.IsIndeterminate=true;progress.Visibility=Visibility.Visible;
            status.Text=L("Version bestätigen…","Confirming release…");
            pending=new CancellationTokenSource();
            var token=pending.Token;
            var updates=new Progress<AppUpdate.Reply>(p=>{
                if(pending==null)return;
                progress.IsIndeterminate=p.phase!="download";
                progress.Value=p.total>0 ? Math.Min(100.0,100.0*p.received/p.total) : 0;
                if(p.phase=="start"){activating=true;later.IsEnabled=false;status.Text=L("Neues Fenster starten…","Starting the new window…");}
                else if(p.phase=="verify")status.Text=L("Dateien und Quellstand prüfen…","Verifying files and source revision…");
                else status.Text=L("Herunterladen · ","Downloading · ")+Math.Floor(progress.Value)+" %";
            });
            AppUpdate.LeaveSession();
            try {
                var r=await Task.Run(()=>AppUpdate.Invoke("apply "+o.id,token,updates));
                done=r.code=="ok";
                if(!done)status.Text=UpdateMessage(r.code);
            } catch(OperationCanceledException){status.Text=UpdateMessage("cancelled");}
              catch(Exception){status.Text=UpdateMessage("storage");}
            finally {
                pending.Dispose();pending=null;activating=false;
                progress.Visibility=Visibility.Collapsed;
                if(!done) {
                    try {AppUpdate.JoinSession();}
                    catch(Exception){status.Text=UpdateMessage("busy");dialog.Close();home.Close();}
                    run.IsEnabled=true; later.IsEnabled=true; later.Content=L("Später","Later");
                }
            }
            if(done)dialog.Close();
        };
        dialog.ShowDialog();
        if(done)home.Close();
    }
}
