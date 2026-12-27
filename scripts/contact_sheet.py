#!/usr/bin/env python3
"""Puts pictures on one page, to judge many of them by eye from a single screenshot.

usage: contact_sheet.py ENTRIES.json OUT.html [--columns N]

ENTRIES is [{label, url, old?}]. A url may end in #crop=left,top,width,height in percent, as recorded for a contents
photo, and is shown cropped the way the site cuts it. `old` is the current picture, shown beside the new one.
Open OUT.html in a browser and take a full-page screenshot.
"""
import argparse
import html
import json
import re
from pathlib import Path

STYLE = '''body { margin: 0; font: 11px sans-serif; display: grid; gap: 4px; grid-template-columns: repeat(%d, 1fr) }
figure { margin: 0; border: 1px solid #ccc; padding: 3px; background: repeating-conic-gradient(#e6e6e6 0 25%%, #fff 0 50%%) 0 0 / 16px 16px }
div { display: flex; gap: 4px; align-items: center }
img { max-height: 220px; max-width: 100%% }'''


def picture(url):
    source, _, crop = url.partition('#crop=')
    style = ''
    if crop:
        if not re.fullmatch(r'\d+(\.\d+)?(,\d+(\.\d+)?){3}', crop):
            raise SystemExit(f'not left,top,width,height: {url}')
        left, top, width, height = map(float, crop.split(','))
        style = f' style="object-view-box: inset({top}% {100 - left - width}% {100 - top - height}% {left}%)"'
    return f'<img src="{html.escape(source)}"{style}>'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('entries', type=Path)
    parser.add_argument('out', type=Path)
    parser.add_argument('--columns', type=int, default=4)
    args = parser.parse_args()
    figures = ''.join(
        f'<figure><figcaption><b>{number}. {html.escape(entry.get("label") or "")}</b></figcaption>'
        f'<div>{"".join(picture(entry[key]) for key in ("old", "url") if key == "url" or entry.get(key))}</div></figure>'
        for number, entry in enumerate(json.loads(args.entries.read_text()), 1))
    args.out.write_text(f'<!doctype html><meta charset="utf-8"><style>{STYLE % args.columns}</style>{figures}')
