"""ui-3 (12-23): the Home Screen and Lock Screen widgets and their previews in the app are black, white and grey;
only the icons keep a colour (the owner's rule for the whole app).

In the two widget files and the gallery file, `Color.green`, `Color.orange`, `Color.blue`, `Color.accentColor`, the
`.tint` style and the gallery's `U3WidgetIconTint` may only colour an icon:

- on a line whose modifier chain starts with `Image(systemName:`;
- as the `tint:` argument of a component whose `tint` reaches only an `Image(systemName:)`;
- in the gallery, where `enum U3WidgetIconTint` defines the icons' colours.

The `.tint(...)` modifier (ProgressView, Gauge) is allowed with `Color.primary` only. Counters, the ring and the
buttons take no tint at all.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
BOARD = 'LiveActivityWidget/QuestBoardWidgets.swift'
NEXT_STOP = 'LiveActivityWidget/QuestNextStopWidget.swift'
GALLERY = 'CheinUI/Sources/L01Frame/U3WidgetsGallery.swift'
FILES = [BOARD, NEXT_STOP, GALLERY]

ACCENT = re.compile(
    r'Color\.(?:green|orange|blue|accentColor)\b'
    r'|\(\s*\.tint\s*\)'  # foregroundStyle(.tint) and the like
    r'|\btint:\s*\.(?:green|orange|blue|accentColor)\b'
    r'|\bU3WidgetIconTint\.'
)
TINT_MODIFIER = re.compile(r'\.tint\(([^()]*)\)')
# Components whose `tint` parameter colours their glyph and nothing else.
ICON_ONLY = ('QuestBoardHeading', 'QuestCommunityTile', 'U3WidgetHeading')
NO_TINT = ('QuestBoardCounter', 'QuestBoardAction', 'U3WidgetCounter', 'U3WidgetRing', 'QuestCityRing',
           'QuestCityFlexRing', 'QuestStreakCell', 'QuestStreakFlexCell', 'U3StreakCell', 'QuestEventWhen',
           'U3EventWhen', 'QuestNextStopProgress', 'U3StopProgress')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def code(line):
    """The line without its `//` comment (no string in these files holds `//`)."""
    return line.split('//', 1)[0]


def struct_body(source, name):
    match = re.search(r'^(?:private )?struct ' + re.escape(name) + r'\b.*?(?=^(?:struct|enum|extension|private struct|#Preview|#if)\b|\Z)',
                      source, re.S | re.M)
    if not match:
        raise AssertionError(f'struct {name} not found')
    return match.group(0)


def chain_head(lines, index):
    """The line a modifier line belongs to: walk up past lines that start with `.`."""
    while index > 0 and code(lines[index]).strip().startswith('.'):
        index -= 1
    return code(lines[index])


def call_head(lines, index, depth=3):
    """The nearest of the few lines above that opens a call to one of `ICON_ONLY`."""
    for back in range(0, depth + 1):
        if index - back < 0:
            break
        text = code(lines[index - back])
        for name in ICON_ONLY:
            if name + '(' in text:
                return name
    return None


def icon_tint_block(source):
    match = re.search(r'^enum U3WidgetIconTint \{.*?^\}', source, re.S | re.M)
    return match.group(0) if match else ''


class WidgetColoursTests(unittest.TestCase):
    def test_accent_colours_only_on_icons(self):
        problems = []
        for path in FILES:
            source = read(path)
            lines = source.splitlines()
            block = icon_tint_block(source)
            block_lines = set(block.splitlines()) if block else set()
            for index, line in enumerate(lines):
                text = code(line)
                if not ACCENT.search(text):
                    continue
                if line in block_lines and text.strip().startswith('static let'):
                    continue
                if 'Image(systemName:' in chain_head(lines, index):
                    continue
                if re.search(r'\btint:\s*', text) and call_head(lines, index):
                    continue
                problems.append(f'{path}:{index + 1}: {line.strip()}')
        self.assertEqual(problems, [], 'an accent colour outside an icon')

    def test_tint_modifier_is_primary(self):
        problems = []
        for path in FILES:
            for index, line in enumerate(read(path).splitlines()):
                for match in TINT_MODIFIER.finditer(code(line)):
                    if match.group(1).strip() != 'Color.primary':
                        problems.append(f'{path}:{index + 1}: {line.strip()}')
        self.assertEqual(problems, [], '`.tint(...)` with a colour other than Color.primary')

    def test_icon_only_components_use_tint_on_the_glyph(self):
        sources = {path: read(path) for path in FILES}
        for name in ICON_ONLY:
            path = next(p for p, s in sources.items() if re.search(r'^struct ' + name + r'\b', s, re.M))
            body = struct_body(sources[path], name)
            for line in body.splitlines():
                text = code(line)
                if not re.search(r'\btint\b', text) or re.search(r'\blet tint: Color\b', text):
                    continue
                self.assertIn('Image(systemName:', text, f'{name}: `tint` outside the glyph: {line.strip()}')

    def test_numbers_rings_grid_times_and_buttons_take_no_tint(self):
        sources = {path: read(path) for path in FILES}
        for name in NO_TINT:
            path = next(p for p, s in sources.items() if re.search(r'^struct ' + name + r'\b', s, re.M))
            body = struct_body(sources[path], name)
            self.assertIsNone(re.search(r'\btint\b(?!\()', code_only(body)), f'{name} takes a tint')
            self.assertIsNone(ACCENT.search(code_only(body)), f'{name} uses an accent colour')

    def test_numbers_are_primary_or_grey(self):
        board = read(BOARD)
        gallery = read(GALLERY)
        self.assertIn('value > 0 ? Color.primary : Color.secondary', struct_body(board, 'QuestBoardCounter'))
        self.assertIn('value > 0 ? Color.primary : Color.secondary', struct_body(gallery, 'U3WidgetCounter'))
        self.assertIn('streak > 0 ? Color.primary : Color.secondary', struct_body(board, 'QuestStreakHeadline'))
        self.assertIn('streak > 0 ? Color.primary : Color.secondary', struct_body(gallery, 'U3StreakSmallFace'))

    def test_grid_ring_and_button(self):
        board = read(BOARD)
        gallery = read(GALLERY)
        self.assertIn('walked ? Color.primary : Color.primary.opacity(notWalkedOpacity)', board)
        self.assertIn('walked ? Color.primary : Color.primary.opacity(Self.notWalkedOpacity)', gallery)
        for source in (board, gallery):
            opacity = re.search(r'static let notWalkedOpacity = (0\.\d+)', source)
            self.assertIsNotNone(opacity)
            self.assertTrue(0.12 <= float(opacity.group(1)) <= 0.15)
        self.assertIn('Circle().stroke(Color.primary.opacity(0.2)', struct_body(board, 'QuestCityFlexRing'))
        self.assertIn('Circle().stroke(Color.primary.opacity(0.2)', struct_body(gallery, 'U3WidgetRing'))
        action = struct_body(board, 'QuestBoardAction')
        self.assertIn('.background(Color.primary, in: Capsule())', action)
        self.assertIn('.foregroundStyle(Color.black)', action)
        self.assertIn('.blendMode(.destinationOut)', action)
        self.assertIn('widgetRenderingMode', action)
        join = struct_body(gallery, 'U3EventMediumFace')
        self.assertIn('.background(Color.primary, in: Capsule())', join)

    def test_old_accent_enum_is_gone(self):
        for path in FILES + ['CheinUI/Sources/L01Frame/U3WidgetsGalleryData.swift',
                             'CheinUI/Tests/L01FrameTests/U3WidgetsGalleryTests.swift']:
            self.assertNotIn('U3WidgetAccent', read(path), path)
        self.assertNotIn('QuestNextStopStyle.tint', read(NEXT_STOP))


def code_only(text):
    return '\n'.join(code(line) for line in text.splitlines())


if __name__ == '__main__':
    unittest.main()
