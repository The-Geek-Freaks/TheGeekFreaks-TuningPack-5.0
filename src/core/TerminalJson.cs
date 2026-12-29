using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

// Track token positions so setting one top-level preference does not reserialize
// user profiles, shell command lines, key bindings, comments or whitespace.
namespace TGF {
    public sealed class TerminalJson {
        sealed class Member {
            public int Key, Start, End, NextComma=-1, PreviousComma=-1;
        }
        readonly Dictionary<string,Member> members=new Dictionary<string,Member>(StringComparer.Ordinal);
        readonly string source;
        int pos,open;
        static readonly Regex scalar=new Regex(@"\G(?:true|false|null|-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?)",RegexOptions.CultureInvariant);
        public TerminalJson(string text) {
            if(String.IsNullOrEmpty(text)||text.Length>2097152)throw new InvalidDataException("Leere oder zu große Terminal-Datei.");
            source=text;
            if(source[0]=='\uFEFF')pos++;
            Skip();open=pos;
            if(Peek()!='{')Invalid();
            Object(0);
            Skip();
            if(pos!=source.Length)Invalid();
        }
        char Peek() { return pos<source.Length?source[pos]:'\0'; }
        void Invalid(){throw new InvalidDataException("Ungültiges Terminal-JSON an Position "+pos+".");}
        void Skip() {
            while(pos<source.Length){
                char c=Peek();
                if(c==' '||c=='\r'||c=='\n'||c=='\t'){pos++;continue;}
                if(c!='/'||pos+1>=source.Length)return;
                if(source[pos+1]=='/'){
                    pos+=2;
                    while(pos<source.Length&&Peek()!='\r'&&Peek()!='\n')pos++;
                } else if(source[pos+1]=='*'){
                    int end=source.IndexOf("*/",pos+2,StringComparison.Ordinal);
                    if(end<0)Invalid();
                    pos=end+2;
                } else return;
            }
        }
        string StringToken(){
            if(Peek()!='"')Invalid();
            pos++;
            var b=new StringBuilder();
            while(pos<source.Length){
                char c=source[pos++];
                if(c=='"')return b.ToString();
                if(c<32)Invalid();
                if(c!='\\'){b.Append(c);continue;}
                if(pos>=source.Length)Invalid();
                c=source[pos++];
                if(c=='u'){
                    if(pos+4>source.Length)Invalid();
                    int code=0;
                    for(int i=0;i<4;i++){
                        char digit=source[pos++];
                        int val="0123456789abcdef".IndexOf(Char.ToLowerInvariant(digit));
                        if(val<0)Invalid();
                        code=code*16+val;
                    }
                    b.Append((char)code);
                } else {
                    int i="\"\\/bfnrt".IndexOf(c);
                    if(i<0)Invalid();
                    b.Append("\"\\/\b\f\n\r\t"[i]);
                }
            }
            Invalid();return null;
        }
        void Value(int depth) {
            if(depth>100)Invalid();
            Skip();
            switch(Peek()){
                case '"':StringToken();return;
                case '{':Object(depth);return;
                case '[':
                    pos++;Skip();
                    while(Peek()!=']'){
                        Value(depth+1);Skip();
                        if(Peek()==']')break;
                        if(Peek()!=',')Invalid();
                        pos++;Skip();
                    }
                    pos++;return;
                default:
                    var m=scalar.Match(source,pos);
                    if(!m.Success)Invalid();
                    pos+=m.Length;return;
            }
        }
        void Object(int depth){
            pos++;Skip();
            int prev=-1;
            while(Peek()!='}'){
                var member=new Member {Key=pos,PreviousComma=prev};
                string key=StringToken();
                Skip();if(Peek()!=':')Invalid();
                pos++;Skip();
                member.Start=pos;
                Value(depth+1);
                member.End=pos;
                Skip();
                if(depth==0){
                    if(members.ContainsKey(key))throw new InvalidDataException("Doppelter Schlüssel im Terminal-Profil.");
                    members.Add(key,member);
                }
                if(Peek()=='}')break;
                if(Peek()!=',')Invalid();
                prev=member.NextComma=pos++;
                Skip();
            }
            pos++;
        }
        public string Read(string key){
            Member entry;
            if(!members.TryGetValue(key,out entry))return null;
            return source.Substring(entry.Start,entry.End-entry.Start);
        }
        public string Change(string key,string token,bool remove){
            if(!Regex.IsMatch(key,@"\A[a-zA-Z][a-zA-Z0-9]*\z"))Invalid();
            if(!remove&&!Regex.IsMatch(token,@"\A(?:true|false|[0-9]{1,6}|""[A-Za-z]+""|null)\z"))Invalid();
            Member entry;
            string result;
            if(members.TryGetValue(key,out entry)){
                if(!remove)result=source.Remove(entry.Start,entry.End-entry.Start).Insert(entry.Start,token);
                else {
                    int begin=entry.Key;
                    if(begin>=5&&source.Substring(begin-5,5)=="\n    "){
                        begin-=5;
                        if(begin>0&&source[begin-1]=='\r')begin--;
                    }
                    result=source;
                    if(entry.NextComma>=0)result=result.Remove(entry.NextComma,1);
                    result=result.Remove(begin,entry.End-begin);
                    if(entry.NextComma<0&&entry.PreviousComma>=0)result=result.Remove(entry.PreviousComma,1);
                }
            } else {
                if(remove)return source;
                string newline=source.Contains("\r\n")?"\r\n":"\n";
                result=source.Insert(open+1,newline+"    \""+key+"\": "+token+(members.Count>0?",":""));
            }
            if(new TerminalJson(result).Read(key)!=(remove?null:token))Invalid();
            return result;
        }
    }
}
