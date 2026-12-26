"""games wave 4, job 7: the score page of an orienteering run, and the walked seconds kept across a restart. Source checks only."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class OrientScorePage(unittest.TestCase):
    def setUp(self):
        self.page = read('App/OrientScoreView.swift')

    def test_no_appeal_button_without_a_way_to_send_it(self):
        timeline = self.page.split('private var timelineSection: some View {', 1)[1].split('/// MP `time(row.at)`', 1)[0]
        self.assertIn('let offersAppeal = reviewSubmitter != nil', timeline)
        self.assertIn('} else if offersAppeal {\n                        Button { rowAppeal = row.entryID }', timeline)
        self.assertEqual(timeline.count('orientScore.review.appealEntry'), 1)

    def test_a_sent_appeal_is_read_back_and_a_reread_keeps_the_page(self):
        self.assertIn('guard case .submitted = now, let settlement else { return }\n                    Task { await settlement.reload() }', self.page)
        self.assertIn('await reader.refresh()\n', self.page)
        refresh = self.page.split('func refresh() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertNotIn('state = .loading', refresh)
        self.assertNotIn('loadedScore = nil', refresh)

    def test_times_and_reasons_are_for_people(self):
        self.assertNotIn('orientScore.board.elapsedMs', self.page)
        self.assertIn('PlayToolsSessionStats.clock(milliseconds: ms)', self.page)
        self.assertNotIn('\\(row.reason) ·', self.page)

    def test_a_second_tap_on_the_board_is_not_a_failure(self):
        board = self.page.split('private func loadBoard() async {', 1)[1]
        self.assertTrue(board.lstrip().startswith('guard !boardLoading else { return }'))

    def test_an_unsent_appeal_never_prints_a_system_error(self):
        source = read('App/OrientScoreReviewProduction.swift')
        self.assertIn('throw OrientScoreReviewNotSent()', source)
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']['orientScore.notice.notSent']['localizations']
        for lang in ('zh-Hans', 'en'):
            self.assertIn('"%s"' % strings[lang]['stringUnit']['value'], source)

    def test_signed_out_offers_sign_in(self):
        self.assertIn('actionTitle: rootSignIn.isAvailable ? "orientScore.signIn.action"', self.page)


class WalkedSeconds(unittest.TestCase):
    def test_no_date_is_read(self):
        source = read('App/RoamWalkSeconds.swift')
        for word in ('Date(', 'startedAt', 'timeIntervalSince'):
            self.assertNotIn(word, source)


if __name__ == '__main__':
    unittest.main()
