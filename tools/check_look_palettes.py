#!/usr/bin/env python3
"""Look palette parity: App/DesignSystem/CYThemeLook.swift `table(_:_:)` vs mini-program look-tokens.wxss.

The mini-program file is generated (scripts/gen-look-palettes.js); this checker reads its
`.look--<style>.look-palette--<palette>` rows and compares the nine `--lk-*` colours per row.

  python3 tools/check_look_palettes.py            # compare; SKIPPED when the mini-program checkout is absent
  python3 tools/check_look_palettes.py --write    # rewrite the Swift table from the wxss

The mini-program root comes from CHENGYIN_MP_ROOT, else ../chengyin/chengyinhub-xcx. An explicitly
supplied root that is missing fails instead of skipping.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SWIFT = os.path.join(HERE, '..', 'App', 'DesignSystem', 'CYThemeLook.swift')
KEYS = ['bg', 'ink', 'mute', 'a', 'b', 'card', 'pop', 'ctl', 'dim']
STYLES = ['stardust', 'paper', 'survival', 'cyber']
PALETTES = {'default': 'black', 'blue': 'blue', 'red': 'red', 'yellow': 'yellow', 'white': 'white', 'xmas': 'xmas'}
BEGIN = '        // gen:look-palettes BEGIN (tools/check_look_palettes.py --write)'
END = '        // gen:look-palettes END'


def mp_root():
    explicit = os.environ.get('CHENGYIN_MP_ROOT')
    root = explicit or os.path.join(HERE, '..', '..', 'chengyin', 'chengyinhub-xcx')
    path = os.path.join(root, 'pages', 'play', 'look-tokens.wxss')
    if not os.path.isfile(path):
        if explicit:
            print('FAIL: CHENGYIN_MP_ROOT has no pages/play/look-tokens.wxss')
            sys.exit(1)
        print('SKIPPED: mini-program checkout not found (set CHENGYIN_MP_ROOT)')
        sys.exit(0)
    return path


def read_wxss(path):
    rows = {}
    for line in open(path, encoding='utf-8'):
        m = re.match(r'\.look--(\w+)\.look-palette--(\w+)\s*[,{]', line)
        if not m:
            continue
        style, pal = m.group(1), m.group(2)
        if style not in STYLES or pal not in PALETTES:
            continue
        if '--lk-bg' not in line:
            continue  # other per-palette overrides on the same selector (e.g. r17-L32 status colours) carry no look tokens
        vals = {}
        for k in KEYS:
            v = re.search(r'--lk-' + re.escape(k) + r':\s*#([0-9A-Fa-f]{6})', line)
            if not v:
                raise SystemExit('FAIL: %s/%s has no --lk-%s' % (style, pal, k))
            vals[k] = v.group(1).upper()
        rows[(style, PALETTES[pal])] = vals
    return rows


def swift_rows(rows):
    out = []
    for style in STYLES:
        for pal in ['black', 'blue', 'red', 'yellow', 'white', 'xmas']:
            if (style, pal) not in rows:
                continue
            v = rows[(style, pal)]
            args = ', '.join('%s: 0x%s' % (k, v[k]) for k in KEYS)
            out.append('        case (.%s, .%s): return .init(%s)' % (style, pal, args))
    return out


def read_swift():
    text = open(SWIFT, encoding='utf-8').read()
    rows = {}
    for m in re.finditer(r'case \(\.(\w+), \.(\w+)\): return \.init\(([^)]*)\)', text):
        vals = dict(re.findall(r'(\w+): 0x([0-9A-Fa-f]{6})', m.group(3)))
        rows[(m.group(1), m.group(2))] = {k: vals.get(k, '').upper() for k in KEYS}
    return text, rows


def main():
    mp = read_wxss(mp_root())
    text, app = read_swift()
    if '--write' in sys.argv:
        start, end = text.index(BEGIN), text.index(END)
        text = text[:start] + BEGIN + '\n' + '\n'.join(swift_rows(mp)) + '\n' + text[end:]
        open(SWIFT, 'w', encoding='utf-8').write(text)
        print('WROTE %d rows' % len(mp))
        return
    bad = []
    for key in sorted(mp):
        if app.get(key) != mp[key]:
            bad.append('%s/%s app=%s mp=%s' % (key[0], key[1], app.get(key), mp[key]))
    for key in sorted(set(app) - set(mp)):
        bad.append('%s/%s only in app' % key)
    if bad:
        print('FAIL: look palette drift\n  ' + '\n  '.join(bad))
        sys.exit(1)
    print('PASS: %d look palettes match the mini-program' % len(mp))


if __name__ == '__main__':
    main()
