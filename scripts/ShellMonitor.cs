using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Interop;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;
using System.Runtime.InteropServices;
using System.Threading.Tasks;

// Session-only, read-only host telemetry. No external processes or timers outside this window.
internal sealed partial class AppShell
{
    const int Capacity=40;
    readonly Queue<double> history=new Queue<double>();
    readonly DispatcherTimer monitor=new DispatcherTimer(DispatcherPriority.Background);
    ulong[] last;
    bool paused, sampling, disposed, checkingMonitor;
    int generation;
    [DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(IntPtr hwnd,int attribute,ref int value,int size);

    static void SetTitleBar(Window window)
    {
        int on=1;
        var hwnd=new WindowInteropHelper(window).Handle;
        if(DwmSetWindowAttribute(hwnd,20,ref on,4)!=0)DwmSetWindowAttribute(hwnd,19,ref on,4);
    }
    static void UsePalette(Window window,ResourceDictionary palette,bool dashboard)
    {
        if(SystemParameters.HighContrast)return;
        var resources=window.Resources;
        window.Background=Color("#131218");
        window.UseLayoutRounding=true;
        TextOptions.SetTextFormattingMode(window,TextFormattingMode.Display);
        foreach(string key in new[]{"Scroll","Toggle","Choice","Tip","Picker","Field","List","ListRow","Action"}){
            if(dashboard && (key=="Action" || key=="Field"))continue;
            var shared=(Style)palette[key];
            var original=resources[shared.TargetType] as Style;
            if(original==null){resources[shared.TargetType]=shared;continue;}
            // Keep each tool's spacing and specialized list templates. Inherit
            // common control chrome without changing local action colors.
            if(key=="ListRow")continue;
            var style=new Style(shared.TargetType,original);
            foreach(var setter in shared.Setters.OfType<Setter>()){
                if(setter.Property!=Control.TemplateProperty && !(key=="Action" && setter.Property==Control.BackgroundProperty) &&
                   original.Setters.OfType<Setter>().Any(s=>s.Property==setter.Property))continue;
                style.Setters.Add(new Setter(setter.Property,setter.Value));
            }
            resources[shared.TargetType]=style;
        }
    }
    static void StyleDialog(Window window,ResourceDictionary palette)
    {
        var bg=window.Background as SolidColorBrush;
        if(bg==null || bg.Color.R>65 || bg.Color.G>65 || bg.Color.B>80)return;
        SetTitleBar(window);
        var area=SystemParameters.WorkArea;
        window.MinWidth=Math.Min(window.MinWidth,area.Width);
        window.MinHeight=Math.Min(window.MinHeight,area.Height);
        window.MaxWidth=Math.Min(window.MaxWidth,area.Width);
        window.MaxHeight=Math.Min(window.MaxHeight,area.Height);
        if(window.Owner==null && window.WindowStartupLocation==WindowStartupLocation.CenterOwner){
            window.Left=area.Left+Math.Max(0,(area.Width-window.ActualWidth)/2);
            window.Top=area.Top+Math.Max(0,(area.Height-window.ActualHeight)/2);
        }
        UsePalette(window,palette,false);
    }
    void CheckPalette()
    {
        if(SystemParameters.HighContrast)return;
        var probe=new Window();
        var palette=ReadToolTheme();
        UsePalette(probe,palette,false);
        foreach(var type in new[]{typeof(Button),typeof(TextBox),typeof(CheckBox),typeof(ListBox),
                typeof(ListBoxItem),typeof(ComboBox),typeof(ScrollBar),typeof(ToolTip)}){
            var control=(Control)Activator.CreateInstance(type);
            control.Style=(Style)probe.Resources[type];
            if(control.Style==null)throw new InvalidOperationException("Stil fehlt: "+type.Name);
            control.ApplyTemplate();
            var combo=control as ComboBox;
            if(combo!=null){
                combo.IsEditable=true;
                if(combo.Template.FindName("PART_EditableTextBox",combo)==null ||
                   combo.Template.FindName("PART_Popup",combo)==null)
                    throw new InvalidOperationException("Auswahlliste unvollständig.");
            }
        }
        probe.Close();
    }
    ResourceDictionary ReadToolTheme()
    {
        using(var stream=System.IO.File.OpenRead(System.IO.Path.Combine(root,@"src\gui\ToolTheme.xaml")))
            return (ResourceDictionary)System.Windows.Markup.XamlReader.Load(stream);
    }
    void InitMonitor()
    {
        var palette=ReadToolTheme();
        toolPalette=palette;
        UsePalette(home,palette,true);
        home.SourceInitialized+=delegate { SetTitleBar(home); };
        // Only theme our dark WPF dialogs on the shell dispatcher.
        EventManager.RegisterClassHandler(typeof(Window),FrameworkElement.LoadedEvent,
            new RoutedEventHandler(delegate(object sender,RoutedEventArgs args){
                var w=sender as Window;
                if(w!=null && w!=home && w==args.OriginalSource && w.Dispatcher==home.Dispatcher)StyleDialog(w,palette);
            }));
        home.SizeChanged+=delegate {
            Find<UniformGrid>("Meters").Columns=home.ActualWidth<1030?2:4;
            Find<Border>("ShortcutHint").Visibility=home.ActualWidth<960?Visibility.Collapsed:Visibility.Visible;
            bool slim=home.ActualWidth<960;
            Find<DockPanel>("HeaderRow").Margin=slim?new Thickness(14,10,14,10):new Thickness(28,12,28,12);
            Find<Border>("BrandRule").Margin=new Thickness(0,4,slim?10:18,4);
            var logo=Find<Image>("Logo");
            logo.Width=slim?94:157;
            logo.Margin=new Thickness(0,0,slim?10:18,0);
            Find<Button>("Pro").Margin=new Thickness(slim?10:17,0,10,0);
            var searchBorder=Find<Border>("SearchBox");
            searchBorder.Width=Double.NaN;
            searchBorder.MaxWidth=304;
            searchBorder.HorizontalAlignment=HorizontalAlignment.Stretch;
            Find<TextBlock>("BrandTitle").FontSize=slim?16:23;
            Find<TextBlock>("BrandTopic").FontSize=slim?9:10;
            Find<TextBlock>("Threads").Visibility=slim?Visibility.Collapsed:Visibility.Visible;
            Find<TextBlock>("ContextHint").Visibility=home.ActualWidth<860?Visibility.Collapsed:Visibility.Visible;
        };
        Find<Grid>("Plot").SizeChanged+=delegate { DrawSamples(); };
        Find<Button>("Pause").Click+=delegate {
            paused=!paused;
            var button=Find<Button>("Pause");
            button.Content=paused?"\uE768":"\uE769";
            AutomationProperties.SetName(button,paused?"Live-Anzeige fortsetzen":"Live-Anzeige pausieren");
            ControlMonitor();
        };
        monitor.Interval=TimeSpan.FromSeconds(1.5);
        monitor.Tick+=delegate { Poll(); };
        home.Loaded+=delegate { ControlMonitor(); };
        home.StateChanged+=delegate { ControlMonitor(); };
        Find<Border>("Hero").IsVisibleChanged+=delegate { ControlMonitor(); };
        home.Closed+=delegate { disposed=true; generation++; monitor.Stop(); };
    }
    void ControlMonitor()
    {
        if(disposed) return;
        bool show=!paused && (checkingMonitor || (home.IsVisible && home.WindowState!=WindowState.Minimized && Find<Border>("Hero").IsVisible));
        if(!show){
            generation++;
            monitor.Stop();
            last=null;
            if(paused) Find<TextBlock>("Threads").Text=L("Anzeige pausiert","Display paused");
        } else if(!monitor.IsEnabled){
            history.Clear();
            DrawSamples();
            Find<TextBlock>("CpuValue").Text="…";
            monitor.Start();
            Poll();
        }
    }
    void Poll()
    {
        if(sampling || !monitor.IsEnabled || disposed) return;
        sampling=true;
        int token=generation;
        // The first IsVisibleChanged may precede the WPF synchronization
        // context. Always post the result to this window's actual dispatcher.
        var dispatcher=home.Dispatcher;
        Task.Run(new Func<ulong[]>(TGF.NativeEngine.Sample)).ContinueWith(task=>{
            Exception error=task.Exception==null?null:task.Exception.GetBaseException();
            if(dispatcher.HasShutdownStarted)return;
            dispatcher.BeginInvoke(new Action(delegate {
                sampling=false;
                if(token!=generation || disposed)return;
                if(error==null && task.Status==TaskStatus.RanToCompletion){
                    ShowSample(task.Result);
                    return;
                }
                last=null;
                history.Clear();
                DrawSamples();
                Find<TextBlock>("Threads").Text=L("Messung nicht verfügbar","Measurement unavailable");
                Find<TextBlock>("CpuValue").Text="–";
                Meter("Ram",0,0);
                Meter("Disk",0,0);
                Find<TextBlock>("Uptime").Text="–";
                Find<TextBlock>("Threads").ToolTip=error==null?L("Messung abgebrochen","Measurement canceled"):error.Message;
            }));
        },TaskScheduler.Default);
    }
    void WaitForMonitor()
    {
        var frame=new DispatcherFrame();
        var timer=new DispatcherTimer { Interval=TimeSpan.FromMilliseconds(20) };
        var sw=System.Diagnostics.Stopwatch.StartNew();
        timer.Tick+=delegate { if(!sampling || sw.ElapsedMilliseconds>5000) frame.Continue=false; };
        timer.Start();
        try { Dispatcher.PushFrame(frame); } finally { timer.Stop(); }
        if(sampling || last==null || last.Length!=10 || last[1]<last[0])throw new InvalidOperationException("Unvollständige Messung.");
    }
    static double CpuLoad(ulong[] before,ulong[] after)
    {
        if(before==null || after[0]<before[0] || after[1]<before[1] || after[2]<before[2])return double.NaN;
        double total=(double)(after[1]-before[1])+(after[2]-before[2]);
        double idle=after[0]-before[0];
        return total<=0 || idle>total ? double.NaN : 100*(total-idle)/total;
    }
    void Meter(string key,ulong total,ulong free)
    {
        bool ok=total!=0 && total!=ulong.MaxValue && free<=total;
        var fill=Find<Border>(key+"Fill");
        var text=Find<TextBlock>(key+"Text");
        double percent=ok?(double)(total-free)/total:0;
        fill.Width=Find<Border>(key+"Track").ActualWidth*percent;
        if(!ok){text.Text="–";text.ToolTip=L("Daten nicht verfügbar","Data unavailable");return;}
        double gib=1073741824d;
        text.Text=key=="Ram" ? String.Format("{0:N1} / {1:N1} GiB",(total-free)/gib,total/gib)
                            : String.Format(L("{0:N1} GiB frei","{0:N1} GiB free"),free/gib);
        text.ToolTip=String.Format(L("{0:P0} belegt · {1:N1} GiB gesamt","{0:P0} used · {1:N1} GiB total"),percent,total/gib);
    }
    void ShowSample(ulong[] data)
    {
        double cpu=CpuLoad(last,data);
        last=data;
        if(!double.IsNaN(cpu)){
            if(history.Count>=Capacity)history.Dequeue();
            history.Enqueue(cpu);
            DrawSamples();
        }
        Find<TextBlock>("CpuValue").Text=double.IsNaN(cpu)?"…":cpu.ToString("0.#")+" %";
        Find<TextBlock>("Threads").Text=(data[8]==ulong.MaxValue?"CPU":data[8]+L(" logische CPUs"," logical CPUs"))+"   ·   "+DateTime.Now.ToString("HH:mm:ss");
        Meter("Ram",data[3],data[4]);
        Meter("Disk",data[7],data[6]);
        var uptime=TimeSpan.FromMilliseconds(data[5]);
        var time=Find<TextBlock>("Uptime");
        time.Text=String.Format(L("Seit {0} h {1:00} min","Up for {0} h {1:00} min"),(long)uptime.TotalHours,uptime.Minutes);
        if(data[9]<=100)time.Text+=L("  ·  Akku ","  ·  Battery ")+data[9]+" %";
        time.ToolTip=time.Text+L(" seit dem letzten vollständigen Start"," since last full startup");
    }
    void DrawSamples()
    {
        var grid=Find<Grid>("Plot");
        double w=grid.ActualWidth,h=grid.ActualHeight;
        if(w<2 || h<2)return;
        var points=new PointCollection();
        var area=new PointCollection();
        int i=0;
        foreach(double p in history){
            double x=(w-2)*(Capacity-history.Count+i++)/(Capacity-1)+1;
            if(area.Count==0)area.Add(new Point(x,h));
            var pos=new Point(x,1+(h-2)*(1-p/100));
            points.Add(pos);area.Add(pos);
        }
        if(points.Count>0) area.Add(new Point(w-1,h));
        Find<Polyline>("CpuLine").Points=points;
        Find<Polygon>("CpuFill").Points=area;
    }
    void CheckMonitor()
    {
        if(TGF.NativeEngine.Version!="5.0")throw new InvalidOperationException("Rust-Kern nicht aktiv.");
        if(CpuLoad(new ulong[]{1,2,3},new ulong[]{51,62,43})!=50 ||
            !double.IsNaN(CpuLoad(new ulong[]{1,2,3},new ulong[]{1,2,3}))) throw new InvalidOperationException("CPU-Berechnung ungültig.");
        checkingMonitor=true;
        try{
            ControlMonitor();
            WaitForMonitor();
            var pause=Find<Button>("Pause");
            pause.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            if(!paused || monitor.IsEnabled)throw new InvalidOperationException("Messpause fehlgeschlagen.");
            pause.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            WaitForMonitor();
            if(paused || !monitor.IsEnabled)throw new InvalidOperationException("Fortsetzen fehlgeschlagen.");
        }finally{checkingMonitor=false;monitor.Stop();}
        Console.WriteLine("Rust 5.0 · x64 · "+TGF.NativeEngine.Fingerprint);
    }
}
