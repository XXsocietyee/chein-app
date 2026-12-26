"""games wave 4, job 7: the score page of an orienteering run. Source checks only."""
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
        self.assertIn('case .submitted, .failed: Task { await settlement.reload() }', self.page)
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

    def test_a_missed_task_is_picked_by_the_stops_name(self):
        sheet = read('App/MPGap/Member/OrientScoreGapViews.swift').split('struct OrientScoreAppealSheetView', 1)[1]
        self.assertNotIn('numberPad', sheet)
        self.assertNotIn('TextField', sheet)
        self.assertIn('Picker("orientScore.appeal.missingNodeTitle", selection: $stopID)', sheet)
        self.assertIn('Text(verbatim: stop.name).tag(Int?.some(stop.id))', sheet)
        self.assertIn('.task { if picksStop, stops.isEmpty { await readStops() } }', sheet)
        self.assertIn('Button { Task { await readStops() } } label: { Text("action.retry") }', sheet)
        source = read('App/OrientScoreReviewProduction.swift').split('enum OrientScoreStops', 1)[1]
        self.assertIn('snapshot.visibleNodes', source)
        self.assertIn('node.playerName', source)

    def test_an_unsent_text_is_there_again_until_it_is_sent(self):
        section = read('App/OrientScoreReviewSection.swift')
        self.assertIn('if case .submitted = now { draft = nil }', section)
        self.assertIn('draft?.sheet == target.id ? draft?.value : nil', section)

    def test_words_are_for_players(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        self.assertNotIn('orientScore.review.unavailable', strings)
        for key, entry in strings.items():
            if not key.startswith(('orientScore.appeal.', 'orientScore.review.', 'memberPopup.orientScore')):
                continue
            for lang in ('zh-Hans', 'en'):
                value = entry['localizations'][lang]['stringUnit']['value']
                for word in ('节点', '编号', '暂未开放', '计分系统', 'node', ' ID', 'service'):
                    self.assertNotIn(word, value, key)

    def test_rows_stack_at_the_largest_text(self):
        row = self.page.split('struct OrientScoreRow<', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('if dynamicTypeSize.isAccessibilitySize {\n            VStack', row)

    def test_a_refusal_of_the_service_frees_the_round(self):
        # HTTP 200, code 500 and an ORIENT_ errorCode: the mini-program's `rejected`, not a lost answer.
        review = read('Core/OrientScoreReviewWriter.swift')
        rule = review.split('var refusedByScoring: Bool {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('named.hasPrefix("ORIENT_")', rule)
        for source in [review, read('Core/OrientScoreSettlementWriter.swift')]:
            self.assertIn('catch let failure as OrientSessionFailure where failure.refusedByScoring {', source)
            self.assertNotIn('confirmedClientError', source)

    def test_back_in_the_app_the_answer_is_read(self):
        self.assertIn('if old == .background, !settlement.busy { Task { await reread() } }', self.page)

    def test_a_finished_run_gets_a_row_and_only_with_a_score(self):
        tool = read('App/PlayLiveScoreTool.swift')
        page = tool.split('static func page(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('runtime.snapshot?.availability == .completed else { return AnyView(screen) }', page)
        self.assertLess(page.index('answer.look(round, session: session)'), page.index('answer.hasScore else'))
        self.assertTrue(page.rstrip().endswith('return AnyView(PlayLiveScoreRow(screen: screen))'))
        # The read starts outside a view: SwiftUI runs no `.task` on a view that draws nothing.
        self.assertNotIn('.task', tool)

    def test_signed_out_offers_sign_in(self):
        self.assertIn('actionTitle: rootSignIn.isAvailable ? "orientScore.signIn.action"', self.page)


if __name__ == '__main__':
    unittest.main()
