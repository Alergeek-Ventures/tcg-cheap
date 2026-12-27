#!/usr/bin/env python3
"""Lists what the product pages still lack: pictures, contents, card numbers, pull rates.

usage: catalogue_gaps.py snapshot DIR
       catalogue_gaps.py report DIR [--previous SLUGS_FILE]

snapshot  writes DIR/slugs.txt (every product of the regional sitemaps) and DIR/html/<slug>.html (its Polish
          page). Pages already there are kept, so a stopped run can be started again.
report    also needs DIR/current/<slug>.json, the answer of the MCP tool `get_product` for each slug. It writes
          DIR/gaps.json (per product, the ones most shops have in stock first) and DIR/gaps.md (counts).
          --previous is the slugs.txt of an earlier run: products missing from it are listed as new.

Only reads public pages; the wording it looks for is the Polish text of contents_components.ex.
"""
import argparse
import html
import json
import re
import struct
import subprocess
import sys
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

SITE = 'https://tcg.cheap'
USER_AGENT = 'tcg-cheap-agent/1.0 (daily)'
CARD_TYPES = ('promo_card', 'oversize_card', 'card')
ENGLISH = re.compile(
    r'\b(acrylic|strategy|reference|guide|pencil|magnetic|double-sided|information|card stand|display|stand|figure|pin'
    r'|coin|sleeves|dice|deck box|binder|poster|sticker|art card|playmat|collector|oversize|jumbo|marker|tray|case'
    r'|notebook|portfolio|insert|rules|booklet|counters?|sheet)\b', re.I)
# The main photo, after its blurred placeholder; a product without one shows a text there.
HERO = re.compile(
    r'class="product-image product-hero-image[^"]*">(?:\s*<img[^>]*class="product-image-blur"[^>]*>)?\s*<img[^>]*?\ssrc="([^"]+)"')
PAGE_GAPS = {
    'no_contents': 'Nie znamy jeszcze zawartości',
    'no_pull_rates': 'Nie znamy jeszcze szans',
    'rarity_unknown': 'Rzadkość nieznana',
}


def get(url, *options):
    """Body of `url`. curl speaks HTTP/2, which the site's CDN expects, and --retry waits out its rate limit."""
    return subprocess.run(
        ['curl', '-sS', '--fail', '--max-time', '40', '--retry', '4', '--retry-delay', '12', '-A', USER_AGENT, *options, url],
        check=True, capture_output=True).stdout


def snapshot(run):
    (run / 'html').mkdir(parents=True, exist_ok=True)
    sitemaps = re.findall(r'<loc>([^<]+)</loc>', get(f'{SITE}/sitemap.xml').decode())
    slugs = sorted({slug for sitemap in sitemaps
                    for slug in re.findall(rf'<loc>{SITE}/[a-z]{{2}}/(?:{product_words()})/([^/<]+)</loc>', get(sitemap).decode())})
    if not slugs:
        sys.exit('no products in the sitemaps')
    (run / 'slugs.txt').write_text('\n'.join(slugs) + '\n')

    def page(slug):
        file = run / 'html' / f'{slug}.html'
        if file.exists():
            return None
        time.sleep(0.6)
        try:
            part = file.with_suffix('.part')
            part.write_bytes(get(f'{SITE}/pl/produkty/{slug}', '-L'))
            part.replace(file)
        except subprocess.CalledProcessError as error:
            return f'{slug}: {error.stderr.decode().strip()}'

    with ThreadPoolExecutor(3) as pool:
        failed = [f for f in pool.map(page, slugs) if f]
    print(f'products {len(slugs)}, failed {len(failed)}')
    if failed:
        sys.exit('\n'.join(failed) + '\nrun it again to read the missing pages')


def product_words():
    """The products segment of every region's addresses, from its country file."""
    countries = Path(__file__).resolve().parent.parent / 'lib/tcg_cheap/countries'
    words = {m[1] for file in countries.glob('*.ex') for m in re.finditer(r'slugs: %\{products: "([^"]+)"', file.read_text())}
    return '|'.join(sorted(words))


def dimensions(url):
    """[width, height] of a PNG, WebP or JPEG from its first 64 KB, None when unreadable."""
    try:
        b = get(url, '-r', '0-65535')
    except subprocess.CalledProcessError:
        return None
    if b[:8] == b'\x89PNG\r\n\x1a\n':
        return list(struct.unpack('>II', b[16:24]))
    if b[:4] == b'RIFF' and b[8:12] == b'WEBP':
        if b[12:16] == b'VP8 ':
            return [x & 0x3fff for x in struct.unpack('<HH', b[26:30])]
        if b[12:16] == b'VP8L':
            size = int.from_bytes(b[21:25], 'little')
            return [(size & 0x3fff) + 1, ((size >> 14) & 0x3fff) + 1]
        if b[12:16] == b'VP8X':
            return [int.from_bytes(b[24:27], 'little') + 1, int.from_bytes(b[27:30], 'little') + 1]
    if b[:2] == b'\xff\xd8':
        i = 2
        while i < len(b) - 9:
            if b[i] != 0xff:
                i += 1
            elif b[i + 1] in (0xc0, 0xc1, 0xc2):
                height, width = struct.unpack('>HH', b[i + 5:i + 9])
                return [width, height]
            else:
                i += 2 + struct.unpack('>H', b[i + 2:i + 4])[0]
    return None


def item_gaps(items):
    """Gaps of the rows of a product's contents."""
    shared = Counter(i['photo'] for i in items if i.get('photo') and i['type'] not in (*CARD_TYPES, 'booster'))
    for index, item in enumerate(items):
        kind, name = item['type'], item.get('name') or ''
        row = {'idx': index, 'type': kind, 'name': name, 'quantity': item['quantity']}
        if kind in CARD_TYPES:
            card = {'tcgdex_id': item.get('tcgdex_id'), 'number': item.get('number'), 'set': item.get('set')}
            if not card['tcgdex_id'] and not card['number']:
                yield {'kind': 'card_unidentified', **row}
            if not item.get('image') and not item.get('photo'):
                yield {'kind': 'card_no_picture', **row, **card}
        elif kind == 'deck':
            if not item.get('cards') and not item.get('variants'):
                yield {'kind': 'deck_no_list', **row}
        elif kind != 'booster' and not item.get('photo'):
            yield {'kind': 'item_no_photo', **row}
        if kind == 'other' and ENGLISH.search(name) and not re.search('[ąćęłńóśźż]', name):
            yield {'kind': 'english_name', **row}
        if shared[item.get('photo')] > 1:
            yield {'kind': 'shared_photo', **row, 'photo': item['photo']}


def product(run, slug):
    page = (run / 'html' / f'{slug}.html').read_text(encoding='utf-8', errors='replace')
    data = json.loads((run / 'current' / f'{slug}.json').read_text())
    hero = HERO.search(page)
    hero = hero and html.unescape(hero[1])
    size = hero and dimensions(hero)
    gaps = [{'kind': kind} for kind, text in PAGE_GAPS.items() if text in page]
    if data['contents'] is None and PAGE_GAPS['no_contents'] not in page:
        gaps.append({'kind': 'no_contents_data'})  # a booster's page leaves the section out
    if not hero:
        gaps.append({'kind': 'no_hero'})
    elif not size:
        gaps.append({'kind': 'hero_unreadable'})
    elif max(size) < 500:
        gaps.append({'kind': 'small_hero', 'dims': size})
    gaps += item_gaps((data['contents'] or {}).get('items') or [])
    return {'slug': slug, 'name': data['product']['name'], 'kind': data['product']['kind'],
            'set_name': data['product']['set_name'], 'preorder': data['preorder'], 'hero': hero, 'hero_dims': size,
            'in_stock': len({o['shop'] for o in data['offers'] if o['in_stock'] and not o['preorder']}), 'gaps': gaps}


def report(run, previous):
    slugs = (run / 'slugs.txt').read_text().split()
    missing = [s for s in slugs if not (run / 'html' / f'{s}.html').exists() or not (run / 'current' / f'{s}.json').exists()]
    if missing:
        sys.exit(f'{len(missing)} product(s) without a page or data, for example {missing[:5]}: nothing written')
    with ThreadPoolExecutor(8) as pool:
        products = sorted(pool.map(lambda s: product(run, s), slugs), key=lambda p: (-p['in_stock'], p['slug']))
    new = sorted(set(slugs) - set(previous.read_text().split())) if previous else []
    (run / 'gaps.json').write_text(json.dumps({'products': products, 'new_products': new}, ensure_ascii=False, indent=1))
    rows = Counter(g['kind'] for p in products for g in p['gaps'])
    pages = Counter(kind for p in products for kind in {g['kind'] for g in p['gaps']})
    text = f'# Catalogue gaps\n\nproducts {len(products)}, new {len(new)}\n\n| gap | rows | products |\n|---|---|---|\n'
    text += ''.join(f'| {kind} | {n} | {pages[kind]} |\n' for kind, n in rows.most_common())
    if new:
        text += '\n## New products\n' + ''.join(f'- {slug}\n' for slug in new)
    (run / 'gaps.md').write_text(text)
    print(text)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest='command', required=True)
    commands.add_parser('snapshot').add_argument('dir', type=Path)
    command = commands.add_parser('report')
    command.add_argument('dir', type=Path)
    command.add_argument('--previous', type=Path)
    args = parser.parse_args()
    snapshot(args.dir) if args.command == 'snapshot' else report(args.dir, args.previous)
