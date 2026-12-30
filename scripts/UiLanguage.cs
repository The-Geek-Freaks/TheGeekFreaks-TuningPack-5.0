using System;
using System.IO;
using System.Text;
using System.Linq;
using System.Text.RegularExpressions;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.ComponentModel;
using System.Windows.Threading;
using System.Runtime.CompilerServices;
using System.Web.Script.Serialization;
using System.Windows.Automation;
using System.Windows.Data;

// Keep PowerShell parameter values, selection keys, IDs and editable fields untouched.
// Only the WPF presentation of fixed application strings is translated.
public static class TgfLanguage
{
    static string Setting { get {return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"TGF5","language.txt");} }
    static string selected=Read();
    static readonly ConditionalWeakTable<Dispatcher,DispatcherTimer> Timers=new ConditionalWeakTable<Dispatcher,DispatcherTimer>();
    sealed class AppliedText { public string Original; public string Translation; }
    static readonly ConditionalWeakTable<DependencyObject,Dictionary<DependencyProperty,AppliedText>> Applied=new ConditionalWeakTable<DependencyObject,Dictionary<DependencyProperty,AppliedText>>();
    static readonly Lazy<Dictionary<string,string>> strings=new Lazy<Dictionary<string,string>>(Load);
    static readonly Dictionary<string,List<KeyValuePair<Regex,string>>> templates=new Dictionary<string,List<KeyValuePair<Regex,string>>>(StringComparer.Ordinal);
    public static bool English {get{return selected=="en";}}
    public static string Code {get{return selected;}}
    static string Read()
    {
        try{
            var f=new FileInfo(Setting);
            if(f.Exists && f.Length<=12 && (f.Attributes & FileAttributes.ReparsePoint)==0)
                return File.ReadAllText(Setting).Trim()=="en"?"en":"de";
        }catch(IOException){}catch(UnauthorizedAccessException){}
        return "de";
    }
    static string Valid(string code){
        if(code!="de" && code!="en")throw new ArgumentException("Language must be de or en.");
        return code;
    }
    public static void Override(string code){selected=Valid(code);}
    public static void Select(string code)
    {
        Valid(code);
        var dir=Directory.CreateDirectory(Path.GetDirectoryName(Setting));
        if((dir.Attributes & FileAttributes.ReparsePoint)!=0)throw new IOException("Invalid settings folder.");
        string tmp=Path.Combine(dir.FullName,Guid.NewGuid().ToString("N")+".lang");
        using(var file=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){
            var b=Encoding.ASCII.GetBytes(code);file.Write(b,0,b.Length);file.Flush(true);
        }
        try{
            if(File.Exists(Setting)){
                if((File.GetAttributes(Setting)&FileAttributes.ReparsePoint)!=0)throw new IOException("Invalid language file.");
                File.Replace(tmp,Setting,null);
            }else File.Move(tmp,Setting);
            selected=code;
        }finally{if(File.Exists(tmp))File.Delete(tmp);}
    }
    static Dictionary<string,string> Load()
    {
        var map=new Dictionary<string,string>(StringComparer.OrdinalIgnoreCase);
        string exe=typeof(TgfLanguage).Assembly.Location;
        string folder=Path.Combine(String.IsNullOrEmpty(exe)?AppDomain.CurrentDomain.BaseDirectory:Path.GetDirectoryName(exe),"src","i18n");
        var json=new JavaScriptSerializer();
        if(!Directory.Exists(folder))return map;
        foreach(string path in Directory.GetFiles(folder,"*.en.json").OrderBy(p=>p,StringComparer.Ordinal)){
            var f=new FileInfo(path);
            if(f.Length>2097152 || (f.Attributes&FileAttributes.ReparsePoint)!=0)throw new InvalidDataException(f.Name);
            foreach(var pair in json.Deserialize<Dictionary<string,string>>(File.ReadAllText(path,Encoding.UTF8))){
                if(String.IsNullOrWhiteSpace(pair.Key)||String.IsNullOrWhiteSpace(pair.Value))continue;
                // Formatted .NET strings (e.g. {0:N2}) are translated before formatting.
                // Only plain, consecutive placeholders can also match rendered values.
                map[pair.Key]=pair.Value;
                if(Regex.IsMatch(pair.Key,@"\{[0-9]+:"))continue;
                if(Regex.Matches(pair.Key,@"\{[0-5]\}").Cast<Match>().Where((m,i)=>m.Value!="{"+i+"}").Any())continue;
                if(pair.Key.Length>512 || !pair.Key.Contains("{0}"))continue;
                var parts=Regex.Split(pair.Key,@"(\{[0-5]\})");
                // Labels that start with an item count have no two-letter prefix.
                // Match only the number, never arbitrary profile names or paths.
                bool numeric=parts[0].Length==0 && parts.Length>=3 && parts[2].StartsWith(" ",StringComparison.Ordinal)
                    && !parts[2].Contains("Paket(e)");
                if(parts.Length>13 || (!numeric && parts[0].Length<2))continue;
                var re=new StringBuilder(@"\A");
                for(int i=0;i<parts.Length;i++)
                    re.Append((i%2)==0?Regex.Escape(parts[i]):(numeric && i==1?@"([0-9]{1,9})":@"([^\r\n]{1,160}?)"));
                string pref=numeric?"#":parts[0].Substring(0,2);
                if(!templates.ContainsKey(pref))templates[pref]=new List<KeyValuePair<Regex,string>>();
                templates[pref].Add(new KeyValuePair<Regex,string>(new Regex(re.Append(@"\z").ToString(),RegexOptions.CultureInvariant,TimeSpan.FromMilliseconds(8)),pair.Value));
            }
        }
        return map;
    }
    public static string Text(string value)
    {
        if(!English || String.IsNullOrWhiteSpace(value))return value;
        string translated;
        var map=strings.Value;
        if(map.TryGetValue(value,out translated))return translated;
        if(value.Length>6000)return value;
        if(value.Contains("\n"))return String.Join("\n",value.Split('\n').Select(Text));
        string plain=value.Trim();
        if(plain!=value)return value.Replace(plain,Text(plain));
        List<KeyValuePair<Regex,string>> list;
        if(plain.Length>=2 && plain.Length<=512 && templates.TryGetValue(Char.IsDigit(plain[0])?"#":plain.Substring(0,2),out list)){
            foreach(var x in list){
                try{
                    var match=x.Key.Match(plain);
                    if(match.Success)return Regex.Replace(x.Value,@"\{([0-5])\}",k=>match.Groups[Int32.Parse(k.Groups[1].Value)+1].Value);
                }catch(RegexMatchTimeoutException){}
            }
        }
        return value;
    }
    static void Label(DependencyObject target,DependencyProperty prop)
    {
        if(BindingOperations.IsDataBound(target,prop))return;
        var old=target.GetValue(prop) as string;
        Dictionary<DependencyProperty,AppliedText> known;
        AppliedText previous;
        bool tracked=Applied.TryGetValue(target,out known) && known.TryGetValue(prop,out previous);
        if(!English){
            if(tracked){
                previous=known[prop];known.Remove(prop);
                if(String.Equals(old,previous.Translation,StringComparison.Ordinal))target.SetCurrentValue(prop,previous.Original);
            }
            return;
        }
        if(tracked && String.Equals(old,known[prop].Translation,StringComparison.Ordinal))return;
        if(tracked)known.Remove(prop);
        if(String.IsNullOrWhiteSpace(old))return;
        var text=Text(old);
        if(text!=old){
            known=Applied.GetOrCreateValue(target);
            known[prop]=new AppliedText {Original=old,Translation=text};
            target.SetCurrentValue(prop,text);
        }
    }
    static void ShowText(TextBlock block)
    {
        if(block==null || block.IsMouseCaptured)return;
        if(!String.IsNullOrEmpty(block.Text) && block.Text.Length>6000)return;
        // Preserve run formatting and hyperlinks. Translate individual unbound runs;
        // never flatten a TextBlock because that would destroy its inline tree.
        if(block.Inlines.Count>1 || (block.Inlines.Count==1 && !(block.Inlines.FirstInline is System.Windows.Documents.Run))){
            TranslateInlines(block.Inlines);
            return;
        }
        var parent=block.TemplatedParent as ContentPresenter;
        if(parent!=null && parent.Content is string){
            // ContentPresenter creates an unbound visual label even for a bound button.
            Label(block,TextBlock.TextProperty);
        }else if(!BindingOperations.IsDataBound(block,TextBlock.TextProperty)){
            Label(block,TextBlock.TextProperty);
        }
    }
    static void TranslateInlines(System.Windows.Documents.InlineCollection inlines)
    {
        foreach(var inline in inlines.Cast<System.Windows.Documents.Inline>().ToArray()){
            var run=inline as System.Windows.Documents.Run;
            if(run!=null){Label(run,System.Windows.Documents.Run.TextProperty);continue;}
            var span=inline as System.Windows.Documents.Span;
            if(span!=null)TranslateInlines(span.Inlines);
        }
    }
    static void ApplyVisual(FrameworkElement obj)
    {
        if(obj is Window)Label(obj,Window.TitleProperty);
        if(obj.ToolTip is string)Label(obj,FrameworkElement.ToolTipProperty);
        if(obj is Control)Label(obj,AutomationProperties.NameProperty);
        var block=obj as TextBlock;
        if(block==null)return;
        ShowText(block);
        if(!String.IsNullOrEmpty(block.Name) && !BindingOperations.IsDataBound(block,TextBlock.TextProperty)
            && !(bool)block.GetValue(Watching)){
            block.SetValue(Watching,true);
            TextDescriptor.AddValueChanged(block,UpdateLabel);
            block.Unloaded+=RemoveLabel;
        }
    }
    static readonly DependencyProperty Watching=DependencyProperty.RegisterAttached("Watching",typeof(bool),typeof(TgfLanguage),new PropertyMetadata(false));
    static readonly DependencyPropertyDescriptor TextDescriptor=DependencyPropertyDescriptor.FromProperty(TextBlock.TextProperty,typeof(TextBlock));
    static void UpdateLabel(object sender,EventArgs args){ShowText(sender as TextBlock);}
    static void RemoveLabel(object sender,RoutedEventArgs args){
        var b=(TextBlock)sender;
        TextDescriptor.RemoveValueChanged(b,UpdateLabel);b.Unloaded-=RemoveLabel;b.ClearValue(Watching);
    }
    public static void Attach()
    {
        Timers.GetValue(Dispatcher.CurrentDispatcher, d=>{
            var timer=new DispatcherTimer(DispatcherPriority.Background,d);
            timer.Interval=TimeSpan.FromMilliseconds(350);
            timer.Tick+=delegate {Refresh();};
            timer.Start();
            d.ShutdownStarted+=delegate {timer.Stop();};
            return timer;
        });
    }
    public static void Refresh()
    {
        foreach(PresentationSource source in PresentationSource.CurrentSources){
            if(!source.CheckAccess() || source.IsDisposed)continue;
            var root=source.RootVisual as FrameworkElement;
            if(root==null || !root.IsVisible || root.FindName("QuickStart")!=null)continue;
            Visit(root);
        }
    }
    static void Visit(DependencyObject node)
    {
        if(node is PasswordBox || node is RichTextBox)return;
        var box=node as TextBox;
        if(box!=null){
            // Only static, read-only explanatory copy. Never replace the user's input or exported data.
            Dictionary<DependencyProperty,AppliedText> boxApplied;
            bool restoring=Applied.TryGetValue(box,out boxApplied) && boxApplied.ContainsKey(TextBox.TextProperty);
            if(box.IsReadOnly && (box.Name=="Detail" || box.Name=="Details" || box.Name=="HelpText")
                && !box.IsFocused && box.Text.Length<2048 && (restoring || (English && strings.Value.ContainsKey(box.Text))))
                Label(box,TextBox.TextProperty);
            return;
        }
        var fe=node as FrameworkElement;
        if(fe!=null){
            if(!fe.IsVisible)return;
            ApplyVisual(fe);
        }
        int count=VisualTreeHelper.GetChildrenCount(node);
        for(int i=0;i<count;i++)Visit(VisualTreeHelper.GetChild(node,i));
    }
    public static void TranslateWindow(Window window)
    {
        if(window==null)return;
        Label(window,Window.TitleProperty);
        Walk(window);
    }
    static void Walk(DependencyObject node)
    {
        if(node is TextBlock)ShowText((TextBlock)node);
        var element=node as FrameworkElement;
        if(element!=null && element.ToolTip is string)Label(node,FrameworkElement.ToolTipProperty);
        foreach(var obj in LogicalTreeHelper.GetChildren(node)){
            var child=obj as DependencyObject;
            if(child!=null)Walk(child);
        }
    }
}
