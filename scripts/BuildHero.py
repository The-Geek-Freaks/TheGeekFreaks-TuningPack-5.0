#!/usr/bin/env python3
"""Build the bilingual cover and social card. Requires Playwright Chromium and FFmpeg."""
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


def b64(data):
    return base64.b64encode(data).decode('ascii')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--poster-only', action='store_true')
    parser.add_argument('--font', type=Path, help='Local TGF Noto Sans variable font')
    parser.add_argument('--out', type=Path, default=DOCS)
    parser.add_argument('--clip', type=Path, help='Also export a silent social clip')
    parser.add_argument('--shorts', action='store_true', help='Export German and English portrait clips')
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    if args.font:
        font = args.font.read_bytes()
    else:
        with urlopen(FONT, timeout=20) as response:
            font = response.read(100000)
    if hashlib.sha256(font).hexdigest() != FONT_SHA:
        raise ValueError('TGF typeface changed. Verify the source before rebuilding.')

    source = Path(__file__).with_name('hero.js').read_text(encoding='utf-8')
    data = dict(font=b64(font), logo=b64((ROOT/'src/Bilder/tgf-logo.png').read_bytes()),
                scene=b64((DOCS/'tgf5-dial.png').read_bytes()))
    with sync_playwright() as pw:
        browser = pw.chromium.launch(headless=True)
        page = browser.new_page()
        def render(n):
            return base64.b64decode(page.evaluate('n => window.render(n)', n))
        page.evaluate(source, dict(data, share=False, frames=FRAMES))
        poster = render(0)
        (args.out/'tgf5-hardware.png').write_bytes(poster)
        if not args.poster_only:
            palette = ('split[a][b];[a]palettegen=stats_mode=full[p];'
                       '[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle')
            cmd = ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-threads', '2',
                   '-f', 'image2pipe', '-framerate', '15', '-vcodec', 'png', '-i', '-',
                   '-filter_complex_threads', '2', '-filter_complex', palette,
                   '-loop', '0', '-f', 'gif', 'pipe:1']
            gif = subprocess.run(cmd, input=b''.join(render(i) for i in range(FRAMES)),
                                 stdout=subprocess.PIPE, check=True).stdout
            if not gif.startswith(b'GIF89a') or len(gif) > 7500000:
                raise ValueError('Unexpected GIF output')
            (args.out/'tgf5-hardware.gif').write_bytes(gif)
        page.evaluate(source, dict(data, share=True, frames=2*FRAMES))
        card = render(0)
        if not card.startswith(b'\xff\xd8') or len(card) >= 1000000:
            raise ValueError('Invalid social preview')
        (args.out/'tgf5-social.jpg').write_bytes(card)
        if args.clip:
            cmd = ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-n', '-threads', '2',
                   '-f', 'image2pipe', '-framerate', '30', '-vcodec', 'mjpeg', '-i', '-',
                   '-c:v', 'libx264', '-crf', '15', '-threads', '3', '-pix_fmt', 'yuv420p',
                   '-movflags', '+faststart', str(args.clip)]
            subprocess.run(cmd, input=b''.join(render(i) for i in range(2*FRAMES)), check=True)
        if args.shorts:
            for language in ('de', 'en'):
                page.evaluate('language => window.portrait(language)', language)
                path = args.out / ('tgf5-short-' + language + '.mp4')
                cmd = ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-n', '-threads', '2',
                       '-f', 'image2pipe', '-framerate', '30', '-vcodec', 'mjpeg', '-i', '-',
                       '-c:v', 'libx264', '-crf', '17', '-threads', '3', '-pix_fmt', 'yuv420p',
                       '-movflags', '+faststart', str(path)]
                with subprocess.Popen(cmd, stdin=subprocess.PIPE) as encoder:
                    for frame in range(360):
                        data = page.evaluate('i => window.cutFrame(i)', frame)
                        encoder.stdin.write(base64.b64decode(data))
                    encoder.stdin.close()
                    if encoder.wait() != 0:
                        raise RuntimeError(f'Failed to encode {language} clip')
        browser.close()


if __name__ == '__main__':
    main()
