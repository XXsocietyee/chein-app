#!/usr/bin/env python3
"""i18n r1 gate for the English (US) launch.

Fails when:
  1. any English value in a string catalog contains CJK characters;
  2. any catalog key has no English value (unless marked shouldTranslate: false);
  3. an App/ Swift file gains hard-coded CJK string literals beyond its ratchet
     baseline (tools/l10n_cjk_literal_baseline.json). Merchant code, design
     fixtures, previews and comments are out of scope. A CJK literal that is
     itself a catalog key with a proper English value counts as localized.

Usage:
  python3 tools/check_l10n.py              # check
  python3 tools/check_l10n.py --update     # rewrite the baseline (only lowers or
                                           # drops entries unless --allow-raise)
  python3 tools/check_l10n.py --report     # per-file counts, highest first
  python3 tools/check_l10n.py --report-verbatim  # verbatim CJK hits, one per line
"""
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / 'tools/l10n_cjk_literal_baseline.json'
CATALOG_DIRS = ['Resources', 'LiveActivityWidget']
CJK = re.compile(r'[　-〿㐀-䶿一-鿿豈-﫿＀-￯]')
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
FORMAT = re.compile(r'%(?:\d+\$)?(?:@|lld|ld|d|lf|f|llu|lu|u)')
LATIN = re.compile(r'[A-Za-z]{2}')


def normalize_key(text):
    """Catalog key with its format specifiers collapsed, so `Text("个 \\(n)")` matches `个 %lld`."""
    return FORMAT.sub('\x00', text)


def normalize_literal(text):
    out, i = [], 0
    while i < len(text):
        if text.startswith('\\(', i):
            depth, i = 1, i + 2
            while i < len(text) and depth:
                depth += {'(': 1, ')': -1}.get(text[i], 0)
                i += 1
            out.append('\x00')
        else:
            out.append(text[i])
            i += 1
    return ''.join(out)


def catalogs():
    for d in CATALOG_DIRS:
        for p in sorted((ROOT / d).glob('*.xcstrings')):
            yield p


def unit_values(loc):
    if not isinstance(loc, dict):
        return []
    out = []
    su = loc.get('stringUnit')
    if su is not None:
        out.append(su.get('value', ''))
    for cases in (loc.get('variations') or {}).values():
        for case in cases.values():
            out += unit_values(case)
    for sub in (loc.get('substitutions') or {}).values():
        out += unit_values(sub)
    return out


def check_catalogs():
    errors, localized_keys = [], set()
    for path in catalogs():
        rel = path.relative_to(ROOT)
        data = json.loads(path.read_text(encoding='utf-8'))
        source = data.get('sourceLanguage', 'en')
        for key, entry in data.get('strings', {}).items():
            if entry.get('shouldTranslate') is False:
                localized_keys.add(key)
                continue
            en = (entry.get('localizations') or {}).get('en')
            values = unit_values(en)
            if not values and source == 'en' and not CJK.search(key):
                # Source-language key without an explicit en unit: the key is the English text.
                values = [key]
            if not values or not all(v.strip() for v in values):
                errors.append(f'{rel}: missing en value for {key!r}')
                continue
            bad = [v for v in values if CJK.search(v)]
            if bad:
                errors.append(f'{rel}: CJK in en value for {key!r}: {bad[0][:80]!r}')
            else:
                localized_keys.add(key)
                localized_keys.add(normalize_key(key))
    return errors, localized_keys


def out_of_scope(rel):
    parts = rel.split('/')
    name = parts[-1]
    return ('erchant' in rel or 'DesignFixtures' in parts or 'Fixture' in name
            or 'Preview' in name or name.endswith('Previews.swift'))


MAPPED = re.compile(r'"((?:[^"\\\n]|\\.)*)"\s*:\s*"([A-Za-z][A-Za-z0-9_.]*)"')


def mapped_literals(localized_keys):
    """CJK lookup tokens the app maps to a catalog key, e.g. `"生命值": "zeroHP.copy.017"` (i18n r2).

    Such a token is never shown as is: the view resolves it through the key, so the token
    counts as localized wherever it appears in App/.
    """
    tokens = set()
    for path in sorted((ROOT / 'App').rglob('*.swift')):
        for m in MAPPED.finditer(path.read_text(encoding='utf-8')):
            if CJK.search(m.group(1)) and m.group(2) in localized_keys:
                tokens.add(m.group(1))
    return tokens


CATALOG_KEY = re.compile(r'[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z0-9_]+)+(?: %\S+)*')


def english_half(text):
    """English text, not CJK and not a dotted catalog key such as `zeroHP.copy.017`."""
    return bool(LATIN.search(text)) and not CJK.search(text) and not CATALOG_KEY.fullmatch(text)


SPLIT_TAIL = re.compile(r'\s*,?\s*$')
SPLIT_NEXT = re.compile(r'\s*[:,]?\s*"((?:[^"\\\n]|\\.)*)"')


def split_pair(lines, index, rest):
    """A bilingual pair split over two lines (i18n r3), e.g. `text(\n "中文",\n "English"` or
    `zh\n ? "中文"\n : "English"`: the CJK literal ends its line and the next line opens with an
    English-only literal."""
    if not SPLIT_TAIL.fullmatch(rest) or index + 1 >= len(lines):
        return False
    nxt = SPLIT_NEXT.match(lines[index + 1])
    if not nxt or re.match(r'\s*:', lines[index + 1][nxt.end():]):
        return False  # the next line opens a dictionary entry ("KEY": ...), not the English half
    return english_half(nxt.group(1))


SPLIT_PREV = re.compile(r'"((?:[^"\\\n]|\\.)*)"\s*,\s*$')


def split_pair_after(lines, index, head):
    """The reverse split (i18n r3), e.g. `c("English",\n "中文")`: the CJK literal opens its line and the
    previous line ends with an English-only literal and a comma."""
    if head.strip() or index == 0:
        return False
    prev = SPLIT_PREV.search(lines[index - 1])
    return bool(prev and english_half(prev.group(1)))


def literal_counts(localized_keys):
    counts = {}
    localized_keys = set(localized_keys) | mapped_literals(localized_keys)
    for path in sorted((ROOT / 'App').rglob('*.swift')):
        rel = str(path.relative_to(ROOT))
        if out_of_scope(rel):
            continue
        n = 0
        in_preview = False
        lines = path.read_text(encoding='utf-8').split('\n')
        for index, line in enumerate(lines):
            stripped = line.strip()
            if stripped.startswith('#Preview'):
                in_preview = True
            if in_preview:
                continue
            if stripped.startswith(('//', '*', '/*')):
                continue
            for m in LITERAL.finditer(line):
                text = m.group(1)
                if not CJK.search(text):
                    continue
                comment = line.find('//')
                if comment != -1 and comment < m.start() and line[:comment].count('"') % 2 == 0:
                    continue
                if text in localized_keys or normalize_literal(text) in localized_keys:
                    continue
                # Inline bilingual pair such as W8Text.t("中文", "English") or c("English", "中文"),
                # or a translation-table entry "中文": "English" (i18n r2).
                after = re.match(r'\s*[,:]\s*"((?:[^"\\\n]|\\.)*)"', line[m.end():])
                before = re.search(r'"((?:[^"\\\n]|\\.)*)"\s*,\s*$', line[:m.start()])
                if any(x and LATIN.search(x.group(1)) and not CJK.search(x.group(1)) for x in (after, before)):
                    continue
                if split_pair(lines, index, line[m.end():]) or split_pair_after(lines, index, line[:m.start()]):
                    continue
                n += 1
        if n:
            counts[rel] = n
    return counts


VERBATIM_BASELINE = ROOT / 'tools/l10n_verbatim_cjk_baseline.json'
VERBATIM_ARG = re.compile(r'\bverbatim:\s*')
NIL_DEFAULT = re.compile(r'\?\?\s*"')


def string_end(text, i):
    """Offset just past the Swift string literal opening at text[i] == '"' (handles \\( … ) interpolation
    with nested literals), or None when it does not close on this line."""
    j = i + 1
    while j < len(text):
        c = text[j]
        if c == '\\':
            if text.startswith('\\(', j):
                depth, j = 1, j + 2
                while j < len(text) and depth:
                    if text[j] == '"':
                        end = string_end(text, j)
                        if end is None:
                            return None
                        j = end
                        continue
                    depth += {'(': 1, ')': -1}.get(text[j], 0)
                    j += 1
                continue
            j += 2
            continue
        if c == '"':
            return j + 1
        j += 1
    return None


def verbatim_literals(lines, index, start):
    """(line index, start, end) of every string literal in the expression that begins at lines[index][start]
    and runs to the `)` or `,` that closes the verbatim argument (it may span lines)."""
    out, depth, i = [], 0, index
    col = start
    while i < len(lines) and i < index + 12:
        text = lines[i]
        while col < len(text):
            c = text[col]
            if c == '"':
                if text.startswith('\"\"\"', col):
                    return out
                end = string_end(text, col)
                if end is None:
                    return out
                out.append((i, col, end))
                col = end
                continue
            if c == '/' and text.startswith('//', col):
                break
            if c in '([{':
                depth += 1
            elif c in ')]}':
                depth -= 1
                if depth < 0:
                    return out
            elif c == ',' and depth == 0:
                return out
            col += 1
        i, col = i + 1, 0
    return out


def top_level_strings(text):
    """(start, end) of each string literal on a line, interpolations included in their outer literal."""
    spans, i = [], 0
    while i < len(text):
        if text.startswith('//', i):
            break
        if text[i] == '"':
            end = string_end(text, i)
            if end is None:
                break
            spans.append((i, end))
            i = end
            continue
        i += 1
    return spans


LOCALIZING_CALL = re.compile(r'(?:\bappLocalized|String\(localized:|LocalizedStringResource|LocalizedStringKey)\(?\s*$')
PREVIEW_TYPE = re.compile(r'^\s*(?:private |fileprivate )?struct \w*Preview\w*\b')
ZH_GUARD = re.compile(r'\bif\s+!?\s*[\w.]*(?:isChinese|isZh|isZhHans)\s*\{')


def pair_site(lines, index, start, end):
    """A bilingual pair call site such as pick("中文", "English"), c("English", "中文") or
    isChinese ? "中文" : "English", on one line or split over two (same rule as literal_counts)."""
    line = lines[index]
    guard = ZH_GUARD.search(line[:start])
    if guard and '!' not in guard.group(0):
        return True  # `if copy.isChinese { Text(verbatim: "起") }`: the Chinese-only half of a pair
    if LOCALIZING_CALL.search(line[:start]):
        return True  # appLocalized("刷新", locale:) inside the verbatim argument: a catalog lookup
    # `pick("中文", "English")`, `isChinese ? "中文" : "English"`, `phrase(en: "English", zh: "中文")`.
    after = re.match(r'\s*[,:]\s*(?:[a-z]\w*:\s*)?"((?:[^"\\\n]|\\.)*)"', line[end:])
    before = re.search(r'"((?:[^"\\\n]|\\.)*)"\s*[,:]\s*(?:[a-z]\w*:\s*)?$', line[:start])
    if any(x and LATIN.search(x.group(1)) and not CJK.search(x.group(1)) for x in (after, before)):
        return True
    return split_pair(lines, index, line[end:]) or split_pair_after(lines, index, line[:start])


def verbatim_hits():
    """{rel: [(line number, literal)]} for CJK literals shown verbatim (rule 4)."""
    hits = {}
    for path in sorted((ROOT / 'App').rglob('*.swift')):
        rel = str(path.relative_to(ROOT))
        if out_of_scope(rel):
            continue
        lines = path.read_text(encoding='utf-8').split('\n')
        found = set()
        conditions = []  # (inside a DEBUG-only branch, `#if !DEBUG`) per open #if
        for index, line in enumerate(lines):
            stripped = line.strip()
            if stripped.startswith('#Preview') or PREVIEW_TYPE.match(line):
                break  # previews run to the end of the file (same rule as literal_counts)
            if stripped.startswith('#if'):
                conditions.append((bool(re.match(r'#if\s+DEBUG\b', stripped)),
                                   bool(re.match(r'#if\s+!\s*DEBUG\b', stripped))))
                continue
            if stripped.startswith('#else') and conditions:
                # `#else` of `#if !DEBUG` is DEBUG-only; any other `#else`/`#elseif` branch is not.
                conditions[-1] = (stripped == '#else' and conditions[-1][1], False)
                continue
            if stripped.startswith('#endif') and conditions:
                conditions.pop()
                continue
            if any(debug for debug, _ in conditions):
                continue  # compiled out of Release
            if stripped.startswith(('//', '*', '/*')) or 'l10n: verbatim-ok' in line:
                continue
            comment = line.find('//')
            starts = [(m.end(), False) for m in VERBATIM_ARG.finditer(line)]
            starts += [(m.end() - 1, True) for m in NIL_DEFAULT.finditer(line)]
            outer = top_level_strings(line)
            for col, single in starts:
                if comment != -1 and comment < col and line[:comment].count('"') % 2 == 0:
                    continue
                if single:
                    host = [(a, b) for a, b in outer if a < col < b - 1]
                    if host:
                        # `"\(name ?? "玩家") 持有"`: judge the outer literal, which may be a pair half.
                        spans = [(index, host[0][0], host[0][1])]
                    else:
                        end = string_end(line, col)
                        spans = [(index, col, end)] if end else []
                else:
                    spans = verbatim_literals(lines, index, col)
                for i, s, e in spans:
                    literal = lines[i][s:e]
                    if CJK.search(literal) and not pair_site(lines, i, s, e):
                        found.add((i + 1, s, literal))
        if found:
            hits[rel] = [(n, lit) for n, _, lit in sorted(found)]
    return hits


def check_verbatim(argv, errors):
    hits = verbatim_hits()
    counts = {rel: len(v) for rel, v in hits.items()}
    if '--report-verbatim' in argv:
        for rel, rows in sorted(hits.items()):
            for n, lit in rows:
                print(f'{rel}:{n}: {lit}')
        print('TOTAL', sum(counts.values()), 'in', len(counts), 'files')
        return None
    baseline = json.loads(VERBATIM_BASELINE.read_text()) if VERBATIM_BASELINE.exists() else {}
    player = baseline.get('player', {})
    debug = baseline.get('debug_only', {})
    if '--update' in argv:
        allow = '--allow-raise' in argv
        player = {k: (n if allow else min(n, player.get(k, 0))) for k, n in counts.items() if k not in debug}
        debug = {k: {**v, 'count': (counts.get(k, 0) if allow else min(counts.get(k, 0), v['count']))}
                 for k, v in debug.items()}
        new = {'player': {k: v for k, v in sorted(player.items()) if v},
               'debug_only': {k: v for k, v in sorted(debug.items()) if v['count']}}
        VERBATIM_BASELINE.write_text(json.dumps(new, indent=1, ensure_ascii=False) + '\n')
        print(f"verbatim baseline: {sum(new['player'].values())} player, "
              f"{sum(v['count'] for v in new['debug_only'].values())} debug-only")
        return None
    for rel, n in sorted(counts.items()):
        allowed = debug[rel]['count'] if rel in debug else player.get(rel, 0)
        if n > allowed:
            rows = '; '.join(f'line {ln}' for ln, _ in hits[rel][:5])
            errors.append(f'{rel}: {n} verbatim CJK literal(s) (baseline {allowed}; {rows}); '
                          'Text(verbatim:)/?? defaults are never localized — use a catalog key')
    in_player = sum(n for rel, n in counts.items() if rel not in debug)
    in_debug = sum(n for rel, n in counts.items() if rel in debug)
    return f'verbatim CJK {in_player} player + {in_debug} debug-only (release-hidden)'


def main(argv):
    errors, localized_keys = check_catalogs()
    if '--report-verbatim' in argv:
        check_verbatim(argv, errors)
        return 0
    verbatim = check_verbatim(argv, errors)
    counts = literal_counts(localized_keys)
    if '--report' in argv:
        for rel, n in sorted(counts.items(), key=lambda kv: -kv[1]):
            print(n, rel)
        print('TOTAL', sum(counts.values()), 'in', len(counts), 'files')
        return 0
    baseline = json.loads(BASELINE.read_text()) if BASELINE.exists() else {}
    if '--update' in argv:
        allow = '--allow-raise' in argv
        new = {k: (v if allow else min(v, baseline.get(k, v if not baseline else 0)))
               for k, v in counts.items()}
        new = {k: v for k, v in sorted(new.items()) if v}
        BASELINE.write_text(json.dumps(new, indent=1, ensure_ascii=False) + '\n')
        print(f'baseline: {sum(new.values())} literals in {len(new)} files')
        return 0
    for rel, n in sorted(counts.items()):
        allowed = baseline.get(rel, 0)
        if n > allowed:
            errors.append(f'{rel}: {n} hard-coded CJK literals (baseline {allowed}); '
                          'move UI text into Localizable.xcstrings with zh-Hans + en')
    lowered = sum(1 for rel, n in baseline.items() if counts.get(rel, 0) < n)
    if errors:
        for e in errors:
            print('FAIL', e)
        print(f'FAIL l10n: {len(errors)} problem(s)')
        return 1
    print(f'PASS l10n: 0 CJK en values, 0 missing en; {sum(counts.values())} baselined CJK literals '
          f'in {len(counts)} App files (baseline {sum(baseline.values())}'
          + (f'; {lowered} file(s) below baseline, run --update to ratchet down' if lowered else '') + ')'
          + f'; {verbatim}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
