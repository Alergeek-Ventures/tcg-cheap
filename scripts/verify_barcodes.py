#!/usr/bin/env python3
"""Checks that the web pages named as proof of a barcode really print it.

usage: verify_barcodes.py --batch CANDIDATES.json RESULTS.json [--batch ...] [--skip-hosts FILE] OUT.json

CANDIDATES  [{ean, candidates: [{product_id, name}]}], the codes that were researched.
RESULTS     {results: [{ean, verdict, product_id, confidence, web_product, sources: [url]}]}, what the research says.
OUT         the results with the verdict "matches" whose product is one of the candidates, each with `checks`
            [{url, status, printed, title}] and `printed`: whether some page answered 200 and prints the code. A page
            whose address is the bare code never counts as printed: read it yourself.
FILE        hosts not to request, one per line; their pages are listed as "not read".

A host is read one page at a time, and left alone after it refuses one.
"""
import argparse
import html
import json
import re
import subprocess
import time
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlparse

USER_AGENT = 'tcg-cheap-agent/1.0 (barcode check)'


def fetch(url, skip):
    """(final address, status, body) after following redirects, never to a host that is not to be requested."""
    for _ in range(6):
        if skip(url):
            return url, 'not read', ''
        answer = subprocess.run(
            ['curl', '-sS', '--proto', '=http,https', '--compressed', '--connect-timeout', '8', '--max-time', '25',
             '-A', USER_AGENT, '-w', '\n%{http_code} %{redirect_url}', '--', url], capture_output=True).stdout.decode('utf-8', 'replace')
        body, _, trailer = answer.rpartition('\n')
        status, _, target = trailer.partition(' ')
        if not target:
            return url, status, body
        url = target
    return url, 'too many redirects', ''


def check(ean, url, skip):
    final, status, body = fetch(url, skip)
    title = re.search(r'<title[^>]*>(.*?)</title>', body, re.S | re.I)
    code = re.compile(rf'(?<!\d)0*{ean.lstrip("0")}(?!\d)')
    # Pages repeat their own address, also when they found nothing, so it is no proof: a page addressed by the bare code
    # (a search, a barcode database) never counts, and on the others the address is taken out before looking.
    addresses = [urlparse(u) for u in (url, final)]
    names = {a.path.rstrip('/').rsplit('/', 1)[-1].rsplit('.', 1)[0] for a in addresses}
    by_code = any(code.search(a.query) for a in addresses) or any(code.fullmatch(n) for n in names)
    own = [n for n in names if code.search(n)]

    def drop_address(token):
        return ' ' if re.search(r'//|\\/|%2F', token[0], re.I) or any(n in token[0] for n in own) else token[0]

    text = re.sub(r'''[^\s"'<>]+''', drop_address, body)
    return {'url': url, 'status': status, 'printed': status == '200' and not by_code and code.search(text) is not None,
            'title': html.unescape(' '.join(title[1].split()))[:110] if title else ''}

def read_host(pages, skip):
    checks, refused = [], False
    for row, ean, url in pages:
        if refused:
            checks.append((row, {'url': url, 'status': 'not read', 'printed': False, 'title': ''}))
            continue
        checks.append((row, check(ean, url, skip)))
        refused = checks[-1][1]['status'] in ('401', '403', '429')
        time.sleep(3)
    return checks

def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--batch', nargs=2, type=Path, action='append', required=True, metavar=('CANDIDATES', 'RESULTS'))
    parser.add_argument('--skip-hosts', type=Path)
    parser.add_argument('out', type=Path)
    args = parser.parse_args()

    rows = []
    for candidates, results in args.batch:
        products = {c['ean']: {p['product_id']: p['name'] for p in c['candidates']} for c in json.loads(candidates.read_text())}
        for row in json.loads(results.read_text())['results']:
            if row['verdict'] != 'matches':
                continue
            if not re.fullmatch(r'\d{8,14}', row['ean']) or not row['ean'].strip('0'):
                raise SystemExit(f"not a barcode: {row['ean']}")
            if row['product_id'] not in products.get(row['ean'], {}):
                print(f"{row['ean']} left out: the product is not one of its candidates")
                continue
            rows.append({**row, 'product_name': products[row['ean']][row['product_id']]})

    skipped = args.skip_hosts.read_text().lower().split() if args.skip_hosts else []

    def skip(url):
        host = urlparse(url).hostname or ''
        return any(host == s or host.endswith('.' + s) for s in skipped)

    hosts = defaultdict(list)
    for index, row in enumerate(rows):
        for url in row['sources']:
            hosts[urlparse(url).hostname].append((index, row['ean'], url))

    checks = defaultdict(list)
    with ThreadPoolExecutor(12) as pool:
        for host in pool.map(lambda pages: read_host(pages, skip), hosts.values()):
            for index, result in host:
                checks[index].append(result)
    for index, row in enumerate(rows):
        row['checks'] = checks[index]
        row['printed'] = any(c['printed'] for c in row['checks'])
        print(f"{row['ean']} {row['confidence']} {'printed' if row['printed'] else 'NOT PRINTED'} | {row['product_name']}")
        for c in row['checks']:
            print(f"    {c['status']} {'code' if c['printed'] else '-'} {c['url']} {c['title']}")
    args.out.write_text(json.dumps(rows, ensure_ascii=False, indent=1))


if __name__ == '__main__':
    main()
