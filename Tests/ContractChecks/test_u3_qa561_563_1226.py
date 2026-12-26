"""QA-561, 562, 563: the post page's faces have names, and the new-post page keeps its photo button at the largest text."""
import unittest
from pathlib import Path

L06 = Path(__file__).resolve().parents[2] / 'CheinUI' / 'Sources' / 'L06Messages'


def read(name):
    return (L06 / name).read_text()


class PostPages(unittest.TestCase):
    def test_faces_speak_the_page_language(self):
        for text in (read('PostKit.swift'), read('Components.swift')):
            self.assertNotIn('accessibilityLabel(Text(L06People.name(id).zh))', text)
        self.assertIn('Text((name ?? L06People.name(id)).text(lang))', read('PostKit.swift'))

    def test_choices_scroll_at_accessibility_sizes(self):
        sheet = read('PostComposeSheet.swift')
        self.assertIn('foot(typeSize.isAccessibilitySize ? U3PostFoot.Part.send : .all)', sheet)
        self.assertIn('foot(.choices)', sheet)
        self.assertIn('.frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)', read('U3PostEditor.swift'))

    def test_unnamed_account_in_english(self):
        self.assertIn('CheinCopy(zh: name, en: "Chein player")', read('PostComposeSheet.swift'))


if __name__ == '__main__':
    unittest.main()
