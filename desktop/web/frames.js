'use strict';
// A single frame series in milliseconds. No logging or transfer to the local server.
function frameSummary(csv){
 const names=['frametime','frametimems','msbetweenpresents','msbetweendisplaychange','displayedtime'];
 const key=s=>s.trim().toLowerCase().replace(/[\s()[\]_-]/g,'');
 function fields(line,sep){
  if(!line.includes('"'))return line.split(sep);
  const items=[];let quoted=false,s='';
  for(let i=0;i<line.length;i++){
   const c=line[i];
   if(c==='"'){
    if(quoted&&line[i+1]==='"'){s+='"';i++;}else quoted=!quoted;
   }else if(c===sep&&!quoted){items.push(s);s='';}
   else s+=c;
  }
  if(quoted)throw Error('csv');
  items.push(s);
  return items;
 }
 const lines=csv.replace(/^\uFEFF/,'').split(/\r\n?|\n/);
 if(lines.length>500002)throw Error('csv');
 let start=0,sep,index,header,ids;
 outer:for(;start<Math.min(lines.length,30);start++){
  for(const candidate of [',',';','\t']){
   const keys=fields(lines[start],candidate).map(key);
   const name=names.find(n=>keys.includes(n));
   if(!name)continue;
   if(keys.filter(k=>k===name).length!==1)throw Error('csv');
   header=keys;sep=candidate;index=keys.indexOf(name);
   ids=keys.flatMap((k,i)=>['application','processid','swapchainaddress'].includes(k)?[i]:[]);
   break outer;
  }
 }
 if(!header)throw Error('csv');
 const sorted=[];let skipped=0,series;
 for(const line of lines.slice(start+1)){
  if(!line.trim())continue;
  const cells=fields(line,sep);
  const value=cells[index]?.trim().replace(',','.');
  if(cells.length!==header.length||!value||!/^\d+(?:\.\d+)?$/.test(value)||!(Number(value)>0&&Number(value)<3600000)){skipped++;continue;}
  const id=JSON.stringify(ids.map(i=>cells[i].trim()));
  if(series!==undefined&&id!==series)throw Error('mixed');
  series=id;
  sorted.push(Number(value));
 }
 if(sorted.length<2)throw Error('csv');
 sorted.sort((a,b)=>a-b);
 const n=sorted.length;
 const quant=q=>sorted[Math.ceil(q*n)-1];
 const fps=slowest=>{
  const count=Math.ceil(n*slowest);
  let total=0;
  for(let i=n-count;i<n;i++)total+=sorted[i];
  return 1000*count/total;
 };
 return {column:header[index],frames:n,skipped,average:fps(1),low1:fps(.01),low01:fps(.001),p95:quant(.95),p99:quant(.99),p999:quant(.999)};
}
