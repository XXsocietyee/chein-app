#!/usr/bin/env python3
"""Inventory every `--design-fixture <name>` the DEBUG app answers, for the screenshot harness (plan step A8).

Writes:
- docs/fixtures/fixture-index.md: name, fixture source, mounted screen, page route, mini-program counterpart.
- Tests/AppUITests/FixtureScreenshotCatalog.swift: the same names as a Swift array, read by
  `FixtureScreenshotTests` (one screenshot per fixture per language).

Static parse only (no Xcode). It walks `DesignFixtureRegistry.make(_:)` and every sub-registry it reaches
(`X.make(name)` calls, recursively), collects the string `case` labels of each `switch <name>`, honours the
`hasPrefix("…")` guard the registry puts in front of a sub-registry, and expands `E2FixtureKind` raw values
(`e2-<raw>`). The screen column is the first view type the case returns; the mini-program page comes from
docs/mp-contract-coverage/player-pages-20261205.csv (matched on the app screen file the view type lives in, one
level through fixture hosts), and the route is that page's `MiniProgramPage` case (Core/MiniProgramPages.swift).

`--check` fails when either generated file is stale. Run `python3 tools/build_fixture_index.py` after adding a
fixture.
"""
import csv, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
DOC = ROOT / 'docs/fixtures/fixture-index.md'
SWIFT = ROOT / 'Tests/AppUITests/FixtureScreenshotCatalog.swift'
CSV = ROOT / 'docs/mp-contract-coverage/player-pages-20261205.csv'
ROUTES = ROOT / 'Core/MiniProgramPages.swift'

LABEL = re.compile(r'^[a-z0-9][a-z0-9_.-]*$')
TYPE_DECL = re.compile(r'\b(?:enum|struct|final class|class|extension)\s+([A-Z][A-Za-z0-9_]*)\b[^{\n]*\{')
MAKE_SIG = re.compile(r'static func (make|makeHost|host|mount|view)\(_ (\w+): String\)[^{]*\{')
SWITCH = re.compile(r'switch\s+(\w+)\s*\{')
CASE = re.compile(r'\bcase\s+((?:"[^"\n]+"\s*,\s*)*"[^"\n]+")\s*:')
EQ = re.compile(r'\b(?:name|n|id)\s*==\s*"([^"\n]+)"')
CALL = re.compile(r'\b([A-Z][A-Za-z0-9_]*)\.(make|makeHost)\(')
PREFIX_GUARD = re.compile(r'hasPrefix\("([^"]+)"\)[^\n]*?\b([A-Z][A-Za-z0-9_]*)\.make\(')
# Fixtures the static walk cannot place (session wrappers, multi-screen hosts). Set by fixture name and the
# Accept UI tests' screen titles; an override replaces the guessed page.
OVERRIDES = {
    'd2-home': ['pages/index/index'], 'd2-home-empty': ['pages/index/index'],
    'd2-home-failed': ['pages/index/index'], 'd2-home-offline': ['pages/index/index'],
    'd2-me': ['pages/member/index/index'], 'e4-member': ['pages/member/index/index'],
    'd2-search': ['pages/searchmap/index'], 'cur6-search-map': ['pages/searchmap/index'],
    'd2-search-results': ['pages/search2/result/index'], 'd2-search-empty': ['pages/search2/result/index'],
    't5-team-detail': ['pages/team/detail/index'],
    'e1-topic-detail': ['pages/topic/index/index'],
    'e3-club-story': ['pages/club/topic-story/index'],
    't11-template-intro': ['pages/publish/template-intro/index'],
    't11-template-intro-empty': ['pages/publish/template-intro/index'],
    'e4-wallet-analysis': ['subpackageA/pages/assetcenter/analysis/index'],
    'wallet': ['subpackageA/pages/assetcenter/earnings/index'],
    'e5-invoice-apply': ['subpackageMember/invoice-apply/index'],
    'e5-invoice-detail': ['subpackageMember/invoice-detail/index'],
    'e5-invoice-detail-rejected': ['subpackageMember/invoice-detail/index'],
    'e5-invoice-titles': ['subpackageMember/invoice-titles/index'],
    'e5-invoice-title-edit': ['subpackageMember/invoice-title-edit/index'],
    'e5-invoice-history': ['subpackageMember/invoice/index'], 'e5-invoice-empty': ['subpackageMember/invoice/index'],
    'orders-list': ['subpackageMember/order/order'], 'orders-empty': ['subpackageMember/order/order'],
    'order-detail': ['subpackageMember/orderinfo/orderinfo'], 'core-order-info': ['subpackageMember/orderinfo/orderinfo'],
    'core-points-history': ['subpackageMember/points-history/index'],
    't5-pass-market-points': ['subpackageMember/points-history/index'],
    'd4-badges': ['subpackageP3/pages/badge-wall/index/index'], 'e2-badges': ['subpackageP3/pages/badge-wall/index/index'],
    'album-badges': ['subpackageP3/pages/badge-wall/index/index'],
    'd4-stamps': ['subpackageP3/pages/stamp-album/index/index'],
    'e2-stamp-album': ['subpackageP3/pages/stamp-album/index/index'],
    'album-stamps': ['subpackageP3/pages/stamp-album/index/index'],
    'album-cards': ['subpackageP3/pages/object-cards/index/index'],
    'e2-stamp-camera': ['subpackageP3/pages/stamp-camera/index/index'],
    'd4-leaderboard': ['subpackageP3/pages/growthcenter/leaderboard/index'],
    'r3-roam-my-teams': ['subpackageRoam/my-teams/index'], 'r3-roam-my-teams-empty': ['subpackageRoam/my-teams/index'],
    'r3-roam-poi': ['subpackageRoam/poi-detail/index'], 'r3-roam-poi-error': ['subpackageRoam/poi-detail/index'],
    'r3-roam-routes': ['subpackageRoam/official-routes/index'],
    'r3-roam-routes-empty': ['subpackageRoam/official-routes/index'],
    'e5b-stamp': ['subpackageRoam/citystamp/index'],
    'e2-passport-anniversary': ['subpackageTools/anniversary/index'],
    'e2-passport-recap': ['subpackageTools/monthly-recap/index'],
    'e5-free-explore': ['subpackageMember/free-explore/index'], 't5-free-explore': ['subpackageMember/free-explore/index'],
    'd2-play': ['pages/play/index'], 'd6-play': ['pages/play/index'], 'd6-play-loading': ['pages/play/index'],
    'rep3-task-play': ['pages/play/index'], 'rep3-task-play-offline': ['pages/play/index'],
    'd2-search-failed': ['pages/searchmap/index'], 'd2-search-offline': ['pages/searchmap/index'],
    'd4-settings': ['pages/shezhi/shezhi'],
    'd4-detail': ['pages/club/detail/index'], 'd4-owner-detail': ['pages/club/detail/index'],
    'e3-club-detail': ['pages/club/detail/index'],
    'd4-growth': ['subpackageP3/pages/growthcenter/index/index'],
    'd4-growth-failure': ['subpackageP3/pages/growthcenter/index/index'],
    'd4-badges-empty': ['subpackageP3/pages/badge-wall/index/index'],
    'd4-stamps-empty': ['subpackageP3/pages/stamp-album/index/index'],
    'e1-registration': ['pages/activity/baoming/baoming'], 'e1-registration-soldout': ['pages/activity/baoming/baoming'],
    'e1-official': ['pages/activity/list/index'],
    'e1-routes': ['subpackageRoam/official-routes/index'], 'e1-route-detail': ['subpackageRoam/official-route/index'],
    'e1-ticket-holder': ['subpackageMember/signup/index'],
    'e4-wallet-income': ['subpackageA/pages/assetcenter/income-detail/income-detail'],
    'e4-wallet-income-empty': ['subpackageA/pages/assetcenter/income-detail/income-detail'],
    'template-topics': ['pages/template/index'],
}
MULTI_SCREEN = re.compile(r'switch\s+(?:self\.)?(?:screen|kind|page|designPage|route|destination)\s*\{')
SKIP_TYPES = {
    'AnyView', 'NavigationStack', 'Text', 'EmptyView', 'VStack', 'HStack', 'ZStack', 'ScrollView', 'Group',
    'MainActor', 'String', 'Locale', 'ProcessInfo', 'Color', 'Image', 'ContentUnavailableView', 'Optional',
    'CYColor', 'CYSpace', 'CYRadius', 'NavigationView', 'GeometryReader', 'Bool', 'Int', 'Double', 'URL', 'Date',
}


def block(text, open_brace):
    """Return text[open_brace+1 : matching close]."""
    depth = 0
    i = open_brace
    in_str = False
    while i < len(text):
        c = text[i]
        if in_str:
            if c == '\\':
                i += 2
                continue
            if c == '"':
                in_str = False
        elif c == '"':
            in_str = True
        elif c == '/' and text.startswith('//', i):
            j = text.find('\n', i)
            i = len(text) if j < 0 else j
            continue
        elif c == '{':
            depth += 1
        elif c == '}':
            depth -= 1
            if depth == 0:
                return text[open_brace + 1:i]
        i += 1
    return text[open_brace + 1:]


def load_sources():
    files = {}
    for f in sorted((ROOT / 'App').rglob('*.swift')):
        files[f] = f.read_text(encoding='utf-8')
    return files


def index_types(files):
    """type name -> list of (file, body). Extensions are merged into the type."""
    types, defined_in = {}, {}
    for f, text in files.items():
        for m in TYPE_DECL.finditer(text):
            name = m.group(1)
            types.setdefault(name, []).append((f, block(text, m.end() - 1)))
            if not m.group(0).startswith('extension'):
                defined_in.setdefault(name, f)
    return types, defined_in


def make_bodies(type_bodies):
    for f, body in type_bodies:
        for m in MAKE_SIG.finditer(body):
            yield f, m.group(2), block(body, m.end() - 1)


def first_view_type(expr):
    for t in re.findall(r'\b([A-Z][A-Za-z0-9_]*)\s*[({.]', expr):
        if t in SKIP_TYPES or t.endswith('Seed') or t.endswith('Replies') or t.endswith('Data'):
            continue
        return t
    return ''


def cases_in(body, param):
    """Yield (label, expression) for each string case of `switch <param>` in body."""
    for sm in SWITCH.finditer(body):
        if sm.group(1) not in (param, 'name', 'id', 'n', 'base'):
            continue
        sbody = block(body, sm.end() - 1)
        hits = list(CASE.finditer(sbody))
        for k, cm in enumerate(hits):
            end = hits[k + 1].start() if k + 1 < len(hits) else len(sbody)
            expr = sbody[cm.end():end]
            d = expr.find('default:')
            if d >= 0:
                expr = expr[:d]
            for label in re.findall(r'"([^"\n]+)"', cm.group(1)):
                if LABEL.match(label):
                    yield label, expr
    for em in EQ.finditer(body):
        if LABEL.match(em.group(1)):
            line_end = body.find('\n', em.end())
            yield em.group(1), body[em.end():line_end if line_end > 0 else len(body)]


def e2_kinds(files):
    text = files[ROOT / 'App/DesignFixtures/E2Fixtures.swift']
    m = re.search(r'enum E2FixtureKind: String \{', text)
    body = block(text, m.end() - 1)
    out = []
    for line in body.splitlines():
        line = line.strip()
        if not line.startswith('case '):
            continue
        for part in line[5:].split(','):
            part = part.strip()
            if '=' in part:
                out.append(part.split('=', 1)[1].strip().strip('"'))
            elif part:
                out.append(re.sub(r'([a-z0-9])([A-Z])', r'\1-\2', part).lower())
    return out


def collect(files):
    types, defined_in = index_types(files)
    fixtures = {}  # name -> dict(source, screen)
    seen = set()
    queue = [('DesignFixtureRegistry', None, False)]
    guards = {}
    reg_text = files[ROOT / 'App/DesignFixtures/DesignFixtureRegistry.swift']
    for m in PREFIX_GUARD.finditer(reg_text):
        guards.setdefault(m.group(2), m.group(1))
    while queue:
        tname, parent, whole = queue.pop(0)
        if tname in seen or tname not in types:
            continue
        seen.add(tname)
        prefix = guards.get(tname) or guards.get(parent, '')
        if prefix:
            guards.setdefault(tname, prefix)
        bodies = [(f, 'name', body) for f, body in types[tname]] if whole else list(make_bodies(types[tname]))
        for f, param, body in bodies:
            zh_suffix = 'hasSuffix("-zh")' in body
            for label, expr in cases_in(body, param):
                if prefix and not label.startswith(prefix):
                    continue
                if label in fixtures:
                    continue
                alias = re.search(r'\b([A-Z]\w*)\.make\("([^"]+)"\)', expr)
                fixtures[label] = {
                    'source': f.relative_to(ROOT).as_posix(),
                    'owner': tname,
                    'screen': first_view_type(expr),
                    'alias': alias.group(2) if alias else '',
                    'zh_suffix': zh_suffix,
                    'expr': expr,
                }
            for cm in CALL.finditer(body):
                if cm.group(1) != tname:
                    queue.append((cm.group(1), tname, False))
            # Pass-through: the fixture name handed to another type (`X(name: name)`, `X.spec(name)`).
            for pm in re.finditer(r'\b([A-Z][A-Za-z0-9_]*)(?:\.\w+)?\((?:name: )?' + re.escape(param) + r'\)', body):
                if pm.group(1) != tname:
                    queue.append((pm.group(1), tname, True))
    for raw in e2_kinds(files):
        fixtures.setdefault('e2-' + raw, {'source': 'App/DesignFixtures/E2Fixtures.swift', 'owner': 'E2FixtureKind',
                                          'screen': 'E2Fixture', 'alias': '', 'zh_suffix': False, 'expr': ''})
    fixtures.setdefault('native-gallery', {'source': 'App/NativeGallery/NativeGalleryFixture.swift',
                                           'owner': 'DesignFixtureRegistry', 'screen': 'NativeGalleryFixture',
                                           'alias': '', 'zh_suffix': False, 'expr': ''})
    for v in fixtures.values():
        if v['alias'] and v['alias'] in fixtures and not v['screen']:
            v['screen'] = fixtures[v['alias']]['screen']
    return fixtures, types, defined_in


def mp_pages(defined_in):
    """app type -> mini-program pages. A CSV row names screen files and, in brackets, the view types."""
    by_type, weak = {}, {}
    with open(CSV, encoding='utf-8', newline='') as fh:
        for row in csv.DictReader(fh):
            cell = row['app_screen_file']
            files = set(re.findall(r'App/[A-Za-z0-9_/]+\.swift', cell))
            files |= {'App/' + f for f in re.findall(r'(?<![/A-Za-z0-9_])([A-Z][A-Za-z0-9_]+\.swift)', cell)}
            named = set(re.findall(r'\b([A-Z][A-Za-z0-9]+(?:View|Host|Screen|Bridge|Sheet|Section|Editor))\b', cell))
            for t, f in defined_in.items():
                rel = f.relative_to(ROOT).as_posix()
                if rel in files and re.search(r'(View|Screen|Host)$', t):
                    (weak if named else by_type).setdefault(t, set()).add(row['mp_page'])
            for t in named:
                by_type.setdefault(t, set()).add(row['mp_page'])
    routes = {}
    for m in re.finditer(r'case (\w+) = "([^"]+)"', ROUTES.read_text(encoding='utf-8')):
        routes[m.group(2)] = m.group(1)
    for t, pages in weak.items():
        if t not in by_type:
            by_type[t] = pages
    return by_type, routes


def is_fixture_type(t, defined_in):
    f = defined_in.get(t)
    return f is not None and ('DesignFixtures' in f.as_posix() or 'Fixture' in t or 'Fixture' in f.name)


def resolve_pages(expr, types, defined_in, by_type, depth=3):
    """Breadth-first from the types a fixture case mounts, through fixture hosts, to the first app screen
    the coverage CSV names."""
    frontier = [t for t in re.findall(r'\b([A-Z][A-Za-z0-9_]*)\s*[({]', expr) if t not in SKIP_TYPES]
    seen = set()
    for _ in range(depth):
        nxt = []
        for t in frontier:
            if t in seen:
                continue
            seen.add(t)
            if t in by_type:
                return sorted(by_type[t]), t
            if is_fixture_type(t, defined_in):
                # A host that switches on a screen argument mounts a different page per fixture: no guess.
                if any(MULTI_SCREEN.search(body) for _, body in types.get(t, [])):
                    return [], t + ' · multi-screen host'
                for _, body in types.get(t, []):
                    nxt += [u for u in re.findall(r'\b([A-Z][A-Za-z0-9_]*)\s*[({]', body) if u not in SKIP_TYPES]
        frontier = nxt
    return [], ''


def audience(name, source, pages):
    if pages:
        return 'player'
    if re.search(r'merchant|wp03|-ops|console|kit-merchant', name) or 'Merchant' in source:
        return 'merchant'
    return 'player'


def render(fixtures, types, defined_in):
    by_type, routes = mp_pages(defined_in)
    rows = []
    for name in sorted(fixtures):
        v = fixtures[name]
        expr = v['expr']
        if v['alias'] and v['alias'] in fixtures:
            expr += fixtures[v['alias']]['expr']
        pages, via = resolve_pages(expr, types, defined_in, by_type)
        if name in OVERRIDES:
            pages, via = sorted(OVERRIDES[name]), ''
        pages = sorted(set(pages))
        rows.append((name, v, pages, via, audience(name, v['source'], pages)))
    with open(CSV, encoding='utf-8', newline='') as fh:
        player_rows = [r for r in csv.DictReader(fh) if r['audience'] == 'player' and r['status'] != 'RETIRED']
    live = {r['mp_page'] for r in player_rows}
    covered = {p for _, _, pages, _, _ in rows for p in pages} & live
    missing = [r for r in player_rows if r['mp_page'] not in covered]

    md = ['# Design fixture index', '',
          'GENERATED by `tools/build_fixture_index.py`. Do not edit; run the script after adding a fixture.', '',
          'Launch any row with `--design-fixture <name>` on a DEBUG build (design system v3, section 10). The',
          'screenshot harness `Tests/AppUITests/FixtureScreenshotTests.swift` walks every row in zh-Hans, en and',
          'en + `-NSDoubleLocalizedStrings YES`; `tools/export_fixture_screenshots.sh` runs it and exports',
          '`artifacts/shots/<lang>/<fixture>__<lang>.png`.', '',
          'Columns: **screen** is the first view type the fixture mounts (the app screen it resolves to in',
          'brackets when that is a fixture host); **route** is the `MiniProgramPage` case; **mp page** is the',
          'mini-program counterpart from `docs/mp-contract-coverage/player-pages-20261205.csv`, matched on the app',
          'screen file, so a dash means the fixture shows a component, kit or state with no single page.', '',
          f'{len(rows)} fixtures · {sum(1 for r in rows if r[4] == "player")} player · '
          f'{sum(1 for r in rows if r[4] == "merchant")} merchant · '
          f'{len(covered)} of {len(player_rows)} live player mini-program pages have a fixture.', '',
          '| fixture | audience | screen | route | mp page | source |', '|---|---|---|---|---|---|']
    for name, v, pages, via, aud in rows:
        screen = v['screen'] or '—'
        if via.endswith('multi-screen host'):
            screen += ' (multi-screen host)'
        elif via and via != v['screen']:
            screen += f' ({via})'
        if v['alias']:
            screen += f' = `{v["alias"]}`'
        route = '<br>'.join(f'`.{routes[p]}`' for p in pages if p in routes) or '—'
        mp = '<br>'.join(f'`{p}`' for p in pages) or '—'
        md.append(f'| `{name}` | {aud} | {screen} | {route} | {mp} | {pathlib.Path(v["source"]).name} |')
    md += ['', '## Player pages without a fixture', '',
           'Live (not RETIRED) player rows of the coverage CSV whose app screen file no fixture mounts.', '',
           '| mp page | status | app screen file |', '|---|---|---|']
    for r in sorted(missing, key=lambda r: r['mp_page']):
        md.append(f'| `{r["mp_page"]}` | {r["status"]} | {r["app_screen_file"].replace("|", "/")} |')
    md.append('')

    names = [r[0] for r in rows]
    sw = ['// GENERATED by tools/build_fixture_index.py. Do not edit; run the script.',
          '// Every `--design-fixture` name in docs/fixtures/fixture-index.md, with its audience.', '',
          'enum FixtureScreenshotCatalog {',
          '    struct Entry {',
          '        let name: String',
          '        let player: Bool',
          '        /// The fixture forces English unless its name ends in `-zh`; the zh-Hans run launches `<name>-zh`.',
          '        var zhSuffix = false',
          '    }', '',
          f'    /// {len(names)} fixtures, sorted by name.',
          '    static let all: [Entry] = [']
    for name, v, _, _, aud in rows:
        zh = ', zhSuffix: true' if v['zh_suffix'] else ''
        sw.append(f'        Entry(name: "{name}", player: {"true" if aud == "player" else "false"}{zh}),')
    sw += ['    ]', '}', '']
    return '\n'.join(md), '\n'.join(sw), missing


def main():
    files = load_sources()
    fixtures, types, defined_in = collect(files)
    md, sw, missing = render(fixtures, types, defined_in)
    if '--check' in sys.argv:
        stale = [p for p, body in ((DOC, md), (SWIFT, sw)) if not p.exists() or p.read_text(encoding='utf-8') != body]
        if stale:
            raise SystemExit('stale: ' + ', '.join(str(p.relative_to(ROOT)) for p in stale)
                             + '; run python3 tools/build_fixture_index.py')
        print(f'fixture index OK: {len(fixtures)} fixtures')
        return
    DOC.parent.mkdir(parents=True, exist_ok=True)
    DOC.write_text(md, encoding='utf-8')
    SWIFT.write_text(sw, encoding='utf-8')
    print(f'Wrote {DOC.relative_to(ROOT)} and {SWIFT.relative_to(ROOT)}: {len(fixtures)} fixtures; '
          f'{len(missing)} live player pages without a fixture')


if __name__ == '__main__':
    main()
