#!/usr/bin/env python3
"""Sunlight readability check for the in-theme look palettes (r17-L32).

Reads the palette table (4 looks x 5 palettes, plus stardust xmas) in App/DesignSystem/CYThemeLook.swift and checks every text pair
against WCAG 2.x AA, the same rules as the mini program's scripts/gen-look-palettes.js:
  ink / mute / dim >= 4.5:1 on bg, card, pop and ctl;
  accent a / b     >= 4.5:1 on bg, card and pop (they are used as small text: speaker, title);
  the one exception is paper kraft (.paper, .blue) accent on bg >= 3.8:1, because the same accent
  marks the finish badge on player black and may not go darker than luminance .036 (also checked here).
Primary / accent buttons put bg on ink (or a), so those are covered by the same pairs.
This is a text scan; CYThemeLookPaletteTests checks the same rules at runtime.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'App/DesignSystem/CYThemeLook.swift'
ROW = re.compile(r'case \(\.(\w+), \.(\w+)\): return \.init\(([^)]*)\)')
FIELD = re.compile(r'(\w+): 0x([0-9A-Fa-f]{6})')
ROWS = 21
# The kraft accent also marks the finish badge on player black: any darker and the badge disappears.
KRAFT_ACCENT_FLOOR = 0.036


def luminance(hex_value):
    def channel(v):
        v /= 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    n = int(hex_value, 16)
    r, g, b = (n >> 16) & 255, (n >> 8) & 255, n & 255
    return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)


def contrast(a, b):
    x, y = luminance(a), luminance(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)


def rows(text):
    out = []
    for style, palette, body in ROW.findall(text):
        out.append((style, palette, dict(FIELD.findall(body))))
    return out


def problems(table):
    bad = []
    for style, palette, c in table:
        for t in ('ink', 'mute', 'dim'):
            for g in ('bg', 'card', 'pop', 'ctl'):
                r = contrast(c[t], c[g])
                if r < 4.5:
                    bad.append(f'{style}.{palette} {t}/{g} {r:.2f}')
        for t in ('a', 'b'):
            for g in ('bg', 'card', 'pop'):
                minimum = 3.8 if (style, palette, t, g) == ('paper', 'blue', 'a', 'bg') else 4.5
                r = contrast(c[t], c[g])
                if r < minimum:
                    bad.append(f'{style}.{palette} {t}/{g} {r:.2f} < {minimum}')
        if (style, palette) == ('paper', 'blue') and luminance(c['a']) < KRAFT_ACCENT_FLOOR:
            bad.append(f'{style}.{palette} a is too dark for the finish badge: {luminance(c["a"]):.4f} < {KRAFT_ACCENT_FLOOR}')
    return bad


def main():
    table = rows(SOURCE.read_text(encoding='utf-8'))
    if len(table) != ROWS:
        print(f'FAIL look contrast: expected {ROWS} palette rows in {SOURCE.relative_to(ROOT)}, found {len(table)}')
        return 1
    bad = problems(table)
    if bad:
        print('FAIL look contrast (WCAG AA):')
        for line in bad:
            print('  ' + line)
        return 1
    print(f'PASS look contrast: {len(table)} palettes, every text pair meets WCAG AA')
    return 0


if __name__ == '__main__':
    sys.exit(main())
