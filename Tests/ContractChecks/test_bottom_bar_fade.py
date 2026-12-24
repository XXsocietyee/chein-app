"""K3 (review of batch 25): one bottom button bar for the whole app.

The approved HTML has one bar for every page (`.cta`: clear into the page ground over the first 36 pt, solid below,
down to the edge of the screen). The kit has it: `cheinBottomFade(overlapping:overlaysContent:ground:)` in
`CheinDesign/CheinFormKit.swift`. Rows could be read beside, above or below a bar that used a flat ground, a material,
its own gradient or the iOS 26 soft scroll edge (`safeAreaBar` only dims the rows).

So every `safeAreaInset(edge: .bottom` in `CheinUI/Sources` carries `cheinBottomFade` in its bar (in the inset itself,
or in a view, property or function the inset names, found in the same file or as a type anywhere in the sources), or it
stands in `EXCEPTIONS` with a reason. No bottom `safeAreaBar` and no bottom system scroll edge remain.

An exception only allows; it never fails once its bar has the fade (the areas of other owners are listed so this test
passes on their branches and after they are merged).
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI' / 'Sources'

# (path under CheinUI/Sources, a word of the bar or None for every bottom inset of the file or folder, reason).
EXCEPTIONS = [
    # Not a `.cta` bar in the HTML (proto/pages): an input, or a bar with its own line or card.
    ('L02Discover/Square.swift', 'composer', 'comment input (`.cbar`), not a .cta bar'),
    ('L06Messages/PostComposeSheet.swift', 'U3PostFoot', 'compose toolbar with its own line (`.channel-cmp-foot`)'),
    ('L06Messages/PostViews.swift', 'replySlot', 'reply input (`.cbar`)'),
    ('L06Messages/U3ImRequestsWaiting.swift', 'lockedField', 'chat input'),
    ('L06Messages/U3SendToChatSheet.swift', 'footer', 'bar with its own line and note field'),
    ('L18Publish/TopicEditorScreen.swift', 'minPrice', 'preview buy bar with its own line and glass (`.fabu-pvbuy`)'),
    # The bar is passed in: the kit's or the lane's footer view carries the fade.
    ('L14Wallet/L14Chrome.swift', 'footer', 'L14Page shows the footer it is given; L14Footer carries the fade'),
    # Waiting for the page owner (the line is in the pull request of the U10 lane).
    ('L09ClubOffice/DirectorScreen.swift', None, 'owner: ui-2, ui/std-director-1224'),
    ('L11Checkout/L11LiveDetail.swift', None, 'owner: ui-3, #1024'),
    # Closed in 1.0 (ui-2): nothing changes there.
    ('L18Publish/Studio2', None, 'closed in 1.0'),
    ('L09ClubOffice/StationCodesPage.swift', None, 'closed in 1.0'),
    ('L09ClubOffice/LeadGroupScreen.swift', None, 'closed in 1.0'),
    ('L09ClubOffice/LeadGroupStopView.swift', None, 'closed in 1.0'),
    ('L09ClubOffice/InviteLogScreen.swift', None, 'closed in 1.0'),
    ('L08Clubs/MeetupAlbumAdd.swift', None, 'closed in 1.0'),
    ('L05Journey/QuestCertView.swift', None, 'closed in 1.0'),
    # Areas done by their own agents.
    ('L01Frame/', None, 'owner: the L01 agent'),
    ('L03RoamLive/', None, 'owner: the L03 agent'),
    ('L04Passport/', None, 'owner: the L04 agent'),
    ('L05Journey/', None, 'owner: the L05 agent'),
    ('L15Account/', None, 'owner: the L15 agent'),
    ('L16Growth/', None, 'owner: the L16 agent'),
    ('L20Play/', None, 'owner: the L20 agent'),
    ('L19Games/', None, 'owner: the games lead'),
]

INSET = re.compile(r'\.?safeAreaInset\(edge:\s*\.bottom\b')
BOTTOM_BAR = re.compile(r'\bsafeAreaBar\(edge:\s*\.bottom\b')
BOTTOM_EDGE = re.compile(r'scrollEdgeEffectStyle\([^)]*for:\s*\.bottom')
CALLED = re.compile(r'\b([A-Za-z_]\w*)\b')
FADE = 'cheinBottomFade'


def strip_comments(text):
    """Line comments out, string URLs (`https://`) kept."""
    return re.sub(r'(?<![:"\\])//[^\n]*', '', text)


def block_after(text, start):
    """The balanced `{ … }` that opens at or after `start` (empty when there is none before a newline-free stop)."""
    open_at = text.find('{', start)
    if open_at < 0:
        return ''
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at + 1:index]
    return text[open_at + 1:]


HEADER_END = re.compile(r'\n\s*\n|\n\s*(?:@|private\b|public\b|fileprivate\b|static\b|let\b|var\b|func\b|case\b|\})')


def definitions(text, name):
    """Bodies of `var name`, `func name`, `struct name` in one file (a stored property has none)."""
    found = []
    for match in re.finditer(r'\b(?:var|func|struct|let)\s+' + re.escape(name) + r'\b', text):
        open_at = text.find('{', match.end())
        header = text[match.end():open_at] if open_at >= 0 else ''
        if open_at < 0 or len(header) > 600 or HEADER_END.search(header):
            continue
        if match.group(0).startswith(('var', 'let')) and '=' in header:
            continue  # `let m = CheinPalette.merchant`: a value, no body
        found.append(block_after(text, match.end()))
    return found


class Sources:
    def __init__(self, files):
        self.files = files  # relative path -> comment-free text
        self.names = {path: set(re.findall(r'\b(?:var|func|let)\s+(\w+)', text)) for path, text in files.items()}
        self.memo = {}
        self.types = {}
        for path, text in files.items():
            for match in re.finditer(r'\bstruct\s+(\w+)', text):
                self.types.setdefault(match.group(1), []).append((path, block_after(text, match.end())))

    def fades(self, path, body, depth=0):
        if FADE in body:
            return True
        if depth >= 4:
            return False
        for name in set(CALLED.findall(body)) - {'body', 'self', 'Self'}:
            if name in self.names[path] or name in self.types:
                if self.name_fades(path, name, depth):
                    return True
        return False

    def name_fades(self, path, name, depth):
        key = (path, name)
        if key not in self.memo:
            self.memo[key] = False  # a name that names itself does not fade
            found = [(path, body) for body in definitions(self.files[path], name)] if name in self.names[path] else []
            found += self.types.get(name, [])
            # A definition that holds a bottom inset is a page (its `body`, the screen type), not a bar: its other
            # bars prove nothing about this one. A type's names are read in its own file.
            self.memo[key] = any(self.fades(where, inner, depth + 1) for where, inner in found
                                 if not INSET.search(inner))
        return self.memo[key]

    def bars(self):
        """(path, line, bar body) of every bottom inset."""
        for path, text in sorted(self.files.items()):
            for match in INSET.finditer(text):
                line = text.count('\n', 0, match.start()) + 1
                yield path, line, block_after(text, match.end())


def excepted(path, body):
    for prefix, word, _ in EXCEPTIONS:
        if path == prefix or (not prefix.endswith('.swift') and path.startswith(prefix)):
            if word is None or re.search(r'\b' + re.escape(word) + r'\b', body):
                return True
    return False


def unfaded(sources):
    return [f'{path}:{line}' for path, line, body in sources.bars()
            if not sources.fades(path, body) and not excepted(path, body)]


def load():
    return Sources({str(p.relative_to(SOURCES)): strip_comments(p.read_text(encoding='utf-8'))
                    for p in sorted(SOURCES.rglob('*.swift'))})


class BottomBarFadeTests(unittest.TestCase):
    def test_every_bottom_bar_carries_the_kit_fade(self):
        self.assertEqual(unfaded(load()), [],
                         'put .cheinBottomFade(overlapping: <the bar\'s top padding>) on the bar, after its padding, '
                         'or list it in EXCEPTIONS with a reason')

    def test_no_bottom_safe_area_bar_or_system_bottom_edge(self):
        found = []
        for path, text in load().files.items():
            found += [f'{path}: safeAreaBar(edge: .bottom' for _ in BOTTOM_BAR.finditer(text)]
            found += [f'{path}: scrollEdgeEffectStyle(…, for: .bottom)' for _ in BOTTOM_EDGE.finditer(text)]
        self.assertEqual(found, [], 'bottom bars use safeAreaInset(edge: .bottom, spacing: 0) and cheinBottomFade')

    def test_every_exception_has_a_reason(self):
        for prefix, _, reason in EXCEPTIONS:
            self.assertTrue(reason.strip(), prefix)

    def test_the_check_sees_the_old_shapes_and_accepts_the_new_ones(self):
        dock = ('struct Dock<C: View>: View {\n  var body: some View { content().padding(.top, 12)'
                '.cheinBottomFade(overlapping: 12) }\n}\n')
        flat = 'struct Flat: View {\n  var body: some View { Text("a").background(CheinColor.ground) }\n}\n'

        def check(page):
            return unfaded(Sources({'Lx/Page.swift': strip_comments(page), 'Lx/Kit.swift': dock + flat}))

        self.assertEqual(check('x.safeAreaInset(edge: .bottom) { Text("a").background(.ultraThinMaterial) }'),
                         ['Lx/Page.swift:1'])
        self.assertEqual(check('x.safeAreaInset(edge: .bottom, spacing: 0) { Flat() }'), ['Lx/Page.swift:1'])
        self.assertEqual(check('x.safeAreaInset(edge: .bottom, spacing: 0) {\n  bar.cheinBottomFade()\n}'), [])
        self.assertEqual(check('x.safeAreaInset(edge: .bottom, spacing: 0) { VStack(spacing: 0) { Dock { b } } }'), [])
        self.assertEqual(check('var footer: some View { Dock { b } }\n'
                               'x.safeAreaInset(edge: .bottom, spacing: 0) { VStack(spacing: 0) { footer } }'), [])
        self.assertEqual(check('// .safeAreaInset(edge: .bottom) { Flat() }\nlet u = "https://a"'), [])
        self.assertEqual(check('let m = 1\nx.safeAreaInset(edge: .bottom) { m }\nvar other: some View { a.cheinBottomFade() }'),
                         ['Lx/Page.swift:2'])
        self.assertEqual(check('struct Screen: View {\n  var body: some View {\n    a.safeAreaInset(edge: .bottom) { b.cheinBottomFade() }\n'
                               '    c.safeAreaInset(edge: .bottom) { Label(body) }\n  }\n}\n'), ['Lx/Page.swift:4'])
        self.assertTrue(excepted('L19Games/Any.swift', 'x'))
        self.assertTrue(excepted('L18Publish/Studio2EditorScreen.swift', 'x'))
        self.assertTrue(excepted('L02Discover/Square.swift', ' composer '))
        self.assertFalse(excepted('L02Discover/Square.swift', ' other '))


if __name__ == '__main__':
    unittest.main()
