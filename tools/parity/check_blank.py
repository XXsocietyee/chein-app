#!/usr/bin/env python3
"""Blank / broken-render gate for CheinHost page x state shots (host-parity-shots workflow).

    python3 tools/parity/check_blank.py check --shots native --specs specs.txt [--springboard home.png]
                                              [--not-taken not-taken.txt]
                                              [--md blank-gate.md] [--json blank-gate.json] [--no-fail]
    python3 tools/parity/check_blank.py blanks --shots native --specs specs.txt [--not-taken not-taken.txt]
                                                                                    the specs to open once more
    python3 tools/parity/check_blank.py merge shard-*/blank-gate.json [--md ...] [--json ...] [--no-fail]

`specs.txt` holds one shot spec per line in the workflow naming (`<page>` = state normal, `<page>@<state>`,
optionally `~<look>`); tools/parity/page_states.py prints the full CheinPageSpec matrix in that form.
Every spec gets one verdict; a shot fails on any of:

  MISSING  no `<spec>.png` in --shots although the state is declared (launch failed / no screenshot).
  CRASHED  the shot matches the Springboard home screen taken before the app was installed (app died).
  BLANK    near-uniform image: the largest per-channel std-dev of the content area (status bar and home
           indicator cropped) is below --min-std. An empty/EmptyView fallback or a dimmed cold launch.
  RED      a red SwiftUI error / placeholder view: more than --max-red of the content area is saturated red.
  SAME     a non-baseline state renders identically to the page's baseline state (`normal`, else the first
           declared state): mean abs diff below --same-mean and almost no pixel moves. The state is ignored.
           A spec without a state, or one that repeats the baseline (`page@normal`), is the baseline itself.

A page listed in --again was blank or missing at first and was opened a second time with a longer wait. When the second
shot is good the page passes and is listed as SLOW; when it is not, it stays BLANK or MISSING.

A spec listed in --not-taken was never opened because the shoot ran out of its time budget. It has no shot, but that is
not a fault of the page: it is reported as `not taken: time` (no MISSING, no failure) and `blanks` does not offer it
again.

Writes a markdown table (page, state, verdict, detail) and a JSON report; exits 1 when any spec fails
(unless --no-fail). --thumbs DIR keeps a small jpg of every failing shot. Needs Pillow.
"""
import argparse, json, os, pathlib, sys

W, H = 201, 437          # 1/6 of a 1206x2622 iPhone 17 Pro shot; enough for statistics, fast for 2k+ shots
TOP, BOTTOM = 0.07, 0.04  # status bar (clock changes between shots) and home indicator


def load(path):
    from PIL import Image
    im = Image.open(path).convert('RGB').resize((W, H))
    return im.crop((0, int(H * TOP), W, H - int(H * BOTTOM)))


def stats(im):
    from PIL import ImageStat
    s = ImageStat.Stat(im)
    from PIL import ImageChops
    r, g, b = im.split()
    mask = ImageChops.multiply(ImageChops.multiply(r.point(lambda v: 255 if v >= 170 else 0),
                                                   g.point(lambda v: 255 if v <= 80 else 0)),
                               b.point(lambda v: 255 if v <= 80 else 0))
    red = mask.histogram()[255] / (im.width * im.height)
    return max(s.stddev), red


def diff(a, b):
    from PIL import ImageChops, ImageStat
    d = ImageChops.difference(a, b)
    mean = sum(ImageStat.Stat(d).mean) / 3
    moved = sum(d.convert('L').histogram()[9:]) / (d.width * d.height)
    return mean, moved


def parse(spec):
    base = spec.split('~', 1)[0]
    page, _, state = base.partition('@')
    return page, state or 'normal'


def read_specs(path):
    return [l.strip() for l in pathlib.Path(path).read_text().splitlines() if l.strip() and not l.startswith('#')]


def not_taken(a):
    """Specs the shoot skipped because its time budget ran out (--not-taken), as a set."""
    path = getattr(a, 'not_taken', None)
    return set(read_specs(path)) if path and os.path.exists(path) else set()


def blanks(a):
    """Specs with no shot or a near-uniform one, in shooting order. Specs not taken for time are left out."""
    found = []
    skipped = not_taken(a)
    for sp in read_specs(a.specs):
        if sp in skipped:
            continue
        shot = pathlib.Path(a.shots) / f'{sp}.png'
        if not shot.exists() or stats(load(shot))[0] < a.min_std:
            found.append(sp)
    return found


def check(a):
    specs = read_specs(a.specs)
    again = set(read_specs(a.again)) if a.again and os.path.exists(a.again) else set()
    skipped = not_taken(a)
    shots = pathlib.Path(a.shots)
    home = load(a.springboard) if a.springboard and os.path.exists(a.springboard) else None
    pages = {}
    for sp in specs:
        pages.setdefault(parse(sp)[0], []).append(sp)
    sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
    import page_states
    declared = page_states.catalog()
    rows, cache = [], {}

    def img(sp):
        if sp not in cache:
            p = shots / f'{sp}.png'
            cache[sp] = load(p) if p.exists() else None
        return cache[sp]

    for page, sps in pages.items():
        # Baseline: the page's declared baseline state (`normal`, else its first CheinPageSpec state), when shot.
        want = page_states.baseline(declared[page]) if declared.get(page) else 'normal'
        base = next((s for s in sps if parse(s)[1] == want and '~' not in s), None)
        for sp in sps:
            _, state = parse(sp)
            row = {'spec': sp, 'page': page, 'state': state + (f" ~{sp.split('~', 1)[1]}" if '~' in sp else ''),
                   'fails': [], 'detail': ''}
            im = img(sp)
            if im is None and sp in skipped:
                row['not_taken'] = 'time'
                row['detail'] = 'not taken: time'
                rows.append(row)
                continue
            if im is None:
                row['fails'].append('MISSING')
                row['detail'] = 'no shot'
                rows.append(row)
                continue
            std, red = stats(im)
            det = [f'std {std:.1f}']
            if home is not None:
                hm, hmv = diff(im, home)
                if hm < a.same_mean * 3 and hmv < 0.02:
                    row['fails'].append('CRASHED')
                    det.append('home screen')
            if std < a.min_std:
                row['fails'].append('BLANK')
            if red > a.max_red:
                row['fails'].append('RED')
                det.append(f'red {red:.0%}')
            is_baseline = '@' not in sp or state == want
            if base and sp != base and not is_baseline and '~' not in sp and img(base) is not None:
                m, mv = diff(im, img(base))
                det.append(f'Δ{parse(base)[1]} {m:.2f}')
                if m < a.same_mean and mv < a.same_moved:
                    row['fails'].append(f'SAME as {parse(base)[1]}')
            if sp in again and not row['fails']:
                row['slow'] = True
                det.append('slow: blank at first, drawn on the second try')
            row['detail'] = ', '.join(det)
            rows.append(row)
            if row['fails'] and a.thumbs:
                from PIL import Image
                os.makedirs(a.thumbs, exist_ok=True)
                Image.open(shots / f'{sp}.png').convert('RGB').resize((402, 874)).save(f'{a.thumbs}/{sp}.jpg', quality=70)
    return rows


def verdict(r):
    if r['fails']:
        return '❌ ' + ' + '.join(r['fails'])
    if r.get('not_taken'):
        return f"⏱ not taken: {r['not_taken']}"
    return '✅ ok'


def write(rows, a):
    bad = [r for r in rows if r['fails']]
    kinds = {}
    for r in bad:
        for f in r['fails']:
            k = f.split()[0]
            kinds[k] = kinds.get(k, 0) + 1
    pages_bad = sorted({r['page'] for r in bad})
    late = [r for r in rows if r.get('not_taken') and not r['fails']]
    out = ['## Blank / broken-render gate', '',
           f"{len(rows)} page×state shots across {len({r['page'] for r in rows})} pages: "
           f"**{len(rows) - len(bad) - len(late)} ok, {len(bad)} failing** on {len(pages_bad)} pages"
           + (f", **{len(late)} not taken: time** (the shoot ran out of its time budget)" if late else '')
           + (' (' + ', '.join(f'{k} {v}' for k, v in sorted(kinds.items())) + ')' if kinds else '') + '.', '']

    def table(rs):
        t = ['| page | state | verdict | detail |', '|---|---|---|---|']
        t += [f"| `{r['page']}` | `{r['state']}` | {verdict(r)} | {r['detail']} |" for r in rs]
        return t

    if bad:
        out += ['### Failing', ''] + table(bad) + ['']
    if late:
        out += ['### Not taken: time (the shoot stopped before these; no verdict)', ''] + [f"- `{r['spec']}`" for r in late] + ['']
    slow = [r for r in rows if r.get('slow')]
    if slow:
        out += ['### Slow (blank at first, drawn on the second try)', ''] + [f"- `{r['spec']}`" for r in slow] + ['']
    out += ['<details><summary>All shots</summary>', ''] + table(rows) + ['', '</details>', '']
    md = '\n'.join(out)
    if a.md:
        pathlib.Path(a.md).write_text(md, encoding='utf-8')
    if a.json:
        pathlib.Path(a.json).write_text(json.dumps({'rows': rows}, ensure_ascii=False, indent=1), encoding='utf-8')
    summ = os.environ.get('GITHUB_STEP_SUMMARY')
    if summ and not a.no_summary:
        with open(summ, 'a', encoding='utf-8') as f:
            f.write(md + '\n')
    print(md if len(md) < 20000 else '\n'.join(out[:4] + (['### Failing', ''] + table(bad) if bad else [])))
    return 1 if bad and not a.no_fail else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='cmd', required=True)
    c = sub.add_parser('check')
    c.add_argument('--shots', required=True)
    c.add_argument('--specs', required=True)
    c.add_argument('--springboard')
    c.add_argument('--thumbs', help='write a 402x874 jpg of every failing shot here')
    c.add_argument('--min-std', type=float, default=4.0)
    c.add_argument('--max-red', type=float, default=0.30)
    c.add_argument('--same-mean', type=float, default=0.6)
    c.add_argument('--same-moved', type=float, default=0.001)
    c.add_argument('--again', help='specs that were opened a second time, one per line')
    b = sub.add_parser('blanks')
    b.add_argument('--shots', required=True)
    b.add_argument('--specs', required=True)
    for p in (c, b):
        p.add_argument('--not-taken', help='specs skipped because the time budget ran out, one per line')
    b.add_argument('--min-std', type=float, default=4.0)
    m = sub.add_parser('merge')
    m.add_argument('reports', nargs='+')
    for p in (c, m):
        p.add_argument('--md')
        p.add_argument('--json')
        p.add_argument('--no-fail', action='store_true')
        p.add_argument('--no-summary', action='store_true', help='do not append to $GITHUB_STEP_SUMMARY')
    a = ap.parse_args()
    if a.cmd == 'blanks':
        print('\n'.join(blanks(a)))
        return
    if a.cmd == 'check':
        rows = check(a)
    else:
        rows = []
        for r in a.reports:
            rows += json.loads(pathlib.Path(r).read_text(encoding='utf-8'))['rows']
        rows.sort(key=lambda r: (r['page'], r['spec'] != r['page'], r['spec']))
    sys.exit(write(rows, a))


if __name__ == '__main__':
    main()
