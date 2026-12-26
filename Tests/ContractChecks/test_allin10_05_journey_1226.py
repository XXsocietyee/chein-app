"""allin10-05 (12-26): report, settle and boards of L05Journey against the mini-program. Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LANE = 'CheinUI/Sources/L05Journey/'
REPORT = LANE + 'JourneyReport.swift'
REPORT_LIVE = 'App/CheinDataL05JourneyLive.swift'
SETTLE_PAGE = LANE + 'JourneySettleLive.swift'
SETTLE_LIVE = 'App/CheinDataL05JourneySettleLive.swift'


def code(path):
    text = re.sub(r'/\*.*?\*/', '', (ROOT / path).read_text(encoding='utf-8'), flags=re.S)
    return '\n'.join(line if '://' in line else line.split('//', 1)[0] for line in text.splitlines())


def body(text, head):
    """From `head` to the end of that member (four spaces and a brace)."""
    return text.split(head, 1)[1].split('\n    }\n', 1)[0]


class RefusedRunTests(unittest.TestCase):
    def test_the_servers_reason_reaches_the_page(self):
        self.assertIn('case .denied(let reason):\n            return .failed(message: JourneyReportFailure.refused(reason))',
                      code(REPORT_LIVE))
        page = code(REPORT)
        self.assertIn('live.refusal = JourneyReportFailure.refusal(message)', body(page, 'private func loadLive() async {'))
        self.assertIn('title: Self.refusalCopy(live.refusal)', page)

    def test_a_code_never_travels(self):
        refused = body(code(LANE + 'JourneyReportData.swift'), 'public static func refused(_ sentence: String?) -> String {')
        self.assertIn('L05ServerLine.chinese(sentence)', refused)


class StopPhotoTests(unittest.TestCase):
    def test_the_viewer_swipes_through_every_photo_of_the_run(self):
        page = code(REPORT)
        viewer = body(page, 'private var photoViewer: some View {')
        self.assertIn('JourneyReportPhotoPager(photos: JourneyReportLiveMapping.photos(report), start: live.photo ?? 0)', viewer)
        pager = page.split('private struct JourneyReportPhotoPager: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('TabView(selection: $shown)', pager)
        self.assertIn('.tag(photo.id)', pager)
        self.assertIn('tabViewStyle(.page(indexDisplayMode: .never))', page)


class ShareTests(unittest.TestCase):
    def test_the_report_issues_its_link_on_the_tap(self):
        page = code(REPORT)
        # One call, from the tap; the bar and the bottom use the same way.
        self.assertEqual(page.count('journeyReportShareLink('), 1)
        self.assertIn('await provider.journeyReportShareLink(asked)', body(page, 'private func shareLive() {'))
        self.assertIn('label: share, action: shareLive)', page)
        self.assertIn('Button(action: shareLive)', page)
        self.assertNotIn(' ShareLink(', page)
        sheet = body(page, 'private var shareSheet: some View {')
        self.assertIn('L05ShareSheet(name: titleCopy, link: issued)', sheet)
        self.assertIn('self.issued = nil', sheet)

    def test_the_token_is_the_settles_and_falls_back_to_the_public_link(self):
        issue = body(code(REPORT_LIVE), 'func journeyReportShareLink(_ report: JourneyReportLive) async -> String? {')
        self.assertIn('source.issueReferralToken(targetType: type, targetID: target, token: token)', issue)
        self.assertIn('PlayerJourneyProjection.referralLandingURL($0)', issue)
        self.assertIn('?? fallback', issue)
        # Both before the call and after it: the account the report was read for.
        self.assertEqual(issue.count('report.account == journeyReportAccount'), 2)


class BoardTests(unittest.TestCase):
    board = code(SETTLE_PAGE).split('struct L05SettleRankBoard: View {', 1)[1].split('\n}\n', 1)[0]

    def test_the_board_names_its_basis_and_its_week(self):
        adapter = code(SETTLE_LIVE)
        self.assertIn('basis = board.basis.map(Self.basis)', adapter)
        self.assertIn('window = board.windowText', adapter)
        self.assertIn('if entries?.isEmpty == false { headRow }', self.board)
        # The words of the mini-program (journey-view.js rankView, teamRankView, teamBoardView).
        for words in ('完成节点数', '完成任务数', '全队完成任务'):
            self.assertIn(words, self.board)

    def test_the_report_reads_its_own_boards(self):
        adapter = code(SETTLE_LIVE)
        opened = body(adapter, 'func l05OpenReportRank(_ ask: JourneySettleAsk) -> (any L05RankRun)? {')
        self.assertIn('PlayerJourneyReportModel(scope: Self.scope(ask), source: source', opened)
        picked = adapter.split('final class L05ReportRankLive', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('let boards = model.rank.tabs + model.rank.more', picked)
        kinds = body(adapter, 'static func kind(_ kind: JourneyRankScope.Kind) -> L05SettleRankKind? {')
        self.assertIn('case .teams: .teams', kinds)
        self.assertIn('case .world: .world', kinds)
        self.assertIn('run = provider.l05OpenReportRank(ask)', code(REPORT))
        self.assertIn('if !rank.more.isEmpty { moreMenu }', self.board)

    def test_the_settle_keeps_everyone_and_team(self):
        # MP rank-board preset="settle": the model drops every other tab and 更多.
        model = code('App/PlayerJourneyReadBindings.swift')
        self.assertIn('menu.tabs.filter { $0.kind == .quest || $0.kind == .team }', model)
        self.assertIn('more = settle ? [] : menu.more', model)


class TicketTests(unittest.TestCase):
    def test_the_picture_carries_the_medal_and_the_closing_line(self):
        self.assertIn('quote: report.endingQuote.flatMap { PostGameRunReport.shareQuote($0) }', code(SETTLE_LIVE))
        page = code(SETTLE_PAGE)
        # On screen, saved and shared: one ticket, always with the medal.
        self.assertEqual(page.count('L05SettleTicket(content: content, cover: cover, medal: medal, story:'), 3)
        ticket = page.split('struct L05SettleTicket: View {', 1)[1].split('\n}\n', 1)[0]
        for card in ('private var postTicket: some View {', 'private var storyTicket: some View {'):
            drawn = body(ticket, card)
            self.assertIn('medalRow(', drawn, card)
            self.assertIn('quoteRow(', drawn, card)


if __name__ == '__main__':
    unittest.main()
