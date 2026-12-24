"""UI-3 discover standard (12-24): DEBUG-only `<page>@live` host states draw the live L02Discover pages with scripted
answers. Source guards (no Swift compiler on Linux)."""
import pathlib
import re
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SAMPLE = 'CheinUI/Sources/L02Discover/U3DiscoverLiveSample.swift'
CATALOG = 'CheinUI/Sources/L02Discover/Catalog.swift'
DATA = 'CheinUI/Sources/L02Discover/L02DiscoverData.swift'
SOCIAL = 'CheinUI/Sources/L02Discover/L02DiscoverSocialData.swift'
ASSETS = ROOT / 'CheinUI/Sources/CheinAssets/assets'

NEW_STATES = {
    'topic-list': ['live', 'live-empty'],
    'activity-list': ['live'],
    'search': ['live'],
    'search-results': ['live'],
    # live-more (batch 28): more saved posts and themes than one page.
    'my-likes': ['live', 'live-empty', 'live-more'],
    'notifications': ['live', 'live-empty'],
    'notify-settings': ['live'],
}
# Owned elsewhere or with no live way in: no scripted live state here.
SKIPPED = ['search-map', 'square', 'city-picker', 'scan-entry', 'merchant-intro', 'home-feed']

sys.path.insert(0, str(ROOT / 'tools/parity'))
import page_states  # noqa: E402


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(text):
    """Swift source without line comments, for structure checks."""
    return re.sub(r'//[^\n]*', '', text)


def debug_spans(text):
    """(start, end) of every top-level `#if DEBUG` … `#else`/`#endif` block (the DEBUG half only)."""
    spans = []
    for m in re.finditer(r'^\s*#if DEBUG\s*$', text, re.M):
        depth, i = 1, m.end()
        for d in re.finditer(r'^\s*#(if|else|elseif|endif)\b', text[m.end():], re.M):
            word = d.group(1)
            if word == 'if':
                depth += 1
            elif word == 'endif':
                depth -= 1
            if depth == 0 or (depth == 1 and word in ('else', 'elseif')):
                i = m.end() + d.start()
                break
        spans.append((m.end(), i))
    return spans


def in_debug(text, needle):
    at = text.find(needle)
    if at < 0:
        return False
    return any(a <= at < b for a, b in debug_spans(text))


def protocol_funcs(path, name):
    """Requirements of `name` that have no default in a `public extension name {` of the same file."""
    text = read(path)
    body = text.split(f'protocol {name}: AnyObject {{', 1)[1].split('\n}', 1)[0]
    funcs = re.findall(r'\bfunc\s+(\w+)\s*\(', code(body))
    props = re.findall(r'\bvar\s+(\w+)\s*:', code(body))
    defaults = ''.join(part.split('\n}', 1)[0] for part in text.split(f'extension {name} {{')[1:])
    given = set(re.findall(r'\bfunc\s+(\w+)\s*\(', code(defaults))) | set(re.findall(r'\bvar\s+(\w+)\s*:', code(defaults)))
    return [f for f in funcs if f not in given], [p for p in props if p not in given]


def calls(text, ctor):
    """Argument text of every `ctor(` call, parentheses balanced."""
    out = []
    for m in re.finditer(re.escape(ctor), text):
        i, depth = m.end(), 1
        while i < len(text) and depth:
            depth += {'(': 1, ')': -1}.get(text[i], 0)
            i += 1
        out.append(text[m.end():i - 1])
    return out


def sample_class(name):
    return read(SAMPLE).split(f'final class {name}:', 1)[1].split('\n}\n', 1)[0]


class LiveStatesTests(unittest.TestCase):
    def test_sample_file_is_debug_only(self):
        lines = [line.strip() for line in read(SAMPLE).splitlines() if line.strip()]
        self.assertEqual(lines[0], '#if DEBUG')
        self.assertEqual(lines[-1], '#endif')
        text = code(read(SAMPLE))
        self.assertEqual(len(re.findall(r'^\s*#if\b', text, re.M)), len(re.findall(r'^\s*#endif\b', text, re.M)))
        self.assertNotIn('#else', text)

    def test_catalog_installs_only_in_debug(self):
        text = read(CATALOG)
        self.assertEqual(text.count('U3DiscoverLive.'), 1)
        self.assertTrue(in_debug(text, 'let opened = U3DiscoverLive.open(pageID, state)'))
        release = text.split('let opened = U3DiscoverLive.open(pageID, state)', 1)[1].split('#endif', 1)[0]
        self.assertIn('#else\n        let opened = state', release)
        self.assertIn('L02Session(pageID: pageID, state: opened)', text)
        # The providers go in before the session is built (L02Session reads CheinData.samplesAllowed for its notices).
        self.assertLess(text.index('U3DiscoverLive.open(pageID, state)'), text.index('L02Session(pageID: pageID, state: opened)'))

    def test_open_installs_both_providers_for_live_states_only(self):
        text = code(read(SAMPLE))
        opener = text.split('static func open(_ page: String, _ state: String) -> String {', 1)[1].split('\n    }', 1)[0]
        # Only the declared pages and states: search-map@live keeps #1023's own script.
        self.assertIn('guard states[page]?.contains(state) == true else { return state }', opener)
        self.assertIn('return "normal"', opener)
        self.assertIn('CheinData.register(L02DiscoverData.self, U3DiscoverLiveSample.shared)', text)
        self.assertIn('CheinData.register(L02DiscoverSocialData.self, U3DiscoverSocialLiveSample.shared)', text)
        self.assertIn('if state.hasSuffix("-empty") { return .empty }', text)
        self.assertIn('if state.hasSuffix("-error") { return .failed }', text)

    def test_file_pictures_are_debug_only(self):
        text = read(DATA)
        self.assertTrue(in_debug(text, 'if text.hasPrefix("file://"), let file = URL(string: text), file.isFileURL { return file }'))

    def test_samples_implement_every_requirement(self):
        for path, proto, cls in [(DATA, 'L02DiscoverData', 'U3DiscoverLiveSample'),
                                 (SOCIAL, 'L02DiscoverSocialData', 'U3DiscoverSocialLiveSample')]:
            funcs, props = protocol_funcs(path, proto)
            self.assertTrue(funcs)
            body = code(sample_class(cls))
            self.assertIn(f'@MainActor\nfinal class {cls}: {proto} {{', read(SAMPLE))
            for name in funcs:
                self.assertRegex(body, r'\bfunc ' + name + r'\(', f'{cls} misses {name}')
            for name in props:
                self.assertRegex(body, r'\b(let|var) ' + name + r'\b', f'{cls} misses {name}')

    def test_open_list_is_the_declared_list(self):
        text = code(read(SAMPLE))
        table = text.split('static let states: [String: [String]] = [', 1)[1].split('\n    ]', 1)[0]
        listed = {page: re.findall(r'"([a-z-]+)"', states)
                  for page, states in re.findall(r'"([a-z-]+)": \[([^\]]*)\]', table)}
        self.assertEqual(listed, NEW_STATES)
        self.assertNotIn('search-map', listed)

    def test_every_new_state_is_declared_once(self):
        pages = page_states.catalog(['L02Discover'])
        for page, states in NEW_STATES.items():
            declared = pages[page]
            self.assertEqual(len(declared), len(set(declared)), page)
            # After the existing ones.
            self.assertEqual(declared[-len(states):], states, page)
        for page in SKIPPED:
            self.assertFalse([s for s in pages[page] if s.startswith('live')], page)

    def test_no_state_name_collides(self):
        specs = page_states.catalog()
        for page, states in NEW_STATES.items():
            names = [page_states.spec(page, s) for s in specs[page]]
            self.assertEqual(len(names), len(set(names)), page)
        # Every page id is declared by one lane only, so `<page>@live` names one shot.
        ids = []
        for cat in sorted((ROOT / 'CheinUI/Sources').glob('L*/Catalog.swift')):
            for body in page_states._calls(page_states._strip_comments(cat.read_text(encoding='utf-8'))):
                m = page_states.ID.search(body)
                if m:
                    ids.append(m.group(1))
        for page in NEW_STATES:
            self.assertEqual(ids.count(page), 1, page)

    def test_pictures_are_bundled(self):
        names = re.findall(r'U3DiscoverLive\.picture\("([^"]+)"\)', read(SAMPLE))
        self.assertGreater(len(names), 10)
        for name in set(names):
            self.assertTrue((ASSETS / name).is_file(), name)

    def test_scripted_data_looks_real(self):
        text = read(SAMPLE)
        strings = re.findall(r'"([^"\\]*)"', code(text))
        for value in strings:
            self.assertNotRegex(value.lower(), r'\b(test|lorem|foo|xxx)\b', value)
        # Every scripted card / result / event / saved row carries a picture (no grey boxes), and no two rows of a
        # list share a title.
        for ctor, key in [('L02LiveCard(', 'title'), ('L02LiveResult(', 'title'), ('L02LiveEvent(', 'title'),
                          ('L02LiveSavedPost(', 'text'), ('L02LiveSavedTopic(', 'name')]:
            rows = calls(text, ctor)
            self.assertGreaterEqual(len(rows), 3, ctor)
            for row in rows:
                self.assertIn('U3DiscoverLive.picture(', row, ctor)
            # Rows written out have a literal title; the generated `live-more` rows build theirs from distinct parts.
            titles = [m.group(1) for m in (re.search(r'\b' + key + r': "([^"]+)"', row) for row in rows) if m]
            self.assertEqual(len(titles), len(set(titles)), ctor)

    def test_inbox_has_every_conversation_kind(self):
        text = read(SAMPLE)
        rows = re.findall(r'row\(\d+, "(\w+)", "([^"]*)"', text)
        kinds = {kind for kind, _ in rows}
        self.assertTrue({'direct', 'group', 'merchant', 'system'} <= kinds)
        # One conversation without a name, so the kind title (城瘾小助手) shows.
        self.assertIn(('system', ''), rows)
        self.assertIn('title: name.isEmpty ? fallback.zh : name', text)
        self.assertIn('fallback = ("城瘾小助手", "Chein Helper")', text)

    def test_push_is_allowed_and_search_has_every_lane(self):
        text = read(SAMPLE)
        self.assertIn('func pushStatus() async -> L02LivePushStatus { .allowed }', text)
        lanes = set(re.findall(r'L02LiveResult\(id: "\d+", type: "(\w+)"', text))
        self.assertEqual(lanes, {'topic', 'activity', 'club', 'merchant'})

    def test_activity_list_and_my_likes_read_what_the_page_reads(self):
        text = read(SAMPLE)
        self.assertIn('let l02SignedIn = true', text)
        self.assertIn('let isSignedIn = true', text)
        self.assertIn('func saved() async -> CheinLoad<L02LiveSaved>', text)
        self.assertIn('authorAvatar: U3DiscoverLive.picture(', text)


if __name__ == '__main__':
    unittest.main()
