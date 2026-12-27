#!/usr/bin/env python3
"""Search measurement: windows of settled days, the weekly board, the watch on shipped changes.

usage: search_watch.py windows [--date DATE]
       search_watch.py board GSC.json... --baseline FIRST_DAY [--date DATE] [--save BOARD.tsv]
       search_watch.py changes GSC.json... --register CHANGES.tsv [--date DATE] [--no-live]

Each GSC.json is one response of the OpenSEO tool `get_search_console_performance` with dimensions ["date","page"]
and rowLimit 1000, saved as it came: one file per page of rows (`startRow` = the previous `nextStartRow`) until
`hasMore` is false. It starts at the baseline week and at least 28 days before the board's week ends (board) or 7 days before the oldest open change
(changes) and ends at DATE, by default today (UTC). The board's week is the last Monday to Sunday that ended at least
three days before DATE. The register's columns are ref, shipped, what, urls, match, expect, closed; the board's are
week_end, row, impressions, clicks, pages, position, entries, note.

Rules the numbers follow:
- Search Console keeps revising its newest days, so no window ends later than DATE - 3 days. A window that
  would is "waiting for data", never a number.
- A file that is missing, not `ok`, without rows, not covering the dates above, or a set of pages with one missing
  is a data error, never a zero: the rows come sorted by clicks, so a cut set silently loses the newest days.
- A zero on a complete window is a real zero.
- Under FLOOR impressions in the baseline a change is "too little to judge": the page checks still count.
"""
import argparse
import csv
import datetime as dt
import json
import re
import subprocess
import sys
import time
from pathlib import Path

SITE = 'sc-domain:tcg.cheap'
LAG = 3            # days Search Console needs before a day stops changing
WATCH = 14         # days a shipped change is watched
FLOOR = 20         # baseline impressions in 7 days below which traffic is not judged
DROP = 0.25        # fall against the baseline that raises an alert
UA = 'tcg-cheap-agent/1.0 (daily)'
SLUGS = {  # region: (products, sets, cards) – lib/tcg_cheap/countries/*.ex
    'pl': ('produkty', 'rozszerzenia', 'karty'), 'cz': ('produkty', 'sety', 'karty'),
    'hu': ('termekek', 'szettek', 'kartyak'), 'se': ('produkter', 'set', 'kort'),
    'hr': ('proizvodi', 'setovi', 'karte'), 'pt': ('produtos', 'expansoes', 'cartas'),
    'nl': ('producten', 'sets', 'kaarten'), 'si': ('izdelki', 'seti', 'karte'),
    'uk': ('products', 'sets', 'cards')}
TYPES = ['home', 'list', 'product', 'set', 'card', 'guide', 'other']


def day(s):
    return dt.date.fromisoformat(s)


def page_type(url):
    """(region, type) of a tcg.cheap URL; URLs from before 2026-11-14 have no region prefix and are Polish."""
    path, _, query = re.sub(r'^https?://[^/]+', '', url).split('#')[0].partition('?')
    seg = [s for s in path.split('/') if s]
    if not seg and 'rozszerzenie=' in query:   # a set's address until 2026-11-10
        return 'pl', 'set'
    region = seg.pop(0) if seg and seg[0] in SLUGS else 'pl'
    products, sets, cards = SLUGS[region]
    if not seg:
        return region, 'home'
    if seg[0] == products:
        return region, 'product' if len(seg) > 1 else 'list'
    if seg[0] == sets:
        if len(seg) >= 4 and seg[2] == cards:
            return region, 'card'
        return region, 'set' if len(seg) > 1 else 'list'
    if seg[0] == cards:
        return region, 'list'
    return region, 'guide' if len(seg) == 1 and '-' in seg[0] else 'other'


def load(paths, first, today):
    """Rows from `first` on as (date, url, clicks, impressions, position), or exit with the data error."""
    rows, pages = [], []
    for path in paths:
        try:
            data = json.load(open(path))
        except (OSError, ValueError) as e:
            sys.exit(f'DATA ERROR: {path}: {e} – report "failed", not 0')
        data = data.get('structuredContent', data)
        if not data.get('ok') or data.get('dimensions') != ['date', 'page'] or data.get('siteUrl') != SITE:
            sys.exit(f'DATA ERROR: {path}: ok={data.get("ok")} dimensions={data.get("dimensions")} '
                     f'siteUrl={data.get("siteUrl")} – report "failed", not 0')
        if 'hasMore' not in data or data.get('rowCount') != len(data['rows']):
            sys.exit(f'DATA ERROR: {path}: hasMore={data.get("hasMore")}, {len(data["rows"])} rows of '
                     f'{data.get("rowCount")} – the answer was cut, report "failed", not 0')
        if day(data['startDate']) > first or day(data['endDate']) < today - dt.timedelta(days=LAG):
            sys.exit(f'DATA ERROR: {path} covers {data["startDate"]}..{data["endDate"]}, '
                     f'need {first} or earlier to {today - dt.timedelta(days=LAG)} or later')
        pages.append((data['startDate'], data['endDate'], bool(data['hasMore']), data.get('nextStartRow'), len(data['rows'])))
        rows += [(day(r['keys'][0]), r['keys'][1], r['clicks'], r['impressions'], r['position']) for r in data['rows']]
    # The pages must be one read: same dates, each page starting where the one before ended, the last one final.
    pages.sort(key=lambda p: (not p[2], p[3] or 0))
    seen = 0
    for i, (start, end, more, nxt, n) in enumerate(pages):
        seen += n
        if (start, end) != pages[0][:2] or more != (i < len(pages) - 1) or (more and nxt != seen):
            sys.exit(f'DATA ERROR: the {len(pages)} file(s) are not one complete read (a page is missing, repeated or '
                     f'from another request; hasMore must be false on exactly the last) – report "failed", not 0')
    if not rows:
        sys.exit('DATA ERROR: no rows at all – report "failed", not 0')
    if len(set(r[:2] for r in rows)) != len(rows):
        sys.exit('DATA ERROR: the pages repeat rows – fetch them again with consecutive startRow values')
    return rows


def total(rows, a, b, keep=lambda url: True):
    """Impressions, clicks, pages and impression-weighted position of the rows in a..b."""
    sel = [r for r in rows if a <= r[0] <= b and keep(r[1])]
    imp = sum(r[3] for r in sel)
    pos = sum(r[3] * r[4] for r in sel) / imp if imp else None
    return {'impressions': imp, 'clicks': sum(r[2] for r in sel), 'pages': len({r[1] for r in sel}), 'position': pos}


def windows(today, baseline=None):
    end = today - dt.timedelta(days=LAG)
    end -= dt.timedelta(days=(end.weekday() + 1) % 7)   # back to a Sunday: weeks are Monday to Sunday
    spans = {'cur': (end - dt.timedelta(days=6), end),
             'prior': (end - dt.timedelta(days=13), end - dt.timedelta(days=7)),
             '28d': (end - dt.timedelta(days=27), end)}
    if baseline:
        spans['baseline'] = (baseline, baseline + dt.timedelta(days=6))
    return spans


def fmt(t):
    pos = f"{t['position']:.1f}" if t['position'] is not None else '–'
    return f"{t['impressions']} / {t['clicks']} / {t['pages']} / {pos}"


def board(rows, today, baseline, save):
    w = windows(today, baseline)
    last = max(r[0] for r in rows)
    print(f"Search Console by page type – impressions / clicks / pages / position. Newest day with a row: {last}.")
    print(f"\n| type | {w['cur'][0]}..{w['cur'][1]} | {w['prior'][0]}..{w['prior'][1]} | baseline {w['baseline'][0]}..{w['baseline'][1]} |")
    print('|---|---|---|---|')
    saved = []
    for t in TYPES + ['all']:
        keep = (lambda u: True) if t == 'all' else (lambda u, t=t: page_type(u)[1] == t)
        c, p, b = (total(rows, *w[k], keep) for k in ('cur', 'prior', 'baseline'))
        print(f'| {t} | {fmt(c)} | {fmt(p)} | {fmt(b)} |')
        saved.append([str(w['cur'][1]), t, c['impressions'], c['clicks'], c['pages'],
                      '' if c['position'] is None else f"{c['position']:.1f}", '', ''])
    regions = {r: total(rows, *w['cur'], lambda u, r=r: page_type(u)[0] == r)['impressions'] for r in SLUGS}
    print('\nBy region, this week: ' + ', '.join(f'{r} {n}' for r, n in regions.items()))

    print(f"\nTitle rule ({w['28d'][0]}..{w['28d'][1]}; position 4–15, at least 30 impressions, not a home page):")
    found = False
    for url in sorted({r[1] for r in rows}):
        t = total(rows, *w['28d'], lambda u, url=url: u == url)
        if page_type(url)[1] != 'home' and t['impressions'] >= 30 and 4 <= t['position'] <= 15:
            found = True
            print(f"- {url}: {fmt(t)} – qualifies")
    if not found:
        print('- no page qualifies; the rule stays asleep')

    if save:
        text = save.read_text()
        have = {tuple(line.split('\t')[:2]) for line in text.splitlines()}
        new = [r for r in saved if (r[0], r[1]) not in have]
        with save.open('a') as file:
            if not text.endswith('\n'):
                file.write('\n')
            file.writelines('\t'.join(map(str, r)) + '\n' for r in new)
        print(f'\n{len(new)} rows appended to {save}')


def fetch(url):
    """What a crawler gets at url: status and the tags a change must not break."""
    r = subprocess.run(['curl', '-sS', '-m', '25', '--http2', '-A', UA, '-o', '-', '-w', '\n%{http_code}', url],
                       capture_output=True, text=True)
    if r.returncode != 0:
        return {'error': r.stderr.strip()[:120]}
    body, _, status = r.stdout.rpartition('\n')
    if status in ('403', '429'):
        return {'error': f'refused with {status}'}
    head = body.split('</head>')[0]

    def attr(tag, key, value, wanted):
        """The `wanted` attribute of the first <tag> in the head whose `key` attribute is `value`, in any order."""
        for el in re.findall(rf'<{tag}\b[^>]*>', head, re.I):
            attrs = {k.lower(): a or b for k, a, b in re.findall(r'''([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')''', el)}
            if attrs.get(key, '').lower() == value:
                return attrs.get(wanted)
        return None

    title = re.search(r'<title[^>]*>(.*?)</title>', head, re.S | re.I)
    types, bad = [], 0
    for b in re.findall(r'''<script[^>]*type=["']application/ld\+json["'][^>]*>(.*?)</script>''', body, re.S | re.I):
        try:
            d = json.loads(b)
        except ValueError:
            bad += 1
            continue
        for x in (d if isinstance(d, list) else d.get('@graph', [d]) if isinstance(d, dict) else []):
            t = x.get('@type') if isinstance(x, dict) else None
            types += t if isinstance(t, list) else [t]
    return {'status': status, 'title': title and title[1], 'description': attr('meta', 'name', 'description', 'content'),
            'canonical': attr('link', 'rel', 'canonical', 'href'),
            # a page without the tag is indexable
            'robots': attr('meta', 'name', 'robots', 'content') or 'index, follow', 'ld': types, 'ld_broken': bad}


def faults(url, expect, got):
    """Which expectations of the register row the page fails."""
    want = dict(kv.split('=', 1) for kv in expect.split())
    out = []
    if got['status'] != want.get('status', '200'):
        out.append(f"status {got['status']}")
    robots = want.get('robots', 'index' if got['status'] == '200' else None)
    if robots and not re.search(rf'(^|[ ,]){robots}([ ,]|$)', got['robots']):
        out.append(f"robots \"{got['robots']}\", expected {robots}")
    if got['status'] != '200':
        return out
    for tag in ('title', 'description'):
        if not (got[tag] or '').strip():
            out.append(f'no {tag}')
    canonical = want.get('canonical', 'self')
    if got['canonical'] != (url if canonical == 'self' else canonical):
        out.append(f"canonical {got['canonical']}")
    if got['ld_broken']:
        out.append(f"{got['ld_broken']} JSON-LD block(s) do not parse")
    if 'ld' in want and want['ld'] not in got['ld']:
        out.append(f"no JSON-LD {want['ld']} (has {got['ld']})")
    return out


def traffic(rows, shipped, match, today):
    """Baseline (7 days before shipping) against days 1–7 and 8–14 after it, each judged only when complete."""
    keep = lambda u: re.search(match, u) is not None
    one = dt.timedelta(days=1)
    if shipped - one > today - LAG * one:
        return [f'baseline {shipped - 7 * one}..{shipped - one}: waiting for data until {shipped - one + LAG * one}']
    base = total(rows, shipped - 7 * one, shipped - one, keep)
    out = [f"baseline {shipped - 7 * one}..{shipped - one}: {fmt(base)}"]
    for a, b in ((1, 7), (8, 14)):
        start, end = shipped + a * one, shipped + b * one
        if end > today - LAG * one:
            out.append(f'days {a}–{b} ({start}..{end}): waiting for data until {end + LAG * one}')
            continue
        t = total(rows, start, end, keep)
        if base['impressions'] < FLOOR:
            verdict = 'too little to judge'
        elif t['impressions'] < base['impressions'] * (1 - DROP) or (base['clicks'] >= 5 and t['clicks'] < base['clicks'] * (1 - DROP)):
            verdict = f'ALERT: fell more than {DROP:.0%} '
        else:
            verdict = 'holds'
        out.append(f'days {a}–{b} ({start}..{end}): {fmt(t)} – {verdict}')
    return out


def changes(rows, open_rows, today, live):
    print(f'{len(open_rows)} change(s) under watch (impressions / clicks / pages / position).')
    for c in open_rows:
        shipped = day(c['shipped'])
        final = shipped + dt.timedelta(days=WATCH + LAG)
        print(f"\n## {c['ref']} – {c['what']} (live {shipped}, watch ends {final})")
        for line in traffic(rows, shipped, c['match'], today):
            print('- ' + line)
        if live:
            for url in c['urls'].split():
                got = fetch(url)
                bad = faults(url, c['expect'], got) if 'error' not in got else []
                print(f"- {url}: " + (f"NOT CHECKED: {got['error']}" if 'error' in got else 'OK' if not bad else 'BROKEN: ' + '; '.join(bad)))
                time.sleep(4)   # the site answers 429 to bursts; other agents share this address
        if today >= final:
            print(f'- watch is over: write `closed` in the register as "{today} <verdict of days 8–14>"')


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest='command', required=True)
    for name in ('windows', 'board', 'changes'):
        command = commands.add_parser(name)
        command.add_argument('--date', type=day, default=dt.datetime.now(dt.timezone.utc).date())
        if name != 'windows':
            command.add_argument('files', nargs='+')
        if name == 'board':
            command.add_argument('--baseline', type=day, required=True, help='first of the seven days to compare with')
            command.add_argument('--save', type=Path, help="append the week's rows to this board")
        if name == 'changes':
            command.add_argument('--register', type=Path, required=True)
            command.add_argument('--no-live', action='store_true', help='do not fetch the pages')
    args = parser.parse_args()
    if args.command == 'windows':
        for name, (first, last) in windows(args.date).items():
            print(f'{name}\t{first}\t{last}')
    elif args.command == 'board':
        spans = windows(args.date, args.baseline)
        if spans['baseline'][1] > args.date - LAG * dt.timedelta(days=1):
            parser.error('the baseline week must have ended at least three days before DATE')
        if args.save and not args.save.exists():
            parser.error(f'{args.save} does not exist')
        first = min(start for start, _ in spans.values())
        board(load(args.files, first, args.date), args.date, args.baseline, args.save)
    else:
        with args.register.open() as file:
            open_rows = [c for c in csv.DictReader(file, delimiter='\t', quoting=csv.QUOTE_NONE) if not c['closed']]
        if not open_rows:
            sys.exit('no change under watch')
        first = min(day(c['shipped']) for c in open_rows) - dt.timedelta(days=7)
        changes(load(args.files, first, args.date), open_rows, args.date, not args.no_live)


if __name__ == '__main__':
    main()
