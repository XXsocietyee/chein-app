"""links-1226 (ui-1): a mini-program or share link of the walk, place, stamp and order pages opens the native page.
Readable without a compiler; the values themselves are tested in MPParityDeepLinkRouteTests.swift."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ENTRY = 'App/MPParityDeepLinkEntry.swift'
INTAKE = 'App/NativeSessionLinkIntake.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def block(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class WalkLinkTests(unittest.TestCase):
    def test_a_walk_by_its_number_opens_the_native_record(self):
        entry = read(ENTRY)
        row = block(entry, '"subpackageRoam/session/index": Row(', 'reviewedOnly: ["shareToken"]),')
        self.assertTrue(row.startswith('page: "roam-history"'))
        for key in ('sessionId', 'id'):
            self.assertIn('Detail(key: "%s", page: "roam-record", param: "ts", check: .walk)' % key, row)
        self.assertLess(row.index('"sessionId"'), row.index('"id"'))
        self.assertIn('case .walk: return digits(raw).map { "server:" + $0 }', entry)
        target = block(read(INTAKE), 'static func request(_ target: NativeContentTarget) -> CheinOpenRequest? {', '\n    }\n')
        self.assertNotIn('return nil', target)
        self.assertIn('case .roamSession: return NotificationTapPage.page(path: target.inboundPage', target)

    def test_the_page_reads_that_value(self):
        self.assertIn('case "roam-record": keys = ["ts"]', read('CheinUI/Sources/CheinApp/CheinAppRoot.swift'))
        self.assertIn('if raw.hasPrefix("server:")', read('CheinUI/Sources/L04Passport/L04RecordLive.swift'))
        live = read('App/CheinDataL04PassportLive.swift')
        self.assertIn('if id.hasPrefix("server:")', live)
        self.assertIn('CheinData.register(L04RecordData.self', live)


class ChallengeLinkTests(unittest.TestCase):
    def test_no_challenge_link_reaches_the_old_place_page(self):
        entry = read(ENTRY)
        rule = block(entry, 'static func challenge(_ query: [String: String]) -> CheinOpenRequest {', '\n    }\n')
        self.assertNotIn('nil', rule)
        self.assertLess(rule.index('"roam-nearby"'), rule.index('"poi-detail"'))
        self.assertLess(rule.index('"poi-detail"'), rule.index('"poi-challenge"'))
        self.assertIn('if path == challengePage { return challenge(query) }', entry)
        # Links ask the table too: no rule of their own that keeps the old screen.
        self.assertNotIn('"pages/play/poi-challenge/index"', read(INTAKE))

    def test_the_place_hosts_open_the_native_page(self):
        for path in ('App/MPGap/AccountPublish/AccountPublishR8Mounts.swift', 'App/SessionNearbyTeamView.swift'):
            source = read(path)
            self.assertNotIn('RoamItemDetailView(', source, path)
            self.assertIn('CheinRoutedPage(id: "poi-detail", params: ["id": String(poiID)])', source, path)
            self.assertIn('import CheinRoute\n', source, path)


class StampCameraLinkTests(unittest.TestCase):
    def test_the_link_asks_the_gate_of_the_buttons(self):
        row = block(read(ENTRY), '"subpackageP3/pages/stamp-camera/index/index": Row(', '\n        "')
        self.assertIn('page: "p3-stamp-camera"', row)
        self.assertIn('closed: Closed(gate: .cityStamp, parent: roam)', row)
        self.assertIn('cityStamp: CheinCityStampGate.isOpen', read(ENTRY))
        for button in ('CheinUI/Sources/L05Journey/AlbumStamps.swift', 'CheinUI/Sources/L01Frame/L01RoamMapSheets.swift'):
            self.assertIn('CheinCityStampGate.isOpen', read(button), button)


class WaitingLinkTests(unittest.TestCase):
    def test_a_link_that_needs_the_account_waits_and_goes_on_once(self):
        intake = read(INTAKE)
        entry = block(intake, 'private func takeEntry() {', 'static func withdrawalPage')
        step = entry.index('switch NativeSessionLinkWait.step(entry.intent, restored: session.restorationFinished, signedIn: session.account != nil)')
        self.assertLess(step, entry.index('NativeSessionLinkPage.request('), 'the page is chosen before the account is known')
        ask = block(entry, 'case .signIn:', 'request() }')
        self.assertLess(ask.index('guard !PlayerJourneySignInBridge.shared.presented else { return }'), ask.index('NativeSessionLinkSheets.clear {'))
        taken = block(intake, 'private func takeWaiting() {', '\n    }\n')
        self.assertLess(taken.index('waiting = nil'), taken.index('takeEntry()'))
        self.assertIn('if session.nativeEntry?.id == id { takeEntry() }', taken)
        self.assertIn('if session.account != nil { take() } else { drop() }', intake)
        self.assertIn('.modifier(NativeSessionLinkResume(session: session, take: takeWaiting, drop: dropWaiting))', intake)
        # The account of another person never gets it: the session drops the entry itself.
        self.assertIn('if oldAccount != nil, oldAccount != account?.id { dismissNativeEntry() }', read('App/AppSession.swift'))

    def test_a_newer_page_wins_over_a_link_that_waits(self):
        opened = block(read(INTAKE), '.onChange(of: open?.id) { _, request in', '\n            }\n')
        self.assertLess(opened.index('dropWaiting()'), opened.index('NativeSessionLinkSheets.clear()'))
        self.assertIn('guard let id = waiting ?? lookingUp else { return }', read(INTAKE))

    def test_a_ticket_link_waits_for_the_saved_sign_in(self):
        intake = read(INTAKE)
        take = block(intake, 'private func takeDeepLink() {', '\n    }\n')
        wait = 'if case .ticket? = session.pendingDeepLink, session.account == nil, !session.restorationFinished { return }'
        self.assertLess(take.index(wait), take.index('session.consumeDeepLink()'))
        self.assertIn('.onChange(of: session.restorationFinished) { _, finished in\n                if finished { takeDeepLink() }', intake)

    def test_every_page_with_an_account_switch_waits_for_the_sign_in(self):
        rows = read(ENTRY)
        first = set(re.findall(r'"([A-Za-z0-9_/-]+)"', block(read(INTAKE), 'static let signInFirst: Set<String> = [', ']')))
        gated = set(re.findall(r'"([A-Za-z0-9_/-]+)": Row\((?:(?!": Row\().)*?gate: \.(?:cityStamp|cityCode)', rows, re.S))
        self.assertEqual(len(gated), 3)
        self.assertTrue(gated <= first, gated - first)


class OrderNumberLinkTests(unittest.TestCase):
    def test_a_trade_number_is_looked_up_with_the_granted_read(self):
        source = read('App/OrderCenterEntryView.swift')
        rule = block(source, '@MainActor enum OrderTradeNumberLink {', '\n}\n')
        self.assertIn('CreatorEditorProduction.orderCenter(session: session)', rule)
        self.assertIn('guard kind == .registration, let id = NotificationTapPage.digits(id)', rule)
        self.assertEqual(set(re.findall(r'CheinOpenRequest\(page: "([a-z-]+)"', rule)), {'order-list', 'order-detail'})
        self.assertIn('"api/order-center/detail"', read('App/ReviewedPlayerWriteLeases.swift'))
        self.assertIn('"POST /api/order-center/detail"', read('Tests/ContractChecks/server-routes-master.json'))

    def test_a_late_answer_never_opens_over_a_newer_link(self):
        look = block(read(INTAKE), 'private func openOrder(', '\n    }\n')
        self.assertLess(look.index('guard session.nativeEntry?.id == id else { return }'), look.index('open = request'))


class SharedPageTests(unittest.TestCase):
    def test_a_share_core_refuses_is_taken_before_the_session_refuses_it(self):
        body = block(read(INTAKE), 'func body(content: Content) -> some View {', 'private func takeDeepLink() {')
        self.assertLess(body.index('takeSharedPage(CheinDeepLink.canonicalURL(url))'), body.index('session.receiveNativeURL(url)'))
        self.assertLess(body.index('takeSharedPage(url)'), body.index('session.receiveUniversalLink(activity)'))
        # It waits for the account as a tap does: only the inbox opens it.
        shared = block(read(INTAKE), 'private func takeSharedPage(_ url: URL) -> Bool {', '\n    }\n')
        self.assertIn('QuestAppIntentInbox.shared.post(page)', shared)
        self.assertNotIn('open = ', shared)

    def test_core_still_refuses_that_key(self):
        # When Core takes `merchantId`, `sharedKeys` has to go.
        rule = re.search(r'pages\["subpackageRoam/poi-detail/index"\] = Rule\(allowed: \[([^\]]*)\]', read('Core/MiniProgramPageLink.swift')).group(1)
        self.assertNotIn('merchantId', rule)


class TableTests(unittest.TestCase):
    # Reviewed player pages that keep the reviewed screen, each with its reason; the merchant and co-operation pages are
    # hidden in Release (`PlayerLaunch`).
    KEPT = {
        'pages/activity/official-inbox/index': 'the native page only says it is not available (L11LiveDetailRoute)',
        'pages/activity/official-mine/index': 'as official-inbox',
        'pages/activity/official-organizer/index': 'as official-inbox',
        'pages/club/governance/index': 'other branch (club links)',
        'pages/club/topic-detail/index': 'other branch (club links)',
        'pages/club/topic-story/index': 'club-topic-story has no live page of its own',
        'pages/publish/fabu/index': 'other branch (club links)',
        'pages/publish/temp/index': 'other branch (club links)',
        'pages/topic/pricing/index': 'topic-pricing has no live read and does not read its theme id (L18PublishScreen)',
        'pages/topic/pricing/partner/index': 'topic-pricing-partner has no live read',
        'subpackageMember/coupon/coupon': 'published-coupons has no live read',
        'subpackageMember/couponInfo/couponInfo': 'as coupon/coupon',
        'subpackageTools/capsule/index': 'no native page',
        'pages/play/merchant/index': 'play',
        'subpackageMember/free-explore/index': 'play', 'subpackageMember/orient-score/index': 'play',
    }

    def test_every_reviewed_player_page_is_in_the_table_or_has_a_reason(self):
        import test_links_native_pages as links
        gate = read('Core/PlayerLaunch.swift')
        single = set(re.findall(r'"([^"]+)"', block(gate, 'static let merchantCenterPages: Set<String> = [', ']')))
        shown = {page for page in links.reviewed_pages()
                 if not page.startswith(('pages/merchant/', 'pages/coop/')) and page not in single}
        # Landing, report, seats: `takeEntry` and `NativeSessionLinkPage` ask their own adapters.
        own = {'subpackageJourney/pages/landing/index', 'subpackageJourney/pages/report/index', 'subpackageJourney/pages/seats/index'}
        self.assertEqual(shown - links.handled_paths() - own - set(self.KEPT), set())

    def test_no_path_is_twice_in_the_table(self):
        # Swift stops at the first use of a dictionary literal with the same key twice.
        rows = block(read(ENTRY), 'static let rows: [String: Row] = [', '\n    ]\n')
        keys = re.findall(r'^\s*"([^"]+)": Row\(', rows, re.M)
        self.assertEqual(sorted(keys), sorted(set(keys)))


if __name__ == '__main__':
    unittest.main()
