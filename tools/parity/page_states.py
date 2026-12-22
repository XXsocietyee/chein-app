#!/usr/bin/env python3
"""Declared page x state matrix from the CheinPageSpec registrations in CheinUI/Sources/L*/Catalog.swift.

    python3 tools/parity/page_states.py [--lanes L07Discord ...] [--pages id ...] [--shard I/N] [--json]

Prints one shot spec per line in the host-parity-shots naming: `<page>` for the `normal` state and
`<page>@<state>` for every other declared state. Sharding is by page (a page's states stay together so
check_blank.py can compare each state with the same page's `normal` shot). `--json` prints {page: [states]}.
"""
import argparse, json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
ID = re.compile(r'\bid:\s*"([^"]+)"')
STATES = re.compile(r'\bstates:\s*(\[[^\]]*\]|[A-Za-z_][\w.]*)')


def _strip_comments(text):
    return re.sub(r'//[^\n]*', '', text)


def _calls(text):
    """Bodies of every `CheinPageSpec(...)` call, parentheses balanced, string literals respected."""
    for m in re.finditer(r'CheinPageSpec\(', text):
        i, depth, in_str = m.end(), 1, False
        while i < len(text) and depth:
            c = text[i]
            if in_str:
                if c == '\\':
                    i += 1
                elif c == '"':
                    in_str = False
            elif c == '"':
                in_str = True
            elif c == '(':
                depth += 1
            elif c == ')':
                depth -= 1
            i += 1
        yield text[m.end():i - 1]


def _resolve(ref, lane_dir):
    """`DirectorScreen.states` -> the string array of `static let states = [...]` in the file declaring DirectorScreen."""
    owner, _, name = ref.rpartition('.')
    decl = re.compile(r'\b(?:struct|enum|class|extension)\s+' + re.escape(owner) + r'\b') if owner else None
    let = re.compile(r'static\s+let\s+' + re.escape(name) + r'\s*(?::\s*\[String\])?\s*=\s*\[([^\]]*)\]', re.S)
    for f in sorted(lane_dir.rglob('*.swift')):
        t = _strip_comments(f.read_text(encoding='utf-8'))
        if decl and not decl.search(t):
            continue
        m = let.search(t)
        if m:
            return re.findall(r'"([^"]+)"', m.group(1))
    raise SystemExit(f'page_states: cannot resolve states reference {ref} in {lane_dir.name}')


def catalog(lanes=None):
    pages = {}
    for cat in sorted((ROOT / 'CheinUI/Sources').glob('L*/Catalog.swift')):
        if lanes and cat.parent.name not in lanes:
            continue
        for body in _calls(_strip_comments(cat.read_text(encoding='utf-8'))):
            mid, mst = ID.search(body), STATES.search(body)
            if not mid or not mst:
                continue
            raw = mst.group(1)
            sts = re.findall(r'"([^"]+)"', raw) if raw.startswith('[') else _resolve(raw, cat.parent)
            pid = mid.group(1)
            pages.setdefault(pid, [])
            pages[pid] += [s for s in (sts or ['normal']) if s not in pages[pid]]
    return pages


def baseline(states):
    """The state every other state of the page is compared with: `normal`, else the first declared one."""
    return 'normal' if 'normal' in states else states[0]


def spec(pid, state):
    return pid if state == 'normal' else f'{pid}@{state}'


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--lanes', nargs='*')
    ap.add_argument('--pages', nargs='*')
    ap.add_argument('--shard', default='0/1')
    ap.add_argument('--json', action='store_true')
    a = ap.parse_args()
    pages = catalog(a.lanes)
    if a.pages:
        pages = {p: s for p, s in pages.items() if p in set(a.pages)}
    i, n = (int(x) for x in a.shard.split('/'))
    # Greedy balance by shot count so shards finish together.
    loads, out = [0] * n, [dict() for _ in range(n)]
    for pid in sorted(pages, key=lambda p: (-len(pages[p]), p)):
        k = loads.index(min(loads))
        out[k][pid] = pages[pid]
        loads[k] += len(pages[pid])
    mine = out[i]
    if a.json:
        json.dump(mine, sys.stdout, ensure_ascii=False, indent=1)
        print()
        return
    for pid in sorted(mine):
        # the baseline state first: it is the one the other states are compared with.
        for st in sorted(mine[pid], key=lambda s: s != baseline(mine[pid])):
            print(spec(pid, st))


if __name__ == '__main__':
    main()
