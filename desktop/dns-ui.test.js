'use strict';
// Offline behavioral checks. The DOM and transport are mocked; DNS is never changed.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const source=fs.readFileSync(require('node:path').join(__dirname,'web','app.js'),'utf8');
const start=source.indexOf('function dnsPreview('),end=source.indexOf("$('#language').onclick",start);
assert(start>=0&&end>start,'DNS handlers missing');
let requests=[],pending,notice,uiStatus;
const context={dnsStatus:null,render(){},t:(de,en)=>en,p:x=>x,hint:x=>x,
 task:async(_label,fn)=>{try{notice=await fn();}catch(e){uiStatus=e.message;}},
 confirmWith:(_heading,_body,_ok,fn)=>{pending=fn;},
 call:async(op,data)=>{requests.push({op,data});if(op==='dns/preview')return {adapter:'fixture',before:['1.1.1.1'],after:['9.9.9.9'],automatic:true,token:'preview-token'};return {available:true,servers:['9.9.9.9']};}
};
vm.createContext(context);vm.runInContext(source.slice(start,end),context);
(async()=>{
 await context.dnsPreview('quad9');
 assert.deepEqual(requests.map(x=>x.op),['dns/preview']);assert.equal(notice,'Preview ready. Nothing changed yet.');
 await pending();assert.deepEqual(requests.map(x=>x.op),['dns/preview','dns/apply']);assert.equal(requests[1].data.token,'preview-token');
 requests=[];await context.dnsPreview('undo');assert.deepEqual(requests.map(x=>x.op),['dns/preview']);await pending();assert.equal(requests[1].op,'dns/undo');
 requests=[];context.call=async(op,data)=>{requests.push({op,data});return {adapter:'fixture',before:['9.9.9.9'],after:null,automatic:true,token:'restore'};};
 await context.dnsPreview('undo');assert.equal(requests.length,1);assert.equal(notice,'Preview ready. Nothing changed yet.');
 requests=[];context.call=async(op,data)=>{requests.push({op,data});if(op==='dns/preview')return {adapter:'fixture',before:[],after:[],automatic:false,token:'x'};throw Error('conflict');};
 await context.dnsPreview('quad9');await pending();assert.equal(uiStatus,'dnsUnknown');assert.equal(context.dnsStatus,null);assert.equal(requests.length,2,'no automatic retry');
 console.log('PASS DNS preview, separate confirmation, undo and ambiguous failure; mocked transport');
})().catch(e=>{console.error(e);process.exitCode=1;});
