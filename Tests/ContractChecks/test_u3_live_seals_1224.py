"""QA-460: a real theme shows no 沿途印章. The server counts no stamps, so the section would promise them and stay at 0."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
PAGE = (ROOT / 'CheinUI/Sources/L17Topics/Topics.swift').read_text(encoding='utf-8')
RESULT = (ROOT / 'CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift').read_text(encoding='utf-8')


class LiveSeals(unittest.TestCase):
    def test_the_whole_section_is_for_samples(self):
        section = PAGE.split('private var stopSeals: some View {', 1)[1].split('\n    }\n', 1)[0]
        gate, inside = section.split('if !liveMode, !nodes.isEmpty {', 1)
        self.assertNotIn('Text(', gate)
        self.assertNotIn('else', inside)
        self.assertIn('"沿途印章"', inside)
        # No second copy of the title, the count or 未盖章 outside the gate.
        for text in ('L17Copy("沿途印章"', 'L17Copy("未盖章"', 'Text("0/'):
            self.assertNotIn(text, PAGE.replace(section, ''), text)

    def test_the_stops_stay_reachable(self):
        self.assertIn('L17Copy("路线", "Route")]', PAGE)
        # 我的旅程 brings its own space, so the page keeps its rhythm without the section.
        journey = PAGE.split('private var journey: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('.padding(.top, 28)', journey)

    def test_the_result_page_counts_only_real_stops(self):
        self.assertIn('if !record.stops.isEmpty {', RESULT)


if __name__ == '__main__':
    unittest.main()
