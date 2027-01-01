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
    public string keywordsEN { get; set; }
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
        } catch(Exception) { Find<TextBlock>("Status").Text=L("Favoriten konnten nicht gelesen werden.","Favorites could not be read."); }
    }

    void ToggleFavorite(ToolDescriptor item)
    {
        var next=new HashSet<string>(favorites,StringComparer.OrdinalIgnoreCase);
        bool add=next.Add(item.id);
        if(!add) next.Remove(item.id);
        string tmp=favoritesPath+"."+Guid.NewGuid().ToString("N")+".tmp";
        try {
            var dir=Directory.CreateDirectory(Path.GetDirectoryName(favoritesPath));
            if((dir.Attributes & FileAttributes.ReparsePoint)!=0) throw new IOException(L("Verknüpfter Zielordner für Favoriten.","Favorites folder is a link."));
            File.WriteAllText(tmp,new JavaScriptSerializer().Serialize(next.OrderBy(x=>x).ToArray()));
            if(File.Exists(favoritesPath)) {
                if((File.GetAttributes(favoritesPath)&FileAttributes.ReparsePoint)!=0) throw new IOException(L("Verknüpfte Favoritendatei.","Favorites file is a link."));
                File.Replace(tmp,favoritesPath,null);
            } else File.Move(tmp,favoritesPath);
            favorites.Clear();
            favorites.UnionWith(next);
            var position=Find<ScrollViewer>("Scroller").VerticalOffset;
            Draw();
            Find<ScrollViewer>("Scroller").ScrollToVerticalOffset(position);
            Find<TextBlock>("Status").Text=TgfLanguage.Text(item.title)+(add?L(" zu Favoriten hinzugefügt."," added to favorites."):L(" aus Favoriten entfernt."," removed from favorites."));
        } catch(Exception e) { ShowError(e); }
        finally { if(File.Exists(tmp)) try { File.Delete(tmp); } catch(IOException) { Find<TextBlock>("Status").Text=L("Temporäre Favoritendatei konnte nicht entfernt werden.","Temporary favorites file could not be removed."); } }
    }

    static bool Matches(ToolDescriptor tool,string query)
    {
        string haystack=tool.title+" "+tool.description+" "+tool.group+" "+tool.id+" "+tool.keywords+" "+tool.keywordsEN+" "+TgfLanguage.Text(tool.title)+" "+TgfLanguage.Text(tool.description)+" "+TgfLanguage.Text(tool.group);
        foreach(var word in query.Split(new char[]{' ','\t'},StringSplitOptions.RemoveEmptyEntries)) {
            // Match short abbreviations as words so ISO does not select “isoliert”.
            if(word.Length>=2 && word.Length<=3 && word.All(char.IsLetter)) {
                if(!System.Text.RegularExpressions.Regex.IsMatch(haystack,@"\b"+word+@"\b",System.Text.RegularExpressions.RegexOptions.IgnoreCase)) return false;
            } else if(haystack.IndexOf(word,StringComparison.CurrentCultureIgnoreCase)<0) return false;
        }
        return true;
    }

    static string L(string de,string en) { return TgfLanguage.English ? en : de; }
    void UpdateLanguage()
    {
        var updateLink=Find<Button>("AppUpdates");
        updateLink.ToolTip=L("Nach Programmupdates suchen","Check for application updates");
        System.Windows.Automation.AutomationProperties.SetName(updateLink,updateLink.ToolTip.ToString());
        Find<Button>("Language").Content=TgfLanguage.English?"EN / DE":"DE / EN";
        Find<Button>("Pro").Content=L("Profi-Modus","Pro mode");
        Find<Button>("Pro").ToolTip=L("Klassisches Dashboard mit Administratorrechten öffnen","Open classic dashboard with administrator rights");
        Find<Button>("Settings").ToolTip=L("Einstellungen","Settings");
        Find<Button>("Guide").ToolTip=L("Anleitung öffnen","Open guide");
        AutomationProperties.SetName(Find<Button>("Settings"),L("Einstellungen","Settings"));
        AutomationProperties.SetName(Find<Button>("Guide"),L("Hilfe","Help"));
        AutomationProperties.SetName(search,L("Werkzeuge durchsuchen","Search tools"));
        Find<TextBlock>("SearchHint").Text=L("Werkzeug suchen","Search tools");
        Find<TextBlock>("ShortcutText").Text=L("Strg+F","Ctrl+F");
        foreach(var link in new Dictionary<string,string> {{"HardwareDetails","Hardware"},{"QuickTweaks","Katalog"},{"QuickConfig","Configurator"},{"QuickWinUtil","WinUtil"},{"QuickBench","Bench"},{"QuickDNS","DNS"},{"QuickOnline","Online"}}) {
            var tool=tools.Single(t=>t.id==link.Value); var button=Find<Button>(link.Key);
            button.ToolTip=TgfLanguage.Text(tool.title)+(tool.admin?L(" · benötigt Administratorrechte"," · requires administrator rights"):"");
            AutomationProperties.SetName(button,TgfLanguage.Text(tool.title));
        }
        Find<Button>("Favorites").ToolTip=L("Favoriten anzeigen · Strg+D am Werkzeug zum Hinzufügen oder Entfernen","Show favorites · Ctrl+D on a tool to add or remove it");
        Find<CheckBox>("NoAdmin").Content=L("Ohne Adminrechte","No admin required");
        Find<CheckBox>("NoAdmin").ToolTip=L("Nur Werkzeuge anzeigen, die ohne erhöhte Rechte starten können","Show only tools that can start without elevation");
        Find<TextBlock>("SystemDriveLabel").Text=L("Systemlaufwerk","System drive");
        Find<TextBlock>("QuickTitle").Text=L("SCHNELLAKTIONEN","QUICK ACTIONS");
        Find<Button>("HardwareDetails").Content=L("Hardware-Details   →","Hardware details   →");
        Find<Button>("Pause").ToolTip=L("Live-Anzeige pausieren oder fortsetzen","Pause or resume live display");
        AutomationProperties.SetName(Find<Button>("Pause"),L("Live-Anzeige pausieren","Pause live display"));
        Find<Grid>("Plot").ToolTip=L("CPU-Auslastung aus den Windows-Prozessorzeiten","CPU usage from Windows processor times");
        string[,] quick={{"QuickStart","Einfach starten","Get started"},{"Check","Systemcheck","System check"},{"QuickTweaks","Tweaks & Profile","Tweaks & profiles"},{"QuickConfig","Konfigurator","Configurator"},{"QuickBench","Benchmark","Benchmark"},{"QuickDNS","DNS-Test","DNS test"},{"QuickOnline","Toplisten","Leaderboards"},{"QuickWinUtil","Windows-Aktionen","Windows actions"}};
        string[] glyphs={"\uE8F2","\uE9D9","\uE9E9","\uE9D5","\uE9D2","\uE968","\uE734","\uE713"};
        for(int i=0;i<quick.GetLength(0);i++) {
            var command=Find<Button>(quick[i,0]);
            string caption=L(quick[i,1],quick[i,2]);
            var content=new StackPanel { Orientation=Orientation.Horizontal };
            content.Children.Add(new TextBlock {
                Text=glyphs[i], FontFamily=new FontFamily("Segoe MDL2 Assets"), FontSize=15,
                Foreground=i==0?Brushes.White:Color("#C4ADFF"), Margin=new Thickness(0,0,7,0),
                VerticalAlignment=VerticalAlignment.Center
            });
            content.Children.Add(new TextBlock { Text=caption, VerticalAlignment=VerticalAlignment.Center });
            command.Content=content;
            AutomationProperties.SetName(command,caption);
        }
        foreach(var pair in nav) {
            var panel=(DockPanel)pair.Value.Content;
            ((TextBlock)panel.Children[1]).Text=TgfLanguage.Text(pair.Key).ToUpperInvariant();
            AutomationProperties.SetName(pair.Value,TgfLanguage.Text(pair.Key));
            pair.Value.ToolTip=tools.Count(t=>!t.nested && (pair.Key==groups[0] || t.group==pair.Key))+L(" Werkzeuge"," tools");
        }
        Find<TextBlock>("Status").Text=L("Bereit · Strg+F zum Suchen · Strg+D für Favoriten","Ready · Ctrl+F to search · Ctrl+D for favorites");
        Draw();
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
        InitHost();
        InitializeUpdates();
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
            // The shortcuts of the overview rest while a tool or the settings fill the window.
            if(Top!=null || settingsPage!=null || singleTool) {
                if(e.Key==Key.System && e.SystemKey==Key.Left && Keyboard.Modifiers==ModifierKeys.Alt) { e.Handled=true; GoBack(); }
                return;
            }
            if(e.Key==Key.F && Keyboard.Modifiers==ModifierKeys.Control) { search.Focus(); search.SelectAll(); e.Handled=true; }
            if(e.Key==Key.Enter && search.IsKeyboardFocused && visible.Count==1) { e.Handled=true; Open(visible[0]); }
            if(e.Key==Key.Escape && search.Text.Length>0) { search.Clear(); e.Handled=true; }
        };
        foreach(var link in new Dictionary<string,string> {
            {"Pro","Classic"},{"HardwareDetails","Hardware"},{"QuickTweaks","Katalog"},{"QuickConfig","Configurator"},
            {"QuickWinUtil","WinUtil"},{"QuickBench","Bench"},{"QuickDNS","DNS"},{"QuickOnline","Online"} }) {
            var tool=tools.Single(t=>t.id==link.Value);
            var shortcut=Find<Button>(link.Key);
            shortcut.Click+=delegate {Open(tool);};
            shortcut.ToolTip=TgfLanguage.Text(tool.title)+(tool.admin?L(" · benötigt Administratorrechte"," · requires administrator rights"):"");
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
        Find<Button>("Language").Click+=delegate { try { TgfLanguage.Select(TgfLanguage.English?"de":"en"); UpdateLanguage(); } catch(Exception ex) { ShowError(ex); } };
        UpdateLanguage();
        Find<Button>("Check").Click+=delegate { Open(tools.First(t=>t.id=="Check")); };
        Find<Button>("Guide").Click+=delegate { OpenGuide(); };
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
        Find<TextBlock>("Graphics").Text=L("Grafikadapter werden ermittelt…","Detecting graphics adapters…");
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
                    display.Text=adapters.Length==0?L("Keine GPU erkannt","No GPU detected"):adapters[0];
                    display.ToolTip=adapters.Length>0?String.Join(Environment.NewLine,adapters):L("Grafikdetails im Hardware Doctor","Graphics details in Hardware Doctor");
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
            ToolTip=favorites.Contains(item.id)?L("Aus Favoriten entfernen","Remove from favorites"):L("Zu Favoriten hinzufügen","Add to favorites") };
        AutomationProperties.SetName(pinButton,TgfLanguage.Text(item.title)+" · "+pinButton.ToolTip);
        pinButton.Click+=delegate(object sender,RoutedEventArgs e){ e.Handled=true;ToggleFavorite(item); };
        DockPanel.SetDock(pinButton,Dock.Right);
        top.Children.Add(pinButton);
        var caption=new StackPanel {VerticalAlignment=VerticalAlignment.Center};
        var toolName=Label(TgfLanguage.Text(item.title),16,"#FFFFFF",true);
        toolName.FontWeight=FontWeights.Bold;
        caption.Children.Add(toolName);
        if(item.admin)caption.Children.Add(Label(L("Adminrechte","Administrator rights"),11,"#F5C68B",false));
        top.Children.Add(caption);
        stack.Children.Add(top);
        var detail=Label(TgfLanguage.Text(item.description),13,"#CDCBD8",false);
        detail.LineHeight=18;
        detail.Margin=new Thickness(0,9,0,0);
        stack.Children.Add(detail);
        var btn=new Button { Content=stack, Style=(Style)home.FindResource("TileButton"), HorizontalContentAlignment=HorizontalAlignment.Stretch, VerticalContentAlignment=VerticalAlignment.Top,
            Padding=new Thickness(15,13,13,14),Margin=new Thickness(0,0,10,10),MinHeight=114,Background=Color("#201F29"),BorderBrush=Color("#3B3848") };
        AutomationProperties.SetName(btn,TgfLanguage.Text(item.title));
        btn.Click+=delegate(object sender,RoutedEventArgs e){if(e.OriginalSource==btn) Open(item);};
        btn.PreviewKeyDown+=delegate(object sender,KeyEventArgs e) {
            if(e.Key==Key.D && Keyboard.Modifiers==ModifierKeys.Control) { e.Handled=true; ToggleFavorite(item); }
        };
        var menu=new ContextMenu();
        var pin=new MenuItem{Header=favorites.Contains(item.id)?L("Aus Favoriten entfernen","Remove from favorites"):L("Zu Favoriten hinzufügen","Add to favorites"),InputGestureText=L("Strg+D","Ctrl+D")};
        pin.Click+=delegate { ToggleFavorite(item); };
        menu.Items.Add(pin);
        btn.ContextMenu=menu;
        btn.ToolTip=L("Rechtsklick oder Strg+D für Favoriten","Right-click or Ctrl+D for favorites");
        if (item.id=="Hardware" || item.id=="PowerExtras" || item.id=="Network" || item.id=="Studio" || item.id=="Tips") {
            var elevated=new MenuItem {Header=L("Als Administrator öffnen","Open as administrator")};
            elevated.Click+=delegate { Open(item,true); };
            menu.Items.Add(elevated);
            btn.ToolTip=L("Rechtsklick für Favoriten und Admin-Optionen","Right-click for favorites and administrator options");
        }
        return btn;
    }

    void Draw()
    {
        string filter=search.Text.Trim();
        bool filtering=filter.Length>0;
        Find<TextBlock>("SearchHint").Visibility=filtering?Visibility.Collapsed:Visibility.Visible;
        Find<TextBlock>("Title").Text=(filtering?L("Suchergebnisse","Search results"):current==groups[0]?L("Werkzeuge","Tools"):current==Favorites?L("Favoriten","Favorites"):TgfLanguage.Text(current)).ToUpperInvariant();
        Find<Border>("Hero").Visibility=!filtering && current==groups[0] ? Visibility.Visible : Visibility.Collapsed;
        foreach(var pair in nav) {
            bool selected=!filtering && current==pair.Key;
            pair.Value.Background=selected?Color("#302548"):Brushes.Transparent;
            pair.Value.BorderBrush=selected?(Brush)new LinearGradientBrush(System.Windows.Media.Color.FromRgb(107,53,255),System.Windows.Media.Color.FromRgb(88,214,255),0):Brushes.Transparent;
        }
        var fav=Find<Button>("Favorites");
        fav.Content="★   "+L("Favoriten","Favorites")+"    "+favorites.Count;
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
            var title=Label(TgfLanguage.Text(group).ToUpperInvariant(),12,"#FF893E",true);
            title.Margin=new Thickness(0,4,0,9);
            if(filtering || onlyFavorites || current==groups[0]) cards.Children.Add(title);
            var grid=new UniformGrid { Columns=columns };
            foreach(var item in rows) grid.Children.Add(Tile(item));
            cards.Children.Add(grid);
            count+=rows.Count;
        }
        Find<TextBlock>("ContextHint").Text=filtering && count==1 ? L("Eingabetaste öffnet den Treffer","Press Enter to open the result") : L("Stern für Favoriten · Rechtsklick für weitere Optionen","Star for favorites · right-click for more options");
        if(count==0) cards.Children.Add(Label(onlyFavorites && favorites.Count==0 ? L("Noch keine Favoriten. Wähle per Rechtsklick auf ein Werkzeug „Zu Favoriten hinzufügen“.","No favorites yet. Right-click a tool and select Add to favorites.") : noAdmin ? L("Keine Treffer. Prüfe den Filter „Ohne Adminrechte“.","No results. Check the no administrator rights filter.") : L("Kein Treffer. Suche nach GPU, USB, OBS oder einem anderen Stichwort.","No results. Search for GPU, USB, OBS or another keyword."),15,"#CDCBD8",false));
        int available=tools.Count(t=>!t.nested);
        Find<TextBlock>("Total").Text = count==available ? count+L(" Werkzeuge"," tools") : count+L(" von "," of ")+available+L(" Werkzeugen"," tools");
        Find<ScrollViewer>("Scroller").ScrollToTop();
    }

    void ShowError(Exception ex)
    {
        var message=L("Fehler: ","Error: ")+ex.Message;
        Find<TextBlock>("Status").Text=message;
        if(testing) { lastError=message; Console.Error.WriteLine(message); return; }
        MessageBox.Show(home,message,"TGF Tuning Pack 5.0.2",MessageBoxButton.OK,MessageBoxImage.Warning);
    }

    // One STA runspace per tool. No text from a search, game name or path is executed as a command.
    void InvokeModule(ToolDescriptor tool, bool check,string planPath=null)
    {
        using(var runspace=RunspaceFactory.CreateRunspace()) {
            runspace.ApartmentState=ApartmentState.STA;
            runspace.ThreadOptions=PSThreadOptions.UseCurrentThread;
            TgfLanguage.Attach();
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
        if(busy || waitingChild) return;
        busy=true;
        Find<TextBlock>("Status").Text=TgfLanguage.Text(tool.title)+L(" wird geöffnet…"," is opening…");
        try {
            // An already elevated start window runs every tool itself; otherwise elevated tools get their own process.
            if(tool.id=="Classic" || ((tool.admin || elevate) && !IsElevated())) StartElevated(tool);
            else {
                InvokeModule(tool,false);
                Find<TextBlock>("Status").Text=L("Bereit","Ready");
            }
        } catch(Exception ex) { ShowError(ex); }
        finally { busy=false; }
    }

    internal static int OpenById(string root,string id,string planPath=null,string at=null)
    {
        var shell=new AppShell(root);
        var tool=shell.tools.FirstOrDefault(t=>t.id.Equals(id,StringComparison.OrdinalIgnoreCase));
        if(tool==null) throw new ArgumentException("Unbekanntes Werkzeug");
        if(tool.id=="Classic" || (tool.admin && !IsElevated()))
            shell.Open(tool);
        else {
            // Started by the start window for an elevated tool: show the same frame at the same place.
            if(at!=null && shell.embedTools && !SystemParameters.HighContrast) shell.ShowSingle(tool,at);
            shell.InvokeModule(tool,false,planPath);
        }
        shell.home.Close();
        return 0;
    }

    internal static int Run(string root, bool check)
    {
        if(check) TgfLanguage.Override("de");
        var shell=new AppShell(root);
        if (!check) return shell.ShowHome();
        if(!File.Exists(Path.Combine(root,@"src\gui\ConfiguratorView.ps1")) || !File.Exists(Path.Combine(root,@"src\core\Configurator.ps1")))
            throw new InvalidDataException("Konfigurator fehlt.");
        // The gear opens the settings inside the window. No tool is embedded while the window is not shown.
        if(shell.CanHost(new Window { Content=new Grid(), Background=Color("#131218") })) throw new InvalidOperationException("Einbettung ohne sichtbares Hauptfenster");
        shell.Find<Button>("Settings").RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
        if(shell.settingsPage==null || shell.Find<ContentControl>("ToolHost").Content!=shell.settingsPage ||
           shell.Find<ScrollViewer>("Scroller").Visibility==Visibility.Visible || shell.Find<Button>("Pro").IsEnabled) throw new InvalidOperationException("Einstellungen nicht im Hauptfenster");
        shell.Find<Button>("ToolBack").RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
        if(shell.settingsPage!=null || shell.Find<ScrollViewer>("Scroller").Visibility!=Visibility.Visible || !shell.Find<Button>("Pro").IsEnabled) throw new InvalidOperationException("Rückweg aus den Einstellungen");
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
        TgfLanguage.Override("en"); shell.UpdateLanguage();
        var quickLabel=shell.Find<Button>("QuickTweaks");
        if(!(quickLabel.Content is StackPanel) || ((StackPanel)quickLabel.Content).Children.Count!=2 ||
           AutomationProperties.GetName(quickLabel)!="Tweaks & profiles") throw new InvalidOperationException("Quick action language or icon failed.");
        if(Convert.ToString(shell.Find<Button>("Pro").Content)!="Pro mode" || shell.cards.Children.Count==0) throw new InvalidOperationException("English shell");
        var translated=shell.tools.FirstOrDefault(t=>!t.nested && !String.Equals(TgfLanguage.Text(t.title),t.title,StringComparison.Ordinal));
        if(translated!=null) { shell.search.Text=TgfLanguage.Text(translated.title); if(!shell.visible.Any(t=>t.id==translated.id)) throw new InvalidOperationException("English search"); }
        TgfLanguage.Override("de"); shell.UpdateLanguage(); shell.search.Clear();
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
