using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;

namespace TGF {
    // Keep CSV decoding and Windows process selection outside the native ABI.
    public sealed class FrameReader {
        public string[] Headers;
        public string[] Choices;
        public string Process;
        public double[] Values;
        public int Invalid, Unavailable, Selected, Above, LongestFrames;
        public double LongestMs;

        static string[] Fields(string line,char delimiter) {
            if(line.IndexOf('"')<0) return line.Split(delimiter);
            var fields=new List<string>();
            var value=new StringBuilder();
            bool quoted=false,closed=false;
            for(int i=0;i<line.Length;i++){
                char c=line[i];
                if(quoted){
                    if(c!='"')value.Append(c);
                    else if(i+1<line.Length && line[i+1]=='"'){value.Append('"');i++;}
                    else{quoted=false;closed=true;}
                }else if(c==delimiter){
                    fields.Add(value.ToString());value.Clear();closed=false;
                }else if(c=='"'){
                    if(closed || value.ToString().Trim().Length>0)throw new FormatException("Unerwartetes Anführungszeichen in der CSV-Datei.");
                    value.Clear();quoted=true;
                }else if(closed){
                    if(!char.IsWhiteSpace(c))throw new FormatException("Ungültige CSV-Spalte.");
                }else value.Append(c);
            }
            if(quoted)throw new FormatException("Nicht abgeschlossene CSV-Spalte.");
            fields.Add(value.ToString());
            return fields.ToArray();
        }
        static string Next(StringReader reader) {
            string line;
            while((line=reader.ReadLine())!=null){
                if(!String.IsNullOrWhiteSpace(line) && !line.TrimStart().StartsWith("//",StringComparison.Ordinal))return line;
            }
            return null;
        }
        static string At(string[] fields,int index) {
            return index<0 || index>=fields.Length?"":fields[index].Trim();
        }
        public static string[] Header(string text) {
            using(var reader=new StringReader(text)){
                var line=Next(reader);
                if(line==null)throw new FormatException("Leere Messung.");
                var parts=Fields(line.TrimStart('\uFEFF'),line.Contains(";")?';':',');
                var known=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                for(int i=0;i<parts.Length;i++){
                    parts[i]=parts[i].Trim();
                    if(parts[i].Length==0 || !known.Add(parts[i]))throw new FormatException("Spaltenname fehlt oder ist doppelt.");
                }
                return parts;
            }
        }
        public static FrameReader Parse(string text,string[] headers,string column,string metric,string process,double budget) {
            var result=new FrameReader{Headers=headers,Process=process};
            var indexes=new Dictionary<string,int>(StringComparer.OrdinalIgnoreCase);
            for(int i=0;i<headers.Length;i++)indexes.Add(headers[i],i);
            int field=indexes[column],app,pid,swap;
            if(!indexes.TryGetValue("Application",out app) && !indexes.TryGetValue("ProcessName",out app))app=-1;
            if(!indexes.TryGetValue("ProcessID",out pid))pid=-1;
            if(!indexes.TryGetValue("SwapChainAddress",out swap))swap=-1;
            bool game=metric=="Game", display=String.Equals(metric,"Display",StringComparison.OrdinalIgnoreCase);
            int rows=0,run=0;
            double runMs=0;
            var choices=new SortedSet<string>(StringComparer.OrdinalIgnoreCase);
            var values=new List<double>();
            using(var reader=new StringReader(text)){
                string first=Next(reader);
                char delimiter=first.Contains(";")?';':',';
                string line;
                while((line=Next(reader))!=null){
                    if(++rows>500000)throw new FormatException("Mehr als 500.000 Datenzeilen.");
                    var fields=Fields(line,delimiter);
                    if(fields.Length>headers.Length)throw new FormatException("Die Datenzeile hat mehr Felder als der Spaltenkopf.");
                    string key=game?"Cyberpunk2077.exe":app<0?"(single capture)":At(fields,app);
                    if(!game && app>=0){
                        if(pid>=0)key+=" [PID "+At(fields,pid)+"]";
                        if(At(fields,swap).Length>0)key+=" [Swapchain "+At(fields,swap)+"]";
                    }
                    choices.Add(key);
                    if(String.IsNullOrEmpty(result.Process))result.Process=key;
                    if(!String.Equals(key,result.Process,StringComparison.OrdinalIgnoreCase))continue;
                    int frame;
                    if(game && (!Int32.TryParse(At(fields,0),out frame) || frame!=result.Selected))throw new FormatException("Ungültige Frame-Reihenfolge in der Spielaufnahme.");
                    result.Selected++;
                    string raw=At(fields,field);
                    if(raw.Length==0 || String.Equals(raw,"N/A",StringComparison.OrdinalIgnoreCase)){
                        result.Unavailable++;run=0;runMs=0;continue;
                    }
                    if(delimiter==';')raw=raw.Replace(',','.');
                    double number;
                    if(!Double.TryParse(raw,NumberStyles.Float,CultureInfo.InvariantCulture,out number) || Double.IsNaN(number) || Double.IsInfinity(number) || number<0){
                        result.Invalid++;continue;
                    }
                    if(number==0 && (display || result.Selected==1)){
                        result.Unavailable++;run=0;runMs=0;continue;
                    }
                    if(number<=0){result.Invalid++;continue;}
                    values.Add(number);
                    if(number>budget){
                        result.Above++;run++;runMs+=number;
                        result.LongestFrames=Math.Max(result.LongestFrames,run);
                        result.LongestMs=Math.Max(result.LongestMs,runMs);
                    }else{run=0;runMs=0;}
                }
            }
            if(rows==0)throw new FormatException("Keine Datenzeilen.");
            result.Choices=new string[choices.Count];choices.CopyTo(result.Choices);
            result.Values=values.ToArray();
            return result;
        }
    }
}
