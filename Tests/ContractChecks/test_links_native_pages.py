"""links-native-1224: links, share links, QR codes and notification taps open the native pages from one table
(`NotificationTapPage.rows` in App/MPParityDeepLinkEntry.swift, asked by `NativeSessionLinkPage.request`).
Readable without a compiler: a new reviewed page whose page id has a live native page cannot fall back to the old
entry sheet unnoticed, and every page id / param the table hands over reaches its page through the root filter."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ENTRY = 'App/MPParityDeepLinkEntry.swift'
INTAKE = 'App/NativeSessionLinkIntake.swift'
LINKS = 'Core/MiniProgramPageLink.swift'
ROUTE = 'CheinUI/Sources/CheinRoute/CheinRoute.swift'
APP_ROOT = 'CheinUI/Sources/CheinApp/CheinAppRoot.swift'

# Reviewed paths whose page id has a live native page but that still open the reviewed sheet (or another rule).
EXCEPTIONS = {
    # The lane map of 我的项目 also names the editor, pricing and merchant pages; the link opens my-projects.
}

# CheinLane.screen: lanes that hand every param to their page, and lanes that hand none.
ALL_PARAMS = {'L06Messages', 'L08Clubs', 'L11Checkout', 'L12Passes', 'L15Account', 'L17Topics'}
NO_PARAMS = {'L01Frame', 'L02Discover', 'L07Discord'}
# Filtered lanes: page id -> the keys its root filter lets through (checked against the source below).
FILTERED = {
    'L03RoamLive': {'poi-detail': {'id', 'poiId', 'merchantId'}, 'roam-start': {'id'}, 'official-route': {'id'}},
    'L04Passport': {'citynode-code': {'poiId'}, 'roam-record': {'ts'}, 'city-stamp': {'kind', 'place'}},
    'L05Journey': {'journey-xmas-city': {'city'}},
    'L10Teams': {'club-topic-detail': {'topicId', 'clubId'}, 'club-topic-story': {'topicId'}, 'team-join': {'code'}, 'my-teams': {'code'},
                 'team-detail': {'teamId'}, 'team-create': {'size', 'inviteOnly'}},
    'L13Orders': {'ticket-detail': {'id'}, 'order-detail': {'id'}, 'refund': {'id'}, 'ticket-wallet': {'focusId'}},
    'L14Wallet': {'invoice-apply': {'order'}, 'invoice-detail': {'id'}},
    'L16Growth': {'report-detail': {'param'}, 'character': {'param'}},
    'L19Games': {'play-session': {'activityId', 'topicId'}},
    'L20Play': {'play-merchant': {'id'}, 'poi-challenge': {'poiId'}, 'free-explore': {'activityId', 'topicId', 'registrationId', 'poiId'}},
}
# links-next-1224: every page closed in 1.0 and its parent (review's rule). A new closed page must be listed here.
CLOSED = {'city-stamp': 'roam', 'p3-stamp-camera': 'roam', 'citynode-code': 'roam', 'market-pass': 'market', 'pass-reveal': 'market', 'market-membership': 'market', 'video-bounty': 'home', 'play-circle': 'roam',
          'club-settlement': 'club-detail', 'club-payout': 'club-detail'}
# Pages of the app itself that every lane may open (no lane catalogue), with the params they read.
APP_PAGES = {'member-profile': {'id', 'tab'}}
L09_KEYS = {'clubId', 'activityId', 'sessionId', 'memberId', 'registrationId', 'topicId', 'eventId', 'settleClub'}


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def block(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


def reviewed_pages():
    source = block(read(LINKS), 'public static let reviewedPages', 'public init?(path: String, query: [String: String])')
    pages = set(re.findall(r'"((?:pages|subpackage)[A-Za-z0-9_/-]+)"', source))
    for club in re.search(r'for page in \[([^\]]*)\] \{ pages\["pages/club/\\\(page\)/index"\]', source).group(1).split(','):
        pages.add('pages/club/%s/index' % club.strip().strip('"'))
    pages.discard('subpackageMember/mytemplate/mytemplate')  # a redirect, not a page
    return pages


def lane_map():
    """Page id -> old screen path, from `CheinSessionPage.path(for:)`."""
    body = block(read(ROUTE), 'public static func path(for id: String) -> String? {', 'default: nil')
    mapping = {}
    for ids, target in re.findall(r'case ((?:"[^"]+",?\s*)+):\s*("[^"]+"|orders)', body):
        path = 'subpackageMember/order/order' if target == 'orders' else target.strip('"')
        for page in re.findall(r'"([^"]+)"', ids):
            mapping[page] = path
    return mapping


def native_when_live():
    body = block(read(ROUTE), 'public static let nativeWhenLive: Set<String> = [', ']')
    return set(re.findall(r'"([^"]+)"', body))


def root_filter(root, name):
    """Page id -> keys, from the `case "a", "b": keys = [...]` lines of an `L..RootParams` switch (literal lists only)."""
    body = block(root, 'enum %s {' % name, '\n}\n')
    found = {}
    for ids, keys in re.findall(r'case ((?:"[^"]+",?\s*)+): keys = \[([^\]]*)\]', body):
        for page in re.findall(r'"([^"]+)"', ids):
            found[page] = set(re.findall(r'"([^"]+)"', keys))
    return found


def owners():
    owner = {}
    for path in sorted((ROOT / 'CheinUI/Sources').glob('L*/Catalog.swift')):
        for page in re.findall(r'(?<!CheinRoutedPage\()\bid:\s*"([^"]+)"', path.read_text(encoding='utf-8')):
            owner.setdefault(page, path.parent.name)
    return owner


def table():
    return block(read(ENTRY), 'enum NotificationTapPage {', '\nprivate extension NativeContentTarget.Kind')


def handled_paths():
    body = table()
    rows = block(body, 'static let rows: [String: Row] = [', '\n    ]\n')
    paths = set(re.findall(r'^\s*"([^"]+)": Row\(', rows, re.M))
    paths |= {'subpackageMember/order/order', 'pages/coop/invite-detail/index'}  # CheinSessionPage.orders, IslandRoutes
    paths |= set(re.findall(r'static let (?:playPage|circlePage|challengePage) = "([^"]+)"', body))
    entry = read(ENTRY)
    paths |= set(re.findall(r'"([^"]+)": \.(?:home|roam|publish|club|mine)', block(entry, 'static let tabRoots: [String: RootTab] = [', ']')))
    intake = read(INTAKE)
    special = block(intake, 'static func request(_ link: MiniProgramPageLink) -> CheinOpenRequest? {', 'default:')
    paths |= set(re.findall(r'case "([^"]+)":', special))
    paths |= set(re.findall(r'case "([^"]+)": return "', block(intake, 'static func withdrawalPage', '}')))
    paths |= {'pages/club/detail/index'}  # ClubShareLink.page
    return paths


def table_pages():
    """(page id, param names) for every page the table can open."""
    body = table()
    found = []
    for page, params in re.findall(r'Row\(page: "([a-z0-9-]+)"(?:, params: \[([^\]]*)\])?', body):
        found.append((page, set(re.findall(r'"([A-Za-z]+)":', params))))
    for page in re.findall(r'fallback: "([a-z0-9-]+)"', body):
        found.append((page, set()))
    detail = r'Detail\(key: "([A-Za-z]+)", page: "([a-z0-9-]+)"(?:, param: "([A-Za-z]+)")?(?:, also: \[([^\]]*)\])?(?:, check: \.[A-Za-z]+)?\)'
    for key, page, param, also in re.findall(detail, body):
        # club-links-1224: `also` names more ids the detail needs (param name -> query key).
        found.append((page, ({param} if param else set()) | set(re.findall(r'"([A-Za-z]+)":', also))))
    for page, params in re.findall(r'CheinOpenRequest\(page: "([a-z0-9-]+)"(?:, params: \[([^\]]*)\])?', body):
        found.append((page, set(re.findall(r'"([A-Za-z]+)":', params))))
    return found


class LinksOpenNativePagesTests(unittest.TestCase):
    def test_every_detail_of_the_table_is_read(self):
        # club-links-1224: a Detail the regex above cannot read would escape the root-filter check.
        body = table()
        rows = block(body, 'static let rows: [String: Row] = [', '\n    ]\n')
        details = [(page, params) for page, params in table_pages()]
        self.assertEqual(rows.count('Detail(key:'), len(re.findall(r'Detail\(key: "([A-Za-z]+)", page: "([a-z0-9-]+)"(?:, param: "([A-Za-z]+)")?(?:, also: \[([^\]]*)\])?(?:, check: \.[A-Za-z]+)?\)', rows)))
        self.assertIn(('club-customer-detail', {'clubId', 'memberId'}), details)
        self.assertIn(('club-checkin', {'clubId', 'registrationId'}), details)
        self.assertIn(('club-event-ops', {'clubId', 'activityId'}), details)

    def test_every_reviewed_path_with_a_live_native_page_has_a_row(self):
        live = native_when_live()
        mapping = lane_map()
        reviewed = reviewed_pages()
        handled = handled_paths()
        candidates = {path for page, path in mapping.items() if page in live and path in reviewed}
        self.assertGreaterEqual(len(candidates), 60, sorted(candidates))
        missing = sorted(candidates - handled - set(EXCEPTIONS))
        self.assertEqual(missing, [], 'a reviewed path with a live native page falls back to the old sheet')
        for path in EXCEPTIONS:
            self.assertIn(path, candidates, 'stale exception: ' + path)

    def test_every_table_page_exists_and_its_params_pass_the_root_filter(self):
        owner = owners()
        self.assertIn('public static func canOpen(_ id: String) -> Bool { id == "member-profile" || (owns?(id) ?? false) }', read(ROUTE))
        self.assertIn('guard id == "member-profile", let raw = params["id"], let member = Int(raw), member > 0, String(member) == raw else { return nil }', read(ROUTE))
        for page, params in table_pages():
            if page in APP_PAGES:
                self.assertTrue(params <= APP_PAGES[page], page)
                continue
            self.assertIn(page, owner, page)
            lane = owner[page]
            if lane in ALL_PARAMS or not params:
                continue
            self.assertNotIn(lane, NO_PARAMS, '%s (%s) gets no params from the root: %s' % (page, lane, params))
            if lane == 'L09ClubOffice':
                allowed = L09_KEYS
            else:
                allowed = FILTERED.get(lane, {}).get(page, set())
            self.assertTrue(params <= allowed, '%s (%s): %s not let through' % (page, lane, params - allowed))

    def test_the_filter_model_matches_the_source(self):
        root = read(APP_ROOT)
        self.assertIn('case "poi-detail": keys = ["id", "poiId", "merchantId"]', root)
        self.assertIn('case "citynode-code": keys = ["poiId"]', root)
        self.assertIn('case .journey: AnyView(L05JourneyFlow(pageID: id, state: state, cityID: params["city"] ?? "sh"))', root)
        self.assertIn('case "poi-challenge": keys = ["poiId"]', root)
        self.assertIn('if id == "ticket-wallet" {\n            return params.filter { (entry: (key: String, value: String)) -> Bool in entry.key == "focusId" }', root)
        self.assertIn('guard ["ticket-detail", "order-detail", "refund"].contains(id) else { return [:] }', root)
        self.assertIn('guard id == "play-session" else { return [:] }', root)
        for lane, call in [('L06Messages', 'L06MessagesScreen(pageID: id, state: state, params: params)'),
                           ('L08Clubs', 'L08Screen(pageID: id, state: state, params: params)'),
                           ('L11Checkout', 'L11CheckoutRoot(pageID: id, state: state, params: params)'),
                           ('L12Passes', 'L12PassesRoot(pageID: id, state: state, params: params, lang: lang)'),
                           ('L15Account', 'L15AccountScreen(pageID: id, state: state, params: params, lang: lang)'),
                           ('L02Discover', 'L02DiscoverScreen(pageID: id, state: state, lang: lang)'),
                           ('L10Teams', 'L10TeamsRoot(pageID: id, state: state, params: L10RootParams.filter(id, params))'),
                           ('L14Wallet', 'L14Screen(pageID: id, state: state, lang: lang, params: L14RootParams.filter(id, params))')]:
            self.assertIn(call, root, lane)
        # links-next-1224: the switch filters are read from the source, so a key let through that this model does not
        # list fails here (and must then be checked to the page's reader).
        for lane, enum in [('L03RoamLive', 'L03RootParams'), ('L04Passport', 'L04RootParams'),
                           ('L10Teams', 'L10RootParams'), ('L14Wallet', 'L14RootParams'), ('L20Play', 'L20RootParams')]:
            self.assertEqual(root_filter(root, enum), FILTERED[lane], enum)
        office = read('CheinUI/Sources/L09ClubOffice/L09RouteParams.swift')
        for key in L09_KEYS:
            self.assertIn('"%s"' % key, office)

    def test_links_ask_the_table_and_grant_nothing(self):
        intake = read(INTAKE)
        self.assertIn('return NotificationTapPage.page(path: link.page, query: link.query, content: false)', intake)
        body = table()
        # Ids only as digits, a pass order number only by Core's rule; a token or free text never becomes a param.
        self.assertIn('guard let id = checked(raw, detail.check) else { break }', body)
        self.assertIn('case .digits: return digits(raw)', body)
        self.assertIn('case .passOrder: return PlatformPassSubscriptionOrder.orderNoAllowed(raw) ? raw : nil', body)
        self.assertEqual(body.count('check: .passOrder'), 1)
        self.assertIn('"subpackageMember/market/gift/index": Row(page: "market-gift", reviewedOnly: ["token"])', body)
        for word in ['token":', 'keyword":', 'topicName":', 'inviteCode":', 'shareToken":']:
            self.assertNotIn(word, body)
        for verb in ['receiveNativeIntent', 'signIn', 'join(', 'claim', 'pay(', 'openURL']:
            self.assertNotIn(verb, body)
        # The Core review is untouched by this table: it reads `MiniProgramPageLink`, never builds one.
        self.assertNotIn('MiniProgramPageLink(', body)

    def test_team_codes_open_the_join_sheet_only_in_cores_form(self):
        body = table()
        team = block(body, 'static func teamJoin(code: String, gates: Gates) -> CheinOpenRequest? {', '\n    }\n')
        # Core's join-code rule, the check the page's live adapter makes; no second rule here.
        self.assertIn('guard let code = TeamInviteQRView.normalizeJoinCode(code) else { return CheinOpenRequest(page: "team-join") }', team)
        self.assertIn('TeamInviteQRView.normalizeJoinCode(code)', read('App/CheinDataL10TeamsLive.swift'))
        self.assertIn('guard gates.teams else { return nil }', team)
        self.assertNotIn('func normalizeJoinCode', body)
        intake = read(INTAKE)
        self.assertIn('case .teamInvitation(let route): return NotificationTapPage.teamJoin(code: route.code, gates: .current)', intake)
        entry = block(intake, 'private func takeEntry() {', '\n    }\n')
        self.assertIn('if case .teamInvitation = entry.intent, let request = NativeSessionLinkPage.request(entry.intent) {', entry)
        # The page reads the code only on the two code pages; nothing else crosses into L10.
        catalog = read('CheinUI/Sources/L10Teams/Catalog.swift')
        self.assertIn('static let codePages: Set<String> = ["team-join", "my-teams"]', catalog)
        # Since #1443 a team link also carries its `teamId`, to the team page only.
        self.assertIn('let key: String? = pageID == "team-detail" ? "teamId" : topicPages.contains(pageID) ? "topicId"\n'
                      '            : codePages.contains(pageID) ? "code" : nil', catalog)
        # A code never goes into a log.
        for source in [body, intake, block(read(APP_ROOT), 'enum L10RootParams {', '\n}\n')]:
            for word in ['Logger', 'os_log', 'print(', 'NSLog', 'debugPrint']:
                self.assertNotIn(word, source)

    def test_play_invite_is_prepared_and_passed_only_with_the_plays_reader(self):
        body = table()
        self.assertIn('guard digits(query["topicId"]) != nil, case .play(_, let code, _) = PlayCircleLegacyLink.resolve(query) else { return nil }', body)
        self.assertIn('if playSessionReadsInvite, let code = playInvite(query) { params["inviteCode"] = code }', body)
        self.assertEqual(body.count('params["inviteCode"]'), 1)
        # Only the topic branch of a play or circle link prepares it (never an activity or a registration).
        self.assertEqual(body.count('return topicPlay(id, query)'), 2)
        reads = re.search(r'static let playSessionReadsInvite = (true|false)', body).group(1) == 'true'
        l19 = block(read(APP_ROOT), 'enum L19RootParams {', '\n}\n')
        # The switch and the root filter change together, and only once play-session reads the code.
        self.assertEqual(reads, '"inviteCode"' in l19)
        games = '\n'.join(path.read_text(encoding='utf-8') for path in sorted((ROOT / 'CheinUI/Sources/L19Games').glob('*.swift')))
        if not reads:
            self.assertNotIn('"inviteCode"', l19)
        else:
            self.assertIn('"inviteCode"', games)

    def test_scan_callers_ask_the_table_first(self):
        app = read('App/QuestifyApp.swift')
        scan = block(app, 'private func openScannedPage() {', '\n    }\n')
        self.assertLess(scan.index('NativeSessionLinkPage.request(intent)'), scan.index('session.receiveNativeIntent(intent)'))
        self.assertIn('QuestAppIntentInbox.shared.post(request)', scan)
        # The codes the scan page accepts are unchanged: nothing new is accepted.
        self.assertIn('case .content, .teamInvitation, .publicMerchant, .badge: pending = intent', app)
        social = block(read('App/CheinDataL02DiscoverSocialLive.swift'), 'func scan(_ payload: String) -> L02LiveScan {', '\n    }\n')
        self.assertLess(social.index('NativeSessionLinkPage.request(intent)'), social.index('Self.page(target.kind)'))
        # links-next-1224: a city node too (the native poi-detail reads its `id`); no kind keeps the landing first.
        content = block(social, 'case .content(let target):', 'case .miniProgramPage:')
        self.assertIn('if let request = NativeSessionLinkPage.request(intent) {', content)
        self.assertNotIn('.poi', content.split('if let request = NativeSessionLinkPage.request(intent) {')[0])
        self.assertIn('case .poi: page = "poi-detail"', read(INTAKE))
        self.assertIn('case "poi-detail": keys = ["id", "poiId", "merchantId"]', read(APP_ROOT))
        page = block(social, 'case .miniProgramPage:', 'case .teamInvitation')
        self.assertLess(page.index('NativeSessionLinkPage.request(intent)'), page.index('return landing(intent)'))

    def test_closed_pages_open_their_parent(self):
        body = table()
        rows = block(body, 'static let rows: [String: Row] = [', '\n    ]\n')
        # One column of the one table: every `closed:` names its gate and its parent.
        self.assertEqual(body.count('closed: Closed('), rows.count('closed: Closed('))
        found = re.findall(r'Row\(page: "([a-z0-9-]+)"[^\n]*?(?:\n(?![^\n]*": Row\()[^\n]*?){0,2}?closed: Closed\(gate: \.([A-Za-z]+), parent: (home|roam|"[a-z0-9-]+")'
                           r'(?:, parentParams: \[([^\]]*)\], fallback: "([a-z0-9-]+)")?\)\)', rows)
        self.assertEqual(len(found), rows.count('closed: Closed('), 'a closed page without a gate and a parent')
        closed = {page: parent.strip('"') for page, _, parent, _, _ in found}
        owner = owners()
        for page, _, parent, params, fallback in found:
            # A parent that takes an id gets it through its lane (club-detail: L08 hands every param), and names a fallback.
            if params:
                self.assertIn(owner[parent.strip('"')], ALL_PARAMS, page)
                self.assertTrue(fallback, page)
            if fallback:
                self.assertIn(fallback, owner, page)
                self.assertNotIn(fallback, CLOSED, page)
        self.assertEqual(closed, CLOSED, 'a closed page is not listed with its parent')
        open_pages = {'home', 'roam'} | set(re.findall(r'"([a-z]+)"', block(body, 'static func tabPage(_ tab: RootTab) -> String {', '\n    }\n')))
        open_pages |= ({page for page, _ in table_pages()} | set(owners())) - set(CLOSED)
        for page, parent in CLOSED.items():
            self.assertNotIn(parent, CLOSED, '%s opens a closed parent' % page)
            self.assertIn(parent, open_pages, '%s: parent %s is no open page' % (page, parent))
        # Every gate is decided, and decided by the switch the page itself asks.
        gates = set(re.findall(r'^        case ([a-z][A-Za-z]+)$', block(body, 'enum Gate: Equatable, CaseIterable {', '\n    }\n'), re.M))
        self.assertEqual(gates, {'never', 'cityStamp', 'cityCode', 'passShop'})
        decide = block(body, 'func isOpen(_ gate: Gate) -> Bool {', '\n        }\n')
        for gate in gates:
            self.assertIn('case .%s: return' % gate, decide)
        self.assertIn('case .never: return false', decide)
        self.assertIn('@MainActor static var current: Gates {', body)
        current = block(body, 'static var current: Gates {', '\n        }\n')
        for switch in ['cityStamp: CheinCityStampGate.isOpen', 'cityCode: CheinData.resolve(L04CityCodeData.self)?.isOpen == true',
                       'passShop: MPCommerceGate.passesSoldOnIOS']:
            self.assertIn(switch, current)
        self.assertIn('if CheinCityStampGate.isOpen { CityStampPage(state: state, params: params) } else { CityStampClosedPage() }',
                      read('CheinUI/Sources/L04Passport/L04Chrome.swift'))
        self.assertIn('static let passesSoldOnIOS = false', read('App/MPParityKit.swift'))
        # Every way in asks it: links and scans, taps and islands.
        self.assertIn('guard let closed = closedInV1[request.page], !gates.isOpen(closed.gate) else { return request }', body)
        self.assertIn('guard let id = digits(request.params[key]) else { return CheinOpenRequest(page: closed.fallback ?? home) }', body)
        self.assertIn('return CheinOpenRequest(page: closed.parent, params: params)', body)
        self.assertIn('.map { NotificationTapPage.gated($0, gates: .current) }', read(INTAKE))
        self.assertNotIn('citynode-code', block(read(INTAKE), 'static func request(_ link: MiniProgramPageLink) -> CheinOpenRequest? {', 'default:'))
        # taps-1226: a tap asks the switches when it opens, after the account is known.
        tap = block(read(INTAKE), 'private func takeTap() {', '\n    }\n')
        self.assertLess(tap.index('switch NativeSessionLinkWait.step(page,'), tap.index('open = NotificationTapPage.gated(page.request, gates: .current)'))
        self.assertNotIn('gates: .current', read(ENTRY))
        # The old sheet keeps its own refusal for video bounty.
        self.assertIn('if case .videoBounty = self { return true }', read(ENTRY))

    def test_swift_tests_cover_the_table(self):
        tests = read('Tests/AppUnitTests/MPParityDeepLinkRouteTests.swift')
        self.assertIn('final class LinkPageTableTests: XCTestCase', tests)
        for name in ['testEveryPlainPageOpensItsNativePage', 'testRowsWithAnIdOpenTheDetailAndOnlyDigits',
                     'testPlayLinksOpenThePlayNotTheOldPage', 'testClosedPagesOpenTheirParent',
                     'testTeamCodeOpensTheJoinSheetWithACodeOfCoresForm',
                     'testReviewedOnlyKeysKeepTheSheetForALinkAndHomeForATap', 'testScanAsksTheTableFirst']:
            self.assertIn('func %s()' % name, tests)
        for bad in ['"07"', '"7.0"', '"abc"', 'String(repeating: "9", count: 40)']:
            self.assertIn(bad, tests)


if __name__ == '__main__':
    unittest.main()
