using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Threading;

// Tool views call TgfToolHost.Show(window) where they used to call window.ShowDialog().
// With a visible start window the tool appears inside it; everywhere else this is a plain dialog.
public static class TgfToolHost
{
    internal static AppShell Shell;

    public static bool? Show(Window tool)
    {
        if(tool==null)throw new ArgumentNullException("tool");
        var shell=Shell;
        if(shell==null || !shell.CanHost(tool))return tool.ShowDialog();
        return shell.Host(tool);
    }
}

internal sealed partial class AppShell
{
    // The tool's own window stays alive as an invisible 1 × 1 dialog. Loaded, Closing, Closed, DialogResult
    // and ownership of message boxes and file dialogs therefore behave exactly as before; only the content moves.
    sealed class HostedTool
    {
        public Window Carrier;
        public Border Frame;
        public HwndSourceHook Hook;
        public bool Closed;
        public double ShellMinWidth, ShellMinHeight;
    }

    readonly List<HostedTool> hosted=new List<HostedTool>();
    readonly string settingsPath=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"TGF5","shell-settings.json");
    ResourceDictionary toolPalette;
    FrameworkElement settingsPage;
    bool embedTools=true, singleTool, waitingChild, testing;
    string pendingTitle, lastError;

    [DllImport("user32.dll")] static extern bool EnableWindow(IntPtr hwnd,bool enable);
    [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr hwnd);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr hwnd,int command);

    static bool IsElevated() { return new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator); }
    HostedTool Top { get { return hosted.Count>0 ? hosted[hosted.Count-1] : null; } }

    void ReadShellSettings()
    {
        try {
            var file=new FileInfo(settingsPath);
            if(!file.Exists || file.Length>4096 || (file.Attributes & FileAttributes.ReparsePoint)!=0)return;
            var data=new JavaScriptSerializer().Deserialize<Dictionary<string,object>>(File.ReadAllText(settingsPath));
            object value;
            if(data!=null && data.TryGetValue("embedTools",out value) && value is bool)embedTools=(bool)value;
        }
        // An unreadable settings file means defaults, never a start-up failure.
        catch(IOException) {} catch(UnauthorizedAccessException) {} catch(ArgumentException) {} catch(InvalidOperationException) {}
    }

    void WriteShellSettings()
    {
        string tmp=settingsPath+"."+Guid.NewGuid().ToString("N")+".tmp";
        try {
            var dir=Directory.CreateDirectory(Path.GetDirectoryName(settingsPath));
            if((dir.Attributes & FileAttributes.ReparsePoint)!=0)throw new IOException(L("Verknüpfter Zielordner für Einstellungen.","Settings folder is a link."));
            File.WriteAllText(tmp,new JavaScriptSerializer().Serialize(new Dictionary<string,object>{{"embedTools",embedTools}}));
            if(File.Exists(settingsPath)) {
                if((File.GetAttributes(settingsPath)&FileAttributes.ReparsePoint)!=0)throw new IOException(L("Verknüpfte Einstellungsdatei.","Settings file is a link."));
                File.Replace(tmp,settingsPath,null);
            } else File.Move(tmp,settingsPath);
        } finally { if(File.Exists(tmp))File.Delete(tmp); }
    }

    void InitHost()
    {
        ReadShellSettings();
        TgfToolHost.Shell=this;
        Find<Button>("ToolBack").Click+=delegate { GoBack(); };
        Find<Button>("Settings").Click+=delegate { OpenSettings(); };
        home.LocationChanged+=delegate { PlaceCarriers(); };
        home.SizeChanged+=delegate { PlaceCarriers(); };
        home.StateChanged+=delegate { PlaceCarriers(); };
        // Closing the start window closes the open tools first, innermost first. A tool may refuse while it is busy.
        home.Closing+=delegate(object sender,CancelEventArgs e) {
            foreach(var entry in hosted.AsEnumerable().Reverse().ToArray()) {
                if(entry.Closed)continue;
                entry.Carrier.Close();
                if(!entry.Closed) { e.Cancel=true; return; }
            }
        };
        home.Closed+=delegate { if(TgfToolHost.Shell==this)TgfToolHost.Shell=null; };
    }

    internal bool CanHost(Window tool)
    {
        if(!embedTools || disposed || SystemParameters.HighContrast || hosted.Count>=4)return false;
        if(tool==home || tool.IsVisible || tool.Dispatcher!=home.Dispatcher)return false;
        if(!home.IsVisible || home.WindowState==WindowState.Minimized)return false;
        if(!(tool.Content is UIElement))return false;
        if(tool.ResizeMode==ResizeMode.NoResize || tool.SizeToContent!=SizeToContent.Manual)return false;
        // Same rule as the dialog styling: only the dark TGF tool windows.
        var bg=tool.Background as SolidColorBrush;
        return bg!=null && bg.Color.R<=65 && bg.Color.G<=65 && bg.Color.B<=80;
    }

    static void Follow(FrameworkElement target,DependencyProperty property,Window source,string path)
    {
        BindingOperations.SetBinding(target,property,new Binding(path) { Source=source, Mode=BindingMode.OneWay });
    }

    internal bool? Host(Window tool)
    {
        var content=(UIElement)tool.Content;
        var item=new HostedTool { Carrier=tool, ShellMinWidth=home.MinWidth, ShellMinHeight=home.MinHeight };
        double wantWidth=tool.MinWidth, wantHeight=tool.MinHeight;
        IntPtr shellHandle=new WindowInteropHelper(home).Handle;

        // The carrier turns transparent, so the usual styling at Loaded skips it. Apply the shared palette here.
        UsePalette(tool,toolPalette,false);
        var frame=new Border { Background=tool.Background, Resources=tool.Resources, UseLayoutRounding=true, Focusable=false };
        item.Frame=frame;
        // Everything the content used to inherit from its window keeps following that window.
        Follow(frame,TextElement.ForegroundProperty,tool,"Foreground");
        Follow(frame,TextElement.FontFamilyProperty,tool,"FontFamily");
        Follow(frame,TextElement.FontSizeProperty,tool,"FontSize");
        Follow(frame,TextElement.FontWeightProperty,tool,"FontWeight");
        Follow(frame,TextElement.FontStyleProperty,tool,"FontStyle");
        Follow(frame,TextElement.FontStretchProperty,tool,"FontStretch");
        Follow(frame,FrameworkElement.LanguageProperty,tool,"Language");
        Follow(frame,FrameworkElement.DataContextProperty,tool,"DataContext");
        Follow(frame,FrameworkElement.FlowDirectionProperty,tool,"FlowDirection");
        Follow(frame,FrameworkElement.CursorProperty,tool,"Cursor");
        Follow(frame,UIElement.IsEnabledProperty,tool,"IsEnabled");
        var scope=NameScope.GetNameScope(tool);
        if(scope!=null)NameScope.SetNameScope(frame,scope);
        tool.Content=null;
        // Below its design minimum a tool scrolls inside the frame instead of squeezing its lists to nothing.
        // The box follows the visible area, so star-sized rows keep filling it; the minimum wins when the area is smaller.
        var box=new Grid { MinWidth=Math.Max(0,Finite(wantWidth)-16), MinHeight=Math.Max(0,Finite(wantHeight)-39) };
        box.Children.Add(content);
        var scroll=new ScrollViewer { Content=box, Focusable=false, IsTabStop=false,
            VerticalScrollBarVisibility=ScrollBarVisibility.Auto, HorizontalScrollBarVisibility=ScrollBarVisibility.Auto };
        BindingOperations.SetBinding(box,FrameworkElement.WidthProperty,new Binding("ViewportWidth") { Source=scroll, Mode=BindingMode.OneWay });
        BindingOperations.SetBinding(box,FrameworkElement.HeightProperty,new Binding("ViewportHeight") { Source=scroll, Mode=BindingMode.OneWay });
        frame.Child=scroll;

        tool.WindowStyle=WindowStyle.None;
        tool.AllowsTransparency=true;
        tool.Background=Brushes.Transparent;
        tool.ShowInTaskbar=false;
        tool.ShowActivated=false;
        tool.ResizeMode=ResizeMode.NoResize;
        tool.SizeToContent=SizeToContent.Manual;
        tool.MinWidth=0; tool.MinHeight=0; tool.Width=1; tool.Height=1;
        tool.WindowStartupLocation=WindowStartupLocation.Manual;
        if(tool.Owner==null)tool.Owner=Top!=null ? Top.Carrier : home;

        tool.SourceInitialized+=delegate {
            // ShowDialog has just disabled every window of this thread. The start window shows the tool, so it stays usable.
            EnableWindow(shellHandle,true);
            var source=HwndSource.FromHwnd(new WindowInteropHelper(tool).Handle);
            if(source==null)return;
            // A message box or file dialog owned by the invisible carrier disables only the carrier. Mirror that state.
            item.Hook=delegate(IntPtr hwnd,int message,IntPtr wParam,IntPtr lParam,ref bool handled) {
                if(message==0x000A && Top==item && !disposed)EnableWindow(shellHandle,wParam!=IntPtr.Zero);
                return IntPtr.Zero;
            };
            source.AddHook(item.Hook);
        };
        // After one of its dialogs closes, Windows activates the carrier. Keyboard input belongs to the start window.
        tool.Activated+=delegate { if(!item.Closed && Top==item && !disposed && home.IsVisible)home.Activate(); };
        tool.Closed+=delegate { item.Closed=true; };
        // Shortcuts a tool registered on its window keep working.
        KeyEventHandler keys=delegate(object sender,KeyEventArgs e) {
            if(e.Handled || item.Closed)return;
            var copy=new KeyEventArgs(e.KeyboardDevice,e.InputSource,e.Timestamp,e.Key) { RoutedEvent=e.RoutedEvent };
            tool.RaiseEvent(copy);
            if(copy.Handled)e.Handled=true;
        };
        frame.PreviewKeyDown+=keys; frame.PreviewKeyUp+=keys; frame.KeyDown+=keys; frame.KeyUp+=keys;

        hosted.Add(item);
        FitShell(wantWidth,wantHeight);
        PlaceCarrier(tool);
        UpdateHostChrome();
        Find<TextBlock>("Status").Text=L("Alt+Pfeil links führt zurück","Alt+Left goes back");
        home.Dispatcher.BeginInvoke(DispatcherPriority.Input,new Action(delegate {
            if(!item.Closed && Top==item)content.MoveFocus(new TraversalRequest(FocusNavigationDirection.First));
        }));
        try { return tool.ShowDialog(); }
        finally {
            item.Closed=true;
            hosted.Remove(item);
            frame.PreviewKeyDown-=keys; frame.PreviewKeyUp-=keys; frame.KeyDown-=keys; frame.KeyUp-=keys;
            frame.Child=null;
            scroll.Content=null;
            box.Children.Clear();
            BindingOperations.ClearAllBindings(box);
            BindingOperations.ClearAllBindings(frame);
            frame.ClearValue(NameScope.NameScopeProperty);
            if(!disposed) {
                home.MinWidth=item.ShellMinWidth; home.MinHeight=item.ShellMinHeight;
                UpdateHostChrome();
                EnableWindow(shellHandle,true);
                if(home.IsVisible)home.Activate();
            }
        }
    }

    static double Finite(double value) { return double.IsNaN(value) || double.IsInfinity(value) ? 0 : value; }

    // Grows the start window when a tool needs more room than it has. It never shrinks or moves it.
    void FitShell(double minWidth,double minHeight)
    {
        var area=SystemParameters.WorkArea;
        double width=Math.Min(area.Width,Finite(minWidth)+32);
        double height=Math.Min(area.Height,Finite(minHeight)+150);
        if(width>home.MinWidth)home.MinWidth=width;
        if(height>home.MinHeight)home.MinHeight=height;
        if(home.WindowState!=WindowState.Normal)return;
        if(home.ActualWidth<width)home.Width=width;
        if(home.ActualHeight<height)home.Height=height;
    }

    // Dialogs of a tool center on their owner. The invisible owner sits in the middle of the start window.
    void PlaceCarrier(Window carrier)
    {
        try {
            var source=PresentationSource.FromVisual(home);
            if(source==null || source.CompositionTarget==null)return;
            var point=home.PointToScreen(new Point(home.ActualWidth/2,home.ActualHeight/2));
            point=source.CompositionTarget.TransformFromDevice.Transform(point);
            carrier.Left=point.X; carrier.Top=point.Y;
        } catch(InvalidOperationException) { /* window not connected to a screen yet; the next move or resize places it */ }
    }
    void PlaceCarriers() { foreach(var entry in hosted)if(!entry.Closed)PlaceCarrier(entry.Carrier); }

    void GoBack()
    {
        if(Top!=null) { Top.Carrier.Close(); return; }
        if(settingsPage!=null) { settingsPage=null; UpdateHostChrome(); return; }
        if(singleTool)home.Close();
    }

    void UpdateHostChrome()
    {
        var top=Top;
        bool page=top!=null || settingsPage!=null || singleTool;
        Find<Grid>("ToolPanel").Visibility=page ? Visibility.Visible : Visibility.Collapsed;
        Find<DockPanel>("NavRow").Visibility=page ? Visibility.Collapsed : Visibility.Visible;
        Find<ScrollViewer>("Scroller").Visibility=page ? Visibility.Collapsed : Visibility.Visible;
        foreach(var name in new[]{"Pro","Settings","Guide","Language","AppUpdates"})Find<Button>(name).IsEnabled=!page;
        Find<Border>("SearchBox").IsEnabled=!page;
        var title=Find<TextBlock>("ToolTitle");
        BindingOperations.ClearBinding(title,TextBlock.TextProperty);
        var host=Find<ContentControl>("ToolHost");
        if(top!=null) {
            host.Content=top.Frame;
            BindingOperations.SetBinding(title,TextBlock.TextProperty,new Binding("Title") { Source=top.Carrier, Mode=BindingMode.OneWay });
        } else if(settingsPage!=null) {
            host.Content=settingsPage;
            title.Text=L("Einstellungen","Settings");
        } else {
            host.Content=null;
            title.Text=singleTool ? (pendingTitle ?? "") : "";
        }
        var back=Find<Button>("ToolBack");
        bool leaves=singleTool && hosted.Count<=1;
        back.Content=leaves ? L("✕   Schließen","✕   Close") : hosted.Count>1 ? L("←   Zurück","←   Back") : L("←   Übersicht","←   Overview");
        back.ToolTip=leaves ? L("Werkzeug schließen","Close tool") : L("Zurück · Alt+Pfeil links","Back · Alt+Left");
        System.Windows.Automation.AutomationProperties.SetName(back,leaves ? L("Schließen","Close") : L("Zurück","Back"));
        if(!page)Find<TextBlock>("Status").Text=L("Bereit · Strg+F zum Suchen · Strg+D für Favoriten","Ready · Ctrl+F to search · Ctrl+D for favorites");
    }

    // ---- Settings ---------------------------------------------------------------------------------------

    void OpenSettings()
    {
        if(busy || waitingChild || Top!=null)return;
        settingsPage=BuildSettings();
        UpdateHostChrome();
    }

    FrameworkElement BuildSettings()
    {
        var panel=new StackPanel { Margin=new Thickness(28,18,28,24), MaxWidth=860, HorizontalAlignment=HorizontalAlignment.Left };
        Func<string,TextBlock> section=delegate(string text) {
            var label=Label(text,12,"#FF893E",true);
            label.FontWeight=FontWeights.ExtraBold;
            label.Margin=new Thickness(0,18,0,8);
            return label;
        };
        Func<string,string,Brush,Button> action=delegate(string text,string tip,Brush background) {
            var button=new Button { Content=text, ToolTip=tip, Margin=new Thickness(0,0,8,8), Padding=new Thickness(14,9,14,9), Background=background, HorizontalContentAlignment=HorizontalAlignment.Center };
            System.Windows.Automation.AutomationProperties.SetName(button,text);
            return button;
        };
        var normal=Color("#262530"); var chosen=Color("#6B35FF");

        panel.Children.Add(section(L("SPRACHE","LANGUAGE")));
        var languages=new WrapPanel();
        foreach(var code in new[]{"de","en"}) {
            string target=code;
            var button=action(code=="de" ? "Deutsch" : "English",L("Sprache der Oberfläche","Interface language"),TgfLanguage.Code==code ? chosen : normal);
            button.Click+=delegate {
                try { TgfLanguage.Select(target); UpdateLanguage(); settingsPage=BuildSettings(); UpdateHostChrome(); }
                catch(Exception ex) { ShowError(ex); }
            };
            languages.Children.Add(button);
        }
        panel.Children.Add(languages);

        panel.Children.Add(section(L("PROGRAMMUPDATES","APPLICATION UPDATES")));
        var release=action(L("Nach Updates suchen","Check for updates"),L("Stabile GitHub-Version prüfen","Check the stable GitHub release"),normal);
        release.Click+=delegate { CheckRelease(false); };
        panel.Children.Add(release);
        var check=new CheckBox { IsChecked=AppUpdate.Enabled, Content=Label(L("Beim Start automatisch prüfen (alle 12 Stunden). Installation nur mit Zustimmung.","Check automatically at startup (every 12 hours). Ask before installing."),13,"#CDCBD8",false), Foreground=Brushes.White };
        check.Click+=delegate {
            try { AppUpdate.Enabled=check.IsChecked==true; }
            catch(Exception ex){check.IsChecked=AppUpdate.Enabled;ShowError(ex);}
        };
        panel.Children.Add(check);
        panel.Children.Add(section(L("WERKZEUGE ÖFFNEN","OPENING TOOLS")));
        var modes=new StackPanel();
        Action<bool,string,string> mode=delegate(bool value,string title,string detail) {
            var text=new StackPanel();
            var head=Label(title,14,"#FFFFFF",true);
            text.Children.Add(head);
            var note=Label(detail,12,"#CDCBD8",false);
            note.Margin=new Thickness(0,2,0,0);
            text.Children.Add(note);
            var choice=new RadioButton { GroupName="TgfToolMode", Content=text, IsChecked=embedTools==value, Margin=new Thickness(0,0,0,10), Foreground=Color("#F4F6FF") };
            System.Windows.Automation.AutomationProperties.SetName(choice,title);
            choice.Checked+=delegate {
                if(embedTools==value)return;
                bool before=embedTools;
                embedTools=value;
                try { WriteShellSettings(); }
                catch(Exception ex) { embedTools=before; ShowError(ex); settingsPage=BuildSettings(); UpdateHostChrome(); }
            };
            modes.Children.Add(choice);
        };
        mode(true,L("Im Hauptfenster (empfohlen)","In the main window (recommended)"),
            L("Ein Werkzeug ersetzt die Übersicht. „← Übersicht“ oder Alt+Pfeil links führt zurück. Werkzeuge mit Administratorrechten öffnen sich nach der Windows-Abfrage an derselben Stelle.",
              "A tool replaces the overview. “← Overview” or Alt+Left returns. Tools that need administrator rights open in the same place after the Windows prompt."));
        mode(false,L("In eigenen Fenstern","In separate windows"),
            L("Jedes Werkzeug öffnet ein eigenes Fenster über der Übersicht, wie in früheren Ausgaben.","Each tool opens its own window above the overview, as in earlier releases."));
        panel.Children.Add(modes);

        panel.Children.Add(section(L("DATEIEN & HILFE","FILES & HELP")));
        var links=new WrapPanel();
        var builder=action(L("Offline-Konfigurator","Offline configurator"),
            L("Plan direkt in TGF erstellen und prüfen.","Create and review a plan inside TGF."),normal);
        builder.Click+=delegate { Open(tools.Single(t=>t.id=="Configurator")); };
        links.Children.Add(builder);
        var guide=action(L("Anleitung öffnen","Open guide"),L("Hilfe direkt in TGF lesen","Read help inside TGF"),normal);
        guide.Click+=delegate { OpenGuide(); };
        links.Children.Add(guide);
        var folder=action(L("Ordner mit Einstellungen und Sicherungen","Folder with settings and backups"),
            L("Öffnet den TGF5-Ordner dieses Benutzerkontos im Explorer","Opens the TGF5 folder of this user account in Explorer"),normal);
        folder.Click+=delegate {
            try {
                var dir=Directory.CreateDirectory(Path.GetDirectoryName(settingsPath));
                if((dir.Attributes & FileAttributes.ReparsePoint)!=0)throw new IOException(L("Verknüpfter Ordner.","Folder is a link."));
                Process.Start(new ProcessStartInfo(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),"explorer.exe"),"\""+dir.FullName+"\"") { UseShellExecute=false });
            } catch(Exception ex) { ShowError(ex); }
        };
        links.Children.Add(folder);
        panel.Children.Add(links);

        panel.Children.Add(section(L("ÜBER","ABOUT")));
        string print=TGF.NativeEngine.Fingerprint ?? "";
        panel.Children.Add(Label("TGF Tuning Pack 5.0.2   ·   Rust "+TGF.NativeEngine.Version+"   ·   "+(print.Length>12 ? print.Substring(0,12) : print)+"   ·   "+
            (IsElevated() ? L("mit Administratorrechten gestartet","started with administrator rights") : L("ohne Administratorrechte gestartet","started without administrator rights")),12,"#CDCBD8",false));
        return new ScrollViewer { Content=panel, VerticalScrollBarVisibility=ScrollBarVisibility.Auto, HorizontalScrollBarVisibility=ScrollBarVisibility.Disabled, Focusable=false };
    }

    void OpenGuide()
    {
        try {
            string path=Path.Combine(root,TgfLanguage.English ? "README.en.md" : @"docs\Handbuch.md");
            string title=L("Anleitung","Guide");
            var file=new FileInfo(path);
            if(!file.Exists || file.Length>2*1024*1024 || (file.Attributes&FileAttributes.ReparsePoint)!=0)
                throw new InvalidDataException(L("Lokale Anleitung fehlt.","Local guide is missing."));
            var lines=File.ReadAllLines(path).Where(x=>!x.TrimStart().StartsWith("<") && !x.TrimStart().StartsWith("!["));
            string text=System.Text.RegularExpressions.Regex.Replace(String.Join("\n",lines),@"\[([^\]\n]+)\]\([^)]+\)","$1");
            var area=new DockPanel { Margin=new Thickness(22) };
            var heading=Label(title,24,"#F7F5FF",true);
            DockPanel.SetDock(heading,Dock.Top);
            area.Children.Add(heading);
            var copy=new TextBox { Text=text.Replace("**","").Replace("&#124;","|"), IsReadOnly=true,
                Background=Color("#211D2C"), Foreground=Color("#F2F1FA"), BorderThickness=new Thickness(0),
                Padding=new Thickness(16), Margin=new Thickness(0,12,0,0), TextWrapping=TextWrapping.Wrap,
                FontFamily=new FontFamily("Segoe UI"), FontSize=15, VerticalScrollBarVisibility=ScrollBarVisibility.Auto };
            System.Windows.Automation.AutomationProperties.SetName(copy,title);
            area.Children.Add(copy);
            var guide=new Window { Owner=home, Title=title, Width=900, Height=720, MinWidth=560, MinHeight=400,
                Background=Color("#131218"), WindowStartupLocation=WindowStartupLocation.CenterOwner, Content=area };
            TgfToolHost.Show(guide);
        }
        catch(Exception e) { ShowError(e); }
    }

    // ---- Tools that need another process ----------------------------------------------------------------

    string Bounds()
    {
        bool maximized=home.WindowState==WindowState.Maximized;
        var box=maximized ? home.RestoreBounds : new Rect(home.Left,home.Top,home.ActualWidth,home.ActualHeight);
        return String.Format(CultureInfo.InvariantCulture,"{0:0},{1:0},{2:0},{3:0},{4}",box.Left,box.Top,box.Width,box.Height,maximized ? 1 : 0);
    }

    void PlaceAt(string at)
    {
        var part=at.Split(',');
        double left=Double.Parse(part[0],CultureInfo.InvariantCulture), top=Double.Parse(part[1],CultureInfo.InvariantCulture);
        double width=Double.Parse(part[2],CultureInfo.InvariantCulture), height=Double.Parse(part[3],CultureInfo.InvariantCulture);
        home.WindowStartupLocation=WindowStartupLocation.Manual;
        home.Left=left; home.Top=top;
        home.Width=Math.Max(home.MinWidth,Math.Min(width,home.MaxWidth));
        home.Height=Math.Max(home.MinHeight,Math.Min(height,home.MaxHeight));
        if(part[4]=="1")home.WindowState=WindowState.Maximized;
    }

    // An elevated tool runs in its own process. In the embedded mode that process shows the same frame at the
    // same place; this window steps aside once the other one is up and returns when that process ends.
    void StartElevated(ToolDescriptor tool)
    {
        bool inPlace=embedTools && tool.id!="Classic" && !singleTool && !SystemParameters.HighContrast && home.IsVisible && home.WindowState!=WindowState.Minimized;
        string args=tool.id=="Classic" ? "-FromHome -Mode GUI -Language "+TgfLanguage.Code : "-Tool "+tool.id+(inPlace ? " -At "+Bounds() : "");
        var info=new ProcessStartInfo(Path.Combine(root,"TGF5.exe"),args) {
            WorkingDirectory=root, UseShellExecute=true, Verb="runas", WindowStyle=ProcessWindowStyle.Hidden };
        var child=Process.Start(info);
        if(child==null)throw new InvalidOperationException(L("Start abgebrochen","Launch canceled"));
        if(tool.id=="Classic" && home.IsVisible) {
            var returning=new DispatcherTimer { Interval=TimeSpan.FromMilliseconds(350) };
            returning.Tick+=delegate {
                if(!child.HasExited && !disposed)return;
                returning.Stop();
                bool check=!disposed && child.ExitCode==76;
                child.Dispose();
                if(check && !disposed){
                    home.Activate();
                    if(!busy && Top==null)CheckRelease(false);
                    else Find<TextBlock>("Status").Text=L("Bitte zuerst das Werkzeug schließen und dann auf Updates klicken.","Close the tool first, then select Updates.");
                }
            };
            returning.Start();
            return;
        }
        if(!inPlace) { child.Dispose(); Find<TextBlock>("Status").Text=L("Bereit","Ready"); return; }
        waitingChild=true;
        IntPtr shellHandle=new WindowInteropHelper(home).Handle;
        var timer=new DispatcherTimer { Interval=TimeSpan.FromMilliseconds(120) };
        var watch=Stopwatch.StartNew();
        bool aside=false;
        timer.Tick+=delegate {
            bool exited=true;
            try { exited=child.HasExited; } catch(InvalidOperationException) {} catch(Win32Exception) {}
            if(exited || disposed) {
                timer.Stop();
                child.Dispose();
                waitingChild=false;
                if(disposed)return;
                // Shown through Win32 on purpose: hiding a window that runs ShowDialog would end the application loop.
                if(aside) { ShowWindow(shellHandle,5); home.Activate(); }
                Find<TextBlock>("Status").Text=L("Bereit","Ready");
                return;
            }
            if(aside)return;
            IntPtr window=IntPtr.Zero;
            try { child.Refresh(); window=child.MainWindowHandle; } catch(InvalidOperationException) {} catch(Win32Exception) {}
            if(window!=IntPtr.Zero) { aside=true; ShowWindow(shellHandle,0); timer.Interval=TimeSpan.FromMilliseconds(300); }
            else if(watch.Elapsed.TotalSeconds>25) { waitingChild=false; timer.Interval=TimeSpan.FromSeconds(1); }
        };
        timer.Start();
        Find<TextBlock>("Status").Text=TgfLanguage.Text(tool.title)+L(" läuft mit Administratorrechten…"," is running with administrator rights…");
    }

    void ShowSingle(ToolDescriptor tool,string at)
    {
        singleTool=true;
        pendingTitle=TgfLanguage.Text(tool.title);
        PlaceAt(at);
        UpdateHostChrome();
        home.Show();
    }

    // ---- Self test of the embedded mode (TGF5.exe -HostTest) ---------------------------------------------

    // Opens every tool inside the start window, checks the frame and closes it again. Tools that need elevation
    // are included when this process is elevated. This runs the real start-up of each tool, so it belongs on a test machine.
    internal static int HostTest(string root)
    {
        TgfLanguage.Override("de");
        var shell=new AppShell(root);
        shell.embedTools=true;
        shell.testing=true;
        int bad=0;
        shell.home.ContentRendered+=delegate {
            shell.home.Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle,new Action(delegate {
                bool elevated=IsElevated();
                foreach(var tool in shell.tools.Where(t=>(!t.admin || elevated) && !t.nested && t.id!="Classic" && t.id!="Input")) {
                    string problem=shell.HostProbe(tool);
                    if(problem==null)Console.WriteLine("HOST OK "+tool.id);
                    else { Console.Error.WriteLine("HOST FAIL "+tool.id+" · "+problem); bad++; }
                }
                shell.OpenSettings();
                if(shell.settingsPage==null || shell.Find<ContentControl>("ToolHost").Content!=shell.settingsPage) { Console.Error.WriteLine("HOST FAIL Settings"); bad++; }
                else Console.WriteLine("HOST OK Settings");
                shell.GoBack();
                if(shell.Find<ScrollViewer>("Scroller").Visibility!=Visibility.Visible) { Console.Error.WriteLine("HOST FAIL Overview"); bad++; }
                shell.home.Close();
            }));
        };
        shell.home.ShowDialog();
        return bad==0 ? 0 : 1;
    }

    string HostProbe(ToolDescriptor tool)
    {
        string problem=null;
        bool seen=false, asked=false;
        IntPtr shellHandle=new WindowInteropHelper(home).Handle;
        var watch=Stopwatch.StartNew();
        var retry=new Stopwatch();
        var timer=new DispatcherTimer { Interval=TimeSpan.FromMilliseconds(150) };
        timer.Tick+=delegate {
            var top=Top;
            if(top==null || top.Closed) {
                if(!seen && watch.Elapsed.TotalSeconds>40) { problem="nicht im Hauptfenster erschienen"; Console.Error.WriteLine("HOST FAIL "+tool.id+" · "+problem); Environment.Exit(3); }
                return;
            }
            if(!top.Carrier.IsLoaded || watch.ElapsedMilliseconds<900)return;
            if(!seen) {
                seen=true;
                if(Find<ContentControl>("ToolHost").Content!=top.Frame || top.Frame.Child==null)problem="Inhalt fehlt im Hauptfenster";
                else if(!IsWindowEnabled(shellHandle))problem="Hauptfenster ist gesperrt";
                else if(top.Carrier.ActualWidth>2 || top.Carrier.ActualHeight>2)problem="Werkzeugfenster ist sichtbar";
                else if(Find<ScrollViewer>("Scroller").Visibility==Visibility.Visible)problem="Übersicht blieb sichtbar";
            }
            // A tool refuses to close while its first job runs. Ask again, as a person would.
            if(!asked) { asked=true; watch.Restart(); retry.Restart(); top.Carrier.Close(); return; }
            if(watch.Elapsed.TotalSeconds>60) { Console.Error.WriteLine("HOST FAIL "+tool.id+" · schließt nicht"); Environment.Exit(3); }
            if(retry.ElapsedMilliseconds>1000) { retry.Restart(); top.Carrier.Close(); }
        };
        lastError=null;
        timer.Start();
        try { Open(tool); } finally { timer.Stop(); }
        if(lastError!=null)return lastError;
        if(!seen)return "nicht im Hauptfenster erschienen";
        if(Top!=null)return "blieb offen";
        return problem;
    }
}
