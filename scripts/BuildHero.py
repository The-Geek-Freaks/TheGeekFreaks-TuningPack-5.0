#!/usr/bin/env python3
"""Render the original TGF 5.0 README hero and still poster with Pillow."""
from __future__ import annotations
import argparse
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H, S, FRAMES = 1280, 390, 2, 48
ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / 'docs'
def P(v): return round(v * S)
def box(v): return tuple(P(n) for n in v)
def font(name, size): return ImageFont.truetype(str(Path(r'C:\Windows\Fonts') / name), P(size))
BOLD = font('segoeuib.ttf', 74)
TITLE = font('segoeuib.ttf', 40)
VERSION = font('segoeuib.ttf', 65)
SMALL = font('segoeuib.ttf', 15)
CHIP = font('segoeuib.ttf', 74)

def tracked(d, x, y, text, f, fill, space):
    for c in text:
        d.text((P(x), P(y)), c, font=f, fill=fill)
        x += d.textlength(c, font=f) / S + space

def line(d, points, fill, width=1):
    d.line([box(pt) for pt in points], fill=fill, width=P(width), joint='curve')

def base():
    im = Image.new('RGB', (W*S,H*S)); d = ImageDraw.Draw(im)
    for x in range(W*S):
        t=x/(W*S); g=math.exp(-((t-.72)/.25)**2)
        d.line([(x,0),(x,H*S)],fill=(int(8+14*g),int(7+5*g),int(14+25*g)))
    # Technical floor and finely layered, original geometry.
    for x in range(500, 1400, 56):
        line(d, [(x,390),(870+(x-870)*.20,242)], '#302044')
    for y in (258,274,295,322,357,389):
        line(d, [(505-(y-258)*2,y),(1279,y)], '#251a37')
    for x in range(564,1280,28):
        for y in range(24,240,28):
            if (x+y)%56 == 0: d.ellipse(box((x,y,x+1,y+1)), fill='#493254')
    line(d,[(0,1),(1280,1)],'#704793')
    line(d,[(0,389),(1280,389)],'#37244c')
    # Typography is large enough for a scaled-down README.
    tracked(d,60,45,'THE GEEK FREAKS',SMALL,'#d7c6ea',2.4)
    d.text(box((55,76)),'TGF',font=BOLD,fill='#ffffff')
    d.text(box((58,169)),'TUNING PACK',font=TITLE,fill='#f4ecff')
    d.text(box((57,232)),'5.0',font=VERSION,fill='#caaaFF')
    line(d,[(61,330),(131,330)],'#ff9a4f',3)
    line(d,[(142,330),(270,330)],'#7952a2',1)
    # Floating, extruded silicon tile. Polygon layers simulate machined depth.
    shadow=Image.new('RGBA',im.size); sd=ImageDraw.Draw(shadow)
    sd.ellipse(box((654,243,1203,368)),fill=(123,61,214,110))
    shadow=shadow.filter(ImageFilter.GaussianBlur(P(29)))
    im=Image.alpha_composite(im.convert('RGBA'),shadow); d=ImageDraw.Draw(im)
    outer=[(708,93),(998,39),(1191,132),(896,195)]
    lower=[(708,120),(998,66),(1191,159),(896,222)]
    d.polygon([box(x) for x in [outer[0],outer[3],lower[3],lower[0]]],fill='#261732')
    d.polygon([box(x) for x in [outer[3],outer[2],lower[2],lower[3]]],fill='#402251')
    d.polygon([box(x) for x in outer],fill='#261639',outline='#a67fe0',width=P(2))
    inner=[(741,101),(991,56),(1157,134),(901,185)]
    d.polygon([box(x) for x in inner],fill='#130e20',outline='#694492',width=P(1))
    for n in range(4):
        off=n*7
        line(d,[(759+off,105-off*.17),(987,64+off*.45),(1133-off,134+off*.1)],'#36234b')
    # 3D lettering has an offset extrusion and luminous face.
    d.text(box((875,83)),'TGF',font=CHIP,fill='#58347b',stroke_width=P(1),stroke_fill='#58347b')
    d.text(box((870,78)),'TGF',font=CHIP,fill='#ede2ff',stroke_width=P(1),stroke_fill='#b797f2')
    for (x,y) in ((734,99),(997,47),(1163,134),(895,204)):
        d.ellipse(box((x-2,y-2,x+2,y+2)),fill='#ddcaff')
    # Angled traces lead to the centre without pretending to be benchmark data.
    for i in range(6):
        y=215+i*13
        line(d,[(584,y),(668+i*3,y),(721+i*4,y-31)],'#51406d',1)
        d.ellipse(box((580,y-2,584,y+2)),fill='#ba8ae3')
    return im

BACKGROUND=base()

def frame(i):
    t=2*math.pi*(i % FRAMES)/FRAMES
    im=BACKGROUND.copy(); overlay=Image.new('RGBA',im.size); d=ImageDraw.Draw(overlay)
    cx,cy=949,178
    # Elliptical tracks stay put while light packets orbit; phase is exactly periodic.
    for k in range(3):
        pts=[]
        for n in range(181):
            a=2*math.pi*n/180
            pts.append((cx+(245+k*17)*math.cos(a),cy+(83+k*9)*math.sin(a)))
        line(d,pts,[(99,65,154,105),(128,80,189,90),(242,145,78,75)][k],1)
        for j in range(18):
            a=t*(1 if k!=1 else -1)+k*2.15-j*.035
            x=cx+(245+k*17)*math.cos(a); y=cy+(83+k*9)*math.sin(a)
            alpha=max(0,200-j*11)
            color=(255,170,102,alpha) if k==2 else (201,153,255,alpha)
            r=1.6+(18-j)*.055
            d.ellipse(box((x-r,y-r,x+r,y+r)),fill=color)
    glow=overlay.filter(ImageFilter.GaussianBlur(P(5)))
    im=Image.alpha_composite(im,glow); im=Image.alpha_composite(im,overlay)
    return im.convert('RGB').resize((W,H),Image.Resampling.LANCZOS)

def main():
    parser=argparse.ArgumentParser(); parser.add_argument('--still',type=Path); parser.add_argument('--frame',type=int,default=0); args=parser.parse_args()
    if args.still:
        frame(args.frame).save(args.still); return
    frames=[frame(i) for i in range(FRAMES)]
    frames[0].save(DOCS/'tgf5-hero.png',optimize=True)
    palette=frames[0].quantize(colors=240,method=Image.Quantize.MEDIANCUT)
    colors=palette.getpalette()
    for i, rgb in enumerate(((255,154,79),(255,170,102),(244,145,78),(220,115,65),(201,153,255),(237,226,255)), 240):
        colors[i*3:i*3+3]=rgb
    palette.putpalette(colors)
    indexed=[im.quantize(palette=palette,dither=Image.Dither.NONE) for im in frames]
    out=DOCS/'tgf5-hero.gif'
    indexed[0].save(out,save_all=True,append_images=indexed[1:],duration=100,loop=0,disposal=2,optimize=True)
    print(f'{out}: {len(indexed)} frames, {out.stat().st_size} bytes; poster: {(DOCS / "tgf5-hero.png").stat().st_size} bytes')
if __name__=='__main__': main()
