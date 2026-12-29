using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Management;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;

internal sealed class ToolDescriptor
{
    public string id { get; set; }
    public string group { get; set; }
    public string title { get; set; }
    public string description { get; set; }
    public string keywords { get; set; }
    public string script { get; set; }
    public string entry { get; set; }
    public string icon { get; set; }
    public bool admin { get; set; }
    public bool nested { get; set; }
}

internal sealed partial class AppShell
{
    readonly Window home;
    readonly string root;
    readonly ToolDescriptor[] tools;
    readonly Dictionary<string,Button> nav = new Dictionary<string,Button>();
    readonly StackPanel cards;
    readonly TextBox search;
    readonly string[] groups = { "Übersicht", "Optimierung", "System & Netz", "Messen", "Gaming & Geräte", "Windows-Setup", "Studio" };
    readonly string[] icons = { "\uE80F", "\uE713", "\uE968", "\uE9D2", "\uE7FC", "\uE8B7", "\uE767" };
    string current = "Übersicht";
    bool busy;
    const string Favorites = "Favoriten";
    readonly HashSet<string> favorites = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    readonly string favoritesPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"TGF5","favorite-tools.json");
    readonly List<ToolDescriptor> visible = new List<ToolDescriptor>();
    int columns = 2;

    void ReadFavorites()
    {
        if (!File.Exists(favoritesPath)) return;
        try {
            var f=new FileInfo(favoritesPath);
            if(f.Length>8192 || (f.Attributes & FileAttributes.ReparsePoint)!=0) throw new InvalidDataException();
            var ids=new JavaScriptSerializer().Deserialize<string[]>(File.ReadAllText(favoritesPath));
            if(ids==null) throw new InvalidDataException();
            foreach(var tool in tools) if(ids.Contains(tool.id)) favorites.Add(tool.id=="GameTrials"?"Gaming":tool.id);
        } catch(Exception) { Find<TextBlock>("Status").Text="Favoriten konnten nicht gelesen werden."; }
    }

    void ToggleFavorite(ToolDescriptor item)
    {
        var next=new HashSet<string>(favorites,StringComparer.OrdinalIgnoreCase);
        bool add=next.Add(item.id);
        if(!add) next.Remove(item.id);
        string tmp=favoritesPath+"."+Guid.NewGuid().ToString("N")+".tmp";
        try {
            var dir=Directory.CreateDirectory(Path.GetDirectoryName(favoritesPath));
            if((dir.Attributes & FileAttributes.ReparsePoint)!=0) throw new IOException("Verknüpfter Zielordner für Favoriten.");
            File.WriteAllText(tmp,new JavaScriptSerializer().Serialize(next.OrderBy(x=>x).ToArray()));
            if(File.Exists(favoritesPath)) {
                if((File.GetAttributes(favoritesPath)&FileAttributes.ReparsePoint)!=0) throw new IOException("Verknüpfte Favoritendatei.");
                File.Replace(tmp,favoritesPath,null);
            } else File.Move(tmp,favoritesPath);
            favorites.Clear();
            favorites.UnionWith(next);
            var position=Find<ScrollViewer>("Scroller").VerticalOffset;
            Draw();
            Find<ScrollViewer>("Scroller").ScrollToVerticalOffset(position);
            Find<TextBlock>("Status").Text=item.title+(add?" zu Favoriten hinzugefügt.":" aus Favoriten entfernt.");
        } catch(Exception e) { ShowError(e); }
        finally { if(File.Exists(tmp)) try { File.Delete(tmp); } catch(IOException) { Find<TextBlock>("Status").Text="Temporäre Favoritendatei konnte nicht entfernt werden."; } }
    }

    static bool Matches(ToolDescriptor tool,string query)
    {
        string haystack=tool.title+" "+tool.description+" "+tool.group+" "+tool.id+" "+tool.keywords;
        foreach(var word in query.Split(new char[]{' ','\t'},StringSplitOptions.RemoveEmptyEntries)) {
            // Match short abbreviations as words so ISO does not select “isoliert”.
            if(word.Length>=2 && word.Length<=3 && word.All(char.IsLetter)) {
                if(!System.Text.RegularExpressions.Regex.IsMatch(haystack,@"\b"+word+@"\b",System.Text.RegularExpressions.RegexOptions.IgnoreCase)) return false;
            } else if(haystack.IndexOf(word,StringComparison.CurrentCultureIgnoreCase)<0) return false;
        }
        return true;
    }

    static Brush Color(string value) { return (Brush)new BrushConverter().ConvertFromString(value); }
    T Find<T>(string name) where T : FrameworkElement
    {
        var control = home.FindName(name) as T;
        if (control == null) throw new InvalidDataException("Fehlendes Element " + name);
        return control;
    }
    static TextBlock Label(string text, int size, string shade, bool bold)
    {
        return new TextBlock {
            Text=text, Foreground=Color(shade), FontSize=size, TextWrapping=TextWrapping.Wrap,
            FontWeight=bold ? FontWeights.SemiBold : FontWeights.Normal, VerticalAlignment=VerticalAlignment.Center
        };
    }

    AppShell(string basePath)
    {
        root = basePath;
        string folder = Path.Combine(root, "src");
        TGF.NativeEngine.Initialize(Path.Combine(folder,"core"));
        using (var stream = File.OpenRead(Path.Combine(folder, @"gui\Shell.xaml")))
            home = (Window)XamlReader.Load(stream);
        tools = new JavaScriptSerializer().Deserialize<ToolDescriptor[]>(File.ReadAllText(Path.Combine(folder,"modules.json")));
        if (tools.Length == 0 || tools.Any(t => !groups.Skip(1).Contains(t.group)) || tools.Select(t=>t.id).Distinct(StringComparer.OrdinalIgnoreCase).Count()!=tools.Length)
            throw new InvalidDataException("Fehler in der Modulliste.");
        home.MinHeight=Math.Min(home.MinHeight,SystemParameters.WorkArea.Height);
        home.MinWidth=Math.Min(home.MinWidth,SystemParameters.WorkArea.Width);
        home.MaxHeight=SystemParameters.WorkArea.Height;
        home.MaxWidth=SystemParameters.WorkArea.Width;
        var image = Find<Image>("Logo");
        image.Source=new BitmapImage(new Uri(Path.Combine(folder,@"Bilder\tgf-logo.png")));
        Find<Image>("Backdrop").Source=new BitmapImage(new Uri(Path.Combine(folder,@"Bilder\tgf-dreiecke.jpg")));
        cards=Find<StackPanel>("Cards");
        search=Find<TextBox>("Search");
        InitMonitor();
        ReadFavorites();
        Find<Button>("QuickStart").Click+=delegate { Open(tools.First(t=>t.id=="Guided")); };
        Find<Button>("Favorites").Click+=delegate { current=Favorites; search.Clear(); Draw(); };
        Find<CheckBox>("NoAdmin").Checked+=delegate { Draw(); };
        Find<CheckBox>("NoAdmin").Unchecked+=delegate { Draw(); };
        cards.SizeChanged+=delegate {
            int value=cards.ActualWidth<570?1:(cards.ActualWidth>=1260?4:(cards.ActualWidth>=890?3:2));
            if(columns==value) return;
            columns=value;
            foreach(var grid in cards.Children.OfType<UniformGrid>()) grid.Columns=columns;
        };
        search.TextChanged+=delegate { Draw(); };
        home.PreviewKeyDown+=delegate(object sender,KeyEventArgs e) {
            if(e.Key==Key.F && Keyboard.Modifiers==ModifierKeys.Control) { search.Focus(); search.SelectAll(); e.Handled=true; }
            if(e.Key==Key.Enter && search.IsKeyboardFocused && visible.Count==1) { e.Handled=true; Open(visible[0]); }
            if(e.Key==Key.Escape && search.Text.Length>0) { search.Clear(); e.Handled=true; }
        };
        foreach(var link in new Dictionary<string,string> {
            {"Pro","Classic"},{"HardwareDetails","Hardware"},{"QuickTweaks","Katalog"},
            {"QuickWinUtil","WinUtil"},{"QuickBench","Bench"},{"QuickDNS","DNS"},{"QuickOnline","Online"} }) {
            var tool=tools.Single(t=>t.id==link.Value);
            var shortcut=Find<Button>(link.Key);
            shortcut.Click+=delegate {Open(tool);};
            shortcut.ToolTip=tool.title+(tool.admin?" · benötigt Administratorrechte":"");
            AutomationProperties.SetName(shortcut,tool.title);
        }
        var menu=Find<WrapPanel>("Nav");
        for (int i=0;i<groups.Length;i++) {
            var name=groups[i];
            var content=new DockPanel();
            var glyph=Label(icons[i],14,"#B9A4FF",false);
            glyph.FontFamily=new FontFamily("Segoe MDL2 Assets");
            glyph.Margin=new Thickness(0,0,6,0);
            content.Children.Add(glyph);
            var caption=Label(name.ToUpperInvariant(),12,"#CDCBD8",true);
            caption.FontWeight=FontWeights.Bold;
            content.Children.Add(caption);
            var btn=new Button { Content=content, Style=(Style)home.FindResource("TopNav"), Margin=new Thickness(0,1,4,1), Padding=new Thickness(10,8,10,8),
                ToolTip=(tools.Count(t=>!t.nested && (i==0 || t.group==name)))+" Werkzeuge" };
            AutomationProperties.SetName(btn,name);
            btn.Click+=delegate { current=name; search.Clear(); Draw(); };
            nav[name]=btn;
            menu.Children.Add(btn);
        }
        Find<Button>("Check").Click+=delegate { Open(tools.First(t=>t.id=="Check")); };
        Find<Button>("Configurator").Click+=delegate {
            try {
                string builder=Path.Combine(root,"config-builder.html");
                if(!File.Exists(builder) || (File.GetAttributes(builder)&FileAttributes.ReparsePoint)!=0)
                    throw new InvalidDataException("Lokaler Konfigurator fehlt.");
                Process.Start(new ProcessStartInfo(builder){UseShellExecute=true});
            } catch(Exception ex){ShowError(ex);}
        };
        Find<Button>("Guide").Click+=delegate {
            try { Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,"notepad.exe"),"\"" + Path.Combine(root,"README.md")+"\"") { UseShellExecute=false }); }
            catch(Exception e) { ShowError(e); }
        };
        var key=@"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion";
        string build=Convert.ToString(Registry.GetValue(key,"CurrentBuildNumber",""));
        int n;
        string os=Int32.TryParse(build,out n) ? (n>=22000 ? "Windows 11" : (n>=10240 ? "Windows 10" : "Windows")) : "Windows";
        string edition=Convert.ToString(Registry.GetValue(key,"EditionID",""));
        if(edition=="Professional") edition="Pro";
        if(edition=="EnterpriseSEval") edition="LTSC Evaluation";
        string revision=Convert.ToString(Registry.GetValue(key,"UBR",""));
        Find<TextBlock>("OS").Text=os+" "+edition;
        Find<TextBlock>("Build").Text="Build "+build+(revision.Length>0?"."+revision:"");
        string cpu=Convert.ToString(Registry.GetValue(@"HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\CentralProcessor\0","ProcessorNameString","CPU"));
        Find<TextBlock>("Processor").Text=System.Text.RegularExpressions.Regex.Replace(
            cpu.Trim(),@"\s+(\d+-Core Processor|CPU @ .*|with Radeon .*Graphics)$","");
        Find<TextBlock>("Processor").ToolTip=cpu.Trim();
        Find<TextBlock>("Graphics").Text="Grafikadapter werden ermittelt…";
        home.Loaded+=delegate {
            Task.Run(delegate {
                var names=new List<string>();
                try {
                    using(var q=new ManagementObjectSearcher("SELECT Name FROM Win32_VideoController"))
                    using(var result=q.Get()) {
                        foreach(ManagementObject gpu in result) using(gpu) {
                            string name=Convert.ToString(gpu["Name"]);
                            if(name.Length>0 && name.IndexOf("virtual",StringComparison.OrdinalIgnoreCase)<0) names.Add(name);
                        }
                    }
                } catch(ManagementException) { names.Clear(); } catch(UnauthorizedAccessException) { names.Clear(); }
                return names.Distinct(StringComparer.OrdinalIgnoreCase)
                    .OrderBy(x=>x.IndexOf("DisplayLink",StringComparison.OrdinalIgnoreCase)>=0 ||
                                x.IndexOf("USB",StringComparison.OrdinalIgnoreCase)>=0).ToArray();
            }).ContinueWith(t=>{
                if(!home.Dispatcher.HasShutdownStarted) home.Dispatcher.BeginInvoke(new Action(delegate {
                    var display=Find<TextBlock>("Graphics");
                    string[] adapters=t.Status==TaskStatus.RanToCompletion?t.Result:new string[0];
                    display.Text=adapters.Length==0?"Keine GPU erkannt":adapters[0];
                    display.ToolTip=adapters.Length>0?String.Join(Environment.NewLine,adapters):"Grafikdetails im Hardware Doctor";
                }));
            });
        };
        Draw();
    }

    Button Tile(ToolDescriptor item)
    {
        var stack=new StackPanel();
        var top=new DockPanel();
        int g=Array.IndexOf(groups,item.group);
        var accents=new[]{"#BDA6FF","#BFA6FF","#69DDCA","#FFAE99","#81BDFF","#FFC67A","#72D4EA"};
        var tints=new[]{"#352C51","#352C51","#1B3B40","#432E35","#223855","#3E342B","#173844"};
        string glyph=item.id=="Facts"?"\uE946":item.id=="Sandbox"?"\uE74C":item.id=="Setup"?"\uE9D5":item.id=="RegistryBackup"?"\uE896":item.id=="Apps"?"\uE71D":char.ConvertFromUtf32(Convert.ToInt32(item.icon,16));
        var icon=Label(glyph,18,accents[g],false);
        icon.FontFamily=new FontFamily("Segoe MDL2 Assets");
        icon.HorizontalAlignment=HorizontalAlignment.Center;
        top.Children.Add(new Border { Background=Color(tints[g]),Child=icon,Width=34,Height=34,
            Margin=new Thickness(0,0,10,0),CornerRadius=new CornerRadius(10),VerticalAlignment=VerticalAlignment.Center });
        var star=Label(favorites.Contains(item.id)?"\uE735":"\uE734",14,favorites.Contains(item.id)?"#FFD18A":"#A3A1B2",false);
        star.FontFamily=new FontFamily("Segoe MDL2 Assets");
        var pinButton=new Button { Content=star,Padding=new Thickness(5), Margin=new Thickness(3,0,0,0),
            HorizontalContentAlignment=HorizontalAlignment.Center, Background=Brushes.Transparent,VerticalAlignment=VerticalAlignment.Center,
            ToolTip=favorites.Contains(item.id)?"Aus Favoriten entfernen":"Zu Favoriten hinzufügen" };
        AutomationProperties.SetName(pinButton,item.title+" · "+pinButton.ToolTip);
        pinButton.Click+=delegate(object sender,RoutedEventArgs e){ e.Handled=true;ToggleFavorite(item); };
        DockPanel.SetDock(pinButton,Dock.Right);
        top.Children.Add(pinButton);
        var caption=new StackPanel {VerticalAlignment=VerticalAlignment.Center};
        var toolName=Label(item.title,16,"#FFFFFF",true);
        toolName.FontWeight=FontWeights.Bold;
        caption.Children.Add(toolName);
        if(item.admin)caption.Children.Add(Label("Adminrechte",11,"#F5C68B",false));
        top.Children.Add(caption);
        stack.Children.Add(top);
        var detail=Label(item.description,13,"#CDCBD8",false);
        detail.LineHeight=18;
        detail.Margin=new Thickness(0,9,0,0);
        stack.Children.Add(detail);
        var btn=new Button { Content=stack, Style=(Style)home.FindResource("TileButton"), HorizontalContentAlignment=HorizontalAlignment.Stretch, VerticalContentAlignment=VerticalAlignment.Top,
            Padding=new Thickness(15,13,13,14),Margin=new Thickness(0,0,10,10),MinHeight=114,Background=Color("#201F29"),BorderBrush=Color("#3B3848") };
        AutomationProperties.SetName(btn,item.title);
        btn.Click+=delegate(object sender,RoutedEventArgs e){if(e.OriginalSource==btn) Open(item);};
        btn.PreviewKeyDown+=delegate(object sender,KeyEventArgs e) {
            if(e.Key==Key.D && Keyboard.Modifiers==ModifierKeys.Control) { e.Handled=true; ToggleFavorite(item); }
        };
        var menu=new ContextMenu();
        var pin=new MenuItem{Header=favorites.Contains(item.id)?"Aus Favoriten entfernen":"Zu Favoriten hinzufügen",InputGestureText="Strg+D"};
        pin.Click+=delegate { ToggleFavorite(item); };
        menu.Items.Add(pin);
        btn.ContextMenu=menu;
        btn.ToolTip="Rechtsklick oder Strg+D für Favoriten";
        if (item.id=="Hardware" || item.id=="PowerExtras" || item.id=="Network" || item.id=="Studio" || item.id=="Tips") {
            var elevated=new MenuItem {Header="Als Administrator öffnen"};
            elevated.Click+=delegate { Open(item,true); };
            menu.Items.Add(elevated);
            btn.ToolTip="Rechtsklick für Favoriten und Admin-Optionen";
        }
        return btn;
    }

    void Draw()
    {
        string filter=search.Text.Trim();
        bool filtering=filter.Length>0;
        Find<TextBlock>("SearchHint").Visibility=filtering?Visibility.Collapsed:Visibility.Visible;
        Find<TextBlock>("Title").Text=(filtering?"Suchergebnisse":current==groups[0]?"Werkzeuge":current).ToUpperInvariant();
        Find<Border>("Hero").Visibility=!filtering && current==groups[0] ? Visibility.Visible : Visibility.Collapsed;
        foreach(var pair in nav) {
            bool selected=!filtering && current==pair.Key;
            pair.Value.Background=selected?Color("#302548"):Brushes.Transparent;
            pair.Value.BorderBrush=selected?(Brush)new LinearGradientBrush(System.Windows.Media.Color.FromRgb(107,53,255),System.Windows.Media.Color.FromRgb(88,214,255),0):Brushes.Transparent;
        }
        var fav=Find<Button>("Favorites");
        fav.Content="★   Favoriten    "+favorites.Count;
        fav.Background=Color(!filtering && current==Favorites?"#6B35FF":"#201F29");
        bool onlyFavorites=!filtering && current==Favorites;
        bool noAdmin=Find<CheckBox>("NoAdmin").IsChecked==true;
        Find<Button>("QuickWinUtil").Visibility=noAdmin?Visibility.Collapsed:Visibility.Visible;
        Find<Button>("Pro").Visibility=noAdmin?Visibility.Collapsed:Visibility.Visible;
        visible.Clear();
        cards.Children.Clear();
        int count=0;
        foreach(var group in groups.Skip(1)) {
            if(!filtering && !onlyFavorites && current!=groups[0] && current!=group) continue;
            var rows=tools.Where(t=>!t.nested && t.group==group && (!noAdmin || !t.admin) &&
                (!onlyFavorites || favorites.Contains(t.id)) && (!filtering || Matches(t,filter))).ToList();
            visible.AddRange(rows);
            if(rows.Count==0) continue;
            var title=Label(group.ToUpperInvariant(),12,"#FF893E",true);
            title.Margin=new Thickness(0,4,0,9);
            if(filtering || onlyFavorites || current==groups[0]) cards.Children.Add(title);
            var grid=new UniformGrid { Columns=columns };
            foreach(var item in rows) grid.Children.Add(Tile(item));
            cards.Children.Add(grid);
            count+=rows.Count;
        }
        Find<TextBlock>("ContextHint").Text=filtering && count==1 ? "Eingabetaste öffnet den Treffer" : "Stern für Favoriten · Rechtsklick für weitere Optionen";
        if(count==0) cards.Children.Add(Label(onlyFavorites && favorites.Count==0 ? "Noch keine Favoriten. Wähle per Rechtsklick auf ein Werkzeug „Zu Favoriten hinzufügen“." : noAdmin ? "Keine Treffer. Prüfe den Filter „Ohne Adminrechte“." : "Kein Treffer. Suche nach GPU, USB, OBS oder einem anderen Stichwort.",15,"#CDCBD8",false));
        int available=tools.Count(t=>!t.nested);
        Find<TextBlock>("Total").Text = count==available ? count+" Werkzeuge" : count+" von "+available+" Werkzeugen";
        Find<ScrollViewer>("Scroller").ScrollToTop();
    }

    void ShowError(Exception ex)
    {
        Find<TextBlock>("Status").Text=ex.Message;
        MessageBox.Show(home,ex.Message,"TGF Tuning Pack 5.0",MessageBoxButton.OK,MessageBoxImage.Warning);
    }

    // One STA runspace per tool. No text from a search, game name or path is executed as a command.
    void InvokeModule(ToolDescriptor tool, bool check,string planPath=null)
    {
        using(var runspace=RunspaceFactory.CreateRunspace()) {
            runspace.ApartmentState=ApartmentState.STA;
            runspace.ThreadOptions=PSThreadOptions.UseCurrentThread;
            runspace.Open();
            using(var ps=PowerShell.Create()) {
                ps.Runspace=runspace;
                ps.AddScript("param($modulePath,$moduleId,$parentWindow,$checkOnly,$plan) . $modulePath -Tool $moduleId -Owner $parentWindow -SelfTest:$checkOnly -PlanPath $plan",false)
                  .AddArgument(Path.Combine(root,@"src\gui\OpenModule.ps1")).AddArgument(tool.id)
                  .AddArgument(home.IsVisible ? home : null).AddArgument(check).AddArgument(planPath);
                var result=ps.Invoke();
                if(ps.HadErrors) throw new InvalidOperationException(tool.title+" · "+String.Join("\n",ps.Streams.Error.Take(3).Select(e=>e.ToString()+" "+e.ScriptStackTrace).ToArray()));
                if(check && !result.Any(o=>o.ToString()=="TGF_OK_"+tool.id)) throw new InvalidOperationException("Modultest fehlt: "+tool.id);
            }
        }
    }

    void Open(ToolDescriptor tool,bool elevate=false)
    {
        if(busy) return;
        busy=true;
        Find<TextBlock>("Status").Text=tool.title+" wird geöffnet…";
        try {
            if(tool.admin || elevate) {
                string args=tool.id=="Classic" ? "-Mode GUI" : "-Tool "+tool.id;
                var info=new ProcessStartInfo(Path.Combine(root,"TGF5.exe"),args) {
                    WorkingDirectory=root, UseShellExecute=true, Verb="runas", WindowStyle=ProcessWindowStyle.Hidden };
                using (var child=Process.Start(info)) { if(child==null) throw new InvalidOperationException("Start abgebrochen"); }
            } else InvokeModule(tool,false);
            Find<TextBlock>("Status").Text="Bereit";
        } catch(Exception ex) { ShowError(ex); }
        finally { busy=false; }
    }

    internal static int OpenById(string root,string id,string planPath=null)
    {
        var shell=new AppShell(root);
        var tool=shell.tools.FirstOrDefault(t=>t.id.Equals(id,StringComparison.OrdinalIgnoreCase));
        if(tool==null) throw new ArgumentException("Unbekanntes Werkzeug");
        if(tool.id=="Classic" || (tool.admin && !new System.Security.Principal.WindowsPrincipal(
            System.Security.Principal.WindowsIdentity.GetCurrent()).IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator)))
            shell.Open(tool);
        else shell.InvokeModule(tool,false,planPath);
        shell.home.Close();
        return 0;
    }

    internal static int Run(string root, bool check)
    {
        var shell=new AppShell(root);
        if (!check) { shell.home.ShowDialog(); return 0; }
        if(!File.Exists(Path.Combine(root,"config-builder.html"))) throw new InvalidDataException("Konfigurator fehlt.");
        shell.CheckMonitor();
        shell.CheckPalette();
        shell.favorites.Clear();
        shell.favorites.Add("Setup");
        shell.current=Favorites;
        shell.Draw();
        if(shell.visible.Count!=1 || shell.visible[0].id!="Setup") throw new InvalidOperationException("Favoritenfilter");
        shell.Find<CheckBox>("NoAdmin").IsChecked=true;
        if(shell.visible.Count!=0) throw new InvalidOperationException("Adminfilter");
        shell.Find<CheckBox>("NoAdmin").IsChecked=false;
        shell.current=shell.groups[0];
        shell.search.Text="ISO Windows";
        if(shell.visible.Count!=1 || shell.visible[0].id!="Media") throw new InvalidOperationException("Mehrwortsuche");
        shell.Find<CheckBox>("NoAdmin").IsChecked=true;
        if(shell.visible.Count!=0) throw new InvalidOperationException("Suche zeigt Adminwerkzeuge trotz Filter");
        shell.Find<CheckBox>("NoAdmin").IsChecked=false;
        if(shell.visible.Count!=1) throw new InvalidOperationException("Filter lässt sich nicht aufheben");
        shell.search.Text="USB";
        if(!shell.cards.Children.OfType<UniformGrid>().SelectMany(g => g.Children.OfType<Button>()).Any(b => AutomationProperties.GetName(b)=="USB-Geräte prüfen"))
            throw new InvalidOperationException("USB-Suche fehlgeschlagen");
        shell.search.Text="Cyberpunk";
        if(shell.visible.Count!=1 || shell.visible[0].id!="Gaming") throw new InvalidOperationException("Spielprofil nicht im Gaming-Center");
        shell.search.Text="p99,9";
        if(!shell.cards.Children.OfType<UniformGrid>().SelectMany(g => g.Children.OfType<Button>()).Any(b => AutomationProperties.GetName(b)=="Spielanalyse"))
            throw new InvalidOperationException("Stichwortsuche fehlgeschlagen");
        shell.search.Text="xyz-kein-treffer";
        if(shell.cards.Children.OfType<UniformGrid>().Any()) throw new InvalidOperationException("Unerwarteter Suchtreffer");
        shell.search.Clear();
        int bad=0;
        foreach (var module in shell.tools) {
            if (module.id=="Classic") continue;
            try { shell.InvokeModule(module,true); Console.WriteLine("OK "+module.id); }
            catch(Exception ex) { Console.Error.WriteLine(module.id+" FAIL "+ex.Message); bad++; }
        }
        shell.home.Close();
        return bad==0?0:1;
    }
}
