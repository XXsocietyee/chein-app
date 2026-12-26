"""allin5-03 (12-26): sign-in, phone link and password pages against the approved HTML, where the code can prove it."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class PhoneLinkForm(unittest.TestCase):
    login = read('CheinUI/Sources/L01Frame/L01Login.swift')
    link = read('CheinUI/Sources/L01Frame/L01PhoneLink.swift')

    def test_the_link_form_stands_on_the_flat_sheet(self):
        self.assertIn('L01FormGround(linking: link != nil', self.login)
        linking = between(self.link, 'if linking {', '} else {')
        self.assertIn('CheinPresentationSurface()', linking)
        self.assertNotIn('CheinFlowGlow', linking)
        # The fade under the buttons takes the sheet's colour, and the fields the fill the kit has for a sheet.
        self.assertIn('ground: CheinColor.surface', between(self.link, 'private var pinned', '\n}\n'))
        self.assertIn('.environment(\\.cheinSheetDepth, max(1, depth))', self.link)

    def test_the_buttons_are_in_the_page_or_pinned_never_both(self):
        self.assertIn('if !typeSize.isAccessibilitySize {', between(self.link, 'private var pinned', '\n}\n'))
        self.assertIn('} else if typeSize.isAccessibilitySize {\n                    L01PhoneLinkButtons { dock }', self.login)


if __name__ == '__main__':
    unittest.main()
