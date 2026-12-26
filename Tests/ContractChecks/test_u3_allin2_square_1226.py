"""UI-3 (12-26): all-in 2, area square (handoff/review-1222/u3-allin-1226/brief.md, third group; open points of #1317).
Source guards: there is no Swift compiler here."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'
APP = ROOT / 'App'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def between(source, start, end):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


class SquareHandsLivePostToPostDetail(unittest.TestCase):
    def setUp(self):
        self.page = strip_comments(read(L02 / 'Square.swift'))

    def test_loaded_live_post_replaces_the_frame_with_post_detail(self):
        loaded = between(self.page, 'case .loaded(let post):', 'case .empty:')
        self.assertIn('var next: [String: String] = ["id": post.id]', loaded)
        self.assertIn('if post.legacy { next["generation"] = "legacy" }', loaded)
        self.assertIn('session.replaceFrame("post-detail", params: next)', loaded)
        self.assertNotIn('livePost = post', loaded)

    def test_no_not_available_message_is_left(self):
        self.assertNotIn('notLiveYet', self.page)
        self.assertNotIn('暂时还不能用', self.page)
        self.assertNotIn("isn't available yet", self.page)

    def test_replace_frame_keeps_the_token(self):
        session = strip_comments(read(L02 / 'Session.swift'))
        body = between(session, 'func replaceFrame(_ id: String, params: [String: String]) {', '\n    }\n')
        self.assertIn('last.id = CheinLink.to(id)', body)
        self.assertIn('last.params = params', body)
        self.assertNotIn('token', body)
        self.assertIn('stack[stack.count - 1] = last', body)

    def test_live_reader_says_which_generation(self):
        data = strip_comments(read(L02 / 'L02DiscoverSocialData.swift'))
        self.assertIn('public let legacy: Bool', between(data, 'public struct L02LiveSquarePost', 'public struct L02LiveSquareComment'))
        live = strip_comments(read(APP / 'CheinDataL02DiscoverSocialLive.swift'))
        read_post = between(live, 'func squarePost(id: String?) async', 'func squareLike(')
        self.assertIn('legacy: post.generation == .legacySquare', read_post)

    def test_live_search_never_opens_square_for_a_post(self):
        # Live search kinds have no post (Core GlobalSearchKind); a post result is a sample and keeps square.
        core = read(ROOT / 'Core/SearchMapContracts.swift')
        kinds = between(core, 'public enum GlobalSearchKind', '}')
        self.assertNotIn('post', kinds)


class HomeFeedClubGate(unittest.TestCase):
    def test_start_a_club_follows_the_settings_gate(self):
        page = strip_comments(read(L02 / 'HomeFeed.swift'))
        rows = between(page, 'private var makeRows: [CheinSealRowModel] {', '// MARK: - 发现')
        gate = 'let clubOpen: Bool = L02Live.data?.l02ClubHostingOpen ?? true'
        self.assertIn(gate, rows)
        self.assertLess(rows.index('if clubOpen {'), rows.index('id: "make.club"'))
        self.assertLess(rows.index(gate), rows.index('if clubOpen {'))

    def test_protocol_default_is_closed_and_app_uses_the_l15_gate(self):
        data = strip_comments(read(L02 / 'L02DiscoverData.swift'))
        self.assertIn('var l02ClubHostingOpen: Bool { get }', between(data, 'public protocol L02DiscoverData', '\n}\n'))
        self.assertIn('var l02ClubHostingOpen: Bool { false }', between(data, 'public extension L02DiscoverData {', '\n}\n'))
        live = strip_comments(read(APP / 'CheinDataL02DiscoverLive.swift'))
        body = between(live, 'var l02ClubHostingOpen: Bool {', '\n    }\n')
        self.assertIn('return L15SettingsLive.clubHostingOpen(session)', body)
        settings = strip_comments(read(APP / 'CheinDataL15SettingsLive.swift'))
        self.assertIn('static func clubHostingOpen(_ session: AppSession) -> Bool {', settings)


class HomeFeedSeason(unittest.TestCase):
    def test_live_season_ends_after_the_last_printed_day(self):
        page = strip_comments(read(L02 / 'HomeFeed.swift'))
        self.assertIn('static let xmasDates = CheinCopy(zh: "12月20日 – 12月26日"', page)
        self.assertIn('static let lastDay = DateComponents(year: 2026, month: 12, day: 26)', page)
        self.assertIn('if !isLive || L02HFSeason.showing(Date()) { seasonSection }', page)
        self.assertEqual(page.count('seasonSection\n') + page.count('seasonSection }'), 1)
        showing = between(page, 'static func showing(_ now: Date, calendar: Calendar = .current) -> Bool {', '\n    }\n')
        self.assertIn('byAdding: .day, value: 1, to: last', showing)
        self.assertIn('return now < end', showing)


class SearchMapShopCategory(unittest.TestCase):
    def setUp(self):
        self.live = strip_comments(read(APP / 'CheinDataL02DiscoverLive.swift'))

    def test_shop_category_id_never_reaches_the_activities(self):
        search = between(self.live, 'func l02SearchMap(_ query: L02LiveSearchQuery) async', 'func l02SearchMapMore(')
        self.assertIn('let city: CityNodeSearchQuery = try Self.cityQuery(query, area: area)', search)
        self.assertIn('try Self.cityQuery(query, area: area, shopCategoryID: id)', search)
        self.assertIn('result = try await Self.withActivities(of: city, nodes: shops, reader: reader)', search)
        more = between(self.live, 'func l02SearchMapMore(', 'var l02LocationAllowed')
        self.assertIn('let city: CityNodeSearchQuery = try Self.cityQuery(query, area: area)', more)
        self.assertNotIn('shopCategoryID', more)

    def test_unknown_name_keeps_the_activities(self):
        search = between(self.live, 'func l02SearchMap(_ query: L02LiveSearchQuery) async', 'func l02SearchMapMore(')
        missing = between(search, 'case .missing:', 'if result.activityFailure')
        self.assertIn('Self.withActivities(of: city, nodes: nil, reader: reader)', missing)
        self.assertNotIn('areaLabel: area.label, centre: Self.centre(area)))\n            }', search)
        self.assertEqual(search.count('L02LiveMap(points: [],'), 1)

    def test_activity_read_failure_is_not_a_success(self):
        body = between(self.live, 'private static func withActivities(', 'func l02MapCategories()')
        self.assertIn('page = try await reader.cityActivityPage(city, page: 1)', body)
        self.assertIn('if error as? APIError == .unauthorized { throw error }', body)
        self.assertIn('failure = .unavailable', body)
        self.assertIn('activityFailure: failure', body)

    def test_filter_lists_the_server_names(self):
        live = between(self.live, 'func l02MapCategories() async -> CheinLoad<[L02LiveCategory]> {', '\n    }\n')
        self.assertIn('try await reader.merchantCategories()', live)
        sheet = strip_comments(read(L02 / 'Search.swift'))
        self.assertIn('private var categories: [String] { isLive ? liveCategories : sampleCategories }', sheet)
        self.assertIn('await data.l02MapCategories()', sheet)
        self.assertIn('if !categories.isEmpty || !draft.category.isEmpty {', between(sheet, 'private var merchantBlock: some View {', 'private var dateRange'))


class SearchKeepsFilters(unittest.TestCase):
    def test_live_keyword_and_category_search_keep_the_filters(self):
        page = strip_comments(read(L02 / 'Search.swift'))
        go = between(page, 'private func go(_ word: String) {', 'session.open(CheinLink.to("search-results"), state: "loading")')
        self.assertIn('if L02Live.data == nil { session.filter = L02Filter() }', go)
        self.assertNotIn('        session.filter = L02Filter()\n', go)
        pick = between(page, 'private func pick(_ name: String) {', 'session.open(CheinLink.to("search-results"), state: "loading")')
        self.assertIn('if L02Live.data == nil { session.filter = L02Filter() }', pick)


if __name__ == '__main__':
    unittest.main()
