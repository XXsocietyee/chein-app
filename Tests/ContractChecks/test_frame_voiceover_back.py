"""ui-1 12-24: VoiceOver's two-finger back leaves a page the frame pushed, as the edge swipe does."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class FrameVoiceOverBackTests(unittest.TestCase):
    def test_escape_pops_the_pushed_page(self):
        # FRAME-STACK-29: the frame's pages are system pushes, so VoiceOver's two-finger back is the system's own
        # (as the back button and the edge swipe). The frame's own escape action and its edge swipe are gone.
        shell = read('CheinUI/Sources/L01Frame/Shell.swift')
        stack = shell.split('private var screenStack: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('CheinLaneStack(path: framePath, startsOnPath: true)', stack)
        self.assertNotIn('accessibilityAction(.escape) { voiceOverBack() }', shell)
        self.assertNotIn('func voiceOverBack', shell)

    def test_tinted_button_takes_a_second_line_at_accessibility_sizes(self):
        paper = read('CheinUI/Sources/CheinDesign/CheinPaper.swift')
        style = paper.split('public struct CheinPaperTintedButtonStyle', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('.modifier(CheinDockLines())', style)
        self.assertNotIn('.lineLimit(1)', style)


if __name__ == '__main__':
    unittest.main()
