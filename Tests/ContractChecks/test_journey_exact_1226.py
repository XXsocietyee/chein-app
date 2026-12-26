"""12-26, wave 5: the journey pages (report, settle, seats, landing, promo) against the approved HTML and the language
chosen in the app. Readable without a compiler."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LANE = 'CheinUI/Sources/L05Journey/'
INVITE = 'App/CheinDataL05JourneyInviteLive.swift'
SEATS = 'App/CheinDataL05JourneySeatsLive.swift'
SETTLE = 'App/CheinDataL05JourneySettleLive.swift'
MODEL = 'App/PlayerJourneyReadBindings.swift'


def code(path):
    text = re.sub(r'/\*.*?\*/', '', (ROOT / path).read_text(encoding='utf-8'), flags=re.S)
    return '\n'.join(line if '://' in line else line.split('//', 1)[0] for line in text.splitlines())


def body(text, head):
    """From `head` to the end of that member (four spaces and a brace)."""
    return text.split(head, 1)[1].split('\n    }\n', 1)[0]


class AppLanguageTests(unittest.TestCase):
    def test_no_adapter_speaks_the_language_of_the_phone(self):
        for path in (INVITE, SEATS, SETTLE):
            text = code(path)
            self.assertNotIn('locale: .current', text, path)
            self.assertNotIn('Locale.current', text, path)
            # G1TJ / G8JJ default to the phone's language, so each call names its own.
            for call in re.findall(r'G(?:1T|8J)J\.string\([^\n]*(?:\n[^\n]*locale)?', text):
                self.assertIn('locale', call, path)
        self.assertIn('CheinNativeUI.currentLang == .en ? "en" : "zh-Hans"', code(SETTLE))

    def test_every_sentence_of_the_model_is_known(self):
        model = code(MODEL)
        invite = code(INVITE)
        states = body(model, 'static func landingStateText(kind: JourneyLandingLink.Kind, state: String?) -> String {')
        # Expired and claimed links have states of their own in the approved page.
        own = {'mp.landing.state.giftLinkExpired', 'mp.landing.state.inviteExpired', 'mp.landing.state.giftClaimed'}
        for key in set(re.findall(r'"(mp\.landing\.state\.\w+)"', states)) - own:
            self.assertIn('"' + key + '"', invite)
        reasons = body(model, 'private static func unavailableText(_ reason: String?) -> String {')
        for key in re.findall(r'"(mp\.journey\.unavailable\.\w+)"', reasons):
            self.assertIn('"' + key + '"', invite)
        for key in ('mp.seats.invite.failed', 'mp.seats.cancel.failed'):
            self.assertIn('"' + key + '"', model)
            self.assertIn('"' + key + '"', code(SEATS))

    def test_a_refused_claim_has_an_english_line(self):
        page = code(LANE + 'JourneyLandingLive.swift')
        self.assertIn('L05ServerLine.copy(message, or: CheinCopy(zh: "领取失败", en: "Couldn\'t claim it"))', page)
        self.assertNotIn('CheinCopy(zh: error, en: error)', page)


class ReportTests(unittest.TestCase):
    page = code(LANE + 'JourneyReport.swift')
    kit = code(LANE + 'JourneyReportScrubber.swift')

    def test_blocked_states_are_the_ones_of_the_run_report(self):
        status = body(self.page, 'private func reportStatus(')
        self.assertNotIn('L05HaloTile', status)
        self.assertIn('minHeight: 560', status)
        self.assertIn('JourneyReportSkeleton()', body(self.page, 'private var blockedBody: some View {'))
        self.assertIn('showsLargeTitle: false', self.page)
        self.assertNotIn('en: "Recap")', self.page)

    def test_the_rank_opens_the_live_board(self):
        rows = body(self.page, 'private func liveRows(_ report: JourneyReportLive) -> some View {')
        self.assertIn('action: rankAsk == nil ? nil : { presentRank() }', rows)
        sheet = body(self.page, 'private func sheetBody(_ kind: String) -> some View {')
        # The sample board never shows with live data.
        self.assertRegex(sheet, r'JourneyReportLiveRank\(provider: settle, ask: ask\)\s+\} else if !isLive \{\s+L05RankBoard\(\)')

    def test_the_photo_is_a_cover_and_the_bar_shares_the_servers_link(self):
        self.assertIn('.cheinCover(isPresented: $photoShown) { photoViewer }', self.page)
        self.assertNotIn('"nodephoto"', self.page)
        self.assertIn('private var barShare: URL? { isLive && !blocked ? report?.shareURL : nil }', self.page)

    def test_an_account_change_closes_what_is_open(self):
        drop = body(self.page, 'private func dropForeignAccount() {')
        self.assertIn('covers.removeAll()', drop)
        self.assertIn('photoShown = false', drop)

    def test_sizes(self):
        self.assertIn('static let mapHeight: CGFloat = 418 + 100', self.kit)
        row = self.kit.split('struct JourneyReportRow: View {', 1)[1].split('struct JourneyReportRowStyle', 1)[0]
        self.assertNotIn('.font(.chein(.body', row)
        numbers = self.kit.split('struct JourneyReportNumbers: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('.minimumScaleFactor(0.5)', numbers)


class SharedPartTests(unittest.TestCase):
    chrome = code(LANE + 'Chrome.swift')

    def test_row_and_link_measures(self):
        cell = self.chrome.split('struct L05Cell: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('.padding(.horizontal, CheinSpace.side + 2)\n        .padding(.vertical, CheinRadius.s)', cell)
        link = self.chrome.split('struct L05LinkButton: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('style: .subhead', link)
        self.assertIn('minHeight: CheinSpace.hit', link)

    def test_a_failure_never_feels_like_a_success(self):
        for page in ('JourneySettleLive', 'JourneySeatsLive', 'JourneyPromo', 'JourneyReport'):
            text = code(LANE + page + '.swift')
            self.assertIn('.l05Toast($toast, haptic: nil)', text, page)
            self.assertIn('.cheinHaptic(.warning, trigger: warnings)', text, page)
        failed = body(code(LANE + 'JourneyReport.swift'), 'private func sayRefreshFailed() {')
        self.assertIn('warnings += 1', failed)
        refresh = body(code(LANE + 'JourneyPromo.swift'), 'private func refresh() async {')
        self.assertIn('warnings += 1', refresh)

    def test_reduce_motion_draws_the_tiles_at_once(self):
        rise = code(LANE + 'InviteKit.swift').split('struct L05InvRise: ViewModifier {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('!active || on || reduceMotion', rise)
        self.assertIn('guard active, !reduceMotion else { return }', rise)

    def test_one_english_for_one_sentence(self):
        for page in ('JourneySettle', 'JourneySettleLive'):
            text = code(LANE + page + '.swift')
            self.assertNotIn('en: "Log in', text, page)
            self.assertNotIn('Reviews and sharing', text, page)
        # 待确认 and 待核算 are two rows of one list.
        self.assertNotIn('zh: "待核算", en: "Pending"', code(LANE + 'JourneyPromo.swift'))


if __name__ == '__main__':
    unittest.main()
