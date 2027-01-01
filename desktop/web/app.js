'use strict';
const $ = s => document.querySelector(s);
const main = $('#content'), statusBar = $('#status'), modal = $('dialog');
let lang = navigator.language.startsWith('de') ? 'de' : 'en';
let tab='home', busy=false, closed=false, machine, catalog, runs=[], filter='', kind='cpu';
let selected=new Set();
let dnsStatus=null;
const fragment=location.hash.slice(1);
if(fragment) history.replaceState(null,'','/');
const token=fragment||sessionStorage.getItem('tgf5-key');
if(token) sessionStorage.setItem('tgf5-key',token);
const t=(de,en)=>lang==='de'?de:en;
const local=x=>x[lang];
const date=x=>new Date(x).toLocaleString(lang);
const number=x=>x.toLocaleString(lang,{maximumFractionDigits:2});
const size=x=>x?number(x/1024)+' GiB':'—';
const state=x=>x.present?x.value:t('Systemvorgabe','System default');
const pages={
 home:['Übersicht','Overview'], guide:['Einfach starten','Get started'],
 tweaks:['Tweaks & Profile','Tweaks & profiles'], bench:['Benchmarks','Benchmarks'],
 network:['Netzwerk & DNS','Network & DNS'], undo:['Rücknahme','Undo'],
 online:['Toplisten','Leaderboards'], apps:['Pakete','Packages']
};
const groups={motion:['Bewegung','Motion'],focus:['Fokus','Focus'],input:['Eingabe','Input'],
 files:['Dateien','Files'],privacy:['Privatsphäre','Privacy'],power:['Energie','Power'],workspace:['Arbeitsfläche','Workspace']};
const errors={
 community:['Community nicht erreichbar oder Anfrage abgelehnt. Prüfe die Liste und deine Löschbelege.','Community unavailable or request declined. Check the board and your removal receipts.'],
 share:['Freigabe nicht bestätigt. Prüfe zuerst die Liste und deine Löschbelege, bevor du erneut sendest.','Sharing unconfirmed. Check the board and your removal receipts before resubmitting.'],
 packages:['Paketliste nicht verfügbar. Unter macOS wird Homebrew benötigt, unter Linux APT mit dpkg.','Package list unavailable. Requires Homebrew on macOS or APT and dpkg on Linux.'],
 packageAction:['Paketaktion nicht bestätigt. Prüfe den Bestand, die Berechtigungen und die Abhängigkeiten.','Package change not confirmed. Check inventory, permissions and dependencies.'],
 selection:['Diese Auswahl ist ungültig.','This selection is invalid.'],
 read:['Die Einstellung ist nicht mehr lesbar. Prüfe deine Sitzung.','The setting is no longer readable. Check your session.'],
 conflict:['Ein Wert hat sich geändert oder die Vorschau ist abgelaufen. Prüfe die Auswahl erneut.','A value has changed or the preview has expired. Review your selection again.'],
 store:['Lokale Daten sind beschädigt oder nicht zugänglich. Prüfe den TGF5-Konfigurationsordner.','Local data is damaged or inaccessible. Check your TGF5 configuration folder.'],
 write:['Speichern fehlgeschlagen. Prüfe die letzte Sitzung unter Rücknahme.','Could not save. Check the last session under Undo.'],
 busy:['Eine Aktion läuft bereits.','An action is already running.'],
 session:['Die Verbindung ist abgelaufen. Starte das Programm erneut.','Session expired. Relaunch the app.'],
 profile:['Dieses Profil enthält unbekannte, doppelte oder nicht verfügbare Einträge oder passt nicht zum System.','The profile has unknown, duplicate or unavailable settings or targets another system.'],
 failed:['Die Aktion ist fehlgeschlagen. Prüfe den Systemzustand.','The action failed. Check your system.'],
 dnsUnknown:['DNS-Änderung nicht bestätigt oder Zustand unklar. Lies den DNS-Zustand erneut, bevor du es wiederholst.','DNS change was not confirmed or the state is unclear. Read DNS status again before retrying.']
};
function el(tag,cls='',...parts){
 const x=document.createElement(tag); if(cls)x.className=cls;
 for(const p of parts)if(p!==null&&p!==undefined)x.append(p);
 return x;
}
function btn(label,fn,cls=''){
 const b=el('button',cls,label); b.type='button'; b.onclick=fn; return b;
}
const p=s=>el('p','',s), hint=s=>el('p','hint',s), box=(...x)=>el('section','box',...x);
const row=(...x)=>el('div','row',...x), actions=(...x)=>el('div','actions',...x);
const title=s=>el('h2','heading',s);
const text=s=>el('strong','',s);
const sub=s=>el('small','',s);
function say(message,cls=''){statusBar.textContent=message; statusBar.className=cls;}
async function call(op,data={}){
 let response;
 try{response=await fetch('/api/'+op,{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(data)});}
 catch{throw Error('session');}
 if(response.status===403)throw Error('session');
 const output=await response.json();
 if(!response.ok)throw Error(output.error||'failed');
 return output;
}
async function task(label,fn){
 if(busy||closed)return;
 busy=true; say(label,'loading');
 for(const item of [main,$('header'),$('nav')])item.inert=true;
 document.body.setAttribute('aria-busy','true');
 try{
  const result=await fn(); if(!closed)say(result||t('Bereit','Ready'));
 }catch(e){say(t(...(errors[e.message]||errors.failed)),'error');}
 finally{
  busy=false;document.body.removeAttribute('aria-busy');
  if(!closed)for(const item of [main,$('header'),$('nav')])item.inert=false;
 }
}
function confirmWith(heading,body,ok,fn){
 $('#modalHeading').textContent=heading; $('#modalBody').replaceChildren(...body);
 $('#cancel').textContent=t('Abbrechen','Cancel');
 $('#cancel').onclick=()=>modal.close();
 $('#confirm').textContent=ok;
 $('#confirm').onclick=()=>{modal.close();fn();};
 modal.showModal();
}
function save(name,obj){
 const panel=window.webkit?.messageHandlers?.tgfSave;
 if(!panel){say(t('Bitte zum Speichern das TGF-Fenster verwenden.','Save from the TGF application window.'),'error');return}
 panel.postMessage(name+'\n'+JSON.stringify(obj,null,2));
}
window.tgfSaved=ok=>say(ok?t('JSON gespeichert.','JSON saved.'):t('Speichern fehlgeschlagen.','Could not save JSON.'),ok?'':'error');
function visit(page){
 tab=page; filter='';render(); window.scrollTo(0,0);main.focus({preventScroll:true});
}
function tile(tag,label,desc,fn){
 const b=btn('',fn,'tile'); b.append(el('span','label',tag),text(label),el('span','',desc));return b;
}
function stat(label,value,note,ratio){
 const x=el('div','stat',el('span','label',label),el('b','',value),sub(note));
 if(Number.isFinite(ratio)){const m=el('meter');m.value=Math.min(1,Math.max(0,ratio));m.setAttribute('aria-label',label);x.append(m);}
 return x;
}
function render(){
 document.documentElement.lang=lang;
 $('nav').setAttribute('aria-label',t('Bereiche','Pages'));
 $('.skip').textContent=t('Zum Inhalt','Skip to content');
 $('#language').textContent=t('EN','DE');
 $('#language').setAttribute('aria-label',t('Switch to English','Auf Deutsch umstellen'));
 $('#exit').title=t('Beenden','Quit');
 $('#exit').textContent=$('#exit').title;
 $('#local').textContent=t('Lokale Sitzung · 30 Minuten Leerlauf bis zum Beenden','Local session · closes after 30 minutes idle');
 $('nav').replaceChildren(...Object.entries(pages).map(([id,label])=>{
  const b=btn(t(...label),()=>visit(id)); if(id===tab)b.setAttribute('aria-current','page');return b;
 }));
 main.replaceChildren();
 if(!machine||!catalog){main.append(btn(t('Erneut versuchen','Retry'),refresh));return;}
 $('#platform').textContent=(catalog.os==='darwin'?'macOS':'Linux')+' · '+machine.architecture;
 ({home,guide,tweaks,bench,network,undo,online,apps})[tab]();
}
function refresh(){
 task(t('System und Einstellungen werden gelesen …','Reading system and settings …'),async()=>{
  machine=await call('system');
  catalog=await call('options');
  prune();render();
  runs=await call('runs');
  if(tab==='bench'||tab==='network')render();
  if(!updateStarted){updateStarted=true;setTimeout(()=>openUpdates(true),1200);}
  if(catalog.options.length&&machine.threads&&main.childElementCount)window.webkit?.messageHandlers?.tgfReady?.postMessage('ready');
  return t('System geprüft · Keine Änderungen vorgenommen','System checked · No changes made');
 });
}
const available=()=>catalog.options.filter(x=>x.available);
const option=id=>catalog.options.find(x=>x.id===id);
const prune=()=>{selected=new Set([...selected].filter(id=>option(id)?.available));};
function home(){
 const m=machine;
 main.append(el('section','stats',
  stat('System',catalog.os==='darwin'?'macOS':'Linux',[m.desktop,m.architecture].filter(Boolean).join(' · ')),
  stat('CPU',m.cpu||m.architecture,m.threads+' Threads'),
  stat('RAM',size(m.memoryMiB),m.availableMiB?size(m.availableMiB)+t(' verfügbar',' available'):t('Arbeitsspeicher','Physical memory'),m.availableMiB?1-m.availableMiB/m.memoryMiB:null),
  stat(t('Systemlaufwerk','System drive'),m.diskMiB?number(m.freeMiB/1024)+' GiB '+t('frei','free'):'—',size(m.diskMiB)+t(' gesamt',' total'),m.diskMiB?1-m.freeMiB/m.diskMiB:null)
 ));
 main.append(el('section','box banner',el('div','kicker',t('Einfach starten','Get started')),
  el('h2','',t('Was möchtest du verbessern?','What would you like to improve?')),
  p(t('Wähle ein Ziel und prüfe jede Änderung, bevor du sie übernimmst.','Pick a goal and review each change before applying it.')),
  actions(btn(t('Ziel auswählen','Choose a goal'),()=>visit('guide'),'primary'),btn(t('Alle Einstellungen','Browse settings')+' · '+available().length,()=>visit('tweaks')),btn(t('Neu prüfen','Rescan'),refresh))
 ));
 main.append(title(t('Werkzeuge','Tools')),el('section','grid',
  tile('CPU · RAM · '+t('Laufwerk','Drive'),t('Leistung messen','Measure performance'),t('Vergleiche aktuelle und frühere Messungen.','Compare current and previous measurements.'),()=>visit('bench')),
  tile(t('Netzwerk','Network'),t('DNS vergleichen','Compare DNS'),t('Prüfe Adapter, Antwortzeiten und Ausfälle.','Check adapters, response times and failures.'),()=>visit('network')),
  tile(t('Verlauf','History'),t('Änderungen zurücknehmen','Undo changes'),catalog.history.length+t(' gespeicherte Sitzungen',' saved sessions'),()=>visit('undo'))
 ));
 const x=box(el('h3','',t('Systemcheck','System check')),p('GPU · '+(m.gpu||'—')+' · '+t('Laufzeit','Uptime')+' · '+(m.uptimeSec?number(m.uptimeSec/3600)+' h':'—')));
 for(const a of m.advice)x.append(el('p',a.level==='warn'?'warn':'',local(a)));
 x.append(actions(btn(t('Lokalen Bericht speichern','Save local report'),()=>save('System',m))));main.append(x);
}
function guide(){
 main.append(title(t('1 · Ziel auswählen','1 · Choose a goal')),hint(t('Die Auswahl ersetzt deine aktuelle Vorauswahl. Im nächsten Schritt kannst du sie anpassen.','Your selection will be replaced. Adjust it in the next step.')));
 const profiles=[
  ['workspace',t('Arbeitsfläche ordnen','Organize the desktop'),t('Mehr Übersicht bei Fenstern und Arbeitsflächen.','Simplify windows and workspaces.')],
  ['files',t('Dateien verwalten','Manage files'),t('Pfade, Dateiansichten und Navigation.','Paths, file views and navigation.')],
  ['input',t('Eingabe anpassen','Adjust input'),t('Tastatur oder Zeigegerät anpassen.','Tune your keyboard or pointing device.')],
  ['focus',t('Konzentriert arbeiten','Stay focused'),t('Arbeitsumgebung für weniger Ablenkung prüfen.','Review changes to reduce distractions.')],
  ['privacy',t('Bildschirm teilen','Share your screen'),t('Weniger private Inhalte auf dem Bildschirm.','Limit personal information on screen.')],
  ['motion',t('Weniger Bewegung','Reduce motion'),t('Animationen und Effekte prüfen.','Review animations and effects.')],
  ['power',t('Energie ausbalancieren','Balance power use'),t('Ausgewogenes Energieprofil prüfen.','Review the balanced power profile.')]
 ];
 const g=el('div','grid heading');
 for(const [group,name,desc] of profiles){
  const found=available().filter(o=>o.group===group);
  if(found.length)g.append(tile(found.length+t(' Optionen',' options'),name,desc,()=>{
   selected=new Set(found.map(o=>o.id));visit('tweaks');
  }));
 }
 g.append(tile(t('Nur messen','Measure only'),t('Ausgangswert ermitteln','Measure a baseline'),t('Zuerst Leistung messen und später vergleichen.','Check performance before changing anything.'),()=>visit('bench')));
 main.append(g);if(!available().length)main.append(unavailable());
}
function unavailable(){
 return hint(t('Keine passenden Einstellungen gefunden. Prüfe die aktive Desktop-Sitzung und die im Handbuch aufgeführten Werkzeuge. Diagnose und Messungen sind weiterhin verfügbar.','No compatible settings detected. Check the active desktop session and tools listed in the manual. Diagnostics and benchmarks are still available.'));
}
function delta(a,b){return el('span','value',state(a)+' → '+state(b));}
function review(){
 task(t('Prüfe gespeicherte Werte …','Checking saved values …'),async()=>{
  const data=await call('preview',{ids:[...selected]});
  if(!data.changes.length)return t('Alle ausgewählten Werte sind bereits gesetzt.','All selected values are already set.');
  confirmWith(t('3 · Änderungen prüfen','3 · Review changes'),[
   hint(t('Nur abweichende Werte werden gesichert und geändert. Bei einem Fehler bleiben bereits ausgeführte Schritte unter Rücknahme verfügbar.','Only differences will be saved and applied. If a step fails, earlier changes remain available under Undo.')),
   ...data.changes.map(c=>row(text(local(option(c.id).name)),sub(local(option(c.id).detail)),delta(c.from,c.to)))
  ],t('Jetzt anwenden','Apply now'),()=>mutate('apply',{ticket:data.ticket}));
 });
}
function mutate(op,data){
 task(t('Änderungen werden geprüft …','Verifying changes …'),async()=>{
  try{await call(op,data); selected.clear();tab='undo';}
  finally{catalog=await call('options');prune();render();}
  return op==='undo'?t('Rücknahme geprüft.','Undo verified.'):t('Änderungen gespeichert und geprüft.','Changes saved and verified.');
 });
}
function tweaks(){
 main.append(title(t('2 · Tweaks & Profile','2 · Tweaks & profiles')),hint(t('Links steht der gespeicherte Wert, rechts das Ziel. Systemvorgabe bedeutet, dass kein eigener Wert gespeichert ist.','Saved value on the left, target on the right. System default means there is no user override.')));
 const find=el('input');find.type='search';find.placeholder=t('Einstellung suchen','Search settings');find.setAttribute('aria-label',find.placeholder);find.value=filter;
 const preview=btn('',review,'primary');
 const download=btn(t('Profil speichern','Save profile'),()=>save('Profile',{format:'tgf-desktop/5.0',os:catalog.os,ids:[...selected]}));
 const load=el('input');load.type='file';load.hidden=true;load.accept='.json';
 load.onchange=async()=>{
  const file=load.files[0];if(!file)return;
  try{
   if(file.size>16384)throw Error();
   const obj=JSON.parse(await file.text());
   if(obj?.format!=='tgf-desktop/5.0'||obj.os!==catalog.os||!Array.isArray(obj.ids)||!obj.ids.length||new Set(obj.ids).size!==obj.ids.length||obj.ids.some(id=>!option(id)?.available)||Object.keys(obj).length!==3)throw Error();
   selected=new Set(obj.ids);filter='';render();say(t('Profil geladen. Es wurde nichts angewendet.','Profile loaded. Nothing was applied.'));
  }catch{say(t(...errors.profile),'error');}finally{load.value='';}
 };
 const list=el('div');
 const clear=btn(t('Zurücksetzen','Clear selection'),()=>{selected.clear();draw();});
 function count(){
  preview.textContent=t('Vorschau','Preview')+' · '+selected.size;
  clear.disabled=preview.disabled=download.disabled=!selected.size;
 }
 function draw(){
  count();list.replaceChildren();
  const options=available().filter(o=>[local(o.name),local(o.detail),o.id,t(...groups[o.group])].join(' ').toLowerCase().includes(filter.toLowerCase()));
  options.sort((a,b)=>Number(selected.has(b.id))-Number(selected.has(a.id)));
  for(const o of options){
   const check=el('input');check.type='checkbox';check.checked=selected.has(o.id);
   check.onchange=()=>{if(check.checked)selected.add(o.id);else selected.delete(o.id);count();};
   list.append(el('label','row',check,el('span','',el('span','label',t(...groups[o.group])),el('br'),text(local(o.name)),sub(local(o.detail)),delta(o.current,o.target))));
  }
  if(!options.length)list.append(available().length?hint(t('Kein Treffer.','No matches.')):unavailable());
 }
 find.oninput=()=>{filter=find.value;draw();};
 const shareProfile=btn(t('Profil teilen','Share profile'),()=>{boardKind='profile';visit('online');});
 main.append(actions(find,preview,clear,download,btn(t('Profil laden','Load profile'),()=>load.click()),shareProfile,load),list);
 const locked=catalog.options.filter(x=>!x.available);
 if(locked.length)main.append(el('details','box',el('summary','',t('Nicht verfügbar','Unavailable')+' · '+locked.length),hint(t('Desktop, Werkzeug, Berechtigungen oder Datentyp nicht unterstützt.','Desktop, utility, permission or value type unsupported.')),...locked.map(o=>p(local(o.name)))));
 draw();
}
function undo(){
 main.append(title(t('Rücknahme','Undo')),hint(t('Die letzte Sitzung wird zuerst zurückgenommen. Hat sich ein Wert inzwischen geändert, stoppt die Rücknahme.','The most recent session is undone first. If another value has been set in the meantime, recovery stops.')));
 if(!catalog.history.length)main.append(box(p(t('Es sind keine Änderungen offen.','There are no pending changes.')),actions(btn(t('Einstellungen ansehen','Browse settings'),()=>visit('tweaks')))));
 for(const [index,batch] of [...catalog.history].reverse().entries()){
  const items=()=>batch.changes.map(c=>row(text(local(option(c.id).name)),sub(t('Gesichertes Ziel → ursprünglicher Wert','Saved target → original value')),delta(c.to,c.from)));
  const x=box(el('h3','',date(batch.time)),...items());
  if(!index)x.append(actions(btn(t('Sitzung zurücknehmen','Undo session'),()=>confirmWith(t('Ursprüngliche Werte wiederherstellen?','Restore original values?'),items(),t('Wiederherstellen','Restore'),()=>mutate('undo',{time:batch.time})),'primary')));
  main.append(x);
 }
}
const names={cpu:['CPU · Kompression','CPU · Compression'],memory:['RAM · Kopiertest','RAM · Copy'],disk:['Laufwerk · Schreiben','Drive · Write'],dns:['DNS-Test','DNS test']};
function results(test){
 const series=runs.filter(r=>r.kind===test).reverse();
 if(!series.length){main.append(hint(t('Noch keine Messung gespeichert.','No saved measurement yet.')));return;}
 const latest=series[0];
 const dns=test==='dns';
 const fmt=r=>r.samples?number(r.value)+' '+r.unit:'—';
 const x=box(el('h3','',t(...names[test])+' · '+date(latest.time)),
  hint(dns?t('Kleiner ist schneller. Ausfälle zählen zuerst. P95 ist der höchste erfolgreiche Wert. Anbieterpaare werden mit je drei Domains pro Server geprüft; System nutzt den aktuellen Resolver.','Lower is faster. Failures rank first. P95 is the slowest successful sample. Provider pairs are tested with three domains per server; System uses the current resolver.'):t('Höher ist schneller. Median der Durchläufe.','Higher is faster. Median across runs.')));
 const sorted=[...latest.rows].sort((a,b)=>a.failed-b.failed||a.value-b.value);
 if(dns){
  const complete=r=>r.failed===0&&r.samples===(r.name==='System'?3:6);
  const best=sorted.find(complete);
  const unfiltered=sorted.find(r=>complete(r)&&['Cloudflare','Google','Quad9 unfiltered'].includes(r.name));
  x.append(p(best?t('Schnellster vollständiger Durchlauf · ','Fastest complete run · ')+best.name:t('Kein Anbieter hat alle Abfragen beantwortet.','No provider completed every query.')));
  x.append(p(unfiltered?t('Schnellste ungefilterte Alternative · ','Fastest unfiltered alternative · ')+unfiltered.name:t('Keine vollständig gemessene ungefilterte Alternative.','No fully measured unfiltered alternative.')));
  x.append(hint(t('Kurze Stichprobe: Kein Nachweis für Dauerleistung, Datenschutz oder Filterwirkung.','Short sample: not proof of sustained performance, privacy, or filtering.')));
 }
 for(const item of sorted){
  const old=series[1]?.rows.find(r=>r.name===item.name);
  const a=row(el('div','line',text(dns?item.name:t(...names[test])),el('b','positive',fmt(item))),
   sub(t('Erfolgreich','Successful')+' '+item.samples+' / '+(item.samples+item.failed)+(dns?' · P95 '+(item.samples?number(item.p95)+' ms':'—'):'')));
  if(old&&old.samples>0&&item.samples>0&&old.value>0&&!old.failed&&!item.failed&&(!dns||old.samples===item.samples)){
   const diff=100*(item.value-old.value)/old.value;
   a.append(p(t('Vorher','Previous')+' · '+fmt(old)+' · '+date(series[1].time)),
    el('b',diff===0?'':(diff<0)===item.lowerBetter?'positive':'warn',(diff>0?'+':'')+number(diff)+' % '+(dns?t('Antwortzeit','response time'):t('Durchsatz','throughput'))));
  }
  x.append(a);
 }
 x.append(actions(btn(t('Messverlauf speichern','Export history'),()=>save(test,series)),btn(t('Zur Topliste','Leaderboard'),()=>{boardKind=test;visit('online');})));
 main.append(x);
 if(series.length>1){
  const archive=el('details','box',el('summary','',t('Frühere Messungen','Previous runs')+' · '+(series.length-1)));
  for(const entry of series.slice(1))archive.append(row(text(date(entry.time)),...entry.rows.map(r=>sub((dns?r.name+' · ':'')+fmt(r)+' · '+r.samples+'/'+(r.samples+r.failed)))));
  main.append(archive);
 }
}
function measure(test){
 task(t('Messung läuft …','Measuring …'),async()=>{
  runs=await call('measure',{kind:test});render();
  return t('Messung beendet. Ergebnisse lokal gespeichert.','Finished. Results saved locally.');
 });
}
function bench(){
 main.append(title('Benchmarks'),hint(t('Wiederhole denselben Test vor und nach einer Änderung. Halte andere Lasten möglichst gleich. Die letzten 100 Messungen bleiben auf diesem Gerät.','Repeat a test before and after a change with similar background activity. The last 100 runs stay on this device.')));
 const explain={cpu:['3 × 4 MiB mit gzip komprimieren.','Compress 3 × 4 MiB using gzip.'],memory:['4 × 32 MiB im RAM kopieren.','Copy 4 × 32 MiB in RAM.'],disk:['3 × 8 MiB in eine temporäre Datei schreiben und synchronisieren. Der Cache beeinflusst die Messung.','Write and sync 3 × 8 MiB to a temporary file. Caching affects the result.']};
 const menu=actions();
 for(const id of Object.keys(explain)){
  const b=btn(t(...names[id]),()=>{kind=id;render();},kind===id?'primary':'');
  b.setAttribute('aria-pressed',String(kind===id));menu.append(b);
 }
 main.append(menu,box(p(t(...explain[kind])),actions(btn(t('Test starten','Run test'),()=>measure(kind),'primary'))));results(kind);frames();
}
const captures=[null,null];
function frames(){
 main.append(title(t('Spielanalyse · Framezeiten','Game analysis · Frame times')),hint(t('Vergleiche zwei vorhandene CSV-Dateien mit FrameTime oder MsBetweenPresents in Millisekunden. Pro Datei eine Reihe und höchstens 32 MiB. Die Dateien bleiben in TGF.','Compare two existing CSV files containing FrameTime or MsBetweenPresents in milliseconds. One series per file, up to 32 MiB. Files stay in TGF.')));
 const pair=el('div','grid');
 for(const [i,r] of captures.entries()){
  const file=el('input'); file.type='file';file.accept='.csv,text/csv';
  const label=i===0?t('A · Vorher','A · Before'):t('B · Nachher','B · After');
  file.setAttribute('aria-label',label);
  file.onchange=async()=>{
   const f=file.files[0];if(!f)return;
   try{
    if(f.size>32*1024*1024)throw Error('csv');
    const data=frameSummary(await f.text());
    captures[i]={...data,name:f.name};render();say(t('Lokal ausgewertet.','Analyzed locally.'));
   }catch(e){
    captures[i]=null;render();
    say(e.message==='mixed'?t('Mehrere Prozesse oder Swapchains. Exportiere eine einzelne Reihe.','Multiple processes or swap chains. Export one series.'):t('CSV oder Messwerte ungültig. Prüfe Spalten, Größe und Einheiten.','Invalid CSV or values. Check column names, size and units.'),'error');
   }
  };
  const pane=box(el('h3','',label),actions(file));
  if(r)pane.append(text(r.name),sub(r.column+' · '+r.frames+' Frames · '+r.skipped+t(' übersprungen',' skipped')),
   p('Ø '+number(r.average)+' FPS · 1% Low '+number(r.low1)+' FPS · 0.1% Low '+number(r.low01)+' FPS'),
   p('P95 '+number(r.p95)+' ms · P99 '+number(r.p99)+' ms · P99.9 '+number(r.p999)+' ms'),
   actions(btn(t('Entfernen','Remove'),()=>{captures[i]=null;render();})));
  pair.append(pane);
 }
 main.append(pair);
 const [a,b]=captures;
 if(a&&b){
  if(a.column!==b.column){main.append(hint(t('Unterschiedliche Spalten. Kein direkter Vergleich.','Different columns. Direct comparison disabled.')));return;}
  const diff=(x,y)=>(y>x?'+':'')+number((y/x-1)*100)+' %';
  main.append(row(text(t('B gegenüber A','B versus A')),p('Ø FPS '+diff(a.average,b.average)+' · 1% Low '+diff(a.low1,b.low1)+' · P99 (ms) '+diff(a.p99,b.p99)),actions(btn(t('Vergleich speichern','Save comparison'),()=>save('Frames',captures)))));
 }
}
function network(){
 main.append(title(t('Netzwerkadapter','Network adapters')));
 const g=el('div','grid');
 for(const a of machine.adapters)g.append(row(text(a.name),sub((a.up?t('Aktiv','Up'):t('Inaktiv','Down'))+' · MTU '+a.mtu+(a.speedMbps>0?' · '+number(a.speedMbps)+' Mbit/s':''))));
 main.append(machine.adapters.length?g:hint(t('Keine Adapter erkannt.','No adapters detected.')));
 const section=box(el('h3','',t('DNS-Einstellung','DNS settings')),
  hint(t('Wähle einen unterstützten Anbieter. TGF zeigt Adapter und Werte vor der Bestätigung. Der bisherige Zustand wird für die Rücknahme gesichert.','Choose a supported provider. TGF shows the adapter and values before confirmation. The previous state is saved for undo.')));
 const refreshDns=()=>task(t('DNS-Zustand wird gelesen …','Reading DNS status …'),async()=>{
  dnsStatus=await call('dns/status');render();return t('DNS-Zustand gelesen. Keine Änderung vorgenommen.','DNS status read. No changes made.');
 });
 section.append(actions(btn(t('DNS-Zustand lesen','Read DNS status'),refreshDns)));
 if(dnsStatus){
  const current=Array.isArray(dnsStatus.servers)&&dnsStatus.servers.length?dnsStatus.servers.join(', '):t('Keine Server gemeldet','No servers reported');
  section.append(row(text(t('Aktiver Adapter','Active adapter')+': '+(dnsStatus.adapter||'—')),
   sub(t('Aktuelle Server','Current servers')+': '+current),sub(dnsStatus.automatic?t('Automatisch','Automatic'):t('Manuell','Manual'))));
  if(!dnsStatus.available){section.append(p(t('DNS-Änderung ist hier nicht verfügbar.','DNS changes are unavailable here.')));if(dnsStatus.reason)section.append(sub(String(dnsStatus.reason)));}
  else if(dnsStatus.canUndo){section.append(hint(t('Eine TGF-DNS-Änderung ist aktiv. Stelle zuerst den gesicherten Zustand wieder her.','A TGF DNS change is active. Restore the saved state first.')));}
  else{
   const label=el('label','dns-label',t('DNS-Anbieter','DNS provider'));
   const select=el('select');select.id='dns-provider';label.htmlFor=select.id;
   const blank=el('option','',t('Bitte auswählen','Choose a provider'));blank.value='';select.append(blank);
   for(const provider of Array.isArray(dnsStatus.providers)?dnsStatus.providers:[]){
    if(typeof provider.id!=='string'||typeof provider.name!=='string'||!Array.isArray(provider.servers))continue;
    const option=el('option','',provider.name+' · '+provider.servers.join(', '));option.value=provider.id;select.append(option);
   }
   const preview=btn(t('Vorschau prüfen','Review preview'),()=>dnsPreview(select.value));preview.disabled=true;
   select.onchange=()=>{preview.disabled=!select.value;};
   section.append(label,select,actions(preview));
  }
  if(dnsStatus.canUndo)section.append(actions(btn(t('Rücknahme prüfen','Review undo'),()=>dnsPreview('undo'))));
 }
 main.append(section);
 const note=t('Je drei Abfragen an example.com, cloudflare.com und wikipedia.org pro Server; bei den fünf Anbietern werden jeweils beide Server gemessen. Neben dem Systemresolver werden Cloudflare, Google, Quad9 ohne Filter, Cloudflare Family und CleanBrowsing Family direkt über Port 53 kontaktiert. Diese Abfragen sind unverschlüsselt.','Three lookups per server for example.com, cloudflare.com and wikipedia.org; both servers are measured for each of the five providers. In addition to your system resolver, the test contacts Cloudflare, Google, unfiltered Quad9, Cloudflare Family and CleanBrowsing Family directly over port 53. These queries are unencrypted.');
 main.append(box(el('h3','',t('DNS vergleichen','Compare DNS')),p(note),p(t('Caches und Filter beeinflussen das Ergebnis. Deine DNS-Konfiguration bleibt unverändert.','Caching and filtering affect results. Your DNS configuration stays unchanged.')),
  actions(btn(t('DNS-Test starten','Start DNS test'),()=>confirmWith(t('Externe Abfragen senden?','Send external queries?'),[p(note)],t('Test starten','Run test'),()=>measure('dns')),'primary'))));
 results('dns');
}
let updateStarted=false, updatePolling=false;
const updateAPI=(action,params={})=>call('update',{action,...params});
const releaseErrors={
 network:['GitHub ist zurzeit nicht erreichbar. Deine Version läuft weiter.','GitHub is unavailable. You can keep using this version.'],
 proof:['Die Freigabe für diese Version konnte nicht verifiziert werden.','The release signature or metadata did not match.'],
 package:['Dateien fehlen oder das Paket wurde verändert. Die bisherige Version bleibt aktiv.','Files are missing or the package was altered. Your current build remains active.'],
 cancelled:['Abgebrochen. Die bisherige Version bleibt aktiv.','Cancelled. The current version remains active.'],
 storage:['Speicherplatz und Schreibrechte im TGF5-Ordner prüfen.','Check free space and write permissions in your TGF5 folder.'],
 start:['Das neue Fenster konnte nicht starten. Die bisherige Version bleibt aktiv.','The new window did not start. Your current build remains active.'],
 changed:['Das Release hat sich geändert. Suche erneut nach Updates.','The release has changed. Check for updates again.']
};
const updateDelay=()=>new Promise(resolve=>setTimeout(resolve,300));
const updateError=code=>t(...(releaseErrors[code]||errors[code]||errors.failed));

async function openUpdates(auto=false){
 if(closed||updatePolling||(!auto&&(busy||modal.open)))return;
 updatePolling=true;
 const trigger=$('#updates');
 let phase='check', aborting=false, dismissed=false;
 const panel=$('#releaseDialog'),message=$('#releaseStatus'),bar=$('#releaseProgress');
 const accept=$('#installRelease'),cancel=$('#deferRelease'),option=$('#releaseAutomatic');
 const heading=$('#releaseTitle'),note=$('#releaseNote'),details=$('#releaseDetails');
 const show=()=>{
  heading.textContent=t('Programmupdates','Application updates');
  note.textContent=''; details.textContent='';
  message.textContent=t('Stabile Version auf GitHub prüfen …','Checking the stable GitHub release …');
  accept.hidden=true;bar.hidden=true;option.disabled=true;
  $('#releaseLabel').textContent=t('Beim Start automatisch prüfen (alle 12 Stunden)','Check at startup (every 12 hours)');
  cancel.textContent=t('Abbrechen','Cancel');
  cancel.disabled=false;
  panel.showModal();
 };
 function failure(code){
  phase='done';bar.hidden=true;accept.hidden=true;cancel.disabled=false;
  message.textContent=updateError(code);
  cancel.textContent=t('Schließen','Close');
 }
 async function dismiss(){
  if(phase==='start'||aborting)return;
  if(['check','prepare','verify','download'].includes(phase)){
   aborting=true;
   cancel.disabled=true;
   message.textContent=t('Abbrechen …','Cancelling …');
   try{await updateAPI('cancel');}catch(e){failure(e.message);}
   finally{aborting=false;}
   return;
  }
  dismissed=true;panel.close();
 }
 panel.oncancel=e=>{e.preventDefault();dismiss();};
 cancel.onclick=dismiss;
 option.onchange=async()=>{
  option.disabled=true;accept.disabled=true;cancel.disabled=true;
  try{const state=await updateAPI(option.checked?'enable':'disable');option.checked=state.automatic;}
  catch(e){option.checked=!option.checked;message.textContent=updateError(e.message);}
  finally{option.disabled=false;accept.disabled=false;cancel.disabled=false;}
 };
 try{
  if(!auto)show();
  let r=await updateAPI(auto?'auto':'check');
  while(r.phase==='check'&&!closed){
   await updateDelay();
   r=await updateAPI('status');
  }
  const offer=r.offer;
  if(auto){
   if(!offer?.available||r.code!=='ok')return;
   trigger.textContent='↑ '+offer.version;
   if(closed||busy||modal.open||!document.hasFocus())return;
   show();
  }
  if(dismissed||closed)return;
  option.checked=r.automatic;option.disabled=false;
  if(r.code!=='ok'){failure(r.code);return;}
  phase='done';
  cancel.textContent=t('Schließen','Close');
  if(!offer.available){
   message.textContent=t('Keine neuere stabile Version. Installiert ist ','No newer stable version. Installed version ')+offer.current+'.';
   return;
  }
  heading.textContent=t('Update auf ','Update to ')+offer.version;
  note.textContent=local(offer);
  details.textContent=offer.asset+'  ·  '+number(offer.size/1048576)+' MiB  ·  '+t('Freigabe geprüft','Signature verified');
  message.textContent=t('Nach der Prüfung startet TGF neu. Profile, Messungen und Sicherungen bleiben erhalten.','TGF restarts after verification. Profiles, results and backups stay in place.');
  cancel.textContent=t('Später','Later');cancel.disabled=false;
  cancel.onclick=async()=>{
   if(phase!=='done')return dismiss();
   cancel.disabled=accept.disabled=option.disabled=true;
   try{await updateAPI('later',{id:offer.id});trigger.textContent='Updates';panel.close();say(t('Erinnerung für 24 Stunden pausiert.','Reminder paused for 24 hours.'));}
   catch(e){failure(e.message);}
  };
  accept.textContent=t('Jetzt aktualisieren','Update now');accept.hidden=false;accept.disabled=false;
  accept.onclick=async()=>{
   if(busy||phase!=='done')return;
   phase='prepare';busy=true;
   option.disabled=true;accept.hidden=true;
   cancel.onclick=dismiss;cancel.textContent=t('Abbrechen','Cancel');
   bar.hidden=false;bar.removeAttribute('value');
   message.textContent=t('Version prüfen …','Verifying release …');
   try{
    let s=await updateAPI('apply',{id:offer.id,confirmed:true});
    while(!['installed','done'].includes(s.phase)&&!closed){
     phase=s.phase;
     if(phase==='download'&&s.total>0){
      bar.max=s.total;bar.value=s.received;
      message.textContent=t('Herunterladen · ','Downloading · ')+Math.floor(100*s.received/s.total)+' %';
     }else{
      bar.removeAttribute('value');
      if(phase==='verify')message.textContent=t('Paket und Quellstand prüfen …','Verifying package and source revision …');
      if(phase==='start'){cancel.disabled=true;message.textContent=t('Neues Fenster starten …','Starting the new window …');}
     }
     await updateDelay();s=await updateAPI('status');
    }
    if(s.phase==='done')failure(s.code);
   }catch(e){failure(e.message);}
   finally{busy=false;}
  };
 }catch(e){
  if(!auto&&panel.open)failure(e.message);
 }finally{updatePolling=false;}
}
$('#updates').onclick=()=>openUpdates();

function dnsPreview(provider){
 if(!provider)return;
 return task(t('DNS-Vorschau wird gelesen …','Reading DNS preview …'),async()=>{
  const data=await call('dns/preview',{provider});
  if(!data||typeof data.token!=='string'||!data.token||(data.before!==null&&!Array.isArray(data.before))||(data.after!==null&&!Array.isArray(data.after))||typeof data.automatic!=='boolean'||typeof data.adapter!=='string')throw Error('conflict');
  const undo=provider==='undo';
  confirmWith(undo?t('DNS-Rücknahme bestätigen','Confirm DNS undo'):t('DNS-Änderung bestätigen','Confirm DNS change'),[
   p(t('Adapter','Adapter')+': '+data.adapter),
   p(t('Bisher','Before')+': '+((data.before||[]).join(', ')||t('Keine Server gemeldet','No servers reported'))),
   p(t('Danach','After')+': '+((data.after||[]).join(', ')||t('Keine Server gemeldet','No servers reported'))),
   p(t('Zielmodus','Target mode')+': '+(data.automatic?t('Automatisch','Automatic'):t('Manuell','Manual'))),
   hint(t('Die Verbindung oder Namensauflösung kann vorübergehend ausfallen. Bei Fehlern den Zustand erneut lesen, bevor du es wiederholst.','Connectivity or name resolution may be interrupted. If an error occurs, read the status again before retrying.'))
  ],undo?t('Rücknahme ausführen','Undo change'):t('DNS ändern','Change DNS'),()=>dnsChange(undo?'dns/undo':'dns/apply',data.token));
  return t('Vorschau bereit. Noch nichts geändert.','Preview ready. Nothing changed yet.');
 });
}
function dnsChange(operation,previewToken){
 return task(t('DNS-Änderung wird geprüft …','Checking DNS change …'),async()=>{
  try{
   const result=await call(operation,{token:previewToken});
   if(!result||typeof result.available!=='boolean'||!Array.isArray(result.servers))throw Error('conflict');
   dnsStatus=result;render();
   return operation==='dns/undo'?t('Rücknahme gemeldet. Aktuellen Zustand prüfen.','Undo reported. Review the current status.'):t('Änderung gemeldet. Aktuellen Zustand prüfen.','Change reported. Review the current status.');
  }catch(e){dnsStatus=null;render();throw Error('dnsUnknown');}
 });
}
$('#language').onclick=()=>{lang=lang==='de'?'en':'de';render();say(t('Bereit','Ready'));};
$('#exit').onclick=()=>confirmWith(t('TGF beenden?','Quit TGF?'),[p(t('Der lokale Prozess wird beendet. Gesicherte Werte bleiben erhalten.','The local process will stop. Saved values will be retained.'))],t('Beenden','Quit'),()=>task(t('Beende …','Closing …'),async()=>{
 await call('exit');closed=true;sessionStorage.removeItem('tgf5-key');main.replaceChildren();$('nav').replaceChildren();say(t('Beendet.','Stopped.'));
}));
render();refresh();
