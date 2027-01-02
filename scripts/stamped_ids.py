#!/usr/bin/env python3
"""Builds priv/cardmarket/stamped_ids.tsv: the stamped versions of cards that are Cardmarket products of their own.

usage: stamped_ids.py --tcgdex CHECKOUT --cards CARDS.json WORK [--out priv/cardmarket/stamped_ids.tsv]

Run it again when a new set is out; nothing in the list is written by hand.

CHECKOUT    a fresh copy of TCGdex's database: git clone --depth 1 https://github.com/tcgdex/cards-database
            Only read as text. Each version of a card (variants_detailed in the API) has its stamp and its product there.
CARDS.json  every page of the MCP tool search_cards (limit 200), as one list of its items: the ids our cards have.
WORK        a directory for downloads, empty for a new list: files already there are not read again, so that a stopped
            run can go on, and old ones would hide the new set. It gets Cardmarket's products and prices (the import's
            files), TCGplayer's stamped cards (tcgcsv.com) and each candidate's TCGdex document, one request a second
            at most. WORK/left_out.tsv says why each version is missing.

A version is listed when TCGdex gives it a Cardmarket product of its own, and the card's ordinary product to a version
without that stamp. Left out:
- first editions, World Championship decks (the player's signature is no stamp), oversize cards, versions not in English;
- reverse holo versions: the trend we store for a product is not that print's;
- a product TCGdex also gives another version or card, or that is one of our cards' ordinary product;
- a product Cardmarket does not list, or lists as another card than the ordinary one;
- two products under one stamp of a card, which a visitor could not tell apart;
- a version TCGdex's live API gives otherwise;
- a stamp TCGplayer contradicts: it prices the pair clearly the other way round (by more than twice), or knows the
  card with the stamp of another championship only;
- a stamped version over a fifth cheaper than the ordinary card, or over 30 times dearer, unless TCGplayer agrees. It
  agrees when it has the card with this stamp at a price within three times Cardmarket's.
"""
import argparse
import json
import re
import subprocess
import time
import urllib.parse
from collections import Counter, defaultdict
from pathlib import Path

USER_AGENT = 'card-data-check/1.0'
CARDMARKET = 'https://downloads.s3.cardmarket.com/productCatalog'
SINGLES = 'productList/products_singles_6.json'
PRICES = 'priceGuide/price_guide_6.json'
# TCGplayer's groups of stamped cards. Every card of the Prize Pack and Professor Program groups has that stamp.
PRIZE_PACK, PROFESSOR_PROGRAM = '22880', '2332'
GROUPS = ('2374', '1539', '24864', '2155', PRIZE_PACK, PROFESSOR_PROGRAM)
LOWEST, CHEAPER, DEARER, AGREES = 0.02, 0.8, 30, 3
LEAGUE, DAY = r'league', r'pokemon day'
# TCGdex's stamp: its name on the page, and the words of TCGplayer's product names. "Set logo" and "Snowflake" are
# translated (CardText.stamp_label/1), the others are names or printed on the card. A stamp not listed here stops the
# run: give it a name.
STAMPS = {
    'set-logo': ('Set logo', None), 'snowflake': ('Snowflake', r'holiday calendar'), 'staff': ('Staff', r'\[staff\]'),
    'player-rewards-program': ('Play! Pokémon', None), 'professor-program': ('Professor Program', None),
    'pokemon-center': ('Pokémon Center', r'pokemon center'), 'gamestop': ('GameStop', r'game ?stop'),
    'eb-games': ('EB Games', r'eb ?games(?! exclusive apac)'), 'pre-release': ('Prerelease', r'prerelease'),
    'trick-or-trade': ('Trick or Trade', r'trick or trade|pokeween'), 'winner': ('Winner', r'\[winner\]'),
    'regional-championships': ('Regional Championships', r'regional champ'),
    'national-championships': ('National Championships', r'national champ|north america champ'),
    'state-championships': ('State Championships', r'state champ'),
    'city-championships': ('City Championships', r'city champ'), 'gym-challenge': ('Gym Challenge', r'gym challenge'),
    'poke-ball-league': ('Pokémon League', LEAGUE), 'great-ball-league': ('Pokémon League', LEAGUE),
    'ultra-ball-league': ('Pokémon League', LEAGUE), 'master-ball-league': ('Pokémon League', LEAGUE),
    '1st-place': ('1st Place', r'\[1st place\]'), '2nd-place': ('2nd Place', r'\[2nd place\]'),
    '3rd-place': ('3rd Place', r'\[3rd place\]'), '4th-place': ('4th Place', r'\[4th place\]'),
    'build-a-bear': ('Build-A-Bear', r'build-a-bear'), 'toys-r-us': ('Toys R Us', r'toys r us'),
    'pokemon-day': ('Pokémon Day', DAY), '30th-pokeday': ('Pokémon Day', DAY),
    'pokemon-together': ('Pokémon Together', r'pokemon together'), 'horizons': ('Pokémon Horizons', r'horizons'),
    'fossil-museum': ('Pokémon Fossil Museum', r'fossil museum'), 'asia-promo': ('Asia Promo', r'asia promo'),
    'thank-you': ('Thank You', r'thank you'), 'poketour-99': ('Poké Tour 99', r'tour'),
    '25th-celebration': ('Pokémon 25', r'25th anniversary'), 'worlds-2022': ('World Championships 2022', r'worlds? .*2022'),
    'worlds-2023': ('World Championships 2023', r'worlds? .*2023'), 'worlds-2024': ('World Championships 2024', r'worlds? .*2024'),
    'worlds-2025': ('World Championships 2025', r'worlds? .*2025'),
}


def download(url, file):
    if not file.exists():
        part = file.with_suffix('.part')
        subprocess.run(['curl', '-sS', '--fail', '--max-time', '60', '-A', USER_AGENT, '-o', str(part), url], check=True)
        part.replace(file)
        if 'cardmarket' not in url:
            time.sleep(1.1)
    return json.loads(file.read_text(encoding='utf8'))


def block(source, key):
    """The array a card's file gives under `key`, from its opening to its closing bracket; '[]' without one."""
    start = re.search(rf'^\t{key}: *\[', source, re.M)
    depth, quote, i = 0, None, start.end() - 1 if start else len(source)
    first = i
    while i < len(source):
        char = source[i]
        if quote:
            i += char == '\\'
            quote = None if char == quote else quote
        elif char in '"\'':
            quote = char
        elif source.startswith('//', i):
            i = source.index('\n', i)
        elif char in '[{':
            depth += 1
        elif char in ']}':
            depth -= 1
            if depth == 0:
                return source[first:i + 1]
        i += 1
    return '[]'


def parsed(text):
    text = re.sub(r'//[^\n]*|/\*.*?\*/', '', text, flags=re.S).replace("'", '"')
    text = re.sub(r'([{,]\s*)([A-Za-z_]\w*)\s*:', r'\1"\2":', text)
    return json.loads(re.sub(r',(\s*[}\]])', r'\1', text))


def tcgdex(checkout):
    """{card id: {versions, set, total}} and the signatures of the World Championship decks."""
    cards = {}
    for file in checkout.glob('data/*/*.ts'):
        source = file.read_text(encoding='utf8')
        set_id = re.search(r'\bid: *["\']([^"\']+)', source)
        name = re.search(r'\bname: *\{.*?\ben: *(["\'])(.*?)\1', source, re.S)
        total = re.search(r'\bofficial: *(\d+)', source)
        for card in file.with_suffix('').glob('*.ts') if set_id else []:
            cards[f'{set_id[1]}-{card.stem}'] = {
                'versions': parsed(block(card.read_text(encoding='utf8'), 'variants')),
                'set': name[2] if name else '', 'total': int(total[1]) if total else None}
    types = (checkout / 'interfaces.d.ts').read_text(encoding='utf8')
    signatures = types[types.index('// worlds deck player signatures'):types.index('export interface variant_detailed')]
    return cards, set(re.findall(r"'([a-z0-9-]+)'", signatures))


def product(version):
    return (version.get('thirdParty') or {}).get('cardmarket')


def stamps(version):
    return tuple(version.get('stamp') or ())


def real(price):
    """The trend as the import stores it: none when it is only Cardmarket's lowest listing price."""
    trend, low = price.get('trend'), price.get('low')
    return trend if trend and not (trend <= LOWEST and low and low > LOWEST) else None


def us_price(version):
    """TCGplayer's price of the version, never of its reverse holo."""
    prices = ((version.get('pricing') or {}).get('tcgplayer') or {}).items()
    return next((p['marketPrice'] for print_, p in prices
                 if isinstance(p, dict) and p.get('marketPrice') and not print_.startswith('reverse')), None)


def plain(text):
    return re.sub(r'[^a-z0-9]', '', text.lower().replace('é', 'e'))


def us_products(work):
    """{(card name, number): [(title, group, total, price)]} of TCGplayer's stamped cards."""
    found = defaultdict(list)
    for group in GROUPS:
        url = f'https://tcgcsv.com/tcgplayer/3/{group}'
        prices = {p['productId']: p['marketPrice'] for p in download(f'{url}/prices', work / f'{group}-prices.json')['results']
                  if p.get('marketPrice')}
        for item in download(f'{url}/products', work / f'{group}-products.json')['results']:
            number = next((e['value'] for e in item.get('extendedData', []) if e['name'] == 'Number'), None)
            if number:
                name = plain(re.split(r' \(| \[| - | \d+/', item['name'])[0])
                number, _, total = number.lower().partition('/')
                found[name, number.lstrip('0')].append(
                    (item['name'].lower(), group, int(total) if total.isdigit() else None, prices.get(item['productId'])))
    return found


def names(stamp, card_set, title, group):
    """Whether a TCGplayer product's title (or its group) names this stamp."""
    if stamp == 'player-rewards-program':
        return group == PRIZE_PACK
    if stamp == 'professor-program':
        return group == PROFESSOR_PROGRAM
    if stamp == 'set-logo':
        return 'prerelease' in title or (card_set.lower() in title and 'stamp' in title)
    return bool(re.search(STAMPS[stamp][1], title))


def second_source(version, products):
    """What TCGplayer says of the version: 'agrees', 'contradicts' or None when it cannot tell."""
    cardmarket, ordinary = version['trend'], version['ordinary_trend']
    us, us_ordinary = version['us']
    if us and us_ordinary and cardmarket and ordinary:
        here, there = cardmarket / ordinary, us / us_ordinary
        if (here > 1) != (there > 1) and max(here / there, there / here) > 2:
            return 'contradicts'
    titles = [p for p in products if version['total'] is None or p[2] in (None, version['total'])]
    named = [p for p in titles if all(names(s, version['set'], p[0], p[1]) for s in version['stamp'])
             and ('staff' in version['stamp'] or '[staff]' not in p[0])
             and (any('-place' in s for s in version['stamp']) or ' place]' not in p[0])]
    championship = any(s.endswith('-championships') for s in version['stamp'])
    if championship and not named and any('championship' in p[0] for p in titles):
        return 'contradicts'
    us_prices = [us] + [p[3] for p in named]
    if cardmarket and any(p and max(p / cardmarket, cardmarket / p) <= AGREES for p in us_prices):
        return 'agrees'
    return None


def label(version):
    return ', '.join(STAMPS[s][0] for s in version['stamp'])


def versions(cards, signatures, ours, listed, prices, leave):
    """The versions that pass every rule that needs no further request."""
    used = defaultdict(set)
    for card_id, card in cards.items():
        for version in card['versions']:
            used[product(version)].add((card_id, stamps(version)))
    ordinary_ids = {c['cardmarket_id'] for c in ours.values() if c['cardmarket_id']}
    # Not every card of a World Championship deck has the signature in TCGdex; its Cardmarket expansion has no set card.
    sets = {listed[i]['idExpansion'] for i in ordinary_ids if i in listed}
    decks = {listed[product(v)]['idExpansion'] for c in cards.values() for v in c['versions']
             if set(stamps(v)) & signatures and product(v) in listed} - sets
    for card_id, card in cards.items():
        for version in card['versions']:
            stamp, own = stamps(version), product(version)
            if not stamp or card_id not in ours:
                continue
            ordinary = ours[card_id]['cardmarket_id']
            base = [v for v in card['versions'] if product(v) == ordinary and set(stamps(v)) < set(stamp) and v.get('size') != 'jumbo']
            rules = [
                ('first edition', '1st-edition' in stamp),
                ('World Championship deck', set(stamp) & signatures or own in listed and listed[own]['idExpansion'] in decks),
                ('oversize', version.get('size') == 'jumbo'),
                ('reverse holo', version.get('type') == 'reverse'),
                ('not in English', version.get('languages') and 'en' not in version['languages']),
                ('no Cardmarket product', not own),
                ('product of several versions or cards', len(used[own]) > 1),
                ('our ordinary product', own in ordinary_ids),
                ('no ordinary product to stand beside', not ordinary or not base),
                ('ordinary product of several cards', len({c for c, _ in used[ordinary]}) > 1),
                ('not the same card on Cardmarket', own not in listed or ordinary not in listed
                 or listed[own]['idMetacard'] != listed[ordinary]['idMetacard']),
            ]
            reason = next((name for name, hit in rules if hit), None)
            if reason:
                leave(card_id, own, stamp, reason)
                continue
            yield {'id': card_id, 'name': ours[card_id]['name'], 'product': own, 'ordinary': ordinary, 'all': stamp,
                   'stamp': [s for s in stamp if s not in stamps(base[0])], 'set': card['set'], 'total': card['total'],
                   'trend': real(prices.get(own, {})), 'ordinary_trend': real(prices.get(ordinary, {}))}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--tcgdex', type=Path, required=True)
    parser.add_argument('--cards', type=Path, required=True)
    parser.add_argument('--out', type=Path, default=Path('priv/cardmarket/stamped_ids.tsv'))
    parser.add_argument('work', type=Path)
    args = parser.parse_args()
    (args.work / 'live').mkdir(parents=True, exist_ok=True)
    ours = {c['tcgdex_id']: c for c in json.loads(args.cards.read_text(encoding='utf8'))}
    listed = {p['idProduct']: p for p in download(f'{CARDMARKET}/{SINGLES}', args.work / 'singles.json')['products']}
    prices = {p['idProduct']: p for p in download(f'{CARDMARKET}/{PRICES}', args.work / 'prices.json')['priceGuides']}
    cards, signatures = tcgdex(args.tcgdex)
    left_out, kept = [], {}

    def leave(card_id, own, stamp, reason):
        left_out.append((card_id, own or '', '+'.join(stamp), reason))

    for version in versions(cards, signatures, ours, listed, prices, leave):
        kept[version['id'], version['product']] = version
    same = Counter((v['id'], label(v)) for v in kept.values())
    products = us_products(args.work)
    found = []
    for version in kept.values():
        file = args.work / 'live' / f"{version['id']}.json"
        live = download('https://api.tcgdex.net/v2/en/cards/' + urllib.parse.quote(version['id']), file)['variants_detailed']
        mine = [v for v in live or [] if product(v) == version['product'] and stamps(v) == version['all']]
        ordinary = [v for v in live or [] if product(v) == version['ordinary']]
        version['us'] = [next(filter(None, map(us_price, group)), None) for group in (mine, ordinary)]
        number = version['id'].rsplit('-', 1)[1].lower().lstrip('0')
        says = second_source(version, products[plain(version['name']), number])
        ratio = version['trend'] / version['ordinary_trend'] if version['trend'] and version['ordinary_trend'] else 1
        rules = [
            ('one stamp, two products', same[version['id'], label(version)] > 1),
            ('other in the live API', not mine or not ordinary),
            ('TCGplayer contradicts', says == 'contradicts'),
            ('over a fifth cheaper, unconfirmed', ratio < CHEAPER and says != 'agrees'),
            ('over 30 times dearer, unconfirmed', ratio > DEARER and says != 'agrees'),
        ]
        reason = next((name for name, hit in rules if hit), None)
        if reason:
            leave(version['id'], version['product'], version['all'], reason)
        else:
            found.append({**version, 'says': says})

    commit = subprocess.run(['git', '-C', str(args.tcgdex), 'log', '-1', '--format=%h of %cs'], capture_output=True, text=True,
                            check=True).stdout.strip()
    found.sort(key=lambda v: (re.sub(r'\d+', lambda n: n[0].zfill(6), v['id']), v['product']))
    args.out.write_text(
        '# TCGdex card id\tCardmarket product id of the stamped version\tits stamp, beyond what the ordinary product has\n'
        f'# Built by scripts/stamped_ids.py, not by hand, from TCGdex\'s variants_detailed (cards-database {commit}, MIT).\n'
        '# Left out: products shared with another version or card, first editions, World Championship decks, oversize and\n'
        '# reverse holo cards, and versions whose stamp or price a second source contradicts or an unlikely price leaves in doubt. The script has the rules.\n'
        + ''.join(f"{v['id']}\t{v['product']}\t{label(v)}\n" for v in found), encoding='utf8')
    (args.work / 'left_out.tsv').write_text(''.join('\t'.join(map(str, row)) + '\n' for row in sorted(left_out, key=str)), encoding='utf8')
    (args.work / 'found.json').write_text(json.dumps(found, ensure_ascii=False), encoding='utf8')
    print(f"versions {len(found)}, cards {len({v['id'] for v in found})}, with a price {sum(bool(v['trend']) for v in found)}, "
          f"TCGplayer agrees {sum(v['says'] == 'agrees' for v in found)}")
    for reason, count in Counter(row[3] for row in left_out).most_common():
        print(f'left out {count}: {reason}')


if __name__ == '__main__':
    main()
