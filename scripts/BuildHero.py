#!/usr/bin/env python3
"""Build the original, silent TGF README hero. Uses Pillow and Segoe UI."""
from __future__ import annotations

import argparse
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

W, H, S = 1280, 390, 2
FRAMES = 48
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "tgf5-hero.gif"

def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(Path(r"C:\Windows\Fonts") / name), size * S)

HEAVY = font("segoeuib.ttf", 65)
BRAND = font("segoeuib.ttf", 14)
TITLE = font("segoeuib.ttf", 37)
VERSION = font("segoeuib.ttf", 62)
SUB = font("segoeui.ttf", 19)
LABEL = font("segoeuib.ttf", 10)
CAPTION = font("segoeui.ttf", 13)
CHART = font("segoeuib.ttf", 11)

def p(value):
    return int(round(value * S))

def xy(coords):
    return tuple(p(v) for v in coords)

def tracked(draw, x, y, text, fnt, color, spacing=2):
    for char in text:
        draw.text((p(x), p(y)), char, font=fnt, fill=color, stroke_width=0)
        x += draw.textlength(char, font=fnt) / S + spacing

def rounded(draw, box, radius, fill, outline=None, width=1):
    draw.rounded_rectangle(xy(box), radius=p(radius), fill=fill,
                           outline=outline, width=p(width))

def make_background():
    img = Image.new("RGB", (W * S, H * S))
    d = ImageDraw.Draw(img)
    for x in range(W * S):
        t = x / (W * S - 1)
        bump = math.exp(-((t - .61) / .20) ** 2)
        d.line([(x, 0), (x, H * S)], fill=(
            round(17 + 10 * bump), round(17 + 5 * bump), round(23 + 16 * bump)))
    d.line(xy((0, 1, W, 1)), fill="#4a355d", width=p(1))
    d.line(xy((0, H - 1, W, H - 1)), fill="#34283e", width=p(1))
    # Faint structural contours. All shapes are original vectors.
    d.polygon([xy((713, 0)), xy((1010, 0)), xy((819, 390)), xy((522, 390))],
              outline="#2a2037", width=p(1))
    d.polygon([xy((770, 0)), xy((1067, 0)), xy((875, 390)), xy((578, 390))],
              outline="#282031", width=p(1))
    d.line(xy((727, 48, 727, 342)), fill="#372a40", width=p(1))
    for x, y in ((711, 34), (711, 348)):
        d.ellipse(xy((x - 2, y - 2, x + 2, y + 2)), fill="#735087")
    # Tiny structured corner markers.
    d.line(xy((31, 31, 57, 31)), fill="#6e477e", width=p(1))
    d.line(xy((31, 31, 31, 47)), fill="#6e477e", width=p(1))
    d.line(xy((1249, 359, 1223, 359)), fill="#604070", width=p(1))
    d.line(xy((1249, 359, 1249, 343)), fill="#604070", width=p(1))

    d.ellipse(xy((71, 49, 79, 57)), fill="#f3a05f")
    tracked(d, 90, 45, "THEGEEKFREAKS", BRAND, "#d4c8df", 2.0)
    d.text(xy((68, 87)), "TGF", font=HEAVY, fill="#f8f6fb")
    d.line(xy((70, 181, 149, 181)), fill="#b894f6", width=p(3))
    d.text(xy((69, 191)), "TUNING PACK", font=TITLE, fill="#e7dff0")
    d.text(xy((405, 166)), "5.0", font=VERSION, fill="#bb98fb")
    d.text(xy((71, 258)), "Windows verstehen. Einstellungen gezielt ändern.",
           font=SUB, fill="#c7bfce")
    for x, label in ((70, "GAMING"), (177, "WINDOWS"), (299, "STUDIO")):
        w = d.textlength(label, font=LABEL) / S + 26
        rounded(d, (x, 315, x+w, 344), 7, "#27202f", "#53405d")
        tracked(d, x+13, 322, label, LABEL, "#d2c3dd", 1.0)

    # Graph panel.
    rounded(d, (769, 51, 1207, 339), 15, "#181820", "#4a3955", 1)
    tracked(d, 793, 72, "SYSTEMÜBERSICHT", CHART, "#dfd2eb", 1.25)
    rounded(d, (1090, 69, 1178, 93), 6, "#252030", "#493653")
    d.ellipse(xy((1101, 78, 1106, 83)), fill="#67dfcc")
    tracked(d, 1112, 73, "ANALYSE", LABEL, "#b8e4de", .8)
    d.line(xy((793, 108, 1182, 108)), fill="#342c3c", width=p(1))
    for y in (144, 182, 220, 258, 296):
        d.line(xy((793, y, 1181, y)), fill="#2c2936", width=p(1))
    for x in (793, 870, 947, 1024, 1101, 1178):
        d.line(xy((x, 129, x, 296)), fill="#24232c", width=p(1))
    d.text(xy((793, 313)), "VERGLEICHEN", font=CAPTION, fill="#a89cb4")
    d.text(xy((1059, 313)), "LOKAL & KONTROLLIERT", font=LABEL, fill="#8f8499")
    return img

BACKGROUND = make_background()

def make_frame(index):
    img = BACKGROUND.copy()
    d = ImageDraw.Draw(img)
    phase = 2 * math.pi * index / FRAMES
    left, right = 794, 1180
    points = []
    secondary = []
    for x in range(left, right + 1, 2):
        t = (x - left) / (right - left)
        # Repeating waveform with slow drift and smaller, periodic modulation.
        y = 206 - 26*math.sin(2*math.pi*(t*1.35) + phase)*math.sin(math.pi*t)**2
        y -= 13*math.cos(2*math.pi*(t*3.1) - phase)*math.sin(math.pi*t)**2
        y += 7*math.sin(2*math.pi*t)
        points.append(xy((x, y)))
        secondary.append(xy((x, 235 + 5*math.sin(2*math.pi*t + phase)
                              * math.sin(math.pi*t)**2)))
    d.line(secondary, fill="#4b8e8d", width=p(1))
    # A quiet glow, then the crisp line.
    d.line(points, fill="#503d74", width=p(6), joint="curve")
    d.line(points, fill="#c4a4ff", width=p(2), joint="curve")
    # Animated periodic point, opacity vanishes at either edge.
    t = index / FRAMES
    x = left + (right-left)*t
    y = (206 - 26*math.sin(2*math.pi*(t*1.35)+phase)*math.sin(math.pi*t)**2
         - 13*math.cos(2*math.pi*(t*3.1)-phase)*math.sin(math.pi*t)**2
         + 7*math.sin(2*math.pi*t))
    fade = math.sin(math.pi*t)**2
    if fade > .08:
        radius = 3.2 + 1.0*fade
        d.ellipse(xy((x-radius-3, y-radius-3, x+radius+3, y+radius+3)),
                  outline="#8b75b6", width=p(1))
        d.ellipse(xy((x-radius, y-radius, x+radius, y+radius)), fill="#f4ecff")
    # Restrained cyan edge pulse. Periodic at the loop boundary.
    glow = (math.sin(phase)+1)/2
    color = (round(65+18*glow), round(131+25*glow), round(132+20*glow))
    d.line(xy((793, 296, 1181, 296)), fill=color, width=p(1))
    return img.resize((W,H), Image.Resampling.LANCZOS)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--still", type=Path, help="Render one analysis frame")
    parser.add_argument("--frame", type=int, default=0)
    args = parser.parse_args()
    if args.still:
        make_frame(args.frame % FRAMES).save(args.still)
        return
    frames = [make_frame(i) for i in range(FRAMES)]
    # One stable palette prevents per-frame color shifts.
    palette = frames[0].quantize(colors=120, method=Image.Quantize.MEDIANCUT)
    colors = palette.getpalette()
    for i, rgb in enumerate(((243,160,95), (187,152,251), (103,223,204), (248,246,251)), 120):
        colors[i*3:i*3+3] = rgb
    palette.putpalette(colors)
    indexed = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    indexed[0].save(OUT, save_all=True, append_images=indexed[1:],
                    duration=100, loop=0, disposal=2, optimize=True)
    print(f"{OUT} · {len(indexed)} frames · {OUT.stat().st_size} bytes")

if __name__ == "__main__":
    main()
