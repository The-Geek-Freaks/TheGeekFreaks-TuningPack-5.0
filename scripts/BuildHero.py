#!/usr/bin/env python3
"""Build a silent motion cover for the TGF GitHub page. Needs Playwright Chromium and FFmpeg."""
from __future__ import annotations

import argparse
import base64
import hashlib
from pathlib import Path
import subprocess
from urllib.request import urlopen
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / 'docs'
FONT = 'https://thegeekfreaks.de/wp-content/themes/tgf2/assets/fonts/noto-sans-latin.woff2'
FONT_SHA = '765454e9c4df9ed4109be531cab74a0cc9e74fcbd1c6e7b07effe4c642661c76'
FRAMES = 72

RENDER = """
async ({font, logo, scene, frames}) => {
  const family = new FontFace('TGF', 'url(data:font/woff2;base64,'+font+')', {weight:'100 900'});
  document.fonts.add(await family.load());
  async function picture(data) {
    const im=new Image(); im.src='data:image/png;base64,'+data;await im.decode();return im;
  }
  const [mark, art]=await Promise.all([picture(logo),picture(scene)]);
  const canvas=document.createElement('canvas'), W=1440,H=564;
  canvas.width=W;canvas.height=H;
  const c=canvas.getContext('2d',{alpha:false});
  const tau=Math.PI*2;
  const side=1002, x0=W-side, y0=-24, scale=side/1536;
  const cx=x0+878*scale,cy=y0+422*scale;
  function paint(x0,y0,x1,y1,stops) {
    const g=c.createLinearGradient(x0,y0,x1,y1);
    stops.forEach(([p,color])=>g.addColorStop(p,color));return g;
  }
  function bloom(x,y,r,rgb,a) {
    const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,'rgba('+rgb+','+a+')');
    g.addColorStop(1,'rgba('+rgb+',0)');c.fillStyle=g;c.fillRect(x-r,y-r,2*r,2*r);
  }
  function tri(x,y,r,rot,co,solid,lw=1.5) {
    c.save();c.translate(x,y);c.rotate(rot);c.beginPath();
    for(let i=0;i<3;i++){let a=tau*i/3;c.lineTo(r*Math.cos(a),r*Math.sin(a))}
    c.closePath();c.fillStyle=co;c.strokeStyle=co;c.lineWidth=lw;
    solid?c.fill():c.stroke();c.restore();
  }
  function type(text,x,y,size,color,weight=900,ls=0) {
    c.font=weight+' '+size+'px TGF';c.letterSpacing=ls+'px';c.fillStyle=color;c.fillText(text,x,y);
  }
  function line(x,y,x1,y1,color,width) {
    c.strokeStyle=color;c.lineWidth=width;c.beginPath();c.moveTo(x,y);c.lineTo(x1,y1);c.stroke();
  }
  function ring(a,b,r,stroke,width) {
    c.save();c.translate(cx,cy);c.scale(0.957,1);c.rotate(0.08);
    c.strokeStyle=stroke;c.lineWidth=width;c.beginPath();c.arc(0,0,r,a,b);c.stroke();c.restore();
  }
  // Strong silhouette even on GitHub's reduced-motion first frame.
  c.fillStyle='#100e19';c.fillRect(0,0,W,H);
  c.drawImage(art,x0,y0,side,side*2/3);
  c.fillStyle=paint(360,0,885,0,[[0,'#100e19'],[.21,'#100e19'],[.46,'#100e19eb'],[.73,'#100e1966'],[1,'#100e1900']]);c.fillRect(0,0,900,H);
  bloom(265,54,595,'68,37,156',.32);bloom(518,490,470,'122,61,250',.17);
  c.fillStyle=paint(0,402,0,H,[[0,'#110e1900'],[1,'#0e0a19ba']]);c.fillRect(0,402,W,H-402);
  // Clipped diagonal silhouettes use the angular language of the TGF site.
  tri(117,456,340,-.71,'#9772ff1e',false,2);
  tri(500,126,361,-1.91,'#b59aff10',false);
  for(let i=0;i<9;i++)line(675+i*11,53,450+i*11,509,'#b99bff0a',1);
  c.drawImage(mark,71,47,287,287*mark.height/mark.width);
  line(387,54,387,93,'#c4b8ff66',2);
  type('WINDOWS-TUNING',414,82,19,'#ff9348',850,2.1);
  type('TUNING',63,259,151,paint(0,143,0,270,[[0,'#b69bff'],[.62,'#e5dcff'],[1,'#f8f6ff']]),900,-6);
  type('PACK',63,396,154,'#f7f4ff',900,-6);
  type('5.0',471,396,145,paint(0,280,0,400,[[0,'#ffb05d'],[1,'#ff6719']]),900,-6);
  const base=c.getImageData(0,0,W,H);
  const labels=[['ANALYSIEREN',68],['TWEAKEN',328],['MESSEN',538]];
  window.render=function(n) {
    const t=n/frames, a=t*tau;
    c.putImageData(base,0,0);
    // Each third highlights one of the three product actions; no simulated scores.
    for(let i=0;i<labels.length;i++){
      const [word,x]=labels[i],s=Math.max(0,Math.cos(a-i*tau/3));
      tri(x+10,475,7.3,0,'#876ca7',true);
      tri(x+10,475,7.3,0,'rgba(255,136,54,'+s+')',true);
      type(word,x+29,484,24,'#c4b7df',820,.8);
      type(word,x+29,484,24,'rgba(255,255,255,'+s+')',820,.8);
    }
    const ramp=paint(68,506,673,506,[[0,'#743afa'],[.76,'#ab83fd'],[1,'#ff823a']]);
    line(70,509,674,509,'#524670',2);
    for(let i=0;i<3;i++){
      let m=.5+.5*Math.cos(a-i*tau/3);
      c.globalAlpha=m*m;line(70+202*i,509,268+202*i,509,ramp,4);
    }
    c.globalAlpha=1;
    // Reflected highlights travel around the real cooler rim, not across the face.
    c.globalCompositeOperation='lighter';
    for(let k=0;k<2;k++){
      const tip=a+k*Math.PI;
      for(let j=0;j<20;j++)ring(tip-j*.023,tip-j*.023+.023,118,'rgba(255,157,49,'+(.78*(1-j/20))+')',4);
      bloom(cx+112*Math.cos(tip+.08),cy+118*Math.sin(tip+.08),24,'255,127,33',.56);
    }
    for(let k=0;k<4;k++){
      const y=95+265*(.5+.5*Math.sin(a-k*.57)),x=x0+(1213+k*54)*scale;
      bloom(x,y,40,'149,71,255',.24);
    }
    c.globalCompositeOperation='source-over';
    for(let k=0;k<38;k++){
      const u=(k*.61803398875+t)%1;
      const x=695+((k*101)%142)+u*48,y=H*(1-u);
      const alpha=Math.pow(Math.sin(Math.PI*u),1.2)*.74;
      const color=k%3===0?'255,127,34':k%3===1?'202,188,255':'149,103,248';
      const radius=[3,6,9,13,16,5,4,8][k%8];
      tri(x,y,radius,k*.56+a*(k%2?1:-1),'rgba('+color+','+alpha+')',k%4<2);
    }
    for(let k=0;k<11;k++)tri(1405-(k*42)%144,508+(k*29)%74+5*Math.sin(a+k),4+k%4*4,k+.16*Math.sin(a+k),k%3?'#ece7ff9a':'#ff8336dc',k%2);
    return canvas.toDataURL('image/png').split(',')[1];
  };
}
"""

def b64(data):
    return base64.b64encode(data).decode('ascii')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--poster-only',action='store_true')
    parser.add_argument('--font',type=Path,help='Local copy of the original TGF variable Noto Sans font')
    args=parser.parse_args()
    if args.font:
        font=args.font.read_bytes()
    else:
        with urlopen(FONT,timeout=20) as r:
            font=r.read(100000)
    if hashlib.sha256(font).hexdigest()!=FONT_SHA:
        raise ValueError('TGF typeface changed. Verify the source before rebuilding.')
    with sync_playwright() as pw:
        browser=pw.chromium.launch(headless=True)
        page=browser.new_page()
        page.evaluate(RENDER,dict(font=b64(font),logo=b64((ROOT/'src/Bilder/tgf-logo.png').read_bytes()),
                                 scene=b64((DOCS/'tgf5-artwork.png').read_bytes()),frames=FRAMES))
        def frame(n):return base64.b64decode(page.evaluate('n=>window.render(n)',n))
        poster=frame(0)
        (DOCS/'tgf5-hardware.png').write_bytes(poster)
        if not args.poster_only:
            graph='split[a][b];[a]palettegen=stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle'
            cmd=['ffmpeg.exe','-hide_banner','-loglevel','error','-y','-threads','2','-f','image2pipe',
                 '-framerate','15','-vcodec','png','-i','-','-filter_complex_threads','2','-filter_complex',
                 graph,'-loop','0','-f','gif','pipe:1']
            stream=b''.join([poster]+[frame(n) for n in range(1,FRAMES)])
            gif=subprocess.run(cmd,input=stream,stdout=subprocess.PIPE,check=True).stdout
            if not gif.startswith(b'GIF89a') or len(gif)>8500000:raise ValueError(len(gif))
            (DOCS/'tgf5-hardware.gif').write_bytes(gif)
        browser.close()
if __name__=='__main__':main()
