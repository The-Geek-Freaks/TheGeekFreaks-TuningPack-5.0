// Render a TGF cover at a specific time. All layout coordinates use the
// 1600 × 616 banner as their reference. The artwork and wordmark stay still.
async ({font, logo, scene, frames, share}) => {
  const family = new FontFace('TGF', 'url(data:font/woff2;base64,'+font+')', {weight:'100 900'});
  document.fonts.add(await family.load());
  async function picture(src) {
    const im = new Image();
    im.src = 'data:image/png;base64,' + src;
    await im.decode();
    return im;
  }
  const [mark, art] = await Promise.all([picture(logo), picture(scene)]);
  const canvas = document.createElement('canvas');
  const w = canvas.width = share ? 1280 : 1600;
  const h = canvas.height = share ? 640 : 616;
  const c = canvas.getContext('2d',{alpha:false});
  const tau = 2 * Math.PI, scale = h / art.height, offset = share ? -319 : 0;
  const knobX = offset + 1581*scale, knobY = 366*scale, radius = 263*scale;
  const leftScale = share ? .825 : 1;
  function paint(x0,y0,x1,y1,stops) {
    const g=c.createLinearGradient(x0,y0,x1,y1);
    stops.forEach(([p,color])=>g.addColorStop(p,color));
    return g;
  }
  function line(x,y,x1,y1,co,lw) {
    c.beginPath(); c.moveTo(x,y); c.lineTo(x1,y1);
    c.strokeStyle=co; c.lineWidth=lw; c.stroke();
  }
  function type(word,x,y,size,fill,weight=900,ls=0) {
    c.font=weight+' '+size+'px TGF';
    c.letterSpacing=ls+'px';
    c.fillStyle=fill; c.fillText(word,x,y);
    return c.measureText(word).width;
  }
  function star(x,y,r,co) {
    c.fillStyle=co; c.beginPath();
    for(let i=0;i<8;i++){
      const a=i*tau/8, d=i%2?r*.35:r;
      c.lineTo(x+d*Math.cos(a),y+d*Math.sin(a));
    }
    c.closePath(); c.fill();
  }
  function left() {
    c.translate(share?58:76,share?80:49);c.scale(leftScale,leftScale);
  }
  c.drawImage(art,offset,0,art.width*scale,h);
  c.fillStyle=paint(0,h,share?775:930,0,[[0,'#1c103c'],[.47,'#170b37ce'],[1,'#29105900']]);
  c.fillRect(0,0,w,h);
  c.save();
  left();
  c.drawImage(mark,-6,0,313,313*mark.height/mark.width);
  c.save();c.transform(1,0,-.074,1,16,0);
  type('TUNING',-3,228,188,paint(0,84,0,236,[[0,'#ffffff'],[1,'#ded0ff']]),950,-8);
  const end=type('PACK',10,384,192,'#ffffff',950,-8);
  c.save();c.translate(end+70,0);
  type('5',0,384,198,paint(0,235,0,397,[[0,'#ffc177'],[.65,'#ff852c'],[1,'#ff5b16']]),950,-10);
  c.restore();
  c.restore();
  const labels=['Windows','Linux','macOS'];
  let x=2;
  for(let i=0;i<labels.length;i++){
    const len=type(labels[i],x,481,40,'#eee8ff',730,-.7);
    x+=len+38;
    if(i<2){ star(x,467,13,'#ff8b3c');x+=38; }
  }
  if(share){
    line(2,525,578,525,'#7c65a5',1.8);
    type('thegeekfreaks.de/tuning-pack',2,576,31,'#dfd5fa',650,.2);
  }
  c.restore();
  const img=c.getImageData(0,0,w,h);
  const bloom=(x,y,r,color)=>{
    const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,color);g.addColorStop(1,'#ff6a0000');
    c.fillStyle=g;c.fillRect(x-r,y-r,2*r,2*r);
  };
  // Portrait cut. Four 3-second chapters, with room for platform controls.
  window.portrait = (language) => {
    const de = language === 'de';
    const chapters = de ? [
      ['WAS BRINGT', 'DEIN TWEAK?', 'Miss den Unterschied auf deinem Rechner.'],
      ['WELCHER DNS', 'IST SCHNELLER?', 'Vergleiche Antwortzeiten und Ausfälle.'],
      ['WO RUCKELT', 'DEIN SPIEL?', 'Vergleiche zwei Framezeitdateien.'],
      ['TUNING', 'PACK 5', 'Jetzt herunterladen']
    ] : [
      ['DID THAT', 'TWEAK HELP?', 'Measure the difference on your machine.'],
      ['WHICH DNS', 'IS FASTER?', 'Compare response times and failures.'],
      ['WHERE DOES', 'IT STUTTER?', 'Compare two frame time captures.'],
      ['TUNING', 'PACK 5', 'Download now']
    ];
    const sheet=document.createElement('canvas');
    sheet.width=1080;sheet.height=1920;
    const g=sheet.getContext('2d',{alpha:false});
    const cx=529,cy=573,k=1.09;
    const backdrop=g.createLinearGradient(0,0,0,1920);
    backdrop.addColorStop(0,'#100921');backdrop.addColorStop(.71,'#1b1034');backdrop.addColorStop(1,'#0e071a');
    g.fillStyle=backdrop;g.fillRect(0,0,1080,1920);
    const top=cy-366*k,base=top+art.height*k;
    g.drawImage(art,cx-1581*k,top,art.width*k,art.height*k);
    const fade=g.createLinearGradient(0,top,0,base);
    fade.addColorStop(0,'#110921');fade.addColorStop(.095,'#11092100');
    fade.addColorStop(.75,'#1b103400');fade.addColorStop(1,'#180f30');
    g.fillStyle=fade;g.fillRect(0,Math.floor(top),1080,Math.ceil(base-top)+2);
    g.drawImage(mark,73,109,346,346*mark.height/mark.width);
    g.textAlign='right';g.font='870 37px TGF';g.letterSpacing='2px';g.fillStyle='#ff9d59';
    g.fillText('TUNING PACK 5',989,158);
    g.textAlign='center';g.letterSpacing='0px';
    g.font='800 44px TGF';g.fillStyle='#ffffff';
    g.fillText('Windows   ·   Linux   ·   macOS',519,1457);
    g.font='740 41px TGF';g.fillStyle='#c9b9ff';
    g.fillText('thegeekfreaks.de/tuning-pack',519,1552);
    const background=g.getImageData(0,0,1080,1920);
    window.cutFrame = n => {
      const index=Math.floor(n/90), local=(n%90)/90;
      const [a,b,tag]=chapters[index];
      g.putImageData(background,0,0);
      g.save();
      const angle=n/360*tau*2-.58;
      g.globalCompositeOperation='lighter';
      g.shadowColor='#ff6b09';g.shadowBlur=28;
      for(let j=0;j<20;j++){
        g.beginPath();g.arc(cx,cy,263*k,angle-(j+1)*.025,angle-j*.025);
        g.lineWidth=7;g.strokeStyle='rgba(255,211,95,'+(.95*(1-j/20)**2)+')';g.stroke();
      }
      g.restore();
      for(let i=0;i<4;i++){
        const xx=84+i*225;
        g.fillStyle='#604982';g.fillRect(xx,972,203,7);
        g.fillStyle=i===index?'#ff8b38':'#a485ff';
        g.fillRect(xx,972,203*(i<index?1:i===index?local:0),7);
      }
      const opacity=Math.min(1,index?local*10:1,index<3?(1-local)*12:1);
      g.save();g.globalAlpha=opacity;g.translate(0,(1-opacity)*26);
      g.translate(514,0);
      const size=index===3?146:119;
      g.transform(1,0,-.055,1,63,0);g.letterSpacing='-4px';
      g.font='900 '+size+'px TGF';g.fillStyle='#fff9ff';g.fillText(a,0,1122,884);
      g.fillStyle='#ff903d';g.fillText(b,0,1255,884);
      g.restore();
      g.save();g.globalAlpha=opacity;g.font='630 42px TGF';g.fillStyle='#e6def9';
      g.fillText(tag,519,1343,875);g.restore();
      return sheet.toDataURL('image/jpeg',.952).split(',')[1];
    };
  };
  window.render = frame => {
    const t=frame/frames, phase=t*tau;
    c.putImageData(img,0,0);
    c.save();
    c.globalCompositeOperation='lighter';
    // A highlight makes one full revolution every 4.8 s, starting at the pointer.
    const tip=phase-.58;
    for(let j=0;j<46;j++){
      const a=tip-j*.019;
      c.beginPath();c.arc(knobX,knobY,radius,a-.021,a);
      c.strokeStyle='rgba(255,215,119,'+(.87*(1-j/46)**2)+')';
      c.lineWidth=6*scale;c.stroke();
    }
    const tx=knobX+radius*Math.cos(tip),ty=knobY+radius*Math.sin(tip);
    bloom(tx,ty,43*scale,'#ff9b4899');
    star(tx,ty,13*scale,'#fff2bb');
    // Reflections along the etched circuit paths are independent of the still.
    const paths=[[[931,669],[1162,669],[1185,649],[1185,588],[1276,496]],
                 [[961,699],[1190,699],[1215,675],[1215,615],[1292,536]],
                 [[1083,0],[1215,132],[1215,269]]];
    for(let i=0;i<paths.length;i++){
      const path=paths[i],q=((t+i*.38)%1)*(path.length-1);
      const n=Math.floor(q),[x0,y0]=path[n],[x1,y1]=path[n+1];
      const alpha=Math.sin(Math.PI*q/(path.length-1))**2;
      c.globalAlpha=alpha;
      const x=offset+scale*(x0+(x1-x0)*(q-n)),y=scale*(y0+(y1-y0)*(q-n));
      bloom(x,y,19,'#ff76067c');star(x,y,4.5,'#fff1c8');
    }
    c.restore();
    return (share?canvas.toDataURL('image/jpeg',.965):canvas.toDataURL('image/png')).split(',')[1];
  };
}
