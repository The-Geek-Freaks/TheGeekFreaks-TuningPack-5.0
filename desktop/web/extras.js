'use strict';
let boardKind='cpu', period='all', boardResult, receipts=[], inventory=null;
function chooser(labels,value,label,change){
 const select=el('select');
 select.setAttribute('aria-label',label);
 for(const [key,name] of Object.entries(labels)){
  const opt=el('option','',name);opt.value=key;select.append(opt);
 }
 select.value=value;
 if(change)select.onchange=()=>change(select.value);
 return select;
}
function communityName(id){
 return id==='profile'?t('Profile','Profiles'):t(...names[id]);
}
function getReceipts(){
 return task(t('Lese lokale Belege …','Reading local receipts …'),async()=>{
  receipts=await call('mine');render();
  return receipts.length?t('Lokale Belege geladen.','Local receipts loaded.'):t('Keine lokalen Belege gefunden.','No local receipts found.');
 });
}
function loadBoard(){
 task(t('Lade Topliste …','Loading leaderboard …'),async()=>{
  boardResult=null;render();
  const rows=await call('board',{kind:boardKind,period});
  boardResult={rows,kind:boardKind,period};render();
  return t('Liste geladen. Ergebnisse sind Selbstauskünfte.','Loaded. Results are self-reported.');
 });
}
function removePost(entry){
 confirmWith(t('Veröffentlichung löschen?','Delete public entry?'),[
  p(entry.alias+' · '+communityName(entry.kind.split('_')[1])+' · '+date(entry.date)),
  hint(t('Löscht diesen Eintrag und das daran angehängte Profil auf thegeekfreaks.de.','Removes this entry and its attached profile from thegeekfreaks.de.'))
 ],t('Löschen','Delete'),()=>task(t('Lösche Eintrag …','Removing entry …'),async()=>{
  await call('remove',{id:entry.id,confirmed:true});
  boardResult=null;receipts=await call('mine');render();
  return t('Löschung bestätigt.','Removal confirmed.');
 }));
}
function postForm(){
 const profileOnly=boardKind==='profile';
 const record=runs.findLast(r=>r.kind===boardKind);
 const samples=record?.rows.filter(x=>x.failed===0&&x.samples>0&&x.value>0)||[];
 const panel=box(el('h3','',profileOnly?t('Auswahl als Profil teilen','Share selected profile'):t('Letzte Messung teilen','Share latest measurement')));
 if(!profileOnly&&!samples.length){
  panel.append(hint(t('Für diesen Bereich fehlt ein vollständiger Durchlauf.','No complete run is available for this board.')),actions(btn(t('Zum Test','Go to test'),()=>{if(boardKind!=='dns')kind=boardKind;visit(boardKind==='dns'?'network':'bench');})));
  return panel;
 }
 const currentIds=[...selected];
 const optIn=el('input');optIn.type='checkbox';optIn.checked=profileOnly;optIn.disabled=profileOnly||!currentIds.length;
 const profile=el('input');profile.placeholder=t('Profilname','Profile name');profile.maxLength=60;
 profile.setAttribute('aria-label',profile.placeholder);profile.hidden=!profileOnly;
 const alias=el('input');alias.placeholder=t('Pseudonym','Alias');alias.maxLength=24;alias.setAttribute('aria-label',alias.placeholder);
 optIn.onchange=()=>{profile.hidden=!optIn.checked;};
 const pick=el('div','actions'),metrics=el('select');metrics.setAttribute('aria-label',t('Messwert','Measurement'));
 if(!profileOnly){
  pick.append(text(date(record.time)));
  samples.forEach((s,i)=>{const a=el('option','',(boardKind==='dns'?s.name+' · ':'')+number(s.value)+' '+s.unit);a.value=i;metrics.append(a);});
  pick.append(metrics);
 }
 function prepare(){
  const allowed=v=>/^[A-Za-z0-9 _-]+$/.test(v)&&/[A-Za-z0-9]/.test(v);
  const a=alias.value.trim(),n=profile.value.trim(),share=optIn.checked;
  if(a.length<2||!allowed(a)||(share&&(!currentIds.length||!allowed(n)))){
   say(t('Pseudonym und ggf. Profilname prüfen. Nur A–Z, Ziffern, Leerzeichen, - und _. Mindestens zwei Zeichen im Pseudonym.','Check your alias and profile name. Use A–Z, numbers, spaces, - and _. Aliases need at least two characters.'),'error');return;
  }
  const payload={kind:boardKind,alias:a,profileShared:share,confirmed:true};
  const description=[p(a+' · '+communityName(boardKind)+' · '+(catalog.os==='darwin'?'macOS':'Linux'))];
  if(!profileOnly){
   const sample=samples[Number(metrics.value)];
   payload.time=record.time;
   if(boardKind==='dns')payload.provider=sample.name;
   description.push(text((payload.provider?payload.provider+' · ':'')+number(sample.value)+' '+sample.unit+' · '+sample.samples+t(' Durchläufe',' samples')));
  }
  if(share){
   payload.ids=currentIds;payload.profileName=n;
   description.push(p(n),...currentIds.map(id=>sub(local(option(id).name)+' · '+id)));
  }
  description.push(hint(t('Diese Angaben werden öffentlich auf thegeekfreaks.de gespeichert. Die Profilauswahl beschreibt keine nachgewiesene Leistungssteigerung. Dein Löschbeleg bleibt lokal.','These details will be public on thegeekfreaks.de. The selected profile does not prove a performance gain. Keep the local removal receipt.')));
  confirmWith(t('Öffentlich teilen?','Share publicly?'),description,t('Veröffentlichen','Publish'),()=>task(t('Übermittle einmalig …','Sending once …'),async()=>{
   try{await call('share',payload);}finally{boardResult=null;receipts=await call('mine');render();}
   return t('Veröffentlicht. Lade die Liste neu, um den Eintrag zu sehen.','Published. Refresh the board to see your entry.');
  }));
 }
 if(profileOnly&&!currentIds.length){
  panel.append(hint(t('Wähle zuerst Einstellungen für dein Profil aus.','Select settings for your profile first.')),actions(btn(t('Einstellungen auswählen','Select settings'),()=>visit('tweaks'))));
  return panel;
 }
 panel.append(pick,hint(t('Deine Auswahl lässt sich unabhängig von bereits angewendeten Einstellungen teilen.','Your selection can be shared independently of any settings already applied.')),
  actions(el('label','check',optIn,t('Profilauswahl teilen','Share selected settings')+' · '+currentIds.length),btn(t('Auswahl ändern','Edit selection'),()=>visit('tweaks'))),
  actions(alias,profile,btn(t('Freigabe prüfen','Review before sharing'),prepare,'primary')));
 return panel;
}
function online(){
 main.append(title(t('Toplisten & Profile','Leaderboards & profiles')),
  hint(t('Getrennte Listen pro Betriebssystem. Nur „Liste laden“ fragt die Website ab. Geteilte Ergebnisse sind Selbstauskünfte.','Separate boards for each platform. Use “Load board” to query the site. Results are self-reported.')));
 const labels={};for(const k of ['cpu','memory','disk','dns','profile'])labels[k]=communityName(k);
 const types=chooser(labels,boardKind,t('Liste','Board'),v=>{boardKind=v;render();});
 const periods=chooser({week:t('7 Tage','7 days'),month:t('30 Tage','30 days'),all:t('Gesamt','All time')},period,t('Zeitraum','Period'),v=>{period=v;render();});
 main.append(actions(types,periods,btn(t('Liste laden','Load board'),loadBoard,'primary')));
 if(boardResult?.kind===boardKind&&boardResult.period===period){
  if(!boardResult.rows.length)main.append(p(t('Noch keine Einträge im Zeitraum.','No entries for this period.')));
  for(const entry of boardResult.rows){
   const who=(boardKind==='profile'?'':'#'+entry.rank+' · ')+entry.alias;
   const line=row(text(who),sub(date(entry.date)));
   if(boardKind!=='profile')line.append(el('span','value',(entry.provider?entry.provider+' · ':'')+number(entry.score)+(boardKind==='dns'?' ms':' MiB/s')));
   if(entry.profileShared){
    const ids=entry.tweakIds;
    const valid=Array.isArray(ids)&&ids.length&&new Set(ids).size===ids.length&&ids.every(id=>option(id)?.available);
    line.append(p(entry.profileName+' · '+ids.length+t(' Einstellungen',' settings')));
    if(valid){
     line.append(actions(btn(t('Profil ansehen','Review profile'),()=>{
      confirmWith(entry.profileName,[hint(t('Ersetzt nur die Auswahl. Änderungen erfordern eine weitere Bestätigung.','Replaces your selection only. Applying changes requires separate confirmation.')),...ids.map(id=>row(text(local(option(id).name)),sub(local(option(id).detail)),delta(option(id).current,option(id).target)))],
       t('Als Auswahl laden','Load selection'),()=>{selected=new Set(ids);visit('tweaks');say(t('Auswahl geladen. Keine Änderung angewendet.','Selection loaded. No changes applied.'));});
     })));
    }else line.append(hint(t('Nicht alle Einstellungen sind hier verfügbar.','Some of these settings are unavailable here.')));
   }
   main.append(line);
  }
 }
 main.append(postForm());
 const mine=box(el('h3','',t('Meine Freigaben','My shares')),p(t('Zum Löschen benötigst du den Beleg auf diesem Gerät. Hier erscheinen auch Belege unbestätigter Übertragungen.','You need the receipt on this device to remove an entry. Unconfirmed submissions can also leave a receipt.')),
  actions(btn(t('Lokale Belege lesen','Read local receipts'),getReceipts)));
 for(const receipt of receipts)mine.append(el('div','line',text(receipt.alias+' · '+communityName(receipt.kind.split('_')[1])),sub(date(receipt.date)),btn(t('Löschen','Delete'),()=>removePost(receipt))));
 main.append(mine);
}
function getApps(){
 task(t('Paketbestand wird gelesen …','Reading package inventory …'),async()=>{
  inventory=null;render();inventory=await call('packages');render();
  return t('Bestand gelesen.','Inventory loaded.');
 });
}
function appAction(entry,action,label){
 const pkg=entry.manager+' · '+entry.package+(entry.version?' · '+entry.version:'');
 const notice=action==='remove'?t('Alle installierten Versionen dieses Pakets werden entfernt. Konfigurationen und Abhängigkeiten können bestehen bleiben.','All installed versions of this package will be removed. Configuration and dependencies may remain.'):
 t('Der Paketmanager kann Quellen kontaktieren und notwendige Abhängigkeiten installieren oder aktualisieren.','The package manager may contact repositories and install or upgrade required dependencies.');
 confirmWith(label+' · '+entry.name,[text(pkg),p(notice),hint(t('Paketaktionen sind nicht über die Tweak-Rücknahme umkehrbar. Warte, bis der Paketmanager fertig ist.','Package changes are outside tweak recovery. Wait for the package manager to finish.'))],
 label,()=>task(t('Paketmanager läuft. Prüfe ggf. die lokale Berechtigungsabfrage.','Package manager running. Check for a local permission prompt.'),async()=>{
  let result;
  try{result=await call('package',{id:entry.id,action,confirmed:true});}
  finally{inventory=null;render();inventory=await call('packages');render();}
  return result.changed?t('Paketaktion geprüft.','Package change verified.'):t('Keine Versionsänderung festgestellt.','No version change detected.');
 }));
}
function apps(){
 main.append(title(t('Paketverwaltung','Package manager')),hint(catalog.os==='darwin'?t('Verwendet vorhandenes Homebrew. Der Bestand umfasst Formeln aus dem TGF-Katalog.','Uses your existing Homebrew installation. Lists formulas in the TGF catalog.'):t('Für Debian und Ubuntu mit APT. Änderungen werden über die lokale Systemabfrage bestätigt.','For Debian and Ubuntu with APT. System changes need local authorization.')));
 const tools=actions(btn(t('Bestand lesen','Load inventory'),getApps,'primary'));main.append(tools);
 if(!inventory)return;
 const q=el('input');q.type='search';q.placeholder=t('Paket suchen','Find a package');q.setAttribute('aria-label',q.placeholder);
 const stateSelector=chooser({all:t('Alle','All'),present:t('Installiert','Installed'),absent:t('Nicht installiert','Not installed')},'all',t('Status','Status'),draw);
 const grid=el('div','grid');
 tools.append(q,stateSelector);
 main.append(grid);
 const categories={Utilities:t('Werkzeuge','Utilities'),Developer:t('Entwicklung','Developer'),Media:t('Medien','Media'),Network:t('Netzwerk','Network')};
 function draw(){
  grid.replaceChildren();
  for(const item of inventory){
   const category=categories[item.category]||item.category;
   if(!(item.name+' '+item.package+' '+category).toLowerCase().includes(q.value.toLowerCase()))continue;
   if(stateSelector.value!=='all'&&(stateSelector.value==='present')!==item.installed)continue;
   const button=(action,label)=>btn(label,()=>appAction(item,action,label),action==='install'?'primary':'');
   grid.append(el('div','stat',el('span','label',category),text(item.name),sub(item.manager+' · '+item.package),p(item.installed?t('Installiert','Installed')+' · '+item.version:t('Nicht installiert','Not installed')),
    item.installed?actions(button('update',t('Aktualisieren','Update')),button('remove',t('Entfernen','Remove'))):actions(button('install',t('Installieren','Install')))));
  }
  if(!grid.childElementCount)grid.append(hint(t('Kein Treffer.','No matches.')));
 }
 q.oninput=draw;draw();
}
