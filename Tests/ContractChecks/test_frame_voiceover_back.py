"""ui-1 12-24: VoiceOver's two-finger back leaves a page the frame pushed, as the edge swipe does."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class FrameVoiceOverBackTests(unittest.TestCase):
    def test_escape_pops_the_pushed_page(self):
        shell = read('CheinUI/Sources/L01Frame/Shell.swift')
        page = shell.split('page(session.currentID)', 1)[1].split('.offset(x: backX)', 1)[0]
        self.assertIn('.accessibilityElement(children: .contain)', page)
        self.assertIn('.accessibilityAction(.escape) { voiceOverBack() }', page)
        # The same three cases in which the frame's edge swipe rests: hosted, at a root tab, an inner page on top.
        self.assertIn('guard !edgeSwipeOff else { return }', shell)

    def test_tinted_button_takes_a_second_line_at_accessibility_sizes(self):
        paper = read('CheinUI/Sources/CheinDesign/CheinPaper.swift')
        style = paper.split('public struct CheinPaperTintedButtonStyle', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('.modifier(CheinDockLines())', style)
        self.assertNotIn('.lineLimit(1)', style)


if __name__ == '__main__':
    unittest.main()
