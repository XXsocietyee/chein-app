"""QA-150: an inset must not hold a passed-in view on its own.

`safeAreaInset(edge:) { footer() }` with `footer: { EmptyView() }` reserves the full height of the scroll view (measured:
714 pt of inset in a 714 pt viewport), so the page scrolls into a blank screen after its last row. In a stack an empty
footer takes no height.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
INSET = re.compile(r'\.safeArea(?:Inset|Bar)\(edge:[^)]*\)\s*\{((?:\s*//[^\n]*\n)*)\s*(\w+)\(\)\s*\}')


def bare_builders(text):
    """Inset contents that are only a call of a stored `() -> SomeView` builder."""
    return [name for _, name in INSET.findall(text)
            if name == 'EmptyView' or re.search(r'\b(?:let|var)\s+' + name + r'\s*:\s*(?:@\w+\s+)*\(\)\s*->', text)]


class SafeAreaInsetFooterTests(unittest.TestCase):
    def test_no_inset_holds_a_bare_view_builder(self):
        found = []
        for folder in ('App', 'CheinUI/Sources'):
            for path in sorted((ROOT / folder).rglob('*.swift')):
                found += [f'{path.relative_to(ROOT)}: {name}()' for name in bare_builders(path.read_text())]
        self.assertEqual(found, [], 'wrap the footer in VStack(spacing: 0) { … }')

    def test_the_check_sees_the_old_shape_and_accepts_the_new_one(self):
        page = '@ViewBuilder var footer: () -> Footer\n'
        self.assertEqual(bare_builders(page + '.safeAreaInset(edge: .bottom, spacing: 0) {\n    footer()\n}'), ['footer'])
        self.assertEqual(bare_builders('.safeAreaInset(edge: .bottom) { EmptyView() }'), ['EmptyView'])
        self.assertEqual(bare_builders(page + '.safeAreaInset(edge: .bottom, spacing: 0) { VStack(spacing: 0) { footer() } }'), [])
        self.assertEqual(bare_builders('.safeAreaInset(edge: .bottom) { SomeBar() }'), [])


if __name__ == '__main__':
    unittest.main()
