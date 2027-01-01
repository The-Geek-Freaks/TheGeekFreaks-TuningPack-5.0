// Runs in the older synthetic client in the CI VM only. Use the same buttons
// and authenticated API as a person, including deferral and a second check.
(async()=>{
 const until=async f=>{
  for(let i=0;i<650;i++){if(f())return;await new Promise(r=>setTimeout(r,100));}
  throw Error('Timed out waiting for '+String(f));
 };
 const offer=()=>$('#releaseDialog').open&&!$('#installRelease').hidden&&!$('#installRelease').disabled;
 await until(()=>machine&&catalog&&!busy);
 await until(()=>offer()||(!updatePolling&&$('#updates').textContent.startsWith('↑')));
 if(!offer())$('#updates').click();
 await until(offer);
 $('#deferRelease').click();
 await until(()=>!$('#releaseDialog').open);
 $('#updates').click();
 await until(offer);
 $('#installRelease').click();
})();
